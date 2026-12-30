# UPSTREAM: swipl-devel packages/xpce/src/adt/sheet.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class sheet: a chain of attributes, name to value.

# PORT: sheet.c initialiseSheet
@pce function initialiseSheet(sh::Sheet, argc::Int, argv::AbstractVector{PceAny})::status
    @assign sh attributes newObjectv(GD.ClassChain, argc, argv)

    return SUCCEED
end

# PORT: sheet.c getCopySheet
@pce function getCopySheet(sh::Sheet)::Sheet
    if notNil(sh)
        copy::Sheet = answerObjectv(classOfObject(sh), 0, PceAny[])

        @assign copy attributes getCopyChain(sh.attributes)

        return copy
    else
        return sh
    end
end

# PORT: sheet.c isAttributeSheet
@pce function isAttributeSheet(sh::Sheet, name::PceAny)::status
    @for_cell cell sh.attributes begin
        att::Attribute = cell.value

        if EQ(att.name, name)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: sheet.c getMemberSheet
@pce function getMemberSheet(sh::Sheet, name::PceAny)::Union{Nothing, Attribute}
    @for_cell cell sh.attributes begin
        att::Attribute = cell.value

        if att.name == name
            return att
        end
    end

    return nothing
end

# PORT: sheet.c deleteSheet
@pce function deleteSheet(sh::Sheet, name::PceAny)::status
    @for_cell cell sh.attributes begin
        att::Attribute = cell.value

        if EQ(att.name, name)
            deleteCellChain(sh.attributes, cell)
            return SUCCEED
        end
    end
    return FAIL
end

# PORT: sheet.c getAttributeNamesSheet
@pce function getAttributeNamesSheet(sh::Sheet)::Chain
    chain::Chain = answerObject(GD.ClassChain)

    @for_cell cell sh.attributes begin
        att::Attribute = cell.value
        appendChain(chain, att.name)
    end

    return chain
end

# PORT: sheet.c getValueSheet
@pce function getValueSheet(sh::Sheet, name::PceAny)::PceAny
    @for_cell cell sh.attributes begin
        att::Attribute = cell.value

        if EQ(att.name, name)
            return att.value
        end
    end

    return nothing
end

# PORT: sheet.c valueSheet
@pce function valueSheet(sh::Sheet, name::PceAny, value::PceAny)::status
    @for_cell cell sh.attributes begin
        a::Attribute = cell.value

        if EQ(a.name, name)
            @assign a value value
            return SUCCEED
        end
    end

    return appendChain(sh.attributes, newObject(GD.ClassAttribute, name, value))
end

# PORT: sheet.c getCatchAllSheet
@pce function getCatchAllSheet(sh::Sheet, name::Name)::PceAny
    rval = getValueSheet(sh, name)

    if rval === nothing
        errorPce(sh, NAME_noBehaviour, CtoName("<-"), name)
    end

    return rval
end

# PORT: sheet.c catchAllSheet
@pce function catchAllSheet(sh::Sheet, name::Name, value::PceAny)::status
    return valueSheet(sh, name, value)
end

# PORT: sheet.c appendSheet
@pce function appendSheet(sh::Sheet, att::Attribute)::status
    @for_cell cell sh.attributes begin
        a::Attribute = cell.value

        if EQ(a.name, att.name)
            @assign a value att.value
            return SUCCEED
        end
    end

    appendChain(sh.attributes, att)
    return SUCCEED
end

# PORT: sheet.c getAritySheet
@pce function getAritySheet(sh::Sheet)::PceInt
    return getSizeChain(sh.attributes)
end

# PORT: sheet.c getArgSheet
@pce function getArgSheet(sh::Sheet, arg::PceInt)::PceAny
    return getNth1Chain(sh.attributes, arg)
end

# PORT: sheet.c forAllSheet
@pce function forAllSheet(sh::Sheet, msg::Code)::status
    @for_cell cell sh.attributes begin
        @TRY forwardCode(msg, cell.value)
    end

    return SUCCEED
end

# PORT: sheet.c forSomeSheet
@pce function forSomeSheet(sh::Sheet, msg::Code)::status
    @for_cell cell sh.attributes begin
        forwardCode(msg, cell.value)
    end

    return SUCCEED
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: sheet.c T_value as T_value_sheet
const T_value_sheet = String["key=any", "value=any"]

# PORT: sheet.c T_catchAll as T_catchAll_sheet
const T_catchAll_sheet = String["key=name", "value=any"]

# PORT: sheet.c var_sheet
const var_sheet = vardecl[
    IV(NAME_members, "chain", IV_GET,
    NAME_storage, "Attributes of the sheet")
]

# PORT: sheet.c send_sheet
const send_sheet = senddecl[
    SM(NAME_initialise, 1, "member=attribute ...", initialiseSheet,
        DEFAULT, "Create sheet from attributes"),
    SM(NAME_append, 1, "attribute", appendSheet,
        NAME_attributes, "Append attribute"),
    SM(NAME_delete, 1, "name=any", deleteSheet,
        NAME_attributes, "Delete named attribute"),
    SM(NAME_forAll, 1, "action=code", forAllSheet,
        NAME_iterate, "Run code on all attributes (demand acceptance)"),
    SM(NAME_forSome, 1, "action=code", forSomeSheet,
        NAME_iterate, "Run code on all attributes"),
    SM(NAME_isAttribute, 1, "name=any", isAttributeSheet,
        NAME_meta, "Test if object is name of an attribute"),
    SM(NAME_catchAll, 2, T_catchAll_sheet, catchAllSheet,
        NAME_value, "Set attribute named selector"),
    SM(NAME_value, 2, T_value_sheet, valueSheet,
        NAME_value, "Set named attribute to value")
]

# PORT: sheet.c get_sheet
const get_sheet = getdecl[
    GM(NAME_Arg, 1, "attribute", "int", getArgSheet,
        DEFAULT, "Nth-1 argument of term"),
    GM(NAME_Arity, 0, "int", nothing, getAritySheet,
        DEFAULT, "Arity of term"),
    GM(NAME_attributeNames, 0, "chain", nothing, getAttributeNamesSheet,
        NAME_meta, "New chain with attribute names"),
    GM(NAME_member, 1, "attribute", "key=any", getMemberSheet,
        NAME_meta, "Attribute object with name"),
    GM(NAME_catchAll, 1, "value=any", "key=name", getCatchAllSheet,
        NAME_value, "Get value associated with selector"),
    GM(NAME_value, 1, "any", "any", getValueSheet,
        NAME_value, "Get value associated with name")
]

# PORT: sheet.c rc_sheet
const rc_sheet = nothing

# PORT: sheet.c sheet_decls
const sheet_decls = @ClassDecl var_sheet send_sheet get_sheet rc_sheet ARGC_UNKNOWN nothing

# PORT: sheet.c makeClassSheet
@pce function makeClassSheet(class::Class)::status
    return declareClass(class, sheet_decls)
end
