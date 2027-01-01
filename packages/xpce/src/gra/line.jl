# UPSTREAM: swipl-devel packages/xpce/src/gra/line.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: line.c DBL_INFINITE
"The slope of a vertical line; glibc defines MAXFLOAT, the largest `float`."
const DBL_INFINITE = Float64(floatmax(Float32))

"The changing static of line.c: `evtol` of inEventAreaLine()."
mutable struct line_state
    evtol::Int
end
const S_line = line_state(-1)

# PORT: line.c initialiseLine
@pce function initialiseLine(
    ln::Line, xa::PceInt, ya::PceInt, xb::PceInt, yb::PceInt, arrows::Name
)::status
    isDefault(xa) && (xa = ZERO)
    isDefault(ya) && (ya = ZERO)
    isDefault(xb) && (xb = ZERO)
    isDefault(yb) && (yb = ZERO)

    @assign ln start_x xa
    @assign ln start_y ya
    @assign ln end_x xb
    @assign ln end_y yb

    initialiseJoint(ln, ZERO, ZERO, ZERO, ZERO, arrows)

    return requestComputeGraphical(ln, DEFAULT)
end

# PORT: line.c area_points
"C's macro sets `x1`, `y1`, `x2`, `y2`; here they are the result."
@inline function area_points(x::Int, y::Int, w::Int, h::Int)::NTuple{4, Int}
    x1 = x
    y1 = y
    x2 = x + w
    x2 += w >= 0 ? -1 : 1
    y2 = y + h
    y2 += h >= 0 ? -1 : 1
    return (x1, y1, x2, y2)
end

# PORT: line.c loadLine
@pce function loadLine(ln::Line, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(ln, fd, def)

    if isNil(ln.start_x)           # convert old (pre-4.9.4) line
        a = ln.area                # representation
        x = valInt(a.x)
        y = valInt(a.y)
        w = valInt(a.w)
        h = valInt(a.h)

        x1, y1, x2, y2 = area_points(x, y, w, h)
        @assign ln start_x toInt(x1)
        @assign ln start_y toInt(y1)
        @assign ln end_x toInt(x2)
        @assign ln end_y toInt(y2)
    end

    return SUCCEED
end

# PORT: line.c adjustFirstArrowLine
@pce function adjustFirstArrowLine(ln::Line)::status
    if notNil(ln.first_arrow)
        av = PceAny[ln.start_x, ln.start_y, ln.end_x, ln.end_y]

        if qadSendv(ln.first_arrow, NAME_points, 4, av)
            @assign ln.first_arrow displayed ON

            return ComputeGraphical(ln.first_arrow)
        end
    end

    return FAIL
end

# PORT: line.c adjustSecondArrowLine
@pce function adjustSecondArrowLine(ln::Line)::status
    if notNil(ln.second_arrow)
        av = PceAny[ln.end_x, ln.end_y, ln.start_x, ln.start_y]

        if qadSendv(ln.second_arrow, NAME_points, 4, av)
            @assign ln.second_arrow displayed ON

            return ComputeGraphical(ln.second_arrow)
        end
    end

    return FAIL
end

# PORT: line.c computeLine
@pce function computeLine(ln::Line)::status
    if notNil(ln.request_compute)
        x1 = valInt(ln.start_x)
        x2 = valInt(ln.end_x)
        y1 = valInt(ln.start_y)
        y2 = valInt(ln.end_y)
        pen = unsafe_trunc(Int, ceil(valNum(ln.pen)))   # pixels covered
        a = ln.area

        if x1 < x2
            x = x1
            w = x2 - x1
        else
            x = x2
            w = x1 - x2
        end
        if y1 < y2
            y = y1
            h = y2 - y1
        else
            y = y2
            h = y1 - y2
        end

        if pen == 1
            w += 1
            h += 1
        elseif pen > 1
            ex = h > 0 ? div(pen * h, w + h) : 0        # h = 0: horizontal line
            ey = w > 0 ? div(pen * w, w + h) : 0        # w = 0: vertical line
            hx = div(ex, 2)
            hy = div(ey, 2)

            x -= hx
            w += ex
            y -= hy
            h += ey
        end

        cap = capExtentGraphical(ln)
        x -= cap
        y -= cap
        w += 2 * cap
        h += 2 * cap

        if ln.selected == ON       # should be solved elsewhere
            x -= 3
            y -= 3
            w += 6
            h += 6
        end

        @CHANGING_GRAPHICAL ln begin
            @assign a x toInt(x)
            @assign a y toInt(y)
            @assign a w toInt(w)
            @assign a h toInt(h)

            adjustFirstArrowLine(ln) && unionNormalisedArea(a, ln.first_arrow.area)
            adjustSecondArrowLine(ln) && unionNormalisedArea(a, ln.second_arrow.area)

            changedEntireImageGraphical(ln)
        end

        @assign ln request_compute NIL
    end

    return SUCCEED
end

# PORT: line.c copyLine
@pce function copyLine(l1::Line, l2::Line)::status
    copyJoint(l1, l2)

    @assign l1 start_x l2.start_x
    @assign l1 start_y l2.start_y
    @assign l1 end_x l2.end_x
    @assign l1 end_y l2.end_y

    return SUCCEED
end

# PORT: line.c RedrawAreaLine
@pce function RedrawAreaLine(ln::Line, a::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)
    x1 = valInt(ln.start_x)
    x2 = valInt(ln.end_x)
    y1 = valInt(ln.start_y)
    y2 = valInt(ln.end_y)
    pen = valNum(ln.pen)

    initialiseDeviceGraphical(ln, x, y, w, h)

    if pen > 0.0
        r_thickness(pen)
        r_dash(ln.texture)
        r_line(x1, y1, x2, y2)
    end

    adjustFirstArrowLine(ln) && RedrawArea(ln.first_arrow, a)
    adjustSecondArrowLine(ln) && RedrawArea(ln.second_arrow, a)

    return RedrawAreaGraphical(ln, a)
end

# PORT: line.c paintSelectedLine
"Assumes device is initialised!"
@pce function paintSelectedLine(ln::Line)::status
    r_complement(valInt(ln.start_x) - 2, valInt(ln.start_y) - 2, 5, 5)
    r_complement(valInt(ln.end_x) - 2, valInt(ln.end_y) - 2, 5, 5)

    return SUCCEED
end

# PORT: line.c geometryLine
@pce function geometryLine(
    ln::Line, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    needcompute = 0
    dx = ZERO
    dy = ZERO

    if notDefault(w)
        @assign ln end_x add(ln.start_x, w)
        needcompute += 1
    end
    if notDefault(h)
        @assign ln end_y add(ln.start_y, h)
        needcompute += 1
    end

    if notDefault(x)
        dx = sub(x, ln.area.x)
        @assign ln start_x add(ln.start_x, dx)
        @assign ln end_x add(ln.end_x, dx)
    end
    if notDefault(y)
        dy = sub(y, ln.area.y)
        @assign ln start_y add(ln.start_y, dy)
        @assign ln end_y add(ln.end_y, dy)
    end

    @CHANGING_GRAPHICAL ln begin
        if needcompute != 0
            requestComputeGraphical(ln, DEFAULT)
        else
            a = ln.area

            @assign a x add(a.x, dx)
            @assign a y add(a.y, dy)
            changedEntireImageGraphical(ln)
        end
    end

    return SUCCEED
end

# PORT: line.c startLine
@pce function startLine(ln::Line, pos::Point)::status
    return pointsLine(ln, pos.x, pos.y, DEFAULT, DEFAULT)
end

# PORT: line.c endLine
@pce function endLine(ln::Line, pos::Point)::status
    return pointsLine(ln, DEFAULT, DEFAULT, pos.x, pos.y)
end

# PORT: line.c startXLine
@pce function startXLine(ln::Line, x::PceInt)::status
    return pointsLine(ln, x, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: line.c startYLine
@pce function startYLine(ln::Line, y::PceInt)::status
    return pointsLine(ln, DEFAULT, y, DEFAULT, DEFAULT)
end

# PORT: line.c endXLine
@pce function endXLine(ln::Line, x::PceInt)::status
    return pointsLine(ln, DEFAULT, DEFAULT, x, DEFAULT)
end

# PORT: line.c endYLine
@pce function endYLine(ln::Line, y::PceInt)::status
    return pointsLine(ln, DEFAULT, DEFAULT, DEFAULT, y)
end

# PORT: line.c getStartLine
@pce function getStartLine(ln::Line)::Union{Nothing, Point}
    return answerObject(GD.ClassPoint, ln.start_x, ln.start_y)
end

# PORT: line.c getEndLine
@pce function getEndLine(ln::Line)::Union{Nothing, Point}
    return answerObject(GD.ClassPoint, ln.end_x, ln.end_y)
end

# PORT: line.c pointsLine
@pce function pointsLine(
    ln::Line, sx::PceInt, sy::PceInt, ex::PceInt, ey::PceInt
)::status
    !isDefault(sx) && @assign ln start_x sx
    !isDefault(sy) && @assign ln start_y sy
    !isDefault(ex) && @assign ln end_x ex
    !isDefault(ey) && @assign ln end_y ey

    return requestComputeGraphical(ln, DEFAULT)
end

# PORT: line.c resizeLine
@pce function resizeLine(ln::Line, xfactor::Num, yfactor::Num, origin::Point)::status
    rxf, ryf = Ref(0.0), Ref(0.0)
    rox = Ref(valInt(ln.area.x))
    roy = Ref(valInt(ln.area.y))

    init_resize_graphical(ln, xfactor, yfactor, origin, rxf, ryf, rox, roy)
    xf, yf = Float32(rxf[]), Float32(ryf[])             # C: float
    ox, oy = rox[], roy[]
    if xf != 1.0 || yf != 1.0
        x1 = ox + rfloat(Float32(valInt(ln.start_x) - ox) * xf)
        x2 = ox + rfloat(Float32(valInt(ln.end_x) - ox) * xf)
        y1 = oy + rfloat(Float32(valInt(ln.start_y) - oy) * yf)
        y2 = oy + rfloat(Float32(valInt(ln.end_y) - oy) * yf)

        @assign ln start_x toInt(x1)
        @assign ln start_y toInt(y1)
        @assign ln end_x toInt(x2)
        @assign ln end_y toInt(y2)

        return requestComputeGraphical(ln, DEFAULT)
    end

    return SUCCEED
end

# PORT: line.c dist
@pce function dist(x1::Int, y1::Int, x2::Int, y2::Int)::Int
    dx = Float64(x2 - x1)
    dy = Float64(y2 - y1)

    return rfloat(sqrt(dx * dx + dy * dy))
end

# PORT: line.c distanceLineToPoint
"""
Calculate the distance between the infinite extended line through (x1, y1) and (x2, y2) to the point (px, py) or, if
`extended` is 0, the distance to the line-segment between the two points.
"""
@pce function distanceLineToPoint(
    x1::Int, y1::Int, x2::Int, y2::Int, px::Int, py::Int, extended::Int
)::Int
    if y1 == y2
        if extended != 0
            return abs(y1 - py)
        else
            if x1 < x2
                px < x1 && return dist(x1, y1, px, py)
                px > x2 && return dist(x2, y2, px, py)
                return abs(y1 - py)
            else
                px < x2 && return dist(x2, y2, px, py)
                px > x1 && return dist(x1, y1, px, py)
                return abs(y1 - py)
            end
        end
    end

    if x1 == x2
        if extended != 0
            return abs(x1 - px)
        else
            if y1 < y2
                py < y1 && return dist(x1, y1, px, py)
                py > y2 && return dist(x2, y2, px, py)
                return abs(x1 - px)
            else
                py < y2 && return dist(x2, y2, px, py)
                py > y1 && return dist(x1, y1, px, py)
                return abs(x1 - px)
            end
        end
    end

    a = Float32(y2 - y1) / Float32(x2 - x1)

    if extended == 0
        xproj = rfloat((px - a * Float32(y1 - py) + a * a * Float32(x1)) / (1.0 + a * a))

        if x1 < x2
            xproj < x1 && return dist(x1, y1, px, py)
            xproj > x2 && return dist(x2, y2, px, py)
            @goto not_extended
        else
            xproj < x2 && return dist(x2, y2, px, py)
            xproj > x1 && return dist(x1, y1, px, py)
            @goto not_extended
        end
    end

    @label not_extended
    return abs(rfloat((Float32(px - x1) * a + Float32(y1 - py)) / sqrt(1.0 + a * a)))
end

# PORT: line.c inEventAreaLine
@pce function inEventAreaLine(ln::Line, x::PceInt, y::PceInt)::status
    if S_line.evtol < 0
        v = getClassVariableValueObject(ln, NAME_eventTolerance)
        S_line.evtol = v !== nothing ? valInt(v) : 5
    end

    d = distanceLineToPoint(
        valInt(ln.start_x), valInt(ln.start_y), valInt(ln.end_x), valInt(ln.end_y),
        valInt(x), valInt(y), false
    )
    d < S_line.evtol && return SUCCEED

    return FAIL
end

# PORT: line.c getDistanceLine
@pce function getDistanceLine(ln::Line, obj::PceAny, segment::BoolObj)::PceInt
    if instanceOfObject(obj, GD.ClassEvent) && notNil(ln.device)
        obj = convert(PceAny, getPositionEvent(obj, ln.device))
        obj === nothing && return nothing
    end

    if instanceOfObject(obj, GD.ClassPoint)
        pt = Point(obj)
        extended = segment != OFF

        return toInt(
            distanceLineToPoint(
                valInt(ln.start_x), valInt(ln.start_y), valInt(ln.end_x), valInt(ln.end_y),
                valInt(pt.x), valInt(pt.y), extended
            )
        )
    else
        gr2 = Graphical(obj)

        return getDistanceArea(ln.area, gr2.area)
    end
end

# PORT: line.c getLengthLine
@pce function getLengthLine(ln::Line)::PceInt
    dx = valInt(ln.end_x) - valInt(ln.start_x)
    dy = valInt(ln.end_y) - valInt(ln.start_y)

    return toInt(isqrtPCE(dx * dx + dy * dy))
end

# PORT: line.c parms_line
"y = a + bx"
@pce function parms_line(ln::Line, a::Ref{Int}, b::Ref{Float64})::Nothing
    x1 = valInt(ln.start_x)
    x2 = valInt(ln.end_x)
    y1 = valInt(ln.start_y)
    y2 = valInt(ln.end_y)

    if x1 == x2
        b[] = DBL_INFINITE         # vertical
        a[] = 0
    else
        b[] = Float64(y2 - y1) / Float64(x2 - x1)
        a[] = y1 - rfloat(b[] * Float64(x1))
    end

    @DEBUG NAME_intersection Cprintf(
        "%d,%d --> %d,%d: y = %d + %2fx\n", x1, y1, x2, y2, a[], b[]
    )
end

# PORT: line.c getIntersectionLine
@pce function getIntersectionLine(l1::Line, l2::Line)::Union{Nothing, Point}
    ra1, rb1 = Ref(0), Ref(0.0)
    ra2, rb2 = Ref(0), Ref(0.0)

    parms_line(l1, ra1, rb1)
    parms_line(l2, ra2, rb2)
    a1, b1, a2, b2 = ra1[], rb1[], ra2[], rb2[]

    b1 == b2 && return nothing     # parallel
    if b1 == DBL_INFINITE          # l1 is vertical
        xx = Float64(valInt(l1.end_x))
        xy = a2 + rfloat(b2 * xx)
    elseif b2 == DBL_INFINITE      # l2 is vertical
        xx = Float64(valInt(l2.end_x))
        xy = a1 + rfloat(b1 * xx)
    else
        xx = Float64(a2 - a1) / (b1 - b2)
        xy = a1 + rfloat(b1 * xx)
    end

    return answerObject(GD.ClassPoint, toInt(rfloat(xx)), toInt(xy))
end

# PORT: line.c getAngleLine
@pce function getAngleLine(ln::Line, p::Point)::Num
    x1 = valInt(ln.start_x)
    x2 = valInt(ln.end_x)
    y1 = valInt(ln.start_y)
    y2 = valInt(ln.end_y)
    rte = false                    # relative-to-end

    if notDefault(p) && get_distance_point(p, x2, y2) < get_distance_point(p, x1, y1)
        rte = true
    end

    if rte
        angle = c_atan2(Float64(y2 - y1), Float64(x1 - x2))
    else
        angle = c_atan2(Float64(y1 - y2), Float64(x2 - x1))
    end
    angle < 0 && (angle = 2.0 * pi + angle)

    angle = (angle * 180.0) / pi

    return toNum(angle)
end

# PORT: line.c normaliseLine
@pce function normaliseLine(ln::Line)::status
    return SUCCEED
end

# PORT: line.c orientationLine
@pce function orientationLine(ln::Line, o::Name)::status
    return SUCCEED
end

# PORT: line.c penLine
@pce function penLine(ln::Line, pen::Num)::status
    valNum(pen) < 0.0 && (pen = ZERO)

    if ln.pen != pen
        @assign ln pen pen

        return requestComputeGraphical(ln, DEFAULT)
    end

    return SUCCEED
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: line.c T_points as T_points_line
const T_points_line = ["start_x=[int]", "start_y=[int]", "end_x=[int]", "end_y=[int]"]
# PORT: line.c T_initialise as T_initialise_line
const T_initialise_line = [
    "start_x=[int]", "start_y=[int]", "end_x=[int]", "end_y=[int]",
    "arrows=[{none,first,second,both}]"
]
# PORT: line.c T_resize as T_resize_line
const T_resize_line = ["factor_x=num", "factor_y=[num]", "origin=[point]"]
# PORT: line.c T_geometry as T_geometry_line
const T_geometry_line = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: line.c T_distance as T_distance_line
const T_distance_line = ["to=graphical|point|event", "segment=[bool]"]

# PORT: line.c var_line
const var_line = vardecl[
    SV(
        NAME_startX, "int", IV_GET | IV_STORE, startXLine,
        NAME_tip, "X of start-point"
    ),
    SV(
        NAME_startY, "int", IV_GET | IV_STORE, startYLine,
        NAME_tip, "Y of start-point"
    ),
    SV(NAME_endX, "int", IV_GET | IV_STORE, endXLine, NAME_tip, "X of end-point"),
    SV(NAME_endY, "int", IV_GET | IV_STORE, endYLine, NAME_tip, "Y of end-point")
]

# PORT: line.c send_line
const send_line = senddecl[
    SM(
        NAME_initialise, 5, T_initialise_line, initialiseLine,
        DEFAULT, "Create line (X1,Y1) - (X2,Y2) with arrows"
    ),
    SM(
        NAME_normalise, 0, nothing, normaliseLine,
        DEFAULT, "Redefined from graphical: no-op"
    ),
    SM(
        NAME_orientation, 1, "{north_west,south_west,north_east,south_east}",
        orientationLine, DEFAULT, "Redefined from graphical: no-op"
    ),
    SM(NAME_compute, 0, nothing, computeLine, NAME_update, "Update <-area of the line"),
    SM(
        NAME_geometry, 4, T_geometry_line, geometryLine,
        NAME_resize, "Define start and vector"
    ),
    SM(NAME_copy, 1, "line", copyLine, NAME_copy, "Copy attributes from other line"),
    SM(NAME_end, 1, "point", endLine, NAME_tip, "Set end-point of line segment"),
    SM(
        NAME_points, 4, T_points_line, pointsLine,
        NAME_tip, "Reconfigure line (X1,Y1) - (X2,Y2)"
    ),
    SM(NAME_start, 1, "point", startLine, NAME_tip, "Set start-point of line segment"),
    SM(
        NAME_resize, 3, T_resize_line, resizeLine,
        NAME_area, "Resize line with specified factor"
    ),
    SM(NAME_pen, 1, "num", penLine, NAME_appearance, "Thickness of drawing pen")
]

# PORT: line.c get_line
const get_line = getdecl[
    GM(
        NAME_angle,
        1,
        "degrees=num",
        "origin=[point]",
        getAngleLine,
        NAME_calculate,
        "Angle"
    ),
    GM(
        NAME_intersection, 1, "point", "with=line", getIntersectionLine,
        NAME_calculate, "Intersection between both infinitely extended lines"
    ),
    GM(
        NAME_length, 0, "int", nothing, getLengthLine,
        NAME_calculate, "Distance between start and end-points"
    ),
    GM(
        NAME_distance, 2, "int", T_distance_line, getDistanceLine,
        NAME_calculate, "Distance between areas or to point"
    ),
    GM(
        NAME_end, 0, "point", nothing, getEndLine,
        NAME_tip, "New point representing end-point"
    ),
    GM(
        NAME_start, 0, "point", nothing, getStartLine,
        NAME_tip, "New point representing start-point"
    )
]

# PORT: line.c rc_line
const rc_line = classvardecl[RC(NAME_selectionHandles, RC_REFINE, "line", nothing)]

# PORT: line.c line_termnames
const line_termnames = Name[NAME_startX, NAME_startY, NAME_endX, NAME_endY, NAME_arrows]

# PORT: line.c line_decls
const line_decls = ClassDecl(var_line, send_line, get_line, rc_line, 5, line_termnames)

# PORT: line.c makeClassLine
@pce function makeClassLine(class::Class)::status
    declareClass(class, line_decls)

    setRedrawFunctionClass(class, SendFunc(RedrawAreaLine))
    setInEventAreaFunctionClass(class, SendFunc(inEventAreaLine))
    setLoadStoreFunctionClass(class, SendFunc(loadLine), nothing)

    return SUCCEED
end
