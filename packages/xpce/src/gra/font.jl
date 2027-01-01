# UPSTREAM: swipl-devel packages/xpce/src/gra/font.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: font.c ThemeFonts as font_state
"The changing statics of font.c: `done` of makeBuiltinFonts(), the theme fonts and the font tables that were loaded."
mutable struct font_state
    ThemeFonts::Union{Nothing, Chain}                  # All theme fonts
    const LoadedSystemFonts::Base.RefValue{PceAny}     # font.system_fonts we loaded
    const LoadedUserFonts::Base.RefValue{PceAny}       # font.user_fonts we loaded
    done::Bool
end
const S_font = font_state(nothing, Ref{PceAny}(nothing), Ref{PceAny}(nothing), false)

# PORT: font.c fontName
@pce function fontName(family::Name, style::Name, points::PceInt, weight::PceAny)::Name
    s = PceString()

    if (weight == NAME_normal || weight == toInt(400)) ||
        (style == NAME_bold && (weight == NAME_bold || weight == toInt(700)))
        av = PceAny[family, style, points]

        fmt = CtoTempString("%s_%s_%.2f")
        str_writefv(s, fmt, 3, av)
    else
        av = PceAny[family, weight, style, points]

        fmt = CtoTempString("%s_%s_%s_%.2f")
        str_writefv(s, fmt, 4, av)
    end
    considerPreserveObject(fmt)

    str_downcase(s, 0, s.s_size)
    str_translate(s, Int(' '), Int('_'))
    if str_fetch(s, s.s_size - 1) == UInt8('0') && str_fetch(s, s.s_size - 2) == UInt8('0')
        s.s_size -= 3
    else
        str_store(s, s.s_size - 3, UInt32('_'))
    end

    rc = StringToName(s)
    str_unalloc(s)

    return rc
end

# PORT: font.c initialiseFont
@pce function initialiseFont(
    f::FontObj, family::Name, style::Name, points::PceInt, weight::PceAny
)::status
    if isDefault(weight)
        weight = style == NAME_bold ? NAME_bold : NAME_normal
    end

    @assign f family family
    @assign f style style
    @assign f weight weight
    @assign f points points
    @assign f ascent DEFAULT
    @assign f descent DEFAULT
    @assign f fixed_width DEFAULT

    protectObject(f)               # Still needed?

    name = fontName(family, style, points, weight)
    newAssoc(name, f)

    return appendHashTable(GD.FontTable, name, f)
end

# PORT: font.c getLookupFont
@pce function getLookupFont(
    class::Class, family::Name, style::Name, points::PceInt, weight::PceAny
)::Union{Nothing, FontObj}
    if isDefault(weight)
        weight = style == NAME_bold ? NAME_bold : NAME_normal
    end
    name = fontName(family, style, points, weight)

    makeBuiltinFonts()
    if (f2 = getMemberHashTable(GD.FontTable, name)) !== nothing
        return f2
    end

    return nothing
end

# PORT: font.c aliasName
"""
    aliasName(name)

`fixed` is an old name for the alias `tt`. It is not a separate alias, so it always uses the same font as `tt`.
"""
@pce function aliasName(name::Name)::Name
    return name == NAME_fixed ? NAME_tt : name
end

# PORT: font.c getConvertFont
@pce function getConvertFont(class::Class, name::Name)::Union{Nothing, FontObj}
    s = strName(name)

    makeBuiltinFonts()

    if startswith(s, '@')
        i = 2
        while i <= ncodeunits(s) && codeunit(s, i) in (UInt8(' '), UInt8('\t'))
            i += 1
        end
        ref_name = CtoKeyword(String(codeunits(s)[i:end]))

        return getMemberHashTable(GD.FontTable, ref_name)
    else
        fn = aliasName(GD.syntax.uppercase ? CtoKeyword(s) : name)

        if (f = getMemberHashTable(GD.FontAliasTable, fn)) !== nothing
            return f
        end
    end

    return nothing
end

# PORT: font.c getCopyFont
@pce function getCopyFont(f::FontObj)::FontObj
    class = GD.ClassFont           # also for a theme font
    copy::FontObj = allocObject(class, false)

    ws_create_font(f)
    @assign copy family f.family
    @assign copy style f.style
    @assign copy weight f.weight
    @assign copy points f.points
    @assign copy ascent f.ascent
    @assign copy descent f.descent
    @assign copy fixed_width f.fixed_width
    copy.ws_ref = ws_clone_ws_font(f.ws_ref)
    createdClass(class, copy, NAME_copy)

    return copy
end

# PORT: font.c getRescaleFont
@pce function getRescaleFont(f::FontObj, scale::Num)::Union{Nothing, FontObj}
    pts = valNum(f.points) * valNum(scale)

    return answerObject(GD.ClassFont, f.family, f.style, toNum(pts), f.weight)
end

# PORT: font.c unlinkFont
@pce function unlinkFont(f::FontObj)::status
    ws_destroy_font(f)

    return SUCCEED
end

# PORT: font.c makeBuiltinFonts
@pce function makeBuiltinFonts()::status
    if S_font.done
        return SUCCEED
    end
    S_font.done = true

    if loadFontFamilies() &&       # Family -> Pango Family
        loadFontAliases(NAME_systemFonts, nothing)
        loadFontAliases(NAME_userFonts, nothing)
        # Complete both tables from the built-in class variable values, so a user that overrules them only needs to mention
        # the entries they want to change.
        if (ch = getBuiltinChainFont(NAME_pangoFamilies)) !== nothing
            loadFontFamilyChain(ch)
        end
        if (ch = getBuiltinChainFont(NAME_systemFonts)) !== nothing
            loadFontAliasChain(ch, nothing)
        end

        return SUCCEED
    end

    return FAIL
end

# ── get info ──────────────────────────────────────────────────────────────────────────

# PORT: font.c getWidthFont
@pce function getWidthFont(f::FontObj, txt::CharArray)::Num
    if isDefault(txt)
        txt = CharArray(NAME_x)
    end

    d_ensure_display()             # TBD

    return toNum(str_width(txt.data, 0, txt.data.s_size, f))
end

# PORT: font.c getAdvanceFont
@pce function getAdvanceFont(f::FontObj, txt::CharArray)::Num
    return toNum(str_advance(txt.data, 0, txt.data.s_size, f))
end

# PORT: font.c getExFont
@pce function getExFont(f::FontObj)::Num
    ws_create_font(f)

    return f.ex
end

# PORT: font.c getAvgCharWidthFont
@pce function getAvgCharWidthFont(f::FontObj)::Num
    if !isNum(f.avg_char_width)
        sample = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
        len = ncodeunits(sample)
        avg = str_advance_utf8(sample, len, f) / Float64(len)
        @assign f avg_char_width toNum(avg)
    end

    return f.avg_char_width
end

# PORT: font.c getHeightFont
@pce function getHeightFont(f::FontObj)::Num
    ws_create_font(f)
    return toNum(valNum(f.ascent) + valNum(f.descent))
end

# PORT: font.c getAscentFont
@pce function getAscentFont(f::FontObj)::Num
    ws_create_font(f)
    return f.ascent
end

# PORT: font.c getDescentFont
@pce function getDescentFont(f::FontObj)::Num
    ws_create_font(f)
    return f.descent
end

# PORT: font.c getSizeFont
@pce function getSizeFont(f::FontObj)::Union{Nothing, Size}
    return answerObject(GD.ClassSize, getExFont(f), getHeightFont(f))
end

# PORT: font.c getFixedWidthFont
@pce function getFixedWidthFont(f::FontObj)::BoolObj
    if isDefault(f.fixed_width)
        ws_create_font(f)

        if isDefault(f.fixed_width)
            fixed = getAdvanceFont(f, NAME_i) == getAdvanceFont(f, NAME_w) ? ON : OFF
            @assign f fixed_width fixed
        end
    end

    return f.fixed_width
end

# PORT: font.c memberFont
@pce function memberFont(f::FontObj, chr::PceInt, family::BoolObj)::status
    c = valInt(chr) % UInt32

    if family == OFF
        return s_has_char(f, c)
    else
        return s_has_char_family(f, c)
    end
end

# PORT: font.c getDefaultCharacterFont
@pce function getDefaultCharacterFont(f::FontObj)::PceInt
    return toInt(s_default_char(f))
end

# PORT: font.c getDomainFont
@pce function getDomainFont(f::FontObj, family::BoolObj)::Union{Nothing, PceTuple}
    a, z = Ref(0), Ref(0)

    f_domain(f, family != OFF, a, z)
    return answerObject(GD.ClassTuple, toInt(a[]), toInt(z[]))
end

# PORT: font.c getPointsFont
@pce function getPointsFont(f::FontObj)::Num
    if notDefault(f.points)
        return f.points
    end

    return getHeightFont(f)
end

# PORT: font.c getPangoPropertyFont
@pce function getPangoPropertyFont(f::FontObj, property::Name)::PceAny
    return ws_get_pango_property(f, property)
end

# ── font tables ───────────────────────────────────────────────────────────────────────

# PORT: font.c getPair
@pce function getPair(obj::PceAny, key::Ref{PceAny}, value::Ref{PceAny})::status
    if instanceOfObject(obj, GD.ClassBinding)
        b::Binding = obj
        key[] = b.name
        value[] = b.value
    elseif instanceOfObject(obj, GD.ClassTuple)
        t::PceTuple = obj
        key[] = t.first
        value[] = t.second
    elseif instanceOfObject(obj, GD.ClassAttribute)
        a::Attribute = obj
        key[] = a.name
        value[] = a.value
    else
        errorPce(obj, NAME_unexpectedType, CtoType(":=|tuple|attribute"))
        return FAIL
    end

    return SUCCEED
end

# PORT: font.c loadFontAliasChain
"""
    loadFontAliasChain(ch, seen)

Define the aliases of a chain of Alias := Font. If `seen` is NULL, an alias that is already defined is left alone. Otherwise
the aliases in `seen` are left alone and the others are (re)defined and added to `seen`. This allows reloading the tables in
the same order as makeBuiltinFonts() loaded them.
"""
@pce function loadFontAliasChain(ch::Chain, seen::Union{Nothing, Chain})::status
    type_font = nameToType(NAME_font)

    @for_cell cell ch begin
        n, f = Ref{PceAny}(nothing), Ref{PceAny}(nothing)

        if getPair(cell.value, n, f)
            if (name = checkType(n[], GD.TypeName, GD.ClassFont)) === nothing ||
                (font = checkType(f[], type_font, GD.ClassFont)) === nothing
                errorPce(GD.ClassFont, NAME_badFontAlias, n[], f[])
            else
                fontAlias(name, font, seen)
            end
        end
    end

    return SUCCEED
end

# PORT: font.c setLoadedFonts
"""
    setLoadedFonts(loaded, value)

Remember the value of a class variable we loaded the aliases from. We keep a reference, so a new value cannot be at the same
address.
"""
@pce function setLoadedFonts(loaded::Ref{PceAny}, value::PceAny)::Nothing
    if loaded[] != value
        if value !== nothing && isObject(value)
            addCodeReference(value)
        end
        if loaded[] !== nothing && isObject(loaded[])
            delCodeReference(loaded[])
        end
        loaded[] = value
    end
end

# PORT: font.c loadFontAliases
@pce function loadFontAliases(res::Name, seen::Union{Nothing, Chain})::status
    ch = getClassVariableValueClass(GD.ClassFont, res)

    setLoadedFonts(
        res == NAME_systemFonts ? S_font.LoadedSystemFonts : S_font.LoadedUserFonts, ch
    )

    if ch !== nothing
        return loadFontAliasChain(ch, seen)
    end

    return FAIL
end

# PORT: font.c getBuiltinChainFont
"""
    getBuiltinChainFont(cv)

Value one of our chain class variables was declared with, ignoring the Defaults files. A user that overrules e.g.
font.system_fonts typically only mentions the entries they want to change. As neither fontAlias() nor loadFontFamilyChain()
overwrites an entry that is already defined, walking over this chain after the user defined values have been loaded completes
the table with the omitted ones.
"""
@pce function getBuiltinChainFont(cv::Name)::Union{Nothing, Chain}
    ch = getClassVariableDefaultValueClass(GD.ClassFont, cv)

    if ch !== nothing && instanceOfObject(ch, GD.ClassChain)
        return ch
    end

    return nothing
end

# PORT: font.c alias_summaries
"""
Role of the built-in font aliases. This is the <-summary of their theme font, which the font editors show as a tooltip.
(C ends the table with a NULL row.)
"""
const alias_summaries = (
    (
        name="normal",
        summary="Default font for text, menus, buttons and the values of dialog items"
    ),
    (name="bold", summary="Bold text, such as emphasis and headers"),
    (name="italic", summary="Emphasis and secondary information"),
    (
        name="label",
        summary="Labels of dialog items and groups, browsers, editors and windows"
    ),
    (
        name="small",
        summary="Small print, such as the accelerator keys in menus.  " *
                "Avoid it for long texts"
    ),
    (name="large", summary="Slightly larger text"),
    (name="boldlarge", summary="Subsection headings and titles of demos"),
    (name="huge", summary="Large text, such as titles"),
    (
        name="boldhuge",
        summary="Main titles and section headings, e.g., in help pages"
    ),
    (
        name="tt",
        summary="Code editors such as PceEmacs, terminals and code " *
                "examples.  Old name: fixed"
    ),
    (name="boldtt", summary="Bold text in terminals"),
    (name="itt", summary="Italic text in terminals"),
    (name="bitt", summary="Bold italic text in terminals")
)

# PORT: font.c aliasSummary
@pce function aliasSummary(name::Name)::StringObj
    for a in alias_summaries
        if strName(name) == a.name
            return CtoString(a.summary)
        end
    end

    return DEFAULT
end

# PORT: font.c fontAlias
"""
    fontAlias(name, font, seen)

Make `name` an alias for `font`. An alias is a theme font, so we can change the font of an existing alias and all its users
follow.
"""
@pce function fontAlias(name::Name, font::FontObj, seen::Union{Nothing, Chain})::status
    name = aliasName(name)
    old = getMemberHashTable(GD.FontAliasTable, name)

    if seen !== nothing
        if memberChain(seen, name)
            return SUCCEED
        end
        appendChain(seen, name)
    elseif old !== nothing
        return SUCCEED
    end

    realiseClass(GD.ClassThemeFont)    # creates ThemeFonts
    if old !== nothing && instanceOfObject(old, GD.ClassThemeFont)
        return sendPCE(old, NAME_derivedFrom, font)
    end

    return newObject(GD.ClassThemeFont, name, font, aliasSummary(name)) !== nothing
end

# PORT: font.c loadFontFamilyChain
@pce function loadFontFamilyChain(ch::Chain)::status
    @for_cell cell ch begin
        n, f = Ref{PceAny}(nothing), Ref{PceAny}(nothing)

        if getPair(cell.value, n, f)
            if (name = checkType(n[], GD.TypeName, GD.ClassFont)) === nothing ||
                (pname = checkType(f[], GD.TypeName, GD.ClassFont)) === nothing
                errorPce(GD.ClassFont, NAME_badPangoFamily, n[], f[])
            else
                if getMemberHashTable(GD.FontFamilyTable, name) === nothing
                    appendHashTable(GD.FontFamilyTable, name, pname)
                end
            end
        end
    end

    return SUCCEED
end

# PORT: font.c loadFontFamilies
@pce function loadFontFamilies()::status
    ch = getClassVariableValueClass(GD.ClassFont, NAME_pangoFamilies)

    if ch !== nothing
        return loadFontFamilyChain(ch)
    end

    return FAIL
end

# PORT: font.c reloadFonts
"""
    reloadFonts()

The class variables font.pango_families or font.scale changed. Rebuild the family table and recreate the window system font of
all fonts, so they use the new family and size. Font objects are unique and keep their identity, so all their users see the
change. The users must recompute their layout: see `display_manager ->fonts_changed`.
"""
@pce function reloadFonts()::status
    seen::Chain = answerObject(GD.ClassChain)

    clearHashTable(GD.FontFamilyTable)
    loadFontFamilies()
    if (ch = getBuiltinChainFont(NAME_pangoFamilies)) !== nothing
        loadFontFamilyChain(ch)
    end
    ws_reset_font_scale()
    # font aliases, as makeBuiltinFonts(), if their class variables changed
    if (
        getClassVariableValueClass(GD.ClassFont, NAME_systemFonts) !=
        S_font.LoadedSystemFonts[] ||
        getClassVariableValueClass(GD.ClassFont, NAME_userFonts) !=
        S_font.LoadedUserFonts[]
    ) && loadFontAliases(NAME_systemFonts, seen)
        loadFontAliases(NAME_userFonts, seen)
        if (ch = getBuiltinChainFont(NAME_systemFonts)) !== nothing
            loadFontAliasChain(ch, seen)
        end
    end

    @for_hash_table GD.FontTable s begin
        f = FontObj(s.value)

        if f.ws_ref !== nothing
            resetFont(f)
            ws_create_font(f)
        end
    end
    if (themes = S_font.ThemeFonts) !== nothing
        @for_cell cell themes begin
            resetFont(cell.value)      # created lazily
        end
    end

    return SUCCEED
end

# PORT: font.c resetFont
"""
    resetFont(f)

Forget the window system font and the metrics derived from it, such that they are computed again from the font's properties.
"""
@pce function resetFont(f::FontObj)::Nothing
    ws_destroy_font(f)
    @assign f ascent DEFAULT
    @assign f descent DEFAULT
    @assign f ex NIL
    @assign f avg_char_width NIL
    @assign f fixed_width DEFAULT
end

# PORT: font.c pangoFamilyFont
"""
    pangoFamilyFont(family)

The Pango family for the family of an xpce font. The families screen, helvetica and times are old names for mono, sans and
serif. They use the same Pango family, unless font.pango_families maps them explicitly.
"""
@pce function pangoFamilyFont(family::Name)::Name
    if (pf = getMemberHashTable(GD.FontFamilyTable, family)) !== nothing
        return pf
    end

    if family == NAME_screen
        family = NAME_mono
    elseif family == NAME_helvetica
        family = NAME_sans
    elseif family == NAME_times
        family = NAME_serif
    else
        return family
    end

    if (pf = getMemberHashTable(GD.FontFamilyTable, family)) !== nothing
        return pf
    end

    return family
end

# PORT: font.c getFontFamilies
"Implements class(font)<-font_families."
@pce function getFontFamilies(
    class::Class, mono::BoolObj, covers::CharArray
)::Union{Nothing, Sheet}
    return ws_font_families(mono, covers)
end

# ── theme fonts ───────────────────────────────────────────────────────────────────────

# PORT: font.c copyThemeFont
"""
    copyThemeFont(tf, from)

A theme font is a font whose name describes its role, such as the font aliases `normal` and `bold`. It is derived from a font
and copies its family, style, weight and points. Unlike a normal font it is not unique for these properties, so `normal` and
font(sans,normal,12) are different objects. Changing the font a theme font is derived from changes the theme font itself, so
all its users follow. They must recompute their layout, see `display_manager ->fonts_changed`. If a theme font is derived from
another theme font, it takes the font that one is derived from at that moment.
"""
@pce function copyThemeFont(tf::ThemeFont, from::FontObj)::Nothing
    @assign tf derived_from from
    @assign tf family from.family
    @assign tf style from.style
    @assign tf weight from.weight
    @assign tf points from.points
    resetFont(tf)
end

# PORT: font.c themeFontSource
@pce function themeFontSource(from::FontObj)::FontObj
    while instanceOfObject(from, GD.ClassThemeFont)
        from = ThemeFont(from).derived_from
    end

    return from
end

# PORT: font.c initialiseThemeFont
@pce function initialiseThemeFont(
    tf::ThemeFont, name::Name, from::FontObj, summary::StringObj
)::status
    @assign tf name name
    @assign tf summary (isDefault(summary) ? NIL : summary)
    copyThemeFont(tf, themeFontSource(from))

    appendHashTable(GD.FontAliasTable, name, tf)
    appendChain(S_font.ThemeFonts, tf)
    protectObject(tf)

    return SUCCEED
end

# PORT: font.c unlinkThemeFont
@pce function unlinkThemeFont(tf::ThemeFont)::status
    deleteChain(S_font.ThemeFonts, tf)
    if getMemberHashTable(GD.FontAliasTable, tf.name) == tf
        deleteHashTable(GD.FontAliasTable, tf.name)
    end

    return unlinkFont(tf)
end

# PORT: font.c derivedFromThemeFont
@pce function derivedFromThemeFont(tf::ThemeFont, from::FontObj)::status
    from = themeFontSource(from)

    if tf.derived_from != from
        copyThemeFont(tf, from)
    end

    return SUCCEED
end

# PORT: font.c getLookupThemeFont
"""
    getLookupThemeFont(class, name, from, summary)

Creating a theme font that already exists changes the font it is derived from and returns the existing object.
"""
@pce function getLookupThemeFont(
    class::Class, name::Name, from::FontObj, summary::StringObj
)::Union{Nothing, ThemeFont}
    f = getMemberHashTable(GD.FontAliasTable, name)

    if f !== nothing && instanceOfObject(f, GD.ClassThemeFont)
        tf::ThemeFont = f

        derivedFromThemeFont(tf, from)
        if notDefault(summary)
            @assign tf summary summary
        end
        return tf
    end

    return nothing
end

# PORT: font.c T_themeFont as T_themeFont_font
const T_themeFont_font = ["name=name", "derived_from=font", "summary=[string]*"]

# PORT: font.c var_themeFont
const var_themeFont = vardecl[
    IV(NAME_name, "name", IV_GET, NAME_name, "Name of the font, e.g., `normal'"),
    IV(NAME_derivedFrom, "font", IV_GET, NAME_font, "Font this font is derived from"),
    IV(
        NAME_summary, "string*", IV_BOTH,
        NAME_manual, "Description of the role of this font"
    )
]

# PORT: font.c send_themeFont
const send_themeFont = senddecl[
    SM(
        NAME_initialise, 3, T_themeFont_font, initialiseThemeFont,
        DEFAULT, "Create from name and font it is derived from"
    ),
    SM(NAME_unlink, 0, nothing, unlinkThemeFont, DEFAULT, "Remove from the theme fonts"),
    SM(
        NAME_derivedFrom, 1, "font", derivedFromThemeFont,
        NAME_font, "Change the font this font is derived from"
    )
]

# PORT: font.c get_themeFont
const get_themeFont = getdecl[
    GM(
    NAME_lookup, 3, "theme_font", T_themeFont_font, getLookupThemeFont,
    NAME_oms, "Existing theme font with this name"
),
]

# PORT: font.c themeFont_termnames
const themeFont_termnames = Name[NAME_name, NAME_derivedFrom]

# PORT: font.c themeFont_decls
const themeFont_decls = ClassDecl(
    var_themeFont, send_themeFont, get_themeFont, nothing, 2, themeFont_termnames
)

# PORT: font.c makeClassThemeFont
@pce function makeClassThemeFont(class::Class)::status
    declareClass(class, themeFont_decls)

    S_font.ThemeFonts = globalObject(NAME_themeFonts, GD.ClassChain)

    return SUCCEED
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# PORT: font.c WEIGHT_NAMES
const WEIGHT_NAMES =
    "{thin,ultralight,light,semilight,book,normal,medium,bold,ultrabold,heavy," *
    "ultraheavy}"
# PORT: font.c WEIGHT_TYPE
const WEIGHT_TYPE = WEIGHT_NAMES * "|100..1000"

# PORT: font.c T_initialise as T_initialise_font
const T_initialise_font = [
    "family=name",
    "style=name",
    "points=[int]",
    "weight=[" * WEIGHT_TYPE * "]"
]

# PORT: font.c T_member as T_member_font
const T_member_font = ["char=char", "family=[bool]"]

# PORT: font.c var_font
const var_font = vardecl[
    IV(NAME_family, "name", IV_GET, NAME_name, "Family the font belongs to (times, etc.)"),
    IV(NAME_style, "{normal,italic,oblique,bold}", IV_GET, NAME_name, "Style of the font"),
    IV(NAME_weight, WEIGHT_TYPE, IV_GET, NAME_name, "Weight of the font"),
    IV(NAME_points, "[num]", IV_NONE, NAME_name, "Point-size of the font"),
    IV(NAME_ascent, "[num]", IV_NONE, NAME_dimension, "Height above baseline"),
    IV(NAME_descent, "[num]", IV_NONE, NAME_dimension, "Depth below baseline"),
    IV(NAME_ex, "num*", IV_NONE, NAME_dimension, "Height of the letter `x' in this font"),
    IV(NAME_avgCharWidth, "num*", IV_NONE, NAME_dimension, "Average char width"),
    IV(NAME_fixedWidth, "[bool]", IV_NONE, NAME_dimension, "If @off, font is proportional"),
    IV(NAME_wsRef, "alien:WsRef", IV_NONE, NAME_storage, "Window system handle")
]

# PORT: font.c send_font
const send_font = senddecl[
    SM(
        NAME_initialise, 4, T_initialise_font, initialiseFont,
        DEFAULT, "Create from fam, style, points, weigth"
    ),
    SM(NAME_unlink, 0, nothing, unlinkFont, DEFAULT, "Destroy the font"),
    SM(
        NAME_member, 2, T_member_font, memberFont,
        NAME_set, "Test if font (or family fallbacks) defines character"
    )
]

# PORT: font.c get_font
const get_font = getdecl[
    GM(
        NAME_points, 0, "num", nothing, getPointsFont,
        DEFAULT, "Specified point-size or <-height"
    ),
    GM(
        NAME_convert, 1, "font", "name", getConvertFont,
        NAME_conversion, "Convert logical font-name and @family_style_points"
    ),
    GM(
        NAME_ascent, 0, "num", nothing, getAscentFont,
        NAME_dimension, "Highest point above baseline"
    ),
    GM(
        NAME_descent, 0, "num", nothing, getDescentFont,
        NAME_dimension, "Lowest point below baseline"
    ),
    GM(NAME_ex, 0, "num", nothing, getExFont, NAME_dimension, "Height of the letter `x'"),
    GM(
        NAME_avgCharWidth, 0, "num", nothing, getAvgCharWidthFont,
        NAME_dimension, "Average char width"
    ),
    GM(
        NAME_height, 0, "num", nothing, getHeightFont,
        NAME_dimension, "Height of highest character in font"
    ),
    GM(
        NAME_size, 0, "size", nothing, getSizeFont,
        NAME_dimension, "New size from <-width and <-height"
    ),
    GM(
        NAME_width, 1, "num", "[char_array]", getWidthFont,
        NAME_dimension, "Width of string (default \"x\")"
    ),
    GM(
        NAME_rescale, 1, "font", "num", getRescaleFont,
        NAME_dimension, "Get scaled version of font"
    ),
    GM(
        NAME_advance, 1, "num", "char_array", getAdvanceFont,
        NAME_dimension, "X-origin advancement of string"
    ),
    GM(
        NAME_lookup, 4, "font", T_initialise_font, getLookupFont,
        NAME_oms, "Lookup in @fonts table"
    ),
    GM(
        NAME_defaultCharacter, 0, "char", nothing, getDefaultCharacterFont,
        NAME_property, "Character painted for non-existing entries"
    ),
    GM(
        NAME_domain, 1, "tuple", "family=[bool]", getDomainFont,
        NAME_property, "Range of valid characters (over family fallbacks by default)"
    ),
    GM(
        NAME_fixedWidth, 0, "bool", nothing, getFixedWidthFont,
        NAME_property, "Boolean to indicate font is fixed-width"
    ),
    GM(
        NAME_pangoProperty,
        1,
        "{description,family,style,weight,size}",
        "int|name",
        getPangoPropertyFont,
        NAME_property, "Property of the Pango font"
    )
]

# PORT: font.c rc_font
const rc_font = classvardecl[
    RC(NAME_scale, "num", "1.0", "Multiplication factor for all fonts"),
    RC(
        NAME_systemFonts,
        "chain",
        "[ normal    := font(sans, normal, 12),\n" *
        "  bold      := font(sans, bold,   12),\n" *
        "  italic    := font(sans, italic, 12),\n" *
        "  label     := font(sans, bold,   12),\n" *
        "  small     := font(sans, normal, 10),\n" *
        "  large     := font(sans, normal, 14),\n" *
        "  boldlarge := font(sans, bold,   14),\n" *
        "  huge      := font(sans, normal, 18),\n" *
        "  boldhuge  := font(sans, bold,   18),\n" *
        "  tt        := font(mono, normal, 14),\n" *
        "  boldtt    := font(mono, bold,   14),\n" *
        "  itt       := font(mono, italic, 14),\n" *
        "  bitt      := font(mono, italic, 14, bold)\n" *
        "]",
        "Predefined font-aliases"
    ),
    RC(
        NAME_pangoFamilies,
        "chain",
        "[ mono      := '" * MONO_FAMILY * "',\n" *
        "  sans      := '" * SANS_FAMILY * "',\n" *
        "  serif     := '" * SERIF_FAMILY * "'\n" *
        "]",
        "Mapping from generic family to Pango family"
    ),
    RC(NAME_noFont, "font", "normal", "Replacement for undefined fonts")
]

# PORT: font.c font_termnames
const font_termnames = Name[NAME_family, NAME_style, NAME_points]

# PORT: font.c font_decls
const font_decls = ClassDecl(var_font, send_font, get_font, rc_font, 3, font_termnames)

# PORT: font.c makeClassFont
@pce function makeClassFont(class::Class)::status
    declareClass(class, font_decls)

    saveStyleClass(class, NAME_external)
    cloneStyleClass(class, NAME_none)

    GD.FontTable = globalObject(NAME_fonts, GD.ClassHashTable)
    GD.FontAliasTable = globalObject(NAME_fontAliases, GD.ClassHashTable)
    GD.FontFamilyTable = globalObject(NAME_fontFamilies, GD.ClassHashTable)

    # Create a class method
    getMethodObject(
        class,
        createGetMethod(
            NAME_fontFamilies,
            toType(NAME_sheet),
            newObject(
                GD.ClassVector, CtoName("[monospace=bool]"), CtoName("[covers=char_array]")
            ),
            CtoString("Get Pango font families"),
            GetFunc(getFontFamilies)
        )
    )

    return SUCCEED
end
