# UPSTREAM: swipl-devel packages/xpce/src/gra/path.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The changing static of path.c: `evtol` of inEventAreaPath()."
mutable struct path_state
    evtol::Int
end
const S_path = path_state(-1)

# PORT: path.c initialisePath
@pce function initialisePath(
    p::Path, kind::Name, radius_or_interval::PceInt, points::Chain
)::status
    isDefault(kind) && (kind = NAME_poly)

    @assign p radius ZERO          # defaults
    @assign p intervals getClassVariableValueObject(p, NAME_intervals)

    if kind == NAME_poly
        notDefault(radius_or_interval) && @assign p radius radius_or_interval
    else                           # if kind == NAME_smooth
        notDefault(radius_or_interval) && @assign p intervals radius_or_interval
    end

    initialiseGraphical(p, ZERO, ZERO, ZERO, ZERO)
    @assign p offset newObject(GD.ClassPoint)
    @assign p kind kind
    @assign p points newObject(GD.ClassChain)
    @assign p interpolation NIL
    @assign p fill NIL
    @assign p closed OFF
    @assign p fill_rule NAME_winding
    @assign p event_area NAME_auto

    notDefault(points) && sendPCE(p, NAME_points, points)

    return SUCCEED
end

# The points we draw: the interpolated ones for a smooth path.  The radius only applies to `poly' paths.

# PORT: path.c path_chain
@pce function path_chain(p::Path)::Chain
    return p.kind == NAME_smooth ? p.interpolation : p.points
end

# PORT: path.c path_radius
@pce function path_radius(p::Path)::Float64
    return p.kind == NAME_smooth ? 0.0 : valNum(p.radius)
end

# PORT: path.c path_drawable
@pce function path_drawable(p::Path)::Bool
    ch = path_chain(p)

    return notNil(ch) && valInt(ch.size) >= 2
end

# ── arrows ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: path.c adjustArrowPath
@pce function adjustArrowPath(p::Path, arrow::Graphical, first::Bool)::status
    tx, ty, rx, ry = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

    if notNil(arrow) && path_drawable(p) &&
        r_path_end(
            path_chain(p), path_radius(p), p.closed == ON, first, tx, ty, rx, ry
        )
        ox = valNum(p.offset.x)
        oy = valNum(p.offset.y)
        av = PceAny[toNum(tx[] + ox), toNum(ty[] + oy), toNum(rx[] + ox), toNum(ry[] + oy)]

        if qadSendv(arrow, NAME_points, 4, av)
            @assign arrow displayed ON                  # else RedrawArea() skips it
            return ComputeGraphical(arrow)
        end
    end

    return FAIL
end

# PORT: path.c adjustFirstArrowPath
@pce function adjustFirstArrowPath(p::Path)::status
    return adjustArrowPath(p, p.first_arrow, true)
end

# PORT: path.c adjustSecondArrowPath
@pce function adjustSecondArrowPath(p::Path)::status
    return adjustArrowPath(p, p.second_arrow, false)
end

# ── redraw ─────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: path.c RedrawAreaPath
@pce function RedrawAreaPath(p::Path, a::Area)::status
    if valInt(getSizeChain(p.points)) >= 2
        x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

        initialiseDeviceGraphical(p, x, y, w, h)
        ox = x[] - valNum(p.area.x) + valNum(p.offset.x)
        oy = y[] - valNum(p.area.y) + valNum(p.offset.y)

        r_thickness(valNum(p.pen))
        r_dash(p.texture)
        if path_drawable(p)
            r_path(
                path_chain(p), ox, oy, path_radius(p), p.closed == ON, p.fill, p.fill_rule
            )
        end

        if notNil(p.mark)
            i = p.mark
            iw = valInt(i.size.w)
            ih = valInt(i.size.h)
            iw2 = div(iw + 1, 2)
            ih2 = div(ih + 1, 2)

            @for_cell cell_ p.points begin
                pt = Point(cell_.value)

                r_image(
                    i, 0, 0,
                    unsafe_trunc(Int, round(valNum(pt.x) + ox)) - iw2,
                    unsafe_trunc(Int, round(valNum(pt.y) + oy)) - ih2,
                    iw, ih
                )
            end
        end

        adjustFirstArrowPath(p) && RedrawArea(p.first_arrow, a)
        adjustSecondArrowPath(p) && RedrawArea(p.second_arrow, a)
    end

    return RedrawAreaGraphical(p, a)
end

# PORT: path.c paintSelectedPath
@pce function paintSelectedPath(p::Path)::status
    sw = getWindowGraphical(p)

    if sw !== nothing && sw.selection_feedback == NAME_handles
        x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

        initialiseDeviceGraphical(p, x, y, w, h)
        ox = x[] - valInt(p.area.x) + valInt(p.offset.x)
        oy = y[] - valInt(p.area.y) + valInt(p.offset.y)

        @for_cell cell_ p.points begin
            pt = Point(cell_.value)
            bx = valInt(pt.x)
            by = valInt(pt.y)

            r_fill(bx - 2 + ox, by - 2 + oy, 5, 5, NAME_foreground)
        end

        return SUCCEED
    else
        return paintSelectedGraphical(p)
    end
end

# PORT: path.c computePath
@pce function computePath(p::Path)::status
    if notNil(p.request_compute)
        @CHANGING_GRAPHICAL p begin
            if p.kind == NAME_smooth
                smooth_path(p)
            else
                @assign p interpolation NIL
            end
            computeBoundingBoxPath(p)
            changedEntireImageGraphical(p)
        end

        @assign p request_compute NIL
    end

    return SUCCEED
end

# PORT: path.c computeBoundingBoxPath
"""
The area is the box around the points, extended for the marks, selection handles and pen as it always was, joined with
what Cairo says the drawing covers.  The latter is needed for curves and arcs, which leave the box of their points, and
for mitered corners.
"""
@pce function computeBoundingBoxPath(p::Path)::status
    points = path_chain(p)
    minx = miny = Inf
    maxx = maxy = -Inf

    isNil(points) && (points = p.points)

    @for_cell cell_ points begin
        pt = Point(cell_.value)
        px = valNum(pt.x)
        py = valNum(pt.y)

        px < minx && (minx = px)
        px > maxx && (maxx = px)
        py < miny && (miny = py)
        py > maxy && (maxy = py)
    end

    if notNil(p.mark) || p.selected == ON
        mw = 0
        mh = 0

        if notNil(p.mark)
            mw = valInt(p.mark.size.w)
            mh = valInt(p.mark.size.h)
        end
        if p.selected == ON        # selection bubbles
            mw = maxPCE(mw, 5)
            mh = maxPCE(mh, 5)
        end

        minx -= div(mw + 1, 2)
        maxx += div(mw + 1, 2)
        miny -= div(mh + 1, 2)
        maxy += div(mh + 1, 2)
    end

    if maxx >= minx && maxy >= miny
        pen = valNum(p.pen)
        pens = floor(pen / 2.0)
        pena = pen - pens
        x1, y1, x2, y2 = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

        minx -= pens
        maxx += pena
        miny -= pens
        maxy += pena

        if path_drawable(p) && r_path_extents(
            points, path_radius(p), p.closed == ON, pen, p.texture, x1, y1, x2, y2
        )
            x1[] < minx && (minx = x1[])
            y1[] < miny && (miny = y1[])
            x2[] > maxx && (maxx = x2[])
            y2[] > maxy && (maxy = y2[])
        end

        minx = floor(minx + valNum(p.offset.x))
        miny = floor(miny + valNum(p.offset.y))
        maxx = ceil(maxx + valNum(p.offset.x))
        maxy = ceil(maxy + valNum(p.offset.y))

        @assign p.area x toNum(minx)
        @assign p.area y toNum(miny)
        @assign p.area w toNum(maxx - minx)
        @assign p.area h toNum(maxy - miny)
    else
        clearArea(p.area)
    end

    adjustFirstArrowPath(p) && unionNormalisedArea(p.area, p.first_arrow.area)
    adjustSecondArrowPath(p) && unionNormalisedArea(p.area, p.second_arrow.area)

    return SUCCEED
end

# ── smoothing ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: path.c smooth_path
"""
The routine smooth_path() will create a chain of points describing a smooth curve and assign this to p->interpolation.
For this purpose it uses the routine curve_fit.
"""
@pce function smooth_path(p::Path)::Nothing
    npoints = valInt(getSizeChain(p.points))
    intervals = valInt(p.intervals)
    px = 1000000
    py = 10000000

    p.closed == ON && (npoints += 1)

    # C reserves one more and starts at index 1, as Julia does
    x = Vector{Float32}(undef, npoints)
    y = Vector{Float32}(undef, npoints)

    npoints = 0
    @for_cell cell_ p.points begin
        pos = Point(cell_.value)

        if valInt(pos.x) != px || valInt(pos.y) != py
            px = valInt(pos.x)
            py = valInt(pos.y)

            x[npoints + 1] = Float32(px)
            y[npoints + 1] = Float32(py)

            npoints += 1
        end
    end

    if p.closed == ON && notNil(p.points.head)          # Close the path?
        pos = Point(p.points.head.value)

        if valInt(pos.x) != px || valInt(pos.y) != py
            px = valInt(pos.x)
            py = valInt(pos.y)

            x[npoints + 1] = Float32(px)
            y[npoints + 1] = Float32(py)

            npoints += 1
        end
    end

    if npoints < 2 || intervals < 1
        if notNil(p.interpolation)
            clearChain(p.interpolation)
        else
            @assign p interpolation newObject(GD.ClassChain)
        end

        return nothing
    end

    ipoints = (npoints - 1) * intervals + 1             # interpolation points

    # The routine curvefit was adapted from FORTRAN code, in FORTRAN array indices run from 1 to n, in C they run from 0 to
    # n-1.
    u = Vector{Float32}(undef, ipoints)
    v = Vector{Float32}(undef, ipoints)

    curve_fit(x, y, npoints, u, v, ipoints, intervals)
    points_to_path(p, u, v, ipoints)
end

# PORT: path.c curve_fit
"""
The algorithm used in the routine curvefit is based on the algorithm described in

    A new method of interpolation and smooth curve fitting
    based on local procedures.
    by : Hiroshi Akima, ESSA Research Laboratories, Boulder, Colorado.
    [ Journal of the ACM, Vol. 17, October 1970, pp. 589-602 ]

A FORTRAN implementation of this algorithm is described in

    Algorithm 433 -- Interpolation and smooth curve fitting
    based on local procedures.
    by : Hiroshi Akima.
    [ CACM, Vol. 15, October 1972, pp. 914-918 ]

The implementation used in the routine curvefit is a direct translation of the above.  The variables are C's `float`:
each assignment rounds to single precision.
"""
@pce function curve_fit(
    x::AbstractVector{Float32}, y::AbstractVector{Float32}, ii::Int,
    u::AbstractVector{Float32}, v::AbstractVector{Float32}, jj::Int, intervals::Int
)::Nothing
    l0 = ii
    lm1 = ii - 1
    m0 = intervals
    mm1 = intervals - 1
    n0 = jj
    a1::Float32 = 0.0f0
    a2::Float32 = 0.0f0
    a3::Float32 = 0.0f0
    a4::Float32 = 0.0f0
    b1::Float32 = 0.0f0
    b2::Float32 = 0.0f0
    b3::Float32 = 0.0f0
    b4::Float32 = 0.0f0
    x2::Float32 = 0.0f0
    x3::Float32 = 0.0f0
    x4::Float32 = 0.0f0
    x5::Float32 = 0.0f0
    y2::Float32 = 0.0f0
    y3::Float32 = 0.0f0
    y4::Float32 = 0.0f0
    y5::Float32 = 0.0f0
    sin2::Float32 = 0.0f0
    sin3::Float32 = 0.0f0
    cos2::Float32 = 0.0f0
    cos3::Float32 = 0.0f0
    p1::Float32 = 0.0f0
    r::Float32 = 0.0f0
    rm::Float32 = 0.0f0
    q1::Float32 = 0.0f0
    q2::Float32 = 0.0f0
    q3::Float32 = 0.0f0

    # fill the exact points
    k = n0 + m0
    i = l0 + 1
    for _ in 1:l0
        k -= m0
        i -= 1
        u[k] = x[i]
        v[k] = y[i]
        @DEBUG NAME_path Cprintf("(%f %f) at %d (from %d)\n", u[k], v[k], k, i)
    end
    rm = 1.0 / Float32(m0)
    k5 = m0 + 1

    for i in 1:l0
        if i > 1
            x2 = x3
            y2 = y3
            x3 = x4
            y3 = y4
            x4 = x5
            y4 = y5
            a1 = a2
            b1 = b2
            a2 = a3
            b2 = b3
            a3 = a4
            b3 = b4
            if i >= lm1
                a4 = a3 + a3 - a2
                b4 = b3 + b3 - b2
            else
                k5 += m0
                x5 = u[k5]
                y5 = v[k5]
                a4 = x5 - x4
                b4 = y5 - y4
            end
            cos2 = cos3
            sin2 = sin3
        else
            x3 = u[1]
            y3 = v[1]
            x4 = u[m0 + 1]
            y4 = v[m0 + 1]
            a3 = x4 - x3
            b3 = y4 - y3
            if l0 != 2
                k5 += m0
                x5 = u[k5]
                y5 = v[k5]
                a4 = x5 - x4
                b4 = y5 - y4
            else
                a4 = a3
                y4 = y3
            end
            a2 = a3 + a3 - a4
            a1 = a2 + a2 - a3
            b2 = b3 + b3 - b4
            b1 = b2 + b2 - b3
        end

        q2 = abs(a3 * b4 - a4 * b3)
        q3 = abs(a1 * b2 - a2 * b1)
        if q2 + q3 == 0.0
            q2 = sqrt(Float64(a3 * a3 + b3 * b3))
            q3 = sqrt(Float64(a2 * a2 + b2 * b2))
        end

        cos3 = q2 * a2 + q3 * a3
        sin3 = q2 * b2 + q3 * b3
        r = cos3 * cos3 + sin3 * sin3

        if r != 0.0
            r = sqrt(Float64(r))
            cos3 = cos3 / r
            sin3 = sin3 / r
        end

        if i - 1 > 0
            r = sqrt(Float64(a2 * a2 + b2 * b2))
            @DEBUG NAME_path Cprintf("a2 = %f; b2 = %f --> r = %f\n", a2, b2, r)
            @DEBUG NAME_path Cprintf(
                "cos2 = %f, cos3 = %f, sin2 = %f, sin3 = %f\n", cos2, cos3, sin2, sin3
            )
            p1 = r * cos2
            a1 = 3.0 * a2 - r * (cos2 + cos2 + cos3)
            b1 = a2 - p1 - a1
            q1 = r * sin2
            q2 = 3.0 * b2 - r * (sin2 + sin2 + sin3)
            q3 = b2 - q1 - q2
            r = 0.0
            @DEBUG NAME_path Cprintf(
                "p1=%f, a1=%f, b1=%f, q1=%f, q2=%f, q3=%f\n", p1, a1, b1, q1, q2, q3
            )
            for _ in 1:mm1
                k += 1
                r += rm
                u[k] = x2 + r * (p1 + r * (a1 + r * b1))
                v[k] = y2 + r * (q1 + r * (q2 + r * q3))
                @DEBUG NAME_path Cprintf(
                    "k = %d, r=%f, u[k] = %f, v[k] = %f\n", k, r, u[k], v[k]
                )
            end
            k += 1
        end
    end
end

# PORT: path.c points_to_path
@pce function points_to_path(
    p::Path, x::AbstractVector{Float32}, y::AbstractVector{Float32}, n::Int
)::Nothing
    if isNil(p.interpolation)
        @assign p interpolation newObject(GD.ClassChain)
    else
        clearChain(p.interpolation)
    end

    X = Y = 1000000
    for i in 1:n
        ix = rfloat(x[i])
        iy = rfloat(y[i])

        ix == X && iy == Y && continue
        X = ix
        Y = iy

        appendChain(p.interpolation, newObject(GD.ClassPoint, toInt(X), toInt(Y)))
    end
end

# ── editting ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: path.c clearPath
@pce function clearPath(p::Path)::status
    clearChain(p.points)
    return requestComputeGraphical(p, DEFAULT)
end

# PORT: path.c pointsPath
@pce function pointsPath(p::Path, points::Chain)::status
    if p.points != points
        TypePoint = nameToType(NAME_point)

        @for_cell cell_ points begin
            if !instanceOfObject(cell_.value, GD.ClassPoint)
                pt = checkType(cell_.value, TypePoint, p)

                if pt !== nothing
                    cellValueChain(points, PointerToInt(cell_), pt)
                else
                    return errorPce(cell_.value, NAME_unexpectedType, TypePoint)
                end
            end
        end

        @assign p points points
        requestComputeGraphical(p, DEFAULT)
    end

    return SUCCEED
end

# PORT: path.c appendPath
@pce function appendPath(p::Path, pt::Point)::status
    appendChain(p.points, pt)
    return requestComputeGraphical(p, DEFAULT)
end

# PORT: path.c deletePath
@pce function deletePath(p::Path, pt::Point)::status
    deleteChain(p.points, pt) && return requestComputeGraphical(p, DEFAULT)

    return FAIL
end

# PORT: path.c insertPath
@pce function insertPath(p::Path, pt::Point, after::Point)::status
    insertAfterChain(p.points, pt, after) && return requestComputeGraphical(p, DEFAULT)

    return FAIL
end

# PORT: path.c intervalsPath
@pce function intervalsPath(p::Path, i::PceInt)::status
    if p.intervals != i
        @assign p intervals i
        requestComputeGraphical(p, DEFAULT)
    end

    return SUCCEED
end

# PORT: path.c closedPath
@pce function closedPath(p::Path, val::BoolObj)::status
    if val != p.closed
        @assign p closed val
        return requestComputeGraphical(p, DEFAULT)
    end

    return SUCCEED
end

# PORT: path.c markPath
@pce function markPath(p::Path, mark::Image)::status
    if mark != p.mark
        @assign p mark mark
        return requestComputeGraphical(p, DEFAULT)
    end

    return SUCCEED
end

# PORT: path.c radiusPath
@pce function radiusPath(p::Path, r::PceInt)::status
    if r != p.radius
        @CHANGING_GRAPHICAL p begin
            @assign p radius r
            changedEntireImageGraphical(p)
        end
    end

    return SUCCEED
end

# PORT: path.c fillRulePath
@pce function fillRulePath(p::Path, rule::Name)::status
    if p.fill_rule != rule
        @CHANGING_GRAPHICAL p begin
            @assign p fill_rule rule
            changedEntireImageGraphical(p)
        end
    end

    return SUCCEED
end

# PORT: path.c kindPath
@pce function kindPath(p::Path, kind::Name)::status
    p.kind == kind && return SUCCEED

    @assign p kind kind
    requestComputeGraphical(p, DEFAULT)

    return SUCCEED
end

# PORT: path.c setPointPath
@pce function setPointPath(p::Path, pt::Point, x::PceInt, y::PceInt)::status
    setPoint(pt, x, y)

    return requestComputeGraphical(p, DEFAULT)
end

# PORT: path.c getRadiusOrIntervalPath
@pce function getRadiusOrIntervalPath(p::Path)::PceAny
    return p.kind == NAME_smooth ? p.intervals : p.radius
end

# ── transformation ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: path.c transformPathCoord
@pce function transformPathCoord(
    pt::Point, sx::Float64, tx::Float64, sy::Float64, ty::Float64
)::Nothing
    @assign pt x toNum(valNum(pt.x) * sx + tx)
    @assign pt y toNum(valNum(pt.y) * sy + ty)
end

# PORT: path.c transformArcPoint
"""
Scale the ellipse of an arc by sx,sy.  If the scaling is not uniform the image of a rotated ellipse is an ellipse with
other axes and rotation, which we find from the singular value decomposition of diag(sx,sy)*R(rotation)*diag(rx,ry).
Mirroring reverses the sweep.
"""
@pce function transformArcPoint(ap::ArcPoint, sx::Float64, sy::Float64)::Nothing
    rx = valNum(ap.rx)
    ry = valNum(ap.ry)

    if sx == sy && sx > 0.0
        rx *= sx
        ry *= sx
    else
        phi = valNum(ap.rotation) * pi / 180.0
        a = sx * c_cos(phi) * rx
        b = -sx * c_sin(phi) * ry
        c = sy * c_sin(phi) * rx
        d = sy * c_cos(phi) * ry
        E = (a + d) / 2.0
        F = (a - d) / 2.0
        G = (c + b) / 2.0
        H = (c - b) / 2.0
        Q = c_hypot(E, H)
        R = c_hypot(F, G)

        rx = Q + R
        ry = abs(Q - R)
        phi = (c_atan2(H, E) + c_atan2(G, F)) / 2.0
        @assign ap rotation toNum(phi * 180.0 / pi)
        if sx * sy < 0.0
            @assign ap sweep (ap.sweep == ON ? OFF : ON)
        end
    end

    @assign ap rx toNum(rx)
    @assign ap ry toNum(ry)
end

# PORT: path.c transformPathPoints
"""
Map all coordinates of the points to x' = sx*x+tx, y' = sy*y+ty.  This includes the control points of curves and the
ellipses of arcs.
"""
@pce function transformPathPoints(
    points::Chain, sx::Float64, tx::Float64, sy::Float64, ty::Float64
)::Nothing
    @for_cell cell_ points begin
        pt = Point(cell_.value)

        transformPathCoord(pt, sx, tx, sy, ty)
        if instanceOfObject(pt, GD.ClassCurvePoint)
            cp = CurvePoint(pt)

            transformPathCoord(cp.control1, sx, tx, sy, ty)
            notNil(cp.control2) && transformPathCoord(cp.control2, sx, tx, sy, ty)
        elseif instanceOfObject(pt, GD.ClassArcPoint) && (sx != 1.0 || sy != 1.0)
            transformArcPoint(pt, sx, sy)
        end
    end
end

# PORT: path.c translatePath
@pce function translatePath(p::Path, dx::Float64, dy::Float64)::Nothing
    transformPathPoints(p.points, 1.0, dx, 1.0, dy)
    if notNil(p.interpolation)
        transformPathPoints(p.interpolation, 1.0, dx, 1.0, dy)
    end
end

# PORT: path.c geometryPath
@pce function geometryPath(
    p::Path, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    ComputeGraphical(p)
    ox = valNum(p.area.x)
    oy = valNum(p.area.y)
    ow = p.area.w
    oh = p.area.h

    @CHANGING_GRAPHICAL p begin
        if ow == ZERO || oh == ZERO                     # empty path
            setArea(p.area, x, y, ow, oh)
        else
            setArea(p.area, x, y, w, h)
            ax = valNum(p.area.x)
            ay = valNum(p.area.y)
            ooffx = valNum(p.offset.x)
            ooffy = valNum(p.offset.y)
            offx = ooffx + ax - ox
            offy = ooffy + ay - oy
            xf = valNum(p.area.w) / valNum(ow)
            yf = valNum(p.area.h) / valNum(oh)

            @assign p.offset x toNum(offx)
            @assign p.offset y toNum(offy)
            if xf != 1.0 || yf != 1.0                   # only the offset moves otherwise
                transformPathPoints(
                    p.points,
                    xf, ax - (ox - ooffx) * xf - offx, yf, ay - (oy - ooffy) * yf - offy
                )
                p.kind == NAME_smooth && notNil(p.interpolation) && smooth_path(p)
            end
        end
    end

    return SUCCEED
end

# PORT: path.c relativeMovePath
@pce function relativeMovePath(p::Path, diff::Point, method::Name)::status
    dx = diff.x
    dy = diff.y

    if dx != ZERO || dy != ZERO
        @CHANGING_GRAPHICAL p begin
            @assign p.area x add(p.area.x, dx)
            @assign p.area y add(p.area.y, dy)

            if method == NAME_points
                translatePath(p, valNum(dx), valNum(dy))
            else
                offsetPoint(p.offset, dx, dy)
            end
        end
    end

    return SUCCEED
end

# PORT: path.c referencePath
@pce function referencePath(p::Path, r::Point)::status
    a = p.area

    if isDefault(r)
        rx = valNum(a.x)
        ry = valNum(a.y)
    else
        rx = valNum(r.x)
        ry = valNum(r.y)
    end

    dx = valNum(p.offset.x) - rx
    dy = valNum(p.offset.y) - ry

    if dx != 0.0 || dy != 0.0
        @assign p.offset x toNum(rx)
        @assign p.offset y toNum(ry)
        translatePath(p, dx, dy)
    end

    return SUCCEED
end

# PORT: path.c resizePath
@pce function resizePath(p::Path, xfactor::Num, yfactor::Num, origin::Point)::status
    rxf, ryf = Ref(0.0), Ref(0.0)                       # C: float; they hold single precision
    rox = Ref(valInt(p.area.x))
    roy = Ref(valInt(p.area.y))
    offx = valNum(p.offset.x)
    offy = valNum(p.offset.y)

    init_resize_graphical(p, xfactor, yfactor, origin, rxf, ryf, rox, roy)
    xf, yf, ox, oy = rxf[], ryf[], rox[], roy[]
    xf == 1.0 && yf == 1.0 && return SUCCEED

    transformPathPoints(
        p.points, xf, ox + (offx - ox) * xf - offx, yf, oy + (offy - oy) * yf - offy
    )

    return requestComputeGraphical(p, DEFAULT)
end

# PORT: path.c getStartPath
@pce function getStartPath(p::Path)::Union{Nothing, Point}
    return getHeadChain(p.points)
end

# PORT: path.c getEndPath
@pce function getEndPath(p::Path)::Union{Nothing, Point}
    return getTailChain(p.points)
end

# PORT: path.c getPointPath
@pce function getPointPath(p::Path, pos::Point, dist::PceInt)::Union{Nothing, Point}
    rval = Point(NIL)
    bestd = 0

    if instanceOfObject(pos, GD.ClassEvent) && notNil(p.device)
        pos = getPositionEvent(pos, p.device)
        minusPoint(pos, p.offset)
    end

    isDefault(dist) && (dist = toInt(10))               # TBD

    @for_cell cell_ p.points begin
        pt = Point(cell_.value)
        d = getDistancePoint(pt, pos)

        if valInt(d) < valInt(dist) && (isNil(rval) || valInt(d) < bestd)
            rval = pt
            bestd = valInt(d)
        end
    end

    notNil(rval) && return rval

    return nothing
end

# PORT: path.c getSegmentPath
@pce function getSegmentPath(p::Path, pos::Point, accept::PceInt)::Union{Nothing, Point}
    rval = Point(NIL)
    p0 = Point(NIL)
    d0 = 0

    besth = isDefault(accept) ? 100 : valInt(accept)    # worst accepted

    if instanceOfObject(pos, GD.ClassEvent) && notNil(p.device)
        pos = getPositionEvent(pos, p.device)
        minusPoint(pos, p.offset)
    end

    @for_cell cell_ p.points begin
        if isNil(p0)
            p0 = Point(cell_.value)
            d0 = valInt(getDistancePoint(p0, pos))
        else
            p1 = Point(cell_.value)
            d1 = valInt(getDistancePoint(p1, pos))
            dt = maxPCE(1, valInt(getDistancePoint(p0, p1)))
            h = div(1000 * (d0 + d1 - dt), dt)

            @DEBUG NAME_path writef(
                "p0 = %N; p1 = %N; d0 = %d; d1 = %d; h = %d\n",
                p0, p1, toInt(d0), toInt(d1), toInt(h)
            )

            if h < besth
                besth = h
                rval = p0
            end

            p0 = p1
            d0 = d1
        end
    end

    notNil(rval) && return rval

    return nothing
end

# PORT: path.c getDistancePath
@pce function getDistancePath(p::Path, to::PceAny)::PceInt
    ComputeGraphical(p)

    if instanceOfObject(to, GD.ClassEvent) && notNil(p.device)
        to = convert(PceAny, getPositionEvent(to, p.device))
        minusPoint(to, p.offset)
    end

    if instanceOfObject(to, GD.ClassPoint)
        pt = Point(to)
        ch = path_chain(p)

        (isNil(ch) || ch.size == ZERO) && return nothing                # no points
        ch.size == ONE && return getDistancePoint(to, getHeadChain(ch)) # one point?

        d = r_path_distance(ch, path_radius(p), p.closed == ON, valNum(pt.x), valNum(pt.y))
        return toInt(unsafe_trunc(Int, round(d)))
    else
        return getDistanceArea(p.area, Graphical(to).area)
    end
end

# ── SVG path data ──────────────────────────────────────────────────────────────────────────────────────────

# Read and write the `d' attribute of an SVG <path> element (SVG 1.1, section 8.3).  All commands are supported.  Relative
# commands and the shorthands H, V, S and T are converted to absolute points, so <-svg_data does not reproduce the input
# literally.

# PORT: path.c svg_parser
"C's `const char *s` is the byte offset `s` in `text`."
mutable struct svg_parser
    const text::String
    s::Int                         # current position
    error::Union{Nothing, String}  # error message
end

"C's `*p->s`: the character at the position, `'\\0'` at the end."
@inline svg_char(p::svg_parser)::Char =
    p.s < ncodeunits(p.text) ? Char(codeunit(p.text, p.s + 1)) : '\0'

# PORT: path.c svg_skip_sep
@pce function svg_skip_sep(p::svg_parser)::Nothing
    while svg_char(p) in (' ', '\t', '\n', '\r', '\f', ',')
        p.s += 1
    end
end

# PORT: path.c svg_number_ahead
@pce function svg_number_ahead(p::svg_parser)::Bool
    svg_skip_sep(p)
    c = svg_char(p)

    return (c >= '0' && c <= '9') || c == '-' || c == '+' || c == '.'
end

# PORT: path.c svg_number
"The number goes to `v[i]`, C's `&v[i]`."
@pce function svg_number(p::svg_parser, v::AbstractVector{Float64}, i::Int)::Bool
    svg_skip_sep(p)
    e = Ref(Ptr{UInt8}(0))
    text = p.text
    n = GC.@preserve text begin
        start = pointer(text) + p.s
        v[i] = @ccall strtod(start::Ptr{UInt8}, e::Ptr{Ptr{UInt8}})::Cdouble
        Int(e[] - start)
    end
    if n == 0
        p.error = "number expected"
        return false
    end
    p.s += n
    return true
end

# PORT: path.c svg_flag
"Flags may be written as \"01\"."
@pce function svg_flag(p::svg_parser, v::Ref{Bool})::Bool
    svg_skip_sep(p)
    if svg_char(p) == '0' || svg_char(p) == '1'
        v[] = svg_char(p) == '1'
        p.s += 1
        return true
    end
    p.error = "flag (0 or 1) expected"
    return false
end

# PORT: path.c svg_numbers
@pce function svg_numbers(p::svg_parser, n::Int, v::AbstractVector{Float64})::Bool
    for i in 1:n
        svg_number(p, v, i) || return false
    end
    return true
end

# PORT: path.c svg_point
@pce function svg_point(x::Float64, y::Float64)::Union{Nothing, Point}
    return newObject(GD.ClassPoint, toNum(x), toNum(y))
end

# PORT: path.c svgDataPath
@pce function svgDataPath(p::Path, data::CharArray)::status
    text = charArrayToUTF8(data)
    ps = svg_parser(text, 0, nothing)
    points = Chain(newObject(GD.ClassChain))
    cx = cy = 0.0                  # current point
    sx = sy = 0.0                  # start of the sub-path
    lcx = lcy = 0.0                # last control point
    cmd = last = '\0'
    first_closed = false
    in_subpath = false             # drawing after a moveto
    subpath::Union{Nothing, MovePoint} = nothing        # move_point of this sub-path
    subpaths = 0
    v = zeros(Float64, 7)

    while true
        svg_skip_sep(ps)
        svg_char(ps) == '\0' && break

        if 'a' <= svg_char(ps) <= 'z' || 'A' <= svg_char(ps) <= 'Z'     # C: isalpha()
            cmd = svg_char(ps)
            ps.s += 1
        elseif cmd == '\0'
            ps.error = "command expected"
            @goto error
        elseif cmd == 'M' || cmd == 'm'
            cmd = cmd == 'M' ? 'L' : 'l'                # implicit lineto after moveto
        elseif cmd == 'Z' || cmd == 'z'
            ps.error = "command expected"
            @goto error
        end

        rel = 'a' <= cmd <= 'z'
        bx = rel ? cx : 0.0
        by = rel ? cy : 0.0
        ucmd = uppercase(cmd)

        if ucmd != 'M' && ucmd != 'Z' && !in_subpath
            if subpaths == 0
                ps.error = "path must start with a moveto"
                @goto error
            end
            subpath = newObject(GD.ClassMovePoint, toNum(cx), toNum(cy))
            appendChain(points, subpath)                # drawing on after a closepath
            subpaths += 1
            in_subpath = true
        end

        if ucmd == 'M'
            svg_numbers(ps, 2, v) || @goto error
            cx = sx = v[1] + bx
            cy = sy = v[2] + by
            if subpaths == 0
                appendChain(points, svg_point(cx, cy))
            else
                subpath = newObject(GD.ClassMovePoint, toNum(cx), toNum(cy))
                appendChain(points, subpath)
            end
            subpaths += 1
            in_subpath = true
        elseif ucmd == 'L'
            svg_numbers(ps, 2, v) || @goto error
            cx = v[1] + bx
            cy = v[2] + by
            appendChain(points, svg_point(cx, cy))
        elseif ucmd == 'H'
            svg_numbers(ps, 1, v) || @goto error
            cx = v[1] + bx
            appendChain(points, svg_point(cx, cy))
        elseif ucmd == 'V'
            svg_numbers(ps, 1, v) || @goto error
            cy = v[1] + by
            appendChain(points, svg_point(cx, cy))
        elseif ucmd == 'C' || ucmd == 'S'
            if ucmd == 'C'
                svg_numbers(ps, 6, v) || @goto error
                c1x = v[1] + bx
                c1y = v[2] + by
                copyto!(v, 1, v, 3, 4)
            else
                svg_numbers(ps, 4, v) || @goto error
                if last == 'C' || last == 'S'           # reflect last control
                    c1x = 2 * cx - lcx
                    c1y = 2 * cy - lcy
                else
                    c1x = cx
                    c1y = cy
                end
            end
            lcx = v[1] + bx
            lcy = v[2] + by
            cx = v[3] + bx
            cy = v[4] + by
            appendChain(
                points,
                newObject(
                    GD.ClassCurvePoint, toNum(cx), toNum(cy),
                    svg_point(c1x, c1y), svg_point(lcx, lcy)
                )
            )
        elseif ucmd == 'Q' || ucmd == 'T'
            if ucmd == 'Q'
                svg_numbers(ps, 4, v) || @goto error
                lcx = v[1] + bx
                lcy = v[2] + by
                cx = v[3] + bx
                cy = v[4] + by
            else
                svg_numbers(ps, 2, v) || @goto error
                if last == 'Q' || last == 'T'
                    lcx = 2 * cx - lcx
                    lcy = 2 * cy - lcy
                else
                    lcx = cx
                    lcy = cy
                end
                cx = v[1] + bx
                cy = v[2] + by
            end
            appendChain(
                points,
                newObject(
                    GD.ClassCurvePoint, toNum(cx), toNum(cy), svg_point(lcx, lcy), NIL
                )
            )
        elseif ucmd == 'A'
            large, sweep = Ref(false), Ref(false)

            if !svg_numbers(ps, 3, v) || !svg_flag(ps, large) || !svg_flag(ps, sweep) ||
                !svg_numbers(ps, 2, @view v[4:end])
                @goto error
            end
            cx = v[4] + bx
            cy = v[5] + by
            appendChain(
                points,
                newObject(
                    GD.ClassArcPoint, toNum(cx), toNum(cy),
                    toNum(v[1]), toNum(v[2]), toNum(v[3]),
                    large[] ? ON : OFF, sweep[] ? ON : OFF
                )
            )
        elseif ucmd == 'Z'
            if subpath !== nothing
                @assign subpath closed ON
            else
                first_closed = true
            end
            cx = sx
            cy = sy
            in_subpath = false
        else
            ps.error = "unknown command"
            @goto error
        end

        last = ucmd
        if ucmd == 'Z' && svg_number_ahead(ps)
            ps.error = "command expected"
            @goto error
        end
    end

    if subpaths == 0
        ps.error = "path must start with a moveto"
        @goto error
    end

    # The path's <-closed is that of the first sub-path.  Only the move points that differ from it keep an explicit
    # <-closed.
    @for_cell cell_ points begin
        if instanceOfObject(cell_.value, GD.ClassMovePoint)
            mp = MovePoint(cell_.value)
            closed = mp.closed == ON

            @assign mp closed (
                if closed == first_closed
                    NIL
                elseif closed
                    ON
                else
                    OFF
                end
            )
        end
    end

    @assign p kind NAME_poly
    @assign p closed (first_closed ? ON : OFF)
    return pointsPath(p, points)

    @label error
    return errorPce(p, NAME_syntaxError, CtoName("$(ps.error) at offset $(ps.s)"))
end

# PORT: path.c svg_buffer
"C's text that grows by doubling: Julia's buffer does so itself."
struct svg_buffer
    data::IOBuffer
end

# PORT: path.c svg_printf
"C's variable arguments are formatted by the caller: text as it is, `%.15g` by cformat_goodies()."
@pce function svg_printf(b::svg_buffer, text::String)::Nothing
    print(b.data, text)
end

# PORT: path.c svg_xy
@pce function svg_xy(b::svg_buffer, pt::Point)::Nothing
    svg_printf(b, cformat_goodies(" %.15g", valNum(pt.x)))
    svg_printf(b, cformat_goodies(" %.15g", valNum(pt.y)))
end

# PORT: path.c getSvgDataPath
@pce function getSvgDataPath(p::Path)::Union{Nothing, StringObj}
    b = svg_buffer(IOBuffer())
    closed = false
    first = true

    @for_cell cell_ p.points begin
        pt = Point(cell_.value)

        if first || instanceOfObject(pt, GD.ClassMovePoint)
            if !first
                svg_printf(b, closed ? " Z M" : " M")
            else
                svg_printf(b, "M")
            end
            closed = p.closed == ON
            if instanceOfObject(pt, GD.ClassMovePoint) && notNil(MovePoint(pt).closed)
                closed = MovePoint(pt).closed == ON
            end
            svg_xy(b, pt)
            first = false
        elseif instanceOfObject(pt, GD.ClassCurvePoint)
            cp = CurvePoint(pt)

            svg_printf(b, isNil(cp.control2) ? " Q" : " C")
            svg_xy(b, cp.control1)
            notNil(cp.control2) && svg_xy(b, cp.control2)
            svg_xy(b, pt)
        elseif instanceOfObject(pt, GD.ClassArcPoint)
            ap = ArcPoint(pt)

            svg_printf(b, " A")
            svg_printf(b, cformat_goodies(" %.15g", valNum(ap.rx)))
            svg_printf(b, cformat_goodies(" %.15g", valNum(ap.ry)))
            svg_printf(b, cformat_goodies(" %.15g", valNum(ap.rotation)))
            svg_printf(b, ap.large == ON ? " 1" : " 0")
            svg_printf(b, ap.sweep == ON ? " 1" : " 0")
            svg_xy(b, pt)
        else
            svg_printf(b, " L")
            svg_xy(b, pt)
        end
    end
    closed && svg_printf(b, " Z")

    return CtoString(String(take!(b.data)))
end

# ── save/load ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: path.c initialiseNewSlotPath
@pce function initialiseNewSlotPath(p::Path, var::Variable)::status
    if var.name == NAME_offset
        @assign p offset newObject(GD.ClassPoint)
    elseif var.name == NAME_fillRule
        @assign p fill_rule NAME_winding
    elseif var.name == NAME_eventArea
        @assign p event_area NAME_auto
    else
        initialiseNewSlotGraphical(p, var)
    end

    return SUCCEED
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: path.c T_resize as T_resize_path
const T_resize_path = ["factor_x=num", "factor_y=[num]", "origin=[point]"]
# PORT: path.c T_initialise as T_initialise_path
const T_initialise_path = [
    "kind=[{poly,smooth}]", "radius_or_interval=[int]", "points=[chain]"
]
# PORT: path.c T_point as T_point_path
const T_point_path = ["near=point|event", "max_distance=[int]"]
# PORT: path.c T_setPoint as T_setPoint_path
const T_setPoint_path = ["point=point", "x=[int]", "y=[int]"]
# PORT: path.c T_insert as T_insert_path
const T_insert_path = ["point", "point*"]
# PORT: path.c T_geometry as T_geometry_path
const T_geometry_path = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: path.c T_relativeMove as T_relativeMove_path
const T_relativeMove_path = ["diff=point", "how=[{offset,points}]"]
# PORT: path.c T_segment as T_segment_path
const T_segment_path = ["near=point|event", "accept=[0..]"]
# PORT: path.c T_inside as T_inside_path
const T_inside_path = ["x=int", "y=int"]

# PORT: path.c var_path
const var_path = vardecl[
    IV(NAME_offset, "point", IV_GET, NAME_dimension, "Offset to origin"),
    SV(
        NAME_kind, "{poly,smooth}", IV_GET | IV_STORE, kindPath,
        NAME_interpolation, "Whether path is interpolated over points"
    ),
    SV(
        NAME_radius, "int", IV_GET | IV_STORE, radiusPath,
        NAME_appearance, "Rounding radius for `poly' type"
    ),
    SV(
        NAME_intervals, "0..100", IV_GET | IV_STORE, intervalsPath,
        NAME_interpolation, "Interpolation intervals between points"
    ),
    SV(NAME_points, "chain", IV_GET | IV_STORE, pointsPath, NAME_points, "Chain of points"),
    SV(
        NAME_fill, TYPE_FILL, IV_GET | IV_STORE, fillGraphical,
        NAME_appearance, "Fill pattern"
    ),
    SV(
        NAME_mark, "image*", IV_GET | IV_STORE, markPath,
        NAME_appearance, "Mark used for points"
    ),
    SV(
        NAME_closed, "bool", IV_GET | IV_STORE, closedPath,
        NAME_appearance, "Draw line from last to first point"
    ),
    IV(
        NAME_interpolation, "chain*", IV_GET,
        NAME_interpolation, "Derived interpolated points"
    ),
    SV(
        NAME_fillRule, "{winding,even_odd}", IV_GET | IV_STORE, fillRulePath,
        NAME_appearance, "Which parts of a self-intersecting path are inside"
    ),
    IV(
        NAME_eventArea, "{auto,painted,area,outline}", IV_BOTH,
        NAME_event, "Which part of the path accepts events"
    )
]

# PORT: path.c send_path
const send_path = senddecl[
    SM(
        NAME_compute, 0, nothing, computePath,
        DEFAULT, "Recompute interpolation and area"
    ),
    SM(
        NAME_geometry, 4, T_geometry_path, geometryPath,
        DEFAULT, "Move and/or resize the path"
    ),
    SM(
        NAME_relativeMove, 2, T_relativeMove_path, relativeMovePath,
        NAME_area, "Move path relative to current position"
    ),
    SM(
        NAME_initialise, 3, T_initialise_path, initialisePath,
        DEFAULT, "Create from kind and intervals/radius"
    ),
    SM(
        NAME_resize, 3, T_resize_path, resizePath,
        DEFAULT, "Resize path with specified factor"
    ),
    SM(
        NAME_paintSelected, 0, nothing, paintSelectedPath,
        NAME_appearance, "Paint inverted drops on control-points"
    ),
    SM(
        NAME_reference, 1, "reference=[point]", referencePath,
        NAME_area, "Move <-offset while retaining points"
    ),
    SM(
        NAME_initialiseNewSlot, 1, "variable", initialiseNewSlotPath,
        NAME_compatibility, "Initialise <-offset, <-fill_rule and <-event_area"
    ),
    SM(NAME_append, 1, "point", appendPath, NAME_points, "Append a point"),
    SM(NAME_clear, 0, nothing, clearPath, NAME_points, "Delete all points"),
    SM(NAME_delete, 1, "point", deletePath, NAME_points, "Delete a point"),
    SM(
        NAME_insert, 2, T_insert_path, insertPath,
        NAME_points, "Insert after 2nd argument (@nil: prepend)"
    ),
    SM(
        NAME_setPoint, 3, T_setPoint_path, setPointPath,
        NAME_points, "Move (member) point to (X, Y)"
    ),
    SM(
        NAME_inside, 2, T_inside_path, @later(insidePath),
        NAME_event, "Test whether (X,Y) lies inside the polygon"
    ),
    SM(
        NAME_svgData, 1, "char_array", svgDataPath,
        NAME_points, "Set the points from SVG path data (`d' attribute)"
    )
]

# PORT: path.c get_path
const get_path = getdecl[
    GM(
        NAME_point, 2, "point", T_point_path, getPointPath, NAME_event, "Find closest point"
    ),
    GM(
        NAME_segment, 2, "point", T_segment_path, getSegmentPath,
        NAME_event, "Return start-point of closest line-segment"
    ),
    GM(
        NAME_distance, 1, "int", "point|event|graphical", getDistancePath,
        NAME_compute, "Closest distance to line"
    ),
    GM(
        NAME_radiusOrInterval, 0, "int", nothing, getRadiusOrIntervalPath,
        NAME_term, "Radius (`poly') or intervals (`smooth')"
    ),
    GM(NAME_end, 0, "point", nothing, getEndPath, NAME_tip, "End-point of path"),
    GM(NAME_start, 0, "point", nothing, getStartPath, NAME_tip, "Start-point of path"),
    GM(
        NAME_svgData, 0, "string", nothing, getSvgDataPath,
        NAME_points, "The points as SVG path data (`d' attribute)"
    )
]

# PORT: path.c rc_path
const rc_path = classvardecl[
    RC(NAME_intervals, "int", "10", "Number of interpolated points"),
    RC(NAME_selectionHandles, RC_REFINE, "@nil", nothing)
]

# PORT: path.c path_termnames
const path_termnames = Name[NAME_kind, NAME_radiusOrInterval]

# PORT: path.c path_decls
const path_decls = ClassDecl(var_path, send_path, get_path, rc_path, 2, path_termnames)

# ── hit-test for events ────────────────────────────────────────────────────────────────────────────────────

# PORT: path.c insidePath
"""
Public send method: test whether (X, Y) - expressed in the path's device coordinate system - is inside the area the path
encloses, using its <-fill_rule.  The path's `<-closed' flag is not consulted, so an "open" polygon can still be treated
as a closed region for hit-testing purposes.  Fails silently if there are fewer than two points.  Two points only
enclose an area if one is a curve or arc.
"""
@pce function insidePath(p::Path, xc::PceInt, yc::PceInt)::status
    path_drawable(p) || return FAIL

    return r_path_hit(
        path_chain(p), path_radius(p), p.closed == ON, p.fill_rule, true, 0.0,
        valNum(xc) - valNum(p.offset.x), valNum(yc) - valNum(p.offset.y)
    )
end

# PORT: path.c inEventAreaPath
"""
Hit-test for events.  <-event_area selects what is hit:

  - auto: the area if the path is closed or filled, as well as anything within <-event_tolerance of the line.
  - painted: exactly what is painted: the fill if the path is filled and the line as wide as <-pen.  Use this for shapes
    that touch, such as the tiles of a chart.
  - area: the area enclosed by the path, filled or not.
  - outline: anything within <-event_tolerance of the line.
"""
@pce function inEventAreaPath(p::Path, xc::PceInt, yc::PceInt)::status
    if S_path.evtol < 0
        v = getClassVariableValueObject(p, NAME_eventTolerance)
        S_path.evtol = v !== nothing ? valInt(v) : 5
    end

    path_drawable(p) || return FAIL

    if p.event_area == NAME_painted
        area = notNil(p.fill)
        tolerance = valNum(p.pen) / 2.0
    elseif p.event_area == NAME_area
        area = true
        tolerance = 0.0
    elseif p.event_area == NAME_outline
        area = false
        tolerance = Float64(S_path.evtol)
    else                           # auto
        area = p.closed == ON || notNil(p.fill)
        tolerance = Float64(S_path.evtol)
    end

    return r_path_hit(
        path_chain(p), path_radius(p), p.closed == ON, p.fill_rule, area, tolerance,
        valNum(xc) - valNum(p.offset.x), valNum(yc) - valNum(p.offset.y)
    )
end

# PORT: path.c makeClassPath
@pce function makeClassPath(class::Class)::status
    declareClass(class, path_decls)

    cloneStyleVariableClass(class, NAME_fill, NAME_reference)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaPath))
    setInEventAreaFunctionClass(class, SendFunc(inEventAreaPath))

    return SUCCEED
end
