# UPSTREAM: swipl-devel packages/xpce/src/gra/coords.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Coordinate mapping that is aware of figure->transform.
#
# The fundamental walk goes UP the device chain from a graphical or device toward its containing window, composing at each
# step:
#
#   1. (optional) the device's figure->transform on the input point
#   2. the device's `offset' as a translation
#
# For a graphical, an initial translation by gr->area->{x,y} maps from gr's local coord (relative to its own area origin)
# into gr->device's children-coord system, before that loop runs.
#
# All math is performed in double, then rounded outward (floor/ceil with a near-integer snap) when an integer AABB is
# requested. See gra/transform.jl for the snap helper.

# PORT: coords.c aff
mutable struct aff
    xx::Float64                    # 2x2 linear part
    xy::Float64
    yx::Float64
    yy::Float64
    tx::Float64                    # translation
    ty::Float64
    aff() = new(0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
end

"C's struct assignment `*out = W`."
@inline function aff_set(out::aff, W::aff)::Nothing
    out.xx = W.xx
    out.xy = W.xy
    out.yx = W.yx
    out.yy = W.yy
    out.tx = W.tx
    out.ty = W.ty
    return nothing
end

# PORT: coords.c aff_identity
@pce function aff_identity(a::aff)::Nothing
    a.xx = 1.0
    a.xy = 0.0
    a.yx = 0.0
    a.yy = 1.0
    a.tx = 0.0
    a.ty = 0.0
end

# PORT: coords.c aff_pre_translate
"W := T(dx, dy) * W. Pre-multiplying by a pure translation only shifts the translation column."
@pce function aff_pre_translate(W::aff, dx::Float64, dy::Float64)::Nothing
    W.tx += dx
    W.ty += dy
end

# PORT: coords.c aff_post_translate
"W := W * T(dx, dy). Post-multiplying by a translation moves the translation column through W's linear part."
@pce function aff_post_translate(W::aff, dx::Float64, dy::Float64)::Nothing
    W.tx += W.xx * dx + W.xy * dy
    W.ty += W.yx * dx + W.yy * dy
end

# PORT: coords.c aff_pre_compose_transform
"""
    aff_pre_compose_transform(W, t)

W := M * W, where M comes from a Transform xpce object. Pre-multiplying by an affine M:

    new.linear      = M.linear * W.linear
    new.translation = M.linear * W.translation + M.translation
"""
@pce function aff_pre_compose_transform(W::aff, t::Transform)::Nothing
    mxx, mxy = valNum(t.xx), valNum(t.xy)
    myx, myy = valNum(t.yx), valNum(t.yy)
    mtx, mty = valNum(t.tx), valNum(t.ty)

    xx = mxx * W.xx + mxy * W.yx
    xy = mxx * W.xy + mxy * W.yy
    yx = myx * W.xx + myy * W.yx
    yy = myx * W.xy + myy * W.yy
    tx = mxx * W.tx + mxy * W.ty + mtx
    ty = myx * W.tx + myy * W.ty + mty

    W.xx = xx
    W.xy = xy
    W.yx = yx
    W.yy = yy
    W.tx = tx
    W.ty = ty
end

# PORT: coords.c aff_apply
@pce function aff_apply(
    W::aff, x::Float64, y::Float64, ox::Ref{Float64}, oy::Ref{Float64}
)::Nothing
    ox[] = W.xx * x + W.xy * y + W.tx
    oy[] = W.yx * x + W.yy * y + W.ty
end

# PORT: coords.c aff_invert
@pce function aff_invert(W::aff, inv::aff)::Bool
    det = W.xx * W.yy - W.xy * W.yx

    abs(det) < 1.0e-300 && return false

    inv.xx = W.yy / det
    inv.xy = -W.xy / det
    inv.yx = -W.yx / det
    inv.yy = W.xx / det
    inv.tx = (W.xy * W.ty - W.yy * W.tx) / det
    inv.ty = (W.yx * W.tx - W.xx * W.ty) / det
    return true
end

# PORT: coords.c compose_device_to_window
"""
    compose_device_to_window(dev, out)

Compose the affine that maps a point in `dev`'s children-coord system (pre-transform of dev) to the window's
children-coord system. Walks dev, dev->device, ... up to (and including) the enclosing window.

Returns false if `dev` is not displayed in any window.
"""
@pce function compose_device_to_window(dev::Device, out::aff)::Bool
    W = aff()
    aff_identity(W)

    while notNil(dev)
        # The window terminates the walk and its own dev->offset is not part of the painting / event coordinate chain
        # (scroll_offset is handled separately by callers).
        if instanceOfObject(dev, GD.ClassWindow)
            aff_set(out, W)
            return true
        end
        if instanceOfObject(dev, GD.ClassFigure)
            f = Figure(dev)
            notNil(f.transform) &&
                !transformIsIdentity(f.transform) &&
                aff_pre_compose_transform(W, f.transform)
        end
        aff_pre_translate(W, Float64(valInt(dev.offset.x)), Float64(valInt(dev.offset.y)))
        dev = dev.device
    end

    return false
end

# PORT: coords.c compose_graphical_to_window
"""
    compose_graphical_to_window(gr, out)

Compose the affine for a graphical: the gr->area translation maps gr-local to gr->device's children-coord (the rightmost
factor in the composition), then the device-chain walk takes us up to window.
"""
@pce function compose_graphical_to_window(gr::Graphical, out::aff)::Bool
    compose_device_to_window(gr.device, out) || return false
    aff_post_translate(out, Float64(valInt(gr.area.x)), Float64(valInt(gr.area.y)))
    return true
end

# ── public API ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: coords.c windowToDeviceLocalCoord
"""
    windowToDeviceLocalCoord(dev, wx, wy, lx, ly)

Inverse: map a point in window-coord into `dev`'s children-coord system. Fails if dev has no window ancestor or the
composed transform is singular.
"""
@pce function windowToDeviceLocalCoord(
    dev::Device, wx::Float64, wy::Float64, lx::Ref{Float64}, ly::Ref{Float64}
)::Bool
    W = aff()
    inv = aff()

    compose_device_to_window(dev, W) || return false
    aff_invert(W, inv) || return false
    aff_apply(inv, wx, wy, lx, ly)
    return true
end

# PORT: coords.c graphicalToDeviceCoord
"""
    graphicalToDeviceCoord(gr, target_io, lx, ly, ox, oy)

Map a point in `gr`'s local coord (relative to gr->area origin) into `*target_io`'s children-coord system, walking through
ancestor figure->transforms.

`*target_io` selects the stopping point:

  - DEFAULT or NIL: walk until reaching a window (or the root). `*target_io` is updated to the stopping device.
  - a specific device: walk until reaching that device. Returns false if it isn't an ancestor of gr.

The integer fast-path is not used here: callers that need it should check hasTransformInDeviceChain /
deviceChainHasTransform first.
"""
@pce function graphicalToDeviceCoord(
    gr::Graphical, target_io::Union{Nothing, Ref{Device}},
    lx::Float64, ly::Float64, ox::Ref{Float64}, oy::Ref{Float64}
)::Bool
    W = aff()
    target::Union{Nothing, Device} = nothing

    if target_io !== nothing && notDefault(target_io[]) && notNil(target_io[])
        target = target_io[]
    end

    aff_identity(W)
    aff_post_translate(W, Float64(valInt(gr.area.x)), Float64(valInt(gr.area.y)))

    cur = gr
    while notNil(cur.device) &&
          !instanceOfObject(cur.device, GD.ClassWindow) &&
          (target === nothing || cur.device != target)
        d = cur.device
        if instanceOfObject(d, GD.ClassFigure)
            f = Figure(d)
            notNil(f.transform) &&
                !transformIsIdentity(f.transform) &&
                aff_pre_compose_transform(W, f.transform)
        end
        aff_pre_translate(W, Float64(valInt(d.offset.x)), Float64(valInt(d.offset.y)))
        cur = Graphical(d)
    end

    target !== nothing && cur.device != target && return false

    if target_io !== nothing
        target_io[] = cur.device
    end

    aff_apply(W, lx, ly, ox, oy)
    return true
end

# PORT: coords.c graphicalToDeviceAreaAABB
"""
    graphicalToDeviceAreaAABB(gr, target_io, lx, ly, lw, lh, ox, oy, ow, oh)

Map an integer area in `gr`'s local coord into `*target_io`'s children-coord, taking the outward-rounded AABB. Same target
semantics as graphicalToDeviceCoord.
"""
@pce function graphicalToDeviceAreaAABB(
    gr::Graphical, target_io::Union{Nothing, Ref{Device}},
    lx::Int, ly::Int, lw::Int, lh::Int,
    ox::Ref{Int}, oy::Ref{Int}, ow::Ref{Int}, oh::Ref{Int}
)::Bool
    x0, y0 = Float64(lx), Float64(ly)
    x1, y1 = x0 + Float64(lw), y0 + Float64(lh)
    cx = (x0, x1, x1, x0)
    cy = (y0, y0, y1, y1)
    minx, miny = floatmax(Float64), floatmax(Float64)
    maxx, maxy = -floatmax(Float64), -floatmax(Float64)
    probe::Device = (target_io !== nothing ? target_io[] : NIL)

    for i in 1:4
        t = Ref{Device}(probe)
        rx, ry = Ref(0.0), Ref(0.0)
        graphicalToDeviceCoord(gr, t, cx[i], cy[i], rx, ry) || return false
        nx, ny = rx[], ry[]
        if i == 1 && target_io !== nothing
            target_io[] = t[]
        end
        nx < minx && (minx = nx)
        ny < miny && (miny = ny)
        nx > maxx && (maxx = nx)
        ny > maxy && (maxy = ny)
    end
    ox[] = unsafe_trunc(Int, floor(transformSnapInt(minx)))
    oy[] = unsafe_trunc(Int, floor(transformSnapInt(miny)))
    ow[] = unsafe_trunc(Int, ceil(transformSnapInt(maxx))) - ox[]
    oh[] = unsafe_trunc(Int, ceil(transformSnapInt(maxy))) - oy[]
    return true
end

# PORT: coords.c graphicalToWindowCoord
"Map a point in `gr`'s local coord (relative to gr->area origin) to the window-coord system."
@pce function graphicalToWindowCoord(
    gr::Graphical, lx::Float64, ly::Float64, wx::Ref{Float64}, wy::Ref{Float64}
)::Bool
    W = aff()

    compose_graphical_to_window(gr, W) || return false
    aff_apply(W, lx, ly, wx, wy)
    return true
end

# PORT: coords.c windowToGraphicalCoord
"Inverse: window-coord to gr-local. Fails if the composed transform is singular (e.g. scale by 0) or gr is not displayed."
@pce function windowToGraphicalCoord(
    gr::Graphical, wx::Float64, wy::Float64, lx::Ref{Float64}, ly::Ref{Float64}
)::Bool
    W = aff()
    inv = aff()

    compose_graphical_to_window(gr, W) || return false
    aff_invert(W, inv) || return false
    aff_apply(inv, wx, wy, lx, ly)
    return true
end

# PORT: coords.c deviceLocalAreaToWindowAABB
"""
    deviceLocalAreaToWindowAABB(dev, lx, ly, lw, lh, wx, wy, ww, wh)

Map an integer rect in `dev`'s children-coord to a window-coord AABB, rounded outward (floor min, ceil max with float-dust
snap). Returns false if `dev` has no window ancestor or the composition is singular. Used by damage propagation in
graphical.jl.
"""
@pce function deviceLocalAreaToWindowAABB(
    dev::Device, lx::Int, ly::Int, lw::Int, lh::Int,
    wx::Ref{Int}, wy::Ref{Int}, ww::Ref{Int}, wh::Ref{Int}
)::Bool
    W = aff()

    compose_device_to_window(dev, W) || return false

    x0, y0 = Float64(lx), Float64(ly)
    x1, y1 = x0 + Float64(lw), y0 + Float64(lh)
    cx = (x0, x1, x1, x0)
    cy = (y0, y0, y1, y1)
    minx, miny = floatmax(Float64), floatmax(Float64)
    maxx, maxy = -floatmax(Float64), -floatmax(Float64)
    rx, ry = Ref(0.0), Ref(0.0)

    for i in 1:4
        aff_apply(W, cx[i], cy[i], rx, ry)
        nx, ny = rx[], ry[]
        nx < minx && (minx = nx)
        ny < miny && (miny = ny)
        nx > maxx && (maxx = nx)
        ny > maxy && (maxy = ny)
    end

    ix = unsafe_trunc(Int, floor(transformSnapInt(minx)))
    iy = unsafe_trunc(Int, floor(transformSnapInt(miny)))
    ix1 = unsafe_trunc(Int, ceil(transformSnapInt(maxx)))
    iy1 = unsafe_trunc(Int, ceil(transformSnapInt(maxy)))
    wx[] = ix
    wy[] = iy
    ww[] = ix1 - ix
    wh[] = iy1 - iy
    return true
end

# PORT: coords.c hasTransformInDeviceChain
"""
    hasTransformInDeviceChain(dev)

Fast-path predicate: does the device chain starting at `dev` (inclusive) up to the enclosing window carry a non-identity
figure->transform?
"""
@pce function hasTransformInDeviceChain(dev::Device)::Bool
    while notNil(dev)
        instanceOfObject(dev, GD.ClassWindow) && break
        if instanceOfObject(dev, GD.ClassFigure)
            f = Figure(dev)
            notNil(f.transform) && !transformIsIdentity(f.transform) && return true
        end
        dev = dev.device
    end
    return false
end

# PORT: coords.c deviceChainHasTransform
"""
    deviceChainHasTransform(gr)

Convenience wrapper for graphicals: checks gr->device upward, so that gr's own transform (if gr is itself a figure) does
NOT matter: only ancestor transforms affect mapping a gr-local coordinate.
"""
@pce function deviceChainHasTransform(gr::Graphical)::Bool
    return hasTransformInDeviceChain(gr.device)
end
