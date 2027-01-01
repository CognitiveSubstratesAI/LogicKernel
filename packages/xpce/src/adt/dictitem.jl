# UPSTREAM: swipl-devel packages/xpce/src/adt/dictitem.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class dict_item: a member of a dict, shown by a list_browser.

# PORT: dictitem.c initialiseDictItem
@pce function initialiseDictItem(
    di::DictItem, key::PceAny, lbl::CharArray, obj::PceAny, style::Name
)::status
    if instanceOfObject(key, GD.ClassCharArray) && !isName(key)
        key = toName(key)
    end

    @assign di key key
    @assign di label lbl
    @assign di index ZERO
    @assign di object (isDefault(obj) ? NIL : obj)
    @assign di dict NIL
    @assign di style style

    return SUCCEED
end

# PORT: dictitem.c unlinkDictItem
@pce function unlinkDictItem(di::DictItem)::status
    if notNil(di.dict)
        return deleteDict(di.dict, di)
    end

    return SUCCEED
end

# PORT: dictitem.c getConvertDictItem
@pce function getConvertDictItem(class::Class, key::PceAny)::Union{Nothing, DictItem}
    return newObject(GD.ClassDictItem, key)
end

# PORT: dictitem.c labelDictItem
@pce function labelDictItem(di::DictItem, str::CharArray)::status
    @assign di label str

    if notNil(di.dict) && notNil(di.dict.browser)
        sendPCE(di.dict.browser, NAME_ChangeItem, di)
    end

    return SUCCEED
end

# PORT: dictitem.c getLabelDictItem
@pce function getLabelDictItem(di::DictItem)::Union{Nothing, CharArray}
    if isDefault(di.label)
        if instanceOfObject(di.key, GD.ClassCharArray)
            return di.key
        elseif isInteger(di.key)                       # not an object!
            s = PceString()

            toStringPCE(di.key, s)

            return StringToString(s)
        else
            return qadGetv(di.key, NAME_printName, 0, PceAny[])
        end
    else
        return di.label
    end
end

# PORT: dictitem.c textLabel
"""
The text of a label without the markup if the label is a markup. Searching and sorting a dict use this, so they ignore the
markup. If the result differs from `label`, it is a new string.
"""
@pce function textLabel(label::Union{Nothing, CharArray})::Union{Nothing, CharArray}
    if label !== nothing && instanceOfObject(label, GD.ClassMarkup)
        text = getPCE(label, NAME_text)

        if text !== nothing
            return text
        end
    end

    return label
end

# PORT: dictitem.c getTextLabelDictItem
@pce function getTextLabelDictItem(di::DictItem)::Union{Nothing, CharArray}
    return textLabel(getLabelDictItem(di))
end

# PORT: dictitem.c keyDictItem
@pce function keyDictItem(di::DictItem, key::PceAny)::status
    if notNil(di.dict) && notNil(di.dict.table)
        deleteHashTable(di.dict.table, di.key)
        @assign di key key
        appendHashTable(di.dict.table, di.key, di)
    else
        @assign di key key
    end

    if notNil(di.dict) && notNil(di.dict.browser) && isDefault(di.label)
        sendPCE(di.dict.browser, NAME_ChangeItem, di)
    end

    return SUCCEED
end

# PORT: dictitem.c styleDictItem
@pce function styleDictItem(di::DictItem, style::Name)::status
    @assign di style style

    if notNil(di.dict) && notNil(di.dict.browser)
        sendPCE(di.dict.browser, NAME_ChangeItem, di)
    end

    return SUCCEED
end

# PORT: dictitem.c dictDictItem
@pce function dictDictItem(di::DictItem, d::PceDict)::status
    addCodeReference(di)
    if notNil(di.dict)
        deleteDict(di.dict, di)
    end
    rval = appendDict(d, di)
    delCodeReference(di)

    return rval
end

# PORT: dictitem.c getImageDictItem
@pce function getImageDictItem(di::DictItem)::PceAny
    d = di.dict

    if notNil(d)
        browser = d.browser
        if notNil(browser)
            return browser
        end
    end

    return nothing
end

# PORT: dictitem.c getPositionDictItem
@pce function getPositionDictItem(di::DictItem)::Union{Nothing, Point}
    image = getImageDictItem(di)

    if image !== nothing
        lb::ListBrowser = image
        index = valInt(di.index) * BROWSER_LINE_WIDTH
        xp, yp, wp, hp, bp = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)

        if get_character_box_textimage(lb.text_image, index, xp, yp, wp, hp, bp)
            x = xp[] + valInt(lb.text_image.area.x)
            y = yp[] + valInt(lb.text_image.area.y)

            return answerObject(GD.ClassPoint, toInt(x), toInt(y))
        end
    end

    return nothing
end

# ── VISUAL ───────────────────────────────────────────────────────────────────────────────────────

# PORT: dictitem.c getContainedInDictItem
@pce function getContainedInDictItem(di::DictItem)::PceAny
    d = di.dict

    if notNil(d)
        return di.dict
    end

    return nothing
end

# ── CLASS DECLARATION ─────────────────────────────────────────────────────────────────────────────

# PORT: dictitem.c T_initialise as T_initialise_dictitem
const T_initialise_dictitem = String[
    "key=any",
    "label=[char_array]",
    "object=[any]*",
    "style=[name]"
]

# PORT: dictitem.c var_dictItem
const var_dictItem = vardecl[
    SV(
        NAME_key, "any", IV_GET|IV_STORE, keyDictItem,
        NAME_value, "Key used to index from dict"
    ),
    SV(
        NAME_label, "[char_array]", IV_NONE|IV_STORE, labelDictItem,
        NAME_appearance, "Label used to display in browser"
    ),
    IV(NAME_object, "any", IV_BOTH, NAME_delegate, "Associated data"),
    SV(
        NAME_style, "[name]", IV_GET|IV_STORE, styleDictItem,
        NAME_appearance, "Display style for item"
    ),
    IV(NAME_index, "int", IV_GET, NAME_order, "Index in dict (0-based)"),
    SV(
        NAME_dict, "dict*", IV_GET|IV_STORE, dictDictItem,
        NAME_organisation, "Dict holding me"
    )
]

# PORT: dictitem.c send_dictItem
const send_dictItem = senddecl[
    SM(
        NAME_initialise, 4, T_initialise_dictitem, initialiseDictItem,
        DEFAULT, "Create from key, label, object and style"
    ),
    SM(NAME_unlink, 0, nothing, unlinkDictItem, DEFAULT, "Delete from dict")
]

# PORT: dictitem.c get_dictItem
const get_dictItem = getdecl[
    GM(
        NAME_containedIn, 0, "dict", nothing, getContainedInDictItem,
        DEFAULT, "dict object I'm contained in"
    ),
    GM(
        NAME_convert, 1, "dict_item", "any", getConvertDictItem,
        DEFAULT, "Convert <-key to dict_item"
    ),
    GM(
        NAME_label, 0, "char_array", nothing, getLabelDictItem,
        DEFAULT, "<-label<-print_name or <-key if <-label == @default"
    ),
    GM(
        NAME_printName, 0, "char_array", nothing, getLabelDictItem,
        DEFAULT, "Same as <-label"
    ),
    GM(
        NAME_position, 0, "point", nothing, getPositionDictItem,
        NAME_area, "Position in coordinate-system of list_browser"
    ),
    GM(
        NAME_image, 0, "list_browser", nothing, getImageDictItem,
        NAME_popup, "<-browser of the <-dict (for popup menu's)"
    )
]

# PORT: dictitem.c rc_dictItem
const rc_dictItem = nothing

# PORT: dictitem.c dictItem_termnames
const dictItem_termnames = Name[NAME_key, NAME_label, NAME_object]

# PORT: dictitem.c dictItem_decls
const dictItem_decls = ClassDecl(
    var_dictItem, send_dictItem, get_dictItem, rc_dictItem, 3, dictItem_termnames
)

# PORT: dictitem.c makeClassDictItem
@pce function makeClassDictItem(class::Class)::status
    declareClass(class, dictItem_decls)
    delegateClass(class, NAME_object)
    saveStyleVariableClass(class, NAME_dict, NAME_nil)
    cloneStyleVariableClass(class, NAME_dict, NAME_nil)

    return SUCCEED
end
