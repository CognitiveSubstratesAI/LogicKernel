# UPSTREAM: swipl-devel packages/xpce/src/ker/behaviour.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class behaviour, the common part of methods and variables: a name (selector) and the class or object it belongs to.

# PORT: behaviour.c initialiseBehaviour
@pce function initialiseBehaviour(b::Behaviour, name::Name, ctx::PceAny)::status
    initialiseProgramObject(b)

    if isDefault(ctx)
        ctx = NIL
    end

    @assign b name name
    @assign b context ctx

    return SUCCEED
end

# ── class declaration ───────────────────────────────────────────────────────────────────

# PORT: behaviour.c T_initialise as T_initialise_behaviour
const T_initialise_behaviour = String["name=name", "context=[class|object*]"]

# PORT: behaviour.c var_behaviour
const var_behaviour = vardecl[
    IV(NAME_name, "name", IV_GET, NAME_name, "Selector of this behaviour"),
    IV(
        NAME_context,
        "class|object*",
        IV_GET,
        NAME_whole,
        "Definition context of this method"
    )
]

# PORT: behaviour.c send_behaviour
const send_behaviour = senddecl[SM(
    NAME_initialise,
    2,
    T_initialise_behaviour,
    initialiseBehaviour,
    DEFAULT,
    "Create from <-name and <-context"
)]

# PORT: behaviour.c get_behaviour
const get_behaviour = nothing

# PORT: behaviour.c rc_behaviour
const rc_behaviour = nothing

# PORT: behaviour.c behaviour_termnames
const behaviour_termnames = Name[NAME_name, NAME_context]

# PORT: behaviour.c behaviour_decls
const behaviour_decls = ClassDecl(
    var_behaviour, send_behaviour, get_behaviour, rc_behaviour, 2, behaviour_termnames
)

# PORT: behaviour.c makeClassBehaviour
@pce function makeClassBehaviour(class::Class)::status
    declareClass(class, behaviour_decls)
    cloneStyleVariableClass(class, NAME_context, NAME_reference)

    return SUCCEED
end
