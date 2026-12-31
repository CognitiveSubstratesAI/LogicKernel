# UPSTREAM: swipl-devel packages/xpce/src/txt/style.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: style.c initialiseStyle
@pce function initialiseStyle(
    s::Style, icon::Image, font::FontObj, colour::Colour,
    highlight::BoolObj, underline::BoolObj, bold::BoolObj, grey::BoolObj,
    background::PceAny, hidden::BoolObj, lm::PceInt, rm::PceInt,
    strikethrough::PceAny, italic::BoolObj
)::status
    isDefault(icon) && (icon = NIL)
    isDefault(lm) && (lm = ZERO)
    isDefault(rm) && (rm = ZERO)

    @assign s font font
    @assign s icon icon
    @assign s colour colour
    @assign s background background
    @assign s underline underline
    @assign s strikethrough strikethrough
    @assign s left_margin lm
    @assign s right_margin rm
    s.attributes = 0

    notDefault(highlight) && highlightStyle(s, highlight)
    notDefault(bold) && boldStyle(s, bold)
    notDefault(grey) && greyStyle(s, grey)
    notDefault(hidden) && hiddenStyle(s, hidden)
    notDefault(italic) && italicStyle(s, italic)

    return SUCCEED
end

# PORT: style.c storeStyle
@pce function storeStyle(s::Style, file::FileObj)::status
    storeSlotsObject(s, file)
    storeIntFile(file, toInt(s.attributes))

    return SUCCEED
end

# PORT: style.c loadStyle
@pce function loadStyle(s::Style, fd::IOSTREAM, def::ClassDef)::status
    loadSlotsObject(s, fd, def)
    s.attributes = loadWord(fd)
    if isNil(s.font)                                   # prior version 10
        @assign s font DEFAULT
    end
    if isNil(s.colour)
        @assign s colour DEFAULT
    end

    return SUCCEED
end

# PORT: style.c attribute_style
@pce function attribute_style(s::Style, att::UInt8, on::BoolObj)::status
    if isOn(on)
        s.attributes & att != 0 && return SUCCEED
        s.attributes |= att
    else
        s.attributes & att == 0 && return SUCCEED
        s.attributes &= ~Int(att)
    end

    return SUCCEED
end

# PORT: style.c highlightStyle
@pce function highlightStyle(s::Style, on::BoolObj)::status
    return attribute_style(s, TXT_HIGHLIGHTED, on)
end

# PORT: style.c greyStyle
@pce function greyStyle(s::Style, on::BoolObj)::status
    return attribute_style(s, TXT_GREYED, on)
end

# PORT: style.c boldStyle
@pce function boldStyle(s::Style, on::BoolObj)::status
    return attribute_style(s, TXT_BOLDEN, on)
end

# PORT: style.c italicStyle
@pce function italicStyle(s::Style, on::BoolObj)::status
    return attribute_style(s, TXT_ITALIC, on)
end

# PORT: style.c hiddenStyle
@pce function hiddenStyle(s::Style, on::BoolObj)::status
    return attribute_style(s, TXT_HIDDEN, on)
end

# PORT: style.c get_attribute_style
@pce function get_attribute_style(s::Style, att::UInt8)::BoolObj
    return s.attributes & att != 0 ? ON : OFF
end

# PORT: style.c getHighlightStyle
@pce function getHighlightStyle(s::Style)::BoolObj
    return get_attribute_style(s, TXT_HIGHLIGHTED)
end

# PORT: style.c getGreyStyle
@pce function getGreyStyle(s::Style)::BoolObj
    return get_attribute_style(s, TXT_GREYED)
end

# PORT: style.c getBoldStyle
@pce function getBoldStyle(s::Style)::BoolObj
    return get_attribute_style(s, TXT_BOLDEN)
end

# PORT: style.c getItalicStyle
@pce function getItalicStyle(s::Style)::BoolObj
    return get_attribute_style(s, TXT_ITALIC)
end

# PORT: style.c getHiddenStyle
@pce function getHiddenStyle(s::Style)::BoolObj
    return get_attribute_style(s, TXT_HIDDEN)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: style.c T_initialise as T_initialise_style
const T_initialise_style = [
    "icon=[image]*", "font=[font]", "colour=[colour]", "highlight=[bool]",
    "underline=[bool|texture_name|colour]", "bold=[bool]", "grey=[bool]",
    "background=[colour|elevation]", "hidden=[bool]", "left_margin=[int]",
    "right_margin=[int]", "strikethrough=[bool|texture_name|colour]", "italic=[bool]"
]

# Instance Variables

# PORT: style.c var_style
const var_style = vardecl[
    IV(NAME_font, "[font]", IV_BOTH,
        NAME_appearance, "Font of characters"),
    IV(NAME_colour, "[colour]", IV_BOTH,
        NAME_appearance, "Colour of the characters"),
    IV(NAME_background, "[colour|elevation]", IV_BOTH,
        NAME_appearance, "Background for the characters"),
    IV(NAME_underline, "[bool|texture_name|colour]", IV_BOTH,
        NAME_appearance, "Underline: @on/@off, a texture name, or a colour"),
    IV(NAME_strikethrough, "[bool|texture_name|colour]", IV_BOTH,
        NAME_appearance, "Strikethrough: @on/@off, a texture name, or a colour"),
    IV(NAME_icon, "image*", IV_BOTH,
        NAME_appearance, "Image for annotation margin"),
    IV(NAME_leftMargin, "int", IV_BOTH,
        NAME_appearance, "Left margin for wrapping (relative to current)"),
    IV(NAME_rightMargin, "int", IV_BOTH,
        NAME_appearance, "Right margin for wrapping (relative to current)"),
    IV(NAME_attributes, "alien:long", IV_NONE,
        NAME_appearance, "Character attributes")
]

# Send Methods

# PORT: style.c send_style
const send_style = senddecl[
    SM(NAME_initialise, 13, T_initialise_style, initialiseStyle,
        DEFAULT, "Create from icon, font, colour and attributes"),
    SM(NAME_bold, 1, "bool", boldStyle,
        NAME_appearance, "Bold text"),
    SM(NAME_grey, 1, "bool", greyStyle,
        NAME_appearance, "Greyed-out text"),
    SM(NAME_hidden, 1, "bool", hiddenStyle,
        NAME_appearance, "Make text invisible"),
    SM(NAME_highlight, 1, "bool", highlightStyle,
        NAME_appearance, "Inverse video"),
    SM(NAME_italic, 1, "bool", italicStyle,
        NAME_appearance, "Slanted text")
]

# Get Methods

# PORT: style.c get_style
const get_style = getdecl[
    GM(NAME_bold, 0, "bool", nothing, getBoldStyle,
        NAME_appearance, "Boolean to indicate bold"),
    GM(NAME_grey, 0, "bool", nothing, getGreyStyle,
        NAME_appearance, "Boolean to indicate grey"),
    GM(NAME_hidden, 0, "bool", nothing, getHiddenStyle,
        NAME_appearance, "Boolean to indicate invisible text"),
    GM(NAME_highlight, 0, "bool", nothing, getHighlightStyle,
        NAME_appearance, "Boolean to indicate inverse video"),
    GM(NAME_italic, 0, "bool", nothing, getItalicStyle,
        NAME_appearance, "Boolean to indicate slanted text")
]

# Resources

# PORT: style.c rc_style
const rc_style = nothing

# Class Declaration

# PORT: style.c style_termnames
const style_termnames = [NAME_icon, NAME_font]

# PORT: style.c style_decls
const style_decls = @ClassDecl var_style send_style get_style rc_style 2 style_termnames

# PORT: style.c makeClassStyle
@pce function makeClassStyle(class::Class)::status
    declareClass(class, style_decls)
    setLoadStoreFunctionClass(class, SendFunc(loadStyle), SendFunc(storeStyle))

    return SUCCEED
end
