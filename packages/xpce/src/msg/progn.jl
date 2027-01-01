# UPSTREAM: swipl-devel packages/xpce/src/msg/progn.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: progn.c initialisePrognv
@pce function initialisePrognv(p::Progn, argc::Int, argv::AbstractVector{PceAny})::status
    initialiseFunction(p)
    @assign p members newObject(GD.ClassChain)

    for n in 1:argc
        appendChain(p.members, argv[n])
    end

    return SUCCEED
end

# PORT: progn.c getExecuteProgn
@pce function getExecuteProgn(p::Progn)::PceAny
    rval::PceAny = nothing

    if emptyChain(p.members)
        errorPce(p, NAME_lastIsNoFunction)
        return nothing
    end

    @withLocalVars @for_cell cell p.members begin
        if notNil(cell.next)
            if !instanceOfObject(cell.value, GD.ClassCode)
                errorPce(cell.value, NAME_cannotExecute)
                break
            end
            executeCode(cell.value) || break
        else
            rval = expandCodeArgument(cell.value)
        end
    end

    return rval
end

# C declares the statement `Code`; its type is code|any, so that it may be a number.
# PORT: progn.c appendProgn
@pce function appendProgn(p::Progn, statement::PceAny)::status
    return appendChain(p.members, statement)
end

# PORT: progn.c getArityProgn
@pce function getArityProgn(p::Progn)::PceInt
    return getArityChain(p.members)
end

# PORT: progn.c getArgProgn
@pce function getArgProgn(p::Progn, n::PceInt)::PceAny
    return getArgChain(p.members, n)
end

# ── class progn ─────────────────────────────────────────────────────────────────────

# PORT: progn.c var_progn
const var_progn = vardecl[
    IV(NAME_members, "chain", IV_GET, NAME_statement, "Statements and return function"),
]
# PORT: progn.c send_progn
const send_progn = senddecl[
    SM(
        NAME_initialise,
        1,
        "statement=code|any ...",
        initialisePrognv,
        DEFAULT,
        "Create progn from statements and return"
    ),
    SM(NAME_append, 1, "code|any", appendProgn, NAME_list, "Append a statement")
]
# PORT: progn.c get_progn
const get_progn = getdecl[
    GM(
        NAME_Arg,
        1,
        "code",
        "int",
        getArgProgn,
        DEFAULT,
        "Nth-1 argument for term description"
    ),
    GM(NAME_Arity, 0, "int", nothing, getArityProgn, DEFAULT, "Arity for term description"),
    GM(
        NAME_Execute, 0, "unchecked", nothing, getExecuteProgn, DEFAULT, "Execute the progn"
    )
]
# PORT: progn.c rc_progn
const rc_progn = nothing
# PORT: progn.c progn_decls
const progn_decls = @ClassDecl(
    var_progn, send_progn, get_progn, rc_progn, ARGC_UNKNOWN, nothing
)

# PORT: progn.c makeClassProgn
@pce function makeClassProgn(class::Class)::status
    return declareClass(class, progn_decls)
end
