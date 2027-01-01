# UPSTREAM: swipl-devel packages/xpce/src/gra/figure.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── create ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: figure.c initialiseFigure
@pce function initialiseFigure(f::Figure)::status
    initialiseDevice(f)
    @assign f background NIL
    @assign f pen ZERO
    @assign f border ZERO
    @assign f radius ZERO
    @assign f elevation NIL
    @assign f transform NIL
    @assign f local_area newObject(GD.ClassArea)
    @assign f shadow NIL
    @assign f clip_path NIL
    @assign f blend NAME_normal
    @assign f status NAME_allActive

    return SUCCEED
end

# ── redraw ──────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: figure.c RedrawBoxFigure
@pce function RedrawBoxFigure(f::Figure, area::Area)::PceAny
    rval::PceAny = NIL
    s = toShadow(f.shadow)

    if f.pen != ZERO || notNil(f.background) || notNil(f.elevation) || s !== nothing
        x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

        initialiseDeviceGraphical(f, x, y, w, h)
        s !== nothing && r_drop_shadow(s, NAME_box, x[], y[], w[], h[], valNum(f.radius))
        if f.pen == ZERO && f.radius == ZERO && isNil(f.elevation)
            r_fill(x[], y[], w[], h[], f.background)
            rval = f.background
        else
            r_thickness(valNum(f.pen))
            r_dash(f.texture)

            if notNil(f.elevation)
                r_3d_box(x[], y[], w[], h[], valInt(f.radius), f.elevation, true)
                rval = f.elevation.background
            else
                r_box(x[], y[], w[], h[], valInt(f.radius), f.background)
                rval = f.background
            end
        end
    end

    return rval
end

# PORT: figure.c clipPathChildren
"""
Clip to f.clip_path, whose points are in the coordinate system of the children. Returns true if a clip must be undone using
d_clip_done().
"""
@pce function clipPathChildren(f::Figure)::Bool
    if notNil(f.clip_path)
        p = Path(f.clip_path)

        ComputeGraphical(p)
        p.kind == NAME_smooth && isNil(p.interpolation) && return false
        r_clip_path(
            p.kind == NAME_smooth ? p.interpolation : p.points,
            valNum(p.offset.x), valNum(p.offset.y),
            p.kind == NAME_smooth ? 0.0 : valNum(p.radius),
            p.closed == ON, p.fill_rule
        )
        return true
    end

    return false
end

# PORT: figure.c RedrawChildrenFigure
"""
Paint the children of `f`, with f.transform applied and clipped to f.clip_path.

If there is a transform, after EnterRedrawAreaDevice the incoming `area` is in the figure's POST-transform local coord (where
the rotated pixel AABB lives), but the children's own `area` slots live in PRE-transform local coord. RedrawArea's overlap
test would then mis-clip the children -- visible as text disappearing at +/-180 degrees rotation or small scales. We replace
`area` with the figure's local_area for the children loop, which is always in pre-transform coord and encloses every child;
cairo's clip (and the dirty-rect filtering done by changed_window) still keeps the paint area minimal. Exit restores the
original area.
"""
@pce function RedrawChildrenFigure(f::Figure, area::Area)::Nothing
    ctx = device_draw_context(ZERO, ZERO, ZERO, ZERO)
    dev = Device(f)
    transformed = notNil(f.transform) && !transformIsIdentity(f.transform)

    if EnterRedrawAreaDevice(dev, area, ctx)
        saved = r_transform_save(0, 0)

        if transformed
            la = f.local_area

            area.x = la.x
            area.y = la.y
            area.w = la.w
            area.h = la.h
        end

        if notNil(dev.layout_manager)
            qadSendv(dev.layout_manager, NAME_redrawBackground, 1, PceAny[area])
        end

        transformed && r_push_transform(f.transform, saved)
        clipped = clipPathChildren(f)
        @for_cell cell dev.graphicals begin
            RedrawArea(cell.value, area)
        end
        clipped && d_clip_done()
        transformed && r_pop_transform(saved)

        if notNil(dev.layout_manager)
            qadSendv(dev.layout_manager, NAME_redrawForeground, 1, PceAny[area])
        end

        ExitRedrawAreaDevice(dev, area, ctx)
    end

    RedrawAreaGraphical(f, area)
end

# PORT: figure.c RedrawAreaFigure
@pce function RedrawAreaFigure(f::Figure, area::Area)::status
    bg = RedrawBoxFigure(f, area)
    obg::PceAny = notNil(bg) ? r_background(bg) : nothing

    RedrawChildrenFigure(f, area)

    obg !== nothing && r_background(obg)

    return SUCCEED
end

# ── outline ─────────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: figure.c computeBoundingBoxFigure
@pce function computeBoundingBoxFigure(f::Figure)::status
    if f.badBoundingBox == ON
        a = f.area
        ox, oy, ow, oh = a.x, a.y, a.w, a.h
        transformed = notNil(f.transform) && !transformIsIdentity(f.transform)

        computeBoundingBoxDevice(f)

        # f.area now holds the un-transformed children union, translated by dev.offset (and clipped by clip_area in local
        # coords). Snapshot the local-coord bbox into f.local_area; later phases (events, damage) need it.
        offx = valInt(f.offset.x)
        offy = valInt(f.offset.y)
        f.local_area.x = toInt(valInt(f.area.x) - offx)
        f.local_area.y = toInt(valInt(f.area.y) - offy)
        f.local_area.w = f.area.w
        f.local_area.h = f.area.h

        if transformed
            # Project local_area through the transform, then re-apply offset to land back in parent coords.
            transformAreaToIntAABB(f.transform, f.local_area, f.area)
            f.area.x = toInt(valInt(f.area.x) + offx)
            f.area.y = toInt(valInt(f.area.y) + offy)
        end

        f.border != ZERO && increaseArea(f.area, f.border)
        f.pen != ZERO && increaseArea(f.area, f.pen)

        if ox != a.x || oy != a.y || ow != a.w || oh != a.h
            changedAreaGraphical(f, ox, oy, ow, oh)
        end
    end

    return SUCCEED
end

# PORT: figure.c computeFigure
@pce function computeFigure(f::Figure)::status
    if notNil(f.request_compute)
        if f.pen != ZERO || notNil(f.background)
            @CHANGING_GRAPHICAL f begin
                computeGraphicalsDevice(f)
                computeLayoutDevice(f)
                computeBoundingBoxFigure(f)
            end
        else
            computeGraphicalsDevice(f)
            computeLayoutDevice(f)
            computeBoundingBoxFigure(f)
        end

        @assign f request_compute NIL
    end

    return SUCCEED
end

# ── attributes ──────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: figure.c statusFigure
@pce function statusFigure(f::Figure, stat::Name)::status
    if stat == NAME_allActive
        @for_cell cell f.graphicals begin
            DisplayedGraphical(cell.value, ON)
        end
    else
        @for_cell cell f.graphicals begin
            gr = Graphical(cell.value)

            DisplayedGraphical(gr, gr.name == stat ? ON : OFF)
        end
        @assign f status stat
    end

    requestComputeDevice(f, DEFAULT)

    return SUCCEED
end

# PORT: figure.c nextStatusFigure
@pce function nextStatusFigure(f::Figure)::status
    f.status == NAME_allActive && return FAIL

    @for_cell cell f.graphicals begin
        gr = Graphical(cell.value)

        if gr.name == f.status
            gr2 = Graphical(notNil(cell.next) ? cell.next.value : f.graphicals.head.value)

            return statusFigure(f, gr2.name)
        end
    end

    return FAIL
end

# PORT: figure.c backgroundFigure
@pce function backgroundFigure(f::Figure, bg::Image)::status
    if f.background != bg
        @CHANGING_GRAPHICAL f begin
            @assign f background bg
            if notNil(f.elevation)
                @assign f elevation getModifyElevation(
                    f.elevation, NAME_colour, isNil(bg) ? DEFAULT : bg
                )
            end
            changedEntireImageGraphical(f)
        end
    end

    return SUCCEED
end

# PORT: figure.c clipAreaFigure
@pce function clipAreaFigure(f::Device, a::Area)::status
    @assign f badBoundingBox ON
    @assign f clip_area a
    requestComputeDevice(f, DEFAULT)

    return SUCCEED
end

# PORT: figure.c getClipAreaFigure
@pce function getClipAreaFigure(f::Figure)::Area
    return f.clip_area
end

# PORT: figure.c elevationFigure
@pce function elevationFigure(f::Figure, e::Elevation)::status
    return assignGraphical(f, NAME_elevation, e)
end

# PORT: figure.c blendFigure
@pce function blendFigure(f::Figure, blend::Name)::status
    if f.blend != blend
        @CHANGING_GRAPHICAL f begin
            @assign f blend blend
            changedEntireImageGraphical(f)
        end
    end

    return SUCCEED
end

# PORT: figure.c clipPathFigure
@pce function clipPathFigure(f::Figure, p::Path)::status
    @CHANGING_GRAPHICAL f begin
        @assign f clip_path p
        changedEntireImageGraphical(f)
    end

    return SUCCEED
end

# PORT: figure.c transformFigure
"""
Attach an optional 2D affine transform to the figure's contents. @nil restores the un-transformed default.

Unlike a "pure" slot setter we always invalidate here, even when the passed transform is the same object as the current one:
callers typically modify a single transform in place (e.g. driven by a slider) and re-assign it to trigger repaint.
"""
@pce function transformFigure(f::Figure, t::Transform)::status
    @CHANGING_GRAPHICAL f begin
        @assign f transform t
        requestComputeDevice(f, DEFAULT)
        changedEntireImageGraphical(f)
    end

    return SUCCEED
end

# PORT: figure.c get_or_make_transform
"""
The figure's transform, to compose an operation into. If the figure has no transform yet (the @nil default), one is created
lazily and set to the identity before the operation is applied. After composing, the figure is invalidated
(`transform_changed`) so that bounding box, damage and repaint pick up the new transform on the next round.
"""
@pce function get_or_make_transform(f::Figure)::Transform
    if isNil(f.transform)
        t = newObject(GD.ClassTransform)
        @assign f transform t
    end
    return f.transform
end

# PORT: figure.c transform_changed
@pce function transform_changed(f::Figure)::Nothing
    requestComputeDevice(f, DEFAULT)
    changedEntireImageGraphical(f)
end

# PORT: figure.c translateFigure
@pce function translateFigure(f::Figure, dx::Num, dy::Num)::status
    t = get_or_make_transform(f)
    @CHANGING_GRAPHICAL f begin
        translateTransform(t, dx, dy)
        transform_changed(f)
    end
    return SUCCEED
end

# PORT: figure.c scaleFigureMethod
@pce function scaleFigureMethod(f::Figure, sx::Num, sy::Num)::status
    t = get_or_make_transform(f)
    @CHANGING_GRAPHICAL f begin
        scaleTransform(t, sx, sy)
        transform_changed(f)
    end
    return SUCCEED
end

# PORT: figure.c rotateFigure
@pce function rotateFigure(f::Figure, degrees::Num)::status
    t = get_or_make_transform(f)
    @CHANGING_GRAPHICAL f begin
        rotateTransform(t, degrees)
        transform_changed(f)
    end
    return SUCCEED
end

# PORT: figure.c shearFigureMethod
@pce function shearFigureMethod(f::Figure, kx::Num, ky::Num)::status
    t = get_or_make_transform(f)
    @CHANGING_GRAPHICAL f begin
        shearTransform(t, kx, ky)
        transform_changed(f)
    end
    return SUCCEED
end

# PORT: figure.c radiusFigure
@pce function radiusFigure(f::Figure, radius::Num)::status
    return assignGraphical(f, NAME_radius, radius)
end

# PORT: figure.c borderFigure
@pce function borderFigure(f::Figure, border::Num)::status
    if f.border != border
        @assign f border border
        requestComputeDevice(f, DEFAULT)
    end

    return SUCCEED
end

# PORT: figure.c displayFigure
@pce function displayFigure(f::Figure, gr::Graphical, pos::Point)::status
    notDefault(pos) && setGraphical(gr, pos.x, pos.y, DEFAULT, DEFAULT)

    @TRY DeviceGraphical(gr, f)
    return DisplayedGraphical(
        gr, f.status == NAME_allActive || f.status == gr.name ? ON : OFF
    )
end

# PORT: figure.c makeClassFigure
@pce function makeClassFigure(class::Class)::status
    sourceClass(class, SendFunc(makeClassFigure), @__FILE__)

    localClass(
        class, NAME_status, NAME_visibility, "name", NAME_get,
        "Name of visible graphical (or all_active)"
    )
    localClass(
        class, NAME_background, NAME_appearance, TYPE_FILL, NAME_get,
        "Fill pattern used as background"
    )
    localClass(
        class, NAME_border, NAME_appearance, "num", NAME_get, "Border around graphicals"
    )
    localClass(class, NAME_radius, NAME_appearance, "num", NAME_get, "Radius of outline")
    localClass(
        class, NAME_elevation, NAME_appearance, "elevation*", NAME_get,
        "Elevation from background"
    )
    localClass(
        class, NAME_transform, NAME_appearance, "transform*", NAME_get,
        "Optional 2D affine transform applied to contents"
    )
    localClass(
        class, NAME_localArea, NAME_area, "area", NAME_get,
        "Children bbox in figure-local coords (before transform/offset)"
    )
    localClass(
        class, NAME_shadow, NAME_appearance, "0..|shadow*", NAME_get,
        "Drop shadow outside the figure"
    )
    localClass(
        class, NAME_clipPath, NAME_appearance, "path*", NAME_get,
        "Clip the contents to this path"
    )
    localClass(
        class, NAME_blend, NAME_appearance,
        "{normal,multiply,screen,overlay,darken,lighten," *
        "color_dodge,color_burn,hard_light,soft_light,difference," *
        "exclusion,hue,saturation,color,luminosity,add}",
        NAME_get,
        "How the figure is composited onto what is below it"
    )

    setRedrawFunctionClass(class, SendFunc(RedrawAreaFigure))

    storeMethod(class, NAME_status, SendFunc(statusFigure))
    storeMethod(class, NAME_background, SendFunc(backgroundFigure))
    storeMethod(class, NAME_clipArea, SendFunc(clipAreaFigure))
    storeMethod(class, NAME_border, SendFunc(borderFigure))
    storeMethod(class, NAME_radius, SendFunc(radiusFigure))
    storeMethod(class, NAME_elevation, SendFunc(elevationFigure))
    storeMethod(class, NAME_transform, SendFunc(transformFigure))
    storeMethod(class, NAME_shadow, SendFunc(shadowGraphical))
    storeMethod(class, NAME_clipPath, SendFunc(clipPathFigure))
    storeMethod(class, NAME_blend, SendFunc(blendFigure))

    sendMethod(
        class, NAME_initialise, DEFAULT, 0,
        "Create figure",
        SendFunc(initialiseFigure)
    )
    sendMethod(
        class, NAME_compute, NAME_update, 0,
        "Recompute figure (handle <-border)",
        SendFunc(computeFigure)
    )
    sendMethod(
        class, NAME_nextStatus, NAME_visibility, 0,
        "Make next in <-graphicals visible",
        SendFunc(nextStatusFigure)
    )
    sendMethod(
        class, NAME_display, NAME_organisation, 2, "graphical", "[point]",
        "Display graphical at point",
        SendFunc(displayFigure)
    )
    sendMethod(
        class, NAME_translate, NAME_calculate, 2, "dx=num", "dy=num",
        "Compose translate(dx,dy) into the figure's transform",
        SendFunc(translateFigure)
    )
    sendMethod(
        class, NAME_scale, NAME_calculate, 2, "sx=num", "sy=[num]",
        "Compose scale(sx,sy) into the figure's transform",
        SendFunc(scaleFigureMethod)
    )
    sendMethod(
        class, NAME_rotate, NAME_calculate, 1, "degrees=num",
        "Compose rotate(degrees) into the figure's transform",
        SendFunc(rotateFigure)
    )
    sendMethod(
        class, NAME_shear, NAME_calculate, 2, "kx=num", "ky=num",
        "Compose shear(kx,ky) into the figure's transform",
        SendFunc(shearFigureMethod)
    )

    getMethod(
        class, NAME_clipArea, NAME_scroll, "area", 0,
        "Clip area associated with figure",
        GetFunc(getClipAreaFigure)
    )

    return SUCCEED
end
