# UPSTREAM: swipl-devel packages/xpce/src/msg/while.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: while.c initialiseWhile
@pce function initialiseWhile(w::While, cond::Code, body::Code)::status
    initialiseCode(w)

    isDefault(body) && (body = NIL)

    @assign w condition cond
    @assign w body body

    return SUCCEED
end

# PORT: while.c ExecuteWhile
@pce function ExecuteWhile(w::While)::status
    while executeCode(w.condition)
        if notNil(w.body)
            @TRY executeCode(w.body)
        end
    end

    return SUCCEED
end

# ── class while ─────────────────────────────────────────────────────────────────────

# PORT: while.c T_initialise as T_initialise_while
const T_initialise_while = ["condition=code", "statement=[code]*"]
# PORT: while.c var_while
const var_while = vardecl[
    IV(NAME_condition, "code", IV_BOTH, NAME_statement, "Condition to be tested"),
    IV(NAME_body, "code*", IV_BOTH, NAME_statement, "Statement to execute")
]
# PORT: while.c send_while
const send_while = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteWhile, DEFAULT, "Execute body until test fails"),
    SM(
        NAME_initialise,
        2,
        T_initialise_while,
        initialiseWhile,
        DEFAULT,
        "Create from condition and statement"
    )
]
# PORT: while.c get_while
const get_while = nothing
# PORT: while.c rc_while
const rc_while = nothing
# PORT: while.c while_termnames
const while_termnames = [NAME_condition, NAME_body]
# PORT: while.c while_decls
const while_decls = @ClassDecl(
    var_while, send_while, get_while, rc_while, 2, while_termnames
)

# PORT: while.c makeClassWhile
@pce function makeClassWhile(class::Class)::status
    return declareClass(class, while_decls)
end
