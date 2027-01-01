# UPSTREAM: swipl-devel packages/xpce/src/gra/transform.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# A `transform` represents a 2D affine transformation:
#
#     [ x' ]   [ xx  xy ] [ x ]   [ tx ]
#     [    ] = [        ] [   ] + [    ]
#     [ y' ]   [ yx  yy ] [ y ]   [ ty ]
#
# Composition follows cairo's convention: when a method like ->scale or ->rotate is applied, the new transform is `self * Op`,
# so that `Op` is applied to a point first and `self` afterwards. Reading a sequence `send(T, scale, 2), send(T, rotate, 30)`
# therefore means: rotate the input, then scale the rotated result.

# PORT: transform.c TXX
@inline TXX(t)::Float64 = valNum(t.xx)
# PORT: transform.c TXY
@inline TXY(t)::Float64 = valNum(t.xy)
# PORT: transform.c TYX
@inline TYX(t)::Float64 = valNum(t.yx)
# PORT: transform.c TYY
@inline TYY(t)::Float64 = valNum(t.yy)
# PORT: transform.c TTX
@inline TTX(t)::Float64 = valNum(t.tx)
# PORT: transform.c TTY
@inline TTY(t)::Float64 = valNum(t.ty)

# PORT: transform.c set_transform
@pce function set_transform(
    t::Transform, xx::Float64, xy::Float64, yx::Float64, yy::Float64, tx::Float64,
    ty::Float64
)::Nothing
    @assign t xx toNum(xx)
    @assign t xy toNum(xy)
    @assign t yx toNum(yx)
    @assign t yy toNum(yy)
    @assign t tx toNum(tx)
    @assign t ty toNum(ty)
end

# PORT: transform.c determinantTransform
@pce function determinantTransform(t::Transform)::Float64
    return TXX(t) * TYY(t) - TXY(t) * TYX(t)
end

# PORT: transform.c transformSnapInt
"""
Snap a double to the nearest integer when within float-roundoff distance. Used when converting transformed coordinates to
integer area corners so that exact rotations (90/180/270) of integer-aligned areas don't grow by one pixel from cos/sin dust.
"""
function transformSnapInt(v::Float64)::Float64
    r = round(v, RoundNearestTiesAway)
    abs(v - r) < 1e-9 * max(1.0, abs(v)) && return r
    return v
end
# PORT: transform.c snap_to_int
@inline snap_to_int(v::Float64)::Float64 = transformSnapInt(v)
"C's `(intptr_t)floor(v)`."
@inline floor_transform(v::Float64)::Int = unsafe_trunc(Int, floor(v))
"C's `(intptr_t)ceil(v)`."
@inline ceil_transform(v::Float64)::Int = unsafe_trunc(Int, ceil(v))

# ── construct/identity ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: transform.c tuple_to_nums
"""
Extract two numeric values from a tuple. Slots on tuple are typed `any`, so we explicitly run each through TypeNum: any
value xpce can convert to a number (Int, Real, integer-valued atom, ...) is accepted; anything else raises a type error and
fails.
"""
@pce function tuple_to_nums(tu::PceTuple, first::Ref{Num}, second::Ref{Num})::status
    n1 = checkType(tu.first, GD.TypeNum, NIL)
    n2 = checkType(tu.second, GD.TypeNum, NIL)

    n1 === nothing && return errorPce(tu.first, NAME_unexpectedType, GD.TypeNum)
    n2 === nothing && return errorPce(tu.second, NAME_unexpectedType, GD.TypeNum)

    first[] = n1
    second[] = n2
    return SUCCEED
end

# PORT: transform.c initialiseTransform
"""
Build a transform from optional rotate/scale/shear operations.

The operations are applied in the fixed order scale, rotate, shear on a fresh identity transform. Following cairo's
composition rule `self := self * Op`, the input coordinate is therefore transformed shear-first, then rotate, then scale.
`scale` is either a Num (uniform) or a tuple(sx, sy); `shear` is a tuple(kx, ky). For an arbitrary transform whose six
coefficients are known, use `new(T, transform), send(T, set, xx, xy, yx, yy, tx, ty)`.
"""
@pce function initialiseTransform(
    t::Transform, rotate::Num, scale::PceAny, shear::PceTuple
)::status
    identityTransform(t)

    if notDefault(scale)
        if instanceOfObject(scale, GD.ClassTuple)
            sx, sy = Ref{Num}(ZERO), Ref{Num}(ZERO)
            @TRY tuple_to_nums(scale, sx, sy)
            scaleTransform(t, sx[], sy[])
        else
            scaleTransform(t, scale, DEFAULT)
        end
    end

    notDefault(rotate) && rotateTransform(t, rotate)

    if notDefault(shear)
        kx, ky = Ref{Num}(ZERO), Ref{Num}(ZERO)
        @TRY tuple_to_nums(shear, kx, ky)
        shearTransform(t, kx[], ky[])
    end

    return SUCCEED
end

# PORT: transform.c identityTransform
@pce function identityTransform(t::Transform)::status
    set_transform(t, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0)

    return SUCCEED
end

# PORT: transform.c copyTransform
@pce function copyTransform(t::Transform, from::Transform)::status
    set_transform(t, TXX(from), TXY(from), TYX(from), TYY(from), TTX(from), TTY(from))

    return SUCCEED
end

# PORT: transform.c setTransform
@pce function setTransform(
    t::Transform, xx::Num, xy::Num, yx::Num, yy::Num, tx::Num, ty::Num
)::status
    set_transform(t, valNum(xx), valNum(xy), valNum(yx), valNum(yy), valNum(tx), valNum(ty))

    return SUCCEED
end

# ── operations ──────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: transform.c translateTransform
@pce function translateTransform(t::Transform, dx::Num, dy::Num)::status
    dxv = valNum(dx)
    dyv = valNum(dy)
    # self := self * Translate(dx,dy): linear part unchanged
    @assign t tx toNum(TXX(t) * dxv + TXY(t) * dyv + TTX(t))
    @assign t ty toNum(TYX(t) * dxv + TYY(t) * dyv + TTY(t))

    return SUCCEED
end

# PORT: transform.c scaleTransform
@pce function scaleTransform(t::Transform, sx::Num, sy::Num)::status
    sxv = valNum(sx)
    syv = isDefault(sy) ? sxv : valNum(sy)
    # self := self * Scale(sx,sy): translation unchanged
    @assign t xx toNum(TXX(t) * sxv)
    @assign t xy toNum(TXY(t) * syv)
    @assign t yx toNum(TYX(t) * sxv)
    @assign t yy toNum(TYY(t) * syv)

    return SUCCEED
end

# PORT: transform.c rotateTransform
@pce function rotateTransform(t::Transform, degrees::Num)::status
    rad = valNum(degrees) * Float64(pi) / 180.0
    c, s = c_cos(rad), c_sin(rad)
    xx, xy, yx, yy = TXX(t), TXY(t), TYX(t), TYY(t)
    # self := self * Rotate(rad), R = [c -s; s c]
    @assign t xx toNum(xx * c + xy * s)
    @assign t xy toNum(-xx * s + xy * c)
    @assign t yx toNum(yx * c + yy * s)
    @assign t yy toNum(-yx * s + yy * c)

    return SUCCEED
end

# PORT: transform.c shearTransform
@pce function shearTransform(t::Transform, kx::Num, ky::Num)::status
    kxv = valNum(kx)
    kyv = valNum(ky)
    xx, xy, yx, yy = TXX(t), TXY(t), TYX(t), TYY(t)
    # self := self * Shear, Shear = [1 kx; ky 1]
    @assign t xx toNum(xx + xy * kyv)
    @assign t xy toNum(xx * kxv + xy)
    @assign t yx toNum(yx + yy * kyv)
    @assign t yy toNum(yx * kxv + yy)

    return SUCCEED
end

# PORT: transform.c composeTransform
@pce function composeTransform(t::Transform, o::Transform)::status
    axx, axy, ayx, ayy, atx, aty = TXX(t), TXY(t), TYX(t), TYY(t), TTX(t), TTY(t)
    bxx, bxy, byx, byy, btx, bty = TXX(o), TXY(o), TYX(o), TYY(o), TTX(o), TTY(o)

    set_transform(
        t,
        axx * bxx + axy * byx,
        axx * bxy + axy * byy,
        ayx * bxx + ayy * byx,
        ayx * bxy + ayy * byy,
        axx * btx + axy * bty + atx,
        ayx * btx + ayy * bty + aty
    )

    return SUCCEED
end

# PORT: transform.c invertTransform
@pce function invertTransform(t::Transform)::status
    det = determinantTransform(t)

    abs(det) < 1e-300 && return FAIL

    xx, xy, yx, yy, tx, ty = TXX(t), TXY(t), TYX(t), TYY(t), TTX(t), TTY(t)

    set_transform(
        t,
        yy / det,
        -xy / det,
        -yx / det,
        xx / det,
        (xy * ty - yy * tx) / det,
        (yx * tx - xx * ty) / det
    )

    return SUCCEED
end

# ── getters ─────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: transform.c getDeterminantTransform
@pce function getDeterminantTransform(t::Transform)::Num
    return toNum(determinantTransform(t))
end

# PORT: transform.c getCopyTransform
@pce function getCopyTransform(t::Transform)::Union{Nothing, Transform}
    copy = Transform(answerObject(classOfObject(t)))

    set_transform(copy, TXX(t), TXY(t), TYX(t), TYY(t), TTX(t), TTY(t))

    return copy
end

# PORT: transform.c getInverseTransform
@pce function getInverseTransform(t::Transform)::Union{Nothing, Transform}
    copy = getCopyTransform(t)

    invertTransform(copy) || return nothing

    return copy
end

# PORT: transform.c getApplyTransform
@pce function getApplyTransform(t::Transform, obj::PceAny)::PceAny
    if instanceOfObject(obj, GD.ClassPoint)
        p = Point(obj)
        px = Float64(valInt(p.x))
        py = Float64(valInt(p.y))
        nx = snap_to_int(TXX(t) * px + TXY(t) * py + TTX(t))
        ny = snap_to_int(TYX(t) * px + TYY(t) * py + TTY(t))
        # Slot is still Int; round. Will become exact when Point migrates to Num.
        return answerObject(
            GD.ClassPoint,
            toInt(floor_transform(nx + 0.5)),
            toInt(floor_transform(ny + 0.5))
        )
    elseif instanceOfObject(obj, GD.ClassArea)
        a = Area(obj)
        bbox = zeros(4)

        transformAreaAABB(t, a, bbox)
        ix = floor_transform(snap_to_int(bbox[1]))
        iy = floor_transform(snap_to_int(bbox[2]))
        iw = ceil_transform(snap_to_int(bbox[3])) - ix
        ih = ceil_transform(snap_to_int(bbox[4])) - iy
        return answerObject(GD.ClassArea, toInt(ix), toInt(iy), toInt(iw), toInt(ih))
    end

    return nothing
end

# ── C-side helpers ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: transform.c transformIsIdentity
@pce function transformIsIdentity(t::Transform)::Bool
    return TXX(t) == 1.0 && TXY(t) == 0.0 &&
           TYX(t) == 0.0 && TYY(t) == 1.0 &&
           TTX(t) == 0.0 && TTY(t) == 0.0
end

# PORT: transform.c transformPoint
@pce function transformPoint(
    t::Transform, x::Float64, y::Float64, ox::Ref{Float64}, oy::Ref{Float64}
)::Nothing
    ox[] = TXX(t) * x + TXY(t) * y + TTX(t)
    oy[] = TYX(t) * x + TYY(t) * y + TTY(t)
end

# PORT: transform.c transformAreaAABB
@pce function transformAreaAABB(t::Transform, in_::Area, bbox::Vector{Float64})::Nothing
    x0 = Float64(valInt(in_.x))
    y0 = Float64(valInt(in_.y))
    x1 = x0 + Float64(valInt(in_.w))
    y1 = y0 + Float64(valInt(in_.h))
    cx = (x0, x1, x1, x0)
    cy = (y0, y0, y1, y1)
    nx, ny = Ref(0.0), Ref(0.0)

    bbox[1] = bbox[2] = floatmax(Float64)
    bbox[3] = bbox[4] = -floatmax(Float64)
    for i in 1:4
        transformPoint(t, cx[i], cy[i], nx, ny)
        nx[] < bbox[1] && (bbox[1] = nx[])
        ny[] < bbox[2] && (bbox[2] = ny[])
        nx[] > bbox[3] && (bbox[3] = nx[])
        ny[] > bbox[4] && (bbox[4] = ny[])
    end
end

# PORT: transform.c transformAreaToIntAABB
"""
Map an integer-coord input Area through `t` and write the (snapped, outward-rounded) integer AABB into `out`. `in_` and `out`
may alias.
"""
@pce function transformAreaToIntAABB(t::Transform, in_::Area, out::Area)::Nothing
    bbox = zeros(4)

    transformAreaAABB(t, in_, bbox)
    ix = floor_transform(transformSnapInt(bbox[1]))
    iy = floor_transform(transformSnapInt(bbox[2]))
    ix1 = ceil_transform(transformSnapInt(bbox[3]))
    iy1 = ceil_transform(transformSnapInt(bbox[4]))
    out.x = toInt(ix)
    out.y = toInt(iy)
    out.w = toInt(ix1 - ix)
    out.h = toInt(iy1 - iy)
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: transform.c T_initialise as T_initialise_transform
const T_initialise_transform = ["rotate=[num]", "scale=[num|tuple]", "shear=[tuple]"]
# PORT: transform.c T_set as T_set_transform
const T_set_transform = ["xx=num", "xy=num", "yx=num", "yy=num", "tx=num", "ty=num"]
# PORT: transform.c T_dxdy as T_dxdy_transform
const T_dxdy_transform = ["dx=num", "dy=num"]
# PORT: transform.c T_sxsy as T_sxsy_transform
const T_sxsy_transform = ["sx=num", "sy=[num]"]
# PORT: transform.c T_kxky as T_kxky_transform
const T_kxky_transform = ["kx=num", "ky=num"]

# PORT: transform.c var_transform
const var_transform = vardecl[
    IV(NAME_xx, "num", IV_BOTH, NAME_dimension, "X-scale (top-left of 2x2 linear part)"),
    IV(NAME_xy, "num", IV_BOTH, NAME_dimension, "Y-to-X shear (top-right of 2x2)"),
    IV(NAME_yx, "num", IV_BOTH, NAME_dimension, "X-to-Y shear (bottom-left of 2x2)"),
    IV(NAME_yy, "num", IV_BOTH, NAME_dimension, "Y-scale (bottom-right of 2x2)"),
    IV(NAME_tx, "num", IV_BOTH, NAME_dimension, "X translation"),
    IV(NAME_ty, "num", IV_BOTH, NAME_dimension, "Y translation")
]

# PORT: transform.c send_transform
const send_transform = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_transform, initialiseTransform,
        DEFAULT, "Create from rotate/scale/shear, applied in that fixed order"
    ),
    SM(
        NAME_set, 6, T_set_transform, setTransform,
        NAME_dimension, "Set all six matrix coefficients directly"
    ),
    SM(
        NAME_copy, 1, "from=transform", copyTransform,
        NAME_copy, "Copy coefficients from argument transform"
    ),
    SM(
        NAME_identity,
        0,
        nothing,
        identityTransform,
        NAME_calculate,
        "Reset to the identity transform"
    ),
    SM(
        NAME_translate, 2, T_dxdy_transform, translateTransform,
        NAME_calculate, "Pre-translate: self := self * translate(dx,dy)"
    ),
    SM(
        NAME_scale, 2, T_sxsy_transform, scaleTransform,
        NAME_calculate, "Pre-scale: self := self * scale(sx,sy); uniform if sy omitted"
    ),
    SM(
        NAME_rotate,
        1,
        "degrees=num",
        rotateTransform,
        NAME_calculate,
        "Pre-rotate by given angle in degrees"
    ),
    SM(
        NAME_shear, 2, T_kxky_transform, shearTransform,
        NAME_calculate, "Pre-shear with factors kx (along x) and ky (along y)"
    ),
    SM(
        NAME_compose,
        1,
        "transform",
        composeTransform,
        NAME_calculate,
        "self := self * argument"
    ),
    SM(
        NAME_invert,
        0,
        nothing,
        invertTransform,
        NAME_calculate,
        "Invert in place; fails if singular"
    )
]

# PORT: transform.c get_transform
const get_transform = getdecl[
    GM(
        NAME_copy,
        0,
        "transform",
        nothing,
        getCopyTransform,
        NAME_copy,
        "Independent copy of this transform"
    ),
    GM(
        NAME_inverse, 0, "transform", nothing, getInverseTransform,
        NAME_calculate, "New transform that is the inverse; fails if singular"
    ),
    GM(
        NAME_determinant, 0, "num", nothing, getDeterminantTransform,
        NAME_calculate, "Determinant of the 2x2 linear part"
    ),
    GM(
        NAME_apply, 1, "point|area", "point|area", getApplyTransform,
        NAME_calculate, "Map a point or the AABB of an area through this transform"
    )
]

# PORT: transform.c rc_transform
const rc_transform = nothing

# PORT: transform.c transform_termnames
const transform_termnames = Name[NAME_xx, NAME_xy, NAME_yx, NAME_yy, NAME_tx, NAME_ty]

# PORT: transform.c transform_decls
const transform_decls = ClassDecl(
    var_transform, send_transform, get_transform, rc_transform, 6, transform_termnames
)

# PORT: transform.c makeClassTransform
@pce function makeClassTransform(class::Class)::status
    return declareClass(class, transform_decls)
end
