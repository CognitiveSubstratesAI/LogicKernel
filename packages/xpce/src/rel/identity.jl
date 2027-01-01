# UPSTREAM: swipl-devel packages/xpce/src/rel/identity.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: identity.c initialiseIdentity
@pce function initialiseIdentity(id::Identity, from::Name, to::Name)::status
    @assign id from from
    @assign id to isDefault(to) ? from : to

    return SUCCEED
end

# PORT: identity.c createIdentity
@pce function createIdentity(id::Identity, from::PceAny, to::PceAny)::status
    (isNil(from) || isNil(to)) && return SUCCEED

    return forwardsIdentity(id, from, to)
end

# PORT: identity.c forwardsIdentity
@pce function forwardsIdentity(id::Identity, from::PceAny, to::PceAny)::status
    value = getPCE(from, id.from)
    value === nothing && return FAIL
    rval = sendPCE(to, id.to, value)
    isObject(value) && doneObject(value)

    return rval
end

# PORT: identity.c backwardsIdentity
@pce function backwardsIdentity(id::Identity, from::PceAny, to::PceAny)::status
    value = getPCE(to, id.to)
    value === nothing && return FAIL
    rval = sendPCE(from, id.from, value)
    isObject(value) && doneObject(value)

    return rval
end

# ── class identity ──────────────────────────────────────────────────────────────────

# PORT: identity.c T_create as T_create_identity
const T_create_identity = ["from=object*", "to=object*"]
# PORT: identity.c T_fromAobject_toAobject as T_fromAobject_toAobject_identity
const T_fromAobject_toAobject_identity = ["from=object", "to=object"]
# PORT: identity.c T_initialise as T_initialise_identity
const T_initialise_identity = ["selector1=name", "selector2=[name]"]
# PORT: identity.c var_identity
const var_identity = vardecl[
    IV(NAME_from, "selector1=name", IV_BOTH, NAME_selector, "Attribute at the `From' side"),
    IV(NAME_to, "selector2=name", IV_BOTH, NAME_selector, "Attribute at the `To' side")
]
# PORT: identity.c send_identity
const send_identity = senddecl[
    SM(
        NAME_backwards,
        2,
        T_fromAobject_toAobject_identity,
        backwardsIdentity,
        DEFAULT,
        "Update after `from' object has changed"
    ),
    SM(
        NAME_create,
        2,
        T_create_identity,
        createIdentity,
        DEFAULT,
        "Update after instantiation"
    ),
    SM(
        NAME_forwards,
        2,
        T_fromAobject_toAobject_identity,
        forwardsIdentity,
        DEFAULT,
        "Update after `to' object has changed"
    ),
    SM(
        NAME_initialise,
        2,
        T_initialise_identity,
        initialiseIdentity,
        DEFAULT,
        "Create from attribute names"
    )
]
# PORT: identity.c get_identity
const get_identity = nothing
# PORT: identity.c rc_identity
const rc_identity = nothing
# PORT: identity.c identity_termnames
const identity_termnames = [NAME_from, NAME_to]
# PORT: identity.c identity_decls
const identity_decls = @ClassDecl(
    var_identity, send_identity, get_identity, rc_identity, 2, identity_termnames
)

# PORT: identity.c makeClassIdentity
@pce function makeClassIdentity(class::Class)::status
    return declareClass(class, identity_decls)
end
