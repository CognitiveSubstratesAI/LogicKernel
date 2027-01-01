# UPSTREAM: swipl-devel packages/xpce/src/txt/textimage.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# The PCE-3 editor object is now split up into a large number of separate objects to improve modularity and reusability of various
# pieces of the editor. One of the most critical ones is the textimage object. It maintains the relation between a text and its
# graphical representation.
#
# The textimage object understands the following methods:
#
#     ->size     Size            Resize the image to a new size (pixels)
#     ->start    Integer         Defines first character to be displayed
#     ->wrap     Name            none, character or word. Defines wrap mode
#     ->Inserted Start Amount    Amount characters have been inserted/deleted at Start (deleted: negative argument)
#     ->ChangedRegion From To    Region [From, To) has changed
#
# The textimage extracts information from the underlying text object using a pointer to a function that returns information on a
# specific character and its attributes:
#
#     void (*fetch)(Any context, TextChar chr)
#
# Each textimage contains the bitmap image and an array of text_line structures that describe the current contents of the screen. The
# insert, delete and change messages are used to maintain a summary of the things that need be checked during the update.
#
# The update phase does the following:
#
#   *) determine the lines that need to be changed.
#   *) fill a second -class maintained- text_line structure array with the information of the lines to be changed.
#   *) Find for each line a similar line in the current map line. A similar line is an equal line, a line that is equal with the
#      exception of underline and invert attributes or a line that is equal except for few insertions/deletions or a combination of
#      the two.
#   *) Find the correct updating order, such that no information will be overwritten during the copying process.
#   *) Update the lines.
#   *) Swap the text_line structures of the class with those of the text_image to get this one upto date.
#
# This process maintains an area that is the union of everything that has been changed, so we can forward this to the device's update
# algorithm.
#
# C's `&map->lines[i]` is the text_line itself, `map.lines[i + 1]`; C's `int = float` cuts, here `trunc(Int, x)`.

# PORT: textimage.c INFINITE
const INFINITE = 0x3fffffff % Int   # 31-bit int, but will do anyhow
# PORT: textimage.c Round as Round_textimage
@inline Round_textimage(n::Int, r::Int)::Int = div(n + (r - 1), r) * r

# ── LOCAL TYPES ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c END_CUT
const END_CUT = 1                   # Line ends due to wrap: none
# PORT: textimage.c END_WRAP
const END_WRAP = 2                  # Line ends due to wrap
# PORT: textimage.c END_EOF
const END_EOF = 4                   # Line ends due to end-of-buffer
# PORT: textimage.c END_NL
const END_NL = 8                    # Line ends due to newline

# PORT: textimage.c X_RIGHT
const X_RIGHT = -1                  # extend to right margin

mutable struct textimage_state
    fill_line_tmp::text_line                 # `tmp` of fill_line()
    getStartTextImage_tl::text_line          # reusable dummy line of getStartTextImage()
    tmpLine_tmp::text_line                   # `tmp` of tmpLine()
    ex::Int                                  # from here on: t_underline()
    ew::Int
    ey::Float64
    cc::PceAny
    ef::PceAny
end
textimage_state() =
    textimage_state(text_line(), text_line(), text_line(), 0, 0, 0.0, NIL, NIL)
const S_textimage = textimage_state()

# ── NEW/ALLOC/UNALLOC ────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c initialiseTextImage
@pce function initialiseTextImage(ti::TextImage, obj::PceAny, w::PceInt, h::PceInt)::status
    initialiseGraphical(ti, ZERO, ZERO, w, h)

    @assign ti text obj
    @assign ti start ZERO
    @assign ti var"end" ZERO
    @assign ti background getClassVariableValueObject(ti, NAME_background)
    @assign ti wrap getClassVariableValueObject(ti, NAME_wrap)
    @assign ti tab_distance getClassVariableValueObject(ti, NAME_tabDistance)

    return reinitTextImage(ti)
end

# PORT: textimage.c unalloc_textline
@pce function unalloc_textline(l::text_line)::Nothing
    l.chars = text_char[]
end

# PORT: textimage.c unalloc_screen
@pce function unalloc_screen(s::text_screen)::Nothing
    for l in s.lines
        unalloc_textline(l)
    end
    s.lines = text_line[]
end

# PORT: textimage.c unlinkTextImage
@pce function unlinkTextImage(ti::TextImage)::status
    unlinkGraphical(ti)

    if ti.map !== nothing
        unalloc_screen(ti.map)
        ti.map = nothing
    end

    return SUCCEED
end

"`alloc(n * sizeof(struct text_char))`: the array of a line."
alloc_chars(n::Int)::Vector{text_char} = text_char[text_char() for _ in 1:n]

# PORT: textimage.c ensure_lines_screen
@pce function ensure_lines_screen(s::text_screen, lines::Int)::Nothing
    if s.allocated < lines
        chars = s.allocated > 0 ? s.lines[1].allocated : 80

        lines > 500 && errorPce(NIL, NAME_tooManyScreenLines)

        lines = Round_textimage(lines, 8)
        new = Vector{text_line}(undef, lines)
        @DEBUG NAME_allocated Cprintf("Lines: %ld\n", lines)

        for n in 1:s.allocated                         # copy old lines
            new[n] = s.lines[n]
        end

        for n in (s.allocated + 1):lines               # create new ones
            l = text_line()
            l.chars = alloc_chars(chars)
            l.allocated = chars
            l.changed = 0
            l.start = -1
            l.y = -1
            new[n] = l
        end

        s.lines = new
        s.allocated = lines
    end
end

# PORT: textimage.c ensure_chars_line
@pce function ensure_chars_line(l::text_line, chars::Int)::Nothing
    if l.allocated < chars
        chars = Round_textimage(chars, 16)
        new = alloc_chars(chars)

        for n in 1:l.allocated
            new[n] = l.chars[n]
        end

        l.allocated = chars
        l.chars = new
    end
end

# ── LOAD/SAVE ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c storeTextImage
@pce function storeTextImage(ti::TextImage, file::FileObj)::status
    return storeSlotsObject(ti, file)
end

# PORT: textimage.c reinitTextImage
@pce function reinitTextImage(ti::TextImage)::status
    obj = ti.text

    @assign ti request_compute ON

    ti.w = valInt(ti.area.w)
    ti.h = valInt(ti.area.h)
    ti.change_start = 0
    ti.change_end = INFINITE
    ti.inserted = 0

    ti.seek = getPCE(obj, NAME_SeekFunction)
    ti.scan = getPCE(obj, NAME_ScanFunction)
    ti.fetch = getPCE(obj, NAME_FetchFunction)
    ti.margin = getPCE(obj, NAME_MarginFunction)
    ti.rewind = getPCE(obj, NAME_RewindFunction)

    if ti.seek === nothing || ti.scan === nothing || ti.fetch === nothing
        return errorPce(ti, NAME_noFetchFunction, obj)
    end
    @DEBUG NAME_SeekFunction Cprintf("ti->seek = %s\n", string(ti.seek))

    ti.map = text_screen(0, 0, 0, text_line[])

    if GD.restoreVersion < 17
        z = getClassVariableValueObject(ti, NAME_elevation)
        if z !== nothing && notNil(z)
            @assign ti elevation z
            @assign ti pen absInt(Elevation(z).height)
        end
    end

    return obtainClassVariablesObject(ti)
end

# PORT: textimage.c loadTextImage
@pce function loadTextImage(ti::TextImage, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(ti, fd, def)

    return reinitTextImage(ti)
end

# PORT: textimage.c cloneTextImage
@pce function cloneTextImage(ti::TextImage, clone::TextImage)::status
    clonePceSlots(ti, clone)

    return reinitTextImage(clone)
end

# ── TRAPPING CHANGES ─────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c update_insert
@pce function update_insert(v::Int, w::Int, a::Int)::Int
    if a > 0
        return w < v ? v + a : v
    else
        a = -a
        w + a < v && return v - a
        w > v && return v
        return w
    end
end

# PORT: textimage.c InsertTextImage
@pce function InsertTextImage(ti::TextImage, where_::PceInt, amount::PceInt)::status
    w = valInt(where_)
    a = valInt(amount)

    @assign ti start toInt(update_insert(valInt(ti.start), w, a))
    @assign ti var"end" toInt(update_insert(valInt(ti.var"end"), w, a))

    if !isempty(ti.map.lines)
        for line in 0:(ti.map.length)                  # Last as well!!
            tl = ti.map.lines[line + 1]

            tl.start = update_insert(tl.start, w, a)
            tl.var"end" = update_insert(tl.var"end", w, a)
        end
    end

    if w < ti.change_start
        ti.change_start = w
    end
    if a > 0
        if w + a > ti.change_end
            ti.change_end = w + a
        end
    else
        if w + 1 > ti.change_end
            ti.change_end = w + 1
        end
    end

    requestComputeGraphical(ti, DEFAULT)

    return SUCCEED
end

# PORT: textimage.c ChangedRegionTextImage
@pce function ChangedRegionTextImage(ti::TextImage, from::PceInt, to::PceInt)::status
    if valInt(from) < ti.change_start
        ti.change_start = valInt(from)
    end
    if valInt(to) > ti.change_end
        ti.change_end = valInt(to)
    end
    requestComputeGraphical(ti, DEFAULT)

    return SUCCEED
end

# PORT: textimage.c ChangedEntireTextImage
@pce function ChangedEntireTextImage(ti::TextImage)::status
    return ChangedRegionTextImage(ti, ZERO, toInt(INFINITE))
end

# ── FILLING INFO ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c tab
@pce function tab(ti::TextImage, x::Float32)::Float32
    x -= TXT_X_MARGIN
    x += 1.0f0

    if isNil(ti.tab_stops)
        td = Float32(valNum(ti.tab_distance))

        stop = trunc(Int, (Float64(x + td) - 1.0) / td)
        return Float32(stop) * td + TXT_X_MARGIN
    else
        for i in 1:valInt(ti.tab_stops.size)
            s = Float32(valNum(getElementVector(ti.tab_stops, toInt(i))))

            if s >= x
                return s + TXT_X_MARGIN
            end
        end

        x += 5.0f0                                     # thin space
        return x + TXT_X_MARGIN
    end
end

# PORT: textimage.c fill_dimensions_line
@pce function fill_dimensions_line(l::text_line)::Nothing
    f::Union{Nothing, FontObj} = nothing
    ascent = 0
    descent = 0
    ra, rd = Ref(0), Ref(0)

    for i in 1:(l.length)
        tc = l.chars[i]

        if tc.type == CHAR_GRAPHICAL
            ascent_and_descent_graphical(tc.value, ra, rd)
            ascent = max(ascent, ra[])
            descent = max(descent, rd[])
        elseif tc.type == CHAR_IMAGE
            ascent_and_descent_image(tc.value, ra, rd)
            ascent = max(ascent, ra[])
            descent = max(descent, rd[])
        elseif tc.type == CHAR_ASCII
            if tc.font != f
                f = tc.font

                @pceassert f !== nothing
                ascent = max(ascent, valInt(getAscentFont(f)))
                descent = max(descent, valInt(getDescentFont(f)))
            end
        end
    end

    l.base = ascent
    l.h = ascent + descent
end

# PORT: textimage.c do_fill_line
"""
Fills a line description, assuming the line starts at index `index`. Returns the index at which the next line starts.
"""
@pce function do_fill_line(ti::TextImage, l::text_line, index::Int)::Int
    last_break = -1
    last_is_space = false
    left_margin = 0
    right_margin = 0
    current_vcol = 0
    eof = Ref(0)

    l.ends_because = 0
    start = l.start = index

    callField(Nothing, (ti.seek::SeekFunction).f, ti.text, index)
    if ti.margin !== nothing
        rl, rr = Ref(0), Ref(0)

        callField(Nothing, (ti.margin::MarginFunction).f, ti.text, rl, rr)
        left_margin = rl[]
        right_margin = rr[]
    end

    x = Float32(TXT_X_MARGIN + left_margin)
    if right_margin < 0
        right_margin = ti.w - TXT_X_MARGIN
    else
        right_margin = ti.w - TXT_X_MARGIN - right_margin
    end

    i = 0
    while true
        if l.allocated <= i
            ensure_chars_line(l, i + 1)
        end
        tc = l.chars[i + 1]

        tc.gap = 0
        index = callField(Int, (ti.fetch::FetchFunction).f, ti.text, tc)
        tc.index -= start
        tc.x = x
        tc.vcol = current_vcol

        if tc.type == CHAR_ASCII
            c = tc.value::Int

            if c == EOB || c == Int('\n')
                x = Float32(right_margin)
                l.ends_because |= END_NL
                i += 1
                l.length = i
                l.var"end" = index
                if c == EOB
                    index -= 1
                    l.ends_because |= END_EOF
                end
                l.w = trunc(Int, x)
                ensure_chars_line(l, i + 1)
                tc = l.chars[i + 1]
                tc.x = x
                tc.vcol = current_vcol
                fill_dimensions_line(l)
                return index
            elseif c == Int('\t')
                x = tab(ti, x)
                current_vcol += 1                      # count tab as one column step
                last_is_space = true
            elseif c == Int(' ')
                x = Float32(x + c_width(c, tc.font))
                current_vcol += 1
                last_is_space = true
            else
                dw = uchar_display_width(c)
                if dw != 0                             # combining/zero-width: don't advance x
                    x = Float32(x + c_width(c, tc.font))
                    if last_is_space
                        last_break = i
                    end
                    last_is_space = false
                end
                current_vcol += dw
            end
        elseif tc.type == CHAR_GRAPHICAL
            ComputeGraphical(tc.value)

            x += valInt(Graphical(tc.value).area.w)
            current_vcol += 1
            if last_is_space
                last_break = i
            end
            last_is_space = false
        elseif tc.type == CHAR_IMAGE
            x += valInt(Image(tc.value).size.w) + tc.gap
            current_vcol += 1
            if last_is_space
                last_break = i
            end
            last_is_space = false
        end

        if x >= right_margin
            l.ends_because |= END_WRAP

            if ti.wrap == NAME_none
                l.ends_because |= END_CUT
                l.length = i
                tc.x = Float32(right_margin)
                l.w = right_margin

                scan = (ti.scan::ScanFunction).f
                index = callField(Int, scan, ti.text, index, 1, TEXT_SCAN_FOR, EL, eof) + 1
                l.var"end" = index
                if eof[] != 0
                    l.ends_because |= END_EOF
                end
            elseif ti.wrap == NAME_word && last_break > 0
                l.length = i = last_break
                l.w = trunc(Int, l.chars[i + 1].x)
                index = l.start + l.chars[i + 1].index

                callField(Nothing, (ti.seek::SeekFunction).f, ti.text, index)
                scan = (ti.scan::ScanFunction).f
                index = callField(Int, scan, ti.text, index, 1, TEXT_SKIP_OVER, BL, eof)
                l.var"end" = index
            elseif ti.wrap == NAME_character || ti.wrap == NAME_word   # word: doesn't fit on line: as character
                if index - l.start <= 1                # make sure at least 1 character
                    i += 1
                    index += 1
                end
                l.length = i
                index -= 1
                l.var"end" = index
                tc.x = x
                l.w = trunc(Int, x)
            end
            break
        end

        i += 1
    end

    fill_dimensions_line(l)

    return index
end

# PORT: textimage.c equal_text_char
@inline equal_text_char(c1::text_char, c2::text_char)::Bool =
    c1.value == c2.value &&
    c1.font == c2.font &&
    c1.colour == c2.colour &&
    c1.background == c2.background &&
    c1.underline == c2.underline &&
    c1.x == c2.x &&
    c1.attributes == c2.attributes

# PORT: textimage.c fill_line as fill_line_textimage
@pce function fill_line_textimage(ti::TextImage, line::Int, index::Int, y::Int)::Int
    ensure_lines_screen(ti.map, line + 1)
    l = ti.map.lines[line + 1]

    if l.start == index &&
        l.changed < 0 &&
        (l.var"end" < ti.change_start || l.start >= ti.change_end)
        if l.y != y
            l.y = y
            l.changed = 0
        end
        return ti.map.lines[line + 2].start
    end

    if l.y != y
        l.y = y
        l.changed = 0

        return do_fill_line(ti, l, index)
    else
        tmp = S_textimage.fill_line_tmp

        if isempty(tmp.chars)
            tmp.chars = alloc_chars(80)
            tmp.allocated = 80
        end

        idx = do_fill_line(ti, tmp, index)
        l.start = tmp.start
        l.var"end" = tmp.var"end"
        l.ends_because = tmp.ends_because

        if l.h != tmp.h || l.base != tmp.base
            l.changed = 0
            copy_line_attributes(tmp, l)
            l.y = y                                    # overruled by copy_line_attributes
            copy_line_chars(tmp, 0, l)

            return idx
        else
            n = min(l.length, tmp.length)

            ensure_chars_line(l, tmp.length)
            for i in 0:(n - 1)
                if !equal_text_char(tmp.chars[i + 1], l.chars[i + 1])
                    l.changed = i
                    copy_line_chars(tmp, i, l)
                    l.length = tmp.length

                    return idx
                end
            end
            if n < tmp.length
                l.changed = n
                copy_line_chars(tmp, n, l)
            end
            if tmp.length < l.length
                l.changed = tmp.length
            end
            l.length = tmp.length

            if l.w != tmp.w
                if l.chars[l.length + 1].x == l.w
                    l.chars[l.length + 1].x = tmp.w
                end
                l.w = tmp.w
                l.changed = l.length - 1
            end

            return idx
        end
    end
end

# PORT: textimage.c updateMapTextImage
@pce function updateMapTextImage(ti::TextImage)::status
    if ti.change_end > ti.change_start
        eof_in_window = OFF
        y = TXT_Y_MARGIN
        index = valInt(ti.start)

        @DEBUG NAME_text Cprintf(
            "Updating map from %d to %d ", ti.change_start, ti.change_end
        )

        ti.rewind !== nothing &&
            callField(Nothing, (ti.rewind::RewindFunction).f, ti.text)

        line = 0
        while true
            next_index = fill_line_textimage(ti, line, index, y)
            @DEBUG NAME_text Cprintf(
                "Line %d %4ld..%4ld (changed = %d, y=%d, h=%d)\n",
                line, index, next_index, ti.map.lines[line + 1].changed, y,
                ti.map.lines[line + 1].h
            )
            if line >= ti.map.skip
                y += ti.map.lines[line + 1].h
            end
            if y > ti.h - TXT_Y_MARGIN && line > 0
                ti.map.length = line - ti.map.skip
                @assign ti var"end" toInt(index)
                @assign ti eof_in_window eof_in_window
                ti.change_start = INFINITE
                ti.change_end = 0
                @DEBUG NAME_text Cprintf("ok; eof_in_window = %s\n", pp(eof_in_window))

                return SUCCEED
            end

            index = next_index
            if ti.map.lines[line + 1].ends_because & END_EOF != 0
                eof_in_window = ON
            end
            line += 1
        end
    end

    return SUCCEED
end

# ── DUMP THE MAP ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c dump_map
"C prints the low bits of the pointer for a graphical or an image; here such a character is a `?`."
@pce function dump_map(map::text_screen)::Nothing
    put = tc -> begin
        c = tc.value isa Int ? tc.value : Int('?')

        if c == Int('\n')
            Cprintf("\\n")
        elseif c == EOB
            Cprintf("\\\$")
        else
            Cputchar(c)
        end
    end

    Cprintf(
        "skip = %d; length = %d, allocated = %d lines\n",
        map.skip,
        map.length,
        map.allocated
    )

    for i in 0:(map.skip + map.length - 1)
        l = map.lines[i + 1]

        if i < map.skip
            Cprintf("--:")
        else
            Cprintf("%2d:", i - map.skip)
        end
        Cprintf(
            "%4ld-%4ld at y=%3d changed = %d ", l.start, l.start + l.length, l.y, l.changed
        )
        Cputchar(Int(l.ends_because & END_EOF != 0 ? 'F' : '-'))
        Cputchar(Int(l.ends_because & END_WRAP != 0 ? 'W' : '-'))
        Cputchar(Int(l.ends_because & END_CUT != 0 ? 'C' : '-'))
        Cputchar(Int(l.ends_because & END_NL != 0 ? 'L' : '-'))
        Cprintf(": \"")
        n = 0
        while n < 5 && n < l.length
            put(l.chars[n + 1])
            n += 1
        end
        if l.length - 5 > n
            Cprintf(" ... ")
            n = l.length - 5
        end
        while n < l.length
            put(l.chars[n + 1])
            n += 1
        end
        Cprintf("\"\n")
    end
end

# PORT: textimage.c dumpMapTextImage
@pce function dumpMapTextImage(ti::TextImage)::status
    dump_map(ti.map)

    return SUCCEED
end

# ── PAINTING PRIMITIVES ──────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c t_underline
@pce function t_underline(font::PceAny, x::Int, y::Float64, w::Int, c::PceAny)::Nothing
    S = S_textimage

    @pceassert c !== nothing
    if isDefault(c)
        c = r_current_colour()
    end

    if x == S.ex + S.ew && y == S.ey && c == S.cc
        S.ew += w
    else
        if S.ew > 0 && !isNil(S.cc)
            r_underline(S.ef, S.ex, S.ey, S.ew, S.cc, NAME_none)
        end
        S.ex = x
        S.ey = y
        S.ew = w
        S.cc = c
        S.ef = font
    end
end

# ── GRAPHICS PAINTING ────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c ascent_and_descent_graphical
@pce function ascent_and_descent_graphical(
    gr::Graphical, ascent::Ref{Int}, descent::Union{Nothing, Ref{Int}}
)::Nothing
    if instanceOfObject(gr, GD.ClassDialogItem)
        r = qadGetv(gr, NAME_reference, 0, PceAny[])
        ascent[] = r !== nothing ? valInt(Point(r).y) : valInt(gr.area.h)
    elseif onFlag(gr, F_ATTRIBUTE) &&
        (r = getAttributeObject(gr, NAME_reference)) !== nothing
        ascent[] = valInt(Point(r).y)
    else
        ascent[] = valInt(gr.area.h)
    end

    if descent !== nothing
        descent[] = valInt(gr.area.h) - ascent[]
    end
end

# PORT: textimage.c ascent_and_descent_image
@pce function ascent_and_descent_image(
    im::Image, ascent::Ref{Int}, descent::Union{Nothing, Ref{Int}}
)::Nothing
    if notNil(im.hot_spot)
        ascent[] = valInt(im.hot_spot.y)
    else
        ascent[] = valInt(im.size.h)
    end

    if descent !== nothing
        descent[] = valInt(im.size.h) - ascent[]
    end
end

# PORT: textimage.c paint_graphical
@pce function paint_graphical(
    ti::TextImage, a::Area, gr::Graphical, x::Int, base::Int
)::Nothing
    asc = Ref(0)
    ox = a.x
    oy = a.y

    ascent_and_descent_graphical(gr, asc, nothing)
    dx = x - valInt(gr.area.x)
    dy = base - (valInt(gr.area.y) + asc[])

    r_offset(dx, dy)
    @assign a x toInt(valInt(a.x) - dx)
    @assign a y toInt(valInt(a.y) - dy)
    RedrawArea(gr, a)
    @assign a x ox
    @assign a y oy
    r_offset(-dx, -dy)
end

# PORT: textimage.c paint_image
@pce function paint_image(ti::TextImage, a::Area, im::Image, x::Int, base::Int)::Nothing
    asc = Ref(0)

    ascent_and_descent_image(im, asc, nothing)

    @DEBUG NAME_image Cprintf("Painting %s at %d, %d\n", pp(im), x, base)

    r_image(im, 0, 0, x, base - asc[], valInt(im.size.w), valInt(im.size.h))
end

# ── PAINTING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c paint_attributes
"Paint a line from index `from` to index `to`."
@pce function paint_attributes(
    ti::TextImage, l::text_line, from::Int, to::Int, c::PceAny
)::Nothing
    tf = l.chars[from + 1]
    underline = tf.underline

    if underline != OFF && !isDefault(underline)
        uc = isOn(underline) ? c : underline
        t_underline(
            tf.font,
            trunc(Int, tf.x),
            Float64(l.y + l.base),
            trunc(Int, l.chars[to + 1].x - tf.x),
            uc
        )
    end
end

# PORT: textimage.c PutBuf
"`out` is the part of C's `charW buf[1000]` that is in use; what does not fit is left out."
@inline function PutBuf(out::Vector{charW}, c)::Nothing
    length(out) < 1000 && push!(out, c % charW)
    return nothing
end

# PORT: textimage.c paint_line
@pce function paint_line(ti::TextImage, a::Area, l::text_line, from::Int, to::Int)::Nothing
    buf = charW[]
    pen = valInt(ti.pen)
    rmargin = ti.w - TXT_X_MARGIN
    chars = l.chars
    xof = i -> trunc(Int, chars[i + 1].x)              # C's (int)l->chars[i].x

    @DEBUG NAME_text Cprintf("painting line at %d from %d to %d\n", l.y, from, to)

    # Snap from/to to grapheme cluster boundaries.
    #
    # A zero-advance character (Thai vowel signs, NFD combining marks, …) at index i satisfies chars[i+1].x == chars[i].x: the next
    # character starts at the same pixel column because this one has zero advance.
    #
    # Splitting such a cluster across paint_line calls is fatal: Pango receives base character and combining mark in separate s_printW
    # calls and renders them as independent glyphs at wrong positions, causing the "upset" visible when a selection boundary falls
    # inside a cluster (e.g. while dragging through Thai text).
    #
    # Fix: extend `from` backward to the start of any cluster it points into, and extend `to` forward to include any combining marks
    # that trail the last character in range. Both accesses to chars[i+1] are safe: chars[l->length] is always a valid sentinel entry.
    while from > 0 && chars[from + 2].x == chars[from + 1].x
        from -= 1
    end
    while to < l.length && chars[to + 2].x == chars[to + 1].x
        to += 1
    end

    cx = from == 0 ? pen : xof(from)
    cw = trunc(Int, (to >= l.length ? Float32(rmargin) : chars[to + 1].x) - cx)
    r_clear(cx, l.y, cw, l.h)

    if chars[to].value == EOB                          # C's last = &l->chars[to-1]
        to -= 1
    end

    s = from
    while s < to
        tc = chars[s + 1]
        chr = tc.value
        e = s

        c::PceAny = tc.colour
        bg::PceAny = tc.background
        underline = tc.underline

        if tc.type == CHAR_GRAPHICAL
            if notDefault(bg) && !instanceOfObject(bg, GD.ClassElevation)
                r_fill(xof(s), l.y, xof(s + 1) - xof(s), l.h, bg)
            end
            paint_graphical(ti, a, tc.value, xof(e), l.y + l.base)
            e += 1
            paint_attributes(ti, l, s, e, c)
            s = e
            continue
        elseif tc.type == CHAR_IMAGE
            if notDefault(bg) && !instanceOfObject(bg, GD.ClassElevation)
                r_fill(xof(s), l.y, xof(s + 1) - xof(s), l.h, bg)
            end
            r_colour(c)
            paint_image(ti, a, tc.value, xof(e), l.y + l.base)
            e += 1
            paint_attributes(ti, l, s, e, c)
            s = e
            continue
        end

        f = tc.font
        atts = tc.attributes
        empty!(buf)

        PutBuf(buf, chr)

        if chr == Int('\t')                            # print tabs
            prt = false

            e += 1
            while e < to
                te = chars[e + 1]
                if te.type != CHAR_ASCII ||
                    te.attributes != atts ||
                    te.background != bg ||
                    te.underline != underline ||
                    te.value != Int('\t')
                    break
                end
                e += 1
            end
        elseif chr == Int('\n')                        # newline
            prt = false

            e += 1
        else                                           # real text
            prt = true

            e += 1
            while e < to
                te = chars[e + 1]
                # Never split a grapheme cluster: a zero-advance character must stay in the same Pango run as its base.
                # Belt-and-suspenders guard for any cluster not caught by the from/to snapping above.
                if te.type == CHAR_ASCII && e < l.length && chars[e + 2].x == te.x
                    PutBuf(buf, te.value)
                    e += 1
                    continue
                end

                if te.font != f ||
                    te.colour != c ||
                    te.background != bg ||
                    te.attributes != atts ||
                    te.underline != underline ||
                    te.value == Int('\t') ||
                    te.value == Int('\n')
                    break
                end

                PutBuf(buf, te.value isa Int ? te.value : 0)
                e += 1
            end
        end

        # For text runs: use Pango to measure the exact advance of the run for the fill rectangle (avoids over-wide highlight for
        # complex scripts). For non-text (tab, newline) use the stored x difference, which is exact.
        sx = xof(s)
        run_tw = prt ? trunc(Int, str_advance_W(buf, length(buf), f)) : xof(e) - sx

        # If the next run is filled the same way (e.g., the tab after a selected word), fill up to where it starts. The Pango advance
        # may fall short of the stored x of the next character, which leaves a gap in a selection.
        if prt &&
            e < to &&
            chars[e + 1].background == bg &&
            (chars[e + 1].attributes & TXT_HIGHLIGHTED) == (atts & TXT_HIGHLIGHTED) &&
            sx + run_tw < xof(e)
            run_tw = xof(e) - sx
        end

        if atts & TXT_GREYED != 0                      # as an inactive graphical
            grey = getClassVariableValueObject(ti, NAME_inactiveColour)

            if grey !== nothing && notNil(grey)
                c = grey
            else
                if isDefault(c)
                    c = r_colour(DEFAULT)
                end
                c = getReduceColour(c, DEFAULT)
            end
        end

        if notDefault(bg)
            if instanceOfObject(bg, GD.ClassElevation)
                fi = s - 1
                while fi >= 0 && chars[fi + 1].background == bg
                    fi -= 1
                end
                fi += 1
                t = e
                while t < l.length && chars[t + 1].background == bg
                    t += 1
                end

                x = xof(fi)
                tx = xof(t)
                if atts & TXT_HIGHLIGHTED != 0
                    c, bg = bg, c                      # SWAP_COLORS()
                end
                r_3d_box(x, l.y, tx - x, l.h, 0, bg, true)
            else
                tx = min(sx + run_tw, rmargin)

                if atts & TXT_HIGHLIGHTED != 0
                    c, bg = bg, c
                end
                r_fill(sx, l.y, tx - sx, l.h, bg)
            end
        elseif atts & TXT_HIGHLIGHTED != 0
            tx = min(sx + run_tw, rmargin)
            bg = r_background(DEFAULT)
            c, bg = bg, c
            r_fill(sx, l.y, tx - sx, l.h, bg)
        end

        if prt
            r_colour(c)
            # Render per grapheme cluster so that each wide character (CJK, emoji) starts at its stored x position. Pango's advance
            # for a wide glyph can exceed the c_width() value by a pixel or two; rendering a long same-attributes run as one call lets
            # that error accumulate, causing visual drift. Non-wide runs are batched as before (one call per consecutive sequence of
            # width-1/0 chars).
            bp = 0
            blen = length(buf)                         # e - s, unless the run did not fit in buf
            ty = l.y + l.base

            while bp < blen
                sub_ = bp
                sub_x = xof(s + bp)

                if uchar_display_width(buf[bp + 1]) == 2
                    # Wide cluster: base glyph + any following combiners.
                    bp += 1
                    while bp < blen && uchar_display_width(buf[bp + 1]) == 0
                        bp += 1
                    end
                else
                    # Non-wide batch: consume until a wide char or end of run.
                    bp += 1
                    while bp < blen && uchar_display_width(buf[bp + 1]) != 2
                        bp += 1
                    end
                end
                s_printW((@view buf[(sub_ + 1):end]), bp - sub_, sub_x, ty, f)
            end

            if atts & TXT_BOLDEN != 0
                s_printW(buf, blen, sx + 1, l.y + l.base, f)
                s_printW(buf, blen, sx, l.y - 1 + l.base, f)
            end
        end

        paint_attributes(ti, l, s, e, c)
        s = e
    end

    t_underline(NIL, 0, 0.0, 0, NIL)
end

# PORT: textimage.c paint_placeholder
"""
An editor that holds no text writes its <-placeholder where the text would be, in the text colour faded to
`editor.placeholder_opacity`, so that it reads as a prompt rather than as content. It is painted here rather than by the editor because
the text image covers the text area and clears it on every redraw. Nothing else that carries a text image -- a list_browser -- has a
placeholder, hence the class test.
"""
@pce function paint_placeholder(ti::TextImage)::Nothing
    instanceOfObject(ti.device, GD.ClassEditor) || return nothing
    e = Editor(ti.device)
    if isNil(e.placeholder) || e.text_buffer.size != 0 || ti.map === nothing ||
        ti.map.length == 0
        return nothing
    end

    l = ti.map.lines[ti.map.skip + 1]
    c::PceAny = r_colour(DEFAULT)
    if instanceOfObject(c, GD.ClassColour)
        f = getClassVariableValueObject(e, NAME_placeholderOpacity)
        c = getFadeColour(c, f)
    end

    old = r_colour(c)
    str_string(
        e.placeholder.data,
        e.font,
        TXT_X_MARGIN,
        l.y,
        ti.w - 2 * TXT_X_MARGIN,
        l.h,
        NAME_left,
        NAME_top,
        NIL,
        0
    )
    r_colour(old)
end

# PORT: textimage.c paint_area
@pce function paint_area(ti::TextImage, a::Area, x::Int, y::Int, w::Int, h::Int)::Nothing
    p = valInt(ti.pen)

    if x < ti.w - TXT_X_MARGIN &&
        x + w >= TXT_X_MARGIN &&
        y < ti.h + TXT_Y_MARGIN &&
        y + h >= TXT_Y_MARGIN
        lines = ti.map.lines
        mi = something(findfirst(===(line_from_y(ti, y)), lines), length(lines) + 1)       # C's `ml` is a pointer into lines
        ly = 0

        line = 0
        while line < ti.map.length && mi <= length(lines) && lines[mi].y < y + h
            ml = lines[mi]
            if ml.y + ml.h > y
                ml.y + ml.h > ti.h - TXT_Y_MARGIN && break

                f = max(char_from_x(ml, x), 0)         # -1 is a line of which nothing fits
                t = max(char_from_x(ml, x + w), 0)

                paint_line(ti, a, ml, f, t + 1)        # TBD: get correct boundaries
                ly = ml.y + ml.h
            end
            line += 1
            mi += 1
        end

        if y + h > ly
            r_clear(p, ly, ti.w - 2 * p, y + h - ly)
        end
    end

    if y < TXT_Y_MARGIN
        r_clear(p, p, ti.w - 2 * p, TXT_Y_MARGIN - p)
    end
    if x + w >= ti.w - TXT_X_MARGIN
        r_clear(ti.w - TXT_X_MARGIN, p, TXT_X_MARGIN - p, ti.h - 2 * p)
    end
end

# ── INDEX <-> POSITION ───────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c line_from_y
@pce function line_from_y(ti::TextImage, y::Int)::Union{Nothing, text_line}
    if ti.map !== nothing && !isempty(ti.map.lines)
        lines = ti.map.lines
        l = ti.map.skip
        h = ti.map.length - 1

        if y < lines[l + 1].y
            return lines[l + 1]
        end
        if y >= lines[h + 1].y + lines[h + 1].h
            return lines[h + 1]
        end

        while true
            m = div(l + h, 2)
            tl = lines[m + 1]

            if y >= tl.y
                if y < tl.y + tl.h
                    return tl
                end
                l = l == m ? l + 1 : m
            else
                h = m
            end
        end
    end

    return nothing
end

# PORT: textimage.c char_from_x
"Determine the character index from a given X-pixel coordinate."
@pce function char_from_x(tl::text_line, x::Int)::Int
    l = 0
    h = tl.length - 1

    if x < tl.chars[l + 1].x
        return l
    end
    if x >= tl.chars[h + 2].x
        return h
    end

    while true
        m = div(l + h, 2)

        if x >= tl.chars[m + 1].x
            if x < tl.chars[m + 2].x
                return m
            end
            l = l == m ? l + 1 : m
        else
            h = m
        end
    end
end

# PORT: textimage.c get_xy_pos
"""
Determine the X-Y position of character at index `pos`. The top-left corner is defined to be (1,1).

In the current implementation both the Y- and X-search is linear. These should be changed to binary searches someday, but this routine
is not utterly time critical.

In X-direction, we first do a quick test hoping the characters in the line are adjacent (i.e. no characters are hidden).
"""
@pce function get_xy_pos(
    ti::TextImage, pos::PceInt, x::Union{Nothing, Ref{Int}}, y::Union{Nothing, Ref{Int}}
)::status
    index = valInt(pos)

    ComputeGraphical(ti)
    skip = ti.map.skip

    for line in 0:(ti.map.length - 1)
        l = ti.map.lines[skip + line + 1]
        # binary search?
        if index >= l.start && index < l.var"end"
            if x !== nothing
                li = index - l.start                   # X-index in line

                if li > l.length || l.chars[li + 1].index != li     # Quick test
                    if l.length > 0 && li > l.chars[l.length].index
                        li = l.length - 1
                    else
                        ch = 0
                        # binary search!
                        while ch < l.length && l.chars[ch + 1].index < li
                            ch += 1
                        end

                        li = ch
                    end
                end

                x[] = li + 1
            end
            if y !== nothing
                y[] = line + 1
            end
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: textimage.c get_character_box_textimage
@pce function get_character_box_textimage(
    ti::TextImage, index::Int, x::Ref{Int}, y::Ref{Int}, w::Ref{Int}, h::Ref{Int},
    b::Ref{Int}
)::status
    cx, cy = Ref(0), Ref(0)

    if get_xy_pos(ti, toInt(index), cx, cy)
        l = ti.map.lines[cy[] + ti.map.skip]
        tc = l.chars[cx[]]

        x[] = trunc(Int, tc.x)
        y[] = l.y
        w[] = trunc(Int, l.chars[cx[] + 1].x - tc.x)
        h[] = l.h
        b[] = l.base

        return SUCCEED
    end

    return FAIL
end

# PORT: textimage.c getCharacterPositionTextImage
@pce function getCharacterPositionTextImage(
    ti::TextImage, index::PceInt
)::Union{Nothing, Point}
    x, y, w, h, b = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)

    if get_character_box_textimage(ti, valInt(index), x, y, w, h, b)
        return answerObject(GD.ClassPoint, toInt(x[]), toInt(y[] + b[]))
    end

    return nothing
end

# PORT: textimage.c get_index_text_image
@pce function get_index_text_image(ti::TextImage, x::Int, y::Int)::Int
    ComputeGraphical(ti)
    skip = ti.map.skip

    if y < TXT_Y_MARGIN
        return valInt(ti.start)
    end

    for line in 0:(ti.map.length - 1)
        l = ti.map.lines[line + skip + 1]

        if y >= l.y && y < l.y + l.h
            if x < TXT_X_MARGIN
                return l.start
            end

            for i in 0:(l.length - 1)
                if l.chars[i + 2].x > x
                    return l.start + l.chars[i + 1].index      # bsearch()!
                end
            end

            return l.start + l.length - 1
        end
    end

    return valInt(ti.var"end") - 1
end

# PORT: textimage.c getLinesTextImage
@pce function getLinesTextImage(ti::TextImage)::PceInt
    ComputeGraphical(ti)

    return toInt(ti.map.length)
end

# PORT: textimage.c getLineTextImage
@pce function getLineTextImage(ti::TextImage, pos::PceInt)::PceInt
    cy = Ref(0)

    if get_xy_pos(ti, pos, nothing, cy)
        return toInt(cy[])
    end

    return nothing
end

# ── EVENTS ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c resetTextImage
@pce function resetTextImage(ti::TextImage)::status
    if notNil(ti.pointed)
        DeviceGraphical(ti.pointed, NIL)
        @assign ti pointed NIL
    end

    return SUCCEED
end

# PORT: textimage.c getIndexTextImage
@pce function getIndexTextImage(ti::TextImage, ev::EventObj)::PceInt
    X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    get_xy_event(ev, ti, ON, X, Y)
    x = valInt(X[])
    y = valInt(Y[])

    if x < 0 || x > ti.w
        return nothing
    end

    return toInt(get_index_text_image(ti, x, y))
end

# PORT: textimage.c updatePointedTextImage
@pce function updatePointedTextImage(ti::TextImage, ev::EventObj, where_::Ref{Int})::status
    gr::PceAny = NIL
    tl::Union{Nothing, text_line} = nothing
    tc::Union{Nothing, text_char} = nothing

    if isAEvent(ev, NAME_areaExit)
        if notNil(ti.pointed)
            sw = getWindowGraphical(ti.device)

            if sw !== nothing
                if sw.focus == ti.pointed
                    focusWindow(sw, NIL, NIL, NIL, NIL)
                elseif subGraphical(ti.pointed, sw.keyboard_focus)
                    keyboardFocusWindow(sw, NIL)
                end
            end
        end
    else
        x, y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

        get_xy_event(ev, ti, ON, x, y)
        tl = line_from_y(ti, valInt(y[]))
        if tl !== nothing
            ci = char_from_x(tl, valInt(x[]))          # -1 if the line has no characters

            ci >= 0 && (tc = tl.chars[ci + 1])
        end
        if tc !== nothing && tc.type == CHAR_GRAPHICAL
            where_[] = tl.start + tc.index
            gr = tc.value
        end
    end

    if gr != ti.pointed
        if allButtonsUpEvent(ev)
            enter = NAME_areaEnter
            exit_ = NAME_areaExit
        else
            enter = NAME_areaResume
            exit_ = NAME_areaCancel
        end

        if notNil(ti.pointed)
            generateEventGraphical(ti.pointed, exit_)
        end

        @assign ti pointed gr

        if notNil(gr)
            tx = toInt(trunc(Int, valInt(ti.area.x) + tc.x))
            asc = Ref(0)

            ascent_and_descent_graphical(gr, asc, nothing)
            ty = toInt(valInt(ti.area.y) + tl.y + tl.base - asc[])

            doSetGraphical(gr, tx, ty, DEFAULT, DEFAULT)

            generateEventGraphical(ti.pointed, enter)
        end
    end

    return SUCCEED
end

# PORT: textimage.c getDisplayedCursorTextImage
@pce function getDisplayedCursorTextImage(ti::TextImage)::PceAny
    if notNil(ti.pointed)
        c = qadGetv(ti.pointed, NAME_displayedCursor, 0, PceAny[])

        notNil(c) && return c

        return NIL
    end

    return ti.cursor
end

# PORT: textimage.c eventTextImage
@pce function eventTextImage(ti::TextImage, ev::EventObj)::status
    if eventGraphical(ti, ev)
        return SUCCEED
    else
        where_ = Ref(0)

        updatePointedTextImage(ti, ev, where_)

        if notNil(ti.pointed)
            gr = ti.pointed
            sw = getWindowGraphical(ti.device)
            a = gr.area
            ow = a.w
            oh = a.h

            DeviceGraphical(gr, ti.device)
            DisplayedGraphical(gr, ON)
            rval::status = postEvent(ev, gr, DEFAULT)
            if sw !== nothing && (sw.focus == gr || sw.keyboard_focus == gr)
                d = getDisplayGraphical(sw)
                tc::PceAny = NIL
                tcon::PceAny = NIL

                if sw.keyboard_focus == gr && instanceOfObject(ti.device, GD.ClassEditor)
                    e = Editor(ti.device)
                    tc = e.text_cursor
                    if notNil(tc)
                        tcon = TextCursor(tc).active
                    end
                    sendPCE(tc, NAME_active, OFF)
                end

                while !onFlag(sw, F_FREED | F_FREEING) &&
                      (sw.focus == gr || sw.keyboard_focus == gr)
                    if dispatchDisplay(d)
                        ws_discard_input("Focus on graphical in editor")
                    end
                end

                if notNil(tcon) && !onFlag(tc, F_FREED | F_FREEING)
                    sendPCE(tc, NAME_active, tcon)
                end
            end
            if !onFlag(gr, F_FREED | F_FREEING) && !onFlag(ti, F_FREED | F_FREEING)
                DeviceGraphical(gr, NIL)
                a = gr.area

                if ow != a.w || oh != a.h
                    @DEBUG NAME_diagram Cprintf("%s: Changed %d\n", pp(ti), where_[])
                    ChangedRegionTextImage(ti, toInt(where_[]), toInt(where_[] + 1))
                end
            end

            return rval
        end
    end

    return FAIL
end

# PORT: textimage.c field_device
"""
The outline of a text image is the frame of an editor or list_browser that has no box (<-pen) of its own. If ->focus_border of this
device is @on, it has the look of a field: rounded corners and the accent colour while it has the keyboard focus.
"""
@pce function field_device(ti::TextImage, field::Ref{Bool}, focus::Ref{Bool})::Nothing
    dev = Graphical(ti.device)
    fb::PceAny = OFF

    if notNil(dev) && dev.pen == ZERO
        if instanceOfObject(dev, GD.ClassEditor)
            fb = Editor(dev).focus_border
        elseif instanceOfObject(dev, GD.ClassListBrowser)
            fb = ListBrowser(dev).focus_border
        end
    end

    field[] = fb == ON
    focus[] = field[] && hasInputFocusGraphical(dev)
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c RedrawAreaTextImage
@pce function RedrawAreaTextImage(ti::TextImage, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    p = valInt(ti.pen)
    ox = valInt(ti.area.x)
    oy = valInt(ti.area.y)

    initialiseDeviceGraphical(ti, rx, ry, rw, rh)
    bx, by, bw, bh = rx[], ry[], rw[], rh[]
    w, h = bw, bh

    sx = max(valInt(a.x) - valInt(ti.area.x), p)
    sy = max(valInt(a.y) - valInt(ti.area.y), p)
    w -= sx + p
    h -= sy + p
    if w > valInt(a.w)
        w = valInt(a.w)
    end
    if h > valInt(a.h)
        h = valInt(a.h)
    end

    obg = r_background(ti.background)
    r_offset(ox, oy)
    r_thickness(1)                                     # default for underlining
    r_dash(NAME_none)
    paint_area(ti, a, sx, sy, w, h)
    paint_placeholder(ti)
    r_offset(-ox, -oy)

    if sx < TXT_X_MARGIN ||
        sx + w > ti.w - TXT_X_MARGIN ||
        sy < TXT_Y_MARGIN ||
        sy + h > ti.h - TXT_Y_MARGIN
        z = ti.elevation

        if z !== nothing && notNil(z)                  # a flat outline in the theme
            field, focus = Ref(false), Ref(false)

            field_device(ti, field, focus)
            old = r_colour(
                getClassVariableValueObject(
                    ti, focus[] ? NAME_accentColour : NAME_borderColour
                )
            )
            r_thickness(max(1, p) + (focus[] ? 1 : 0))
            r_dash(NAME_none)
            r_rounded_frame(bx, by, bw, bh, field[] ? FIELD_RADIUS : 0, obg)
            r_colour(old)
        elseif p > 0
            r_thickness(p)
            r_dash(ti.texture)
            r_box(bx, by, bw, bh, 0, NIL)
        end
        r_thickness(1)
        r_dash(NAME_none)
    end
    r_background(obg)

    return RedrawAreaGraphical(ti, a)
end

# PORT: textimage.c computeTextImage
@pce function computeTextImage(ti::TextImage)::status
    if notNil(ti.request_compute)
        fy = 0
        ty = 0
        fx = 100000
        tx = ti.w - TXT_X_MARGIN

        updateMapTextImage(ti)

        for line in 0:(ti.map.length - 1)
            ml = ti.map.lines[ti.map.skip + line + 1]
            cy = ml.y + ml.h

            if cy > ti.h - TXT_Y_MARGIN
                if fy != ty
                    ty = cy
                end
                break
            end

            if ml.changed >= 0
                if line == ti.map.length - 1           # last line
                    cy = ti.h - valInt(ti.pen)
                end

                if fy == ty
                    fy = ml.y
                    ty = cy
                else
                    ty = cy
                end

                cx = TXT_X_MARGIN                      # always repaint from left margin
                if cx < fx
                    fx = cx
                end

                ml.changed = -1
            end
        end

        @DEBUG NAME_text Cprintf(
            "changedImageGraphical(%s, %d, %d, %d, %d)\n", pp(ti), fx, fy, tx - fx, ty - fy
        )
        if ty > fy
            changedImageGraphical(ti, toInt(fx), toInt(fy), toInt(tx - fx), toInt(ty - fy))
        end

        @assign ti request_compute NIL
    end

    return SUCCEED
end

# ── CHANGING PARAMETERS ──────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c startTextImage
@pce function startTextImage(ti::TextImage, start::PceInt, skip::PceInt)::status
    map = ti.map

    if isDefault(skip)
        skip = ZERO
    end
    if isDefault(start)
        start = ti.start
    end

    if ti.start != start || map.skip != valInt(skip)
        @assign ti start start

        if map.skip != valInt(skip)
            el = map.length + map.skip
            y = TXT_Y_MARGIN

            map.skip = valInt(skip)

            for sl in 0:(el - 1)
                map.lines[sl + 1].y = y
                if sl >= map.skip
                    y += map.lines[sl + 1].h
                end
            end
        end

        return ChangedEntireTextImage(ti)
    end

    return SUCCEED
end

# PORT: textimage.c locate_screen_line
@pce function locate_screen_line(map::text_screen, pos::Int)::Int
    for i in 0:(map.skip + map.length - 1)
        if pos >= map.lines[i + 1].start && pos < map.lines[i + 1].var"end"
            return i
        end
    end

    return -1                                          # not in the map
end

# PORT: textimage.c copy_line_attributes
@pce function copy_line_attributes(from::text_line, to::text_line)::Nothing
    to.y = from.y
    to.h = from.h
    to.base = from.base
    to.length = from.length
    to.w = from.w
end

# PORT: textimage.c copy_line_chars
@pce function copy_line_chars(from::text_line, start::Int, to::text_line)::Nothing
    end_ = from.length + 1

    ensure_chars_line(to, end_)

    for i in start:(end_ - 1)
        assignChar(to.chars[i + 1], from.chars[i + 1])
    end
end

# PORT: textimage.c copy_line
@pce function copy_line(from::text_line, to::text_line)::Nothing
    copy_line_attributes(from, to)
    copy_line_chars(from, 0, to)
end

# PORT: textimage.c paragraph_start
@pce function paragraph_start(ti::TextImage, pos::Int)::Int
    eof = Ref(0)

    scan = (ti.scan::ScanFunction).f
    index = callField(Int, scan, ti.text, pos - 1, -1, TEXT_SCAN_FOR, EL, eof)

    return eof[] != 0 ? index : index + 1
end

# PORT: textimage.c shift_lines_down
@pce function shift_lines_down(map::text_screen, from::Int, n::Int)::Nothing
    if map.skip + map.length + n > map.allocated
        ensure_lines_screen(map, map.skip + map.length + n)
    end

    for i in (map.skip + map.length + n - 1):-1:(n + from)
        fl = map.lines[i - n + 1]
        tl = map.lines[i + 1]

        copy_line(fl, tl)
        tl.start = fl.start
        tl.var"end" = fl.var"end"
        tl.w = fl.w
        tl.changed = fl.changed
    end

    map.length += n
end

# PORT: textimage.c clip_to_eof
# SYNC: 11.1.0 xpce ad7dc10b5
"""
If pos is beyond the end of the text, return the position of the last character. Without this, centering a position beyond the end never
finds its line and fills the map with the entire text.
"""
@pce function clip_to_eof(map::text_screen, pos::Int)::Int
    for i in 0:(map.skip + map.length - 1)
        l = map.lines[i + 1]

        if l.ends_because & END_EOF != 0 && pos >= l.var"end"
            return l.var"end" > l.start ? l.var"end" - 1 : l.start
        end
    end

    return pos
end

# PORT: textimage.c center_from_screen
@pce function center_from_screen(ti::TextImage, pos::Int, line::Int)::status
    map = ti.map
    l = locate_screen_line(map, pos)

    if l >= 0 && l >= line
        startline = l - line
        skip = 0

        while startline > 0 && map.lines[startline].ends_because & END_NL == 0
            startline -= 1
            skip += 1
        end
        @DEBUG NAME_center Cprintf(
            "Start at %ld; skip = %d\n", map.lines[startline + 1].start, skip
        )

        startTextImage(ti, toInt(map.lines[startline + 1].start), toInt(skip))

        return SUCCEED
    end

    @DEBUG NAME_center Cprintf("Out of screen: l = %d\n", l)
    return FAIL
end

# PORT: textimage.c centerTextImage
@pce function centerTextImage(ti::TextImage, position::PceInt, screen_line::PceInt)::status
    pos = valInt(position)
    map = ti.map

    ComputeGraphical(ti)
    line = isDefault(screen_line) ? div(ti.map.length, 2) : valInt(screen_line) - 1
    if line < 0
        line = 0
    end

    @DEBUG NAME_center writef("%s: center %d at line %d\n", ti, position, toInt(line))

    # Info on the screen: simple
    if center_from_screen(ti, pos, line)
        return SUCCEED
    else
        here = pos

        map.length = map.skip = 0                      # empty the map
        ChangedEntireTextImage(ti)                     # recompute next time

        while (start = paragraph_start(ti, here)) > 0
            idx = start
            ln = 0

            @DEBUG NAME_center Cprintf("ParStart = %ld\n", start)
            while true
                shift_lines_down(map, ln, 1)
                idx = fill_line_textimage(ti, ln, idx, 0)
                @DEBUG NAME_center Cprintf("Filled line %d to %ld\n", ln - 1, idx)
                idx <= here || break
                at_eof = ti.map.lines[ln + 1].ends_because & END_EOF != 0
                ln += 1
                at_eof && break
            end

            pos = clip_to_eof(map, pos)                # SYNC: 11.1.0 xpce ad7dc10b5
            center_from_screen(ti, pos, line) && return SUCCEED

            here = start - 1
        end

        return startTextImage(ti, ZERO, ZERO)          # best we can do
    end
end

# PORT: textimage.c getStartTextImage
@pce function getStartTextImage(ti::TextImage, line::PceInt)::PceInt
    ln = isDefault(line) ? 1 : valInt(line)
    map = ti.map
    tl = S_textimage.getStartTextImage_tl

    ComputeGraphical(ti)

    if ln >= 0
        ln -= 1
    else
        ln += map.length
    end

    @DEBUG NAME_start Cprintf("Looking for start of line %d\n", ln)

    if ln < 0
        if -ln <= map.skip
            return toInt(map.lines[map.skip + ln + 1].start)
        else
            here = map.lines[1].start

            ln = -ln - map.skip                        # lines before idx
            while true
                idx = start = paragraph_start(ti, here - 1)
                @DEBUG NAME_start Cprintf("start = %ld; here = %ld\n", start, here)
                while true
                    idx = do_fill_line(ti, tl, idx)
                    @DEBUG NAME_start Cprintf("line to %ld; ln = %d\n", idx, ln)
                    ln -= 1
                    ln == 0 && return toInt(idx)
                    idx < here || break
                end
                here = start
                start > 0 || break
            end

            return ZERO                                # start of buffer
        end
    elseif ln >= map.length
        li = map.skip + map.length - 1
        idx = li >= 0 ? map.lines[li + 1].start : 0

        ln -= map.length - 1
        while ln > 0
            @DEBUG NAME_start Cprintf("ln = %d; idx = %ld\n", ln, idx)

            idx = do_fill_line(ti, tl, idx)
            tl.ends_because & END_EOF != 0 && break
            ln -= 1
        end

        return toInt(idx)
    end

    return toInt(map.lines[map.skip + ln + 1].start)
end

# PORT: textimage.c wrapTextImage
@pce function wrapTextImage(ti::TextImage, wrap::Name)::status
    if ti.wrap != wrap
        @assign ti wrap wrap
        ChangedEntireTextImage(ti)
    end

    return SUCCEED
end

# PORT: textimage.c backgroundTextImage
@pce function backgroundTextImage(ti::TextImage, bg::PceAny)::status
    if ti.background != bg
        @assign ti background bg
        changedEntireImageGraphical(ti)                # only visual effect
    end

    return SUCCEED
end

# PORT: textimage.c tabDistanceTextImage
@pce function tabDistanceTextImage(ti::TextImage, tab::PceInt)::status
    if ti.tab_distance != tab
        @assign ti tab_distance tab
        ChangedEntireTextImage(ti)
    end

    return SUCCEED
end

# PORT: textimage.c tabStopsTextImage
"""
The lines laid out with the old tab stops must be laid out again, or they keep showing them until something else changes them.
"""
@pce function tabStopsTextImage(ti::TextImage, v::PceVector)::status
    if notNil(v)
        for i in 1:valInt(v.size)
            s = checkType(getElementVector(v, toInt(i)), GD.TypeInt, NIL)

            s === nothing && return errorPce(v, NAME_elementType, toInt(i), GD.TypeInt)
            elementVector(v, toInt(i), s)
        end
    end

    @assign ti tab_stops v
    return ChangedEntireTextImage(ti)
end

# PORT: textimage.c geometryTextImage
@pce function geometryTextImage(
    ti::TextImage, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    # C's macro Changed()
    if (notDefault(w) && w != ti.area.w) || (notDefault(h) && h != ti.area.h)      # resize
        geometryGraphical(ti, x, y, w, h)
        ti.w = valInt(ti.area.w)
        ti.h = valInt(ti.area.h)
        ChangedEntireTextImage(ti)
    else
        geometryGraphical(ti, x, y, DEFAULT, DEFAULT)  # move only
    end

    return SUCCEED
end

# ── GET ATTRIBUTES ───────────────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c getWidthTextImage
@pce function getWidthTextImage(ti::TextImage)::PceInt
    return toInt(ti.w)
end

# PORT: textimage.c getHeightTextImage
@pce function getHeightTextImage(ti::TextImage)::PceInt
    return toInt(ti.h)
end

# PORT: textimage.c getViewTextImage
@pce function getViewTextImage(ti::TextImage)::PceInt
    return sub(ti.var"end", ti.start)
end

# ── PRECISE SCROLL SUPPORT ───────────────────────────────────────────────────────────────────────────────

# PORT: textimage.c MAXPLINES
const MAXPLINES = 1000

# PORT: textimage.c pline
mutable struct pline
    y::Int                          # y of the physical line
    start::Int                      # start index
end

# PORT: textimage.c tmpLine
@pce function tmpLine()::text_line
    tmp = S_textimage.tmpLine_tmp

    if isempty(tmp.chars)
        tmp.chars = alloc_chars(80)
        tmp.allocated = 80
    end

    return tmp
end

# PORT: textimage.c bubbleScrollBarTextImage
@pce function bubbleScrollBarTextImage(ti::TextImage, sb::ScrollBar)::status
    tmp = tmpLine()
    index = 0
    start = -1
    view_ = ti.h - 2 * TXT_Y_MARGIN
    len = 0
    y = 0

    ti.rewind !== nothing &&
        callField(Nothing, (ti.rewind::RewindFunction).f, ti.text)

    while true
        if start < 0 && index >= valInt(ti.start)
            start = y
        end

        next_index = do_fill_line(ti, tmp, index)
        y += tmp.h
        index = next_index

        if tmp.ends_because & END_EOF != 0
            len = y
            break
        end
    end

    return bubbleScrollBar(sb, toInt(len), toInt(start), toInt(view_))
end

# PORT: textimage.c make_pline_map
@pce function make_pline_map(ti::TextImage, lines::Vector{pline}, size::Ref{Int})::status
    tmp = tmpLine()
    index = 0
    y = 0
    mx = size[]

    ti.rewind !== nothing &&
        callField(Nothing, (ti.rewind::RewindFunction).f, ti.text)

    line = 0
    while line < mx - 1
        lines[line + 1].y = y
        lines[line + 1].start = index
        index = do_fill_line(ti, tmp, index)
        y += tmp.h

        if tmp.ends_because & END_EOF != 0
            line += 1
            size[] = line
            lines[line + 1].y = y + tmp.h
            return SUCCEED
        end
        line += 1
    end

    return FAIL
end

# PORT: textimage.c backwards_filled_line
"Find filled line starting `lines` screenlines before `here`."
@pce function backwards_filled_line(
    ti::TextImage, l::text_line, here::Int, lines::Int
)::status
    while here > 0
        idx0 = paragraph_start(ti, here - 1)

        i = 0
        idx = idx0
        while true
            idx = do_fill_line(ti, l, idx)
            i += 1
            l.var"end" >= here && break
        end

        if i == lines && i == 1                        # common case
            return SUCCEED
        elseif i >= lines
            n = i + 1 - lines

            idx = idx0
            while n > 0
                n -= 1
                idx = do_fill_line(ti, l, idx)
            end

            return SUCCEED
        else
            lines -= i
            here = idx0
        end
    end

    do_fill_line(ti, l, 0)
    return FAIL
end

# PORT: textimage.c backwards_filled_line_from_dy
@pce function backwards_filled_line_from_dy(
    ti::TextImage, l::text_line, here::Int, dy::Int
)::status
    while here > 0
        idx0 = paragraph_start(ti, here - 1)

        sy = 0
        idx = idx0
        while true                                     # Height of the paragraph
            idx = do_fill_line(ti, l, idx)
            sy += l.h
            l.var"end" >= here && break
        end

        if sy >= dy                                    # somewhere here
            skip = sy - dy

            idx = idx0
            while skip > 0
                idx = do_fill_line(ti, l, idx)
                skip -= l.h
            end

            return SUCCEED
        else
            dy -= sy
            here = idx0
        end
    end

    do_fill_line(ti, l, 0)
    return FAIL
end

# PORT: textimage.c ensure_enough_visible
"""
Ensure there is enough to see. We assume 1/3-th of the screen or 1 line for very small screens will suffice.
"""
@pce function ensure_enough_visible(ti::TextImage, here::Int)::Int
    minv = div(ti.h - 2 * TXT_Y_MARGIN, 3)
    l = tmpLine()
    v = 0
    idx = here

    while true
        idx = do_fill_line(ti, l, idx)
        v += l.h

        if v >= minv
            return here
        end

        if l.ends_because & END_EOF != 0
            end_ = l.start + l.length

            backwards_filled_line_from_dy(ti, l, end_, minv)
            return l.start
        end
    end
end

# PORT: textimage.c getScrollStartTextImage
@pce function getScrollStartTextImage(
    ti::TextImage, dir::Name, unit::Name, amount::PceInt
)::PceInt
    if unit == NAME_file
        if dir == NAME_goto
            lines = pline[pline(0, 0) for _ in 1:MAXPLINES]
            count_ = Ref(MAXPLINES)
            wh = ti.h - 2 * TXT_Y_MARGIN
            l = 0

            make_pline_map(ti, lines, count_) || return nothing
            h = lines[count_[] + 1].y

            if h > wh
                yt = div((h - wh) * valInt(amount), 1000)

                while l < count_[]
                    lines[l + 1].y >= yt && break
                    l += 1
                end
            else
                return ZERO
            end

            return toInt(lines[l + 1].start)
        end
    else
        tl = tmpLine()

        if unit == NAME_line
            n = valInt(amount)

            if dir == NAME_forwards
                idx = valInt(ti.start)

                while n > 0
                    n -= 1
                    idx = do_fill_line(ti, tl, idx)
                    tl.ends_because & END_EOF != 0 && break
                end
            else                                       # scrolling up
                backwards_filled_line(ti, tl, valInt(ti.start), n)
                idx = tl.start
            end
        else                                           # if ( unit == NAME_page )
            dy = div((ti.h - 2 * TXT_Y_MARGIN) * valInt(amount), 1000)

            idx = valInt(ti.start)

            if dir == NAME_forwards
                while dy > 0
                    next = do_fill_line(ti, tl, idx)
                    tl.ends_because & END_EOF != 0 && break
                    dy -= tl.h
                    dy <= 0 && idx != valInt(ti.start) && break
                    idx = next
                end
            else
                backwards_filled_line_from_dy(ti, tl, idx, dy)
                idx = tl.start
            end
        end

        if idx < 0
            idx = 0
        else
            idx = ensure_enough_visible(ti, idx)
        end

        return toInt(idx)
    end

    return nothing
end

# PORT: textimage.c getUpDownColumnTextImage
"""
Get desired cursor position for moving a line up or down. This is used in word-wrap mode to get natural behaviour of the cursor up/down
arrow.
"""
@pce function getUpDownColumnTextImage(ti::TextImage, here::PceInt)::PceInt
    cx, cy = Ref(0), Ref(0)

    if get_xy_pos(ti, here, cx, cy)
        l = ti.map.lines[cy[] + ti.map.skip]
        tc = l.chars[cx[]]

        return toInt(trunc(Int, tc.x))
    end

    return nothing
end

# PORT: textimage.c getUpDownCursorTextImage
"""
Support cursor up/down movement for editors using long paragraph and in word-wrap mode. This is pretty tricky. Unlike the above stuff,
we use this routine independent from the size of the buffer, so we cannot afford scanning the whole buffer.

We assume the cursor is at this moment on the screen. If not, the editor will fall back to ->next_line, based on the represented text.
If it is, we deduce the X and Y of the characters and look N lines up/down. If this happens to be on the screen, we are lucky.
Otherwise we have to format the bits and pieces just off the screen, to determine the proper location. Going down, this is easy again.
Going up we will go back paragraph-by-paragraph and count the number of lines before the screen. If we are far enough back, we go
forward to include the proper location.
"""
@pce function getUpDownCursorTextImage(
    ti::TextImage, here::PceInt, updown::PceInt, column::PceInt
)::PceInt
    cx, cy = Ref(0), Ref(0)                            # grid x-y
    ud = valInt(updown)

    if get_xy_pos(ti, here, cx, cy)
        ly = cy[] - 1 + ti.map.skip
        l = ti.map.lines[ly + 1]
        x = isDefault(column) ? trunc(Int, l.chars[cx[]].x) : valInt(column)       # pixel-x

        ly += ud
        if ly < 0                                      # before the screen
            start = ti.map.lines[1].start
            idx = start
            found = false
            l = tmpLine()

            while true
                h = idx = paragraph_start(ti, idx)

                n = 0
                while h < start                        # count screen-lines
                    h = do_fill_line(ti, l, h)
                    l.ends_because & END_EOF != 0 && break         # should not happen
                    n += 1
                end

                if n >= -ly
                    n += ly

                    h = idx
                    while n >= 0
                        n -= 1
                        h = do_fill_line(ti, l, h)
                    end

                    found = true                       # C: goto out
                    break
                end

                idx -= 1
                idx < 0 && break
            end

            found || do_fill_line(ti, l, 0)
        elseif ly >= ti.map.length                     # after the screen
            idx = valInt(ti.var"end")
            n = ly - (ti.map.length - 1)

            l = tmpLine()
            while n > 0
                n -= 1
                idx = do_fill_line(ti, l, idx)
                l.ends_because & END_EOF != 0 && break
            end
        else                                           # on the screen
            l = ti.map.lines[ly + 1]
        end

        # fix the X-location
        i = 0
        while i < l.length
            l.chars[i + 2].x > x && break
            i += 1
        end

        return toInt(l.start + l.chars[i + 1].index)
    end

    return nothing
end

# PORT: textimage.c getBeginningOfLineCursorTextImage
@pce function getBeginningOfLineCursorTextImage(ti::TextImage, here::PceInt)::PceInt
    cx, cy = Ref(0), Ref(0)

    if get_xy_pos(ti, here, cx, cy)
        l = ti.map.lines[cy[] + ti.map.skip]

        return toInt(l.start)
    end

    return nothing
end

# PORT: textimage.c getEndOfLineCursorTextImage
@pce function getEndOfLineCursorTextImage(ti::TextImage, here::PceInt)::PceInt
    cx, cy = Ref(0), Ref(0)

    if get_xy_pos(ti, here, cx, cy)
        l = ti.map.lines[cy[] + ti.map.skip]

        return toInt(l.var"end" - 1)
    end

    return nothing
end

# PORT: textimage.c ensureVisibleTextImage
"""
See whether we can make caret part of the screen by scrolling at most one screen-line up or down. For up we start filling out the
physical line before the screen. For down we fill the next line. If caret is on this line we discard the first N-lines to free up
enough space for the line.
"""
@pce function ensureVisibleTextImage(ti::TextImage, caret::PceInt)::status
    here = valInt(caret)

    if here < valInt(ti.start)
        idx = paragraph_start(ti, valInt(ti.start) - 1)

        if here >= idx
            l = tmpLine()

            while true
                next = do_fill_line(ti, l, idx)
                l.ends_because & END_EOF != 0 && return FAIL       # should not happen
                if here >= idx && here < next
                    return startTextImage(ti, toInt(idx), ZERO)
                end
                idx = next
            end
        end
    else
        ComputeGraphical(ti)

        if here >= valInt(ti.var"end") && ti.eof_in_window == OFF
            l = tmpLine()

            next = do_fill_line(ti, l, valInt(ti.var"end"))
            if here < next || l.ends_because & END_EOF != 0        # shift one at most
                last_ = ti.map.lines[ti.map.length]
                yt = last_.y + last_.h + l.h
                yshift = yt - (ti.h - 2 * TXT_Y_MARGIN)

                for f in (ti.map.skip):(ti.map.length - 1)
                    if ti.map.lines[f + 1].y >= yshift
                        return startTextImage(ti, toInt(ti.map.lines[f + 1].start), ZERO)
                    end
                end
            end
        else
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: textimage.c elevationTextImage
@pce function elevationTextImage(ti::TextImage, z::Elevation)::status
    if ti.elevation != z
        @assign ti elevation z
        if notNil(z)
            @assign ti pen absInt(z.height)
        end
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: textimage.c T_center as T_center_textimage
const T_center_textimage = ["index=int", "line=[int]"]
# PORT: textimage.c T_start as T_start_textimage
const T_start_textimage = ["start=[int]", "skip_lines=[int]"]
# PORT: textimage.c T_initialise as T_initialise_textimage
const T_initialise_textimage = ["text=object", "width=int", "height=int"]
# PORT: textimage.c T_geometry as T_geometry_textimage
const T_geometry_textimage = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# Instance Variables

# PORT: textimage.c var_textImage
const var_textImage = vardecl[
    IV(NAME_text, "object", IV_GET,
        NAME_storage, "Source of the text"),
    SV(NAME_background, "[colour]", IV_GET | IV_STORE, backgroundTextImage,
        NAME_appearance, "Background colour"),
    IV(NAME_start, "int", IV_NONE,
        NAME_scroll, "Index of first character displayed"),
    IV(NAME_end, "int", IV_GET,
        NAME_scroll, "Index of last character displayed"),
    SV(NAME_wrap, "{none,character,word}", IV_GET | IV_STORE, wrapTextImage,
        NAME_appearance, "Wrap mode for long lines"),
    SV(NAME_tabDistance, "int", IV_GET | IV_STORE, tabDistanceTextImage,
        NAME_appearance, "Pixel distance between tab stops"),
    SV(NAME_tabStops, "vector*", IV_GET | IV_STORE, tabStopsTextImage,
        NAME_appearance, "Vector of tab-stops in pixels"),
    IV(NAME_pointed, "graphical*", IV_GET,
        NAME_event, "Graphical under the pointer"),
    IV(NAME_eofInWindow, "bool", IV_GET,
        NAME_repaint, "Is end-of-file inside window?"),
    SV(NAME_elevation, "elevation*", IV_GET | IV_STORE, elevationTextImage,
        NAME_appearance, "Elevation of the area"),
    IV(NAME_width, "alien:int", IV_NONE,
        NAME_area, "Width of the image"),
    IV(NAME_height, "alien:int", IV_NONE,
        NAME_area, "Height of the image"),
    IV(NAME_changeStart, "alien:int", IV_NONE,
        NAME_repaint, "Start of changes (character index)"),
    IV(NAME_changeEnd, "alien:int", IV_NONE,
        NAME_repaint, "End of changes (character index)"),
    IV(NAME_inserted, "alien:int", IV_NONE,
        NAME_repaint, "How much text was inserted/deleted"),
    IV(NAME_seek, "alien:SeekFunction", IV_NONE,
        NAME_internal, "C-Function to seek to a position"),
    IV(NAME_scan, "alien:ScanFunction", IV_NONE,
        NAME_internal, "C-Function to scan for a syntactical category"),
    IV(NAME_fetch, "alien:FetchFunction", IV_NONE,
        NAME_internal, "C-function to fetch next character from source"),
    IV(NAME_MarginFunction, "alien:MarginFunction", IV_NONE,
        NAME_internal, "C-function to fetch margins from source"),
    IV(NAME_RewindFunction, "alien:RewindFunction", IV_NONE,
        NAME_internal, "C-function to rewind input"),
    IV(NAME_map, "alien:TextScreen", IV_NONE,
        NAME_cache, "2-dimensional map of source")
]

# Send Methods

# PORT: textimage.c send_textImage
const send_textImage = senddecl[
    SM(NAME_compute, 0, nothing, computeTextImage,
        DEFAULT, "Recompute text-image if necessary"),
    SM(NAME_reset, 0, nothing, resetTextImage,
        DEFAULT, "Reset <-pointed after an abort"),
    SM(NAME_event, 1, "event", eventTextImage,
        DEFAULT, "Forward event to included graphicals"),
    SM(NAME_geometry, 4, T_geometry_textimage, geometryTextImage,
        DEFAULT, "Change image geometry"),
    SM(NAME_initialise, 3, T_initialise_textimage, initialiseTextImage,
        DEFAULT, "Create from source, width and height"),
    SM(NAME_unlink, 0, nothing, unlinkTextImage,
        DEFAULT, "Reclaim private allocated data"),
    SM(NAME_dumpMap, 0, nothing, dumpMapTextImage,
        NAME_debugging, "Dump map of the screen"),
    SM(NAME_center, 2, T_center_textimage, centerTextImage,
        NAME_scroll, "Scroll to place index at given line"),
    SM(NAME_start, 2, T_start_textimage, startTextImage,
        NAME_scroll, "Set start of screen and screenlines to skip")
]

# Get Methods

# PORT: textimage.c get_textImage
const get_textImage = getdecl[
    GM(NAME_height, 0, "int", nothing, getHeightTextImage,
        NAME_area, "Height of the image"),
    GM(NAME_width, 0, "int", nothing, getWidthTextImage,
        NAME_area, "Width of the image"),
    GM(NAME_index, 1, "int", "event", getIndexTextImage,
        NAME_event, "Character index from event (position)"),
    GM(NAME_line, 1, "int", "int", getLineTextImage,
        NAME_scroll, "Window line (row) from character index"),
    GM(NAME_lines, 0, "int", nothing, getLinesTextImage,
        NAME_scroll, "Number of lines visible"),
    GM(NAME_start, 1, "line=int", "index=[int]", getStartTextImage,
        NAME_scroll, "Character index for start of screenline"),
    GM(NAME_displayedCursor, 0, "cursor*", nothing, getDisplayedCursorTextImage,
        NAME_cursor, "Currently displayed cursor"),
    GM(NAME_view, 0, "int", nothing, getViewTextImage,
        NAME_scroll, "Number of characters visible"),
    GM(NAME_characterPosition, 1, "point", "int", getCharacterPositionTextImage,
        NAME_compute, "X,BaseLine of character by index")
]

# Resources

# PORT: textimage.c rc_textImage
const rc_textImage = classvardecl[
    RC(NAME_background, "colour",
        "ui_window_background",
        "Background colour for the text"),
    RC(NAME_accentColour, "colour", "ui_accent",
        "Colour of the outline if the editor or list has the focus"),
    RC(NAME_borderColour, "colour", "ui_separator",
        "Colour of the outline if <-elevation is not @nil"),
    RC(NAME_elevation, "elevation*", "1",
        "Not @nil: draw a flat outline in border_colour"),
    RC(NAME_tabDistance, "int", "64",
        "Tabstop interval (pixels)"),
    RC(NAME_wrap, "{none,character,word}", "character",
        "Wrap unit for long lines"),
    RC(NAME_colour, RC_REFINE, "ui_window_foreground", nothing)
]

# Class Declaration

# PORT: textimage.c textImage_termnames
const textImage_termnames = [NAME_text, NAME_width, NAME_height]

# PORT: textimage.c textImage_decls
const textImage_decls = ClassDecl(
    var_textImage, send_textImage, get_textImage, rc_textImage, 3, textImage_termnames
)

# PORT: textimage.c makeClassTextImage
@pce function makeClassTextImage(class::Class)::status
    declareClass(class, textImage_decls)

    setCloneFunctionClass(class, SendFunc(cloneTextImage))
    setLoadStoreFunctionClass(class, SendFunc(loadTextImage), SendFunc(storeTextImage))
    setRedrawFunctionClass(class, SendFunc(RedrawAreaTextImage))
    solidClass(class, ON)
    cloneStyleVariableClass(class, NAME_image, NAME_nil)
    cloneStyleVariableClass(class, NAME_changedArea, NAME_nil)
    saveStyleVariableClass(class, NAME_image, NAME_nil)
    saveStyleVariableClass(class, NAME_changedArea, NAME_nil)

    return SUCCEED
end
