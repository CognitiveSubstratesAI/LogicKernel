# UPSTREAM: swipl-devel packages/xpce/src/msg/binding.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: binding.c initialiseBinding
@pce function initialiseBinding(att::Binding, name::PceAny, value::PceAny)::status
    @assign att name name
    @assign att value value

    setFlag(att, F_ISBINDING)

    return SUCCEED
end

# ── class binding ───────────────────────────────────────────────────────────────────

# PORT: binding.c T_initialise as T_initialise_binding
const T_initialise_binding = ["name=name", "value=any|function"]
# PORT: binding.c locals_binding
const locals_binding = vardecl[
    IV(NAME_name, "name", IV_BOTH, NAME_argument, "Name of the binding"),
    IV(NAME_value, "any|function", IV_BOTH, NAME_value, "Value of the binding")
]
# PORT: binding.c send_binding
const send_binding = senddecl[
    SM(
    NAME_initialise,
    2,
    T_initialise_binding,
    initialiseBinding,
    DEFAULT,
    "Create binding from name and value"
),
]
# PORT: binding.c get_binding
const get_binding = nothing
# PORT: binding.c rc_binding
const rc_binding = nothing
# PORT: binding.c binding_termnames
const binding_termnames = [NAME_name, NAME_value]
# PORT: binding.c binding_decls
const binding_decls = @ClassDecl(
    locals_binding, send_binding, get_binding, rc_binding, 2, binding_termnames
)

# PORT: binding.c makeClassBinding
@pce function makeClassBinding(class::Class)::status
    return declareClass(class, binding_decls)
end
