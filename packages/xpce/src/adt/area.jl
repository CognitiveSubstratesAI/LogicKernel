# UPSTREAM: swipl-devel packages/xpce/src/adt/area.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class area: a rectangle; a negative width or height puts its origin at another corner (the `orientation`).
# FN takes NAME_northWest, NAME_southWest, NAME_northEast and NAME_southEast from a comment of the C file.

# C's `int ax = …, ay = …, aw = …, ah = …` for area `a` (`b`): the macro declares the four locals of its caller.
# PORT: area.c InitAreaA as InitAreaA_area
macro InitAreaA_area()
    return esc(
        :((ax, ay, aw, ah) = (valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h)))
    )
end

# PORT: area.c InitAreaB as InitAreaB_area
macro InitAreaB_area()
    return esc(
        :((bx, by, bw, bh) = (valInt(b.x), valInt(b.y), valInt(b.w), valInt(b.h)))
    )
end

# PORT: area.c ExitAreaA
macro ExitAreaA()
    return esc(
        quote
            @assign a x toInt(ax)
            @assign a y toInt(ay)
            @assign a w toInt(aw)
            @assign a h toInt(ah)
        end
    )
end

# PORT: area.c initialiseArea
@pce function initialiseArea(a::Area, x::PceInt, y::PceInt, w::PceInt, h::PceInt)::status
    @assign a x (isDefault(x) ? ZERO : x)
    @assign a y (isDefault(y) ? ZERO : y)
    @assign a w (isDefault(w) ? ZERO : w)
    @assign a h (isDefault(h) ? ZERO : h)

    return SUCCEED
end

# PORT: area.c equalArea
@pce function equalArea(a::Area, b::Area)::status
    @InitAreaA_area
    @InitAreaB_area

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    if ax == bx && ay == by && aw == bw && ah == bh
        return SUCCEED
    end
    return FAIL
end

# PORT: area.c intersectionArea
@pce function intersectionArea(a::Area, b::Area)::status
    @InitAreaA_area
    @InitAreaB_area

    orientation = OrientationArea(aw, ah)

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    x = (ax > bx ? ax : bx)
    y = (ay > by ? ay : by)
    w = (ax + aw < bx + bw ? ax + aw : bx + bw) - x
    h = (ay + ah < by + bh ? ay + ah : by + bh) - y

    if w < 0 || h < 0
        return FAIL
    end

    x, y, w, h = OrientateArea(x, y, w, h, orientation)

    @assign a x toInt(x)
    @assign a y toInt(y)
    @assign a w toInt(w)
    @assign a h toInt(h)

    return SUCCEED
end

# PORT: area.c getIntersectionArea
@pce function getIntersectionArea(a::Area, b::Area)::Union{Nothing, Area}
    c::Area = answerObject(GD.ClassArea, a.x, a.y, a.w, a.h)
    if intersectionArea(c, b)
        return c
    end

    freeObject(c)
    return nothing
end

# PORT: area.c unionArea
@pce function unionArea(a::Area, b::Area)::status
    if b.w == ZERO && b.h == ZERO
        return SUCCEED
    end
    if a.w == ZERO && a.h == ZERO
        copyArea(a, b)
        return normaliseArea(a)
    end

    @InitAreaA_area
    @InitAreaB_area

    orientation = OrientationArea(aw, ah)

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    x = (ax < bx ? ax : bx)
    y = (ay < by ? ay : by)
    w = (ax + aw > bx + bw ? ax + aw : bx + bw) - x
    h = (ay + ah > by + bh ? ay + ah : by + bh) - y

    x, y, w, h = OrientateArea(x, y, w, h, orientation)

    @assign a x toInt(x)
    @assign a y toInt(y)
    @assign a w toInt(w)
    @assign a h toInt(h)

    return SUCCEED
end

# PORT: area.c unionNormalisedArea
"`unionArea` for an `a` that is normalised already: `a` is not normalised, nor turned back to an orientation."
@pce function unionNormalisedArea(a::Area, b::Area)::status
    if b.w == ZERO && b.h == ZERO
        return SUCCEED
    end
    if a.w == ZERO && a.h == ZERO
        copyArea(a, b)
        return normaliseArea(a)
    end

    @InitAreaA_area
    @InitAreaB_area

    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    x = (ax < bx ? ax : bx)
    y = (ay < by ? ay : by)
    w = (ax + aw > bx + bw ? ax + aw : bx + bw) - x
    h = (ay + ah > by + bh ? ay + ah : by + bh) - y

    @assign a x toInt(x)
    @assign a y toInt(y)
    @assign a w toInt(w)
    @assign a h toInt(h)

    return SUCCEED
end

# PORT: area.c getUnionArea
@pce function getUnionArea(a::Area, b::Area)::Union{Nothing, Area}
    c::Area = answerObject(GD.ClassArea, a.x, a.y, a.w, a.h)
    unionArea(c, b)
    return c
end

# PORT: area.c sizeArea
@pce function sizeArea(a::Area, s::Size)::status
    @assign a w s.w
    @assign a h s.h

    return SUCCEED
end

# PORT: area.c getSizeArea
@pce function getSizeArea(a::Area)::Union{Nothing, Size}
    return answerObject(GD.ClassSize, a.w, a.h)
end

# PORT: area.c getMeasureArea
@pce function getMeasureArea(a::Area)::PceInt
    w = valInt(a.w)
    h = valInt(a.h)

    return toInt(abs(w) * abs(h))
end

# PORT: area.c pointInArea
@pce function pointInArea(a::Area, p::Point)::status
    return inArea(a, p.x, p.y)
end

# PORT: area.c overlapArea
@pce function overlapArea(a::Area, b::Area)::status
    @InitAreaA_area
    @InitAreaB_area

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    if by >= ay + ah || by + bh <= ay || bx >= ax + aw || bx + bw <= ax
        return FAIL
    end
    return SUCCEED
end

# PORT: area.c relativeMoveArea
@pce function relativeMoveArea(a::Area, p::Point)::status
    @assign a x add(a.x, p.x)
    @assign a y add(a.y, p.y)

    return SUCCEED
end

# PORT: area.c relativeMoveBackArea
@pce function relativeMoveBackArea(a::Area, p::Point)::status
    @assign a x sub(a.x, p.x)
    @assign a y sub(a.y, p.y)

    return SUCCEED
end

# PORT: area.c positionArea
@pce function positionArea(a::Area, p::Point)::status
    @assign a x p.x
    @assign a y p.y

    return SUCCEED
end

# PORT: area.c getPositionArea
@pce function getPositionArea(a::Area)::Union{Nothing, Point}
    return answerObject(GD.ClassPoint, a.x, a.y)
end

# PORT: area.c inArea
@pce function inArea(a::Area, x::PceInt, y::PceInt)::status
    @InitAreaA_area

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)

    if valInt(x) >= ax && valInt(x) <= ax + aw && valInt(y) >= ay && valInt(y) <= ay + ah
        return SUCCEED
    end
    return FAIL
end

# PORT: area.c copyArea
@pce function copyArea(a::Area, b::Area)::status
    @assign a x b.x
    @assign a y b.y
    @assign a w b.w
    @assign a h b.h

    return SUCCEED
end

# PORT: area.c getCopyArea
@pce function getCopyArea(a::Area)::Union{Nothing, Area}
    return answerObject(classOfObject(a), a.x, a.y, a.w, a.h)
end

# PORT: area.c insideArea
@pce function insideArea(a::Area, b::Area)::status
    @InitAreaA_area
    @InitAreaB_area

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    bx < ax && return FAIL
    bx + bw > ax + aw - 1 && return FAIL
    by < ay && return FAIL
    by + bh > ay + ah - 1 && return FAIL

    return SUCCEED
end

# PORT: area.c getDistanceXArea
@pce function getDistanceXArea(a::Area, b::Area)::PceInt
    ax, aw = valInt(a.x), valInt(a.w)
    bx, bw = valInt(b.x), valInt(b.w)

    if aw < 0
        ax += aw
        aw = -aw
    end
    if bw < 0
        bx += bw
        bw = -bw
    end

    ax + aw < bx && return toInt(bx - (ax + aw))
    bx + bw < ax && return toInt(ax - (bx + bw))

    return ZERO
end

# PORT: area.c getDistanceYArea
@pce function getDistanceYArea(a::Area, b::Area)::PceInt
    ay, ah = valInt(a.y), valInt(a.h)
    by, bh = valInt(b.y), valInt(b.h)

    if ah < 0
        ay += ah
        ah = -ah
    end
    if bh < 0
        by += bh
        bh = -bh
    end

    ay + ah < by && return toInt(by - (ay + ah))
    by + bh < ay && return toInt(ay - (by + bh))

    return ZERO
end

# PORT: area.c getDistanceArea
@pce function getDistanceArea(a::Area, b::Area)::PceInt
    @InitAreaA_area
    @InitAreaB_area

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    if overlapArea(a, b) == SUCCEED
        return ZERO
    end

    if ay + ah < by
        if bx + bw < ax
            return toInt(distance(bx + bw, by, ax, ay + ah))
        end
        if bx > ax + aw
            return toInt(distance(ax + aw, ay + ah, bx, by))
        end
        return toInt(by - (ay + ah))
    end

    if by + bh < ay
        if ax + aw < bx
            return toInt(distance(ax + aw, ay, bx, by + bh))
        end
        if bx + bw < ax
            return toInt(distance(bx + bw, by + bh, ax, ay))
        end
        return toInt(ay - (by + bh))
    end

    if ax + aw < bx
        return toInt(bx - (ax + aw))
    end

    return toInt(ax - (bx + bw))
end

# PORT: area.c clearArea
@pce function clearArea(a::Area)::status
    @assign a x ZERO
    @assign a y ZERO
    @assign a w ZERO
    @assign a h ZERO

    return SUCCEED
end

# PORT: area.c centerArea
@pce function centerArea(a::Area, pos::Point)::status
    @assign a x dif(pos.x, a.w)
    @assign a y dif(pos.y, a.h)

    return SUCCEED
end

# PORT: area.c getLeftSideArea
@pce function getLeftSideArea(a::Area)::PceInt
    if valInt(a.w) >= 0
        return a.x
    else
        return add(a.x, a.w)
    end
end

# PORT: area.c getRightSideArea
@pce function getRightSideArea(a::Area)::PceInt
    if valInt(a.w) >= 0
        return add(a.x, a.w)
    else
        return a.x
    end
end

# PORT: area.c getTopSideArea
@pce function getTopSideArea(a::Area)::PceInt
    if valInt(a.h) >= 0
        return a.y
    else
        return add(a.y, a.h)
    end
end

# PORT: area.c getBottomSideArea
@pce function getBottomSideArea(a::Area)::PceInt
    if valInt(a.h) >= 0
        return add(a.y, a.h)
    else
        return a.y
    end
end

# PORT: area.c getCenterArea
@pce function getCenterArea(a::Area)::Union{Nothing, Point}
    return answerObject(GD.ClassPoint, mid(a.x, a.w), mid(a.y, a.h))
end

# PORT: area.c cornerArea
@pce function cornerArea(a::Area, pos::Point)::status
    w = valInt(pos.x) - valInt(a.x)
    w += (w >= 0 ? 1 : -1)
    h = valInt(pos.y) - valInt(a.y)
    h += (h >= 0 ? 1 : -1)

    @assign a w toInt(w)
    @assign a h toInt(h)

    return SUCCEED
end

# PORT: area.c getCornerArea
@pce function getCornerArea(a::Area)::Union{Nothing, Point}
    return answerObject(GD.ClassPoint, add(a.x, a.w), add(a.y, a.h))
end

# PORT: area.c setArea
@pce function setArea(a::Area, x::PceInt, y::PceInt, w::PceInt, h::PceInt)::status
    if notDefault(x)
        @assign a x x
    end
    if notDefault(y)
        @assign a y y
    end
    if notDefault(w)
        @assign a w w
    end
    if notDefault(h)
        @assign a h h
    end

    return SUCCEED
end

# PORT: area.c increaseArea
@pce function increaseArea(a::Area, i::PceInt)::status
    d = valInt(i)
    @InitAreaA_area

    if aw >= 0
        aw += 2 * d
        ax -= d
    else
        aw -= 2 * d
        ax += d
    end

    if ah >= 0
        ah += 2 * d
        ay -= d
    else
        ah -= 2 * d
        ay += d
    end

    @ExitAreaA

    return SUCCEED
end

# PORT: area.c decreaseArea
@pce function decreaseArea(a::Area, i::PceInt)::status
    return increaseArea(a, toInt(-valInt(i)))
end

# PORT: area.c normaliseArea
@pce function normaliseArea(a::Area)::status
    if valInt(a.w) < 0 || valInt(a.h) < 0
        @InitAreaA_area
        ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
        @ExitAreaA
    end

    return SUCCEED
end

# PORT: area.c getNormalisedArea
@pce function getNormalisedArea(a::Area)::Union{Nothing, Area}
    @InitAreaA_area
    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)

    return answerObject(GD.ClassArea, toInt(ax), toInt(ay), toInt(aw), toInt(ah))
end

# PORT: area.c orientationArea
@pce function orientationArea(a::Area, orientation::Name)::status
    @InitAreaA_area
    ax, ay, aw, ah = OrientateArea(ax, ay, aw, ah, orientation)
    @ExitAreaA

    return SUCCEED
end

# PORT: area.c getOrientationArea
@pce function getOrientationArea(a::Area)::Name
    aw = valInt(a.w)
    ah = valInt(a.h)

    orientation = OrientationArea(aw, ah)

    return orientation
end

# PORT: area.c NEAR
macro NEAR(a, b, d, m, p)
    return esc(:(abs($a - $b) <= $d && ($m |= $p)))
end

# PORT: area.c SAME
macro SAME(a, b, m, p)
    return esc(:($a == $b && ($m |= $p)))
end

# PORT: area.c LESS
macro LESS(a, b, m, p)
    return esc(:($a < $b && ($m |= $p)))
end

# PORT: area.c getNearSidesArea
@pce function getNearSidesArea(a::Area, b::Area, distance::PceInt)::PceInt
    d = valInt(distance)
    @InitAreaA_area
    @InitAreaB_area

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    a_top = ay
    a_bottom = ay + ah - 1
    a_center = (a_top + a_bottom + 1) ÷ 2

    a_left = ax
    a_right = ax + aw - 1
    a_middle = (a_left + a_right + 1) ÷ 2

    b_top = by
    b_bottom = by + bh - 1
    b_center = (b_top + b_bottom + 1) ÷ 2

    b_left = bx
    b_right = bx + bw - 1
    b_middle = (b_left + b_right + 1) ÷ 2

    mask = UInt(0)

    @NEAR a_top b_top d mask 0o1
    @NEAR a_top b_center d mask 0o2
    @NEAR a_top b_bottom d mask 0o4
    @NEAR a_center b_top d mask 0o10
    @NEAR a_center b_center d mask 0o20
    @NEAR a_center b_bottom d mask 0o40
    @NEAR a_bottom b_top d mask 0o100
    @NEAR a_bottom b_center d mask 0o200
    @NEAR a_bottom b_bottom d mask 0o400

    @NEAR a_left b_left d mask 0o1000
    @NEAR a_left b_middle d mask 0o2000
    @NEAR a_left b_right d mask 0o4000
    @NEAR a_middle b_left d mask 0o10000
    @NEAR a_middle b_middle d mask 0o20000
    @NEAR a_middle b_right d mask 0o40000
    @NEAR a_right b_left d mask 0o100000
    @NEAR a_right b_middle d mask 0o200000
    @NEAR a_right b_right d mask 0o400000

    return toInt(Int(mask))
end

# PORT: area.c sameSidesArea
@pce function sameSidesArea(a::Area, b::Area)::PceInt
    @InitAreaA_area
    @InitAreaB_area

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    a_top = ay
    a_bottom = ay + ah - 1
    a_center = (a_top + a_bottom + 1) ÷ 2

    a_left = ax
    a_right = ax + aw - 1
    a_middle = (a_left + a_right + 1) ÷ 2

    b_top = by
    b_bottom = by + bh - 1
    b_center = (b_top + b_bottom + 1) ÷ 2

    b_left = bx
    b_right = bx + bw - 1
    b_middle = (b_left + b_right + 1) ÷ 2

    mask = UInt(0)

    @SAME a_top b_top mask 0o1
    @SAME a_top b_center mask 0o2
    @SAME a_top b_bottom mask 0o4
    @SAME a_center b_top mask 0o10
    @SAME a_center b_center mask 0o20
    @SAME a_center b_bottom mask 0o40
    @SAME a_bottom b_top mask 0o100
    @SAME a_bottom b_center mask 0o200
    @SAME a_bottom b_bottom mask 0o400

    @SAME a_left b_left mask 0o1000
    @SAME a_left b_middle mask 0o2000
    @SAME a_left b_right mask 0o4000
    @SAME a_middle b_left mask 0o10000
    @SAME a_middle b_middle mask 0o20000
    @SAME a_middle b_right mask 0o40000
    @SAME a_right b_left mask 0o100000
    @SAME a_right b_middle mask 0o200000
    @SAME a_right b_right mask 0o400000

    return toInt(Int(mask))
end

# PORT: area.c getLessSidesArea
@pce function getLessSidesArea(a::Area, b::Area)::PceInt
    @InitAreaA_area
    @InitAreaB_area

    ax, ay, aw, ah = NormaliseArea(ax, ay, aw, ah)
    bx, by, bw, bh = NormaliseArea(bx, by, bw, bh)

    a_top = ay
    a_bottom = ay + ah - 1
    a_center = (a_top + a_bottom + 1) ÷ 2

    a_left = ax
    a_right = ax + aw - 1
    a_middle = (a_left + a_right + 1) ÷ 2

    b_top = by
    b_bottom = by + bh - 1
    b_center = (b_top + b_bottom + 1) ÷ 2

    b_left = bx
    b_right = bx + bw - 1
    b_middle = (b_left + b_right + 1) ÷ 2

    mask = UInt(0)

    @LESS a_top b_top mask 0o1
    @LESS a_top b_center mask 0o2
    @LESS a_top b_bottom mask 0o4
    @LESS a_center b_top mask 0o10
    @LESS a_center b_center mask 0o20
    @LESS a_center b_bottom mask 0o40
    @LESS a_bottom b_top mask 0o100
    @LESS a_bottom b_center mask 0o200
    @LESS a_bottom b_bottom mask 0o400

    @LESS a_left b_left mask 0o1000
    @LESS a_left b_middle mask 0o2000
    @LESS a_left b_right mask 0o4000
    @LESS a_middle b_left mask 0o10000
    @LESS a_middle b_middle mask 0o20000
    @LESS a_middle b_right mask 0o40000
    @LESS a_right b_left mask 0o100000
    @LESS a_right b_middle mask 0o200000
    @LESS a_right b_right mask 0o400000

    return toInt(Int(mask))
end

# ── CLASS DECLARATION ─────────────────────────────────────────────────────────────────────────────

# PORT: area.c T_nearSides as T_nearSides_area
const T_nearSides_area = String["area", "int"]

# PORT: area.c T_dxdydwdh as T_dxdydwdh_area
const T_dxdydwdh_area = String["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: area.c var_area
const var_area = vardecl[
    IV(NAME_x, "int", IV_BOTH, NAME_position, "Origin's X-value"),
    IV(NAME_y, "int", IV_BOTH, NAME_position, "Origin's Y-value"),
    IV(NAME_width, "int", IV_BOTH, NAME_dimension, "Width in pixels (may be negative)"),
    IV(NAME_height, "int", IV_BOTH, NAME_dimension, "Height in pixels (may be negative)")
]

# PORT: area.c send_area
const send_area = senddecl[
    SM(
        NAME_initialise, 4, T_dxdydwdh_area, initialiseArea,
        DEFAULT, "Create area from X, Y, W and H"
    ),
    SM(NAME_copy, 1, "area", copyArea, NAME_copy, "Copy X, Y, W and H from argument area"),
    SM(
        NAME_equal, 1, "area", equalArea,
        NAME_equality, "Test if area is equal to the argument"
    ),
    SM(
        NAME_normalise, 0, nothing, normaliseArea,
        NAME_orientation, "Make top-left corner the origin"
    ),
    SM(
        NAME_orientation,
        1,
        "{north_west,south_west,north_east,south_east}",
        orientationArea,
        NAME_orientation,
        "Put origin at indicated corner"
    ),
    SM(NAME_center, 1, "point", centerArea, NAME_position, "Move to make point the center"),
    SM(NAME_position, 1, "point", positionArea, NAME_position, "Move origin to point"),
    SM(
        NAME_relativeMove, 1, "point", relativeMoveArea,
        NAME_position, "Move origin relative by point"
    ),
    SM(NAME_in, 1, "point", pointInArea, NAME_relation, "Test if point is in area"),
    SM(
        NAME_inside, 1, "area", insideArea,
        NAME_relation, "Test if argument is entirely in area"
    ),
    SM(
        NAME_intersection, 1, "area", intersectionArea,
        NAME_relation, "Make area the intersection with argument"
    ),
    SM(
        NAME_overlap, 1, "area", overlapArea,
        NAME_relation, "Test whether area overlaps argument"
    ),
    SM(NAME_clear, 0, nothing, clearArea, NAME_resize, "Set X, Y, W and H to 0"),
    SM(
        NAME_corner, 1, "point", cornerArea,
        NAME_resize, "Resize to make opposite of origin point"
    ),
    SM(NAME_decrease, 1, "int", decreaseArea, NAME_resize, "Move all sides inwards"),
    SM(NAME_increase, 1, "int", increaseArea, NAME_resize, "Move all sides outwards"),
    SM(NAME_set, 4, T_dxdydwdh_area, setArea, NAME_resize, "Set X, Y, W and H values"),
    SM(NAME_size, 1, "size", sizeArea, NAME_resize, "Resize area to size"),
    SM(NAME_union, 1, "area", unionArea, NAME_resize, "Enlarge area to entail argument")
]

# PORT: area.c get_area
const get_area = getdecl[
    GM(
        NAME_normalised, 0, "area", nothing, getNormalisedArea,
        NAME_copy, "New area with origin at top-left"
    ),
    GM(
        NAME_measure, 0, "int", nothing, getMeasureArea,
        NAME_dimension, "`Area' of the area"
    ),
    GM(
        NAME_size, 0, "size", nothing, getSizeArea,
        NAME_dimension, "New size from size of area"
    ),
    GM(
        NAME_orientation,
        0,
        "{north_west,south_west,north_east,south_east}",
        nothing,
        getOrientationArea,
        NAME_orientation,
        "Current orientation"
    ),
    GM(
        NAME_center, 0, "point", nothing, getCenterArea,
        NAME_position, "New point from center position"
    ),
    GM(
        NAME_corner, 0, "point", nothing, getCornerArea,
        NAME_position, "New point from point opposite origin"
    ),
    GM(
        NAME_position, 0, "point", nothing, getPositionArea,
        NAME_position, "New point from origin"
    ),
    GM(
        NAME_distance, 1, "int", "area", getDistanceArea,
        NAME_relation, "Closest distance between areas"
    ),
    GM(
        NAME_distanceX, 1, "int", "area", getDistanceXArea,
        NAME_relation, "Distance between area's in X-direction"
    ),
    GM(
        NAME_distanceY, 1, "int", "area", getDistanceYArea,
        NAME_relation, "Distance between area's in Y-direction"
    ),
    GM(
        NAME_intersection, 1, "area", "area", getIntersectionArea,
        NAME_relation, "New area from intersection"
    ),
    GM(
        NAME_lessSides, 1, "int", "area", getLessSidesArea,
        NAME_relation, "Bitmask (int) of sides closer to origin"
    ),
    GM(
        NAME_nearSides, 2, "int", T_nearSides_area, getNearSidesArea,
        NAME_relation, "Bitmask (int) of almost equal sides"
    ),
    GM(
        NAME_sameSides, 1, "int", "area", sameSidesArea,
        NAME_relation, "Bitmask (int) of equal sides"
    ),
    GM(NAME_union, 1, "area", "area", getUnionArea, NAME_resize, "New area from union"),
    GM(
        NAME_bottomSide, 0, "int", nothing, getBottomSideArea,
        NAME_side, "Bottom-side of area"
    ),
    GM(NAME_leftSide, 0, "int", nothing, getLeftSideArea, NAME_side, "Left-side of area"),
    GM(
        NAME_rightSide, 0, "int", nothing, getRightSideArea,
        NAME_side, "Right-side of area"
    ),
    GM(NAME_topSide, 0, "int", nothing, getTopSideArea, NAME_side, "Top-side of area")
]

# PORT: area.c rc_area
const rc_area = nothing

# PORT: area.c area_termnames
const area_termnames = Name[NAME_x, NAME_y, NAME_width, NAME_height]

# PORT: area.c area_decls
const area_decls = ClassDecl(var_area, send_area, get_area, rc_area, 4, area_termnames)

# PORT: area.c makeClassArea
@pce function makeClassArea(class::Class)::status
    return declareClass(class, area_decls)
end
