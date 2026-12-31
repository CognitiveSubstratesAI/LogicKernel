# UPSTREAM: swipl-devel packages/xpce/src/gra/strokestyle.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Class `stroke_style' describes how lines are drawn, beyond their thickness (graphical <-pen) and colour. It may be used
# wherever a texture_name is accepted as graphical <-texture. The Cairo backend applies it in r_dash() (sdldraw.c).

# PORT: strokestyle.c initialiseStrokeStyle
@pce function initialiseStrokeStyle(
    s::StrokeStyle, cap::Name, join::Name, dash::PceAny, paint::PceAny
)::status
    @assign s cap (isDefault(cap) ? NAME_butt : cap)
    @assign s join (isDefault(join) ? NAME_miter : join)
    @assign s miter_limit toNum(10.0)
    @assign s dash (isDefault(dash) ? NIL : dash)
    @assign s dash_offset ZERO
    @assign s paint (isDefault(paint) ? NIL : paint)

    if instanceOfObject(s.dash, GD.ClassVector)
        return dashStrokeStyle(s, s.dash)
    end

    return SUCCEED
end

# PORT: strokestyle.c dashStrokeStyle
"A dash vector must hold non-negative numbers that are not all zero."
@pce function dashStrokeStyle(s::StrokeStyle, dash::PceAny)::status
    if instanceOfObject(dash, GD.ClassVector)
        v::PceVector = dash
        nonzero = false

        for i in 0:(valInt(v.size) - 1)
            e = (v.elements::Vector{PceAny})[i + 1]

            if !isNum(e) || valNum(e) < 0.0
                return errorPce(e, NAME_unexpectedType, nameToType(NAME_num))
            end
            if valNum(e) > 0.0
                nonzero = true
            end
        end
        if !nonzero
            return errorPce(s, NAME_badDash, v)
        end
    end

    @assign s dash dash
    return SUCCEED
end

# PORT: strokestyle.c capExtentGraphical
"""
    capExtentGraphical(gr)

Round and square caps extend a line by half the pen beyond its end points. Return how much this adds to the area of a
graphical.
"""
@pce function capExtentGraphical(gr::Graphical)::Int
    if instanceOfObject(gr.texture, GD.ClassStrokeStyle)
        s::StrokeStyle = gr.texture

        if s.cap != NAME_butt
            return unsafe_trunc(Int, ceil(valNum(gr.pen) / 2.0))
        end
    end

    return 0
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# PORT: strokestyle.c T_initialise as T_initialise_strokestyle
const T_initialise_strokestyle = [
    "cap=[{butt,round,square}]",
    "join=[{miter,round,bevel}]",
    "dash=[texture_name|vector*]",
    "paint=[colour|gradient*]"
]

# PORT: strokestyle.c var_stroke_style
const var_stroke_style = vardecl[
    IV(
        NAME_cap, "{butt,round,square}", IV_BOTH,
        NAME_appearance, "Shape of the ends of a line"
    ),
    IV(
        NAME_join, "{miter,round,bevel}", IV_BOTH,
        NAME_appearance, "Shape of the corners of a line"
    ),
    IV(
        NAME_miterLimit, "num", IV_BOTH,
        NAME_appearance, "Bevel miter joins longer than this times the pen"
    ),
    SV(
        NAME_dash, "texture_name|vector*", IV_GET | IV_STORE, dashStrokeStyle,
        NAME_appearance, "Named dash pattern or lengths of dashes and gaps"
    ),
    IV(
        NAME_dashOffset, "num", IV_BOTH,
        NAME_appearance, "Distance into the dash pattern at the start"
    ),
    IV(
        NAME_paint, "colour|gradient*", IV_BOTH,
        NAME_appearance, "Paint for the line (@nil: graphical <-colour)"
    )
]

# PORT: strokestyle.c send_stroke_style
const send_stroke_style = senddecl[
    SM(
    NAME_initialise, 4, T_initialise_strokestyle, initialiseStrokeStyle,
    DEFAULT, "Create from cap, join, dash pattern and paint"
),
]

# PORT: strokestyle.c get_stroke_style
const get_stroke_style = nothing

# PORT: strokestyle.c rc_stroke_style
const rc_stroke_style = nothing

# PORT: strokestyle.c stroke_style_termnames
const stroke_style_termnames = Name[NAME_cap, NAME_join, NAME_dash, NAME_paint]

# PORT: strokestyle.c stroke_style_decls
const stroke_style_decls = ClassDecl(
    var_stroke_style, send_stroke_style, get_stroke_style, rc_stroke_style,
    4, stroke_style_termnames
)

# PORT: strokestyle.c makeClassStrokeStyle
@pce function makeClassStrokeStyle(class::Class)::status
    return declareClass(class, stroke_style_decls)
end
