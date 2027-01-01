# UPSTREAM: swipl-devel packages/xpce/src/gra/device.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class device is an abstract superclass used to define methods common to Pictures and Figures: manipulating a chain of
# graphicals and dispatching events. A device is a subclass of graphical and thus can be displayed on other devices.
#
# Devices maintain the graphical's attribute <->area to reflect the bounding box of all displayed graphicals (e.g. graphicals
# with <->displayed equals @on). To the X-Y coordinate of this bounding box the <->offset is added to ensure smooth
# integration with class figure.

"Changing statics of device.c."
mutable struct device_state
    PlacedTable::Union{Nothing, HashTable}                 # placed objects
    max_rows::Int                                          # will be expanded as needed
    max_columns::Int                                       # same
end
const S_device = device_state(nothing, 20, 10)

# ── create/destroy ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c initialiseDevice
@pce function initialiseDevice(dev::Device)::status
    initialiseGraphical(dev, ZERO, ZERO, ZERO, ZERO)

    @assign dev level ZERO
    @assign dev offset newObject(GD.ClassPoint)
    @assign dev graphicals newObject(GD.ClassChain)
    @assign dev badBoundingBox OFF
    @assign dev badFormat OFF
    @assign dev format NIL
    @assign dev pointed newObject(GD.ClassChain)
    @assign dev clip_area NIL
    @assign dev recompute newObject(GD.ClassChain)

    return SUCCEED
end

# PORT: device.c unlinkDevice
@pce function unlinkDevice(dev::Device)::status
    if notNil(dev.graphicals)
        local gr::PceAny

        @for_chain dev.graphicals gr begin
            DeviceGraphical(gr, NIL)
        end
    end

    return unlinkGraphical(dev)
end

# ── cursor ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c getDisplayedCursorDevice
@pce function getDisplayedCursorDevice(dev::Device)::Union{Nothing, CursorObj}
    @for_cell cell dev.pointed begin
        c2 = qadGetv(cell.value, NAME_displayedCursor, 0, PceAny[])
        c2 !== nothing && notNil(c2) && return c2
    end

    return dev.cursor                                      # = getDisplayedCursorGraphical()!
end

# ── event handling ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c get_pointed_objects_device
@pce function get_pointed_objects_device(
    dev::Device, x::PceInt, y::PceInt, ch::Chain
)::Union{Nothing, Chain}
    if isDefault(ch)
        ch = Chain(answerObject(GD.ClassChain))
    else
        clearChain(ch)
    end

    @for_cell cell dev.graphicals begin
        gr = Graphical(cell.value)

        gr.displayed == ON && inEventAreaGraphical(gr, x, y) && prependChain(ch, gr)
    end

    notDefault(ch) && return ch

    return nothing
end

# PORT: device.c getPointedObjectsDevice
@pce function getPointedObjectsDevice(
    dev::Device, pos::PceAny, ch::Chain
)::Union{Nothing, Chain}
    if instanceOfObject(pos, GD.ClassPoint)
        pt = Point(pos)

        x = pt.x
        y = pt.y
    else                                                   # if instanceOfObject(pos, ClassEvent)
        rx, ry = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)
        get_xy_event(pos, dev, OFF, rx, ry)
        x, y = rx[], ry[]
    end

    return get_pointed_objects_device(dev, x, y, ch)
end

# PORT: device.c MAX_ACTIVE
"Objects under the mouse."
const MAX_ACTIVE = 250

# PORT: device.c updatePointedDevice
"""
updatePointedDevice() updates the <->pointed chain of the device. The <->pointed chain is a chain holding all events that
overlap with the mouse position and are editable and displayed. It sends an area_enter event to all graphicals that have
been added to the chain and an area_exit event to all graphicals that have been deleted from the chain. Care is taken to
prevent this function from creating too many intermediate objects as it is called very frequently.

The event area_cancel is ok, but area_resume should verify the buttons are in the same state as when the area is left and at
least one is down. This requires us to store the status of the button with the graphical object, costing us an additional 4
bytes on each graphical. To do or not to do?
"""
@pce function updatePointedDevice(dev::Device, ev::EventObj)::status
    active = Vector{Graphical}(undef, MAX_ACTIVE)
    an = 0
    rx, ry = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)
    rfx, rfy = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)        # the same, in view coordinates
    fixed = Chain(NIL)
    local gr::Graphical

    if allButtonsUpEvent(ev)
        enter = NAME_areaEnter
        exit_ = NAME_areaExit
    else
        enter = NAME_areaResume
        exit_ = NAME_areaCancel
    end

    # Exit event: leave all children. for_chain (snapshot+reference): generateEventGraphical may dispatch Prolog handlers
    # that mutate dev.pointed.
    if isAEvent(ev, NAME_areaExit)
        @for_chain dev.pointed gr begin
            generateEventGraphical(gr, exit_)
        end

        clearChain(dev.pointed)
        return SUCCEED
    end

    get_xy_event(ev, dev, OFF, rx, ry)
    x, y = rx[], ry[]

    # A window's fixed graphicals are placed against the viewport rather than the content (see `window->display_fixed'), so
    # they are pointed at like any other, but hit against a second X,Y.
    if instanceOfObject(dev, GD.ClassWindow)
        sw = PceWindow(dev)

        if notNil(sw.fixed_graphicals) && !emptyChain(sw.fixed_graphicals)
            fixed = sw.fixed_graphicals
            get_xy_event(ev, dev, ON, rfx, rfy)
        end
    end
    fx, fy = rfx[], rfy[]

    # See which graphicals are left. for_chain for the same reason as above.
    @for_chain dev.pointed gr begin
        gx = x
        gy = y

        if notNil(fixed) && memberChain(fixed, gr)
            gx = fx
            gy = fy
        end

        if gr.displayed == OFF || !inEventAreaGraphical(gr, gx, gy)
            @DEBUG NAME_event Cprintf("Leaving %s\n", pp(gr))
            deleteChain(dev.pointed, gr)
            generateEventGraphical(gr, exit_)
        end
    end

    # See which graphicals are entered. for_chain (snapshot+reference) is required: generateEventGraphical may mutate
    # dev.graphicals via Prolog handlers (e.g. ->expose).
    @for_chain dev.graphicals gr begin
        if gr.displayed == ON && inEventAreaGraphical(gr, x, y)
            an += 1
            active[an] = gr

            if !memberChain(dev.pointed, gr)
                @DEBUG NAME_event Cprintf("Entering %s\n", pp(gr))
                generateEventGraphical(gr, enter)
            end

            if an == MAX_ACTIVE                            # Shift to keep top ones
                for k in 1:(MAX_ACTIVE - 1)
                    active[k] = active[k + 1]
                end
                an -= 1
            end
        end
    end

    # And the fixed layer, which is over the content and so comes last.
    if notNil(fixed)
        @for_chain fixed gr begin
            if gr.displayed == ON && inEventAreaGraphical(gr, fx, fy)
                if an < MAX_ACTIVE
                    an += 1
                    active[an] = gr
                end

                if !memberChain(dev.pointed, gr)
                    @DEBUG NAME_event Cprintf("Entering %s\n", pp(gr))
                    generateEventGraphical(gr, enter)
                end
            end
        end
    end

    # Update the ->pointed chain
    cell = dev.pointed.head
    n = an - 1
    while n >= 0
        if isNil(cell)                                     # Chain is out; extend it
            while n >= 0
                appendChain(dev.pointed, active[n + 1])
                n -= 1
            end
            break
        end

        cellValueChain(dev.pointed, PointerToInt(cell), active[n + 1])
        n -= 1
        cell = cell.next
    end

    while notNil(cell)                                     # Remove the tail of the chain
        c2 = cell.next
        deleteChain(dev.pointed, cell.value)
        cell = c2
    end

    return SUCCEED
end

# PORT: device.c inspectDevice
@pce function inspectDevice(dev::Device, ev::EventObj)::status
    d = CurrentDisplay(dev)

    updatePointedDevice(dev, ev)

    @for_cell cell dev.pointed begin
        if instanceOfObject(cell.value, GD.ClassDevice)
            inspectDevice(cell.value, ev) && return SUCCEED
        else
            inspectDisplay(d, cell.value, ev) && return SUCCEED
        end
    end

    return inspectDisplay(d, dev, ev)
end

# PORT: device.c get_find_device
@pce function get_find_device(
    dev::Device, x::PceInt, y::PceInt, cond::Code
)::Union{Nothing, Graphical}
    grv = Graphical[]

    @for_cell cell dev.graphicals begin
        push!(grv, Graphical(cell.value))
    end

    for i in length(grv):-1:1
        gr = grv[i]

        notDefault(x) && !inEventAreaGraphical(gr, x, y) && continue

        if instanceOfObject(gr, GD.ClassDevice)
            dev2 = Device(gr)

            rval = get_find_device(
                dev2,
                isDefault(x) ? x : sub(x, dev2.offset.x),
                isDefault(y) ? y : sub(y, dev2.offset.y),
                cond
            )
            rval !== nothing && return rval
        else
            (isDefault(cond) || forwardCodev(cond, 1, PceAny[gr])) && return gr
        end
    end

    (isDefault(cond) || forwardCodev(cond, 1, PceAny[dev])) && return dev

    return nothing
end

# PORT: device.c getFindDevice
@pce function getFindDevice(
    dev::Device, location::PceAny, cond::Code
)::Union{Nothing, Graphical}
    if instanceOfObject(location, GD.ClassEvent)
        rx, ry = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)
        get_xy_event(location, dev, OFF, rx, ry)
        x, y = rx[], ry[]
    elseif isDefault(location)
        x = y = DEFAULT
    else
        p = Point(location)

        x = p.x
        y = p.y
    end

    return get_find_device(dev, x, y, cond)
end

# PORT: device.c eventDevice
@pce function eventDevice(obj::PceAny, ev::EventObj)::status
    dev = Device(obj)

    if dev.active != OFF
        local gr::PceAny
        done = false

        updatePointedDevice(dev, ev)

        @for_chain dev.pointed gr begin
            if !done && postEvent(ev, gr, DEFAULT)
                done = true
            end
        end
        done && return SUCCEED

        return eventGraphical(dev, ev)
    end

    return FAIL
end

# PORT: device.c typedDevice
@pce function typedDevice(dev::Device, id::PceAny, delegate::BoolObj)::status
    key = characterName(id)
    local gr::PceAny

    @for_chain dev.graphicals gr begin
        sendv(gr, NAME_key, 1, PceAny[key]) && return SUCCEED
    end

    if delegate == ON && notNil(dev.device)
        return sendPCE(dev.device, NAME_typed, id, delegate)
    end

    return FAIL
end

# PORT: device.c getDefaultButtonDevice
@pce function getDefaultButtonDevice(d::Device)::Union{Nothing, Button}
    @for_cell cell d.graphicals begin
        b = cell.value

        instanceOfObject(b, GD.ClassButton) && Button(b).default_button == ON && return b
    end

    return nothing
end

# PORT: device.c WantsKeyboardFocusDevice
@pce function WantsKeyboardFocusDevice(dev::Device)::status
    @for_cell cell dev.graphicals begin
        gr = Graphical(cell.value)

        if gr.displayed == ON && qadSendv(gr, NAME_WantsKeyboardFocus, 0, PceAny[])
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: device.c isFocusContainer
"""
A container is a device that has no say of its own about the keyboard focus: it wants it if one of its graphicals does, and
passing the focus to it means passing it to one of those. Windows are excluded, as their graphicals are focussed in their
own right.
"""
@pce function isFocusContainer(gr::Graphical)::Bool
    rec = Ref{PceAny}(nothing)

    (instanceOfObject(gr, GD.ClassDevice) && !instanceOfObject(gr, GD.ClassWindow)) ||
        return false
    m = resolveSendMethodObject(gr, nothing, NAME_WantsKeyboardFocus, rec)
    return m !== nothing && PceMethod(m).context == GD.ClassDevice
end

# PORT: device.c focusTarget
"""
The graphical that gets the keyboard focus if it is passed to `gr` when travelling in `direction`: `gr` itself, the first or
last item inside it if it is a container, or NULL if it does not want it.
"""
@pce function focusTarget(gr::Graphical, direction::Name)::Union{Nothing, Graphical}
    if gr.displayed != ON || !qadSendv(gr, NAME_WantsKeyboardFocus, 0, PceAny[])
        return nothing
    end

    isFocusContainer(gr) && return edgeFocusDevice(gr, direction)

    return gr
end

# PORT: device.c edgeFocusDevice
"The first (forwards) or last (backwards) graphical inside `dev` that takes the keyboard focus."
@pce function edgeFocusDevice(dev::Device, direction::Name)::Union{Nothing, Graphical}
    found = nothing

    @for_cell cell dev.graphicals begin
        t = focusTarget(cell.value, direction)

        if t !== nothing
            direction != NAME_backwards && return t
            found = t
        end
    end

    return found
end

# PORT: device.c getWantsKeyboardFocusGraphical
@pce function getWantsKeyboardFocusGraphical(gr::Graphical)::PceInt
    if gr.displayed == ON && qadSendv(gr, NAME_WantsKeyboardFocus, 0, PceAny[])
        instanceOfObject(gr, GD.ClassTextItem) && return toInt(10)
        if instanceOfObject(gr, GD.ClassButton) && Button(gr).default_button == ON
            return toInt(5)
        end

        return toInt(1)
    end

    return nothing
end

# PORT: device.c advanceDevice
"""
->advance: pass the keyboard focus on from `gr`, which is in `dev`, to the next or previous graphical that wants it.
Containers (see isFocusContainer()) are entered and left as if their items were ours, so the focus travels through
dialog_group, label_box and tab items in the order they appear. If `dev` has nothing left in this direction, the question
goes up to our device (`propagate`), or the focus wraps around to the other end of `dev`.

Without `gr`, the focus goes to the best item of `dev`, preferring a text_item and then the default button. With an explicit
direction it goes to the first or last item instead.
"""
@pce function advanceDevice(
    dev::Device, gr::Graphical, propagate::BoolObj, direction::Name
)::status
    target = nothing

    sw = getWindowGraphical(dev)
    sw === nothing && return FAIL

    isDefault(gr) && (gr = Graphical(NIL))

    if isNil(gr)
        if isDefault(direction)
            focus::PceAny = NIL
            best = -1

            @for_cell cell dev.graphicals begin
                v = getWantsKeyboardFocusGraphical(cell.value)
                if v !== nothing && valInt(v) > best
                    best = valInt(v)
                    focus = cell.value
                end
            end

            best == -1 && return SUCCEED
            isFocusContainer(focus) && return sendPCE(focus, NAME_advance, NIL, OFF)

            return keyboardFocusWindow(sw, focus)
        end

        target = edgeFocusDevice(dev, direction)
        target !== nothing && return keyboardFocusWindow(sw, target)
        return SUCCEED
    end

    isDefault(direction) && (direction = NAME_forwards)

    if direction == NAME_backwards
        @for_cell cell dev.graphicals begin
            cell.value == gr && break
            t = focusTarget(cell.value, direction)
            t !== nothing && (target = t)
        end
    else
        after = false

        @for_cell cell dev.graphicals begin
            if after
                target = focusTarget(cell.value, direction)
                target !== nothing && break
            elseif cell.value == gr
                after = true
            end
        end
    end

    target !== nothing && return keyboardFocusWindow(sw, target)

    isDefault(propagate) && (propagate = sw != dev ? ON : OFF)

    if propagate == ON && notNil(dev.device)
        return sendPCE(dev.device, NAME_advance, dev, DEFAULT, direction)
    end

    # wrap around; may be NULL
    target = edgeFocusDevice(dev, direction)
    return keyboardFocusWindow(sw, target !== nothing ? target : NIL)
end

# ── repaint management ──────────────────────────────────────────────────────────────────────────────────────────
#
# The device's repaint manager is responsible for keeping track of the device's area (the bounding box of its displayed
# graphicals) and of the area that needs repainting if a ->RedrawArea is received. It should issue the appropriate
# ->RedrawArea request on its associated graphicals if it receives an ->RedrawArea from its parent.
#
# A number of changes are recognised: a graphical is added to the device or its displayed attribute has changed to @on; a
# graphical is erased from the device or its displayed attribute has changed to @off; the image of a graphical has changed;
# the area of a graphical has changed. Graphicals indicate changes through
#
#     @CHANGING_GRAPHICAL gr begin
#         <code>
#         [changedImageGraphical(gr, x, y, w, h)]
#         [changedEntireImageGraphical(gr)]
#     end

# PORT: device.c requestComputeDevice
@pce function requestComputeDevice(dev::Device, val::PceAny)::status
    @DEBUG NAME_compute Cprintf("requestComputeDevice(%s)\n", pp(dev))
    @assign dev badBoundingBox ON
    @assign dev badFormat ON

    return requestComputeGraphical(dev, val)
end

# PORT: device.c computeGraphicalsDevice
@pce function computeGraphicalsDevice(dev::Device)::status
    ch = dev.recompute

    while !emptyChain(ch)                                  # tricky!
        array = PceAny[]

        cell = ch.head
        while notNil(cell)
            push!(array, cell.value)
            addCodeReference(cell.value)                   # clearChain() may hold the last
            cell = cell.next                               # reference to them
        end

        clearChain(ch)
        for gr in array
            if !isFreedObj(gr) && notNil(Graphical(gr).request_compute)
                qadSendv(gr, NAME_compute, 0, PceAny[])
                @assign Graphical(gr) request_compute NIL
            end
            delCodeReference(gr)
        end
    end

    return SUCCEED
end

# PORT: device.c computeLayoutDevice
@pce function computeLayoutDevice(dev::Device)::status
    if notNil(dev.format)
        computeFormatDevice(dev)
    elseif notNil(dev.layout_manager) && notNil(dev.layout_manager.request_compute)
        qadSendv(dev.layout_manager, NAME_compute, 0, PceAny[])
    end

    return SUCCEED
end

# PORT: device.c computeDevice
@pce function computeDevice(obj::PceAny)::status
    dev = Device(obj)

    if notNil(dev.request_compute)
        computeGraphicalsDevice(dev)
        computeLayoutDevice(dev)
        computeBoundingBoxDevice(dev)

        @assign dev request_compute NIL
    end

    return SUCCEED
end

# PORT: device.c updateBoundingBoxDevice
"""
Updates the bounding box and succeeds if it changed. Fails if there are no modifications. The old bounding box is returned
in `od`, a vector of 4 integers.
"""
@pce function updateBoundingBoxDevice(dev::Device, od::Vector{PceAny})::status
    a = dev.area

    od[1] = a.x
    od[2] = a.y
    od[3] = a.w
    od[4] = a.h

    if isNil(dev.layout_manager) ||
        !qadSendv(dev.layout_manager, NAME_computeBoundingBox, 0, PceAny[])
        clearArea(a)

        @for_cell cell dev.graphicals begin
            gr = Graphical(cell.value)

            gr.displayed == ON && unionNormalisedArea(a, gr.area)
        end
    end
    relativeMoveArea(a, dev.offset)

    (od[1] != a.x || od[2] != a.y || od[3] != a.w || od[4] != a.h) && return SUCCEED

    return FAIL
end

# PORT: device.c computeBoundingBoxDevice
@pce function computeBoundingBoxDevice(dev::Device)::status
    if dev.badBoundingBox == ON
        od = Vector{PceAny}(nothing, 4)                    # ax, ay, aw, ah

        if updateBoundingBoxDevice(dev, od)
            if notNil(dev.device)
                requestComputeDevice(dev.device, DEFAULT)
                updateConnectionsGraphical(dev, sub(dev.level, ONE))
            end

            qadSendv(dev, NAME_changedUnion, 4, od)
        end

        if notNil(dev.clip_area)
            a = dev.area

            relativeMoveBackArea(a, dev.offset)
            if !intersectionArea(dev.area, dev.clip_area)
                @assign dev.area w ZERO
                @assign dev.area h ZERO
            end
            relativeMoveArea(a, dev.offset)
        end

        @assign dev badBoundingBox OFF
    end

    return SUCCEED
end

# PORT: device.c changedUnionDevice
@pce function changedUnionDevice(
    dev::Device, ox::PceInt, oy::PceInt, ow::PceInt, oh::PceInt
)::status
    return SUCCEED
end

# PORT: device.c EnterRedrawAreaDevice
"""
Our parent requests us to repaint an area. This area is in the coordinate system of the device we are displayed on. The
requested repaint area may be larger than the area of myself.

This algorithm can be made more clever on a number of points. First of all we could be more clever with none-square
graphicals, notably lines. Next, we could determine that objects are obscured by other objects and thus do not need to be
repainted. We will leave these optimisations for later.
"""
@pce function EnterRedrawAreaDevice(dev::Device, a::Area, ctx::device_draw_context)::status
    if a.w != ZERO && a.h != ZERO
        ox = valInt(dev.offset.x)
        oy = valInt(dev.offset.y)

        ctx.x = a.x
        ctx.y = a.y
        ctx.w = a.w
        ctx.h = a.h

        a.x = toInt(valInt(a.x) - ox)
        a.y = toInt(valInt(a.y) - oy)
        r_offset(ox, oy)

        if notNil(dev.clip_area)
            if !intersectionArea(a, dev.clip_area)
                a.x = ctx.x
                a.y = ctx.y
                a.w = ctx.w
                a.h = ctx.h

                return FAIL
            end

            clipGraphical(dev, a)
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: device.c ExitRedrawAreaDevice
@pce function ExitRedrawAreaDevice(dev::Device, a::Area, ctx::device_draw_context)::Nothing
    ox = valInt(dev.offset.x)
    oy = valInt(dev.offset.y)

    notNil(dev.clip_area) && unclipGraphical(dev)

    r_offset(-ox, -oy)

    a.x = ctx.x
    a.y = ctx.y
    a.w = ctx.w
    a.h = ctx.h
end

# PORT: device.c RedrawAreaDevice
@pce function RedrawAreaDevice(dev::Device, a::Area)::status
    ctx = device_draw_context(ZERO, ZERO, ZERO, ZERO)

    if EnterRedrawAreaDevice(dev, a, ctx)
        if notNil(dev.layout_manager)
            qadSendv(dev.layout_manager, NAME_redrawBackground, 1, PceAny[a])
        end

        @for_cell cell dev.graphicals begin
            RedrawArea(cell.value, a)
        end

        if notNil(dev.layout_manager)
            qadSendv(dev.layout_manager, NAME_redrawForeground, 1, PceAny[a])
        end

        ExitRedrawAreaDevice(dev, a, ctx)
    end

    return RedrawAreaGraphical(dev, a)
end

# PORT: device.c flashDevice
@pce function flashDevice(dev::Device, a::Area, time::PceInt)::status
    if isDefault(a) || (dev.offset.x == dev.area.x && dev.offset.y == dev.area.y)
        return flashGraphical(dev, a, time)
    else
        nx = valInt(a.x) + valInt(dev.offset.x) - valInt(dev.area.x)
        ny = valInt(a.y) + valInt(dev.offset.y) - valInt(dev.area.y)

        a2 = answerObject(GD.ClassArea, toInt(nx), toInt(ny), a.w, a.h)
        flashGraphical(dev, a2, time)
        doneObject(a2)
    end

    return SUCCEED
end

# ── display/erase ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c clearDevice
@pce function clearDevice(dev::Device, how::Name)::status
    ch = dev.graphicals

    if how == NAME_destroy
        while !emptyChain(ch)
            qadSendv(getHeadChain(ch), NAME_destroy, 0, PceAny[])
        end
    elseif how == NAME_free
        while !emptyChain(ch)
            qadSendv(getHeadChain(ch), NAME_free, 0, PceAny[])
        end
    else                                                   # if how == NAME_erase
        while !emptyChain(ch)
            eraseDevice(dev, getHeadChain(ch))
        end
    end

    return SUCCEED
end

# PORT: device.c displayDevice
@pce function displayDevice(Dev::PceAny, Gr::PceAny, pos::Point)::status
    dev = Device(Dev)
    gr = Graphical(Gr)

    if notDefault(pos)
        var = getInstanceVariableClass(classOfObject(gr), NAME_autoAlign)
        var !== nothing && sendVariable(var, gr, OFF)

        setGraphical(gr, pos.x, pos.y, DEFAULT, DEFAULT)
    end

    DeviceGraphical(gr, dev)
    DisplayedGraphical(gr, ON)

    return SUCCEED
end

# PORT: device.c appendDevice
@pce function appendDevice(dev::Device, gr::Graphical)::status
    appendChain(dev.graphicals, gr)
    @assign gr device dev
    if notNil(gr.request_compute)
        appendChain(dev.recompute, gr)
        isNil(dev.request_compute) && requestComputeDevice(dev, DEFAULT)
    end

    gr.displayed == ON && displayedGraphicalDevice(dev, gr, ON)
    qadSendv(gr, NAME_reparent, 0, PceAny[])

    return SUCCEED
end

# PORT: device.c subGraphical
"True if `sub_` is `gr` or a graphical inside the (device) `gr`."
@pce function subGraphical(gr::Graphical, sub_::Graphical)::status
    while notNil(sub_)
        sub_ == gr && return SUCCEED
        sub_ = Graphical(sub_.device)
    end

    return FAIL
end

# PORT: device.c eraseDevice
@pce function eraseDevice(dev::Device, gr::Graphical)::status
    if gr.device == dev
        sw = getWindowGraphical(dev)

        addCodeReference(gr)                               # the device may hold the last reference to gr
        if sw !== nothing
            subGraphical(gr, sw.keyboard_focus) && keyboardFocusWindow(sw, NIL)
            subGraphical(gr, sw.focus) && focusWindow(sw, NIL, NIL, NIL, NIL)
        end

        gr.displayed == ON && displayedGraphicalDevice(dev, gr, OFF)

        notNil(dev.recompute) && deleteChain(dev.recompute, gr)
        notNil(dev.pointed) && deleteChain(dev.pointed, gr)
        @assign gr device NIL
        if notNil(dev.graphicals)
            @GcProtect dev deleteChain(dev.graphicals, gr)
        end
        !isFreedObj(gr) && qadSendv(gr, NAME_reparent, 0, PceAny[])
        delCodeReference(gr)
    end

    return SUCCEED
end

# PORT: device.c displayedGraphicalDevice
@pce function displayedGraphicalDevice(dev::Device, gr::Graphical, val::BoolObj)::status
    old = gr.displayed

    if onFlag(gr, F_SOLID)
        clearFlag(gr, F_SOLID)
        changedEntireImageGraphical(gr)
        setFlag(gr, F_SOLID)
    else
        changedEntireImageGraphical(gr)
    end

    gr.displayed = val
    if instanceOfObject(gr, GD.ClassDevice)
        updateConnectionsDevice(gr, dev.level)
    else
        updateConnectionsGraphical(gr, dev.level)
    end

    requestComputeDevice(dev, DEFAULT)                     # TBD: ON: just union
    gr.displayed = old

    return SUCCEED
end

# ── exposure ────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c exposeDevice
@pce function exposeDevice(dev::Device, gr::Graphical, gr2::Graphical)::status
    (gr.device != dev || (notDefault(gr2) && gr2.device != dev)) && return FAIL

    if isDefault(gr2)
        addCodeReference(gr)
        deleteChain(dev.graphicals, gr)
        appendChain(dev.graphicals, gr)
        delCodeReference(gr)
    else
        moveAfterChain(dev.graphicals, gr, gr2)
        changedEntireImageGraphical(gr2)
    end
    requestComputeDevice(dev, DEFAULT)                     # Actually only needs format

    changedEntireImageGraphical(gr)

    return SUCCEED
end

# PORT: device.c hideDevice
@pce function hideDevice(dev::Device, gr::Graphical, gr2::Graphical)::status
    (gr.device != dev || (notDefault(gr2) && gr2.device != dev)) && return FAIL

    if isDefault(gr2)
        addCodeReference(gr)
        deleteChain(dev.graphicals, gr)
        prependChain(dev.graphicals, gr)
        delCodeReference(gr)
    else
        moveBeforeChain(dev.graphicals, gr, gr2)
        changedEntireImageGraphical(gr2)
    end
    requestComputeDevice(dev, DEFAULT)                     # Actually only needs format

    changedEntireImageGraphical(gr)

    return SUCCEED
end

# PORT: device.c swapGraphicalsDevice
@pce function swapGraphicalsDevice(dev::Device, gr::Graphical, gr2::Graphical)::status
    (gr.device != dev || (notDefault(gr2) && gr2.device != dev)) && return FAIL

    swapChain(dev.graphicals, gr, gr2)

    changedEntireImageGraphical(gr)
    changedEntireImageGraphical(gr2)
    requestComputeDevice(dev, DEFAULT)                     # Actually only needs format

    return SUCCEED
end

# ── selection ───────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c selectionDevice
@pce function selectionDevice(dev::Device, obj::PceAny)::status
    if instanceOfObject(obj, GD.ClassChain)
        size = valInt(getSizeChain(obj))
        selection = Vector{PceAny}(undef, size)
        i = 0

        @for_cell cell Chain(obj) begin
            selection[i + 1] = checkType(cell.value, GD.TypeGraphical, dev)
            i += 1
        end

        @for_cell cell dev.graphicals begin
            i = 0
            while i < size
                selection[i + 1] == cell.value && break
                i += 1
            end
            if i < size
                sendPCE(cell.value, NAME_selected, ON)
            else
                sendPCE(cell.value, NAME_selected, OFF)
            end
        end

        return SUCCEED
    end

    @for_cell cell dev.graphicals begin
        sendPCE(cell.value, NAME_selected, cell.value == obj ? ON : OFF)
    end

    return SUCCEED
end

# PORT: device.c getSelectionDevice
@pce function getSelectionDevice(dev::Device)::Union{Nothing, Chain}
    ch = answerObject(GD.ClassChain)

    @for_cell cell dev.graphicals begin
        Graphical(cell.value).selected == ON && appendChain(ch, cell.value)
    end

    return ch
end

# ── layout ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c layoutManagerDevice
@pce function layoutManagerDevice(dev::Device, mgr::LayoutManager)::status
    if dev.layout_manager != mgr
        notNil(dev.layout_manager) && qadSendv(dev.layout_manager, NAME_detach, 0, PceAny[])
        @assign dev layout_manager mgr
        notNil(mgr) && qadSendv(mgr, NAME_attach, 1, PceAny[dev])
    end

    return SUCCEED
end

# ── formatting ──────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c formatDevice
@pce function formatDevice(dev::Device, obj::PceAny, arg::PceAny)::status
    rval = SUCCEED

    if isNil(obj) || instanceOfObject(obj, GD.ClassFormat)
        @assign dev format obj
    else
        if isNil(dev.format)
            @assign dev format newObject(GD.ClassFormat)
        end

        rval = sendPCE(dev.format, obj, arg)
    end
    requestComputeDevice(dev, DEFAULT)

    return rval
end

# PORT: device.c move_graphical
@pce function move_graphical(gr::Graphical, x::Int, y::Int)::Nothing
    X = toInt(x)
    Y = toInt(y)

    if X != gr.area.x || Y != gr.area.y
        doSetGraphical(gr, X, Y, DEFAULT, DEFAULT)
    end
end

# PORT: device.c HV
"`h` in a horizontal format, else `v`."
@inline HV(l::Format, h, v) = l.direction == NAME_horizontal ? h : v

# PORT: device.c computeFormatDevice
@pce function computeFormatDevice(dev::Device)::status
    l = dev.format
    (dev.badFormat == OFF || isNil(l)) && return SUCCEED

    if l.columns == ON
        cs = valInt(l.column_sep)                          # column separator size
        rs = valInt(l.row_sep)                             # row separator size
        r = 0
        cols = valInt(l.width)
        rows = div(valInt(getSizeChain(dev.graphicals)) + cols - 1, cols)
        x = 0
        y = 0
        cw = zeros(Int, cols)                              # column widths
        cf = fill('l', cols)                               # column format
        rh = zeros(Int, rows + 1)                          # row heights

        if notNil(l.adjustment)
            for c in 0:(cols - 1)
                format = getElementVector(l.adjustment, toInt(c + 1))

                if equalName(format, NAME_center)
                    cf[c + 1] = 'c'
                elseif equalName(format, NAME_right)
                    cf[c + 1] = 'r'
                else
                    cf[c + 1] = 'l'
                end
            end
        end

        c = 0
        rh[r + 1] = 0
        @for_cell cell dev.graphicals begin
            gr = Graphical(cell.value)

            if gr.displayed != OFF                         # C: MUSTBEVISIBLE(dev, gr)
                gw = valInt(HV(l, gr.area.w, gr.area.h))
                gh = valInt(HV(l, gr.area.h, gr.area.w))

                cw[c + 1] = maxPCE(cw[c + 1], gw)
                rh[r + 1] = maxPCE(rh[r + 1], gh)

                c += 1
                if c >= cols
                    c = 0
                    r += 1
                    rh[r + 1] = 0
                end
            end
        end

        c = r = 0

        @for_cell cell dev.graphicals begin
            gr = Graphical(cell.value)

            if gr.displayed != OFF                         # C: MUSTBEVISIBLE(dev, gr)
                if l.direction == NAME_horizontal
                    if cf[c + 1] == 'l'
                        move_graphical(gr, x, y)
                    elseif cf[c + 1] == 'r'
                        move_graphical(gr, x + cw[c + 1] - valInt(gr.area.w), y)
                    elseif cf[c + 1] == 'c'
                        move_graphical(gr, x + div(cw[c + 1] - valInt(gr.area.w), 2), y)
                    end
                else
                    if cf[c + 1] == 'l'
                        move_graphical(gr, y, x)
                    elseif cf[c + 1] == 'r'
                        move_graphical(gr, y, x + cw[c + 1] - valInt(gr.area.h))
                    elseif cf[c + 1] == 'c'
                        move_graphical(gr, y, x + div(cw[c + 1] - valInt(gr.area.h), 2))
                    end
                end

                if c + 1 >= cols
                    y += rh[r + 1] + rs
                    r += 1
                    c = 0
                    x = 0
                else
                    x += cw[c + 1] + cs
                    c += 1
                end
            end
        end
    else                                                   # non-column device
        x = 0
        y = 0
        w = valInt(l.width)
        cs = valInt(l.column_sep)
        rs = valInt(l.row_sep)
        rowh = 0
        first = true

        @for_cell cell dev.graphicals begin
            gr = Graphical(cell.value)

            if gr.displayed != OFF                         # C: MUSTBEVISIBLE(dev, gr)
                gw = valInt(HV(l, gr.area.w, gr.area.h))
                gh = valInt(HV(l, gr.area.h, gr.area.w))

                if !first && x + gw > w                    # start next column
                    y += rowh + rs
                    rowh = 0
                    x = 0
                    first = true
                end
                move_graphical(gr, HV(l, x, y), HV(l, y, x))
                x += gw + cs
                rowh = maxPCE(rowh, gh)
                first = false
            end
        end
    end

    @assign dev badFormat OFF

    return SUCCEED
end

# ── dialog layout ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c DLF_STRETCH_TO_BB
"Flags value: stretch-right to BB."
const DLF_STRETCH_TO_BB = 0x1

# PORT: device.c _unit as unit
"One place of the matrix (can't use cell!). C copies units by value: `copy`."
mutable struct unit
    item::Graphical                                        # Item displayed here
    x::Int                                                 # X-position (of column)
    height::Int                                            # Height above reference
    depth::Int                                             # Depth below reference
    right::Int                                             # Right of reference point
    left::Int                                              # Left of reference point
    hstretch::Int                                          # Strechable horizontal
    vstretch::Int                                          # Strechable vertical
    alignment::Name                                        # alignment of the item
    flags::UInt                                            # Misc alignment flags
end
Base.copy(u::unit) = unit(
    u.item, u.x, u.height, u.depth, u.right, u.left, u.hstretch, u.vstretch,
    u.alignment, u.flags
)

# PORT: device.c empty_unit
const empty_unit = unit(Graphical(NIL), 0, 0, 0, 0, 0, 0, 0, NAME_column, UInt(0))

# PORT: device.c _matrix as PceMatrix
"`units[x+1][y+1]` is C's `units[x][y]` (see `unitAt`)."
mutable struct PceMatrix
    cols::Int                                              # actual size
    rows::Int
    units::Vector{Vector{unit}}
end
"C's `m->units[x][y]`, the struct itself."
@inline unitAt(m::PceMatrix, x::Int, y::Int)::unit = m.units[x + 1][y + 1]
"A new column: C's `alloc(sizeof(unit) * max_rows)`."
newColumn_device()::Vector{unit} = [copy(empty_unit) for _ in 1:S_device.max_rows]

# PORT: device.c IsPlaced
IsPlaced(gr)::Bool = getMemberHashTable(S_device.PlacedTable, gr) == ON
# PORT: device.c SetPlaced
SetPlaced(gr) = appendHashTable(S_device.PlacedTable, gr, ON)

# PORT: device.c shift_x_matrix
@pce function shift_x_matrix(m::PceMatrix, max_x::Ref{Int}, max_y::Ref{Int})::status
    max_x[] + 1 > S_device.max_columns && return FAIL

    m.units[max_x[] + 1] = newColumn_device()
    for y in 0:(max_y[] - 1)
        for x in max_x[]:-1:1
            m.units[x + 1][y + 1] = copy(unitAt(m, x - 1, y))
        end

        m.units[1][y + 1] = copy(empty_unit)
    end

    max_x[] += 1
    return SUCCEED
end

# PORT: device.c shift_y_matrix
@pce function shift_y_matrix(m::PceMatrix, max_x::Ref{Int}, max_y::Ref{Int})::status
    max_y[] + 1 > S_device.max_rows && return FAIL

    for x in 0:(max_x[] - 1)
        for y in max_y[]:-1:1
            m.units[x + 1][y + 1] = copy(unitAt(m, x, y - 1))
        end

        m.units[x + 1][1] = copy(empty_unit)
    end

    max_y[] += 1
    return SUCCEED
end

# PORT: device.c expand_x_matrix
@pce function expand_x_matrix(m::PceMatrix, max_x::Ref{Int}, max_y::Ref{Int})::status
    max_x[] + 1 > S_device.max_columns && return FAIL

    m.units[max_x[] + 1] = newColumn_device()
    for y in 0:(max_y[] - 1)
        m.units[max_x[] + 1][y + 1] = copy(empty_unit)
    end

    max_x[] += 1
    return SUCCEED
end

# PORT: device.c expand_y_matrix
@pce function expand_y_matrix(m::PceMatrix, max_x::Ref{Int}, max_y::Ref{Int})::status
    max_y[] + 1 > S_device.max_rows && return FAIL

    for x in 0:(max_x[] - 1)
        m.units[x + 1][max_y[] + 1] = copy(empty_unit)
    end

    max_y[] += 1
    return SUCCEED
end

# PORT: device.c free_matrix_columns
"C gives the columns back to `unalloc`; here it only drops them."
@pce function free_matrix_columns(m::PceMatrix, max_x::Int)::Nothing
    for x in 0:(max_x - 1)
        m.units[x + 1] = unit[]
    end
end

# PORT: device.c placeDialogItem
@pce function placeDialogItem(
    d::Device, m::PceMatrix, i::Graphical, x::Int, y::Int, max_x::Ref{Int}, max_y::Ref{Int}
)::status
    (IsPlaced(i) || getPCE(i, NAME_autoAlign) != ON) && return SUCCEED

    isNil(i.device) && displayDevice(d, i, DEFAULT)

    SetPlaced(i)

    @DEBUG NAME_layout Cprintf("placing %s\n", pp(i))

    while x < 0
        @TRY shift_x_matrix(m, max_x, max_y)
        x += 1
    end
    while y < 0
        @TRY shift_y_matrix(m, max_x, max_y)
        y += 1
    end
    while x >= max_x[]
        @TRY expand_x_matrix(m, max_x, max_y)
    end
    while y >= max_y[]
        @TRY expand_y_matrix(m, max_x, max_y)
    end

    unitAt(m, x, y).item = i
    alignment = getPCE(i, NAME_alignment)
    unitAt(m, x, y).alignment = alignment !== nothing ? alignment : NAME_left

    gr = getPCE(i, NAME_below)
    if instanceOfObject(gr, GD.ClassGraphical)
        @TRY placeDialogItem(d, m, gr, x, y - 1, max_x, max_y)
    end
    gr = getPCE(i, NAME_above)
    if instanceOfObject(gr, GD.ClassGraphical)
        @TRY placeDialogItem(d, m, gr, x, y + 1, max_x, max_y)
    end
    gr = getPCE(i, NAME_left)
    if instanceOfObject(gr, GD.ClassGraphical)
        @TRY placeDialogItem(d, m, gr, x + 1, y, max_x, max_y)
    end
    gr = getPCE(i, NAME_right)
    if instanceOfObject(gr, GD.ClassGraphical)
        @TRY placeDialogItem(d, m, gr, x - 1, y, max_x, max_y)
    end

    return SUCCEED
end

# PORT: device.c stretchColumns
"Adjust to the bounding box by adjusting all columns containing stretchable items."
@pce function stretchColumns(m::PceMatrix, gap::Size, bb::Size, border::Size)::Nothing
    if notDefault(bb)
        twidth = valInt(bb.w) - 2 * valInt(border.w)       # total width
        s = [stretch() for _ in 1:(m.cols)]

        twidth -= (m.cols - 1) * valInt(gap.w)

        for x in 0:(m.cols - 1)
            sp = s[x + 1]
            str = 0
            noshrink = false

            sp.ideal = unitAt(m, x, 0).left + unitAt(m, x, 0).right
            sp.minimum = 0
            sp.maximum = INT_MAX

            for y in 0:(m.rows - 1)
                if unitAt(m, x, y).alignment == NAME_column
                    str = maxPCE(str, unitAt(m, x, y).hstretch)
                    unitAt(m, x, y).hstretch == 0 && (noshrink = true)
                end
            end

            sp.stretch = str
            if str > 0 && !noshrink
                sp.shrink = str
            else
                sp.shrink = 0
            end
        end

        distribute_stretches(s, m.cols, twidth)

        for x in 0:(m.cols - 1)
            sp = s[x + 1]
            for y in 0:(m.rows - 1)
                if unitAt(m, x, y).alignment == NAME_column
                    unitAt(m, x, 0).right = sp.size - unitAt(m, x, 0).left
                end
            end
        end
    end
end

# PORT: device.c determineXColumns
@pce function determineXColumns(m::PceMatrix, gap::Size, bb::Size, border::Size)::Nothing
    cx = valInt(border.w)

    for x in 0:(m.cols - 1)
        maxr = 0

        for y in 0:(m.rows - 1)
            u = unitAt(m, x, y)
            if x == 0 || u.alignment == NAME_column
                u.x = cx
            else
                u1 = unitAt(m, x - 1, y)
                u.x = u1.x + u1.left + u1.right + valInt(gap.w)
            end
            r = u.x + u.left + u.right
            maxr = maxPCE(maxr, r)
        end

        cx = maxr + valInt(gap.w)
    end
end

# PORT: device.c stretchRows
"""
stretchRows() stretches the rows to deal with objects having <-ver_stretch defined. `bbh` is the total height that should be
taken by the objects.

Only rows holding an item with <-ver_stretch grow. If there is no such row, a filler below the last row takes the spare
height, so the rows are not spread out when, e.g., a tab is taller than its contents.
"""
@pce function stretchRows(m::PceMatrix, bbh::Int)::Nothing
    s = stretch[]
    any_stretch = false

    for y in 0:(m.rows - 1)
        str = 0
        noshrink = false
        u0 = unitAt(m, 0, y)

        u0.height == 0 && u0.depth == 0 && continue

        sp = stretch()
        sp.ideal = u0.height + u0.depth
        sp.minimum = 0
        sp.maximum = INT_MAX

        for x in 0:(m.cols - 1)
            str = maxPCE(str, unitAt(m, x, y).vstretch)
            if unitAt(m, x, y).vstretch == 0 && notNil(unitAt(m, x, y).item)
                noshrink = true
            end
        end

        sp.stretch = str
        if str > 0 && !noshrink
            sp.shrink = str
        else
            sp.shrink = 0
        end
        str > 0 && (any_stretch = true)

        push!(s, sp)
    end

    # filler below the last row
    filler = stretch()
    filler.ideal = 0
    filler.minimum = 0
    filler.maximum = INT_MAX
    filler.stretch = any_stretch ? 0 : 1
    filler.shrink = 0
    push!(s, filler)

    distribute_stretches(s, length(s), bbh)

    i = 1
    for y in 0:(m.rows - 1)
        u0 = unitAt(m, 0, y)
        u0.height == 0 && u0.depth == 0 && continue

        sp = s[i]
        for x in 0:(m.cols - 1)
            u = unitAt(m, x, y)
            if !(sp.shrink == 0 && sp.size < u.depth + u.height)
                u.depth = sp.size - u.height
            end
        end

        i += 1
    end
end

# PORT: device.c Changed as Changed_device
Changed_device(old, a)::Bool = old != a && notDefault(a)

# PORT: device.c adjustDialogItem
"""
adjustDialogItem() is as doSetGraphical, but returns false if there was no change and true if there was a change.

We need a special hack here to deal with windows. Actually, we need something to tell an object to have a certain geometry
in pixels and not negotiate, but deal properly with containers/decorations, etc.
"""
@pce function adjustDialogItem(
    obj::PceAny, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::Bool
    gr = Graphical(obj)

    @DEBUG NAME_layout Cprintf(
        "%s --> %s %s %s %s\n", pp(obj), pp(x), pp(y), pp(w), pp(h)
    )

    # HACK
    if instanceOfObject(gr, GD.ClassWindow) && notNil(PceWindow(gr).decoration)
        gr = Graphical(PceWindow(gr).decoration)
    end

    if Changed_device(gr.area.x, x) || Changed_device(gr.area.y, y) ||
        Changed_device(gr.area.w, w) || Changed_device(gr.area.h, h)
        qadSendv(gr, NAME_geometry, 4, PceAny[x, y, w, h])
        return true
    end

    return false
end

# PORT: device.c grow_max_matrix
@pce function grow_max_matrix(max_x::Int, max_y::Int)::Int
    max_x >= S_device.max_columns && (S_device.max_columns *= 2)
    max_y >= S_device.max_rows && (S_device.max_rows *= 2)

    return 1
end

# PORT: device.c AUTO_ALIGN_LABEL
const AUTO_ALIGN_LABEL = 1
# PORT: device.c AUTO_ALIGN_VALUE
const AUTO_ALIGN_VALUE = 2

# PORT: device.c layoutDialogDevice
@pce function layoutDialogDevice(d::Device, gap::Size, bb::Size, border::Size)::status
    local gr::Graphical
    m = PceMatrix(0, 0, Vector{unit}[])

    @label retry
    max_x, max_y = Ref(0), Ref(0)
    found = 0
    changed = 1
    m.units = [unit[] for _ in 1:(S_device.max_columns)]

    if isDefault(gap)
        sw = getWindowGraphical(d)

        if instanceOfObject(sw, GD.ClassDialog)
            g = getClassVariableValueObject(sw, NAME_gap)
        else
            g = getClassVariableValueClass(GD.ClassDialog, NAME_gap)
        end

        g === nothing && (g = answerObject(GD.ClassSize, toInt(15), toInt(8)))
        gap = Size(g)
    end
    isDefault(border) && (border = gap)

    @for_cell cell d.graphicals begin
        sendPCE(cell.value, NAME_layoutDialog)
    end

    if S_device.PlacedTable === nothing
        S_device.PlacedTable = createHashTable(toInt(32), NAME_none)
    else
        clearHashTable(S_device.PlacedTable)
    end

    @for_cell cell d.graphicals begin
        if !IsPlaced(cell.value) && getPCE(cell.value, NAME_autoAlign) == ON
            if !placeDialogItem(d, m, cell.value, 0, 0, max_x, max_y)
                free_matrix_columns(m, max_x[])
                if grow_max_matrix(max_x[], max_y[]) != 0
                    @goto retry
                else
                    return FAIL
                end
            end
            found += 1
            break
        end
    end

    found == 0 && return SUCCEED                           # finished

    m.cols = max_x[]
    m.rows = max_y[]
    align_flags = zeros(Int, max_y[] + 1)

    ln = 0
    while changed != 0 && ln < 4                           # avoid endless recursion
        changed = 0                                        # see whether something changed

        for x in 0:(max_x[] - 1)                           # Align labels and values
            lw = -1
            vw = -1
            chl = false
            chv = false

            for y in 0:(max_y[] - 1)
                align_flags[y + 1] = 0

                gr = unitAt(m, x, y).item
                if notNil(gr) && gr.displayed == ON &&
                    unitAt(m, x, y).alignment == NAME_column
                    if getPCE(gr, NAME_autoLabelAlign) == ON
                        w = valInt(getPCE(gr, NAME_labelWidth))
                        if w != lw
                            lw >= 0 && (chl = true)
                            lw = maxPCE(w, lw)
                        end
                        align_flags[y + 1] |= AUTO_ALIGN_LABEL
                    end

                    if getPCE(gr, NAME_autoValueAlign) == ON
                        w = valInt(getPCE(gr, NAME_valueWidth))
                        if w != vw
                            vw >= 0 && (chv = true)
                            vw = maxPCE(w, vw)
                        end
                        align_flags[y + 1] |= AUTO_ALIGN_VALUE
                    end
                end
            end
            if chl
                changed += 1

                for y in 0:(max_y[] - 1)
                    if align_flags[y + 1] & AUTO_ALIGN_LABEL != 0
                        sendPCE(unitAt(m, x, y).item, NAME_labelWidth, toInt(lw))
                    end
                end
            end
            if chv
                changed += 1

                for y in 0:(max_y[] - 1)
                    if align_flags[y + 1] & AUTO_ALIGN_VALUE != 0
                        sendPCE(unitAt(m, x, y).item, NAME_valueWidth, toInt(vw))
                    end
                end
            end
        end

        ComputeGraphical(d)                                # recompute for possible changes

        for x in 0:(max_x[] - 1)                           # Get sizes
            for y in 0:(max_y[] - 1)
                u = unitAt(m, x, y)

                gr = u.item
                if notNil(gr) && gr.displayed == ON
                    reference = getPCE(gr, NAME_reference)
                    rx = reference !== nothing ? valInt(Point(reference).x) : 0
                    ry = reference !== nothing ? valInt(Point(reference).y) : 0
                    hs = getPCE(gr, NAME_horStretch)
                    vs = getPCE(gr, NAME_verStretch)

                    hs === nothing && (hs = ZERO)
                    vs === nothing && (vs = ZERO)

                    u.left = rx
                    u.height = ry
                    u.depth = valInt(gr.area.h) - ry
                    u.right = valInt(gr.area.w) - rx
                    u.hstretch = valInt(hs)
                    u.vstretch = valInt(vs)

                    @DEBUG NAME_layout Cprintf(
                        "%d,%d %s lrhd=%d %d %d %d\n",
                        x + 1, y + 1, pp(gr), u.left, u.right, u.height, u.depth
                    )
                else
                    u.left = 0
                    u.height = 0
                    u.depth = 0
                    u.right = 0
                end
            end
        end

        for x in 0:(max_x[] - 1)                           # Determine unit width
            r = 0
            l = 0

            for y in 0:(max_y[] - 1)
                u = unitAt(m, x, y)
                if u.alignment == NAME_column
                    u.right > r && (r = u.right)
                    u.left > l && (l = u.left)
                end
            end

            for y in 0:(max_y[] - 1)
                u = unitAt(m, x, y)
                if u.alignment == NAME_column
                    u.right = r
                    u.left = l
                end
            end
        end
        stretchColumns(m, gap, bb, border)
        determineXColumns(m, gap, bb, border)

        gaph = valInt(gap.h)

        for y in 0:(max_y[] - 1)                           # Determine unit height
            h = -1000
            dp = -1000

            for x in 0:(max_x[] - 1)
                unitAt(m, x, y).height > h && (h = unitAt(m, x, y).height)
                unitAt(m, x, y).depth > dp && (dp = unitAt(m, x, y).depth)
            end
            @DEBUG NAME_layout Cprintf("Row %d +ascent-descent +%d-%d\n", y + 1, h, dp)
            for x in 0:(max_x[] - 1)
                unitAt(m, x, y).height = h
                unitAt(m, x, y).depth = dp
            end
        end

        # distribute in Y-direction
        if notDefault(bb) && max_y[] > 1 && valInt(bb.h) > 0
            stretchRows(m, valInt(bb.h) - valInt(border.h) * 2 - (max_y[] - 1) * gaph)
        end

        # Place the items
        py = valInt(border.h)
        for y in 0:(max_y[] - 1)
            px = valInt(border.w)
            lx = px                                        # x for left aligned items
            gapw = valInt(gap.w)

            if unitAt(m, 0, y).depth == 0 && unitAt(m, 0, y).height == 0
                @DEBUG NAME_layout Cprintf("Skipping empty row %d\n", y + 1)
                continue                                   # empty row (not displayed)
            end

            for x in 0:(max_x[] - 1)
                u = unitAt(m, x, y)
                gr = u.item
                if notNil(gr) && gr.displayed == ON
                    reference = getPCE(gr, NAME_reference)
                    rx = reference !== nothing ? valInt(Point(reference).x) : 0
                    ry = reference !== nothing ? valInt(Point(reference).y) : 0
                    iy = py + u.height
                    iw::PceInt = DEFAULT
                    ih::PceInt = DEFAULT

                    @DEBUG NAME_layout Cprintf(
                        "Placing %s at %d,%d\n", pp(gr), x + 1, y + 1
                    )

                    ix = u.alignment == NAME_column ? u.x : lx
                    ix += u.left

                    # hor_stretch handling
                    if u.hstretch != 0
                        nx = 0                             # make compiler happy

                        if x + 1 < max_x[] && notNil(unitAt(m, x + 1, y).item)
                            nx = u.left + u.right + gapw

                            if unitAt(m, x + 1, y).alignment == NAME_column
                                nx += px
                            else
                                nx += ix - rx
                            end

                            @DEBUG NAME_layout Cprintf(
                                "Right stretch of %s to next column at %d\n", pp(gr), nx
                            )
                        elseif notDefault(bb)
                            iw = toInt(valInt(bb.w) - valInt(border.w) - (ix - rx))
                            @DEBUG NAME_layout Cprintf(
                                "Right stretch of %s to BB at %d\n", pp(gr), valInt(bb.w)
                            )
                        else
                            u.flags |= DLF_STRETCH_TO_BB
                            @DEBUG NAME_layout Cprintf(
                                "Flagged right stretch of %s to BB\n", pp(gr)
                            )
                            iw = toInt(u.left + u.right)
                        end

                        isDefault(iw) && (iw = toInt(nx - gapw - (ix - rx)))
                    end

                    if u.vstretch != 0                     # ver_stretch handling
                        ih = toInt(u.height + u.depth)
                    end

                    changed += adjustDialogItem(gr, toInt(ix - rx), toInt(iy - ry), iw, ih)
                    lx = valInt(gr.area.x) + valInt(gr.area.w) + gapw
                end
                px += u.left + u.right + gapw
            end

            py += unitAt(m, 0, y).depth + unitAt(m, 0, y).height + gaph
            @DEBUG NAME_layout Cprintf("Moving to row %d at %d\n", y + 1, py)
        end

        ComputeGraphical(d)                                # recompute bounding-box

        for y in 0:(max_y[] - 1)
            if notDefault(bb)
                px = valInt(bb.w)                          # px: right-side of bb
            else
                if instanceOfObject(d, GD.ClassWindow)
                    win = PceWindow(d)

                    px =
                        valInt(win.bounding_box.x) + valInt(win.bounding_box.w) +
                        valInt(border.w)
                else
                    px = valInt(d.area.x) - valInt(d.offset.x) + valInt(d.area.w)
                end
            end

            x = max_x[] - 1
            while x >= 0
                gr = unitAt(m, x, y).item
                if notNil(gr) && gr.displayed == ON
                    if unitAt(m, x, y).flags & DLF_STRETCH_TO_BB != 0
                        bw = px - valInt(border.w) - valInt(gr.area.x)

                        if bw > valInt(gr.area.w)
                            adjustDialogItem(gr, DEFAULT, DEFAULT, toInt(bw), DEFAULT)
                            @DEBUG NAME_layout Cprintf(
                                "Delayed right stretch of %s to BB %d\n", pp(gr), bw
                            )
                        end
                    elseif unitAt(m, x, y).alignment == NAME_right ||
                        unitAt(m, x, y).alignment == NAME_center
                        algnmt = unitAt(m, x, y).alignment
                        grl = gr
                        gr2 = gr

                        @DEBUG NAME_layout Cprintf("%s is aligned %s\n", pp(gr), pp(algnmt))

                        x2 = x - 1
                        while x2 >= 0
                            gr2 = unitAt(m, x2, y).item
                            if notNil(gr2) && gr2.displayed == ON
                                if unitAt(m, x2, y).alignment != algnmt
                                    break
                                else
                                    @DEBUG NAME_layout Cprintf(
                                        "\tadding %s\n", pp(unitAt(m, x2, y).item)
                                    )
                                    grl = gr2
                                end
                            end
                            x2 -= 1
                        end

                        tw = valInt(getRightSideGraphical(gr)) - valInt(grl.area.x)

                        if unitAt(m, x, y).alignment == NAME_right
                            dx = px - tw - valInt(gap.w)
                        else
                            sx = x2 < 0 ? 0 : valInt(getRightSideGraphical(gr2))
                            @DEBUG NAME_layout Cprintf("sx = %d; ", sx)
                            dx = div(px - sx - tw, 2) + sx
                        end
                        dx -= valInt(getLeftSideGraphical(grl))

                        @DEBUG NAME_layout Cprintf(
                            "R = %d; Total width = %d, shift = %d\n", px, tw, dx
                        )

                        while true
                            gr = unitAt(m, x, y).item
                            if notNil(gr) && gr.displayed == ON
                                changed += adjustDialogItem(
                                    gr, toInt(valInt(gr.area.x) + dx), DEFAULT, DEFAULT,
                                    DEFAULT
                                )
                                @DEBUG NAME_layout Cprintf("\t moved %s\n", pp(gr))
                                gr == grl && break
                            end
                            x -= 1
                        end
                    end

                    px = valInt(gr.area.x)
                end
                x -= 1
            end
        end
        ln += 1
    end

    free_matrix_columns(m, max_x[])

    hasSendMethodObject(d, NAME_assignAccelerators) && sendPCE(d, NAME_assignAccelerators)

    sw2 = getWindowGraphical(d)
    sw2 !== nothing && isNil(sw2.keyboard_focus) && sendPCE(d, NAME_advance, NIL)

    return SUCCEED
end

# PORT: device.c appendDialogItemDevice
@pce function appendDialogItemDevice(d::Device, item::Graphical, where_::Name)::status
    emptyChain(d.graphicals) && return appendDialogItemNetworkDevice(d, item)

    sendPCE(item, NAME_autoAlign, ON)

    di = getTailChain(d.graphicals)
    if isDefault(where_)
        if instanceOfObject(di, GD.ClassButton) && instanceOfObject(item, GD.ClassButton)
            where_ = NAME_right
        else
            where_ = NAME_nextRow
        end
    elseif where_ == NAME_right
        algmnt = getPCE(di, NAME_alignment)
        algmnt != NAME_column && sendPCE(item, NAME_alignment, algmnt)
    end

    if where_ == NAME_nextRow
        left = getPCE(di, NAME_right)
        while left !== nothing && notNil(left)
            di = left
            left = getPCE(di, NAME_right)
        end
        where_ = NAME_below
    end

    # Do not use the implementation of class window
    return vm_send(item, where_, GD.ClassGraphical, 1, PceAny[di])
end

# ── miscellaneous ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c convertLoadedObjectDevice
@pce function convertLoadedObjectDevice(dev::Device, ov::PceInt, cv::PceInt)::status
    if isNil(dev.recompute)
        @assign dev recompute newObject(GD.ClassChain)
    end

    return SUCCEED
end

# PORT: device.c reparentDevice
@pce function reparentDevice(dev::Device)::status
    if isNil(dev.device)
        @assign dev level ZERO
    else
        @assign dev level add(dev.device.level, ONE)
    end

    @for_cell cell dev.graphicals begin
        qadSendv(cell.value, NAME_reparent, 0, PceAny[])
    end

    return reparentGraphical(dev)
end

# PORT: device.c roomDevice
@pce function roomDevice(dev::Device, area::Area)::status
    ComputeGraphical(dev)
    @for_cell cell dev.graphicals begin
        gr = Graphical(cell.value)

        gr.displayed == ON && overlapArea(gr.area, area) && return FAIL
    end

    return SUCCEED
end

# PORT: device.c getInsideDevice
@pce function getInsideDevice(dev::Device, a::Area)::Union{Nothing, Chain}
    ch = answerObject(GD.ClassChain)

    ComputeGraphical(dev)
    @for_cell cell dev.graphicals begin
        insideArea(a, Graphical(cell.value).area) && appendChain(ch, cell.value)
    end

    return ch
end

# PORT: device.c resizeDevice
@pce function resizeDevice(dev::Device, xfactor::Num, yfactor::Num, origin::Point)::status
    xf, yf = Ref(0.0), Ref(0.0)
    ox = Ref(valInt(dev.offset.x))
    oy = Ref(valInt(dev.offset.y))

    init_resize_graphical(dev, xfactor, yfactor, origin, xf, yf, ox, oy)
    xf[] == 1.0 && yf[] == 1.0 && return SUCCEED

    p = tempObject(
        GD.ClassPoint, toInt(ox[] - valInt(dev.offset.x)),
        toInt(oy[] - valInt(dev.offset.y))
    )
    @for_cell cell dev.graphicals begin
        sendPCE(cell.value, NAME_resize, xfactor, yfactor, p)
    end
    considerPreserveObject(p)

    return SUCCEED
end

# ── named members ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c getMemberDevice
@pce function getMemberDevice(dev::Device, name::Name)::Union{Nothing, Graphical}
    if notNil(dev.graphicals)
        @for_cell cell dev.graphicals begin
            Graphical(cell.value).name == name && return cell.value
        end
    end

    return nothing
end

# PORT: device.c forSomeDevice
@pce function forSomeDevice(dev::Device, name::Name, msg::Code)::status
    @for_cell cell dev.graphicals begin
        gr = Graphical(cell.value)

        (isDefault(name) || gr.name == name) && forwardReceiverCode(msg, dev, gr)
    end

    return SUCCEED
end

# PORT: device.c forAllDevice
@pce function forAllDevice(dev::Device, name::Name, msg::Code)::status
    @for_cell cell dev.graphicals begin
        gr = Graphical(cell.value)

        if isDefault(name) || gr.name == name
            @TRY forwardReceiverCode(msg, dev, gr)
        end
    end

    return SUCCEED
end

# ── moving ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c updateConnectionsDevice
@pce function updateConnectionsDevice(dev::Device, level::PceInt)::status
    @for_cell cell dev.graphicals begin
        if instanceOfObject(cell.value, GD.ClassDevice)
            updateConnectionsDevice(cell.value, level)
        else
            updateConnectionsGraphical(cell.value, level)
        end
    end

    return updateConnectionsGraphical(dev, level)
end

# PORT: device.c geometryDevice
@pce function geometryDevice(
    dev::Device, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    ComputeGraphical(dev)

    isDefault(x) && (x = dev.area.x)
    isDefault(y) && (y = dev.area.y)

    if x != dev.area.x || y != dev.area.y
        dx = sub(x, dev.area.x)
        dy = sub(y, dev.area.y)

        @CHANGING_GRAPHICAL dev begin
            @assign dev.offset x add(dev.offset.x, dx)
            @assign dev.offset y add(dev.offset.y, dy)
            if notNil(dev.clip_area)
                @assign dev badBoundingBox ON              # TBD: ???
                computeBoundingBoxDevice(dev)
            else
                @assign dev.area x x
                @assign dev.area y y
            end
        end

        updateConnectionsDevice(dev, sub(dev.level, ONE))
    end

    return SUCCEED
end

# ── reference ───────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c referenceDevice
@pce function referenceDevice(dev::Device, pos::Point)::status
    if isDefault(pos)
        ComputeGraphical(dev)
        x = sub(dev.area.x, dev.offset.x)
        y = sub(dev.area.y, dev.offset.y)
    else
        x = pos.x
        y = pos.y
    end

    if x != ZERO || y != ZERO
        move = tempObject(GD.ClassPoint, sub(ZERO, x), sub(ZERO, y))

        offsetPoint(dev.offset, x, y)
        @for_cell cell dev.graphicals begin
            relativeMoveGraphical(cell.value, move)
        end

        considerPreserveObject(move)
    end

    return SUCCEED
end

# PORT: device.c set_position_device
@pce function set_position_device(dev::Device, x::PceInt, y::PceInt)::status
    ComputeGraphical(dev)

    isDefault(x) && (x = dev.offset.x)
    isDefault(y) && (y = dev.offset.y)

    x = add(dev.area.x, sub(x, dev.offset.x))
    y = add(dev.area.y, sub(y, dev.offset.y))

    return setGraphical(dev, x, y, DEFAULT, DEFAULT)
end

# PORT: device.c positionDevice
@pce function positionDevice(dev::Device, pos::Point)::status
    return set_position_device(dev, pos.x, pos.y)
end

# PORT: device.c xDevice
@pce function xDevice(dev::Device, x::PceInt)::status
    return set_position_device(dev, x, DEFAULT)
end

# PORT: device.c yDevice
@pce function yDevice(dev::Device, y::PceInt)::status
    return set_position_device(dev, DEFAULT, y)
end

# PORT: device.c getPositionDevice
@pce function getPositionDevice(dev::Device)::Point
    ComputeGraphical(dev)
    return dev.offset
end

# PORT: device.c getXDevice
@pce function getXDevice(dev::Device)::PceInt
    return getPositionDevice(dev).x
end

# PORT: device.c getYDevice
@pce function getYDevice(dev::Device)::PceInt
    return getPositionDevice(dev).y
end

# PORT: device.c getOffsetDevice
@pce function getOffsetDevice(dev::Device)::Point
    ComputeGraphical(dev)
    return dev.offset
end

# ── catch all ───────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c getCatchAllDevice
@pce function getCatchAllDevice(dev::Device, name::Name)::PceAny
    base = getDeleteSuffixName(name, NAME_Member)
    base !== nothing && return getMemberDevice(dev, base)

    errorPce(dev, NAME_noBehaviour, CtoName("<-"), name)
    return nothing
end

# ── visual ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c getContainsDevice
@pce function getContainsDevice(dev::Device)::Chain
    return dev.graphicals
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: device.c T_DnameD_code as T_DnameD_code_device
const T_DnameD_code_device = ["[name]", "code"]
# PORT: device.c T_find as T_find_device
const T_find_device = ["at=[point|event]", "condition=[code]"]
# PORT: device.c T_pointedObjects as T_pointedObjects_device
const T_pointedObjects_device = ["at=point|event", "append_to=[chain]"]
# PORT: device.c T_typed as T_typed_device
const T_typed_device = ["event|event_id", "[bool]"]
# PORT: device.c T_format as T_format_device
const T_format_device = ["format*|name", "[any]"]
# PORT: device.c T_layout as T_layout_device
const T_layout_device = ["gap=[size]", "size=[size]", "border=[size]"]
# PORT: device.c T_modifiedItem as T_modifiedItem_device
const T_modifiedItem_device = ["graphical", "bool"]
# PORT: device.c T_display as T_display_device
const T_display_device = ["graphical", "position=[point]"]
# PORT: device.c T_appendDialogItem as T_appendDialogItem_device
const T_appendDialogItem_device = [
    "item=graphical", "relative_to_last=[{below,right,next_row}]"
]
# PORT: device.c T_convertLoadedObject as T_convertLoadedObject_device
const T_convertLoadedObject_device = ["old_version=int", "new_version=int"]
# PORT: device.c T_changedUnion as T_changedUnion_device
const T_changedUnion_device = ["ox=int", "oy=int", "ow=int", "oh=int"]
# PORT: device.c T_geometry as T_geometry_device
const T_geometry_device = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: device.c T_resize as T_resize_device
const T_resize_device = ["x_factor=num", "y_factor=[num]", "origin=[point]"]
# PORT: device.c T_flash as T_flash_device
const T_flash_device = ["area=[area]", "time=[num]"]
# PORT: device.c T_advance as T_advance_device
const T_advance_device = [
    "from=[graphical]*", "propagate=[bool]", "direction=[{forwards,backwards}]"
]

# PORT: device.c var_device
const var_device = vardecl[
    IV(NAME_level, "int", IV_GET, NAME_organisation, "Nesting depth to topmost device"),
    IV(NAME_offset, "point", IV_NONE, NAME_area, "Offset of origin"),
    IV(NAME_clipArea, "area*", IV_NONE, NAME_scroll, "Clip all graphicals to this area"),
    IV(
        NAME_graphicals,
        "chain",
        IV_GET,
        NAME_organisation,
        "Displayed graphicals (members)"
    ),
    IV(NAME_pointed, "chain", IV_GET, NAME_event, "Graphicals pointed-to by the mouse"),
    SV(
        NAME_layoutManager, "layout_manager*", IV_GET | IV_STORE, layoutManagerDevice,
        NAME_layout, "Layout manager for <-graphicals"
    ),
    IV(NAME_format, "format*", IV_GET, NAME_layout, "Use tabular layout"),
    IV(NAME_badFormat, "bool", IV_NONE, NAME_update, "Format needs to be recomputed"),
    IV(
        NAME_badBoundingBox,
        "bool",
        IV_NONE,
        NAME_update,
        "Indicate bounding box is out-of-date"
    ),
    IV(
        NAME_recompute,
        "chain",
        IV_NONE,
        NAME_update,
        "Graphicals that requested a recompute"
    )
]

# PORT: device.c send_device
const send_device = senddecl[
    SM(NAME_geometry, 4, T_geometry_device, geometryDevice, DEFAULT, "Move device"),
    SM(NAME_initialise, 0, nothing, initialiseDevice, DEFAULT, "Create an empty device"),
    SM(
        NAME_unlink,
        0,
        nothing,
        unlinkDevice,
        DEFAULT,
        "Clear device and unlink from super-device"
    ),
    SM(NAME_typed, 2, T_typed_device, typedDevice, NAME_accelerator, "Handle accelerators"),
    SM(
        NAME_foreground,
        1,
        "colour",
        colourGraphical,
        NAME_appearance,
        "Default colour for all members"
    ),
    SM(NAME_move, 1, "point", positionDevice, NAME_area, "Set origin"),
    SM(NAME_position, 1, "point", positionDevice, NAME_area, "Set origin"),
    SM(
        NAME_reference, 1, "[point]", referenceDevice,
        NAME_area, "Move origin, while moving members opposite"
    ),
    SM(
        NAME_resize,
        3,
        T_resize_device,
        resizeDevice,
        NAME_area,
        "Resize device with specified factor"
    ),
    SM(NAME_x, 1, "int", xDevice, NAME_area, "Set X of origin"),
    SM(NAME_y, 1, "int", yDevice, NAME_area, "Set Y of origin"),
    SM(
        NAME_convertLoadedObject, 2, T_convertLoadedObject_device,
        convertLoadedObjectDevice,
        NAME_compatibility, "Initialise recompute and request_compute"
    ),
    SM(NAME_event, 1, "event", eventDevice, NAME_event, "Process an event"),
    SM(
        NAME_updatePointed, 1, "event", updatePointedDevice,
        NAME_event, "Update <-pointed, sending area_enter and area_exit events"
    ),
    SM(
        NAME_WantsKeyboardFocus, 0, nothing, WantsKeyboardFocusDevice,
        NAME_event, "Test if a member is ready for input"
    ),
    SM(
        NAME_advance,
        3,
        T_advance_device,
        advanceDevice,
        NAME_focus,
        "Advance keyboard focus to next item"
    ),
    SM(
        NAME_flash,
        2,
        T_flash_device,
        flashDevice,
        NAME_report,
        "Alert visual by temporary inverting"
    ),
    SM(
        NAME_forAll, 2, T_DnameD_code_device, forAllDevice,
        NAME_iterate, "Run code on graphicals; demand acceptance"
    ),
    SM(
        NAME_forSome,
        2,
        T_DnameD_code_device,
        forSomeDevice,
        NAME_iterate,
        "Run code on all graphicals"
    ),
    SM(NAME_format, 2, T_format_device, formatDevice, NAME_layout, "Use tabular layout"),
    SM(
        NAME_layoutDialog, 3, T_layout_device, layoutDialogDevice,
        NAME_layout, "(Re)compute layout of dialog_items"
    ),
    SM(NAME_room, 1, "area", roomDevice, NAME_layout, "Test if no graphicals are in area"),
    SM(
        NAME_appendDialogItem, 2, T_appendDialogItem_device, appendDialogItemDevice,
        NAME_organisation, "Append dialog_item {below,right,next_row} last"
    ),
    SM(
        NAME_clear,
        1,
        "[{destroy,free,erase}]",
        clearDevice,
        NAME_organisation,
        "Erase all graphicals"
    ),
    SM(
        NAME_display,
        2,
        T_display_device,
        displayDevice,
        NAME_organisation,
        "Display graphical at point"
    ),
    SM(NAME_erase, 1, "graphical", eraseDevice, NAME_organisation, "Erase a graphical"),
    SM(
        NAME_reparent,
        0,
        nothing,
        reparentDevice,
        NAME_organisation,
        "Device's parent-chain has changed"
    ),
    SM(
        NAME_changedUnion, 4, T_changedUnion_device, changedUnionDevice,
        NAME_resize, "Trap changes to the union of all graphicals"
    ),
    SM(
        NAME_selection, 1, "graphical|chain*", selectionDevice,
        NAME_selection, "Set selection to graphical or chain"
    ),
    SM(NAME_compute, 0, nothing, computeDevice, NAME_update, "Recompute device"),
    SM(
        NAME_modifiedItem, 2, T_modifiedItem_device, failObject,
        NAME_virtual, "Trap modification of item (fail)"
    )
]

# PORT: device.c get_device
const get_device = getdecl[
    GM(
        NAME_contains,
        0,
        "chain",
        nothing,
        getContainsDevice,
        DEFAULT,
        "Chain with visuals contained"
    ),
    GM(
        NAME_offset,
        0,
        "point",
        nothing,
        getOffsetDevice,
        NAME_area,
        "Get origin (also <-position)"
    ),
    GM(NAME_position, 0, "point", nothing, getPositionDevice, NAME_area, "Get origin"),
    GM(NAME_x, 0, "int", nothing, getXDevice, NAME_area, "Get X of origin"),
    GM(NAME_y, 0, "int", nothing, getYDevice, NAME_area, "Get Y of origin"),
    GM(
        NAME_pointedObjects, 2, "chain", T_pointedObjects_device, getPointedObjectsDevice,
        NAME_event, "New chain holding graphicals at point|event"
    ),
    GM(
        NAME_defaultButton, 0, "button", nothing, getDefaultButtonDevice,
        NAME_accelerator, "Current Button connected to `RET'"
    ),
    GM(
        NAME_catchAll,
        1,
        "graphical",
        "name",
        getCatchAllDevice,
        NAME_organisation,
        "Find named graphicals"
    ),
    GM(
        NAME_member, 1, "graphical", "graphical_name=name", getMemberDevice,
        NAME_organisation, "Find named graphical"
    ),
    GM(
        NAME_find,
        2,
        "graphical",
        T_find_device,
        getFindDevice,
        NAME_search,
        "Find most local graphical"
    ),
    GM(
        NAME_displayedCursor, 0, "cursor*", nothing, getDisplayedCursorDevice,
        NAME_cursor, "Currently displayed cursor"
    ),
    GM(
        NAME_inside,
        1,
        "chain",
        "area",
        getInsideDevice,
        NAME_selection,
        "New chain with graphicals inside area"
    ),
    GM(
        NAME_selection, 0, "chain", nothing, getSelectionDevice,
        NAME_selection, "New chain of selected graphicals"
    )
]

# PORT: device.c rc_device
const rc_device = nothing

# PORT: device.c device_decls
const device_decls = ClassDecl(var_device, send_device, get_device, rc_device, 0, nothing)

# PORT: device.c makeClassDevice
@pce function makeClassDevice(class::Class)::status
    declareClass(class, device_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaDevice))

    return SUCCEED
end
