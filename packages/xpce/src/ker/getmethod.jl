# UPSTREAM: swipl-devel packages/xpce/src/ker/getmethod.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class get_method: a method that returns a value of its `return_type`.

# PORT: getmethod.c createGetMethod
@pce function createGetMethod(
    name::Name, rtype::PceType, types::PceVector, doc::StringObj, action::GetFunc
)::GetMethod
    m = GetMethod(alloc(structsize(GetMethod)))

    initHeaderObj(m, GD.ClassGetMethod)
    m.return_type = NIL
    @assign m return_type rtype
    createMethod(PceMethod(m), name, types, doc, action)

    return m
end

# PORT: getmethod.c initialiseGetMethod
@pce function initialiseGetMethod(
    m::GetMethod,
    name::Name,
    rtype::PceType,
    types::PceVector,
    msg::PceFunction,
    doc::StringObj,
    loc::SourceLocation,
    group::Name
)::status
    if isDefault(rtype)
        rtype = GD.TypeUnchecked
    end

    @TRY initialiseMethod(PceMethod(m), name, types, Code(msg), doc, loc, group)
    @assign m return_type rtype

    return SUCCEED
end

# ── class declaration ───────────────────────────────────────────────────────────────────

# PORT: getmethod.c T_initialise as T_initialise_getmethod
const T_initialise_getmethod = String[
    "name=name",
    "return=[type]",
    "types=[vector]",
    "implementation=function|host_method",
    "summary=[string]*",
    "source=[source_location]*",
    "group=[name]*"
]

# PORT: getmethod.c T_get as T_get_getmethod
const T_get_getmethod = String["receiver=object", "argument=unchecked ..."]

# PORT: getmethod.c var_getMethod
const var_getMethod = vardecl[IV(
    NAME_returnType, "type", IV_GET, NAME_type, "Type of value returned"
)]

# PORT: getmethod.c send_getMethod
const send_getMethod = senddecl[SM(
    NAME_initialise,
    7,
    T_initialise_getmethod,
    initialiseGetMethod,
    DEFAULT,
    "->selector, return_type, types, msg, doc, location"
)]

# PORT: getmethod.c get_getMethod
const get_getMethod = getdecl[GM(
    NAME_get,
    2,
    "value=unchecked",
    T_get_getmethod,
    @later(getGetGetMethod),
    NAME_execute,
    "Invoke get-method"
)]

# PORT: getmethod.c rc_getMethod
const rc_getMethod = nothing

# PORT: getmethod.c getMethod_termnames
const getMethod_termnames = Name[NAME_name, NAME_returnType, NAME_types, NAME_summary]

# PORT: getmethod.c getMethod_decls
const getMethod_decls = ClassDecl(
    var_getMethod, send_getMethod, get_getMethod, rc_getMethod, 4, getMethod_termnames
)

# PORT: getmethod.c makeClassGetMethod
@pce function makeClassGetMethod(class::Class)::status
    return declareClass(class, getMethod_decls)
end
