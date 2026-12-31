# UPSTREAM: swipl-devel packages/xpce/src/adt/point.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class point: a position (x, y).

# PORT: point.c initialisePoint
@pce function initialisePoint(p::Point, x::PceInt, y::PceInt)::status
    if isDefault(x)
        x = ZERO
    end
    if isDefault(y)
        y = ZERO
    end
    @assign p x x
    @assign p y y

    return SUCCEED
end

# PORT: point.c getConvertPoint
@pce function getConvertPoint(class::Class, obj::PceAny)::Union{Nothing, Point}
    if instanceOfObject(obj, GD.ClassEvent)
        return getPositionEvent(obj, DEFAULT)
    else
        ca::CharArray = obj
        x = Ref{Cint}(0)
        y = Ref{Cint}(0)

        if isstrA(ca.data)
            text = strName(ca)
            n = @ccall sscanf(
                text::Ptr{UInt8}, "%d,%d"::Ptr{UInt8}; x::Ref{Cint}, y::Ref{Cint}
            )::Cint
            n == 2 && return newObject(GD.ClassPoint, toInt(Int(x[])), toInt(Int(y[])))
        end
    end

    return nothing
end

# PORT: point.c getPrintNamePoint
@pce function getPrintNamePoint(p::Point)::Union{Nothing, StringObj}
    buf = string(valInt(p.x), ",", valInt(p.y))
    return CtoString(buf)
end

# PORT: point.c equalPoint
@pce function equalPoint(p1::Point, p2::Point)::status
    if p1.x == p2.x && p1.y == p2.y
        return SUCCEED
    end
    return FAIL
end

# PORT: point.c copyPoint
@pce function copyPoint(p1::Point, p2::Point)::status
    @assign p1 x p2.x
    @assign p1 y p2.y

    return SUCCEED
end

# PORT: point.c getCopyPoint
@pce function getCopyPoint(p::Point)::Union{Nothing, Point}
    return answerObject(p.class, p.x, p.y)
end

# PORT: point.c setPoint
@pce function setPoint(pt::Point, x::PceInt, y::PceInt)::status
    # C allocates nothing here: assignField() is inlined, a `TaggedNum` given to it would be boxed
    if notDefault(x)
        @inline @assign pt x x
    end
    if notDefault(y)
        @inline @assign pt y y
    end

    return SUCCEED
end

# PORT: point.c offsetPoint
@pce function offsetPoint(pt::Point, x::PceInt, y::PceInt)::status
    @assign pt x add(x, pt.x)
    @assign pt y add(y, pt.y)

    return SUCCEED
end

# PORT: point.c getDifferencePoint
@pce function getDifferencePoint(p::Point, q::Point)::Union{Nothing, Point}
    return answerObject(GD.ClassPoint, sub(p.x, q.x), sub(p.y, q.y))
end

# PORT: point.c get_distance_point
@pce function get_distance_point(p::Point, x::Int, y::Int)::Int
    px = Float64(valInt(p.x))
    py = Float64(valInt(p.y))
    qx = Float64(x)
    qy = Float64(y)
    d = sqrt((qx - px) * (qx - px) + (qy - py) * (qy - py))

    return unsafe_trunc(Int, d)
end

# PORT: point.c getDistancePoint
@pce function getDistancePoint(p::Point, q::Point)::PceInt
    px = Float64(valInt(p.x))
    py = Float64(valInt(p.y))
    qx = Float64(valInt(q.x))
    qy = Float64(valInt(q.y))
    d = sqrt((qx - px) * (qx - px) + (qy - py) * (qy - py))
    di = unsafe_trunc(Int, d)

    return toInt(di)
end

# PORT: point.c getMidPoint
@pce function getMidPoint(p::Point, q::Point)::Union{Nothing, Point}
    return answerObject(
        GD.ClassPoint,
        toInt((valInt(p.x) + valInt(q.x) + 1) ÷ 2),
        toInt((valInt(p.y) + valInt(q.y) + 1) ÷ 2)
    )
end

# PORT: point.c plusPoint
@pce function plusPoint(p::Point, q::Point)::status
    @assign p x add(p.x, q.x)
    @assign p y add(p.y, q.y)

    return SUCCEED
end

# PORT: point.c minusPoint
@pce function minusPoint(p::Point, q::Point)::status
    @assign p x sub(p.x, q.x)
    @assign p y sub(p.y, q.y)

    return SUCCEED
end

# PORT: point.c mirrorPoint
"`q` is a point or DEFAULT (`origin=[point]`)."
@pce function mirrorPoint(p::Point, q::Point)::status
    mx::PceInt = ZERO
    my::PceInt = ZERO

    if notDefault(q)
        mx = q.x
        my = q.y
    end

    @assign p x sub(mx, p.x)
    @assign p y sub(my, p.y)

    return SUCCEED
end

# PORT: point.c getPlusPoint
@pce function getPlusPoint(p1::Point, p2::Point)::Union{Nothing, Point}
    p::Point = getCopyPoint(p1)

    plusPoint(p, p2)

    return p
end

# PORT: point.c getMinusPoint
@pce function getMinusPoint(p1::Point, p2::Point)::Union{Nothing, Point}
    p::Point = getCopyPoint(p1)

    minusPoint(p, p2)

    return p
end

# PORT: point.c getMirrorPoint
@pce function getMirrorPoint(p1::Point, p2::Point)::Union{Nothing, Point}
    p::Point = getCopyPoint(p1)

    mirrorPoint(p, p2)

    return p
end

# ── CLASS DECLARATION ─────────────────────────────────────────────────────────────────────────────

# PORT: point.c T_offset as T_offset_point
const T_offset_point = String["dx=int", "dy=int"]

# PORT: point.c T_xADintD_yADintD as T_xADintD_yADintD_point
const T_xADintD_yADintD_point = String["x=[int]", "y=[int]"]

# PORT: point.c var_point
const var_point = vardecl[
    IV(NAME_x, "int", IV_BOTH, NAME_dimension, "x-coordinate of point"),
    IV(NAME_y, "int", IV_BOTH, NAME_dimension, "y-coordinate of point")
]

# PORT: point.c send_point
const send_point = senddecl[
    SM(
        NAME_initialise, 2, T_xADintD_yADintD_point, initialisePoint,
        DEFAULT, "Create point from x- and y-value"
    ),
    SM(
        NAME_minus, 1, "point", minusPoint,
        NAME_calculate, "Subtract x and y of argument point"
    ),
    SM(
        NAME_mirror, 1, "origin=[point]", mirrorPoint,
        NAME_calculate, "Mirror point around argument or (0,0)"
    ),
    SM(
        NAME_offset, 2, T_offset_point, offsetPoint,
        NAME_calculate, "Move the point by given x and y"
    ),
    SM(
        NAME_plus, 1, "point", plusPoint,
        NAME_calculate, "Add x- and y-values of argument point"
    ),
    SM(
        NAME_set, 2, T_xADintD_yADintD_point, setPoint,
        NAME_calculate, "Set x- and y-values"
    ),
    SM(
        NAME_equal, 1, "to=point", equalPoint,
        NAME_compare, "Test if argument is same position"
    ),
    SM(
        NAME_copy, 1, "from=point", copyPoint,
        NAME_copy, "Copy x- and y values from the argument"
    )
]

# PORT: point.c get_point
const get_point = getdecl[
    GM(
        NAME_difference, 1, "point", "to=point", getDifferencePoint,
        NAME_calculate, "New point that reflects distance"
    ),
    GM(
        NAME_distance, 1, "int", "to=point", getDistancePoint,
        NAME_calculate, "Integer for distance between points"
    ),
    GM(
        NAME_mid, 1, "point", "to=point", getMidPoint,
        NAME_calculate, "New point in the middle between points"
    ),
    GM(NAME_minus, 1, "point", "point", getMinusPoint, NAME_calculate, "New point p1 - p2"),
    GM(
        NAME_mirror, 1, "point", "origin=[point]", getMirrorPoint,
        NAME_calculate, "New point mirrored over argument"
    ),
    GM(NAME_plus, 1, "point", "point", getPlusPoint, NAME_calculate, "New point p1 + p2"),
    GM(
        NAME_copy, 0, "point", nothing, getCopyPoint,
        NAME_copy, "New point with same <-x and <-y"
    ),
    GM(
        NAME_convert, 1, "point", "event|char_array", getConvertPoint,
        NAME_textual, "Event <-position or the text `x,y'"
    ),
    GM(
        NAME_printName, 0, "string", nothing, getPrintNamePoint,
        NAME_textual, "Printed representation as %d,%d"
    )
]

# PORT: point.c rc_point
const rc_point = nothing

# PORT: point.c point_termnames
const point_termnames = Name[NAME_x, NAME_y]

# PORT: point.c point_decls
const point_decls = ClassDecl(
    var_point, send_point, get_point, rc_point, 2, point_termnames
)

# PORT: point.c makeClassPoint
@pce function makeClassPoint(class::Class)::status
    return declareClass(class, point_decls)
end
