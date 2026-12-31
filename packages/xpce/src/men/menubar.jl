# UPSTREAM: swipl-devel packages/xpce/src/men/menubar.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static variables of menubar.c: `f10` of `keyMenuBar`, `lastx` and `lasty` of `eventMenuBar`."
mutable struct menubar_state
    f10::Union{Nothing, Name}
    lastx::PceInt
    lasty::PceInt
end
const S_menubar = menubar_state(nothing, nothing, nothing)

# PORT: menubar.c initialiseMenuBar
@pce function initialiseMenuBar(mb::MenuBar, name::Name)::status
    @assign mb pen CLASSDEFAULT        # not a resource for graphical!

    createDialogItem(mb, name)

    @assign mb members newObject(GD.ClassChain)
    @assign mb buttons newObject(GD.ClassChain)

    # MacOS shows it at the top of the screen; do not draw it here
    ws_has_native_menubar(mb) && @assign mb displayed OFF

    return SUCCEED
end

# PORT: menubar.c RedrawAreaButtonMenuBar
@pce function RedrawAreaButtonMenuBar(b::Button, a::Area, kbd::Bool)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    ofg::PceAny = NIL
    flags = 0

    initialiseDeviceGraphical(b, rx, ry, rw, rh)
    x, y, w, h = NormaliseArea(rx[], ry[], rw[], rh[])

    if b.status == NAME_preview
        if b.look == NAME_xpce &&
            (e = getClassVariableValueObject(b, NAME_previewElevation)) !== nothing &&
            notNil(e)
            r_3d_box(x, y, w, h, 0, e, true)
        else                           # if ( b->look == NAME_win )
            fg = getClassVariableValueObject(b, NAME_selectedForeground)
            bg = getClassVariableValueObject(b, NAME_selectedBackground)

            fg === nothing && (fg = GD.WHITE_COLOUR)
            bg === nothing && (bg = GD.BLACK_COLOUR)
            r_fill(x, y, w, h, bg)
            ofg = r_colour(fg)
        end
    end

    b.active == OFF && (flags |= LABEL_INACTIVE)

    RedrawLabelDialogItem(
        b, kbd ? accelerator_key(b.accelerator) : accelerator_code(b.accelerator),
        x, y, w, h, NAME_center, NAME_center, flags
    )

    notNil(ofg) && r_colour(ofg)

    return SUCCEED
end

# PORT: menubar.c RedrawAreaMenuBar
@pce function RedrawAreaMenuBar(mb::MenuBar, a::Area)::status
    x = mb.area.x

    ws_has_native_menubar(mb) && return SUCCEED

    kbd = notNil(mb.current) &&        # operated from the keyboard
          getAttributeObject(mb.current, NAME_keyboard) !== nothing

    @for_cell cell mb.buttons begin
        b = Button(cell.value)

        @assign b.area x add(b.area.x, x)
        @assign b.area y mb.area.y
        if overlapArea(b.area, a)
            ba = mb.active == ON && b.popup.active == ON

            @assign b device mb.device
            @assign b active (ba ? ON : OFF)
            @assign b status (b.popup == mb.current ? NAME_preview : NAME_inactive)
            RedrawAreaButtonMenuBar(b, a, kbd)
            @assign b device NIL
        end
        @assign b.area x sub(b.area.x, x)
        @assign b.area y ZERO
    end

    return RedrawAreaGraphical(mb, a)
end

# PORT: menubar.c getButtonMenuBar
@pce function getButtonMenuBar(mb::MenuBar, p::PopupObj)::Union{Nothing, Button}
    @for_cell cell mb.buttons begin
        b = Button(cell.value)
        b.popup == p && return b
    end

    return nothing
end

# PORT: menubar.c changedMenuBarButton
@pce function changedMenuBarButton(mb::MenuBar, obj::PceAny)::status
    b::PceAny = instanceOfObject(obj, GD.ClassPopup) ? getButtonMenuBar(mb, obj) : obj

    if isDefault(b)
        changedDialogItem(mb)
    elseif instanceOfObject(b, GD.ClassButton)
        a = Button(b).area

        changedImageGraphical(mb, a.x, a.y, a.w, a.h)
    end

    return SUCCEED
end

# PORT: menubar.c computeButtonMenuBar
@pce function computeButtonMenuBar(b::Button)::status
    rw, rh, isimage = Ref(0), Ref(0), Ref(false)

    @TRY obtainClassVariablesObject(b)
    dia_label_size(b, rw, rh, isimage)
    w, h = rw[], rh[]

    if !isimage[]
        w += valInt(getAvgCharWidthFont(b.label_font)) * 2

        b.look == NAME_xpce && (h += 4)
    else
        w += 4
        h += 4
    end

    @CHANGING_GRAPHICAL b begin
        @assign b.area w toInt(w)
        @assign b.area h toInt(h)
    end

    @assign b request_compute NIL
    return SUCCEED
end

# PORT: menubar.c fontsChangedMenuBar
"""
The font changed in place: see `display_manager ->fonts_changed`. Our buttons are not graphicals of a device, so we must
ask them to recompute ourselves.
"""
@pce function fontsChangedMenuBar(mb::MenuBar)::status
    @for_cell cell mb.buttons requestComputeGraphical(cell.value, DEFAULT)

    return requestComputeGraphical(mb, DEFAULT)
end

# PORT: menubar.c computeMenuBar
@pce function computeMenuBar(mb::MenuBar)::status
    x = 0
    h = 0

    if ws_has_native_menubar(mb)       # no geometry and no Alt-x mnemonics
        @CHANGING_GRAPHICAL mb begin
            @assign mb.area w ZERO
            @assign mb.area h ZERO
        end
        @assign mb request_compute NIL
        return SUCCEED
    end

    if hasSendMethodObject(mb, NAME_assignAccelerators)    # TBD
        sendPCE(mb, NAME_assignAccelerators)
    end

    obtainClassVariablesObject(mb)
    gap = valInt(mb.gap)

    @for_cell cell mb.buttons begin
        b = Button(cell.value)

        notNil(b.request_compute) && !isFreeingObj(b) && computeButtonMenuBar(b)
        @assign b.area x toInt(x)

        x += valInt(b.area.w) + gap
        valInt(b.area.h) > h && (h = valInt(b.area.h))
    end

    @CHANGING_GRAPHICAL mb begin
        @assign mb.area w (x > 0 ? toInt(x - gap) : ZERO)
        @assign mb.area h toInt(h)
        changedDialogItem(mb)
    end

    return SUCCEED
end

# PORT: menubar.c getReferenceMenuBar
@pce function getReferenceMenuBar(mb::MenuBar)::Union{Nothing, Point}
    head = getHeadChain(mb.buttons)

    if head !== nothing
        b = Button(head)

        if getReferenceDialogItem(b) === nothing &&
            !instanceOfObject(b.label, GD.ClassImage) &&
            (ref = getReferenceButton(b)) !== nothing
            rx = getAvgCharWidthFont(b.label_font)
            @assign ref x rx
            return ref
        end
    end

    return getReferenceDialogItem(mb)
end

# PORT: menubar.c showPopupMenuBar
@pce function showPopupMenuBar(mb::MenuBar, p::PopupObj)::status
    b = getButtonMenuBar(mb, p)
    pos = tempObject(GD.ClassPoint, b.area.x, mb.area.h)
    close = PopupObj(NIL)

    # SYNC: 11.1.0 xpce 8abab2a5c
    if notNil(mb.current) && mb.current.displayed == ON
        close = mb.current             # currentMenuBar() may drop the
        addCodeReference(close)        # last reference to it
    end
    currentMenuBar(mb, p)
    sendPCE(mb.current, NAME_update, mb)
    @assign mb.current default_item NIL                    # Initialy do not select
    sendPCE(mb.current, NAME_open, mb, pos, OFF, OFF, ON)
    considerPreserveObject(pos)
    if notNil(close)
        isFreedObj(close) || sendPCE(close, NAME_close)
        delCodeReference(close)
    end

    return SUCCEED
end

# PORT: menubar.c cancelMenuBar
@pce function cancelMenuBar(mb::MenuBar, ev::EventObj)::status
    sw = getWindowGraphical(mb)

    if notNil(mb.current) && mb.current.displayed == ON
        current = mb.current

        sendPCE(mb.current, NAME_close)
        @assign mb current NIL

        changedMenuBarButton(mb, current)
    end

    if sw !== nothing
        grabPointerWindow(sw, OFF)
        focusWindow(sw, NIL, NIL, NIL, NIL)
    end
    deleteAttributeObject(mb, NAME_Stayup)                 # see eventMenuBar()

    return SUCCEED
end

# ── EVENTS ───────────────────────────────────────────────────────────────────────────

# PORT: menubar.c getPopupFromEventMenuBar
@pce function getPopupFromEventMenuBar(mb::MenuBar, ev::EventObj)::Union{Nothing, PopupObj}
    EX, EY = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    get_xy_event(ev, mb, ON, EX, EY) || return nothing
    ex = valInt(EX[])
    ey = valInt(EY[])

    (ey < 0 || ey >= valInt(mb.area.h)) && return nothing

    @for_cell cell mb.buttons begin
        b = Button(cell.value)

        if ex >= valInt(b.area.x) && ex <= valInt(b.area.x) + valInt(b.area.w)
            return b.popup
        end
    end

    return nothing
end

# PORT: menubar.c keyMenuBar
"""
`menu_bar->key` will show the popup of the button which accelerator matches the key. This is done the same way as a click
will show the popup, so the user can freely switch between keyboard and mouse operation. F10 opens the first menu, as on
Windows and Gnome.
"""
@pce function keyMenuBar(mb::MenuBar, key::Name)::status
    (mb.active == OFF || ws_has_native_menubar(mb)) && return FAIL
    S_menubar.f10 === nothing && (S_menubar.f10 = CtoName("<f10>"))

    # show popup if matching key
    @for_cell cell mb.buttons begin
        b = Button(cell.value)

        if b.active == ON && (b.accelerator == key || key == S_menubar.f10)
            sw = getWindowGraphical(mb)

            attributeObject(mb, NAME_Stayup, ON)
            attributeObject(b.popup, NAME_keyboard, ON)
            showPopupMenuBar(mb, b.popup)
            previewMenu(b.popup, getHeadChain(b.popup.members))

            grabPointerWindow(sw, ON)
            focusWindow(sw, mb, DEFAULT, DEFAULT, NIL)

            return SUCCEED
        end
    end

    return FAIL
end

# PORT: menubar.c eventMenuBar
@pce function eventMenuBar(mb::MenuBar, ev::EventObj)::status
    mb.active == OFF && return FAIL

    @DEBUG NAME_popup if ev.id != NAME_locMove
        Cprintf("eventMenuBar: %s at %s,%s\n", pp(ev.id), pp(ev.x), pp(ev.y))
    end

    isDownEvent(ev) && @assign mb button getButtonEvent(ev)

    if notNil(mb.current)
        if isDragEvent(ev) || isAEvent(ev, NAME_locMove)
            if ev.x != S_menubar.lastx || ev.y != S_menubar.lasty
                p = getPopupFromEventMenuBar(mb, ev)
                p !== nothing && p != mb.current && showPopupMenuBar(mb, p)
                postEvent(ev, mb.current, DEFAULT)
            end
        elseif isUpEvent(ev)
            sw = getWindowGraphical(mb)

            if valInt(getClickTimeEvent(ev)) < 1000 &&     # CLICK: stay-up
                valInt(getClickDisplacementEvent(ev)) < 10 &&
                getAttributeObject(mb, NAME_Stayup) != ON
                attributeObject(mb, NAME_Stayup, ON)
                grabPointerWindow(sw, ON)
                focusWindow(sw, mb, DEFAULT, DEFAULT, NIL)
            elseif (p = getPopupFromEventMenuBar(mb, ev)) !== nothing &&
                mb.current != p &&
                getAttributeObject(mb, NAME_Stayup) == ON
                showPopupMenuBar(mb, p)                    # stayup: open next
                generateEventGraphical(mb, NAME_msLeftDrag)
            else
                grabbed = getAttributeObject(mb, NAME_Stayup) == ON

                grabbed && grabPointerWindow(sw, OFF)

                postEvent(ev, mb.current, DEFAULT)

                if mb.current.displayed == OFF             # popup has closed
                    current = mb.current

                    @assign mb current NIL
                    sendPCE(current, NAME_execute, mb)
                    if !onFlag(mb, F_FREED | F_FREEING)
                        changedMenuBarButton(mb, current)
                    end
                end

                if !onFlag(mb, F_FREED | F_FREEING) && !onFlag(sw, F_FREED | F_FREEING)
                    if isNil(mb.current)
                        focusWindow(sw, NIL, NIL, NIL, NIL)
                        deleteAttributeObject(mb, NAME_Stayup)
                    elseif mb.current.displayed == ON
                        grabbed || attributeObject(mb, NAME_Stayup, ON)
                        grabPointerWindow(sw, ON)
                        grabbed || focusWindow(sw, mb, DEFAULT, DEFAULT, NIL)
                    end
                end
            end
        elseif isAEvent(ev, NAME_keyboard)
            current = mb.current
            inner = current

            while notNil(inner.pullright)                  # the innermost open submenu
                inner = inner.pullright
            end

            # In or into a submenu: Right opens it, Left and Escape close it.  See eventPopup()
            # and typedPopup().
            if (isAEvent(ev, NAME_cursorRight) && previewHasSubmenuPopup(inner)) || (
                (
                    isAEvent(ev, NAME_cursorLeft) ||
                    ev.id == toInt(27) || ev.id == NAME_ESC
                ) && notNil(current.pullright)
            )
                postEvent(ev, current, DEFAULT)
            elseif (pref = isAEvent(ev, NAME_cursorLeft)) || isAEvent(ev, NAME_cursorRight)
                if pref
                    to = getPreviousChain(mb.members, mb.current)
                    to === nothing && (to = getTailChain(mb.members))
                else
                    to = getNextChain(mb.members, mb.current)
                    to === nothing && (to = getHeadChain(mb.members))
                end
                next = PopupObj(to)

                attributeObject(next, NAME_keyboard, ON)
                showPopupMenuBar(mb, next)

                emptyChain(next.members) || previewMenu(next, getHeadChain(next.members))
            elseif ev.id == toInt(27) || ev.id == NAME_ESC
                cancelMenuBar(mb, ev)
            else
                sw = getWindowGraphical(mb)

                postEvent(ev, current, DEFAULT)

                if mb.current.displayed == OFF
                    grabPointerWindow(sw, OFF)
                    focusWindow(sw, NIL, NIL, NIL, NIL)
                    deleteAttributeObject(mb, NAME_Stayup) # a click starts anew
                    @assign mb current NIL

                    notNil(current.selected_item) && sendPCE(current, NAME_execute, mb)
                    if !onFlag(mb, F_FREED | F_FREEING)
                        changedMenuBarButton(mb, current)
                    end
                end
            end
        else
            postEvent(ev, mb.current, DEFAULT)
        end

        S_menubar.lastx = ev.x
        S_menubar.lasty = ev.y

        return SUCCEED
    else
        if isDownEvent(ev)
            p = getPopupFromEventMenuBar(mb, ev)
            if p !== nothing && p.active == ON
                showPopupMenuBar(mb, p)
                postEvent(ev, mb.current, DEFAULT)
                focusCursorGraphical(mb, getClassVariableValueObject(p, NAME_cursor))
                S_menubar.lastx = ev.x
                S_menubar.lasty = ev.y

                return SUCCEED
            end
        end
    end

    S_menubar.lastx = ev.x
    S_menubar.lasty = ev.y

    return eventDialogItem(mb, ev)
end

# ── GEOMETRY ─────────────────────────────────────────────────────────────────────────

# PORT: menubar.c getHorStretchMenuBar
@pce function getHorStretchMenuBar(mb::MenuBar)::PceInt
    return ZERO
end

# PORT: menubar.c geometryMenuBar
@pce function geometryMenuBar(
    mb::MenuBar, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    wtot = 0
    cx = 0
    htot = 0

    ws_has_native_menubar(mb) && return geometryGraphical(mb, x, y, ZERO, ZERO)

    gap = valInt(mb.gap)

    @for_cell cell mb.buttons begin
        gr = Graphical(cell.value)

        ComputeGraphical(gr)
        wtot += valInt(gr.area.w) + gap
        htot = max(htot, valInt(gr.area.h))
    end

    wtot != 0 && (wtot -= gap)

    extragap = notDefault(w) && valInt(w) > wtot ? valInt(w) - wtot : 0

    @for_cell cell mb.buttons begin
        b = DialogItem(cell.value)

        if extragap != 0 && b.alignment == NAME_right
            cx += extragap
            extragap = 0
        end

        @assign b.area x toInt(cx)
        cx += valInt(b.area.w) + gap
    end

    cx != 0 && (cx -= gap)

    return geometryGraphical(mb, x, y, toInt(cx), toInt(htot))
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: menubar.c unlinkMenuBar
@pce function unlinkMenuBar(mb::MenuBar)::status
    ws_menubar_destroyed(mb)

    return unlinkDialogItem(mb)
end

# PORT: menubar.c clearMenuBar
# SYNC: 11.1.0 xpce 8abab2a5c
"""
Let go of the popups as ->delete does. <-current in particular: the popups usually go away with the bar's contents, and a freed popup left
there is freed for real by the next currentMenuBar().
"""
@pce function clearMenuBar(mb::MenuBar)::status
    if notNil(mb.current)
        current = mb.current

        current.displayed == ON && sendPCE(current, NAME_close)
        @assign mb current NIL
    end
    @for_cell cell mb.members begin
        p = PopupObj(cell.value)

        p.context == mb && @assign p context NIL
    end

    clearChain(mb.members)
    clearChain(mb.buttons)
    ws_menubar_changed(mb)

    return requestComputeGraphical(mb, DEFAULT)
end

# PORT: menubar.c appendMenuBar
"""
The bar keeps two chains: <-buttons, which it draws, and <-members, which the native menu bar walks (see
pce_menubar_popup()) and which ->key uses to step from one popup to the next. Both must come out in the same order, so
the insertion point is worked out once and used for both.
"""
@pce function appendMenuBar(
    mb::MenuBar, p::PopupObj, alignment::Name, before::PceAny
)::status
    bbutton = Button(NIL)

    memberChain(mb.members, p) && return SUCCEED

    if notDefault(before)
        @for_cell cell mb.buttons begin
            b2 = Button(cell.value)
            if before == b2.popup || before == b2.popup.name
                bbutton = b2
                break
            end
        end
    end

    if isNil(bbutton) && alignment != NAME_right
        # a left menu stays left of the right-aligned ones
        @for_cell cell mb.buttons begin
            b2 = Button(cell.value)

            if b2.alignment == NAME_right
                bbutton = b2
                break
            end
        end
    end

    b = Button(newObject(GD.ClassButton, p.name, NIL))
    labelDialogItem(b, p.label)
    insertBeforeChain(mb.members, p, isNil(bbutton) ? NIL : bbutton.popup)
    @assign p context mb

    insertBeforeChain(mb.buttons, b, bbutton)
    alignment == NAME_right && @assign b alignment NAME_right

    @assign b popup p
    obtainClassVariablesObject(mb)
    @assign b label_font mb.label_font
    @assign b pen mb.pen
    @assign b radius mb.radius
    sendPCE(p, NAME_format, getSlotObject(mb, NAME_format))
    ws_menubar_changed(mb)
    requestComputeGraphical(mb, DEFAULT)

    return SUCCEED
end

# PORT: menubar.c getMemberMenuBar
@pce function getMemberMenuBar(mb::MenuBar, obj::PceAny)::Union{Nothing, PopupObj}
    if isName(obj)
        @for_cell cell mb.members begin
            p = PopupObj(cell.value)
            p.name == obj && return p
        end
        return nothing
    elseif memberChain(mb.members, obj)
        return obj
    else
        return nothing
    end
end

# PORT: menubar.c deleteMenuBar
@pce function deleteMenuBar(mb::MenuBar, p::PopupObj)::status
    deleteChain(mb.members, p)

    @for_cell cell mb.buttons begin    # the button drawn for it goes too
        b = Button(cell.value)

        if b.popup == p
            deleteChain(mb.buttons, b)
            break
        end
    end

    mb.current == p && @assign mb current NIL
    p.context == mb && @assign p context NIL

    ws_menubar_changed(mb)
    requestComputeGraphical(mb, DEFAULT)

    return SUCCEED
end

# PORT: menubar.c activeMemberMenuBar
@pce function activeMemberMenuBar(mb::MenuBar, p::PopupObj, val::BoolObj)::status
    if p.active != val
        @CHANGING_GRAPHICAL mb begin
            @assign p active val
            changedMenuBarButton(mb, p)
        end
        ws_menubar_changed(mb)
    end

    return SUCCEED
end

# PORT: menubar.c allActiveMenuBar
@pce function allActiveMenuBar(mb::MenuBar, val::BoolObj)::status
    @CHANGING_GRAPHICAL mb begin
        @for_cell cell mb.members begin
            p = PopupObj(cell.value)
            @assign p active val
        end
        changedDialogItem(mb)
    end
    ws_menubar_changed(mb)

    return SUCCEED
end

# PORT: menubar.c onMenuBar
@pce function onMenuBar(mb::MenuBar, obj::PceAny)::status
    @for_cell cell mb.members sendPCE(cell.value, NAME_on, obj)

    return SUCCEED
end

# PORT: menubar.c offMenuBar
@pce function offMenuBar(mb::MenuBar, obj::PceAny)::status
    @for_cell cell mb.members sendPCE(cell.value, NAME_off, obj)

    return SUCCEED
end

# PORT: menubar.c allOnMenuBar
@pce function allOnMenuBar(mb::MenuBar, p::PopupObj)::status
    return sendPCE(p, NAME_allOn)
end

# PORT: menubar.c allOffMenuBar
@pce function allOffMenuBar(mb::MenuBar, p::PopupObj)::status
    return sendPCE(p, NAME_allOff)
end

# PORT: menubar.c currentMenuBar
@pce function currentMenuBar(mb::MenuBar, p::PopupObj)::status
    if mb.current != p
        changedMenuBarButton(mb, mb.current)
        notNil(mb.current) && @assign mb.current context NIL
        @assign mb current p
        notNil(p) && @assign p context mb
        notNil(p) && notNil(mb.button) && @assign mb.current button mb.button
        changedMenuBarButton(mb, mb.current)
        if isNil(p)
            sw = getWindowGraphical(mb)
            if sw !== nothing && !onFlag(sw, F_FREED | F_FREEING)
                focusWindow(sw, NIL, NIL, NIL, NIL)
            end
            onFlag(mb, F_FREED | F_FREEING) || deleteAttributeObject(mb, NAME_Stayup)
        end
    end

    return SUCCEED
end

# PORT: menubar.c lookMenuBar
@pce function lookMenuBar(mb::MenuBar, look::Name)::status
    if mb.look != look
        @assign mb look look
        @for_cell cell mb.buttons sendPCE(cell.value, NAME_look, look)
        @for_cell cell mb.members sendPCE(cell.value, NAME_look, look)

        requestComputeGraphical(mb, DEFAULT)
        if mb.displayed == ON
            @CHANGING_GRAPHICAL mb begin
                ComputeGraphical(mb)
                changedEntireImageGraphical(mb)
            end
        end
    end

    return SUCCEED
end

# PORT: menubar.c getNativeMenuBar
@pce function getNativeMenuBar(mb::MenuBar)::Union{Nothing, BoolObj}
    return ws_has_native_menubar(mb) ? ON : OFF
end

# ── ACCELERATORS ─────────────────────────────────────────────────────────────────────

# PORT: menubar.c assignAcceletatorsMenuBar
@pce function assignAcceletatorsMenuBar(mb::MenuBar)::status
    return assignAccelerators(mb.buttons, CtoName("\\e"), NAME_label)
end

# ── VISUAL ───────────────────────────────────────────────────────────────────────────

# PORT: menubar.c getContainsMenuBar
@pce function getContainsMenuBar(mb::MenuBar)::Union{Nothing, Chain}
    return mb.members
end

# PORT: menubar.c resetMenuBar
@pce function resetMenuBar(mb::MenuBar)::status
    if notNil(mb.current)
        sendPCE(mb.current, NAME_close)
        currentMenuBar(mb, NIL)
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: menubar.c T_activeMember as T_activeMember_menubar
const T_activeMember_menubar = ["popup=member:popup", "active=bool"]

# PORT: menubar.c T_geometry as T_geometry_menubar
const T_geometry_menubar = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: menubar.c T_append as T_append_menubar
const T_append_menubar = ["member=popup", "alignment=[{left,right}]", "before=[name|popup]"]

# Instance Variables

# PORT: menubar.c var_menuBar
const var_menuBar = vardecl[
    IV(NAME_members, "chain", IV_GET, NAME_organisation, "The pulldown menus"),
    IV(
        NAME_format, "{left,center,right}", IV_GET,
        NAME_appearance, "Format of labels in their box"
    ),
    IV(NAME_current, "popup*", IV_GET, NAME_event, "Currently visible popup"),
    IV(NAME_button, "button_name*", IV_NONE, NAME_event, "Button that caused me to start"),
    IV(NAME_buttons, "chain", IV_GET, NAME_repaint, "Chain holding the buttons"),
    IV(NAME_gap, "int", IV_GET, NAME_appearance, "Distance between buttons"),
    IV(NAME_radius, "int", IV_GET, NAME_appearance, "Radius for the buttons")
]

# Send Methods

# PORT: menubar.c send_menuBar
const send_menuBar = senddecl[
    SM(
        NAME_fontsChanged, 0, nothing, fontsChangedMenuBar,
        NAME_appearance, "The font changed in place: recompute"
    ),
    SM(NAME_compute, 0, nothing, computeMenuBar, DEFAULT, "Recompute the menu-bar"),
    SM(
        NAME_geometry, 4, T_geometry_menubar, geometryMenuBar,
        NAME_resize, "Resize menu-bar"
    ),
    SM(NAME_event, 1, "event", eventMenuBar, DEFAULT, "Process an event"),
    SM(
        NAME_initialise, 1, "name=[name]", initialiseMenuBar,
        DEFAULT, "Create from a label"
    ),
    SM(NAME_unlink, 0, nothing, unlinkMenuBar, DEFAULT, "Drop the native menu bar, if any"),
    SM(NAME_reset, 0, nothing, resetMenuBar, NAME_abort, "Reset menubar after an abort"),
    SM(
        NAME_key, 1, "key=name", keyMenuBar,
        NAME_accelerator, "Execute (first) menu_item with accelerator"
    ),
    SM(
        NAME_assignAccelerators, 0, nothing, assignAcceletatorsMenuBar,
        NAME_accelerator, "Assign accelerators for the items"
    ),
    SM(
        NAME_activeMember, 2, T_activeMember_menubar, activeMemberMenuBar,
        NAME_active, "(De)activate popup or name"
    ),
    SM(NAME_allActive, 1, "bool", allActiveMenuBar, NAME_active, "(De)activate all popups"),
    SM(
        NAME_allOff, 1, "member:popup", allOffMenuBar,
        NAME_active, "Deactivate all items of popup or name"
    ),
    SM(
        NAME_allOn, 1, "member:popup", allOnMenuBar,
        NAME_active, "Activate all items of popup or name"
    ),
    SM(
        NAME_off, 1, "name|menu_item", offMenuBar,
        NAME_active, "Deactivate menu_item or name"
    ),
    SM(NAME_on, 1, "name|menu_item", onMenuBar, NAME_active, "Activate menu_item or name"),
    SM(
        NAME_showPopup, 1, "popup", showPopupMenuBar,
        NAME_event, "Make popup <-current and ->open it"
    ),
    SM(
        NAME_append, 3, T_append_menubar, appendMenuBar,
        NAME_organisation, "Append a popup to the menubar"
    ),
    SM(
        NAME_clear, 0, nothing, clearMenuBar,
        NAME_organisation, "Remove all menus from the menu_bar"
    ),
    SM(
        NAME_delete, 1, "member:popup", deleteMenuBar,
        NAME_organisation, "Delete popup or name"
    ),
    SM(NAME_look, 1, "{xpce,win}", lookMenuBar, NAME_appearance, "Look-and-feel switch")
]

# Get Methods

# PORT: menubar.c get_menuBar
const get_menuBar = getdecl[
    GM(
        NAME_contains, 0, "any", nothing, getContainsMenuBar,
        DEFAULT, "Chain with popup menus contained"
    ),
    GM(
        NAME_reference, 0, "point", nothing, getReferenceMenuBar,
        DEFAULT, "Reference of first button"
    ),
    GM(
        NAME_popupFromEvent, 1, "popup", "event", getPopupFromEventMenuBar,
        NAME_event, "Find popup to open from event on menu_bar"
    ),
    GM(
        NAME_horStretch, 0, "0..", nothing, getHorStretchMenuBar,
        NAME_layout, "Stetchability (1)"
    ),
    GM(
        NAME_member, 1, "popup", "name|popup", getMemberMenuBar,
        NAME_organisation, "Find popup from name"
    ),
    GM(
        NAME_native, 0, "bool", nothing, getNativeMenuBar,
        NAME_look, "True if we use	native menu bars"
    )
]

# Resources

# PORT: menubar.c rc_menuBar
const rc_menuBar = classvardecl[
    RC(NAME_format, "name", "left", "Format items {left,center,right}"),
    RC(NAME_gap, "int", UXWIN("10", "5"), "Distance between buttons"),
    RC(NAME_look, RC_REFINE, UXWIN("xpce", "win"), nothing),
    RC(NAME_labelFont, "font", "normal", "Default font for labels"),
    RC(NAME_pen, "0..", "1", "Thickness of line around labels"),
    RC(NAME_radius, "0..", "0", "Rounding radius of the buttons"),
    RC(NAME_size, "size", "size(80,20)", "Minimum size for labels"),
    RC(
        NAME_native, "bool", UXWINMAC("@off", "@off", "@on"),
        "Use the native (MacOS) menu bar"
    )
]

# Class Declaration

# PORT: menubar.c menuBar_termnames
const menuBar_termnames = [NAME_label]

# PORT: menubar.c menuBar_decls
const menuBar_decls = ClassDecl(
    var_menuBar, send_menuBar, get_menuBar, rc_menuBar, 1, menuBar_termnames
)

# PORT: menubar.c makeClassMenuBar
@pce function makeClassMenuBar(class::Class)::status
    declareClass(class, menuBar_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaMenuBar))

    return SUCCEED
end
