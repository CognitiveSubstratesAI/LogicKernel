# UPSTREAM: swipl-devel packages/xpce/src/msg/not.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: not.c initialiseNotv
@pce function initialiseNotv(n::Not, arg::Code)::status
    initialiseCode(n)
    @assign n argument arg

    return SUCCEED
end

# PORT: not.c ExecuteNot
@pce function ExecuteNot(n::Not)::status
    executeCode(n.argument) != FAIL && return FAIL

    return SUCCEED
end

# ── class not ───────────────────────────────────────────────────────────────────────

# PORT: not.c var_not
const var_not = vardecl[
    IV(NAME_argument, "code", IV_BOTH, NAME_statement, "Test to negate"),
]
# PORT: not.c send_not
const send_not = senddecl[
    SM(
        NAME_Execute,
        0,
        nothing,
        ExecuteNot,
        DEFAULT,
        "Evaluate argument test and negate result"
    ),
    SM(NAME_initialise, 1, "test=code", initialiseNotv, DEFAULT, "Create from test")
]
# PORT: not.c get_not
const get_not = nothing
# PORT: not.c rc_not
const rc_not = nothing
# PORT: not.c not_termnames
const not_termnames = [NAME_argument]
# PORT: not.c not_decls
const not_decls = @ClassDecl(var_not, send_not, get_not, rc_not, 1, not_termnames)

# PORT: not.c makeClassNot
@pce function makeClassNot(class::Class)::status
    return declareClass(class, not_decls)
end
