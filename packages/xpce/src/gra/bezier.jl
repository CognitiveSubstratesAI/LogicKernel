# UPSTREAM: swipl-devel packages/xpce/src/gra/bezier.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: bezier.c MAXPTS
const MAXPTS = 100

"The changing static of bezier.c: `evtol` of inEventAreaBezier()."
mutable struct bezier_state
    evtol::Int
end
const S_bezier = bezier_state(-1)

# Implementation of Quadratic Bezier Curves.  Using algorithm description from:
#
# http://graphics.cs.ucdavis.edu/CAGDNotes/Divide-and-Conquer-Bezier-Curve/Divide-and-Conquer-Bezier-Curve.html
#
# Cubic (using 4 control-points) are described in:
#
# http://muldoon.cipic.ucdavis.edu/CAGDNotes/Cubic-Bezier-Curves/Cubic-Bezier-Curves.html

# PORT: bezier.c initialiseBezier
@pce function initialiseBezier(
    b::Bezier, start::Point, end_::Point, c1::Point, c2::Point
)::status
    initialiseGraphical(b, ZERO, ZERO, ZERO, ZERO)

    isDefault(c2) && (c2 = Point(NIL))

    @assign b start start
    @assign b var"end" end_
    @assign b control1 c1
    @assign b control2 c2

    return requestComputeGraphical(b, DEFAULT)
end

# ── arrows ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: bezier.c adjustFirstArrowBezier
@pce function adjustFirstArrowBezier(b::Bezier)::status
    if notNil(b.first_arrow)
        av = PceAny[b.start.x, b.start.y, b.control1.x, b.control1.y]

        if qadSendv(b.first_arrow, NAME_points, 4, av)
            @assign b.first_arrow displayed ON

            return ComputeGraphical(b.first_arrow)
        end
    end

    return FAIL
end

# PORT: bezier.c adjustSecondArrowBezier
@pce function adjustSecondArrowBezier(b::Bezier)::status
    if notNil(b.second_arrow)
        ref = notNil(b.control2) ? b.control2 : b.control1
        av = PceAny[b.var"end".x, b.var"end".y, ref.x, ref.y]

        if qadSendv(b.second_arrow, NAME_points, 4, av)
            @assign b.second_arrow displayed ON
            return ComputeGraphical(b.second_arrow)
        end
    end

    return FAIL
end

# ── computing ──────────────────────────────────────────────────────────────────────────────────────────────

# C moves `fpoint`s by value.  Here an element is only ever replaced, never changed, so two places may share one.

# PORT: bezier.c shiftpts
@pce function shiftpts(pts::AbstractVector{fpoint}, to::Int, shift::Int)::Nothing
    @DEBUG NAME_bezier Cprintf("Shift to %d\n", to)
    to -= 1
    while to >= shift
        pts[to + 1] = pts[to - shift + 1]
        to -= 1
    end
end

# PORT: bezier.c mkmid
"C's macro sets its first argument; here it is the result."
@inline mkmid(p1::fpoint, p2::fpoint)::fpoint = fpoint(
    (p1.x + p2.x + 1) / 2, (p1.y + p2.y + 1) / 2
)

# PORT: bezier.c splitQuadratic
@pce function splitQuadratic(ptsv::AbstractVector{fpoint}, i::Int, n::Ref{Int})::Bool
    md = 1

    pts = @view ptsv[(i + 1):end]
    m = mkmid(pts[1], pts[3])

    if abs(m.x - pts[2].x) > md || abs(m.y - pts[2].y) > md
        p1 = pts[2]

        n[] = n[] + 2
        shiftpts(pts, n[] - i, 2)

        pts[2] = mkmid(pts[1], p1)
        pts[4] = mkmid(p1, pts[5])
        pts[3] = mkmid(pts[2], pts[4])

        return true
    end

    return false
end

# PORT: bezier.c splitCubic
@pce function splitCubic(ptsv::AbstractVector{fpoint}, i::Int, n::Ref{Int})::Bool
    pts = @view ptsv[(i + 1):end]

    # C passes the doubles to `int` arguments
    x0 = unsafe_trunc(Int, pts[1].x)
    y0 = unsafe_trunc(Int, pts[1].y)
    x3 = unsafe_trunc(Int, pts[4].x)
    y3 = unsafe_trunc(Int, pts[4].y)

    if distanceLineToPoint(
        x0, y0, x3, y3,
        unsafe_trunc(Int, pts[2].x), unsafe_trunc(Int, pts[2].y), true
    ) > 1 ||
        distanceLineToPoint(
        x0, y0, x3, y3,
        unsafe_trunc(Int, pts[3].x), unsafe_trunc(Int, pts[3].y), true
    ) > 1
        p1 = pts[2]
        p2 = pts[3]

        n[] = n[] + 3
        shiftpts(pts, n[] - i, 3)

        p12 = mkmid(p1, p2)
        pts[2] = mkmid(pts[1], p1)
        pts[6] = mkmid(p2, pts[7])
        pts[3] = mkmid(pts[2], p12)
        pts[5] = mkmid(pts[6], p12)
        pts[4] = mkmid(pts[3], pts[5])

        return true
    end

    return false
end

"The `fpoint ptsbuf[MAXPTS]` of C, with room for the points of the last split as well."
bezier_ptsbuf()::Vector{fpoint} = [fpoint(0.0, 0.0) for _ in 1:(2 * MAXPTS)]

# PORT: bezier.c compute_points_bezier
@pce function compute_points_bezier(
    b::Bezier, pts::AbstractVector{fpoint}, mx::Ref{Int}
)::Nothing
    mxpts = mx[]
    p = 0

    pts[p += 1] = fpoint(valNum(b.start.x), valNum(b.start.y))
    pts[p += 1] = fpoint(valNum(b.control1.x), valNum(b.control1.y))
    if notNil(b.control2)
        pts[p += 1] = fpoint(valNum(b.control2.x), valNum(b.control2.y))
    end
    pts[p += 1] = fpoint(valNum(b.var"end".x), valNum(b.var"end".y))

    npts = Ref(p)
    i = 0
    if notNil(b.control2)
        while i <= npts[] - 3
            npts[] >= mxpts - 3 && break
            while splitCubic(pts, i, npts)
            end
            i += 3
        end
    else
        while i <= npts[] - 3
            npts[] >= mxpts - 2 && break
            while splitQuadratic(pts, i, npts)
            end
            i += 2
        end
    end

    mx[] = npts[]
end

# PORT: bezier.c reg
mutable struct reg
    minx::Int
    miny::Int
    maxx::Int
    maxy::Int
end

# PORT: bezier.c include_in_reg
@pce function include_in_reg(r::reg, pt::Point)::Nothing
    px = valInt(pt.x)
    py = valInt(pt.y)

    r.minx = minPCE(r.minx, px)
    r.maxx = maxPCE(r.maxx, px)
    r.miny = minPCE(r.miny, py)
    r.maxy = maxPCE(r.maxy, py)
end

# PORT: bezier.c computeBoundingBoxBezier
@pce function computeBoundingBoxBezier(b::Bezier)::status
    r = reg(1000000, 1000000, -1000000, -10000000)

    if b.selected == ON
        mw = 5
        mh = 5

        include_in_reg(r, b.start)
        include_in_reg(r, b.var"end")
        include_in_reg(r, b.control1)
        notNil(b.control2) && include_in_reg(r, b.control2)

        r.minx -= div(mw + 1, 2)
        r.maxx += div(mw + 1, 2)
        r.miny -= div(mh + 1, 2)
        r.maxy += div(mh + 1, 2)
    else
        pts = bezier_ptsbuf()
        npts = Ref(MAXPTS)

        compute_points_bezier(b, pts, npts)

        for i in 1:npts[]
            pt = pts[i]
            pt.x < r.minx && (r.minx = unsafe_trunc(Int, pt.x))
            pt.x > r.maxx && (r.maxx = unsafe_trunc(Int, pt.x))
            pt.y < r.miny && (r.miny = unsafe_trunc(Int, pt.y))
            pt.y > r.maxy && (r.maxy = unsafe_trunc(Int, pt.y))
        end
    end

    if r.maxx >= r.minx && r.maxy >= r.miny
        pens = div(valInt(b.pen), 2)
        pena = rem(valInt(b.pen), 2) == 0 ? pens : pens + 1

        r.minx -= pens
        r.maxx += pena
        r.miny -= pens
        r.maxy += pena

        @assign b.area x toInt(r.minx)
        @assign b.area y toInt(r.miny)
        @assign b.area w toInt(r.maxx - r.minx)
        @assign b.area h toInt(r.maxy - r.miny)
    else
        clearArea(b.area)
    end

    adjustFirstArrowBezier(b) && unionNormalisedArea(b.area, b.first_arrow.area)
    adjustSecondArrowBezier(b) && unionNormalisedArea(b.area, b.second_arrow.area)

    return SUCCEED
end

# PORT: bezier.c computeBezier
@pce function computeBezier(b::Bezier)::status
    if notNil(b.request_compute)
        @CHANGING_GRAPHICAL b begin
            computeBoundingBoxBezier(b)
            changedEntireImageGraphical(b)
        end

        @assign b request_compute NIL
    end

    return SUCCEED
end

# ── redraw ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: bezier.c RedrawAreaBezier
@pce function RedrawAreaBezier(b::Bezier, a::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)
    start = fpoint(valNum(b.start.x), valNum(b.start.y))
    end_ = fpoint(valNum(b.var"end".x), valNum(b.var"end".y))
    control1 = fpoint(valNum(b.control1.x), valNum(b.control1.y))

    if notNil(b.control2)
        control2 = fpoint(valNum(b.control2.x), valNum(b.control2.y))
    else
        control2 = fpoint(
            (2 * control1.x + end_.x) / 3.0, (2 * control1.y + end_.y) / 3.0
        )
        control1 = fpoint(
            (start.x + 2 * control1.x) / 3.0, (start.y + 2 * control1.y) / 3.0
        )
    end

    initialiseDeviceGraphical(b, x, y, w, h)

    r_thickness(valNum(b.pen))
    r_dash(b.texture)

    r_bezier(start, control1, control2, end_)

    adjustFirstArrowBezier(b) && RedrawArea(b.first_arrow, a)
    adjustSecondArrowBezier(b) && RedrawArea(b.second_arrow, a)

    return RedrawAreaGraphical(b, a)
end

# PORT: bezier.c drawControlPt
@pce function drawControlPt(pt::Point)::Nothing
    bx = valInt(pt.x)
    by = valInt(pt.y)

    r_fill(bx - 2, by - 2, 5, 5, NAME_foreground)
end

# PORT: bezier.c pt_line
@pce function pt_line(p1::Point, p2::Point)::Nothing
    r_line(valInt(p1.x), valInt(p1.y), valInt(p2.x), valInt(p2.y))
end

# PORT: bezier.c paintSelectedBezier
@pce function paintSelectedBezier(b::Bezier)::status
    sw = getWindowGraphical(b)

    if sw !== nothing && sw.selection_feedback == NAME_handles
        x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

        initialiseDeviceGraphical(b, x, y, w, h)
        drawControlPt(b.start)
        drawControlPt(b.control1)
        notNil(b.control2) && drawControlPt(b.control2)
        drawControlPt(b.var"end")

        # draw lines
        r_dash(NAME_dotted)
        r_thickness(1)
        pt_line(b.start, b.control1)
        if notNil(b.control2)
            pt_line(b.control1, b.control2)
            pt_line(b.control2, b.var"end")
        else
            pt_line(b.control1, b.var"end")
        end

        return SUCCEED
    else
        return paintSelectedGraphical(b)
    end
end

# ── properties ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: bezier.c startBezier
@pce function startBezier(b::Bezier, pt::Point)::status
    return assignGraphical(b, NAME_start, pt)
end

# PORT: bezier.c control1Bezier
@pce function control1Bezier(b::Bezier, pt::Point)::status
    return assignGraphical(b, NAME_control1, pt)
end

# PORT: bezier.c control2Bezier
@pce function control2Bezier(b::Bezier, pt::Point)::status
    return assignGraphical(b, NAME_control2, pt)
end

# PORT: bezier.c endBezier
@pce function endBezier(b::Bezier, pt::Point)::status
    return assignGraphical(b, NAME_end, pt)
end

# PORT: bezier.c pointsBezier
@pce function pointsBezier(
    b::Bezier, sx::PceInt, sy::PceInt, ex::PceInt, ey::PceInt
)::status
    @assign b.start x sx
    @assign b.start y sy
    @assign b.var"end" x ex
    @assign b.var"end" y ey

    requestComputeGraphical(b, DEFAULT)

    @CHANGING_GRAPHICAL b begin
        ComputeGraphical(b)
        changedEntireImageGraphical(b)
    end

    return SUCCEED
end

# PORT: bezier.c selectedBezier
@pce function selectedBezier(b::Bezier, val::BoolObj)::status
    return assignGraphical(b, NAME_selected, val)
end

# ── path integration ───────────────────────────────────────────────────────────────────────────────────────

# PORT: bezier.c setPointBezier
@pce function setPointBezier(b::Bezier, pt::Point, x::PceInt, y::PceInt)::status
    setPoint(pt, x, y)

    return requestComputeGraphical(b, DEFAULT)
end

# PORT: bezier.c closerPoint
@pce function closerPoint(pt::Point, pos::Point, best::Ref{Int}, r::Ref{Point})::Nothing
    d = valInt(getDistancePoint(pt, pos))

    if d < best[]
        best[] = d
        r[] = pt
    end
end

# PORT: bezier.c getPointBezier
@pce function getPointBezier(
    b::Bezier, pos::Point, dist::PceInt
)::Union{Nothing, Point}
    if instanceOfObject(pos, GD.ClassEvent) && notNil(b.device)
        pos = getPositionEvent(pos, b.device)
    end

    isDefault(dist) && (dist = toInt(10))               # TBD

    bestd = Ref(valInt(getDistancePoint(b.start, pos)))
    rval = Ref{Point}(b.start)
    closerPoint(b.var"end", pos, bestd, rval)
    closerPoint(b.control1, pos, bestd, rval)
    notNil(b.control2) && closerPoint(b.control2, pos, bestd, rval)

    notNil(rval[]) && bestd[] < valInt(dist) && return rval[]

    return nothing
end

# ── moving ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: bezier.c geometryBezier
@pce function geometryBezier(
    b::Bezier, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(x) || notDefault(y)
        ComputeGraphical(b)
        dx = notDefault(x) ? sub(x, b.area.x) : ZERO
        dy = notDefault(y) ? sub(y, b.area.y) : ZERO

        if dx != ZERO || dy != ZERO
            offsetPoint(b.start, dx, dy)
            offsetPoint(b.var"end", dx, dy)
            offsetPoint(b.control1, dx, dy)
            notNil(b.control2) && offsetPoint(b.control2, dx, dy)

            @CHANGING_GRAPHICAL b begin
                @assign b.area x add(b.area.x, dx)
                @assign b.area y add(b.area.y, dy)
            end
        end
    end

    return SUCCEED
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: bezier.c T_initialise as T_initialise_bezier
const T_initialise_bezier = [
    "start=point", "end=point", "control1=point", "control2=[point]*"
]
# PORT: bezier.c T_points as T_points_bezier
const T_points_bezier = ["start_x=int", "start_y=int", "end_x=int", "end_y=int"]
# PORT: bezier.c T_geometry as T_geometry_bezier
const T_geometry_bezier = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: bezier.c T_setPoint as T_setPoint_bezier
const T_setPoint_bezier = ["point=point", "x=[int]", "y=[int]"]
# PORT: bezier.c T_point as T_point_bezier
const T_point_bezier = ["near=point|event", "max_distance=[int]"]

# PORT: bezier.c var_bezier
const var_bezier = vardecl[
    SV(
        NAME_start, "point", IV_GET | IV_STORE, startBezier,
        NAME_tip, "Start point of Bezier curve"
    ),
    SV(
        NAME_end, "point", IV_GET | IV_STORE, endBezier,
        NAME_tip, "End point of Bezier curve"
    ),
    SV(
        NAME_control1, "point", IV_GET | IV_STORE, control1Bezier,
        NAME_appearance, "1st Control-point of the Bezier curve"
    ),
    SV(
        NAME_control2, "point*", IV_GET | IV_STORE, control2Bezier,
        NAME_appearance, "2nd Control-point of the Bezier curve"
    )
]

# PORT: bezier.c send_bezier
const send_bezier = senddecl[
    SM(
        NAME_initialise, 4, T_initialise_bezier, initialiseBezier,
        DEFAULT, "Create bezier from start, control and end"
    ),
    SM(NAME_compute, 0, nothing, computeBezier, DEFAULT, "Recompute area"),
    SM(
        NAME_geometry, 4, T_geometry_bezier, geometryBezier,
        DEFAULT, "Move the Bezier curve"
    ),
    SM(
        NAME_paintSelected, 0, nothing, paintSelectedBezier,
        NAME_appearance, "Paint inverted drops on control-points"
    ),
    SM(NAME_points, 4, T_points_bezier, pointsBezier, NAME_tip, "Set start- and end-point"),
    SM(
        NAME_setPoint, 3, T_setPoint_bezier, setPointBezier,
        NAME_points, "Move (member) point to (X, Y)"
    ),
    SM(NAME_selected, 1, "bool", selectedBezier, NAME_selection, "If @on, I'm selected")
]

# PORT: bezier.c get_bezier
const get_bezier = getdecl[
    GM(
    NAME_point, 2, "point", T_point_bezier, getPointBezier, NAME_event, "Find closest point"
),
]

# PORT: bezier.c rc_bezier
const rc_bezier = nothing

# PORT: bezier.c bezier_termnames
const bezier_termnames = Name[NAME_start, NAME_end, NAME_control1, NAME_control2]

# PORT: bezier.c bezier_decls
const bezier_decls = ClassDecl(
    var_bezier, send_bezier, get_bezier, rc_bezier, 4, bezier_termnames
)

# PORT: bezier.c inEventAreaBezier
"""
Point-in-shape test for events.  Bezier's default bounding box is usually much larger than the actual curve; testing
against the flat bounding box makes it hard to click precisely on the curve.  Flatten the curve to a polyline (via
compute_points_bezier), then test the event point against each segment using distanceLineToPoint.  Passes if any segment
is within the class's `event_tolerance' (default 5 pixels, same as class line).
"""
@pce function inEventAreaBezier(b::Bezier, xc::PceInt, yc::PceInt)::status
    pts = bezier_ptsbuf()
    npts = Ref(MAXPTS)
    px = valInt(xc)
    py = valInt(yc)

    if S_bezier.evtol < 0
        v = getClassVariableValueObject(b, NAME_eventTolerance)
        S_bezier.evtol = v !== nothing ? valInt(v) : 5
    end

    compute_points_bezier(b, pts, npts)

    for i in 1:(npts[] - 1)
        d = distanceLineToPoint(
            rfloat(pts[i].x), rfloat(pts[i].y), rfloat(pts[i + 1].x), rfloat(pts[i + 1].y),
            px, py, false
        )
        d < S_bezier.evtol && return SUCCEED
    end

    return FAIL
end

# PORT: bezier.c makeClassBezier
@pce function makeClassBezier(class::Class)::status
    declareClass(class, bezier_decls)

    setRedrawFunctionClass(class, SendFunc(RedrawAreaBezier))
    setInEventAreaFunctionClass(class, SendFunc(inEventAreaBezier))

    return SUCCEED
end
