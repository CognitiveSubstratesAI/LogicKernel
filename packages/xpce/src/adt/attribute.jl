# UPSTREAM: swipl-devel packages/xpce/src/adt/attribute.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class attribute: a name with a value, the element of a sheet.

# PORT: attribute.c initialiseAttribute
@pce function initialiseAttribute(att::Attribute, name::PceAny, value::PceAny)::status
    initialiseProgramObject(att)

    @assign att name name
    @assign att value value

    return SUCCEED
end

# PORT: attribute.c getConvertAttribute
@pce function getConvertAttribute(class::Class, name::PceAny)::Attribute
    return answerObject(GD.ClassAttribute, name, NIL)
end

# PORT: attribute.c sendAttribute
@pce function sendAttribute(att::Attribute, rec::PceAny, value::PceAny)::status
    @assign att value value

    return SUCCEED
end

# PORT: attribute.c getAttribute
@pce function getAttribute(att::Attribute, rec::PceAny)::PceAny
    return att.value
end

#		 *******************************
#		 *            TRACING          *
#		 *******************************

# PORT: attribute.c getArgumentTypeAttribute
@pce function getArgumentTypeAttribute(att::Attribute, n::PceInt)::Union{Nothing, PceType}
    if isDefault(n) || n == ONE
        return GD.TypeAny
    end

    return nothing
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: attribute.c T_send as T_send_attribute
const T_send_attribute = String["context=object", "value=any"]

# PORT: attribute.c T_initialise as T_initialise_attribute
const T_initialise_attribute = String["name=any", "value=any"]

# PORT: attribute.c var_attribute
const var_attribute = vardecl[
    IV(NAME_name, "any", IV_BOTH,
        NAME_storage, "Name of the attribute"),
    IV(NAME_value, "any", IV_BOTH,
        NAME_storage, "Value of the attribute")
]

# PORT: attribute.c send_attribute
const send_attribute = senddecl[
    SM(NAME_initialise, 2, T_initialise_attribute, initialiseAttribute,
        DEFAULT, "Create attribute from name and value"),
    SM(NAME_send, 2, T_send_attribute, sendAttribute,
        NAME_execute, "Invoke (write) object-attribute")
]

# PORT: attribute.c get_attribute
const get_attribute = getdecl[
    GM(NAME_convert, 1, "attribute", "any", getConvertAttribute,
        DEFAULT, "Converts name to attribute(name, @nil)"),
    GM(NAME_get, 1, "any", "object", getAttribute,
        NAME_execute, "Invoke (read) object-attribute"),
    GM(NAME_argumentType, 1, "type", "index=[int]", getArgumentTypeAttribute,
        NAME_meta, "Type of n-th1 argument")
]

# PORT: attribute.c rc_attribute
const rc_attribute = nothing

# PORT: attribute.c attribute_termnames
const attribute_termnames = Name[NAME_name, NAME_value]

# PORT: attribute.c attribute_decls
const attribute_decls = @ClassDecl var_attribute send_attribute get_attribute rc_attribute 2 attribute_termnames

# PORT: attribute.c makeClassAttribute
@pce function makeClassAttribute(class::Class)::status
    declareClass(class, attribute_decls)

    return SUCCEED
end
