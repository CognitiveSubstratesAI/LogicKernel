# UPSTREAM: swipl-devel packages/xpce/src/gra/pathseg.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Path segments.  A path's <-points is a chain of points.  A plain point is a straight line to it from the previous point.
# The classes below are points too, so everything that works on the points of a path keeps working, but they say how the
# path gets to them:
#
#   curve_point  A Bezier curve with one (quadratic) or two (cubic) control points.
#   arc_point    An elliptical arc, specified as in SVG.
#   move_point   Jump there without drawing, starting a sub-path.
#
# Control points are in the same coordinate system as the points themselves, i.e., relative to the path's <-offset.  The
# drawing, bounding box and hit testing are in sdldraw.c (r_path() and friends).

# ── curve point ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: pathseg.c initialiseCurvePoint
@pce function initialiseCurvePoint(
    p::CurvePoint, x::PceInt, y::PceInt, c1::Point, c2::Point
)::status
    initialisePoint(p, x, y)
    @assign p control1 c1
    @assign p control2 (isDefault(c2) ? NIL : c2)

    return SUCCEED
end

# PORT: pathseg.c T_initialiseCurvePoint as T_initialiseCurvePoint_pathseg
const T_initialiseCurvePoint_pathseg = [
    "x=int", "y=int", "control1=point", "control2=[point]*"
]

# PORT: pathseg.c var_curve_point
const var_curve_point = vardecl[
    IV(NAME_control1, "point", IV_BOTH, NAME_dimension, "(First) control point"),
    IV(
        NAME_control2, "point*", IV_BOTH,
        NAME_dimension, "Second control point (@nil: quadratic curve)"
    )
]

# PORT: pathseg.c send_curve_point
const send_curve_point = senddecl[
    SM(
    NAME_initialise, 4, T_initialiseCurvePoint_pathseg, initialiseCurvePoint,
    DEFAULT, "Create from end point and control point(s)"
),
]

# PORT: pathseg.c get_curve_point
const get_curve_point = nothing
# PORT: pathseg.c rc_curve_point
const rc_curve_point = nothing

# PORT: pathseg.c curve_point_termnames
const curve_point_termnames = Name[NAME_x, NAME_y, NAME_control1, NAME_control2]

# PORT: pathseg.c curve_point_decls
const curve_point_decls = ClassDecl(
    var_curve_point, send_curve_point, get_curve_point, rc_curve_point,
    4, curve_point_termnames
)

# PORT: pathseg.c makeClassCurvePoint
@pce function makeClassCurvePoint(class::Class)::status
    return declareClass(class, curve_point_decls)
end

# ── arc point ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: pathseg.c initialiseArcPoint
@pce function initialiseArcPoint(
    p::ArcPoint, x::PceInt, y::PceInt, rx::Num, ry::Num,
    rotation::Num, large::BoolObj, sweep::BoolObj
)::status
    initialisePoint(p, x, y)
    @assign p rx rx
    @assign p ry (isDefault(ry) ? rx : ry)
    @assign p rotation (isDefault(rotation) ? ZERO : rotation)
    @assign p large (isDefault(large) ? OFF : large)
    @assign p sweep (isDefault(sweep) ? ON : sweep)

    return SUCCEED
end

# PORT: pathseg.c T_initialiseArcPoint as T_initialiseArcPoint_pathseg
const T_initialiseArcPoint_pathseg = [
    "x=int", "y=int", "rx=num", "ry=[num]", "rotation=[num]",
    "large=[bool]", "sweep=[bool]"
]

# PORT: pathseg.c var_arc_point
const var_arc_point = vardecl[
    IV(NAME_rx, "num", IV_BOTH, NAME_dimension, "Horizontal radius of the ellipse"),
    IV(NAME_ry, "num", IV_BOTH, NAME_dimension, "Vertical radius of the ellipse"),
    IV(
        NAME_rotation, "num", IV_BOTH,
        NAME_dimension, "Rotation of the ellipse's x-axis in degrees"
    ),
    IV(
        NAME_large, "bool", IV_BOTH, NAME_dimension, "@on: the arc of more than 180 degrees"
    ),
    IV(
        NAME_sweep, "bool", IV_BOTH,
        NAME_dimension, "@on: clockwise (positive angles), @off: anti-clockwise"
    )
]

# PORT: pathseg.c send_arc_point
const send_arc_point = senddecl[
    SM(
    NAME_initialise, 7, T_initialiseArcPoint_pathseg, initialiseArcPoint,
    DEFAULT, "Create from end point and ellipse (as SVG `A')"
),
]

# PORT: pathseg.c get_arc_point
const get_arc_point = nothing
# PORT: pathseg.c rc_arc_point
const rc_arc_point = nothing

# PORT: pathseg.c arc_point_termnames
const arc_point_termnames = Name[
    NAME_x, NAME_y, NAME_rx, NAME_ry, NAME_rotation, NAME_large, NAME_sweep
]

# PORT: pathseg.c arc_point_decls
const arc_point_decls = ClassDecl(
    var_arc_point, send_arc_point, get_arc_point, rc_arc_point, 7, arc_point_termnames
)

# PORT: pathseg.c makeClassArcPoint
@pce function makeClassArcPoint(class::Class)::status
    return declareClass(class, arc_point_decls)
end

# ── move point ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: pathseg.c initialiseMovePoint
@pce function initialiseMovePoint(
    p::MovePoint, x::PceInt, y::PceInt, closed::BoolObj
)::status
    initialisePoint(p, x, y)
    @assign p closed (isDefault(closed) ? NIL : closed)

    return SUCCEED
end

# PORT: pathseg.c T_initialiseMovePoint as T_initialiseMovePoint_pathseg
const T_initialiseMovePoint_pathseg = ["x=[int]", "y=[int]", "closed=[bool]*"]

# PORT: pathseg.c var_move_point
const var_move_point = vardecl[
    IV(
    NAME_closed, "bool*", IV_BOTH,
    NAME_appearance, "Close the sub-path started here (@nil: as path)"
),
]

# PORT: pathseg.c send_move_point
const send_move_point = senddecl[
    SM(
    NAME_initialise, 3, T_initialiseMovePoint_pathseg, initialiseMovePoint,
    DEFAULT, "Create from position and whether the sub-path is closed"
),
]

# PORT: pathseg.c get_move_point
const get_move_point = nothing
# PORT: pathseg.c rc_move_point
const rc_move_point = nothing

# PORT: pathseg.c move_point_termnames
const move_point_termnames = Name[NAME_x, NAME_y, NAME_closed]

# PORT: pathseg.c move_point_decls
const move_point_decls = ClassDecl(
    var_move_point, send_move_point, get_move_point, rc_move_point, 3, move_point_termnames
)

# PORT: pathseg.c makeClassMovePoint
@pce function makeClassMovePoint(class::Class)::status
    return declareClass(class, move_point_decls)
end
