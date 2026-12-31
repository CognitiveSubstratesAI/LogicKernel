# UPSTREAM: swipl-devel packages/xpce/src/evt/event.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: event.c pointer_state
"""
The state of a pointing device: the defaults for its next event and its multiclick detection. Each input_device that
generates events has one, so the mouse, a pen and the fingers on a touch screen do not disturb each other. The keyboard has
no position. A keyboard event uses and updates the state of the last pointer device. All states are linked, see
`unlinkedWindowEvent`.
"""
mutable struct pointer_state <: PointerState
    next::Union{Nothing, pointer_state}                    # next in pointer_states
    device::InputDevice                                    # device we belong to
    window::PceAny                                         # <-window of the last event
    frame::PceAny                                          # <-frame of the last event
    x::PceInt                                              # position of the last event
    y::PceInt
    buttons::PceInt                                        # <-buttons of the last event
    down_bts::PceInt                                       # multiclick detection
    down_x::Int
    down_y::Int
    down_time::Int
    click_type::Int
end

mutable struct event_state
    pointer_states::Union{Nothing, pointer_state}          # all states
    last_pointer::Union{Nothing, InputDevice}              # device of last non-key event
    last_time::UInt
    multi_click_time::Int
    multi_click_diff::Int
    loc_still_posted::Bool
    host_last_time::Int
    loc_still_time::Int
    # the statics of wheelStepsEvent()
    last_rec::PceAny                                       # only compared
    last_id::PceAny
    residue::Float64
end
const S_event = event_state(
    nothing, nothing, UInt(0), 400, 4, true, 0, 400, nothing, nothing, 0.0
)

# PORT: event.c lastPointerDevice
@pce function lastPointerDevice()::InputDevice
    d = S_event.last_pointer
    d !== nothing && return d
    isdefined(GD, :DEVICE_mouse) || realiseClass(GD.ClassInputDevice)      # no events yet

    return GD.DEVICE_mouse
end

# PORT: event.c pointerState
"""
The state of `d` or, for a device without a position such as the keyboard or a gamepad, that of the last pointer.
"""
@pce function pointerState(d::InputDevice)::pointer_state
    isPointerDevice(d) || (d = lastPointerDevice())

    if d.pointer === nothing
        ps = pointer_state(
            S_event.pointer_states, d, NIL, NIL, ZERO, ZERO, ZERO, ZERO, -1000, -1000, 0,
            CLICK_TYPE_triple
        )
        S_event.pointer_states = ps
        d.pointer = ps
    end

    return d.pointer
end

# PORT: event.c freePointerStateDevice
"Called if `d` is destroyed."
@pce function freePointerStateDevice(d::InputDevice)::Nothing
    ps = d.pointer

    if S_event.last_pointer !== nothing && S_event.last_pointer == d
        S_event.last_pointer = nothing
    end
    if ps !== nothing
        prev::Union{Nothing, pointer_state} = nothing
        p = S_event.pointer_states
        while p !== nothing
            if p === ps
                prev === nothing ? (S_event.pointer_states = p.next) : (prev.next = p.next)
                break
            end
            prev = p
            p = p.next
        end
        d.pointer = nothing
    end
end

# PORT: event.c isKeyboardEventId
@pce function isKeyboardEventId(id::PceAny)::Bool
    isInteger(id) && return true                           # a character

    node = getNodeEventTree(GD.EventTree, id)
    kbd = getNodeEventTree(GD.EventTree, NAME_keyboard)

    return node !== nothing && kbd !== nothing && isAEventNode(node, kbd)
end

# PORT: event.c initialiseEvent
"C declares `id` as a Name, but a character is a number."
@pce function initialiseEvent(
    e::EventObj, id::PceAny, window::PceAny, x::PceInt, y::PceInt, bts::PceInt,
    time::PceInt,
    device::InputDevice
)::status
    t = isDefault(time) ? UInt(0) : valInt(time) % UInt

    # C: initialiseProgramObject(e). The first slot of an event is its <-frame, so what that stores is an integer in this slot,
    # until the assign below.
    e.frame = TaggedNum(ZERO.u | D_SYSTEM)

    parent = EventObj(getValueVar(GD.EVENT))

    if isDefault(device)
        if notNil(parent)
            device = parent.device
        elseif isKeyboardEventId(id)
            device = GD.DEVICE_keyboard
        else
            device = lastPointerDevice()
        end
    end
    ps = pointerState(device)

    if notNil(parent)
        isDefault(x) && (x = parent.x)
        isDefault(y) && (y = parent.y)
        isDefault(bts) && (bts = parent.buttons)
        isDefault(window) && (window = parent.window)
        isDefault(time) && (t = maxPCE(S_event.last_time, parent.time))
    else
        isDefault(x) && (x = ps.x)
        isDefault(y) && (y = ps.y)
        isDefault(bts) && (bts = ps.buttons)
        isDefault(window) && (window = ps.window)
        isDefault(time) && (t = S_event.last_time)
    end

    S_event.host_last_time = mclock()
    S_event.last_time = t
    ps.buttons = bts                                       # save these values
    ps.x = x
    ps.y = y
    isPointerDevice(device) && (S_event.last_pointer = device)

    fr::PceAny = NIL
    if instanceOfObject(window, GD.ClassWindow)
        fr = getFrameWindow(window, OFF)
    elseif instanceOfObject(window, GD.ClassFrame)
        fr = window
    else
        Cprintf("Event window is nor window nor frame: %s\n", pp(window))
    end

    @assign e frame fr
    @assign e window window
    @assign e receiver window
    @assign e id id
    @assign e x x
    @assign e y y
    @assign e buttons bts
    @assign e rotation NIL
    @assign e device device
    @assign e detail NIL
    e.time = t

    if isDownEvent(e)
        clt = CLICK_TYPE_single
        px = valFloor(x)
        py = valFloor(y)

        @DEBUG NAME_multiclick Cprintf(
            "t: %ld (%ld), x: %d (%d), y: %d (%d) --> ", t, ps.down_time, px, ps.down_x, py,
            ps.down_y
        )

        if valInt(e.buttons) & CLICK_TYPE_mask == CLICK_TYPE_double
            if ps.click_type == CLICK_TYPE_single
                clt = CLICK_TYPE_double
            elseif ps.click_type == CLICK_TYPE_double
                clt = CLICK_TYPE_triple
            else
                clt = CLICK_TYPE_single
            end
            e.buttons = toInt(valInt(e.buttons) & ~CLICK_TYPE_mask)
        else
            down_time = ps.down_time % UInt
            if t >= down_time &&                           # not before the last one
                t - down_time < S_event.multi_click_time &&
                abs(ps.down_x - px) <= S_event.multi_click_diff &&
                abs(ps.down_y - py) <= S_event.multi_click_diff &&
                valInt(ps.down_bts) & BUTTON_mask == valInt(bts) & BUTTON_mask &&
                ps.window == window
                if ps.click_type == CLICK_TYPE_single
                    clt = CLICK_TYPE_double
                elseif ps.click_type == CLICK_TYPE_double
                    clt = CLICK_TYPE_triple
                end
            end
        end

        ps.click_type = clt
        @assign e buttons toInt(valInt(e.buttons) | clt)

        @DEBUG NAME_multiclick Cprintf("%s\n", strName(getMulticlickEvent(e)))

        ps.down_bts = bts
        ps.down_time = t % Int
        ps.down_x = px
        ps.down_y = py
    elseif isUpEvent(e)
        @assign e buttons toInt(valInt(e.buttons) | ps.click_type)
    end

    onFlag(window, F_FREED | F_FREEING) || (ps.window = window)

    if S_event.loc_still_posted
        if isAEvent(e, NAME_locMove)
            @DEBUG NAME_locStill Cprintf("Re-enabled loc-still on %s\n", pp(e.id))
            S_event.loc_still_posted = false
        end
    elseif isAEvent(e, NAME_area) || isAEvent(e, NAME_deactivateKeyboardFocus)
        @DEBUG NAME_locStill Cprintf("Disabled loc-still on %s\n", pp(e.id))
        S_event.loc_still_posted = true
    end

    return SUCCEED
end

# PORT: event.c setFrameEvent
"""
The window system sets the <-frame of an event to the frame in which it happened. This may differ from the frame of the
<-window if the window grabs the pointer, e.g., while the combo box of a text_item is shown. The <-x and <-y are relative
to this frame.
"""
@pce function setFrameEvent(ev::EventObj, fr::FrameObj)::Nothing
    @assign ev frame fr
    pointerState(ev.device).frame = fr
end

# PORT: event.c considerLocStillEvent
@pce function considerLocStillEvent()::Nothing
    if !S_event.loc_still_posted
        now = mclock()

        if now - S_event.host_last_time < S_event.loc_still_time
            @DEBUG NAME_locStill Cprintf(
                "TimeDiff = %d (ignored)\n", now - S_event.host_last_time
            )
            return nothing
        end

        pceMTTryLock() || return nothing

        ps = pointerState(lastPointerDevice())
        last_window = ps.window
        last_frame = ps.frame
        if instanceOfObject(last_window, GD.ClassWindow) &&
            !onFlag(last_window, F_FREED | F_FREEING) &&
            valInt(ps.x) > 0 && valInt(ps.y) > 0
            @ServiceMode is_service_window(last_window) begin
                mark = markAnswerStack()

                e = EventObj(
                    newObject(
                        GD.ClassEvent, NAME_locStill, last_window, ps.x, ps.y, ps.buttons,
                        toInt(S_event.last_time % Int + now - S_event.host_last_time),
                        ps.device
                    )
                )
                if isProperObject(last_frame) &&
                    instanceOfObject(last_frame, GD.ClassFrame) &&
                    !onFlag(last_frame, F_FREED | F_FREEING)
                    @assign e frame last_frame             # see setFrameEvent()
                end
                addCodeReference(e)
                postNamedEvent(e, last_window, DEFAULT, NAME_postEvent)
                delCodeReference(e)
                freeableObj(e)

                rewindAnswerStack(mark, NIL)
            end
        end

        S_event.loc_still_posted = true
        pceMTUnlock()
    end
end

# PORT: event.c WindowOfLastEvent
@pce function WindowOfLastEvent()::Union{Nothing, PceWindow}
    last_window = pointerState(lastPointerDevice()).window

    if !isProperObject(last_window)
        Cprintf("Warning: last_window = %s\n", pp(last_window))
        return nothing
    end

    instanceOfObject(last_window, GD.ClassWindow) && return last_window

    return nothing
end

# PORT: event.c unlinkedWindowEvent
@pce function unlinkedWindowEvent(sw::PceAny)::Nothing
    ps = S_event.pointer_states
    while ps !== nothing
        sw == ps.window && (ps.window = NIL)
        ps = ps.next
    end
end

# PORT: event.c getConvertEvent
"Convert @default to the current event."
@pce function getConvertEvent(class::Class, def::PceAny)::Union{Nothing, EventObj}
    if isDefault(def)
        ev = getValueVar(GD.EVENT)

        ev !== nothing && instanceOfObject(ev, GD.ClassEvent) && return ev     # @event
    end

    return nothing
end

# PORT: event.c setLastEventTime
@pce function setLastEventTime(time::UInt)::Nothing
    S_event.last_time = time
end

# PORT: event.c getTimeEvent
@pce function getTimeEvent(ev::EventObj, ev2::EventObj)::PceInt
    if notDefault(ev2)
        return toInt((ev2.time - ev.time) % Int)
    else
        return toInt(ev.time % UInt(PCE_MAX_INT))
    end
end

# PORT: event.c isAEvent
@pce function isAEvent(e::EventObj, id::PceAny)::status
    isInteger(id) && return e.id == id

    if isInteger(e.id)
        c = valInt(e.id)

        if valInt(e.buttons) & BUTTON_meta != 0
            nm = NAME_meta
        elseif c < 32 || c == 127
            nm = NAME_control
        elseif c >= 32
            nm = NAME_printable
        else
            return FAIL
        end
    elseif isName(e.id)
        nm = Name(e.id)
    else
        return FAIL
    end

    sb = getNodeEventTree(GD.EventTree, nm)
    sb === nothing && return FAIL
    super = getNodeEventTree(GD.EventTree, id)
    super === nothing && return FAIL

    return isAEventNode(sb, super)
end

# PORT: event.c eventName
@pce function eventName(name::Name)::status
    isdefined(GD, :EventTree) || realiseClass(GD.ClassEvent)

    return getNodeEventTree(GD.EventTree, name) !== nothing
end

# PORT: event.c allButtonsUpLastEvent
@pce function allButtonsUpLastEvent()::status
    if valInt(pointerState(lastPointerDevice()).buttons) &
       (BUTTON_ms_left | BUTTON_ms_middle | BUTTON_ms_right) != 0
        return FAIL
    end

    return SUCCEED
end

# PORT: event.c allButtonsUpEvent
@pce function allButtonsUpEvent(e::EventObj)::status
    if valInt(e.buttons) & (
        BUTTON_ms_left | BUTTON_ms_middle | BUTTON_ms_right | BUTTON_ms_button4 |
        BUTTON_ms_button5
    ) != 0
        return FAIL
    end

    return SUCCEED
end

# PORT: event.c isUpEvent
@pce function isUpEvent(e::EventObj)::status
    return isName(e.id) && (
        equalName(e.id, NAME_msLeftUp) ||
        equalName(e.id, NAME_msMiddleUp) ||
        equalName(e.id, NAME_msRightUp) ||
        equalName(e.id, NAME_msButton4Up) ||
        equalName(e.id, NAME_msButton5Up)
    )
end

# PORT: event.c isDownEvent
@pce function isDownEvent(e::EventObj)::status
    return isName(e.id) && (
        equalName(e.id, NAME_msLeftDown) ||
        equalName(e.id, NAME_msMiddleDown) ||
        equalName(e.id, NAME_msRightDown) ||
        equalName(e.id, NAME_msButton4Down) ||
        equalName(e.id, NAME_msButton5Down)
    )
end

# PORT: event.c isPopupEvent
"""
Test whether the event asks for a popup (context) menu. Normally this is the right button going down. On MacOS,
Control-click on the left button is the documented alternative for the secondary click, so we accept that as well. Note
that MacOS itself does not rewrite the event: AppKit delivers a plain left-button-down with the control modifier and only
its contextual menu layer treats it as a secondary click. We do the same, leaving Control-left available to the gestures
that already claim it (browser toggle-select, PceDraw).
"""
@pce function isPopupEvent(e::EventObj)::status
    isAEvent(e, NAME_msRightDown) && return SUCCEED
    @static if Sys.isapple()
        isAEvent(e, NAME_msLeftDown) && valInt(e.buttons) & BUTTON_control != 0 &&
            return SUCCEED
    end

    return FAIL
end

# PORT: event.c getButtonEvent
@pce function getButtonEvent(e::EventObj)::Union{Nothing, Name}
    isAEvent(e, NAME_msLeft) && return NAME_left
    isAEvent(e, NAME_msMiddle) && return NAME_middle
    isAEvent(e, NAME_msRight) && return NAME_right
    isAEvent(e, NAME_msButton4) && return NAME_button4
    isAEvent(e, NAME_msButton5) && return NAME_button5

    errorPce(e, NAME_noButtonEvent)
    return nothing
end

# PORT: event.c isDragEvent
@pce function isDragEvent(ev::EventObj)::status
    return isAEvent(ev, NAME_msLeftDrag) ||
           isAEvent(ev, NAME_msMiddleDrag) ||
           isAEvent(ev, NAME_msRightDrag) ||
           isAEvent(ev, NAME_msButton4Drag) ||
           isAEvent(ev, NAME_msButton5Drag)
end

# PORT: event.c hasModifierEvent
@pce function hasModifierEvent(ev::EventObj, m::Modifier)::status
    down = valInt(ev.buttons)
    DOWN(b) = down & b != 0
    UP(b) = down & b == 0

    if notDefault(m.shift) &&
        (
        (m.shift == NAME_down && UP(BUTTON_shift)) ||
        (m.shift == NAME_up && DOWN(BUTTON_shift))
    )
        return FAIL
    end
    if notDefault(m.control) && (
        (m.control == NAME_down && UP(BUTTON_control)) ||
        (m.control == NAME_up && DOWN(BUTTON_control))
    )
        return FAIL
    end
    if notDefault(m.meta) &&
        (
        (m.meta == NAME_down && UP(BUTTON_meta)) || (m.meta == NAME_up && DOWN(BUTTON_meta))
    )
        return FAIL
    end
    if notDefault(m.gui) &&
        ((m.gui == NAME_down && UP(BUTTON_gui)) || (m.gui == NAME_up && DOWN(BUTTON_gui)))
        return FAIL
    end

    return SUCCEED
end

# PORT: event.c getMulticlickEvent
@pce function getMulticlickEvent(e::EventObj)::Union{Nothing, Name}
    c = valInt(e.buttons) & CLICK_TYPE_mask

    c == CLICK_TYPE_single && return NAME_single
    c == CLICK_TYPE_double && return NAME_double
    c == CLICK_TYPE_triple && return NAME_triple

    return nothing
end

# PORT: event.c getClickTimeEvent
@pce function getClickTimeEvent(e::EventObj)::PceInt
    return toInt(e.time % Int - pointerState(e.device).down_time)
end

# PORT: event.c getClickDisplacementEvent
@pce function getClickDisplacementEvent(e::EventObj)::PceInt
    ps = pointerState(e.device)
    dx = valFloor(e.x) - ps.down_x
    dy = valFloor(e.y) - ps.down_y

    return toInt(isqrtPCE(dx * dx + dy * dy))
end

# ── coordinates ───────────────────────────────────

# PORT: event.c subpixel_events_window
"""
A window with <-subpixel_events @on sees the fractional event position that the window system reported. Otherwise positions
are the whole pixels that xpce always used: the stored coordinate is truncated (as it was before events stored a fraction)
and the result of a transformation is rounded.
"""
@pce function subpixel_events_window(w::PceAny)::Bool
    return w !== nothing && instanceOfObject(w, GD.ClassWindow) &&
           PceWindow(w).subpixel_events == ON
end

# PORT: event.c event_coord
@inline event_coord(v, sub::Bool)::Float64 = sub ? valNum(v) : Float64(valFloor(v))

# PORT: event.c whole_pixel
@inline whole_pixel(v::Float64, sub::Bool)::Float64 = sub ? v : floor(v + 0.5)

# PORT: event.c get_xy_event_window
@pce function get_xy_event_window(
    ev::EventObj, w::PceWindow, area::BoolObj, sub::Bool, rx::Ref{Float64}, ry::Ref{Float64}
)::Nothing
    x, y = Ref(0), Ref(0)

    offset_windows(w, ev.window, x, y)

    if area == ON
        rx[] = event_coord(ev.x, sub) - x[]
        ry[] = event_coord(ev.y, sub) - y[]
    else
        ox, oy = Ref(0), Ref(0)

        offset_window(w, ox, oy)
        rx[] = event_coord(ev.x, sub) - x[] - ox[]
        ry[] = event_coord(ev.y, sub) - y[] - oy[]
    end
end

# PORT: event.c get_xy_event_frame
@pce function get_xy_event_frame(
    ev::EventObj, fr::FrameObj, sub::Bool, rx::Ref{Float64}, ry::Ref{Float64}
)::Nothing
    fr2 = Ref(FrameObj(NIL))
    frx, fry = Ref(0), Ref(0)

    get_xy_event_window(ev, ev.window, ON, sub, rx, ry)
    @DEBUG NAME_drag Cprintf("At %g, %g to %s\n", rx[], ry[], pp(ev.window))
    frame_offset_window(ev.window, fr2, frx, fry)
    rx[] += frx[]
    ry[] += fry[]
    @DEBUG NAME_drag Cprintf("At %g, %g to %s\n", rx[], ry[], pp(fr2[]))

    if fr != fr2[]
        a1 = fr.area                                       # target frame area
        a2 = fr2[].area                                    # area of frame from event

        rx[] += valInt(a2.x) - valInt(a1.x)
        ry[] += valInt(a2.y) - valInt(a1.y)
    end
end

# PORT: event.c in_fixed_layer
"""
A graphical of a window's fixed layer is placed, painted and hit-tested in the coordinates of what is on screen, so the
scroll offset must not be taken off again here. See <-fixed_graphicals in win/window.c.
"""
@pce function in_fixed_layer(gr::Graphical)::Bool
    d = Device(gr)
    while notNil(d) && notNil(d.device)
        if instanceOfObject(d.device, GD.ClassWindow)
            sw = PceWindow(d.device)

            return notNil(sw.fixed_graphicals) && memberChain(sw.fixed_graphicals, d)
        end
        d = d.device
    end

    return false
end

# PORT: event.c get_xy_event_device
# SYNC 11.0.4: 9f4ccff04
@pce function get_xy_event_device(
    ev::EventObj, dev::Device, sub::Bool, rx::Ref{Float64}, ry::Ref{Float64}
)::Nothing
    ox, oy = Ref(0), Ref(0)
    sw = getWindowGraphical(dev)

    if sw === nothing
        rx[] = 0.0
        ry[] = 0.0
        return nothing                                     # generate an error?
    end
    get_xy_event_window(ev, sw, in_fixed_layer(dev) ? ON : OFF, sub, rx, ry)

    if hasTransformInDeviceChain(dev)
        lx, ly = Ref(0.0), Ref(0.0)
        if windowToDeviceLocalCoord(dev, rx[], ry[], lx, ly)
            rx[] = whole_pixel(lx[], sub)
            ry[] = whole_pixel(ly[], sub)
            return nothing
        end
        # singular or detached: fall through to the offset path
    end

    offsetDeviceGraphical(dev, ox, oy)
    rx[] -= ox[] + event_coord(dev.offset.x, sub)
    ry[] -= oy[] + event_coord(dev.offset.y, sub)
end

# PORT: event.c get_xy_event_graphical
@pce function get_xy_event_graphical(
    ev::EventObj, gr::Graphical, sub::Bool, rx::Ref{Float64}, ry::Ref{Float64}
)::Nothing
    ox, oy = Ref(0), Ref(0)
    sw = getWindowGraphical(gr)

    sw === nothing && (sw = PceWindow(ev.window))
    get_xy_event_window(ev, sw, in_fixed_layer(gr) ? ON : OFF, sub, rx, ry)

    if deviceChainHasTransform(gr)
        lx, ly = Ref(0.0), Ref(0.0)
        if windowToGraphicalCoord(gr, rx[], ry[], lx, ly)
            rx[] = whole_pixel(lx[], sub)
            ry[] = whole_pixel(ly[], sub)
            return nothing
        end
        # singular or detached: fall through to the offset path
    end

    offsetDeviceGraphical(gr, ox, oy)
    @DEBUG NAME_inside Cprintf(
        "At %g,%g: offset %s --> %s is %d,%d\n", rx[], ry[], pp(gr), pp(sw), ox[], oy[]
    )
    rx[] -= ox[] + event_coord(gr.area.x, sub)
    ry[] -= oy[] + event_coord(gr.area.y, sub)
end

# PORT: event.c get_xy_event
"""
Get the X,Y coordinate of `ev` relative to `obj`. If `area` is `ON`, get it relative to the bounding box of `obj`, else get
it relative to the coordinate system of `obj`.

Given SDL, we can (in general) not get the position of a frame. Neither can we force to grab the pointer to a window. We
have some scenarios:

  - If `ev.window` is displayed on `ev.frame` and `obj` is inside `ev.frame`, all offsets are fine.
  - If `obj` is displayed on `ev.frame`, the X,Y of `ev` are relative to `ev.frame`.
  - Otherwise, we do not know.

The result is fractional if the window in which `obj` is displayed (the event's window for a frame) has <-subpixel_events
@on.
"""
@pce function get_xy_event(
    ev::EventObj, obj::PceAny, area::BoolObj, rx::Ref{PceInt}, ry::Ref{PceInt}
)::status
    x, y = Ref(0.0), Ref(0.0)

    if isNil(ev.window) || onFlag(ev.window, F_FREEING | F_FREED)
        rx[] = ev.x
        ry[] = ev.y
        return SUCCEED                                     # fail?
    end

    if instanceOfObject(obj, GD.ClassDisplay)
        @DEBUG NAME_event Cprintf("Cannot get event location relative to %s\n", pp(obj))
        rx[] = ry[] = toInt(-1)
        return FAIL
    end

    objfr::PceAny = nothing
    if instanceOfObject(obj, GD.ClassFrame)
        objfr = obj
        sub = subpixel_events_window(ev.window)
    else
        gr0::PceAny = instanceOfObject(obj, GD.ClassNode) ? Node(obj).image : obj

        objfr = getFrameGraphical(obj)
        sub = subpixel_events_window(getWindowGraphical(gr0))
    end

    if objfr == ev.frame
        if instanceOfObject(ev.window, GD.ClassWindow) &&
            getFrameWindow(ev.window, OFF) == ev.frame
            if instanceOfObject(obj, GD.ClassFrame)
                get_xy_event_frame(ev, obj, sub, x, y)
            elseif instanceOfObject(obj, GD.ClassWindow)
                get_xy_event_window(ev, obj, area, sub, x, y)
            elseif instanceOfObject(obj, GD.ClassDevice)
                get_xy_event_device(ev, obj, sub, x, y)
            elseif instanceOfObject(obj, GD.ClassGraphical)
                get_xy_event_graphical(ev, obj, sub, x, y)
            elseif instanceOfObject(obj, GD.ClassNode)
                get_xy_event_graphical(ev, Node(obj).image, sub, x, y)
            else
                rx[] = ev.x
                ry[] = ev.y
                return SUCCEED
            end
        else
            if instanceOfObject(obj, GD.ClassFrame)
                x[] = event_coord(ev.x, sub)
                y[] = event_coord(ev.y, sub)
            else
                sw = getWindowGraphical(obj)
                fx, fy = Ref(0.0), Ref(0.0)

                if ws_window_frame_position(sw, ev.frame, fx, fy)
                    x[] = event_coord(ev.x, sub) - fx[]
                    y[] = event_coord(ev.y, sub) - fy[]
                    if !sub
                        x[] = Float64(unsafe_trunc(Int, x[]))   # C: (int)x, so no -0.0
                        y[] = Float64(unsafe_trunc(Int, y[]))
                    end
                else
                    Cprintf(
                        "Could not get event X,Y of %s relative to %s\n", pp(ev), pp(obj)
                    )
                    rx[] = ry[] = toInt(-1)
                    return FAIL
                end

                if obj != sw
                    if instanceOfObject(obj, GD.ClassNode)
                        obj = Node(obj).image
                    end

                    if instanceOfObject(obj, GD.ClassDevice)
                        dev = Device(obj)
                        ox, oy = Ref(0), Ref(0)

                        offsetDeviceGraphical(obj, ox, oy)
                        x[] -= ox[] + event_coord(dev.offset.x, sub)
                        y[] -= oy[] + event_coord(dev.offset.y, sub)
                    elseif instanceOfObject(obj, GD.ClassGraphical)
                        gr = Graphical(obj)
                        ox, oy = Ref(0), Ref(0)

                        offsetDeviceGraphical(obj, ox, oy)
                        x[] -= ox[] + event_coord(gr.area.x, sub)
                        y[] -= oy[] + event_coord(gr.area.y, sub)
                    else
                        @pceassert false
                    end
                end
            end
        end
    else
        @DEBUG NAME_event Cprintf(
            "Could not get event X,Y of %s relative to %s\n", pp(ev), pp(obj)
        )
        rx[] = ry[] = toInt(-1)
        return FAIL
    end

    if area == ON &&
        instanceOfObject(obj, GD.ClassDevice) &&
        !instanceOfObject(obj, GD.ClassWindow)
        rdev = Device(obj)                                 # SYNC 11.0.4: d303d8666

        x[] -= event_coord(rdev.area.x, sub) - event_coord(rdev.offset.x, sub)
        y[] -= event_coord(rdev.area.y, sub) - event_coord(rdev.offset.y, sub)
    end

    rx[] = toNum(x[])
    ry[] = toNum(y[])

    return SUCCEED
end

# PORT: event.c getPositionEvent
@pce function getPositionEvent(ev::EventObj, obj::PceAny)::Union{Nothing, Point}
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    isDefault(obj) && (obj = ev.receiver)

    get_xy_event(ev, obj, OFF, x, y) || return nothing

    if isNil(ev.position)
        @assign ev position newObject(GD.ClassPoint, x[], y[])
    else
        setPoint(ev.position, x[], y[])
    end

    return ev.position
end

# PORT: event.c getAreaPositionEvent
@pce function getAreaPositionEvent(ev::EventObj, gr::Graphical)::Union{Nothing, Point}
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    isDefault(gr) && (gr = Graphical(ev.receiver))

    get_xy_event(ev, gr, ON, x, y) || return nothing

    if isNil(ev.position)
        @assign ev position newObject(GD.ClassPoint, x[], y[])
    else
        setPoint(ev.position, x[], y[])
    end

    return ev.position
end

# PORT: event.c getXEvent
@pce function getXEvent(ev::EventObj, obj::PceAny)::PceInt
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    isDefault(obj) && (obj = ev.receiver)

    get_xy_event(ev, obj, OFF, x, y) || return nothing

    return x[]
end

# PORT: event.c getYEvent
@pce function getYEvent(ev::EventObj, obj::PceAny)::PceInt
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    isDefault(obj) && (obj = ev.receiver)

    get_xy_event(ev, obj, OFF, x, y) || return nothing

    return y[]
end

# PORT: event.c insideEvent
@pce function insideEvent(ev::EventObj, gr::Graphical)::status
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    isDefault(gr) && (gr = Graphical(ev.receiver))

    @TRY get_xy_event(ev, gr, ON, x, y)

    @DEBUG NAME_inside Cprintf(
        "Event at %d,%d on %s\n", valInt(x[]), valInt(y[]), pp(gr)
    )

    if instanceOfObject(gr, GD.ClassWindow)
        vx, vy, vw, vh = Ref(0), Ref(0), Ref(0), Ref(0)
        ex = valInt(x[])
        ey = valInt(y[])

        compute_window(gr, vx, vy, vw, vh)
        return ex >= vx[] && ex <= vx[] + vw[] && ey >= vy[] && ey <= vy[] + vh[]
    end

    return inEventAreaGraphical(gr, add(gr.area.x, x[]), add(gr.area.y, y[]))
end

# PORT: event.c getInsideSubWindow
@pce function getInsideSubWindow(ev::EventObj, root::PceAny)::PceAny
    return ws_event_in_subwindow(ev, root)
end

# PORT: event.c getDistanceEvent
@pce function getDistanceEvent(ev1::EventObj, ev2::EventObj)::PceInt
    if ev1.window == ev2.window
        dx = valFloor(ev1.x) - valFloor(ev2.x)
        dy = valFloor(ev1.y) - valFloor(ev2.y)

        return toInt(isqrtPCE(dx * dx + dy * dy))
    end

    return nothing
end

# PORT: event.c getIdEvent
@pce function getIdEvent(ev::EventObj)::PceAny
    return ev.id
end

# PORT: event.c getReceiverEvent
@pce function getReceiverEvent(ev::EventObj)::PceAny
    return ev.receiver
end

# PORT: event.c getKeyEvent
@pce function getKeyEvent(ev::EventObj)::Union{Nothing, Name}
    isAEvent(ev, NAME_keyboard) && return characterName(ev)
    if ev.id == NAME_keyUp && instanceOfObject(ev.detail, GD.ClassKeyData)
        return KeyData(ev.detail).key
    end

    return nothing
end

# PORT: event.c getRepeatEvent
@pce function getRepeatEvent(ev::EventObj)::BoolObj
    instanceOfObject(ev.detail, GD.ClassKeyData) && return KeyData(ev.detail).repeat

    return OFF
end

# ── posting ─────────────────────────────────────

# PORT: event.c WindowOfEvent as WindowOfEvent_event
WindowOfEvent_event(ev)::PceWindow = PceWindow(ev.window)

# PORT: event.c postNamedEvent
@pce function postNamedEvent(
    ev::EventObj, obj::Graphical, rec::Recogniser, method::Name
)::status
    old = ev.receiver
    rval = FAIL

    addCodeReference(ev)

    @DEBUG NAME_post begin
        if ev.id != NAME_locMove && !isDragEvent(ev)
            if isDefault(rec)
                Cprintf("Posting %s to %s->%s\n", pp(ev.id), pp(obj), pp(method))
            else
                Cprintf(
                    "Posting %s to %s->%s (focus on %s)\n", pp(ev.id), pp(obj), pp(method),
                    pp(rec)
                )
            end
        end
    end

    @withLocalVars begin
        assignVar(GD.EVENT, ev, NAME_local)

        @assign ev receiver obj
        rval = qadSendv(
            notDefault(rec) ? instance(rec) : instance(obj), method, 1, PceAny[ev]
        )

        if !isFreedObj(ev) && isObject(old) && !isFreedObj(old)
            if rval &&
                instanceOfObject(ev.window, GD.ClassWindow) &&
                isNil(WindowOfEvent_event(ev).focus) &&
                isDownEvent(ev) && !allButtonsUpLastEvent() &&
                instanceOfObject(obj, GD.ClassGraphical) &&
                getWindowGraphical(obj) == WindowOfEvent_event(ev)
                focusWindow(ev.window, obj, NIL, DEFAULT, getButtonEvent(ev))
            end

            @assign ev receiver old
        end
    end

    isFreedObj(ev) || delCodeReference(ev)

    @DEBUG NAME_post begin
        if ev.id != NAME_locMove && !isDragEvent(ev)
            Cprintf(
                "--> post of %s to %s %s\n",
                pp(ev.id),
                pp(obj),
                rval ? "succeeded" : "failed"
            )
        end
    end

    return rval
end

# PORT: event.c postEvent
@pce function postEvent(ev::EventObj, obj::Graphical, rec::Recogniser)::status
    return postNamedEvent(ev, obj, rec, NAME_event)
end

# PORT: event.c getMasterEvent
@pce function getMasterEvent(ev::EventObj)::PceAny
    return getMasterGraphical(ev.receiver)
end

# PORT: event.c getDisplayEvent
@pce function getDisplayEvent(ev::EventObj)::Union{Nothing, DisplayObj}
    if instanceOfObject(ev.window, GD.ClassWindow)
        return getDisplayGraphical(ev.window)
    else
        return FrameObj(ev.window).display
    end
end

# ── the mouse wheel ─────────────────────────────────

# PORT: event.c scroll_wheel
@pce function scroll_wheel(
    rec::PceAny, selector::Name, dir::Name, unit::Name, count::PceInt
)::status
    hasSendMethodObject(rec, selector) || return FAIL
    return sendPCE(rec, selector, dir, unit, count)
end

# PORT: event.c wheelStepsEvent
"""
Wheel events in a window with <-smooth_scroll @on report fractions of a notch. Code that acts in whole steps, e.g., lines,
calls this function, which adds the rotation of `ev` to what is left from the previous wheel events on `rec` in the same
direction and returns the whole steps of `unit` notches. A rotation of whole notches is returned as is. `unit` must divide 1.
"""
@pce function wheelStepsEvent(ev::EventObj, rec::PceAny, unit::Float64)::Float64
    st = S_event
    n = valNum(ev.rotation) / 15.0                         # notches

    n == trunc(n) && return n

    if rec != st.last_rec || ev.id != st.last_id ||
        (st.residue != 0.0 && (st.residue > 0.0) != (n > 0.0))
        st.last_rec = rec
        st.last_id = ev.id
        st.residue = 0.0
    end

    st.residue += n
    steps = trunc(st.residue / unit + 1e-9 * (st.residue > 0 ? 1 : -1)) * unit
    st.residue -= steps

    return steps
end

# PORT: event.c scrolls_in_pixels
"""
True if `rec` scrolls using the methods of class window, which scroll in pixels (see scrollVerticalWindow()).
"""
@pce function scrolls_in_pixels(rec::PceAny, selector::Name)::Bool
    instanceOfObject(rec, GD.ClassWindow) || return false
    m = getSendMethodClass(classOfObject(rec), selector)

    return m !== nothing && SendMethod(m).context == GD.ClassWindow
end

# PORT: event.c mapWheelMouseEventAs
"""
Map a wheel event on rec. If `horizontal` is true, a `wheel` event scrolls horizontally, e.g., if it is on a horizontal
scroll_bar.
"""
@pce function mapWheelMouseEventAs(ev::EventObj, rec::PceAny, horizontal::Bool)::status
    if ev.id == NAME_horizontalWheel
        horizontal = true
    elseif ev.id != NAME_wheel
        return FAIL
    end
    isNil(ev.rotation) && return FAIL                      # Error?

    isDefault(rec) && (rec = ev.receiver)

    # A notch is 3 lines. If the receiver scrolls in pixels, a line is 20 pixels and a smooth wheel event scrolls by whole
    # pixels.
    shift = valInt(ev.buttons) & BUTTON_shift != 0
    sel = if ev.id == NAME_horizontalWheel || horizontal || shift
        NAME_scrollHorizontal
    else
        NAME_scrollVertical
    end
    unit = scrolls_in_pixels(rec, sel) ? 1.0 / 60.0 : 1.0 / 3.0
    notches = wheelStepsEvent(ev, rec, unit)
    notches == 0.0 && return SUCCEED                       # a fraction of a line
    rot = notches > 0 ? 1 : -1
    count = toNum(abs(notches) * 3)

    @DEBUG NAME_wheel Cprintf(
        "mapWheelMouseEvent() on %s, id=%s, rot=%s\n", pp(rec), pp(ev.id), pp(ev.rotation)
    )

    if ev.id == NAME_horizontalWheel                       # positive: to the right
        return scroll_wheel(
            rec, NAME_scrollHorizontal, rot > 0 ? NAME_forwards : NAME_backwards, NAME_line,
            count
        )
    end

    dir = rot > 0 ? NAME_backwards : NAME_forwards

    if horizontal || shift
        scroll_wheel(rec, NAME_scrollHorizontal, dir, NAME_line, count) && return SUCCEED
        horizontal && return FAIL
        scroll_wheel(rec, NAME_scrollVertical, dir, NAME_line, ONE)
        return SUCCEED
    end

    hasSendMethodObject(rec, NAME_scrollVertical) || return FAIL

    if valInt(ev.buttons) & BUTTON_control != 0
        sendPCE(rec, NAME_scrollVertical, dir, NAME_page, toInt(900))
    else
        sendPCE(rec, NAME_scrollVertical, dir, NAME_line, count)
    end

    return SUCCEED                                         # Or return?
end

# PORT: event.c mapWheelMouseEvent
@pce function mapWheelMouseEvent(ev::EventObj, rec::PceAny)::status
    return mapWheelMouseEventAs(ev, rec, false)
end

# ── class declaration ─────────────────────────────────

# PORT: event.c T_initialise as T_initialise_event
const T_initialise_event = [
    "id=event_id", "origin=[window|frame]", "x=[num]", "y=[num]", "button_mask=[int]",
    "time=[int]", "device=[input_device]"
]

# PORT: event.c T_post as T_post_event
const T_post_event = [
    "to=graphical", "recogniser=[recogniser]"
]

# PORT: event.c var_event
const var_event = vardecl[
    IV(NAME_frame, "frame", IV_GET, NAME_context, "Frame that received the event"),
    IV(
        NAME_window, "window|frame", IV_GET,
        NAME_context, "Window or frame that receives the event"
    ),
    IV(NAME_receiver, "graphical|frame", IV_GET, NAME_context, "Object receiving event"),
    IV(NAME_id, "event_id", IV_GET, NAME_name, "Id of the event (type of event)"),
    IV(NAME_buttons, "mask=int", IV_GET, NAME_classify, "Bitmask with status of buttons"),
    IV(
        NAME_x, "pixels=num", IV_GET,
        NAME_position, "X-coordinate, relative to window; may be fractional"
    ),
    IV(
        NAME_y, "pixels=num", IV_GET,
        NAME_position, "Y-coordinate, relative to window; may be fractional"
    ),
    IV(
        NAME_rotation, "degrees=num*", IV_GET,
        NAME_classify, "`wheel' and `horizontal_wheel' events: rotation, 15 per notch"
    ),
    IV(
        NAME_device, "input_device", IV_GET,
        NAME_context, "Device that generated the event"
    ),
    IV(
        NAME_detail, "event_detail*", IV_GET,
        NAME_classify, "Device specific data; the event delegates to it"
    ),
    IV(NAME_position, "point*", IV_NONE, NAME_position, "Last calculated position"),
    IV(NAME_time, "alien:Time", IV_NONE, NAME_timing, "Window System Time stamp")
]

# PORT: event.c send_event
const send_event = senddecl[
    SM(
        NAME_initialise, 7, T_initialise_event, initialiseEvent,
        DEFAULT, "Create from type, window, x, y, buttons, time and device"
    ),
    SM(
        NAME_hasModifier, 1, "modifier", hasModifierEvent,
        NAME_classify, "Test if event meets modifier spec"
    ),
    SM(
        NAME_isA, 1, "super=event_id", isAEvent,
        NAME_classify, "Test if event matches type identifier"
    ),
    SM(
        NAME_isDown, 0, nothing, isDownEvent,
        NAME_classify, "Test if event is a button-down event"
    ),
    SM(
        NAME_isDrag, 0, nothing, isDragEvent,
        NAME_classify, "Test if event is a button-drag event"
    ),
    SM(
        NAME_isPopup, 0, nothing, isPopupEvent,
        NAME_classify, "Test if event requests a popup menu"
    ),
    SM(
        NAME_isUp, 0, nothing, isUpEvent,
        NAME_classify, "Test if event is a button-up event"
    ),
    SM(
        NAME_post, 2, T_post_event, postEvent,
        NAME_forward, "Deliver the event at the argument"
    ),
    SM(
        NAME_inside, 1, "[graphical]", insideEvent,
        NAME_position, "Test if event is in area of graphical"
    )
]

# PORT: event.c get_event
const get_event = getdecl[
    GM(
        NAME_convert, 1, "event", "[any]", getConvertEvent,
        DEFAULT, "Convert @default into current event (@event)"
    ),
    GM(
        NAME_time, 1, "int", "[event]", getTimeEvent,
        DEFAULT, "Timestamp (relative to argument)"
    ),
    GM(
        NAME_distance, 1, "int", "to=event", getDistanceEvent,
        NAME_calculate, "Rounded integer distance between events"
    ),
    GM(
        NAME_button, 0, "button_name", nothing, getButtonEvent,
        NAME_classify, "Button-name of button-event"
    ),
    GM(
        NAME_clickDisplacement, 0, "pixels=int", nothing, getClickDisplacementEvent,
        NAME_classify, "`up' events: distance since corresponding `down'"
    ),
    GM(
        NAME_clickTime, 0, "milliseconds=int", nothing, getClickTimeEvent,
        NAME_classify, "`up' events: time since corresponding `down'"
    ),
    GM(
        NAME_key, 0, "name", nothing, getKeyEvent,
        NAME_classify, "Key(-binding) description of event"
    ),
    GM(
        NAME_repeat, 0, "bool", nothing, getRepeatEvent,
        NAME_classify, "@on if the key-down is auto-repeated"
    ),
    GM(
        NAME_multiclick, 0, "{single,double,triple}", nothing, getMulticlickEvent,
        NAME_classify, "Click type"
    ),
    GM(
        NAME_display, 0, "display", nothing, getDisplayEvent,
        NAME_context, "Display on which the event occurred"
    ),
    GM(
        NAME_master, 0, "any", nothing, getMasterEvent,
        NAME_context, "The <-master of <-receiver"
    ),
    GM(
        NAME_name, 0, "event_id", nothing, getIdEvent,
        NAME_name, "Name of the event (synonym for <-id)"
    ),
    GM(
        NAME_areaPosition, 1, "point", "relative_to=[graphical]", getAreaPositionEvent,
        NAME_position, "Position relative to top-left-corner"
    ),
    GM(
        NAME_insideSubWindow, 1, "frame|window", "[display|frame|window]",
        getInsideSubWindow,
        NAME_position, "Frame or window event occurred in"
    ),
    GM(
        NAME_position, 1, "point", "relative_to=[graphical|frame|display]",
        getPositionEvent,
        NAME_position, "Position relative to argument"
    ),
    GM(
        NAME_x, 1, "num", "relative_to=[graphical|frame|display]", getXEvent,
        NAME_position, "X coordinate relative to argument (see window<-subpixel_events)"
    ),
    GM(
        NAME_y, 1, "num", "relative_to=[graphical|frame|display]", getYEvent,
        NAME_position, "Y coordinate relative to argument (see window<-subpixel_events)"
    )
]

# PORT: event.c rc_event
const rc_event = classvardecl[
    RC(
        NAME_locStillTime, "int", "400",
        "Time before generating a loc_still event in milliseconds"
    ),
    RC(
        NAME_macosOptionCharacters, "string", "\"€\"",
        "Characters in addition to 32..126 that must be passed as text"
    )
]

# PORT: event.c event_termnames
const event_termnames = Name[
    NAME_receiver, NAME_name, NAME_position, NAME_buttons, NAME_time
]

# PORT: event.c event_decls
const event_decls = ClassDecl(
    var_event, send_event, get_event, rc_event, 3, event_termnames
)

# PORT: event.c makeClassEvent
@pce function makeClassEvent(class::Class)::status
    declareClass(class, event_decls)

    cloneStyleVariableClass(class, NAME_frame, NAME_reference)
    cloneStyleVariableClass(class, NAME_receiver, NAME_reference)
    cloneStyleVariableClass(class, NAME_window, NAME_reference)
    cloneStyleVariableClass(class, NAME_device, NAME_reference)

    delegateClass(class, NAME_detail)                      # methods of the event_detail

    realiseClass(GD.ClassInputDevice)                      # @mouse_device, @keyboard_device
    init_event_tree()

    t = getClassVariableValueClass(class, NAME_locStillTime)
    t !== nothing && (S_event.loc_still_time = valInt(t))

    return SUCCEED
end

# ── the tree of events ────────────────────────────────

# PORT: event.c namepair
struct namepair
    son::Name
    parent::Name
    summary::Union{Nothing, String}                        # event_node<-summary
end

# PORT: event.c initial_tree
"The nodes below the root `any`, each after its parent. `key_up` is no keyboard event: see class key_data."
const initial_tree = namepair[
    namepair(NAME_mouse, NAME_any, "Mouse (-button) related event"),
    namepair(NAME_keyboard, NAME_any, "Key-press event"),
    namepair(NAME_keyUp, NAME_any, "Key released; see <-key"),
    namepair(NAME_user, NAME_any, "Root of user-defined events"),
    namepair(NAME_ascii, NAME_keyboard, "Normal key-press event"),
    namepair(NAME_meta, NAME_keyboard, "Meta (Alt) key-press event"),
    namepair(NAME_function, NAME_keyboard, "Function-key key-press event"),
    namepair(NAME_control, NAME_ascii, "Non-printable key-press event"),
    namepair(NAME_printable, NAME_ascii, "Printable key-press event"),
    namepair(NAME_functionKey, NAME_function, "The F<n> keys"),
    namepair(NAME_cursor, NAME_function, "Cursor-keypad key-press event"),
    namepair(NAME_namedFunction, NAME_function, "Named function key-press event"),
    namepair(NAME_f1, NAME_functionKey, "\"F1\" function-key key-press event"),
    namepair(NAME_f2, NAME_functionKey, "\"F2\" function-key key-press event"),
    namepair(NAME_f3, NAME_functionKey, "\"F3\" function-key key-press event"),
    namepair(NAME_f4, NAME_functionKey, "\"F4\" function-key key-press event"),
    namepair(NAME_f5, NAME_functionKey, "\"F5\" function-key key-press event"),
    namepair(NAME_f6, NAME_functionKey, "\"F6\" function-key key-press event"),
    namepair(NAME_f7, NAME_functionKey, "\"F7\" function-key key-press event"),
    namepair(NAME_f8, NAME_functionKey, "\"F8\" function-key key-press event"),
    namepair(NAME_f9, NAME_functionKey, "\"F9\" function-key key-press event"),
    namepair(NAME_f10, NAME_functionKey, "\"F10\" function-key key-press event"),
    namepair(NAME_f11, NAME_functionKey, "\"F11\" function-key key-press event"),
    namepair(NAME_f12, NAME_functionKey, "\"F12\" function-key key-press event"),
    namepair(NAME_f13, NAME_functionKey, "\"F13\" function-key key-press event"),
    namepair(NAME_f14, NAME_functionKey, "\"F14\" function-key key-press event"),
    namepair(NAME_f15, NAME_functionKey, "\"F15\" function-key key-press event"),
    namepair(NAME_f16, NAME_functionKey, "\"F16\" function-key key-press event"),
    namepair(NAME_f17, NAME_functionKey, "\"F17\" function-key key-press event"),
    namepair(NAME_f18, NAME_functionKey, "\"F18\" function-key key-press event"),
    namepair(NAME_f19, NAME_functionKey, "\"F19\" function-key key-press event"),
    namepair(NAME_f20, NAME_functionKey, "\"F20\" function-key key-press event"),
    namepair(NAME_f21, NAME_functionKey, "\"F21\" function-key key-press event"),
    namepair(NAME_f22, NAME_functionKey, "\"F22\" function-key key-press event"),
    namepair(NAME_f23, NAME_functionKey, "\"F23\" function-key key-press event"),
    namepair(NAME_f24, NAME_functionKey, "\"F24\" function-key key-press event"),
    namepair(NAME_button, NAME_mouse, "Mouse-button press, release or drag"),
    namepair(NAME_wheel, NAME_mouse, "Mouse-wheel rotation; see <-rotation"),
    namepair(NAME_horizontalWheel, NAME_mouse, "Wheel tilt or sideways trackpad scroll"),
    namepair(NAME_pinch, NAME_mouse, "Trackpad pinch (zoom) gesture"),
    namepair(NAME_pinchBegin, NAME_pinch, "Two fingers start a pinch"),
    namepair(NAME_pinchUpdate, NAME_pinch, "Pinch step; <-scale is the change"),
    namepair(NAME_pinchEnd, NAME_pinch, "Fingers leave the trackpad after a pinch"),
    namepair(NAME_pen, NAME_any, "Pen (stylus) event; see <-detail"),
    namepair(NAME_penProximityIn, NAME_pen, "Pen comes near the surface"),
    namepair(NAME_penProximityOut, NAME_pen, "Pen moves away from the surface"),
    namepair(NAME_penAxis, NAME_pen, "Pressure, tilt, etc. of the pen change"),
    namepair(NAME_touch, NAME_any, "Touch of a finger other than the first"),
    namepair(NAME_touchDown, NAME_touch, "Finger touches the screen"),
    namepair(NAME_touchMotion, NAME_touch, "Finger moves over the screen"),
    namepair(NAME_touchUp, NAME_touch, "Finger leaves the screen"),
    namepair(NAME_touchCancel, NAME_touch, "Touch was cancelled by the system"),
    namepair(NAME_gamepad, NAME_any, "Gamepad event; see <-detail"),
    namepair(NAME_gamepadButtonDown, NAME_gamepad, "Gamepad button pressed"),
    namepair(NAME_gamepadButtonUp, NAME_gamepad, "Gamepad button released"),
    namepair(NAME_gamepadAxis, NAME_gamepad, "Gamepad stick or trigger moves"),
    namepair(NAME_device, NAME_any, "Input device plugged in or removed"),
    namepair(NAME_deviceAdded, NAME_device, "Input device plugged in; see <-device"),
    namepair(NAME_deviceRemoved, NAME_device, "Input device removed; see <-device"),
    namepair(NAME_msLeft, NAME_button, "Left mouse-button event"),
    namepair(NAME_msMiddle, NAME_button, "Middle mouse-button event"),
    namepair(NAME_msRight, NAME_button, "Right mouse-button event"),
    namepair(NAME_msButton4, NAME_button, "Fourth (back) mouse-button event"),
    namepair(NAME_msButton5, NAME_button, "Fifth (forward) mouse-button event"),
    namepair(NAME_msLeftDown, NAME_msLeft, "Left mouse-button down"),
    namepair(NAME_msLeftUp, NAME_msLeft, "Left mouse-button up"),
    namepair(NAME_msLeftDrag, NAME_msLeft, "Move with left mouse-button down"),
    namepair(NAME_msRightDown, NAME_msRight, "Right mouse-button down"),
    namepair(NAME_msRightUp, NAME_msRight, "Right mouse-button up"),
    namepair(NAME_msRightDrag, NAME_msRight, "Move with right mouse-button down"),
    namepair(NAME_msMiddleDown, NAME_msMiddle, "Middle mouse-button down"),
    namepair(NAME_msMiddleUp, NAME_msMiddle, "Middle mouse-button up"),
    namepair(NAME_msMiddleDrag, NAME_msMiddle, "Move with middle mouse-button down"),
    namepair(NAME_msButton4Down, NAME_msButton4, "Fourth (back) mouse-button down"),
    namepair(NAME_msButton4Up, NAME_msButton4, "Fourth (back) mouse-button up"),
    namepair(
        NAME_msButton4Drag, NAME_msButton4, "Move with fourth (back) mouse-button down"
    ),
    namepair(NAME_msButton5Down, NAME_msButton5, "Fifth (forward) mouse-button down"),
    namepair(NAME_msButton5Up, NAME_msButton5, "Fifth (forward) mouse-button up"),
    namepair(
        NAME_msButton5Drag, NAME_msButton5, "Move with fifth (forward) mouse-button down"
    ),
    namepair(NAME_select, NAME_namedFunction, "\"Select\" key-press event"),
    namepair(NAME_print, NAME_namedFunction, "\"Print\" key-press event"),
    namepair(NAME_execute, NAME_namedFunction, "\"Execute\" key-press event"),
    namepair(NAME_insert, NAME_namedFunction, "\"Insert\" key-press event"),
    namepair(NAME_undo, NAME_namedFunction, "\"Undo\" key-press event"),
    namepair(NAME_redo, NAME_namedFunction, "\"Redo\" key-press event"),
    namepair(NAME_menu, NAME_namedFunction, "\"Menu\" key-press event"),
    namepair(NAME_find, NAME_namedFunction, "\"Find\" key-press event"),
    namepair(NAME_cancel, NAME_namedFunction, "\"Cancel\" key-press event"),
    namepair(NAME_help, NAME_namedFunction, "\"Help\" key-press event"),
    namepair(NAME_break, NAME_namedFunction, "\"Break\" key-press event"),
    namepair(NAME_pause, NAME_namedFunction, "\"Pause\" key-press event"),
    namepair(NAME_cut, NAME_namedFunction, "\"Cut\" key-press event"),
    namepair(NAME_copy, NAME_namedFunction, "\"Copy\" key-press event"),
    namepair(NAME_paste, NAME_namedFunction, "\"Paste\" key-press event"),
    namepair(NAME_BS, NAME_namedFunction, "\"Backspace\" key-press event"),
    namepair(NAME_TAB, NAME_namedFunction, "\"Tab\" key-press event"),
    namepair(NAME_DEL, NAME_namedFunction, "\"Delete\" key-press event"),
    namepair(NAME_ESC, NAME_namedFunction, "\"Escape\" key-press event"),
    namepair(NAME_RET, NAME_namedFunction, "\"Return\" key-press event"),
    namepair(NAME_cursorHome, NAME_cursor, "\"Home\" key-press event"),
    namepair(NAME_cursorLeft, NAME_cursor, "Cursor-left key-press event"),
    namepair(NAME_cursorRight, NAME_cursor, "Cursor-right key-press event"),
    namepair(NAME_cursorUp, NAME_cursor, "Cursor-up key-press event"),
    namepair(NAME_cursorDown, NAME_cursor, "Cursor-down key-press event"),
    namepair(NAME_pageUp, NAME_cursor, "Page-up key-press event"),
    namepair(NAME_pageDown, NAME_cursor, "Page-down key-press event"),
    namepair(NAME_begin, NAME_cursor, "\"Begin\" (keypad 5) key-press event"),
    namepair(NAME_end, NAME_cursor, "\"End\" key-press event"),
    namepair(NAME_area, NAME_mouse, "Area-crossing event"),
    namepair(NAME_areaEnter, NAME_area, "Pointer enters area (of graphical)"),
    namepair(NAME_areaExit, NAME_area, "Pointer leaves area (of graphical)"),
    namepair(NAME_areaCancel, NAME_areaExit, "Pointer leaves area with mouse-button down"),
    namepair(
        NAME_areaResume, NAME_areaEnter, "Pointer re-enters area with mouse-button down"
    ),
    namepair(NAME_position, NAME_mouse, "Pointer movement, no buttons depressed"),
    namepair(NAME_locMove, NAME_position, "Pointer moves, no buttons depressed"),
    namepair(NAME_locStill, NAME_position, "Pointer did not move for 3/4 second"),
    namepair(NAME_focus, NAME_any, "Keyboard/pointer-focus related event"),
    namepair(
        NAME_deactivateKeyboardFocus, NAME_focus, "Window of graphical loses keyboard focus"
    ),
    namepair(
        NAME_releaseKeyboardFocus,
        NAME_deactivateKeyboardFocus,
        "Graphical loses keyboard focus of window"
    ),
    namepair(
        NAME_obtainKeyboardFocus, NAME_focus, "Graphical gets keyboard focus of window"
    ),
    namepair(
        NAME_activateKeyboardFocus,
        NAME_obtainKeyboardFocus,
        "Graphical gets keyboard focus"
    ),
    namepair(NAME_releaseFocus, NAME_focus, "Graphical lost (pointer-) focus"),
    namepair(NAME_obtainFocus, NAME_focus, "Graphical got (pointer-) focus"),
    namepair(NAME_drop, NAME_any, "Drag-and-drop from another application"),
    namepair(NAME_dropBegin, NAME_drop, "Dragged data enters the window"),
    namepair(NAME_dropComplete, NAME_drop, "Drop done or dragged data left the window"),
    namepair(NAME_dropPosition, NAME_drop, "Dragged data moves over the window"),
    namepair(NAME_dropFile, NAME_drop, "File dropped; see <-path"),
    namepair(NAME_dropText, NAME_drop, "Text dropped; see <-text")
]

# PORT: event.c add_node
@pce function add_node(n::Name, super::Name, summary::Union{Nothing, String})::Nothing
    sn = getNodeEventTree(GD.EventTree, super)
    s = newObject(
        GD.ClassEventNode, n, DEFAULT, summary !== nothing ? CtoString(summary) : NIL
    )

    sendPCE(sn, NAME_son, s)
end

# PORT: event.c init_event_tree
@pce function init_event_tree()::Nothing
    GD.EventTree = globalObject(NAME_eventTree, GD.ClassEventTree)
    sendPCE(
        GD.EventTree, NAME_root,
        newObject(
            GD.ClassEventNode, NAME_any, DEFAULT, CtoString("Root of event-hierarchy")
        )
    )

    for np in initial_tree
        add_node(np.son, np.parent, np.summary)
    end
end
