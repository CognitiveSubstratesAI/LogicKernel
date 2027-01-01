# UPSTREAM: swipl-devel packages/xpce/src/evt/gesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: gesture.c aliveObj
@inline aliveObj(o)::Bool = isObject(o) && notNil(o) && !isFreedObj(o)

# PORT: gesture.c initialiseGesture
"""
A gesture describes a sequence of mouse-events, starting with a button-down upto the corresponding button-up event.
"""
@pce function initialiseGesture(g::Gesture, button::Name, modifier::Modifier)::status
    notDefault(button) && @assign g button button
    notDefault(modifier) && @assign g modifier modifier

    @assign g active ON
    @assign g status NAME_inactive
    @assign g cursor DEFAULT

    return obtainClassVariablesObject(g)
end

# PORT: gesture.c eventGesture
@pce function eventGesture(obj::PceAny, ev::EventObj)::status
    g = Gesture(obj)

    g.active == OFF && return FAIL

    if g.status == NAME_active && notNil(g.drag_scroll)
        tryDragScrollGesture(g, ev) && return SUCCEED

        if isAEvent(ev, NAME_wheel) || isAEvent(ev, NAME_horizontalWheel)
            gr = getScrollTarget(g, ev)
            gr !== nothing && return postEvent(ev, gr, DEFAULT)
        end
    end

    if isDownEvent(ev) && hasModifierEvent(ev, g.modifier) &&
        getButtonEvent(ev) == g.button &&
        (isNil(g.condition) || forwardReceiverCode(g.condition, g, ev)) &&
        sendPCE(g, NAME_verify, ev)
        @TRY sendPCE(g, NAME_initiate, ev)
        @assign g status NAME_active
        sendPCE(ev.window, NAME_focus, ev.receiver, g, g.cursor, getButtonEvent(ev))
        return SUCCEED
    elseif g.status != NAME_inactive
        if isDragEvent(ev)
            sendPCE(g, NAME_drag, ev)
            return SUCCEED
        elseif isUpEvent(ev) && getButtonEvent(ev) == g.button
            cancelDragScrollGesture(g)
            sendPCE(g, NAME_terminate, ev)
            @assign g status NAME_inactive
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: gesture.c succeedGesture
@pce function succeedGesture(g::Gesture, ev::EventObj)::status
    return SUCCEED
end

# PORT: gesture.c cancelGesture
"""
Cancel a gesture. Typically deals with click-gestures after the pointer has moved too far. The gesture undoes focus,
switches itself off and then reposts the initial event to see if another gesture wants to have the event. It posts the
event on which is was started. This is normally window<-current event. Hence the hack there. See `postEventWindow` for
further details.
"""
@pce function cancelGesture(g::Gesture, ev::EventObj)::status
    sw = PceWindow(ev.window)
    fe = sw.focus_event

    cancelDragScrollGesture(g)
    addCodeReference(fe)
    @assign g active OFF
    sendPCE(sw, NAME_focus, NIL)
    notNil(fe) && sendPCE(sw, NAME_event, fe)
    if ev != sw.focus_event
        addCodeReference(ev)
        oev = sw.current_event
        @assign sw current_event NIL
        sendPCE(sw, NAME_postEvent, ev)
        @assign sw current_event oev
        delCodeReference(ev)
    end
    @assign g active ON
    delCodeReference(fe)
    freeableObj(fe)
    @assign g status NAME_inactive

    return SUCCEED
end

# ── drag-scroll ───────────────────────────────────────

# PORT: gesture.c restrictAreaEvent
"""
Drag-scrolling. This deals with dragging the mouse out of the client-area. If the object is scrollable, we should scroll
the object and submit drag/move events.

This behaviour is required for pictures, editors and list_browsers. This suggests implementation at the level of devices.
This doesn't appear to be very attractive as a significant amount of context information is required and I don't want more
slots in class device.
"""
@pce function restrictAreaEvent(ev::EventObj, gr::Graphical)::status
    X, Y = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)
    dx, dy = 0, 0

    isDefault(gr) && (gr = Graphical(ev.receiver))
    get_xy_event(ev, gr, ON, X, Y) || return FAIL
    ex = valInt(X[])
    ey = valInt(Y[])
    aw = valInt(gr.area.w)
    ah = valInt(gr.area.h)

    if ex < 0
        dx = -ex
    elseif ex > aw
        dx = aw - ex
    end
    if ey < 0
        dy = -ey
    elseif ey > ah
        dy = ah - ey
    end

    dx != 0 && @assign ev x toNum(valNum(ev.x) + dx)
    dy != 0 && @assign ev y toNum(valNum(ev.y) + dy)

    return SUCCEED
end

# PORT: gesture.c getScrollTarget
@pce function getScrollTarget(g::Gesture, ev::EventObj)::Union{Nothing, Graphical}
    gr = Graphical(ev.receiver)

    if g.drag_scroll == NAME_device
        gr = Graphical(gr.device)
    elseif g.drag_scroll == NAME_search
        while true
            if hasSendMethodObject(gr, NAME_scrollHorizontal) ||
                hasSendMethodObject(gr, NAME_scrollVertical)
                break
            end
            gr = Graphical(gr.device)
            isNil(gr) && return nothing
        end
    end

    return gr
end

# PORT: gesture.c DRAGSCROLL_MARGIN
const DRAGSCROLL_MARGIN = 50

# PORT: gesture.c buttonDownGesture
"""
True if the button of the gesture is held according to `ev`. The gesture may still be active although the button was
released, e.g., if the up-event went elsewhere. The pointer leaving the window then generates an `area_exit` outside the
area, which must not start drag-scrolling.
"""
@pce function buttonDownGesture(g::Gesture, ev::EventObj)::Bool
    if g.button == NAME_left
        mask = BUTTON_ms_left
    elseif g.button == NAME_middle
        mask = BUTTON_ms_middle
    elseif g.button == NAME_right
        mask = BUTTON_ms_right
    else
        return true
    end

    return (valInt(ev.buttons) & mask) != 0
end

# PORT: gesture.c scrollMessage
@pce function scrollMessage(
    g::Gesture, ev::EventObj, client::Union{Nothing, Ref{PceAny}},
    Msg::Union{Nothing, Ref{PceAny}},
    Amount::Union{Nothing, Ref{PceInt}}
)::status
    X, Y = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

    if !(isDragEvent(ev) || isAEvent(ev, NAME_locMove) || isAEvent(ev, NAME_area)) ||
        !buttonDownGesture(g, ev)
        return FAIL
    end

    gr = getScrollTarget(g, ev)
    (gr === nothing || !aliveObj(gr)) && return FAIL
    get_xy_event(ev, gr, ON, X, Y) || return FAIL
    ex = valInt(X[])
    ey = valInt(Y[])
    aw = valInt(gr.area.w)
    ah = valInt(gr.area.h)

    @DEBUG NAME_dragScroll Cprintf(
        "Event on %s at %d,%d, area 0,0-%d,%d\n", pp(gr), ex, ey, aw, ah
    )

    if ex < 0 && ey >= 0 && ey <= ah && ex > -DRAGSCROLL_MARGIN
        msg = NAME_scrollHorizontal
        amount = toInt(-1)
    elseif ex > aw && ey >= 0 && ey <= ah && ex < aw + DRAGSCROLL_MARGIN
        msg = NAME_scrollHorizontal
        amount = toInt(1)
    elseif ey < 0 && ex >= 0 && ex <= aw && ey > -DRAGSCROLL_MARGIN
        msg = NAME_scrollVertical
        amount = toInt(-1)
    elseif ey > ah && ex >= 0 && ex <= aw && ey < ah + DRAGSCROLL_MARGIN
        msg = NAME_scrollVertical
        amount = toInt(1)
    else
        return FAIL
    end

    @DEBUG NAME_dragScroll (Msg === nothing && Cprintf("%s %s\n", pp(msg), pp(amount)))

    Msg !== nothing && (Msg[] = msg)
    Amount !== nothing && (Amount[] = amount)
    client !== nothing && (client[] = gr)

    return SUCCEED
end

# PORT: gesture.c validDragScrollGesture
"""
The drag-scroll timer keeps running until the button goes up. If the up-event never arrives (e.g., the window is destroyed
while dragging or the release happens outside our windows), the timer may fire on an object that no longer exists. Verify
the target before scrolling.
"""
@pce function validDragScrollGesture(g::Gesture)::Bool
    ev = g.drag_scroll_event

    return aliveObj(ev) && aliveObj(ev.receiver) && aliveObj(ev.window)
end

# PORT: gesture.c scrollGesture
@pce function scrollGesture(g::Gesture)::status
    msg, rgr = Ref{PceAny}(nothing), Ref{PceAny}(nothing)
    amount = Ref{PceInt}(ZERO)
    dir = NAME_forwards

    if !validDragScrollGesture(g)
        cancelDragScrollGesture(g)
        return FAIL
    end

    scrollMessage(g, g.drag_scroll_event, rgr, msg, amount) || return FAIL
    if valInt(amount[]) < 0
        dir = NAME_backwards
        amount[] = toInt(-valInt(amount[]))
    end

    gr = Graphical(rgr[])
    if hasSendMethodObject(gr, msg[]) && sendPCE(gr, msg[], dir, NAME_line, amount[])
        ev = EventObj(getCloneObject(g.drag_scroll_event)) # TBD: optimise?

        @DEBUG NAME_dragScroll Cprintf(
            "Drag event = %s, receiver %s\n", pp(ev.id), pp(ev.receiver)
        )

        ComputeGraphical(gr)
        restrictAreaEvent(ev, gr)                          # Normalise to area of rec
        sendPCE(g, NAME_drag, ev)
        doneObject(ev)
    end

    return SUCCEED
end

# PORT: gesture.c cancelDragScrollGesture
@pce function cancelDragScrollGesture(g::Gesture)::status
    if notNil(g.drag_scroll_timer)
        stopTimer(g.drag_scroll_timer)
        @assign g drag_scroll_timer NIL
    end

    @assign g drag_scroll_event NIL

    return SUCCEED
end

# PORT: gesture.c tryDragScrollGesture
@pce function tryDragScrollGesture(g::Gesture, ev::EventObj)::status
    doscroll = scrollMessage(g, ev, nothing, nothing, nothing)

    if doscroll
        if isNil(g.drag_scroll_event)
            @assign g drag_scroll_timer newObject(
                GD.ClassTimer, toNum(0.06),                # TBD
                newObject(GD.ClassMessage, g, NAME_scroll)
            )
            startTimer(g.drag_scroll_timer, NAME_repeat, DEFAULT)
            @assign g drag_scroll_event getCloneObject(ev)
        end
    else
        cancelDragScrollGesture(g)
    end

    return doscroll
end

# ── class declaration ─────────────────────────────────

# PORT: gesture.c T_initialise as T_initialise_gesture
const T_initialise_gesture = [
    "button=[button_name]", "modifier=[modifier]"
]

# PORT: gesture.c var_gesture
const var_gesture = vardecl[
    IV(NAME_button, "button_name", IV_GET, NAME_event, "Mouse button to initiate on"),
    IV(
        NAME_modifier, "modifier", IV_BOTH,
        NAME_event, "Key modifiers (shift, control and/or meta)"
    ),
    IV(NAME_condition, "code*", IV_BOTH, NAME_event, "Additional conditions"),
    IV(NAME_status, "{active,inactive}", IV_BOTH, NAME_status, "Current status"),
    IV(NAME_cursor, "[cursor]", IV_BOTH, NAME_cursor, "Cursor while active"),
    IV(
        NAME_dragScroll, "{self,device,search}*", IV_BOTH,
        NAME_scroll, "Scroll if dragged outside area"
    ),
    IV(
        NAME_dragScrollTimer, "timer*", IV_GET,
        NAME_scroll, "Timer used for drag-scrolling"
    ),
    IV(NAME_dragScrollEvent, "event*", IV_GET, NAME_scroll, "Lat event in drag-scrolling")
]

# PORT: gesture.c send_gesture
const send_gesture = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_gesture, initialiseGesture,
        DEFAULT, "Create from button and modifier"
    ),
    SM(
        NAME_cancel, 1, "event", cancelGesture,
        NAME_cancel, "Cancel this gesture and try the next"
    ),
    SM(
        NAME_drag, 1, "event", succeedGesture,
        NAME_event, "Mouse has been dragged (just succeeds)"
    ),
    SM(NAME_event, 1, "event", eventGesture, NAME_event, "Handle an event"),
    SM(
        NAME_initiate, 1, "event", succeedGesture,
        NAME_event, "Initiate the gesture (just succeeds)"
    ),
    SM(
        NAME_terminate, 1, "event", succeedGesture,
        NAME_event, "Mouse button went up (just succeeds)"
    ),
    SM(
        NAME_verify, 1, "event", succeedGesture,
        NAME_event, "Verify additional conditions (just succeeds)"
    ),
    SM(
        NAME_scroll, 0, nothing, scrollGesture,
        NAME_scroll, "Scroll client and issue ->drag"
    )
]

# PORT: gesture.c rc_gesture
const rc_gesture = classvardecl[
    RC(NAME_button, "button_name", "left", "Active on which button?"),
    RC(NAME_cursor, "[cursor]", "@default", "Cursor while active"),
    RC(NAME_modifier, "modifier", "", "Condition on shift, control and meta"),
    RC(
        NAME_dragScroll, "{self,device,search}*", "@nil",
        "Automatically scroll window while dragging outside"
    ),
    RC(NAME_repeatInterval, "num", "0.06", "Scrolling speed for ->drag_scroll'ing")
]

# PORT: gesture.c get_gesture
const get_gesture = nothing

# PORT: gesture.c gesture_termnames
const gesture_termnames = Name[NAME_button, NAME_modifier]

# PORT: gesture.c gesture_decls
const gesture_decls = ClassDecl(
    var_gesture, send_gesture, get_gesture, rc_gesture, 2, gesture_termnames
)

# PORT: gesture.c makeClassGesture
@pce function makeClassGesture(class::Class)::status
    return declareClass(class, gesture_decls)
end
