# UPSTREAM: swipl-devel packages/xpce/src/gra/markuptext.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Class `markup_text' displays (read-only) text formatted using Pango markup, e.g., "Some <b>bold</b> text". Unlike class text, it can
# mix fonts and colours, and it uses Pango for wrapping, alignment, justification and ellipsizing. The layout itself is computed by the
# backend: see r_markup() in sdl/sdldraw.jl.
#
# C writes the setters of the slots that change the layout with the macro LAYOUT_SETTER; here they are written out.

# PORT: markuptext.c markup_spec_text
"C fills in the struct it is given."
@pce function markup_spec_text(t::MarkupText)::markup_spec
    return markup_spec(
        t.markup, t.font, isNil(t.width) ? 0.0 : valNum(t.width), t.alignment,
        t.justify == ON, t.ellipsize,
        valNum(t.line_spacing), false, 0
    )
end

# PORT: markuptext.c initialiseMarkupText
@pce function initialiseMarkupText(
    t::MarkupText, markup::CharArray, width::PceInt, font::FontObj
)::status
    initialiseGraphical(t, ZERO, ZERO, ZERO, ZERO)

    if isDefault(font)
        font = getClassVariableValueObject(t, NAME_font)
    end

    @assign t markup CtoString("")
    @assign t font font
    @assign t width (isDefault(width) ? NIL : width)
    @assign t alignment NAME_left
    @assign t justify OFF
    @assign t ellipsize NAME_none
    @assign t line_spacing ZERO

    return markupMarkupText(t, markup)
end

# PORT: markuptext.c computeMarkupText
@pce function computeMarkupText(t::MarkupText)::status
    if notNil(t.request_compute)
        w, h = Ref(0.0), Ref(0.0)

        r_markup_extents(markup_spec_text(t), w, h)
        @CHANGING_GRAPHICAL t begin
            @assign t.area w toNum(w[])
            @assign t.area h toNum(h[])
            changedEntireImageGraphical(t)
        end

        @assign t request_compute NIL
    end

    return SUCCEED
end

# PORT: markuptext.c RedrawAreaMarkupText
@pce function RedrawAreaMarkupText(t::MarkupText, a::Area)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(t, x, y, w, h)
    r_markup(markup_spec_text(t), x[], y[])

    return RedrawAreaGraphical(t, a)
end

# PORT: markuptext.c markupMarkupText
@pce function markupMarkupText(t::MarkupText, markup::CharArray)::status
    error_ = Ref{Union{Nothing, StringObj}}(nothing)

    ws_parse_markup(markup, nothing, error_) ||
        return errorPce(t, NAME_syntaxError, error_[])

    @assign t markup markup
    return requestComputeGraphical(t, DEFAULT)
end

# PORT: markuptext.c fontMarkupText
@pce function fontMarkupText(t::MarkupText, value::FontObj)::status
    if t.font != value
        @assign t font value
        requestComputeGraphical(t, DEFAULT)
    end

    return SUCCEED
end

# PORT: markuptext.c widthMarkupText
@pce function widthMarkupText(t::MarkupText, value::PceInt)::status
    if t.width != value
        @assign t width value
        requestComputeGraphical(t, DEFAULT)
    end

    return SUCCEED
end

# PORT: markuptext.c alignmentMarkupText
@pce function alignmentMarkupText(t::MarkupText, value::Name)::status
    if t.alignment != value
        @assign t alignment value
        requestComputeGraphical(t, DEFAULT)
    end

    return SUCCEED
end

# PORT: markuptext.c justifyMarkupText
@pce function justifyMarkupText(t::MarkupText, value::BoolObj)::status
    if t.justify != value
        @assign t justify value
        requestComputeGraphical(t, DEFAULT)
    end

    return SUCCEED
end

# PORT: markuptext.c ellipsizeMarkupText
@pce function ellipsizeMarkupText(t::MarkupText, value::Name)::status
    if t.ellipsize != value
        @assign t ellipsize value
        requestComputeGraphical(t, DEFAULT)
    end

    return SUCCEED
end

# PORT: markuptext.c lineSpacingMarkupText
@pce function lineSpacingMarkupText(t::MarkupText, value::Num)::status
    if t.line_spacing != value
        @assign t line_spacing value
        requestComputeGraphical(t, DEFAULT)
    end

    return SUCCEED
end

# PORT: markuptext.c geometryMarkupText
@pce function geometryMarkupText(
    t::MarkupText, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(w) && w != t.width
        @assign t width w
        requestComputeGraphical(t, DEFAULT)
    end

    return geometryGraphical(t, x, y, DEFAULT, DEFAULT)
end

# PORT: markuptext.c getTextMarkupText
@pce function getTextMarkupText(t::MarkupText)::Union{Nothing, StringObj}
    plain = Ref{Union{Nothing, StringObj}}(nothing)

    ws_parse_markup(t.markup, plain, nothing) && return plain[]

    return nothing
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: markuptext.c T_initialise as T_initialise_markuptext
const T_initialise_markuptext = ["markup=char_array", "width=[int]*", "font=[font]"]

# PORT: markuptext.c T_geometry as T_geometry_markuptext
const T_geometry_markuptext = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: markuptext.c var_markup_text
const var_markup_text = vardecl[
    SV(
        NAME_markup,
        "char_array",
        IV_GET | IV_STORE,
        markupMarkupText,
        NAME_contents,
        "Text with Pango markup"
    ),
    SV(
        NAME_font, "font", IV_GET | IV_STORE, fontMarkupText,
        NAME_appearance, "Font for text without a font in the markup"
    ),
    SV(
        NAME_width, "int*", IV_GET | IV_STORE, widthMarkupText,
        NAME_layout, "Wrap lines at this width (@nil: do not wrap)"
    ),
    SV(
        NAME_alignment, "{left,center,right}", IV_GET | IV_STORE, alignmentMarkupText,
        NAME_layout, "Alignment of the lines"
    ),
    SV(
        NAME_justify,
        "bool",
        IV_GET | IV_STORE,
        justifyMarkupText,
        NAME_layout,
        "Stretch wrapped lines to the width"
    ),
    SV(
        NAME_ellipsize, "{none,start,middle,end}", IV_GET | IV_STORE, ellipsizeMarkupText,
        NAME_layout, "Where to put `...' if a line does not fit the width"
    ),
    SV(
        NAME_lineSpacing, "num", IV_GET | IV_STORE, lineSpacingMarkupText,
        NAME_layout, "Distance between baselines as factor of the font's (0: font's)"
    )
]

# PORT: markuptext.c send_markup_text
const send_markup_text = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_markuptext, initialiseMarkupText,
        DEFAULT, "Create from markup, wrap width and font"
    ),
    SM(NAME_compute, 0, nothing, computeMarkupText, DEFAULT, "Compute the size"),
    SM(
        NAME_geometry, 4, T_geometry_markuptext, geometryMarkupText,
        DEFAULT, "Move; a width sets <-width (the height is computed)"
    )
]

# PORT: markuptext.c get_markup_text
const get_markup_text = getdecl[
    GM(
    NAME_text,
    0,
    "string",
    nothing,
    getTextMarkupText,
    NAME_contents,
    "The text without the markup"
),
]

# PORT: markuptext.c rc_markup_text
const rc_markup_text = classvardecl[
    RC(NAME_font, "font", "normal", "Default font"),
]

# PORT: markuptext.c markup_text_termnames
const markup_text_termnames = Name[NAME_markup, NAME_width]

# PORT: markuptext.c markup_text_decls
const markup_text_decls = ClassDecl(
    var_markup_text,
    send_markup_text,
    get_markup_text,
    rc_markup_text,
    2,
    markup_text_termnames
)

# PORT: markuptext.c makeClassMarkupText
@pce function makeClassMarkupText(class::Class)::status
    declareClass(class, markup_text_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaMarkupText))

    return SUCCEED
end
