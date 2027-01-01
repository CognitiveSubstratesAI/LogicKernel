# UPSTREAM: swipl-devel packages/xpce/src/win/window.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static variable of window.c: `oa`, the object area of `RedrawAreaWindow`."
mutable struct window_state
    oa::Union{Nothing, Area}
end
const S_window = window_state(nothing)

# PORT: window.c initialiseWindow
@pce function initialiseWindow(
    sw::PceWindow, label::Name, size::Size, display::DisplayObj
)::status
    initialiseDevice(sw)

    @assign sw scale toNum(1.0)
    @assign sw scroll_offset newObject(GD.ClassPoint)
    @assign sw fixed_graphicals newObject(GD.ClassChain)
    @assign sw input_focus OFF
    @assign sw has_pointer OFF
    @assign sw sensitive ON
    @assign sw bounding_box newObject(GD.ClassArea)
    obtainClassVariablesObject(sw)

    if isDefault(size)
        sz = getClassVariableValueObject(sw, NAME_size)
        sz === nothing && return FAIL
        size = Size(sz)
    end
    setArea(sw.area, ZERO, ZERO, size.w, size.h)

    sw.changes_data = nothing
    sw.ws_ref = nothing

    if notDefault(label) || notDefault(display)
        fr = newObject(GD.ClassFrame, label, DEFAULT, display)

        fr === nothing && return FAIL      # no display; ClassFrame said so
        frameWindow(sw, fr)
    end

    return SUCCEED
end

# PORT: window.c getConvertWindow
@pce function getConvertWindow(class::Class, gr::Graphical)::Union{Nothing, PceWindow}
    return getWindowGraphical(gr)
end

# SAVE-LOAD

# PORT: window.c storeWindow
@pce function storeWindow(sw::PceWindow, file::FileObj)::status
    return storeSlotsObject(sw, file)
end

# PORT: window.c loadWindow
@pce function loadWindow(sw::PceWindow, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(sw, fd, def)

    sw.ws_ref = nothing
    isNil(sw.has_pointer) && @assign sw has_pointer OFF

    return SUCCEED
end

# WINDOW-SYSTEM INTERFACE

# PORT: window.c createdWindow
@pce function createdWindow(sw::PceWindow)::status
    return ws_created_window(sw)
end

# PORT: window.c uncreateWindow
@pce function uncreateWindow(sw::PceWindow)::status
    @DEBUG NAME_window Cprintf("uncreateWindow(%s)\n", pp(sw))

    deleteChain(GD.ChangedWindows, sw)

    if ws_created_window(sw)
        ws_uncreate_window(sw)
        parent = sw.parent
        if notNil(parent) && notNil(parent.subwindows)
            @DEBUG NAME_window Cprintf("Delete subwindow %s of %s\n", pp(sw), pp(parent))
            deleteChain(parent.subwindows, sw)
            @assign sw parent NIL
        end
    end

    return SUCCEED
end

# PORT: window.c grabPointerWindow
@pce function grabPointerWindow(sw::PceWindow, val::BoolObj)::status
    @DEBUG NAME_focus Cprintf("FOCUS: grabPointerWindow(%s, %s)\n", pp(sw), pp(val))

    ws_grab_pointer_window(sw, val)

    return SUCCEED
end

# DESTRUCTION

# PORT: window.c freeWindow
@pce function freeWindow(sw::PceWindow)::status
    if notNil(sw.frame)
        return sendPCE(sw.frame, NAME_free)
    elseif notNil(sw.decoration)
        return sendPCE(sw.decoration, NAME_free)
    else
        return freeObject(sw)
    end
end

# PORT: window.c destroyWindow
@pce function destroyWindow(sw::PceWindow)::status
    if notNil(sw.frame)
        return destroyVisual(sw.frame)
    elseif notNil(sw.decoration)
        return destroyVisual(sw.decoration)
    else
        return destroyVisual(sw)
    end
end

# PORT: window.c unlinkWindow
@pce function unlinkWindow(sw::PceWindow)::status
    @assign sw displayed OFF               # avoid updates
    unlinkedWindowEvent(sw)
    uncreateWindow(sw)
    unlink_changes_data_window(sw)

    # A graphical of mine may not be left pointing at me after I am gone. unlinkDevice()
    # below does this for the scrolling layer.
    if notNil(sw.fixed_graphicals)
        @for_chain sw.fixed_graphicals gr DeviceGraphical(gr, NIL)
    end

    unlinkDevice(sw)

    if notNil(sw.frame)
        deleteChain(sw.frame.members, sw)
        @assign sw frame NIL
    end

    return SUCCEED
end

# OPEN/CREATE

# PORT: window.c openWindow
@pce function openWindow(sw::PceWindow, pos::Point, dsp::DisplayObj)::status
    return sendPCE(sw, NAME_create) && sendPCE(getFrameWindow(sw, DEFAULT), NAME_open, pos)
end

# PORT: window.c openCenteredWindow
@pce function openCenteredWindow(
    sw::PceWindow, pos::Point, dsp::DisplayObj, grab::BoolObj
)::status
    if sendPCE(sw, NAME_create) &&
        sendPCE(getFrameWindow(sw, DEFAULT), NAME_openCentered, pos, dsp, grab)
        return SUCCEED
    end

    return FAIL
end

# PORT: window.c getConfirmWindow
@pce function getConfirmWindow(sw::PceWindow, pos::PceAny, grab::BoolObj)::PceAny
    sendPCE(sw, NAME_create) || return nothing

    return getConfirmFrame(getFrameWindow(sw, DEFAULT), pos, grab)
end

# PORT: window.c getConfirmCenteredWindow
@pce function getConfirmCenteredWindow(
    sw::PceWindow, pos::PceAny, dsp::DisplayObj, grab::BoolObj
)::PceAny
    sendPCE(sw, NAME_create) || return nothing

    return getConfirmCenteredFrame(getFrameWindow(sw, DEFAULT), pos, grab, dsp)
end

# PORT: window.c createWindow
@pce function createWindow(sw::PceWindow, parent::PceWindow)::status
    createdWindow(sw) && return SUCCEED    # already done

    @DEBUG NAME_window Cprintf("createWindow(%s, %s)\n", pp(sw), pp(parent))

    if isDefault(parent)                   # do my manager first
        if notNil(sw.decoration)
            if !createdWindow(sw.decoration)
                return sendPCE(sw.decoration, NAME_create)
            end
            return SUCCEED
        else
            if isNil(sw.frame)
                @TRY frameWindow(sw, DEFAULT)      # fails if there is no display
            end
            if !createdFrame(sw.frame)
                return sendPCE(sw.frame, NAME_create)
            end
        end
    else
        createdWindow(parent) || sendPCE(parent, NAME_create)
    end

    # fix the default colours
    if notDefault(parent)
        isDefault(sw.colour) && @assign sw colour parent.colour
        isDefault(sw.background) && @assign sw background parent.background
        if !instanceOfObject(parent, GD.ClassWindowDecorator)
            @DEBUG NAME_window Cprintf(
                "Make %s a subwindow of %s\n", pp(sw), pp(parent)
            )
            if isNil(parent.subwindows)
                @assign parent subwindows newObject(GD.ClassChain, sw)
            else
                addChain(parent.subwindows, sw)
            end
            @assign sw parent parent
        end
    else
        d::Union{Nothing, DisplayObj} = if notNil(sw.frame)
            sw.frame.display
        else
            CurrentDisplay(sw)
        end

        # the window system has none
        d === nothing && return errorPce(sw, NAME_noDisplay)

        isDefault(sw.colour) && @assign sw colour d.foreground
        isDefault(sw.background) && @assign sw background d.background
    end

    ws_create_window(sw, parent)
    qadSendv(sw, NAME_resize, 0, PceAny[])

    changed_window(sw, 0, 0, valInt(sw.area.w), valInt(sw.area.h), true)
    addChain(GD.ChangedWindows, sw)        # force initial update

    return SUCCEED
end

# PORT: window.c ComputeDesiredSizeWindow
@pce function ComputeDesiredSizeWindow(sw::PceWindow)::status
    return SUCCEED
end

# DECORATIONS

# PORT: window.c decorateWindow
@pce function decorateWindow(
    sw::PceWindow, how::Name, lb::PceInt, tb::PceInt, rb::PceInt, bb::PceInt, dw::PceWindow
)::status
    isDefault(how) && (how = NAME_grow)
    isDefault(lb) && (lb = ZERO)
    isDefault(rb) && (rb = ZERO)
    isDefault(tb) && (tb = ZERO)
    isDefault(bb) && (bb = ZERO)
    isDefault(dw) && (dw = PceWindow(newObject(GD.ClassWindow)))

    isDefault(dw.colour) && @assign dw colour sw.colour
    isDefault(dw.background) && @assign dw background sw.background

    @assign dw tile sw.tile
    if instanceOfObject(dw.tile, GD.ClassTile)
        t = dw.tile
        @assign t object dw
    end
    @assign sw tile NIL

    if notNil(sw.frame)
        replaceChain(sw.frame.members, sw, dw)
        @assign dw frame sw.frame
        @assign sw frame NIL
    elseif notNil(sw.device)
        replaceChain(sw.device.graphicals, sw, dw)
        @assign dw device sw.device
        @assign sw device NIL
    end
    @assign dw displayed sw.displayed

    if how == NAME_grow
        sendPCE(
            dw, NAME_set,
            sub(sw.area.x, lb),
            sub(sw.area.y, tb),
            add(sw.area.w, add(lb, rb)),
            add(sw.area.h, add(tb, bb))
        )
        sendPCE(sw, NAME_set, lb, tb)
    else
        sendPCE(
            sw, NAME_set,
            lb, tb,
            sub(sw.area.w, add(lb, rb)),
            sub(sw.area.h, add(tb, bb))
        )
    end

    DeviceGraphical(sw, dw)
    @assign sw decoration dw

    return SUCCEED
end

# PORT: window.c windowLabelWindow
"""
`->window_label`: a client of this window, a terminal running a program that sets the window
title, say, asked for a title. Where a title belongs depends on where the window is shown,
so this is the default rather than the rule: a decorator that already carries a label shows
it, and a window without one is titled by its frame. A window that is displayed somewhere
with a place of its own for a title, such as a tab, overrules this.

Not `->label`: that is delegated to the <-decoration, which wraps the window in a
window_decorator to put a label on it.
"""
@pce function windowLabelWindow(sw::PceWindow, label::CharArray)::status
    if notNil(sw.decoration) && notNil(WindowDecorator(sw.decoration).label_text)
        return sendPCE(sw.decoration, NAME_label, label)
    end
    fr = getFrameWindow(sw, OFF)
    fr !== nothing && return sendPCE(fr, NAME_label, label)

    return FAIL
end

# GRAPHICAL ROLE

# PORT: window.c updatePositionWindow
@pce function updatePositionWindow(sw::PceWindow)::status
    parent = getWindowGraphical(sw.device)

    if parent !== nothing && createdWindow(parent) &&
        parent.displayed == ON &&
        getIsDisplayedGraphical(sw, parent) == ON
        rx, ry, rox, roy = Ref(0), Ref(0), Ref(0), Ref(0)
        pen = valInt(sw.pen)

        offsetDeviceGraphical(sw, rx, ry)
        @DEBUG NAME_offset Cprintf("x = %d, y = %d\n", rx[], ry[])
        offset_window(parent, rox, roy)
        @DEBUG NAME_offset Cprintf("ox = %d, oy = %d\n", rox[], roy[])
        x = rx[] + valInt(sw.area.x) + rox[]
        y = ry[] + valInt(sw.area.y) + roy[]
        w = valInt(sw.area.w)
        h = valInt(sw.area.h)

        if !createdWindow(sw)
            @TRY sendPCE(sw, NAME_create, parent)
        end

        ws_geometry_window(sw, x, y, w, h, pen)
        UpdateScrollbarValuesWindow(sw)
    else
        uncreateWindow(sw)
        @assign sw displayed ON
    end

    return SUCCEED
end

# PORT: window.c updatePositionSubWindowsDevice
@pce function updatePositionSubWindowsDevice(dev::Device)::Nothing
    @for_cell cell dev.graphicals begin
        if instanceOfObject(cell.value, GD.ClassWindow)
            updatePositionWindow(cell.value)
        elseif instanceOfObject(cell.value, GD.ClassDevice)
            updatePositionSubWindowsDevice(cell.value)
        end
    end
end

# PORT: window.c subwindow_parent
"""
The <-parent that createWindow() records for a window created inside `parent`: a
window_decorator paints the window it holds itself, so a window inside one is not a
subwindow and carries no <-parent.
"""
@pce function subwindow_parent(parent::Union{Nothing, PceWindow})::Union{Nothing, PceWindow}
    if parent !== nothing && !instanceOfObject(parent, GD.ClassWindowDecorator)
        return parent
    end

    return nothing
end

# PORT: window.c reparentWindow
@pce function reparentWindow(sw::PceWindow)::status
    parent = getWindowGraphical(sw.device)

    if parent === nothing
        uncreateWindow(sw)
    elseif createdWindow(sw)
        was = isNil(sw.parent) ? nothing : sw.parent

        # Moved to a window other than the one it was created inside, which is what
        # ->decorate does when it wraps a window that is already a subwindow of another one.
        # Uncreate it, so that it leaves the <-subwindows of the old parent and is created
        # again under the new one. Left alone, it stays in a chain that says it is painted
        # at an offset in a window its <-device chain no longer leads to.
        subwindow_parent(parent) != was && uncreateWindow(sw)
    end

    return SUCCEED
end

# PORT: window.c deviceWindow
@pce function deviceWindow(sw::PceWindow, dev::Device)::status
    if notNil(dev)
        notNil(sw.frame) && sendPCE(sw.frame, NAME_delete, sw)

        if notNil(sw.decoration) && !EQ(dev, sw.decoration)
            return DeviceGraphical(sw.decoration, dev)
        end
    end

    return deviceGraphical(sw, dev)
end

# PORT: window.c displayedWindow
@pce function displayedWindow(sw::PceWindow, val::BoolObj)::status
    displayedGraphical(sw, val)
    notNil(sw.decoration) && displayedWindow(sw.decoration, val)

    if val == ON
        changed_window(sw, 0, 0, valInt(sw.area.w), valInt(sw.area.h), true)
        addChain(GD.ChangedWindows, sw)
    end

    return SUCCEED
end

# PORT: window.c scaleWindow
@pce function scaleWindow(sw::PceWindow, scale::PceInt)::status
    if sw.scale != scale
        @assign sw scale scale
        Cprintf("Rescaling to %s\n", pp(scale))
    end

    return SUCCEED
end

# PORT: window.c resizeWindow
@pce function resizeWindow(sw::PceWindow)::status
    if notNil(sw.resize_message)
        forwardReceiverCode(sw.resize_message, sw, sw, getSizeArea(sw.area))
    end

    return SUCCEED
end

# PORT: window.c resizeMessageWindow
@pce function resizeMessageWindow(sw::PceWindow, msg::Code)::status
    @assign sw resize_message msg

    createdWindow(sw) && qadSendv(sw, NAME_resize, 0, PceAny[])

    return SUCCEED
end

# COMPUTING

# PORT: window.c offset_window
"""
`offset_window(sw, x, y)` computes the offset of the coordinate system of the window as a
device, relative to the native window's coordinate system.
"""
@pce function offset_window(sw::PceWindow, x::Ref{Int}, y::Ref{Int})::Nothing
    x[] = valInt(sw.scroll_offset.x)
    y[] = valInt(sw.scroll_offset.y)
end

# PORT: window.c compute_window
@pce function compute_window(
    sw::PceWindow, x::Ref{Int}, y::Ref{Int}, w::Ref{Int}, h::Ref{Int}
)::Nothing
    x[] = 0
    y[] = 0
    w[] = valInt(sw.area.w)
    h[] = valInt(sw.area.h)
end

# PORT: window.c frame_offset_window
"""
`frame_offset_window(window|frame, frame, x, y)`: determine the frame of the object and the
relative position in this frame. Used for computing event-offsets.
"""
@pce function frame_offset_window(
    obj::PceAny, fr::Ref{FrameObj}, X::Ref{Int}, Y::Ref{Int}
)::status
    if instanceOfObject(obj, GD.ClassFrame)
        fr[] = FrameObj(obj)
        X[] = 0
        Y[] = 0

        return SUCCEED
    else
        x, y = 0, 0
        w = PceWindow(obj)

        while isNil(w.frame)
            if notNil(w.device)
                w2 = Ref{Device}(DEFAULT)
                ox, oy = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

                get_absolute_xy_graphical(w, w2, ox, oy)
                if instanceOfObject(w2[], GD.ClassWindow)
                    ox2, oy2 = Ref(0), Ref(0)

                    offset_window(w2[], ox2, oy2)
                    x += valInt(ox[]) + ox2[]
                    y += valInt(oy[]) + oy2[]
                    w = PceWindow(w2[])
                    continue
                end
            end
            return FAIL
        end

        x += valInt(w.area.x)
        y += valInt(w.area.y)

        fr[] = w.frame
        X[] = x
        Y[] = y

        @DEBUG NAME_position Cprintf(
            "frame_offset_window(%s) --> fr = %s, offset = %d,%d\n", pp(obj), pp(fr[]), x, y
        )
        return SUCCEED
    end
end

# PORT: window.c offset_windows
"""
Determine the offset between a window and an arbitrary other window or frame. Used for
event-position computations.
"""
@pce function offset_windows(w1::PceWindow, w2::PceAny, X::Ref{Int}, Y::Ref{Int})::Nothing
    fr1, fr2 = Ref(FrameObj(NIL)), Ref(FrameObj(NIL))
    ox1, oy1, ox2, oy2 = Ref(0), Ref(0), Ref(0), Ref(0)

    if EQ(w1, w2) || nonObject(w1) || nonObject(w2)
        X[] = Y[] = 0
    elseif frame_offset_window(w1, fr1, ox1, oy1) && frame_offset_window(w2, fr2, ox2, oy2)
        if fr1[] == fr2[]
            X[] = ox1[] - ox2[]
            Y[] = oy1[] - oy2[]
        else
            a1 = fr1[].area
            a2 = fr2[].area

            X[] = (ox1[] + valInt(a1.x)) - (ox2[] + valInt(a2.x))
            Y[] = (oy1[] + valInt(a1.y)) - (oy2[] + valInt(a2.y))
        end
    else                                   # not (or no longer) in a frame, e.g., during teardown
        @DEBUG NAME_window Cprintf("offset_windows(%s, %s): no frame\n", pp(w1), pp(w2))
        X[] = Y[] = 0
    end
end

# EVENT HANDLING

# PORT: window.c is_service_window
@pce function is_service_window(from::PceAny)::Int
    app::Union{Nothing, Application} = if instanceOfObject(from, GD.ClassGraphical)
        getApplicationGraphical(from)
    elseif instanceOfObject(from, GD.ClassFrame)
        FrameObj(from).application
    else
        Application(NIL)
    end

    @DEBUG NAME_service Cprintf("Event on %s app=%s\n", pp(from), pp(app))

    return if app !== nothing && notNil(app) && app.kind == NAME_service
        PCE_EXEC_SERVICE
    else
        PCE_EXEC_USER
    end
end

# PORT: window.c inspectWindow
"""
Support for `display->inspect_handler`. The naming of this is a bit old fashioned. Checks
whether there is a handler in the chain that may be capable of handling the event before
doing anything.
"""
@pce function inspectWindow(sw::PceWindow, ev::EventObj)::status
    d = getDisplayGraphical(sw)

    if d !== nothing
        @for_cell cell d.inspect_handlers begin
            h = Handler(cell.value)

            if isAEvent(ev, h.event)
                gr = completerInspectTarget(sw, ev)
                gr !== nothing && return isNil(gr) ? FAIL : inspectDisplay(d, gr, ev)
                return inspectDevice(sw, ev)
            end
        end
    end

    @DEBUG NAME_inspect Cprintf("inspectWindow(%s, %s) failed\n", pp(sw), pp(ev.id))
    return FAIL
end

# PORT: window.c eventOnMenuBarWindow
"""
Is `ev` on a menu bar of `sw`? Descends into the devices of the window along the topmost
graphical under the pointer.
"""
@pce function eventOnMenuBarWindow(sw::PceWindow, ev::EventObj)::Bool
    dev = Device(sw)

    while true
        hit::Union{Nothing, Graphical} = nothing
        x, y = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

        get_xy_event(ev, dev, OFF, x, y)
        @for_cell cell dev.graphicals begin        # last is on top
            gr = Graphical(cell.value)

            if gr.displayed == ON && inEventAreaGraphical(gr, x[], y[])
                hit = gr
            end
        end

        hit === nothing && return false
        instanceOfObject(hit, GD.ClassMenuBar) && return true
        if !instanceOfObject(hit, GD.ClassDevice) || instanceOfObject(hit, GD.ClassWindow)
            return false
        end
        dev = Device(hit)
    end
end

# PORT: window.c postEventWindow
@pce function postEventWindow(sw::PceWindow, ev::EventObj)::status
    rval = FAIL

    sw.current_event == ev && return FAIL  # I don't want loops

    old_event = sw.current_event
    addCodeReference(old_event)
    @assign sw current_event ev

    fr = getFrameWindow(sw, DEFAULT)

    if isAEvent(ev, NAME_areaEnter)
        if fr !== nothing && notNil(fr) &&
            focusFollowsMouseFrame(fr) &&
            getHyperedObject(fr, NAME_keyboardFocus, DEFAULT) === nothing
            sendPCE(fr, NAME_inputWindow, sw)
        end
        sendPCE(sw, NAME_hasPointer, ON)
    elseif isAEvent(ev, NAME_areaExit)
        sendPCE(sw, NAME_hasPointer, OFF)
    end

    inspectWindow(sw, ev) && @goto out

    # A click makes this window the keyboard focus of the frame. If the focus follows the
    # mouse, the window under the pointer already has the input focus and we must not turn
    # that into an explicit focus, as that stops the focus from following the pointer. A
    # window that does not want the keyboard does not take it from a window that has it. A
    # frame may still want to know about the click, e.g., to make the pane that holds the
    # window the one the user works in: if it defines ->window_clicked, it is told.
    #
    # A click on a menu bar leaves the focus where it is: the menu works on the window the
    # user was working in. While open, the menu bar grabs the keyboard (see
    # frame_keyboard_event()), and when it closes, including after closing a dialog opened
    # from it, the keys go back to that window.
    if isDownEvent(ev) && fr !== nothing && notNil(fr) &&
        (sw.input_focus == OFF || !focusFollowsMouseFrame(fr)) &&
        !eventOnMenuBarWindow(sw, ev)
        if sendPCE(sw, NAME_WantsKeyboardFocus) ||
            getHyperedObject(fr, NAME_keyboardFocus, DEFAULT) === nothing
            sendPCE(fr, NAME_keyboardFocus, sw)
        elseif hasSendMethodObject(fr, NAME_windowClicked)
            sendPCE(fr, NAME_windowClicked, sw)
        end
    end

    # The release of a key goes where its key-down went: to the keyboard focus. It is not a
    # keyboard event, so nothing that handles keys sees it unless it asks for key_up.
    if ev.id == NAME_keyUp
        if fr !== nothing && notNil(fr)
            iw = getKeyboardFocusFrame(fr)
            if iw !== nothing && iw != sw
                rval = eventFrame(fr, ev)
                @goto out
            end
        end
        if notNil(sw.keyboard_focus)
            rval = postEvent(ev, sw.keyboard_focus, DEFAULT)
            @goto out
        end
    end

    if isAEvent(ev, NAME_keyboard)
        kfr = getFrameWindow(sw, DEFAULT)

        if notNil(sw.focus) &&             # a combo box takes the keyboard
            completerShownDialogItem(sw.focus)
            rval = postEvent(ev, sw.focus, DEFAULT)
            @goto out
        end

        # A stay-up popup of a menu_bar or popup_gesture holds the focus and grabs the
        # pointer. It is operated with the cursor keys, Return and Escape, so the keyboard
        # goes there, not to the dialog item holding the keyboard focus, also if the grab is
        # held by another window of the frame, e.g. after F10 in an editor.
        gw = ws_grabbing_window()

        if gw !== nothing && gw == sw && notNil(sw.focus) && !EQ(sw.focus, sw)
            rval = postEvent(
                ev, sw.focus, isNil(sw.focus_recogniser) ? DEFAULT : sw.focus_recogniser
            )
            @goto out
        end
        if gw !== nothing && gw != sw && !isFreedObj(gw) &&
            instanceOfObject(gw, GD.ClassWindow) && notNil(gw.focus) &&
            kfr !== nothing && notNil(kfr) && getFrameWindow(gw, OFF) == kfr
            rval = postNamedEvent(ev, gw, DEFAULT, NAME_postEvent)
            @goto out
        end

        if notNil(kfr)
            iw = getKeyboardFocusFrame(kfr)
            if iw !== nothing && iw != sw
                rval = eventFrame(kfr, ev)
                @goto out
            end
        end
        if kfr !== nothing && notNil(kfr) && menuBarKeyFrame(kfr, ev)
            rval = SUCCEED
            @goto out
        end
        if notNil(sw.keyboard_focus)
            rval = postEvent(ev, sw.keyboard_focus, DEFAULT)
            @goto out
        end
    end

    if notNil(sw.focus)
        if EQ(sw.focus, sw) && isNil(sw.focus_recogniser)
            rval = sendPCE(sw, NAME_event, ev)
        else
            @DEBUG NAME_focus Cprintf(
                "FOCUS: Directing focussed %s event to %s\n",
                pp(ev.id),
                isNil(sw.focus_recogniser) ? pp(sw.focus) : pp(sw.focus_recogniser)
            )
            rval = postEvent(
                ev, sw.focus, isNil(sw.focus_recogniser) ? DEFAULT : sw.focus_recogniser
            )
        end

        isFreedObj(sw) && return rval

        if isUpEvent(ev) &&
            (isDefault(sw.focus_button) || getButtonEvent(ev) == sw.focus_button)
            focusWindow(sw, NIL, NIL, NIL, NIL)
        end

        @goto out
    end

    # The fixed layer is painted over the content, so it is offered the event first, here
    # rather than in a ->event method, as a window subclass with one of its own would shadow
    # that. A window holding the focus is left alone: a gesture in progress owns the
    # pointer.
    if isNil(sw.focus)
        rval = eventFixedWindow(sw, ev)
        rval && @goto out
    end

    # This code looks a bit awkward, but prevents a -Warray-bounds warning from gcc-11
    if notNil(sw.focus)
        if !EQ(sw.focus, sw) || notNil(sw.focus_recogniser)
            rval = sendPCE(sw, NAME_event, ev)
        end
    else
        rval = sendPCE(sw, NAME_event, ev)
    end

    if !rval
        sb::PceAny = if hasGetMethodObject(sw, NAME_verticalScrollbar)
            getPCE(sw, NAME_verticalScrollbar)
        else
            nothing
        end
        # SYNC: 11.1.0 xpce f7b5ecef4.  <-vertical_scrollbar is @nil if the window has no bar (now)
        obj::PceAny = sb !== nothing && notNil(sb) ? ScrollBar(sb).object : sw

        rval = mapWheelMouseEvent(ev, obj)
    end

    if !rval && isDownEvent(ev)
        rval = postEvent(ev, sw, popupGesture())
    end

    @label out
    isFreedObj(sw) && @goto destroyed

    if rval == FAIL && isAEvent(ev, NAME_keyboard)
        rval = sendPCE(sw, NAME_typed, ev, ON)
        rval && @goto out
    end

    # A gesture may have grabbed the pointer while handling this event, `split_move ->start`
    # does, and the window it grabs for need not be the one the click landed on. From here
    # on every pointer event goes to the grabbing window, so it is its cursor that must
    # show; leaving it to the next event would only change the cursor once the pointer
    # moves.
    grabbed = ws_grabbing_window()

    if grabbed !== nothing && grabbed != sw && !isFreedObj(grabbed) &&
        instanceOfObject(grabbed, GD.ClassWindow)
        updateCursorWindow(grabbed)
    else
        updateCursorWindow(sw)
    end
    @assign sw current_event old_event

    @label destroyed
    delCodeReference(old_event)

    return rval
end

# PORT: window.c keyWindow
"""
A window displayed inside another graphical, such as a dialog on the tab of a tabbed_window,
offers an accelerator key to its graphicals, so it reaches the items of the tab from
outside.
"""
@pce function keyWindow(sw::PceWindow, key::Name)::status
    @for_chain sw.graphicals gr begin
        sendPCE(gr, NAME_key, key) && return SUCCEED
    end

    return FAIL
end

# PORT: window.c typedWindow
@pce function typedWindow(sw::PceWindow, id::EventId, delegate::BoolObj)::status
    key = characterName(id)

    @for_chain sw.graphicals gr begin
        sendPCE(gr, NAME_key, key) && return SUCCEED
    end

    if delegate == ON
        if notNil(sw.frame)
            return sendPCE(sw.frame, NAME_typed, id)
        elseif notNil(sw.device)
            dsw = getWindowGraphical(sw.device)
            dsw !== nothing && return sendPCE(dsw, NAME_typed, id, delegate)
        end
    end

    return FAIL
end

# FOCUS

# PORT: window.c inputFocusWindow
@pce function inputFocusWindow(sw::PceWindow, val::BoolObj)::status
    @DEBUG NAME_keyboard Cprintf("inputFocusWindow(%s, %s)\n", pp(sw), pp(val))

    if sw.input_focus != val
        @assign sw input_focus val
        if notNil(sw.keyboard_focus)
            generateEventGraphical(
                sw.keyboard_focus,
                val == ON ? NAME_activateKeyboardFocus : NAME_deactivateKeyboardFocus
            )
        end
    end

    if instanceOfObject(sw, GD.ClassWindowDecorator)
        dw = WindowDecorator(sw)

        sw = dw.window
        inputFocusWindow(sw, val)
    end

    return SUCCEED
end

# PORT: window.c keyboardFocusWindow
"""
Should we fetch the keyboard focus of our frame? For keyboard driven operation, this appears
necessary. Otherwise, I don't know.
"""
@pce function keyboardFocusWindow(sw::PceWindow, gr::Graphical)::status
    @DEBUG NAME_keyboard Cprintf("keyboardFocusWindow(%s, %s)\n", pp(sw), pp(gr))

    if !isNil(gr) && sw.input_focus == OFF
        fr = getFrameWindow(sw, OFF)

        fr !== nothing && sendPCE(fr, NAME_keyboardFocus, sw)
    end

    focus = sw.keyboard_focus
    if focus != gr
        if notNil(focus) && !onFlag(focus, F_FREED | F_FREEING)
            @assign sw keyboard_focus NIL
            generateEventGraphical(focus, NAME_releaseKeyboardFocus)
        end

        if instanceOfObject(gr, GD.ClassButton) !=
            instanceOfObject(sw.keyboard_focus, GD.ClassButton)
            defb = getDefaultButtonDevice(sw)
            defb !== nothing && defb.look == NAME_xpce && changedDialogItem(defb)
        end

        @assign sw keyboard_focus gr
        if notNil(gr)
            generateEventGraphical(
                gr,
                if sw.input_focus == ON
                    NAME_activateKeyboardFocus
                else
                    NAME_obtainKeyboardFocus
                end
            )
        end
    end

    return SUCCEED
end

# PORT: window.c focusWindow
@pce function focusWindow(
    sw::PceWindow, gr::Graphical, recogniser::Recogniser, cursor::CursorObj, button::Name
)::status
    @DEBUG NAME_focus Cprintf(
        "FOCUS: focusWindow(%s, %s, %s, %s, %s)\n",
        pp(sw), pp(gr), pp(recogniser), pp(cursor), pp(button)
    )

    if isNil(gr)
        notNil(sw.focus) && generateEventGraphical(sw.focus, NAME_releaseFocus)

        @assign sw focus NIL
        @assign sw focus_recogniser NIL
        @assign sw focus_cursor NIL
        @assign sw focus_button NIL
        @assign sw focus_event NIL
    else
        if sw.focus != gr
            notNil(sw.focus) && generateEventGraphical(sw.focus, NAME_releaseFocus)
            @assign sw focus gr
            generateEventGraphical(sw.focus, NAME_obtainFocus)
        end
        @assign sw focus_recogniser (isDefault(recogniser) ? NIL : recogniser)
        notDefault(cursor) && @assign sw focus_cursor cursor
        if isDefault(button) && notNil(sw.current_event) && isDownEvent(sw.current_event)
            @assign sw focus_button getButtonEvent(sw.current_event)
        else
            @assign sw focus_button button
        end
        @assign sw focus_event sw.current_event
    end

    return SUCCEED
end

# COMPUTE

# PORT: window.c computeBoundingBoxWindow
"""
Hacky: the bounding box of a device is <-area, while a window uses <-bounding_box (the area
is the area in its role as a graphical). Switches the two temporarily to allow for using the
same methods of computation. Just passing an extra argument to updateBoundingBoxDevice()
does not help, as the interface to the public method `layout_manager->compute_bounding_box`
would have to change too.
"""
@pce function computeBoundingBoxWindow(sw::PceWindow)::status
    if sw.badBoundingBox == ON
        od = PceAny[nothing, nothing, nothing, nothing]    # ax, ay, aw, ah
        a = sw.area

        sw.area = sw.bounding_box
        changed = updateBoundingBoxDevice(sw, od)
        sw.area = a

        changed && qadSendv(sw, NAME_changedUnion, 4, od)

        @assign sw badBoundingBox OFF
    end

    return SUCCEED
end

# PORT: window.c computeWindow
@pce function computeWindow(sw::PceWindow)::status
    if notNil(sw.request_compute)
        computeGraphicalsDevice(sw)
        computeLayoutDevice(sw)

        # The fixed layer is placed against <-content_area, which is what is visible less
        # any scrollbar I draw myself, and a scrollbar is one of the graphicals just laid
        # out, and comes and goes without my geometry changing. So they are placed last, and
        # every time, which ->compute makes cheap when the answer has not moved.
        if notNil(sw.fixed_graphicals)
            @for_cell cell sw.fixed_graphicals begin
                gr = Graphical(cell.value)

                requestComputeGraphical(gr, DEFAULT)
                ComputeGraphical(gr)
            end
        end

        computeBoundingBoxWindow(sw)

        @assign sw request_compute NIL
    end

    return SUCCEED
end

# REDRAW

# PORT: window.c union_iarea
@pce function union_iarea(c::iarea, a::iarea, b::iarea)::Nothing
    cx = min(a.x, b.x)
    cy = min(a.y, b.y)
    cw = max(a.x + a.w, b.x + b.w) - cx
    ch = max(a.y + a.h, b.y + b.h) - cy

    c.x = cx
    c.y = cy
    c.w = cw
    c.h = ch
end

# PORT: window.c inside_iarea
@pce function inside_iarea(a::iarea, b::iarea)::status
    if b.x >= a.x && b.x + b.w <= a.x + a.w && b.y >= a.y && b.y + b.h <= a.y + a.h
        return SUCCEED
    end

    return FAIL
end

# PORT: window.c intersect_iarea
"Shrink `a` with `b`; fail if empty."
@pce function intersect_iarea(a::iarea, b::iarea)::status
    x = a.x > b.x ? a.x : b.x
    y = a.y > b.y ? a.y : b.y
    w = (a.x + a.w < b.x + b.w ? a.x + a.w : b.x + b.w) - x
    h = (a.y + a.h < b.y + b.h ? a.y + a.h : b.y + b.h) - y

    (w < 0 || h < 0) && return FAIL

    a.x = x
    a.y = y
    a.w = w
    a.h = h

    return SUCCEED
end

# PORT: window.c changed_window
"C's `CHDEBUG` prints nothing, as O_CHDEBUG is not defined; its calls are left out."
@pce function changed_window(
    sw::PceWindow, x::Int, y::Int, w::Int, h::Int, clear::Int
)::Nothing
    best::Union{Nothing, update_area} = nothing
    ok = 10                                # max badness

    x, y, w, h = NormaliseArea(x, y, w, h)
    (w == 0 || h == 0) && return nothing

    new_ = iarea(x, y, w, h)
    na = new_.w * new_.h

    a = sw.changes_data
    while a !== nothing
        if inside_iarea(a.area, new_)
            return nothing                 # perfect
        elseif inside_iarea(new_, a.area)
            a.area = new_
            a.clear = clear
            a.size = na

            return nothing
        elseif clear == a.clear
            u = iarea()

            union_iarea(u, a.area, new_)
            ua = u.w * u.h
            aa = a.size

            nok = div(10 * (ua - (aa + na)), aa + na)
            if nok < ok
                ok = nok
                best = a
            end
        end
        a = a.next
    end

    if best !== nothing
        union_iarea(best.area, best.area, new_)

        clear != 0 && (best.clear = clear)
    else
        sw.changes_data = update_area(new_, clear, false, na, sw.changes_data)
    end
end

# PORT: window.c unlink_changes_data_window
@pce function unlink_changes_data_window(sw::PceWindow)::Nothing
    sw.changes_data = nothing

    deleteChain(GD.ChangedWindows, sw)
end

# PORT: window.c combine_changes_window
@pce function combine_changes_window(sw::PceWindow)::Nothing
    a = sw.changes_data
    while a !== nothing
        if a.deleted == 0
            b = sw.changes_data
            while b !== nothing
                if b.deleted == 0 && b !== a && inside_iarea(a.area, b.area)   # B is in A
                    b.deleted = true
                end
                b = b.next
            end
        end
        a = a.next
    end
end

# PORT: window.c redrawWindow
@pce function redrawWindow(sw::PceWindow, a::Area)::status
    changed_window(
        sw,
        -valInt(sw.scroll_offset.x),
        -valInt(sw.scroll_offset.y),
        valInt(sw.area.w),
        valInt(sw.area.h),
        true
    )

    addChain(GD.ChangedWindows, sw)

    return SUCCEED
end

# PORT: window.c pceRedrawWindow
# SYNC 11.0.4: d4049f59b
@pce function pceRedrawWindow(sw::PceWindow)::status
    ofr = setUpdatingFrame(getFrameWindow(sw, OFF))

    @DEBUG NAME_window Cprintf(
        "Redrawing %s (displayed: %s %screated)\n",
        pp(sw), pp(sw.displayed), createdWindow(sw) ? "" : "not "
    )

    if sw.displayed == ON && createdWindow(sw)
        visible = iarea()
        changed = false

        mark = markAnswerStack()
        # We must block Prolog threads from modifying the graphics of this window while
        # redrawing.
        setRedrawing(true)
        ComputeGraphical(sw)
        combine_changes_window(sw)

        visible_window(sw, visible)

        a = sw.changes_data
        sw.changes_data = nothing          # taken off first: if drawing stops halfway the data is fine
        @DEBUG NAME_changesData Cprintf("%s:\n", pp(sw))
        while a !== nothing
            b = a.next
            if a.deleted == 0 && intersect_iarea(a.area, visible)
                @DEBUG NAME_changesData Cprintf(
                    "\tUpdate %d %d %d %d (%s)\n",
                    a.area.x, a.area.y, a.area.w, a.area.h,
                    a.clear != 0 ? "clear" : "no clear"
                )
                RedrawAreaWindow(sw, a.area, a.clear)
                changed = true
            end
            a = b
        end
        setRedrawing(false)
        rewindAnswerStack(mark, NIL)

        if changed
            fr = getFrameWindow(sw, OFF)

            fr !== nothing && addChain(GD.ChangedFrames, fr)
        end
    end

    deleteChain(GD.ChangedWindows, sw)
    setUpdatingFrame(ofr)

    return SUCCEED
end

# PORT: window.c RedrawAreaWindow
@pce function RedrawAreaWindow(sw::PceWindow, a::iarea, clear::Int)::status
    (sw.displayed == OFF || !createdWindow(sw)) && return SUCCEED

    if a.w != 0 && a.h != 0
        ox, oy, dw, dh = Ref(0), Ref(0), Ref(0), Ref(0)

        mark = markAnswerStack()
        if S_window.oa === nothing
            S_window.oa = Area(newObject(GD.ClassArea))
            protectObject(S_window.oa)
        end
        oa::Area = S_window.oa

        compute_window(sw, ox, oy, dw, dh)
        ox[] += valInt(sw.scroll_offset.x)
        oy[] += valInt(sw.scroll_offset.y)

        d_offset(ox[], oy[])

        if d_window(sw, a.x, a.y, a.w, a.h, clear, true)
            @assign oa x toInt(a.x)
            @assign oa y toInt(a.y)
            @assign oa w toInt(a.w)
            @assign oa h toInt(a.h)
            qadSendv(sw, NAME_RedrawArea, 1, PceAny[oa])
            d_done()
        end

        rewindAnswerStack(mark, NIL)
    end

    return SUCCEED
end

# <-fixed_graphicals are painted after the content and in the coordinates of what is on
# screen rather than of what is being shown: the scroll translation RedrawAreaWindow() put
# in is taken out again around them. That is what makes a grip in the corner of a window
# stay in the corner however far the window is scrolled.
#
# `a` arrives in content coordinates, and view = content + scroll_offset, so the damaged
# rectangle is moved by the offset for their benefit and moved back afterwards.

# PORT: window.c displayFixedWindow
"""
`->display_fixed: graphical, [point]`

Display a graphical in the layer that does not scroll. It is a graphical of mine in every
other way (<-device, <-window, <-frame, ->compute and events all work as usual), but it is
placed in the coordinates of what is on screen and painted after the content, so it stays
where it is put however far the window is scrolled and is never covered by what is in it.
<-visible and <-content_area say where there is room.
"""
@pce function displayFixedWindow(sw::PceWindow, gr::Graphical, pos::Point)::status
    if EQ(gr.device, sw) && memberChain(sw.fixed_graphicals, gr)
        notDefault(pos) && setGraphical(gr, pos.x, pos.y, DEFAULT, DEFAULT)
        return SUCCEED
    end

    notNil(gr.device) && sendPCE(gr.device, NAME_erase, gr)
    appendChain(sw.fixed_graphicals, gr)
    @assign gr device sw
    requestComputeGraphical(gr, DEFAULT)   # it is placed against my size, which it has yet to see
    if notDefault(pos)
        var = getInstanceVariableClass(classOfObject(gr), NAME_autoAlign)

        var !== nothing && sendVariable(var, gr, OFF)
        setGraphical(gr, pos.x, pos.y, DEFAULT, DEFAULT)
    end
    qadSendv(gr, NAME_reparent, 0, PceAny[])
    if gr.displayed == ON                  # moved here from another window: nothing else asks for it
        displayedGraphicalDevice(sw, gr, ON)       # to be painted here
    else
        DisplayedGraphical(gr, ON)
    end

    return SUCCEED
end

# PORT: window.c addFixedGraphicalsWindow
"""
<-contains also answers the fixed layer: a fixed graphical is a graphical of mine like any
other, so ->destroy must take it with me and a tool that walks the visual hierarchy must
find it. Both go through <-contains. See `visual ->destroy`.

A subclass that answers something else of its own (a browser answers the dict it shows
rather than the graphicals that draw it) adds its fixed layer to that with
addFixedGraphicalsWindow().
"""
@pce function addFixedGraphicalsWindow(
    sw::PceWindow, ch::Union{Nothing, Chain}
)::Union{Nothing, Chain}
    if notNil(sw.fixed_graphicals) && !emptyChain(sw.fixed_graphicals)
        all_ = Chain(answerObject(GD.ClassChain))

        if ch !== nothing
            @for_cell cell ch appendChain(all_, cell.value)
        end
        @for_cell cell sw.fixed_graphicals appendChain(all_, cell.value)

        return all_
    end

    return ch
end

# PORT: window.c getContainsWindow
@pce function getContainsWindow(sw::PceWindow)::Union{Nothing, Chain}
    return addFixedGraphicalsWindow(sw, sw.graphicals)
end

# PORT: window.c getMemberWindow
"""
<-member also finds a graphical of the fixed layer: it is a graphical of mine, and whoever
asks for one by name has no reason to care which chain it is in.
"""
@pce function getMemberWindow(sw::PceWindow, name::Name)::Union{Nothing, Graphical}
    gr = getMemberDevice(sw, name)
    gr !== nothing && return gr

    if notNil(sw.fixed_graphicals)
        @for_cell cell sw.fixed_graphicals begin
            Graphical(cell.value).name == name && return cell.value
        end
    end

    return nothing
end

# PORT: window.c eventFixedWindow
"""
Events for the fixed layer. It is painted over the content, so it is offered the event
first, and it is hit-tested in the coordinates of what is on screen, `area == ON`, because
that is where it was drawn. Everything else falls through to the ordinary device behaviour.
"""
@pce function eventFixedWindow(sw::PceWindow, ev::EventObj)::status
    if sw.active != OFF && notNil(sw.fixed_graphicals) && !emptyChain(sw.fixed_graphicals)
        ox, oy = Ref(0), Ref(0)

        # view coordinates: the same as get_xy_event_window() with area == ON
        offset_windows(sw, ev.window, ox, oy)
        x = valFloor(ev.x) - ox[]
        y = valFloor(ev.y) - oy[]

        @for_cell cell sw.fixed_graphicals begin
            gr = Graphical(cell.value)

            if gr.displayed == ON && inEventAreaGraphical(gr, toInt(x), toInt(y)) &&
                postEvent(ev, gr, DEFAULT)
                return SUCCEED
            end
        end
    end

    return FAIL
end

# PORT: window.c eraseWindow
@pce function eraseWindow(sw::PceWindow, gr::Graphical)::status
    if notNil(sw.fixed_graphicals) && memberChain(sw.fixed_graphicals, gr)
        subGraphical(gr, sw.keyboard_focus) && keyboardFocusWindow(sw, NIL)
        subGraphical(gr, sw.focus) && focusWindow(sw, NIL, NIL, NIL, NIL)

        if gr.displayed == ON
            changedAreaGraphical(gr, gr.area.x, gr.area.y, gr.area.w, gr.area.h)
        end
        deleteChain(sw.recompute, gr)
        deleteChain(sw.pointed, gr)
        @assign gr device NIL
        @GcProtect sw deleteChain(sw.fixed_graphicals, gr)
        isFreedObj(gr) || qadSendv(gr, NAME_reparent, 0, PceAny[])

        return SUCCEED
    end

    return eraseDevice(sw, gr)
end

# PORT: window.c redrawAreaWindow
@pce function redrawAreaWindow(sw::PceWindow, a::Area)::status
    if notNil(sw.layout_manager)
        qadSendv(sw.layout_manager, NAME_redrawBackground, 1, PceAny[a])
    end

    @for_cell cell sw.graphicals RedrawArea(cell.value, a)

    if notNil(sw.fixed_graphicals) && !emptyChain(sw.fixed_graphicals)
        sox = valInt(sw.scroll_offset.x)
        soy = valInt(sw.scroll_offset.y)

        r_offset(-sox, -soy)
        @assign a x toInt(valInt(a.x) + sox)
        @assign a y toInt(valInt(a.y) + soy)
        @for_cell cell sw.fixed_graphicals RedrawArea(cell.value, a)
        @assign a x toInt(valInt(a.x) - sox)
        @assign a y toInt(valInt(a.y) - soy)
        r_offset(sox, soy)
    end

    if notNil(sw.layout_manager)
        qadSendv(sw.layout_manager, NAME_redrawForeground, 1, PceAny[a])
    end

    return SUCCEED
end

# PORT: window.c saveWindow
"""
`graphical->pdf` and `->svg` save <-area (the visible part). A window's content may extend
beyond the visible area, so override to use the full <-bounding_box and offset the page so
the bounding box maps onto it.
"""
@pce function saveWindow(
    sw::PceWindow, dest::FileObj, scale::PceInt, open_::Function
)::status
    isDefault(scale) && (scale = toNum(1.0))

    ComputeGraphical(sw)
    bb = sw.bounding_box

    fn = getOsNameFile(dest)
    if fn !== nothing &&
        open_(nameToFN(fn), valInt(bb.w), valInt(bb.h), valNum(scale))
        d_offset(-valInt(bb.x), -valInt(bb.y))
        sendPCE(sw, NAME_RedrawArea, bb)
        d_done()
        return SUCCEED
    end

    return FAIL
end

# PORT: window.c pdfWindow
@pce function pdfWindow(sw::PceWindow, dest::FileObj, scale::PceInt)::status
    return saveWindow(sw, dest, scale, d_pdf)
end

# PORT: window.c svgWindow
@pce function svgWindow(sw::PceWindow, dest::FileObj, scale::PceInt)::status
    return saveWindow(sw, dest, scale, d_svg)
end

# SCROLLING

# PORT: window.c scrollWindow
@pce function scrollWindow(
    sw::PceWindow, x::PceInt, y::PceInt, ax::BoolObj, ay::BoolObj
)::status
    ox = valInt(sw.scroll_offset.x)
    oy = valInt(sw.scroll_offset.y)

    nx = if notDefault(x)
        ax == ON ? -valInt(x) : ox - valInt(x)
    else
        ox
    end
    ny = if notDefault(y)
        ay == ON ? -valInt(y) : oy - valInt(y)
    else
        oy
    end

    clamp_x = sw.restrict_scroll == ON && notDefault(x) && ax == OFF
    clamp_y = sw.restrict_scroll == ON && notDefault(y) && ay == OFF

    if clamp_x || clamp_y
        computeBoundingBoxWindow(sw)
        bb = sw.bounding_box
        p = valInt(sw.pen)                 # see visible_window()
        vp_w = valInt(sw.area.w) - 2 * p
        vp_h = valInt(sw.area.h) - 2 * p
        bx, by = valInt(bb.x), valInt(bb.y)
        bw, bh = valInt(bb.w), valInt(bb.h)

        # The world origin belongs to the scrollable region, so a margin left above or left
        # of the content (e.g. a dialog's border) can be scrolled back into view.
        if bx > 0
            bw += bx
            bx = 0
        end
        if by > 0
            bh += by
            by = 0
        end

        # The viewport's top-left in world space is (-nx, -ny). Keep it in [bx, bx+bw-vp_w]
        # x [by, by+bh-vp_h]; when content is smaller than the viewport on an axis, both
        # bounds collapse so that axis cannot scroll. Only clamp for relative scrolls (ax/ay
        # == OFF): absolute ->scroll_to / ->normalise / ->scroll_vertical(_, file, _) calls
        # are honoured literally so e.g. doc_window->clear's scroll_to(0,0) preserves any
        # intentional left/top margin.
        if clamp_x
            lo_x, hi_x = bx, bx + bw - vp_w
            hi_x < lo_x && (hi_x = lo_x)
            top_x = -nx
            top_x < lo_x && (top_x = lo_x)
            top_x > hi_x && (top_x = hi_x)
            nx = -top_x
        end
        if clamp_y
            lo_y, hi_y = by, by + bh - vp_h
            hi_y < lo_y && (hi_y = lo_y)
            top_y = -ny
            top_y < lo_y && (top_y = lo_y)
            top_y > hi_y && (top_y = hi_y)
            ny = -top_y
        end
    end

    if ox != nx || ny != oy
        so = sw.scroll_offset
        @assign so x toInt(nx)
        @assign so y toInt(ny)

        UpdateScrollbarValuesWindow(sw)
        updatePositionSubWindowsDevice(sw)

        rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
        p = valInt(sw.pen)

        compute_window(sw, rx, ry, rw, rh)
        rx[] -= valInt(sw.scroll_offset.x) + p
        ry[] -= valInt(sw.scroll_offset.y) + p

        # should use block-move and only consider a small part changed
        changed_window(sw, rx[], ry[], rw[], rh[], true)
        addChain(GD.ChangedWindows, sw)
    end

    return SUCCEED
end

# PORT: window.c scrollToWindow
@pce function scrollToWindow(sw::PceWindow, pos::Point)::status
    return scrollWindow(sw, pos.x, pos.y, ON, ON)
end

# PORT: window.c DO_X
const DO_X = 0x1
# PORT: window.c DO_Y
const DO_Y = 0x2

# PORT: window.c normalise_window
@pce function normalise_window(sw::PceWindow, a::Area, xy::Int)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)        # see getVisibleWindow()
    p = valInt(sw.pen)
    sx = -valInt(sw.scroll_offset.x)
    sy = -valInt(sw.scroll_offset.y)
    nsx, nsy = sx, sy
    ax, ay = valInt(a.x), valInt(a.y)
    aw, ah = valInt(a.w), valInt(a.h)

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    @DEBUG NAME_normalise Cprintf("Normalise to: %d, %d %d x %d\n", ax, ay, aw, ah)

    compute_window(sw, rx, ry, rw, rh)
    x = rx[] - (valInt(sw.scroll_offset.x) + p)
    y = ry[] - (valInt(sw.scroll_offset.y) + p)
    w, h = rw[], rh[]

    @DEBUG NAME_normalise Cprintf("Visible: %d, %d %d x %d\n", x, y, w, h)

    if (xy & DO_X) != 0 && ax + aw > x + w
        shift = (ax + aw) - (x + w)
        nsx += shift
        x += shift
        @DEBUG NAME_normalise Cprintf("left by %d\n", shift)
    end
    if (xy & DO_Y) != 0 && ay + ah > y + h
        shift = (ay + ah) - (y + h)
        nsy += shift
        y += shift
        @DEBUG NAME_normalise Cprintf("up by %d\n", shift)
    end
    if (xy & DO_X) != 0 && ax < x
        nsx -= x - ax
        @DEBUG NAME_normalise Cprintf("right by %d\n", x - ax)
    end
    if (xy & DO_Y) != 0 && ay < y
        nsy -= y - ay
        @DEBUG NAME_normalise Cprintf("down by %d\n", y - ay)
    end

    if nsx != sx || nsy != sy
        scrollWindow(
            sw,
            nsx != sx ? toInt(nsx) : DEFAULT,
            nsy != sy ? toInt(nsy) : DEFAULT,
            ON, ON
        )
    end

    return SUCCEED
end

# PORT: window.c normaliseWindow
@pce function normaliseWindow(sw::PceWindow, obj::PceAny, mode::Name)::status
    xy = if mode == NAME_x
        DO_X
    elseif mode == NAME_y
        DO_Y
    else
        DO_X | DO_Y
    end

    instanceOfObject(obj, GD.ClassArea) && return normalise_window(sw, obj, xy)

    ComputeGraphical(sw)
    notNil(sw.decoration) && ComputeGraphical(sw.decoration)

    if instanceOfObject(obj, GD.ClassGraphical)
        a = getAbsoluteAreaGraphical(obj, sw)

        normalise_window(sw, a, xy)
        doneObject(a)

        return SUCCEED
    end

    @pceassert instanceOfObject(obj, GD.ClassChain)

    ca = Area(tempObject(GD.ClassArea))

    @for_cell cell Chain(obj) begin
        gr = checkType(cell.value, GD.TypeGraphical, NIL)
        if gr !== nothing
            a2 = getAbsoluteAreaGraphical(gr, sw)

            unionNormalisedArea(ca, a2)
            doneObject(a2)
        end
    end

    if ca.w != ZERO && ca.h != ZERO
        normalise_window(sw, ca, xy)
    end
    considerPreserveObject(ca)

    return SUCCEED
end

# PORT: window.c scrollHorizontalWindow
@pce function scrollHorizontalWindow(
    sw::PceWindow, dir::Name, unit::Name, amount::PceInt, force::BoolObj
)::status
    if force != ON && (
        !instanceOfObject(sw.decoration, GD.ClassWindowDecorator) ||
        isNil(WindowDecorator(sw.decoration).horizontal_scrollbar)
    )
        return FAIL
    end

    if unit == NAME_file
        bb = sw.bounding_box

        if dir == NAME_goto
            h = div((valInt(bb.w) - valInt(sw.area.w)) * valInt(amount), 1000)

            scrollWindow(sw, toInt(h + valInt(bb.x)), DEFAULT, ON, ON)
        end
    elseif unit == NAME_page
        a = sw.area
        d = div(valInt(a.w) * valInt(amount), 1000)

        scrollWindow(sw, toInt(dir == NAME_forwards ? d : -d), DEFAULT, OFF, ON)
    elseif unit == NAME_line
        d = round(Int, 20 * valNum(amount), RoundNearestTiesAway)

        scrollWindow(sw, toInt(dir == NAME_forwards ? d : -d), DEFAULT, OFF, ON)
    end

    return SUCCEED
end

# PORT: window.c scrollVerticalWindow
@pce function scrollVerticalWindow(
    sw::PceWindow, dir::Name, unit::Name, amount::PceInt, force::BoolObj
)::status
    if force != ON && (
        !instanceOfObject(sw.decoration, GD.ClassWindowDecorator) ||
        isNil(WindowDecorator(sw.decoration).vertical_scrollbar)
    )
        return FAIL
    end

    if unit == NAME_file
        bb = sw.bounding_box

        if dir == NAME_goto
            h = div((valInt(bb.h) - valInt(sw.area.h)) * valInt(amount), 1000)

            scrollWindow(sw, DEFAULT, toInt(h + valInt(bb.y)), ON, ON)
        end
    elseif unit == NAME_page
        a = sw.area
        d = div(valInt(a.h) * valInt(amount), 1000)

        scrollWindow(sw, DEFAULT, toInt(dir == NAME_forwards ? d : -d), ON, OFF)
    elseif unit == NAME_line               # fractional amount: smooth_scroll
        d = round(Int, 20 * valNum(amount), RoundNearestTiesAway)

        scrollWindow(sw, DEFAULT, toInt(dir == NAME_forwards ? d : -d), ON, OFF)
    end

    return SUCCEED
end

# PORT: window.c UpdateScrollbarValuesWindow
@pce function UpdateScrollbarValuesWindow(sw::PceWindow)::status
    return qadSendv(sw, NAME_updateScrollBarValues, 0, PceAny[])
end

# PORT: window.c updateScrollbarValuesWindow
@pce function updateScrollbarValuesWindow(sw::PceWindow)::status
    notNil(sw.decoration) && requestComputeScrollbarsWindowDecorator(sw.decoration)

    return SUCCEED
end

# PORT: window.c changedUnionWindow
@pce function changedUnionWindow(
    sw::PceWindow, ox::PceInt, oy::PceInt, ow::PceInt, oh::PceInt
)::status
    return UpdateScrollbarValuesWindow(sw)
end

# PORT: window.c view_region
@pce function view_region(x::Int, w::Int, rx::Int, rw::Int)::Int
    if rx > x
        w -= rx - x
        x = rx
    end

    x + w > rx + rw && (w = rx + rw - x)

    return w < 0 ? 2 : w
end

# PORT: window.c bubbleScrollBarWindow
"Update the bubble of the scroll_bar."
@pce function bubbleScrollBarWindow(sw::PceWindow, sb::ScrollBar)::status
    ComputeGraphical(sw)                   # a stale union latches the bar on
    bb = sw.bounding_box
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    hor = sb.orientation == NAME_horizontal
    start = valInt(hor ? bb.x : bb.y)
    length_ = valInt(hor ? bb.w : bb.h)

    compute_window(sw, rx, ry, rw, rh)
    x = rx[] - valInt(sw.scroll_offset.x)
    y = ry[] - valInt(sw.scroll_offset.y)
    # x, y, w, h: visible area

    view = view_region(
        start, length_,
        hor ? -valInt(sw.scroll_offset.x) : -valInt(sw.scroll_offset.y),
        hor ? rw[] : rh[]
    )
    start = (hor ? x : y) - start

    start < 0 && (start = 0)
    start > length_ - view && (start = length_ - view)

    return bubbleScrollBar(sb, toInt(length_), toInt(start), toInt(view))
end

# MOVE THE POINTER

# PORT: window.c pointerWindow
@pce function pointerWindow(sw::PceWindow, pos::Point)::status
    if createdWindow(sw)
        ox, oy = Ref(0), Ref(0)

        offset_window(sw, ox, oy)
        ws_move_pointer(sw, valInt(pos.x) + ox[], valInt(pos.y) + oy[])
    end

    return SUCCEED
end

# CURSOR

# PORT: window.c focusCursorWindow
@pce function focusCursorWindow(sw::PceWindow, cursor::CursorObj)::status
    @assign sw focus_cursor cursor

    return updateCursorWindow(sw)
end

# PORT: window.c getDisplayedCursorWindow
@pce function getDisplayedCursorWindow(sw::PceWindow)::Union{Nothing, CursorObj}
    if notNil(sw.focus)
        notNil(sw.focus_cursor) && return sw.focus_cursor
        notNil(sw.focus.cursor) && return sw.focus.cursor
    end

    rval = getDisplayedCursorDevice(sw)
    rval !== nothing && notNil(rval) && return rval

    return sw.cursor
end

# PORT: window.c updateCursorWindow
@pce function updateCursorWindow(sw::PceWindow)::status
    @DEBUG NAME_cursor Cprintf("Updating cursor for %s\n", pp(sw))
    if ws_created_window(sw)
        cursor = getDisplayedCursorWindow(sw)

        @DEBUG NAME_cursor Cprintf("Cursor for %s is %s\n", pp(sw), pp(cursor))
        cursor === nothing && (cursor = CursorObj(NIL))

        if sw.displayed_cursor != cursor
            @assign sw displayed_cursor cursor
        end
        ws_window_cursor(sw, cursor)
    end

    return SUCCEED
end

# AREA MANAGEMENT

# PORT: window.c geometryWindow
"""
A window may be empty. We used to force 1x1 because some drivers rejected a zero-sized
window, but an XPCE window is our own artifact, only the frame is a window of the window
system, so nothing below us cares. Keeping the size at 0 lets an empty window (e.g. a dialog
holding only a natively displayed menu_bar) collapse instead of claiming a visible strip.
"""
@pce function geometryWindow(
    sw::PceWindow, X::PceInt, Y::PceInt, W::PceInt, H::PceInt
)::status
    @CHANGING_GRAPHICAL sw begin
        ar = sw.area
        setArea(ar, X, Y, W, H)
        valInt(ar.w) < 0 && @assign ar w ZERO
        valInt(ar.h) < 0 && @assign ar h ZERO
    end

    pen = valInt(sw.pen)
    x = valInt(sw.area.x)
    y = valInt(sw.area.y)
    w = valInt(sw.area.w)
    h = valInt(sw.area.h)

    # The fixed layer is placed against my size, see <-content_area, so its members work it
    # out again whenever that changes. ->resize is no good to them: the window system only
    # sends it once the window has a surface, and never for a window that is merely re-laid
    # out.
    if notNil(sw.fixed_graphicals)
        @for_cell cell sw.fixed_graphicals requestComputeGraphical(cell.value, DEFAULT)
    end

    ws_geometry_window(sw, x, y, w, h, pen)

    return SUCCEED
end

# PORT: window.c requestGeometryWindow
@pce function requestGeometryWindow(
    sw::PceWindow, X::PceInt, Y::PceInt, W::PceInt, H::PceInt
)::status
    if notNil(sw.tile)
        p = valInt(sw.pen)
        ww = isDefault(W) ? DEFAULT : toInt(valInt(W) + 2 * p)
        wh = isDefault(H) ? DEFAULT : toInt(valInt(H) + 2 * p)

        setTile(sw.tile, DEFAULT, DEFAULT, ww, wh)

        notNil(sw.frame) && sendPCE(sw.frame, NAME_fit)

        return SUCCEED
    elseif notNil(sw.decoration)
        return sendPCE(sw.decoration, NAME_requestGeometry, X, Y, W, H)
    else
        return geometryWindow(sw, X, Y, W, H)
    end
end

# PORT: window.c get_display_position_window
"Position on the display."
@pce function get_display_position_window(
    sw::PceWindow, X::Ref{Int}, Y::Ref{Int}
)::status
    x, y = Ref(0), Ref(0)
    fr = Ref(FrameObj(NIL))

    @TRY frame_offset_window(sw, fr, x, y)
    X[] = x[] + valInt(fr[].area.x)
    Y[] = y[] + valInt(fr[].area.y)

    return SUCCEED
end

# PORT: window.c visible_window
@pce function visible_window(sw::PceWindow, a::iarea)::status
    p = valInt(sw.pen)
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

    compute_window(sw, x, y, w, h)
    a.x = x[] - valInt(sw.scroll_offset.x)
    a.y = y[] - valInt(sw.scroll_offset.y)
    a.w = w[] - 2 * p
    a.h = h[] - 2 * p

    return SUCCEED
end

# PORT: window.c inner_scroll_bar
"The scroll_bar of what fills a view (its editor) or a browser (its list_browser), or NULL."
@pce function inner_scroll_bar(sw::PceWindow)::Union{Nothing, ScrollBar}
    sb = ScrollBar(NIL)

    if instanceOfObject(sw, GD.ClassView) && notNil(View(sw).editor)
        sb = View(sw).editor.scroll_bar
    elseif instanceOfObject(sw, GD.ClassBrowser) && notNil(Browser(sw).list_browser)
        sb = Browser(sw).list_browser.scroll_bar
    end

    notNil(sb) && sb.displayed == ON && return sb

    return nothing
end

# PORT: window.c getContentAreaWindow
"""
<-content_area: the part of <-visible that is not taken by chrome of the window itself. A
window whose scrollbars live in its decorator has none inside it and this is <-visible; one
that displays its own scroll_bar, a terminal, or whose editor or list_browser fills it and
draws one, a view or browser, has that much less room. It is where something placed in the
corner belongs, so that it does not sit on top of the bar.
"""
@pce function getContentAreaWindow(sw::PceWindow)::Union{Nothing, Area}
    a = iarea()

    visible_window(sw, a)
    isb = inner_scroll_bar(sw)
    if isb !== nothing
        if isb.orientation == NAME_vertical
            a.w -= valInt(isb.area.w)
        else
            a.h -= valInt(isb.area.h)
        end
    end
    @for_cell cell sw.graphicals begin
        gr = Graphical(cell.value)

        if instanceOfObject(gr, GD.ClassScrollBar) && gr.displayed == ON
            sb = ScrollBar(gr)

            if sb.orientation == NAME_vertical
                a.w -= valInt(gr.area.w)
            else
                a.h -= valInt(gr.area.h)
            end
        end
    end

    return answerObject(GD.ClassArea, toInt(a.x), toInt(a.y), toInt(a.w), toInt(a.h))
end

# PORT: window.c getVisibleWindow
@pce function getVisibleWindow(sw::PceWindow)::Union{Nothing, Area}
    a = iarea()

    visible_window(sw, a)
    return answerObject(GD.ClassArea, toInt(a.x), toInt(a.y), toInt(a.w), toInt(a.h))
end

# PORT: window.c getBoundingBoxWindow
@pce function getBoundingBoxWindow(w::PceWindow)::Union{Nothing, Area}
    ComputeGraphical(w)
    return w.bounding_box
end

# PORT: window.c getChangesAreaWindow
"""
`<-changes_area: -> area*`

Returns the union of pending damage rectangles in the window's children-coord (the rects
stored by changed_window). Fails if no changes are pending. Primarily for testing
transform-aware damage.
"""
@pce function getChangesAreaWindow(w::PceWindow)::Union{Nothing, Area}
    u = w.changes_data

    u === nothing && return nothing

    x0, y0 = u.area.x, u.area.y
    x1, y1 = x0 + u.area.w, y0 + u.area.h
    u = u.next
    while u !== nothing
        u.area.x < x0 && (x0 = u.area.x)
        u.area.y < y0 && (y0 = u.area.y)
        u.area.x + u.area.w > x1 && (x1 = u.area.x + u.area.w)
        u.area.y + u.area.h > y1 && (y1 = u.area.y + u.area.h)
        u = u.next
    end

    return answerObject(GD.ClassArea, toInt(x0), toInt(y0), toInt(x1 - x0), toInt(y1 - y0))
end

# LINK TO FRAME

# PORT: window.c tileWindow
@pce function tileWindow(sw::PceWindow, tile::TileObj)::status
    if isDefault(tile)
        isNil(sw.tile) && @assign sw tile newObject(GD.ClassTile, sw)
    else
        @assign sw tile tile               # TBD: check
    end

    return SUCCEED
end

# PORT: window.c getUserWindow
@pce function getUserWindow(sw::PceWindow)::Union{Nothing, PceWindow}
    if instanceOfObject(sw, GD.ClassWindowDecorator)
        w = WindowDecorator(sw).window
        notNil(w) && return w
    end

    return sw
end

# PORT: window.c for_all_tile
@pce function for_all_tile(tile::TileObj, f::Function, arg::PceAny)::status
    if isNil(tile.members)
        return f(tile.object, arg)
    else
        @for_chain tile.members st begin
            @TRY for_all_tile(st, f, arg)
        end

        return SUCCEED
    end
end

# PORT: window.c frame_window
@pce function frame_window(sw::PceWindow, frame::FrameObj)::status
    notNil(sw.decoration) && (sw = sw.decoration)

    if sw.frame != frame
        @DEBUG NAME_frame Cprintf("Making %s part of %s\n", pp(sw), pp(frame))

        addCodeReference(sw)
        notNil(sw.frame) && DeleteFrame(sw.frame, sw)
        @assign sw frame frame
        notNil(sw.frame) && AppendFrame(sw.frame, sw)
        delCodeReference(sw)
    end

    return SUCCEED
end

# PORT: window.c frameWindow
@pce function frameWindow(sw::PceWindow, frame::FrameObj)::status
    while notNil(sw.decoration)
        sw = sw.decoration
    end

    if isDefault(frame)
        if isNil(sw.frame)
            fr = newObject(GD.ClassFrame)

            fr === nothing && return FAIL  # no display; ClassFrame said so
            frame = FrameObj(fr)
        else
            return SUCCEED
        end
    end

    isNil(frame.members) && return errorPce(frame, NAME_notInitialised)

    tileWindow(sw, DEFAULT)
    for_all_tile(getRootTile(sw.tile), frame_window, frame)

    frame.status == NAME_open && DisplayedGraphical(sw, ON)

    return SUCCEED
end

# PORT: window.c getTileWindow
@pce function getTileWindow(sw::PceWindow)::Union{Nothing, TileObj}
    while notNil(sw.decoration)
        sw = sw.decoration
    end

    tileWindow(sw, DEFAULT)
    return sw.tile
end

# PORT: window.c getFrameWindow
@pce function getFrameWindow(sw::PceWindow, create::BoolObj)::Union{Nothing, FrameObj}
    root = getRootGraphical(sw)

    if instanceOfObject(root, GD.ClassWindow)
        rw = PceWindow(root)

        create != OFF && frameWindow(rw, DEFAULT)
        notNil(rw.frame) && return rw.frame
    end

    return nothing
end

# PORT: window.c getUserWindowWindow
@pce function getUserWindowWindow(w::PceWindow)::Union{Nothing, PceWindow}
    return w
end

# PORT: window.c mergeFramesWindow
@pce function mergeFramesWindow(w1::PceWindow, w2::PceWindow)::status
    if isNil(w1.frame) && isNil(w2.frame)
        # frameWindow(w2, DEFAULT);
        # frameWindow(w1, w2->frame);
    elseif notNil(w1.frame) && notNil(w2.frame)
        fr1 = w1.frame
        fr2 = w2.frame

        if fr1 != fr2
            addCodeReference(fr1)
            @for_cell cell fr1.members frame_window(cell.value, fr2)
            delCodeReference(fr1)
            freeableObj(fr1)
        end
    elseif notNil(w1.frame)
        frameWindow(w2, w1.frame)
    else
        frameWindow(w1, w2.frame)
    end

    return SUCCEED
end

# PORT: window.c tileManagerWindow
"""
<-tile_manager is the object that owns the tile hierarchy this window is part of: its
<-frame, or the device that displays it (see class tab_frame in library(tab_frame)). It is
what relateWindow() asks so that `->below` and friends work for both: the manager is left to
do the attaching and detaching through ->attach_window and ->detach_window.
"""
@pce function tileManagerWindow(sw::PceWindow)::PceAny
    while notNil(sw.decoration)
        sw = sw.decoration
    end

    if notNil(sw.tile)
        manager = managerTile(sw.tile)
        manager !== nothing && return manager
    end
    notNil(sw.frame) && return sw.frame

    return nothing
end

# PORT: window.c getTileManagerWindow
@pce function getTileManagerWindow(sw::PceWindow)::PceAny
    manager = tileManagerWindow(sw)

    manager !== nothing && return manager
    return nothing
end

# PORT: window.c relateWindow
@pce function relateWindow(sw::PceWindow, how::Name, to::PceAny)::status
    w2 = PceWindow(instanceOfObject(to, GD.ClassWindow) ? to : NIL)
    wto::PceAny = w2

    notNil(sw.decoration) && return relateWindow(sw.decoration, how, to)
    notNil(w2) && notNil(w2.decoration) && return relateWindow(sw, how, w2.decoration)

    manager::PceAny = nothing
    if notNil(w2)
        tileWindow(w2, DEFAULT)
        manager = tileManagerWindow(w2)
        # unmanaged: it may not be displayed on a device
        manager === nothing && DeviceGraphical(w2, NIL)
    else
        manager = managerTile(to)
    end

    old = tileManagerWindow(sw)
    if old !== nothing
        sendPCE(old, NAME_detachWindow, sw)
    else
        DeviceGraphical(sw, NIL)
        createdWindow(sw) && notNil(sw.frame) && sendPCE(sw.frame, NAME_delete, sw)
    end

    tileWindow(sw, DEFAULT)
    isNil(wto) && (wto = TileObj(to).object)
    if instanceOfObject(wto, GD.ClassWindow) && createdWindow(wto)
        t = getRootTile(sw.tile)
        msg = newObject(GD.ClassMessage, Arg(1), NAME_ComputeDesiredSize)

        sendPCE(t, NAME_forAll, msg)
        freeObject(msg)
    end

    if notNil(w2)
        @TRY sendPCE(sw.tile, how, w2.tile)
    else
        t2 = TileObj(to)

        @TRY sendPCE(sw.tile, how, t2, OFF)
        while isNil(t2.object)
            head = getHeadChain(t2.members)
            @pceassert head !== nothing
            t2 = TileObj(head)
        end
        w2 = PceWindow(t2.object)
    end

    manager !== nothing && return sendPCE(manager, NAME_attachWindow, sw)
    mergeFramesWindow(sw, w2)

    return SUCCEED
end

# PORT: window.c leftWindow
@pce function leftWindow(w1::PceWindow, w2::PceAny)::status
    return relateWindow(w1, NAME_left, w2)
end

# PORT: window.c rightWindow
@pce function rightWindow(w1::PceWindow, w2::PceAny)::status
    return relateWindow(w1, NAME_right, w2)
end

# PORT: window.c aboveWindow
@pce function aboveWindow(w1::PceWindow, w2::PceAny)::status
    return relateWindow(w1, NAME_above, w2)
end

# PORT: window.c belowWindow
@pce function belowWindow(w1::PceWindow, w2::PceAny)::status
    return relateWindow(w1, NAME_below, w2)
end

# ATTRIBUTES

# PORT: window.c penWindow
@pce function penWindow(sw::PceWindow, pen::PceInt)::status
    if sw.pen != pen
        @assign sw pen pen

        if ws_created_window(sw)
            p = valInt(sw.pen)
            x = valInt(sw.area.x)
            y = valInt(sw.area.y)
            w = valInt(sw.area.w)
            h = valInt(sw.area.h)

            ws_geometry_window(sw, x, y, w, h, p)
        end
    end

    return SUCCEED
end

# PORT: window.c colourWindow
@pce function colourWindow(sw::PceWindow, colour::Colour)::status
    isDefault(colour) && notNil(sw.frame) && (colour = sw.frame.display.foreground)

    if sw.colour != colour
        @assign sw colour colour
        redrawWindow(sw, DEFAULT)
    end

    return SUCCEED
end

# PORT: window.c backgroundWindow
@pce function backgroundWindow(sw::PceWindow, colour::Colour)::status
    isDefault(colour) && notNil(sw.frame) && (colour = sw.frame.display.background)

    if !EQ(sw.background, colour)
        @assign sw background colour
        redrawWindow(sw, DEFAULT)
    end

    return SUCCEED
end

# PORT: window.c selectionFeedbackWindow
@pce function selectionFeedbackWindow(sw::PceWindow, feedback::PceAny)::status
    if isDefault(feedback)
        feedback = getClassVariableValueObject(sw, NAME_selectionFeedback)
        feedback === nothing && return FAIL
    end

    if !EQ(feedback, sw.selection_feedback)
        @assign sw selection_feedback feedback
        redrawWindow(sw, DEFAULT)
    end

    return SUCCEED
end

# PORT: window.c getForegroundWindow
@pce function getForegroundWindow(sw::PceWindow)::Union{Nothing, Colour}
    return sw.colour
end

# PORT: window.c getImageWindow
"""
<-image: the pixels of this window, as frame<-image gives those of the whole frame. The
window must be created: what it answers is a copy of what is on the screen, and there is
none before that.
"""
@pce function getImageWindow(sw::PceWindow)::Union{Nothing, Image}
    if ws_created_window(sw)
        image = ws_image_of_window(sw)

        image !== nothing && return image
        return nothing
    end

    errorPce(sw, NAME_mustBeCreatedBefore, NAME_image)
    return nothing
end

# FLUSHING

# PORT: window.c flushWindow
@pce function flushWindow(sw::PceWindow)::status
    d = getDisplayGraphical(sw)

    d !== nothing && pceRedrawWindow(sw)

    return SUCCEED
end

# ALERT

# PORT: window.c flashWindow
@pce function flashWindow(sw::PceWindow, a::Area, time::PceInt)::status
    if sw.displayed == ON && createdWindow(sw)
        isDefault(time) && (time = getClassVariableValueObject(sw, NAME_visualBellDuration))

        t = unsafe_trunc(Int, (isNum(time) ? valNum(time) : 0.2) * 1000.0)

        if isDefault(a)
            ws_flash_window(sw, t)
        else
            x, y, w, h = NormaliseArea(valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h))
            ws_flash_area_window(sw, x, y, w, h, t)
        end
    end

    return SUCCEED
end

# HIDE/EXPOSE

# PORT: window.c exposeWindow
@pce function exposeWindow(sw::PceWindow)::status
    notNil(sw.decoration) && return exposeWindow(sw.decoration)
    notNil(sw.frame) && return exposeFrame(sw.frame)

    return SUCCEED
end

# PORT: window.c hideWindow
@pce function hideWindow(sw::PceWindow)::status
    notNil(sw.decoration) && return hideWindow(sw.decoration)

    return SUCCEED
end

# VISUAL

# PORT: window.c getContainedInWindow
@pce function getContainedInWindow(sw::PceWindow)::PceAny
    notNil(sw.frame) && return sw.frame

    return getContainedInGraphical(sw)
end

# PORT: window.c resetWindow
@pce function resetWindow(sw::PceWindow)::status
    @assign sw current_event NIL
    focusWindow(sw, NIL, NIL, NIL, NIL)
    updateCursorWindow(sw)

    return resetVisual(sw)
end

# PORT: window.c catchAllWindowv
@pce function catchAllWindowv(
    sw::PceWindow, selector::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    if getSendMethodClass(GD.ClassWindowDecorator, selector) !== nothing
        newObject(GD.ClassWindowDecorator, sw)
        notNil(sw.decoration) && return sendv(sw.decoration, selector, argc, argv)
    end

    if getSendMethodClass(GD.ClassFrame, selector) !== nothing
        fr = getFrameWindow(sw, DEFAULT)

        if fr !== nothing && notNil(fr)
            return sendv(fr, selector, argc, argv)
        else
            return FAIL
        end
    end

    if getSendMethodClass(GD.ClassTile, selector) !== nothing
        if notNil(sw.decoration)
            return catchAllWindowv(sw.decoration, selector, argc, argv)
        end

        tileWindow(sw, DEFAULT)
        return sendv(sw.tile, selector, argc, argv)
    end

    return errorPce(sw, NAME_noBehaviour, CtoName("->"), selector)
end

# CLASS DECLARATION

# Type declarations

# PORT: window.c T_displayFixed as T_displayFixed_window
const T_displayFixed_window = ["graphical", "position=[point]"]

# PORT: window.c T_open as T_open_window
const T_open_window = ["[point]", "display=[display]"]

# PORT: window.c T_scrollHV as T_scrollHV_window
const T_scrollHV_window = [
    "direction={forwards,backwards,goto}", "unit={page,file,line}", "amount=int",
    "force=[bool]"
]

# PORT: window.c T_decorate as T_decorate_window
const T_decorate_window = [
    "area=[{grow,shrink}]", "left_margin=[int]", "right_margin=[int]", "top_margin=[int]",
    "bottom_margin=[int]", "decorator=[window]"
]

# PORT: window.c T_confirmCentered as T_confirmCentered_window
const T_confirmCentered_window = [
    "center=[point|frame]", "display=[display]", "grab=[bool]"
]

# PORT: window.c T_typed as T_typed_window
const T_typed_window = ["event|event_id", "delegate=[bool]"]

# PORT: window.c T_focus as T_focus_window
const T_focus_window = ["graphical*", "[recogniser]*", "[cursor]*", "[name]*"]

# PORT: window.c T_initialise as T_initialise_window
const T_initialise_window = ["label=[name]", "size=[size]", "display=[display]"]

# PORT: window.c T_catchAll as T_catchAll_window
const T_catchAll_window = ["name", "unchecked ..."]

# PORT: window.c T_changedUnion as T_changedUnion_window
const T_changedUnion_window = ["ox=int", "oy=int", "ow=int", "oh=int"]

# PORT: window.c T_confirm as T_confirm_window
const T_confirm_window = ["position=[point]", "grab=[bool]"]

# PORT: window.c T_geometry as T_geometry_window
const T_geometry_window = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: window.c T_flash as T_flash_window
const T_flash_window = ["area=[area]", "time=[num]"]

# PORT: window.c T_pdf as T_pdf_window
const T_pdf_window = ["file=file", "scale=[num]"]

# PORT: window.c T_normalise as T_normalise_window
const T_normalise_window = ["on=area|graphical|chain", "mode=[{xy,x,y}]"]

# Instance Variables

# PORT: window.c var_window
const var_window = vardecl[
    SV(
        NAME_scale, "int", IV_GET | IV_STORE, scaleWindow,
        NAME_area, "Scaling from logical units to pixels"
    ),
    IV(NAME_frame, "frame*", IV_NONE, NAME_organisation, "Frame the window is member of"),
    IV(
        NAME_decoration, "window_decorator*", IV_GET,
        NAME_appearance, "Window displaying me and my decorations"
    ),
    IV(NAME_subwindows, "chain*", IV_GET, NAME_organisation, "Windows displayed on me"),
    IV(NAME_parent, "window*", IV_GET, NAME_organisation, "Window on which I am displayed"),
    IV(NAME_boundingBox, "area", IV_NONE, NAME_area, "Union of graphicals"),
    IV(NAME_tile, "tile*", IV_NONE, NAME_layout, "Tile that manages my area"),
    SV(
        NAME_resizeMessage, "code*", IV_GET | IV_STORE, resizeMessageWindow,
        NAME_resize, "Executed after window has resized"
    ),
    IV(
        NAME_displayedCursor, "cursor*", IV_NONE,
        NAME_internal, "Currently displayed cursor"
    ),
    SV(
        NAME_inputFocus, "bool", IV_GET | IV_STORE, inputFocusWindow,
        NAME_focus, "Window has input focus"
    ),
    SV(
        NAME_keyboardFocus, "graphical*", IV_GET | IV_STORE, keyboardFocusWindow,
        NAME_focus, "Graphical in focus of keyboard events"
    ),
    IV(NAME_focus, "graphical*", IV_GET, NAME_focus, "Graphical in focus"),
    IV(NAME_focusRecogniser, "recogniser*", IV_GET, NAME_focus, "Recogniser in focus"),
    SV(
        NAME_focusCursor, "cursor*", IV_GET | IV_STORE, focusCursorWindow,
        NAME_cursor, "Cursor while there is a focus"
    ),
    IV(
        NAME_focusButton, "[button_name]*", IV_GET,
        NAME_focus, "Button that should terminate focus"
    ),
    IV(
        NAME_focusEvent, "event*", IV_GET,
        NAME_focus, "<-current_event when ->focus was set"
    ),
    IV(
        NAME_scrollOffset, "point", IV_NONE,
        NAME_internal, "How much the window is scrolled"
    ),
    IV(
        NAME_fixedGraphicals, "chain", IV_GET,
        NAME_organisation, "Graphicals that do not scroll"
    ),
    IV(NAME_popup, "popup*", IV_BOTH, NAME_menu, "Popup-menu of the window"),
    IV(NAME_currentEvent, "event*", IV_GET, NAME_event, "Event being processed now"),
    IV(NAME_sensitive, "bool", IV_BOTH, NAME_event, "Window accepts events"),
    IV(
        NAME_restrictScroll, "bool", IV_BOTH,
        NAME_scroll, "If @on, clamp scrolling to <-bounding_box"
    ),
    IV(
        NAME_subpixelEvents, "bool", IV_BOTH,
        NAME_event, "If @on, event positions in this window keep fractions"
    ),
    IV(
        NAME_smoothScroll, "bool", IV_BOTH,
        NAME_event, "If @on, wheel events report fractions of a notch"
    ),
    SV(
        NAME_background, "[colour]", IV_GET | IV_STORE, backgroundWindow,
        NAME_appearance, "Background colour or pattern"
    ),
    IV(
        NAME_hasPointer, "bool", IV_BOTH,
        NAME_event, "If @on, pointer (mouse) is in window"
    ),
    SV(
        NAME_selectionFeedback,
        "{invert,handles,colour}|elevation|colour*",
        IV_GET | IV_STORE,
        selectionFeedbackWindow,
        NAME_appearance, "How <-selected graphicals are visualised"
    ),
    IV(
        NAME_changesData, "alien:UpdateArea", IV_NONE,
        NAME_repaint, "Summary info for redraw"
    ),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_windowSystem, "Window-System reference")
]

# Send Methods

# PORT: window.c send_window
const send_window = senddecl[
    SM(NAME_destroy, 0, nothing, destroyWindow, DEFAULT, "->destroy associated frame"),
    SM(
        NAME_key, 1, "key=name", keyWindow,
        NAME_accelerator, "Offer accelerator key to my graphicals"
    ),
    SM(
        NAME_device, 1, "device*", deviceWindow,
        DEFAULT, "Display window on device, take care of <-decoration"
    ),
    SM(
        NAME_displayed, 1, "bool", displayedWindow,
        DEFAULT, "(Un)display window, take care of <-decoration"
    ),
    SM(
        NAME_flush, 0, nothing, flushWindow,
        DEFAULT, "Update graphicals in this window immediately"
    ),
    SM(NAME_free, 0, nothing, freeWindow, DEFAULT, "->free associated frame"),
    SM(
        NAME_geometry, 4, T_geometry_window, geometryWindow,
        DEFAULT, "Resize window inside its frame"
    ),
    SM(
        NAME_initialise, 3, T_initialise_window, initialiseWindow,
        DEFAULT, "Create from label, size and display"
    ),
    SM(NAME_move, 1, "point", positionGraphical, DEFAULT, "Move origin to argument"),
    SM(
        NAME_reparent, 0, nothing, reparentWindow,
        DEFAULT, "If no longer related to the window, ->uncreate"
    ),
    SM(
        NAME_requestGeometry, 4, T_geometry_window, requestGeometryWindow,
        DEFAULT, "Resize window inside its frame"
    ),
    SM(NAME_reset, 0, nothing, resetWindow, DEFAULT, "Reset window after an abort"),
    SM(
        NAME_unlink, 0, nothing, unlinkWindow,
        DEFAULT, "Destroy related window-system resources"
    ),
    SM(NAME_x, 1, "int", xGraphical, DEFAULT, "Move graphical horizontally"),
    SM(NAME_y, 1, "int", yGraphical, DEFAULT, "Move graphical vertically"),
    SM(NAME_colour, 1, "[colour]", colourWindow, DEFAULT, "Default colour of graphicals"),
    SM(NAME_pen, 1, "0..", penWindow, DEFAULT, "Thickness of line around window"),
    SM(NAME_position, 1, "point", positionGraphical, DEFAULT, "Position in <-frame"),
    SM(
        NAME_typed, 2, T_typed_window, typedWindow,
        NAME_accelerator, "Handle accelerator (delegate to <-frame)"
    ),
    SM(
        NAME_decorate, 6, T_decorate_window, decorateWindow,
        NAME_appearance, "Embed window for scrollbars, etc."
    ),
    SM(
        NAME_windowLabel, 1, "char_array", windowLabelWindow,
        NAME_appearance, "Title a client of this window asked for"
    ),
    SM(
        NAME_foreground, 1, "[colour]", colourWindow,
        NAME_appearance, "Set foreground colour"
    ),
    SM(
        NAME_displayFixed, 2, T_displayFixed_window, displayFixedWindow,
        NAME_organisation, "Display a graphical that does not scroll"
    ),
    SM(
        NAME_erase, 1, "graphical", eraseWindow,
        NAME_organisation, "Remove a graphical, scrolling or not"
    ),
    SM(NAME_resize, 0, nothing, resizeWindow, NAME_area, "Execute <-resize_message"),
    SM(
        NAME_catchAll, 2, T_catchAll_window, catchAllWindowv,
        NAME_delegate, "Handle frame methods when no frame is present"
    ),
    SM(NAME_postEvent, 1, "event", postEventWindow, NAME_event, "Handle event"),
    SM(
        NAME_grabPointer, 1, "bool", grabPointerWindow,
        NAME_event, "Grab pointer (mouse) events"
    ),
    SM(
        NAME_focus, 4, T_focus_window, focusWindow,
        NAME_focus, "Forward events to graphical"
    ),
    SM(
        NAME_ComputeDesiredSize, 0, nothing, ComputeDesiredSizeWindow,
        NAME_layout, "Compute the desired size (no-op)"
    ),
    SM(NAME_above, 1, "window|tile", aboveWindow, NAME_layout, "Put me above argument"),
    SM(NAME_below, 1, "window|tile", belowWindow, NAME_layout, "Put me below argument"),
    SM(NAME_left, 1, "window|tile", leftWindow, NAME_layout, "Put me left of argument"),
    SM(NAME_right, 1, "window|tile", rightWindow, NAME_layout, "Put me right of argument"),
    SM(
        NAME_create, 1, "[window]", createWindow,
        NAME_open, "Create associated window-system structure"
    ),
    SM(
        NAME_Create, 1, "[window]", createWindow,
        NAME_open, "Create associated window-system structure (internal)"
    ),
    SM(
        NAME_open, 2, T_open_window, openWindow,
        NAME_open, "Open associated frame on the display"
    ),
    SM(
        NAME_openCentered, 3, T_confirmCentered_window, openCenteredWindow,
        NAME_open, "Open frame centered around point"
    ),
    SM(
        NAME_uncreate, 0, nothing, uncreateWindow,
        NAME_open, "Destroy associated window-system structure"
    ),
    SM(
        NAME_pointer, 1, "point", pointerWindow,
        NAME_pointer, "Move the pointer relative to window"
    ),
    SM(NAME_redraw, 1, "[area]", redrawWindow, NAME_repaint, "Redraw (area of) the window"),
    SM(
        NAME_pdf, 2, T_pdf_window, pdfWindow,
        NAME_print, "Save PDF of the full window contents to file"
    ),
    SM(
        NAME_svg, 2, T_pdf_window, svgWindow,
        NAME_print, "Save SVG of the full window contents to file"
    ),
    SM(
        NAME_flash, 2, T_flash_window, flashWindow,
        NAME_report, "Flash (part of) the window"
    ),
    SM(
        NAME_bubbleScrollBar, 1, "scroll_bar", bubbleScrollBarWindow,
        NAME_scroll, "Update bubble of given scroll_bar object"
    ),
    SM(
        NAME_changedUnion, 4, T_changedUnion_window, changedUnionWindow,
        NAME_scroll, "Bounding box of content changed"
    ),
    SM(
        NAME_updateScrollBarValues, 0, nothing, updateScrollbarValuesWindow,
        NAME_update, "Request scroll_bar update"
    ),
    SM(
        NAME_normalise, 2, T_normalise_window, normaliseWindow,
        NAME_scroll, "Ensure area|graphical|chain is visible"
    ),
    SM(
        NAME_scrollHorizontal, 4, T_scrollHV_window, scrollHorizontalWindow,
        NAME_scroll, "Trap message from horizontal scrollbar"
    ),
    SM(
        NAME_scrollTo, 1, "point", scrollToWindow,
        NAME_scroll, "Make point top-left of window"
    ),
    SM(
        NAME_scrollVertical, 4, T_scrollHV_window, scrollVerticalWindow,
        NAME_scroll, "Trap message from vertical scrollbar"
    ),
    SM(
        NAME_expose, 0, nothing, exposeWindow,
        NAME_stacking, "Expose (raise) related frame"
    ),
    SM(NAME_hide, 0, nothing, hideWindow, NAME_stacking, "Hide (lower) related frame"),
    SM(NAME_compute, 0, nothing, computeWindow, NAME_update, "Recompute window")
]

# Get Methods

# PORT: window.c get_window
const get_window = getdecl[
    GM(
        NAME_containedIn, 0, "frame|device", nothing, getContainedInWindow,
        DEFAULT, "Frame/graphical device I'm contained in"
    ),
    GM(
        NAME_convert, 1, "window", "graphical", getConvertWindow,
        DEFAULT, "Return graphical's <-window"
    ),
    GM(
        NAME_frame, 1, "frame", "create=[bool]", getFrameWindow,
        DEFAULT, "Frame of window (create if not there)"
    ),
    GM(
        NAME_tile, 0, "tile", nothing, getTileWindow,
        DEFAULT, "Tile of window (create if not there)"
    ),
    GM(
        NAME_tileManager, 0, "object", nothing, getTileManagerWindow,
        NAME_layout, "Frame or device managing my tile"
    ),
    GM(
        NAME_userWindow, 0, "window", nothing, getUserWindowWindow,
        NAME_client, "Self.  Refined in window_decorator"
    ),
    GM(
        NAME_foreground, 0, "colour", nothing, getForegroundWindow,
        NAME_appearance, "Get foreground colour"
    ),
    GM(
        NAME_image, 0, "image", nothing, getImageWindow,
        NAME_conversion, "Image with the pixels of the window"
    ),
    GM(
        NAME_changesArea, 0, "area*", nothing, getChangesAreaWindow,
        NAME_repaint, "AABB of pending damage rectangles, or fail if none"
    ),
    GM(
        NAME_boundingBox, 0, "area", nothing, getBoundingBoxWindow,
        NAME_area, "Union of graphicals"
    ),
    GM(
        NAME_member, 1, "graphical", "name", getMemberWindow,
        NAME_organisation, "Find a graphical of mine by name, fixed or not"
    ),
    GM(
        NAME_contains, 0, "chain", nothing, getContainsWindow,
        DEFAULT, "Graphicals of mine, fixed or not"
    ),
    GM(
        NAME_contentArea, 0, "area", nothing, getContentAreaWindow,
        NAME_scroll, "<-visible less the scrollbars I display myself"
    ),
    GM(
        NAME_visible, 0, "area", nothing, getVisibleWindow,
        NAME_area, "New area representing visible part"
    ),
    GM(
        NAME_size, 0, "size", nothing, getSizeGraphical,
        NAME_area, "New size representing size (avoid class-variable)"
    ),
    GM(
        NAME_displayedCursor, 0, "cursor*", nothing, getDisplayedCursorDevice,
        NAME_cursor, "Currently displayed cursor"
    ),
    GM(
        NAME_confirm, 2, "any", T_confirm_window, getConfirmWindow,
        NAME_modal, "Run sub event-loop until ->return"
    ),
    GM(
        NAME_confirmCentered, 3, "any", T_confirmCentered_window, getConfirmCenteredWindow,
        NAME_modal, "->confirm with frame centered around point"
    )
]

# Resources

# PORT: window.c rc_window
const rc_window = classvardecl[
    RC(NAME_background, "colour", "@_graph_bg", nothing),
    RC(NAME_cursor, "cursor", "arrow", nothing),
    RC(NAME_pen, "0..", "@_win_pen", nothing),
    RC(NAME_selectionHandles, RC_REFINE, "@nil", nothing),
    RC(NAME_size, "size", "size(200,100)", nothing),
    RC(NAME_selectionFeedback, nothing, "colour", nothing),
    RC(NAME_restrictScroll, "bool", "@off", nothing),
    RC(
        NAME_subpixelEvents, "bool", "@off",
        "If @on, event positions in this window keep fractions"
    ),
    RC(
        NAME_smoothScroll, "bool", "@off",
        "If @on, wheel events report fractions of a notch"
    )
]

# Class Declaration

# PORT: window.c window_termnames
const window_termnames = [NAME_name]

# PORT: window.c window_decls
const window_decls = ClassDecl(
    var_window, send_window, get_window, rc_window, 1, window_termnames
)

# PORT: window.c makeClassWindow
@pce function makeClassWindow(class::Class)::status
    declareClass(class, window_decls)
    setLoadStoreFunctionClass(class, SendFunc(loadWindow), SendFunc(storeWindow))

    delegateClass(class, NAME_frame)
    delegateClass(class, NAME_tile)
    delegateClass(class, NAME_decoration)  # label, scrollbars

    cloneStyleClass(class, NAME_none)
    saveStyleVariableClass(class, NAME_device, NAME_normal)
    saveStyleVariableClass(class, NAME_currentEvent, NAME_nil)
    saveStyleVariableClass(class, NAME_focusEvent, NAME_nil)
    setRedrawFunctionClass(class, SendFunc(redrawAreaWindow))

    GD.WindowTable = createHashTable(toInt(32), NAME_none)
    GD.grabbedWindows = globalObject(NAME_grabbedWindows, GD.ClassChain)

    return SUCCEED
end
