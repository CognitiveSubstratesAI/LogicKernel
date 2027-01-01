# UPSTREAM: swipl-devel packages/xpce/src/msg/if.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: if.c initialiseIf
@pce function initialiseIf(i::If, cond::Code, if_true::Code, if_false::Code)::status
    initialiseCode(i)

    isDefault(if_true) && (if_true = NIL)
    isDefault(if_false) && (if_false = NIL)

    @assign i condition cond
    @assign i then_branch if_true
    @assign i else_branch if_false

    return SUCCEED
end

# PORT: if.c ExecuteIf
@pce function ExecuteIf(i::If)::status
    if executeCode(i.condition)
        notNil(i.then_branch) && return executeCode(i.then_branch) ? SUCCEED : FAIL
        return SUCCEED
    else
        notNil(i.else_branch) && return executeCode(i.else_branch) ? SUCCEED : FAIL
        return SUCCEED
    end
end

# ── class if ────────────────────────────────────────────────────────────────────────

# PORT: if.c T_initialise as T_initialise_if
const T_initialise_if = ["condition=code", "then=[code]*", "else=[code]*"]
# PORT: if.c var_if
const var_if = vardecl[
    IV(NAME_condition, "code", IV_BOTH, NAME_statement, "Condition to be tested"),
    IV(NAME_then, "code*", IV_BOTH, NAME_statement, "Executed if condition is true"),
    IV(NAME_else, "code*", IV_BOTH, NAME_statement, "Executed if condition is false")
]
# PORT: if.c send_if
const send_if = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteIf, DEFAULT, "Test condition and branch"),
    SM(
        NAME_initialise,
        3,
        T_initialise_if,
        initialiseIf,
        DEFAULT,
        "Create from condition, if- and else"
    )
]
# PORT: if.c get_if
const get_if = nothing
# PORT: if.c rc_if
const rc_if = nothing
# PORT: if.c if_termnames
const if_termnames = [NAME_condition, NAME_then, NAME_else]
# PORT: if.c if_decls
const if_decls = @ClassDecl(var_if, send_if, get_if, rc_if, 3, if_termnames)

# PORT: if.c makeClassIf
@pce function makeClassIf(class::Class)::status
    return declareClass(class, if_decls)
end
