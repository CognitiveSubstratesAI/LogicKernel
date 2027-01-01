# UPSTREAM: swipl-devel packages/xpce/src/gra/handle.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: handle.c initialiseHandle
@pce function initialiseHandle(
    h::Handle, x::Expression, y::Expression, kind::Name, name::Name
)::status
    isDefault(kind) && (kind = NAME_link)
    isDefault(name) && (name = kind)

    @assign h xPosition x
    @assign h yPosition y
    @assign h kind kind
    @assign h name name

    return SUCCEED
end

# PORT: handle.c getXYHandle
@pce function getXYHandle(
    h::Handle, gr::Graphical, dev::Device,
    X::Union{Nothing, Ref{PceInt}}, Y::Union{Nothing, Ref{PceInt}}
)::status
    isDefault(dev) && (dev = gr.device)

    # Resolve the handle's position in gr's local coord.
    hx::PceInt = ZERO
    hy::PceInt = ZERO
    if X !== nothing
        hx = getValueExpression(h.xPosition, GD.VarW, gr.area.w, GD.VarH, gr.area.h)
        hx === nothing && return FAIL
    end
    if Y !== nothing
        hy = getValueExpression(h.yPosition, GD.VarW, gr.area.w, GD.VarH, gr.area.h)
        hy === nothing && return FAIL
    end

    if deviceChainHasTransform(gr)
        # Map the handle through ancestor figure->transforms.
        target = Ref{Device}(dev)
        ox, oy = Ref(0.0), Ref(0.0)
        if !graphicalToDeviceCoord(
            gr, target, Float64(valInt(hx)), Float64(valInt(hy)), ox, oy
        )
            return FAIL
        end
        X !== nothing && (X[] = toInt(unsafe_trunc(Int, floor(ox[] + 0.5))))
        Y !== nothing && (Y[] = toInt(unsafe_trunc(Int, floor(oy[] + 0.5))))
        return SUCCEED
    end

    rdev = Ref{Device}(dev)
    gx, gy = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
    @TRY get_absolute_xy_graphical(gr, rdev, gx, gy)
    dev = rdev[]

    X !== nothing && (X[] = add(hx, gx[]))
    Y !== nothing && (Y[] = add(hy, gy[]))

    @DEBUG NAME_handle Cprintf(
        "handle %s on gr=%s,dev=%s at x=%s,y=%s\n",
        pp(h.name), pp(gr), pp(dev),
        X !== nothing ? "" : pp(X[]), Y !== nothing ? "" : pp(Y[])
    )

    return SUCCEED
end

# PORT: handle.c getPositionHandle
@pce function getPositionHandle(
    h::Handle, gr::Graphical, dev::Device
)::Union{Nothing, Point}
    x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    getXYHandle(h, gr, dev, x, y) || return nothing

    return answerObject(GD.ClassPoint, x[], y[])
end

# PORT: handle.c getXHandle
@pce function getXHandle(h::Handle, gr::Graphical, dev::Device)::PceInt
    x = Ref{PceInt}(nothing)

    getXYHandle(h, gr, dev, x, nothing) || return nothing

    return x[]
end

# PORT: handle.c getYHandle
@pce function getYHandle(h::Handle, gr::Graphical, dev::Device)::PceInt
    y = Ref{PceInt}(nothing)

    getXYHandle(h, gr, dev, nothing, y) || return nothing

    return y[]
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: handle.c T_relative_toAgraphical_coordinate_system_ofADdeviceD as T_relative_toAgraphical_coordinate_system_ofADdeviceD_handle
const T_relative_toAgraphical_coordinate_system_ofADdeviceD_handle = [
    "relative_to=graphical", "coordinate_system_of=[device]"
]
# PORT: handle.c T_initialise as T_initialise_handle
const T_initialise_handle = ["x=expression", "y=expression", "kind=[name]", "name=[name]"]

# PORT: handle.c var_handle
const var_handle = vardecl[
    IV(
        NAME_xPosition, "expression", IV_BOTH,
        NAME_location, "Expression for X in variable `w'"
    ),
    IV(
        NAME_yPosition, "expression", IV_BOTH,
        NAME_location, "Expression for Y in variable `h'"
    ),
    IV(NAME_kind, "name", IV_BOTH, NAME_relation, "Kind of valid connection end-point"),
    IV(NAME_name, "name", IV_BOTH, NAME_name, "Logical name of handle")
]

# PORT: handle.c send_handle
const send_handle = senddecl[
    SM(
    NAME_initialise, 4, T_initialise_handle, initialiseHandle,
    DEFAULT, "Create from X-, Y expression, kind and name"
),
]

# PORT: handle.c get_handle
const get_handle = getdecl[
    GM(
        NAME_position, 2, "point",
        T_relative_toAgraphical_coordinate_system_ofADdeviceD_handle, getPositionHandle,
        NAME_location, "New point with position on graphical relative to device"
    ),
    GM(
        NAME_x, 2, "int",
        T_relative_toAgraphical_coordinate_system_ofADdeviceD_handle, getXHandle,
        NAME_location, "X-position on graphical relative to device"
    ),
    GM(
        NAME_y, 2, "int",
        T_relative_toAgraphical_coordinate_system_ofADdeviceD_handle, getYHandle,
        NAME_location, "Y-position on graphical relative to device"
    )
]

# PORT: handle.c rc_handle
const rc_handle = nothing

# PORT: handle.c handle_termnames
const handle_termnames = Name[NAME_xPosition, NAME_yPosition, NAME_kind, NAME_name]

# PORT: handle.c handle_decls
const handle_decls = ClassDecl(
    var_handle, send_handle, get_handle, rc_handle, 4, handle_termnames
)

# PORT: handle.c makeClassHandle
@pce function makeClassHandle(class::Class)::status
    declareClass(class, handle_decls)

    return SUCCEED
end
