# UPSTREAM: swipl-devel packages/xpce/src/gra/circle.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The changing static of circle.c: `evtol` of inEventAreaCircle()."
mutable struct circle_state
    evtol::Int
end
const S_circle = circle_state(-1)

# PORT: circle.c initialiseCircle
@pce function initialiseCircle(c::Circle, w::PceInt)::status
    initialiseGraphical(c, ZERO, ZERO, w, w)
    @assign c fill NIL
    @assign c shadow NIL

    return SUCCEED
end

# PORT: circle.c RedrawAreaCircle
@pce function RedrawAreaCircle(c::Circle, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(c, rx, ry, rw, rh)
    x, y, w, h = NormaliseArea(rx[], ry[], rw[], rh[])
    s = toShadow(c.shadow)
    s !== nothing && r_drop_shadow(s, NAME_ellipse, x, y, w, h, 0)
    r_thickness(valNum(c.pen))
    r_dash(c.texture)
    r_ellipse(x, y, w, h, c.fill)

    return RedrawAreaGraphical(c, a)
end

# PORT: circle.c radiusCircle
@pce function radiusCircle(c::Circle, r::PceInt)::status
    d = mul(r, TWO)

    return setGraphical(c, DEFAULT, DEFAULT, d, d)
end

# PORT: circle.c getRadiusCircle
@pce function getRadiusCircle(c::Circle)::PceInt
    return divPCE(c.area.w, TWO)
end

# PORT: circle.c rotateCircle
"The function takes the circle only (circle.c:84), its row passes the angle too (circle.c:174); C ignores it."
rotateCircle(c, args...)::status = SUCCEED

# PORT: circle.c diameterCircle
@pce function diameterCircle(c::Circle, n::PceInt)::status
    return setGraphical(c, DEFAULT, DEFAULT, n, n)
end

# PORT: circle.c getDiameterCircle
@pce function getDiameterCircle(c::Circle)::PceInt
    return c.area.w
end

# PORT: circle.c insideCircle
@pce function insideCircle(c::Circle, xc::PceInt, yc::PceInt)::status
    a = c.area
    return ellipseNormDistance(
        valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h), valInt(xc), valInt(yc)
    ) <= 1.0
end

# PORT: circle.c inEventAreaCircle
"Event hit: inside the circle or within event_tolerance pixels."
@pce function inEventAreaCircle(c::Circle, xc::PceInt, yc::PceInt)::status
    a = c.area
    ax = valInt(a.x)
    ay = valInt(a.y)
    aw = valInt(a.w)
    ah = valInt(a.h)
    px = valInt(xc)
    py = valInt(yc)

    if S_circle.evtol < 0
        v = getClassVariableValueObject(c, NAME_eventTolerance)
        S_circle.evtol = v !== nothing ? valInt(v) : 5
    end
    evtol = S_circle.evtol

    return ellipseNormDistance(
        ax - evtol, ay - evtol, aw + 2 * evtol, ah + 2 * evtol, px, py
    ) <= 1.0
end

# PORT: circle.c geometryCircle
@pce function geometryCircle(
    c::Circle, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if isDefault(w)
        d = isDefault(h) ? DEFAULT : h
    else
        d = if isDefault(h)
            w
        elseif valInt(w) < valInt(h)
            w
        else
            h
        end
    end

    return geometryGraphical(c, x, y, d, d)
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: circle.c T_geometry as T_geometry_circle
const T_geometry_circle = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: circle.c T_inside as T_inside_circle
const T_inside_circle = ["x=int", "y=int"]

# PORT: circle.c var_circle
const var_circle = vardecl[
    SV(
        NAME_fill, TYPE_FILL, IV_GET | IV_STORE, fillGraphical,
        NAME_appearance, "Fill pattern for internals"
    ),
    SV(
        NAME_shadow, "0..|shadow*", IV_GET | IV_STORE, shadowGraphical,
        NAME_appearance, "Drop shadow outside the circle"
    )
]

# PORT: circle.c send_circle
const send_circle = senddecl[
    SM(
        NAME_initialise, 1, "diameter=[int]", initialiseCircle,
        DEFAULT, "Create circle from diameter"
    ),
    SM(NAME_diameter, 1, "int", diameterCircle, NAME_area, "Set diameter"),
    SM(
        NAME_geometry, 4, T_geometry_circle, geometryCircle,
        NAME_area, "Force width and height to be equal"
    ),
    SM(NAME_radius, 1, "int", radiusCircle, NAME_area, "Set radius (= half diameter)"),
    SM(NAME_rotate, 1, "int", rotateCircle, NAME_rotate, "Rotate (does nothing)"),
    SM(
        NAME_inside, 2, T_inside_circle, insideCircle,
        NAME_event, "Test whether (X,Y) is inside the circle"
    )
]

# PORT: circle.c get_circle
const get_circle = getdecl[
    GM(
        NAME_diameter, 0, "int", nothing, getDiameterCircle,
        NAME_area, "Diameter (= twice radius)"
    ),
    GM(
        NAME_radius, 0, "int", nothing, getRadiusCircle,
        NAME_area, "Radius (= half diameter"
    )
]

# PORT: circle.c rc_circle
const rc_circle = classvardecl[
    RC(NAME_selectionHandles, "name", "sides", "Visual feedback of <->selected"),
]

# PORT: circle.c circle_termnames
const circle_termnames = Name[NAME_diameter]

# PORT: circle.c circle_decls
const circle_decls = ClassDecl(
    var_circle, send_circle, get_circle, rc_circle, 1, circle_termnames
)

# PORT: circle.c makeClassCircle
@pce function makeClassCircle(class::Class)::status
    declareClass(class, circle_decls)

    cloneStyleVariableClass(class, NAME_fill, NAME_reference)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaCircle))
    setInEventAreaFunctionClass(class, SendFunc(inEventAreaCircle))

    return SUCCEED
end
