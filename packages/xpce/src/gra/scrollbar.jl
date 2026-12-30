# UPSTREAM: swipl-devel packages/xpce/src/gra/scrollbar.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: scrollbar.c swap as swap_scrollbar
macro swap_scrollbar(x, y)
    return esc(:(($x, $y) = ($y, $x)))
end
# PORT: scrollbar.c swapInt
"Of two slots: the bare words, no reference is counted."
macro swapInt(x, y)
    return esc(:(($x, $y) = ($y, $x)))
end
# PORT: scrollbar.c BOUNDS as BOUNDS_scrollbar
@inline BOUNDS_scrollbar(n::Int, l::Int, h::Int)::Int =
    if n > h
        h
    elseif n < l
        l
    else
        n
    end
# PORT: scrollbar.c MIN_BUBBLE
const MIN_BUBBLE = 6                   # smallest variable bubble
# PORT: scrollbar.c SB_THUMB_WIDTH
const SB_THUMB_WIDTH = 0.4             # thumb: this part of the width
# PORT: scrollbar.c SB_THUMB_WIDTH_HOVER
const SB_THUMB_WIDTH_HOVER = 0.6       # ... while the pointer is in it

# PORT: scrollbar.c Repeating
@inline Repeating(sb::ScrollBar)::Bool =
    sb.status == NAME_repeatDelay || sb.status == NAME_repeat

# PORT: scrollbar.c bubble_info
mutable struct bubble_info
    start::Int                         # start of bubble
    length::Int                        # lenght of bubble
    bar_start::Int                     # start of the bar
    bar_length::Int                    # length of the bar
end
bubble_info() = bubble_info(0, 0, 0, 0)

# PORT: scrollbar.c sb_draw_data
mutable struct sb_draw_data
    x::Int                             # from initialiseDeviceGraphical()
    y::Int
    w::Int
    h::Int
    vertical::Bool                     # true if vertical bar
    arrow::Int                         # height of arrows
    const bubble::bubble_info          # bubble info
end
sb_draw_data() = sb_draw_data(0, 0, 0, 0, false, 0, bubble_info())

"The changing statics of scrollbar.c."
mutable struct scrollbar_state
    ScrollBarRepeatTimer::Union{Nothing, PceTimer}
    ScrollBarRepeatMessage::Union{Nothing, Message}
end
const S_scrollbar = scrollbar_state(nothing, nothing)

# PORT: scrollbar.c initialiseScrollBar
@pce function initialiseScrollBar(
    s::ScrollBar, obj::PceAny, orientation::Name, msg::Message
)::status
    w = getClassVariableValueObject(s, NAME_width)

    if w === nothing || isDefault(w)
        w = ws_default_scrollbar_width()
    else                               # e.g., 4mm: whole pixels
        w = toInt(rfloat(valNum(w)))
    end

    initialiseGraphical(s, ZERO, ZERO, w, toInt(100))
    @assign s cursor getClassVariableValueObject(s, NAME_cursor)
    @assign s orientation NAME_vertical

    @assign s view toInt(-1)           # length of view
    @assign s start toInt(-1)          # position in object
    @assign s length toInt(-1)         # length of scrollable object

    @assign s bubble_start toInt(-1)
    @assign s bubble_length toInt(-1)

    @assign s message msg
    @assign s object obj

    @assign s drag ON
    @assign s amount ZERO
    @assign s direction NAME_forwards
    @assign s unit NAME_file
    @assign s status NAME_inactive
    @assign s offset ZERO
    @assign s hover OFF

    obtainClassVariablesObject(s)
    orientation == NAME_horizontal && orientationScrollBar(s, orientation)

    requestComputeGraphical(s, DEFAULT)

    return SUCCEED
end

# ── compute ────────────────────────────────────────────────────────────────────────────

# The line up/down arrows at the ends of the bar are only there if the class variable
# `arrows` is @on.  They are square.

# PORT: scrollbar.c arrow_height_scrollbar
@pce function arrow_height_scrollbar(sb::ScrollBar)::Int
    !isOn(getClassVariableValueObject(sb, NAME_arrows)) && return 0

    return valInt(sb.orientation == NAME_vertical ? sb.area.w : sb.area.h)
end

# PORT: scrollbar.c ComputeScrollBar
@pce function ComputeScrollBar(sb::ScrollBar)::status
    if notNil(sb.request_compute)
        bi = bubble_info()
        arrow = arrow_height_scrollbar(sb)

        compute_bubble(sb, bi, arrow, MIN_BUBBLE, false)
        if valInt(sb.bubble_start) != bi.start || valInt(sb.bubble_length) != bi.length
            @DEBUG NAME_scroll Cprintf(
                "%s: start %ld --> %d; length %ld --> %d\n",
                pp(sb), valInt(sb.bubble_start), bi.start,
                valInt(sb.bubble_length), bi.length
            )
            @assign sb bubble_start toInt(bi.start)
            @assign sb bubble_length toInt(bi.length)

            @CHANGING_GRAPHICAL sb changedEntireImageGraphical(sb)
        end

        @assign sb request_compute NIL
    end

    return SUCCEED
end

# PORT: scrollbar.c getMarginScrollBar
@pce function getMarginScrollBar(sb::ScrollBar)::PceInt
    sb.displayed == OFF && return ZERO

    if sb.orientation == NAME_horizontal
        if memberChain(sb.placement, NAME_bottom)
            return add(sb.area.h, sb.distance)
        else
            return neg(add(sb.area.h, sb.distance))
        end
    else                               # vertical
        if memberChain(sb.placement, NAME_right)
            return add(sb.area.w, sb.distance)
        else
            return neg(add(sb.area.w, sb.distance))
        end
    end
end

# PORT: scrollbar.c placeScrollBar
@pce function placeScrollBar(sb::ScrollBar, gr::Graphical)::status
    isDefault(gr) && (gr = sb.object)

    if instanceOfObject(gr, GD.ClassGraphical)
        if sb.orientation == NAME_horizontal
            setGraphical(
                sb,
                gr.area.x,
                if memberChain(sb.placement, NAME_bottom)
                    add(gr.area.y, add(gr.area.h, sb.distance))
                else
                    sub(gr.area.y, add(sb.area.h, sb.distance))
                end,
                gr.area.w,
                DEFAULT
            )
        else                           # vertical
            setGraphical(
                sb,
                if memberChain(sb.placement, NAME_right)
                    add(gr.area.x, add(gr.area.w, sb.distance))
                else
                    sub(gr.area.x, add(sb.area.w, sb.distance))
                end,
                gr.area.y,
                DEFAULT,
                gr.area.h
            )
        end
    end

    return SUCCEED
end

# PORT: scrollbar.c computeScrollBar
@pce function computeScrollBar(sb::ScrollBar)::status
    if notNil(sb.request_compute)
        if hasSendMethodObject(sb.object, NAME_bubbleScrollBar)
            sendPCE(sb.object, NAME_bubbleScrollBar, sb)
        elseif hasGetMethodObject(sb.object, NAME_start) &&
            hasGetMethodObject(sb.object, NAME_view) &&
            hasGetMethodObject(sb.object, NAME_length)
            s = getv(sb.object, NAME_start, 0, PceAny[])
            v = getv(sb.object, NAME_view, 0, PceAny[])
            l = getv(sb.object, NAME_length, 0, PceAny[])

            if s !== nothing && v !== nothing && l !== nothing
                bubbleScrollBar(sb, l, s, v)
            end
        end

        ComputeScrollBar(sb)
    end

    return SUCCEED
end

# PORT: scrollbar.c compute_bubble
# SYNC: 11.1.0 xpce a0c9b6b6d
@pce function compute_bubble(
    s::ScrollBar, bi::bubble_info, bar_start::Int, min_bubble::Int, fixed_bubble::Bool
)::Nothing
    len = valInt(s.length)
    start = valInt(s.start) > len ? len : valInt(s.start)
    view = valInt(s.view)

    # bar sizes
    bi.bar_start = bar_start
    bi.bar_length = s.orientation == NAME_vertical ? valInt(s.area.h) : valInt(s.area.w)
    bi.bar_length -= 2 * bi.bar_start

    # bubble characteristics
    if fixed_bubble
        if bi.bar_length < min_bubble
            bi.bar_length += 2 * bi.bar_start
            bi.bar_start = 0

            bi.bar_length < min_bubble && (min_bubble = bi.bar_length)
        end

        bi.length = min_bubble
        free = bi.bar_length - bi.length
        below = len - (start + view)
        above = start

        if above + below <= 0
            bi.start = 0
        else
            bi.start = div(free * above, above + below)
        end
    else
        breadth = s.orientation == NAME_vertical ? valInt(s.area.w) : valInt(s.area.h)
        bubble_lp = len > 0 ? Float64(view) / Float64(len) : 1.0

        mtl = getClassVariableValueObject(s, NAME_minThumbLength)

        # The thumb is at least `min_thumb_length` (default twice the width of the bar), so it
        # remains a target on huge documents.  It then travels over the remaining free space,
        # which is the inverse of the drag mapping and of the receivers that scroll to
        # (len-view)*prom.
        if isInteger(mtl)
            min_bubble < valInt(mtl) && (min_bubble = valInt(mtl))
        elseif min_bubble < 2 * breadth
            min_bubble = 2 * breadth
        end
        min_bubble > bi.bar_length && (min_bubble = bi.bar_length)
        bubble_lp > 1.0 && (bubble_lp = 1.0)

        bi.length = unsafe_trunc(Int, Float64(bi.bar_length) * bubble_lp)
        bi.length < min_bubble && (bi.length = min_bubble)
        scrolled = len > view ? Float64(start) / Float64(len - view) : 0.0
        scrolled > 1.0 && (scrolled = 1.0)
        bi.start = unsafe_trunc(Int, Float64(bi.bar_length - bi.length) * scrolled)
        min_bubble = bi.length         # for BOUNDS() below
    end

    bi.start = BOUNDS_scrollbar(bi.start, 0, bi.bar_length - min_bubble)
    bi.start += bi.bar_start
    bi.length = BOUNDS_scrollbar(
        bi.length, 0, bi.bar_length + bi.bar_start - bi.start
    )
end

# ── redraw ─────────────────────────────────────────────────────────────────────────────

# The look of a scroll bar: a flat trough in the class variable `background` with a rounded
# thumb.  The thumb takes SB_THUMB_WIDTH of the width of the bar and SB_THUMB_WIDTH_HOVER
# while the pointer is in the bar.  Its colour is the class variable `thumb_colour` or, if
# this is @default, a clearly visible variation of the trough colour.  The optional arrows
# (class variable `arrows`) are chevrons.

# PORT: scrollbar.c sb_init_draw_data
@pce function sb_init_draw_data(s::ScrollBar, a::Area, d::sb_draw_data)::Nothing
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(s, x, y, w, h)
    d.x, d.y, d.w, d.h = NormaliseArea(x[], y[], w[], h[])

    d.vertical = s.orientation == NAME_vertical
    d.arrow = arrow_height_scrollbar(s)
    compute_bubble(s, d.bubble, d.arrow, MIN_BUBBLE, false)
end

# PORT: scrollbar.c trough_colour
@pce function trough_colour(s::ScrollBar)::PceAny
    bg = getClassVariableValueObject(s, NAME_background)

    if bg !== nothing && instanceOfObject(bg, GD.ClassElevation)
        bg = Elevation(bg).colour      # compatibility
    end
    bg !== nothing && instanceOfObject(bg, GD.ClassColour) && return bg

    return nothing
end

# PORT: scrollbar.c thumb_fill
"""
A clearly visible variation of the trough colour: darker for light themes, lighter for dark
ones.
"""
@pce function thumb_fill(s::ScrollBar, trough::PceAny)::PceAny
    c = getClassVariableValueObject(s, NAME_thumbColour)

    c !== nothing && instanceOfObject(c, GD.ClassColour) && return c
    if trough !== nothing
        i = getIntensityColour(trough)

        if i !== nothing && valInt(i) >= 128
            return getReduceColour(trough, toNum(0.55))
        else
            return getHiliteColour(trough, toNum(0.45))
        end
    end

    return GD.GREY50_COLOUR
end

# PORT: scrollbar.c draw_arrow
@pce function draw_arrow(
    s::ScrollBar, x::Int, y::Int, w::Int, h::Int, which::Name, down::Bool
)::Nothing
    cw = minPCE(w, h) * 0.45           # chevron width
    ch = cw / 2.0
    cx = x + (w - cw) / 2.0
    cy = y + (h - ch) / 2.0
    c = getClassVariableValueObject(s, NAME_arrowColour)
    old = nothing

    down && r_fill(x, y, w, h, getClassVariableValueObject(s, NAME_pressedColour))

    if which == NAME_up
        pts = [fpoint(cx, cy + ch), fpoint(cx + cw / 2.0, cy), fpoint(cx + cw, cy + ch)]
    elseif which == NAME_down
        pts = [fpoint(cx, cy), fpoint(cx + cw / 2.0, cy + ch), fpoint(cx + cw, cy)]
    else
        cx = x + (w - ch) / 2.0
        cy = y + (h - cw) / 2.0
        if which == NAME_left
            pts = [fpoint(cx + ch, cy), fpoint(cx, cy + cw / 2.0), fpoint(cx + ch, cy + cw)]
        else
            pts = [fpoint(cx, cy), fpoint(cx + ch, cy + cw / 2.0), fpoint(cx, cy + cw)]
        end
    end

    c !== nothing && instanceOfObject(c, GD.ClassColour) && (old = r_colour(c))
    pen = r_thickness(1.5)
    r_dash(NAME_none)
    r_polygon(pts, 3, false)
    r_thickness(pen)
    old !== nothing && r_colour(old)
end

# PORT: scrollbar.c draw_arrows
@pce function draw_arrows(s::ScrollBar, d::sb_draw_data)::Nothing
    fdown = false                      # first arrow pressed
    sdown = false                      # second arrow pressed
    ah = d.arrow

    if Repeating(s) && s.unit == NAME_line
        if s.direction == NAME_forwards
            sdown = true
        else
            fdown = true
        end
    end

    if d.vertical
        draw_arrow(s, d.x, d.y, d.w, ah, NAME_up, fdown)
        draw_arrow(s, d.x, d.y + d.h - ah, d.w, ah, NAME_down, sdown)
    else
        draw_arrow(s, d.x, d.y, ah, d.h, NAME_left, fdown)
        draw_arrow(s, d.x + d.w - ah, d.y, ah, d.h, NAME_right, sdown)
    end
end

# PORT: scrollbar.c draw_thumb
@pce function draw_thumb(s::ScrollBar, d::sb_draw_data, trough::PceAny)::Nothing
    bi = d.bubble
    part = s.hover == ON ? SB_THUMB_WIDTH_HOVER : SB_THUMB_WIDTH
    fill = thumb_fill(s, trough)

    if d.vertical
        t = maxPCE(2.0, d.w * part)
        x = d.x + (d.w - t) / 2.0
        y = Float64(d.y + bi.start + 1)
        w = t
        h = Float64(bi.length - 2)
    else
        t = maxPCE(2.0, d.h * part)
        x = Float64(d.x + bi.start + 1)
        y = d.y + (d.h - t) / 2.0
        w = Float64(bi.length - 2)
        h = t
    end

    if w > 0 && h > 0
        r_thickness(0)
        r_smooth_box(x, y, w, h, t / 2.0, fill)
        r_thickness(1)
    end
end

# PORT: scrollbar.c RedrawAreaScrollBar
@pce function RedrawAreaScrollBar(s::ScrollBar, a::Area)::status
    trough = trough_colour(s)
    obg::PceAny = NIL
    d = sb_draw_data()

    trough !== nothing && (obg = r_background(trough))

    sb_init_draw_data(s, a, d)
    if trough !== nothing
        r_fill(d.x, d.y, d.w, d.h, trough)
    else
        r_clear(d.x, d.y, d.w, d.h)
    end
    draw_thumb(s, d, trough)
    d.arrow != 0 && draw_arrows(s, d)

    notNil(obg) && r_background(obg)

    return RedrawAreaGraphical(s, a)
end

# PORT: scrollbar.c scrollBarRepeatTimer
@pce function scrollBarRepeatTimer()::PceTimer
    S = S_scrollbar
    if S.ScrollBarRepeatTimer === nothing
        S.ScrollBarRepeatMessage = newObject(GD.ClassMessage, NIL, NAME_repeat)
        S.ScrollBarRepeatTimer = globalObject(
            NAME_scrollBarRepeatTimer, GD.ClassTimer, toNum(0.08), S.ScrollBarRepeatMessage
        )
    end
    return S.ScrollBarRepeatTimer
end

# PORT: scrollbar.c repeatScrollBar
@pce function repeatScrollBar(s::ScrollBar)::status
    @label again

    if getIsDisplayedGraphical(s, DEFAULT) != ON
        @DEBUG NAME_repeat Cprintf("%s: no longer displayed\n", pp(s))

        detachTimerScrollBar(s)
        return FAIL
    end

    if Repeating(s)
        clk = mclock()

        if s.unit == NAME_page
            if s.direction == NAME_backwards
                if valInt(s.start) <= 0
                    detachTimerScrollBar(s)
                    return SUCCEED
                end
            elseif valInt(s.view) + valInt(s.start) >= valInt(s.length)
                detachTimerScrollBar(s)
                return SUCCEED
            end
        end
        forwardScrollBar(s)
        if Repeating(s)                # synchroniseGraphical() can handle up
            t = getClassVariableValueObject(s, NAME_repeatInterval)
            # C: an int minus a float is a float
            ct = unsafe_trunc(
                Int,
                Float32(unsafe_trunc(Int, valNum(t) * 1000.0)) - Float32(mclock() - clk)
            )

            @assign s status NAME_repeat

            if ct > 5
                tmr = scrollBarRepeatTimer()

                intervalTimer(tmr, toNum(Float64(Float32(ct)) / 1000.0))
                statusTimer(tmr, NAME_once)
            else
                @goto again
            end
        end
    end

    return SUCCEED
end

# PORT: scrollbar.c detachTimerScrollBar
@pce function detachTimerScrollBar(s::ScrollBar)::status
    msg = S_scrollbar.ScrollBarRepeatMessage
    if msg !== nothing && msg.receiver == s
        stopTimer(S_scrollbar.ScrollBarRepeatTimer)
        @assign msg receiver NIL

        return SUCCEED
    end

    return FAIL
end

# PORT: scrollbar.c attachTimerScrollBar
@pce function attachTimerScrollBar(s::ScrollBar)::Nothing
    t = scrollBarRepeatTimer()
    msg = S_scrollbar.ScrollBarRepeatMessage

    detachTimerScrollBar(s)
    intervalTimer(t, getClassVariableValueObject(s, NAME_repeatDelay))
    @assign msg receiver s
    startTimer(t, NAME_once, DEFAULT)
end

# PORT: scrollbar.c unlinkScrollBar
@pce function unlinkScrollBar(s::ScrollBar)::status
    detachTimerScrollBar(s)

    return unlinkGraphical(s)
end

# PORT: scrollbar.c barEventScrollBar
@pce function barEventScrollBar(s::ScrollBar, ev::EventObj)::status
    !isAEvent(ev, NAME_button) && return FAIL

    if isAEvent(ev, NAME_msLeft)
        vertical = s.orientation == NAME_vertical
        ah = arrow_height_scrollbar(s)
        w = s.area.w
        h = s.area.h
        offset = offset_event_scrollbar(s, ev)
        len = vertical ? valInt(h) : valInt(w)

        if isAEvent(ev, NAME_msLeftDown)
            @DEBUG NAME_scrollBar Cprintf(
                "%s: received ms_left_down at %d of %d\n", pp(s), offset, len
            )

            if offset < ah             # line-up
                @assign s unit NAME_line
                @assign s direction NAME_backwards
                @assign s amount ONE
                @assign s status NAME_repeatDelay
            elseif offset > len - ah   # line-down
                @assign s unit NAME_line
                @assign s direction NAME_forwards
                @assign s amount ONE
                @assign s status NAME_repeatDelay
            else                       # not on the arrows
                bi = bubble_info()

                compute_bubble(s, bi, ah, MIN_BUBBLE, false)

                if offset < bi.start   # page-up
                    @assign s unit NAME_page
                    @assign s direction NAME_backwards
                    @assign s amount toInt(SCROLL_PAGE_PROM)
                    @assign s status NAME_repeatDelay
                elseif offset > bi.start + bi.length    # page-down
                    @assign s unit NAME_page
                    @assign s direction NAME_forwards
                    @assign s amount toInt(SCROLL_PAGE_PROM)
                    @assign s status NAME_repeatDelay
                else                   # on the bubble
                    @assign s unit NAME_file
                    @assign s direction NAME_goto
                    @assign s amount promilage_event_scrollbar(s, ev)
                    @assign s offset toInt(offset - bi.start)
                    @assign s status NAME_running
                end
            end

            if s.status == NAME_repeatDelay
                attachTimerScrollBar(s)
                changedEntireImageGraphical(s)
            end
        elseif isAEvent(ev, NAME_msLeftDrag) && s.status == NAME_running
            offset = offset_event_scrollbar(s, ev)
            bi = bubble_info()

            compute_bubble(s, bi, ah, MIN_BUBBLE, false)
            if bi.bar_length <= bi.length
                prom = 0               # avoid division by 0
            else
                prom = div(
                    (offset - bi.bar_start - valInt(s.offset)) * 1000,
                    bi.bar_length - bi.length
                )
            end
            prom = BOUNDS_scrollbar(prom, 0, 1000)

            @assign s amount toInt(prom)
            forwardScrollBar(s)
        elseif isAEvent(ev, NAME_msLeftUp)
            s.unit != NAME_file && s.status != NAME_repeat && forwardScrollBar(s)

            @assign s status NAME_inactive

            detachTimerScrollBar(s) && changedEntireImageGraphical(s)
        end

        return SUCCEED
    end

    if isAEvent(ev, NAME_msMiddle)
        if isAEvent(ev, NAME_msMiddleDown)
            @assign s unit NAME_file
            @assign s direction NAME_goto
            @assign s amount promilage_event_scrollbar(s, ev)
            @assign s status NAME_running

            forwardScrollBar(s)
        elseif s.status == NAME_running &&
            s.drag == ON &&
            isAEvent(ev, NAME_msMiddleDrag)
            @assign s amount promilage_event_scrollbar(s, ev)
            forwardScrollBar(s)
        elseif isAEvent(ev, NAME_msMiddleUp)
            @assign s status NAME_inactive
        end

        return SUCCEED
    end

    return FAIL
end

# Scrollbar event handling.  Status field:
#
#   inactive:     Doing nothing; pointer is outside the scrollbar.
#   active:       Pointer is in the scrollbar, no button pressed.
#   running:      A button is depressed.  Handle events to the up.

# PORT: scrollbar.c offset_event_scrollbar
@pce function offset_event_scrollbar(s::ScrollBar, ev::EventObj)::Int
    if s.orientation == NAME_horizontal
        return valInt(getXEvent(ev, s))
    else
        return valInt(getYEvent(ev, s))
    end
end

# PORT: scrollbar.c promilage_event_scrollbar
# SYNC: 11.1.0 xpce a0c9b6b6d
@pce function promilage_event_scrollbar(s::ScrollBar, ev::EventObj)::PceInt
    bi = bubble_info()
    ah = arrow_height_scrollbar(s)
    offset = offset_event_scrollbar(s, ev)

    compute_bubble(s, bi, ah, MIN_BUBBLE, false)
    if bi.bar_length <= bi.length      # centre the thumb at the pointer
        rval = 0
    else
        rval = div(
            (offset - bi.bar_start - div(bi.length, 2)) * 1000, bi.bar_length - bi.length
        )
    end

    return toInt(BOUNDS_scrollbar(rval, 0, 1000))
end

# PORT: scrollbar.c forwardScrollBar
@pce function forwardScrollBar(s::ScrollBar)::status
    isNil(s.message) && return SUCCEED

    if isDefault(s.message)
        sendPCE(
            s.object,
            if equalName(s.orientation, NAME_horizontal)
                NAME_scrollHorizontal
            else
                NAME_scrollVertical
            end,
            s.direction, s.unit, s.amount
        )
    else
        forwardReceiverCode(s.message, s.object, s.direction, s.unit, s.amount)
    end

    return SUCCEED
end

# PORT: scrollbar.c hoverScrollBar
"The thumb is wider while the pointer is inside the scroll bar."
@pce function hoverScrollBar(s::ScrollBar, val::BoolObj)::status
    if s.hover != val
        @assign s hover val
        @CHANGING_GRAPHICAL s changedEntireImageGraphical(s)
    end

    return SUCCEED
end

# PORT: scrollbar.c eventScrollBar
@pce function eventScrollBar(s::ScrollBar, ev::EventObj)::status
    # wheel on a horizontal bar
    mapWheelMouseEventAs(ev, s.object, s.orientation == NAME_horizontal) && return SUCCEED

    isAEvent(ev, NAME_area) && hoverScrollBar(s, isAEvent(ev, NAME_areaEnter) ? ON : OFF)

    barEventScrollBar(s, ev) && return SUCCEED

    return eventGraphical(s, ev)
end

# PORT: scrollbar.c orientationScrollBar
@pce function orientationScrollBar(s::ScrollBar, or::Name)::status
    s.orientation == or && return SUCCEED

    @CHANGING_GRAPHICAL s begin
        @swapInt s.area.h s.area.w
        @assign s orientation or
        changedEntireImageGraphical(s)
    end

    return SUCCEED
end

# PORT: scrollbar.c viewScrollBar
@pce function viewScrollBar(s::ScrollBar, n::PceInt)::status
    valInt(n) < 0 && (n = ZERO)

    if s.view != n
        @assign s view n
        requestComputeGraphical(s, DEFAULT)
    end

    return SUCCEED
end

# PORT: scrollbar.c startScrollBar
@pce function startScrollBar(s::ScrollBar, n::PceInt)::status
    valInt(n) < 0 && (n = ZERO)

    if s.start != n
        @assign s start n
        requestComputeGraphical(s, DEFAULT)
    end

    return SUCCEED
end

# PORT: scrollbar.c lengthScrollBar
@pce function lengthScrollBar(s::ScrollBar, n::PceInt)::status
    valInt(n) < 0 && (n = ZERO)

    if s.length != n
        @assign s length n
        requestComputeGraphical(s, DEFAULT)
    end

    return SUCCEED
end

# PORT: scrollbar.c bubbleScrollBar
@pce function bubbleScrollBar(sb::ScrollBar, l::PceInt, s::PceInt, v::PceInt)::status
    valInt(l) < 0 && (l = ZERO)
    valInt(s) < 0 && (s = ZERO)
    valInt(v) < 0 && (v = ZERO)

    sb.length == l && sb.start == s && sb.view == v && return SUCCEED

    @DEBUG NAME_scroll Cprintf(
        "bubbleScrollBar(%s, %d, %d, %d)\n", pp(sb), valInt(l), valInt(s), valInt(v)
    )

    @assign sb length l
    @assign sb start s
    @assign sb view v

    if sb.auto_hide == ON && hasSendMethodObject(sb.object, NAME_showScrollBar)
        if s == ZERO && valInt(v) >= valInt(l)    # all is shown
            if sb.displayed == ON
                sendPCE(sb.object, NAME_showScrollBar, OFF, sb) && return SUCCEED
            end
        else
            sb.displayed == OFF && sendPCE(sb.object, NAME_showScrollBar, ON, sb)
        end
    end

    return requestComputeGraphical(sb, DEFAULT)
end

# PORT: scrollbar.c autoHideScrollBar
@pce function autoHideScrollBar(sb::ScrollBar, val::BoolObj)::status
    if sb.auto_hide != val
        @assign sb auto_hide val
        requestComputeGraphical(sb, DEFAULT)
    end

    return SUCCEED
end

# PORT: scrollbar.c lookScrollBar
@pce function lookScrollBar(s::ScrollBar, look::Name)::status
    @CHANGING_GRAPHICAL s begin
        @assign s look look
        @assign s distance toInt(1)
        changedEntireImageGraphical(s)
    end

    return SUCCEED
end

# PORT: scrollbar.c convertLoadedObjectScrollBar
@pce function convertLoadedObjectScrollBar(
    sb::ScrollBar, ov::PceInt, nv::PceInt
)::status
    if isName(sb.placement)
        ch = newObject(GD.ClassChain)

        for name in ("left", "right", "top", "bottom")
            place = CtoKeyword(name)

            sendPCE(sb.placement, NAME_sub, place, ON) && appendChain(ch, place)
        end
        @assign sb placement ch
    end

    return SUCCEED
end

# ── class declaration ──────────────────────────────────────────────────────────────────

# Type declarations

# PORT: scrollbar.c T_convertLoadedObject as T_convertLoadedObject_scrollbar
const T_convertLoadedObject_scrollbar = ["int", "int"]

# PORT: scrollbar.c T_bubble as T_bubble_scrollbar
const T_bubble_scrollbar = ["length=int", "start=int", "view=int"]

# PORT: scrollbar.c T_initialise as T_initialise_scrollbar
const T_initialise_scrollbar = [
    "object=object", "orientation={horizontal,vertical}", "message=[code]*"
]

# Instance Variables

# PORT: scrollbar.c var_scrollBar
const var_scrollBar = vardecl[
    IV(NAME_message, "[code]*", IV_BOTH, NAME_action, "Message used to inform object"),
    IV(
        NAME_object, "graphical*", IV_BOTH,
        NAME_client, "Graphical to be scrolled scrolled"
    ),
    IV(NAME_placement, "chain", IV_GET, NAME_layout, "Relative automatic placement"),
    IV(NAME_distance, "int", IV_GET, NAME_layout, "Relative distance (pixels)"),
    IV(NAME_status, "name", IV_GET, NAME_event, "Current status for event parsing"),
    SV(
        NAME_orientation, "{horizontal,vertical}", IV_GET | IV_STORE, orientationScrollBar,
        NAME_appearance, "Scroll object horizontal or vertical"
    ),
    SV(
        NAME_view, "int", IV_GET | IV_STORE, viewScrollBar,
        NAME_scroll, "Length of visible part"
    ),
    SV(
        NAME_start, "int", IV_GET | IV_STORE, startScrollBar,
        NAME_scroll, "Start of visible part"
    ),
    SV(
        NAME_length, "int", IV_GET | IV_STORE, lengthScrollBar,
        NAME_scroll, "Total length of object"
    ),
    IV(NAME_bubbleStart, "int", IV_NONE, NAME_internal, "Pixel position of bubble"),
    IV(NAME_bubbleLength, "int", IV_NONE, NAME_internal, "Pixel size of bubble"),
    SV(
        NAME_look, "{xpce,win}", IV_GET | IV_STORE, lookScrollBar,
        NAME_appearance, "Look-and-feel"
    ),
    IV(NAME_drag, "bool", IV_BOTH, NAME_event, "If @on, messages are sent continuously"),
    IV(NAME_amount, "int", IV_NONE, NAME_internal, "Amount to scroll"),
    IV(
        NAME_direction, "{forwards,backwards,goto}", IV_NONE,
        NAME_internal, "Direction in which to scroll or jump"
    ),
    IV(NAME_unit, "{line,page,file}", IV_NONE, NAME_internal, "Unit to scroll"),
    IV(NAME_offset, "int", IV_NONE, NAME_internal, "Offset of down from top of bubble"),
    SV(
        NAME_autoHide, "bool", IV_GET | IV_STORE, autoHideScrollBar,
        NAME_internal, "If @on, hide if all is visible"
    ),
    IV(
        NAME_hover, "bool", IV_GET,
        NAME_internal, "If @on, the pointer is inside the scroll bar"
    )
]

# Send Methods

# PORT: scrollbar.c send_scrollBar
const send_scrollBar = senddecl[
    SM(
        NAME_compute, 0, nothing, computeScrollBar,
        DEFAULT, "Recompute the scrollbar values"
    ),
    SM(
        NAME_convertLoadedObject, 2, T_convertLoadedObject_scrollbar,
        convertLoadedObjectScrollBar,
        DEFAULT, "Convert placement attribute"
    ),
    SM(NAME_event, 1, "event", eventScrollBar, DEFAULT, "Process a user event"),
    SM(
        NAME_initialise, 3, T_initialise_scrollbar, initialiseScrollBar,
        DEFAULT, "Create from object, orientation and message"
    ),
    SM(NAME_unlink, 0, nothing, unlinkScrollBar, DEFAULT, "Stop/disconnect repeat timer"),
    SM(
        NAME_place, 1, "[graphical]", placeScrollBar,
        NAME_area, "Position scrollbar relative to object"
    ),
    SM(
        NAME_bubble, 3, T_bubble_scrollbar, bubbleScrollBar,
        NAME_scroll, "Set length, start and view"
    ),
    SM(NAME_repeat, 0, nothing, repeatScrollBar, NAME_scroll, "Repeat last action")
]

# Get Methods

# PORT: scrollbar.c get_scrollBar
const get_scrollBar = nothing

# Resources

# PORT: scrollbar.c rc_scrollBar
const rc_scrollBar = classvardecl[
    RC(NAME_arrows, "bool", "@off", "Show line up/down arrows at the ends"),
    RC(
        NAME_background, "[elevation|colour]", "ui_scrollbar_background",
        "Colour of the trough"
    ),
    RC(NAME_colour, "[colour]", "@_dialog_bg", "Colour of foreground parts"),
    RC(
        NAME_arrowColour, "[colour]", "ui_button_foreground",
        "Colour of the line up/down arrows"
    ),
    RC(NAME_distance, "int", UXWIN("2", "0"), "Distance to graphical"),
    RC(NAME_look, "{xpce,win}", UXWIN("xpce", "win"), "Ignored: scroll bars have one look"),
    RC(NAME_pen, "int", UXWIN("@_win_pen", "0"), "Thickness of surrounding box"),
    RC(NAME_pressedColour, "colour", "ui_button_pressed", "Background of a pressed arrow"),
    RC(NAME_placement, "chain", "[right,bottom]", "Relative placement"),
    RC(NAME_repeatDelay, "num", "0.35", "OpenLook: time to wait until start of repeat"),
    RC(NAME_repeatInterval, "num", "0.06", "OpenLook: interval between repeats"),
    # SYNC: 11.1.0 xpce a0c9b6b6d
    RC(
        NAME_minThumbLength, "[int]", "@default",
        "Minimal length of the thumb (@default: twice the width)"
    ),
    RC(
        NAME_thumbColour, "[colour]", "@default",
        "Colour of the thumb (@default: from the background)"
    ),
    RC(NAME_width, "[int]", UXWIN("4mm", "@default"), "Width of the scroll_bar"),
    RC(NAME_autoHide, "bool", "@on", "Automatically hide bar if all is shown"),
    RC(NAME_cursor, "cursor", "arrow", nothing)
]

# Class Declaration

# PORT: scrollbar.c scrollBar_termnames
const scrollBar_termnames = [NAME_object, NAME_orientation, NAME_message]

# PORT: scrollbar.c scrollBar_decls
const scrollBar_decls = ClassDecl(
    var_scrollBar, send_scrollBar, get_scrollBar, rc_scrollBar, 3, scrollBar_termnames
)


# PORT: scrollbar.c makeClassScrollBar
@pce function makeClassScrollBar(class::Class)::status
    declareClass(class, scrollBar_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaScrollBar))

    return SUCCEED
end
