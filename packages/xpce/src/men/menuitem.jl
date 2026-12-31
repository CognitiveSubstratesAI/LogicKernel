# UPSTREAM: swipl-devel packages/xpce/src/men/menuitem.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: menuitem.c initialiseMenuItem
@pce function initialiseMenuItem(
    m::MenuItem, value::PceAny, msg::Message, label::PceAny, eg::BoolObj, cond::Code,
    acc::Name, mnemonic::Name
)::status
    isDefault(eg) && (eg = OFF)
    if isDefault(label)
        label = getPCE(m, NAME_defaultLabel, value)
        label === nothing && return errorPce(m, NAME_noDefaultLabel, value)
    end
    isDefault(cond) && (cond = Code(NIL))

    @assign m value value
    @assign m message msg
    @assign m label label
    @assign m font DEFAULT
    @assign m colour DEFAULT
    @assign m selected OFF
    @assign m active ON
    @assign m condition cond
    @assign m end_group eg
    @assign m accelerator acc
    @assign m mnemonic (isDefault(mnemonic) ? mnemonic : normaliseAccelerator(mnemonic))
    @assign m mnemonic_fixed (isDefault(mnemonic) ? OFF : ON)

    return labelMenuItem(m, label)
end

# ->mnemonic: the letter that is underlined in the label and selects the item from the keyboard,
# Alt-<letter> or just the letter in an open popup.  As dialog_item ->accelerator: a letter (`s`
# or `\es`) or @nil fixes it, @default has it assigned by `menu ->assign_accelerators`.
# ->accelerator is the shortcut shown at the right, such as Ctrl-S.

# PORT: menuitem.c mnemonicMenuItem
@pce function mnemonicMenuItem(mi::MenuItem, mnemonic::Name)::status
    @assign mi mnemonic_fixed (isDefault(mnemonic) ? OFF : ON)
    @assign mi mnemonic normaliseAccelerator(mnemonic)
    notNil(mi.menu) && requestComputeGraphical(mi.menu, NAME_assignAccelerators)

    return SUCCEED
end

# PORT: menuitem.c getMnemonicNameMenuItem
"The letter preferred as mnemonic for an item with value `name`. See char_array<-mnemonic."
@pce function getMnemonicNameMenuItem(
    mi::MenuItem, name::Name
)::Union{Nothing, CharArray}
    return getPCE(name, NAME_mnemonic)
end

# PORT: menuitem.c unlinkMenuItem
@pce function unlinkMenuItem(mi::MenuItem)::status
    notNil(mi.menu) && deleteMenu(mi.menu, mi)

    # A pull-right whose context is this item is ours.  Its own items refer to it, so it would
    # survive when we let go of it.  Its context is @nil if unlinkMenu() broke the cycle between
    # it and us.
    if notNil(mi.popup) && (mi.popup.context == mi || isNil(mi.popup.context))
        p = mi.popup

        addCodeReference(p)
        @assign mi popup NIL
        freeObject(p)
        delCodeReference(p)
    end

    return SUCCEED
end

# PORT: menuitem.c getConvertMenuItem
@pce function getConvertMenuItem(class::Class, value::PceAny)::Union{Nothing, MenuItem}
    if instanceOfObject(value, GD.ClassPopup)
        popup = PopupObj(value)
        mi = MenuItem(newObject(GD.ClassMenuItem, popup.name))

        @assign mi popup popup
        @assign popup context mi

        return mi
    end

    return newObject(GD.ClassMenuItem, value)
end

# ── CHANGING ATTRIBUTES ──────────────────────────────────────────────────────────────

# PORT: menuitem.c changedMenuItem
@pce function changedMenuItem(mi::MenuItem)::status
    notNil(mi.menu) && return qadSendv(mi.menu, NAME_ChangedItem, 1, PceAny[mi])

    return SUCCEED
end

# PORT: menuitem.c labelMenuItem
@pce function labelMenuItem(mi::MenuItem, label::PceAny)::status
    if mi.label != label
        @assign mi label label
        notNil(mi.menu) && requestComputeGraphical(mi.menu, DEFAULT)   # may change layout
        changedMenuItem(mi)
    end

    return SUCCEED
end

# PORT: menuitem.c valueMenuItem
@pce function valueMenuItem(mi::MenuItem, value::PceAny, label::PceAny)::status
    if isDefault(label)
        label = getPCE(mi, NAME_defaultLabel, value)
        label === nothing && return errorPce(mi, NAME_noDefaultLabel, value)
    end

    @assign mi value value
    labelMenuItem(mi, label)

    return SUCCEED
end

# PORT: menuitem.c fontMenuItem
@pce function fontMenuItem(mi::MenuItem, font::FontObj)::status
    if mi.font != font
        @assign mi font font
        changedMenuItem(mi)
    end

    return SUCCEED
end

# PORT: menuitem.c colourMenuItem
@pce function colourMenuItem(mi::MenuItem, colour::Colour)::status
    if mi.colour != colour
        @assign mi colour colour
        changedMenuItem(mi)
    end

    return SUCCEED
end

# PORT: menuitem.c backgroundMenuItem
@pce function backgroundMenuItem(mi::MenuItem, colour::Colour)::status
    if mi.background != colour
        @assign mi background colour
        changedMenuItem(mi)
    end

    return SUCCEED
end

# PORT: menuitem.c activeMenuItem
@pce function activeMenuItem(mi::MenuItem, val::BoolObj)::status
    if mi.active != val
        @assign mi active val
        changedMenuItem(mi)
    end

    return SUCCEED
end

# PORT: menuitem.c selectedMenuItem
@pce function selectedMenuItem(mi::MenuItem, val::BoolObj)::status
    if mi.selected != val
        @assign mi selected val
        changedMenuItem(mi)
    end

    return SUCCEED
end

# PORT: menuitem.c endGroupMenuItem
@pce function endGroupMenuItem(mi::MenuItem, val::BoolObj)::status
    if mi.end_group != val
        @assign mi end_group val
        changedMenuItem(mi)
    end

    return SUCCEED
end

# PORT: menuitem.c popupMenuItem
@pce function popupMenuItem(mi::MenuItem, p::PopupObj)::status
    if mi.popup != p
        if isNil(p) || (isNil(mi.popup) && notNil(mi.menu))
            requestComputeGraphical(mi.menu, DEFAULT)      # HACK
        end
        @assign mi popup p
        notNil(p) && @assign p context mi  # as <-convert does for a popup appended as an item:
        changedMenuItem(mi)                # it is what says where the pull-right hangs
    end

    return SUCCEED
end

# PORT: menuitem.c onMenuItem
@pce function onMenuItem(mi::MenuItem)::status
    return activeMenuItem(mi, ON)
end

# PORT: menuitem.c offMenuItem
@pce function offMenuItem(mi::MenuItem)::status
    return activeMenuItem(mi, OFF)
end

# ── MESSAGES ─────────────────────────────────────────────────────────────────────────

# PORT: menuitem.c messageMenuItem
@pce function messageMenuItem(mi::MenuItem, msg::Code)::status
    @assign mi message msg
    notNil(mi.popup) && @assign mi.popup message msg

    return SUCCEED
end

# PORT: menuitem.c getMessageMenuItem
@pce function getMessageMenuItem(mi::MenuItem)::Union{Nothing, Code}
    return notNil(mi.popup) ? mi.popup.message : mi.message
end

# PORT: menuitem.c hasValueMenuItem
@pce function hasValueMenuItem(mi::MenuItem, value::PceAny)::status
    s1, s2 = PceString(), PceString()

    mi.value == value && return SUCCEED

    toStringPCE(mi.value, s1) && toStringPCE(value, s2) && str_eq(s1, s2) && return SUCCEED

    return FAIL
end

# PORT: menuitem.c getDefaultLabelMenuItem
@pce function getDefaultLabelMenuItem(m::MenuItem, value::PceAny)::PceAny
    gr = checkType(value, nameToType(NAME_graphical), m)
    if gr !== nothing
        image = answerObject(
            GD.ClassImage, NIL, getAreaGraphical(gr).w, getAreaGraphical(gr).h
        )
        p = tempObject(GD.ClassPoint)
        sendPCE(image, NAME_drawIn, gr, p) || return nothing
        considerPreserveObject(p)

        return image
    end

    name = checkType(value, GD.TypeName, m)
    name !== nothing && return GetLabelNameName(name)

    if isObject(value) && (name = getPCE(value, NAME_name)) !== nothing
        return GetLabelNameName(name)
    end

    return CtoName(pp(value))
end

# PORT: menuitem.c getPrintNameMenuItem
@pce function getPrintNameMenuItem(mi::MenuItem)::Union{Nothing, CharArray}
    return getv(mi.value, NAME_printName, 0, PceAny[])
end

# ── VISUAL ───────────────────────────────────────────────────────────────────────────

# PORT: menuitem.c getContainedInMenuItem
@pce function getContainedInMenuItem(mi::MenuItem)::Union{Nothing, Menu}
    return mi.menu
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: menuitem.c T_value as T_value_menuitem
const T_value_menuitem = ["value=any", "label=[name|image|markup]"]

# PORT: menuitem.c T_initialise as T_initialise_menuitem
const T_initialise_menuitem = [
    "value=any",
    "message=[code]*",
    "label=[name|image|markup]",
    "end_group=[bool]",
    "condition=[code]*",
    "accelerator=[name]*",
    "mnemonic=[name]*"
]

# Instance Variables

# PORT: menuitem.c var_menuItem
const var_menuItem = vardecl[
    IV(NAME_menu, "menu*", IV_GET, NAME_organisation, "Menu I'm part of"),
    IV(NAME_value, "any", IV_GET, NAME_value, "Value of the item"),
    SV(
        NAME_message, "[code]*", IV_BOTH | IV_STORE, messageMenuItem,
        NAME_action, "Message sent when selected"
    ),
    SV(
        NAME_label, "[name|image|markup]", IV_GET | IV_STORE, labelMenuItem,
        NAME_appearance, "Image or string displayed"
    ),
    SV(
        NAME_font, "[font]", IV_GET | IV_STORE, fontMenuItem,
        NAME_appearance, "Font for label"
    ),
    SV(
        NAME_colour, "[colour]", IV_GET | IV_STORE, colourMenuItem,
        NAME_appearance, "Colour for label"
    ),
    SV(
        NAME_background, "[colour]", IV_GET | IV_STORE, backgroundMenuItem,
        NAME_appearance, "Background for label"
    ),
    SV(
        NAME_selected, "bool", IV_GET | IV_STORE, selectedMenuItem,
        NAME_selection, "Member of menu-selection"
    ),
    SV(
        NAME_active, "bool", IV_GET | IV_STORE, activeMenuItem,
        NAME_active, "Can be selected by user"
    ),
    IV(NAME_condition, "code*", IV_BOTH, NAME_active, "If true, item becomes active"),
    SV(
        NAME_endGroup, "bool", IV_GET | IV_STORE, endGroupMenuItem,
        NAME_group, "Popup: add separation-line"
    ),
    SV(
        NAME_popup, "popup*", IV_GET | IV_STORE, popupMenuItem,
        NAME_menu, "Associated popup (pull-right)"
    ),
    IV(
        NAME_accelerator, "[name]*", IV_BOTH,
        NAME_accelerator, "Shortcut shown at the right, e.g. Ctrl-S"
    ),
    SV(
        NAME_mnemonic, "[name]*", IV_GET | IV_STORE, mnemonicMenuItem,
        NAME_accelerator, "Underlined letter; a letter or @nil fixes it"
    ),
    IV(NAME_mnemonicFixed, "bool", IV_GET, NAME_accelerator, "@on if ->mnemonic fixed it")
]

# Send Methods

# PORT: menuitem.c send_menuItem
const send_menuItem = senddecl[
    SM(
        NAME_initialise, 7, T_initialise_menuitem, initialiseMenuItem,
        DEFAULT, "Create from value, message, label, end and cond"
    ),
    SM(NAME_unlink, 0, nothing, unlinkMenuItem, DEFAULT, "Unlink from menu"),
    SM(
        NAME_value, 2, T_value_menuitem, valueMenuItem,
        DEFAULT, "Set value and recompute label"
    ),
    SM(NAME_off, 0, nothing, offMenuItem, NAME_active, "Deactivate item"),
    SM(NAME_on, 0, nothing, onMenuItem, NAME_active, "Activate item")
]

# Get Methods

# PORT: menuitem.c get_menuItem
const get_menuItem = getdecl[
    GM(
        NAME_containedIn, 0, "menu", nothing, getContainedInMenuItem,
        DEFAULT, "Menu I'm contained in"
    ),
    GM(
        NAME_convert, 1, "menu_item", "value=any", getConvertMenuItem,
        DEFAULT, "Convert value"
    ),
    GM(
        NAME_printName, 0, "char_array", nothing, getPrintNameMenuItem,
        DEFAULT, "<-print_name of <-value"
    ),
    GM(
        NAME_message, 0, "message=[code]*", nothing, getMessageMenuItem,
        NAME_action, "Message that will be executed"
    ),
    GM(
        NAME_defaultLabel, 1, "label=name|image", "value=any", getDefaultLabelMenuItem,
        NAME_label, "Compute default label from value"
    ),
    GM(
        NAME_mnemonicName, 1, "char_array", "name", getMnemonicNameMenuItem,
        NAME_accelerator, "Preferred mnemonic for an item with value name"
    )
]

# Resources

# PORT: menuitem.c rc_menuItem
const rc_menuItem = nothing

# Class Declaration

# PORT: menuitem.c menuItem_termnames
const menuItem_termnames = [
    NAME_value, NAME_message, NAME_label, NAME_endGroup,
    NAME_condition, NAME_accelerator, NAME_mnemonic
]

# PORT: menuitem.c menuItem_decls
const menuItem_decls = ClassDecl(
    var_menuItem, send_menuItem, get_menuItem, rc_menuItem, 7, menuItem_termnames
)

# PORT: menuitem.c makeClassMenuItem
@pce function makeClassMenuItem(class::Class)::status
    return declareClass(class, menuItem_decls)
end
