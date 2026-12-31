# UPSTREAM: swipl-devel packages/xpce/src/box/parbox.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2013, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── CREATE ───────────────────────────────────────────────────────────────────────────

# C's getNaturalWidthParBox and its row of the class stand in `#if 0`: not compiled, not here.

# PORT: parbox.c initialiseParBox
@pce function initialiseParBox(
    pb::ParBox, width::PceInt, alignment::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    initialiseDevice(pb)

    obtainClassVariablesObject(pb)
    @assign pb content newObject(GD.ClassVector)

    notDefault(alignment) && @assign pb alignment alignment
    notDefault(width) && @assign pb line_width width

    @assign pb sel_start_box NIL
    @assign pb sel_start_char NIL
    @assign pb sel_end_box NIL
    @assign pb sel_end_char NIL
    @assign pb sel_mark_box NIL
    @assign pb sel_mark_char NIL

    for i in 1:argc
        appendParBox(pb, argv[i])
    end

    return SUCCEED
end

# ── CONTENT ──────────────────────────────────────────────────────────────────────────

# PORT: parbox.c appendParBox
@pce function appendParBox(pb::ParBox, hb::HBox)::status
    appendVector(pb.content, 1, PceAny[hb])

    if instanceOfObject(hb, GD.ClassGrBox)
        grb = GrBox(hb)

        deviceGraphical(grb.graphical, pb)
        DisplayedGraphical(grb.graphical, ON)
    end

    return requestComputeGraphical(pb, DEFAULT)
end

# PORT: parbox.c clearParBox
@pce function clearParBox(pb::ParBox)::status
    clearVector(pb.content)

    return clearDevice(pb, NAME_erase)
end

# PORT: parbox.c makeDefaultSpace
@pce function makeDefaultSpace(refbox::TBox, style::Style)::Union{Nothing, HBox}
    if notNil(refbox)
        hb = getPCE(refbox, NAME_space)
        hb !== nothing && return hb
    end

    if notDefault(style) && notDefault(style.font)
        f::PceAny = style.font
    else
        f = getClassVariableValueClass(GD.ClassTBox, NAME_font)
    end

    return getSpaceHBoxFont(f)
end

# PORT: parbox.c cdataParBox
@pce function cdataParBox(
    pb::ParBox, cdata::StringObj, style::Style, space::HBox, ignore_blanks::Name
)::status
    text = cdata.data
    here = 0
    end_ = text.s_size
    refbox::PceAny = NIL

    if ignore_blanks == NAME_leading || ignore_blanks == NAME_both
        while here < end_ && iswspace(str_fetch(text, here))
            here += 1
        end
    end
    if ignore_blanks == NAME_trailing || ignore_blanks == NAME_both
        while end_ > here && iswspace(str_fetch(text, end_ - 1))
            end_ -= 1
        end
    end

    while here < end_
        if iswspace(str_fetch(text, here))
            while here < end_ && iswspace(str_fetch(text, here))
                here += 1
            end

            isDefault(space) && (space = makeDefaultSpace(refbox, style))

            appendParBox(pb, space)                        # send?
        else
            start = here

            while here < end_ && !iswspace(str_fetch(text, here))
                here += 1
            end

            s = PceString()
            str_cphdr(s, text)
            s.s_size = here - start
            s.offset = text.offset + start
            if isstrA(text)
                s.s_textA = text.s_textA
            else
                s.s_textW = text.s_textW
            end

            n = StringToName(s)

            refbox = newObject(GD.ClassTBox, n, style)
            appendParBox(pb, refbox)
        end
    end

    return SUCCEED
end

# ── LOW-LEVEL DATA ───────────────────────────────────────────────────────────────────

# PORT: parbox.c MAXPENDINGGR
const MAXPENDINGGR = 10            # aligned graphicals pending
# PORT: parbox.c GR_SEP
const GR_SEP = 5                   # distance from aligned graphical

# PORT: parbox.c PC_GRAPHICAL
const PC_GRAPHICAL = 0x01          # contains a graphics
# PORT: parbox.c PC_ALIGNED_GR
const PC_ALIGNED_GR = 0x02         # left/right aligned graphical
# PORT: parbox.c PC_PLACED
const PC_PLACED = 0x04             # we already placed the graphical
# PORT: parbox.c PC_GRMASK
const PC_GRMASK = PC_GRAPHICAL | PC_ALIGNED_GR

# PORT: parbox.c shape_cell
struct shape_cell
    start_y::Int
    end_y::Int
    x::Int
end
# DIVERGES: C's cells start with what the stack holds, forced; here a cell that is not filled
# bounds no line
shape_cell() = shape_cell(INT_MAX, 0, 0)

# PORT: parbox.c parshape
mutable struct parshape
    parbox::Union{Nothing, ParBox} # Box we are working on
    line_width::Int                # full width of the line
    ln::Int                        # # in left-queue
    rn::Int                        # # in right queue
    left::Vector{shape_cell}
    right::Vector{shape_cell}
end
# DIVERGES: more than C's MAXPENDINGGR cells, forced: add_left_margin() moves cells to behind
# the filled ones
parshape() = parshape(
    nothing,
    0,
    0,
    0,
    [shape_cell() for _ in 1:(2 * MAXPENDINGGR + 2)],
    [shape_cell() for _ in 1:(2 * MAXPENDINGGR + 2)]
)

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# PORT: parbox.c drawHBox
@pce function drawHBox(
    hb::HBox, x::Int, y::Int, w::Int, line::parline, a::Area,
    sel_from::Int, sel_to::Int, sel_style::Style, in_sel::Bool
)::Nothing
    if instanceOfObject(hb, GD.ClassTBox)
        drawTBoxSel(hb, x, y, w, line, sel_from, sel_to, sel_style)
    else
        ly = y - line.ascent
        lh = line.ascent + line.descent

        if in_sel && notNil(sel_style) && notDefault(sel_style.background)
            r_fill(x, ly, w, lh, sel_style.background)
        else
            r_clear(x, ly, w, lh)
        end

        if instanceOfObject(hb, GD.ClassGrBox)
            gr = GrBox(hb).graphical

            gr.displayed == ON && RedrawArea(gr, a)
        end
    end
    return nothing
end

# PORT: parbox.c RedrawAreaParBox
@pce function RedrawAreaParBox(pb::ParBox, a::Area)::status
    w = valInt(pb.line_width)
    y = 0
    ctx = device_draw_context(ZERO, ZERO, ZERO, ZERO)
    l = parline()
    shape = parshape()

    init_shape(shape, pb, w)
    @DEBUG NAME_parbox begin
        a2 = pb.area

        r_fill(
            valInt(a2.x), valInt(a2.y), valInt(a2.w), valInt(a2.h),
            newObject(GD.ClassColour, CtoName("light_blue"))
        )
    end

    if EnterRedrawAreaDevice(pb, a, ctx)
        here = valInt(getLowIndexVector(pb.content))
        ay = valInt(a.y)                                   # start of redraw area
        zy = ay + valInt(a.h)                              # end of it
        has_sel = notNil(pb.sel_start_box)
        sb = sc = eb = ec = 0
        sel_style::PceAny = NIL

        if has_sel
            sb = valInt(pb.sel_start_box)
            sc = valInt(pb.sel_start_char)
            eb = valInt(pb.sel_end_box)
            ec = valInt(pb.sel_end_char)
            sel_style = getClassVariableValueObject(pb, NAME_selectionStyle)
            sel_style === nothing && (sel_style = NIL)
        end

        while here <= valInt(getHighIndexVector(pb.content)) && y < zy
            line_start = here

            l.x = 0
            l.y = y
            l.w = w
            l.size = MAXHBOXES
            here = fill_line_parbox(pb, line_start, l, shape, false)
            l.shape_graphicals != 0 && push_shape_graphicals(l, shape)

            if y + l.ascent + l.descent < valInt(a.y)
                y += l.ascent + l.descent                  # above display
                continue
            end
            justify_line(l, pb.alignment)

            y += l.ascent                                  # the baseline

            for i in 0:(l.size - 1)
                pc = l.hbox[i + 1]
                gi = line_start + i
                sel_from = sel_to = 0
                in_sel = false

                if has_sel && gi >= sb && gi <= eb
                    in_sel = true
                    if instanceOfObject(pc.box, GD.ClassTBox)
                        len = TBox(pc.box).text.data.s_size
                        sel_from = gi == sb ? sc : 0
                        sel_to = gi == eb ? ec : len
                    end
                end
                drawHBox(
                    pc.box, pc.x, y, pc.w, l, a, sel_from, sel_to, sel_style, in_sel
                )
            end

            if l.size != 0
                pc = l.hbox[l.size]
                r_clear(pc.x + pc.w, l.y, l.x + l.w - pc.x + pc.w, l.ascent + l.descent)
            else
                r_clear(l.x, l.y, l.w, l.ascent + l.descent)
            end

            y += l.descent
        end

        ExitRedrawAreaDevice(pb, a, ctx)
    end

    return RedrawAreaGraphical(pb, a)
end

# PORT: parbox.c getAscentParBox
@pce function getAscentParBox(pb::ParBox)::Num
    w = valInt(pb.line_width)
    shape = parshape()
    l = parline()

    init_shape(shape, pb, w)
    l.x = 0
    l.w = w
    l.size = MAXHBOXES
    fill_line_parbox(pb, valInt(getLowIndexVector(pb.content)), l, shape, false)

    return toNum(l.ascent)
end

# ── LOCATIONS AND EVENTS ─────────────────────────────────────────────────────────────

# PORT: parbox.c locate_event_parbox
"""
Locate the (hbox-index, char-in-tbox) under an event. The char index is the offset within
the tbox text under the click, or 0 when the cell is not a tbox. Returns true if the event
lies on a cell.
"""
@pce function locate_event_parbox(
    pb::ParBox, ev::EventObj, box_out::Ref{Int}, char_out::Ref{Int}
)::Bool
    X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
    local pc::parcell
    i = 0

    box_out[] = 0
    char_out[] = 0

    if get_xy_event(ev, pb, OFF, X, Y)
        ex = valInt(X[])
        ey = valInt(Y[])
        w = valInt(pb.line_width)
        y = 0
        l = parline()
        shape = parshape()
        content = pb.content.elements                      # content[here]: C's elements - 1
        here = valInt(getLowIndexVector(pb.content))
        hi = valInt(getHighIndexVector(pb.content))

        init_shape(shape, pb, w)

        while here <= hi
            l.x = 0
            l.y = y
            l.w = w
            l.size = MAXHBOXES
            h2 = fill_line_parbox(pb, here, l, shape, false)
            if l.shape_graphicals != 0
                g = 0

                i = 0
                while i < l.size
                    pc = l.hbox[i + 1]
                    if pc.flags & PC_ALIGNED_GR != 0
                        gr = GrBox(pc.box).graphical

                        if ex > valInt(gr.area.x) &&
                            ex < valInt(gr.area.x) + valInt(gr.area.w) &&
                            ey > valInt(gr.area.y) &&
                            ey < valInt(gr.area.y) + valInt(gr.area.h)
                            @goto found
                        end
                        g += 1
                        g == l.shape_graphicals && break   # no more
                    end
                    i += 1
                end

                push_shape_graphicals(l, shape)
            end

            if y + l.ascent + l.descent < ey
                y += l.ascent + l.descent                  # before event
                here = h2
                continue
            end
            justify_line(l, pb.alignment)

            i = 0
            while i < l.size
                pc = l.hbox[i + 1]
                if pc.flags & PC_ALIGNED_GR == 0 &&        # check?
                    ex > pc.x && ex <= pc.x + pc.w
                    @goto found
                end
                i += 1
            end

            return false
        end

        return false

        # C jumps into the loop above
        @label found
        chr = 0
        here += i
        @pceassert EQ((content::Vector{PceAny})[here], pc.box)
        if instanceOfObject(pc.box, GD.ClassTBox)
            tb = TBox(pc.box)
            f = getFontTBox(tb)
            len = tb.text.data.s_size

            chr = str_x_to_index(tb.text.data, 0, len, f, ex - pc.x, 1)
        end
        box_out[] = here
        char_out[] = chr
        return true
    end

    return false
end

# PORT: parbox.c getLocateEventParBox
@pce function getLocateEventParBox(pb::ParBox, ev::EventObj)::PceInt
    box, chr = Ref(0), Ref(0)

    locate_event_parbox(pb, ev, box, chr) && return toInt(box[])

    return nothing
end

# PORT: parbox.c getLocateCharParBox
@pce function getLocateCharParBox(pb::ParBox, ev::EventObj)::Union{Nothing, PceTuple}
    box, chr = Ref(0), Ref(0)

    locate_event_parbox(pb, ev, box, chr) &&
        return answerObject(GD.ClassTuple, toInt(box[]), toInt(chr[]))

    return nothing
end

# PORT: parbox.c getBoxParBox
@pce function getBoxParBox(pb::ParBox, index::PceInt)::Union{Nothing, HBox}
    hb = getElementVector(pb.content, index)

    hb !== nothing && notNil(hb) && return hb

    return nothing
end

# PORT: parbox.c getBoxAreaParBox
@pce function getBoxAreaParBox(
    pb::ParBox, target::PceAny, relto::Device
)::Union{Nothing, Area}
    w = valInt(pb.line_width)
    y = 0
    l = parline()
    shape = parshape()
    here = valInt(getLowIndexVector(pb.content))
    hi = valInt(getHighIndexVector(pb.content))
    local pc::parcell

    if instanceOfObject(target, GD.ClassHBox)
        box = target
        index = -1
    else
        box = nothing
        index = valInt(target)
    end

    init_shape(shape, pb, w)

    while here <= hi
        l.x = 0
        l.y = y
        l.w = w
        l.size = MAXHBOXES
        h2 = fill_line_parbox(pb, here, l, shape, false)
        l.shape_graphicals != 0 && push_shape_graphicals(l, shape)

        if box !== nothing
            for i in 1:(l.size)
                pc = l.hbox[i]
                EQ(pc.box, box) && @goto out
            end
        else                                               # index provided
            if index >= here && index < h2
                pc = l.hbox[index - here + 1]
                @goto out
            elseif index < here
                return nothing                             # line-break
            end
        end

        y += l.ascent + l.descent
        here = h2
    end

    return nothing

    # C jumps into the loop above
    @label out
    if pc.flags & PC_ALIGNED_GR != 0
        gr = GrBox(pc.box).graphical

        a = getCopyArea(gr.area)
    else
        justify_line(l, pb.alignment)

        a = Area(
            answerObject(
                GD.ClassArea,
                toInt(pc.x), toInt(y), toInt(pc.w), toInt(l.ascent + l.descent)
            )
        )
    end

    if notDefault(relto)
        dx = 0
        dy = 0
        dev = Device(pb)

        while notNil(dev) && dev != relto && !instanceOfObject(dev, GD.ClassWindow)
            p = dev.offset
            dx += valInt(p.x)
            dy += valInt(p.y)
            dev = dev.device
        end
        if dev == relto
            @assign a x toInt(valInt(a.x) + dx)
            @assign a y toInt(valInt(a.y) + dy)
        else
            return nothing                                 # ???
        end
    end

    return a
end

# ── SEARCH ───────────────────────────────────────────────────────────────────────────

# PORT: parbox.c testcl
mutable struct testcl
    test::Code                     # Test code to use
    parbox::Union{Nothing, ParBox} # Found on this parbox
    index::Int                     # at this index
end

# PORT: parbox.c for_parbox
"""
for_parbox(ParBox, Function, Closure): executes a recursive search through a parbox,
stopping as soon as `Function` yields non-zero. The return value of the function is
returned, or zero if the end of the search is reached.
"""
@pce function for_parbox(pb::ParBox, f::Function, closure::testcl)::Int
    here = valInt(getLowIndexVector(pb.content))
    hi = valInt(getHighIndexVector(pb.content))

    while here <= hi
        hb = getElementVector(pb.content, toInt(here))

        rval = f(pb, HBox(hb), here, closure)
        rval != 0 && return rval

        if instanceOfObject(hb, GD.ClassGrBox)
            grb = GrBox(hb)

            if instanceOfObject(grb.graphical, GD.ClassDevice)
                rval = for_device_parbox(grb.graphical, f, closure)
                rval != 0 && return rval
            end
        end
        here += 1
    end

    return 0
end

# PORT: parbox.c for_device_parbox
@pce function for_device_parbox(dev::Device, f::Function, closure::testcl)::Int
    instanceOfObject(dev, GD.ClassParBox) && return for_parbox(dev, f, closure)

    @for_cell cell dev.graphicals begin
        if instanceOfObject(cell.value, GD.ClassDevice)
            rval = for_device_parbox(cell.value, f, closure)
            rval != 0 && return rval
        end
    end

    return 0
end

# PORT: parbox.c test_get_find_parbox
@pce function test_get_find_parbox(pb::ParBox, hb::HBox, index::Int, closure::testcl)::Int
    cl = closure

    if forwardReceiverCode(cl.test, pb, hb, toInt(index))
        cl.parbox = pb
        cl.index = index
        return 1
    end

    return 0
end

# PORT: parbox.c getFindParBox
"Answers a tuple parbox, index."
@pce function getFindParBox(pb::ParBox, test::Code)::Union{Nothing, PceTuple}
    cl = testcl(test, nothing, 0)

    if for_parbox(pb, test_get_find_parbox, cl) != 0
        return answerObject(GD.ClassTuple, cl.parbox, toInt(cl.index))
    end

    return nothing
end

# PORT: parbox.c getMinimumWidthParBox
@pce function getMinimumWidthParBox(pb::ParBox)::PceInt
    content = pb.content.elements                          # content[here]: C's elements - 1
    hi = valInt(getHighIndexVector(pb.content))
    here = valInt(getLowIndexVector(pb.content))
    w = 0

    while here <= hi
        wb = valInt(HBox((content::Vector{PceAny})[here]).width)

        wb > w && (w = wb)
        here += 1
    end

    return toInt(w)
end

# ── PARAGRAPH-SHAPE ──────────────────────────────────────────────────────────────────

# void current_margins(parshape *s, int y, int h, int *lm, int *lw)
#     If we want to place a line at y of height h, compute the left-side and width of the line
#     we can place there. Assume `s` is cleaned upto y.
#
# void clean_margins(parshape *s, int y)
#     Delete any `old` margin declarations.

# PORT: parbox.c init_shape
@pce function init_shape(s::parshape, pb::ParBox, w::Int)::Nothing
    s.line_width = w
    s.parbox = pb
    s.ln = s.rn = 0
    return nothing
end

# PORT: parbox.c y_extend_shape
"deepest shape-graphical"
@pce function y_extend_shape(s::parshape)::Int
    y = 0

    for i in 1:(s.ln)
        s.left[i].end_y > y && (y = s.left[i].end_y)
    end
    for i in 1:(s.rn)
        s.right[i].end_y > y && (y = s.right[i].end_y)
    end

    return y
end

# PORT: parbox.c current_margins
@pce function current_margins(s::parshape, y::Int, lm::Ref{Int}, lw::Ref{Int})::Nothing
    l = 0
    r = s.line_width

    for i in 1:(s.ln)
        !(s.left[i].start_y > y) && (l = max(l, s.left[i].x))
    end
    for i in 1:(s.rn)
        !(s.right[i].start_y > y) && (r = min(r, s.right[i].x))
    end

    lm[] = l
    lw[] = r - l
    return nothing
end

# PORT: parbox.c clean_margins
@pce function clean_margins(s::parshape, y::Int)::Nothing
    while s.ln > 0 && s.left[1].end_y < y
        s.ln -= 1
        copyto!(s.left, 1, s.left, 2, s.ln)
    end
    while s.rn > 0 && s.right[1].end_y < y
        s.rn -= 1
        copyto!(s.right, 1, s.right, 2, s.rn)
    end
    return nothing
end

# PORT: parbox.c add_left_margin
"Moves the cells from number <-ln on, as in C, not those from `i` on."
@pce function add_left_margin(s::parshape, y::Int, h::Int, x::Int)::Nothing
    i = 0

    @DEBUG NAME_parbox Cprintf("add_left_margin(%d %d %d)\n", y, h, x)
    while i < s.ln && s.left[i + 1].end_y < y + h
        i += 1
    end
    s.ln > i && copyto!(s.left, s.ln + 2, s.left, s.ln + 1, s.ln - i)
    s.left[i + 1] = shape_cell(y, y + h, x + GR_SEP)
    s.ln += 1
    return nothing
end

# PORT: parbox.c add_right_margin
@pce function add_right_margin(s::parshape, y::Int, h::Int, x::Int)::Nothing
    i = 0

    while i < s.rn && s.right[i + 1].end_y < y + h
        i += 1
    end
    s.rn > i && copyto!(s.right, s.rn + 2, s.right, s.rn + 1, s.rn - i)
    s.right[i + 1] = shape_cell(y, y + h, x - GR_SEP)
    s.rn += 1
    return nothing
end

# ── COMPUTE ──────────────────────────────────────────────────────────────────────────

# Fill a line, start using hboxes from the given cell. Returns cell of the next hbox or NIL if
# the contents is complete. Flags is used for refinement of the behaviour.
#
# At entry, x and w must be filled. size should be set to to allocated size. If size is too
# small, the other fields are filled nevertheless, so this can be used for dimension testing.
#
# y is left untouched, the other fields are filled by this routine.

# PORT: parbox.c justify_line
@pce function justify_line(line::parline, alignment::Name)::Nothing
    line.end_of_par != 0 && alignment == NAME_justify && (alignment = NAME_left)
    line.rlevel >= 3 && (alignment = NAME_justify)         # line contains hfill

    if alignment == NAME_right
        shift = line.w - line.maxx

        for i in 1:(line.size)
            line.hbox[i].x += shift
        end
    elseif alignment == NAME_center
        shift = (line.w - line.maxx) ÷ 2

        for i in 1:(line.size)
            line.hbox[i].x += shift
        end
    elseif alignment == NAME_justify
        stretches = [stretch() for _ in 1:(line.size)]
        n = 0
        dw = line.x + line.w - line.maxx                   # width to distribute
        cx = line.x

        for i in 1:(line.size)
            c = line.hbox[i]
            hb = HBox(c.box)

            if notNil(hb.rubber) && valInt(hb.rubber.level) == line.rlevel
                n += 1
                sp = stretches[n]
                sp.ideal = c.w
                sp.stretch = valInt(hb.rubber.stretch)
                sp.shrink = valInt(hb.rubber.shrink)
                sp.minimum = 0
                sp.maximum = INT_MAX

                dw += sp.ideal
            end
        end

        distribute_stretches(stretches, n, dw)
        n = 0

        for i in 1:(line.size)
            c = line.hbox[i]
            hb = HBox(c.box)

            if notNil(hb.rubber) && valInt(hb.rubber.level) == line.rlevel
                n += 1
                c.w = stretches[n].size
            end

            c.x = cx
            c.flags & PC_ALIGNED_GR == 0 && (cx += c.w)
            cx > line.maxx && (line.maxx = cx)
        end
    end
    return nothing
end

# PORT: parbox.c compute_line
@pce function compute_line(line::parline)::Nothing
    cx = line.x
    ascent = 0
    descent = 0
    rlevel = 0
    minx = cx
    maxx = cx

    line.graphicals = 0
    line.shape_graphicals = 0

    for i in 1:(line.size)
        pc = line.hbox[i]
        hb = HBox(pc.box)

        pc.x = cx

        if pc.flags & PC_ALIGNED_GR == 0
            ascent = max(ascent, valInt(hb.ascent))
            descent = max(descent, valInt(hb.descent))
            cx += pc.w
            minx = min(minx, cx)
            maxx = max(maxx, cx)
            notNil(hb.rubber) && (rlevel = max(rlevel, valInt(hb.rubber.level)))
        end

        if pc.flags & PC_GRAPHICAL != 0
            if pc.flags & PC_ALIGNED_GR != 0
                line.shape_graphicals += 1
            else
                line.graphicals += 1
            end
        end
    end

    line.ascent = ascent
    line.descent = descent
    line.minx = minx
    line.maxx = maxx
    line.rlevel = rlevel
    return nothing
end

# PORT: parbox.c fill_line as fill_line_parbox
@pce function fill_line_parbox(
    pb::ParBox, here::Int, line::parline, shape::parshape, compute::Bool
)::Int
    content = pb.content.elements                          # content[here]: C's elements - 1
    hi = valInt(getHighIndexVector(pb.content))
    last_break_index = here
    last_break = -1                                        # C: a pointer, NULL
    pc = 0                                                 # cells before the current one
    epc = line.size
    blank = true                                           # only emitted blank space
    lx, lw = Ref(line.x), Ref(line.w)

    clean_margins(shape, line.y)
    current_margins(shape, line.y, lx, lw)
    line.x, line.w = lx[], lw[]
    cx = line.x
    ex = cx + line.w

    while here <= hi && pc < epc
        hb = HBox((content::Vector{PceAny})[here])

        # should we allow for nil in the vector?
        # DIVERGES: C leaves the cell as the stack held it, forced; here compute_line() throws
        # if no earlier line filled the cell
        if isNil(hb)
            here += 1
            pc += 1
            continue
        end

        bw = valInt(hb.width)
        if cx + bw > ex && last_break >= 0
            pc = last_break
            here = last_break_index
            line.end_of_par = 0
            break
        end

        if notNil(hb.rubber) && notNil(hb.rubber.linebreak)
            if cx + bw > ex
                line.end_of_par = 0
                break
            end
            if hb.rubber.linebreak == NAME_force
                line.end_of_par = 1
                break
            end

            last_break = pc
            last_break_index = here
        end

        c = line.hbox[pc + 1]
        c.box = hb
        c.w = bw
        c.flags = 0

        if instanceOfObject(hb, GD.ClassGrBox)
            grb = GrBox(hb)

            if compute
                gr = grb.graphical

                if pb.request_compute == NAME_lineWidth
                    av = PceAny[pb.line_width, DEFAULT]

                    qadSendv(gr, NAME_containerSizeChanged, 2, av)
                end

                if notNil(gr.request_compute)
                    ComputeGraphical(gr)
                    computeGrBox(grb)
                end

                c.w = bw = valInt(hb.width)
            end

            c.flags |= PC_GRAPHICAL
            if grb.alignment == NAME_left || grb.alignment == NAME_right
                c.flags |= PC_ALIGNED_GR

                if blank
                    c.flags |= PC_PLACED
                    PlaceAlignedGr(grb, line, shape, 0)
                    current_margins(shape, line.y, lx, lw)
                    line.w = lw[]
                    cx += lx[] - line.x
                    ex = cx + line.w
                    @DEBUG NAME_parbox Cprintf(
                        "Placed %s; line %d to %d\n", pp(grb.graphical), cx, ex
                    )
                    line.x = lx[]
                end
            end
        end

        if c.flags & PC_ALIGNED_GR == 0
            if !(hb.width == ZERO || (hb.ascent == ZERO && hb.descent == ZERO))
                blank = false
            end
            cx += c.w
        end
        here += 1
        pc += 1
    end

    if here <= hi
        here += 1
    else
        line.end_of_par = 1
    end

    line.size = pc
    compute_line(line)

    return here
end

# PORT: parbox.c push_shape_graphicals
"""
push_shape_graphicals(): used by RedrawAreaParBox() to add already placed graphicals to the
margin-shape.
"""
@pce function push_shape_graphicals(l::parline, s::parshape)::Nothing
    for i in 1:(l.size)
        pc = l.hbox[i]

        if pc.flags & PC_ALIGNED_GR != 0 && pc.flags & PC_PLACED == 0
            grb = GrBox(pc.box)
            h = valInt(grb.ascent) + valInt(grb.descent)
            y = l.y + l.ascent + l.descent
            grw = valInt(grb.width)

            if grb.alignment == NAME_left
                add_left_margin(s, y, h, grw)
            else
                grx = l.w - pc.w

                add_right_margin(s, y, h, grx)
            end
            l.shape_graphicals -= 1
            l.shape_graphicals <= 0 && break
        end
    end
    return nothing
end

# PORT: parbox.c print_line
"debugging help"
@pce function print_line(l::parline)::Nothing
    for i in 1:(l.size)
        pc = l.hbox[i]

        if instanceOfObject(pc.box, GD.ClassTBox)
            tb = TBox(pc.box)

            Cprintf("[%s] ", strName(tb.text))
        elseif instanceOfObject(pc.box, GD.ClassGrBox)
            grb = GrBox(pc.box)
            Cprintf("%s ", pp(grb.graphical))
        else
            hb = HBox(pc.box)
            Cprintf("|%d+%d-%d|", valInt(hb.width), valInt(hb.ascent), valInt(hb.descent))
        end
    end

    Cprintf("\n")
    return nothing
end

# PORT: parbox.c PlaceGrBox
"`l` may be `nothing` (C: NULL). Fails if the ascent or the descent of `grb` was modified."
@pce function PlaceGrBox(
    pb::ParBox, grb::GrBox, l::Union{Nothing, parline}, x::PceInt, y::PceInt, w::PceInt
)::status
    gr = grb.graphical

    @DEBUG NAME_parbox Cprintf(
        "Placing %s (grbox %s) on %s at %d,%d (width = %d)\n",
        pp(gr), pp(grb), pp(pb), valInt(x), valInt(y), valInt(w)
    )

    if gr.area.x != x || gr.area.y != y || gr.area.w != w
        setGraphical(gr, x, y, w, DEFAULT)
        ComputeGraphical(gr)

        if l !== nothing
            h = valInt(gr.area.h)

            if grb.alignment == NAME_top
                ascent = l.ascent
                descent = h - ascent
            elseif grb.alignment == NAME_bottom
                descent = l.descent
                ascent = h - descent
            else                                           # grb.alignment == NAME_center
                ascent = (l.ascent - l.descent) ÷ 2 + h ÷ 2
                descent = h - ascent
            end

            if grb.ascent != toInt(ascent) || grb.descent != toInt(descent)
                @assign grb ascent toInt(ascent)
                @assign grb descent toInt(descent)
                @DEBUG NAME_parbox Cprintf("    --> Size changed\n")
                return FAIL                                # modified
            end
        end
    end

    return SUCCEED
end

# PORT: parbox.c PlaceAlignedGr
"Place left/right aligned graphical. If `below` is true, place it below the current line."
@pce function PlaceAlignedGr(
    grb::GrBox, line::parline, shape::parshape, below::Int
)::Nothing
    grw = grb.width
    y = line.y

    below != 0 && (y += line.ascent + line.descent)

    @DEBUG NAME_parbox Cprintf("PLacing %s (y=%d)\n", pp(grb), y)

    if grb.alignment == NAME_left
        PlaceGrBox(shape.parbox, grb, nothing, toInt(line.x), toInt(y), grw)
        add_left_margin(shape, y, valInt(grb.ascent) + valInt(grb.descent), valInt(grw))
    else
        grx = line.x + line.w - valInt(grw)

        PlaceGrBox(shape.parbox, grb, nothing, toInt(grx), toInt(y), grw)
        add_right_margin(shape, y, valInt(grb.ascent) + valInt(grb.descent), grx)
    end
    return nothing
end

# PORT: parbox.c computeParBox
@pce function computeParBox(pb::ParBox)::status
    if notNil(pb.request_compute)
        w = valInt(pb.line_width)
        y = 0
        mw = pb.auto_crop == ON ? 0 : w
        lm = 0                                             # left margin
        here = valInt(getLowIndexVector(pb.content))
        hi = valInt(getHighIndexVector(pb.content))
        shape = parshape()
        lineno = 0
        l = parline()

        init_shape(shape, pb, w)

        while here <= hi
            l.x = 0
            l.y = y
            l.w = w
            l.size = MAXHBOXES
            here = fill_line_parbox(pb, here, l, shape, true)
            lineno += 1

            @DEBUG NAME_parbox begin
                if l.maxx > l.x + l.w
                    Cprintf("%s: Overfull line %d\n", pp(pb), lineno)
                    print_line(l)
                end
            end

            if l.graphicals != 0
                for _ in 1:3
                    modified = false
                    gr = 0

                    justify_line(l, pb.alignment)

                    for i in 1:(l.size)
                        pc = l.hbox[i]
                        if pc.flags & PC_GRMASK == PC_GRAPHICAL
                            grb = GrBox(pc.box)

                            PlaceGrBox(
                                pb,
                                grb,
                                l,
                                toInt(pc.x),
                                toInt(y + l.ascent - valInt(grb.ascent)),
                                toInt(pc.w)
                            ) || (modified = true)
                            gr += 1
                            gr == l.graphicals && break    # we had them all
                        end
                    end

                    if modified
                        compute_line(l)
                    else
                        break
                    end
                end
            end

            y += l.ascent + l.descent                      # + skip?
            mw = max(mw, l.maxx)                           # things that don't fit
            lm = min(lm, l.minx)

            if l.shape_graphicals != 0
                for i in 1:(l.size)
                    pc = l.hbox[i]
                    if pc.flags & PC_ALIGNED_GR != 0 && pc.flags & PC_PLACED == 0
                        PlaceAlignedGr(pc.box, l, shape, 1)
                    end
                end
            end
        end

        ax = valInt(pb.offset.x) + lm
        aw = mw - lm

        y = max(y_extend_shape(shape), y)

        if toInt(y) != pb.area.h || toInt(aw) != pb.area.w || toInt(ax) != pb.area.x
            @DEBUG NAME_parbox Cprintf(
                "computeParBox(%s) --> x,w,h = %d,%d,%d\n", pp(pb), ax, aw, y
            )
            @CHANGING_GRAPHICAL pb begin
                @assign pb.area h toInt(y)
                @assign pb.area w toInt(aw)
                @assign pb.area x toInt(ax)
                changedEntireImageGraphical(pb)
            end
        else
            @DEBUG NAME_parbox Cprintf("computeParBox(%s) --> no change\n", pp(pb))
        end

        @assign pb request_compute NIL
    end

    return SUCCEED
end

# ── GEOMETRY ─────────────────────────────────────────────────────────────────────────

# PORT: parbox.c requestGeometryParBox
"Interpret ->width from the offset"
@pce function requestGeometryParBox(
    pb::ParBox, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    av = Vector{PceAny}(nothing, 4)
    lm = valInt(pb.area.x) - valInt(pb.offset.x)

    av[1] = isDefault(x) ? x : toInt(valInt(x) + lm)
    av[3] = isDefault(w) ? w : toInt(valInt(w) - lm)
    av[2] = y
    av[4] = h

    return qadSendv(pb, NAME_geometry, 4, av)
end

# PORT: parbox.c geometryParBox
@pce function geometryParBox(
    pb::ParBox, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    a = pb.area
    o = pb.offset

    isDefault(x) && (x = a.x)
    isDefault(y) && (y = a.y)
    if isDefault(w)
        w = a.w
        chw = false
    else
        if pb.auto_crop == ON
            @assign pb auto_crop OFF
            chw = true
        else
            chw = w != a.w
        end
    end

    if x != a.x || y != a.y || chw
        dx = sub(x, a.x)
        dy = sub(y, a.y)

        @CHANGING_GRAPHICAL pb begin
            @assign o x add(o.x, dx)
            @assign o y add(o.y, dy)

            lw = valInt(x) + valInt(w) - valInt(o.x)

            if lw < 0
                w = toInt(valInt(w) - lw)
                lw = 0
            end

            @assign a w w
            @assign a x x
            @assign a y y
            if chw && pb.line_width != toInt(lw)
                sendPCE(pb, NAME_lineWidth, toInt(lw))
                computeParBox(pb)                          # update ->height
            end
        end

        updateConnectionsDevice(pb, sub(pb.level, ONE))
    end

    return SUCCEED
end

# PORT: parbox.c alignmentParBox
@pce function alignmentParBox(pb::ParBox, alignment::Name)::status
    return assignGraphical(pb, NAME_alignment, alignment)
end

# ── SELECTION ────────────────────────────────────────────────────────────────────────

# PORT: parbox.c sel_cmp
@pce function sel_cmp(b1::Int, c1::Int, b2::Int, c2::Int)::Int
    b1 != b2 && return b1 < b2 ? -1 : 1
    c1 != c2 && return c1 < c2 ? -1 : 1
    return 0
end

# PORT: parbox.c selectionParBox
@pce function selectionParBox(
    pb::ParBox, sbox::PceInt, schar::PceInt, ebox::PceInt, echar::PceInt
)::status
    if isDefault(sbox) || isNil(sbox)
        isNil(pb.sel_start_box) && return SUCCEED

        @assign pb sel_start_box NIL
        @assign pb sel_start_char NIL
        @assign pb sel_end_box NIL
        @assign pb sel_end_char NIL
        @assign pb sel_mark_box NIL
        @assign pb sel_mark_char NIL
        changedEntireImageGraphical(pb)
        return SUCCEED
    end

    sb = valInt(sbox)
    sc = (isDefault(schar) || isNil(schar)) ? 0 : valInt(schar)
    eb = (isDefault(ebox) || isNil(ebox)) ? sb : valInt(ebox)
    ec = (isDefault(echar) || isNil(echar)) ? sc : valInt(echar)

    if sel_cmp(sb, sc, eb, ec) > 0
        sb, sc, eb, ec = eb, ec, sb, sc
    end

    sb_i, sc_i = toInt(sb), toInt(sc)
    eb_i, ec_i = toInt(eb), toInt(ec)

    if pb.sel_start_box != sb_i ||
        pb.sel_start_char != sc_i ||
        pb.sel_end_box != eb_i ||
        pb.sel_end_char != ec_i
        @assign pb sel_start_box sb_i
        @assign pb sel_start_char sc_i
        @assign pb sel_end_box eb_i
        @assign pb sel_end_char ec_i
        changedEntireImageGraphical(pb)
    end

    return SUCCEED
end

# PORT: parbox.c getSelectionParBox
@pce function getSelectionParBox(pb::ParBox)::Union{Nothing, PceTuple}
    isNil(pb.sel_start_box) && return nothing

    p1 = answerObject(GD.ClassPoint, pb.sel_start_box, pb.sel_start_char)
    p2 = answerObject(GD.ClassPoint, pb.sel_end_box, pb.sel_end_char)
    return answerObject(GD.ClassTuple, p1, p2)
end

# PORT: parbox.c hasSelectionParBox
@pce function hasSelectionParBox(pb::ParBox)::status
    isNil(pb.sel_start_box) && return FAIL
    pb.sel_start_box == pb.sel_end_box &&
        pb.sel_start_char == pb.sel_end_char &&
        return FAIL
    return SUCCEED
end

# PORT: parbox.c getSelectedTextParBox
@pce function getSelectedTextParBox(pb::ParBox)::Union{Nothing, StringObj}
    isNil(pb.sel_start_box) && return nothing

    sb = valInt(pb.sel_start_box)
    sc = valInt(pb.sel_start_char)
    eb = valInt(pb.sel_end_box)
    ec = valInt(pb.sel_end_char)
    lo = valInt(getLowIndexVector(pb.content))
    hi = valInt(getHighIndexVector(pb.content))

    sb < lo && (sb = lo)
    eb > hi && (eb = hi)

    tmp = tmp_string()
    str_tmp_init(tmp)

    for i in sb:eb
        hb = getElementVector(pb.content, toInt(i))

        (hb === nothing || isNil(hb)) && continue

        if instanceOfObject(hb, GD.ClassTBox)
            str = TBox(hb).text.data
            from = i == sb ? sc : 0
            to = i == eb ? ec : str.s_size

            from < 0 && (from = 0)
            to > str.s_size && (to = str.s_size)

            for j in from:(to - 1)
                str_tmp_put(tmp, str_fetch(str, j))
            end
        elseif instanceOfObject(hb, GD.ClassGrBox)
            # graphic: skip
        elseif instanceOfObject(hb, GD.ClassHBox)
            rubber = HBox(hb).rubber
            if notNil(rubber) && rubber.linebreak == NAME_force
                str_tmp_put(tmp, Int('\n'))
            else
                str_tmp_put(tmp, Int(' '))
            end
        end
    end

    rval = StringToString(tmp.s)
    str_tmp_done(tmp)

    return rval
end

# PORT: parbox.c copyParBox
@pce function copyParBox(pb::ParBox)::status
    s = getSelectedTextParBox(pb)
    d = getDisplayGraphical(pb)

    if d === nothing
        ev = getValueVar(GD.EVENT)

        instanceOfObject(ev, GD.ClassEvent) && (d = getDisplayEvent(ev))
    end

    s !== nothing && d !== nothing && return sendPCE(d, NAME_copy, s)

    return FAIL
end

# PORT: parbox.c markSelectionParBox
@pce function markSelectionParBox(pb::ParBox, ev::EventObj)::status
    box, chr = Ref(0), Ref(0)

    locate_event_parbox(pb, ev, box, chr) || return FAIL

    @assign pb sel_mark_box toInt(box[])
    @assign pb sel_mark_char toInt(chr[])
    return selectionParBox(pb, toInt(box[]), toInt(chr[]), toInt(box[]), toInt(chr[]))
end

# PORT: parbox.c selectWordParBox
@pce function selectWordParBox(pb::ParBox, ev::EventObj)::status
    box, chr = Ref(0), Ref(0)

    locate_event_parbox(pb, ev, box, chr) || return FAIL

    hb = getElementVector(pb.content, toInt(box[]))
    (hb === nothing || isNil(hb) || !instanceOfObject(hb, GD.ClassTBox)) && return FAIL

    len = TBox(hb).text.data.s_size

    @assign pb sel_mark_box toInt(box[])
    @assign pb sel_mark_char toInt(0)
    return selectionParBox(pb, toInt(box[]), toInt(0), toInt(box[]), toInt(len))
end

# PORT: parbox.c find_tbox_at_or_before
@pce function find_tbox_at_or_before(pb::ParBox, box::Int)::Int
    lo = valInt(getLowIndexVector(pb.content))
    for i in box:-1:lo
        hb = getElementVector(pb.content, toInt(i))
        hb !== nothing && notNil(hb) && instanceOfObject(hb, GD.ClassTBox) && return i
    end
    return -1
end

# PORT: parbox.c find_tbox_at_or_after
@pce function find_tbox_at_or_after(pb::ParBox, box::Int)::Int
    hi = valInt(getHighIndexVector(pb.content))
    for i in box:hi
        hb = getElementVector(pb.content, toInt(i))
        hb !== nothing && notNil(hb) && instanceOfObject(hb, GD.ClassTBox) && return i
    end
    return -1
end

# PORT: parbox.c extendSelectionWordParBox
@pce function extendSelectionWordParBox(pb::ParBox, ev::EventObj)::status
    loc_box, loc_chr = Ref(0), Ref(0)

    locate_event_parbox(pb, ev, loc_box, loc_chr) || return FAIL

    isNil(pb.sel_mark_box) && return selectWordParBox(pb, ev)

    mb = valInt(pb.sel_mark_box)

    if loc_box[] < mb
        snapped = find_tbox_at_or_after(pb, loc_box[])
    else
        snapped = find_tbox_at_or_before(pb, loc_box[])
    end

    snapped < 0 && (snapped = mb)

    mhb = getElementVector(pb.content, toInt(mb))
    mb_len = if mhb !== nothing && instanceOfObject(mhb, GD.ClassTBox)
        TBox(mhb).text.data.s_size
    else
        0
    end
    shb = getElementVector(pb.content, toInt(snapped))
    snapped_len = if shb !== nothing && instanceOfObject(shb, GD.ClassTBox)
        TBox(shb).text.data.s_size
    else
        0
    end

    if snapped <= mb
        return selectionParBox(pb, toInt(snapped), toInt(0), toInt(mb), toInt(mb_len))
    else
        return selectionParBox(pb, toInt(mb), toInt(0), toInt(snapped), toInt(snapped_len))
    end
end

# PORT: parbox.c extendSelectionParBox
@pce function extendSelectionParBox(pb::ParBox, ev::EventObj)::status
    box, chr = Ref(0), Ref(0)

    locate_event_parbox(pb, ev, box, chr) || return FAIL

    if isNil(pb.sel_mark_box)
        @assign pb sel_mark_box toInt(box[])
        @assign pb sel_mark_char toInt(chr[])
    end

    mb = valInt(pb.sel_mark_box)
    mc = valInt(pb.sel_mark_char)

    if sel_cmp(mb, mc, box[], chr[]) <= 0
        return selectionParBox(pb, toInt(mb), toInt(mc), toInt(box[]), toInt(chr[]))
    else
        return selectionParBox(pb, toInt(box[]), toInt(chr[]), toInt(mb), toInt(mc))
    end
end

# PORT: parbox.c lineWidthParBox
@pce function lineWidthParBox(pb::ParBox, w::PceInt)::status
    valInt(w) < 0 && (w = ZERO)

    if pb.line_width != w
        @assign pb line_width w

        requestComputeGraphical(pb, NAME_lineWidth)
    end

    return SUCCEED
end

# PORT: parbox.c autoCropParBox
@pce function autoCropParBox(pb::ParBox, crop::BoolObj)::status
    return assignGraphical(pb, NAME_autoCrop, crop)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: parbox.c T_initialise as T_initialise_parbox
const T_initialise_parbox = [
    "width=[int]", "alignment=[{left,center,right,justify}]", "content=hbox ..."
]

# PORT: parbox.c T_geometry as T_geometry_parbox
const T_geometry_parbox = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: parbox.c T_boxArea as T_boxArea_parbox
const T_boxArea_parbox = ["for=hbox|1..", "relative_to=[device]"]

# PORT: parbox.c T_cdata as T_cdata_parbox
const T_cdata_parbox = [
    "cdata=string", "style=[style]", "space=[hbox]",
    "ignore_blanks=[{none,leading,trailing,both}]"
]

# PORT: parbox.c T_selection as T_selection_parbox
const T_selection_parbox = [
    "start_box=[int]*", "start_char=[int]*", "end_box=[int]*", "end_char=[int]*"
]

# Instance Variables

# PORT: parbox.c var_parbox
const var_parbox = vardecl[
    SV(
        NAME_lineWidth, "int", IV_GET | IV_STORE, lineWidthParBox,
        NAME_area, "Maximum width of a textline"
    ),
    IV(NAME_content, "vector", IV_GET, NAME_content, "Contained hbox objects"),
    SV(
        NAME_alignment, "{left,right,center,justify}", IV_GET | IV_STORE, alignmentParBox,
        NAME_layout, "Alignment of text in box"
    ),
    SV(
        NAME_autoCrop, "bool", IV_GET | IV_STORE, autoCropParBox,
        NAME_layout, "If @on, make <-area fit content"
    ),
    IV(NAME_selStartBox, "int*", IV_NONE, NAME_selection, "Selection start: hbox index"),
    IV(
        NAME_selStartChar, "int*", IV_NONE,
        NAME_selection, "Selection start: character offset in tbox"
    ),
    IV(NAME_selEndBox, "int*", IV_NONE, NAME_selection, "Selection end: hbox index"),
    IV(
        NAME_selEndChar, "int*", IV_NONE,
        NAME_selection, "Selection end: character offset in tbox"
    ),
    IV(NAME_selMarkBox, "int*", IV_NONE, NAME_selection, "Drag anchor: hbox index"),
    IV(
        NAME_selMarkChar, "int*", IV_NONE,
        NAME_selection, "Drag anchor: character offset in tbox"
    )
]

# Send Methods

# PORT: parbox.c send_parbox
const send_parbox = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_parbox, initialiseParBox,
        DEFAULT, "Create parbox from width and content"
    ),
    SM(NAME_compute, 0, nothing, computeParBox, DEFAULT, "Compute height"),
    SM(
        NAME_requestGeometry, 4, T_geometry_parbox, requestGeometryParBox,
        DEFAULT, "Change parbox width"
    ),
    SM(NAME_geometry, 4, T_geometry_parbox, geometryParBox, DEFAULT, "Change parbox width"),
    SM(NAME_append, 1, "hbox", appendParBox, NAME_content, "Append a hbox"),
    SM(
        NAME_cdata, 4, T_cdata_parbox, cdataParBox,
        NAME_content, "Append CDATA after breaking into words"
    ),
    SM(NAME_clear, 0, nothing, clearParBox, NAME_content, "Delete all contents"),
    SM(
        NAME_selection, 4, T_selection_parbox, selectionParBox,
        NAME_selection, "Set or clear selection [start, end)"
    ),
    SM(
        NAME_markSelection, 1, "event", markSelectionParBox,
        NAME_selection, "Start a zero-width selection under event"
    ),
    SM(
        NAME_extendSelection, 1, "event", extendSelectionParBox,
        NAME_selection, "Extend selection to position under event"
    ),
    SM(
        NAME_selectWord, 1, "event", selectWordParBox,
        NAME_selection, "Select the tbox (word) under event"
    ),
    SM(
        NAME_extendSelectionWord, 1, "event", extendSelectionWordParBox,
        NAME_selection, "Extend selection by whole words to event position"
    ),
    SM(
        NAME_hasSelection, 0, nothing, hasSelectionParBox,
        NAME_selection, "Succeed if a non-empty selection is set"
    ),
    SM(
        NAME_copy, 0, nothing, copyParBox,
        NAME_selection, "Copy selection to clipboard (\\C-c)"
    )
]

# Get Methods

# PORT: parbox.c get_parbox
const get_parbox = getdecl[
    GM(
        NAME_ascent, 0, "num", nothing, getAscentParBox,
        NAME_dimension, "Ascent of first line"
    ),
    GM(
        NAME_locateEvent, 1, "1..", "event", getLocateEventParBox,
        NAME_event, "Find hbox from event"
    ),
    GM(
        NAME_locateChar, 1, "tuple", "event", getLocateCharParBox,
        NAME_event, "Find tuple(hbox, char) from event"
    ),
    GM(
        NAME_selection, 0, "tuple", nothing, getSelectionParBox,
        NAME_selection, "Tuple(point(box,char), point(box,char))"
    ),
    GM(
        NAME_selectedText, 0, "string", nothing, getSelectedTextParBox,
        NAME_selection, "New string with contents of selection"
    ),
    GM(NAME_box, 1, "hbox", "1..", getBoxParBox, NAME_content, "Get hbox from index"),
    GM(
        NAME_boxArea, 2, "area", T_boxArea_parbox, getBoxAreaParBox,
        NAME_area, "Get bounding box of indicated hbox"
    ),
    GM(
        NAME_find, 1, "tuple", "code", getFindParBox,
        NAME_iterate, "Return tuple(parbox, index) of matching hbox"
    ),
    GM(
        NAME_minimumWidth, 0, "int", nothing, getMinimumWidthParBox,
        NAME_dimension, "Return width of largest hbox in paragraph"
    )
]

# Resources

# PORT: parbox.c rc_parbox
const rc_parbox = classvardecl[
    RC(NAME_lineWidth, nothing, "500", nothing),
    RC(NAME_alignment, nothing, "left", nothing),
    RC(NAME_autoCrop, nothing, "@off", nothing),
    RC(
        NAME_selectionStyle, "style",
        "style(background := ui_text_selection_background)", "Style for selected text"
    )
]

# Class Declaration

# PORT: parbox.c parbox_termnames
const parbox_termnames = [NAME_width, NAME_alignment]

# PORT: parbox.c parbox_decls
const parbox_decls = ClassDecl(
    var_parbox, send_parbox, get_parbox, rc_parbox, 2, parbox_termnames
)

# PORT: parbox.c makeClassParBox
@pce function makeClassParBox(class::Class)::status
    declareClass(class, parbox_decls)

    setRedrawFunctionClass(class, SendFunc(RedrawAreaParBox))
    solidClass(class, ON)

    return SUCCEED
end
