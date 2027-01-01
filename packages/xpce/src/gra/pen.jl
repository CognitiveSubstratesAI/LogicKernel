# UPSTREAM: swipl-devel packages/xpce/src/gra/pen.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: pen.c initialisePen
@pce function initialisePen(
    p::Pen, thickness::PceInt, texture::Name, colour::PceAny
)::status
    if isDefault(thickness)
        thickness = ONE
    end
    if isDefault(texture)
        texture = NAME_none
    end

    @assign p thickness thickness
    @assign p texture texture
    @assign p colour colour

    return SUCCEED
end

# PORT: pen.c getConvertPen
@pce function getConvertPen(class::Class, thickness::PceInt)::Union{Nothing, Pen}
    return newObject(GD.ClassPen, thickness)
end

# PORT: pen.c makeClassPen
@pce function makeClassPen(class::Class)::status
    sourceClass(class, SendFunc(makeClassPen), @__FILE__)

    localClass(
        class, NAME_thickness, NAME_dimension, "0..", NAME_both,
        "Thickness of the line (pixels)"
    )
    localClass(
        class, NAME_texture, NAME_appearance, "texture_name", NAME_both, "Dash pattern"
    )
    localClass(
        class, NAME_colour, NAME_appearance, "[colour]", NAME_both, "Colour of the line"
    )

    termClass(class, "pen", 3, NAME_thickness, NAME_texture, NAME_colour)

    sendMethod(
        class, NAME_initialise, DEFAULT, 3,
        "thickness=[0..]",
        "texture=[texture_name]",
        "colour=[colour]",
        "Create pen from thickness, texture and colour",
        SendFunc(initialisePen)
    )

    getMethod(
        class, NAME_convert, DEFAULT, "pen", 1, "0..",
        "Convert to pen of indicated thickness",
        GetFunc(getConvertPen)
    )

    return SUCCEED
end
