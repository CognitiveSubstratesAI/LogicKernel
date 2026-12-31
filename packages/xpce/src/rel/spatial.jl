# UPSTREAM: swipl-devel packages/xpce/src/rel/spatial.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: spatial.c initialiseSpatial
@pce function initialiseSpatial(
    s::Spatial,
    xFrom::Equation,
    yFrom::Equation,
    xTo::Equation,
    yTo::Equation,
    wTo::Equation,
    hTo::Equation
)::status
    @assign s xFrom isDefault(xFrom) ? NIL : xFrom
    @assign s yFrom isDefault(yFrom) ? NIL : yFrom
    @assign s xTo isDefault(xTo) ? NIL : xTo
    @assign s yTo isDefault(yTo) ? NIL : yTo
    @assign s wTo isDefault(wTo) ? NIL : wTo
    @assign s hTo isDefault(hTo) ? NIL : hTo

    return SUCCEED
end

# PORT: spatial.c _getVar
"`args`: Var, Int, Var, Int, ... up to the first NULL in the place of a Var."
@pce function _getVar(e::Equation, var::Var, args::Tuple)::PceInt
    list = eav_args(args)
    vars = Vector{PceAny}(nothing, FWD_PCE_MAX_ARGS)
    vals = Vector{PceAny}(nothing, FWD_PCE_MAX_ARGS)
    v = numeric_value()

    argc = 0
    while 2argc < length(list)
        @pceassert argc <= FWD_PCE_MAX_ARGS
        vars[argc + 1] = list[2argc + 1]
        @pceassert instanceOfObject(vars[argc + 1], GD.ClassVar)
        vals[argc + 1] = get(list, 2argc + 2, nothing)
        @pceassert vals[argc + 1] !== nothing
        argc += 1
    end

    rc = FAIL
    @withLocalVars begin
        for i in 1:argc
            assignVar(vars[i], vals[i], NAME_local)
        end
        rc = evaluateEquation(e, var, v)
    end

    rc && return ar_int_result(e, v)

    return nothing
end

# PORT: spatial.c getVar
Base.@constprop :none Base.@nospecializeinfer function getVar(
    @nospecialize(e), @nospecialize(var), @nospecialize(args...)
)::PceInt
    return _getVar(e, var, args)
end

# PORT: spatial.c CALC
macro CALC(var, rel, how, def)
    return esc(
        quote
            $var = notNil($rel) ? $how : $def
            $var === nothing && return FAIL
        end
    )
end

# PORT: spatial.c forwardsSpatial
@pce function forwardsSpatial(s::Spatial, from::PceAny, to::PceAny)::status
    a = getPCE(from, NAME_area)
    a === nothing && return FAIL
    f = Area(a)
    a = getPCE(to, NAME_area)
    a === nothing && return FAIL
    t = Area(a)

    @CALC xref s.xFrom getVar(s.xFrom, GD.VarXref, GD.VarX, f.x, GD.VarW, f.w) f.x
    @CALC yref s.yFrom getVar(s.yFrom, GD.VarYref, GD.VarY, f.y, GD.VarH, f.h) f.y
    @CALC tW s.wTo getVar(s.wTo, GD.VarW2, GD.VarW, f.w) t.w
    @CALC tH s.hTo getVar(s.hTo, GD.VarH2, GD.VarH, f.h) t.h
    @CALC tX s.xTo getVar(s.xTo, GD.VarX, GD.VarXref, xref, GD.VarW, tW) t.x
    @CALC tY s.yTo getVar(s.yTo, GD.VarY, GD.VarYref, yref, GD.VarH, tH) t.y

    @DEBUG NAME_spatial Cprintf(
        "%s->f: (%s,%s) -- %ld,%ld,%ld,%ld ==> (%ld, %ld, %ld, %ld)\n",
        pp(s),
        pp(from),
        pp(to),
        valInt(f.x),
        valInt(f.y),
        valInt(f.w),
        valInt(f.h),
        valInt(tX),
        valInt(tY),
        valInt(tW),
        valInt(tH)
    )

    if t.x != tX || t.y != tY || t.w != tW || t.h != tH
        return sendPCE(to, NAME_set, tX, tY, tW, tH)
    end

    return SUCCEED
end

# PORT: spatial.c backwardsSpatial
@pce function backwardsSpatial(s::Spatial, from::PceAny, to::PceAny)::status
    a = getPCE(from, NAME_area)
    a === nothing && return FAIL
    f = Area(a)
    a = getPCE(to, NAME_area)
    a === nothing && return FAIL
    t = Area(a)

    @CALC xref s.xTo getVar(s.xTo, GD.VarXref, GD.VarX, t.x, GD.VarW, t.w) t.x
    @CALC yref s.yTo getVar(s.yTo, GD.VarYref, GD.VarY, t.y, GD.VarH, t.h) t.y
    @CALC fW s.wTo getVar(s.wTo, GD.VarW, GD.VarW2, t.w) f.w
    @CALC fH s.hTo getVar(s.hTo, GD.VarH, GD.VarH2, t.h) f.h
    @CALC fX s.xTo getVar(s.xFrom, GD.VarX, GD.VarXref, xref, GD.VarW, f.w) f.x
    @CALC fY s.yTo getVar(s.yFrom, GD.VarY, GD.VarYref, yref, GD.VarH, f.h) f.y

    @DEBUG NAME_spatial Cprintf(
        "%s->b: (%s,%s) -- %ld,%ld,%ld,%ld ==> (%ld, %ld, %ld, %ld)\n",
        pp(s),
        pp(from),
        pp(to),
        valInt(t.x),
        valInt(t.y),
        valInt(t.w),
        valInt(t.h),
        valInt(fX),
        valInt(fY),
        valInt(fW),
        valInt(fH)
    )

    if f.x != fX || f.y != fY || f.w != fW || f.h != fH
        return sendPCE(from, NAME_set, fX, fY, fW, fH)
    end

    return SUCCEED
end

# PORT: spatial.c createSpatial
@pce function createSpatial(s::Spatial, from::PceAny, to::PceAny)::status
    (isNil(from) || isNil(to)) && return SUCCEED

    return forwardsSpatial(s, from, to)
end

# ── class spatial ───────────────────────────────────────────────────────────────────

# PORT: spatial.c T_create as T_create_spatial
const T_create_spatial = ["from=graphical*", "to=graphical*"]
# PORT: spatial.c T_fromAgraphical_toAgraphical as T_fromAgraphical_toAgraphical_spatial
const T_fromAgraphical_toAgraphical_spatial = ["from=graphical", "to=graphical"]
# PORT: spatial.c T_initialise as T_initialise_spatial
const T_initialise_spatial = [
    "x1=[=]*", "y1=[=]*", "x2=[=]*", "y2=[=]*", "width=[=]*", "height=[=]*"
]
# PORT: spatial.c var_spatial
const var_spatial = vardecl[
    IV(NAME_xFrom, "=*", IV_BOTH, NAME_position, "X of reference at `from' (XYHW -> xref)"),
    IV(NAME_yFrom, "=*", IV_BOTH, NAME_position, "Y of reference at `from' (XYHW -> yref)"),
    IV(NAME_xTo, "=*", IV_BOTH, NAME_position, "X of reference at `to' (XYHW -> xref)"),
    IV(NAME_yTo, "=*", IV_BOTH, NAME_position, "Y of reference at `to' (XYHW -> yref)"),
    IV(NAME_wTo, "=*", IV_BOTH, NAME_dimension, "Equation between `w' and `w2'"),
    IV(NAME_hTo, "=*", IV_BOTH, NAME_dimension, "Equation between `h' and `h2'")
]
# PORT: spatial.c send_spatial
const send_spatial = senddecl[
    SM(
        NAME_backwards,
        2,
        T_fromAgraphical_toAgraphical_spatial,
        backwardsSpatial,
        DEFAULT,
        "Maintain after `from' has changed"
    ),
    SM(
        NAME_create,
        2,
        T_create_spatial,
        createSpatial,
        DEFAULT,
        "Establish spatial relation"
    ),
    SM(
        NAME_forwards,
        2,
        T_fromAgraphical_toAgraphical_spatial,
        forwardsSpatial,
        DEFAULT,
        "Maintain after `to' has changed"
    ),
    SM(
        NAME_initialise,
        6,
        T_initialise_spatial,
        initialiseSpatial,
        DEFAULT,
        "Create from equations x1, y1, x2, y2, w, h"
    )
]
# PORT: spatial.c get_spatial
const get_spatial = nothing
# PORT: spatial.c rc_spatial
const rc_spatial = nothing
# PORT: spatial.c spatial_termnames
const spatial_termnames = [NAME_xFrom, NAME_yFrom, NAME_xTo, NAME_yTo, NAME_wTo, NAME_hTo]
# PORT: spatial.c spatial_decls
const spatial_decls = @ClassDecl(
    var_spatial, send_spatial, get_spatial, rc_spatial, 6, spatial_termnames
)

# PORT: spatial.c makeClassSpatial
@pce function makeClassSpatial(class::Class)::status
    return declareClass(class, spatial_decls)
end
