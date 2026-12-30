# UPSTREAM: swipl-devel packages/xpce/src/gra/text.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: text.c Wrapped
@inline Wrapped(t::TextObj)::Bool = t.wrap == NAME_wrap || t.wrap == NAME_wrapFixedWidth
# PORT: text.c Before as Before_text
"C swaps two `Int` variables; here the two in order: `x, y = Before_text(x, y)`."
@inline Before_text(x::PceInt, y::PceInt) = valInt(x) > valInt(y) ? (y, x) : (x, y)
# PORT: text.c Before_i as Before_i_text
@inline Before_i_text(x::Int, y::Int) = x > y ? (y, x) : (x, y)
# PORT: text.c MakeSel
@inline MakeSel(f::PceInt, t::PceInt)::PceInt =
    toInt(((valInt(t) & 0xffff) << 16) | (valInt(f) & 0xffff))
# PORT: text.c GetSel
"`from, to = GetSel(s)`."
@inline GetSel(s::PceInt)::Tuple{Int, Int} =
    ((valInt(s) & 0xffff), ((valInt(s) >> 16) & 0xffff))

# The C library's character classes (<ctype.h>, <wctype.h>).
isspace_text(c::Integer)::Bool = (@ccall isspace((c % Int32)::Cint)::Cint) != 0
iswspace_text(c::Integer)::Bool = (@ccall iswspace((c % UInt32)::Cuint)::Cint) != 0
# DIVERGES: C has isalnum() for every character; here the characters above 0xff ask iswalnum(), as isalnum() has no table for
# them.
function isalnum_text(c::Integer)::Bool
    c <= 0xff && return (@ccall isalnum((c % Int32)::Cint)::Cint) != 0
    return (@ccall iswalnum((c % UInt32)::Cuint)::Cint) != 0
end

"`str_fetch(s, n)` where `n` may be the length: C reads the NUL that ends the text."
fetch_text(s::PceString, n::Int)::uchar_t = n < s.s_size ? str_fetch(s, n) : uchar_t(0)

# ── style ─────────────────────────────────────────────────────────────────────────────

# PORT: text.c text_style
"""
    text_style(t)

A text may have a <-style. The attributes the style defines take precedence over those of the text, and changing them through
the text changes the style. Style objects are shared and do not tell the texts using them that they changed: whoever changes a
style directly must ->redraw the text.
"""
@inline function text_style(t::TextObj)::Union{Nothing, Style}
    return notNil(t.style) ? Style(t.style) : nothing
end

# PORT: text.c text_attributes
@pce function text_attributes(t::TextObj)::Int
    s = text_style(t)

    return s !== nothing ? s.attributes : 0
end

# PORT: text.c text_font
"The font: the style's font if it has one, else our font, in the bold or italic variant if the style asks for it."
@pce function text_font(t::TextObj)::FontObj
    s = text_style(t)

    if s === nothing
        return t.font
    end

    f = notDefault(s.font) ? s.font : t.font
    if isDefault(f) || s.attributes & (TXT_BOLDEN | TXT_ITALIC) == 0
        return f
    end

    style = s.attributes & TXT_ITALIC != 0 ? NAME_italic : f.style
    weight = s.attributes & TXT_BOLDEN != 0 ? NAME_bold : f.weight
    v = newObject(GD.ClassFont, f.family, style, f.points, weight)

    return v !== nothing ? v : f
end

# PORT: text.c text_background
@pce function text_background(t::TextObj)::PceAny
    s = text_style(t)

    if s !== nothing && instanceOfObject(s.background, GD.ClassColour)
        return s.background
    end

    return t.background
end

# PORT: text.c text_underline
"Underline and strikethrough are @on/@off, a colour or (from the style) a line texture name."
@pce function text_underline(t::TextObj)::PceAny
    s = text_style(t)

    if s !== nothing && notDefault(s.underline)
        return s.underline
    end

    return t.underline
end

# PORT: text.c text_strikethrough
@pce function text_strikethrough(t::TextObj)::PceAny
    s = text_style(t)

    if s !== nothing && notDefault(s.strikethrough)
        return s.strikethrough
    end

    return OFF
end

# ── create ────────────────────────────────────────────────────────────────────────────

# PORT: text.c initialiseText
@pce function initialiseText(
    t::TextObj, string::CharArray, format::Name, font::FontObj
)::status
    if isDefault(string)
        string = CtoCharArray("")
    end

    initialiseGraphical(t, ZERO, ZERO, ZERO, ZERO)

    if notDefault(format)
        @assign t format format
    end
    if notDefault(font)
        @assign t font font
    end
    @assign t underline OFF
    @assign t string string
    @assign t margin toInt(100)
    @assign t wrap NAME_extend
    @assign t position newObject(GD.ClassPoint)
    @assign t caret getSizeCharArray(string)
    @assign t show_caret OFF
    @assign t background NIL
    @assign t x_offset ZERO
    @assign t x_caret ZERO
    @assign t y_caret ZERO
    @assign t selection NIL
    @assign t style NIL

    return recomputeText(t, NAME_position)
end

# ── compute ───────────────────────────────────────────────────────────────────────────

# PORT: text.c computeText
@pce function computeText(t::TextObj)::status
    if notNil(t.request_compute)
        obtainClassVariablesObject(t)

        @CHANGING_GRAPHICAL t begin
            if t.request_compute == NAME_position
                initPositionText(t)
            elseif t.request_compute == NAME_area
                initAreaText(t)
            end
            changedEntireImageGraphical(t)
        end

        @assign t request_compute NIL
    end

    return SUCCEED
end

# PORT: text.c recomputeText
@pce function recomputeText(t::TextObj, what::Name)::status
    if notNil(t.selection)         # normalise the selection
        size = t.string.data.s_size

        from, to = GetSel(t.selection)
        if from > size || to > size
            if from > size
                from = size
            end
            if to > size
                to = size
            end

            @assign t selection MakeSel(toInt(from), toInt(to))
        end
    end

    if notNil(t.request_compute) && t.request_compute != what
        computeText(t)
    end

    return requestComputeGraphical(t, what)
end

# ── redraw ────────────────────────────────────────────────────────────────────────────

# PORT: text.c RedrawAreaText
@pce function RedrawAreaText(t::TextObj, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(t, rx, ry, rw, rh)
    x, y, w, h = rx[], ry[], rw[], rh[]

    repaintText(t, x, y, w, h)
    if t.pen != ZERO
        r_thickness(valNum(t.pen))
        r_dash(t.texture)
        r_box(x, y, w, h, 0, NIL)
    end

    return RedrawAreaGraphical(t, a)
end

"""
    format_run(out, o_text, in_, i_text, space, width, font)

The loop of str_format(), which C writes twice, for 8-bit and for wide text. `s`, `o` and `lb` are positions in the texts from
0 (C: pointers), `lb` is -1 for NULL.
"""
function format_run(
    out::PceString, o_text::Vector{C}, in_::PceString, i_text::Vector{C},
    space::F, width::Int, font::FontObj
)::Nothing where {C, F}
    at(i::Int) = i < in_.s_size ? i_text[in_.offset + i + 1] : zero(C)
    x = 0
    last_is_layout = true
    s = 0
    e = in_.s_size
    o = 0
    lb = -1                        # last-break

    while true
        ch = at(s)
        o_text[out.offset + o + 1] = ch
        o += 1

        if s == e
            n = o - 1

            isstrA(in_) && @pceassert n <= out.s_size
            out.s_size = n
            return nothing
        end

        if !last_is_layout && space(ch)
            lb = o - 1
        end
        last_is_layout = space(ch)

        if ch == UInt8('\n')
            x = 0
        else
            x = unsafe_trunc(Int, x + c_width(ch, font))
        end

        if x > width
            if lb >= 0
                o = lb
                s = lb

                while space(at(s + 1))
                    s += 1         # map (<sp>*)<sp> --> \1\n
                    o += 1
                end
                o_text[out.offset + o + 1] = C('\n')
                o += 1
                lb = -1
                x = 0
            end
        end
        s += 1
    end
end

# PORT: text.c str_format
@pce function str_format(
    out::PceString, in_::PceString, width::Int, font::FontObj
)::Nothing
    if isstrA(in_)                 # 8-bit string
        format_run(out, out.s_textA, in_, in_.s_textA, isspace_text, width, font)
    else                           # wide string
        format_run(out, out.s_textW, in_, in_.s_textW, iswspace_text, width, font)
    end
end

# PORT: text.c str_one_line
@pce function str_one_line(to::PceString, from::PceString)::Nothing
    for n in 0:(from.s_size - 1)
        c = str_fetch(from, n)

        if c == UInt8('\n')
            c = 0xb6               # Paragraph sign
        elseif c == UInt8('\t')
            c = 0xbb               # >>
        elseif c == UInt8('\r')
            c = 0xab               # <<
        end
        str_store(to, n, c)
    end

    to.s_size = from.s_size
end

# PORT: text.c repaintText
@pce function repaintText(t::TextObj, x::Int, y::Int, w::Int, h::Int)::status
    s = t.string.data
    b = valInt(t.border)
    sf, st = 0, 0
    style::PceAny = NIL

    bg = text_background(t)
    underline = text_underline(t)
    strike = text_strikethrough(t)
    attributes = text_attributes(t)
    old_colour::PceAny = nothing

    if notNil(bg)
        if isDefault(bg)
            r_clear(x, y, w, h)
        else
            r_fill(x, y, w, h, bg)
        end
    end

    if attributes & TXT_HIDDEN != 0
        return SUCCEED
    end
    if notNil(t.style) && notDefault(Style(t.style).colour)
        old_colour = r_colour(Style(t.style).colour)
    end
    if attributes & TXT_GREYED != 0    # as an inactive graphical
        grey = getClassVariableValueObject(t, NAME_inactiveColour)

        if grey !== nothing && notNil(grey)
            c = r_colour(grey)

            if old_colour === nothing
                old_colour = c
            end
        end
    end

    x += b
    y += b
    w -= 2 * b
    h -= 2 * b

    if t.wrap == NAME_clip
        d_clip(x, y, w, h)
    end

    if notNil(t.selection)
        sf, st = GetSel(t.selection)
        style = getClassVariableValueObject(t, NAME_selectionStyle)
    end

    if Wrapped(t)
        buf = LocalString(s.s_iswide, s.s_size + 1)

        @DEBUG NAME_text Cprintf(
            "RedrawAreaText(%s): \"%s\"\n", pp(t), isstrA(s) ? strName(t.string) : ""
        )
        str_format(buf, s, valInt(t.margin), text_font(t))
        if notNil(t.selection)
            str_selected_string(
                buf, text_font(t), sf, st, style,
                x + valInt(t.x_offset), y, w, h,
                t.format, NAME_top
            )
        else
            str_string_decorated(
                buf, text_font(t),
                x + valInt(t.x_offset), y, w, h,
                t.format, NAME_top, underline, strike
            )
        end
    else
        if t.wrap == NAME_clip
            buf = LocalString(s.s_iswide, s.s_size + 1)

            str_one_line(buf, s)
            if notNil(t.selection)
                str_selected_string(
                    buf, text_font(t), sf, st, style,
                    x + valInt(t.x_offset), y, w, h,
                    t.format, NAME_top
                )
            else
                str_string_decorated(
                    buf, text_font(t),
                    x + valInt(t.x_offset), y, w, h,
                    t.format, NAME_top, underline, strike
                )
            end
        else
            if notNil(t.selection)
                str_selected_string(
                    s, text_font(t), sf, st, style,
                    x + valInt(t.x_offset), y, w, h,
                    t.format, NAME_top
                )
            else
                str_string_decorated(
                    s, text_font(t),
                    x + valInt(t.x_offset), y, w, h,
                    t.format, NAME_top, underline, strike
                )
            end
        end
    end

    if t.wrap == NAME_clip
        d_clip_done()
    end
    if old_colour !== nothing
        r_colour(old_colour)
    end

    if t.show_caret != OFF && !(t.show_caret == ON && caret_blink_hidden(t))
        f = text_font(t)
        active = t.show_caret == ON
        caret_style = text_caret_style(f)
        ax, ay, aw, ah = Ref(0.0), Ref(0.0), Ref(0.0), Ref(0.0)

        text_caret_area(
            caret_style,
            valNum(t.x_caret) + x - b, valNum(t.y_caret) + y - b,
            valNum(getExFont(f)), valNum(getHeightFont(f)),
            valNum(getAscentFont(f)),
            ax, ay, aw, ah
        )
        draw_text_caret(
            caret_style, ax[], ay[], aw[], ah[], active, text_caret_colour(active)
        )
    end

    return SUCCEED
end

# To avoid texts moving on type actions a position is maintained. If the string changes the area is recomputed relative to this
# position argument. If the text gets a `change area' request it will recompute the position attribute to be used in subsequent
# string changes.
#
# initAreaText()      recomputes the area from the position after the string or font has been changed.
# initPositionText()  recomputes the position from the area after the area has been changed from outside.

# PORT: text.c initAreaText
@pce function initAreaText(t::TextObj)::status
    rtw, rh = Ref(0), Ref(0)
    pos = t.position
    s = t.string.data
    size = s.s_size
    b = valInt(t.border)

    if valInt(t.caret) < 0
        @assign t caret ZERO
    end
    if valInt(t.caret) > size
        @assign t caret toInt(size)
    end

    if Wrapped(t)
        buf = LocalString(s.s_iswide, s.s_size + MAX_WRAP_LINES)

        str_format(buf, s, valInt(t.margin), text_font(t))
        str_size(buf, text_font(t), rtw, rh)
        if t.wrap == NAME_wrapFixedWidth && rtw[] < valInt(t.margin)
            rtw[] = valInt(t.margin)
        end
    else
        if t.wrap == NAME_clip
            buf = LocalString(s.s_iswide, s.s_size + 1)

            str_one_line(buf, s)
            str_size(buf, text_font(t), rtw, rh)
        else
            str_size(s, text_font(t), rtw, rh)
        end
    end
    tw, h = rtw[], rh[]

    if t.wrap == NAME_clip
        w = valInt(t.area.w) - 2 * b
    else
        w = tw
    end

    if t.format == NAME_right
        x = valInt(pos.x) - w
        y = valInt(pos.y)
    elseif t.format == NAME_center
        x = valInt(pos.x) - div(w, 2)
        y = valInt(pos.y) - div(h, 2)
    else
        x = valInt(pos.x)
        y = valInt(pos.y)
    end

    x -= b
    y -= b
    w += 2 * b
    h += 2 * b

    @assign t.area x toInt(x)
    @assign t.area y toInt(y)
    @assign t.area w toInt(w)
    @assign t.area h toInt(h)

    return initOffsetText(t, tw)
end

# PORT: text.c initPositionText
@pce function initPositionText(t::TextObj)::status
    rtw, rh = Ref(0), Ref(0)
    pos = t.position
    s = t.string.data
    b = valInt(t.border)

    if Wrapped(t)
        buf = LocalString(s.s_iswide, s.s_size + MAX_WRAP_LINES)

        str_format(buf, s, valInt(t.margin), text_font(t))
        str_size(buf, text_font(t), rtw, rh)
        if t.wrap == NAME_wrapFixedWidth && rtw[] < valInt(t.margin)
            rtw[] = valInt(t.margin)
        end
    else
        if t.wrap == NAME_clip
            buf = LocalString(s.s_iswide, s.s_size + 1)

            str_one_line(buf, s)
            str_size(buf, text_font(t), rtw, rh)
        else
            str_size(s, text_font(t), rtw, rh)
        end
    end
    tw, h = rtw[], rh[]

    if t.wrap == NAME_clip
        w = valInt(t.area.w) - 2 * b
    else
        w = tw
    end

    if equalName(t.format, NAME_left)
        x = valInt(t.area.x)
        y = valInt(t.area.y) + b
    elseif equalName(t.format, NAME_right)
        x = valInt(t.area.x) + w
        y = valInt(t.area.y) + b
    else
        x = valInt(t.area.x) + div(w, 2)
        y = valInt(t.area.y) + div(h, 2)
    end

    x += b
    y += b                         # was missing?
    w += 2 * b
    h += 2 * b

    @assign pos x toInt(x)
    @assign pos y toInt(y)
    @assign t.area w toInt(w)
    @assign t.area h toInt(h)

    return initOffsetText(t, tw)
end

# PORT: text.c initOffsetText
@pce function initOffsetText(t::TextObj, tw::Int)::status
    rx, ry = Ref(0), Ref(0)

    if t.wrap != NAME_clip
        @assign t x_offset ZERO
        get_char_pos_text(t, DEFAULT, rx, ry)
        @assign t x_caret toInt(rx[])
        @assign t y_caret toInt(ry[])
    else
        w = valInt(t.area.w) - valInt(t.border)

        if tw <= w || t.caret == ZERO
            @assign t x_offset ZERO
        elseif t.caret == getSizeCharArray(t.string)
            @assign t x_offset toInt(w - tw)
        end

        xoff = valInt(t.x_offset)

        get_char_pos_text(t, DEFAULT, rx, ry)
        x, y = rx[], ry[]
        if x >= w
            shift = w - x
        elseif x < 0
            shift = -x
        else
            shift = 0
        end

        if shift != 0
            xoff += shift
            x += shift
            @assign t x_offset toInt(xoff)
        end
        @assign t x_caret toInt(x)
        @assign t y_caret toInt(y)
    end

    return SUCCEED
end

# PORT: text.c resizeText
@pce function resizeText(t::TextObj, xfactor::Num, yfactor::Num, origin::Point)::status
    rxf, ryf = Ref(0.0), Ref(0.0)
    rox = Ref(valInt(t.position.x))
    roy = Ref(valInt(t.position.y))

    init_resize_graphical(t, xfactor, yfactor, origin, rxf, ryf, rox, roy)
    xf, yf = Float32(rxf[]), Float32(ryf[])
    ox, oy = rox[], roy[]
    if xf == 1.0 && yf == 1.0
        return SUCCEED
    end

    nx = ox + rfloat(Float32(valInt(t.position.x) - ox) * xf)
    ny = oy + rfloat(Float32(valInt(t.position.y) - oy) * yf)
    @assign t.position x toInt(nx)
    @assign t.position y toInt(ny)

    return recomputeText(t, NAME_area)
end

# PORT: text.c getCharacterPositionText
"""
    getCharacterPositionText(t, chr)

Determine the position of a character in pixels. It returns the coordinate of the upper left corner of the character. By
default the position of the caret is returned.
"""
@pce function getCharacterPositionText(t::TextObj, chr::PceInt)::Union{Nothing, Point}
    x, y = Ref(0), Ref(0)

    get_char_pos_text(t, chr, x, y)

    return answerObject(GD.ClassPoint, toInt(x[]), toInt(y[]))
end

# PORT: text.c get_char_pos_helper
@pce function get_char_pos_helper(
    t::TextObj, s::PceString, caret::Int, cx::Ref{Int}, cy::Ref{Int}
)::Nothing
    b = valInt(t.border)
    ch = valInt(getHeightFont(text_font(t)))
    w = abs(valInt(t.area.w))

    if (sl = str_next_rindex(s, caret - 1, uchar_t('\n'))) < 0
        sl = 0
    else
        sl += 1
        cy[] += (str_lineno(s, sl) - 1) * ch
    end

    lw = unsafe_trunc(Int, str_advance(s, sl, caret, text_font(t)))
    w -= 2 * b

    if t.format == NAME_left
        cx[] = lw
    else
        if (el = str_next_index(s, caret, uchar_t('\n'))) < 0
            el = s.s_size
        end
        rw = unsafe_trunc(Int, str_width(s, caret, el, text_font(t)))

        if t.format == NAME_center
            cx[] = div(w, 2) - div(lw + rw, 2) + lw
        else                       # right
            cx[] = w - rw
        end
    end
end

# PORT: text.c get_char_pos_text
@pce function get_char_pos_text(
    t::TextObj, chr::PceInt, X::Ref{Int}, Y::Ref{Int}
)::status
    caret = isDefault(chr) ? valInt(t.caret) : valInt(chr)
    cx, cy = Ref(0), Ref(0)
    s = t.string.data
    b = valInt(t.border)

    # as in C, the text that is measured is `s'
    if t.wrap == NAME_clip
        buf = LocalString(s.s_iswide, s.s_size + 1)

        str_one_line(buf, s)
        get_char_pos_helper(t, s, caret, cx, cy)
    else
        buf = LocalString(
            s.s_iswide, Wrapped(t) ? s.s_size + MAX_WRAP_LINES : s.s_size + 1
        )

        str_format(buf, s, valInt(t.margin), text_font(t))
        get_char_pos_helper(t, s, caret, cx, cy)
    end

    X[] = cx[] + valInt(t.x_offset) + b
    Y[] = cy[] + b

    return SUCCEED
end

# PORT: text.c get_pointed_text
@pce function get_pointed_text(t::TextObj, x::Int, y::Int, round::Int)::PceInt
    s = t.string.data
    ch = valInt(getHeightFont(text_font(t)))
    b = valInt(t.border)
    caret = 0

    if s.s_size == 0
        return ZERO
    end
    line = div(y - b, ch)          # line for caret

    x -= b
    if Wrapped(t)
        n = s.s_size + 1
        buf = str_init(PceString(), s, isstrA(s) ? zeros(charA, n) : zeros(charW, n))
        str_format(buf, s, valInt(t.margin), text_font(t))
        s = buf
    end

    # Find the start of the line pointed at by pos.
    while line > 0
        line -= 1
        if (c2 = str_next_index(s, caret, uchar_t('\n'))) < 0
            break
        end
        caret = c2 + 1
    end
    if caret > s.s_size
        caret = s.s_size
    end
    if (el = str_next_index(s, caret, uchar_t('\n'))) < 0
        el = s.s_size
    end

    # caret = start of line, el = end of line
    if t.format == NAME_left
        w = 0
    else
        lw = unsafe_trunc(Int, str_width(s, caret, el, text_font(t)))

        if t.format == NAME_center
            w = div(valInt(t.area.w) - lw, 2) - b
        else
            w = valInt(t.area.w) - lw - 2 * b
        end
    end
    w += valInt(t.x_offset)

    # Map the click to a character index using the same Pango layout that renders the text, so proportional fonts and fallback
    # glyphs are hit-tested correctly.
    return toInt(str_x_to_index(s, caret, el, text_font(t), x - w, round))
end

# PORT: text.c getPointedText
@pce function getPointedText(t::TextObj, pos::Point, round::BoolObj)::PceInt
    x = valInt(pos.x)
    y = valInt(pos.y)

    return get_pointed_text(t, x, y, round != OFF)
end

# PORT: text.c getAscentText
@pce function getAscentText(t::TextObj)::Num
    a = valNum(t.border) + valNum(getAscentFont(text_font(t)))
    return toInt(unsafe_trunc(Int, a))
end

# ── attributes ────────────────────────────────────────────────────────────────────────

# PORT: text.c backgroundText
@pce function backgroundText(t::TextObj, bg::PceAny)::status
    s = text_style(t)

    if s !== nothing && notNil(bg) && notDefault(bg)
        sendPCE(s, NAME_background, bg)
        return changedEntireImageGraphical(t)
    end

    if t.background != bg
        @CHANGING_GRAPHICAL t begin
            @assign t background bg
            changedEntireImageGraphical(t)
        end
    end

    return SUCCEED
end

# PORT: text.c underlineText
@pce function underlineText(t::TextObj, underline::PceAny)::status
    s = text_style(t)

    if s !== nothing
        sendPCE(s, NAME_underline, underline)
        return changedEntireImageGraphical(t)
    end

    if t.underline != underline
        @CHANGING_GRAPHICAL t begin
            @assign t underline underline
            changedEntireImageGraphical(t)
        end
    end

    return SUCCEED
end

# PORT: text.c transparentText
@pce function transparentText(t::TextObj, val::BoolObj)::status
    bg = val == ON ? NIL : DEFAULT

    return backgroundText(t, bg)
end

# PORT: text.c getTransparentText
@pce function getTransparentText(t::TextObj)::BoolObj
    return isNil(t.background) ? ON : OFF
end

# PORT: text.c fontsChangedText
"The font changed in place: see `display_manager ->fonts_changed`. Recompute our area from the new metrics."
@pce function fontsChangedText(t::TextObj)::status
    return recomputeText(t, NAME_area)
end

# PORT: text.c fontText
@pce function fontText(t::TextObj, font::FontObj)::status
    s = text_style(t)

    if s !== nothing
        sendPCE(s, NAME_font, font)
        return recomputeText(t, NAME_area)
    end

    if t.font != font
        @assign t font font
        recomputeText(t, NAME_area)
    end
    return SUCCEED
end

# PORT: text.c colourText
@pce function colourText(t::TextObj, colour::PceAny)::status
    s = text_style(t)

    if s !== nothing && notDefault(colour)
        sendPCE(s, NAME_colour, colour)
        return changedEntireImageGraphical(t)
    end

    return colourGraphical(t, colour)
end

# PORT: text.c styleText
@pce function styleText(t::TextObj, style::PceAny)::status
    if t.style != style
        @assign t style style
        recomputeText(t, NAME_area)
        changedEntireImageGraphical(t)
    end

    return SUCCEED
end

# PORT: text.c styleChangedText
"Re-read the style after it was changed without telling us."
@pce function styleChangedText(t::TextObj)::status
    recomputeText(t, NAME_area)
    return changedEntireImageGraphical(t)
end

# PORT: text.c getFontText
@pce function getFontText(t::TextObj)::FontObj
    return text_font(t)
end

# PORT: text.c getColourText
@pce function getColourText(t::TextObj)::PceAny
    s = text_style(t)

    if s !== nothing && notDefault(s.colour)
        return s.colour
    end

    return t.colour
end

# PORT: text.c getBackgroundText
@pce function getBackgroundText(t::TextObj)::PceAny
    return text_background(t)
end

# PORT: text.c getUnderlineText
@pce function getUnderlineText(t::TextObj)::PceAny
    return text_underline(t)
end

# PORT: text.c getStrikethroughText
@pce function getStrikethroughText(t::TextObj)::PceAny
    return text_strikethrough(t)
end

# PORT: text.c formatText
@pce function formatText(t::TextObj, format::Name)::status
    if t.format != format
        @assign t format format
        recomputeText(t, NAME_position)
    end
    return SUCCEED
end

# PORT: text.c borderText
@pce function borderText(t::TextObj, border::PceInt)::status
    if t.border != border
        @assign t border border
        recomputeText(t, NAME_area)
    end
    return SUCCEED
end

# PORT: text.c stringText
@pce function stringText(t::TextObj, s::CharArray)::status
    if !equalCharArray(t.string, s, OFF)
        prepareEditText(t, DEFAULT)

        valueString(t.string, s)
        caretText(t, DEFAULT)
        recomputeText(t, NAME_area)
    end

    return SUCCEED
end

# PORT: text.c showCaretText
@pce function showCaretText(t::TextObj, val::PceAny)::status
    if t.show_caret == val
        return SUCCEED
    end

    @CHANGING_GRAPHICAL t begin
        @assign t show_caret val
        changedEntireImageGraphical(t)
    end
    if val == ON
        caret_blink_start(t, nothing)
    else
        caret_blink_stop(t)
    end

    return SUCCEED
end

# ── selection ─────────────────────────────────────────────────────────────────────────

# PORT: text.c selectionText
@pce function selectionText(t::TextObj, from::PceInt, to::PceInt)::status
    changed = 0

    if from == to
        from = NIL
    end

    if isNil(from)
        if notNil(t.selection)
            @assign t selection NIL
            changed += 1
        end
    else
        if notNil(t.selection)
            ofrom, oto = GetSel(t.selection)
        else
            ofrom, oto = 0, 0
        end

        if isDefault(from)
            from = toInt(ofrom)
        end
        if isDefault(to)
            to = toInt(oto)
        end

        from, to = Before_text(from, to)
        new = MakeSel(from, to)

        if new != t.selection
            @assign t selection MakeSel(from, to)
            changed += 1
        end
    end

    if changed != 0
        changedEntireImageGraphical(t)
    end

    return SUCCEED
end

# PORT: text.c getSelectionText
@pce function getSelectionText(t::TextObj)::Union{Nothing, Point}
    if notNil(t.selection)
        from, to = GetSel(t.selection)

        return answerObject(GD.ClassPoint, toInt(from), toInt(to))
    end

    return nothing
end

# PORT: text.c getSelectedTextText
@pce function getSelectedTextText(t::TextObj)::Union{Nothing, StringObj}
    if notNil(t.selection)
        from, to = GetSel(t.selection)
        return getSubString(t.string, toInt(from), toInt(to))
    end

    return nothing
end

# PORT: text.c copyText
@pce function copyText(t::TextObj)::status
    s = getSelectedTextText(t)
    d = getDisplayGraphical(t)

    if d === nothing
        ev = getValueVar(GD.EVENT)

        if instanceOfObject(ev, GD.ClassEvent)
            d = getDisplayEvent(ev)
        end
    end

    if s !== nothing && d !== nothing
        return sendPCE(d, NAME_copy, s)
    end

    return FAIL
end

# PORT: text.c deleteSelectionText
@pce function deleteSelectionText(t::TextObj)::status
    if notNil(t.selection)
        from, to = GetSel(t.selection)

        prepareEditText(t, DEFAULT)
        deleteString(t.string, toInt(from), toInt(to - from))
        @assign t selection NIL
        if valInt(t.caret) > from
            caretText(t, toInt(from))
        end
        recomputeText(t, NAME_area)
    end

    return SUCCEED
end

# PORT: text.c cutText
@pce function cutText(t::TextObj)::status
    if sendPCE(t, NAME_copy)
        return deleteSelectionText(t)
    end

    return FAIL
end

# ── geometry ──────────────────────────────────────────────────────────────────────────

# PORT: text.c geometryText
@pce function geometryText(
    t::TextObj, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    ox = t.area.x
    oy = t.area.y
    p = t.position
    a = t.area

    if Wrapped(t) && notDefault(w)
        @assign t margin w
        @CHANGING_GRAPHICAL t begin
            initAreaText(t)
            setArea(t.area, x, y, DEFAULT, DEFAULT)
        end
    else
        if t.wrap != NAME_clip
            w = DEFAULT
        end
        geometryGraphical(t, x, y, w, DEFAULT)
    end

    @assign p x toInt(valInt(p.x) + valInt(a.x) - valInt(ox))
    @assign p y toInt(valInt(p.y) + valInt(a.y) - valInt(oy))
    if notDefault(w)
        tw, th = Ref(0), Ref(0)

        if isDefault(t.font)
            obtainClassVariablesObject(t)      # resolve the font
        end
        str_size(t.string.data, text_font(t), tw, th)
        initOffsetText(t, tw[])
    end

    return SUCCEED
end

# PORT: text.c updateShowCaretText
@pce function updateShowCaretText(t::TextObj)::status
    if t.show_caret != OFF
        sw::Union{Nothing, PceWindow} = getWindowGraphical(t)
        active = sw !== nothing && sw.input_focus == ON

        showCaretText(t, active ? ON : NAME_passive)
    end

    return SUCCEED
end

# PORT: text.c eventText
@pce function eventText(t::TextObj, ev::EventObj)::status
    if eventGraphical(t, ev)
        return SUCCEED
    end

    if isAEvent(ev, NAME_focus)
        if isAEvent(ev, NAME_obtainKeyboardFocus)
            showCaretText(t, ON)
        elseif isAEvent(ev, NAME_releaseKeyboardFocus)
            showCaretText(t, OFF)
        end

        return updateShowCaretText(t)
    end

    if t.show_caret == ON && isAEvent(ev, NAME_keyboard)
        return sendPCE(t, NAME_typed, ev)
    end

    return FAIL
end

# PORT: text.c typedText
@pce function typedText(t::TextObj, id::PceAny)::status
    return typedKeyBinding(KeyBindingText(), id, t)
end

# PORT: text.c start_of_line as start_of_line_text
@pce function start_of_line_text(s::PceString, n::Int)::Int
    if n > 0 && fetch_text(s, n) == UInt8('\n')
        n -= 1
    end

    # returns -1 on not found! (`n` may be the length: the NUL there is no newline)
    n = str_next_rindex(s, minPCE(n, s.s_size - 1), uchar_t('\n')) + 1

    return n
end

# PORT: text.c end_of_line as end_of_line_text
@pce function end_of_line_text(s::PceString, n::Int)::Int
    if (n = str_next_index(s, n, uchar_t('\n'))) < 0
        n = s.s_size
    end

    return n
end

# PORT: text.c forward_word
@pce function forward_word(s::PceString, i::Int, n::Int)::Int
    while n > 0 && i < s.s_size
        n -= 1
        while i < s.s_size && !isalnum_text(str_fetch(s, i))
            i += 1
        end
        while i < s.s_size && isalnum_text(str_fetch(s, i))
            i += 1
        end
    end

    return i
end

# PORT: text.c backward_word
@pce function backward_word(s::PceString, i::Int, n::Int)::Int
    while n > 0 && i > 0
        n -= 1
        i -= 1
        while i > 0 && !isalnum_text(str_fetch(s, i))
            i -= 1
        end
        while i > 0 && isalnum_text(str_fetch(s, i - 1))
            i -= 1
        end
    end

    return i
end

# ── interactive edit commands ─────────────────────────────────────────────────────────

# PORT: text.c UArg as UArg_text
@inline UArg_text(arg::PceInt)::Int = isDefault(arg) ? 1 : valInt(arg)

# PORT: text.c deselectText
@pce function deselectText(t::TextObj)::Nothing
    if notNil(t.selection)
        selectionText(t, NIL, DEFAULT)
    end
end

# PORT: text.c caretText
@pce function caretText(t::TextObj, where_::PceInt)::status
    size = t.string.data.s_size

    if isDefault(where_) || valInt(where_) >= size
        where_ = toInt(size)
    elseif valInt(where_) < 0
        where_ = ZERO
    end
    @assign t caret where_
    if t.show_caret == ON
        caret_blink_reset(t)
        recomputeText(t, NAME_area)
    end

    return SUCCEED
end

# PORT: text.c extend_selection_event
"""
    extend_selection_event()

Move the caret for a caret movement command. If Shift is held, as in Shift-Left, the selection is extended from its end that
is not at the caret, or started at the caret. Otherwise it is cleared.
"""
@pce function extend_selection_event()::Bool
    ev = getValueVar(GD.EVENT)

    return instanceOfObject(ev, GD.ClassEvent) &&
           valInt(EventObj(ev).buttons) & BUTTON_shift != 0
end

# PORT: text.c moveCaretText
@pce function moveCaretText(t::TextObj, where_::PceInt)::status
    if extend_selection_event()
        anchor = t.caret

        if notNil(t.selection)
            from, to = GetSel(t.selection)
            if valInt(t.caret) == from
                anchor = toInt(to)
            elseif valInt(t.caret) == to
                anchor = toInt(from)
            end
        end

        caretText(t, where_)
        return selectionText(t, anchor, t.caret)
    end

    deselectText(t)
    return caretText(t, where_)
end

# PORT: text.c forwardCharText
@pce function forwardCharText(t::TextObj, arg::PceInt)::status
    return moveCaretText(t, add(t.caret, toInt(UArg_text(arg))))
end

# PORT: text.c backwardCharText
@pce function backwardCharText(t::TextObj, arg::PceInt)::status
    return moveCaretText(t, sub(t.caret, toInt(UArg_text(arg))))
end

# PORT: text.c nextLineText
@pce function nextLineText(t::TextObj, arg::PceInt, column::PceInt)::status
    rcx, rcy = Ref(0), Ref(0)

    fw = valInt(getAvgCharWidthFont(text_font(t)))
    fh = valInt(getHeightFont(text_font(t)))
    get_char_pos_text(t, DEFAULT, rcx, rcy)
    cy = rcy[] + UArg_text(arg) * fh + div(fh, 2)
    cx = isDefault(column) ? rcx[] + div(fw, 2) : valInt(column)

    return moveCaretText(t, get_pointed_text(t, cx, cy, true))
end

# PORT: text.c previousLineText
@pce function previousLineText(t::TextObj, arg::PceInt, column::PceInt)::status
    return nextLineText(t, toInt(-UArg_text(arg)), column)
end

# PORT: text.c getColumnText
@pce function getColumnText(t::TextObj)::PceInt
    cx, cy = Ref(0), Ref(0)

    fw = valInt(getAvgCharWidthFont(text_font(t)))
    get_char_pos_text(t, DEFAULT, cx, cy)

    return toInt(cx[] + div(fw, 2))
end

# PORT: text.c endOfLineText
@pce function endOfLineText(t::TextObj, arg::PceInt)::status
    s = t.string.data
    caret = valInt(t.caret)

    caret = end_of_line_text(s, caret)
    n = UArg_text(arg) - 1
    while caret < t.string.data.s_size && n > 0
        caret += 1
        caret = end_of_line_text(s, caret)
        n -= 1
    end
    return moveCaretText(t, toInt(caret))
end

# PORT: text.c beginningOfLineText
@pce function beginningOfLineText(t::TextObj, arg::PceInt)::status
    s = t.string.data
    caret = valInt(t.caret)

    caret = start_of_line_text(s, caret)
    n = UArg_text(arg) - 1
    while caret > 0 && n > 0
        caret -= 1
        caret = start_of_line_text(s, caret)
        n -= 1
    end
    return moveCaretText(t, toInt(caret))
end

# PORT: text.c forwardWordText
@pce function forwardWordText(t::TextObj, arg::PceInt)::status
    caret = valInt(t.caret)

    caret = forward_word(t.string.data, caret, UArg_text(arg))
    return moveCaretText(t, toInt(caret))
end

# PORT: text.c backwardWordText
@pce function backwardWordText(t::TextObj, arg::PceInt)::status
    caret = valInt(t.caret)

    caret = backward_word(t.string.data, caret, UArg_text(arg))
    return moveCaretText(t, toInt(caret))
end

# PORT: text.c selectAllText
@pce function selectAllText(t::TextObj)::status
    size = getSizeCharArray(t.string)

    caretText(t, size)
    return selectionText(t, ZERO, size)
end

# ── edit commands ─────────────────────────────────────────────────────────────────────

# PORT: text.c prepareInsertText
@pce function prepareInsertText(t::TextObj)::Nothing
    if !instanceOfObject(t.string, GD.ClassString)
        @assign t string newObject(GD.ClassString, GD.name_procent_s, t.string)
    end

    if getClassVariableValueObject(t, NAME_insertDeletesSelection) == ON
        deleteSelectionText(t)
    end
end

# PORT: text.c prepareEditText
@pce function prepareEditText(t::TextObj, selector::Name)::status
    if notDefault(selector) && getSendMethodClass(GD.ClassString, selector) === nothing
        return FAIL
    end

    if !instanceOfObject(t.string, GD.ClassString)
        @assign t string newObject(GD.ClassString, GD.name_procent_s, t.string)
    end

    selectionText(t, NIL, DEFAULT)
    return SUCCEED
end

# PORT: text.c pasteText
@pce function pasteText(t::TextObj, which::Name)::status
    d = CurrentDisplay(t)

    if d !== nothing &&
        (selection = getPCE(d, NAME_paste, which)) !== nothing &&
        (str = checkType(selection, GD.TypeCharArray, NIL)) !== nothing
        prepareInsertText(t)
        insertString(t.string, t.caret, str)
        caretText(t, add(t.caret, getSizeCharArray(str)))
        doneObject(str)
        return recomputeText(t, NAME_area)
    end

    return FAIL
end

# PORT: text.c backwardDeleteCharText
@pce function backwardDeleteCharText(t::TextObj, arg::PceInt)::status
    caret = valInt(t.caret)
    len = UArg_text(arg)
    from = len > 0 ? caret - len : caret
    size = t.string.data.s_size

    deselectText(t)

    len = abs(len)
    if from < 0
        len += from
        from = 0
    end
    if from + len > size
        len = size - from
    end

    if len > 0
        caretText(t, toInt(from))
        prepareEditText(t, DEFAULT)
        deleteString(t.string, toInt(from), toInt(len))
        return recomputeText(t, NAME_area)
    end

    return SUCCEED
end

# PORT: text.c deleteCharText
@pce function deleteCharText(t::TextObj, arg::PceInt)::status
    return backwardDeleteCharText(t, toInt(-UArg_text(arg)))
end

# PORT: text.c cutOrDeleteCharText
@pce function cutOrDeleteCharText(t::TextObj, arg::PceInt)::status
    if notNil(t.selection) && isDefault(arg)
        return cutText(t)
    else
        return deleteCharText(t, arg)
    end
end

# PORT: text.c cutOrBackwardDeleteCharText
@pce function cutOrBackwardDeleteCharText(t::TextObj, arg::PceInt)::status
    if notNil(t.selection) && isDefault(arg)
        return cutText(t)
    else
        return backwardDeleteCharText(t, arg)
    end
end

# PORT: text.c killLineText
@pce function killLineText(t::TextObj, arg::PceInt)::status
    s = t.string.data
    caret = valInt(t.caret)

    deselectText(t)

    if isDefault(arg) && fetch_text(s, caret) == UInt8('\n')
        return deleteCharText(t, DEFAULT)
    end

    end_ = end_of_line_text(s, caret)
    if notDefault(arg)
        n = UArg_text(arg)
        while end_ < s.s_size && n > 0
            end_ = end_of_line_text(s, end_)
            n -= 1
            end_ += 1
        end
    end

    prepareEditText(t, DEFAULT)
    deleteString(t.string, t.caret, toInt(end_ - caret))
    return recomputeText(t, NAME_area)
end

# PORT: text.c clearText
@pce function clearText(t::TextObj)::status
    deselectText(t)

    prepareEditText(t, DEFAULT)
    deleteString(t.string, ZERO, DEFAULT)
    caretText(t, ZERO)
    return recomputeText(t, NAME_area)
end

# PORT: text.c insertText
@pce function insertText(t::TextObj, where_::PceInt, str::CharArray)::status
    if isDefault(where_)
        where_ = t.caret
    end

    prepareEditText(t, DEFAULT)
    insertString(t.string, where_, str)
    caretText(t, add(where_, getSizeCharArray(str)))

    return recomputeText(t, NAME_area)
end

# PORT: text.c insertSelfText
@pce function insertSelfText(t::TextObj, times::PceInt, chr::PceInt)::status
    if isDefault(times)
        times = ONE
    end
    tms = valInt(times)

    if isDefault(chr)
        ev = getValueVar(GD.EVENT)

        if instanceOfObject(ev, GD.ClassEvent) && isInteger(EventObj(ev).id)
            c = valInt(EventObj(ev).id) % uchar_t
        else
            return errorPce(t, NAME_noCharacter)
        end
    else
        c = valInt(chr) % uchar_t
    end

    prepareInsertText(t)

    buf = LocalString(c > 0xff, maxPCE(tms, 0))

    for i in 0:(tms - 1)
        str_store(buf, i, c)
    end
    buf.s_size = maxPCE(tms, 0)

    str_insert_string(t.string, t.caret, buf)
    caretText(t, add(t.caret, times))

    return recomputeText(t, NAME_area)
end

# PORT: text.c newlineText
@pce function newlineText(t::TextObj, arg::PceInt)::status
    return insertSelfText(t, arg, toInt(Int('\n')))
end

# PORT: text.c openLineText
@pce function openLineText(t::TextObj, arg::PceInt)::status
    tms = UArg_text(arg)

    if tms > 0
        nl = str_nl(t.string.data)
        buf = LocalString(t.string.data.s_iswide, nl.s_size * tms)

        for i in 0:(tms - 1)
            str_ncpy(buf, i * nl.s_size, nl, 0, nl.s_size)
        end
        buf.s_size = nl.s_size * tms

        prepareInsertText(t)
        str_insert_string(t.string, t.caret, buf)
        recomputeText(t, NAME_area)
    end

    return SUCCEED
end

# PORT: text.c gosmacsTransposeText
@pce function gosmacsTransposeText(t::TextObj)::status
    caret = valInt(t.caret)

    if caret >= 2
        deselectText(t)
        prepareEditText(t, DEFAULT)
        s = t.string.data
        tmp = str_fetch(s, caret - 2)
        str_store(s, caret - 2, str_fetch(s, caret - 1))
        str_store(s, caret - 1, tmp)
        return recomputeText(t, NAME_area)
    end

    return FAIL
end

# PORT: text.c transposeCharsText
@pce function transposeCharsText(t::TextObj)::status
    caret = valInt(t.caret)

    if caret >= 1
        deselectText(t)
        prepareEditText(t, DEFAULT)
        s = t.string.data
        tmp = str_fetch(s, caret - 1)
        str_store(s, caret - 1, fetch_text(s, caret))
        if caret < s.s_size        # the end of the text has no character to exchange
            str_store(s, caret, tmp)
        end
        return recomputeText(t, NAME_area)
    end

    return FAIL
end

# PORT: text.c killWordText
@pce function killWordText(t::TextObj, arg::PceInt)::status
    caret = valInt(t.caret)

    deselectText(t)
    prepareEditText(t, DEFAULT)
    caret = forward_word(t.string.data, caret, UArg_text(arg))
    deleteString(t.string, t.caret, sub(toInt(caret), t.caret))
    return recomputeText(t, NAME_area)
end

# PORT: text.c backwardKillWordText
@pce function backwardKillWordText(t::TextObj, arg::PceInt)::status
    caret = t.caret

    deselectText(t)
    prepareEditText(t, DEFAULT)
    caret = toInt(backward_word(t.string.data, valInt(caret), UArg_text(arg)))
    deleteString(t.string, caret, sub(t.caret, caret))
    caretText(t, caret)
    return recomputeText(t, NAME_area)
end

# PORT: text.c formatCenterText
@pce function formatCenterText(t::TextObj)::status
    deselectText(t)
    return formatText(t, NAME_center)
end

# PORT: text.c formatLeftText
@pce function formatLeftText(t::TextObj)::status
    deselectText(t)
    return formatText(t, NAME_left)
end

# PORT: text.c formatRightText
@pce function formatRightText(t::TextObj)::status
    deselectText(t)
    return formatText(t, NAME_right)
end

# ── handling long text ────────────────────────────────────────────────────────────────

# PORT: text.c lengthText
@pce function lengthText(t::TextObj, l::PceInt)::status
    if isDefault(t.font)
        obtainClassVariablesObject(t)
    end

    fw = valInt(getAvgCharWidthFont(text_font(t)))
    len = (valInt(l) + 1) * fw

    return marginText(t, toInt(len), NAME_clip)
end

# PORT: text.c marginText
@pce function marginText(t::TextObj, width::PceInt, wrap::Name)::status
    changed = 0

    if isNil(width)
        width = toInt(100)         # initial default
        wrap = NAME_extend
    elseif isDefault(wrap)
        wrap = NAME_wrap
    end

    if t.wrap != wrap
        @assign t wrap wrap
        changed += 1
    end

    @assign t margin width

    if Wrapped(t)
        changed += 1
    elseif wrap == NAME_clip
        setGraphical(t, DEFAULT, DEFAULT, width, DEFAULT)
    end

    if changed != 0
        recomputeText(t, NAME_area)
    end

    return SUCCEED
end

# ── load-store ────────────────────────────────────────────────────────────────────────

# PORT: text.c loadText
@pce function loadText(t::TextObj, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(t, fd, def)
    if GD.restoreVersion <= 6 && t.pen != ZERO
        @assign t pen ZERO
    end

    if isNil(t.wrap)
        @assign t wrap NAME_extend
    end
    if isNil(t.margin)
        @assign t margin toInt(100)
    end
    if isNil(t.border)
        @assign t border ZERO
    end
    if isNil(t.underline)
        @assign t underline NIL
    end

    return SUCCEED
end

# PORT: text.c convertOldSlotText
@pce function convertOldSlotText(t::TextObj, slot::Name, value::PceAny)::status
    if slot == NAME_transparent && isNil(t.background)
        @assign t background (value == ON ? NIL : DEFAULT)
    end

    return SUCCEED
end

# ── delegation ────────────────────────────────────────────────────────────────────────

# PORT: text.c catchAllText
@pce function catchAllText(
    t::TextObj, sel::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    if qadSendv(t.string, NAME_hasSendMethod, 1, PceAny[sel]) || prepareEditText(t, sel)
        rval = vm_send(t.string, sel, nothing, argc, argv)
        if rval
            recomputeText(t, NAME_area)
        end

        return rval
    end

    return errorPce(t, NAME_noBehaviour, CtoName("->"), sel)
end

# PORT: text.c getCatchAllText
@pce function getCatchAllText(
    t::TextObj, sel::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    if qadSendv(t.string, NAME_hasGetMethod, 1, PceAny[sel])
        return vm_get(t.string, sel, nothing, argc, argv)
    end

    errorPce(t, NAME_noBehaviour, CtoName("<-"), sel)
    return nothing
end

# PORT: text.c hasSendMethodText
@pce function hasSendMethodText(t::TextObj, sel::Name)::status
    if hasSendMethodObject(t, sel) ||
        hasSendMethodObject(t.string, sel) ||
        getSendMethodClass(GD.ClassString, sel) !== nothing
        return SUCCEED
    end

    return FAIL
end

# PORT: text.c hasGetMethodText
@pce function hasGetMethodText(t::TextObj, sel::Name)::status
    if hasGetMethodObject(t, sel) || hasGetMethodObject(t.string, sel)
        return SUCCEED
    end

    return FAIL
end

# ── class declaration ─────────────────────────────────────────────────────────────────

# PORT: text.c T_insert as T_insert_text
const T_insert_text = ["at=[int]", "text=char_array"]

# PORT: text.c T_pointed as T_pointed_text
const T_pointed_text = ["at=point", "round=[bool]"]

# PORT: text.c T_resize as T_resize_text
const T_resize_text = ["factor_x=num", "factor_y=[num]", "origin=[point]"]

# PORT: text.c T_margin as T_margin_text
const T_margin_text = ["int*", "[{wrap,wrap_fixed_width,clip}]"]

# PORT: text.c T_linesADintD_columnADintD as T_linesADintD_columnADintD_text
const T_linesADintD_columnADintD_text = ["lines=[int]", "column=[int]"]

# PORT: text.c T_convertOldSlot as T_convertOldSlot_text
const T_convertOldSlot_text = ["slot=name", "value=unchecked"]

# PORT: text.c T_initialise as T_initialise_text
const T_initialise_text = [
    "string=[char_array]",
    "format=[{left,center,right}]",
    "font=[font]"
]

# PORT: text.c T_insertSelf as T_insertSelf_text
const T_insertSelf_text = ["times=[int]", "character=[char]"]

# PORT: text.c T_geometry as T_geometry_text
const T_geometry_text = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: text.c T_selection as T_selection_text
const T_selection_text = ["from=[int]*", "to=[int]"]

# PORT: text.c T_catchAll as T_catchAll_text
const T_catchAll_text = ["selector=name", "argument=unchecked ..."]

# PORT: text.c var_text
const var_text = vardecl[
    IV(
        NAME_string, "char_array", IV_GET,
        NAME_storage, "Represented string (may contain newlines)"
    ),
    SV(
        NAME_font, "font", IV_STORE, fontText,
        NAME_appearance, "Font used to draw the string"
    ),
    SV(
        NAME_format, "{left,center,right}", IV_GET | IV_STORE, formatText,
        NAME_appearance, "Left, center or right alignment"
    ),
    IV(NAME_margin, "int", IV_GET, NAME_appearance, "Margin for <->wrap equals wrap"),
    SV(
        NAME_underline, "bool|colour", IV_STORE, underlineText,
        NAME_appearance, "Underlined text?"
    ),
    IV(NAME_position, "point", IV_NONE, NAME_internal, "Avoid `walking' with alignment"),
    IV(NAME_caret, "int", IV_GET, NAME_caret, "Index (0-based) of caret"),
    SV(
        NAME_showCaret, "bool|{passive}", IV_GET | IV_STORE, showCaretText,
        NAME_appearance, "If not @off, show the caret"
    ),
    SV(
        NAME_background, "[colour]*", IV_STORE, backgroundText,
        NAME_appearance, "@nil: transparent; @default: cleared"
    ),
    SV(
        NAME_border, "0..", IV_GET | IV_STORE, borderText,
        NAME_appearance, "Border around actual text"
    ),
    IV(
        NAME_wrap, "{extend,wrap,wrap_fixed_width,clip}", IV_GET,
        NAME_appearance, "How long text is handled"
    ),
    IV(
        NAME_xOffset, "int", IV_NONE,
        NAME_internal, "Horizontal scroll when nonzero length"
    ),
    IV(NAME_xCaret, "int", IV_NONE, NAME_internal, "X-position of caret"),
    IV(NAME_yCaret, "int", IV_NONE, NAME_internal, "Y-position of caret"),
    IV(NAME_Selection, "int*", IV_NONE, NAME_internal, "Selected text"),
    SV(
        NAME_style, "style*", IV_GET | IV_STORE, styleText,
        NAME_appearance, "Style that overrules font, colour, etc."
    )
]

# PORT: text.c send_text
const send_text = senddecl[
    SM(
        NAME_colour, 1, "[colour]", colourText,
        NAME_appearance, "Set colour, of <-style if we have one"
    ),
    SM(
        NAME_styleChanged, 0, nothing, styleChangedText,
        NAME_appearance, "Update after <-style was changed"
    ),
    SM(
        NAME_fontsChanged, 0, nothing, fontsChangedText,
        NAME_appearance, "Recompute the area after the font changed in place"
    ),
    SM(NAME_event, 1, "event", eventText, DEFAULT, "Handle focus and keyboard events"),
    SM(NAME_geometry, 4, T_geometry_text, geometryText, DEFAULT, "Only move text"),
    SM(
        NAME_initialise, 3, T_initialise_text, initialiseText,
        DEFAULT, "Create from string, format and font"
    ),
    SM(
        NAME_resize, 3, T_resize_text, resizeText,
        DEFAULT, "Resize text with specified factor"
    ),
    SM(NAME_string, 1, "char_array", stringText, NAME_storage, "Represented string"),
    SM(
        NAME_formatCenter, 0, nothing, formatCenterText,
        NAME_appearance, "Set center alignment"
    ),
    SM(NAME_formatLeft, 0, nothing, formatLeftText, NAME_appearance, "Set left alignment"),
    SM(
        NAME_formatRight, 0, nothing, formatRightText,
        NAME_appearance, "Set right alignment"
    ),
    SM(
        NAME_margin, 2, T_margin_text, marginText,
        NAME_appearance, "Determine how long text is handled"
    ),
    SM(NAME_length, 1, "int", lengthText, NAME_area, "(compatibility)"),
    SM(
        NAME_prefix, 0, nothing, succeedObject,
        NAME_binding, "Multi-key prefix (see class key_binding)"
    ),
    SM(
        NAME_backwardChar, 1, "times=[int]", backwardCharText,
        NAME_caret, "Move caret characters backward (\\C-f)"
    ),
    SM(
        NAME_backwardWord, 1, "times=[int]", backwardWordText,
        NAME_caret, "Move caret words backward (\\eb)"
    ),
    SM(
        NAME_beginningOfLine, 1, "times=[int]", beginningOfLineText,
        NAME_caret, "Move caret to start of line (\\C-a)"
    ),
    SM(NAME_caret, 1, "[int]", caretText, NAME_caret, "Move caret to 0-based index"),
    SM(
        NAME_endOfLine, 1, "times=[int]", endOfLineText,
        NAME_caret, "Move caret to end of line (\\C-e)"
    ),
    SM(
        NAME_forwardChar, 1, "times=[int]", forwardCharText,
        NAME_caret, "Move caret characters forwards (\\C-f)"
    ),
    SM(
        NAME_forwardWord, 1, "times=[int]", forwardWordText,
        NAME_caret, "Move caret words forward (\\ef)"
    ),
    SM(
        NAME_nextLine, 2, T_linesADintD_columnADintD_text, nextLineText,
        NAME_caret, "Move caret lines down (\\C-n)"
    ),
    SM(
        NAME_previousLine, 2, T_linesADintD_columnADintD_text, previousLineText,
        NAME_caret, "Move caret lines up (\\C-n)"
    ),
    SM(
        NAME_convertOldSlot, 2, T_convertOldSlot_text, convertOldSlotText,
        NAME_compatibility, "Convert <-transparent to <-background"
    ),
    SM(
        NAME_transparent, 1, "bool", transparentText,
        NAME_compatibility, "Defines <-background"
    ),
    SM(
        NAME_backwardDeleteChar, 1, "times=[int]", backwardDeleteCharText,
        NAME_delete, "Delete chars backward from caret (DEL)"
    ),
    SM(
        NAME_backwardKillWord, 1, "times=[int]", backwardKillWordText,
        NAME_delete, "Deletes words backward from caret (\\eDEL)"
    ),
    SM(NAME_clear, 0, nothing, clearText, NAME_delete, "Wipe out all text (\\C-u)"),
    SM(
        NAME_deleteChar, 1, "times=[int]", deleteCharText,
        NAME_delete, "Delete characters forwards (\\C-d)"
    ),
    SM(
        NAME_cutOrDeleteChar, 1, "times=[int]", cutOrDeleteCharText,
        NAME_delete, "Cut or delete characters forwards (DEL)"
    ),
    SM(
        NAME_cutOrBackwardDeleteChar, 1, "times=[int]", cutOrBackwardDeleteCharText,
        NAME_delete, "Cut or delete characters backward (BS)"
    ),
    SM(
        NAME_killLine, 1, "times=[int]", killLineText,
        NAME_delete, "Delete lines from caret \\C-k)"
    ),
    SM(
        NAME_killWord, 1, "times=[int]", killWordText,
        NAME_delete, "Deletes words forward from caret (\\ed)"
    ),
    SM(NAME_typed, 1, "event|event_id", typedText, NAME_event, "Handle a keystroke"),
    SM(
        NAME_insert, 2, T_insert_text, insertText,
        NAME_insert, "Insert text at position [<-caret]"
    ),
    SM(
        NAME_insertSelf, 2, T_insertSelf_text, insertSelfText,
        NAME_insert, "Insert n-times char at caret"
    ),
    SM(
        NAME_newline, 1, "times=[int]", newlineText,
        NAME_insert, "Insert newlines (RET, LFD)"
    ),
    SM(
        NAME_openLine, 1, "times=[int]", openLineText,
        NAME_insert, "Insert newlines after caret (\\C-o)"
    ),
    SM(NAME_compute, 0, nothing, computeText, NAME_repaint, "Recompute area/offset"),
    SM(
        NAME_paste, 1, "which=[{primary,clipboard}]", pasteText,
        NAME_selection, "Paste primary selection or clipboard"
    ),
    SM(
        NAME_gosmacsTranspose, 0, nothing, gosmacsTransposeText,
        NAME_transpose, "Transpose two char_array before caret"
    ),
    SM(
        NAME_transposeChars, 0, nothing, transposeCharsText,
        NAME_transpose, "Transpose two char_array around caret"
    ),
    SM(
        NAME_selection, 2, T_selection_text, selectionText,
        NAME_selection, "Make [from, to) the selection"
    ),
    SM(
        NAME_selectAll, 0, nothing, selectAllText,
        NAME_selection, "Select all text, leaving the caret at the end"
    ),
    SM(NAME_copy, 0, nothing, copyText, NAME_selection, "Copy selection (\\C-c)"),
    SM(NAME_cut, 0, nothing, cutText, NAME_selection, "Copy and delete selection"),
    SM(
        NAME_cutOrDeleteChar, 1, "times=[int]", cutOrDeleteCharText,
        NAME_delete, "Delete characters forwards (DEL)"
    ),
    SM(
        NAME_catchAll, 2, T_catchAll_text, catchAllText,
        NAME_delegate, "Delegate to <-string"
    ),
    SM(
        NAME_hasSendMethod, 1, "name", hasSendMethodText,
        DEFAULT, "Test if text or <-string defines method"
    ),
    SM(
        NAME_hasGetMethod, 1, "name", hasGetMethodText,
        DEFAULT, "Test if text or <-string defines method"
    )
]

# PORT: text.c get_text
const get_text = getdecl[
    GM(
        NAME_font, 0, "font", nothing, getFontText,
        NAME_appearance, "Font, from <-style if it defines one"
    ),
    GM(
        NAME_colour, 0, "[colour]", nothing, getColourText,
        NAME_appearance, "Colour, from <-style if it defines one"
    ),
    GM(
        NAME_background, 0, "[colour]*", nothing, getBackgroundText,
        NAME_appearance, "Background, from <-style if it defines one"
    ),
    GM(
        NAME_underline, 0, "bool|colour|texture_name", nothing, getUnderlineText,
        NAME_appearance, "Underline, from <-style if it defines one"
    ),
    GM(
        NAME_strikethrough, 0, "bool|colour|texture_name", nothing, getStrikethroughText,
        NAME_appearance, "Strikethrough, from <-style"
    ),
    GM(
        NAME_characterPosition, 1, "point", "index=[int]", getCharacterPositionText,
        NAME_calculate, "Convert index to position of character"
    ),
    GM(
        NAME_ascent, 0, "pixels=num", nothing, getAscentText,
        NAME_dimension, "Baseline of the top text line"
    ),
    GM(
        NAME_column, 0, "pixels=int", nothing, getColumnText,
        NAME_caret, "Current X-location of caret (pixels)"
    ),
    GM(
        NAME_upDownColumn, 0, "pixels=int", nothing, getColumnText,
        NAME_caret, "Current X-location of caret (pixels)"
    ),
    GM(
        NAME_transparent, 0, "bool", nothing, getTransparentText,
        NAME_compatibility, "Map <-background"
    ),
    GM(
        NAME_pointed, 2, "index=int", T_pointed_text, getPointedText,
        NAME_event, "Convert position to character index"
    ),
    GM(
        NAME_selectedText, 0, "string", nothing, getSelectedTextText,
        NAME_selection, "New string with contents of selection"
    ),
    GM(
        NAME_selection, 0, "point", nothing, getSelectionText,
        NAME_selection, "New point with start and end of selection"
    ),
    GM(
        NAME_catchAll, 2, "unchecked", T_catchAll_text, getCatchAllText,
        NAME_delegate, "Delegate to <-string"
    )
]

# PORT: text.c rc_text
const rc_text = classvardecl[
    RC(NAME_pen, RC_REFINE, "0", nothing),
    RC(NAME_border, "0..", "0", "Space around the actual text"),
    RC(NAME_font, "font", "normal", "Default font"),
    RC(NAME_format, "name", "left", "Default adjustment: {left,center,right}"),
    RC(NAME_selectionStyle, "style", "@_select_style", "Style for <-selection"),
    RC(
        NAME_insertDeletesSelection, "bool", "@on",
        "->insert_self and ->paste delete the selection"
    ),
    RC(NAME_keyBinding, "string", "", "`Key = selector' binding list")
]

# PORT: text.c text_termnames
const text_termnames = Name[NAME_string, NAME_format, NAME_font]

# PORT: text.c text_decls
const text_decls = ClassDecl(var_text, send_text, get_text, rc_text, 3, text_termnames)

# PORT: text.c makeClassText
@pce function makeClassText(class::Class)::status
    declareClass(class, text_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaText))
    setLoadStoreFunctionClass(class, SendFunc(loadText), nothing)

    return SUCCEED
end
