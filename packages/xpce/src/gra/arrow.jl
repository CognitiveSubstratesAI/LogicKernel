# UPSTREAM: swipl-devel packages/xpce/src/gra/arrow.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Arrows are defined in terms of the point at the tip the length of the arrow head and the width of the two wings.  The
# direction of the arrow is determined by a reference point on an imaginery line through the reference point and the tip:
#
#              -     |\
#              |     |  \
#              |     |    \
#     wing >=  |     |      \    <= tip (point)
#              |     |      /
#              |     |    /
#              |     |  /
#              -     |/
#
#                    |------|    <= length
#
# Although arrows are a sub-class of graphical this feature (in particular the area of the graphical) should not be used.
# Changing the area of an arrow has no well-defined meaning.

# PORT: arrow.c initialiseArrow
@pce function initialiseArrow(
    a::Arrow, length::Num, wing::Num, style::Name, fill::PceAny
)::status
    initialiseGraphical(a, ZERO, ZERO, ONE, ONE)

    notDefault(length) && @assign a length length
    notDefault(wing) && @assign a wing wing
    notDefault(style) && @assign a style style
    notDefault(fill) && @assign a fill fill

    @assign a tip newObject(GD.ClassPoint, toInt(10), toInt(10))
    @assign a reference newObject(GD.ClassPoint)
    @assign a left newObject(GD.ClassPoint)
    @assign a right newObject(GD.ClassPoint)

    obtainClassVariablesObject(a)

    notNil(a.fill) && @assign a pen ZERO

    requestComputeGraphical(a, DEFAULT)

    return SUCCEED
end

# PORT: arrow.c computeArrow
@pce function computeArrow(a::Arrow)::status
    if notNil(a.request_compute)
        changed = false

        x1 = valNum(a.reference.x)
        y1 = valNum(a.reference.y)
        x2 = valNum(a.tip.x)
        y2 = valNum(a.tip.y)

        l1 = valNum(a.length)
        l2 = valNum(a.wing) / 2.0

        xdiff = x2 - x1
        ydiff = y2 - y1

        d = sqrt(xdiff * xdiff + ydiff * ydiff)
        if d < 0.0000001
            cos_theta = 1.0
            sin_theta = 0.0
        else
            cos_theta = xdiff / d
            sin_theta = ydiff / d
        end

        cdl1 = cos_theta * (d - l1)
        sdl1 = sin_theta * (d - l1)
        cl2 = cos_theta * l2
        sl2 = sin_theta * l2

        sx = x1 + cdl1 - sl2
        sy = y1 + sdl1 + cl2
        rx = x1 + cdl1 + sl2
        ry = y1 + sdl1 - cl2

        if a.left.x != toNum(sx)
            @assign a.left x toNum(sx)
            changed = true
        end
        if a.left.y != toNum(sy)
            @assign a.left y toNum(sy)
            changed = true
        end
        if a.right.x != toNum(rx)
            @assign a.right x toNum(rx)
            changed = true
        end
        if a.right.y != toNum(ry)
            @assign a.right y toNum(ry)
            changed = true
        end

        x = minPCE(x2, minPCE(sx, rx))
        y = minPCE(y2, minPCE(sy, ry))
        w = maxPCE(x2, maxPCE(sx, rx)) - x + 1
        h = maxPCE(y2, maxPCE(sy, ry)) - y + 1

        @CHANGING_GRAPHICAL a begin
            setArea(
                a.area,
                toInt(unsafe_trunc(Int, floor(x))), toInt(unsafe_trunc(Int, floor(y))),
                toInt(unsafe_trunc(Int, ceil(w))), toInt(unsafe_trunc(Int, ceil(h)))
            )
            changed && changedEntireImageGraphical(a)
        end

        @assign a request_compute NIL
    end

    return SUCCEED
end

# PORT: arrow.c geometryArrow
@pce function geometryArrow(
    a::Arrow, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(x) || notDefault(y)
        ComputeGraphical(a)
        # C takes the word of DEFAULT as a number here: a denormal, 0.0 in these sums
        dx = (isDefault(x) ? 0.0 : valNum(x)) - valNum(a.area.x)
        dy = (isDefault(y) ? 0.0 : valNum(y)) - valNum(a.area.y)

        pointsArrow(
            a, toNum(valNum(a.tip.x) + dx), toNum(valNum(a.tip.y) + dy),
            toNum(valNum(a.reference.x) + dx), toNum(valNum(a.reference.y) + dy)
        )
    end

    return SUCCEED
end

# PORT: arrow.c RedrawAreaArrow
@pce function RedrawAreaArrow(a::Arrow, area::Area)::status
    drawArrow(
        valNum(a.left.x), valNum(a.left.y), valNum(a.tip.x), valNum(a.tip.y),
        valNum(a.right.x), valNum(a.right.y), a.fill, valNum(a.pen), a.texture, a.style
    )

    return RedrawAreaGraphical(a, area)
end

# PORT: arrow.c drawArrow
@pce function drawArrow(
    x1::Float64, y1::Float64, x2::Float64, y2::Float64, x3::Float64, y3::Float64,
    fill::PceAny, pen::Float64, texture::PceAny, style::Name
)::status
    # TBD: Cairo can paint the line and fill from the same path
    if notNil(fill)
        pts = [fpoint(x1, y1), fpoint(x2, y2), fpoint(x3, y3)]

        r_fillpattern(fill, NAME_foreground)
        r_fill_polygon(pts, 3)
    end

    if pen > 0
        r_dash(texture)
        r_thickness(pen)
        r_line(x1, y1, x2, y2)
        r_line(x2, y2, x3, y3)
        style == NAME_closed && r_line(x3, y3, x1, y1)
    end

    return SUCCEED
end

# PORT: arrow.c tipArrow
@pce function tipArrow(a::Arrow, p::Point)::status
    return pointsArrow(a, p.x, p.y, DEFAULT, DEFAULT)
end

# PORT: arrow.c tipXArrow
@pce function tipXArrow(a::Arrow, x::Num)::status
    return pointsArrow(a, x, DEFAULT, DEFAULT, DEFAULT)
end

# PORT: arrow.c tipYArrow
@pce function tipYArrow(a::Arrow, y::Num)::status
    return pointsArrow(a, DEFAULT, y, DEFAULT, DEFAULT)
end

# PORT: arrow.c referenceArrow
@pce function referenceArrow(a::Arrow, p::Point)::status
    return pointsArrow(a, DEFAULT, DEFAULT, p.x, p.y)
end

# PORT: arrow.c referenceXArrow
@pce function referenceXArrow(a::Arrow, x::Num)::status
    return pointsArrow(a, DEFAULT, DEFAULT, x, DEFAULT)
end

# PORT: arrow.c referenceYArrow
@pce function referenceYArrow(a::Arrow, y::Num)::status
    return pointsArrow(a, DEFAULT, DEFAULT, DEFAULT, y)
end

# PORT: arrow.c getTipXArrow
@pce function getTipXArrow(a::Arrow)::Num
    return a.tip.x
end

# PORT: arrow.c getTipYArrow
@pce function getTipYArrow(a::Arrow)::Num
    return a.tip.y
end

# PORT: arrow.c getReferenceXArrow
@pce function getReferenceXArrow(a::Arrow)::Num
    return a.reference.x
end

# PORT: arrow.c getReferenceYArrow
@pce function getReferenceYArrow(a::Arrow)::Num
    return a.reference.y
end

# PORT: arrow.c styleArrow
@pce function styleArrow(a::Arrow, style::Name)::status
    if a.style != style
        @CHANGING_GRAPHICAL a begin
            @assign a style style
            changedEntireImageGraphical(a)
        end
    end

    return SUCCEED
end

# PORT: arrow.c lengthArrow
@pce function lengthArrow(a::Arrow, l::Num)::status
    if a.length != l
        @assign a length l
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arrow.c wingArrow
@pce function wingArrow(a::Arrow, w::Num)::status
    if a.wing != w
        @assign a wing w
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# PORT: arrow.c pointsArrow
@pce function pointsArrow(a::Arrow, tx::Num, ty::Num, rx::Num, ry::Num)::status
    tip = a.tip
    ref = a.reference

    isDefault(tx) && (tx = tip.x)
    isDefault(ty) && (ty = tip.y)
    isDefault(rx) && (rx = ref.x)
    isDefault(ry) && (ry = ref.y)

    if tx != tip.x || ty != tip.y || rx != ref.x || ry != ref.y
        @assign tip x tx
        @assign tip y ty
        @assign ref x rx
        @assign ref y ry
        requestComputeGraphical(a, DEFAULT)
    end

    return SUCCEED
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: arrow.c T_initialise as T_initialise_arrow
const T_initialise_arrow = [
    "length=[num]", "wing=[num]", "style=[{open,closed}]", "fill=[colour]*"
]
# PORT: arrow.c T_points as T_points_arrow
const T_points_arrow = [
    "tip_x=[num]", "tip_y=[num]", "reference_x=[num]", "reference_y=[num]"
]
# PORT: arrow.c T_geometry as T_geometry_arrow
const T_geometry_arrow = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: arrow.c var_arrow
const var_arrow = vardecl[
    SV(NAME_tip, "point", IV_GET | IV_STORE, tipArrow, NAME_area, "Tip of the arrow"),
    SV(
        NAME_reference, "point", IV_GET | IV_STORE, referenceArrow,
        NAME_area, "Where arrow points to"
    ),
    SV(
        NAME_length,
        "num",
        IV_GET | IV_STORE,
        lengthArrow,
        NAME_area,
        "Distance tip to base"
    ),
    SV(NAME_wing, "num", IV_GET | IV_STORE, wingArrow, NAME_area, "Length of base"),
    SV(
        NAME_fill, TYPE_FILL, IV_GET | IV_STORE, fillGraphical,
        NAME_appearance, "How it is filled"
    ),
    SV(
        NAME_style, "{open,closed}", IV_GET | IV_STORE, styleArrow,
        NAME_appearance, "If `closed', the triangle is closed"
    ),
    IV(NAME_left, "point", IV_NONE, NAME_internal, "Left-end of base"),
    IV(NAME_right, "point", IV_NONE, NAME_internal, "Right-end of base")
]

# PORT: arrow.c send_arrow
const send_arrow = senddecl[
    SM(
        NAME_compute, 0, nothing, computeArrow,
        DEFAULT, "Compute <-tip, <-left and <-right"
    ),
    SM(NAME_geometry, 4, T_geometry_arrow, geometryArrow, DEFAULT, "Move arrow"),
    SM(
        NAME_initialise, 4, T_initialise_arrow, initialiseArrow,
        DEFAULT, "Create from length and wing"
    ),
    SM(
        NAME_points, 4, T_points_arrow, pointsArrow,
        NAME_area, "Set XY of tip and reference"
    ),
    SM(NAME_referenceX, 1, "num", referenceXArrow, NAME_area, "Set X of reference"),
    SM(NAME_referenceY, 1, "num", referenceYArrow, NAME_area, "Set Y of reference"),
    SM(NAME_tipX, 1, "num", tipXArrow, NAME_area, "Set X of tip"),
    SM(NAME_tipY, 1, "num", tipYArrow, NAME_area, "Set Y of tip")
]

# PORT: arrow.c get_arrow
const get_arrow = getdecl[
    GM(
        NAME_referenceX, 0, "num", nothing, getReferenceXArrow,
        NAME_area, "X of reference point"
    ),
    GM(
        NAME_referenceY, 0, "num", nothing, getReferenceYArrow,
        NAME_area, "Y of reference point"
    ),
    GM(NAME_tipX, 0, "num", nothing, getTipXArrow, NAME_area, "X of tip point"),
    GM(NAME_tipY, 0, "num", nothing, getTipYArrow, NAME_area, "Y of tip  point")
]

# PORT: arrow.c rc_arrow
const rc_arrow = classvardecl[
    RC(NAME_fill, TYPE_FILL, "foreground", "Fill pattern for the triangle"),
    RC(NAME_length, "num", "15", "Distance tip to base"),
    RC(NAME_style, "{open,closed}", "closed", "Whether or not the wing is closed"),
    RC(NAME_selectionHandles, RC_REFINE, "sides", nothing),
    RC(NAME_wing, "num", "10", "Width of wing")
]

# PORT: arrow.c arrow_termnames
const arrow_termnames = Name[NAME_length, NAME_wing]

# PORT: arrow.c arrow_decls
const arrow_decls = ClassDecl(
    var_arrow, send_arrow, get_arrow, rc_arrow, 2, arrow_termnames
)

# PORT: arrow.c makeClassArrow
@pce function makeClassArrow(class::Class)::status
    declareClass(class, arrow_decls)

    cloneStyleVariableClass(class, NAME_fill, NAME_reference)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaArrow))

    return SUCCEED
end
