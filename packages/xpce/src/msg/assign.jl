# UPSTREAM: swipl-devel packages/xpce/src/msg/assign.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: assign.c initialiseAssignment
@pce function initialiseAssignment(
    b::Assignment, var::Var, value::PceAny, scope::Name
)::status
    initialiseCode(b)

    isDefault(scope) && (scope = NAME_local)

    @assign b var var
    @assign b value value
    @assign b scope scope

    return SUCCEED
end

# PORT: assign.c ExecuteAssignment
@pce function ExecuteAssignment(b::Assignment)::status
    val = expandCodeArgument(b.value)
    val === nothing && return FAIL
    return assignVar(b.var, val, b.scope)
end

# ── class := ────────────────────────────────────────────────────────────────────────

# PORT: assign.c T_initialise as T_initialise_assign
const T_initialise_assign = [
    "variable=var", "value=any|function", "scope=[{local,outer,global}]"
]
# PORT: assign.c var_assign
const var_assign = vardecl[
    IV(NAME_var, "var", IV_BOTH, NAME_storage, "Variable to be bound"),
    IV(
        NAME_value, "any|function", IV_BOTH, NAME_storage, "Value to give to the assignment"
    ),
    IV(NAME_scope, "{local,outer,global}", IV_BOTH, NAME_scope, "Scope of assignment")
]
# PORT: assign.c send_assign
const send_assign = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteAssignment, DEFAULT, "Bind the variable"),
    SM(
        NAME_initialise,
        3,
        T_initialise_assign,
        initialiseAssignment,
        DEFAULT,
        "Create assignment from var and value"
    )
]
# PORT: assign.c get_assign
const get_assign = nothing
# PORT: assign.c rc_assign
const rc_assign = nothing
# PORT: assign.c assign_termnames
const assign_termnames = [NAME_var, NAME_value, NAME_scope]
# PORT: assign.c assign_decls
const assign_decls = @ClassDecl(
    var_assign, send_assign, get_assign, rc_assign, 3, assign_termnames
)

# PORT: assign.c makeClassAssign
@pce function makeClassAssign(class::Class)::status
    return declareClass(class, assign_decls)
end
