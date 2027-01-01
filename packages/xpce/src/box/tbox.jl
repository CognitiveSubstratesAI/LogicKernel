# UPSTREAM: swipl-devel packages/xpce/src/box/tbox.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: tbox.c initialiseTBox
@pce function initialiseTBox(tb::TBox, text::CharArray, style::Style)::status
    obtainClassVariablesObject(tb)

    @assign tb text text
    notDefault(style) && @assign tb style style

    return computeTBox(tb)
end

# ── COMPUTE ──────────────────────────────────────────────────────────────────────────

# PORT: tbox.c getFontTBox
@pce function getFontTBox(tb::TBox)::Union{Nothing, FontObj}
    notDefault(tb.style.font) && return tb.style.font

    return getClassVariableValueObject(tb, NAME_font)
end

# PORT: tbox.c computeTBox
@pce function computeTBox(tb::TBox)::status
    f = getFontTBox(tb)

    @assign tb width getWidthFont(f, tb.text)
    @assign tb ascent getAscentFont(f)
    @assign tb descent getDescentFont(f)

    return SUCCEED
end

# PORT: tbox.c getSpaceHBoxFont
@pce function getSpaceHBoxFont(f::FontObj)::Union{Nothing, HBox}
    return answerObject(
        GD.ClassHBox,
        getAdvanceFont(f, GD.name_space),
        getAscentFont(f),
        getDescentFont(f),
        findGlobal(NAME_spaceRubber)
    )
end

# PORT: tbox.c getSpaceTBox
@pce function getSpaceTBox(tb::TBox)::Union{Nothing, HBox}
    f = getFontTBox(tb)

    return getSpaceHBoxFont(f)
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# PORT: tbox.c print_substring
@pce function print_substring(
    s::PceString, offset::Int, len::Int, x::Int, y::Int, f::FontObj
)::Nothing
    len <= 0 && return nothing
    if isstrA(s)
        s_printA(str_textp(s, offset), len, x, y, f)
    else
        s_printW(str_textp(s, offset), len, x, y, f)
    end
end

# PORT: tbox.c drawTBoxSel
@pce function drawTBoxSel(
    tb::TBox, x::Int, y::Int, w::Int, line::parline,
    sel_from::Int, sel_to::Int, sel_style::Style
)::Nothing
    f = getFontTBox(tb)
    s = tb.style
    old_colour::PceAny = nothing
    str = tb.text.data
    len = str.s_size

    notDefault(s.colour) && (old_colour = r_colour(s.colour))

    ly = y - line.ascent
    lh = line.ascent + line.descent

    if notDefault(s.background)
        obg = r_background(s.background)
        r_clear(x, ly, w, lh)
        r_background(obg)
    else
        r_clear(x, ly, w, lh)
    end

    sel_from < 0 && (sel_from = 0)
    sel_to > len && (sel_to = len)

    if notNil(sel_style) && sel_from < sel_to
        sx = trunc(Int, str_advance(str, 0, sel_from, f))
        sel_w = trunc(Int, str_advance(str, sel_from, sel_to, f))

        notDefault(sel_style.background) &&
            r_fill(x + sx, ly, sel_w, lh, sel_style.background)

        print_substring(str, 0, sel_from, x, y, f)

        sel_fg::PceAny = nothing
        notDefault(sel_style.colour) && (sel_fg = r_colour(sel_style.colour))
        print_substring(str, sel_from, sel_to - sel_from, x + sx, y, f)
        sel_fg !== nothing && r_colour(sel_fg)

        sel_to < len && print_substring(str, sel_to, len - sel_to, x + sx + sel_w, y, f)
    else
        s_print_aligned(str, x, y, f)
    end

    if s.underline != OFF && notDefault(s.underline)
        r_underline(f, x, y, w, s.underline, NAME_none)
    end

    old_colour !== nothing && r_colour(old_colour)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: tbox.c T_initialise as T_initialise_tbox
const T_initialise_tbox = ["text=char_array", "style=[style]"]

# Instance Variables

# PORT: tbox.c var_tbox
const var_tbox = vardecl[
    IV(NAME_text, "char_array", IV_GET, NAME_content, "Represented text"),
    IV(NAME_style, "style", IV_GET, NAME_appearance, "Appearance of the text")
]

# Send Methods

# PORT: tbox.c send_tbox
const send_tbox = senddecl[
    SM(
    NAME_initialise, 2, T_initialise_tbox, initialiseTBox,
    DEFAULT, "Create tbox from text and style"
)
]

# Get Methods

# PORT: tbox.c get_tbox
const get_tbox = getdecl[
    GM(
    NAME_space, 0, "hbox", nothing, getSpaceTBox,
    NAME_layout, "Yield hbox for a space compatible with tbox"
)
]

# Resources

# PORT: tbox.c rc_tbox
const rc_tbox = classvardecl[
    RC(NAME_style, "style", "style()", "Appearance of text"),
    RC(NAME_font, "font", "normal", "Font if <-style has no font")
]

# Class Declaration

# PORT: tbox.c tbox_termnames
const tbox_termnames = [NAME_text, NAME_style]

# PORT: tbox.c tbox_decls
const tbox_decls = ClassDecl(var_tbox, send_tbox, get_tbox, rc_tbox, 2, tbox_termnames)

# PORT: tbox.c makeClassTBox
@pce function makeClassTBox(class::Class)::status
    return declareClass(class, tbox_decls)
end
