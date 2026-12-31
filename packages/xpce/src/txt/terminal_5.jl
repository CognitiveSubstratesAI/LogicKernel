# ORIGINAL: lines 6532-8975 of terminal.c, a part of txt/terminal.jl, which includes this file and has its rules: painting, the
# palette, making and destroying the buffer, the ring of lines, text positions, resizing, folds and the view.
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/txt/terminal.c @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── BLOCK ELEMENTS, PAINTING CELLS ──────────────────────────────────────────────────────────────────────

# PORT: terminal.c block_element_rects
"""
The Block Elements, U+2580..U+259F, drawn as rectangles of the cell rather than as glyphs of the font.

A font lays its glyphs out in its own em box, which is not the cell: the box is placed by the baseline and is shorter than the line
height a terminal gives a row. A full block then leaves a strip of the cell background above it, a quadrant sits below the top of its
cell, and what the client drew as one solid shape comes out of the screen in stripes -- visible wherever the client also set a
background colour, and as a gap between the rows of a picture built out of quadrants. Every terminal draws these itself for that
reason.

Answers the rectangles of `code` in eighths of the cell, 0 if it is not one we draw. The three shades (U+2591..93) are left to the
font: they are a texture rather than a shape, and a rectangle is not what they are made of.
"""
@pce function block_element_rects(code::Int, r::Vector{cell_rect})::Int
    if code == 0x2580                  # upper half
        r[1] = cell_rect(0, 0, 8, 4)
        return 1
    elseif 0x2581 <= code <= 0x2588    # lower n/8, full block
        n = code - 0x2580
        r[1] = cell_rect(0, 8 - n, 8, n)
        return 1
    elseif 0x2589 <= code <= 0x258f    # left n/8
        n = 0x2590 - code
        r[1] = cell_rect(0, 0, n, 8)
        return 1
    elseif code == 0x2590              # right half
        r[1] = cell_rect(4, 0, 4, 8)
        return 1
    elseif code == 0x2594              # upper one eighth
        r[1] = cell_rect(0, 0, 8, 1)
        return 1
    elseif code == 0x2595              # right one eighth
        r[1] = cell_rect(7, 0, 1, 8)
        return 1
    elseif 0x2596 <= code <= 0x259f    # the quadrants
        # Which quadrants each of them lights, as upper-left, upper-right, lower-left, lower-right.
        quadrants = (0x4, 0x8, 0x1, 0xd, 0x9, 0x7, 0xb, 0x2, 0x6, 0xe)
        bits = Int(quadrants[code - 0x2596 + 1])
        n = 0

        for q in 0:3
            if bits & (1 << q) != 0
                r[n + 1] = cell_rect(q & 1 != 0 ? 4 : 0, q & 2 != 0 ? 4 : 0, 4, 4)
                n += 1
            end
        end
        return n
    end

    return 0
end

# PORT: terminal.c round_edge
"""
Round to the pixel the cell edge nearest `v`. Both sides of a shared edge round the same way, so neither a seam nor an overlap can
appear between two of these rectangles or between one and the cell next to it.
"""
@pce function round_edge(v::Float64)::Int
    return trunc(Int, v < 0.0 ? v - 0.5 : v + 0.5)
end

# PORT: terminal.c paint_block_element
@pce function paint_block_element(
    r::Vector{cell_rect}, n::Int, x::Int, y::Int, w::Int, h::Int
)::Nothing
    for i in 1:n
        x0 = round_edge(x + Float64(r[i].x) * w / 8.0)
        x1 = round_edge(x + Float64(r[i].x + r[i].w) * w / 8.0)
        y0 = round_edge(y + Float64(r[i].y) * h / 8.0)
        y1 = round_edge(y + Float64(r[i].y + r[i].h) * h / 8.0)

        r_fill(x0, y0, x1 - x0, y1 - y0, NAME_foreground)
    end
end

# PORT: terminal.c paint_chunks
"""
Paint a same-flags run, splitting on every grapheme-cluster boundary that involves zero-width followers (combining marks or wide-char
right-half placeholders) so each such cluster is drawn in its own Pango call at a column-grid x0. Plain narrow base characters are
batched into a single call as long as the run is uninterrupted.

Two reasons for the per-cluster split:

1. Wide glyphs. Pango's natural advance for an emoji tends to exceed 2*cw by a pixel or two; handing it a long span of them as one
   call lets each emoji nudge the baseline rightward, so the text drifts past the column-grid cursor.

2. Complex-script clusters (Thai, Hangul, NFD). Pango applies contextual shaping inside a single layout, so the per-glyph positions
   inside a Thai run depend on the run's neighbours. When the line is split into three chunks at a selection boundary (rlc_redraw
   paints before-sel / sel / after-sel separately) the two sides reshape independently and the visible glyph positions no longer
   match what the unselected line drew. Visible as the "drift" reported when extending a selection over Thai text.

Drawing each cluster on its own at a column-grid x0 makes each cluster's shaping local -- so split-at-selection produces the same
per-cluster Pango calls as no-selection, and the column grid stays authoritative.

`cells` is the array of text_char_terminal cells for the run; `utf8`/`ulen` is the matching UTF-8 span (with wide-char placeholders already
skipped). `x0` is the left edge; the run is expected to span chars_columns(cells, n) * cw pixels. Underline is re-applied per cluster
so it still joins visually.
"""
@pce function paint_chunks(
    cells::AbstractVector{text_char_terminal}, n::Int, utf8::AbstractVector{UInt8},
    ulen::Int,
    x0::Int, ty::Int, ctop::Int, ch::Int, cw::Int, font::FontObj,
    underline::Bool, underline_texture::Union{Nothing, Name},
    strike::Bool, strike_texture::Union{Nothing, Name}
)::Nothing
    c = cells
    u = 1
    i = 0

    while i < n
        chunk_i = i
        chunk_u = u

        # Consume one grapheme cluster: base cell at i, plus any width-0 followers (wide-char right-half placeholder with code 0,
        # combining marks with width 0 and code != 0, variation selectors).
        if c[i + 1].code != 0
            _, u = utf8_get_char(utf8, u)
        end
        i += 1
        while i < n && c[i + 1].flags.width == 0
            if c[i + 1].code != 0
                _, u = utf8_get_char(utf8, u)
            end
            i += 1
        end

        # Fast path: if the cluster was a single ASCII base with no followers, batch subsequent ASCII bases into the same chunk so
        # plain English text stays one Pango call. ASCII has no contextual shaping, so a batched run lays out at the column grid
        # regardless of context. Anything beyond ASCII (e.g., Thai, Hangul, Arabic) needs per-cluster painting because the system
        # fixed-width font usually has no glyphs for those scripts and Pango falls back to a proportional font; a multi-char
        # Pango call there has natural advance < n*cw, and each chunk reshape (e.g., on selection) would shift the after-cluster
        # glyphs by a different amount than the unselected line did.
        if i - chunk_i == 1 && c[chunk_i + 1].flags.width == 1 && c[chunk_i + 1].code < 128
            while i < n &&
                  c[i + 1].flags.width == 1 &&
                  c[i + 1].code < 128 &&
                  !(i + 1 < n && c[i + 2].flags.width == 0 && c[i + 2].code != 0)
                if c[i + 1].code != 0
                    _, u = utf8_get_char(utf8, u)
                end
                i += 1
            end
        end

        chunk_ulen = u - chunk_u
        chunk_cols = chars_columns(@view(c[(chunk_i + 1):end]), i - chunk_i)
        chunk_w = chunk_cols * cw

        rects = Vector{cell_rect}(undef, MAX_CELL_RECTS)
        nrects = i - chunk_i == 1 ? block_element_rects(c[chunk_i + 1].code, rects) : 0

        if nrects > 0
            paint_block_element(rects, nrects, x0, ctop, chunk_w, ch)
        else
            # A font may draw a glyph wider than the columns Unicode gives it: on macOS U+23BF and friends resolve to a symbol
            # face that draws them at ~1.6 cells, and a character the font has no glyph for comes back as a "missing glyph" box
            # that is wider still. The grid may not grow to accommodate that -- it is shared with the client, which cannot see
            # our font; see terminal_char_cells(). Condense the glyph into its own cells instead, which keeps all of it, where
            # clipping would cut the right off a great many symbols. c_width() is the font's cached per-code-point advance, so
            # the measurement costs nothing after the first time we see the character. ASCII is excluded up front: it is the
            # common case and always fits. So is everything above the BMP: the width cache does not hold those, so asking would
            # mean a Pango round-trip on every repaint, and what is up there is emoji, which the font draws at the two cells they
            # are classified as.
            xscale = 1.0

            if c[chunk_i + 1].code >= 0x80 && c[chunk_i + 1].code <= 0xFFFF
                aw = c_width(c[chunk_i + 1].code, font)

                aw > chunk_w && (xscale = Float64(chunk_w) / aw)
            end

            s_print_utf8_scaled(
                String(utf8[chunk_u:(u - 1)]), chunk_ulen, x0, ty, font, xscale
            )
        end
        underline && r_underline(font, x0, ty, chunk_w, DEFAULT, underline_texture)
        strike && r_strikethrough(font, x0, ty, chunk_w, DEFAULT, strike_texture)

        x0 += chunk_w
    end
end

# ── TERMINAL COLOR PALETTE ──────────────────────────────────────────────────────────────────────────────

# The palette is a per-buffer dynamic array of COLORRGBA values. Indices 0..15 (PAL_ANSI_RESERVED) are reserved: those cells live in
# the user-settable ti->ansi_colours Vector -- slots in palette[] for those indices are unused, but counted in palette_size so the
# allocator never hands them out for truecolor. Indices >= 16 hold interned 256-color cube/grayscale entries and SGR 38;2/48;2
# truecolor entries. The lookup is described at pal_hash (terminal.jl). Once the palette is full, the nearest existing color is the
# one by Euclidean distance in RGB space.
#
# An index is an `Int`; C's `(uint32_t)-1` is -1. COLORRGBA is written as UInt32: sdl/headers.jl is loaded later.

# PORT: terminal.c pal_hash_mix
@pce function pal_hash_mix(c::UInt32)::UInt32
    h = c
    h ⊻= h >> 16
    h *= 0x7feb352d
    h ⊻= h >> 15
    h *= 0x846ca68b
    h ⊻= h >> 16
    return h
end

# PORT: terminal.c palette_hash_grow
@pce function palette_hash_grow(h::pal_hash, pal::Vector{UInt32})::Nothing
    new_cap = h.cap != 0 ? h.cap * 0x00000002 : UInt32(PAL_HASH_INITIAL)
    old = h.slots

    h.slots = zeros(UInt16, new_cap)
    h.cap = new_cap
    h.mask = new_cap - 0x00000001
    for enc in old
        enc == 0 && continue
        p = pal_hash_mix(pal[enc]) & h.mask # C's index is enc-1
        while h.slots[p + 1] != 0
            p = (p + 0x00000001) & h.mask
        end
        h.slots[p + 1] = enc
    end
end

# PORT: terminal.c palette_hash_lookup
"Look up an RGB value in the palette. Returns the index if present, else -1."
@pce function palette_hash_lookup(h::pal_hash, pal::Vector{UInt32}, c::UInt32)::Int
    h.cap == 0 && return -1
    p = pal_hash_mix(c) & h.mask
    while true
        enc = Int(h.slots[p + 1])
        enc == 0 && return -1
        pal[enc] == c && return enc - 1
        p = (p + 0x00000001) & h.mask
    end
end

# PORT: terminal.c palette_init
@pce function palette_init(b::RlcData)::Nothing
    b.palette = zeros(UInt32, PAL_INITIAL_ALLOC)
    b.palette_obj = Vector{Union{Nothing, Colour}}(nothing, PAL_INITIAL_ALLOC)
    b.palette_alloc = PAL_INITIAL_ALLOC
    b.palette_size = PAL_ANSI_RESERVED # reserve 0..15 for ANSI
    b.palette_hash = pal_hash()
    # Slots 0..15 are sentinel placeholders; nothing to write yet.
end

# PORT: terminal.c palette_own_colour
"""
Own and let go of a Colour of the palette.

->lock_object would do, were F_LOCKED a count. It is a flag, and ws_pixel_to_colour() interns: every terminal that resolves an RGBA
value gets the same Colour, so the first of them to let go took the protection of all the others with it. Deleting a second Epilog
window left the first painting with a freed Colour. A reference counts. Taking the Colour off the answer stack is what ->lock_object
did on our behalf; without it the Colour is freed when the goal that painted it ends.
"""
@pce function palette_own_colour(c::Colour)::Nothing
    deleteAnswerObject(c)
    addRefObj(c)
end

# PORT: terminal.c palette_disown_colour
@pce function palette_disown_colour(c::Colour)::Nothing
    delRefObj(c)
    freeableObj(c)
end

# PORT: terminal.c palette_destroy
@pce function palette_destroy(b::RlcData)::Nothing
    for i in PAL_ANSI_RESERVED:(b.palette_size - 1)
        c = b.palette_obj[i + 1]
        c !== nothing && palette_disown_colour(c)
    end
    b.palette_obj = Union{Nothing, Colour}[]
    b.palette = UInt32[]
    b.palette_hash = nothing
    b.palette_alloc = b.palette_size = 0
end

# PORT: terminal.c palette_append
"""
Insert `c` at a fresh slot. Caller has already verified !lookup. Returns the new index, or -1 if the palette is full and cannot grow
further.
"""
@pce function palette_append(b::RlcData, c::UInt32)::Int
    b.palette_size >= PAL_LIMIT && return -1
    if b.palette_size >= b.palette_alloc
        new_alloc = b.palette_alloc * 2
        new_alloc > PAL_LIMIT && (new_alloc = PAL_LIMIT)
        for _ in (b.palette_alloc + 1):new_alloc
            push!(b.palette, 0x00000000)
            push!(b.palette_obj, nothing)
        end
        b.palette_alloc = new_alloc
    end
    h::pal_hash = b.palette_hash
    (h.cap == 0 || b.palette_size * 2 >= h.cap) && palette_hash_grow(h, b.palette)

    idx = b.palette_size
    b.palette_size += 1
    b.palette[idx + 1] = c
    p = pal_hash_mix(c) & h.mask
    while h.slots[p + 1] != 0
        p = (p + 0x00000001) & h.mask
    end
    h.slots[p + 1] = idx + 1
    return idx
end

# PORT: terminal.c palette_nearest
"""
Find the nearest existing palette entry to (r,g,b) by RGB Euclidean distance. Used as fallback once the palette is full. Slots 0..15
(ANSI) are excluded because their COLORRGBA isn't stored in b->palette[]; the fallback only weighs interned colors.
"""
@pce function palette_nearest(b::RlcData, r::Int, g::Int, b_::Int)::Int
    best = PAL_ANSI_RESERVED           # falls back to first interned slot
    best_d = -1
    for i in PAL_ANSI_RESERVED:(b.palette_size - 1)
        c = b.palette[i + 1]
        dr = Int((c >> 16) & 0xff) - r
        dg = Int((c >> 8) & 0xff) - g
        db = Int(c & 0xff) - b_
        d = dr * dr + dg * dg + db * db
        if best_d < 0 || d < best_d
            best_d = d
            best = i
        end
    end
    return best
end

# PORT: terminal.c palette_intern_rgb
"""
Intern an opaque RGB color in the palette and return its index. Full palette: nearest-fallback (log once at DEBUG).
"""
@pce function palette_intern_rgb(b::RlcData, r::Int, g::Int, b_::Int)::Int
    rgba = RGBA(r, g, b_, 0xff)
    idx = palette_hash_lookup(b.palette_hash, b.palette, rgba)
    idx != -1 && return idx
    idx = palette_append(b, rgba)
    idx != -1 && return idx
    if !b.palette_full
        b.palette_full = true
        @DEBUG NAME_term Cprintf(
            "Terminal palette full at %u entries; falling back to nearest color\n",
            b.palette_size
        )
    end
    return palette_nearest(b, r, g, b_)
end

# PORT: terminal.c palette_for_xterm256
"""
Map an xterm 256-color number to a palette index. 0..15 alias the ANSI palette; 16..231 are the 6x6x6 RGB cube; 232..255 the 24-step
grayscale ramp. Cube and grayscale entries are interned on first use, so a session that only uses a handful gets a small palette.
"""
@pce function palette_for_xterm256(b::RlcData, n::Int)::Int
    (n < 0 || n > 255) && return PAL_DEFAULT
    n < 16 && return n
    if n < 232                         # 6x6x6 cube
        levels = (0, 95, 135, 175, 215, 255)
        x = n - 16
        r = levels[div(x, 36) % 6 + 1]
        g = levels[div(x, 6) % 6 + 1]
        bl = levels[x % 6 + 1]
        return palette_intern_rgb(b, r, g, bl)
    end
    # grayscale ramp: 8, 18, 28, ..., 238
    v = 8 + (n - 232) * 10
    return palette_intern_rgb(b, v, v, v)
end

# PORT: terminal.c palette_colour
"""
Resolve a palette index to an xpce Colour object. PAL_DEFAULT yields `nothing` -- callers fall back to the terminal/style default.
Slots 0..15 read from ti->ansi_colours so theme changes take effect immediately; higher slots come from the interned COLORRGBA
palette, with each Colour created lazily and referenced so it survives between paints (RevColourTable holds Colours with refer=none).
See palette_own_colour().
"""
@pce function palette_colour(b::RlcData, idx::Int)::Union{Nothing, Colour}
    idx >= PAL_DEFAULT && return nothing
    if idx < PAL_ANSI_RESERVED
        ti::TerminalImage = b.object
        ti.ansi_colours !== nothing &&
            return getElementVector(ti.ansi_colours, toInt(idx + 1))
        return nothing
    end
    idx >= b.palette_size && return nothing # defensive: shouldn't happen
    if b.palette_obj[idx + 1] === nothing
        c = ws_pixel_to_colour(b.palette[idx + 1])
        c !== nothing && palette_own_colour(c)
        b.palette_obj[idx + 1] = c
    end
    return b.palette_obj[idx + 1]
end

# PORT: terminal.c effective_style_for
@pce function effective_style_for(
    b::RlcData, flags::text_flags, armed::Bool
)::effective_style
    ti::TerminalImage = b.object
    es = effective_style(;
        fg=palette_colour(b, flags.fg),
        bg=palette_colour(b, flags.bg),
        underline=flags.underline,
        underline_texture=NAME_none,
        strike=flags.strike,
        strike_texture=NAME_none,
        bold=flags.bold,
        italic=flags.italic
    )

    # Link overlay: only slots that the user explicitly set (neither nil nor @default) replace the cell's own values. An
    # application can still embed colored, bold, or unstyled links by leaving link_style slots at @default -- the cell's flags win
    # where the style is silent. The colours of the resting link_style only apply if the client did not colour the label itself: a
    # client that colours its links (`rg` does) knows better what its output means than we do, and the underline marks the link
    # anyway. The hover (armed) variant does replace them: that is transient feedback which must be visible on a coloured link as
    # well. It overrides link_style on a per-link basis; cells outside the hovered href keep using the resting link_style.
    #
    # Style->underline historically was "Bool or Colour" (we ignore the Colour shade for now since the line is drawn in the
    # current fg). We additionally accept a texture Name from the line-texture vocabulary (solid, dotted, dashed, dashdot,
    # dashdotted, longdash).
    if flags.link
        hover = armed && notNil(ti.link_armed_style) && !isDefault(ti.link_armed_style)
        ls = hover ? ti.link_armed_style : ti.link_style
        if notNil(ls) && !isDefault(ls)
            if (hover || flags.fg == PAL_DEFAULT) && notDefault(ls.colour) &&
                notNil(ls.colour)
                es.fg = ls.colour
            end
            if (hover || flags.bg == PAL_DEFAULT) &&
                notDefault(ls.background) && notNil(ls.background)
                es.bg = ls.background
            end
            uls::PceAny = ls.underline
            if notDefault(uls) && notNil(uls) && uls != OFF
                es.underline = true
                instanceOfObject(uls, GD.ClassName) && (es.underline_texture = Name(uls))
            end
            sts::PceAny = ls.strikethrough
            if notDefault(sts) && notNil(sts) && sts != OFF
                es.strike = true
                instanceOfObject(sts, GD.ClassName) && (es.strike_texture = Name(sts))
            end
            ls.attributes & TXT_BOLDEN != 0 && (es.bold = true)
            ls.attributes & TXT_ITALIC != 0 && (es.italic = true)
        end
    end
    return es
end

# PORT: terminal.c variant_font_for
"""
The font a run is painted in. <-font, <-bold_font, <-italic_font and <-bold_italic_font are a 2x2 over bold and italic, but any of the
three variants may be @nil -- the client never named it, or it was dropped for having the wrong pitch. Fall back through the variants
that are left rather than losing the attribute entirely: bold italic shown as italic still says more than bold italic shown as
neither.
"""
@pce function variant_font_for(ti::TerminalImage, es::effective_style)::FontObj
    es.bold && es.italic && notNil(ti.bold_italic_font) && return ti.bold_italic_font
    es.italic && notNil(ti.italic_font) && return ti.italic_font
    es.bold && notNil(ti.bold_font) && return ti.bold_font

    return ti.font
end

# ── DRAW A LINE OF THE TERMINAL ─────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_paint_text
"""
Draw the visual columns [from, to) of a line. `overlay` is a style to paint the whole span in -- the selection, the hit of a search or
one of its other matches -- or `nothing` to draw each cell as its own flags and any hyperlink under it say.
"""
@pce function rlc_paint_text(
    b::RlcData, tl::RlcTextLine, from::Int, to::Int, ty::Int, cx::Ref{Int},
    overlay::Union{Nothing, Style}
)::Nothing
    ti::TerminalImage = b.object

    to <= from && return nothing

    # `from`/`to` are VISUAL-COLUMN indices (b->width, sel_{start,end}_char are all visual columns). tl->text[] is a cell array
    # where combining marks and wide-char right-half placeholders take their own slots -- for NFD content a single visual column
    # can span several cells. Convert the visual-column range to a cell range before indexing into tl->text.
    cell_from = rlc_vcol_to_cell(tl, from)
    cell_to = rlc_vcol_to_cell(tl, to)
    len = cell_to - cell_from

    # (C points into the line where that holds all the cells and copies otherwise)
    chars = Vector{text_char_terminal}(undef, len)
    copy = (tl.text !== nothing && cell_from < tl.size) ? tl.size - cell_from : 0
    copy > len && (copy = len)
    for i in 0:(copy - 1)
        chars[i + 1] = (tl.text::Vector{text_char_terminal})[cell_from + i + 1]
    end
    if copy < len                      # background colour erase
        pad = text_char_terminal(uchar_t(' '), text_flags(rlc_eol_flags(tl); width=1))
        for i in copy:(len - 1)
            chars[i + 1] = pad
        end
    end

    # Build UTF-8 string, skipping zero-code wide-char right-half placeholders. Combining characters (width=0, code!=0) are
    # included normally -- Pango will render them attached to their base character.
    text = Vector{UInt8}(undef, (len + 1) * 6)
    t = 1
    for s in chars
        s.code != 0 && (t = utf8_put_char(text, t, s.code))
    end
    resize!(text, t - 1)

    # If the hovered href lives on this line, compute its range within the `chars` window (cell indices, half-open). Otherwise
    # leave the range empty so every cell renders unarmed. Walking tl->links is O(links) per visible line; trivial.
    armed_from = 0
    armed_to = 0
    if b.armed_href !== nothing && tl.text !== nothing && tl.links !== nothing
        line = something(findfirst(l -> l === tl, b.lines)) - 1 # C: (int)(tl - b->lines)
        hr = tl.links
        while hr !== nothing
            if rlc_href_armed(b, line, hr)
                f = hr.start - cell_from
                e = f + hr.length + 1  # href->length is inclusive
                f < 0 && (f = 0)
                e > len && (e = len)
                if e > f
                    armed_from = f
                    armed_to = e
                end
                break
            end
            hr = hr.next
        end
    end

    icw = trunc(Int, b.cw)             # C: a double given where an int is wanted
    if overlay !== nothing             # TBD: Cache
        ofg = r_colour(overlay.colour)
        obg = r_background(overlay.background)
        x0 = cx[]
        cx[] = trunc(Int, cx[] + chars_columns(chars, len) * b.cw)
        r_clear(x0, ty - b.cb, cx[] - x0, b.ch)
        paint_chunks(
            chars, len, text, length(text), x0, ty, ty - b.cb, b.ch, icw, ti.font,
            false, NAME_none, false, NAME_none
        )
        r_colour(ofg)
        r_background(obg)
    else
        start = 0
        t = 1
        while start < len
            s = @view chars[(start + 1):end]
            flags = s[1].flags
            left = len - start
            armed0 = start >= armed_from && start < armed_to

            # Count characters in this same-flags + same-armed segment and build its UTF-8 span. Wide-char placeholders (code==0)
            # inherit the preceding cell's flags and are skipped in the UTF-8 output. We walk both the char array (segment) and
            # the UTF-8 bytes (ut) together. Armed status flips at the href's edge, splitting an otherwise-uniform link run when
            # only part of it is hovered.
            ut = t
            segment = 0
            while segment < left
                cell = s[segment + 1]
                # Followers (width-0 combining marks, code-0 wide-char placeholders) inherit the preceding base's flags and armed
                # status; keep them in the current segment so a wide glyph and its placeholder share one r_clear + paint_chunks
                # call -- otherwise the placeholder's r_clear wipes the right half of the just-painted glyph.
                if cell.flags.width != 0 && cell.code != 0
                    cell.flags.raw != flags.raw && break
                    cell_armed = start + segment >= armed_from && start + segment < armed_to
                    cell_armed != armed0 && break
                end
                if cell.code != 0
                    _, ut = utf8_get_char(text, ut)
                end
                segment += 1
            end
            ulen = ut - t

            es = effective_style_for(b, flags, armed0)
            ofg = DEFAULT
            obg = DEFAULT
            es.fg !== nothing && (ofg = r_colour(es.fg))
            es.bg !== nothing && (obg = r_background(es.bg))
            flags.inverse && r_swap_background_and_foreground()
            font = variant_font_for(ti, es)

            x0 = cx[]
            cx[] = trunc(Int, cx[] + chars_columns(s, segment) * b.cw)
            r_clear(x0, ty - b.cb, cx[] - x0, b.ch)
            if notNil(ti.nfd_style) && !isDefault(ti.nfd_style)
                nfd_bg = ti.nfd_style.background
                if notDefault(nfd_bg)
                    col = 0
                    ci = 0
                    while ci < segment
                        if s[ci + 1].code == 0 # skip wide-char right-half: col advanced by base
                            ci += 1
                            continue
                        end
                        base_col = col
                        base_width = s[ci + 1].flags.width == 2 ? 2 : 1
                        col += base_width
                        ci += 1
                        has_combining = false
                        while ci < segment && s[ci + 1].flags.width == 0 &&
                              s[ci + 1].code != 0
                            has_combining = true
                            ci += 1
                        end
                        has_combining && r_fill(
                            x0 + base_col * b.cw, ty - b.cb, base_width * b.cw, b.ch,
                            nfd_bg
                        )
                    end
                end
            end
            paint_chunks(
                s, segment, text[t:(ut - 1)], ulen, x0, ty, ty - b.cb, b.ch, icw, font,
                es.underline, es.underline_texture, es.strike, es.strike_texture
            )
            flags.inverse && r_swap_background_and_foreground()
            notDefault(ofg) && r_colour(ofg)
            notDefault(obg) && r_background(obg)
            start += segment
            t += ulen
        end
    end
end

# Which style, if any, is painted over each visual column of a line. The other matches go in first and the selection over them, so
# the hit the user is on wins where they meet -- and so the occurrence that is the selection keeps the selection style rather than
# becoming one of its own matches.
#
# The selection is a range over lines rather than within one, so a line wholly inside it takes the style throughout; `insel` says
# whether the line the caller is about to fill in starts inside the selection.

# PORT: terminal.c rlc_overlay_width
@pce function rlc_overlay_width(b::RlcData)::Int
    return b.width < MAXLINE ? b.width : MAXLINE
end

# PORT: terminal.c rlc_line_in_selection
"""
Does the selection cover the whole of this line? True for the lines between its ends; the ends themselves are covered from or up to a
column and rlc_line_overlay() works those out for itself.
"""
@pce function rlc_line_in_selection(b::RlcData, line::Int)::Bool
    n = rlc_count_lines(b, b.first, line)

    return rlc_count_lines(b, b.first, b.sel_start_line) < n &&
           rlc_count_lines(b, b.first, b.sel_end_line) > n
end

# PORT: terminal.c rlc_line_overlay
@pce function rlc_line_overlay(
    b::RlcData, line::Int, tl::RlcTextLine, insel::Bool, spans::Vector{rlc_span},
    nspans::Int, overlay::Vector{Union{Nothing, Style}}
)::Nothing
    ti::TerminalImage = b.object
    sel = if rlc_isearching(b) && notNil(ti.isearch_style)
        ti.isearch_style
    else
        ti.selection_style
    end
    other = ti.isearch_other_style
    width = rlc_overlay_width(b)

    # `from` and `to` are the selected columns
    if line == b.sel_start_line || line == b.sel_end_line
        from = line == b.sel_start_line ? rlc_cell_to_vcol(tl, b.sel_start_char) : 0
        to = line == b.sel_end_line ? rlc_cell_to_vcol(tl, b.sel_end_char) : width
    elseif insel                       # a line the selection spans whole
        from = 0
        to = width
    else
        from = to = 0
    end

    for c in 0:(width - 1)
        overlay[c + 1] = nothing
    end

    if notNil(other)
        for i in 1:nspans
            spans[i].line == line || continue
            f = rlc_cell_to_vcol(tl, spans[i].from)
            t = rlc_cell_to_vcol(tl, spans[i].to)
            for c in f:(min(t, width) - 1)
                overlay[c + 1] = other
            end
        end
    end

    for c in from:(min(to, width) - 1)
        overlay[c + 1] = sel
    end
end

# PORT: terminal.c rlc_fold_colour
"""
The marker of a fold, in the one column of margin the paint loop clears anyway. It is drawn rather than written: a glyph would be a
cell of the buffer, and everything that reads the buffer back -- <-contents, <-selected, a search -- would find it there. Pointing
down it says there is something it can hide; pointing right, that it is hiding it.
"""
@pce function rlc_fold_colour(ti::TerminalImage)::PceAny
    st = ti.fold_style

    (isNil(st) || isDefault(st)) && return nothing

    return notDefault(st.colour) && notNil(st.colour) ? st.colour : ti.colour
end

# PORT: terminal.c rlc_draw_fold_marker
@pce function rlc_draw_fold_marker(b::RlcData, line::Int, x::Int, ty::Int)::Nothing
    ti::TerminalImage = b.object

    colour = rlc_fold_colour(ti)
    colour === nothing && return nothing
    tb = rlc_fold_head_block(b, line)
    tb === nothing && return nothing

    # As wide as the column it is drawn in, and as tall as that is wide: a marker small enough to be mistaken for a speck of dirt
    # is worse than none. Only a cell shorter than it is wide makes it smaller.
    cx = x + b.cw / 2.0
    cy = ty - b.cb + b.ch / 2.0
    w = b.cw * 0.9
    h = w * 0.87

    if h > b.ch * 0.8
        h = b.ch * 0.8
        w = h / 0.87
    end

    r_fillpattern(colour, NAME_foreground)
    if isOn(tb.folded)                 # pointing at what it is hiding
        r_fill_triangle(cx - h / 2, cy - w / 2, cx + h / 2, cy, cx - h / 2, cy + w / 2)
    else                               # and at what it can hide
        r_fill_triangle(cx - w / 2, cy - h / 2, cx + w / 2, cy - h / 2, cx, cy + h / 2)
    end
end

# PORT: terminal.c rlc_draw_fold_tally
"""
What a closed fold hides, said after the command that produced it. Also not written into the buffer, and for the same reason.
"""
@pce function rlc_draw_fold_tally(b::RlcData, line::Int, cx::Int, ty::Int)::Nothing
    ti::TerminalImage = b.object

    colour = rlc_fold_colour(ti)
    colour === nothing && return nothing
    tb = rlc_fold_head_block(b, line)
    (tb === nothing || !isOn(tb.folded)) && return nothing

    n = tb.anchors.hidden_lines
    tally = string("  ⋯ ", n, " line", n == 1 ? "" : "s")

    ofg = r_colour(colour)
    s_print_utf8(tally, ncodeunits(tally), cx, ty, ti.font)
    r_colour(ofg)
end

# SYNC: 11.1.0 xpce 433dcc331
# PORT: terminal.c rlc_line_painted
"""
rlc_redraw() paints all lines of the window, but what reaches the screen is clipped to `a`, the area being repainted. The changes of a
line are therefore only forgotten if the line lies inside `a`, and those of the terminal as a whole, including that the caret moved,
only if all lines do. A repaint of a part of the terminal, e.g., one that ran between parsing output and rlc_update() (a callback to
Prolog while parsing releases the xpce lock), otherwise made the changes that had not yet been turned into damage disappear: that text
and the caret stayed unpainted until something repainted all of it.
"""
@pce function rlc_line_painted(
    lt::Int, lb::Int, y::Int, h::Int, full_width::Bool, ay::Int, ah::Int
)::Bool
    lt < y && (lt = y)                 # the part inside the terminal
    lb > y + h && (lb = y + h)
    lb <= lt && return true            # not visible: nothing to paint

    return full_width && lt >= ay && lb <= ay + ah
end

# SYNC: 11.1.0 xpce 433dcc331
# PORT: terminal.c rlc_redraw
@pce function rlc_redraw(b::RlcData, x::Int, y::Int, w::Int, h::Int, a::Area)::Nothing
    ti::TerminalImage = b.object
    ax, ay = valInt(a.x), valInt(a.y)
    aw, ah = valInt(a.w), valInt(a.h)
    full_width = ax <= x && ax + aw >= x + w
    all_painted = true
    el = b.window_size
    l = b.window_start
    spans = Vector{rlc_span}(undef, MAX_MATCH_SPANS)
    nspans = rlc_match_spans(b, spans, MAX_MATCH_SPANS)
    overlay = Vector{Union{Nothing, Style}}(nothing, MAXLINE)

    r_background(ti.background)

    for pl in 0:el                     # physical line
        tl = b.lines[l + 1]
        ty = y + b.cb + b.ch * pl
        cx = Ref(trunc(Int, x + b.cw))

        r_clear(x, ty - b.cb, trunc(Int, b.cw), b.ch) # clear margin
        tl.fold_head && rlc_draw_fold_marker(b, l, x, ty)

        # The selection and the matches of a search are ranges of CELLS (consistent with caret_x and tl->text[] indexing in
        # rlc_set_selection / rlc_read_from_window) while rlc_paint_text takes VISUAL-COLUMN bounds, so rlc_line_overlay()
        # converts. Without the conversion, NFD combining marks (own cell, width 0) make the cell index drift past the visual
        # column, and what is painted extends past what was picked.
        rlc_line_overlay(b, l, tl, rlc_line_in_selection(b, l), spans, nspans, overlay)

        width = rlc_overlay_width(b)
        from = 0
        while from < width             # one call per run of one style
            to = from + 1

            while to < width && overlay[to + 1] == overlay[from + 1]
                to += 1
            end
            rlc_paint_text(b, tl, from, to, ty, cx, overlay[from + 1])
            from = to
        end

        # clear remainder of line
        if cx[] < x + b.width * (b.cw + 1)
            r_clear(cx[], y + b.ch * pl, x + w - cx[], b.ch)
        end
        tl.fold_head && rlc_draw_fold_tally(b, l, cx[], ty)

        if rlc_line_painted(y + b.ch * pl, y + b.ch * (pl + 1), y, h, full_width, ay, ah)
            tl.changed = false         # CHG_RESET
        else
            all_painted = false
        end

        if l == b.last                 # clear to end of window
            yb = y + b.ch * (pl + 1)   # both in window coordinates

            y + h > yb && r_clear(x, yb, w, y + h - yb)
            break
        end
        l = rlc_view_next(b, l)        # a closed fold is walked over
    end
    rlc_draw_caret(b, x, y)

    all_painted && (b.changed = CHG_RESET)

    rlc_update_scrollbar(b)
end

# PORT: terminal.c rlc_request_redraw
@pce function rlc_request_redraw(b::RlcData)::Nothing
    ti::TerminalImage = b.object

    # Here rather than in rlc_set_selection(): the text under a selection can change without the selection itself moving -- an
    # erase, or a client that repaints the screen -- and the matches must be of what is selected now, not of what was selected
    # when it was made. This runs before the damage is looked at, so what it finds is painted in the same pass. It costs nothing
    # while nothing is selected.
    rlc_update_selection_string(b)
    rlc_autolink_page(b)               # marks the lines it (un)links changed

    if b.hover_valid || b.armed_href !== nothing || isOn(ti.armed_fold) ||
        notNil(ti.hover_link)
        link_changed = Ref(false)      # the text may have moved under
        if rlc_update_hover(ti, link_changed) # the pointer
            sw = getWindowGraphical(ti)
            sw !== nothing && updateCursorWindow(sw)
        end
        link_changed[] && (b.changed |= CHG_CHANGED) # repaint old + new armed run
    end

    if b.changed & CHG_CHANGED != 0
        changedEntireImageGraphical(ti)
        rlc_place_caret(b)
    else
        i = b.window_start
        ymin = 0
        ymax = 0
        first = true

        for y in 0:(b.window_size - 1)
            if b.lines[i + 1].changed
                if first
                    ymin = y * b.ch
                    ymax = ymin + b.ch
                    first = false
                else
                    ymax = (y + 1) * b.ch
                end
            end
            i == b.last && break
            i = rlc_view_next(b, i)
        end

        first || changedImageGraphical(ti, ZERO, toInt(ymin), ti.area.w, toInt(ymax - ymin))
        b.changed & CHG_CARET != 0 && rlc_place_caret(b)
    end
end

# PORT: terminal.c rlc_normalise
@pce function rlc_normalise(b::RlcData)::Bool
    if rlc_view_count(b, b.window_start, b.caret_y) >= b.window_size
        b.window_start = rlc_view_add(b, b.caret_y, -(b.window_size - 1))
        b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
        rlc_request_redraw(b)
        return true
    end

    return false
end

# PORT: terminal.c rlc_caret_below_cell
"""
Pixels the caret reaches below its character cell. The xpce caret is a triangle hanging from the baseline that is taller than the
descent of most fonts. One more pixel covers anti-aliasing.
"""
@pce function rlc_caret_below_cell(b::RlcData)::Int
    ax, ay, aw, ah = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

    text_caret_area(rlc_caret_style(b), 0, 0, b.cw, b.ch, b.cb, ax, ay, aw, ah)
    below = ay[] + ah[] - b.ch
    px = trunc(Int, below)

    below <= 0 && return 0
    px < below && (px += 1)

    return px + 1
end

# PORT: terminal.c rlc_pixels_to_cells
"""
Columns and rows that fit in `w` by `h` pixels. The rows leave room for the caret below the last row, which is otherwise truncated if
`h` is (just over) a multiple of the row height.
"""
@pce function rlc_pixels_to_cells(
    b::RlcData, w::Int, h::Int, cols::Ref{Int}, rows::Ref{Int}
)::Nothing
    cols[] = trunc(Int, max(20.0, w / b.cw) - 2) # 1 character space for margins
    rows[] = max(1, div(h - rlc_caret_below_cell(b), b.ch))
end

# PORT: terminal.c rlc_resize_pixel_units
@pce function rlc_resize_pixel_units(b::RlcData, w::Int, h::Int)::Nothing
    nwp, nhp = Ref(0), Ref(0)

    rlc_pixels_to_cells(b, w, h, nwp, nhp)
    nw = nwp[]
    nh = nhp[]

    # (C prints the address of the buffer too)
    @DEBUG NAME_term Cprintf("rlc_resize_pixel_units(%d, %d) (%dx%d)\n", w, h, nw, nh)

    b.width == nw && b.window_size == nh && return nothing # no real change

    rlc_resize(b, nw, nh)
    rlc_request_redraw(b)
    rlc_resize_pty(b, nw, nh)
end

# PORT: terminal.c rlc_pty_size
"""
Size to give a pty we are about to create. The pty is created lazily, after the window has been laid out, so it must be told the size
the terminal already has: the resize that would tell it comes only when the size changes again, and a client asking the tty for its
size (tty_size/2) does so long before that.
"""
@pce function rlc_pty_size(b::RlcData, cols::Ref{Int}, rows::Ref{Int})::Nothing
    cols[] = b.width > 0 ? b.width : 80
    rows[] = b.window_size > 0 ? b.window_size : 25
end

# ── FONT ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_init_text_dimensions
"""
Note: the terminal uses a monospace cell model. `cw` is treated as the pixel width of one visual column, and every cell spans an
integer number of columns (0 for combining marks and wide-char placeholders, 1 for narrow chars, 2 for wide chars). Click translation,
selection, ANSI cursor positioning, caret rendering, and paint all assume col × cw pixel geometry. A proportional font will therefore
draw glyphs at their natural widths but the underlying grid stays monospace -- supporting truly variable-width glyphs would require
per-cell pixel widths and reworking all of the above in tandem.
"""
@pce function rlc_init_text_dimensions(b::RlcData, font::FontObj)::Nothing
    b.cw = valNum(getAvgCharWidthFont(font))
    b.cb = trunc(Int, s_ascent(font))
    b.ch = trunc(Int, s_height(font))
end

# PORT: terminal.c chars_columns
"""
Sum display column widths for `len` text_char_terminal cells. Used by the paint loop for fixed-font line segments where each cell may have a
stored width (0 for combining/placeholder, 1 for normal, 2 for wide).
"""
@pce function chars_columns(chars::AbstractVector{text_char_terminal}, len::Int)::Int
    cols = 0
    for i in 1:len
        cols += tc_display_width(chars[i])
    end
    return cols
end

# ── BUFFER INITIALISATION ───────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_make_buffer
@pce function rlc_make_buffer(h::Int)::RlcData
    b = rlc_data()

    b.magic = RLC_MAGIC

    b.height = h
    b.width = 80                       # until we know the pixel size
    b.window_size = 25
    b.scroll_top = 0
    b.scroll_bottom = b.window_size - 1
    b.autowrap = true
    b.alt_scroll = true
    b.mouse_col = -1                   # no cell reported yet
    b.mouse_row = -1
    rlc_init_tabs(b)
    b.cmdstat = CMD_INITIAL
    b.changed = CHG_CARET | CHG_CHANGED | CHG_CLEAR
    b.sgr_flags = TF_DEFAULT
    palette_init(b)

    b.lines = [rlc_text_line(; adjusted=true) for _ in 1:h]

    return b
end

# ── DEBUG OUTPUT LOOPS ──────────────────────────────────────────────────────────────────────────────────

# SYNC 11.0.4: d4049f59b
# In swipl-win, debug output of the xpce thread (debugpce/1) goes to the console.  Writing it changes the console, so its frame is laid
# out and painted again, which prints more debug output: the console would trace itself forever.  We therefore drop debug output aimed
# at a console while xpce is updating the frame that shows this console. Debug output about other frames still goes to the console.
# Trace a console itself by sending the output of the xpce thread to a file.
#
# client_terminals lists the terminals that have client streams.  The client thread adds to it, without the xpce lock: the xpce thread
# may hold that lock while it waits for the client to connect.  Hence the list has a lock of its own.  Cprintf() releases the xpce lock
# before it writes, so setUpdatingFrame(), which runs with the xpce lock held, marks the consoles of the frame and
# isUpdatingConsoleStream() only compares streams: one that has been closed does no harm.
#
# The lock is ours, not SDL's, as that of sdlstream.jl: the class is also made where SDL is not installed.

mutable struct terminal_state
    UpdatingFrame::Union{Nothing, FrameObj} # frame being laid out or painted
    client_terminals::Union{Nothing, RlcData} # terminals with client streams
    client_terminals_lock::ReentrantLock
end
const S_terminal = terminal_state(nothing, nothing, ReentrantLock())

# PORT: terminal.c init_client_terminals
function init_client_terminals()::Nothing
    S_terminal.client_terminals_lock = ReentrantLock()
    return nothing
end

# PORT: terminal.c add_client_terminal
function add_client_terminal(b::RlcData, out::IOSTREAM, err::IOSTREAM)::Nothing
    S = S_terminal

    @lock S.client_terminals_lock begin
        b.client_out = out
        b.client_err = err
        if b.next_client === nothing && S.client_terminals !== b
            b.next_client = S.client_terminals
            S.client_terminals = b
        end
    end
    return nothing
end

# PORT: terminal.c remove_client_terminal
function remove_client_terminal(b::RlcData)::Nothing
    S = S_terminal

    @lock S.client_terminals_lock begin
        prev = nothing
        p = S.client_terminals
        while p !== nothing
            if p === b
                if prev === nothing
                    S.client_terminals = b.next_client
                else
                    prev.next_client = b.next_client
                end
                b.next_client = nothing
                break
            end
            prev = p
            p = p.next_client
        end
    end
    return nothing
end

# PORT: terminal.c setUpdatingFrame
"""
Tell that xpce starts or stops updating `fr` (nothing: none). Gives the frame that was being updated, to be restored.
"""
function setUpdatingFrame(fr::Union{Nothing, FrameObj})::Union{Nothing, FrameObj}
    S = S_terminal
    old = S.UpdatingFrame

    if fr != old
        S.UpdatingFrame = fr
        @lock S.client_terminals_lock begin
            b = S.client_terminals
            while b !== nothing
                ti = b.object
                b.in_updating_frame =
                    fr !== nothing && ti !== nothing &&
                    getFrameGraphical(Graphical(ti)) == fr
                b = b.next_client
            end
        end
    end

    return old
end

# PORT: terminal.c isUpdatingConsoleStream
"Is `s` the output of a console in the frame xpce is updating?"
function isUpdatingConsoleStream(s::IOSTREAM)::Bool
    S = S_terminal
    rc = false

    (!GD.PCEdebugging || S.UpdatingFrame === nothing) && return false

    @lock S.client_terminals_lock begin
        b = S.client_terminals
        while b !== nothing
            if s === b.client_out || s === b.client_err
                rc = b.in_updating_frame
                break
            end
            b = b.next_client
        end
    end

    return rc
end

# PORT: terminal.c rlc_destroy_buffer
@pce function rlc_destroy_buffer(b::RlcData)::Nothing
    b.magic = 42                       # so next gets errors

    remove_client_terminal(b)

    for tl in b.lines
        tl.text = nothing
        links = tl.links
        links !== nothing && rlc_free_links(b, links)
    end
    b.lines = rlc_text_line[]

    b.link_url = nothing
    osc52_reset(b)
    rlc_destroy_saved_screen(b)
    rlc_close_connection(b)
    palette_destroy(b)
end

# ── SHIFTING LINES, LINKS THAT MOVE WITH THEIR TEXT ─────────────────────────────────────────────────────

# PORT: terminal.c rlc_shift_lines_down
"""
Copy all lines one `back` (i.e. towards older lines). If the oldest (first) line is adjacent to the last, throw it away.
"""
@pce function rlc_shift_lines_down(b::RlcData, line::Int)::Nothing
    i = b.first
    p = PrevLine(b, i)

    if p != b.last                     # move first (oldest line)
        b.first = p
        copy_text_line!(b.lines[p + 1], b.lines[i + 1])
    else                               # delete first (oldest) line
        rlc_free_line(b, b.first)
    end
    # copy the lines
    p = i
    i = NextLine(b, i)
    while p != line
        copy_text_line!(b.lines[p + 1], b.lines[i + 1])
        b.lines[p + 1].line_no = p
        p = i
        i = NextLine(b, i)
    end

    tl = b.lines[line + 1]
    tl.text = nothing                  # make this one `free'
    tl.links = nothing
    tl.autolink_hash = 0               # the links were those of the text
    tl.size = 0
    tl.adjusted = true
    tl.softreturn = false
end

# PORT: terminal.c rlc_shift_lines_up
@pce function rlc_shift_lines_up(b::RlcData, line::Int)::Nothing
    prev = PrevLine(b, line)

    while line != b.first
        copy_text_line!(b.lines[line + 1], b.lines[prev + 1])
        b.lines[line + 1].line_no = line
        line = prev
        prev = PrevLine(b, prev)
    end

    rlc_reinit_line(b, b.first)
    b.first = NextLine(b, b.first)

    # rlc_check_assertions requires `first == last` only at first == 0 (the 0/1-line "origin" state). If the shift leaves a
    # single-line buffer parked at a non-zero index -- e.g. merging two lines down from (first=0, last=1) produces (first=last=1)
    # -- compact it back to index 0 so the invariant holds and downstream caret/window arithmetic doesn't drift.
    if b.first == b.last && b.first != 0
        src = b.lines[b.first + 1]
        copy_text_line!(b.lines[1], src)
        b.lines[1].line_no = 0
        copy_text_line!(src, rlc_text_line())
        src.line_no = b.first
        b.window_start == b.first && (b.window_start = 0)
        b.caret_y == b.first && (b.caret_y = 0)
        b.first = 0
        b.last = 0
    end
end

# PORT: terminal.c unlink_href
@pce function unlink_href(from::RlcTextLine, hr::href)::Nothing
    if from.links === hr
        from.links = hr.next
        return nothing
    end
    prev = from.links
    while prev !== nothing
        if prev.next === hr
            prev.next = hr.next
            return nothing
        end
        prev = prev.next
    end
    @pceassert false
end

# PORT: terminal.c move_href
@pce function move_href(hr::href, from::RlcTextLine, to::RlcTextLine)::Nothing
    unlink_href(from, hr)
    hr.next = to.links
    to.links = hr
end

# PORT: terminal.c update_links
"""
Update links after `moved` chars were moved from `l1` to `l2`. `l1` has all the links, `l2` has none as it is a fresh line.
"""
@pce function update_links(l1::RlcTextLine, l2::RlcTextLine, moved::Int)::Nothing
    @DEBUG NAME_term begin
        Dprint_links(l1, "l1")
        Dprint_links(l2, "l2")
    end
    hr = l1.links
    while hr !== nothing
        next = hr.next

        if hr.start > l1.size          # move completely
            move_href(hr, l1, l2)
            hr.start -= l1.size
        elseif hr.start + hr.length > l1.size
            rlc_add_link(l2, hr.link, 0, hr.start + hr.length - l1.size, hr.autolink)
            hr.length = l1.size - hr.start
        end
        hr = next
    end
    @DEBUG NAME_term begin
        Dprint_links(l1, "l1 (after)")
        Dprint_links(l2, "l2 (after)")
    end

    rlc_check_links(l1)
    rlc_check_links(l2)
end

# PORT: terminal.c move_link_positions
@pce function move_link_positions(tl::RlcTextLine, offset::Int)::Nothing
    hr = tl.links
    while hr !== nothing
        hr.start += offset
        hr = hr.next
    end
end

# PORT: terminal.c rlc_drop_line_head
"""
Remove the first `drop` cells of `line`, and the links that lived in them. Rewrapping the oldest line of a full ring has nowhere to
put the part that no longer fits (see rlc_resize()), so there the head of the line is what scrolls off.
"""
@pce function rlc_drop_line_head(b::RlcData, line::Int, drop::Int)::Nothing
    tl = b.lines[line + 1]

    @pceassert drop > 0 && drop <= tl.size

    text::Vector{text_char_terminal} = tl.text
    copyto!(text, 1, text, drop + 1, tl.size - drop)
    tl.size -= drop
    resize!(text, tl.size == 0 ? 1 : tl.size)
    tl.adjusted = true

    hr = tl.links
    while hr !== nothing
        next = hr.next

        if hr.start + hr.length <= drop # gone with the head
            unlink_href(tl, hr)
            rlc_free_link(b, hr)
        elseif hr.start < drop         # partly gone
            hr.length -= drop - hr.start
            hr.start = 0
        else
            hr.start -= drop
        end
        hr = next
    end

    rlc_check_links(tl)
end

# PORT: terminal.c retarget_armed
"""
When two hrefs merge, retarget b->armed_href so hover survives the splice. Anything else that frees an href will fall back to clearing
armed_href in rlc_free_link.
"""
@inline function retarget_armed(b::RlcData, from_hr::href, to_hr::href)::Nothing
    b.armed_href === from_hr && (b.armed_href = to_hr)
    return nothing
end

# PORT: terminal.c move_links
@pce function move_links(b::RlcData, from::RlcTextLine, to::RlcTextLine)::Nothing
    # (C prints the addresses of the lines and the links in its messages too)
    @DEBUG NAME_term begin
        Cprintf("Move links\n")
        Dprint_links(from, "On from")
        Dprint_links(to, "On to")
    end
    hr = from.links
    while hr !== nothing
        next = hr.next
        unlink_href(from, hr)
        hr2 = to.links
        while hr2 !== nothing
            if hr.start + hr.length == hr2.start &&
                hr.autolink == hr2.autolink &&
                ucscmp(hr.link, hr2.link) == 0
                @DEBUG NAME_term Cprintf("Rejoin split link\n")
                hr2.start = hr.start
                hr2.length += hr.length
                retarget_armed(b, hr, hr2)
                rlc_free_link(b, hr)
                @goto next_link
            end
            hr2 = hr2.next
        end
        @DEBUG NAME_term Cprintf("Moved\n")
        hr.next = to.links
        to.links = hr
        @label next_link
        hr = next
    end

    @DEBUG NAME_term Dprint_links(to, "After move")
end

# PORT: terminal.c move_links_soft
@pce function move_links_soft(b::RlcData, from::RlcTextLine, to::RlcTextLine)::Nothing
    @DEBUG NAME_term begin
        Cprintf("Move links\n")
        Dprint_links(from, "On from")
        Dprint_links(to, "On to")
    end
    hr = from.links
    while hr !== nothing
        next = hr.next
        if hr.start >= from.size
            unlink_href(from, hr)
            hr.start -= from.size
            hr2 = to.links
            while hr2 !== nothing
                if hr.start + hr.length == hr2.start &&
                    hr.autolink == hr2.autolink &&
                    ucscmp(hr.link, hr2.link) == 0
                    @DEBUG NAME_term Cprintf("Rejoin split link\n")
                    hr2.start = hr.start
                    hr2.length += hr.length
                    retarget_armed(b, hr, hr2)
                    rlc_free_link(b, hr)
                    @goto next_link
                end
                hr2 = hr2.next
            end
            @DEBUG NAME_term Cprintf("Moved\n")
            hr.next = to.links
            to.links = hr
        elseif hr.start + hr.length > from.size
            moved = hr.start + hr.length - from.size

            hr2 = to.links
            while hr2 !== nothing
                hr2.start == moved && hr.autolink == hr2.autolink &&
                    ucscmp(hr.link, hr2.link) == 0 && break
                hr2 = hr2.next
            end
            if hr2 !== nothing         # `to` holds the rest of the link
                hr2.start = 0
                hr2.length += moved
            else
                rlc_add_link(to, hr.link, 0, moved, hr.autolink)
            end
            hr.length = from.size - hr.start
        end
        @label next_link
        hr = next
    end

    @DEBUG NAME_term begin
        Dprint_links(from, "From after move")
        Dprint_links(to, "To after move")
    end
end

# ── TEXT POSITIONS, RESIZING ────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_save_textpos
"See rlc_textpos (terminal.jl)."
@pce function rlc_save_textpos(b::RlcData, line::Int, chr::Int)::rlc_textpos
    rlc_between(b, b.first, b.last, line) || return rlc_textpos(-1, chr) # stale index; leave it alone

    offset = chr
    i = line
    while i != b.first && b.lines[PrevLine(b, i) + 1].softreturn
        i = PrevLine(b, i)
        offset += b.lines[i + 1].size
    end

    lines_back = 0
    while i != b.last
        b.lines[i + 1].softreturn || (lines_back += 1)
        i = NextLine(b, i)
    end

    return rlc_textpos(lines_back, offset)
end

# PORT: terminal.c rlc_restore_textpos
"""
Put a position back. C writes the line and the cell through two addresses; here `line` and `chr` are the values they hold and the
answer is the new pair.
"""
@pce function rlc_restore_textpos(
    b::RlcData, pos::rlc_textpos, line::Int, chr::Int
)::Tuple{Int, Int}
    i = b.last

    pos.lines_back < 0 && return (line, chr)

    while i != b.first && b.lines[PrevLine(b, i) + 1].softreturn
        i = PrevLine(b, i)
    end
    n = pos.lines_back
    while n > 0 && i != b.first
        i = PrevLine(b, i)             # end of the logical line above
        while i != b.first && b.lines[PrevLine(b, i) + 1].softreturn
            i = PrevLine(b, i)
        end
        n -= 1
    end

    # Walk the continuations. A position at the end of a full line stays there rather than moving to the next: rlc_put() leaves
    # the caret on the right margin and wraps only when the next character arrives.
    off = pos.offset
    while off > b.lines[i + 1].size && b.lines[i + 1].softreturn && i != b.last
        off -= b.lines[i + 1].size
        i = NextLine(b, i)
    end

    off > b.lines[i + 1].size && (off = b.lines[i + 1].size)

    return (i, off)
end

# PORT: terminal.c rlc_save_block_anchors
"""
Carry the marks of the blocks across a rewrap, as the caret and the selection are carried: a ring position says nothing once the lines
under it have been broken up differently, but the offset into the logical line it sits on survives. Four positions per block, in the
order the chain has them.
"""
@pce function rlc_save_block_anchors(
    b::RlcData, np::Ref{Int}
)::Union{Nothing, Vector{rlc_textpos}}
    ti = b.object

    np[] = 0
    (ti === nothing || isNil(ti.blocks) || emptyChain(ti.blocks)) && return nothing
    n = valInt(getSizeChain(ti.blocks))
    saved = rlc_textpos[]

    local cl
    @for_cell cl ti.blocks begin
        a = TerminalBlock(cl.value).anchors
        marks = if a === nothing
            ntuple(_ -> (ANCHOR_NONE, 0), 4)
        else
            (
                (a.prompt_line, a.prompt_char), (a.input_line, a.input_char),
                (a.output_line, a.output_char), (a.end_line, a.end_char)
            )
        end

        for (line, chr) in marks
            push!(
                saved,
                line == ANCHOR_NONE ? rlc_textpos(-1, 0) : rlc_save_textpos(b, line, chr)
            )
        end
    end

    np[] = n
    return saved
end

# PORT: terminal.c rlc_restore_block_anchors
@pce function rlc_restore_block_anchors(
    b::RlcData, saved::Union{Nothing, Vector{rlc_textpos}}, n::Int
)::Nothing
    ti = b.object
    i = 0

    saved === nothing && return nothing
    if ti !== nothing && notNil(ti.blocks)
        local cl
        @for_cell cl ti.blocks begin
            a = TerminalBlock(cl.value).anchors

            div(i, 4) >= n && break
            if a !== nothing
                a.prompt_line, a.prompt_char = rlc_restore_textpos(
                    b, saved[i + 1], a.prompt_line, a.prompt_char
                )
                a.input_line, a.input_char = rlc_restore_textpos(
                    b, saved[i + 2], a.input_line, a.input_char
                )
                a.output_line, a.output_char = rlc_restore_textpos(
                    b, saved[i + 3], a.output_line, a.output_char
                )
                a.end_line, a.end_char = rlc_restore_textpos(
                    b, saved[i + 4], a.end_line, a.end_char
                )
            end
            i += 4
        end
    end

    rlc_restamp_folds(b)
end

# PORT: terminal.c rlc_resize
@pce function rlc_resize(b::RlcData, w::Int, h::Int)::Nothing
    b.width == w && b.window_size == h && return nothing # no real change
    rlc_attach_view(b)                 # the client redraws its screen

    @DEBUG NAME_term Cprintf("Resizing %dx%d --> %dx%d\n", b.width, b.window_size, w, h)

    # An alternate screen is up over lines we are about to rewrap. Give the normal screen back first, so that it is rewrapped with
    # the rest of the buffer and the blocks that name it follow their text, and take it again at the new size below. The saved
    # copies cannot be rewrapped where they are; the application redraws what it had on the screen when it sees the SIGWINCH this
    # sends it.
    alt = rlc_alt_screen(b)
    if alt
        rlc_erase_display(b)
        rlc_restore_screen(b)
    end

    is = b.isearch
    caret = rlc_save_textpos(b, b.caret_y, b.caret_x)
    sel_org = rlc_save_textpos(b, b.sel_org_line, b.sel_org_char)
    sel_start = rlc_save_textpos(b, b.sel_start_line, b.sel_start_char)
    sel_end = rlc_save_textpos(b, b.sel_end_line, b.sel_end_char)
    isearch = rlc_save_textpos(b, is.origin_line, is.origin_char)
    isbase = rlc_save_textpos(b, is.base_line, is.base_char)
    isheld_s = rlc_save_textpos(b, is.held_start_line, is.held_start_char)
    isheld_e = rlc_save_textpos(b, is.held_end_line, is.held_end_char)
    nblocks = Ref(0)
    blocks = rlc_save_block_anchors(b, nblocks)

    b.window_size = h
    b.width = w
    b.scroll_top = 0                   # the region does not survive a
    b.scroll_bottom = h - 1            # screen of a different size

    i = b.first
    while true
        tl = b.lines[i + 1]

        tl.text !== nothing && !tl.adjusted && rlc_adjust_line(b, i)

        @DEBUG NAME_term Cprintf(
            "%03d: sz=%d %s\n", i, tl.size, tl.softreturn ? "(soft)" : ""
        )
        if tl.size > w
            @DEBUG NAME_term Cprintf("  Truncate\n")
            if !tl.softreturn && i == b.first && PrevLine(b, i) == b.last
                # The oldest line must be wrapped, but the ring is full: the only line rlc_shift_lines_down() can give up is this
                # one, and it would throw away the very text we are rewrapping. The line the wrap needs is the line we do not
                # have, so the head of the line scrolls off, leaving what its last wrapped line would hold.
                @DEBUG NAME_term Cprintf("    drop head of oldest line\n")
                rlc_drop_line_head(b, i, tl.size - w)
            elseif !tl.softreturn      # hard --> soft
                @DEBUG NAME_term begin
                    Cprintf("    hard -> soft\n")
                    Dprint_lines(b, i, i)
                end
                rlc_shift_lines_down(b, i)
                @DEBUG NAME_term Cprintf("b->first = %d, b->last = %d\n", b.first, b.last)
                p = PrevLine(b, i)
                pl = b.lines[p + 1]    # this is the moved line
                moved = pl.size - w
                tl.text = (pl.text::Vector{text_char_terminal})[(w + 1):(w + moved)]
                @DEBUG NAME_term Cprintf(
                    "Copied %d chars from line %d to %d\n", moved, p, i
                )
                tl.size = moved
                tl.adjusted = true
                tl.softreturn = false
                pl.softreturn = true
                resize!(pl.text, w)
                pl.size = w
                pl.adjusted = true
                i = p
                update_links(pl, tl, moved)
            else                       # put in next line
                move = tl.size - w

                @DEBUG NAME_term Cprintf("    soft\n")
                i == b.last && rlc_add_line(b)
                nl = b.lines[NextLine(b, i) + 1]
                nl.text = vcat(
                    (tl.text::Vector{text_char_terminal})[(w + 1):(w + move)],
                    line_cells(nl)
                )
                nl.size += move
                tl.size = w
                move_link_positions(nl, move)
                move_links_soft(b, tl, nl)
            end
        elseif tl.text !== nothing && tl.softreturn && tl.size < w
            @DEBUG NAME_term Cprintf("  Merge\n")
            i == b.last && rlc_add_line(b)
            nl = b.lines[NextLine(b, i) + 1]

            joined = vcat(line_cells(tl), line_cells(nl))
            nl.text = isempty(joined) ? nothing : joined # C: realloc() to no bytes answers NULL
            move_link_positions(nl, tl.size)
            move_links(b, tl, nl)

            nl.size += tl.size
            nl.adjusted = true
            rlc_check_links(nl)

            rlc_shift_lines_up(b, i)
        end

        i == b.last && break
        i = NextLine(b, i)
    end

    i = NextLine(b, i)
    while i != b.first
        rlc_free_line(b, i)
        i = NextLine(b, i)
    end

    if rlc_count_lines(b, b.first, b.last) < h
        b.window_start = b.first
    else
        b.window_start = rlc_add_lines(b, b.last, -(h - 1))
    end

    # Follow the text: the caret and the selection were indices into the ring we just rebuilt.
    b.caret_y, b.caret_x = rlc_restore_textpos(b, caret, b.caret_y, b.caret_x)
    b.sel_org_line, b.sel_org_char = rlc_restore_textpos(
        b, sel_org, b.sel_org_line, b.sel_org_char
    )
    b.sel_start_line, b.sel_start_char = rlc_restore_textpos(
        b, sel_start, b.sel_start_line, b.sel_start_char
    )
    b.sel_end_line, b.sel_end_char = rlc_restore_textpos(
        b, sel_end, b.sel_end_line, b.sel_end_char
    )
    is.origin_line, is.origin_char = rlc_restore_textpos(
        b, isearch, is.origin_line, is.origin_char
    )
    is.base_line, is.base_char = rlc_restore_textpos(b, isbase, is.base_line, is.base_char)
    is.held_start_line, is.held_start_char = rlc_restore_textpos(
        b, isheld_s, is.held_start_line, is.held_start_char
    )
    is.held_end_line, is.held_end_char = rlc_restore_textpos(
        b, isheld_e, is.held_end_line, is.held_end_char
    )
    rlc_restore_block_anchors(b, blocks, nblocks[])
    b.window_start = rlc_last_window_start(b) # in rows: the folds are back on the lines

    # Clamp caret_x: typing at 80 cols can leave caret_x up to 80 in the pending-wrap position; after shrinking to 25 cols the cap
    # is 3*25+1 = 76 and rlc_check_assertions would fail.
    b.caret_x > LINE_CELL_CAPACITY(b) - 1 && (b.caret_x = LINE_CELL_CAPACITY(b) - 1)

    if alt                             # the application gets its screen
        rlc_save_screen(b)             # back at the new size
        rlc_erase_display(b)
    end

    b.changed |= CHG_CARET | CHG_CHANGED | CHG_CLEAR

    rlc_check_assertions(b)
end

"The cells of a line that hold its text, a copy: what C moves with memmove() when it joins two lines."
function line_cells(tl::RlcTextLine)::Vector{text_char_terminal}
    text = tl.text
    return text === nothing ? text_char_terminal[] : text[1:(tl.size)]
end

# ── LINES: INITIALISE, FREE, ADJUST, ADD ────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_reinit_line
@pce function rlc_reinit_line(b::RlcData, line::Int)::Nothing
    tl = b.lines[line + 1]
    copy_text_line!(tl, rlc_text_line())
    tl.line_no = line
    tl.adjusted = true
end

# PORT: terminal.c rlc_free_link
@pce function rlc_free_link(b::RlcData, hr::href)::Nothing
    b.armed_href === hr && (b.armed_href = nothing)
end

# PORT: terminal.c rlc_free_links
@pce function rlc_free_links(b::RlcData, links::Union{Nothing, href})::Nothing
    while links !== nothing
        next = links.next
        rlc_free_link(b, links)
        links = next
    end
end

# PORT: terminal.c rlc_copy_links
@pce function rlc_copy_links(links::Union{Nothing, href})::Union{Nothing, href}
    copy_::Union{Nothing, href} = nothing
    tail::Union{Nothing, href} = nothing

    while links !== nothing
        new = href(copy(links.link), links.start, links.length, links.autolink, nothing)
        if tail === nothing
            copy_ = new
        else
            tail.next = new
        end
        tail = new
        links = links.next
    end

    return copy_
end

# PORT: terminal.c rlc_free_line
"""
Let go of a line. This resets it also if it has no text: a line an insert (IL) or a scroll opened has none, but an erase with a
background colour (see rlc_erase_line()) records that on it, and a line that kept it painted the next text written in its slot over
that background.
"""
@pce function rlc_free_line(b::RlcData, line::Int)::Nothing
    links = b.lines[line + 1].links

    rlc_reinit_line(b, line)
    links !== nothing && rlc_free_links(b, links)
end

# PORT: terminal.c rlc_adjust_line
@pce function rlc_adjust_line(b::RlcData, line::Int)::Nothing
    tl = b.lines[line + 1]
    text = tl.text

    if text !== nothing && !tl.adjusted
        resize!(text, tl.size == 0 ? 1 : tl.size)
        tl.adjusted = true
    end
end

"The memory of zeros C makes for the text of a line, `rlc_malloc()` and `memset()`: LINE_CELL_CAPACITY() cells."
cleared_cells(b::RlcData)::Vector{text_char_terminal} =
    fill(text_char_terminal(0, text_flags(0x00000000)), LINE_CELL_CAPACITY(b))

# PORT: terminal.c rlc_unadjust_line
@pce function rlc_unadjust_line(b::RlcData, line::Int)::Nothing
    tl = b.lines[line + 1]
    text = tl.text

    if text !== nothing
        if tl.adjusted
            resize!(text, LINE_CELL_CAPACITY(b))
            tl.adjusted = false
        end
    else
        tl.text = cleared_cells(b)
        tl.adjusted = false
        tl.size = 0
    end
end

# PORT: terminal.c rlc_open_line
@pce function rlc_open_line(b::RlcData)::Nothing
    i = b.last

    i == b.sel_start_line && rlc_set_selection(b, 0, 0, 0, 0) # clear the selection
    if i == b.first
        rlc_expire_blocks(b, b.first)  # the marks on it say nothing now
        rlc_free_line(b, b.first)
        b.first = NextLine(b, b.first)
        # the view loses its top line
        b.in_output && b.detached && b.view_start == i && (b.view_start = b.first)
    end

    tl = b.lines[i + 1]
    tl.text = cleared_cells(b)
    tl.adjusted = false
    tl.size = 0
    tl.softreturn = false
    tl.eol_erased = false
    tl.folded = false
    tl.fold_head = false
    tl.line_no = i
end

# PORT: terminal.c rlc_add_line
@pce function rlc_add_line(b::RlcData)::Nothing
    b.last = NextLine(b, b.last)
    rlc_open_line(b)
end

# ── CALCULATIONS ────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_count_lines
@pce function rlc_count_lines(b::RlcData, from::Int, to::Int)::Int
    to >= from && return to - from

    return to + b.height - from
end

# PORT: terminal.c rlc_add_lines
@pce function rlc_add_lines(b::RlcData, here::Int, add::Int)::Int
    here += add
    while here < 0
        here += b.height
    end
    while here >= b.height
        here -= b.height
    end

    return here
end

# ── THE FOLDED VIEW ─────────────────────────────────────────────────────────────────────────────────────

# The ring arithmetic above counts every line there is. What the window shows is not every line: a closed fold hides the output of a
# command, and the rows below it move up. Where a row of the window is meant, the three below take the place of NextLine(),
# rlc_count_lines() and rlc_add_lines(); where the text itself is meant -- the selection, the search, <-contents -- the plain ones
# stay, because a fold hides text from the eye and not from the buffer.
#
# b->folds counts the closed folds, so a terminal that has none (which is every terminal until someone folds something) pays a single
# test.

# PORT: terminal.c rlc_folded
@pce function rlc_folded(b::RlcData, line::Int)::Bool
    return b.folds != 0 && b.lines[line + 1].folded
end

# PORT: terminal.c rlc_view_next
"""
The visible line after `line`, skipping what a closed fold hides. Never walks past b->last, which is always visible.
"""
@pce function rlc_view_next(b::RlcData, line::Int)::Int
    while true
        line == b.last && return line
        line = NextLine(b, line)
        rlc_folded(b, line) || break
    end

    return line
end

# PORT: terminal.c rlc_view_count
"Rows between `from` and `to`, i.e. rlc_count_lines() over the lines the window would show."
@pce function rlc_view_count(b::RlcData, from::Int, to::Int)::Int
    steps = rlc_count_lines(b, from, to)

    b.folds == 0 && return steps

    n = 0
    l = from
    for _ in 1:steps
        l = NextLine(b, l)
        rlc_folded(b, l) || (n += 1)
    end

    return n
end

# PORT: terminal.c rlc_view_add
"""
`add` visible lines on from `here`. A negative `add` walks back. Clamps at the ends of the buffer rather than wrapping round them, as
the window cannot show what is not there.
"""
@pce function rlc_view_add(b::RlcData, here::Int, add::Int)::Int
    while add > 0 && here != b.last
        here = rlc_view_next(b, here)
        add -= 1
    end

    while add < 0 && here != b.first
        while true
            here = PrevLine(b, here)
            here != b.first && rlc_folded(b, here) || break
        end
        add += 1
    end

    return here
end

# PORT: terminal.c rlc_view_line_at_row
"""
The line shown on row `row` of the window. Past the last line there is nothing to show, and the ring slots beyond it are what <-row
and <-cell_style report as the blank rest of the window; rlc_view_add() stops at b->last, so those rows are counted out from there.
"""
@pce function rlc_view_line_at_row(b::RlcData, row::Int)::Int
    last = rlc_view_count(b, b.window_start, b.last)

    row <= last && return rlc_view_add(b, b.window_start, row)

    return rlc_add_lines(b, b.last, row - last)
end

# PORT: terminal.c rlc_fold_lines
"""
The lines a fold covers: `headp` is the logical line the command is on -- the one showing `?- foo.` -- and [`fromp`,`top`] is what
folding hides, which is the output and not the command that produced it. The output starts where `C` landed, at the start of the line
below the command, unless the client wrote it without a newline of its own, in which case that line carries both and stays. It ends
where `D` landed, which is the line the next prompt goes on.

Fails for a block that has nothing to hide: one still running, one that printed nothing, one whose lines have scrolled away.
"""
@pce function rlc_fold_lines(
    b::RlcData, tb::TerminalBlock, headp::Ref{Int}, fromp::Ref{Int}, top::Ref{Int}
)::Bool
    slp, scp, elp, ecp, hp = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)

    if isOn(tb.running) ||
        !block_range(tb, NAME_all, hp, scp, elp, ecp) ||
        !block_range(tb, NAME_output, slp, scp, elp, ecp)
        return false
    end

    head = rlc_logical_start(b, hp[])
    from = scp[] == 0 ? slp[] : NextLine(b, slp[])
    to = ecp[] == 0 ? PrevLine(b, elp[]) : elp[]

    if from == b.last || from == head ||
        rlc_count_lines(b, b.first, from) > rlc_count_lines(b, b.first, to)
        return false                   # it printed nothing to hide
    end

    headp[] = head
    fromp[] = from
    top[] = to

    return true
end

# PORT: terminal.c rlc_unfold_line
"""
Open the fold that hides `line`, if one does. A search whose hit is inside a fold, or a ->scroll_to that lands in one, means to be
shown what it found rather than the fold that covers it.
"""
@pce function rlc_unfold_line(b::RlcData, line::Int)::Bool
    ti = b.object

    (b.folds == 0 || ti === nothing || isNil(ti.blocks) || !rlc_folded(b, line)) &&
        return false

    local cl
    @for_cell cl ti.blocks begin
        tb = TerminalBlock(cl.value)
        head, from, to = Ref(0), Ref(0), Ref(0)

        if isOn(tb.folded) && rlc_fold_lines(b, tb, head, from, to) &&
            rlc_between(b, from[], to[], line)
            return sendPCE(tb, NAME_unfold)
        end
    end

    return false
end

# PORT: terminal.c rlc_fold_head_block
"""
The block whose marker belongs on `line`. Only asked about a line the stamp says is a fold head, so the walk over the blocks is paid
for once per marker rather than once per row.
"""
@pce function rlc_fold_head_block(b::RlcData, line::Int)::Union{Nothing, TerminalBlock}
    ti = b.object

    (ti === nothing || isNil(ti.blocks)) && return nothing

    local cl
    @for_cell cl ti.blocks begin
        tb = TerminalBlock(cl.value)
        head, from, to = Ref(0), Ref(0), Ref(0)

        rlc_fold_lines(b, tb, head, from, to) && head[] == line && return tb
    end

    return nothing
end

# PORT: terminal.c rlc_restamp_folds
"""
Write the fold bits of every line from what the blocks say. They are a cache the paint loop can afford to ask; this is the only thing
that writes them, so anything that moves lines about calls it afterwards rather than trying to keep them up to date.
"""
@pce function rlc_restamp_folds(b::RlcData)::Nothing
    ti = b.object
    folds = 0

    for tl in b.lines
        (tl.folded || tl.fold_head) && (tl.changed = true) # it may not be marked now
        tl.folded = false
        tl.fold_head = false
    end

    # Nothing is folded while the alternate screen is up. The window is the application's, and the lines under it are the normal
    # screen's: an anchor that names one of them says where a fold goes there and not here. The lines the application writes reach
    # those slots as it fills the window, and stamping its own rows as hidden took them off the screen under it, which is `less` on
    # a session with folds coming up scrambled. The blocks keep <-folded, so rlc_restore_screen() closes the folds again over the
    # lines it gives back.
    if ti === nothing || isNil(ti.blocks) || rlc_alt_screen(b)
        b.folds = 0
        return nothing
    end

    local cl
    @for_cell cl ti.blocks begin
        tb = TerminalBlock(cl.value)
        headp, from, to = Ref(0), Ref(0), Ref(0)
        hidden = 0

        rlc_fold_lines(b, tb, headp, from, to) || continue

        head = headp[]
        b.lines[head + 1].fold_head = true # it can be folded, so it is
        b.lines[head + 1].changed = true # marked whether it is or not
        isOn(tb.folded) || continue

        l = from[]
        while true
            (l == head || l == b.last) && break # never the caret's own line
            b.lines[l + 1].folded = true
            b.lines[l + 1].changed = true
            hidden += 1
            l == to[] && break
            l = NextLine(b, l)
        end

        if hidden > 0
            tb.anchors.hidden_lines = hidden
            folds += 1
        else
            @assign tb folded OFF
        end
    end

    b.folds = folds

    # The window must start on a line it can show, and so must the screen the view was scrolled away from.
    while rlc_folded(b, b.window_start) && b.window_start != b.first
        b.window_start = PrevLine(b, b.window_start)
    end
    while b.detached && rlc_folded(b, b.screen_start) && b.screen_start != b.first
        b.screen_start = PrevLine(b, b.screen_start)
    end
end

# PORT: terminal.c rlc_last_window_start
"""
The line the window may start on at the furthest it can be scrolled: the one that puts the end of the buffer on the bottom row. There
is nothing under the last line to show, so scrolling past this only walks the text off the top and ends with an empty window.
"""
@pce function rlc_last_window_start(b::RlcData)::Int
    if rlc_view_count(b, b.first, b.last) < b.window_size
        start = b.first                # it all fits
    else
        start = rlc_view_add(b, b.last, -(b.window_size - 1))
    end

    while rlc_folded(b, start) && start != b.first
        start = PrevLine(b, start)
    end

    return start
end

# PORT: terminal.c rlc_scroll_past_end
"""
True if the user may scroll past rlc_last_window_start(), up to the window starting at the last line. See ->scroll_past_end.
"""
@pce function rlc_scroll_past_end(b::RlcData)::Bool
    return !rlc_alt_screen(b) && getPCE(b.object, NAME_scrollPastEnd) == ON
end

# PORT: terminal.c rlc_max_window_start
"""
The furthest the user may scroll: rlc_last_window_start() or, with ->scroll_past_end, the last line at the top of the window.
"""
@pce function rlc_max_window_start(b::RlcData)::Int
    if rlc_scroll_past_end(b)
        start = b.last

        while rlc_folded(b, start) && start != b.first
            start = PrevLine(b, start)
        end

        return start
    end

    return rlc_last_window_start(b)
end

# PORT: terminal.c rlc_clamp_window_start
"""
Do not scroll further than that. Fewer lines than the window holds are all of them, so `here` is only ever pulled back.
"""
@pce function rlc_clamp_window_start(b::RlcData, here::Int)::Int
    last = rlc_max_window_start(b)

    rlc_view_count(b, b.first, here) > rlc_view_count(b, b.first, last) && return last

    return here
end

# ── THE HEIGHT OF THE RING ──────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c rlc_remap_line
@pce function rlc_remap_line(b::RlcData, line::Int, drop::Int)::Int
    (line < 0 || line >= b.height || !rlc_between(b, b.first, b.last, line)) &&
        return LINE_DROPPED

    n = rlc_count_lines(b, b.first, line) - drop
    return n >= 0 ? n : LINE_DROPPED
end

# PORT: terminal.c rlc_remap_kept
@pce function rlc_remap_kept(b::RlcData, line::Int, drop::Int)::Int
    n = rlc_remap_line(b, line, drop)

    return n == LINE_DROPPED ? 0 : n   # the oldest line we keep
end

# PORT: terminal.c rlc_set_height
"""
Change the number of lines the ring holds: ->save_lines. The text keeps its width, so nothing is rewrapped: the newest lines move to
the start of a new ring in the order they had, and those that no longer fit scroll off, as the oldest lines do when output pushes them
out (see rlc_open_line()). Everything that names a line of the ring is moved with it. The ring holds at least the window and one line
more, so the window, and with it an alternate screen that is up, survives.
"""
@pce function rlc_set_height(b::RlcData, h::Int)::Nothing
    ti = b.object
    count = rlc_count_lines(b, b.first, b.last) + 1

    h < b.window_size + 1 && (h = b.window_size + 1)
    h == b.height && return nothing
    rlc_attach_view(b)

    keep = count < h ? count : h
    drop = count - keep
    lines = [rlc_text_line(; adjusted=true, line_no=i) for i in 0:(h - 1)]

    at_end = b.window_start == rlc_last_window_start(b)
    l = b.first
    for _ in 1:drop
        rlc_expire_blocks(b, l)        # oldest first, as it wants
        l = NextLine(b, l)
    end

    if rlc_remap_line(b, b.sel_start_line, drop) == LINE_DROPPED ||
        rlc_remap_line(b, b.sel_end_line, drop) == LINE_DROPPED
        b.sel_org_line = b.sel_start_line = b.sel_end_line = b.first
        b.sel_org_char = b.sel_start_char = b.sel_end_char = 0
        b.sel_anchored = false         # SYNC 11.0.4: 7878165cc
    end
    b.sel_org_line = rlc_remap_kept(b, b.sel_org_line, drop)
    b.sel_start_line = rlc_remap_kept(b, b.sel_start_line, drop)
    b.sel_end_line = rlc_remap_kept(b, b.sel_end_line, drop)
    b.caret_y = rlc_remap_kept(b, b.caret_y, drop)
    b.window_start = rlc_remap_kept(b, b.window_start, drop)
    b.input_line = rlc_remap_line(b, b.input_line, drop)
    is = b.isearch
    is.origin_line = rlc_remap_kept(b, is.origin_line, drop)
    is.base_line = rlc_remap_kept(b, is.base_line, drop)
    is.window_start = rlc_remap_kept(b, is.window_start, drop)
    is.held_start_line = rlc_remap_kept(b, is.held_start_line, drop)
    is.held_end_line = rlc_remap_kept(b, is.held_end_line, drop)
    b.caret_asked.valid = false        # only during a mouse gesture

    if ti !== nothing && notNil(ti.blocks)
        local cl
        @for_cell cl ti.blocks begin
            a = TerminalBlock(cl.value).anchors

            if a !== nothing
                a.prompt_line = rlc_remap_line(b, a.prompt_line, drop)
                a.input_line = rlc_remap_line(b, a.input_line, drop)
                a.output_line = rlc_remap_line(b, a.output_line, drop)
                a.end_line = rlc_remap_line(b, a.end_line, drop)
            end
        end
    end

    l = b.first                        # move the lines
    for i in 0:(count - 1)
        if i < drop
            rlc_free_line(b, l)
        else
            copy_text_line!(lines[i - drop + 1], b.lines[l + 1])
            lines[i - drop + 1].line_no = i - drop
            copy_text_line!(b.lines[l + 1], rlc_text_line())
        end
        l = NextLine(b, l)
    end
    for i in 0:(b.height - 1)          # the slots outside the ring
        rlc_free_line(b, i)
    end

    b.lines = lines
    b.height = h
    b.first = 0
    b.last = keep - 1
    b.window_start =
        at_end ? rlc_last_window_start(b) :
        rlc_clamp_window_start(b, b.window_start)
    b.changed |= CHG_CARET | CHG_CHANGED | CHG_CLEAR

    rlc_check_assertions(b)
end

# PORT: terminal.c rlc_keep_end_in_view
"""
Keep the end of the buffer on the bottom row. Closing a fold takes rows out of the window and everything under it moves up, so a
window that was showing that end has to go on showing it, or the last line walks off the bottom and leaves the blank rest of the buffer
behind it; opening one is the same the other way about.

`at_end` says whether the window was showing the end, and has to be asked before the fold bits are rewritten. Only a change the user
made to the folds wants this: erasing the display or dropping blocks rewrites the bits too, and there the window is the caller's own
to place.
"""
@pce function rlc_keep_end_in_view(b::RlcData, at_end::Bool)::Nothing
    at_end && (b.window_start = rlc_last_window_start(b))
end

# ── THE VIEW AND THE SCREEN ─────────────────────────────────────────────────────────────────────────────

# The window shows the screen of the client -- the rows it addresses with cursor motion -- unless the user scrolled the view away from
# it. Then b->detached is true and b->screen_start is where the screen starts. Output always goes to the screen: while it is
# processed, b->window_start is the screen and b->view_start holds the view, which rlc_end_output() puts back. Without this, a client
# that positions the cursor wrote into the scroll back the user was reading, and erasing the display dropped the lines below the view.
#
# ->scroll_on_output says whether output brings a view the user scrolled back to the screen. Scrolling back to the bottom or sending
# input to the client does so anyway.

# SYNC: 11.1.0 xpce c2c2ecaa2
# PORT: terminal.c rlc_view_pos
"Rows from the start of the buffer to `line`, to compare positions"
@pce function rlc_view_pos(b::RlcData, line::Int)::Int
    return rlc_view_count(b, b.first, line)
end

# SYNC: 11.1.0 xpce c2c2ecaa2
# PORT: terminal.c rlc_attach_view
@pce function rlc_attach_view(b::RlcData)::Nothing
    if b.detached
        b.detached = false
        b.window_start = b.screen_start
        b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
    end
end

# SYNC: 11.1.0 xpce c2c2ecaa2
# PORT: terminal.c rlc_set_view
"""
The user moves the view to `start`. Moving it onto the screen, or as far down as it goes, attaches it to the screen again.
"""
@pce function rlc_set_view(b::RlcData, start::Int)::Nothing
    b.detached || (b.screen_start = b.window_start)
    b.window_start = start
    b.detached = true

    view_ = rlc_view_pos(b, start)
    screen = rlc_view_pos(b, b.screen_start)
    if view_ == screen || (view_ < screen && start == rlc_max_window_start(b))
        rlc_attach_view(b)
    end
end

# SYNC: 11.1.0 xpce c2c2ecaa2
# PORT: terminal.c rlc_input_to_screen
"""
Input for the client brings a view the user scrolled back to the screen, where the client echoes it. A view past the end of the screen
(->scroll_past_end) already shows where the input goes.
"""
@pce function rlc_input_to_screen(b::RlcData)::Nothing
    if b.detached && !b.in_output &&
        rlc_view_pos(b, b.window_start) < rlc_view_pos(b, b.screen_start)
        rlc_attach_view(b)
        rlc_request_redraw(b)
        rlc_update_scrollbar(b)
    end
end

# SYNC: 11.1.0 xpce c2c2ecaa2
# PORT: terminal.c rlc_begin_output
@pce function rlc_begin_output(b::RlcData)::Nothing
    b.in_output && return nothing
    b.in_output = true

    if rlc_isearching(b) && !b.detached
        b.screen_start = b.window_start # the user is driving the view
        b.detached = true
    end
    if b.detached
        ti::TerminalImage = b.object

        if ti.scroll_on_output == ON && !rlc_isearching(b)
            rlc_attach_view(b)
        else
            b.view_start = b.window_start
            b.window_start = b.screen_start
        end
    end
end

# SYNC: 11.1.0 xpce c2c2ecaa2
# PORT: terminal.c rlc_end_output
"""
Put back the view the user was looking at. It goes if the output took it away: a full screen application started, or its lines dropped
out of the scroll back. A view past the end of the screen stays as long as it shows the caret. Returns true if the window must be
painted again.
"""
@pce function rlc_end_output(b::RlcData)::Bool
    b.in_output || return false
    b.in_output = false
    b.detached || return false

    view_ = b.view_start

    b.screen_start = b.window_start
    if rlc_alt_screen(b) || !rlc_between(b, b.first, b.last, view_)
        b.detached = false
    else
        vpos = rlc_view_pos(b, view_)
        spos = rlc_view_pos(b, b.screen_start)

        if vpos < spos
            b.window_start = rlc_clamp_window_start(b, view_)
            b.detached = b.window_start != b.screen_start
        elseif vpos > spos && rlc_view_count(b, view_, b.caret_y) < b.window_size
            b.window_start = view_
        else
            b.detached = false
        end
    end

    b.changed |= CHG_CARET | CHG_CLEAR | CHG_CHANGED
    return true
end
