# UPSTREAM: swipl-devel packages/xpce/src/gra/graphical.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The changing statics of graphical.c: `large_area` of drawGraphical(), `evtol` of inEventAreaGraphical()."
mutable struct graphical_state
    large_area::PceAny
    evtol::Int
end
const S_graphical = graphical_state(nothing, -1)

# ── create/destroy ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c initialiseGraphical
@pce function initialiseGraphical(
    obj::PceAny, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    gr = Graphical(obj)
    class = classOfObject(gr)

    @assign gr displayed OFF
    @assign gr area newObject(GD.ClassArea)
    @assign gr selected OFF
    @assign gr name class.name
    @assign gr inverted OFF
    @assign gr active ON
    @assign gr opacity toNum(1.0)
    obtainClassVariablesObject(obj)

    isOn(class.solid) && setFlag(gr, F_SOLID)

    setArea(gr.area, x, y, w, h)
    return SUCCEED
end

# PORT: graphical.c unlinkGraphical
@pce function unlinkGraphical(gr::Graphical)::status
    notNil(gr.layout_interface) && freeObject(gr.layout_interface)    # another message?

    # very dubious, but it can't be in class dialog_item
    if onFlag(gr, F_ATTRIBUTE) || instanceOfObject(gr, GD.ClassDialogItem)
        aboveGraphical(gr, NIL)
        belowGraphical(gr, NIL)
        rightGraphical(gr, NIL)
        leftGraphical(gr, NIL)
    end

    disconnectGraphical(gr, DEFAULT, DEFAULT, DEFAULT, DEFAULT)
    DeviceGraphical(gr, NIL)

    return SUCCEED
end

# PORT: graphical.c copyGraphical
@pce function copyGraphical(obj1::PceAny, obj2::PceAny)::status
    gr1 = Graphical(obj1)
    gr2 = Graphical(obj2)

    copyArea(gr1.area, gr2.area)
    # assign(gr1, device, gr2->device): very dubious
    @assign gr1 pen gr2.pen
    @assign gr1 texture gr2.texture
    @assign gr1 handles gr2.handles
    @assign gr1 selected gr2.selected
    @assign gr1 inverted gr2.inverted
    @assign gr1 displayed gr2.displayed
    @assign gr1 colour gr2.colour
    @assign gr1 opacity gr2.opacity
    @assign gr1 cursor gr2.cursor
    @assign gr1 name gr2.name

    return SUCCEED
end

# ── convert ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c getConvertGraphical
@pce function getConvertGraphical(class::Class, obj::PceAny)::Union{Nothing, Graphical}
    if isObject(obj) && hasGetMethodObject(obj, NAME_image)
        gr = getPCE(obj, NAME_image)
        gr !== nothing && instanceOfObject(gr, GD.ClassGraphical) && return gr
    end

    return nothing
end

# ── display/erase ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c displayOnGraphical
@pce function displayOnGraphical(gr::Graphical, dev::Device)::status
    @TRY DeviceGraphical(gr, dev)

    return DisplayedGraphical(gr, ON)
end

# PORT: graphical.c DeviceGraphical
@pce function DeviceGraphical(obj::PceAny, dev::Device)::status
    gr = Graphical(obj)

    gr.device == dev && return SUCCEED

    return qadSendv(obj, NAME_device, 1, PceAny[dev])
end

# PORT: graphical.c deviceGraphical
"""
    deviceGraphical(obj, dev)

We do a bit of checking here as this code is often called bypassing the message-passing checking and we want a graceful
error when something bad happens.
"""
@pce function deviceGraphical(obj::PceAny, dev::Device)::status
    notNil(dev) && isNil(dev.graphicals) && return errorPce(dev, NAME_notInitialised)
    (!isObject(obj) || isFreedObj(obj)) &&
        return errorPce(GD.PCE, NAME_freedObject, obj)

    gr = Graphical(obj)
    notNil(gr.device) && qadSendv(gr.device, NAME_erase, 1, PceAny[gr])

    notNil(dev) && appendDevice(dev, gr)

    return SUCCEED
end

# PORT: graphical.c reparentGraphical
@pce function reparentGraphical(gr::Graphical)::status
    if notNil(gr.connections)
        @for_cell cell_ gr.connections begin
            updateDeviceConnection(cell_.value)
        end
    end

    return SUCCEED
end

# PORT: graphical.c DisplayedGraphical
@pce function DisplayedGraphical(obj::PceAny, val::BoolObj)::status
    gr = Graphical(obj)

    gr.displayed != val && qadSendv(obj, NAME_displayed, 1, PceAny[val])

    return SUCCEED
end

# PORT: graphical.c displayedGraphical
@pce function displayedGraphical(obj::PceAny, val::BoolObj)::status
    gr = Graphical(obj)

    if gr.displayed != val
        isOn(val) && @assign gr displayed val

        if notNil(gr.device)
            if notNil(gr.request_compute)
                sw = getWindowGraphical(gr)

                sw !== nothing && isOn(sw.displayed) && ComputeGraphical(gr)
            end
            displayedGraphicalDevice(gr.device, gr, val)
        end

        isOff(val) && @assign gr displayed val
    end

    return SUCCEED
end

# PORT: graphical.c getIsDisplayedGraphical
@pce function getIsDisplayedGraphical(
    gr::Graphical, dev::Device
)::Union{Nothing, BoolObj}
    while true
        isOn(gr.displayed) && gr.device == dev && return ON

        isOff(gr.displayed) && return OFF

        gr = Graphical(gr.device)
        notNil(gr) || break
    end

    return isDefault(dev) ? ON : OFF
end

# PORT: graphical.c initialiseDeviceGraphical
"""
    initialiseDeviceGraphical(obj, x, y, w, h)

Initialise the device on which the graphical is displayed. This function is called before ->drawSelf and sets the device for
the primitive drawing functions and returns the absolute area to be able to draw the graphical.
"""
@pce function initialiseDeviceGraphical(
    obj::PceAny, x::Ref{Int}, y::Ref{Int}, w::Ref{Int}, h::Ref{Int}
)::status
    gr = Graphical(obj)

    x[] = valInt(gr.area.x)
    y[] = valInt(gr.area.y)
    w[] = valInt(gr.area.w)
    h[] = valInt(gr.area.h)

    return SUCCEED
end

# PORT: graphical.c offsetDeviceGraphical
"Computes the offset caused by intermediate devices to the windows coordinate system."
@pce function offsetDeviceGraphical(obj::PceAny, x::Ref{Int}, y::Ref{Int})::status
    gr = Graphical(obj)
    dev = gr.device

    x[] = 0
    y[] = 0

    while notNil(dev) && !instanceOfObject(dev, GD.ClassWindow)
        p = dev.offset
        x[] += valInt(p.x)
        y[] += valInt(p.y)

        dev = dev.device
    end

    return SUCCEED
end

# PORT: graphical.c getAbsoluteAreaGraphical
"Compute the area of a graphical in the coordinate system of the real drawing device (the picture)."
@pce function getAbsoluteAreaGraphical(gr::Graphical, device::Device)::Union{Nothing, Area}
    (gr.device == device || isNil(gr.device)) && return gr.area

    if deviceChainHasTransform(gr)
        # Project gr->area's rectangle through ancestor figure->transforms up to `device` (or window). The result is an
        # AABB whose width and height may differ from gr->area->{w,h} when rotation or non-uniform scale is in play.
        target = Ref{Device}(device)
        ox, oy, ow, oh = Ref(0), Ref(0), Ref(0), Ref(0)
        graphicalToDeviceAreaAABB(
            gr, target, 0, 0, valInt(gr.area.w), valInt(gr.area.h), ox, oy, ow, oh
        ) && return answerObject(
            GD.ClassArea, toInt(ox[]), toInt(oy[]), toInt(ow[]), toInt(oh[])
        )
    end

    dev = gr.device
    x = valInt(gr.area.x)
    y = valInt(gr.area.y)

    while notNil(dev) && !instanceOfObject(dev, GD.ClassWindow) && dev != device
        x += valInt(dev.offset.x)
        y += valInt(dev.offset.y)

        dev = dev.device
    end

    return answerObject(GD.ClassArea, toInt(x), toInt(y), gr.area.w, gr.area.h)
end

# PORT: graphical.c getRootGraphical
@pce function getRootGraphical(gr::Graphical)::Union{Nothing, Graphical}
    while true
        isNil(gr.device) && return gr
        gr = Graphical(gr.device)
    end
end

# PORT: graphical.c getWindowGraphical
@pce function getWindowGraphical(gr::Graphical)::Union{Nothing, PceWindow}
    while notNil(gr) && !instanceOfObject(gr, GD.ClassWindow)
        gr = Graphical(gr.device)
    end

    notNil(gr) && return PceWindow(gr)

    return nothing
end

# PORT: graphical.c hasInputFocusGraphical
"True if keys typed now go to `gr`: it has the keyboard focus of a window that has the input focus."
@pce function hasInputFocusGraphical(gr::Graphical)::Bool
    sw = getWindowGraphical(gr)

    return sw !== nothing && sw.keyboard_focus == gr && isOn(sw.input_focus)
end

# PORT: graphical.c getFrameGraphical
@pce function getFrameGraphical(gr::Graphical)::Union{Nothing, FrameObj}
    root = getRootGraphical(gr)

    if instanceOfObject(root, GD.ClassWindow)
        sw = PceWindow(root)

        notNil(sw.frame) && return sw.frame
    end

    return nothing
end

# PORT: graphical.c getDisplayGraphical
@pce function getDisplayGraphical(gr::Graphical)::Union{Nothing, DisplayObj}
    fr = getFrameGraphical(gr)

    fr !== nothing && return fr.display

    return nothing
end

# PORT: graphical.c getApplicationGraphical
@pce function getApplicationGraphical(gr::Graphical)::Union{Nothing, Application}
    fr = getFrameGraphical(gr)

    fr !== nothing && notNil(fr.application) && return fr.application

    return nothing
end

# PORT: graphical.c getCommonDeviceGraphical
@pce function getCommonDeviceGraphical(
    gr1::Graphical, gr2::Graphical
)::Union{Nothing, Device}
    dev1 = gr1.device
    dev2 = gr2.device

    if dev1 == dev2                       # very common case
        notNil(dev1) && return dev1
        return nothing
    end
    # Get the same level
    isNil(dev2) && return nothing
    while notNil(dev1) && valInt(dev1.level) > valInt(dev2.level)
        dev1 = dev1.device
    end

    isNil(dev1) && return nothing
    while notNil(dev2) && valInt(dev2.level) > valInt(dev1.level)
        dev2 = dev2.device
    end

    # Walk along both branches
    while notNil(dev1) && notNil(dev2)
        dev1 == dev2 && return dev1

        dev1 = dev1.device
        dev2 = dev2.device
    end

    return nothing
end

# ── changes ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c get_extension_margin_graphical
"""
    get_extension_margin_graphical(gr)

How far a graphical may paint outside its <-area: a drop shadow (class shadow) of a box, ellipse or figure, and the focus
and other decorations of text and dialog items.
"""
@pce function get_extension_margin_graphical(gr::Graphical)::Int
    if instanceOfObject(gr, GD.ClassText) || instanceOfObject(gr, GD.ClassDialogItem)
        m = 5

        if instanceOfObject(gr, GD.ClassButton)
            b = Button(gr)

            b.look == NAME_xpce && (m = GTK_BUTTON_MARGIN + 1)
        end

        return m
    end

    val::PceAny = nothing
    if instanceOfObject(gr, GD.ClassBox)
        val = Box(gr).shadow
    elseif instanceOfObject(gr, GD.ClassEllipse)
        val = EllipseObj(gr).shadow
    elseif instanceOfObject(gr, GD.ClassCircle)
        val = Circle(gr).shadow
    elseif instanceOfObject(gr, GD.ClassFigure)
        val = Figure(gr).shadow
    end

    if val !== nothing
        s = toShadow(val)
        s !== nothing && return extentShadow(s)
    end

    return 0
end

# PORT: graphical.c changedAreaGraphical
@pce function changedAreaGraphical(
    obj::PceAny, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    gr = Graphical(obj)

    if notNil(gr.device) && isOn(gr.displayed)
        offx = 0                          # Offset to the window
        offy = 0

        requestComputeDevice(gr.device, DEFAULT)
        updateConnectionsGraphical(gr, gr.device.level)
        notNil(gr.layout_interface) && changedAreaLayoutInterface(gr.layout_interface)

        d = gr.device
        while notNil(d)
            isOff(d.displayed) && break

            offx += valInt(d.offset.x)
            offy += valInt(d.offset.y)

            if instanceOfObject(d, GD.ClassWindow)
                sw = PceWindow(d)
                a = gr.area

                createdWindow(sw) || break

                ix, iy, iw, ih = NormaliseArea(valInt(x), valInt(y), valInt(w), valInt(h))
                ax, ay, aw, ah = NormaliseArea(
                    valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h)
                )

                if hasTransformInDeviceChain(gr.device)
                    # Project both the old (passed-in) and new (current) area rects through the ancestor
                    # figure->transforms.
                    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
                    deviceLocalAreaToWindowAABB(gr.device, ix, iy, iw, ih, rx, ry, rw, rh)
                    ox, oy, ow, oh = rx[], ry[], rw[], rh[]
                    deviceLocalAreaToWindowAABB(gr.device, ax, ay, aw, ah, rx, ry, rw, rh)
                    cx, cy, cw, ch = rx[], ry[], rw[], rh[]
                else
                    ox, oy, ow, oh = ix + offx, iy + offy, iw, ih
                    cx, cy, cw, ch = ax + offx, ay + offy, aw, ah
                end

                # HACKS ...
                m = get_extension_margin_graphical(gr)
                if m != 0
                    m2 = m * 2

                    ox -= m
                    oy -= m
                    ow += m2
                    oh += m2
                    cx -= m
                    cy -= m
                    cw += m2
                    ch += m2
                end
                # end hacks!

                ox -= 1
                oy -= 1
                ow += 2
                oh += 2
                cx -= 1
                cy -= 1
                cw += 2
                ch += 2

                # A graphical of the fixed layer is placed in the coordinates of what is on screen, while damage is
                # recorded in those of what is being shown. See <-fixed_graphicals in win/window.jl.
                if notNil(sw.fixed_graphicals) && memberChain(sw.fixed_graphicals, gr)
                    sox = valInt(sw.scroll_offset.x)
                    soy = valInt(sw.scroll_offset.y)

                    ox -= sox
                    oy -= soy
                    cx -= sox
                    cy -= soy
                end

                changed_window(sw, ox, oy, ow, oh, true)
                changed_window(sw, cx, cy, cw, ch, offFlag(gr, F_SOLID))

                addChain(GD.ChangedWindows, sw)
                break                     # A window stops propagation
            end
            d = d.device
        end
    end

    onFlag(gr, F_CONSTRAINT) && return updateConstraintsObject(gr)

    return SUCCEED
end

# PORT: graphical.c changedImageGraphical
@pce function changedImageGraphical(
    obj::PceAny, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    gr = Graphical(obj)
    ox = 0                                # Offset to the window
    oy = 0

    if instanceOfObject(obj, GD.ClassWindow)
        d = Device(obj)
    elseif !isOn(gr.displayed)
        return SUCCEED
    else
        d = gr.device
    end

    while notNil(d)
        isOff(d.displayed) && return SUCCEED
        ox += valInt(d.offset.x)
        oy += valInt(d.offset.y)

        if instanceOfObject(d, GD.ClassWindow)
            sw = PceWindow(d)

            createdWindow(sw) || return SUCCEED

            isDefault(x) && (x = ZERO)
            isDefault(y) && (y = ZERO)
            isDefault(w) && (w = gr.area.w)
            isDefault(h) && (h = gr.area.h)

            cx, cy, cw, ch = NormaliseArea(
                valInt(x) + valInt(gr.area.x), valInt(y) + valInt(gr.area.y), valInt(w),
                valInt(h)
            )
            if !instanceOfObject(obj, GD.ClassWindow) &&
                hasTransformInDeviceChain(gr.device)
                # Map the rect (in gr's local coord) through ancestor figure->transforms to a window-coord AABB.
                rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
                deviceLocalAreaToWindowAABB(gr.device, cx, cy, cw, ch, rx, ry, rw, rh)
                cx, cy, cw, ch = rx[], ry[], rw[], rh[]
            else
                cx += ox
                cy += oy
            end

            # As in changedAreaGraphical(): the fixed layer is placed in the coordinates of what is on screen.
            if sw != obj && notNil(sw.fixed_graphicals) &&
                memberChain(sw.fixed_graphicals, gr)
                cx -= valInt(sw.scroll_offset.x)
                cy -= valInt(sw.scroll_offset.y)
            end

            # Antialiased strokes and non-integer coords can paint just outside the integer bounding box.
            cx -= 1
            cy -= 1
            cw += 2
            ch += 2

            m = get_extension_margin_graphical(gr)
            if m != 0                     # it paints outside its area
                cx -= m
                cy -= m
                cw += 2 * m
                ch += 2 * m
            end

            @DEBUG NAME_changesData Cprintf(
                "Change of %s --> %d %d %d %d%s\n",
                pp(obj), cx, cy, cw, ch, offFlag(gr, F_SOLID) ? " clear" : " no clear"
            )

            changed_window(sw, cx, cy, cw, ch, offFlag(gr, F_SOLID))

            addChain(GD.ChangedWindows, sw)
            break
        end
        d = d.device
    end

    return SUCCEED
end

# PORT: graphical.c changedEntireImageGraphical
@pce function changedEntireImageGraphical(obj::PceAny)::status
    gr = Graphical(obj)

    return changedImageGraphical(gr, ZERO, ZERO, gr.area.w, gr.area.h)
end

# PORT: graphical.c redrawGraphical
@pce function redrawGraphical(gr::Graphical, a::Area)::status
    isDefault(a) && return changedEntireImageGraphical(gr)

    return changedImageGraphical(gr, a.x, a.y, a.w, a.h)
end

# ── computing ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c requestComputeGraphical
@pce function requestComputeGraphical(obj::PceAny, val::PceAny)::status
    gr = Graphical(obj)

    (
        isFreeingObj(gr) ||               # not needed
        (notNil(gr.request_compute) && isDefault(val)) ||
        gr.request_compute == val
    ) && return SUCCEED

    if isDefault(val)
        val = ON
    elseif isNil(val)
        @assign gr request_compute val
        return SUCCEED
    end

    notNil(gr.request_compute) && gr.request_compute != val && ComputeGraphical(gr)
    @assign gr request_compute val

    if instanceOfObject(gr, GD.ClassWindow) && isOn(gr.displayed)
        if !memberChain(GD.ChangedWindows, gr)
            @DEBUG NAME_window Cprintf("Adding %s to ChangedWindows\n", pp(gr))
            prependChain(GD.ChangedWindows, gr)
        end
    elseif notNil(gr.device)
        appendChain(gr.device.recompute, gr)
        requestComputeGraphical(gr.device, DEFAULT)
    end

    return SUCCEED
end

# PORT: graphical.c ComputeGraphical
@pce function ComputeGraphical(obj::PceAny)::status
    gr = Graphical(obj)

    if notNil(gr.request_compute) && !isFreeingObj(gr)
        qadSendv(gr, NAME_compute, 0, PceAny[])

        @assign gr request_compute NIL
    end

    return SUCCEED
end

# PORT: graphical.c computeGraphical
@pce function computeGraphical(gr::Graphical)::status
    @assign gr request_compute NIL

    return SUCCEED
end

# ── repaint ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c selection_bubble
@pce function selection_bubble(
    x::Int, y::Int, w::Int, h::Int, wx::Int, wy::Int
)::Nothing
    bw = minPCE(5, w)
    bh = minPCE(5, h)
    bx = x + div((w - bw) * wx, 2)
    by = y + div((h - bh) * wy, 2)

    r_fill(bx, by, bw, bh, NAME_foreground)
end

# PORT: graphical.c drawGraphical
@pce function drawGraphical(gr::Graphical, offset::Point, area::Area)::status
    ox = 0
    oy = 0

    if notDefault(offset)
        ox = valInt(offset.x)
        oy = valInt(offset.y)
    end

    if isDefault(area)
        if S_graphical.large_area === nothing
            S_graphical.large_area = globalObject(
                NIL, GD.ClassArea,
                toInt(div(PCE_MIN_INT, 2)), toInt(div(PCE_MIN_INT, 2)),
                toInt(PCE_MAX_INT), toInt(PCE_MAX_INT)
            )
        end

        area = Area(S_graphical.large_area)
    end

    r_offset(ox, oy)
    RedrawArea(gr, area)
    r_offset(-ox, -oy)

    return SUCCEED
end

# PORT: graphical.c InitAreaA as InitAreaA_graphical
@inline InitAreaA_graphical(a::Area)::NTuple{4, Int} =
    (valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h))
# PORT: graphical.c InitAreaB as InitAreaB_graphical
@inline InitAreaB_graphical(b::Area)::NTuple{4, Int} =
    (valInt(b.x), valInt(b.y), valInt(b.w), valInt(b.h))

# PORT: graphical.c overlapExtendedAreaGraphical
@pce function overlapExtendedAreaGraphical(gr::Graphical, b::Area)::status
    ax, ay, aw, ah = NormaliseArea(InitAreaA_graphical(gr.area)...)
    bx, by, bw, bh = InitAreaB_graphical(b)       # b is normalised

    m = get_extension_margin_graphical(gr)
    if m != 0
        m2 = 2 * m

        ax -= m
        ay -= m
        aw += m2
        ah += m2
    end
    (by > ay + ah || by + bh < ay || bx > ax + aw || bx + bw < ax) && return FAIL

    return SUCCEED
end

# PORT: graphical.c RedrawArea
@pce function RedrawArea(obj::PceAny, area::Area)::status
    gr = Graphical(obj)
    ofg::PceAny = nothing
    fix = 0
    clearbg = 0
    ctx = colour_context(nothing, nothing, 0)

    ComputeGraphical(obj)                 # should not be necessary

    (
        gr.area == area ||                # image->draw_in and friends
        (isOn(gr.displayed) && overlapExtendedAreaGraphical(gr, area))
    ) || return SUCCEED

    inactive_colour = if isOff(gr.active)
        getClassVariableValueObject(gr, NAME_inactiveColour)
    else
        nothing
    end
    if inactive_colour !== nothing && notNil(inactive_colour)
        fix += 1
        r_fix_colours(inactive_colour, DEFAULT, ctx)
    elseif isOn(gr.selected)
        sw = getWindowGraphical(gr)

        if sw !== nothing
            feedback = sw.selection_feedback

            if instanceOfObject(feedback, GD.ClassColour)
                fix += 1
                r_fix_colours(feedback, DEFAULT, ctx)
            elseif feedback == NAME_colour
                c1 = getClassVariableValueObject(obj, NAME_selectedForeground)
                c2 = getClassVariableValueObject(obj, NAME_selectedBackground)

                fix += 1
                clearbg += 1
                r_fix_colours(c1, c2, ctx)
            end
        end
    end

    if fix == 0 && notDefault(gr.colour)
        ofg = r_default_colour(gr.colour)
    end

    # <-opacity fades what a graphical paints into the surface it shares with the graphicals around it. A window paints
    # nothing there: it has a surface of its own that the frame composites, so fading a window (how a frame shows which of
    # its panes has the focus, see library(pane_frame)) happens where that compositing does, in ws_draw_window(). Nothing
    # is pushed while <-opacity is 1.0, so the ordinary case pays nothing.

    op = valNum(gr.opacity)
    blend::Name = NAME_normal
    if instanceOfObject(gr, GD.ClassFigure) && notNil(Figure(gr).blend)
        blend = Figure(gr).blend
    end
    use_group =
        (op < 1.0 || blend != NAME_normal) && !instanceOfObject(gr, GD.ClassWindow)

    use_group && r_push_group()

    if instanceOfObject(gr, GD.ClassWindow)       # Must be quicker
        win = PceWindow(gr)

        createdWindow(win) || updatePositionWindow(win)

        rval = RedrawAreaGraphical(win, area)
    else
        if clearbg != 0
            x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

            initialiseDeviceGraphical(obj, x, y, w, h)
            r_clear(x[], y[], w[], h[])
        end

        clip_depth = d_clip_depth()

        rval = qadSendv(gr, NAME_RedrawArea, 1, PceAny[area])
        d_clip_restore(clip_depth)        # ->clip without ->unclip
    end

    use_group && r_pop_group_blend(op, blend)

    if fix != 0
        r_unfix_colours(ctx)
    elseif ofg !== nothing
        r_default_colour(ofg)
    end

    return rval
end

# PORT: graphical.c paintSelectedGraphical
@pce function paintSelectedGraphical(gr::Graphical)::status
    sw = getWindowGraphical(gr)

    sw !== nothing || return FAIL
    feedback = sw.selection_feedback

    if notNil(feedback)
        rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)

        initialiseDeviceGraphical(gr, rx, ry, rw, rh)
        x, y, w, h = rx[], ry[], rw[], rh[]

        if feedback == NAME_invert
            r_complement(x, y, w, h)
        elseif feedback == NAME_handles
            which = getClassVariableValueObject(gr, NAME_selectionHandles)

            if which == NAME_corners
                selection_bubble(x, y, w, h, 0, 0)
                selection_bubble(x, y, w, h, 0, 2)
                selection_bubble(x, y, w, h, 2, 0)
                selection_bubble(x, y, w, h, 2, 2)
            elseif which == NAME_sides
                selection_bubble(x, y, w, h, 0, 1)
                selection_bubble(x, y, w, h, 1, 0)
                selection_bubble(x, y, w, h, 1, 2)
                selection_bubble(x, y, w, h, 2, 1)
            elseif which == NAME_line
                paintSelectedLine(gr)
            elseif which == NAME_cornersAndSides
                selection_bubble(x, y, w, h, 0, 0)
                selection_bubble(x, y, w, h, 0, 2)
                selection_bubble(x, y, w, h, 2, 0)
                selection_bubble(x, y, w, h, 2, 2)
                selection_bubble(x, y, w, h, 0, 1)
                selection_bubble(x, y, w, h, 1, 0)
                selection_bubble(x, y, w, h, 1, 2)
                selection_bubble(x, y, w, h, 2, 1)
            end
        elseif instanceOfObject(feedback, GD.ClassElevation)
            r_3d_box(x, y, w, h, 0, feedback, true)
        end
    end

    return SUCCEED
end

# PORT: graphical.c RedrawAreaGraphical
@pce function RedrawAreaGraphical(obj::PceAny, area::Area)::status
    gr = Graphical(obj)

    if isOn(gr.inverted)
        x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

        initialiseDeviceGraphical(gr, x, y, w, h)
        r_complement(x[], y[], w[], h[])
    end

    isOn(gr.selected) && qadSendv(gr, NAME_paintSelected, 0, PceAny[])

    return SUCCEED
end

# ── hide/expose ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c hideGraphical
@pce function hideGraphical(obj1::PceAny, obj2::PceAny)::status
    gr1 = Graphical(obj1)
    gr2 = Graphical(obj2)

    if notNil(gr1.device) && (isDefault(gr2) || gr2.device == gr1.device)
        hideDevice(gr1.device, gr1, gr2)
        updateHideExposeConnectionsGraphical(gr1)
    end

    return SUCCEED
end

# PORT: graphical.c exposeGraphical
@pce function exposeGraphical(obj1::PceAny, obj2::PceAny)::status
    gr1 = Graphical(obj1)
    gr2 = Graphical(obj2)

    if notNil(gr1.device) && (isDefault(gr2) || gr2.device == gr1.device)
        exposeDevice(gr1.device, gr1, gr2)
        updateHideExposeConnectionsGraphical(gr1)
    end

    return SUCCEED
end

# PORT: graphical.c swapGraphical
@pce function swapGraphical(obj1::PceAny, obj2::PceAny)::status
    gr1 = Graphical(obj1)
    gr2 = Graphical(obj2)

    gr1.device == gr2.device &&
        notNil(gr1.device) &&
        swapGraphicalsDevice(gr1.device, gr1, gr2)

    return SUCCEED
end

# ── geometry management ────────────────────────────────────────────────────────────────────────────────────

# The user accessible geometry management method (->x, ->size, etc.) are defined on the super-class graphical. All
# subclasses use these methods. All these methods are translated into Graphical ->set: [x], [y], [w], [h]. Most of these translations
# are done using hard-coded functions calls.
#
# To allow for sub-classes of graphical to specialise geometry management, Graphical ->set invokes ->geometry: [x], [y],
# [w], [h].

# PORT: graphical.c Changed as Changed_graphical
@inline Changed_graphical(old::PceAny, a::PceAny)::Bool = old != a && notDefault(a)

# PORT: graphical.c setGraphical
@pce function setGraphical(
    obj::PceAny, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    gr = Graphical(obj)
    a = gr.area

    if Changed_graphical(a.x, x) ||
        Changed_graphical(a.y, y) ||
        Changed_graphical(a.w, w) ||
        Changed_graphical(a.h, h)
        return qadSendv(gr, NAME_requestGeometry, 4, PceAny[x, y, w, h])
    end
    return SUCCEED
end

# PORT: graphical.c doSetGraphical
@pce function doSetGraphical(
    obj::PceAny, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    gr = Graphical(obj)
    a = gr.area

    if Changed_graphical(a.x, x) ||
        Changed_graphical(a.y, y) ||
        Changed_graphical(a.w, w) ||
        Changed_graphical(a.h, h)
        return qadSendv(gr, NAME_geometry, 4, PceAny[x, y, w, h])
    end
    return SUCCEED
end

# PORT: graphical.c requestGeometryGraphical
@pce function requestGeometryGraphical(
    gr::PceAny, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    return qadSendv(gr, NAME_geometry, 4, PceAny[x, y, w, h])
end

# PORT: graphical.c geometryGraphical
@pce function geometryGraphical(
    obj::PceAny, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    gr = Graphical(obj)

    @CHANGING_GRAPHICAL gr setArea(gr.area, x, y, w, h)

    return SUCCEED
end

# PORT: graphical.c areaGraphical
@pce function areaGraphical(gr::Graphical, area::Area)::status
    return setGraphical(gr, area.x, area.y, area.w, area.h)
end

# PORT: graphical.c xGraphical
@pce function xGraphical(gr::Graphical, x::PceInt)::status
    return setGraphical(gr, x, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: graphical.c yGraphical
@pce function yGraphical(gr::Graphical, y::PceInt)::status
    return setGraphical(gr, DEFAULT, y, DEFAULT, DEFAULT)
end

# PORT: graphical.c widthGraphical
@pce function widthGraphical(gr::Graphical, w::PceInt)::status
    return setGraphical(gr, DEFAULT, DEFAULT, w, DEFAULT)
end

# PORT: graphical.c heightGraphical
@pce function heightGraphical(gr::Graphical, h::PceInt)::status
    return setGraphical(gr, DEFAULT, DEFAULT, DEFAULT, h)
end

# PORT: graphical.c positionGraphical
@pce function positionGraphical(gr::Graphical, pos::Point)::status
    return setGraphical(gr, pos.x, pos.y, DEFAULT, DEFAULT)
end

# PORT: graphical.c sizeGraphical
@pce function sizeGraphical(gr::Graphical, size::Size)::status
    return setGraphical(gr, DEFAULT, DEFAULT, size.w, size.h)
end

# PORT: graphical.c setCornerGraphical
@pce function setCornerGraphical(gr::Graphical, x::PceInt, y::PceInt)::status
    isDefault(x) && (x = add(gr.area.x, gr.area.w))
    isDefault(y) && (y = add(gr.area.y, gr.area.h))

    return setGraphical(gr, DEFAULT, DEFAULT, sub(x, gr.area.x), sub(y, gr.area.y))
end

# PORT: graphical.c cornerGraphical
@pce function cornerGraphical(gr::Graphical, pos::Point)::status
    return setCornerGraphical(gr, pos.x, pos.y)
end

# PORT: graphical.c cornerXGraphical
@pce function cornerXGraphical(gr::Graphical, x::PceInt)::status
    return setCornerGraphical(gr, x, DEFAULT)
end

# PORT: graphical.c cornerYGraphical
@pce function cornerYGraphical(gr::Graphical, y::PceInt)::status
    return setCornerGraphical(gr, DEFAULT, y)
end

# PORT: graphical.c centerGraphical
@pce function centerGraphical(gr::Graphical, pos::Point)::status
    ComputeGraphical(gr)
    return setGraphical(
        gr, dif(pos.x, gr.area.w), dif(pos.y, gr.area.h), DEFAULT, DEFAULT
    )
end

# PORT: graphical.c centerXGraphical
@pce function centerXGraphical(gr::Graphical, c::PceInt)::status
    ComputeGraphical(gr)
    return setGraphical(gr, dif(c, gr.area.w), DEFAULT, DEFAULT, DEFAULT)
end

# PORT: graphical.c centerYGraphical
@pce function centerYGraphical(gr::Graphical, c::PceInt)::status
    ComputeGraphical(gr)
    return setGraphical(gr, DEFAULT, dif(c, gr.area.h), DEFAULT, DEFAULT)
end

# PORT: graphical.c relativeMoveGraphical
@pce function relativeMoveGraphical(gr::Graphical, pos::Point)::status
    ComputeGraphical(gr)
    return setGraphical(
        gr, add(gr.area.x, pos.x), add(gr.area.y, pos.y), DEFAULT, DEFAULT
    )
end

# PORT: graphical.c rotateGraphical
"Highly dubious. What about lines and bitmaps? Should the result always be normalised?"
@pce function rotateGraphical(gr::Graphical, degrees::PceInt)::status
    d = valInt(degrees)
    d % 90 != 0 && return errorPce(gr, NAME_rotate90)
    d %= 360

    if d == 90 || d == 270
        pos = getCenterGraphical(gr)
        size = getSizeGraphical(gr)
        @CHANGING_GRAPHICAL gr begin
            widthGraphical(gr, size.h)
            heightGraphical(gr, size.w)
            centerGraphical(gr, pos)
        end
    end

    return SUCCEED
end

# ── resizing ─────────────────────────────────────────────────────────────────────────────────────────────

# C's `float`s are held in Float64 and rounded to single precision where C stores or multiplies them.

# PORT: graphical.c init_resize_graphical
@pce function init_resize_graphical(
    obj::PceAny, xfactor::Num, yfactor::Num, origin::Point,
    xf::Ref{Float64}, yf::Ref{Float64}, ox::Ref{Int}, oy::Ref{Int}
)::status
    xf[] = Float32(valNum(xfactor))
    yf[] = isDefault(yfactor) ? xf[] : Float32(valNum(yfactor))

    if notDefault(origin)
        ox[] = valInt(origin.x)
        oy[] = valInt(origin.y)
    end

    return SUCCEED
end

# PORT: graphical.c resizeGraphical
@pce function resizeGraphical(
    gr::Graphical, xfactor::Num, yfactor::Num, origin::Point
)::status
    rxf, ryf = Ref(0.0), Ref(0.0)
    rox = Ref(valInt(gr.area.x))
    roy = Ref(valInt(gr.area.y))

    init_resize_graphical(gr, xfactor, yfactor, origin, rxf, ryf, rox, roy)
    rxf[] == 1.0 && ryf[] == 1.0 && return SUCCEED
    xf, yf = Float32(rxf[]), Float32(ryf[])
    ox, oy = rox[], roy[]

    nx = ox + rfloat(Float32(valInt(gr.area.x) - ox) * xf)
    ny = oy + rfloat(Float32(valInt(gr.area.y) - oy) * yf)
    nw = rfloat(Float32(valInt(gr.area.w)) * xf)
    nh = rfloat(Float32(valInt(gr.area.h)) * yf)

    return qadSendv(
        gr, NAME_doSet, 4, PceAny[toInt(nx), toInt(ny), toInt(nw), toInt(nh)]
    )
end

# ── normalisation ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c normaliseGraphical
@pce function normaliseGraphical(gr::Graphical)::status
    return orientationGraphical(gr, NAME_northWest)
end

# PORT: graphical.c orientationGraphical
@pce function orientationGraphical(gr::Graphical, orientation::Name)::status
    (
        instanceOfObject(gr, GD.ClassBox) ||
        instanceOfObject(gr, GD.ClassCircle) ||
        instanceOfObject(gr, GD.ClassEllipse)
    ) && orientationArea(gr.area, orientation)

    return SUCCEED
end

# PORT: graphical.c getOrientationGraphical
@pce function getOrientationGraphical(gr::Graphical)::Union{Nothing, Name}
    return getOrientationArea(gr.area)
end

# ── get area attributes ─────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c getAreaGraphical
@pce function getAreaGraphical(gr::Graphical)::Union{Nothing, Area}
    ComputeGraphical(gr)
    return gr.area
end

# PORT: graphical.c getXGraphical
@pce function getXGraphical(gr::Graphical)::PceInt
    return getAreaGraphical(gr).x
end

# PORT: graphical.c getYGraphical
@pce function getYGraphical(gr::Graphical)::PceInt
    return getAreaGraphical(gr).y
end

# PORT: graphical.c getCornerXGraphical
@pce function getCornerXGraphical(gr::Graphical)::PceInt
    return add(getAreaGraphical(gr).x, getAreaGraphical(gr).w)
end

# PORT: graphical.c getCornerYGraphical
@pce function getCornerYGraphical(gr::Graphical)::PceInt
    return add(getAreaGraphical(gr).y, getAreaGraphical(gr).h)
end

# PORT: graphical.c getWidthGraphical
@pce function getWidthGraphical(gr::Graphical)::PceInt
    return getAreaGraphical(gr).w
end

# PORT: graphical.c getHeightGraphical
@pce function getHeightGraphical(gr::Graphical)::PceInt
    return getAreaGraphical(gr).h
end

# PORT: graphical.c getLeftSideGraphical
@pce function getLeftSideGraphical(gr::Graphical)::PceInt
    a = getAreaGraphical(gr)

    return valInt(a.w) >= 0 ? a.x : add(a.x, a.w)
end

# PORT: graphical.c getRightSideGraphical
@pce function getRightSideGraphical(gr::Graphical)::PceInt
    a = getAreaGraphical(gr)

    return valInt(a.w) >= 0 ? add(a.x, a.w) : a.x
end

# PORT: graphical.c getTopSideGraphical
@pce function getTopSideGraphical(gr::Graphical)::PceInt
    a = getAreaGraphical(gr)

    return valInt(a.h) >= 0 ? a.y : add(a.y, a.h)
end

# PORT: graphical.c getBottomSideGraphical
@pce function getBottomSideGraphical(gr::Graphical)::PceInt
    a = getAreaGraphical(gr)

    return valInt(a.h) >= 0 ? add(a.y, a.h) : a.y
end

# PORT: graphical.c rightSideGraphical
@pce function rightSideGraphical(gr::Graphical, right::PceInt)::status
    cl = getLeftSideGraphical(gr)

    return qadSendv(
        gr, NAME_doSet, 4, PceAny[DEFAULT, DEFAULT, sub(right, cl), DEFAULT]
    )
end

# PORT: graphical.c leftSideGraphical
@pce function leftSideGraphical(gr::Graphical, left::PceInt)::status
    cr = getRightSideGraphical(gr)

    return qadSendv(
        gr, NAME_doSet, 4, PceAny[DEFAULT, DEFAULT, sub(cr, left), DEFAULT]
    )
end

# PORT: graphical.c bottomSideGraphical
@pce function bottomSideGraphical(gr::Graphical, bottom::PceInt)::status
    ct = getTopSideGraphical(gr)

    return qadSendv(
        gr, NAME_doSet, 4, PceAny[DEFAULT, DEFAULT, DEFAULT, sub(bottom, ct)]
    )
end

# PORT: graphical.c topSideGraphical
@pce function topSideGraphical(gr::Graphical, top::PceInt)::status
    cb = getBottomSideGraphical(gr)

    return qadSendv(
        gr, NAME_doSet, 4, PceAny[DEFAULT, DEFAULT, DEFAULT, sub(cb, top)]
    )
end

# PORT: graphical.c getPositionGraphical
@pce function getPositionGraphical(gr::Graphical)::Union{Nothing, Point}
    return answerObject(GD.ClassPoint, getAreaGraphical(gr).x, getAreaGraphical(gr).y)
end

# PORT: graphical.c get_absolute_xy_graphical
@pce function get_absolute_xy_graphical(
    gr::Graphical, dev::Ref{Device}, X::Ref{PceInt}, Y::Ref{PceInt}
)::status
    @DEBUG NAME_absolutePosition Cprintf(
        "get_absolutePosition(%s, %s) ... ", pp(gr), pp(dev[])
    )

    ComputeGraphical(gr)

    if deviceChainHasTransform(gr)
        # Map gr's origin (lx=0, ly=0 in gr-local) through ancestor figure->transforms.
        ox, oy = Ref(0.0), Ref(0.0)
        if !graphicalToDeviceCoord(gr, dev, 0.0, 0.0, ox, oy)
            @DEBUG NAME_absolutePosition Cprintf("failed\n")
            return FAIL
        end
        X[] = toInt(unsafe_trunc(Int, floor(ox[] + 0.5)))
        Y[] = toInt(unsafe_trunc(Int, floor(oy[] + 0.5)))
        @DEBUG NAME_absolutePosition Cprintf("X=%s; Y=%s\n", pp(X[]), pp(Y[]))
        return SUCCEED
    end

    x = valInt(gr.area.x)
    y = valInt(gr.area.y)

    while !instanceOfObject(gr.device, GD.ClassWindow) &&
          !isNil(gr.device) &&
          gr.device != dev[]
        offset = gr.device.offset

        x += valInt(offset.x)
        y += valInt(offset.y)
        gr = Graphical(gr.device)
    end

    if notDefault(dev[]) && gr.device != dev[]
        @DEBUG NAME_absolutePosition Cprintf("failed\n")
        return FAIL
    end

    dev[] = gr.device
    X[] = toInt(x)
    Y[] = toInt(y)

    @DEBUG NAME_absolutePosition Cprintf("X=%s; Y=%s\n", pp(X[]), pp(Y[]))

    return SUCCEED
end

# PORT: graphical.c getAbsoluteXGraphical
@pce function getAbsoluteXGraphical(gr::PceAny, dev::Device)::PceInt
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    get_absolute_xy_graphical(gr, Ref{Device}(dev), x, y) || return nothing

    return x[]
end

# PORT: graphical.c getAbsoluteYGraphical
@pce function getAbsoluteYGraphical(gr::PceAny, dev::Device)::PceInt
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    get_absolute_xy_graphical(gr, Ref{Device}(dev), x, y) || return nothing

    return y[]
end

# PORT: graphical.c getAbsolutePositionGraphical
@pce function getAbsolutePositionGraphical(
    gr::Graphical, dev::Device
)::Union{Nothing, Point}
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    get_absolute_xy_graphical(gr, Ref{Device}(dev), x, y) || return nothing

    return answerObject(GD.ClassPoint, x[], y[])
end

# PORT: graphical.c getFramePositionPointGraphical
# SYNC 11.0.4: d303d8666
"""
The position on the frame of the point `pos`, relative to the area of `gr` (see getAreaPositionEvent()). Unlike
getFramePositionGraphical() plus `pos`, this follows the transformations of the figures `gr` is in, such that, e.g., a popup on a
zoomed graphical opens at the pointer.
"""
@pce function getFramePositionPointGraphical(
    gr::Graphical, pos::Point
)::Union{Nothing, Point}
    if !instanceOfObject(gr, GD.ClassWindow) && deviceChainHasTransform(gr)
        w = getWindowGraphical(gr)
        wx, wy = Ref(0.0), Ref(0.0)

        if w !== nothing &&
            graphicalToWindowCoord(
            gr, Float64(valInt(pos.x)), Float64(valInt(pos.y)), wx, wy
        )
            rox, roy = Ref(0), Ref(0)
            fr = getFrameWindow(w, OFF)

            offset_window(w, rox, roy)        # scroll offset
            ox, oy = rox[], roy[]
            if fr !== nothing
                fox, foy = Ref(0.0f0), Ref(0.0f0)
                ws_window_frame_position(w, fr, fox, foy)
                ox = unsafe_trunc(Int, ox + fox[])        # C: int += float
                oy = unsafe_trunc(Int, oy + foy[])
            end
            return answerObject(
                GD.ClassPoint, toInt(floor(Int, wx[] + ox + 0.5)),
                toInt(floor(Int, wy[] + oy + 0.5))
            )
        end
    end

    offset = getFramePositionGraphical(gr)
    offset === nothing && return nothing
    plusPoint(offset, pos)
    return offset
end

# PORT: graphical.c getFramePositionGraphical
@pce function getFramePositionGraphical(gr::Graphical)::Union{Nothing, Point}
    x, y = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)
    rox, roy = Ref(0), Ref(0)
    dev = Ref{Device}(DEFAULT)

    # relative to window system
    if instanceOfObject(gr, GD.ClassWindow)
        dev[] = gr
    else
        get_absolute_xy_graphical(gr, dev, x, y)
        instanceOfObject(dev[], GD.ClassWindow) || return nothing    # not displayed
        offset_window(dev[], rox, roy)    # scroll offset
    end
    w = PceWindow(dev[])
    ox, oy = rox[], roy[]
    fr = getFrameWindow(w, OFF)
    if fr !== nothing
        fox, foy = Ref(0.0f0), Ref(0.0f0)
        ws_window_frame_position(w, fr, fox, foy)
        ox = unsafe_trunc(Int, ox + fox[])        # C: int += float, a sum of floats
        oy = unsafe_trunc(Int, oy + foy[])
    end

    return answerObject(
        GD.ClassPoint, toInt(valInt(x[]) + ox), toInt(valInt(y[]) + oy)
    )
end

# PORT: graphical.c getDisplayPositionGraphical
@pce function getDisplayPositionGraphical(gr::Graphical)::Union{Nothing, Point}
    x, y = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)
    ox, oy, wx, wy = Ref(0), Ref(0), Ref(0), Ref(0)
    dev = Ref{Device}(DEFAULT)

    # relative to window system
    if instanceOfObject(gr, GD.ClassWindow)
        dev[] = gr
    else
        get_absolute_xy_graphical(gr, dev, x, y)
        instanceOfObject(dev[], GD.ClassWindow) || return nothing    # not displayed
        offset_window(dev[], ox, oy)
    end
    # relative to display
    get_display_position_window(dev[], wx, wy)

    return answerObject(
        GD.ClassPoint,
        toInt(valInt(x[]) + ox[] + wx[]),
        toInt(valInt(y[]) + oy[] + wy[])
    )
end

# PORT: graphical.c getSizeGraphical
@pce function getSizeGraphical(gr::Graphical)::Union{Nothing, Size}
    return answerObject(GD.ClassSize, getAreaGraphical(gr).w, getAreaGraphical(gr).h)
end

# PORT: graphical.c getWindowPointGraphical
"""
    getWindowPointGraphical(gr, p)

`<-window_point: [point] -> point`. Map a point in gr's local coord (relative to gr->area origin) to window-coord, taking
any figure->transform along the device chain into account. Defaults to (0,0), which yields the window-coord of gr's own
origin. Result is rounded to integer.
"""
@pce function getWindowPointGraphical(gr::Graphical, p::Point)::Union{Nothing, Point}
    lx, ly = 0.0, 0.0
    wx, wy = Ref(0.0), Ref(0.0)

    if notDefault(p)
        lx = Float64(valInt(p.x))
        ly = Float64(valInt(p.y))
    end
    graphicalToWindowCoord(gr, lx, ly, wx, wy) || return nothing
    return answerObject(
        GD.ClassPoint,
        toInt(unsafe_trunc(Int, floor(wx[] + 0.5))),
        toInt(unsafe_trunc(Int, floor(wy[] + 0.5)))
    )
end

# PORT: graphical.c getGraphicalPointGraphical
"""
    getGraphicalPointGraphical(gr, p)

`<-graphical_point: point -> point`. Inverse of <-window_point: map a window-coord point to gr's local coord. Fails if no
window ancestor or the composed transform is singular. Result is rounded to integer.
"""
@pce function getGraphicalPointGraphical(gr::Graphical, p::Point)::Union{Nothing, Point}
    wx = Float64(valInt(p.x))
    wy = Float64(valInt(p.y))
    lx, ly = Ref(0.0), Ref(0.0)

    windowToGraphicalCoord(gr, wx, wy, lx, ly) || return nothing
    return answerObject(
        GD.ClassPoint,
        toInt(unsafe_trunc(Int, floor(lx[] + 0.5))),
        toInt(unsafe_trunc(Int, floor(ly[] + 0.5)))
    )
end

# PORT: graphical.c getCornerGraphical
@pce function getCornerGraphical(gr::Graphical)::Union{Nothing, Point}
    a = getAreaGraphical(gr)

    return answerObject(GD.ClassPoint, add(a.x, a.w), add(a.y, a.h))
end

# PORT: graphical.c getCenterGraphical
@pce function getCenterGraphical(gr::Graphical)::Union{Nothing, Point}
    a = getAreaGraphical(gr)

    return answerObject(GD.ClassPoint, mid(a.x, a.w), mid(a.y, a.h))
end

# PORT: graphical.c getCenterXGraphical
@pce function getCenterXGraphical(gr::Graphical)::PceInt
    a = getAreaGraphical(gr)

    return mid(a.x, a.w)
end

# PORT: graphical.c getCenterYGraphical
@pce function getCenterYGraphical(gr::Graphical)::PceInt
    a = getAreaGraphical(gr)

    return mid(a.y, a.h)
end

# PORT: graphical.c getDistanceGraphical
@pce function getDistanceGraphical(gr::Graphical, gr2::Graphical)::PceInt
    return getDistanceArea(gr.area, gr2.area)
end

# PORT: graphical.c getDistanceXGraphical
@pce function getDistanceXGraphical(gr::Graphical, gr2::Graphical)::PceInt
    return getDistanceXArea(gr.area, gr2.area)
end

# PORT: graphical.c getDistanceYGraphical
@pce function getDistanceYGraphical(gr::Graphical, gr2::Graphical)::PceInt
    return getDistanceYArea(gr.area, gr2.area)
end

# ── dialog positions ───────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c appendDialogItemNetworkDevice
@pce function appendDialogItemNetworkDevice(dev::Device, gr1::Graphical)::status
    if notNil(gr1) && Graphical(getContainerGraphical(gr1)).device != dev
        sendPCE(gr1, NAME_autoAlign, ON)
        @DEBUG NAME_dialog Cprintf("Adding %s to %s\n", pp(gr1), pp(dev))
        displayDevice(dev, gr1, DEFAULT)

        for side in (NAME_left, NAME_right, NAME_above, NAME_below)
            gr2 = getPCE(gr1, side)
            gr2 !== nothing && appendDialogItemNetworkDevice(dev, gr2)
        end
    end

    return SUCCEED
end

# PORT: graphical.c same_device
@pce function same_device(gr1::Graphical, gr2::Graphical)::status
    gr1 = Graphical(getContainerGraphical(gr1))
    gr2 = Graphical(getContainerGraphical(gr2))

    if notNil(gr1) && notNil(gr2) && gr1.device != gr2.device
        if isNil(gr1.device)
            appendDialogItemNetworkDevice(gr2.device, gr1)
        elseif isNil(gr2.device)
            appendDialogItemNetworkDevice(gr1.device, gr2)
        else
            # DIVERGES: the 12 is passed as xpce's integer; C passes the bare int, which is no `Any` (test_graphical.jl)
            return errorPce(gr1, NAME_alreadyShown, toInt(12), gr2.device)
        end
    end

    return SUCCEED
end

# PORT: graphical.c assignDialogItem
@pce function assignDialogItem(gr::Graphical, slot::Name, value::PceAny)::status
    @DEBUG NAME_left Cprintf(
        "assignDialogItem(%s, %s, %s)\n", pp(gr), pp(slot), pp(value)
    )

    var = getInstanceVariableClass(classOfObject(gr), slot)
    if var !== nothing && Variable(var).context == GD.ClassDialogItem
        return sendVariable(var, gr, value)
    end

    if isNil(value)
        deleteAttributeObject(gr, slot)
    else
        attributeObject(gr, slot, value)
    end

    gr2 = getContainerGraphical(gr)
    gr2 != gr && assignDialogItem(gr2, slot, value)

    return SUCCEED
end

# PORT: graphical.c aboveGraphical
@pce function aboveGraphical(gr1::Graphical, gr2::Graphical)::status
    @TRY same_device(gr1, gr2)

    if notNil(gr2)
        belowGraphical(gr2, NIL)
        assignDialogItem(gr2, NAME_below, gr1)
    end
    gr = getPCE(gr1, NAME_above)
    gr !== nothing && notNil(gr) && assignDialogItem(gr, NAME_below, NIL)

    assignDialogItem(gr1, NAME_above, gr2)

    return SUCCEED
end

# PORT: graphical.c belowGraphical
@pce function belowGraphical(gr1::Graphical, gr2::Graphical)::status
    @TRY same_device(gr1, gr2)

    if notNil(gr2)
        aboveGraphical(gr2, NIL)
        assignDialogItem(gr2, NAME_above, gr1)
    end
    gr = getPCE(gr1, NAME_below)
    gr !== nothing && notNil(gr) && assignDialogItem(gr, NAME_above, NIL)

    assignDialogItem(gr1, NAME_below, gr2)

    return SUCCEED
end

# PORT: graphical.c rightGraphical
@pce function rightGraphical(gr1::Graphical, gr2::Graphical)::status
    @DEBUG NAME_left Cprintf("rightGraphical(%s,%s)\n", pp(gr1), pp(gr2))
    @TRY same_device(gr1, gr2)

    if notNil(gr2)
        leftGraphical(gr2, NIL)
        assignDialogItem(gr2, NAME_left, gr1)
    end
    gr = getPCE(gr1, NAME_right)
    gr !== nothing && notNil(gr) && assignDialogItem(gr, NAME_left, NIL)

    assignDialogItem(gr1, NAME_right, gr2)

    return SUCCEED
end

# PORT: graphical.c leftGraphical
@pce function leftGraphical(gr1::Graphical, gr2::Graphical)::status
    @DEBUG NAME_left Cprintf("leftGraphical(%s,%s)\n", pp(gr1), pp(gr2))
    @TRY same_device(gr1, gr2)

    if notNil(gr2)
        rightGraphical(gr2, NIL)
        assignDialogItem(gr2, NAME_right, gr1)
    end
    gr = getPCE(gr1, NAME_right)          # NAME_right: as upstream
    gr !== nothing && notNil(gr) && assignDialogItem(gr, NAME_right, NIL)

    assignDialogItem(gr1, NAME_left, gr2)

    return SUCCEED
end

# PORT: graphical.c referenceGraphical
@pce function referenceGraphical(gr::Graphical, ref::Point)::status
    return assignDialogItem(gr, NAME_reference, ref)
end

# PORT: graphical.c alignmentGraphical
@pce function alignmentGraphical(gr::Graphical, alignment::Name)::status
    return assignDialogItem(gr, NAME_alignment, alignment)
end

# PORT: graphical.c getAlignmentGraphical
@pce function getAlignmentGraphical(gr::Graphical)::Union{Nothing, Name}
    alignment = getAttributeObject(gr, NAME_alignment)
    isName(alignment) && return alignment
    alignment = getClassVariableValueObject(gr, NAME_alignment)
    isName(alignment) && return alignment

    return NAME_left
end

# PORT: graphical.c autoAlignGraphical
@pce function autoAlignGraphical(gr::Graphical, align::BoolObj)::status
    return assignDialogItem(gr, NAME_autoAlign, align)
end

# PORT: graphical.c autoLabelAlignGraphical
@pce function autoLabelAlignGraphical(gr::Graphical, val::BoolObj)::status
    return assignDialogItem(gr, NAME_autoLabelAlign, val)
end

# PORT: graphical.c autoValueAlignGraphical
@pce function autoValueAlignGraphical(gr::Graphical, val::BoolObj)::status
    return assignDialogItem(gr, NAME_autoValueAlign, val)
end

# PORT: graphical.c getAutoAlignGraphical
@pce function getAutoAlignGraphical(gr::Graphical)::Union{Nothing, BoolObj}
    rval = getAttributeObject(gr, NAME_autoAlign)
    rval !== nothing && instanceOfObject(rval, GD.ClassBool) && return rval

    if onFlag(gr, F_ATTRIBUTE)
        (
            getAttributeObject(gr, NAME_above) !== nothing ||
            getAttributeObject(gr, NAME_below) !== nothing ||
            getAttributeObject(gr, NAME_left) !== nothing ||
            getAttributeObject(gr, NAME_right) !== nothing
        ) && return ON
    end

    return OFF
end

# PORT: graphical.c getAutoLabelAlignGraphical
@pce function getAutoLabelAlignGraphical(gr::Graphical)::Union{Nothing, BoolObj}
    rval = getAttributeObject(gr, NAME_autoLabelAlign)
    rval !== nothing && instanceOfObject(rval, GD.ClassBool) && return rval

    return OFF
end

# PORT: graphical.c getAutoValueAlignGraphical
@pce function getAutoValueAlignGraphical(gr::Graphical)::Union{Nothing, BoolObj}
    rval = getAttributeObject(gr, NAME_autoValueAlign)
    rval !== nothing && instanceOfObject(rval, GD.ClassBool) && return rval

    return OFF
end

# PORT: graphical.c layoutDialogGraphical
@pce function layoutDialogGraphical(gr::Graphical)::status
    ComputeGraphical(gr)

    return SUCCEED
end

# ── pen ────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c penGraphical
"""
    penGraphical(gr, pen)

The type of the slot is `num` rather than a range, as a real range converts to a `real` object, while the code uses valNum()
and valInt() on the slot. Negative values are mapped to 0.
"""
@pce function penGraphical(gr::Graphical, pen::Num)::status
    valNum(pen) < 0.0 && (pen = ZERO)

    if gr.pen != pen
        @CHANGING_GRAPHICAL gr begin
            @assign gr pen pen
            changedEntireImageGraphical(gr)
        end
    end

    return SUCCEED
end

# PORT: graphical.c opacityGraphical
@pce function opacityGraphical(gr::Graphical, o::Num)::status
    v = valNum(o)
    if v < 0.0
        v = 0.0
    elseif v > 1.0
        v = 1.0
    end

    if valNum(gr.opacity) != v
        @CHANGING_GRAPHICAL gr begin
            @assign gr opacity toNum(v)
            changedEntireImageGraphical(gr)
        end
    end

    return SUCCEED
end

# PORT: graphical.c shadowGraphical
"""
    shadowGraphical(gr, s)

->shadow of a box, ellipse or figure. The shadow is outside the area, which assignGraphical() damages with the new extension
margin only, so we damage with the old one first.
"""
@pce function shadowGraphical(gr::Graphical, s::PceAny)::status
    if isInteger(s)                       # N is a soft shadow, 0 none
        s = s == ZERO ? NIL : rawptr(toShadow(s))
    end

    changedEntireImageGraphical(gr)
    return assignGraphical(gr, NAME_shadow, s)
end

# PORT: graphical.c fillGraphical
@pce function fillGraphical(gr::Graphical, pattern::PceAny)::status
    return assignGraphical(gr, NAME_fill, pattern)
end

# PORT: graphical.c fillOffsetGraphical
@pce function fillOffsetGraphical(gr::Graphical, pattern::Point)::status
    return assignGraphical(gr, NAME_fillOffset, pattern)
end

# PORT: graphical.c textureGraphical
"Upstream: must be renamed to dash."
@pce function textureGraphical(gr::Graphical, texture::PceAny)::status
    if gr.texture != texture
        @CHANGING_GRAPHICAL gr begin
            @assign gr texture texture
            changedEntireImageGraphical(gr)
        end
        requestComputeGraphical(gr, DEFAULT)      # caps and joins change area
    end

    return SUCCEED
end

# PORT: graphical.c colourGraphical
@pce function colourGraphical(gr::Graphical, c::PceAny)::status
    if gr.colour != c
        @CHANGING_GRAPHICAL gr begin
            @assign gr colour c
            changedEntireImageGraphical(gr)
        end
    end

    return SUCCEED
end

# PORT: graphical.c getDisplayColourGraphical
@pce function getDisplayColourGraphical(gr::Graphical)::PceAny
    while notNil(gr)
        notDefault(gr.colour) && return gr.colour

        gr = Graphical(gr.device)
    end

    return nothing
end

# ── selection ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c toggleSelectedGraphical
@pce function toggleSelectedGraphical(gr::Graphical)::status
    return sendPCE(gr, NAME_selected, isOn(gr.selected) ? OFF : ON)
end

# PORT: graphical.c selectedGraphical
@pce function selectedGraphical(gr::Graphical, val::BoolObj)::status
    if gr.selected != val
        @CHANGING_GRAPHICAL gr begin
            @assign gr selected val
            changedEntireImageGraphical(gr)
        end
    end

    return SUCCEED
end

# ── handles ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c handleGraphical
@pce function handleGraphical(gr::Graphical, h::Handle)::status
    isNil(gr.handles) && @assign gr handles newObject(GD.ClassChain)

    return appendChain(gr.handles, h)
end

# PORT: graphical.c getHandleGraphical
@pce function getHandleGraphical(gr::Graphical, name::Name)::Union{Nothing, Handle}
    if notNil(gr.handles)
        @for_cell cell_ gr.handles begin
            h = Handle(cell_.value)
            h.name == name && return h
        end
    end

    class = classOfObject(gr)
    if notNil(class.handles)
        @for_cell cell_ class.handles begin
            h = Handle(cell_.value)
            h.name == name && return h
        end
    end

    return nothing
end

# PORT: graphical.c getHandlePositionGraphical
@pce function getHandlePositionGraphical(
    gr::Graphical, name::Name, dev::Device
)::Union{Nothing, Point}
    isDefault(dev) && (dev = gr.device)

    h = getHandleGraphical(gr, name)
    h !== nothing || return nothing
    x = getXHandle(h, gr, dev)
    x !== nothing || return nothing
    y = getYHandle(h, gr, dev)
    y !== nothing || return nothing

    return answerObject(GD.ClassPoint, x, y)
end

# PORT: graphical.c getHandlesGraphical
@pce function getHandlesGraphical(
    gr::Graphical, pos::Point, kind::Name, distance::PceInt
)::Union{Nothing, Chain}
    maxdx = 0
    maxdy = 0
    px = 0
    py = 0
    rval::PceAny = NIL
    use_range = false

    if notDefault(distance) && notDefault(pos)
        px = valInt(pos.x)
        py = valInt(pos.y)

        maxdx = div(valInt(distance) * valInt(gr.area.w) + 99, 100)
        maxdy = div(valInt(distance) * valInt(gr.area.h) + 99, 100)
        use_range = true
    end

    class = classOfObject(gr)
    for handles in (gr.handles, class.handles)
        isNil(handles) && continue
        @for_cell cell_ handles begin
            h = Handle(cell_.value)

            match = isDefault(kind) || h.kind == kind
            if match && use_range
                hx = valInt(getXHandle(h, gr, gr.device))
                hy = valInt(getYHandle(h, gr, gr.device))
                match = abs(hx - px) <= maxdx && abs(hy - py) <= maxdy
            end

            if match
                if isNil(rval)
                    rval = answerObject(GD.ClassChain, h)
                else
                    appendChain(rval, h)
                end
            end
        end
    end

    notNil(rval) && return rval

    return nothing
end

# ── masking patterns ──────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c invertedGraphical
@pce function invertedGraphical(gr::Graphical, val::BoolObj)::status
    if gr.inverted != val
        @CHANGING_GRAPHICAL gr begin
            @assign gr inverted val
            changedEntireImageGraphical(gr)
        end
    end
    return SUCCEED
end

# PORT: graphical.c activeGraphical
@pce function activeGraphical(gr::Graphical, val::BoolObj)::status
    if gr.active != val
        @CHANGING_GRAPHICAL gr begin
            @assign gr active val
            changedEntireImageGraphical(gr)
        end
    end

    return SUCCEED
end

# ── cursor ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c cursorGraphical
@pce function cursorGraphical(gr::Graphical, cursor::CursorObj)::status
    w = getWindowGraphical(gr)

    @assign gr cursor cursor

    w !== nothing && updateCursorWindow(w)

    return SUCCEED
end

# PORT: graphical.c focusCursorGraphical
@pce function focusCursorGraphical(gr::Graphical, cursor::CursorObj)::status
    w = getWindowGraphical(gr)

    w !== nothing && return focusCursorWindow(w, cursor)

    return SUCCEED
end

# PORT: graphical.c getDisplayedCursorGraphical
@pce function getDisplayedCursorGraphical(gr::Graphical)::Union{Nothing, CursorObj}
    return gr.cursor
end

# ── focus ──────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c focusGraphical
@pce function focusGraphical(
    gr::Graphical, recogniser::Recogniser, cursor::CursorObj, button::Name
)::status
    sw = getWindowGraphical(gr)

    sw !== nothing && focusWindow(sw, gr, recogniser, cursor, button)

    return SUCCEED
end

# PORT: graphical.c WantsKeyboardFocusGraphical
@pce function WantsKeyboardFocusGraphical(gr::Graphical)::status
    return FAIL
end

# ── connections ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c updateConnectionsGraphical
"Update connections due to move/resize"
@pce function updateConnectionsGraphical(gr::Graphical, level::PceInt)::status
    if notNil(gr.connections)
        @for_cell cell_ gr.connections begin
            c = Connection(cell_.value)

            notNil(c.device) &&
                valInt(c.device.level) <= valInt(level) &&
                requestComputeGraphical(cell_.value, DEFAULT)
        end
    end

    instanceOfObject(gr, GD.ClassWindow) && updatePositionWindow(gr)      # HACK

    return SUCCEED
end

# PORT: graphical.c updateHideExposeConnectionsGraphical
@pce function updateHideExposeConnectionsGraphical(gr::Graphical)::status
    if notNil(gr.connections)
        @for_cell cell_ gr.connections begin
            updateHideExposeConnection(cell_.value)
        end
    end

    return SUCCEED
end

# PORT: graphical.c connectGraphical
@pce function connectGraphical(
    gr::Graphical, gr2::Graphical, link::Link, from::Name, to::Name
)::status
    getPCE(link, NAME_connection, gr, gr2, from, to) !== nothing && return SUCCEED

    return FAIL
end

# PORT: graphical.c attachConnectionGraphical
@pce function attachConnectionGraphical(gr::Graphical, c::Connection)::status
    if isNil(gr.connections)
        @assign gr connections newObject(GD.ClassChain, c)
    else
        appendChain(gr.connections, c)
    end

    return SUCCEED
end

# PORT: graphical.c detachConnectionGraphical
@pce function detachConnectionGraphical(gr::Graphical, c::Connection)::status
    if notNil(gr.connections) &&
        deleteChain(gr.connections, c) &&
        emptyChain(gr.connections)
        @assign gr connections NIL
    end

    return SUCCEED
end

# PORT: graphical.c match_connection
@pce function match_connection(c::Connection, link::Link, from::Name, to::Name)::status
    (c.link == link || isDefault(link)) &&
        (c.from_handle == from || isDefault(from)) &&
        (c.to_handle == to || isDefault(to)) &&
        return SUCCEED

    return FAIL
end

# PORT: graphical.c getConnectedGraphical
@pce function getConnectedGraphical(
    gr::Graphical, gr2::Graphical, link::Link, from::Name, to::Name
)::Union{Nothing, Connection}
    ch = gr.connections
    if notNil(ch)
        @for_cell cell_ ch begin
            c = Connection(cell_.value)

            (isDefault(gr2) || c.to == gr2 || c.from == gr2) &&
                match_connection(c, link, from, to) &&
                return c
        end
    end

    return nothing
end

# PORT: graphical.c connectedGraphical
@pce function connectedGraphical(
    gr::Graphical, gr2::Graphical, link::Link, from::Name, to::Name
)::status
    return getConnectedGraphical(gr, gr2, link, from, to) !== nothing ? SUCCEED : FAIL
end

# PORT: graphical.c disconnectGraphical
@pce function disconnectGraphical(
    gr::Graphical, gr2::Graphical, link::Link, from::Name, to::Name
)::status
    ch = gr.connections
    if notNil(ch)
        @for_chain ch c begin
            co = Connection(c)
            (isDefault(gr2) || co.to == gr2 || co.from == gr2) &&
                match_connection(co, link, from, to) &&
                freeObject(co)
        end
    end

    return SUCCEED
end

# PORT: graphical.c getConnectionsGraphical
@pce function getConnectionsGraphical(
    gr::Graphical, gr2::Graphical, link::Link, from::Name, to::Name
)::Union{Nothing, Chain}
    rval::PceAny = NIL

    if isDefault(gr2) && isDefault(link) && isDefault(from) && isDefault(to)
        notNil(gr.connections) && return gr.connections
        return nothing
    end

    ch = gr.connections
    if notNil(ch)
        @for_cell cell_ ch begin
            c = Connection(cell_.value)

            if (isDefault(gr2) || c.to == gr2 || c.from == gr2) &&
                match_connection(c, link, from, to)
                if isNil(rval)
                    rval = newObject(GD.ClassChain, c)
                else
                    appendChain(rval, c)
                end
            end
        end

        notNil(rval) && return rval
    end

    return nothing
end

# PORT: graphical.c extendNetworkGraphical
@pce function extendNetworkGraphical(
    gr::Graphical, link::Link, from::Name, to::Name, members::Chain
)::status
    memberChain(members, gr) && return SUCCEED

    appendChain(members, gr)

    if notNil(gr.connections)
        @for_cell cell_ gr.connections begin
            c = Connection(cell_.value)

            match_connection(c, link, from, to) && extendNetworkGraphical(
                c.to == gr ? c.from : c.to, link, from, to, members
            )
        end
    end

    return SUCCEED
end

# PORT: graphical.c getNetworkGraphical
@pce function getNetworkGraphical(
    gr::Graphical, link::Link, from::Name, to::Name
)::Union{Nothing, Chain}
    connections = answerObject(GD.ClassChain)

    extendNetworkGraphical(gr, link, from, to, connections)

    return connections
end

# ── layout ─────────────────────────────────────────────────────────────────────────────────────────────────

# (AA) send(Graphical, layout, C1, C2, C3, C4, C5, C6)
#
# Heuristic layout of a graph (based on an algorithm given in: Eades, P. (1984), "A Heuristic for Graph Drawing", Congressus
# Numerantium, vol. 42, pp. 149-160. All figures (indirectly) related to Figure, i.e. the graph, are moved such: (a) the
# distance between two figures which are connected is constant and (b) the distance between two figures which are not
# connected is as large as possible. The algorithm computes the forces on each figure (the links can be seen as springs),
# where connected figures attract and unconnected figures repel each other. The force on each figure is computed repeatedly,
# and incremental use of the algorithm produces better results until a stable state is reached. The algorithm is suitable
# for graphs in which the vertices are initially placed at random.
#
# Attraction of connected vertices is given by: C1 * log(d/C2). Repelling of unconnected vertices is given by:
# -C3 / sqrt(d), where d is the distance between the vertices.
#
# Tue Sep 15 15:14:42 1987 (Anjo Anjewierden)

# PORT: graphical.c forceAttract
@pce function forceAttract(d::Int, C1::Float32, C2::Float32)::Int
    d < 10 && (d = 10)

    return div(unsafe_trunc(Int, 2048.0 * C1 * c_log(Float64(Float32(d) / C2))), d)
end

# PORT: graphical.c forceRepel
@pce function forceRepel(d::Int, C3::Float32)::Int
    d < 10 && (d = 10)

    return div(unsafe_trunc(Int, -2048.0 * C3 / sqrt(Float64(Float32(d)))), d)
end

# PORT: graphical.c lg_relation
mutable struct lg_relation
    fx::Int                        # force in X-direction
    fy::Int                        # force in Y-direction
    c::Union{Nothing, Connection}  # the connection
    ideal_len::PceInt              # ideal length
    lg_relation() = new(0, 0, nothing, nothing)
end

# PORT: graphical.c lg_object
mutable struct lg_object
    gr::Graphical                  # the graphical
    area::iarea                    # its current area
    update::Bool                   # update position
    moved::Bool                    # we moved it
    fixed::Bool                    # do not move this one
end

# PORT: graphical.c cx_object
@inline cx_object(o::lg_object)::Int = o.area.x + div(o.area.w, 2)

# PORT: graphical.c cy_object
@inline cy_object(o::lg_object)::Int = o.area.y + div(o.area.h, 2)

# PORT: graphical.c place_object
@pce function place_object(o::lg_object)::Nothing
    if o.update
        o.update = false
        x = toInt(o.area.x)
        y = toInt(o.area.y)

        if o.gr.area.x != x || o.gr.area.y != y
            qadSendv(o.gr, NAME_set, 4, PceAny[x, y, DEFAULT, DEFAULT])
        end
    end
end

# PORT: graphical.c distance_area
@pce function distance_area(a::iarea, b::iarea)::Int
    bx = b.x - a.x                        # normalise on (ax,ay) == (0,0)
    by = b.y - a.y

    if a.h < by                           # a above b
        bx + b.w < 0 && return distance(bx + b.w, by, 0, a.h)     # b left a
        bx > a.w && return distance(a.w, a.h, bx, by)             # a left b
        return by - a.h
    end

    if by + b.h < 0                       # b above a
        a.w < bx && return distance(a.w, 0, bx, by + b.h)
        bx + b.w < 0 && return distance(bx + b.w, by + b.h, 0, 0)
        return -(by + b.h)
    end

    a.w < bx && return bx - a.w           # a and b equal height

    bx + b.w < 0 && return -(bx + b.w)

    return 0                              # overlap
end

# PORT: graphical.c layoutGraphical
@pce function layoutGraphical(
    gr::Graphical,
    argC1::Num,                       # strength of connections
    argC2::Num,                       # natural distance
    argC3::Num,                       # strength of not-connected
    argC4::PceInt,                    # addaption-speed
    argC5::PceInt,                    # max iterations
    area::Area,                       # Bounce objects in this area
    work::Chain,                      # network to layout
    move_only::Chain                  # only move these
)::status
    C1 = Float32(isDefault(argC1) ? 2.0 : valNum(argC1))
    C2 = Float32(isDefault(argC2) ? 30.0 : valNum(argC2))
    C3 = Float32(isDefault(argC3) ? 2.0 : valNum(argC3))
    C4 = isDefault(argC4) ? 15 : valInt(argC4)
    C5 = isDefault(argC5) ? 100 : valInt(argC5)

    isNil(gr.device) && return FAIL
    limit = if isDefault(area)
        iarea(5, 5, div(INT_MAX, 2), div(INT_MAX, 2))
    else
        iarea(
            NormaliseArea(
                valInt(area.x), valInt(area.y), valInt(area.w), valInt(area.h)
            )...
        )
    end

    network::Chain = isDefault(work) ? getPCE(gr, NAME_network) : work
    n = valInt(getSizeChain(network))
    n <= 1 && return SUCCEED              # nothing to be done

    r = [lg_relation() for _ in 1:n, _ in 1:n]    # relation matrix
    objects = Vector{lg_object}(undef, n)         # object array

    i = 0
    @for_cell cell_ network begin
        g = Graphical(cell_.value)

        i += 1
        objects[i] = lg_object(
            g,
            iarea(valInt(g.area.x), valInt(g.area.y), valInt(g.area.w), valInt(g.area.h)),
            false,
            true,
            notDefault(move_only) ? !memberChain(move_only, g) : false
        )
    end
    isDefault(work) && doneObject(network)

    for i in 1:n
        op = objects[i]

        for j in 1:(i - 1)
            rp = r[i, j]
            rp.c = qadGetv(
                op.gr, NAME_connected, 4, PceAny[objects[j].gr, DEFAULT, DEFAULT, DEFAULT]
            )
            if rp.c !== nothing
                rp.ideal_len = qadGetv(rp.c, NAME_idealLength, 0, PceAny[])
            end
        end
        r[i, i].fx = r[i, i].fy = 0       # clean diagonal
    end

    moved = true
    l = 1

    while l <= C5 && moved
        recheck = l % 10 == 0             # recheck computed length

        for i in 1:n
            mi = objects[i].moved

            for j in 1:(i - 1)
                rp = r[i, j]
                !mi && !objects[j].moved && continue

                d = distance_area(objects[i].area, objects[j].area)
                if d == 0
                    f = div(unsafe_trunc(Int, C2) << 10, 6)

                    rp.fx = f
                    r[j, i].fx = -f
                    rp.fy = f
                    r[j, i].fy = -f

                    continue
                end
                dx = (cx_object(objects[j]) - cx_object(objects[i])) << 10
                dy = (cy_object(objects[j]) - cy_object(objects[i])) << 10

                if rp.c !== nothing
                    if recheck && rp.ideal_len !== nothing
                        place_object(objects[i])
                        place_object(objects[j])
                        ComputeGraphical(rp.c)
                        rp.ideal_len = qadGetv(rp.c, NAME_idealLength, 0, PceAny[])
                    end

                    c2 = rp.ideal_len !== nothing ? Float32(valInt(rp.ideal_len)) : C2

                    force = forceAttract(d, C1, c2)
                else
                    force = forceRepel(d, C3)
                end

                rp.fx = (dx * force) >> 11
                r[j, i].fx = -rp.fx
                rp.fy = (dy * force) >> 11
                r[j, i].fy = -rp.fy
            end
        end

        moved = false
        for i in 1:n
            op = objects[i]
            if op.fixed
                op.moved = false
                continue
            end

            dx = dy = 0
            for j in 1:n
                dx += r[i, j].fx
                dy += r[i, j].fy
            end
            dx = (div(dx * C4, n) + 512) >> 10
            dy = (div(dy * C4, n) + 512) >> 10
            if dx == 0 && dy == 0
                op.moved = false
                continue
            end
            op.update = op.moved = moved = true
            a = op.area
            a.x += dx
            a.y += dy
            # bounce on Window
            a.x + a.w > limit.x + limit.w && (a.x = limit.x + limit.w - a.w)
            a.y + a.h > limit.y + limit.h && (a.y = limit.y + limit.h - a.h)
            a.x < limit.x && (a.x = limit.x)
            a.y < limit.y && (a.y = limit.y)
        end
        l += 1
    end

    for op in objects                     # update display
        place_object(op)
    end

    return SUCCEED
end

# ── events ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c eventGraphical
@pce function eventGraphical(obj::PceAny, ev::EventObj)::status
    gr = Graphical(obj)

    if !isOff(gr.active)
        recognisers = getAllRecognisersGraphical(gr, OFF)
        if recognisers !== nothing
            @for_cell cell_ recognisers begin
                qadSendv(cell_.value, NAME_event, 1, PceAny[ev]) && return SUCCEED
            end
        end

        if isAEvent(ev, NAME_focus)
            if isAEvent(ev, NAME_obtainKeyboardFocus)
                ws_enable_text_input(gr, ON)
            elseif isAEvent(ev, NAME_releaseKeyboardFocus)
                ws_enable_text_input(gr, OFF)
            end
        end
    end

    return FAIL
end

# PORT: graphical.c keyGraphical
@pce function keyGraphical(gr::Graphical, key::Name)::status
    return FAIL
end

# PORT: graphical.c keyboardFocusGraphical
@pce function keyboardFocusGraphical(gr::Graphical, val::BoolObj)::status
    sw = getWindowGraphical(gr)

    if sw !== nothing
        if isOff(val)
            sendPCE(sw, NAME_keyboardFocus, NIL)
        elseif isOn(val) || sendPCE(gr, NAME_WantsKeyboardFocus)
            sendPCE(sw, NAME_keyboardFocus, gr)
        end
    end

    return SUCCEED
end

# PORT: graphical.c getKeyboardFocusGraphical
@pce function getKeyboardFocusGraphical(gr::Graphical)::Union{Nothing, BoolObj}
    sw = getWindowGraphical(gr)

    sw !== nothing && sw.keyboard_focus == gr && return ON

    return OFF
end

# PORT: graphical.c generateEventGraphical
"C declares `name` as a Name, but the event_id of a character is a number."
@pce function generateEventGraphical(gr::Graphical, name::EventId)::status
    ev = tempObject(GD.ClassEvent, name, getWindowGraphical(gr))

    rval = postEvent(ev, gr, DEFAULT)
    considerPreserveObject(ev)

    return rval
end

# PORT: graphical.c inEventAreaGraphical
@pce function inEventAreaGraphical(gr::Graphical, xc::PceInt, yc::PceInt)::status
    a = gr.area
    x = valInt(xc)
    y = valInt(yc)

    if S_graphical.evtol < 0
        v = getClassVariableValueObject(gr, NAME_eventTolerance)
        S_graphical.evtol = v !== nothing ? valInt(v) : 5
    end
    evtol = S_graphical.evtol

    ax, ay, aw, ah = NormaliseArea(valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h))
    if aw < evtol
        ax -= div(evtol - aw, 2)
        aw = evtol
    end
    if ah < evtol
        ay -= div(evtol - ah, 2)
        ah = evtol
    end

    if x >= ax && x <= ax + aw && y >= ay && y <= ay + ah
        class = classOfObject(gr)
        f = class.in_event_area_function

        if f !== nothing
            f == INVOKE_FUNC && return sendv(gr, NAME_inEventArea, 2, PceAny[xc, yc])
            return callSend(f, gr, xc, yc)
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: graphical.c recogniserGraphical
@pce function recogniserGraphical(gr::PceAny, r::PceAny)::status
    ch = getAllRecognisersGraphical(gr, ON)

    return appendChain(ch, r)
end

# PORT: graphical.c prependRecogniserGraphical
@pce function prependRecogniserGraphical(gr::PceAny, r::PceAny)::status
    ch = getAllRecognisersGraphical(gr, ON)

    return prependChain(ch, r)
end

# PORT: graphical.c deleteRecogniserGraphical
@pce function deleteRecogniserGraphical(gr::PceAny, r::PceAny)::status
    ch = getAllRecognisersGraphical(gr, OFF)
    ch !== nothing || return FAIL

    return deleteChain(ch, r)
end

# PORT: graphical.c getAllRecognisersGraphical
@pce function getAllRecognisersGraphical(
    obj::PceAny, create::BoolObj
)::Union{Nothing, Chain}
    onFlag(obj, F_RECOGNISER) && return getMemberHashTable(GD.ObjectRecogniserTable, obj)

    if isOn(create)
        ch = newObject(GD.ClassChain)

        setFlag(obj, F_RECOGNISER)
        appendHashTable(GD.ObjectRecogniserTable, obj, ch)

        return ch
    end

    return nothing
end

# ── miscellaneous ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c assignGraphical
@pce function assignGraphical(obj::PceAny, slot::Name, value::PceAny)::status
    gr = Graphical(obj)
    class = classOfObject(gr)

    var = getInstanceVariableClass(class, slot)
    if var !== nothing
        if getGetVariable(var, gr) != value
            setSlotInstance(gr, var, value)
            requestComputeGraphical(gr, DEFAULT)
            if isOn(gr.displayed)
                @CHANGING_GRAPHICAL gr begin
                    ComputeGraphical(gr)
                    changedEntireImageGraphical(gr)
                end
            end
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: graphical.c bellGraphical
@pce function bellGraphical(gr::Graphical, volume::PceInt)::status
    d = getDisplayGraphical(gr)
    d !== nothing || return FAIL

    return sendPCE(d, NAME_bell, volume)
end

# PORT: graphical.c flashGraphical
@pce function flashGraphical(gr::Graphical, a::Area, time::PceInt)::status
    sw = getWindowGraphical(gr)

    if sw !== nothing
        rx, ry = Ref(0), Ref(0)

        if isDefault(time)
            time = getClassVariableValueObject(gr, NAME_visualBellDuration)
        end
        isNum(time) || (time = toNum(0.2))

        if isDefault(a)
            lx, ly = 0, 0
            lw, lh = valInt(gr.area.w), valInt(gr.area.h)
        else
            lx, ly = valInt(a.x), valInt(a.y)
            lw, lh = valInt(a.w), valInt(a.h)
        end

        if deviceChainHasTransform(gr)    # Project the flash rect through any ancestor transforms.
            target = Ref{Device}(NIL)
            rw, rh = Ref(0), Ref(0)
            graphicalToDeviceAreaAABB(gr, target, lx, ly, lw, lh, rx, ry, rw, rh)
            x, y, fw, fh = rx[], ry[], rw[], rh[]
        else
            offsetDeviceGraphical(gr, rx, ry)
            x = rx[] + valInt(gr.area.x) + lx
            y = ry[] + valInt(gr.area.y) + ly
            fw = lw
            fh = lh
        end

        if sw != gr
            # Translate from window-local to window-pixel coordinates, mirroring the Translate(x,y) Cairo applies in
            # d_window().
            x += valInt(sw.scroll_offset.x)
            y += valInt(sw.scroll_offset.y)
        end

        a2 = answerObject(GD.ClassArea, toInt(x), toInt(y), toInt(fw), toInt(fh))
        flashWindow(sw, a2, time)
        doneObject(a2)
    end

    return SUCCEED
end

# PORT: graphical.c alertGraphical
@pce function alertGraphical(gr::Graphical)::status
    if getClassVariableValueObject(gr, NAME_visualBell) == ON
        return sendPCE(gr, NAME_flash)
    else
        return sendPCE(gr, NAME_bell)
    end
end

# PORT: graphical.c getNodeGraphical
@pce function getNodeGraphical(gr::Graphical)::Union{Nothing, Node}
    t = gr.device

    instanceOfObject(t, GD.ClassTree) && return getFindNodeNode(Tree(t).displayRoot, gr)

    return nothing
end

# PORT: graphical.c popupGraphical
@pce function popupGraphical(gr::Graphical, popup::PopupObj)::status
    getInstanceVariableClass(classOfObject(gr), NAME_popup) !== nothing &&
        return sendPCE(gr, NAME_slot, NAME_popup, popup)

    sendPCE(gr, NAME_attribute, newObject(GD.ClassAttribute, NAME_popup, popup))
    sendPCE(gr, NAME_recogniser, popupGesture())

    return SUCCEED
end

# PORT: graphical.c getPopupGraphical
@pce function getPopupGraphical(gr::Graphical)::Union{Nothing, PopupObj}
    return getAttributeObject(gr, NAME_popup)
end

# PORT: graphical.c pointerGraphical
@pce function pointerGraphical(gr::Graphical, pos::Point)::status
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
    sw = Ref{Device}(DEFAULT)

    get_absolute_xy_graphical(gr, sw, x, y)
    if instanceOfObject(sw[], GD.ClassWindow)
        p2 = tempObject(GD.ClassPoint, add(x[], pos.x), add(y[], pos.y))
        pointerWindow(sw[], p2)
        considerPreserveObject(p2)
    end

    return SUCCEED
end

# PORT: graphical.c getMasterGraphical
"""
    getMasterGraphical(gr)

Return the master of a graphical. This is supposed to deal with the case where another object is actually managing me. For
the moment this is just a clutch. A more principal solution for this problem is studied.
"""
@pce function getMasterGraphical(gr::Graphical)::PceAny
    if instanceOfObject(gr.device, GD.ClassTree)
        master = getFindNodeNode(Tree(gr.device).displayRoot, gr)
        master !== nothing && return master
    end

    return gr
end

# PORT: graphical.c getContainerGraphical
"""
    getContainerGraphical(gr)

Similar problem. See `device->append_dialog_item'. Without this, the methods are done on the window, rather than on its
decorator.
"""
@pce function getContainerGraphical(gr::PceAny)::PceAny
    if instanceOfObject(gr, GD.ClassWindow)
        sw = PceWindow(gr)

        notNil(sw.decoration) && return sw.decoration
    end

    return gr
end

# PORT: graphical.c nameGraphical
@pce function nameGraphical(gr::Graphical, name::Name)::status
    @assign gr name name

    return SUCCEED
end

# PORT: graphical.c overlapGraphical
@pce function overlapGraphical(gr::Graphical, obj::PceAny)::status
    if instanceOfObject(obj, GD.ClassGraphical)
        return overlapArea(getAreaGraphical(gr), getAreaGraphical(obj))
    else
        return overlapArea(getAreaGraphical(gr), obj)
    end
end

# ── generic layout management ──────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c layoutInterfaceGraphical
@pce function layoutInterfaceGraphical(gr::Graphical, itf::LayoutInterface)::status
    notNil(itf) &&
        notNil(gr.layout_interface) &&
        return errorPce(gr, NAME_noChangeLayoutInterface)

    @assign gr layout_interface itf

    return SUCCEED
end

# ── visual ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c getContainedInGraphical
@pce function getContainedInGraphical(gr::Graphical)::PceAny
    if notNil(gr.device)
        instanceOfObject(gr.device, GD.ClassTree) && return getNodeGraphical(gr)

        return gr.device
    end

    return nothing
end

# PORT: graphical.c initialiseNewSlotGraphical
@pce function initialiseNewSlotGraphical(gr::Graphical, new_::Variable)::status
    if new_.name == NAME_shadow
        setSlotInstance(gr, new_, ZERO)
    elseif new_.name == NAME_active
        setSlotInstance(gr, new_, ON)
    end

    return SUCCEED
end

# ── draw ───────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c clipGraphical
@pce function clipGraphical(gr::Graphical, a::Area)::status
    isDefault(a) && (a = gr.area)

    d_clip(valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h))

    return SUCCEED
end

# PORT: graphical.c unclipGraphical
@pce function unclipGraphical(gr::Graphical)::status
    d_clip_done()

    return SUCCEED
end

# PORT: graphical.c saveGraphicsStateGraphical
@pce function saveGraphicsStateGraphical(gr::Graphical)::status
    g_save()

    return SUCCEED
end

# PORT: graphical.c restoreGraphicsStateGraphical
@pce function restoreGraphicsStateGraphical(gr::Graphical)::status
    g_restore()

    return SUCCEED
end

# PORT: graphical.c graphicsStateGraphical
"""
    graphicsStateGraphical(gr, pen, texture, colour, background)

The drawing context holds on to the colours and stroke_style after this method returns. An object converted from a name or
created for the argument is not referenced and freed at the end of the send, so we lock them.
"""
@pce function graphicsStateGraphical(
    gr::Graphical, pen::PceInt, texture::PceAny, colour::Colour, background::Colour
)::status
    notDefault(pen) && r_thickness(valNum(pen))
    if notDefault(texture)
        instanceOfObject(texture, GD.ClassStrokeStyle) && lockObject(texture, ON)
        r_dash(texture)
    end
    if notDefault(colour)
        lockObject(colour, ON)
        r_colour(colour)
    end
    if notDefault(background)
        lockObject(background, ON)
        r_background(background)
    end

    return SUCCEED
end

# PORT: graphical.c drawLineGraphical
@pce function drawLineGraphical(
    gr::Graphical, x1::PceInt, y1::PceInt, x2::PceInt, y2::PceInt
)::status
    r_line(valInt(x1), valInt(y1), valInt(x2), valInt(y2))

    return SUCCEED
end

# PORT: graphical.c drawPolyGraphical
@pce function drawPolyGraphical(
    gr::Graphical, points::PceAny, closed::BoolObj, fill::PceAny
)::status
    npts = 0

    if instanceOfObject(points, GD.ClassChain)
        ch = Chain(points)

        pts = Vector{fpoint}(undef, valInt(ch.size))
        @for_cell cell_ ch begin
            pt = cell_.value

            instanceOfObject(pt, GD.ClassPoint) ||
                return errorPce(pt, NAME_unexpectedType, nameToType(NAME_point))
            npts += 1
            pts[npts] = fpoint(valNum(Point(pt).x), valNum(Point(pt).y))
        end
    else                                  # vector
        vector = PceVector(points)

        pts = Vector{fpoint}(undef, valInt(vector.size))
        @for_vector vector pt begin
            instanceOfObject(pt, GD.ClassPoint) ||
                return errorPce(pt, NAME_unexpectedType, nameToType(NAME_point))
            npts += 1
            pts[npts] = fpoint(valNum(Point(pt).x), valNum(Point(pt).y))
        end
    end

    if notDefault(fill) && notNil(fill)
        r_fillpattern(fill, NAME_foreground)
        r_fill_polygon(pts, npts)
    end
    r_polygon(pts, npts, isOn(closed))

    return SUCCEED
end

# PORT: graphical.c drawArcGraphical
@pce function drawArcGraphical(
    gr::Graphical,                    # has to handle mode
    x::PceInt, y::PceInt, w::PceInt, h::PceInt, start::Num, end_::Num, fill::PceAny
)::status
    s = isDefault(start) ? 0.0 : valNum(start)
    e = isDefault(end_) ? 360.0 : valNum(end_)

    isDefault(fill) && (fill = NIL)

    r_arc(valInt(x), valInt(y), valInt(w), valInt(h), s, e, NAME_none, fill)

    return SUCCEED
end

# PORT: graphical.c drawBoxGraphical
@pce function drawBoxGraphical(
    gr::Graphical, x::PceInt, y::PceInt, w::PceInt, h::PceInt, r::PceInt,
    fill::PceAny, up::BoolObj
)::status
    radius = isDefault(r) ? 0 : valInt(r)
    e::PceAny = NIL
    fillp::PceAny = NIL

    if isNil(fill) || isDefault(fill)
        # both NIL
    elseif instanceOfObject(fill, GD.ClassElevation)
        e = fill
    else
        fillp = fill
    end

    if isNil(e)
        r_box(valInt(x), valInt(y), valInt(w), valInt(h), radius, fillp)
    else
        r_3d_box(valInt(x), valInt(y), valInt(w), valInt(h), radius, e, !isOff(up))
    end

    return SUCCEED
end

# PORT: graphical.c drawFillGraphical
@pce function drawFillGraphical(
    gr::Graphical, x::PceInt, y::PceInt, w::PceInt, h::PceInt, fill::PceAny
)::status
    ax, ay, aw, ah = valInt(x), valInt(y), valInt(w), valInt(h)

    if isNil(fill)
        r_clear(ax, ay, aw, ah)
    else
        r_fill(ax, ay, aw, ah, fill)
    end

    return SUCCEED
end

# PORT: graphical.c drawImageGraphical
@pce function drawImageGraphical(
    gr::Graphical, img::Image, x::PceInt, y::PceInt,
    sx::PceInt, sy::PceInt, sw::PceInt, sh::PceInt, transparent::BoolObj
)::status
    # upstream sets a default `transparent` to @on and does not use it further
    r_image(
        img,
        isDefault(sx) ? 0 : valInt(sx),
        isDefault(sy) ? 0 : valInt(sy),
        valInt(x), valInt(y),
        isDefault(sw) ? valInt(img.size.w) : valInt(sw),
        isDefault(sh) ? valInt(img.size.h) : valInt(sh)
    )

    return SUCCEED
end

# PORT: graphical.c drawTextGraphical
@pce function drawTextGraphical(
    gr::Graphical, txt::CharArray, font::FontObj,
    x::PceInt, y::PceInt, w::PceInt, h::PceInt, hadjust::Name, vadjust::Name
)::status
    if isDefault(w) && isDefault(h)
        s_print(txt.data, valInt(x), valInt(y), font)
    else
        isDefault(hadjust) && (hadjust = NAME_left)
        isDefault(vadjust) && (vadjust = NAME_top)

        str_string(
            txt.data, font, valInt(x), valInt(y), valInt(w), valInt(h),
            hadjust, vadjust, OFF, 0
        )
    end

    return SUCCEED
end

# PORT: graphical.c drawPathGraphical
"""
    drawPathGraphical(gr, p, fill)

Draw the lines of a path using the current graphics state. The path's points (plus its <-offset) are in the coordinate
system of ->_redraw_area.
"""
@pce function drawPathGraphical(gr::Graphical, p::Path, fill::PceAny)::status
    ComputeGraphical(p)
    points = p.kind == NAME_smooth ? p.interpolation : p.points
    notNil(points) && valInt(points.size) >= 2 &&
        r_path(
            points, valNum(p.offset.x), valNum(p.offset.y),
            p.kind == NAME_smooth ? 0.0 : valNum(p.radius),
            isOn(p.closed), isDefault(fill) ? NIL : fill, p.fill_rule
        )

    return SUCCEED
end

# PORT: graphical.c drawMarkupGraphical
@pce function drawMarkupGraphical(
    gr::Graphical, markup::CharArray, font::FontObj,
    x::PceInt, y::PceInt, width::PceInt, alignment::Name
)::status
    m = markup_spec(
        markup,
        font,
        isDefault(width) || isNil(width) ? 0.0 : valNum(width),
        isDefault(alignment) ? NAME_left : alignment,
        false,                            # justify
        NAME_none,                        # ellipsize
        0.0,                              # line_spacing
        false,                            # inactive
        0                                 # accelerator
    )

    r_markup(m, valNum(x), valNum(y))

    return SUCCEED
end

# PORT: graphical.c solidGraphical
@pce function solidGraphical(gr::Graphical, solid::BoolObj)::status
    if isOn(solid)
        setFlag(gr, F_SOLID)
    else
        clearFlag(gr, F_SOLID)
    end

    return SUCCEED
end

# PORT: graphical.c getSolidGraphical
@pce function getSolidGraphical(gr::Graphical)::Union{Nothing, BoolObj}
    return onFlag(gr, F_SOLID) ? ON : OFF
end

# PORT: graphical.c drawDocumentGraphical
"Draw `gr` on a document that was opened by d_pdf(), d_svg() or d_svg_buffer() and finish the document."
@pce function drawDocumentGraphical(gr::Graphical)::Nothing
    d_offset(-valInt(gr.area.x), -valInt(gr.area.y))
    sendPCE(gr, NAME_RedrawArea, gr.area)
    d_done()
end

# PORT: graphical.c saveGraphical
"Save the graphical to a PDF or SVG file using `open_`, which is d_pdf() or d_svg()."
@pce function saveGraphical(
    gr::Graphical, dest::FileObj, scale::PceInt, open_::Function
)::status
    isDefault(scale) && (scale = toNum(1.0))

    if hasSendMethodObject(gr, NAME_compute)
        @TRY sendPCE(gr, NAME_compute)
    end

    fn = getOsNameFile(dest)
    if fn !== nothing &&
        open_(nameToFN(fn), valInt(gr.area.w), valInt(gr.area.h), valNum(scale))
        drawDocumentGraphical(gr)
        return SUCCEED
    end

    return FAIL
end

# PORT: graphical.c svgBufferGraphical
"Write `gr` as SVG document into `buf`, e.g., for the clipboard (a `d_buffer`, which sdl/ declares after this file)."
function svgBufferGraphical(gr_, buf)::status
    gr = Graphical(gr_)
    if hasSendMethodObject(gr, NAME_compute)
        @TRY sendPCE(gr, NAME_compute)
    end

    if d_svg_buffer(buf, valInt(gr.area.w), valInt(gr.area.h), 1.0)
        drawDocumentGraphical(gr)
        return SUCCEED
    end

    return FAIL
end

# PORT: graphical.c pdfGraphical
@pce function pdfGraphical(gr::Graphical, dest::FileObj, scale::PceInt)::status
    return saveGraphical(gr, dest, scale, d_pdf)
end

# PORT: graphical.c svgGraphical
@pce function svgGraphical(gr::Graphical, dest::FileObj, scale::PceInt)::status
    return saveGraphical(gr, dest, scale, d_svg)
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: graphical.c T_layout as T_layout_graphical
const T_layout_graphical = [
    "attract=[num]", "nominal=[num]", "repel=[num]", "adapt=[int]", "iterations=[int]",
    "area=[area]", "network=[chain]", "move_only=[chain]"
]

# PORT: graphical.c T_resize as T_resize_graphical
const T_resize_graphical = [
    "factor_x=num", "factor_y=[num]", "origin=[point]"
]

# PORT: graphical.c T_drawImage as T_drawImage_graphical
const T_drawImage_graphical = [
    "image", "x=int", "y=int", "sx=[int]", "sy=[int]", "sw=[int]", "sh=[int]",
    "transparent=[bool]"
]

# PORT: graphical.c T_network as T_network_graphical
const T_network_graphical = [
    "link=[link]", "from_kind=[name]", "to_kind=[name]"
]

# PORT: graphical.c T_handlePosition as T_handlePosition_graphical
const T_handlePosition_graphical = [
    "name=name", "device=[device]"
]

# PORT: graphical.c T_handles as T_handles_graphical
const T_handles_graphical = [
    "near=[point]", "kind=[name]", "distance=[int]"
]

# PORT: graphical.c T_draw as T_draw_graphical
const T_draw_graphical = [
    "offset=[point]", "area=[area]"
]

# PORT: graphical.c T_graphicsState as T_graphicsState_graphical
const T_graphicsState_graphical = [
    "pen=[0..]", "texture=[" * TYPE_TEXTURE * "]", "colour=[colour]", "background=[colour]"
]

# PORT: graphical.c T_drawPoly as T_drawPoly_graphical
const T_drawPoly_graphical = [
    "points=chain|vector", "closed=[bool]", "fill=" * TYPE_FILL_ARG
]

# PORT: graphical.c T_focus as T_focus_graphical
const T_focus_graphical = [
    "recogniser=[recogniser]", "cursor=[cursor]", "button=[name]"
]

# PORT: graphical.c T_drawText as T_drawText_graphical
const T_drawText_graphical = [
    "string=char_array", "font", "x=int", "y=int", "w=[0..]", "h=[0..]",
    "hadjust=[{left,center,right}]", "vadjust=[{top,center,bottom}]"
]

# PORT: graphical.c T_drawPath as T_drawPath_graphical
const T_drawPath_graphical = [
    "path=path", "fill=" * TYPE_FILL_ARG
]

# PORT: graphical.c T_drawMarkup as T_drawMarkup_graphical
const T_drawMarkup_graphical = [
    "markup=char_array", "font", "x=int", "y=int", "width=[int]*",
    "alignment=[{left,center,right}]"
]

# PORT: graphical.c T_connections as T_connections_graphical
const T_connections_graphical = [
    "to=[graphical]", "link=[link]", "from_kind=[name]", "to_kind=[name]"
]

# PORT: graphical.c T_link as T_link_graphical
const T_link_graphical = [
    "to=[graphical]", "link=[link]", "to_kind=[name]", "from_kind=[name]"
]

# PORT: graphical.c T_drawLine as T_drawLine_graphical
const T_drawLine_graphical = [
    "x1=[int]", "y1=[int]", "x2=[int]", "y2=[int]"
]

# PORT: graphical.c T_geometry as T_geometry_graphical
const T_geometry_graphical = [
    "x=[int]", "y=[int]", "width=[int]", "height=[int]"
]

# PORT: graphical.c T_inEventArea as T_inEventArea_graphical
const T_inEventArea_graphical = [
    "x=int", "y=int"
]

# PORT: graphical.c T_drawArc as T_drawArc_graphical
const T_drawArc_graphical = [
    "x=int", "y=int", "w=int", "h=int", "angle1=[num]", "angle2=[num]",
    "fill=" * TYPE_FILL_ARG
]

# PORT: graphical.c T_drawFill as T_drawFill_graphical
const T_drawFill_graphical = [
    "x=int", "y=int", "w=int", "h=int", "fill=" * TYPE_FILL_ARG
]

# PORT: graphical.c T_drawBox as T_drawBox_graphical
const T_drawBox_graphical = [
    "x=int", "y=int", "w=int", "h=int", "radius=[0..]", "fill=" * TYPE_FILL_3D, "up=[bool]"
]

# PORT: graphical.c T_flash as T_flash_graphical
const T_flash_graphical = [
    "area=[area]", "time=[num]"
]

# PORT: graphical.c T_containerSizeChanged as T_containerSizeChanged_graphical
const T_containerSizeChanged_graphical = [
    "width=[int]", "height=[int]"
]

# PORT: graphical.c T_pdf as T_pdf_graphical
const T_pdf_graphical = [
    "file=file", "scale=[num]"
]

# PORT: graphical.c var_graphical
const var_graphical = vardecl[
    SV(
        NAME_device, "device*", IV_GET | IV_STORE, deviceGraphical,
        NAME_organisation, "Device I'm displayed on"
    ),
    SV(
        NAME_area, "area", IV_NONE | IV_STORE, areaGraphical,
        NAME_area, "Bounding box of affected pixels"
    ),
    SV(
        NAME_displayed, "bool", IV_GET | IV_STORE, displayedGraphical,
        NAME_visibility, "If @on, graphical is visible"
    ),
    SV(
        NAME_pen, "num", IV_GET | IV_STORE, penGraphical,
        NAME_appearance, "Thickness of drawing pen"
    ),
    SV(
        NAME_texture, TYPE_TEXTURE, IV_GET | IV_STORE, textureGraphical,
        NAME_appearance, "Stipple pattern of drawing pen"
    ),
    SV(
        NAME_colour, "[colour]", IV_GET | IV_STORE, colourGraphical,
        NAME_appearance, "Colour of drawing pen"
    ),
    SV(
        NAME_opacity, "num", IV_GET | IV_STORE, opacityGraphical,
        NAME_appearance, "Opacity 0.0..1.0; 1.0 is opaque"
    ),
    IV(NAME_handles, "chain*", IV_NONE, NAME_relation, "Connection points for connections"),
    IV(
        NAME_connections, "chain*", IV_NONE,
        NAME_relation, "Connections (links) to other graphicals"
    ),
    IV(NAME_name, "name", IV_BOTH, NAME_name, "Name of graphical"),
    SV(
        NAME_selected, "bool", IV_GET | IV_STORE, selectedGraphical,
        NAME_selection, "If @on, I'm selected"
    ),
    SV(
        NAME_inverted, "bool", IV_GET | IV_STORE, invertedGraphical,
        NAME_appearance, "If @on, invert bounding box after painting"
    ),
    SV(
        NAME_active, "bool", IV_GET | IV_STORE, activeGraphical,
        NAME_event, "If @off, greyed out and insensitive"
    ),
    SV(
        NAME_cursor, "cursor*", IV_GET | IV_STORE, cursorGraphical,
        NAME_cursor, "Cursor when in focus of events"
    ),
    SV(
        NAME_layoutInterface, "layout_interface*", IV_GET | IV_STORE,
        layoutInterfaceGraphical,
        NAME_layout, "Interface to layout-manager"
    ),
    IV(NAME_requestCompute, "any*", IV_GET, NAME_update, "Graphical requests recomputing")
]

# PORT: graphical.c send_graphical
const send_graphical = senddecl[
    SM(
        NAME_initialise, 4, T_geometry_graphical, initialiseGraphical,
        DEFAULT, "Create from XYWH"
    ),
    SM(NAME_unlink, 0, nothing, unlinkGraphical, DEFAULT, "Erase from device"),
    SM(
        NAME_key, 1, "name", keyGraphical,
        NAME_accelerator, "Accelerator-key pressed (fail)"
    ),
    SM(NAME_apply, 1, "[bool]", virtualObject, NAME_apply, "Virtual method"),
    SM(NAME_restore, 0, nothing, virtualObject, NAME_apply, "Virtual method"),
    SM(
        NAME_bottomSide, 1, "int", bottomSideGraphical,
        NAME_area, "Resize graphical to set bottom-side"
    ),
    SM(
        NAME_center, 1, "point", centerGraphical,
        NAME_area, "Move to make point the center"
    ),
    SM(
        NAME_centerX, 1, "int", centerXGraphical,
        NAME_area, "Move horizontal to make int the <-x_center"
    ),
    SM(
        NAME_centerY, 1, "int", centerYGraphical,
        NAME_area, "Move vertical to make int the <-y_center"
    ),
    SM(
        NAME_corner, 1, "point", cornerGraphical,
        NAME_area, "Resize to make opposite of origin point"
    ),
    SM(NAME_cornerX, 1, "int", cornerXGraphical, NAME_area, "Resize to set X of ->corner"),
    SM(NAME_cornerY, 1, "int", cornerYGraphical, NAME_area, "Resize to set Y of ->corner"),
    SM(
        NAME_doSet, 4, T_geometry_graphical, doSetGraphical,
        NAME_area, "Set X, Y, W and H for graphical"
    ),
    SM(NAME_height, 1, "int", heightGraphical, NAME_area, "Set height"),
    SM(
        NAME_leftSide, 1, "int", leftSideGraphical,
        NAME_area, "Resize graphical to set left-side"
    ),
    SM(NAME_move, 1, "point", positionGraphical, NAME_area, "Move origin to argument"),
    SM(
        NAME_normalise, 0, nothing, normaliseGraphical,
        NAME_area, "Make top-left corner the origin"
    ),
    SM(
        NAME_orientation, 1, "{north_west,south_west,north_east,south_east}",
        orientationGraphical,
        NAME_area, "Put origin at {north,south}_{west,east}"
    ),
    SM(
        NAME_position, 1, "point", positionGraphical,
        NAME_area, "Move origin to argument (as ->move)"
    ),
    SM(
        NAME_relativeMove, 1, "point", relativeMoveGraphical,
        NAME_area, "Move origin by argument"
    ),
    SM(
        NAME_resize, 3, T_resize_graphical, resizeGraphical,
        NAME_area, "Resize graphical with specified factor"
    ),
    SM(
        NAME_rightSide, 1, "int", rightSideGraphical,
        NAME_area, "Resize graphical to set right-side"
    ),
    SM(
        NAME_set, 4, T_geometry_graphical, setGraphical,
        NAME_area, "Request new X, Y, W and H for graphical"
    ),
    SM(NAME_size, 1, "size", sizeGraphical, NAME_area, "Resize to specified size"),
    SM(
        NAME_topSide, 1, "int", topSideGraphical,
        NAME_area, "Resize graphical to set top-side"
    ),
    SM(NAME_width, 1, "int", widthGraphical, NAME_area, "Width of graphical"),
    SM(NAME_x, 1, "int", xGraphical, NAME_area, "Move graphical horizontally"),
    SM(NAME_y, 1, "int", yGraphical, NAME_area, "Move graphical vertically"),
    SM(
        NAME_clip, 1, "[area]", clipGraphical,
        NAME_draw, "Clip subsequent drawing actions to area"
    ),
    SM(
        NAME_drawArc, 7, T_drawArc_graphical, drawArcGraphical,
        NAME_draw, "Draw a ellipse-part"
    ),
    SM(
        NAME_drawBox, 7, T_drawBox_graphical, drawBoxGraphical,
        NAME_draw, "Draw rectangular (rounded) box"
    ),
    SM(
        NAME_drawFill, 5, T_drawFill_graphical, drawFillGraphical,
        NAME_draw, "Fill rectangle with specified pattern"
    ),
    SM(
        NAME_drawImage, 8, T_drawImage_graphical, drawImageGraphical,
        NAME_draw, "Draw a bitmap or pixmap image"
    ),
    SM(
        NAME_drawLine, 4, T_drawLine_graphical, drawLineGraphical,
        NAME_draw, "Draw line segment from (X1,Y1) to (X2,Y2)"
    ),
    SM(
        NAME_drawPoly, 3, T_drawPoly_graphical, drawPolyGraphical,
        NAME_draw, "Draw/fill a polyfon"
    ),
    SM(
        NAME_drawText, 8, T_drawText_graphical, drawTextGraphical,
        NAME_draw, "Draw text-string"
    ),
    SM(
        NAME_drawPath, 2, T_drawPath_graphical, drawPathGraphical,
        NAME_draw, "Draw (and fill) a path using the graphics state"
    ),
    SM(
        NAME_drawMarkup, 6, T_drawMarkup_graphical, drawMarkupGraphical,
        NAME_draw, "Draw Pango markup with its top-left corner at (x,y)"
    ),
    SM(
        NAME_graphicsState, 4, T_graphicsState_graphical, graphicsStateGraphical,
        NAME_draw, "Modify the graphics state"
    ),
    SM(
        NAME_restoreGraphicsState, 0, nothing, restoreGraphicsStateGraphical,
        NAME_draw, "Restore saved pen, texture, colours and font"
    ),
    SM(
        NAME_saveGraphicsState, 0, nothing, saveGraphicsStateGraphical,
        NAME_draw, "Save current pen, texture, colours and font"
    ),
    SM(NAME_unclip, 0, nothing, unclipGraphical, NAME_draw, "Undo previous ->clip"),
    SM(
        NAME_solid, 1, "solid=bool", solidGraphical,
        NAME_draw, "a ->_redraw_area touched all pixels"
    ),
    SM(
        NAME_deleteRecogniser, 1, "recogniser", deleteRecogniserGraphical,
        NAME_event, "Delete a recogniser"
    ),
    SM(NAME_event, 1, "event", eventGraphical, NAME_event, "Handle a user-event"),
    SM(
        NAME_generateEvent, 1, "event_id", generateEventGraphical,
        NAME_event, "Generate named event for graphical"
    ),
    SM(
        NAME_inEventArea, 2, T_inEventArea_graphical, inEventAreaGraphical,
        NAME_event, "Test if (X,Y) is in the sensitive area for events"
    ),
    SM(
        NAME_keyboardFocus, 1, "[bool]", keyboardFocusGraphical,
        NAME_event, "Get <-window's keyboard_focus if ->_wants_keyboard_focus"
    ),
    SM(
        NAME_prependRecogniser, 1, "recogniser", prependRecogniserGraphical,
        NAME_event, "Add recogniser for user events (first)"
    ),
    SM(
        NAME_recogniser, 1, "recogniser", recogniserGraphical,
        NAME_event, "Add recogniser for user events (last)"
    ),
    SM(
        NAME_initialiseNewSlot, 1, "new=variable", initialiseNewSlotGraphical,
        NAME_file, "Assigns <-shadow to ZERO, active to @off"
    ),
    SM(
        NAME_WantsKeyboardFocus, 0, nothing, WantsKeyboardFocusGraphical,
        NAME_focus, "Test if graphicals wants keyboard events (fail)"
    ),
    SM(
        NAME_focus, 3, T_focus_graphical, focusGraphical,
        NAME_focus, "Set window focus to this graphical"
    ),
    SM(
        NAME_focusCursor, 1, "cursor*", focusCursorGraphical,
        NAME_focus, "Set cursor until focus in released"
    ),
    SM(NAME_above, 1, "graphical*", aboveGraphical, NAME_layout, "Put me above argument"),
    SM(
        NAME_alignment, 1, "{left,center,right,column}", alignmentGraphical,
        NAME_layout, "Dialog item integration"
    ),
    SM(
        NAME_autoAlign, 1, "bool", autoAlignGraphical,
        NAME_layout, "Dialog_item integration"
    ),
    SM(
        NAME_autoLabelAlign, 1, "bool", autoLabelAlignGraphical,
        NAME_layout, "Dialog item integration"
    ),
    SM(
        NAME_autoValueAlign, 1, "bool", autoValueAlignGraphical,
        NAME_layout, "Dialog item integration"
    ),
    SM(NAME_below, 1, "graphical*", belowGraphical, NAME_layout, "Put me below argument"),
    SM(
        NAME_layout, 8, T_layout_graphical, layoutGraphical,
        NAME_layout, "Make graph-layout for connected graphicals"
    ),
    SM(NAME_left, 1, "graphical*", leftGraphical, NAME_layout, "Put me left of argument"),
    SM(
        NAME_reference, 1, "point", referenceGraphical,
        NAME_layout, "Dialog item integration"
    ),
    SM(
        NAME_right, 1, "graphical*", rightGraphical,
        NAME_layout, "Put me right of argument"
    ),
    SM(
        NAME_layoutDialog, 0, nothing, layoutDialogGraphical,
        NAME_layout, "Compute layout as a dialog object"
    ),
    SM(
        NAME_popup, 1, "popup", popupGraphical,
        NAME_menu, "Associate a popup menu with the graphical"
    ),
    SM(
        NAME_displayOn, 1, "device*", displayOnGraphical,
        NAME_organisation, "Set device and ensure ->displayed: @on"
    ),
    SM(
        NAME_reparent, 0, nothing, reparentGraphical,
        NAME_organisation, "Graphicals parent-chain has changed"
    ),
    SM(
        NAME_pointer, 1, "point", pointerGraphical,
        NAME_pointer, "Warp pointer relative to graphical"
    ),
    SM(
        NAME_connect, 4, T_link_graphical, connectGraphical,
        NAME_relation, "Create a connection to another graphical"
    ),
    SM(
        NAME_connected, 4, T_link_graphical, connectedGraphical,
        NAME_relation, "Test if graphical has specified connection"
    ),
    SM(
        NAME_disconnect, 4, T_link_graphical, disconnectGraphical,
        NAME_relation, "Delete matching connections"
    ),
    SM(
        NAME_handle, 1, "handle", handleGraphical,
        NAME_relation, "Add connection point for connection"
    ),
    SM(NAME_draw, 2, T_draw_graphical, drawGraphical, NAME_repaint, "Draw specified area"),
    SM(
        NAME_paintSelected, 0, nothing, paintSelectedGraphical,
        NAME_repaint, "Paint selection feedback"
    ),
    SM(
        NAME_redraw, 1, "[area]", redrawGraphical,
        NAME_repaint, "Request to repaint indicated area"
    ),
    SM(
        NAME_alert, 0, nothing, alertGraphical,
        NAME_report, "Alert visual or using the bell"
    ),
    SM(
        NAME_bell, 1, "[int]", bellGraphical,
        NAME_report, "Ring the bell on associated display"
    ),
    SM(
        NAME_flash, 2, T_flash_graphical, flashGraphical,
        NAME_report, "Alert visual by temporary inverting"
    ),
    SM(
        NAME_geometry, 4, T_geometry_graphical, geometryGraphical,
        NAME_resize, "Resize graphical"
    ),
    SM(
        NAME_requestGeometry, 4, T_geometry_graphical, requestGeometryGraphical,
        NAME_resize, "Request resize for graphical"
    ),
    SM(
        NAME_rotate, 1, "int", rotateGraphical,
        NAME_rotate, "Rotate (multiple of 90) degrees"
    ),
    SM(
        NAME_toggleSelected, 0, nothing, toggleSelectedGraphical,
        NAME_selection, "Change selected status"
    ),
    SM(
        NAME_expose, 1, "[graphical]", exposeGraphical,
        NAME_stacking, "Place graphical on top or above argument"
    ),
    SM(
        NAME_hide, 1, "[graphical]", hideGraphical,
        NAME_stacking, "Place in background or below argument"
    ),
    SM(
        NAME_overlap, 1, "graphical|area", overlapGraphical,
        NAME_stacking, "Succeeds if graphical overlaps with argument"
    ),
    SM(
        NAME_swap, 1, "graphical", swapGraphical,
        NAME_stacking, "Swap stacking order of graphicals"
    ),
    SM(
        NAME_compute, 0, nothing, computeGraphical,
        NAME_update, "Update status of graphical"
    ),
    SM(
        NAME_requestCompute, 1, "[any]*", requestComputeGraphical,
        NAME_update, "Request a ->compute on next repaint"
    ),
    SM(
        NAME_containerSizeChanged, 2, T_containerSizeChanged_graphical, virtualObject,
        NAME_area, "<-width or <-height of <-contained_in changed"
    ),
    SM(
        NAME_pdf, 2, T_pdf_graphical, pdfGraphical,
        NAME_print, "Save PDF for graphical to file"
    ),
    SM(
        NAME_svg, 2, T_pdf_graphical, svgGraphical,
        NAME_print, "Save SVG for graphical to file"
    )
]

# PORT: graphical.c get_graphical
const get_graphical = getdecl[
    GM(
        NAME_containedIn, 0, "device|node", nothing, getContainedInGraphical,
        DEFAULT, "Device I'm contained in"
    ),
    GM(
        NAME_displayColour, 0, "colour", nothing, getDisplayColourGraphical,
        NAME_appearance, "Colour graphical is displayed in"
    ),
    GM(
        NAME_absolutePosition, 1, "point", "[device]", getAbsolutePositionGraphical,
        NAME_area, "Get position relative to device (or window)"
    ),
    GM(
        NAME_absoluteX, 1, "int", "[device]", getAbsoluteXGraphical,
        NAME_area, "Get X-position relative to device"
    ),
    GM(
        NAME_absoluteY, 1, "int", "[device]", getAbsoluteYGraphical,
        NAME_area, "Get Y-position relative to device"
    ),
    GM(
        NAME_absoluteArea, 1, "area", "device", getAbsoluteAreaGraphical,
        NAME_area, "Bounding-box AABB in target device's frame"
    ),
    GM(
        NAME_area, 0, "area", nothing, getAreaGraphical,
        NAME_area, "->compute and return area slot"
    ),
    GM(
        NAME_bottomSide, 0, "int", nothing, getBottomSideGraphical,
        NAME_area, "Bottom-side of graphical"
    ),
    GM(
        NAME_center, 0, "point", nothing, getCenterGraphical,
        NAME_area, "New point representing center"
    ),
    GM(
        NAME_centerX, 0, "int", nothing, getCenterXGraphical,
        NAME_area, "X-coordinate of center"
    ),
    GM(
        NAME_centerY, 0, "int", nothing, getCenterYGraphical,
        NAME_area, "Y-coordinate of center"
    ),
    GM(
        NAME_corner, 0, "point", nothing, getCornerGraphical,
        NAME_area, "New point from point opposite origin"
    ),
    GM(
        NAME_cornerX, 0, "int", nothing, getCornerXGraphical,
        NAME_area, "X-coordinate of corner"
    ),
    GM(
        NAME_cornerY, 0, "int", nothing, getCornerYGraphical,
        NAME_area, "Y-coordinate of corner"
    ),
    GM(
        NAME_displayedCursor, 0, "cursor*", nothing, getDisplayedCursorGraphical,
        NAME_cursor, "Currently displayed cursor"
    ),
    GM(
        NAME_framePosition, 0, "point", nothing, getFramePositionGraphical,
        NAME_area, "Position relative to frame"
    ),
    GM(
        NAME_displayPosition, 0, "point", nothing, getDisplayPositionGraphical,
        NAME_area, "Position relative to display"
    ),
    GM(
        NAME_windowPoint, 1, "point", "[point]", getWindowPointGraphical,
        NAME_area, "Map a local point to window-coord (transform-aware)"
    ),
    GM(
        NAME_graphicalPoint, 1, "point", "point", getGraphicalPointGraphical,
        NAME_area, "Map a window-coord point to local (inverse of <-window_point)"
    ),
    GM(
        NAME_height, 0, "int", nothing, getHeightGraphical,
        NAME_area, "Height of graphical"
    ),
    GM(
        NAME_leftSide, 0, "int", nothing, getLeftSideGraphical,
        NAME_area, "Left-side of graphical"
    ),
    GM(
        NAME_orientation, 0, "{north_west,south_west,north_east,south_east}", nothing,
        getOrientationGraphical,
        NAME_area, "Current orientation"
    ),
    GM(
        NAME_position, 0, "point", nothing, getPositionGraphical,
        NAME_area, "New point representing origin"
    ),
    GM(
        NAME_rightSide, 0, "int", nothing, getRightSideGraphical,
        NAME_area, "Right-side of graphical"
    ),
    GM(
        NAME_size, 0, "size", nothing, getSizeGraphical,
        NAME_area, "New size representing size"
    ),
    GM(
        NAME_topSide, 0, "int", nothing, getTopSideGraphical,
        NAME_area, "Top-side of graphical"
    ),
    GM(NAME_width, 0, "int", nothing, getWidthGraphical, NAME_area, "Width of graphical"),
    GM(NAME_x, 0, "int", nothing, getXGraphical, NAME_area, "X or origin"),
    GM(NAME_y, 0, "int", nothing, getYGraphical, NAME_area, "Y of origin"),
    GM(
        NAME_convert, 1, "graphical", "object", getConvertGraphical,
        NAME_conversion, "Convert using <-image"
    ),
    GM(
        NAME_keyboardFocus, 0, "bool", nothing, getKeyboardFocusGraphical,
        NAME_focus, "@on if graphical is in focus of the keyboard"
    ),
    GM(
        NAME_above, 0, "graphical", nothing, getFailObject,
        NAME_layout, "Dialog_item integration; fails"
    ),
    GM(
        NAME_alignment, 0, "name", nothing, getAlignmentGraphical,
        NAME_layout, "Dialog_item integration"
    ),
    GM(
        NAME_autoAlign, 0, "bool", nothing, getAutoAlignGraphical,
        NAME_layout, "Dialog_item integration"
    ),
    GM(
        NAME_autoLabelAlign, 0, "bool", nothing, getAutoLabelAlignGraphical,
        NAME_layout, "Dialog_item integration"
    ),
    GM(
        NAME_autoValueAlign, 0, "bool", nothing, getAutoValueAlignGraphical,
        NAME_layout, "Dialog_item integration"
    ),
    GM(
        NAME_below, 0, "graphical", nothing, getFailObject,
        NAME_layout, "Dialog_item integration; fails"
    ),
    GM(
        NAME_left, 0, "graphical", nothing, getFailObject,
        NAME_layout, "Dialog_item integration; fails"
    ),
    GM(
        NAME_reference, 0, "point", nothing, getFailObject,
        NAME_layout, "Dialog_item integration; fails"
    ),
    GM(
        NAME_horStretch, 0, "0..100", nothing, getFailObject,
        NAME_layout, "Horizontal stretchability of dialog item (fail)"
    ),
    GM(
        NAME_verStretch, 0, "0..100", nothing, getFailObject,
        NAME_layout, "Vertical stretchability of dialog item (fail)"
    ),
    GM(
        NAME_right, 0, "graphical", nothing, getFailObject,
        NAME_layout, "Dialog_item integration; fails"
    ),
    GM(NAME_popup, 0, "popup", nothing, getPopupGraphical, NAME_menu, "Associated ->popup"),
    GM(
        NAME_allRecognisers, 1, "chain", "create=[bool]", getAllRecognisersGraphical,
        NAME_meta, "Chain with all recognisers"
    ),
    GM(
        NAME_node, 0, "node", nothing, getNodeGraphical,
        NAME_nodes, "When image of node in tree, find the node"
    ),
    GM(
        NAME_commonDevice, 1, "device", "with=graphical", getCommonDeviceGraphical,
        NAME_organisation, "Deepest device both are displayed on"
    ),
    GM(
        NAME_display, 0, "display", nothing, getDisplayGraphical,
        NAME_organisation, "Display graphical is displayed on"
    ),
    GM(
        NAME_application, 0, "application", nothing, getApplicationGraphical,
        NAME_organisation, "Application my frame belongs too"
    ),
    GM(
        NAME_distance, 1, "int", "graphical", getDistanceGraphical,
        NAME_compute, "Closest distance between areas"
    ),
    GM(
        NAME_distanceX, 1, "int", "graphical", getDistanceXGraphical,
        NAME_compute, "Distance between graphicals's in X-direction"
    ),
    GM(
        NAME_distanceY, 1, "int", "graphical", getDistanceYGraphical,
        NAME_compute, "Distance between graphicals's in Y-direction"
    ),
    GM(
        NAME_frame, 0, "frame", nothing, getFrameGraphical,
        NAME_organisation, "Frame graphical is displayed on"
    ),
    GM(
        NAME_window, 0, "window", nothing, getWindowGraphical,
        NAME_organisation, "Window graphical is displayed on"
    ),
    GM(
        NAME_connections, 4, "chain", T_connections_graphical, getConnectionsGraphical,
        NAME_relation, "New chain with matching connections"
    ),
    GM(
        NAME_connected, 4, "connection", T_link_graphical, getConnectedGraphical,
        NAME_relation, "Find specified connection"
    ),
    GM(
        NAME_handle, 1, "handle", "name", getHandleGraphical,
        NAME_relation, "Find handle with given name"
    ),
    GM(
        NAME_handlePosition, 2, "point", T_handlePosition_graphical,
        getHandlePositionGraphical,
        NAME_relation, "New point with position of handle"
    ),
    GM(
        NAME_handles, 3, "chain", T_handles_graphical, getHandlesGraphical,
        NAME_relation, "New chain with matching handles"
    ),
    GM(
        NAME_network, 3, "chain", T_network_graphical, getNetworkGraphical,
        NAME_relation, "New chain with connected graphicals"
    ),
    GM(
        NAME_isDisplayed, 1, "bool", "[device]", getIsDisplayedGraphical,
        NAME_visibility, "@on if graphical is visible on device"
    ),
    GM(
        NAME_solid, 0, "bool", nothing, getSolidGraphical,
        NAME_draw, "a ->_redraw_area touched all pixels"
    )
]
# PORT: graphical.c rc_graphical
const rc_graphical = classvardecl[
    RC(NAME_colour, "[colour]", "@default", "Default colour for this object"),
    RC(NAME_pen, "0..", "1", nothing),
    RC(NAME_texture, nothing, "none", nothing),
    RC(NAME_inactiveColour, "colour*", "ui_inactive", "Colour when <-active == @off"),
    RC(
        NAME_selectedForeground, "colour*", "ui_selection_foreground",
        "Colour when <-selected == @on"
    ),
    RC(
        NAME_selectedBackground, "colour*", "ui_selection_background",
        "Background when <-selected == @on"
    ),
    RC(
        NAME_selectionHandles, "{corners,sides,corners_and_sides,line}*",
        "corners_and_sides",
        "Visual feedback of <->selected"
    ),
    RC(NAME_visualBell, "bool", "@on", "@on: flash; @off: ring bell on ->alert"),
    RC(NAME_visualBellDuration, "num", "0.2", "Length of flash in seconds"),
    RC(NAME_eventTolerance, "0..", "5", "Minimum size of event-area")
]
# PORT: graphical.c graphical_termnames
const graphical_termnames = [NAME_x, NAME_y, NAME_width, NAME_height]

# PORT: graphical.c graphical_decls
const graphical_decls = ClassDecl(
    var_graphical, send_graphical, get_graphical, rc_graphical, 4, graphical_termnames
)

# PORT: graphical.c makeClassGraphical
@pce function makeClassGraphical(class::Class)::status
    declareClass(class, graphical_decls)

    saveStyleVariableClass(class, NAME_device, NAME_nil)
    cloneStyleVariableClass(class, NAME_device, NAME_nil)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaGraphical))
    delegateClass(class, NAME_layoutInterface)

    GD.ChangedWindows = globalObject(NAME_changedWindows, GD.ClassChain)

    return SUCCEED
end
