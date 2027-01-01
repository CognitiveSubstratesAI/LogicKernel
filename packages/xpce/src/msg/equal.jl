# UPSTREAM: swipl-devel packages/xpce/src/msg/equal.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: equal.c initialiseEqual
@pce function initialiseEqual(eq::Equal, left::PceAny, right::PceAny)::status
    @assign eq left left
    @assign eq right right

    return initialiseCode(eq)
end

# PORT: equal.c ExecuteEqual
@pce function ExecuteEqual(eq::Equal)::status
    left = expandCodeArgument(eq.left)
    right = expandCodeArgument(eq.right)

    (left === nothing || right === nothing) && return FAIL

    left == right && return SUCCEED             # left ->equal: right?

    return FAIL
end

# ── class == ─────────────────────────────────────────────────────────────────────────

# PORT: equal.c T_initialise as T_initialise_equal
const T_initialise_equal = ["left=any|function", "right=any|function"]
# PORT: equal.c var_equal
const var_equal = vardecl[
    IV(NAME_left, "any|function", IV_BOTH, NAME_operant, "Left-hand side"),
    IV(NAME_right, "any|function", IV_BOTH, NAME_operant, "Right-hand side")
]
# PORT: equal.c send_equal
const send_equal = senddecl[
    SM(
        NAME_Execute,
        0,
        nothing,
        ExecuteEqual,
        DEFAULT,
        "Evaluate both sides and test on equal"
    ),
    SM(
        NAME_initialise,
        2,
        T_initialise_equal,
        initialiseEqual,
        DEFAULT,
        "Create from left- and right-hand"
    )
]
# PORT: equal.c get_equal
const get_equal = nothing
# PORT: equal.c rc_equal
const rc_equal = nothing
# PORT: equal.c equal_termnames
const equal_termnames = [NAME_left, NAME_right]
# PORT: equal.c equal_decls
const equal_decls = @ClassDecl(
    var_equal, send_equal, get_equal, rc_equal, 2, equal_termnames
)

# PORT: equal.c makeClassEqual
@pce function makeClassEqual(class::Class)::status
    return declareClass(class, equal_decls)
end
