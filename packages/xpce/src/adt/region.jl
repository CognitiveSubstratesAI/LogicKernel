# UPSTREAM: swipl-devel packages/xpce/src/adt/region.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class region: an area inside another area, each of its four numbers an expression over x, y, w and h of that area.

# PORT: region.c InitAreaA as InitAreaA_region
macro InitAreaA_region()
    return esc(
        :((ax, ay, aw, ah) = (valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h)))
    )
end

# PORT: region.c InitAreaB as InitAreaB_region
macro InitAreaB_region()
    return esc(
        :((bx, by, bw, bh) = (valInt(b.x), valInt(b.y), valInt(b.w), valInt(b.h)))
    )
end

# PORT: region.c initialiseRegion
@pce function initialiseRegion(
    r::RegionObj, x::PceAny, y::PceAny, w::PceAny, h::PceAny
)::status                                       # C says Equation; an expression may be a number as well
    @assign r x x
    @assign r y y
    @assign r w w
    @assign r h h

    return SUCCEED
end

# PORT: region.c XYWH
"The variables x, y, w and h with their values, as arguments of `getValueExpression`."
@inline XYWH(a::Area) = (GD.VarX, a.x, GD.VarY, a.y, GD.VarW, a.w, GD.VarH, a.h)

# PORT: region.c getAreaXRegion
@pce function getAreaXRegion(r::RegionObj, a::Area)::PceInt
    return getValueExpression(r.x, XYWH(a)...)
end

# PORT: region.c getAreaYRegion
@pce function getAreaYRegion(r::RegionObj, a::Area)::PceInt
    return getValueExpression(r.y, XYWH(a)...)
end

# PORT: region.c getAreaWRegion
@pce function getAreaWRegion(r::RegionObj, a::Area)::PceInt
    return getValueExpression(r.w, XYWH(a)...)
end

# PORT: region.c getAreaHRegion
@pce function getAreaHRegion(r::RegionObj, a::Area)::PceInt
    return getValueExpression(r.h, XYWH(a)...)
end

# PORT: region.c insideRegion
@pce function insideRegion(r::RegionObj, a::Area, p::Point)::status
    px = valInt(p.x)
    py = valInt(p.y)

    x = valInt(getAreaXRegion(r, a))
    w = valInt(getAreaWRegion(r, a))

    if (w >= 0 && (px < x || px > x + w)) || (w < 0 && (px < x + w || px > x))
        return FAIL
    end

    y = valInt(getAreaYRegion(r, a))
    h = valInt(getAreaHRegion(r, a))

    if (h >= 0 && (py < y || py > y + h)) || (h < 0 && (py < y + h || py > y))
        return FAIL
    end

    return SUCCEED
end

# PORT: region.c getAreaRegion
@pce function getAreaRegion(r::RegionObj, a::Area)::Union{Nothing, Area}
    x, y, w, h = a.x, a.y, a.w, a.h

    return answerObject(
        GD.ClassArea,
        getValueExpression(r.x, GD.VarX, x, GD.VarW, w, GD.VarY, y, GD.VarH, h),
        getValueExpression(r.y, GD.VarX, x, GD.VarW, w, GD.VarY, y, GD.VarH, h),
        getValueExpression(r.w, GD.VarX, x, GD.VarW, w, GD.VarY, y, GD.VarH, h),
        getValueExpression(r.h, GD.VarX, x, GD.VarW, w, GD.VarY, y, GD.VarH, h)
    )
end

# ── CLASS DECLARATION ─────────────────────────────────────────────────────────────────────────────

# PORT: region.c T_inside as T_inside_region
const T_inside_region = String["area", "point"]

# PORT: region.c T_initialise as T_initialise_region
const T_initialise_region = String[
    "x=expression",
    "y=expression",
    "width=expression",
    "height=expression"
]

# PORT: region.c var_region
const var_region = vardecl[
    IV(
        NAME_x, "expression", IV_BOTH,
        NAME_dimension, "X of area expressed in XYWH of area"
    ),
    IV(
        NAME_y, "expression", IV_BOTH,
        NAME_dimension, "Y of area expressed in XYWH of area"
    ),
    IV(
        NAME_width, "expression", IV_BOTH,
        NAME_dimension, "W of area expressed in XYWH of area"
    ),
    IV(
        NAME_height, "expression", IV_BOTH,
        NAME_dimension, "H of area expressed in XYWH of area"
    )
]

# PORT: region.c send_region
const send_region = senddecl[
    SM(
        NAME_initialise, 4, T_initialise_region, initialiseRegion,
        DEFAULT, "Create region from XYWH-expressions"
    ),
    SM(
        NAME_inside, 2, T_inside_region, insideRegion,
        NAME_compare, "Test if point is inside region of area"
    )
]

# PORT: region.c get_region
const get_region = getdecl[
    GM(
        NAME_area, 1, "area", "area", getAreaRegion,
        NAME_calculate, "New area describing region of argument"
    ),
    GM(
        NAME_areaHeight, 1, "int", "area", getAreaHRegion,
        NAME_calculate, "H of region of argument"
    ),
    GM(
        NAME_areaWidth, 1, "int", "area", getAreaWRegion,
        NAME_calculate, "W of region of argument"
    ),
    GM(
        NAME_areaX, 1, "int", "area", getAreaXRegion,
        NAME_calculate, "X of region of argument"
    ),
    GM(
        NAME_areaY, 1, "int", "area", getAreaYRegion,
        NAME_calculate, "Y of region of argument"
    )
]

# PORT: region.c rc_region
const rc_region = nothing

# PORT: region.c region_termnames
const region_termnames = Name[NAME_x, NAME_y, NAME_width, NAME_height]

# PORT: region.c region_decls
const region_decls = ClassDecl(
    var_region, send_region, get_region, rc_region, 4, region_termnames
)

# PORT: region.c makeClassRegion
@pce function makeClassRegion(class::Class)::status
    return declareClass(class, region_decls)
end
