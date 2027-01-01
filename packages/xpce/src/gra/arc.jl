# UPSTREAM: swipl-devel packages/xpce/src/gra/arc.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: arc.c COS
@inline COS(x::Float64)::Float64 = c_cos((x * pi) / 180.0)
# PORT: arc.c SIN
@inline SIN(x::Float64)::Float64 = c_sin((x * pi) / 180.0)

# PORT: arc.c initialiseArc
@pce function initialiseArc(
    a::ArcObj, radius::PceInt, start_angle::PceInt, size_angle::PceInt
)::status
    initialiseJoint(a, ZERO, ZERO, ZERO, ZERO, DEFAULT)

    isDefault(radius) && (radius = getClassVariableValueObject(a, NAME_radius))
    isDefault(start_angle) && (start_angle = toNum(0.0))
    isDefault(size_angle) && (size_angle = toNum(90.0))

    @assign a size newObject(GD.ClassSize, radius, radius)
    @assign a position newObject(GD.ClassPoint)
    @assign a start_angle start_angle
    @assign a size_angle size_angle
    @assign a close NAME_none

    return requestComputeGraphical(a, DEFAULT)
end

# PORT: arc.c points_arc
@pce function points_arc(
    a::ArcObj, sx::Union{Nothing, Ref{Float64}}, sy::Union{Nothing, Ref{Float64}},
    ex::Union{Nothing, Ref{Float64}}, ey::Union{Nothing, Ref{Float64}}
)::Nothing
    cx = Float64(valInt(a.position.x))
    cy = Float64(valInt(a.position.y))
    aw = Float64(valInt(a.size.w))
    ah = Float64(valInt(a.size.h))
    start = valNum(a.start_angle)
    size = valNum(a.size_angle)

    sx !== nothing && (sx[] = cx + aw * COS(start))
    sy !== nothing && (sy[] = cy - ah * SIN(start))
    ex !== nothing && (ex[] = cx + aw * COS(start + size))
    ey !== nothing && (ey[] = cy - ah * SIN(start + size))
end

# PORT: arc.c arc_arrow_endpoints
"""
Compute (tip, reference) for an arrow attached to an arc end.

The tip sits on the arc at the endpoint.  The reference is placed at the arc point that is at chord-distance
arrow-><-length from the tip - looking forward into the arc for is_first, backward for the second.  That makes the
arrow's wing line align with the local chord rather than the tangent, so the wing's midpoint lands on (or very close
to) the arc, eliminating the visible offset between arc and wing centre.

For an ellipse (aw != ah) the chord-distance is computed against the mean radius - exact for circles, a usable
approximation otherwise.  Falls back to the historic tangent direction when the arc is too small to fit the arrow.
"""
@pce function arc_arrow_endpoints(
    a::ArcObj, ar::Arrow, is_first::Bool,
    tip_x::Ref{Float64}, tip_y::Ref{Float64}, ref_x::Ref{Float64}, ref_y::Ref{Float64}
)::Nothing
    cx = Float64(valInt(a.position.x))
    cy = Float64(valInt(a.position.y))
    aw = Float64(valInt(a.size.w))
    ah = Float64(valInt(a.size.h))
    start = valNum(a.start_angle)
    size = valNum(a.size_angle)
    tip_angle = is_first ? start : start + size
    l1 = valNum(ar.length)
    r_avg = (aw + ah) / 2.0

    tip_x[] = cx + aw * COS(tip_angle)
    tip_y[] = cy - ah * SIN(tip_angle)

    if r_avg > 0.0 && l1 > 0.0 && l1 < 2.0 * r_avg
        sign = size >= 0.0 ? 1.0 : -1.0
        delta = 2.0 * c_asin(l1 / (2.0 * r_avg)) * 180.0 / pi
        ref_angle = is_first ? tip_angle + sign * delta : tip_angle - sign * delta
        ref_x[] = cx + aw * COS(ref_angle)
        ref_y[] = cy - ah * SIN(ref_angle)
    else
        if (is_first && size >= 0.0) || (!is_first && size < 0.0)
            ref_x[] = tip_x[] + (tip_y[] - cy)
            ref_y[] = tip_y[] - (tip_x[] - cx)
        else
            ref_x[] = tip_x[] - (tip_y[] - cy)
            ref_y[] = tip_y[] + (tip_x[] - cx)
        end
    end
end

# PORT: arc.c RedrawAreaArc
@pce function RedrawAreaArc(a::ArcObj, area::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)
    aw = Float64(valInt(a.size.w))
    ah = Float64(valInt(a.size.h))

    initialiseDeviceGraphical(a, x, y, w, h)

    cx = Float64(valInt(a.position.x))
    cy = Float64(valInt(a.position.y))

    r_thickness(valNum(a.pen))
    r_dash(a.texture)

    r_arc(
        cx - aw, cy - ah, 2 * aw, 2 * ah,
        valNum(a.start_angle), valNum(a.size_angle), a.close, a.fill
    )

    if notNil(a.first_arrow)
        tx, ty, rx, ry = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

        arc_arrow_endpoints(a, a.first_arrow, true, tx, ty, rx, ry)
        av = PceAny[toNum(tx[]), toNum(ty[]), toNum(rx[]), toNum(ry[])]

        if qadSendv(a.first_arrow, NAME_points, 4, av)
            @assign a.first_arrow displayed ON
            ComputeGraphical(a.first_arrow)
            RedrawArea(a.first_arrow, area)
        end
    end
    if notNil(a.second_arrow)
        tx, ty, rx, ry = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

        arc_arrow_endpoints(a, a.second_arrow, false, tx, ty, rx, ry)
        av = PceAny[toNum(tx[]), toNum(ty[]), toNum(rx[]), toNum(ry[])]

        if qadSendv(a.second_arrow, NAME_points, 4, av)
            @assign a.second_arrow displayed ON
            ComputeGraphical(a.second_arrow)
            RedrawArea(a.second_arrow, area)
        end
    end

    return RedrawAreaGraphical(a, area)
end

# PORT: arc.c angleInArc
@pce function angleInArc(a::ArcObj, angle::Float64)::status
    start = valNum(a.start_angle)
    size = valNum(a.size_angle)

    if size < 0
        start += size
        size = -size
    end
    start = rem(start, 360.0)      # C: fmod()
    start < 0 && (start += 360.0)

    if (angle >= start && angle <= start + size) ||
        (angle < start && angle <= start + size - 360.0)
        return SUCCEED
    end

    return FAIL
end

# PORT: arc.c includeArrowsInAreaArc
@pce function includeArrowsInAreaArc(a::ArcObj)::Nothing
    tx, ty, rx, ry = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

    if notNil(a.first_arrow)
        arc_arrow_endpoints(a, a.first_arrow, true, tx, ty, rx, ry)
        av = PceAny[toNum(tx[]), toNum(ty[]), toNum(rx[]), toNum(ry[])]

        if qadSendv(a.first_arrow, NAME_points, 4, av)
            ComputeGraphical(a.first_arrow)
            unionNormalisedArea(a.area, a.first_arrow.area)
        end
    end
    if notNil(a.second_arrow)
        arc_arrow_endpoints(a, a.second_arrow, false, tx, ty, rx, ry)
        av = PceAny[toNum(tx[]), toNum(ty[]), toNum(rx[]), toNum(ry[])]

        if qadSendv(a.second_arrow, NAME_points, 4, av)
            ComputeGraphical(a.second_arrow)
            unionNormalisedArea(a.area, a.second_arrow.area)
        end
    end
end

# PORT: arc.c computeArc
@pce function computeArc(a::ArcObj)::status
    if notNil(a.request_compute)
        rsx, rsy, rex, rey = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)
        px = valInt(a.position.x)
        py = valInt(a.position.y)
        sw = valInt(a.size.w)
        sh = valInt(a.size.h)

        points_arc(a, rsx, rsy, rex, rey)
        sx, sy, ex, ey = rsx[], rsy[], rex[], rey[]
        minx = minPCE(sx, ex)
        maxx = maxPCE(sx, ex)
        miny = minPCE(sy, ey)
        maxy = maxPCE(sy, ey)

        angleInArc(a, 0.0) && (maxx = maxPCE(maxx, Float64(px + sw)))
        angleInArc(a, 90.0) && (miny = minPCE(miny, Float64(py - sh)))
        angleInArc(a, 180.0) && (minx = minPCE(minx, Float64(px - sw)))
        angleInArc(a, 270.0) && (maxy = maxPCE(maxy, Float64(py + sh)))

        if a.close == NAME_pieSlice || (a.close == NAME_none && notNil(a.fill))
            maxx = maxPCE(maxx, Float64(px))
            minx = minPCE(minx, Float64(px))
            miny = minPCE(miny, Float64(py))
            maxy = maxPCE(maxy, Float64(py))
        end

        # Snap to enclosing integer area with a 1-pixel margin.
        iminx = unsafe_trunc(Int, floor(minx)) - 1
        iminy = unsafe_trunc(Int, floor(miny)) - 1
        imaxx = unsafe_trunc(Int, ceil(maxx)) + 1
        imaxy = unsafe_trunc(Int, ceil(maxy)) + 1

        if a.selected == ON        # account for selection blobs
            iminx -= 3
            iminy -= 3
            imaxx += 3
            imaxy += 3
        end

        @CHANGING_GRAPHICAL a begin
            setArea(
                a.area, toInt(iminx), toInt(iminy), toInt(imaxx - iminx),
                toInt(imaxy - iminy)
            )
            includeArrowsInAreaArc(a)
            changedEntireImageGraphical(a)
        end

        @assign a request_compute NIL
    end

    return SUCCEED
end

# PORT: arc.c geometryArc
@pce function geometryArc(
    a::ArcObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    ox = isDefault(x) ? ZERO : sub(x, a.area.x)
    oy = isDefault(y) ? ZERO : sub(y, a.area.y)

    @CHANGING_GRAPHICAL a begin
        offsetPoint(a.position, ox, oy)
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arc.c setArc
@pce function setArc(
    a::ArcObj, x::PceInt, y::PceInt, radius::PceInt, start::Float64, size::Float64
)::status
    changed = 0

    if a.position.x != x || a.position.y != y
        setPoint(a.position, x, y)
        changed += 1
    end
    if a.size.w != radius || a.size.h != radius
        setSize(a.size, radius, radius)
        changed += 1
    end
    if valNum(a.start_angle) != start || valNum(a.size_angle) != size
        @assign a start_angle toNum(start)
        @assign a size_angle toNum(size)
        changed += 1
    end

    changed != 0 && requestComputeGraphical(a, DEFAULT)

    return SUCCEED
end

# PORT: arc.c radiusArc
@pce function radiusArc(a::ArcObj, r::PceInt)::status
    if a.size.w != r || a.size.h != r
        setSize(a.size, r, r)
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arc.c positionArc
@pce function positionArc(a::ArcObj, pos::Point)::status
    if !equalPoint(a.position, pos)
        copyPoint(a.position, pos)
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arc.c resizeArc
@pce function resizeArc(a::ArcObj, xfactor::Num, yfactor::Num, origin::Point)::status
    rxf, ryf = Ref(0.0), Ref(0.0)
    rox = Ref(valInt(a.position.x))
    roy = Ref(valInt(a.position.y))

    init_resize_graphical(a, xfactor, yfactor, origin, rxf, ryf, rox, roy)
    rxf[] == 1.0 && ryf[] == 1.0 && return SUCCEED
    xf, yf = Float32(rxf[]), Float32(ryf[])             # C: float
    ox, oy = rox[], roy[]

    nx = ox + rfloat(Float32(valInt(a.position.x) - ox) * xf)
    ny = oy + rfloat(Float32(valInt(a.position.y) - oy) * yf)
    nw = rfloat(Float32(valInt(a.size.w)) * xf)
    nh = rfloat(Float32(valInt(a.size.h)) * yf)

    setSize(a.size, toInt(nw), toInt(nh))
    setPoint(a.position, toInt(nx), toInt(ny))

    return requestComputeGraphical(a, DEFAULT)
end

# PORT: arc.c getRadiusArc
@pce function getRadiusArc(a::ArcObj)::PceInt
    return a.size.w
end

# PORT: arc.c getStartArc
@pce function getStartArc(a::ArcObj)::Union{Nothing, Point}
    sx, sy = Ref(0.0), Ref(0.0)

    points_arc(a, sx, sy, nothing, nothing)
    return answerObject(GD.ClassPoint, toNum(sx[]), toNum(sy[]))
end

# PORT: arc.c getEndArc
@pce function getEndArc(a::ArcObj)::Union{Nothing, Point}
    ex, ey = Ref(0.0), Ref(0.0)

    points_arc(a, nothing, nothing, ex, ey)
    return answerObject(GD.ClassPoint, toNum(ex[]), toNum(ey[]))
end

# PORT: arc.c sizeArc
@pce function sizeArc(a::ArcObj, sz::Size)::status
    if !equalSize(a.size, sz)
        copySize(a.size, sz)
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arc.c startAngleArc
@pce function startAngleArc(a::ArcObj, s::PceInt)::status
    if valNum(a.start_angle) != valNum(s)
        @assign a start_angle s
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arc.c sizeAngleArc
@pce function sizeAngleArc(a::ArcObj, e::PceInt)::status
    if valNum(a.size_angle) != valNum(e)
        @assign a size_angle e
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arc.c endAngleArc
@pce function endAngleArc(a::ArcObj, e::PceInt)::status
    size = valNum(e) - valNum(a.start_angle)
    size < 0.0 && (size += 360.0)

    if valNum(a.size_angle) != size
        @assign a size_angle toNum(size)
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arc.c closeArc
@pce function closeArc(a::ArcObj, how::Name)::status
    if a.close != how
        @assign a close how
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# ── specifications ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: arc.c connectAngleArc
@pce function connectAngleArc(a::ArcObj, l1::Line, l2::Line)::status
    is = getIntersectionLine(l1, l2)
    is === nothing && return FAIL  # no intersection

    positionArc(a, is)
    startAngleArc(a, getAngleLine(l1, is))
    endAngleArc(a, getAngleLine(l2, is))
    doneObject(is)

    return SUCCEED
end

# PORT: arc.c pointsArc
@pce function pointsArc(
    a::ArcObj, Sx::PceInt, Sy::PceInt, Ex::PceInt, Ey::PceInt, D::PceInt
)::status
    sx = valInt(Sx)
    sy = valInt(Sy)
    ex = valInt(Ex)
    ey = valInt(Ey)
    d = valInt(D)
    @DEBUG NAME_arc Cprintf("ArcObj %d,%d --> %d,%d (%d)\n", sx, sy, ex, ey, d)

    cx = div(sx + ex + 1, 2)       # center of segment line
    cy = div(sy + ey + 1, 2)

    dx = ex - sx
    dy = ey - sy
    l = isqrtPCE(dx * dx + dy * dy)
    dl = div(l * l, 8 * d) - div(d, 2)
    dx = div(dx * dl, l)
    dy = div(dy * dl, l)

    cx -= dy                       # center of circle
    cy += dx
    radius = isqrtPCE((cx - sx) * (cx - sx) + (cy - sy) * (cy - sy))
    @DEBUG NAME_arc Cprintf("\tcircle from %d,%d, radius %d\n", cx, cy, radius)

    # C: `float start, end, size`
    if ex != cx || ey != cy
        start = Float32(c_atan2(Float64(Float32(cy - ey)), Float64(Float32(ex - cx))))
        start < 0.0 && (start = Float32(2.0 * pi + start))
        start = Float32((start * 180.0) / pi)

        end_ = Float32(c_atan2(Float64(Float32(cy - sy)), Float64(Float32(sx - cx))))
        end_ < 0.0 && (end_ = Float32(2.0 * pi + end_))
        end_ = Float32((end_ * 180.0) / pi)
    else
        start = end_ = 0.0f0
    end
    @DEBUG NAME_arc Cprintf(
        "\t%d --> %d degrees\n",
        unsafe_trunc(Int, (start * 360.0) / (2.0 * pi)),
        unsafe_trunc(Int, (end_ * 360.0) / (2.0 * pi))
    )

    if d < 0
        x = end_
        end_ = start
        start = x
    end

    size = end_ - start
    size < 0.0 && (size = Float32(size + 360.0))

    if d > 0
        start += size
        size = -size
    end

    return setArc(a, toInt(cx), toInt(cy), toInt(radius), start, size)
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: arc.c T_connectAngle as T_connectAngle_arc
const T_connectAngle_arc = ["line", "line"]
# PORT: arc.c T_initialise as T_initialise_arc
const T_initialise_arc = ["radius=[int]", "start=[num]", "size=[num]"]
# PORT: arc.c T_resize as T_resize_arc
const T_resize_arc = ["num", "[num]", "[point]"]
# PORT: arc.c T_points as T_points_arc
const T_points_arc = [
    "start_x=int", "start_y=int", "end_x=int", "end_y=int", "curvature=int"
]
# PORT: arc.c T_geometry as T_geometry_arc
const T_geometry_arc = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: arc.c var_arc
const var_arc = vardecl[
    SV(
        NAME_position, "point", IV_GET | IV_STORE, positionArc,
        NAME_area, "Position of the arc"
    ),
    SV(
        NAME_size, "size", IV_GET | IV_STORE, sizeArc,
        NAME_area, "Size of the ellipse I'm part of"
    ),
    SV(
        NAME_startAngle, "num", IV_GET | IV_STORE, startAngleArc,
        NAME_pie, "Start angle (degrees)"
    ),
    SV(
        NAME_sizeAngle, "num", IV_GET | IV_STORE, sizeAngleArc,
        NAME_pie, "Size (degrees)"
    ),
    SV(
        NAME_close, "{none,pie_slice,chord}", IV_GET | IV_STORE, closeArc,
        NAME_appearance, "How the arc is closed"
    ),
    SV(
        NAME_fill, TYPE_FILL, IV_GET | IV_STORE, fillGraphical,
        NAME_appearance, "Fill pattern for the slice"
    )
]

# PORT: arc.c send_arc
const send_arc = senddecl[
    SM(NAME_compute, 0, nothing, computeArc, DEFAULT, "Compute the bounding box area"),
    SM(NAME_geometry, 4, T_geometry_arc, geometryArc, DEFAULT, "Only move the arc"),
    SM(
        NAME_initialise, 3, T_initialise_arc, initialiseArc,
        DEFAULT, "Create ArcObj from radius, start_angle and size_angle (degrees)"
    ),
    SM(
        NAME_resize, 3, T_resize_arc, resizeArc,
        DEFAULT, "Resize arc with specified factor"
    ),
    SM(
        NAME_connectAngle, 2, T_connectAngle_arc, connectAngleArc,
        NAME_area, "Connect both lines with an angle"
    ),
    SM(NAME_radius, 1, "int", radiusArc, NAME_dimension, "->width and ->height"),
    SM(
        NAME_endAngle, 1, "num", endAngleArc,
        NAME_pie, "Set ->size_angle to argument - <-start_angle"
    ),
    SM(NAME_points, 5, T_points_arc, pointsArc, NAME_tip, "ArcObj between two points")
]

# PORT: arc.c get_arc
const get_arc = getdecl[
    GM(NAME_radius, 0, "int", nothing, getRadiusArc, NAME_area, "Equivalent to <-width"),
    GM(NAME_end, 0, "point", nothing, getEndArc, NAME_tip, "End position of arc"),
    GM(NAME_start, 0, "point", nothing, getStartArc, NAME_tip, "Start position of arc")
]

# PORT: arc.c rc_arc
const rc_arc = classvardecl[RC(NAME_radius, "int", "30", "Default radius")]

# PORT: arc.c arc_termnames
const arc_termnames = Name[NAME_radius, NAME_startAngle, NAME_sizeAngle]

# PORT: arc.c arc_decls
const arc_decls = ClassDecl(var_arc, send_arc, get_arc, rc_arc, 3, arc_termnames)

# PORT: arc.c makeClassArc
@pce function makeClassArc(class::Class)::status
    declareClass(class, arc_decls)

    cloneStyleVariableClass(class, NAME_fill, NAME_reference)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaArc))

    return SUCCEED
end
