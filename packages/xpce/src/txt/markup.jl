# UPSTREAM: swipl-devel packages/xpce/src/txt/markup.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Class `markup' is a string that holds Pango markup, e.g., "Some <b>bold</b> text".  Being a string, it can be used
# wherever text is accepted.  Its class tells receivers that the text is markup: a label renders it, while targets that
# cannot render markup use <-text.
#
# Formatting a markup (->initialise with arguments and ->format) makes the format markup and escapes the text of the
# arguments, unless an argument is itself a markup.  See str_writefv_markup().

# PORT: markup.c validateMarkup
@pce function validateMarkup(m::StringObj)::status
    error = Ref{Union{Nothing, StringObj}}(nothing)

    if !ws_parse_markup(m, nothing, error)
        return errorPce(m, NAME_syntaxError, error[])
    end

    return SUCCEED
end

# PORT: markup.c initialiseMarkupv
@pce function initialiseMarkupv(
    m::StringObj, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    @TRY initialiseStringv(m, fmt, argc, argv)

    return validateMarkup(m)
end

# PORT: markup.c getConvertMarkup
@pce function getConvertMarkup(class::Class, text::CharArray)::Union{Nothing, StringObj}
    return answerObject(GD.ClassMarkup, GD.name_procent_s, text)
end

# PORT: markup.c getTextMarkup
@pce function getTextMarkup(m::StringObj)::Union{Nothing, StringObj}
    plain = Ref{Union{Nothing, StringObj}}(nothing)

    ws_parse_markup(m, plain, nothing) && return plain[]

    return nothing
end

# PORT: markup.c str_writefv_markup_text
"""
The text of formatting the markup `fmt`, without the markup.  If the result is not valid markup, it is used as is.  This is
how str_writefv() formats a markup.
"""
@pce function str_writefv_markup_text(
    s::PceString, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    m = PceString()
    plain = Ref{Union{Nothing, StringObj}}(nothing)

    @TRY str_writefv_markup(m, fmt, argc, argv)
    ca = StringToScratchCharArray(m)
    ws_parse_markup(ca, plain, nothing)
    text = plain[] !== nothing ? plain[] : ca
    rc = str_writefv(s, GD.name_procent_s, 1, PceAny[text])
    doneScratchCharArray(ca)
    plain[] !== nothing && doneObject(plain[])
    str_unalloc(m)

    return rc
end

# PORT: markup.c escapedMarkupString
"""
The text `text` as markup that shows it as is.  The result is a string rather than a markup, so a receiver that displays its
label with a markup_text can tell an escaped plain label from a markup.
"""
@pce function escapedMarkupString(text::CharArray)::Union{Nothing, StringObj}
    s = PceString()
    av = PceAny[text]

    str_writefv_markup(s, GD.name_procent_s, 1, av) || return nothing
    str = StringToString(s)
    str_unalloc(s)

    return str
end

# PORT: markup.c labelMarkup
"The markup for displaying `label` with a markup_text: a markup as is, other text escaped."
@pce function labelMarkup(label::CharArray)::Union{Nothing, CharArray}
    instanceOfObject(label, GD.ClassMarkup) && return label

    return escapedMarkupString(label)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# PORT: markup.c T_initialise as T_initialise_markup
const T_initialise_markup = ["format=[char_array]", "argument=any ..."]

# PORT: markup.c send_markup
const send_markup = senddecl[
    SM(NAME_initialise, 2, T_initialise_markup, initialiseMarkupv,
    DEFAULT, "Create from markup or ->format with escaped arguments")
]

# PORT: markup.c get_markup
const get_markup = getdecl[
    GM(NAME_convert, 1, "markup", "text=char_array", getConvertMarkup,
        NAME_conversion, "Convert text to markup, escaping it"),
    GM(NAME_text, 0, "string", nothing, getTextMarkup,
        NAME_contents, "The text without the markup")
]

# PORT: markup.c markup_decls
const markup_decls = @ClassDecl nothing send_markup get_markup nothing ARGC_INHERIT nothing

# PORT: markup.c makeClassMarkup
@pce function makeClassMarkup(class::Class)::status
    return declareClass(class, markup_decls)
end
