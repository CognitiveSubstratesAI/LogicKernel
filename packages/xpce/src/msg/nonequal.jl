# UPSTREAM: swipl-devel packages/xpce/src/msg/nonequal.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: nonequal.c initialiseNonEqual
@pce function initialiseNonEqual(c::NonEqual, left::PceAny, right::PceAny)::status
    @assign c left left
    @assign c right right

    return initialiseCode(c)
end

# PORT: nonequal.c ExecuteNonEqual
@pce function ExecuteNonEqual(c::NonEqual)::status
    left = expandCodeArgument(c.left)
    right = expandCodeArgument(c.right)

    (left === nothing || right === nothing) && return FAIL

    left != right && return SUCCEED

    return FAIL
end

# ── class \== ─────────────────────────────────────────────────────────────────────────

# PORT: nonequal.c T_initialise as T_initialise_nonequal
const T_initialise_nonequal = ["left=any|function", "right=any|function"]
# PORT: nonequal.c var_nonEqual
const var_nonEqual = vardecl[
    IV(NAME_left, "any|function", IV_BOTH, NAME_operant, "Left-hand side"),
    IV(NAME_right, "any|function", IV_BOTH, NAME_operant, "Right-hand side")
]
# PORT: nonequal.c send_nonEqual
const send_nonEqual = senddecl[
    SM(
        NAME_Execute,
        0,
        nothing,
        ExecuteNonEqual,
        DEFAULT,
        "Evaluate both sides and test on non-equal"
    ),
    SM(
        NAME_initialise,
        2,
        T_initialise_nonequal,
        initialiseNonEqual,
        DEFAULT,
        "Create from left- and right-hand"
    )
]
# PORT: nonequal.c get_nonEqual
const get_nonEqual = nothing
# PORT: nonequal.c rc_nonEqual
const rc_nonEqual = nothing
# PORT: nonequal.c nonEqual_termnames
const nonEqual_termnames = [NAME_left, NAME_right]
# PORT: nonequal.c nonEqual_decls
const nonEqual_decls = @ClassDecl(
    var_nonEqual, send_nonEqual, get_nonEqual, rc_nonEqual, 2, nonEqual_termnames
)

# PORT: nonequal.c makeClassNonEqual
@pce function makeClassNonEqual(class::Class)::status
    return declareClass(class, nonEqual_decls)
end
