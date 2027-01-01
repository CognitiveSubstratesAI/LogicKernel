# UPSTREAM: swipl-devel packages/xpce/src/msg/or.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: or.c initialiseOrv
@pce function initialiseOrv(or::Or, argc::Int, argv::AbstractVector{PceAny})::status
    initialiseCode(or)
    @assign or members newObject(GD.ClassChain)

    for n in 1:argc
        appendChain(or.members, argv[n])
    end

    return SUCCEED
end

# PORT: or.c ExecuteOr
@pce function ExecuteOr(or::Or)::status
    @for_cell cell or.members begin
        executeCode(cell.value) != FAIL && return SUCCEED
    end

    return FAIL
end

# PORT: or.c getArityOr
@pce function getArityOr(or::Or)::PceInt
    return getArityChain(or.members)
end

# PORT: or.c getArgOr
@pce function getArgOr(or::Or, n::PceInt)::PceAny
    return getArgChain(or.members, n)
end

# ── class or ──────────────────────────────────────────────────────────────────────────

# PORT: or.c var_or
const var_or = vardecl[
    IV(NAME_members, "chain", IV_GET, NAME_statement, "One of these must succeed"),
]
# PORT: or.c send_or
const send_or = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteOr, DEFAULT, "Evaluate tests until one succeeds"),
    SM(NAME_initialise, 1, "test=code ...", initialiseOrv, DEFAULT, "Create from tests")
]
# PORT: or.c get_or
const get_or = getdecl[
    GM(
        NAME_Arg, 1, "code", "int", getArgOr, DEFAULT, "Nth-1 argument for term description"
    ),
    GM(NAME_Arity, 0, "int", nothing, getArityOr, DEFAULT, "Arity for term description")
]
# PORT: or.c rc_or
const rc_or = nothing
# PORT: or.c or_decls
const or_decls = @ClassDecl(var_or, send_or, get_or, rc_or, ARGC_UNKNOWN, nothing)

# PORT: or.c makeClassOr
@pce function makeClassOr(class::Class)::status
    declareClass(class, or_decls)
    delegateClass(class, NAME_members)

    return SUCCEED
end
