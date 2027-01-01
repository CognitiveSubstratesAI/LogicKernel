# UPSTREAM: swipl-devel packages/xpce/src/evt/popupgesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: popupgesture.c initialisePopupGesture
@pce function initialisePopupGesture(
    g::PopupGesture, popup::PopupObj, button::Name, modifier::Modifier
)::status
    isDefault(popup) && (popup = PopupObj(NIL))

    initialiseGesture(g, button, modifier)
    @assign g popup popup

    return SUCCEED
end

# PORT: popupgesture.c cancelPopupGesture
@pce function cancelPopupGesture(g::PopupGesture, ev::EventObj)::status
    @assign g current NIL
    @assign g context NIL

    return cancelGesture(g, ev)
end

# PORT: popupgesture.c updatePopupGesture
@pce function updatePopupGesture(g::PopupGesture, ev::EventObj)::status
    rec = getMasterEvent(ev)

    @DEBUG NAME_popup Cprintf("updatePopupGesture(): rec=%s\n", pp(rec))

    if notNil(g.popup)
        if instanceOfObject(g.popup, GD.ClassFunction)
            v = getForwardReceiverFunction(g.popup, rec, rec, ev)
            v === nothing && return FAIL
            v = checkType(v, nameToType(NAME_popup), g)
            v === nothing && return FAIL
            p = PopupObj(v)
        else
            p = g.popup
        end
    else
        v = getPCE(rec, NAME_popup)
        (v === nothing || !instanceOfObject(v, GD.ClassPopup)) && return FAIL
        p = PopupObj(v)
    end

    @assign g current p
    isNil(g.context) && @assign g context (notNil(p.context) ? p.context : rec)

    sendPCE(p, NAME_update, g.context)

    if p.active == OFF || emptyChain(p.members)
        sendPCE(g, NAME_cancel, ev)
        return FAIL
    end

    return SUCCEED
end

"The changing statics of popupgesture.c."
mutable struct popupgesture_state
    any_shift::Union{Nothing, Modifier}     # emulatedPopupModifier(): control, whatever Shift does
    popupgesture_state() = new(nothing)
end
const S_popupgesture = popupgesture_state()

# PORT: popupgesture.c emulatedPopupModifier
# SYNC 11.0.4: 09ba5b65b
"A gesture that does not care about Shift does not care about it for the emulated click either."
@pce function emulatedPopupModifier(m::Modifier)::Modifier
    S = S_popupgesture
    isDefault(m.shift) || return GD.MODIFIER_control

    if S.any_shift === nothing
        S.any_shift = newObject(GD.ClassModifier, DEFAULT, NAME_down, NAME_up)
        protectObject(S.any_shift)
    end

    return S.any_shift
end

# PORT: popupgesture.c dispatchPopupGesture
# SYNC 11.0.4: 09ba5b65b, 73ec70ba9
"""
On MacOS, Control-left-click is the documented alternative for the secondary click. See `isPopupEvent`. A gesture only
tests <-button and <-modifier while matching the down event: ->event below deals with the up event itself and drag events
are button independent. That allows us to run the normal gesture machinery with <-button and <-modifier set to the click
that actually arrived, rather than duplicating the activation sequence here.
"""
@pce function dispatchPopupGesture(g::PopupGesture, ev::EventObj)::status
    m = g.modifier

    if g.button == NAME_right && isDownEvent(ev) && isPopupEvent(ev) &&
        getButtonEvent(ev) != NAME_right &&
        m.shift != NAME_down &&                             # Control is the emulation, so
        m.meta != NAME_down &&                              # a gesture asking for another
        m.gui != NAME_down                                  # modifier is not emulated
        button = g.button

        addCodeReference(m)                                 # g may hold the only reference
        @assign g button getButtonEvent(ev)
        @assign g modifier emulatedPopupModifier(m)
        rc = eventGesture(g, ev)
        @assign g button button
        @assign g modifier m
        delCodeReference(m)

        return rc
    end

    return eventGesture(g, ev)
end

# PORT: popupgesture.c open_popup_below
"""
Open the popup for `ev`. A popup of a button is aligned below the button, as the popups of a menu_bar; otherwise it opens
at the pointer.
"""
@pce function open_popup_below(g::PopupGesture, rec::Graphical)::Nothing
    pos = tempObject(GD.ClassPoint, ZERO, rec.area.h)
    bw = rec.area.w

    if valInt(g.current.value_width) < valInt(bw)
        sendPCE(g.current, NAME_valueWidth, bw)            # at least as wide
    end
    sendPCE(g.current, NAME_open, rec, pos, OFF, OFF, ON)
    considerPreserveObject(pos)
end

# PORT: popupgesture.c open_popup
@pce function open_popup(g::PopupGesture, ev::EventObj)::Nothing
    rec = ev.receiver

    if instanceOfObject(rec, GD.ClassButton) && Button(rec).popup == g.current
        open_popup_below(g, rec)
    else
        sendPCE(g.current, NAME_open, rec, getAreaPositionEvent(ev, DEFAULT))
    end
end

# PORT: popupgesture.c eventPopupGesture
@pce function eventPopupGesture(g::PopupGesture, ev::EventObj)::status
    if g.status == NAME_active && isUpEvent(ev)
        sw = getWindowGraphical(ev.receiver)
        sw === nothing && (sw = PceWindow(ev.window))

        if notNil(g.current) && g.current.displayed == OFF
            open_popup(g, ev)
            attributeObject(g, NAME_Stayup, ON)
            grabPointerWindow(sw, ON)
            focusWindow(sw, ev.receiver, g, g.cursor, NIL)
        elseif valInt(getClickTimeEvent(ev)) < 400 &&
            getAttributeObject(g, NAME_Stayup) != ON
            attributeObject(g, NAME_Stayup, ON)
            grabPointerWindow(sw, ON)
            focusWindow(sw, ev.receiver, g, g.cursor, NIL)
        else
            sendPCE(g, NAME_terminate)
            if isNil(g.current)
                grabPointerWindow(sw, OFF)
                focusWindow(sw, NIL, NIL, NIL, NIL)
                deleteAttributeObject(g, NAME_Stayup)
                @assign g status NAME_inactive
            end
        end

        return SUCCEED
    elseif notNil(g.current) && g.current.displayed == ON
        rc = postEvent(ev, g.current, DEFAULT)

        # A stay-up popup closed by the keyboard: Return selected an item or Escape cancelled. There is no up event to
        # terminate.
        if isAEvent(ev, NAME_keyboard) && notNil(g.current) && g.current.displayed == OFF
            context = g.context
            current = g.current

            sw = getWindowGraphical(ev.receiver)
            sw === nothing && (sw = PceWindow(ev.window))

            @assign g context NIL
            @assign g current NIL
            deleteAttributeObject(g, NAME_Stayup)
            @assign g status NAME_inactive
            grabPointerWindow(sw, OFF)
            focusWindow(sw, NIL, NIL, NIL, NIL)
            notNil(current.selected_item) && sendPCE(current, NAME_execute, context)

            return SUCCEED
        end

        return rc
    end

    dispatchPopupGesture(g, ev) && return SUCCEED

    if g.status == NAME_active && isAEvent(ev, NAME_keyboard)
        @TRY updatePopupGesture(g, ev)
        key = characterName(ev)

        if sendPCE(g.current, NAME_key, key)
            context = g.context
            current = g.current

            @assign g context NIL
            @assign g current NIL
            sendPCE(current, NAME_execute, context)

            return SUCCEED
        else
            sendPCE(g, NAME_cancel, ev)
        end
    end

    return FAIL
end

# PORT: popupgesture.c verifyPopupGesture
@pce function verifyPopupGesture(g::PopupGesture, ev::EventObj)::status
    return updatePopupGesture(g, ev)
end

# PORT: popupgesture.c initiatePopupGesture
@pce function initiatePopupGesture(g::PopupGesture, ev::EventObj)::status
    if isNil(g.max_drag_distance)
        open_popup(g, ev)
        postEvent(ev, g.current, DEFAULT)
    end

    return SUCCEED
end

# PORT: popupgesture.c dragPopupGesture
@pce function dragPopupGesture(g::PopupGesture, ev::EventObj)::status
    if notNil(g.current) && g.current.displayed == ON
        @DEBUG NAME_popup Cprintf("Posting drag to %s\n", pp(g.current))
        return postEvent(ev, g.current, DEFAULT)
    else
        if notNil(g.max_drag_distance)
            sw = ev.window

            if instanceOfObject(sw, GD.ClassWindow) &&
                valInt(getDistanceEvent(PceWindow(sw).focus_event, ev)) >
               valInt(g.max_drag_distance)
                sendPCE(g, NAME_cancel, ev)
            end
        end
    end

    return FAIL
end

# PORT: popupgesture.c terminatePopupGesture
"""
To avoid dangling references, the context and current are first copied to local variables.
"""
@pce function terminatePopupGesture(g::PopupGesture, ev::EventObj)::status
    context = g.context
    current = g.current

    if notNil(current)
        postEvent(ev, current, DEFAULT)
        if current.displayed == OFF                        # for stayup
            sw = getWindowGraphical(ev.receiver)
            sw === nothing && (sw = PceWindow(ev.window))

            @assign g context NIL
            @assign g current NIL
            grabPointerWindow(sw, OFF)
            sendPCE(current, NAME_execute, context)
            focusWindow(sw, NIL, NIL, NIL, NIL)
        end
    end

    return SUCCEED
end

# ── class declaration ─────────────────────────────────

# PORT: popupgesture.c T_initialise as T_initialise_popupgesture
const T_initialise_popupgesture = [
    "popup=[popup|function]", "button=[button_name]", "modifier=[modifier]"
]

# PORT: popupgesture.c var_popupGesture
const var_popupGesture = vardecl[
    IV(NAME_popup, "popup|function*", IV_BOTH, NAME_popup, "Popup displayed"),
    IV(NAME_current, "popup*", IV_NONE, NAME_popup, "Currently visible popup"),
    IV(NAME_context, "any", IV_BOTH, NAME_context, "Context to be send with the ->execute"),
    IV(
        NAME_maxDragDistance, "int*", IV_BOTH,
        NAME_cancel, "Cancel after dragging this far"
    )
]

# PORT: popupgesture.c send_popupGesture
const send_popupGesture = senddecl[
    SM(NAME_drag, 1, "event", dragPopupGesture, DEFAULT, "Pass drag events to popup"),
    SM(
        NAME_initialise, 3, T_initialise_popupgesture, initialisePopupGesture,
        DEFAULT, "Create from popup, button and modifier"
    ),
    SM(NAME_initiate, 1, "event", initiatePopupGesture, DEFAULT, "Show popup"),
    SM(
        NAME_terminate, 1, "event", terminatePopupGesture,
        DEFAULT, "Unshow popup and execute selected item"
    ),
    SM(
        NAME_verify, 1, "event", verifyPopupGesture,
        DEFAULT, "Verify popup can be activated"
    ),
    SM(
        NAME_cancel, 1, "event", cancelPopupGesture,
        NAME_cancel, "Cancel this gesture and try the next"
    ),
    SM(NAME_event, 1, "event", eventPopupGesture, NAME_accelerator, "Handle accelerators")
]

# PORT: popupgesture.c rc_popupGesture
const rc_popupGesture = classvardecl[
    RC(NAME_button, "button_name", "right", "Active on which button (right)"),
    RC(NAME_cursor, "cursor", "arrow", "Cursor while active"),
    RC(NAME_modifier, "modifier", "", "Condition on shift, control and meta"),
    RC(NAME_maxDragDistance, "int*", "5", "Cancel after dragging this far")
]

# PORT: popupgesture.c get_popupGesture
const get_popupGesture = nothing

# PORT: popupgesture.c popupGesture_termnames
const popupGesture_termnames = Name[NAME_popup, NAME_button, NAME_modifier]

# PORT: popupgesture.c popupGesture_decls
const popupGesture_decls = ClassDecl(
    var_popupGesture,
    send_popupGesture,
    get_popupGesture,
    rc_popupGesture,
    3,
    popupGesture_termnames
)

# PORT: popupgesture.c makeClassPopupGesture
@pce function makeClassPopupGesture(class::Class)::status
    return declareClass(class, popupGesture_decls)
end

# PORT: popupgesture.c postPopupGestureEvent
"""
Run the popup gesture for a down event of any button, e.g. a left click on the popup marker of a button. See
`dispatchPopupGesture` for why only the down event needs to match.
"""
@pce function postPopupGestureEvent(ev::EventObj)::status
    g = PopupGesture(popupGesture())
    button = g.button

    @assign g button getButtonEvent(ev)
    rc = sendPCE(g, NAME_event, ev)
    @assign g button button

    return rc
end

# PORT: popupgesture.c keyboardPopupGesture
"""
Open the popup of `rec`, a button, from the keyboard, as a stay-up popup with an item previewed. The keyboard then
operates it: see `eventPopupGesture` and `eventWindow`.
"""
@pce function keyboardPopupGesture(rec::Graphical)::status
    g = PopupGesture(popupGesture())

    g.status == NAME_active && return FAIL
    (sw = getWindowGraphical(rec)) === nothing && return FAIL
    v = getPCE(rec, NAME_popup)
    (v === nothing || !instanceOfObject(v, GD.ClassPopup)) && return FAIL
    p = PopupObj(v)

    @assign g current p
    @assign g context (notNil(p.context) ? p.context : rec)
    sendPCE(p, NAME_update, g.context)
    if p.active == OFF || emptyChain(p.members)
        @assign g current NIL
        @assign g context NIL
        return FAIL
    end

    attributeObject(p, NAME_keyboard, ON)
    open_popup_below(g, rec)
    if p.displayed != ON
        @assign g current NIL
        @assign g context NIL
        return FAIL
    end
    if isNil(p.preview)
        @for_cell cell p.members begin
            mi = MenuItem(cell.value)

            if mi.active == ON
                previewMenu(p, mi)
                break
            end
        end
    end
    @assign g status NAME_active
    attributeObject(g, NAME_Stayup, ON)
    grabPointerWindow(sw, ON)
    focusWindow(sw, rec, g, g.cursor, NIL)

    return SUCCEED
end

# PORT: popupgesture.c popupGesture
@pce function popupGesture()::Recogniser
    if !isdefined(GD, :GESTURE_popup)
        GD.GESTURE_popup = globalObject(NAME_PopupGesture, GD.ClassPopupGesture)
    end

    return Recogniser(GD.GESTURE_popup)
end
