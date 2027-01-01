# UPSTREAM: swipl-devel packages/xpce/src/prg/parser.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: parser.c parser as Parser
@NewClass struct Parser
    tokeniser::Tokeniser                        # The tokeniser
    operators::ChainTable                       # Operator table
    active::HashTable                           # Active symbols
end

# PORT: parser.c DCHAINCACHESIZE
const DCHAINCACHESIZE = 10

"The variables of parser.c."
mutable struct parser_state
    openbracket::Union{Nothing, Name}
    closebracket::Union{Nothing, Name}
    comma::Union{Nothing, Name}
    const DelimiterChainCache::Vector{Union{Nothing, Chain}}
end
const S_parser = parser_state(
    nothing, nothing, nothing, Vector{Union{Nothing, Chain}}(nothing, DCHAINCACHESIZE)
)

# PORT: parser.c initialiseParserv
@pce function initialiseParserv(
    p::Parser, t::Tokeniser, nops::Int, ops::AbstractVector{PceAny}
)::status
    @assign p tokeniser t
    @assign p operators newObject(GD.ClassChainTable)

    for i in 1:nops
        operatorParser(p, ops[i])
    end

    return SUCCEED
end

# ── declarations ────────────────────────────────────────────────────────────────────

# PORT: parser.c operatorParser
@pce function operatorParser(p::Parser, op::Operator)::status
    appendChainTable(p.operators, op.name, op)
    symbolTokeniser(p.tokeniser, op.name)

    return SUCCEED
end

# PORT: parser.c activeParser
@pce function activeParser(p::Parser, token::PceAny, msg::PceAny)::status
    if isFunction(msg)
        msg = newObject(GD.ClassQuoteFunction, msg)
    end
    if isNil(p.active)
        @assign p active newObject(GD.ClassHashTable)
    end

    return appendHashTable(p.active, token, msg)
end

# ── output generation ───────────────────────────────────────────────────────────────

# PORT: parser.c getBuildTermParser
@pce function getBuildTermParser(
    p::Parser, class::Class, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    return answerObjectv(class, argc, argv)
end

# ── specials ────────────────────────────────────────────────────────────────────────

# PORT: parser.c MAX_ARGV
const MAX_ARGV = 256

# PORT: parser.c getTokenParser
@inline getTokenParser(p::Parser)::PceAny = qadGetv(p.tokeniser, NAME_token, 0, PceAny[])
# PORT: parser.c ungetTokenParser
@inline ungetTokenParser(p::Parser, t::PceAny)::status = qadSendv(
    p.tokeniser, NAME_token, 1, PceAny[t]
)

# PORT: parser.c delimiterChain
@pce function delimiterChain(d1::Name, d2::Name)::Chain
    cache = S_parser.DelimiterChainCache

    for i in 1:DCHAINCACHESIZE
        ch = cache[i]
        if ch !== nothing
            if ch.size == TWO && ch.head.value == d1 && ch.tail.value == d2
                return ch
            end
        else
            ch = cache[i] = Chain(newObject(GD.ClassChain, d1, d2))
            protectObject(ch)
            return ch
        end
    end

    for i in DCHAINCACHESIZE:-1:2
        cache[i] = cache[i - 1]
    end
    ch = cache[1] = Chain(newObject(GD.ClassChain, d1, d2))
    protectObject(ch)
    return ch
end

# PORT: parser.c getListParser
@pce function getListParser(
    p::Parser, end_::Name, delimiter::Name, functor::Name
)::PceAny
    argv = Vector{PceAny}(nothing, MAX_ARGV)
    argc = 0

    isDefault(end_) && (end_ = Name(S_parser.closebracket))
    isDefault(delimiter) && (delimiter = Name(S_parser.comma))
    if notDefault(functor)
        argc += 1
        argv[argc] = functor
    end

    token = getTokenParser(p)
    (token === nothing || token == GD.EndOfFile) && return nothing

    if token == end_
        return getv(p, NAME_buildTerm, argc, argv)
    else
        ungetTokenParser(p, token)
    end

    endterm = delimiterChain(end_, delimiter)
    # TBD: avoid this!
    while true
        arg = qadGetv(p, NAME_term, 1, PceAny[endterm])
        arg === nothing && return nothing
        argc += 1
        argv[argc] = arg
        dl = getTokenParser(p)
        (dl === nothing || dl == GD.EndOfFile) && return nothing
        if dl == end_
            return getv(p, NAME_buildTerm, argc, argv)
        end
        if isNil(delimiter)
            ungetTokenParser(p, token)
        end
    end
end

# PORT: parser.c prefix_op
@pce function prefix_op(ch::Chain)::Union{Nothing, Operator}
    @for_cell cell ch begin
        o = Operator(cell.value)

        o.left_priority == ZERO && return o
    end

    return nothing
end

# PORT: parser.c postfix_op
@pce function postfix_op(ch::Chain)::Union{Nothing, Operator}
    @for_cell cell ch begin
        o = Operator(cell.value)

        o.right_priority == ZERO && return o
    end

    return nothing
end

# PORT: parser.c infix_op
@pce function infix_op(ch::Chain)::Union{Nothing, Operator}
    @for_cell cell ch begin
        o = Operator(cell.value)

        o.left_priority != ZERO && o.right_priority != ZERO && return o
    end

    return nothing
end

# PORT: parser.c FAST_VALUES
const FAST_VALUES = 10

# PORT: parser.c stack
"The operand and operator stacks; C's array in the struct and its overflow are one array."
mutable struct stack
    values::Vector{PceAny}
    size::Int
    allocated::Int
    stack() = new()
end

# PORT: parser.c initStack
@pce function initStack(s::stack)::Nothing
    s.values = Vector{PceAny}(nothing, FAST_VALUES)
    s.size = 0
    s.allocated = FAST_VALUES
end

# PORT: parser.c pushStack
@pce function pushStack(s::stack, v::PceAny)::Nothing
    if s.size >= s.allocated
        new_ = s.allocated * 2

        resize!(s.values, new_)
        # DIVERGES: the bound is raised with the stack.
        s.allocated = new_
    end

    s.size += 1
    s.values[s.size] = v
end

# PORT: parser.c popStack
@pce function popStack(s::stack)::PceAny
    s.size > 0 || return nothing
    v = s.values[s.size]
    s.size -= 1
    return v
end

# PORT: parser.c peekStack
@pce function peekStack(s::stack)::PceAny
    return s.size > 0 ? s.values[s.size] : nothing
end

# PORT: parser.c doneStack
@pce function doneStack(s::stack)::Nothing
    empty!(s.values)
end

# PORT: parser.c reduce as reducePCE
@pce function reducePCE(p::Parser, out::stack, side::stack, pri::Int)::status
    while true
        top = popStack(side)
        top === nothing && break
        o2 = Operator(top)
        valInt(o2.priority) <= pri || break

        @DEBUG NAME_term Cprintf("Reduce %s\n", pp(o2.name))
        if o2.left_priority != ZERO && o2.right_priority != ZERO    # infix
            av = Vector{PceAny}(nothing, 3)

            av[3] = popStack(out)
            av[2] = popStack(out)
            av[1] = o2.name
            t = getv(p, NAME_buildTerm, 3, av)
            t === nothing && return FAIL
            pushStack(out, t)
        else                                    # pre- or postfix
            av = Vector{PceAny}(nothing, 2)

            av[2] = popStack(out)
            av[1] = o2.name
            t = getv(p, NAME_buildTerm, 2, av)
            t === nothing && return FAIL
            pushStack(out, t)
        end
    end

    return SUCCEED
end

# PORT: parser.c modify
@pce function modify(p::Parser, rmo::Int, out::stack, side::stack, pri::Int)::Int
    top = peekStack(side)
    top === nothing && return rmo
    s = Operator(top)
    if valInt(s.priority) < pri
        if s.left_priority == ZERO && rmo == 0  # prefix
            rmo += 1
            pushStack(out, s.name)
            popStack(side)
            @DEBUG NAME_term Cprintf("Modify prefix %s --> name\n", pp(s.name))
        elseif s.left_priority != ZERO &&
            s.right_priority != ZERO &&
            rmo == 0 &&
            out.size > 0
            ops = getMemberHashTable(p.operators, s.name)
            ops === nothing && return rmo
            o2 = postfix_op(ops)
            o2 === nothing && return rmo
            av = Vector{PceAny}(nothing, 2)

            av[2] = popStack(out)
            av[1] = o2.name
            t = getv(p, NAME_buildTerm, 2, av)
            rmo += 1
            pushStack(out, t)
            popStack(side)
            @DEBUG NAME_term Cprintf("Modify infix %s --> postfix\n", pp(s.name))
        end
    end

    return rmo
end

# PORT: parser.c getTermParser
@pce function getTermParser(p::Parser, end_::Chain)::PceAny
    rval::PceAny = nothing
    out = stack()
    side = stack()
    rmo = 0

    initStack(out)
    initStack(side)

    while true
        token = getTokenParser(p)
        token === nothing && return nothing
        token == GD.EndOfFile && @goto exit

        # Active tokens
        if notNil(p.active)
            active = getMemberHashTable(p.active, token)
            if active !== nothing
                f = checkType(active, GD.TypeFunction, NIL)
                if f !== nothing
                    rval = getForwardReceiverFunctionv(f, p, 1, PceAny[token])
                end
                if f !== nothing && rval !== nothing
                    token = rval
                elseif instanceOfObject(active, GD.ClassCode)
                    forwardReceiverCodev(active, p, 1, PceAny[token])
                    continue
                end
            end
        end

        if isName(token) && getPeekTokeniser(p.tokeniser) == toInt(Int('('))
            t2 = getTokenParser(p)
            if t2 != S_parser.openbracket
                ungetTokenParser(p, t2)
            else
                token = getPCE(
                    p, NAME_list, S_parser.closebracket, S_parser.comma, token
                )
                token === nothing && return nothing
            end
        end

        # end detection
        if notDefault(end_) && memberChain(end_, token)
            ungetTokenParser(p, token)
            @goto exit
        end

        # operators
        if isName(token)
            ops = getMemberHashTable(p.operators, token)
            if ops !== nothing
                op = infix_op(ops)
                if op !== nothing
                    @DEBUG NAME_term Cprintf("Infix op %s\n", pp(token))

                    rmo = modify(p, rmo, out, side, valInt(op.left_priority))
                    if rmo == 1
                        reducePCE(p, out, side, valInt(op.left_priority)) || return nothing
                        pushStack(side, op)
                        rmo -= 1
                        continue
                    end
                end

                op = postfix_op(ops)
                if op !== nothing
                    @DEBUG NAME_term Cprintf("Postfix op %s\n", pp(token))

                    rmo = modify(p, rmo, out, side, valInt(op.left_priority))
                    if rmo == 1
                        reducePCE(p, out, side, valInt(op.left_priority)) || return nothing
                        pushStack(side, op)
                        continue
                    end
                end

                if rmo == 0
                    op = prefix_op(ops)
                    if op !== nothing
                        @DEBUG NAME_term Cprintf("Prefix op %s\n", pp(token))
                        reducePCE(p, out, side, valInt(op.left_priority)) || return nothing
                        pushStack(side, op)
                        continue
                    end
                end
            end
        end

        if rmo == 0
            rmo += 1
            @DEBUG NAME_term Cprintf("Pushing %s\n", pp(token))
            pushStack(out, token)
        else
            sendPCE(p, NAME_syntaxError, CtoName("Operator expected"))
            return nothing
        end
    end

    @label exit
    rmo = modify(p, rmo, out, side, 100000)
    reducePCE(p, out, side, 100000) || return nothing

    @DEBUG NAME_term Cprintf(
        "out->size = %d; side->size = %d\n", out.size == 1, side.size
    )

    if out.size == 1 && side.size == 0
        rval = popStack(out)
    elseif out.size == 0 && side.size == 1
        op1 = Operator(popStack(side))

        rval = op1.name
    else
        sendPCE(p, NAME_syntaxError, CtoName("Unbalanced operators"))
        rval = nothing
    end

    doneStack(out)
    doneStack(side)

    return rval
end

# PORT: parser.c getParseParser
@pce function getParseParser(p::Parser, input::PceAny)::PceAny
    t = p.tokeniser
    t2 = getOpenTokeniser(t, input)

    addCodeReference(t)
    addCodeReference(input)

    if t2 != t
        @assign p tokeniser t2
    end
    rval = getTermParser(p, DEFAULT)
    if t2 != t
        @assign p tokeniser t
    end

    delCodeReference(input)
    delCodeReference(t)

    return rval
end

# ── class parser ────────────────────────────────────────────────────────────────────

# PORT: parser.c T_buildTerm as T_buildTerm_parser
const T_buildTerm_parser = ["class=class", "argument=unchecked ..."]
# PORT: parser.c T_list as T_list_parser
const T_list_parser = ["end=[name]", "delimiter=[name]*", "functor=[name]"]
# PORT: parser.c T_active as T_active_parser
const T_active_parser = ["token=any", "message=code|function"]
# PORT: parser.c T_initialise as T_initialise_parser
const T_initialise_parser = ["tokeniser=tokeniser", "operators=operator..."]
# PORT: parser.c var_parser
const var_parser = vardecl[
    IV(NAME_tokeniser, "tokeniser", IV_BOTH, NAME_syntax, "Tokeniser used for this parser"),
    IV(
        NAME_operators,
        "chain_table",
        IV_BOTH,
        NAME_syntax,
        "Operator table for this parser"
    ),
    IV(NAME_active, "hash_table*", IV_BOTH, NAME_syntax, "Active tokens")
]
# PORT: parser.c send_parser
const send_parser = senddecl[
    SM(
        NAME_initialise,
        2,
        T_initialise_parser,
        initialiseParserv,
        DEFAULT,
        "Create from tokeniser and operators"
    ),
    SM(
        NAME_active,
        2,
        T_active_parser,
        activeParser,
        NAME_syntax,
        "Declare token to call message"
    ),
    SM(
        NAME_operator,
        1,
        "operator=operator",
        operatorParser,
        NAME_syntax,
        "Declare operator for parser"
    )
]
# PORT: parser.c get_parser
const get_parser = getdecl[
    GM(
        NAME_buildTerm,
        2,
        "object=unchecked",
        T_buildTerm_parser,
        getBuildTermParser,
        NAME_build,
        "Create object from data read"
    ),
    GM(
        NAME_list,
        3,
        "object=unchecked",
        T_list_parser,
        getListParser,
        NAME_parse,
        "Read terms upto end"
    ),
    GM(
        NAME_parse,
        1,
        "unchecked",
        "input=char_array|file|text_buffer",
        getParseParser,
        NAME_parse,
        "Open, read <-term and close"
    ),
    GM(
        NAME_term,
        1,
        "term=unchecked",
        "end=[chain]",
        getTermParser,
        NAME_parse,
        "Read next term"
    )
]
# PORT: parser.c rc_parser
const rc_parser = nothing
# PORT: parser.c parser_termnames
const parser_termnames = [NAME_tokeniser]
# PORT: parser.c parser_decls
const parser_decls = @ClassDecl(
    var_parser, send_parser, get_parser, rc_parser, 1, parser_termnames
)

# PORT: parser.c makeClassParser
@pce function makeClassParser(class::Class)::status
    declareClass(class, parser_decls)
    delegateClass(class, NAME_tokeniser)

    S_parser.openbracket = CtoName("(")
    S_parser.closebracket = CtoName(")")
    S_parser.comma = CtoName(",")

    return SUCCEED
end
