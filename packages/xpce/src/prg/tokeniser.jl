# UPSTREAM: swipl-devel packages/xpce/src/prg/tokeniser.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: tokeniser.c A_NONE
const A_NONE = 0                                # no input
# PORT: tokeniser.c A_FILE
const A_FILE = 1                                # input is a file
# PORT: tokeniser.c A_CHAR_ARRAY
const A_CHAR_ARRAY = 2                          # input is a char_array
# PORT: tokeniser.c A_TEXT_BUFFER
const A_TEXT_BUFFER = 3                         # input in a text_buffer

# PORT: tokeniser.c tokeniser as Tokeniser
@NewClass struct Tokeniser
    syntax::SyntaxTable                         # syntax declarations
    source::PceAny                              # input device
    stack::Chain                                # push-back
    symbols::HashTable                          # (Partial) symbols
    line::Int                                   # current line-no
    access::Int                                 # access-functions
    caret::Int                                  # current location
end

# PORT: tokeniser.c IsEof
@inline IsEof(c::Int)::Bool = c == EOF

# PORT: tokeniser.c initialiseTokeniser
@pce function initialiseTokeniser(t::Tokeniser, syntax::SyntaxTable)::status
    @assign t syntax syntax
    @assign t symbols newObject(GD.ClassHashTable)
    t.access = A_NONE
    t.line = 0
    t.caret = 0

    return SUCCEED
end

# PORT: tokeniser.c cloneTokeniser
@pce function cloneTokeniser(t::Tokeniser, clone::Tokeniser)::status
    clonePceSlots(t, clone)
    @assign clone source NIL
    clone.access = A_NONE
    clone.line = 0
    clone.caret = 0

    return SUCCEED
end

# ── read alien slots ────────────────────────────────────────────────────────────────

# PORT: tokeniser.c getLineTokeniser
@pce function getLineTokeniser(t::Tokeniser)::PceInt
    return toInt(t.line)
end

# PORT: tokeniser.c getCaretTokeniser
@pce function getCaretTokeniser(t::Tokeniser)::PceInt
    return toInt(t.caret)
end

# ── handling <-source ───────────────────────────────────────────────────────────────

# PORT: tokeniser.c getOpenTokeniser
@pce function getOpenTokeniser(t::Tokeniser, source::PceAny)::Union{Nothing, Tokeniser}
    if notNil(t.source)
        clone = getCloneObject(t)
        @pceassert clone !== nothing
        t = Tokeniser(clone)
    end

    @assign t source source
    t.line = 1
    t.caret = 0

    if instanceOfObject(source, GD.ClassFile)
        if !sendPCE(t.source, NAME_open, NAME_read)
            @assign t source NIL
            return nothing
        end
        t.access = A_FILE
    elseif instanceOfObject(source, GD.ClassCharArray)
        t.access = A_CHAR_ARRAY
    elseif instanceOfObject(source, GD.ClassTextBuffer)
        t.access = A_TEXT_BUFFER
    end

    return t
end

# PORT: tokeniser.c closeTokeniser
@pce function closeTokeniser(t::Tokeniser)::status
    if t.access == A_FILE
        sendPCE(t.source, NAME_close)
    end

    @assign t source NIL
    t.access = A_NONE

    return SUCCEED
end

# PORT: tokeniser.c GETC
@pce function GETC(t::Tokeniser)::Int
    access = t.access
    if access == A_FILE
        f = FileObj(t.source)

        c = Int(Sgetcode(f.fd))
    elseif access == A_CHAR_ARRAY
        ca = CharArray(t.source)
        s = ca.data

        c = t.caret < s.s_size ? Int(str_fetch(s, t.caret)) : EOF
    elseif access == A_TEXT_BUFFER
        tb = TextBuffer(t.source)

        fetch_textbuffer(tb, t.caret)
        return EOF                              # the C has no `break` here
    else
        return EOF
    end

    if tisendsline(t.syntax, c)
        t.line += 1
    end
    t.caret += 1

    return c
end

# PORT: tokeniser.c PEEKC
@pce function PEEKC(t::Tokeniser)::Int
    access = t.access
    if access == A_FILE
        f = FileObj(t.source)

        c = Int(Speekcode(f.fd))
    elseif access == A_CHAR_ARRAY
        ca = CharArray(t.source)
        s = ca.data

        c = t.caret < s.s_size ? Int(str_fetch(s, t.caret)) : EOF
    elseif access == A_TEXT_BUFFER
        tb = TextBuffer(t.source)

        fetch_textbuffer(tb, t.caret)
        return EOF                              # the C has no `break` here
    else
        return EOF
    end

    return c
end

# Only used for tokenizing numbers
# PORT: tokeniser.c UNGETC
@pce function UNGETC(t::Tokeniser, c::Int)::Nothing
    if t.caret > 0
        if t.access == A_FILE
            f = FileObj(t.source)

            @pceassert c < 128
            Sungetc(c, f.fd)
        end

        if tisendsline(t.syntax, c)
            t.line -= 1
        end
        t.caret -= 1
    end
end

# PORT: tokeniser.c getCharacterTokeniser
@pce function getCharacterTokeniser(t::Tokeniser)::PceInt
    c = GETC(t)

    IsEof(c) || return toInt(c)

    return nothing
end

# PORT: tokeniser.c getPeekTokeniser
@pce function getPeekTokeniser(t::Tokeniser)::PceInt
    c = PEEKC(t)

    IsEof(c) || return toInt(c)

    return nothing
end

# ── symbols ─────────────────────────────────────────────────────────────────────────

# PORT: tokeniser.c symbolTokeniser
@pce function symbolTokeniser(t::Tokeniser, symb::Name)::status # only need 2++ characters!?
    s = symb.data
    size = Int(s.s_size)

    if size > 1
        for i in 0:(size - 1)
            if !tisalnum(t.syntax, Int(str_fetch(s, i)))
                s2 = PceString()

                assignString(s2, s)             # str_cphdr(&s2, s); s2.s_text = s->s_text

                for n in 1:size
                    s2.s_size = n
                    appendHashTable(t.symbols, StringToName(s2), ON)
                end

                return SUCCEED
            end
        end
    end

    return SUCCEED
end

# ── syntax errors ───────────────────────────────────────────────────────────────────

# PORT: tokeniser.c syntaxErrorTokeniser
@pce function syntaxErrorTokeniser(t::Tokeniser, msg::CharArray)::status
    errorPce(t, NAME_sourceError, t.source, toInt(t.line), msg)

    return SUCCEED
end

# PORT: tokeniser.c getReportToTokeniser
@pce function getReportToTokeniser(t::Tokeniser)::PceAny
    notNil(t.source) && return t.source

    return nothing
end

# ── tokeniser ───────────────────────────────────────────────────────────────────────

# PORT: tokeniser.c tokenTokeniser
@pce function tokenTokeniser(t::Tokeniser, token::PceAny)::status
    if isNil(t.stack)
        @assign t stack newObject(GD.ClassChain)
    end

    return appendChain(t.stack, token)
end

"The text of C's `char *buf` when `*q = EOS`: the bytes before the first NUL."
function buftext(buf::Vector{UInt8}, q::Int)::String
    n = findfirst(iszero, @view buf[1:(q - 1)])
    return String(buf[1:((n === nothing ? q : n) - 1)])
end

"C's `strtod(s, &e)`: the value and the position of `e`, from 1."
function strtod_end(s::String)::Tuple{Float64, Int}
    GC.@preserve s begin
        p = pointer(s)
        e = Ref{Ptr{UInt8}}(p)
        d = @ccall strtod(p::Ptr{UInt8}, e::Ptr{Ptr{UInt8}})::Cdouble
        return (d, Int(e[] - p) + 1)
    end
end
"C's `strtol(s, &e, 10)`, likewise."
function strtol_end(s::String)::Tuple{Int, Int}
    GC.@preserve s begin
        p = pointer(s)
        e = Ref{Ptr{UInt8}}(p)
        f = @ccall strtol(p::Ptr{UInt8}, e::Ptr{Ptr{UInt8}}, 10::Cint)::Clong
        return (Int(f), Int(e[] - p) + 1)
    end
end

# PORT: tokeniser.c getTokenTokeniser
@pce function getTokenTokeniser(t::Tokeniser)::PceAny
    s = t.syntax

    if notNil(t.stack) && !emptyChain(t.stack)
        return getDeleteHeadChain(t.stack)
    end

    if isNil(t.source)
        errorPce(t, NAME_notOpen)
        return nothing
    end

    c = 0
    while true                                  # skip whitespace and comment
        while true
            c = GETC(t)
            tislayout(s, c) || break
        end

        if tiscommentstart(s, c)                # 1 character comment
            while true
                c = GETC(t)
                if IsEof(c)
                    sendPCE(t, NAME_syntaxError, CtoName("End of file in comment"))
                    return nothing
                end
                tiscommentend(s, c) && break
            end
            continue
        elseif tiscommentstart1(s, c)           # 2 character comment
            if tiscommentstart2(s, PEEKC(t))
                GETC(t)                         # get peeked char
                c1 = GETC(t)
                c2 = GETC(t)

                while !tiscommentend1(s, c1) || !tiscommentend2(s, c2)
                    c1 = c2
                    c2 = GETC(t)
                    if IsEof(c2)
                        sendPCE(t, NAME_syntaxError, CtoName("End of file in comment"))
                        return nothing
                    end
                end
                continue
            end
        end

        break
    end

    @DEBUG NAME_tokeniser Cprintf("Found char = %c at %d\n", c, t.caret)

    IsEof(c) && return GD.EndOfFile

    if tisquote(s, c)                           # strings
        buf = Vector{UInt8}(undef, LINESIZE)
        q = 1
        open_ = c

        while true
            c = GETC(t)
            if IsEof(c)
                sendPCE(t, NAME_syntaxError, CtoName("End of file in string"))
                return nothing
            end

            if tisstringescape(s, open_, c)
                if c == open_                   # escape as double "" or ''
                    c2 = PEEKC(t)

                    if c2 == open_
                        GETC(t)                 # get peeked
                        buf[q] = c % UInt8
                        q += 1
                        continue
                    else
                        return CtoString(buftext(buf, q))
                    end
                else
                    c2 = GETC(t)

                    if IsEof(c2)
                        sendPCE(t, NAME_syntaxError, CtoName("End of file in string"))
                        return nothing
                    end
                    if c2 != open_
                        q = utf8_put_char(buf, q, c)
                    end
                    q = utf8_put_char(buf, q, c2)
                    continue
                end
            end

            if c == open_
                return UTF8ToString(buftext(buf, q))
            else
                q = utf8_put_char(buf, q, c)
            end
        end
    elseif tisdigit(s, c) || c == Int('-')      # int, real
        buf = Vector{UInt8}(undef, LINESIZE)
        q = 1
        is_int = true

        if c == Int('-')
            tisdigit(s, PEEKC(t)) || @goto nonum

            buf[q] = c % UInt8
            q += 1
            c = GETC(t)
        end

        while true
            buf[q] = c % UInt8
            q += 1
            c = GETC(t)
            tisdigit(s, c) || break
        end

        if c == Int('.')
            if tisdigit(s, PEEKC(t))
                buf[q] = c % UInt8
                q += 1
                c = GETC(t)
                is_int = false
                while true
                    buf[q] = c % UInt8
                    q += 1
                    c = GETC(t)
                    tisdigit(s, c) || break
                end
            else
                @goto num_out
            end
        end

        if c == Int('e') || c == Int('E')
            if tisdigit(s, PEEKC(t))
                buf[q] = c % UInt8
                q += 1
                c = GETC(t)
                is_int = false
                while true
                    buf[q] = c % UInt8
                    q += 1
                    c = GETC(t)
                    tisdigit(s, c) || break
                end
            else
                @goto num_out
            end
        end

        @label num_out
        text = buftext(buf, q)
        if c == Int('m') && PEEKC(t) == Int('m')
            e = Ref{Int}(1)
            GETC(t)
            d = cstrtod(text, e)
            if e[] != q
                d, e1 = strtod_end(text)
                if e1 != q
                    sendPCE(t, NAME_syntaxError, CtoName("Illegal length"))
                    return nothing
                end
            end
            return toNum(96.0 * d / 25.4)       # logical coordinates
        else
            UNGETC(t, c)
        end

        if is_int
            i, e1 = strtol_end(text)
            if e1 != q
                @DEBUG NAME_tokeniser Cprintf(
                    "Num = '%s' (%ld), e = %d, q = %d\n", text, i, e1 - 1, q - 1
                )
                sendPCE(t, NAME_syntaxError, CtoName("Illegal number"))
                return nothing
            end
            return toInt(i)
        else
            e = Ref{Int}(1)
            f = cstrtod(text, e)
            if e[] != q
                @DEBUG NAME_tokeniser Cprintf(
                    "Num = '%s' (%f), e = %d, q = %d\n", text, f, e[] - 1, q - 1
                )
                sendPCE(t, NAME_syntaxError, CtoName("Illegal number"))
                return nothing
            end
            return CtoReal(f)
        end
    end

    @label nonum
    if tisalnum(s, c)                           # atom
        abuf = Vector{UInt8}(undef, LINESIZE)
        n = 1

        abuf[n] = c % UInt8
        n += 1
        while true
            c = PEEKC(t)
            tisalnum(s, c) || break
            abuf[n] = GETC(t) % UInt8
            n += 1
        end

        return CtoKeyword(buftext(abuf, n))     # uppercase conversion!
    else                                        # singleton
        sbuf = Vector{UInt8}(undef, LINESIZE)
        n = 1

        sbuf[n] = c % UInt8
        n += 1
        symb = CtoName(buftext(sbuf, n))

        if isNil(t.symbols) || getMemberHashTable(t.symbols, symb) === nothing
            return symb
        end

        symbol = symb
        while true
            symbol = symb
            c = PEEKC(t)
            sbuf[n] = c % UInt8
            n += 1
            tischtype(t.syntax, c, PU) || break
            symb = CtoName(buftext(sbuf, n))
            @DEBUG NAME_token Cprintf("trying symbol %s\n", pp(symb))
            getMemberHashTable(t.symbols, symb) === nothing && break
            c = GETC(t)
        end

        return symbol
    end
end

# ── class tokeniser ─────────────────────────────────────────────────────────────────

# PORT: tokeniser.c var_tokeniser
const var_tokeniser = vardecl[
    IV(NAME_syntax, "syntax_table", IV_BOTH, NAME_syntax, "Syntax used"),
    IV(NAME_source, "file|char_array|text_buffer*", IV_GET, NAME_input, "Input source"),
    IV(NAME_stack, "chain*", IV_GET, NAME_readAhead, "Stack of pushed-back tokens"),
    IV(
        NAME_symbols,
        "hash_table",
        IV_GET,
        NAME_syntax,
        "Table with punctuation-character symbols"
    ),
    IV(NAME_access, "alien:int", IV_NONE, NAME_input, "Internal access context"),
    IV(NAME_line, "alien:int", IV_NONE, NAME_report, "Current line number"),
    IV(NAME_caret, "alien:int", IV_NONE, NAME_input, "Point for random_access devices")
]
# PORT: tokeniser.c send_tokeniser
const send_tokeniser = senddecl[
    SM(
        NAME_initialise,
        1,
        "syntax=[syntax_table]",
        initialiseTokeniser,
        DEFAULT,
        "Create from syntax"
    ),
    SM(NAME_close, 0, nothing, closeTokeniser, NAME_input, "Close source"),
    SM(NAME_token, 1, "token=any", tokenTokeniser, NAME_readAhead, "Push back a token"),
    SM(
        NAME_syntaxError,
        1,
        "message=char_array",
        syntaxErrorTokeniser,
        NAME_report,
        "Generate syntax-error warning"
    ),
    SM(
        NAME_symbol,
        1,
        "symbol=name",
        symbolTokeniser,
        NAME_syntax,
        "Declare name to be a symbol"
    )
]
# PORT: tokeniser.c get_tokeniser
const get_tokeniser = getdecl[
    GM(
        NAME_open,
        1,
        "tokeniser",
        "file|char_array|text_buffer*",
        getOpenTokeniser,
        NAME_input,
        "Open input for tokenising"
    ),
    GM(
        NAME_character,
        0,
        "char",
        nothing,
        getCharacterTokeniser,
        NAME_parse,
        "Read next character"
    ),
    GM(
        NAME_peek,
        0,
        "char",
        nothing,
        getPeekTokeniser,
        NAME_parse,
        "Peek at next character"
    ),
    GM(
        NAME_token,
        0,
        "token=any",
        nothing,
        getTokenTokeniser,
        NAME_parse,
        "Read next token"
    ),
    GM(
        NAME_caret,
        0,
        "int",
        nothing,
        getCaretTokeniser,
        NAME_report,
        "Current character-index"
    ),
    GM(
        NAME_line,
        0,
        "int",
        nothing,
        getLineTokeniser,
        NAME_report,
        "Current line-number (1-based)"
    ),
    GM(
        NAME_reportTo,
        0,
        "any",
        nothing,
        getReportToTokeniser,
        NAME_report,
        "Report errors to the <-source"
    )
]
# PORT: tokeniser.c rc_tokeniser
const rc_tokeniser = nothing
# PORT: tokeniser.c tokeniser_termnames
const tokeniser_termnames = [NAME_source, NAME_syntax]
# PORT: tokeniser.c tokeniser_decls
const tokeniser_decls = @ClassDecl(
    var_tokeniser, send_tokeniser, get_tokeniser, rc_tokeniser, 2, tokeniser_termnames
)

# PORT: tokeniser.c makeClassTokeniser
@pce function makeClassTokeniser(class::Class)::status
    declareClass(class, tokeniser_decls)

    setCloneFunctionClass(class, SendFunc(cloneTokeniser))
    cloneStyleVariableClass(class, NAME_syntax, NAME_reference)
    cloneStyleVariableClass(class, NAME_symbols, NAME_reference)
    cloneStyleVariableClass(class, NAME_source, NAME_reference)
    cloneStyleVariableClass(class, NAME_stack, NAME_nil)

    GD.EndOfFile = globalObject(
        NAME_endOfFile, GD.ClassConstant, NAME_endOfFile, CtoString("End-of-file marker")
    )

    return SUCCEED
end
