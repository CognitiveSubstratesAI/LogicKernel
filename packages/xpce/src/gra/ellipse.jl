# UPSTREAM: swipl-devel packages/xpce/src/gra/ellipse.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The changing static of ellipse.c: `evtol` of inEventAreaEllipse()."
mutable struct ellipse_state
    evtol::Int
end
const S_ellipse = ellipse_state(-1)

# PORT: ellipse.c ellipseNormDistance
"""
Test the normalised ellipse-space distance of (px, py) from the centre of the axis-aligned bounding box
(ax, ay, aw, ah).  A return value <= 1 means the point is inside the ellipse inscribed in that box; larger values are
outside.  Semi-axes below 1 are clamped to avoid a division by zero on degenerate 0-width shapes.
"""
@pce function ellipseNormDistance(
    ax::Int, ay::Int, aw::Int, ah::Int, px::Int, py::Int
)::Float64
    rx = aw / 2.0
    ry = ah / 2.0
    cx = ax + rx
    cy = ay + ry

    rx < 1 && (rx = 1.0)
    ry < 1 && (ry = 1.0)
    dx = (px - cx) / rx
    dy = (py - cy) / ry
    return sqrt(dx * dx + dy * dy)
end

# PORT: ellipse.c initialiseEllipse
@pce function initialiseEllipse(e::EllipseObj, w::PceInt, h::PceInt)::status
    initialiseGraphical(e, ZERO, ZERO, w, h)
    @assign e shadow NIL
    @assign e fill NIL

    return SUCCEED
end

# PORT: ellipse.c RedrawAreaEllipse
@pce function RedrawAreaEllipse(e::EllipseObj, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(e, rx, ry, rw, rh)
    x, y, w, h = NormaliseArea(rx[], ry[], rw[], rh[])
    r_dash(e.texture)

    s = toShadow(e.shadow)
    s !== nothing && r_drop_shadow(s, NAME_ellipse, x, y, w, h, 0)
    r_thickness(valNum(e.pen))
    r_ellipse(x, y, w, h, e.fill)

    return RedrawAreaGraphical(e, a)
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: ellipse.c T_initialise as T_initialise_ellipse
const T_initialise_ellipse = ["width=[int]", "height=[int]"]

# PORT: ellipse.c var_ellipse
const var_ellipse = vardecl[
    SV(
        NAME_shadow, "0..|shadow*", IV_GET | IV_STORE, shadowGraphical,
        NAME_appearance, "Drop shadow outside the ellipse"
    ),
    SV(
        NAME_fill, TYPE_FILL, IV_GET | IV_STORE, fillGraphical,
        NAME_appearance, "Fill pattern for internals"
    )
]

# PORT: ellipse.c insideEllipse
@pce function insideEllipse(e::EllipseObj, xc::PceInt, yc::PceInt)::status
    a = e.area
    return ellipseNormDistance(
        valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h), valInt(xc), valInt(yc)
    ) <= 1.0
end

# PORT: ellipse.c inEventAreaEllipse
"""
Event hit: inside the ellipse, or within event_tolerance pixels of its outline (implemented as "inside a slightly
larger ellipse").
"""
@pce function inEventAreaEllipse(e::EllipseObj, xc::PceInt, yc::PceInt)::status
    a = e.area
    ax = valInt(a.x)
    ay = valInt(a.y)
    aw = valInt(a.w)
    ah = valInt(a.h)
    px = valInt(xc)
    py = valInt(yc)

    if S_ellipse.evtol < 0
        v = getClassVariableValueObject(e, NAME_eventTolerance)
        S_ellipse.evtol = v !== nothing ? valInt(v) : 5
    end
    evtol = S_ellipse.evtol

    return ellipseNormDistance(
        ax - evtol, ay - evtol, aw + 2 * evtol, ah + 2 * evtol, px, py
    ) <= 1.0
end

# PORT: ellipse.c T_inside as T_inside_ellipse
const T_inside_ellipse = ["x=int", "y=int"]

# PORT: ellipse.c send_ellipse
const send_ellipse = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_ellipse, initialiseEllipse,
        DEFAULT, "Create ellipse from width and height"
    ),
    SM(
        NAME_inside, 2, T_inside_ellipse, insideEllipse,
        NAME_event, "Test whether (X,Y) is inside the ellipse"
    )
]

# PORT: ellipse.c get_ellipse
const get_ellipse = nothing

# PORT: ellipse.c rc_ellipse
const rc_ellipse = classvardecl[RC(NAME_selectionHandles, RC_REFINE, "sides", nothing)]

# PORT: ellipse.c ellipse_termnames
const ellipse_termnames = Name[NAME_width, NAME_height]

# PORT: ellipse.c ellipse_decls
const ellipse_decls = ClassDecl(
    var_ellipse, send_ellipse, get_ellipse, rc_ellipse, 2, ellipse_termnames
)

# PORT: ellipse.c makeClassEllipse
@pce function makeClassEllipse(class::Class)::status
    declareClass(class, ellipse_decls)

    cloneStyleVariableClass(class, NAME_fill, NAME_reference)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaEllipse))
    setInEventAreaFunctionClass(class, SendFunc(inEventAreaEllipse))

    return SUCCEED
end
