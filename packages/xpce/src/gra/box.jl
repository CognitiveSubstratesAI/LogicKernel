# UPSTREAM: swipl-devel packages/xpce/src/gra/box.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: box.c initialiseBox
@pce function initialiseBox(b::Box, w::PceInt, h::PceInt)::status
    initialiseGraphical(b, ZERO, ZERO, w, h)
    @assign b radius ZERO
    @assign b shadow NIL

    return SUCCEED
end

# PORT: box.c RedrawAreaBox
@pce function RedrawAreaBox(b::Box, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    state = fill_state(0, 0)

    initialiseDeviceGraphical(b, rx, ry, rw, rh)
    x, y, w, h = rx[], ry[], rw[], rh[]

    s = toShadow(b.shadow)
    s !== nothing && r_drop_shadow(s, NAME_box, x, y, w, h, valInt(b.radius))
    r_filloffset(b.fill_offset, x, y, state)
    r_thickness(valNum(b.pen))
    r_dash(b.texture)
    r_box(x, y, w, h, valInt(b.radius), b.fill)
    r_fillrestore(state)

    return RedrawAreaGraphical(b, a)
end

# PORT: box.c radiusBox
@pce function radiusBox(b::Box, r::PceInt)::status
    if r != b.radius
        @CHANGING_GRAPHICAL b begin
            @assign b radius r
            changedEntireImageGraphical(b)
        end
    end

    return SUCCEED
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: box.c T_initialise as T_initialise_box
const T_initialise_box = ["width=[int]", "height=[int]"]

# PORT: box.c var_box
const var_box = vardecl[
    SV(
        NAME_radius, "int", IV_GET | IV_STORE, radiusBox,
        NAME_appearance, "Rounding radius for corners"
    ),
    SV(
        NAME_shadow, "0..|shadow*", IV_GET | IV_STORE, shadowGraphical,
        NAME_appearance, "Drop shadow outside the box"
    ),
    SV(
        NAME_fill, TYPE_FILL, IV_GET | IV_STORE, fillGraphical,
        NAME_appearance, "Fill pattern for internals"
    ),
    SV(
        NAME_fillOffset, "point*", IV_GET | IV_STORE, fillOffsetGraphical,
        NAME_appearance, "Offset for using <-fill"
    )
]

# PORT: box.c send_box
const send_box = senddecl[
    SM(
    NAME_initialise, 2, T_initialise_box, initialiseBox,
    DEFAULT, "Create box from width and height"
),
]

# PORT: box.c get_box
const get_box = nothing

# PORT: box.c rc_box
const rc_box = nothing

# PORT: box.c box_termnames
const box_termnames = Name[NAME_width, NAME_height]

# PORT: box.c box_decls
const box_decls = ClassDecl(var_box, send_box, get_box, rc_box, 2, box_termnames)

# PORT: box.c makeClassBox
@pce function makeClassBox(class::Class)::status
    declareClass(class, box_decls)

    cloneStyleVariableClass(class, NAME_fill, NAME_reference)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaBox))

    return SUCCEED
end
