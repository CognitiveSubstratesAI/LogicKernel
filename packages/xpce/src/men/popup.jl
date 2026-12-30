# UPSTREAM: swipl-devel packages/xpce/src/men/popup.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2005, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static variable of popup.c."
mutable struct popup_state
    updateContext::PceAny              # HACK of pullright menus
end
const S_popup = popup_state(nothing)

# PORT: popup.c initialisePopup
@pce function initialisePopup(p::PopupObj, label::Name, msg::Code)::status
    isDefault(label) && (label = NAME_options)

    @assign p update_message NIL
    @assign p button NAME_right
    @assign p show_current OFF
    initialiseMenu(p, label, NAME_popup, msg)
    @assign p auto_align OFF

    return SUCCEED
end

# ── WINDOW ───────────────────────────────────────────────────────────────────────────

# PORT: popup.c createPopupWindow
@pce function createPopupWindow(d::DisplayObj)::PceWindow
    sw = PceWindow(newObject(GD.ClassDialog, NAME_popup, DEFAULT, d))

    sendPCE(sw, NAME_kind, NAME_popup)
    sendPCE(sw, NAME_pen, ZERO)
    sendPCE(sw, NAME_gap, newObject(GD.ClassSize, ZERO, ZERO))
    frame = getPCE(sw, NAME_frame)
    sendPCE(getTileFrame(frame), NAME_border, ZERO)

    return sw
end

# ── UPDATE ───────────────────────────────────────────────────────────────────────────

# PORT: popup.c updatePopup
@pce function updatePopup(p::PopupObj, context::PceAny)::status
    S_popup.updateContext = context

    notNil(p.update_message) && forwardReceiverCode(p.update_message, p, context)

    return updateMenu(p, context)
end

# PORT: popup.c resetPopup
@pce function resetPopup(p::PopupObj)::status
    return closePopup(p)
end

# PORT: popup.c getDefaultMenuItemPopup
@pce function getDefaultMenuItemPopup(p::PopupObj)::Union{Nothing, MenuItem}
    if isNil(p.default_item) || equalName(p.default_item, NAME_first)
        @for_cell cell p.members begin
            mi = MenuItem(cell.value)

            mi.active == ON && return mi
        end

        return nothing
    end

    if equalName(p.default_item, NAME_selection)
        @for_cell cell p.members begin
            mi = MenuItem(cell.value)

            mi.selected == ON && return mi
        end

        return nothing
    end

    return findMenuItemMenu(p, p.default_item)
end

# ── SHADOW ───────────────────────────────────────────────────────────────────────────

# PORT: popup.c popupShadow
"""
The drop shadow of a popup (class variable `shadow`) or NULL. It is drawn in the window of the popup, around the popup
itself, so it is only there if the window can be transparent (see ws_rounded_popups()). `fr` is used to find that out if
it is not yet known.
"""
@pce function popupShadow(p::PopupObj, fr::PceAny)::Union{Nothing, Shadow}
    val = getClassVariableValueObject(p, NAME_shadow)

    if val !== nothing && (s = toShadow(val)) !== nothing && ws_rounded_popups(fr)
        return s
    end

    return nothing
end

# PORT: popup.c popupShadowMargin
"Room around the popup in its window for the drop shadow"
@pce function popupShadowMargin(p::PopupObj, fr::PceAny)::Int
    s = popupShadow(p, fr)

    return s !== nothing ? extentShadow(s) : 0
end

# ── OPEN/CLOSE ───────────────────────────────────────────────────────────────────────

# PORT: popup.c openPopup
"""
Show a popup on a graphical. Pos is the position relative to the graphical on which to display the popup.
"""
@pce function openPopup(
    p::PopupObj, gr::Graphical, pos::Point, pos_is_pointer::BoolObj, warp_pointer::BoolObj,
    ensure_on_display::BoolObj
)::status
    moved = false                      # Cursor needs be moved
    d = CurrentDisplay(gr)

    emptyChain(p.members) && return FAIL

    isDefault(pos_is_pointer) && (pos_is_pointer = ON)
    isDefault(warp_pointer) && (warp_pointer = ON)
    isDefault(ensure_on_display) && (ensure_on_display = ON)

    fr = getFrameGraphical(gr)
    m = popupShadowMargin(p, fr)       # room for the shadow

    sw = createPopupWindow(d)
    if m != 0                          # keep the room right and below
        border = tempObject(GD.ClassSize, toInt(m), toInt(m))

        sendPCE(sw, NAME_border, border)
        considerPreserveObject(border)     # SYNC: 11.1.0 xpce 0206d568e
    end
    at = tempObject(GD.ClassPoint, toInt(m), toInt(m))
    sendPCE(sw, NAME_display, p, at)
    considerPreserveObject(at)

    offset = getFramePositionPointGraphical(gr, pos)       # SYNC 11.0.4: d303d8666
    offset === nothing && return errorPce(p, NAME_graphicalNotDisplayed, gr)

    @DEBUG NAME_popup Cprintf(
        "Show %s on %s at %d,%d: on the frame at %d,%d\n",
        pp(p), pp(gr), valInt(pos.x), valInt(pos.y), valInt(offset.x), valInt(offset.y)
    )

    setPoint(pos, offset.x, offset.y)
    doneObject(offset)

    # get sizes and coordinates
    ComputeGraphical(p)
    dy = valInt(p.area.y)              # Popup-Pointer offset
    dx = valInt(p.area.x)

    mi = getDefaultMenuItemPopup(p)
    if mi !== nothing
        ix, iy, iw, ih = Ref(0), Ref(0), Ref(0), Ref(0)
        area_menu_item(p, mi, ix, iy, iw, ih)
        dy += iy[] + div(ih[], 2)
        dx += ix[]
    else
        mi = MenuItem(NIL)
        dy += 10
    end

    if notNil(p.default_item)
        dx += 2
        previewMenu(p, mi)
    else
        dx = -4
        previewMenu(p, NIL)
    end
    pw = valInt(p.area.w) + 2 * m      # Popup W-H
    ph = valInt(p.area.h) + 2 * m

    if pos_is_pointer == ON            # dx,dy include the margin
        cx = valInt(pos.x)             # mouse X-Y
        cy = valInt(pos.y)
        px = cx - dx                   # Popup X-Y
        py = cy - dy
    else
        px = valInt(pos.x) - m         # the popup itself at pos
        py = valInt(pos.y) - m
        cx = px + dx
        cy = py + dy
        moved = true
    end

    swfr = getFrameGraphical(sw)
    if fr !== nothing
        sendPCE(swfr, NAME_application, fr.application)
        attributeObject(swfr, NAME_parent, fr)
    end
    sendPCE(swfr, NAME_set, toInt(px), toInt(py), toInt(pw), toInt(ph))
    sendPCE(swfr, NAME_show, ON)
    if moved && warp_pointer == ON
        ptr = tempObject(GD.ClassPoint, toInt(dx), toInt(dy))      # C: an inner `pos`
        sendPCE(sw, NAME_pointer, ptr)
        considerPreserveObject(ptr)
    end

    sendPCE(sw, NAME_sensitive, ON)

    return SUCCEED
end

# PORT: popup.c closePopup
@pce function closePopup(p::PopupObj)::status
    deleteAttributeObject(p, NAME_keyboard)                # see accelerator_key()
    if notNil(p.pullright)
        sendPCE(p.pullright, NAME_close)
        @assign p pullright NIL
    end

    fr = getFrameGraphical(p)
    if fr !== nothing
        if notNil(p.device)
            eraseDevice(p.device, p)
            @assign p displayed OFF
        end
        sendPCE(fr, NAME_destroy)
    end

    return SUCCEED
end

# ── EVENT HANDLING ───────────────────────────────────────────────────────────────────

# PORT: popup.c mnemonic_key
"""
True if `key` selects item mi: its mnemonic, Alt-<letter>, or, in an open popup (`plain`), just the letter, as on Windows
and Gnome.
"""
@pce function mnemonic_key(mi::MenuItem, key::Union{Nothing, Name}, plain::Bool)::Bool
    (mi.active != ON || !isName(mi.mnemonic)) && return false
    mi.mnemonic == key && return true

    (plain && isName(key)) || return false
    m = codeunits(strName(mi.mnemonic))
    k = codeunits(strName(key))

    return length(m) == 3 && m[1] == UInt8('\\') && m[2] == UInt8('e') &&
           length(k) == 1 && tolower(k[1]) == Int(m[3])
end

# PORT: popup.c keyPopup
@pce function keyPopup(p::PopupObj, key::Name)::status
    @for_cell cell p.members begin
        mi = MenuItem(cell.value)

        if mnemonic_key(mi, key, false) || (notNil(mi.popup) && keyPopup(mi.popup, key))
            @assign p selected_item mi
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: popup.c BUSY as BUSY_popup
macro BUSY_popup(d, g)
    return quote
        busyCursorDisplay($(esc(d)), DEFAULT, DEFAULT)
        $(esc(g))
        busyCursorDisplay($(esc(d)), NIL, DEFAULT)
    end
end

# PORT: popup.c executePopup
@pce function executePopup(p::PopupObj, context::PceAny)::status
    d = CurrentDisplay(context)
    def_msg::PceAny = DEFAULT
    next::PceAny = p

    while instanceOfObject(next, GD.ClassPopup)
        p = PopupObj(next)
        notDefault(p.message) && (def_msg = p.message)

        if instanceOfObject(p.selected_item, GD.ClassMenuItem)
            mi = MenuItem(p.selected_item)

            @BUSY_popup d begin
                if p.multiple_selection == ON
                    toggleMenu(p, mi)
                    if isDefault(mi.message)
                        if notDefault(def_msg) && notNil(def_msg)
                            forwardReceiverCode(def_msg, p, mi.value, mi.selected, context)
                        end
                    elseif notNil(mi.message)
                        forwardReceiverCode(mi.message, p, mi.selected, context)
                    end
                else
                    if isDefault(mi.message)
                        if notDefault(def_msg) && notNil(def_msg)
                            forwardReceiverCode(def_msg, p, mi.value, context)
                        end
                    elseif notNil(mi.message)
                        forwardReceiverCode(mi.message, p, context)
                    end
                end
            end

            return SUCCEED
        end
        next = p.selected_item
    end

    return SUCCEED
end

# PORT: popup.c showPullrightMenuPopup
@pce function showPullrightMenuPopup(
    p::PopupObj, mi::MenuItem, ev::EventObj, context::PceAny
)::status
    if isDefault(context) && validPceDatum(S_popup.updateContext)
        context = S_popup.updateContext
    end

    sendPCE(mi.popup, NAME_update, context)

    if !emptyChain(mi.popup.members)
        # Create PULLRIGHT
        ix, iy, iw, ih = Ref(0), Ref(0), Ref(0), Ref(0)

        area_menu_item(p, mi, ix, iy, iw, ih)
        rx = ix[] + iw[] - popup_indicator_width(p, mi)

        previewMenu(p, mi)
        pos = tempObject(GD.ClassPoint, toInt(rx), toInt(iy[]))

        @assign p pullright mi.popup
        @assign p.pullright default_item NIL               # Initialy do not select
        sendPCE(p.pullright, NAME_open, p, pos, OFF, OFF, ON)
        considerPreserveObject(pos)
        @assign p.pullright button p.button
        notDefault(ev) && postEvent(ev, p.pullright, DEFAULT)

        return SUCCEED
    end

    return FAIL
end

# PORT: popup.c inPullRigthPopup
@pce function inPullRigthPopup(p::PopupObj, mi::MenuItem, ev::EventObj)::status
    ex, ey = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
    ix, iy, iw, ih = Ref(0), Ref(0), Ref(0), Ref(0)

    area_menu_item(p, mi, ix, iy, iw, ih)
    rx = ix[] + iw[] - popup_indicator_width(p, mi)
    rx -= 2 * valInt(p.border)

    get_xy_event(ev, p, ON, ex, ey) || return FAIL
    valInt(ex[]) >= rx && return SUCCEED

    return FAIL
end

# PORT: popup.c dragPopup
@pce function dragPopup(p::PopupObj, ev::EventObj, check_pullright::BoolObj)::status
    mi = getItemFromEventMenu(p, ev)
    if mi === nothing
        previewMenu(p, NIL)
    else
        if mi.active == ON
            previewMenu(p, mi)

            if notNil(mi.popup) && check_pullright != OFF
                inPullRigthPopup(p, mi, ev) && sendPCE(p, NAME_showPullrightMenu, mi, ev)
            end
        else
            previewMenu(p, NIL)
        end
    end

    return SUCCEED
end

# PORT: popup.c kbdSelectPopup
@pce function kbdSelectPopup(p::PopupObj, mi::MenuItem)::status
    if notNil(mi.popup)
        previewMenu(p, mi)
        attributeObject(mi.popup, NAME_keyboard, ON)
        sendPCE(p, NAME_showPullrightMenu, mi)
        previewMenu(mi.popup, getHeadChain(mi.popup.members))
    else
        @assign p selected_item mi
        sendPCE(p, NAME_close)
    end

    return SUCCEED
end

# PORT: popup.c previewHasSubmenuPopup
"True if the highlighted item of p opens a submenu."
@pce function previewHasSubmenuPopup(p::PopupObj)::Bool
    return notNil(p.preview) && p.preview.active == ON && notNil(p.preview.popup)
end

# PORT: popup.c typedPopup
@pce function typedPopup(p::PopupObj, ev::PceAny)::status
    id::PceAny = instanceOfObject(ev, GD.ClassEvent) ? EventObj(ev).id : ev

    if id == toInt(13) || id == NAME_RET                   # RETURN ...
        isNil(p.preview) && return FAIL
        return kbdSelectPopup(p, p.preview)
    elseif id == NAME_cursorRight || id == NAME_cursorLeft
        if id == NAME_cursorRight && previewHasSubmenuPopup(p)
            return kbdSelectPopup(p, p.preview)            # open the submenu
        end
        return FAIL                                        # see eventPopup() and menu_bar
    elseif id == toInt(27) || id == NAME_ESC
        @assign p selected_item NIL                        # ESC: close without selection
        sendPCE(p, NAME_close)
        return SUCCEED
    elseif (prev = (id == NAME_cursorUp)) || id == NAME_cursorDown             # cursor up/down
        if prev
            mi = getPreviousChain(p.members, p.preview)
            mi === nothing && (mi = getTailChain(p.members))
        else
            mi = getNextChain(p.members, p.preview)
            mi === nothing && (mi = getHeadChain(p.members))
        end

        mi !== nothing && previewMenu(p, mi)

        return SUCCEED
    else
        key = characterName(ev)                            # mnemonic of item

        @for_cell cell p.members begin
            item = MenuItem(cell.value)

            mnemonic_key(item, key, true) && return kbdSelectPopup(p, item)
        end

        sendPCE(p, NAME_alert)
    end

    return FAIL
end

# PORT: popup.c WindowOfEvent as WindowOfEvent_popup
WindowOfEvent_popup(ev)::PceWindow = PceWindow(ev.window)

# PORT: popup.c eventPopup
@pce function eventPopup(p::PopupObj, ev::EventObj)::status
    @DEBUG NAME_popup Cprintf(
        "eventPopup: %s at %s,%s\n", pp(ev.id), pp(ev.x), pp(ev.y)
    )

    # Showing PULLRIGHT menu
    if notNil(p.pullright)
        if isNil(p.pullright.pullright) && (               # Left, Escape: close the
            ev.id == NAME_cursorLeft ||                    # innermost submenu
            ev.id == NAME_ESC || ev.id == toInt(27)
        )
            sendPCE(p.pullright, NAME_close)
            @assign p pullright NIL
            return SUCCEED
        end

        rval = postEvent(ev, p.pullright, DEFAULT)

        if isDragEvent(ev)
            if isNil(p.pullright.preview)
                mi = getItemFromEventMenu(p, ev)
                if mi !== nothing && mi.popup != p.pullright
                    sendPCE(p.pullright, NAME_close)
                    @assign p pullright NIL
                    return sendPCE(p, NAME_drag, ev)
                end
            end
        elseif isAEvent(ev, NAME_locMove)
            if isNil(p.pullright.preview)
                mi = getItemFromEventMenu(p, ev)
                if mi !== nothing && mi.popup != p.pullright
                    sendPCE(p.pullright, NAME_close)
                    @assign p pullright NIL
                    if mi.active == ON && notNil(mi.popup)
                        @goto still
                    else
                        return sendPCE(p, NAME_drag, ev)
                    end
                end
            end
        elseif (
            (isUpEvent(ev) && getButtonEvent(ev) == p.pullright.button) ||     # execute it
            (rval && isAEvent(ev, NAME_keyboard) && !isAEvent(ev, NAME_cursor))
        ) && isNil(p.pullright.pullright)
            if notNil(p.pullright.selected_item)
                @assign p selected_item p.pullright
            else
                @assign p selected_item NIL
            end
            @assign p pullright NIL
            sendPCE(p, NAME_close)
        end

        return SUCCEED
    end

    if isUpEvent(ev)                   # UP: execute
        if notNil(p.preview) && notNil(p.preview.popup) &&
            valInt(getClickTimeEvent(ev)) < 400 &&
            valInt(getClickDisplacementEvent(ev)) < 10
            sendPCE(p, NAME_showPullrightMenu, p.preview)
        elseif notNil(p.preview) && notNil(p.preview.popup) &&
            !instanceOfObject(p.preview.message, GD.ClassCode)
            sendPCE(p, NAME_showPullrightMenu, p.preview)
        elseif getButtonEvent(ev) == p.button
            @assign p selected_item p.preview
            @DEBUG NAME_popup Cprintf(
                "Selected %s; context = %s\n", pp(p.preview), pp(p.context)
            )
            sendPCE(p, NAME_close)
            return SUCCEED
        end
    elseif isDownEvent(ev)             # DOWN: set button
        @assign p selected_item NIL
        @assign p button getButtonEvent(ev)
        sendPCE(p, NAME_drag, ev, OFF)
        return SUCCEED
    elseif isDragEvent(ev)             # DRAG: highlight entry
        sendPCE(p, NAME_drag, ev)
        return SUCCEED
    elseif isAEvent(ev, NAME_locMove)
        sendPCE(p, NAME_drag, ev)
        return SUCCEED
    elseif isAEvent(ev, NAME_locStill)
        @label still
        mi = getItemFromEventMenu(p, ev)

        if mi !== nothing && mi.active == ON && notNil(mi.popup)
            previewMenu(p, mi)
            sendPCE(p, NAME_showPullrightMenu, mi)

            return SUCCEED
        end
    elseif isAEvent(ev, NAME_keyboard)
        if getAttributeObject(p, NAME_keyboard) === nothing
            attributeObject(p, NAME_keyboard, ON)          # show the mnemonics,
            changedDialogItem(p)                           # see accelerator_key()
        end
        return typedPopup(p, ev)
    end

    return SUCCEED                     # accept all events
end

# ── MENU ITEM ────────────────────────────────────────────────────────────────────────

# PORT: popup.c endGroupPopup
@pce function endGroupPopup(p::PopupObj, val::BoolObj)::status
    notNil(p.context) && return sendPCE(p.context, NAME_endGroup, val)

    return FAIL
end

# PORT: popup.c appendPopup
@pce function appendPopup(p::PopupObj, obj::PceAny)::status
    if obj == NAME_gap
        tail = getTailChain(p.members)

        tail !== nothing && sendPCE(tail, NAME_endGroup, ON)

        return SUCCEED
    else
        return appendMenu(p, obj)
    end
end

# PORT: popup.c defaultPopupImages
@pce function defaultPopupImages(p::PopupObj)::status
    if p.show_current == ON
        @assign p on_image NAME_marked                     # a check mark
    else
        @assign p on_image NIL
    end

    @assign p off_image NIL

    return SUCCEED
end

# PORT: popup.c showCurrentPopup
@pce function showCurrentPopup(p::PopupObj, show::BoolObj)::status
    @assign p show_current show

    return defaultPopupImages(p)
end

# PORT: popup.c activePopup
@pce function activePopup(p::PopupObj, active::BoolObj)::status
    if instanceOfObject(p.context, GD.ClassMenuBar)
        sendPCE(p.context, NAME_activeMember, p, active)
    end

    return activeGraphical(p, active)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: popup.c T_drag as T_drag_popup
const T_drag_popup = ["event", "check_pullright=[bool]"]

# PORT: popup.c T_showPullrightMenu as T_showPullrightMenu_popup
const T_showPullrightMenu_popup = ["item=menu_item", "event=[event]", "context=[any]"]

# PORT: popup.c T_initialise as T_initialise_popup
const T_initialise_popup = ["name=[name]", "message=[code]*"]

# PORT: popup.c T_open as T_open_popup
const T_open_popup = [
    "on=graphical",
    "offset=point",
    "offset_is_pointer=[bool]",
    "warp=[bool]",
    "ensure_on_display=[bool]"
]

# Instance Variables

# PORT: popup.c var_popup
const var_popup = vardecl[
    IV(NAME_context, "any*", IV_BOTH, NAME_context, "Invoking context"),
    IV(
        NAME_updateMessage, "code*", IV_BOTH,
        NAME_active, "Ran just before popup is displayed"
    ),
    IV(NAME_pullright, "popup*", IV_NONE, NAME_part, "Currently shown pullright menu"),
    IV(
        NAME_selectedItem, "menu_item|popup*", IV_GET,
        NAME_selection, "Selected menu-item/sub-popup"
    ),
    IV(NAME_button, "button_name", IV_GET, NAME_event, "Name of invoking button"),
    IV(
        NAME_defaultItem, "{first,selection}|any*", IV_BOTH,
        NAME_appearance, "Initial previewed item"
    ),
    SV(
        NAME_showCurrent, "bool", IV_GET | IV_STORE, showCurrentPopup,
        NAME_appearance, "If @on, show the currently selected value"
    )
]

# Send Methods

# PORT: popup.c send_popup
const send_popup = senddecl[
    SM(NAME_event, 1, "event", eventPopup, DEFAULT, "Handle an event"),
    SM(
        NAME_initialise, 2, T_initialise_popup, initialisePopup,
        DEFAULT, "Create from name and message"
    ),
    SM(
        NAME_key, 1, "key=name", keyPopup,
        NAME_accelerator, "Set <-selected_item according to accelerator"
    ),
    SM(
        NAME_update, 1, "context=any", updatePopup,
        NAME_active, "Update entries using context object)"
    ),
    SM(
        NAME_active, 1, "bool", activePopup,
        NAME_event, "If @off, greyed out and insensitive"
    ),
    SM(
        NAME_endGroup, 1, "bool", endGroupPopup,
        NAME_appearance, "Pullright: separation line below item in super"
    ),
    SM(
        NAME_append, 1, "menu_item|{gap}", appendPopup,
        DEFAULT, "Append menu-item or gap (end_group)"
    ),
    SM(NAME_drag, 2, T_drag_popup, dragPopup, NAME_event, "Handle a drag event"),
    SM(
        NAME_showPullrightMenu, 3, T_showPullrightMenu_popup, showPullrightMenuPopup,
        NAME_event, "Show pullright for this item"
    ),
    SM(
        NAME_execute, 1, "context=[object]*", executePopup,
        NAME_execute, "Execute selected message of item"
    ),
    SM(NAME_close, 0, nothing, closePopup, NAME_open, "Finish after ->open"),
    SM(
        NAME_open, 5, T_open_popup, openPopup,
        NAME_open, "Open on point relative to graphical"
    ),
    SM(NAME_reset, 0, nothing, resetPopup, NAME_reset, "Close popup after an abort")
]

# Get Methods

# PORT: popup.c get_popup
const get_popup = nothing

# Resources

# PORT: popup.c rc_popup
const rc_popup = classvardecl[
    RC(NAME_acceleratorFont, "font*", "@nil", "Show the accelerators"),
    RC(NAME_border, "int", UXWIN("4", "5"), "Default border around items"),
    RC(NAME_cursor, "cursor", "arrow", "Cursor when popup is active"),
    RC(NAME_defaultItem, "name*", "first", "Item to select as default"),
    RC(NAME_feedback, "name", "image", "Feedback style"),
    RC(NAME_kind, "name", "popup", "Menu kind"),
    RC(NAME_layout, "name", "vertical", "Put items below each other"),
    RC(NAME_multipleSelection, "bool", "@off", "Can have multiple selection"),
    RC(NAME_offImage, "{marked}|image*", "@nil", "Marker for items not in selection"),
    RC(NAME_onImage, "{marked}|image*", "@nil", "Marker for items in selection"),
    RC(NAME_pen, "0..", "0", "Thickness of the drawing-pen"),
    RC(NAME_previewFeedback, "name", "colour", "Feedback on `preview' item"),
    RC(NAME_showLabel, "bool", "@off", "Label is visible"),
    RC(NAME_valueWidth, "int", "80", "Minimum width in pixels"),
    RC(NAME_radius, "0..", UXWINMAC("6", "8", "10"), "Radius of the corners"),
    RC(NAME_borderColour, "colour", "ui_separator", "Colour of the outline"),
    RC(
        NAME_shadow,
        "shadow*",
        UXWINMAC(
            "shadow(0, 4, 12, colour(@default, 0, 0, 0, 70))",
            "shadow(0, 4, 12, colour(@default, 0, 0, 0, 70))",
            "@nil"
        ),
        "Drop shadow (needs a compositor; MacOS adds its own)"
    ),
    RC(NAME_labelSuffix, RC_REFINE, "", nothing),
    RC(NAME_format, RC_REFINE, "left", nothing),
    RC(NAME_margin, RC_REFINE, "1", nothing),
    RC(NAME_look, RC_REFINE, UXWIN("xpce", "win"), nothing)
]

# Class Declaration

# PORT: popup.c popup_termnames
const popup_termnames = [NAME_name, NAME_message]

# PORT: popup.c popup_decls
const popup_decls = ClassDecl(
    var_popup, send_popup, get_popup, rc_popup, 2, popup_termnames
)

# PORT: popup.c makeClassPopup
@pce function makeClassPopup(class::Class)::status
    realiseClass(GD.ClassImage)
    return declareClass(class, popup_decls)
end
