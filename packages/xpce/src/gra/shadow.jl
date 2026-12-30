# UPSTREAM: swipl-devel packages/xpce/src/gra/shadow.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Class shadow describes a drop shadow as CSS `box-shadow' does: the shape of a graphical, moved by <-x_offset and
# <-y_offset, grown by <-spread, blurred over <-blur pixels and painted in <-colour, which normally has an alpha. It is drawn
# outside the graphical's <-area, which keeps its size. See r_drop_shadow() and get_extension_margin_graphical().

# PORT: shadow.c initialiseShadow
@pce function initialiseShadow(
    s::Shadow, dx::PceInt, dy::PceInt, blur::PceInt, colour::Colour, spread::PceInt
)::status
    if notDefault(dx)
        @assign s x_offset dx
    end
    if notDefault(dy)
        @assign s y_offset dy
    end
    if notDefault(blur)
        @assign s blur blur
    end
    if notDefault(colour)
        @assign s colour colour
    end
    if notDefault(spread)
        @assign s spread spread
    end

    return obtainClassVariablesObject(s)
end

# PORT: shadow.c getConvertShadow
"""
    getConvertShadow(receiver, val)

An integer N is a soft shadow N pixels to the bottom right, blurred over 2N pixels, in the default colour. This is what the
old hard black shadow of N pixels becomes. See also shadowGraphical(), which maps 0 to no shadow.
"""
@pce function getConvertShadow(receiver::PceAny, val::PceAny)::Union{Nothing, Shadow}
    if (i = toInteger(val)) !== nothing && i != ZERO
        return answerObject(GD.ClassShadow, i, i, mul(i, TWO), DEFAULT, ZERO)
    end

    return nothing
end

# PORT: shadow.c toShadow
"""
    toShadow(val)

The shadow object of the <-shadow slot of a graphical or NULL. The slot of a box or ellipse saved before class shadow existed
holds an integer.
"""
@pce function toShadow(val::PceAny)::Union{Nothing, Shadow}
    if instanceOfObject(val, GD.ClassShadow)
        return val
    end
    if isInteger(val) && val != ZERO
        return getConvertShadow(NIL, val)
    end

    return nothing
end

# PORT: shadow.c extentShadow
"How far the shadow reaches beyond the area of the shape."
@pce function extentShadow(s::Shadow)::Int
    dx = abs(valInt(s.x_offset))
    dy = abs(valInt(s.y_offset))

    return maxPCE(dx, dy) + valInt(s.blur) + maxPCE(0, valInt(s.spread)) + 1
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# PORT: shadow.c T_initialise as T_initialise_shadow
const T_initialise_shadow = [
    "x_offset=[int]",
    "y_offset=[int]",
    "blur=[0..]",
    "colour=[colour]",
    "spread=[int]"
]

# PORT: shadow.c var_shadow
const var_shadow = vardecl[
    IV(NAME_xOffset, "int", IV_GET, NAME_appearance, "Horizontal distance to the shape"),
    IV(NAME_yOffset, "int", IV_GET, NAME_appearance, "Vertical distance to the shape"),
    IV(NAME_blur, "0..", IV_GET, NAME_appearance, "Width of the blurred edge"),
    IV(NAME_colour, "colour", IV_GET, NAME_appearance, "Colour, normally with an alpha"),
    IV(NAME_spread, "int", IV_GET, NAME_appearance, "How much larger than the shape it is")
]

# PORT: shadow.c send_shadow
const send_shadow = senddecl[
    SM(
    NAME_initialise, 5, T_initialise_shadow, initialiseShadow,
    DEFAULT, "Create from offset, blur, colour and spread"
),
]

# PORT: shadow.c get_shadow
const get_shadow = getdecl[
    GM(
    NAME_convert, 1, "shadow", "int", getConvertShadow,
    DEFAULT, "Convert int N to a soft shadow N to the bottom right"
),
]

# PORT: shadow.c rc_shadow
const rc_shadow = classvardecl[
    RC(NAME_xOffset, "int", "0", "Default horizontal distance to the shape"),
    RC(NAME_yOffset, "int", "3", "Default vertical distance to the shape"),
    RC(NAME_blur, "0..", "8", "Default width of the blurred edge"),
    RC(NAME_colour, "colour", "colour(@default, 0, 0, 0, 80)", "Default colour"),
    RC(NAME_spread, "int", "0", "Default growth of the shape")
]

# PORT: shadow.c shadow_termnames
const shadow_termnames = Name[
    NAME_xOffset,
    NAME_yOffset,
    NAME_blur,
    NAME_colour,
    NAME_spread
]

# PORT: shadow.c shadow_decls
const shadow_decls = ClassDecl(
    var_shadow, send_shadow, get_shadow, rc_shadow, 5, shadow_termnames
)

# PORT: shadow.c makeClassShadow
@pce function makeClassShadow(class::Class)::status
    return declareClass(class, shadow_decls)
end
