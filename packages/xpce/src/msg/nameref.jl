# UPSTREAM: swipl-devel packages/xpce/src/msg/nameref.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: nameref.c assoc as Assoc
@NewClass struct Assoc
    ABSTRACT_CODE
    reference::Name                             # reference of the object
    object::PceAny                              # Object to reference
end

# PORT: nameref.c initialiseAssoc
@pce function initialiseAssoc(a::Assoc, name::Name, object::PceAny)::status
    initialiseCode(a)

    @assign a reference name
    @assign a object object

    return SUCCEED
end

# PORT: nameref.c ExecuteAssoc
@pce function ExecuteAssoc(a::Assoc)::status
    return nameReferenceObject(a.object, a.reference)
end

# ── class assoc ─────────────────────────────────────────────────────────────────────

# PORT: nameref.c T_initialise as T_initialise_nameref
const T_initialise_nameref = ["reference=name", "object=object|function"]
# PORT: nameref.c var_assoc
const var_assoc = vardecl[
    IV(NAME_reference, "name", IV_BOTH, NAME_reference, "Reference to give to the object"),
    IV(
        NAME_object,
        "object|function",
        IV_BOTH,
        NAME_reference,
        "Object to assign reference"
    )
]
# PORT: nameref.c send_assoc
const send_assoc = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteAssoc, DEFAULT, "Assign the reference"),
    SM(
        NAME_initialise,
        2,
        T_initialise_nameref,
        initialiseAssoc,
        DEFAULT,
        "Create from reference and object"
    )
]
# PORT: nameref.c get_assoc
const get_assoc = nothing
# PORT: nameref.c rc_assoc
const rc_assoc = nothing
# PORT: nameref.c assoc_termnames
const assoc_termnames = [NAME_reference, NAME_object]
# PORT: nameref.c assoc_decls
const assoc_decls = @ClassDecl(
    var_assoc, send_assoc, get_assoc, rc_assoc, 2, assoc_termnames
)

# PORT: nameref.c makeClassAssoc
@pce function makeClassAssoc(class::Class)::status
    return declareClass(class, assoc_decls)
end
