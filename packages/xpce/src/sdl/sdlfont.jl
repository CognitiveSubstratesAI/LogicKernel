# UPSTREAM: swipl-devel packages/xpce/src/sdl/sdlfont.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: sdlfont.c text_layout
"C's `lru`, a link of the GQueue, is `prev` and `next`."
mutable struct text_layout
    const wsf::ws_font                 # font of the text
    const text::String                 # UTF-8
    const len::Int                     # bytes in text
    const hash::UInt32                 # of wsf and text
    layout::Ptr{PangoLayout}           # text laid out in wsf
    prev::Union{Nothing, text_layout}  # in text_layout_lru
    next::Union{Nothing, text_layout}
end

"The statics of sdlfont.c."
mutable struct sdlfont_state
    ttf_initialized::Bool
    fontmap::Ptr{PangoFontMap}         # Per surface type (screen, PDF, ...
    context::Ptr{PangoContext}         # For fontmap
    font_scale::Float64
    const text_layouts::Dict{text_layout, text_layout} # text_layout -> itself
    lru_head::Union{Nothing, text_layout} # text_layout_lru: most recent
    lru_tail::Union{Nothing, text_layout}
end
const S_sdlfont = sdlfont_state(
    false, C_NULL, C_NULL, 1.0, Dict{text_layout, text_layout}(), nothing, nothing
)

# PORT: sdlfont.c ws_init_fonts
function ws_init_fonts()::Bool
    if !S_sdlfont.ttf_initialized
        S_sdlfont.ttf_initialized = true
        S_sdlfont.fontmap = pango_cairo_font_map_get_default()
        S_sdlfont.context = pango_font_map_create_context(S_sdlfont.fontmap)
        pango_cairo_context_set_resolution(S_sdlfont.context, 96.0) # 1pt = 4/3 px
        g_object_ref(S_sdlfont.context)
        ws_reset_font_scale()
    end

    return SUCCEED
end

# PORT: sdlfont.c ws_new_layout
"""
A new layout using the font's description, created from the same context as the layouts of ws_text_layout(), so text has the same
metrics.  The caller must g_object_unref() it.
"""
@pce function ws_new_layout(f::FontObj)::Ptr{PangoLayout}
    wsf = ws_get_font(f)

    wsf === nothing && return Ptr{PangoLayout}(C_NULL)

    layout = pango_layout_new(S_sdlfont.context)
    pango_layout_set_font_description(layout, wsf.desc)

    return layout
end

# PORT: sdlfont.c ws_reset_font_scale
"(Re-)read font.scale, the factor for the size of all fonts.  Fonts created afterwards use the new value: see reloadFonts()."
function ws_reset_font_scale()::Nothing
    r = getClassVariableValueClass(GD.ClassFont, NAME_scale)

    if r !== nothing && (isInteger(r) || isNum(r) || instanceOfObject(r, GD.ClassReal))
        s = instanceOfObject(r, GD.ClassReal) ? valReal(r) : valNum(r)

        if s > 0.0
            S_sdlfont.font_scale = s
        end
    end
    return nothing
end

# PORT: sdlfont.c TRUST_PANGO_METRICS
const TRUST_PANGO_METRICS = false

"C's `PangoAnalysis analysis = {0}; analysis.font = font`."
analysis_of(font::Ptr{PangoFont}) =
    Ref(PangoAnalysis(C_NULL, C_NULL, font, 0, 0, 0, 0, C_NULL, C_NULL))

# PORT: sdlfont.c set_ex_font
@pce function set_ex_font(f::FontObj)::Nothing
    wsf::ws_font = f.ws_ref
    glyphs = pango_glyph_string_new()
    analysis = analysis_of(wsf.font)
    ink = Ref(PangoRectangle(0, 0, 0, 0))
    sample = "x"

    pango_shape(sample, -1, analysis, glyphs)

    gs = unsafe_load(glyphs)
    if gs.num_glyphs == 1
        gi = unsafe_load(gs.glyphs, 1)
        pango_font_get_glyph_extents(wsf.font, gi.glyph, ink, C_NULL)

        ex = P2D(ink[].height)
    else
        ex = (valNum(f.ascent) + valNum(f.descent)) / 2.0  # approximated "x"
    end

    @assign f ex toNum(ex)
    return nothing
end

# PORT: sdlfont.c dynamic_metrics
@pce function dynamic_metrics(f::FontObj)::Nothing
    wsf::ws_font = f.ws_ref
    glyphs = pango_glyph_string_new()
    analysis = analysis_of(wsf.font)
    ink = Ref(PangoRectangle(0, 0, 0, 0))
    sample = "blpqgyÉÂ"

    pango_shape(sample, -1, analysis, glyphs)

    max_ascent = 0
    max_descent = 0

    gs = unsafe_load(glyphs)
    for i in 1:(gs.num_glyphs)
        gi = unsafe_load(gs.glyphs, i)
        pango_font_get_glyph_extents(wsf.font, gi.glyph, ink, C_NULL)

        a = Int(-ink[].y)
        d = Int(ink[].y + ink[].height)

        a > max_ascent && (max_ascent = a)
        d > max_descent && (max_descent = d)
    end

    @DEBUG NAME_font Cprintf(
        "%s: Ascent = %.1f; descent = %.1f\n", pp(f), P2D(max_ascent), P2D(max_descent)
    )

    pango_glyph_string_free(glyphs)
    @assign f ascent toNum(P2D(max_ascent) + 1.0)
    @assign f descent toNum(P2D(max_descent) + 1.0)
    return nothing
end

# PORT: sdlfont.c weight_name
struct weight_name
    pango::PangoWeight
    name::Name
end

# PORT: sdlfont.c weight_names
"C's table, without the row that ends it."
const weight_names = weight_name[
    weight_name(PANGO_WEIGHT_THIN, NAME_thin),
    weight_name(PANGO_WEIGHT_ULTRALIGHT, NAME_ultralight),
    weight_name(PANGO_WEIGHT_LIGHT, NAME_light),
    weight_name(PANGO_WEIGHT_SEMILIGHT, NAME_semilight),
    weight_name(PANGO_WEIGHT_BOOK, NAME_book),
    weight_name(PANGO_WEIGHT_NORMAL, NAME_normal),
    weight_name(PANGO_WEIGHT_MEDIUM, NAME_medium),
    weight_name(PANGO_WEIGHT_BOLD, NAME_bold),
    weight_name(PANGO_WEIGHT_ULTRABOLD, NAME_ultrabold),
    weight_name(PANGO_WEIGHT_HEAVY, NAME_heavy),
    weight_name(PANGO_WEIGHT_ULTRAHEAVY, NAME_ultraheavy)
]

# PORT: sdlfont.c ws_create_font
"Create a native font resource associated with the specified FontObj."
@pce function ws_create_font(f::FontObj)::status
    fixed = DEFAULT

    f.ws_ref === nothing || return SUCCEED                # already done

    ws_init_fonts()

    desc = pango_font_description_new()
    slant = PANGO_STYLE_NORMAL
    weight = PANGO_WEIGHT_NORMAL

    if f.style == NAME_normal
        slant = PANGO_STYLE_NORMAL
    elseif f.style == NAME_italic
        slant = PANGO_STYLE_ITALIC
    elseif f.style == NAME_oblique
        slant = PANGO_STYLE_OBLIQUE
    end

    if isName(f.weight)
        weight = PANGO_WEIGHT_NORMAL
        for wn in weight_names
            if wn.name == f.weight
                weight = wn.pango
                break
            end
        end
    else
        weight = valInt(f.weight) % PangoWeight
    end

    fam = pangoFamilyFont(f.family)
    family = nameToUTF8(fam)

    @DEBUG NAME_font Cprintf("Creating %s using Pango font %s\n", pp(f), family)
    pango_font_description_set_family(desc, family)
    pango_font_description_set_style(desc, slant)
    pango_font_description_set_weight(desc, weight)
    pango_font_description_set_size(
        desc, trunc(Cint, valNum(f.points) * PANGO_SCALE * S_sdlfont.font_scale)
    )

    pf = pango_font_map_load_font(S_sdlfont.fontmap, S_sdlfont.context, desc)
    metrics = pango_font_get_metrics(pf, C_NULL)

    notDefault(fixed) && @assign f fixed_width fixed

    wsf = ws_font()
    wsf.references = 1
    wsf.font = pf
    wsf.desc = desc
    f.ws_ref = wsf

    # upstream has TRUST_PANGO_METRICS 0; its other branch sets fields that ws_font does not have
    dynamic_metrics(f)

    wsf.ul_thickness = P2D(pango_font_metrics_get_underline_thickness(metrics))
    wsf.ul_position = P2D(pango_font_metrics_get_underline_position(metrics))
    wsf.st_thickness = P2D(pango_font_metrics_get_strikethrough_thickness(metrics))
    wsf.st_position = P2D(pango_font_metrics_get_strikethrough_position(metrics))
    set_ex_font(f)
    pango_font_metrics_unref(metrics)

    return SUCCEED
end

# PORT: sdlfont.c ws_font_from_description
"""
    ws_font_from_description(base, desc)

The xpce font for `desc`, a variant of `base` as found by Pango for text with markup. A family that is the Pango family of `base`
or of `mono` maps back to that xpce family. Returns `base` if `desc` does not change it.
"""
@pce function ws_font_from_description(
    base::FontObj, desc::Ptr{PangoFontDescription}
)::FontObj
    wsf = ws_get_font(base)

    (wsf === nothing || pango_font_description_equal(desc, wsf.desc) != 0) && return base

    family = base.family
    cpf = pango_font_description_get_family(desc)
    if cpf != C_NULL
        pf = unsafe_string(cpf)
        if pf != nameToUTF8(pangoFamilyFont(base.family))
            family =
                pf == nameToUTF8(pangoFamilyFont(NAME_mono)) ? NAME_mono : UTF8ToName(pf)
        end
    end

    slant = pango_font_description_get_style(desc)
    style = if slant == PANGO_STYLE_ITALIC
        NAME_italic
    elseif slant == PANGO_STYLE_OBLIQUE
        NAME_oblique
    else
        NAME_normal
    end

    pw = pango_font_description_get_weight(desc)
    weight::PceAny = toInt(Int(pw))
    for wn in weight_names
        if wn.pango == pw
            weight = wn.name
            break
        end
    end

    points = P2D(pango_font_description_get_size(desc)) / S_sdlfont.font_scale
    f = newObject(
        GD.ClassFont, family, style, toInt(round(Int, points, RoundNearestTiesAway)), weight
    )

    return f !== nothing ? f : base
end

# ── SHAPED TEXT CACHE ───────────────────────────────────────────────────────────────────────────────────

# SYNC 11.0.4: c162cc603
# Laying out a text with Pango shapes it (harfbuzz), which is most of what drawing a short text costs.  Drawing used to put each text
# into the one layout of its font, throwing away the shaping of the text before it, so each repaint shaped every text again: in a graph
# of a thousand labels some 60% of a repaint.  We keep the layouts of the most recently used texts.
#
# All layouts share `context`.  pango_cairo_update_layout() puts the matrix and font options of the cairo context drawn on into it, and
# a layout shapes its text again only if that changed since it was shaped.  Repainting at the same scale thus shapes nothing.
#
# The GHashTable is a Dict and the GQueue the list from `lru_head` to `lru_tail`.

# PORT: sdlfont.c TEXT_LAYOUT_CACHE_SIZE
const TEXT_LAYOUT_CACHE_SIZE = 8192

"g_queue_push_head_link(&text_layout_lru, &tl->lru)"
function lru_push_head(tl::text_layout)::Nothing
    S = S_sdlfont
    head = S.lru_head

    tl.prev, tl.next = nothing, head
    if head === nothing
        S.lru_tail = tl
    else
        head.prev = tl
    end
    S.lru_head = tl
    return nothing
end

"g_queue_unlink(&text_layout_lru, &tl->lru)"
function lru_unlink(tl::text_layout)::Nothing
    S = S_sdlfont
    prev, next = tl.prev, tl.next

    if prev === nothing
        S.lru_head = next
    else
        prev.next = next
    end
    if next === nothing
        S.lru_tail = prev
    else
        next.prev = prev
    end
    tl.prev = tl.next = nothing
    return nothing
end

# PORT: sdlfont.c text_layout_hash_key
function text_layout_hash_key(wsf::ws_font, u::String, len::Int)::UInt32
    h = (objectid(wsf) % UInt32) ⊻ 0x811c9dc5

    for i in 1:len
        h ⊻= UInt32(codeunit(u, i))
        h *= 0x01000193                # FNV-1a
    end

    return h
end

# PORT: sdlfont.c text_layout_hash as hash
Base.hash(tl::text_layout, h::UInt)::UInt = hash(tl.hash, h)

# PORT: sdlfont.c text_layout_equal as ==
function Base.:(==)(t1::text_layout, t2::text_layout)::Bool
    (t1.wsf === t2.wsf && t1.len == t2.len) || return false
    a, b = t1.text, t2.text
    return (@ccall memcmp(a::Ptr{UInt8}, b::Ptr{UInt8}, t1.len::Csize_t)::Cint) == 0
end

# PORT: sdlfont.c free_text_layout
function free_text_layout(tl::text_layout)::Nothing
    lru_unlink(tl)
    g_object_unref(tl.layout)
    tl.layout = C_NULL
    return nothing
end

# PORT: sdlfont.c ws_text_layout
"""
The layout of the first `len` bytes of `u` in font `f`, laid out (and thus shaped) once for as long as it stays in the cache.  The
layout belongs to the cache: the caller must not change it and must not keep it beyond the next call.
"""
@pce function ws_text_layout(f::FontObj, u::String, len::Int)::Ptr{PangoLayout}
    S = S_sdlfont
    wsf = ws_get_font(f)

    wsf === nothing && return Ptr{PangoLayout}(C_NULL)

    hash = text_layout_hash_key(wsf, u, len)
    probe = text_layout(wsf, u, len, hash, C_NULL, nothing, nothing)
    tl = get(S.text_layouts, probe, nothing)

    if tl !== nothing
        if S.lru_head !== tl
            lru_unlink(tl)
            lru_push_head(tl)
        end
        return tl.layout
    end

    if length(S.text_layouts) >= TEXT_LAYOUT_CACHE_SIZE
        old = S.lru_tail

        if old !== nothing
            delete!(S.text_layouts, old)
            free_text_layout(old)
        end
    end

    probe.layout = pango_layout_new(S.context)             # C: a new one, with a copy of the text
    pango_layout_set_font_description(probe.layout, wsf.desc)
    layout_text(probe.layout, u, len)
    S.text_layouts[probe] = probe
    lru_push_head(probe)

    return probe.layout
end

# PORT: sdlfont.c text_layout_of_font
function text_layout_of_font(tl::text_layout, wsf::ws_font)::Bool
    if tl.wsf === wsf
        free_text_layout(tl)
        return true
    end

    return false
end

# PORT: sdlfont.c flush_text_layouts
function flush_text_layouts(wsf::ws_font)::Nothing
    filter!(((tl, _),) -> !text_layout_of_font(tl, wsf), S_sdlfont.text_layouts)
    return nothing
end

# PORT: sdlfont.c ws_destroy_font
"Destroy the native font resource associated with the specified FontObj."
@pce function ws_destroy_font(f::FontObj)::Nothing
    wsf = f.ws_ref::Union{Nothing, WsFont}
    if wsf !== nothing
        f.ws_ref = nothing
        wsf.references -= 1
        if wsf.references == 0
            flush_text_layouts(wsf)
            clean_width_cache(wsf.wcache)
            g_object_unref(wsf.font)
            pango_font_description_free(wsf.desc)
        end
    end
    return nothing
end

# PORT: sdlfont.c s_has_char_family
"""
    s_has_char_family(f, c)

Check if any font in the family/fallback chain for `f` covers character `c`. Whereas s_has_char() consults only the primary
PangoFont, this helper loads a PangoFontset for the font's description and lets Pango pick the best font for `c`, matching the
fallback behaviour seen during shaping.
"""
@pce function s_has_char_family(f::FontObj, c::Int)::Bool
    wc = c % UInt32                    # C's argument is unsigned
    wc > 0x10ffff && return false
    wsf = ws_get_font(f)
    (wsf === nothing || wsf.desc == C_NULL) && return false

    fs = pango_font_map_load_fontset(
        S_sdlfont.fontmap, S_sdlfont.context, wsf.desc, pango_language_get_default()
    )
    fs == C_NULL && return false

    fb = pango_fontset_get_font(fs, wc)
    ok = fb != C_NULL && pango_font_has_char(fb, wc) != 0
    fb != C_NULL && g_object_unref(fb)
    g_object_unref(fs)
    return ok
end

# PORT: sdlfont.c cov_envelope
"""
Envelope of the coverage of one or more fonts: the lowest and highest code point for which any of them is not
PANGO_COVERAGE_NONE.  Fonts are added one by one.  Only the code points outside the envelope so far need to be examined.
"""
mutable struct cov_envelope
    first::UInt32
    last::UInt32
    found::Bool
end

# PORT: sdlfont.c covered
@inline covered(cov, wc) = pango_coverage_get(cov, wc) != PANGO_COVERAGE_NONE

# PORT: sdlfont.c extend_envelope
function extend_envelope(e::cov_envelope, cov::Ptr{PangoCoverage})::Nothing
    if !e.found
        wc = UInt32(0)
        while wc <= 0x10FFFF && !covered(cov, wc)
            wc += UInt32(1)
        end
        wc > 0x10FFFF && return nothing                   # covers nothing
        e.first = e.last = wc
        e.found = true
    else
        wc = UInt32(0)
        while wc < e.first
            if covered(cov, wc)
                e.first = wc
                break
            end
            wc += UInt32(1)
        end
    end

    wc = UInt32(0x10FFFF)
    while wc > e.last
        if covered(cov, wc)
            e.last = wc
            break
        end
        wc -= UInt32(1)
    end
    return nothing
end

# PORT: sdlfont.c envelope_domain
function envelope_domain(e::cov_envelope, a::Ref{Int}, z::Ref{Int})::Nothing
    if e.found
        a[] = e.first
        z[] = e.last
    else
        a[] = 0
        z[] = 0x10ffff
    end
    return nothing
end

# PORT: sdlfont.c add_font_coverage
"Called by Pango; `ud` is the address of a `cov_envelope`."
function add_font_coverage(
    fs::Ptr{PangoFontset}, font::Ptr{PangoFont}, ud::Ptr{Cvoid}
)::Cint
    cov = pango_font_get_coverage(font, C_NULL)

    if cov != C_NULL
        extend_envelope(unsafe_pointer_to_objref(ud)::cov_envelope, cov)
        g_object_unref(cov)
    end

    return Cint(0)                     # keep iterating
end

# PORT: sdlfont.c f_domain
"""
    f_domain(f, family, a, z)

Retrieve the range of valid characters for a font. The result is cached on the WsFont; computing it requires walking the full
Unicode range against one or more PangoCoverage maps. If `family`, take the union over the PangoFontset (the primary font plus its
fallback chain), matching the default behaviour of `font ->member`; else look only at the primary PangoFont.
"""
@pce function f_domain(f::FontObj, family::Bool, a::Ref{Int}, z::Ref{Int})::Nothing
    wsf = ws_get_font(f)
    if wsf === nothing
        a[] = 0
        z[] = 0x10ffff
        return nothing
    end

    cache = family ? wsf.dom_family : wsf.dom_main
    if cache.computed
        a[] = cache.first
        z[] = cache.last
        return nothing
    end

    e = cov_envelope(0, 0, false)
    if family && wsf.desc != C_NULL
        fs = pango_font_map_load_fontset(
            S_sdlfont.fontmap, S_sdlfont.context, wsf.desc, pango_language_get_default()
        )

        if fs != C_NULL
            add = @cfunction(
                add_font_coverage, Cint, (Ptr{PangoFontset}, Ptr{PangoFont}, Ptr{Cvoid})
            )
            GC.@preserve e pango_fontset_foreach(fs, add, pointer_from_objref(e))
            g_object_unref(fs)
        end
        envelope_domain(e, a, z)
    else
        cov = pango_font_get_coverage(wsf.font, C_NULL)

        extend_envelope(e, cov)
        g_object_unref(cov)
        envelope_domain(e, a, z)
    end

    cache.first = a[]
    cache.last = z[]
    cache.computed = true
    return nothing
end

# ── cache ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlfont.c clean_width_cache
function clean_width_cache(wcache::charwidth_cache)::Nothing
    for page in 1:256
        isempty(wcache.pages[page]) || (wcache.pages[page] = Float32[])
    end
    return nothing
end

# PORT: sdlfont.c s_cwidth
@pce function s_cwidth(c::UInt32, font::FontObj, wp::Ref{Float32})::Bool
    wsf = font.ws_ref::Union{Nothing, WsFont}
    if wsf !== nothing && c <= 0xffff
        page = div(c, 256)
        idx = c % 256
        wpage = wsf.wcache.pages[page + 1]
        if !isempty(wpage)
            w = wpage[idx + 1]
            if w >= 0.0
                wp[] = w
                return true
            end
        end
    end

    return false
end

# PORT: sdlfont.c s_setcwidth
@pce function s_setcwidth(c::UInt32, font::FontObj, w::Float32)::Bool
    wsf = font.ws_ref::Union{Nothing, WsFont}
    if wsf !== nothing && c <= 0xffff
        page = div(c, 256)
        idx = c % 256
        wpage = wsf.wcache.pages[page + 1]
        if isempty(wpage)
            wpage = wsf.wcache.pages[page + 1] = fill(-1.0f0, 256)
        end
        wpage[idx + 1] = w
        return true
    end
    return false
end

# PORT: sdlfont.c ws_get_pango_property
@pce function ws_get_pango_property(f::FontObj, property::Name)::PceAny
    wsf::ws_font = ws_get_font(f)
    desc = pango_font_describe(wsf.font)
    rval::PceAny = nothing

    if property == NAME_description
        pname = pango_font_description_to_string(desc)
        rval = UTF8ToName(unsafe_string(pname))
        g_free(pointer(pname))
    elseif property == NAME_family
        family = pango_font_description_get_family(desc)
        rval = UTF8ToName(unsafe_string(family))
    elseif property == NAME_style
        style = pango_font_description_get_style(desc)
        if style == PANGO_STYLE_NORMAL
            rval = NAME_normal
        elseif style == PANGO_STYLE_OBLIQUE
            rval = NAME_oblique
        elseif style == PANGO_STYLE_ITALIC
            rval = NAME_italic
        end
    elseif property == NAME_weight
        weight = pango_font_description_get_weight(desc)
        for wn in weight_names
            if wn.pango == weight
                rval = wn.name
                break
            end
        end
        if rval === nothing
            rval = toInt(Int(weight))
        end
    elseif property == NAME_size
        size = pango_font_description_get_size(desc)
        size_is_absolute = pango_font_description_get_size_is_absolute(desc) != 0

        rval = size_is_absolute ? toInt(Int(size)) : toNum(P2D(size))
    end
    pango_font_description_free(desc)

    return rval
end

# ── list fonts ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: sdlfont.c family_covers
"""
Does the font of a family itself, i.e., without the fallback fonts, provide all characters of covers?  This rules out e.g.,
symbol fonts and fonts for other scripts.
"""
@pce function family_covers(family::String, covers::CharArray)::Bool
    desc = pango_font_description_new()
    ok = true

    pango_font_description_set_family(desc, family)
    pango_font_description_set_size(desc, 12 * PANGO_SCALE)
    pf = pango_font_map_load_font(S_sdlfont.fontmap, S_sdlfont.context, desc)
    if pf != C_NULL
        s = covers.data

        i = 0
        while i < s.s_size && ok
            ok = pango_font_has_char(pf, str_fetch(s, i)) != 0
            i += 1
        end
        g_object_unref(pf)
    else
        ok = false
    end
    pango_font_description_free(desc)

    return ok
end

# PORT: sdlfont.c ws_font_families
"""
    ws_font_families(mono, covers)

Get information about all available fonts: a sheet mapping family names to their properties. Each family is a sheet with the
properties `monospace: @on` (present if this is a monospace font), `variable: @on` (present if this is a variable font) and
`faces`, a sheet that maps face names to a face description sheet with the properties `synthesized: @on` (present if the face is
synthesized) and `description`, a `name` holding the Pango description.
"""
@pce function ws_font_families(mono::BoolObj, covers::PceAny)::Union{Nothing, Sheet}
    xfonts = answerObject(GD.ClassSheet)
    families = Ref(Ptr{Ptr{PangoFontFamily}}(C_NULL))
    n_families = Ref(Cint(0))

    ws_init_fonts()

    pango_font_map_list_families(S_sdlfont.fontmap, families, n_families)

    for i in 1:(n_families[])
        family = unsafe_load(families[], i)
        is_monospace = pango_font_family_is_monospace(family) != 0

        notDefault(mono) && isOn(mono) != is_monospace && continue

        family_name = unsafe_string(pango_font_family_get_name(family))
        notDefault(covers) && !family_covers(family_name, covers) && continue
        is_variable = pango_font_family_is_variable(family) != 0

        xfaces = newObject(GD.ClassSheet)
        xfam = newObject(GD.ClassSheet)
        valueSheet(xfam, NAME_faces, xfaces)
        valueSheet(xfonts, UTF8ToName(family_name), xfam)

        is_monospace && valueSheet(xfam, NAME_monospace, ON)
        is_variable && valueSheet(xfam, NAME_variable, ON)

        faces = Ref(Ptr{Ptr{PangoFontFace}}(C_NULL))
        n_faces = Ref(Cint(0))
        pango_font_family_list_faces(family, faces, n_faces)

        for j in 1:(n_faces[])
            face = unsafe_load(faces[], j)
            face_name = unsafe_string(pango_font_face_get_face_name(face))
            is_synthesized = pango_font_face_is_synthesized(face) != 0
            desc = pango_font_face_describe(face)
            desc_str = pango_font_description_to_string(desc)

            xface = newObject(GD.ClassSheet)
            valueSheet(xfaces, UTF8ToName(face_name), xface)
            valueSheet(xface, NAME_description, UTF8ToName(unsafe_string(desc_str)))
            is_synthesized && valueSheet(xface, NAME_synthesized, ON)

            g_free(pointer(desc_str))
            pango_font_description_free(desc)
        end

        g_free(faces[])
    end

    g_free(families[])
    return xfonts
end
