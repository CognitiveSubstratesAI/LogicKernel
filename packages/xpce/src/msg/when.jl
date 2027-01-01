# UPSTREAM: swipl-devel packages/xpce/src/msg/when.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# C declares the branches `Function`; their type is any|function, so that they may be numbers.
# PORT: when.c initialiseWhen
@pce function initialiseWhen(
    w::When, cond::Code, when_true::PceAny, when_false::PceAny
)::status
    initialiseFunction(w)

    @assign w condition cond
    @assign w then_branch when_true
    @assign w else_branch when_false

    return SUCCEED
end

# PORT: when.c getExecuteWhen
@pce function getExecuteWhen(w::When)::PceAny
    if executeCode(w.condition)
        return expandCodeArgument(w.then_branch)
    else
        return expandCodeArgument(w.else_branch)
    end
end

# ── class when ──────────────────────────────────────────────────────────────────────

# PORT: when.c T_initialise as T_initialise_when
const T_initialise_when = ["condition=code", "then=any|function", "else=any|function"]
# PORT: when.c var_when
const var_when = vardecl[
    IV(NAME_condition, "code", IV_BOTH, NAME_statement, "Condition to be tested"),
    IV(NAME_then, "any|function", IV_BOTH, NAME_statement, "Executed if condition is true"),
    IV(
        NAME_else, "any|function", IV_BOTH, NAME_statement, "Executed if condition is false"
    )
]
# PORT: when.c send_when
const send_when = senddecl[
    SM(
        NAME_initialise,
        3,
        T_initialise_when,
        initialiseWhen,
        DEFAULT,
        "Create from condition, when- and else"
    ),
    SM(NAME_unlink, 0, nothing, succeedObject, DEFAULT, "temp; just to trap")
]
# PORT: when.c get_when
const get_when = getdecl[
    GM(
    NAME_Execute,
    0,
    "unchecked",
    nothing,
    getExecuteWhen,
    DEFAULT,
    "Test condition and evaluate <-then or <-else"
),
]
# PORT: when.c rc_when
const rc_when = nothing
# PORT: when.c when_termnames
const when_termnames = [NAME_condition, NAME_then, NAME_else]
# PORT: when.c when_decls
const when_decls = @ClassDecl(var_when, send_when, get_when, rc_when, 3, when_termnames)

# PORT: when.c makeClassWhen
@pce function makeClassWhen(class::Class)::status
    return declareClass(class, when_decls)
end
