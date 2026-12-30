# UPSTREAM: swipl-devel packages/xpce/src/msg/and.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: and.c initialiseAndv
@pce function initialiseAndv(a::And, argc::Int, argv::AbstractVector{PceAny})::status
    initialiseCode(a)
    @assign a members newObject(GD.ClassChain)

    for n in 1:argc
        appendChain(a.members, argv[n])
    end

    return SUCCEED
end

# PORT: and.c ExecuteAnd
@pce function ExecuteAnd(a::And)::status
    @for_cell cell a.members begin
        @TRY executeCode(cell.value)
    end

    return SUCCEED
end

# PORT: and.c getArityAnd
@pce function getArityAnd(a::And)::PceInt
    return getArityChain(a.members)
end

# PORT: and.c getArgAnd
@pce function getArgAnd(a::And, n::PceInt)::PceAny
    return getArgChain(a.members, n)
end

# ── class and ──────────────────────────────────────────────────────────────────────────

# PORT: and.c var_and
const var_and = vardecl[
    IV(NAME_members, "chain", IV_GET, NAME_statement, "Tests that must succeed"),
]
# PORT: and.c send_and
const send_and = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteAnd, DEFAULT, "Evaluate and"),
    SM(
        NAME_initialise,
        1,
        "test=code ...",
        initialiseAndv,
        DEFAULT,
        "Create and from tests"
    )
]
# PORT: and.c get_and
const get_and = getdecl[
    GM(
        NAME_Arg,
        1,
        "code",
        "int",
        getArgAnd,
        DEFAULT,
        "Nth-1 argument for term description"
    ),
    GM(NAME_Arity, 0, "int", nothing, getArityAnd, DEFAULT, "Arity for term description")
]
# PORT: and.c rc_and
const rc_and = nothing
# PORT: and.c and_decls
const and_decls = @ClassDecl(var_and, send_and, get_and, rc_and, ARGC_UNKNOWN, nothing)

# PORT: and.c makeClassAnd
@pce function makeClassAnd(class::Class)::status
    declareClass(class, and_decls)
    delegateClass(class, NAME_members)

    return SUCCEED
end
