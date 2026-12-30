# UPSTREAM: swipl-devel packages/xpce/src/adt/bool.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class bool: the two objects @on and @off.

# PORT: bool.c initialiseBool
@pce function initialiseBool(b::BoolObj)::status
    return errorPce(classOfObject(b), NAME_cannotCreateInstances)
end

# PORT: bool.c unlinkBool
@pce function unlinkBool(b::BoolObj)::status
    return FAIL                                 # should not happen!
end

# PORT: bool.c getConvertBool
@pce function getConvertBool(class::Class, obj::PceAny)::Union{Nothing, BoolObj}
    return toBool(obj)
end

# PORT: bool.c getNegateBool
@pce function getNegateBool(b::BoolObj)::BoolObj
    return b == ON ? OFF : ON
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: bool.c var_bool
const var_bool = nothing

# PORT: bool.c send_bool
const send_bool = senddecl[
    SM(NAME_initialise, 0, nothing, initialiseBool,
        DEFAULT, "Create bool (cannot be created)"),
    SM(NAME_unlink, 0, nothing, unlinkBool,
        DEFAULT, "Destroy boolean (cannot be done)")
]

# PORT: bool.c get_bool
const get_bool = getdecl[
    GM(NAME_convert, 1, "bool", "any", getConvertBool,
        DEFAULT, "Converts true, false and integer"),
    GM(NAME_negate, 0, "bool", nothing, getNegateBool,
        NAME_calculate, "Maps @on <-> @off")
]

# PORT: bool.c rc_bool
const rc_bool = nothing

# PORT: bool.c bool_termnames
const bool_termnames = Name[NAME_self]

# PORT: bool.c bool_decls
const bool_decls = @ClassDecl var_bool send_bool get_bool rc_bool 1 bool_termnames

# PORT: bool.c makeClassBool
@pce function makeClassBool(class::Class)::status
    on::BoolObj, off::BoolObj = ON, OFF
    declareClass(class, bool_decls)

    saveStyleClass(class, NAME_external)
    cloneStyleClass(class, NAME_none)

    on.class = off.class = class
    createdObject(on, NAME_new)
    createdObject(off, NAME_new)
    newAssoc(NAME_on, on)
    newAssoc(NAME_off, off)

    on.name = off.name = NIL
    on.summary = off.summary = NIL
    @assign on name NAME_on
    @assign off name NAME_off
    @assign on summary staticCtoString("Boolean true")
    @assign off summary staticCtoString("Boolean false")

    return SUCCEED
end
