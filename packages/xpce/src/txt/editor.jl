# UPSTREAM: swipl-devel packages/xpce/src/txt/editor.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# C's `assign(e, slot, v)` is `@assign e slot v`; `incrInt(x)` is `x = add(x, ONE)`; `max`/`abs` of C ints are Julia's.

mutable struct editor_state
    ElectricTimer::Union{Nothing, PceTimer}
    TextKillRing::Union{Nothing, PceVector}                # `ring` of TextKillRing(): @text_kill_ring
end
const S_editor = editor_state(nothing, nothing)

# PORT: editor.c Caret
@inline Caret(e::Editor)::Int = valInt(e.caret)
# PORT: editor.c Receiver
@inline Receiver(e::Editor)::PceAny = ReceiverOfEditor(e)
# PORT: editor.c Round as Round_editor
@inline Round_editor(n::Int, r::Int)::Int = div(n + (r - 1), r) * r
# PORT: editor.c Before as Before_editor
macro Before_editor(f, t)
    return esc(quote
        if valInt($f) > valInt($t)
            ($f, $t) = ($t, $f)
        end
    end)
end

# PORT: editor.c HasSelection
@inline HasSelection(e::Editor)::Bool = e.mark != e.caret && e.mark_status == NAME_active
# PORT: editor.c SelectionRegion
"`@SelectionRegion e from to`: sets both variables, or reports and fails out of the function."
macro SelectionRegion(e, from, to)
    return esc(quote
        if !HasSelection($e)
            sendPCE($e, NAME_report, NAME_warning, CtoName("No selection"))
            return FAIL
        end
        $from = $e.mark
        $to = $e.caret
        @Before_editor $from $to
    end)
end

# PORT: editor.c Fetch
@inline Fetch(e::Editor, i::Int)::Int = fetch_textbuffer(e.text_buffer, i)
# PORT: editor.c InRegion
@inline InRegion(i::Int, l::Int, h::Int)::Bool =
    (l < h && i >= l && i < h) || (l > h && i >= h && i < l)

# Scroll using line-parameters upto this size for the buffer
# PORT: editor.c MAXPRECISESCROLLING
const MAXPRECISESCROLLING = 10000
# PORT: editor.c MAXLINEBASEDSCROLLING
const MAXLINEBASEDSCROLLING = 25000

# PORT: editor.c isearch_cache
mutable struct isearch_cache
    style::Union{Nothing, Style}       # Style used for search hits
    hit_start::Int                     # Start of a hit
    hit_end::Int                       # Start of a hit
end
# (text.h) typedef struct isearch_cache *ISearchCache
const ISearchCache = isearch_cache

# (C declares the next two at "FETCH"; Julia reads the types of signatures when the file loads)
# PORT: editor.c fragment_cell
mutable struct fragment_cell
    fragment::Fragment                 # Fragment in the cell
    style::Style                       # Style that belongs to it
    next::Union{Nothing, fragment_cell} # next in chain
end
# PORT: editor.c FragmentCell
const FragmentCell = fragment_cell

# PORT: editor.c fragment_cache
mutable struct fragment_cache
    active::Union{Nothing, FragmentCell} # list of active fragments
    current::Fragment                  # current fragment
    index::Int                         # current index
    attributes::UInt                   # Current (fragment) attributes
    font::FontObj                      # current (fragment) font
    colour::Colour                     # current (fragment) colour
    background::PceAny                 # current (fragment) background
    underline::PceAny                  # current (fragment) underline
    left_margin::Int                   # current left margin
    right_margin::Int                  # current right margin
    initial_state::Bool                # state after reset
end
# (text.h) typedef struct fragment_cache *FragmentCache
const FragmentCache = fragment_cache

# ── CREATE ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c initialiseEditor
@pce function initialiseEditor(
    e::Editor, tb::TextBuffer, w::PceInt, h::PceInt, tmw::PceInt
)::status
    sz = Size(getClassVariableValueObject(e, NAME_size))

    isDefault(tb) && (tb = TextBuffer(newObject(GD.ClassTextBuffer)))
    isDefault(tmw) && (tmw = ZERO)

    @assign e size newObject(GD.ClassSize, sz.w, sz.h)
    notDefault(w) && @assign e.size w w
    notDefault(h) && @assign e.size h h

    initialiseDevice(e)                    # also obtains class-variables!
    @assign e text_buffer tb
    fontEditor(e, e.font, DEFAULT)         # Initialize bold_font
    fw = getAvgCharWidthFont(e.font)
    fh = getHeightFont(e.font)
    iw = toInt(valInt(e.size.w) * valInt(fw) + 2 * TXT_X_MARGIN)
    ih = toInt(valInt(e.size.h) * valInt(fh) + 2 * TXT_Y_MARGIN)

    @assign e text_image newObject(GD.ClassTextImage, e, iw, ih)
    @assign e scroll_bar newObject(GD.ClassScrollBar, e, NAME_vertical)

    if valInt(tmw) > 0
        @assign e margin newObject(GD.ClassTextMargin, e, tmw, ih)
    else
        @assign e margin NIL
    end
    @assign e text_cursor newObject(GD.ClassTextCursor, e.font)
    sendPCE(e.text_cursor, NAME_active, OFF)
    @assign e caret ZERO
    @assign e mark toInt(tb.size)
    @assign e mark_status NAME_inactive
    @assign e mark_ring newObject(GD.ClassVector)
    @assign e selected_fragment NIL
    @assign e selected_fragment_style newObject(GD.ClassStyle)
    boldStyle(e.selected_fragment_style, ON)
    @assign e bindings newObject(GD.ClassKeyBinding, NIL, NAME_editor)
    @assign e focus_function NIL
    @assign e kill_location NIL
    @assign e search_direction NAME_forward
    @assign e search_string NIL
    @assign e search_origin ZERO
    @assign e search_base ZERO
    @assign e search_wrapped NIL
    @assign e search_wrapped_warned OFF
    @assign e selection_origin ZERO
    @assign e selection_unit NAME_character
    @assign e editable ON
    @assign e error_message NIL
    @assign e left_margin ZERO
    @assign e auto_newline OFF
    @assign e file NIL
    @assign e dabbrev_target NIL
    @assign e dabbrev_reject NIL
    @assign e dabbrev_pos NIL
    @assign e dabbrev_origin NIL
    @assign e placeholder NIL
    @assign e focus_border ON
    @assign e styles newObject(GD.ClassSheet)

    e.fragment_cache = newFragmentCache(e)
    e.isearch_cache = newISearchCache(e)

    sendPCE(e.text_image, NAME_cursor, getClassVariableValueObject(e, NAME_cursor))
    sendPCE(e.text_image, NAME_set, e.scroll_bar.area.w, ZERO)
    td = valNum(e.tab_distance) * valNum(getAvgCharWidthFont(e.font))
    tabDistanceTextImage(e.text_image, toNum(td))
    heightGraphical(e.scroll_bar, ih)
    displayDevice(e, e.scroll_bar, DEFAULT)
    displayDevice(e, e.text_image, DEFAULT)
    displayDevice(e, e.text_cursor, DEFAULT)
    ew = add(e.scroll_bar.area.w, e.text_image.area.w)

    if notNil(e.margin)
        sendPCE(e.margin, NAME_set, ew)
        ew = add(ew, e.margin.area.w)
        displayDevice(e, e.margin, DEFAULT)
    end

    updateStyleCursorEditor(e)             # also does position
    sendPCE(tb, NAME_attach, e)
    geometryEditor(e, ZERO, ZERO, ew, ih)

    return SUCCEED
end

# PORT: editor.c getConvertEditor
@pce function getConvertEditor(ctx::PceAny, v::View)::Union{Nothing, Editor}
    return v.editor
end

# PORT: editor.c unlinkEditor
@pce function unlinkEditor(e::Editor)::status
    view = Receiver(e)
    timer = S_editor.ElectricTimer

    if timer !== nothing && Message(timer.message).receiver == e
        stopTimer(timer)
        msg = Message(timer.message)
        @assign msg receiver NIL
    end

    if notNil(e.text_buffer)
        sendPCE(e.text_buffer, NAME_detach, e)
        @assign e text_buffer NIL
    end
    if e.fragment_cache !== nothing
        freeFragmentCache(e.fragment_cache)
        e.fragment_cache = nothing
    end
    if e.isearch_cache !== nothing
        freeISearchCache(e.isearch_cache)
        e.isearch_cache = nothing
    end

    unlinkDevice(e)

    freeObject(e.text_image)               # make sure
    freeObject(e.scroll_bar)
    freeObject(e.text_cursor)

    if instanceOfObject(view, GD.ClassView) && !isFreedObj(view)
        sendPCE(view, NAME_free)
    end

    return SUCCEED
end

# PORT: editor.c lostTextBufferEditor
@pce function lostTextBufferEditor(e::Editor)::status
    !onFlag(e, F_FREED | F_FREEING) && sendPCE(Receiver(e), NAME_free)

    return SUCCEED
end

# ── REDRAW ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c RedrawAreaEditor
@pce function RedrawAreaEditor(e::Editor, a::Area)::status
    obg = r_background(getClassVariableValueObject(e, NAME_background))

    RedrawAreaDevice(e, a)
    if e.pen != ZERO
        p = valInt(e.pen)
        rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
        th = valInt(e.text_image.area.y)

        initialiseDeviceGraphical(e, rx, ry, rw, rh)
        x, y, w, h = rx[], ry[], rw[], rh[]
        y += th
        h -= th

        # test for overlap with border
        if valInt(a.x) < p ||
            valInt(a.y) < p ||
            valInt(a.x) + valInt(a.w) > w - p ||
            valInt(a.y) + valInt(a.h) > h - p
            field = e.focus_border == ON
            focus = field && hasInputFocusGraphical(e)
            old = r_colour(
                getClassVariableValueObject(
                    e, focus ? NAME_accentColour : NAME_borderColour
                )
            )

            r_thickness(p + (focus ? 1 : 0))
            r_dash(NAME_none)
            r_rounded_frame(x, y, w, h, field ? FIELD_RADIUS : 0, obg)
            r_thickness(1)
            r_colour(old)
        end
    end

    r_background(obg)

    return SUCCEED
end

# ── CLONE/SAVE/LOAD ─────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c storeEditor
@pce function storeEditor(e::Editor, file::FileObj)::status
    return storeSlotsObject(e, file)
end

# PORT: editor.c loadFdEditor
@pce function loadFdEditor(e::Editor, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(e, fd, def)

    !isBoolean(e.focus_border) && @assign e focus_border ON  # saved before it existed
    e.fragment_cache = newFragmentCache(e)
    e.internal_mark = 0

    return SUCCEED
end

# PORT: editor.c cloneEditor
@pce function cloneEditor(e::Editor, clone::Editor)::status
    clonePceSlots(e, clone)

    e.fragment_cache = newFragmentCache(e)

    return SUCCEED
end

# ── TEXT-BUFFER ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c textBufferEditor
@pce function textBufferEditor(e::Editor, tb::TextBuffer)::status
    if e.text_buffer != tb
        ti = e.text_image

        selectedFragmentEditor(e, NIL)
        sendPCE(e.text_buffer, NAME_detach, e)

        @assign e text_buffer tb
        @assign e caret ZERO
        @assign e mark toInt(tb.size)
        @assign e mark_status NAME_inactive
        e.fragment_cache !== nothing &&
            resetFragmentCache(e.fragment_cache, e.text_buffer)

        sendPCE(tb, NAME_attach, e)

        ChangedEntireTextImage(ti)
        requestComputeGraphical(e, DEFAULT)
    end

    return SUCCEED
end

# ── CURSOR ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c buttons
@pce function buttons()::Int
    ev = getValueVar(GD.EVENT)

    instanceOfObject(ev, GD.ClassEvent) && return valInt(EventObj(ev).buttons)

    return 0
end

# PORT: editor.c showCaretAtEditor
@pce function showCaretAtEditor(e::Editor, caret::PceInt)::status
    x, y, w, h, b = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)
    displaced = notDefault(caret)

    caret = normalise_index_editor(e, isDefault(caret) ? e.caret : caret)
    if get_character_box_textimage(e.text_image, valInt(caret), x, y, w, h, b)
        x[] += valInt(e.text_image.area.x)
        y[] += valInt(e.text_image.area.y)
        if w[] <= 0 ||
            valInt(caret) >= e.text_buffer.size ||
            tisendsline(e.text_buffer.syntax, Fetch(e, valInt(caret)))
            w[] = valInt(getAvgCharWidthFont(e.font))  # no character there
        end

        setTextCursor(
            e.text_cursor, toInt(x[]), toInt(y[]), toInt(w[]), toInt(h[]), toInt(b[])
        )
        displaced && requestComputeGraphical(e, NAME_showCaretAt)

        return SUCCEED
    end

    return FAIL
end

# PORT: editor.c updateCursorEditor
@pce function updateCursorEditor(e::Editor)::status
    return showCaretAtEditor(e, DEFAULT)
end

# PORT: editor.c electricCaretEditor
@pce function electricCaretEditor(e::Editor, caret::PceInt, time::Num)::status
    S = S_editor

    @TRY showCaretAtEditor(e, caret)

    if S.ElectricTimer === nothing
        isDefault(time) && (time = toNum(0.5))

        S.ElectricTimer = globalObject(
            NAME_electricTimer,
            GD.ClassTimer,
            time,
            newObject(GD.ClassMessage, e, NAME_showCaretAt)
        )
    else
        msg = Message(S.ElectricTimer.message)
        @assign msg receiver e
        notDefault(time) && intervalTimer(S.ElectricTimer, time)
    end

    return startTimer(S.ElectricTimer, NAME_once, DEFAULT)
end

# PORT: editor.c updateStyleCursorEditor
@pce function updateStyleCursorEditor(e::Editor)::status
    sendPCE(e.text_cursor, NAME_font, e.font)

    return updateCursorEditor(e)
end

# PORT: editor.c showCaretEditor
@pce function showCaretEditor(e::Editor, show::BoolObj)::status
    DisplayedGraphical(e.text_cursor, show)

    return SUCCEED
end

# ── SCROLLBAR ───────────────────────────────────────────────────────────────────────────────────────────

# Scrollbar updates. This can all be  optimised  further, both by scanning the text only once, avoiding fetch() while scanning and
# finally and most importantly, by caching some of these values, such as the start-line of the view and the number of lines in the
# buffer.

# PORT: editor.c bubbleScrollBarEditor
@pce function bubbleScrollBarEditor(e::Editor, sb::ScrollBar)::status
    tb = e.text_buffer
    start = getStartTextImage(e.text_image, ONE)

    if tb.size < MAXPRECISESCROLLING
        return bubbleScrollBarTextImage(e.text_image, sb)
    elseif tb.size < MAXLINEBASEDSCROLLING # short, work line-based
        len = countLinesEditor(e, ZERO, toInt(tb.size))
        first = sub(getLineNumberEditor(e, start), ONE)  # 1-based!
        view = countLinesEditor(e, start, e.text_image.var"end")

        if tb.size > 0 && !tisendsline(tb.syntax, Fetch(e, tb.size - 1))
            len = add(len, ONE)            # incomplete last line
        end

        if valInt(e.text_image.var"end") > 0 &&
            !tisendsline(tb.syntax, Fetch(e, valInt(e.text_image.var"end") - 1))
            view = add(view, ONE)
        end

        return bubbleScrollBar(sb, len, first, view)
    else                                   # long, work character-based
        len = toInt(tb.size)
        view = getViewTextImage(e.text_image)

        return bubbleScrollBar(sb, len, start, view)
    end
end

# PORT: editor.c getStartEditor
@pce function getStartEditor(e::Editor, line::PceInt)::PceInt
    return getStartTextImage(e.text_image, line)
end

# PORT: editor.c getViewEditor
@pce function getViewEditor(e::Editor)::PceInt
    return getViewTextImage(e.text_image)
end

# PORT: editor.c getLengthEditor
@pce function getLengthEditor(e::Editor)::PceInt
    return toInt(e.text_buffer.size)
end

# ── LABEL ───────────────────────────────────────────────────────────────────────────────────────────────

# The label is displayed by a markup_text, see labelMarkup().

# PORT: editor.c labelEditor
@pce function labelEditor(e::Editor, lbl::CharArray)::status
    markup = labelMarkup(lbl)
    markup === nothing && return FAIL

    showLabelEditor(e, ON)
    @TRY sendPCE(e.label_text, NAME_markup, markup)
    geometryEditor(e, DEFAULT, DEFAULT, DEFAULT, DEFAULT)

    return SUCCEED
end

# A label that is a markup is returned as is, other labels as a name.

# PORT: editor.c getLabelEditor
@pce function getLabelEditor(e::Editor)::Union{Nothing, CharArray}
    if notNil(e.label_text)
        markup = e.label_text.markup

        instanceOfObject(markup, GD.ClassMarkup) && return markup
        text = getPCE(e.label_text, NAME_text)
        text !== nothing && return getValueCharArray(text)
    end

    return nothing
end

# PORT: editor.c showLabelEditor
@pce function showLabelEditor(e::Editor, val::BoolObj)::status
    if isNil(e.label_text)
        if val == ON
            @assign e label_text newObject(
                GD.ClassMarkupText,
                labelMarkup(GetLabelNameName(e.name)),
                e.area.w,
                getClassVariableValueObject(e, NAME_labelFont)
            )
            sendPCE(e.label_text, NAME_ellipsize, NAME_end)
            displayDevice(e, e.label_text, DEFAULT)
            return geometryEditor(e, DEFAULT, DEFAULT, DEFAULT, DEFAULT)
        else
            return SUCCEED
        end
    end

    if e.label_text.displayed != val
        DisplayedGraphical(e.label_text, val)
        return geometryEditor(e, DEFAULT, DEFAULT, DEFAULT, DEFAULT)
    end

    return SUCCEED
end

# PORT: editor.c getShowLabelEditor
@pce function getShowLabelEditor(e::Editor)::BoolObj
    notNil(e.label_text) && return e.label_text.displayed

    return OFF
end

# ── MARGIN ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c marginWidthEditor
@pce function marginWidthEditor(e::Editor, width::PceInt)::status
    if getMarginWidthEditor(e) != width
        if isNil(e.margin)
            @assign e margin newObject(GD.ClassTextMargin, e, width, e.area.h)
            displayDevice(e, e.margin, DEFAULT)
        else
            setGraphical(e.margin, DEFAULT, DEFAULT, width, DEFAULT)
        end

        geometryEditor(e, DEFAULT, DEFAULT, DEFAULT, DEFAULT)
    end

    return SUCCEED
end

# PORT: editor.c getMarginWidthEditor
@pce function getMarginWidthEditor(e::Editor)::PceInt
    notNil(e.margin) && return e.margin.area.w

    return ZERO
end

# PORT: editor.c selectedFragmentEditor
@pce function selectedFragmentEditor(e::Editor, fr::Fragment)::status
    if e.selected_fragment != fr
        if notNil(e.selected_fragment)
            f = e.selected_fragment
            ChangedRegionEditor(e, toInt(f.start), toInt(f.start + f.length))
        end

        @assign e selected_fragment fr

        notNil(fr) && ChangedRegionEditor(e, toInt(fr.start), toInt(fr.start + fr.length))
    end

    return SUCCEED
end

# PORT: editor.c nfdStyleEditor
@pce function nfdStyleEditor(e::Editor, style::Style)::status
    @assign e nfd_style style
    ChangedEditor(e)
    return SUCCEED
end

# What an editor that holds no text shows in place of it, so that an empty one can say what it is for.  `text_image' paints it --
# see paint_placeholder() in textimage.c -- as that is what covers the text area and clears it on every redraw.

# PORT: editor.c placeholderEditor
@pce function placeholderEditor(e::Editor, placeholder::CharArray)::status
    if e.placeholder != placeholder
        @assign e placeholder placeholder
        e.text_buffer.size == 0 && changedEntireImageGraphical(e.text_image)  # no line changed
    end
    return SUCCEED
end

# PORT: editor.c selectedFragmentStyleEditor
@pce function selectedFragmentStyleEditor(e::Editor, style::Style)::status
    if e.selected_fragment_style != style
        @assign e selected_fragment_style style
        if notNil(e.selected_fragment)
            f = e.selected_fragment
            ChangedRegionEditor(e, toInt(f.start), toInt(f.start + f.length))
        end
    end

    return SUCCEED
end

# PORT: editor.c hoverFragmentIconEditor
@pce function hoverFragmentIconEditor(e::Editor, f::Fragment, a::Area)::status
    return SUCCEED
end

# ── GEOMETRY ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c geometryEditor
@pce function geometryEditor(
    e::Editor, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    pen = valInt(e.pen)
    a = e.area
    sbobj::PceAny = e.text_image
    fh = valInt(getHeightFont(e.font))

    if e.badBoundingBox == ON && (isDefault(w) || isDefault(h))
        clearArea(a)
        # simplyfied computeBoundingBoxDevice(): we should consider non-displayed grs too ... See label and scrollbar hiding
        @for_cell cell e.graphicals begin
            gr = Graphical(cell.value)
            unionNormalisedArea(a, gr.area)
        end
        relativeMoveArea(a, e.offset)
        @assign e badBoundingBox OFF
    end

    isDefault(x) && (x = a.x)
    isDefault(y) && (y = a.y)
    isDefault(w) && (w = a.w)
    isDefault(h) && (h = a.h)
    valInt(w) < 50 && (w = toInt(50))
    @DEBUG NAME_editor Cprintf(
        "geometryEditor(%s, %d, %d, %d, %d)\n",
        pp(e),
        valInt(x),
        valInt(y),
        valInt(w),
        valInt(h)
    )

    if notNil(e.label_text) && e.label_text.displayed == ON
        sendPCE(e.label_text, NAME_set, ZERO, ZERO, w, DEFAULT)
        ComputeGraphical(e.label_text)
        iy = valInt(e.label_text.area.h)
    else
        iy = 0
    end

    # make sure at least line fits!
    if valInt(h) - iy - fh - 2 * TXT_Y_MARGIN < 0
        h = toInt(iy + fh + 2 * TXT_Y_MARGIN)
    end
    ih = valInt(h)

    sw = isNil(e.scroll_bar) ? 0 : valInt(getMarginScrollBar(e.scroll_bar))
    mw = notNil(e.margin) ? valInt(e.margin.area.w) : 0
    iw = valInt(w) - abs(sw) - mw
    @DEBUG NAME_editor Cprintf("sw = %d, mw = %d, iw = %d\n", sw, mw, iw)
    @assign e.size w divPCE(toInt(iw), getAvgCharWidthFont(e.font))
    @assign e.size h divPCE(h, getHeightFont(e.font))
    ix = sw < 0 ? -sw : 0
    mx = ix + iw - pen

    if notNil(e.margin)
        if getClassVariableValueObject(e.margin, NAME_placement) == NAME_left
            mx = ix
            ix += mw
        else
            sbobj = e.margin
        end
    end

    sendPCE(e.text_image, NAME_set, toInt(ix), toInt(iy), toInt(iw), toInt(ih - iy))
    notNil(e.margin) &&
        sendPCE(e.margin, NAME_set, toInt(mx), toInt(iy), DEFAULT, toInt(ih - iy))
    notNil(e.scroll_bar) && placeScrollBar(e.scroll_bar, sbobj)

    return geometryDevice(e, x, y, DEFAULT, DEFAULT)
end

# PORT: editor.c requestGeometryEditor
@pce function requestGeometryEditor(
    e::Editor, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(w)
        w = mul(w, getAvgCharWidthFont(e.font))
    elseif notNil(e.request_compute)
        w = mul(e.size.w, getAvgCharWidthFont(e.font))
    end
    if notDefault(h)
        h = mul(h, getHeightFont(e.font))
    elseif notNil(e.request_compute)
        h = mul(e.size.h, getHeightFont(e.font))
    end

    v = Receiver(e)
    if instanceOfObject(v, GD.ClassWindow)
        requestGeometryWindow(v, x, y, w, h)
    else
        requestGeometryGraphical(e, x, y, w, h)
    end

    return SUCCEED
end

# PORT: editor.c SizeEditor
@pce function SizeEditor(e::Editor, size::Size)::status
    return doSetGraphical(e, DEFAULT, DEFAULT, size.w, size.h)
end

# PORT: editor.c getSizeEditor
@pce function getSizeEditor(e::Editor)::Size
    return e.size
end

# PORT: editor.c getWidthEditor
@pce function getWidthEditor(e::Editor)::PceInt
    return e.size.w
end

# PORT: editor.c getHeightEditor
@pce function getHeightEditor(e::Editor)::PceInt
    return e.size.h
end

# ── STYLES ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c styleEditor
@pce function styleEditor(e::Editor, name::Name, style::Style)::status
    if isNil(style)
        deleteSheet(e.styles, name)
    else
        valueSheet(e.styles, name, style)
    end

    ChangedEditor(e)

    return SUCCEED
end

# PORT: editor.c stylesEditor
@pce function stylesEditor(e::Editor, styles::Sheet)::status
    @assign e styles styles
    ChangedEditor(e)

    return SUCCEED
end

# ── FETCH ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c newFragmentCache
@pce function newFragmentCache(e::Editor)::FragmentCache
    fc = fragment_cache(
        nothing, NIL, 0, UInt(0), DEFAULT, DEFAULT, DEFAULT, DEFAULT, 0, 0, false
    )

    fc.active = nothing
    fc.initial_state = false
    resetFragmentCache(fc, e.text_buffer)

    return fc
end

# PORT: editor.c freeFragmentCache
@pce function freeFragmentCache(fc::FragmentCache)::Nothing
    resetFragmentCache(fc, NIL)
end

# PORT: editor.c resetFragmentCache
@pce function resetFragmentCache(fc::FragmentCache, tb::TextBuffer)::Nothing
    if !fc.initial_state
        fc.active = nothing
        fc.index = -1
        fc.attributes = 0
        fc.font = DEFAULT
        fc.colour = DEFAULT
        fc.background = DEFAULT
        fc.underline = DEFAULT
        fc.left_margin = 0
        fc.right_margin = 0
        fc.initial_state = true
    end

    fc.current = isNil(tb) ? NIL : tb.first_fragment
end

# PORT: editor.c indexFragmentCache
@pce function indexFragmentCache(fc::FragmentCache, e::Editor, i::Int)::Nothing
    changed = 0

    if i < fc.index                        # No incremental index when back
        resetFragmentCache(fc, e.text_buffer)
    end

    # Delete those we passed. C walks with `FragmentCell *C`, the address of the link: here the cell before it, or nothing
    prev::Union{Nothing, FragmentCell} = nothing
    c = fc.active
    while c !== nothing
        if i >= c.fragment.start + c.fragment.length
            prev === nothing ? (fc.active = c.next) : (prev.next = c.next)
            @DEBUG NAME_fragment Cprintf(
                "Passed %s fragment (%ld, %ld)\n",
                pp(c.fragment.style),
                c.fragment.start,
                c.fragment.length
            )
            changed += 1
        else
            prev = c
        end
        c = c.next
    end

    # Add new ones entered
    while notNil(fc.current) && i >= fc.current.start
        fr = fc.current

        if i < fr.start + fr.length
            s = getValueSheet(e.styles, fr.style)

            if s !== nothing
                @DEBUG NAME_fragment Cprintf(
                    "Enter %s fragment (%ld, %ld) (style = %s)\n",
                    pp(fr.style),
                    fr.start,
                    fr.length,
                    pp(s)
                )
                fc.active = fragment_cell(fr, s, fc.active)
                changed += 1
            end
        end
        fc.current = fr.next
    end

    if changed != 0
        f::FontObj = DEFAULT
        bg::PceAny = DEFAULT
        col::Colour = DEFAULT
        underline::PceAny = DEFAULT
        fl = 0
        bgl = 0
        ugl = 0
        cl = 0
        lm = 0
        rm = 0                             # margins
        attributes = UInt(0)

        cell = fc.active
        while cell !== nothing
            st = cell.style
            len = cell.fragment.length

            lm += valInt(st.left_margin)
            rm += valInt(st.right_margin)

            if st.attributes & TXT_HIDDEN != 0
                hidden = cell.fragment

                indexFragmentCache(fc, e, hidden.start + hidden.length)
                return nothing
            end

            attributes |= st.attributes % UInt

            if notDefault(st.font)
                if isDefault(f) || len < fl
                    f = st.font
                    fl = len
                end
            end
            if notDefault(st.colour)
                if isDefault(col) || len < cl
                    col = st.colour
                    cl = len
                end
            end
            if notDefault(st.background)
                if isDefault(bg) || len < bgl
                    bg = st.background
                    bgl = len
                end
            end
            if notDefault(st.underline)
                if isDefault(underline) || len < ugl
                    underline = st.underline
                    ugl = len
                end
            end
            cell = cell.next
        end

        fc.font = f
        fc.colour = col
        fc.background = bg
        fc.underline = underline
        fc.attributes = attributes
        fc.right_margin = rm
        fc.left_margin = lm
        @DEBUG NAME_fragment Cprintf(
            "---> Font: %s; attributes: 0x%lx\n", pp(f), attributes
        )
    end

    fc.initial_state = false
    fc.index = i
end

# PORT: editor.c newISearchCache
@pce function newISearchCache(e::Editor)::ISearchCache
    return isearch_cache(nothing, 0, 0)
end

# PORT: editor.c freeISearchCache
@pce function freeISearchCache(ic::ISearchCache)::Nothing
    return nothing                         # C gives the memory back, no more
end

# PORT: editor.c seek_editor
@pce function seek_editor(obj::PceAny, index::Int)::Nothing
    e = Editor(obj)

    indexFragmentCache(e.fragment_cache, e, index)
end

# PORT: editor.c scan_editor
@pce function scan_editor(
    obj::PceAny, index::Int, dir::Int, how::Int, category::Int, eof::Ref{Int}
)::Int
    e = Editor(obj)
    tb = e.text_buffer
    s = tb.syntax
    size = tb.size
    cat = category % UInt16

    eof[] = 0

    if how == TEXT_SCAN_FOR
        if dir > 0
            while index < size
                tischtype(s, fetch_textbuffer(tb, index), cat) && @goto out
                index += 1
            end
            @goto out_eof
        else                               # dir < 0
            while index >= 0
                tischtype(s, fetch_textbuffer(tb, index), cat) && @goto out
                index -= 1
            end
            @goto out_eof
        end
    else                                   # TEXT_SKIP_OVER
        if dir > 0
            while index < size
                !tischtype(s, fetch_textbuffer(tb, index), cat) && @goto out
                index += 1
            end
            @goto out_eof
        else                               # dir < 0
            while index >= 0
                !tischtype(s, fetch_textbuffer(tb, index), cat) && @goto out
                index -= 1
            end
            @goto out_eof
        end
    end

    @label out_eof
    eof[] = 1
    @label out
    if index < 0
        index = 0
    elseif index > size
        index = size
    end

    return index
end

# PORT: editor.c GRAPHICS_START
const GRAPHICS_START = 0o1 % Int           # ^A

# PORT: editor.c fetch_editor
@pce function fetch_editor(obj::PceAny, tc::text_char)::Int
    e = Editor(obj)
    fc::FragmentCache = e.fragment_cache
    index = fc.index

    c = Fetch(e, index)                    # C: tc->value.c
    tc.value = c
    tc.type = CHAR_ASCII
    tc.font = fc.font
    tc.colour = fc.colour
    tc.background = fc.background
    tc.attributes = fc.attributes % UInt8
    tc.underline = fc.underline
    tc.index = index

    if c == GRAPHICS_START &&
        Fetch(e, index + 2) == GRAPHICS_START &&
        hasGetMethodObject(e, NAME_diagram)
        grindex = Fetch(e, index + 1)
        gr = getPCE(e, NAME_diagram, toInt(grindex))

        if gr !== nothing
            tc.value = Graphical(gr)
            tc.type = CHAR_GRAPHICAL

            indexFragmentCache(fc, e, index + 3)
            return fc.index
        end
    end

    if e.focus_function == NAME_Isearch    # actively searching
        ic::ISearchCache = e.isearch_cache

        if ic.style === nothing
            is = getClassVariableValueObject(e, NAME_isearchOtherStyle)
            is === nothing && (is = NIL)
            ic.style = is
        end

        if notNil(ic.style)
            s = ic.style

            @label again
            if index >= ic.hit_start && index < ic.hit_end
                if c != Int('\n')
                    tc.attributes |= s.attributes % UInt8
                    notDefault(s.font) && (tc.font = s.font)
                    notDefault(s.colour) && (tc.colour = s.colour)
                    notDefault(s.background) && (tc.background = s.background)
                end
            elseif notNil(e.search_string)
                len = valInt(getSizeCharArray(e.search_string))
                tb = e.text_buffer

                if len > 0 && match_textbuffer(
                    tb, index, e.search_string.data, e.exact_case == ON, false
                )
                    ic.hit_start = index
                    ic.hit_end = index + len
                    @goto again
                end
            end
        end
    end

    if e.mark_status != NAME_inactive && InRegion(index, valInt(e.mark), valInt(e.caret))
        sel::Union{Nothing, Style} = e.selection_style

        if isisearchingEditor(e)           # @nil: as the selection
            is = getClassVariableValueObject(e, NAME_isearchStyle)
            is !== nothing && notNil(is) && (sel = is)
        end

        if sel === nothing || isDefault(sel)
            tc.attributes ⊻= TXT_HIGHLIGHTED
        else
            tc.attributes |= sel.attributes % UInt8
            notDefault(sel.font) && (tc.font = sel.font)
            notDefault(sel.colour) && (tc.colour = sel.colour)
            notDefault(sel.background) && (tc.background = sel.background)
        end
    end

    if notNil(e.nfd_style) && !isDefault(e.nfd_style)
        ns = e.nfd_style
        nfd = false

        if uchar_display_width(c % UInt32) == 0          # this char is a combining mark
            nfd = true
        elseif index + 1 < e.text_buffer.size &&         # next char is a combining mark
            uchar_display_width(Fetch(e, index + 1) % UInt32) == 0
            nfd = true
        end

        if nfd
            notDefault(ns.background) && (tc.background = ns.background)
            notDefault(ns.colour) && (tc.colour = ns.colour)
            tc.attributes |= ns.attributes % UInt8
        end
    end

    if notNil(e.selected_fragment)
        fr = e.selected_fragment
        fs = e.selected_fragment_style

        if index >= fr.start && index < fr.start + fr.length
            tc.attributes |= fs.attributes % UInt8
            notDefault(fs.font) && (tc.font = fs.font)
            notDefault(fs.colour) && (tc.colour = fs.colour)
            notDefault(fs.background) && (tc.background = fs.background)
        end
    end

    if isDefault(tc.font)
        if tc.attributes & TXT_BOLDEN != 0 && notNil(e.bold_font)
            tc.font = e.bold_font
            tc.attributes &= ~TXT_BOLDEN
        else
            tc.font = e.font
        end
    end

    index += 1
    indexFragmentCache(fc, e, index)
    return fc.index
end

# PORT: editor.c margin_editor
@pce function margin_editor(obj::PceAny, left::Ref{Int}, right::Ref{Int})::Nothing
    e = Editor(obj)
    fc::FragmentCache = e.fragment_cache

    left[] = fc.left_margin
    right[] = fc.right_margin
end

# PORT: editor.c getSeekFunctionEditor
@pce function getSeekFunctionEditor(e::Editor)::SeekFunction
    return SeekFunction(seek_editor)
end

# PORT: editor.c getScanFunctionEditor
@pce function getScanFunctionEditor(e::Editor)::ScanFunction
    return ScanFunction(scan_editor)
end

# PORT: editor.c getFetchFunctionEditor
@pce function getFetchFunctionEditor(e::Editor)::FetchFunction
    return FetchFunction(fetch_editor)
end

# PORT: editor.c getMarginFunctionEditor
@pce function getMarginFunctionEditor(e::Editor)::MarginFunction
    return MarginFunction(margin_editor)
end

# PORT: editor.c getFetchEditor
@pce function getFetchEditor(e::Editor, where_::PceInt)::PceInt
    return toInt(Fetch(e, valInt(where_)))
end

# PORT: editor.c getRewindFunctionEditor
@pce function getRewindFunctionEditor(e::Editor)::Union{Nothing, RewindFunction}
    return nothing
end

# ── REDRAW ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c computeEditor
@pce function computeEditor(e::Editor)::status
    if notNil(e.request_compute)
        computeTextImage(e.text_image)
        ensureVisibleEditor(e, DEFAULT, DEFAULT)
        e.request_compute != NAME_showCaretAt && updateCursorEditor(e)
        notNil(e.margin) && changedEntireImageGraphical(e.margin)

        computeDevice(e)
    end

    return SUCCEED
end

# ── WINDOW ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c normalise_index as normalise_index_editor
@pce function normalise_index_editor(e::Editor, index::PceInt)::PceInt
    valInt(index) < 0 && return ZERO
    valInt(index) > e.text_buffer.size && return toInt(e.text_buffer.size)

    return index
end

# PORT: editor.c where_editor
@pce function where_editor(e::Editor, index::PceInt)::Name
    i = valInt(index)

    i < valInt(getStartTextImage(e.text_image, ONE)) && return NAME_above  # above window
    ComputeGraphical(e.text_image)
    i < valInt(e.text_image.var"end") && return NAME_inside                # In the window
    if i == e.text_buffer.size &&          # standing on EOF that is in window
        e.text_image.eof_in_window == ON
        return NAME_inside
    end

    return NAME_below
end

# PORT: editor.c ensureVisibleEditor
@pce function ensureVisibleEditor(e::Editor, from::PceInt, to::PceInt)::status
    ti = e.text_image

    from = isDefault(from) ? e.caret : normalise_index_editor(e, from)
    to = isDefault(to) ? from : normalise_index_editor(e, to)

    if !(from == to && ensureVisibleTextImage(ti, from))
        @Before_editor from to

        if where_editor(e, to) == NAME_below
            @DEBUG NAME_scroll Cprintf("Caret below window\n")
            startTextImage(
                ti,
                getScanTextBuffer(
                    e.text_buffer, getStartTextImage(ti, ONE), NAME_line, ONE, NAME_start
                ),
                ZERO
            )
            if where_editor(e, to) == NAME_below
                @DEBUG NAME_scroll Cprintf("More than one line: centering\n")
                centerWindowEditor(e, to)
                ComputeGraphical(ti)
            end
        elseif valInt(to) < valInt(getStartTextImage(ti, ONE))
            startTextImage(
                ti,
                getScanTextBuffer(
                    e.text_buffer,
                    getStartTextImage(ti, ONE),
                    NAME_line,
                    toInt(-1),
                    NAME_start
                ),
                ZERO
            )
            ComputeGraphical(ti)
            if valInt(to) < valInt(getStartTextImage(ti, ONE))
                centerWindowEditor(e, to)
                ComputeGraphical(ti)
            end
        end

        if valInt(from) < valInt(getStartTextImage(ti, ONE))
            while valInt(from) < valInt(getStartTextImage(ti, ONE))
                startTextImage(
                    ti,
                    getScanTextBuffer(
                        e.text_buffer,
                        getStartTextImage(ti, ONE),
                        NAME_line,
                        toInt(-1),
                        NAME_start
                    ),
                    ZERO
                )
                ComputeGraphical(ti)
            end
        end
    end

    ensureCaretInWindowEditor(e)           # play save

    return SUCCEED
end

# PORT: editor.c normaliseEditor
@pce function normaliseEditor(e::Editor, start::PceInt, end_::PceInt)::status
    return ensureVisibleEditor(e, start, end_)  # TBD: delete
end

# PORT: editor.c ensureCaretInWindowEditor
@pce function ensureCaretInWindowEditor(e::Editor)::status
    ComputeGraphical(e.text_image)
    start = getStartTextImage(e.text_image, ONE)
    if valInt(e.caret) < valInt(start)
        CaretEditor(e, start)
    else
        if valInt(e.caret) >= valInt(e.text_image.var"end")
            if e.text_image.eof_in_window == ON
                CaretEditor(e, e.text_image.var"end")
            else
                ie = max(0, valInt(e.text_image.var"end") - 1)

                CaretEditor(e, toInt(ie))
            end
        end
    end

    return requestComputeGraphical(e.scroll_bar, DEFAULT)
end

# PORT: editor.c getFirstEditor
@pce function getFirstEditor(e::Editor)::PceInt
    ComputeGraphical(e.text_image)

    return getLineNumberEditor(e, getStartTextImage(e.text_image, ONE))
end

# PORT: editor.c countLinesEditor
@pce function countLinesEditor(e::Editor, from::PceInt, to::PceInt)::PceInt
    return toInt(count_lines_textbuffer(e.text_buffer, valInt(from), valInt(to)))
end

# PORT: editor.c getLinesVisibleEditor
@pce function getLinesVisibleEditor(e::Editor)::Point
    first = getFirstEditor(e)

    last = add(
        countLinesEditor(e, getStartTextImage(e.text_image, ONE), e.text_image.var"end"),
        first
    )

    return answerObject(GD.ClassPoint, first, sub(last, ONE))
end

# ── FEEDBACK ────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c ReceiverOfEditor
@pce function ReceiverOfEditor(e::Editor)::PceAny
    isObject(e.device) && instanceOfObject(e.device, GD.ClassView) && return e.device

    return e
end

# PORT: editor.c reportEditor
@pce function reportEditor(
    e::Editor, kind::Name, fm::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    if notNil(e.error_message)
        msg = PceString()

        isDefault(fm) && (fm = CharArray(kind == NAME_done ? NAME_done : CtoName("")))

        str_writefv(msg, fm, argc, argv)
        str = StringToTempString(msg)
        forwardReceiverCode(e.error_message, Receiver(e), e, kind, str)
        considerPreserveObject(str)
        str_unalloc(msg)

        return SUCCEED
    end

    return reportVisual(e, kind, fm, argc, argv)
end

# PORT: editor.c forwardModifiedEditor
@pce function forwardModifiedEditor(e::Editor, val::BoolObj)::status
    abortIsearchEditor(e, OFF)
    notNil(e.modified_message) &&
        forwardReceiverCode(e.modified_message, Receiver(e), val)

    return SUCCEED
end

# ── FUNCTION MAPPING ────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c getKeyBindingEditor
"C declares `key` as a Name; it is `name|event_id`, and the event_id of a character is a number."
@pce function getKeyBindingEditor(e::Editor, key::EventId)::PceAny
    return getFunctionKeyBinding(e.bindings, key)
end

# PORT: editor.c keyBindingEditor
@pce function keyBindingEditor(e::Editor, key::Name, func::PceAny)::status
    return functionKeyBinding(e.bindings, key, func)
end

# ── TYPING ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c typedEditor
@pce function typedEditor(e::Editor, id::PceAny)::status
    if notNil(e.focus_function)
        if sendPCE(e, e.focus_function, id)
            return SUCCEED
        else
            @assign e focus_function NIL
        end
    end

    return typedKeyBinding(e.bindings, id, Receiver(e))
end

# ->focus_border: @on (default) gives the editor the look of a text entry field: rounded corners and an accent border while it has
# the keyboard focus.  A view sets it to @off: its editor fills the window.

# PORT: editor.c focusBorderEditor
@pce function focusBorderEditor(e::Editor, val::BoolObj)::status
    if e.focus_border != val
        @assign e focus_border val
        changedEntireImageGraphical(e)
    end

    return SUCCEED
end

# PORT: editor.c event_editor
@pce function event_editor(e::Editor, ev::EventObj)::status
    if isAEvent(ev, NAME_focus)
        e.focus_border == ON && changedEntireImageGraphical(e)  # focus border
        if isAEvent(ev, NAME_activateKeyboardFocus)
            sendPCE(e.text_cursor, NAME_active, ON)
            ws_enable_text_input(e, ON)
        elseif isAEvent(ev, NAME_deactivateKeyboardFocus)
            sendPCE(e.text_cursor, NAME_active, OFF)
            ws_enable_text_input(e, OFF)
        end
        return SUCCEED
    end

    eventDevice(e, ev) && return SUCCEED

    isAEvent(ev, NAME_keyboard) && return sendPCE(e, NAME_typed, ev)

    # delete mode on button down
    if isDownEvent(ev)
        sw = getWindowGraphical(e)

        if sw !== nothing && notNil(sw) && sw.keyboard_focus != e
            sendPCE(e, NAME_keyboardFocus, ON)
        end

        endIsearchEditor(e, OFF)
        @assign e focus_function NIL
    end

    mapWheelMouseEvent(ev, e) && return SUCCEED

    # @editor_recogniser is a hook to allow for host-language level redefinition
    recogniser = getObjectFromReferencePce(GD.PCE, NAME_editorRecogniser)
    if recogniser !== nothing && instanceOfObject(recogniser, GD.ClassRecogniser)
        return sendPCE(recogniser, NAME_event, ev)
    end

    # Built-in version
    if isAEvent(ev, NAME_button)
        where_ = getIndexTextImage(e.text_image, ev)
        select_modifier = Modifier(getClassVariableValueObject(e, NAME_selectModifier))
        caret_modifier = Modifier(getClassVariableValueObject(e, NAME_caretModifier))

        where_ === nothing && return FAIL

        if isDownEvent(ev)
            rval = FAIL

            focusGraphical(e, DEFAULT, DEFAULT, DEFAULT)

            if isAEvent(ev, NAME_msLeftDown)
                if hasModifierEvent(ev, select_modifier)
                    if getMulticlickEvent(ev) == NAME_double
                        @assign e selection_unit NAME_word
                    elseif getMulticlickEvent(ev) == NAME_triple
                        @assign e selection_unit NAME_line
                    else
                        @assign e selection_unit NAME_character
                    end

                    rval = selectionOriginEditor(e, where_)
                end
                if hasModifierEvent(ev, caret_modifier) &&
                    getMulticlickEvent(ev) == NAME_single
                    rval = CaretEditor(e, where_)
                end

                return rval
            end

            isAEvent(ev, NAME_msRightDown) &&
                hasModifierEvent(ev, select_modifier) &&
                return selectionExtendEditor(e, where_)
        else
            if isAEvent(ev, NAME_msMiddleUp) && hasModifierEvent(ev, select_modifier)
                sendPCE(e, NAME_paste, NAME_primary)
                return SUCCEED
            elseif hasModifierEvent(ev, select_modifier)
                selectionExtendEditor(e, where_)
                selectionToCutBufferEditor(e, DEFAULT)
            end
        end

        if hasModifierEvent(ev, select_modifier) &&
            (isAEvent(ev, NAME_msLeftDrag) || isAEvent(ev, NAME_msRightDrag))
            return selectionExtendEditor(e, where_)
        end
    end

    return FAIL
end

# PORT: editor.c eventEditor
@pce function eventEditor(e::Editor, ev::EventObj)::status
    rval = event_editor(e, ev)

    if rval && !isFreedObj(e)
        if (isAEvent(ev, NAME_keyboard) || isAEvent(ev, NAME_button)) &&
            e.bindings.prefix == NAME_
            markUndoTextBuffer(e.text_buffer)
        end

        if notNil(e.text_buffer) && notNil(e.request_compute)
            @assign e caret normalise_index_editor(e, e.caret)
            ensureVisibleEditor(e, e.caret, e.caret)
        end
    end

    return rval
end

# PORT: editor.c cuaKeyAsPrefixEditor
@pce function cuaKeyAsPrefixEditor(e::Editor, ev::EventObj)::status
    if instanceOfObject(ev, GD.ClassEvent)
        valInt(ev.buttons) & BUTTON_shift != 0 && return SUCCEED
    end

    !HasSelection(e) && return SUCCEED

    ws_wait_for_key(250) && return SUCCEED

    return FAIL
end

# ── EDIT FUNCTIONS ──────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c UArg as UArg_editor
@inline UArg_editor(arg)::Int = isDefault(arg) ? 1 : valInt(arg)
# PORT: editor.c MustBeEditable
macro MustBeEditable(e)
    return esc(:(@TRY verify_editable_editor($e)))
end

# PORT: editor.c verify_editable_editor
@pce function verify_editable_editor(e::Editor)::status
    if e.editable == OFF
        sendPCE(e, NAME_report, NAME_warning, CtoName("Text is read-only"))
        return FAIL
    end

    return SUCCEED
end

# The character ->insert_self and friends insert: chr or, by default, the one typed.  SDL names the Tab key rather than sending ^I.

# PORT: editor.c insert_character
@pce function insert_character(e::Editor, chr::PceInt, c::Ref{UInt32})::status
    if isDefault(chr)
        ev = getValueVar(GD.EVENT)

        if instanceOfObject(ev, GD.ClassEvent) && isInteger(EventObj(ev).id)
            c[] = valInt(EventObj(ev).id) % UInt32
        elseif instanceOfObject(ev, GD.ClassEvent) && EventObj(ev).id == NAME_TAB
            c[] = UInt32('\t')
        else
            return errorPce(e, NAME_noCharacter)
        end
    else
        c[] = valInt(chr) % UInt32
    end

    return SUCCEED
end

# PORT: editor.c insert_editor
@pce function insert_editor(e::Editor, times::PceInt, chr::PceInt, fill::Bool)::status
    c = Ref{UInt32}(0)
    s = LocalString(true, 1)               # wide-character string!

    @MustBeEditable e
    if HasSelection(e) &&
        getClassVariableValueObject(e, NAME_insertDeletesSelection) == ON
        deleteSelectionEditor(e)
    end

    fill && e.fill_mode == ON && return insertSelfFillEditor(e, times, chr)

    isDefault(times) && (times = ONE)

    !insert_character(e, chr, c) && return FAIL

    str_store(s, 0, c[])
    s.s_size = 1
    insert_textbuffer(e.text_buffer, Caret(e), valInt(times), s)

    if tisclosebrace(e.text_buffer.syntax, c[]) &&
        getClassVariableValueObject(e, NAME_showOpenBracket) == ON
        showMatchingBracketEditor(e, sub(e.caret, ONE))
    end

    return SUCCEED
end

# PORT: editor.c insertSelfEditor
@pce function insertSelfEditor(e::Editor, times::PceInt, chr::PceInt)::status
    return insert_editor(e, times, chr, true)
end

# PORT: editor.c insertQuotedEditor
@pce function insertQuotedEditor(e::Editor, times::PceInt, chr::PceInt)::status
    return insert_editor(e, times, chr, false)
end

# PORT: editor.c showMatchingBracketEditor
@pce function showMatchingBracketEditor(e::Editor, arg::PceInt)::status
    here = isDefault(arg) ? e.caret : arg
    tb = e.text_buffer

    if !tischtype(tb.syntax, valInt(getFetchEditor(e, here)), OB | CB)
        here = sub(here, ONE)
        !tisclosebrace(tb.syntax, valInt(getFetchEditor(e, here))) && return FAIL
    end

    here_bracket = getFetchEditor(e, here)
    there_pos = getMatchingBracketTextBuffer(tb, here, DEFAULT)

    if there_pos !== nothing &&
        tismatching(tb.syntax, valInt(getFetchEditor(e, there_pos)), valInt(here_bracket))
        if !electricCaretEditor(e, there_pos, DEFAULT)
            sol = getScanTextBuffer(e.text_buffer, there_pos, NAME_line, ZERO, NAME_start)
            eol = getScanTextBuffer(e.text_buffer, sol, NAME_line, ZERO, NAME_end)
            len = toInt(valInt(eol) - valInt(sol))
            line = getContentsTextBuffer(e.text_buffer, sol, len)

            sendPCE(e, NAME_report, NAME_status, CtoName("Matches %s"), line)
        end
    else
        return errorPce(e, NAME_noMatchingBracket)
    end

    return SUCCEED
end

# PORT: editor.c newlineEditor
@pce function newlineEditor(e::Editor, arg::PceInt)::status
    @MustBeEditable e

    return insert_textbuffer(
        e.text_buffer, Caret(e), UArg_editor(arg), str_nl(e.text_buffer.buffer)
    )
end

# PORT: editor.c openLineEditor
@pce function openLineEditor(e::Editor, arg::PceInt)::status
    caret = e.caret

    @MustBeEditable e
    insert_textbuffer(
        e.text_buffer, Caret(e), UArg_editor(arg), str_nl(e.text_buffer.buffer)
    )
    return CaretEditor(e, caret)           # do not move the caret
end

# PORT: editor.c caretEditor
@pce function caretEditor(e::Editor, c::PceInt)::status
    isDefault(c) && (c = toInt(e.text_buffer.size))

    selection_editor(e, DEFAULT, c, DEFAULT)
    return requestComputeGraphical(e, DEFAULT)
end

# PORT: editor.c CaretEditor
@pce function CaretEditor(e::Editor, c::PceInt)::status
    e.caret != c && return qadSendv(e, NAME_caret, 1, PceAny[c])

    return SUCCEED
end

# PORT: editor.c pushMarkEditor
@pce function pushMarkEditor(e::Editor, mark::PceInt)::status
    ring = e.mark_ring
    high = getHighIndexVector(ring)

    valInt(high) < 16 && elementVector(ring, add(high, ONE), NIL)  # TBD: parameter

    shiftVector(ring, ONE)
    elementVector(ring, ONE, mark)
    return SUCCEED
end

# PORT: editor.c markEditor
@pce function markEditor(e::Editor, mark::PceInt, status_::Name)::status
    isDefault(mark) && (mark = e.caret)

    pushMarkEditor(e, mark)
    selection_editor(e, mark, DEFAULT, status_)
    return requestComputeGraphical(e, DEFAULT)
end

# PORT: editor.c markStatusEditor
@pce function markStatusEditor(e::Editor, status_::Name)::status
    e.mark_status != status_ && selection_editor(e, DEFAULT, DEFAULT, status_)

    return SUCCEED
end

# Return the buffer index just past the grapheme cluster starting at pos. A cluster is one base code point plus any immediately
# following zero-display-width combining marks.

# PORT: editor.c grapheme_cluster_end
@pce function grapheme_cluster_end(tb::TextBuffer, pos::Int)::Int
    size = tb.size

    pos >= size && return pos
    pos += 1                               # skip base code point
    while pos < size && uchar_display_width(fetch_textbuffer(tb, pos) % UInt32) == 0
        pos += 1
    end
    return pos
end

# Return the buffer index of the start of the grapheme cluster whose last code point is at pos-1 (i.e. the cluster ending just
# before pos).

# PORT: editor.c grapheme_cluster_start
@pce function grapheme_cluster_start(tb::TextBuffer, pos::Int)::Int
    pos <= 0 && return 0
    pos -= 1                               # step onto last code point
    while pos > 0 && uchar_display_width(fetch_textbuffer(tb, pos) % UInt32) == 0
        pos -= 1                           # skip back over combining marks
    end
    return pos
end

# PORT: editor.c forwardCharEditor
@pce function forwardCharEditor(e::Editor, arg::PceInt)::status
    pos = Caret(e)

    for _ in 1:UArg_editor(arg)
        pos = grapheme_cluster_end(e.text_buffer, pos)
    end
    return CaretEditor(e, toInt(pos))
end

# PORT: editor.c backwardCharEditor
@pce function backwardCharEditor(e::Editor, arg::PceInt)::status
    pos = Caret(e)

    for _ in 1:UArg_editor(arg)
        pos = grapheme_cluster_start(e.text_buffer, pos)
    end
    return CaretEditor(e, toInt(pos))
end

# PORT: editor.c forwardWordEditor
@pce function forwardWordEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer, e.caret, NAME_word, toInt(UArg_editor(arg) - 1), NAME_end
        )
    )
end

# PORT: editor.c backwardWordEditor
@pce function backwardWordEditor(e::Editor, arg::PceInt)::status
    backwardCharEditor(e, ONE)
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer, e.caret, NAME_word, toInt(1 - UArg_editor(arg)), NAME_start
        )
    )
end

# PORT: editor.c beginningOfLineEditor
@pce function beginningOfLineEditor(e::Editor, arg::PceInt)::status
    caret::PceInt = nothing

    if e.text_image.wrap == NAME_word && isDefault(arg)
        caret = getBeginningOfLineCursorTextImage(e.text_image, e.caret)
    end
    if caret === nothing
        caret = getScanTextBuffer(
            e.text_buffer, e.caret, NAME_line, toInt(1 - UArg_editor(arg)), NAME_start
        )
    end

    return CaretEditor(e, caret)
end

# PORT: editor.c endOfLineEditor
@pce function endOfLineEditor(e::Editor, arg::PceInt)::status
    caret::PceInt = nothing

    if e.text_image.wrap == NAME_word && isDefault(arg)
        caret = getEndOfLineCursorTextImage(e.text_image, e.caret)
    end
    if caret === nothing
        caret = getScanTextBuffer(
            e.text_buffer, e.caret, NAME_line, toInt(UArg_editor(arg) - 1), NAME_end
        )
    end

    return CaretEditor(e, caret)
end

# PORT: editor.c forwardSentenceEditor
@pce function forwardSentenceEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer, e.caret, NAME_sentence, toInt(UArg_editor(arg) - 1), NAME_end
        )
    )
end

# PORT: editor.c backwardSentenceEditor
@pce function backwardSentenceEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer, e.caret, NAME_sentence, toInt(1 - UArg_editor(arg)), NAME_start
        )
    )
end

# PORT: editor.c forwardParagraphEditor
@pce function forwardParagraphEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer, e.caret, NAME_paragraph, toInt(UArg_editor(arg) - 1), NAME_end
        )
    )
end

# PORT: editor.c backwardParagraphEditor
@pce function backwardParagraphEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer, e.caret, NAME_paragraph, toInt(1 - UArg_editor(arg)), NAME_start
        )
    )
end

# PORT: editor.c forwardTermEditor
@pce function forwardTermEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer, e.caret, NAME_term, toInt(UArg_editor(arg)), NAME_end
        )
    )
end

# PORT: editor.c backwardTermEditor
@pce function backwardTermEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer, e.caret, NAME_term, toInt(-UArg_editor(arg)), NAME_start
        )
    )
end

# PORT: editor.c skipBlanksEditor
@pce function skipBlanksEditor(e::Editor, arg::PceInt)::status
    tb = e.text_buffer
    direction = UArg_editor(arg) >= 0 ? NAME_forward : NAME_backward
    skipnl = UArg_editor(arg) >= 4 || UArg_editor(arg) <= -4 ? ON : OFF

    return CaretEditor(e, getSkipBlanksTextBuffer(tb, e.caret, direction, skipnl))
end

# PORT: editor.c pointToTopOfFileEditor
@pce function pointToTopOfFileEditor(e::Editor, arg::PceInt)::status
    return lineNumberEditor(e, toInt(UArg_editor(arg)))
end

# PORT: editor.c pointToBottomOfFileEditor
@pce function pointToBottomOfFileEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(
        e,
        getScanTextBuffer(
            e.text_buffer,
            toInt(e.text_buffer.size),
            NAME_line,
            toInt(1 - UArg_editor(arg)),
            NAME_end
        )
    )
end

# PORT: editor.c pointToTopOfWindowEditor
@pce function pointToTopOfWindowEditor(e::Editor, arg::PceInt)::status
    return CaretEditor(e, getStartTextImage(e.text_image, arg))
end

# PORT: editor.c pointToBottomOfWindowEditor
@pce function pointToBottomOfWindowEditor(e::Editor, arg::PceInt)::status
    isDefault(arg) && (arg = ONE)

    return CaretEditor(e, getStartTextImage(e.text_image, neg(arg)))
end

# PORT: editor.c nextLineEditor
@pce function nextLineEditor(e::Editor, arg::PceInt, column::PceInt)::status
    tb = e.text_buffer
    n = UArg_editor(arg)

    isDefault(column) && (column = getColumnEditor(e, e.caret))

    caret = getScanTextBuffer(tb, e.caret, NAME_line, toInt(n), NAME_start)
    if valInt(caret) == tb.size &&
        (caret == e.caret || Fetch(e, tb.size - 1) != Int('\n')) &&
        n == 1 &&
        e.editable == ON
        endOfLineEditor(e, DEFAULT)
        return sendPCE(e, NAME_newline, ONE)
    end
    return CaretEditor(e, getColumnLocationEditor(e, column, caret))
end

# PORT: editor.c previousLineEditor
@pce function previousLineEditor(e::Editor, arg::PceInt, column::PceInt)::status
    return nextLineEditor(e, toInt(-UArg_editor(arg)), column)
end

# PORT: editor.c deleteCharEditor
@pce function deleteCharEditor(e::Editor, arg::PceInt)::status
    @MustBeEditable e

    from = Caret(e)
    to = from
    for _ in 1:UArg_editor(arg)
        to = grapheme_cluster_end(e.text_buffer, to)
    end
    return delete_textbuffer(e.text_buffer, from, to - from)
end

# PORT: editor.c backwardDeleteCharEditor
@pce function backwardDeleteCharEditor(e::Editor, arg::PceInt)::status
    @MustBeEditable e

    to = Caret(e)
    from = to
    for _ in 1:UArg_editor(arg)
        from = grapheme_cluster_start(e.text_buffer, from)
    end
    return delete_textbuffer(e.text_buffer, from, to - from)
end

# PORT: editor.c cutOrDeleteCharEditor
@pce function cutOrDeleteCharEditor(e::Editor, arg::PceInt)::status
    @MustBeEditable e

    if isDefault(arg) && HasSelection(e)
        return sendPCE(e, NAME_cut)
    else
        return sendPCE(e, NAME_deleteChar, arg)
    end
end

# PORT: editor.c cutOrBackwardDeleteCharEditor
@pce function cutOrBackwardDeleteCharEditor(e::Editor, arg::PceInt)::status
    @MustBeEditable e

    if isDefault(arg) && HasSelection(e)
        return sendPCE(e, NAME_cut)
    else
        return sendPCE(e, NAME_backwardDeleteChar, arg)
    end
end

# PORT: editor.c copyEditor
@pce function copyEditor(e::Editor)::status
    s = getSelectedEditor(e)
    d = getDisplayGraphical(e)

    s !== nothing && d !== nothing && return sendPCE(d, NAME_copy, s)

    return FAIL
end

# PORT: editor.c cutEditor
@pce function cutEditor(e::Editor)::status
    @MustBeEditable e

    sendPCE(e, NAME_copy) && return deleteSelectionEditor(e)

    return FAIL
end

# PORT: editor.c pasteEditor
@pce function pasteEditor(e::Editor, which::Name)::status
    d = getDisplayGraphical(e)

    @MustBeEditable e

    d === nothing && return FAIL
    selection = getPCE(d, NAME_paste, which)
    selection === nothing && return FAIL
    str = checkType(selection, GD.TypeCharArray, NIL)
    str === nothing && return FAIL

    if HasSelection(e) &&
        getClassVariableValueObject(e, NAME_insertDeletesSelection) == ON
        deleteSelectionEditor(e)
    end
    return insertEditor(e, str)
end

# ── CURSOR KEYS ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c caretMoveExtendSelectionEditor
@pce function caretMoveExtendSelectionEditor(e::Editor, oldcaret::PceInt)::status
    if e.mark_status != NAME_active
        @assign e selection_unit NAME_character
        @assign e selection_origin oldcaret
    end
    selectionExtendEditor(e, e.caret)
    getClassVariableValueObject(e, NAME_autoCopy) == ON && copyEditor(e)
    return SUCCEED
end

# PORT: editor.c getUpDownColumnEditor
@pce function getUpDownColumnEditor(e::Editor)::PceInt
    if e.text_image.wrap == NAME_word
        return getUpDownColumnTextImage(e.text_image, e.caret)
    else
        return getColumnEditor(e, e.caret)
    end
end

# In the next two C assigns the answer of <-_up_down_cursor to `caret` inside the condition: after a failure it is NULL, and that
# is what ->_caret_move_extend_selection gets.

# PORT: editor.c cursorUpEditor
@pce function cursorUpEditor(e::Editor, arg::PceInt, column::PceInt)::status
    bts = buttons()
    caret = e.caret

    isDefault(arg) && (arg = ONE)

    bts & BUTTON_shift == 0 && markStatusEditor(e, NAME_inactive)

    if bts & BUTTON_control != 0
        backwardParagraphEditor(e, arg)
    else
        if e.text_image.wrap == NAME_word
            caret = getUpDownCursorTextImage(e.text_image, caret, neg(arg), column)
            caret !== nothing && return CaretEditor(e, caret)
        end
        if e.text_cursor.displayed == OFF && !isisearchingEditor(e)
            return scrollDownEditor(e, ONE)
        else
            previousLineEditor(e, arg, column)
        end
    end

    bts & BUTTON_shift != 0 && caretMoveExtendSelectionEditor(e, caret)
    return SUCCEED
end

# PORT: editor.c cursorDownEditor
@pce function cursorDownEditor(e::Editor, arg::PceInt, column::PceInt)::status
    bts = buttons()
    caret = e.caret

    isDefault(arg) && (arg = ONE)

    bts & BUTTON_shift == 0 && markStatusEditor(e, NAME_inactive)

    if bts & BUTTON_control != 0
        forwardParagraphEditor(e, arg)
    else
        if e.text_image.wrap == NAME_word
            caret = getUpDownCursorTextImage(e.text_image, caret, arg, column)
            caret !== nothing && return CaretEditor(e, caret)
        end
        if e.text_cursor.displayed == OFF && !isisearchingEditor(e)
            return scrollUpEditor(e, ONE)
        else
            nextLineEditor(e, arg, column)
        end
    end

    bts & BUTTON_shift != 0 && caretMoveExtendSelectionEditor(e, caret)
    return SUCCEED
end

# PORT: editor.c cursorLeftEditor
@pce function cursorLeftEditor(e::Editor, arg::PceInt)::status
    bts = buttons()
    caret = e.caret

    bts & BUTTON_shift == 0 && markStatusEditor(e, NAME_inactive)
    if bts & BUTTON_control != 0
        backwardWordEditor(e, arg)
    else
        backwardCharEditor(e, arg)
    end
    bts & BUTTON_shift != 0 && caretMoveExtendSelectionEditor(e, caret)
    return SUCCEED
end

# PORT: editor.c cursorRightEditor
@pce function cursorRightEditor(e::Editor, arg::PceInt)::status
    bts = buttons()
    caret = e.caret

    bts & BUTTON_shift == 0 && markStatusEditor(e, NAME_inactive)
    if bts & BUTTON_control != 0
        forwardWordEditor(e, arg)
    else
        forwardCharEditor(e, arg)
    end
    bts & BUTTON_shift != 0 && caretMoveExtendSelectionEditor(e, caret)
    return SUCCEED
end

# PORT: editor.c cursorEndEditor
@pce function cursorEndEditor(e::Editor, arg::PceInt)::status
    bts = buttons()
    caret = e.caret

    bts & BUTTON_shift == 0 && markStatusEditor(e, NAME_inactive)
    if bts & BUTTON_control != 0
        pointToBottomOfFileEditor(e, arg)
    else
        endOfLineEditor(e, arg)
    end
    bts & BUTTON_shift != 0 && caretMoveExtendSelectionEditor(e, caret)
    return SUCCEED
end

# PORT: editor.c cursorHomeEditor
@pce function cursorHomeEditor(e::Editor, arg::PceInt)::status
    bts = buttons()
    caret = e.caret

    bts & BUTTON_shift == 0 && markStatusEditor(e, NAME_inactive)
    if bts & BUTTON_control != 0
        pointToTopOfFileEditor(e, arg)
    else
        beginningOfLineEditor(e, arg)
    end
    bts & BUTTON_shift != 0 && caretMoveExtendSelectionEditor(e, caret)
    return SUCCEED
end

# PORT: editor.c cursorPageUpEditor
@pce function cursorPageUpEditor(e::Editor, arg::PceInt)::status
    bts = buttons()
    caret = e.caret

    bts & BUTTON_shift == 0 && markStatusEditor(e, NAME_inactive)
    scrollDownEditor(e, arg)
    bts & BUTTON_shift != 0 && caretMoveExtendSelectionEditor(e, caret)
    return SUCCEED
end

# PORT: editor.c cursorPageDownEditor
@pce function cursorPageDownEditor(e::Editor, arg::PceInt)::status
    bts = buttons()
    caret = e.caret

    bts & BUTTON_shift == 0 && markStatusEditor(e, NAME_inactive)
    scrollUpEditor(e, arg)
    bts & BUTTON_shift != 0 && caretMoveExtendSelectionEditor(e, caret)
    return SUCCEED
end

# ── KILLING/YANKING ─────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c yankEditor
@pce function yankEditor(e::Editor, times::PceInt)::status
    s = killRegister(ZERO)
    times = toInt(abs(UArg_editor(times)))

    @MustBeEditable e

    if s !== nothing
        mark = e.caret                     # otherwise moves at the insert

        insertTextBuffer(e.text_buffer, e.caret, s, times)
        @assign e mark mark

        return SUCCEED
    end

    return FAIL
end

# PORT: editor.c killEditor
@pce function killEditor(e::Editor, from::PceInt, to::PceInt)::status
    @MustBeEditable e

    @Before_editor from to
    length = sub(to, from)
    text = getContentsTextBuffer(e.text_buffer, from, length)

    if from == e.kill_location
        appendKill(text)
    elseif to == e.kill_location
        prependKill(text)
    else
        newKill(text)
    end

    deleteTextBuffer(e.text_buffer, from, length)
    @assign e kill_location from

    return SUCCEED
end

# PORT: editor.c grabEditor
@pce function grabEditor(e::Editor, from::PceInt, to::PceInt)::status
    @Before_editor from to

    length = sub(to, from)
    newKill(getContentsTextBuffer(e.text_buffer, from, length))
    sendPCE(e, NAME_report, NAME_status, CtoName("Grabbed"))
    @assign e kill_location NIL

    return SUCCEED
end

# PORT: editor.c killWordEditor
@pce function killWordEditor(e::Editor, arg::PceInt)::status
    end_ = getScanTextBuffer(
        e.text_buffer, e.caret, NAME_word, toInt(UArg_editor(arg) - 1), NAME_end
    )

    @MustBeEditable e
    return killEditor(e, e.caret, end_)
end

# PORT: editor.c backwardKillWordEditor
@pce function backwardKillWordEditor(e::Editor, arg::PceInt)::status
    start = getScanTextBuffer(
        e.text_buffer,
        sub(e.caret, ONE),
        NAME_word,
        toInt(1 - UArg_editor(arg)),
        NAME_start
    )

    @MustBeEditable e
    return killEditor(e, start, e.caret)
end

# PORT: editor.c killLineEditor
@pce function killLineEditor(e::Editor, arg::PceInt)::status
    @MustBeEditable e

    if notDefault(arg)
        lines = arg
    else
        if tisendsline(e.text_buffer.syntax, Fetch(e, valInt(e.caret)))
            return killEditor(e, e.caret, add(e.caret, ONE))
        end

        if e.text_image.wrap == NAME_word
            eol = getEndOfLineCursorTextImage(e.text_image, e.caret)

            if eol !== nothing
                i = valInt(eol)
                tb = e.text_buffer

                while i < tb.size && Fetch(e, i) == Int(' ')
                    i += 1
                end

                return killEditor(e, e.caret, toInt(i))
            end
        end
        lines = ZERO
    end

    end_ = getScanTextBuffer(e.text_buffer, e.caret, NAME_line, lines, NAME_end)

    return killEditor(e, e.caret, end_)
end

# PORT: editor.c killSentenceEditor
@pce function killSentenceEditor(e::Editor, arg::PceInt)::status
    end_ = getScanTextBuffer(
        e.text_buffer, e.caret, NAME_sentence, toInt(UArg_editor(arg) - 1), NAME_end
    )

    @MustBeEditable e
    return killEditor(e, e.caret, end_)
end

# PORT: editor.c killParagraphEditor
@pce function killParagraphEditor(e::Editor, arg::PceInt)::status
    end_ = getScanTextBuffer(
        e.text_buffer, e.caret, NAME_paragraph, toInt(UArg_editor(arg) - 1), NAME_end
    )

    @MustBeEditable e
    return killEditor(e, e.caret, end_)
end

# PORT: editor.c killTermEditor
@pce function killTermEditor(e::Editor, arg::PceInt)::status
    end_ = getScanTextBuffer(
        e.text_buffer, e.caret, NAME_term, toInt(UArg_editor(arg)), NAME_end
    )

    @MustBeEditable e
    return killEditor(e, e.caret, end_)
end

# PORT: editor.c killOrGrabRegionEditor
@pce function killOrGrabRegionEditor(e::Editor, arg::PceInt)::status
    if !HasSelection(e)
        sendPCE(e, NAME_report, NAME_warning, CtoName("No mark"))
        return SUCCEED
    end

    if isDefault(arg)
        rval = killEditor(e, e.caret, e.mark)
    else
        rval = grabEditor(e, e.caret, e.mark)
    end

    rval && markStatusEditor(e, NAME_inactive)

    return rval
end

# ── MISCELENEOUS ────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c undefinedEditor
@pce function undefinedEditor(e::Editor)::status
    sendPCE(e, NAME_report, NAME_warning, CtoName("Undefined"))
    return SUCCEED
end

# PORT: editor.c keyboardQuitEditor
@pce function keyboardQuitEditor(e::Editor, arg::PceInt)::status
    @assign e focus_function NIL
    abortIsearchEditor(e, OFF)
    markStatusEditor(e, NAME_inactive)
    sendPCE(e, NAME_report, NAME_warning, CtoName("Quit"))
    return SUCCEED
end
# The row of the class table has no argument, and C leaves the unused `arg` unset; a Julia call needs a method for that.
keyboardQuitEditor(e) = keyboardQuitEditor(e, DEFAULT)

# PORT: editor.c undoEditor
@pce function undoEditor(e::Editor)::status
    caret = getUndoTextBuffer(e.text_buffer)

    if caret !== nothing
        return CaretEditor(e, caret)
    else
        sendPCE(e, NAME_report, NAME_warning, CtoName("No (further) undo information"))
        return FAIL
    end
end

# PORT: editor.c setMarkEditor
@pce function setMarkEditor(e::Editor, arg::PceInt)::status
    if isDefault(arg)
        markEditor(e, arg, NAME_active)
        sendPCE(e, NAME_report, NAME_status, CtoName("Mark set"))
    else                                   # rotate through mark-ring
        to = getElementVector(e.mark_ring, ONE)

        if notNil(to)
            shiftVector(e.mark_ring, toInt(-1))
            elementVector(e.mark_ring, getHighIndexVector(e.mark_ring), to)

            return CaretEditor(e, to)
        else
            sendPCE(e, NAME_report, NAME_warning, CtoName("No marks"))
        end
    end

    return SUCCEED
end

# PORT: editor.c switchCaseModeEditor
@pce function switchCaseModeEditor(e::Editor, arg::PceInt)::status
    if isDefault(arg)
        @assign e exact_case (e.exact_case == ON ? OFF : ON)
    else
        @assign e exact_case (UArg_editor(arg) > 0 ? OFF : ON)
    end

    sendPCE(
        e,
        NAME_report,
        NAME_status,
        CtoName("%s case"),
        e.exact_case == ON ? CtoName("Exact") : CtoName("Either")
    )
    return SUCCEED
end

# PORT: editor.c pointToMarkEditor
@pce function pointToMarkEditor(e::Editor)::status
    return CaretEditor(e, e.mark)
end

# PORT: editor.c exchangePointAndMarkEditor
@pce function exchangePointAndMarkEditor(e::Editor)::status
    notNil(e.mark) && return selection_editor(e, e.caret, e.mark, NAME_active)
    sendPCE(e, NAME_report, NAME_warning, CtoName("No mark"))
    return FAIL
end

# PORT: editor.c markWholeBufferEditor
@pce function markWholeBufferEditor(e::Editor)::status
    tb = e.text_buffer

    return CaretEditor(e, toInt(0)) &&
           markEditor(e, toInt(tb.size), NAME_active) &&
           copyEditor(e)
end

# PORT: editor.c transposeWordEditor
@pce function transposeWordEditor(e::Editor)::status
    caret = e.caret

    @MustBeEditable e
    backwardWordEditor(e, ONE)
    f1 = e.caret
    forwardWordEditor(e, ONE)
    t1 = e.caret
    forwardWordEditor(e, ONE)
    t2 = e.caret
    backwardWordEditor(e, ONE)
    f2 = e.caret
    transposeTextBuffer(e.text_buffer, f1, t1, f2, t2) &&
        CaretEditor(e, add(caret, sub(sub(t2, f2), sub(t1, f1))))

    return SUCCEED
end

# PORT: editor.c transposeLinesEditor
@pce function transposeLinesEditor(e::Editor)::status
    tb = e.text_buffer

    @MustBeEditable e
    t2 = getScanTextBuffer(tb, e.caret, NAME_line, ZERO, NAME_end)
    f2 = getScanTextBuffer(tb, e.caret, NAME_line, ZERO, NAME_start)
    t1 = sub(f2, ONE)
    f1 = getScanTextBuffer(tb, t1, NAME_line, ZERO, NAME_start)
    transposeTextBuffer(tb, f1, t1, f2, t2) && forwardCharEditor(e, sub(f1, f2))

    return SUCCEED
end

# PORT: editor.c transposeTermsEditor
@pce function transposeTermsEditor(e::Editor)::status
    tb = e.text_buffer
    caret = valInt(e.caret)

    @MustBeEditable e
    # (C moves its local `caret` and does not use it after that)
    if !tisblank(tb.syntax, fetch_textbuffer(tb, caret)) &&
        tisblank(tb.syntax, fetch_textbuffer(tb, caret - 1))
        caret -= 1
    end
    f2 = getScanTextBuffer(tb, e.caret, NAME_term, ONE, NAME_start)
    t2 = getScanTextBuffer(tb, f2, NAME_term, ONE, NAME_end)
    t1 = getScanTextBuffer(tb, e.caret, NAME_term, toInt(-1), NAME_end)
    f1 = getScanTextBuffer(tb, t1, NAME_term, toInt(-1), NAME_start)
    transposeTextBuffer(tb, f1, t1, f2, t2) &&
        CaretEditor(e, add(e.caret, sub(sub(t2, f2), sub(t1, f1))))

    return SUCCEED
end

# PORT: editor.c deleteHorizontalSpaceEditor
@pce function deleteHorizontalSpaceEditor(e::Editor, arg::PceInt)::status
    spaces = isDefault(arg) ? 0 : valInt(arg)
    syntax = e.text_buffer.syntax
    tb = e.text_buffer

    @MustBeEditable e

    f = t = valInt(e.caret)
    if f > 0 && !tisblank(syntax, Fetch(e, f)) && tisblank(syntax, Fetch(e, f - 1))
        f -= 1
        t -= 1
    end
    while f > 0 && tisblank(syntax, Fetch(e, f - 1))
        f -= 1
    end
    while t < tb.size && tisblank(syntax, Fetch(e, t))
        t += 1
    end
    delete_textbuffer(tb, f, t - f)
    insert_textbuffer(tb, f, spaces, str_spc(tb.buffer))

    return CaretEditor(e, toInt(f + spaces))
end

# PORT: editor.c justOneSpaceEditor
@pce function justOneSpaceEditor(e::Editor)::status
    return deleteHorizontalSpaceEditor(e, ONE)
end

# GNU-Emacs:
# On blank line, delete all surrounding blank lines, leaving just one.
# On isolated blank line, delete that one.
# On nonblank line, delete any immediately following blank lines.

# PORT: editor.c isBlankLine
@pce function isBlankLine(e::Editor, sol::PceInt)::status
    tb = e.text_buffer
    eol = getSkipBlanksTextBuffer(tb, sol, NAME_forward, OFF)

    if Fetch(e, valInt(eol)) == Int('\n')
        Cprintf("blank at %s\n", pp(sol))
        return SUCCEED
    end

    return FAIL
end

# PORT: editor.c deleteBlankLinesEditor
@pce function deleteBlankLinesEditor(e::Editor)::status
    tb = e.text_buffer
    to::PceInt = ZERO
    from::PceInt = ZERO
    caret::PceInt = NIL

    @MustBeEditable e

    sol = getScanTextBuffer(tb, e.caret, NAME_line, ZERO, NAME_start)
    if !isBlankLine(e, sol)
        sol = getScanTextBuffer(tb, e.caret, NAME_line, ONE, NAME_start)
        if isBlankLine(e, sol)
            from = sol
            to = getSkipBlanksTextBuffer(tb, from, NAME_forward, ON)
        end
    else
        from = getSkipBlanksTextBuffer(tb, e.caret, NAME_backward, ON)
        to = getSkipBlanksTextBuffer(tb, e.caret, NAME_forward, ON)

        if valInt(to) > valInt(from)
            open = valInt(countLinesEditor(e, from, to)) > 2

            characterTextBuffer(tb, from, toInt(Int('\n')))
            from = add(from, ONE)
            caret = from

            if open
                characterTextBuffer(tb, from, toInt(Int('\n')))
                from = add(from, ONE)
            end
        end
    end

    if valInt(to) > valInt(from)
        deleteTextBuffer(tb, from, sub(to, from))
        notNil(caret) && CaretEditor(e, caret)
    end

    return SUCCEED
end

# PORT: editor.c gosmacsTransposeEditor
@pce function gosmacsTransposeEditor(e::Editor)::status
    caret = valInt(e.caret)

    @MustBeEditable e
    if caret >= 2
        c1 = Fetch(e, caret - 2) % Int8    # C: `char c1, c2`
        c2 = Fetch(e, caret - 1) % Int8
        characterTextBuffer(e.text_buffer, toInt(caret - 2), toInt(c2))
        characterTextBuffer(e.text_buffer, toInt(caret - 1), toInt(c1))
        return SUCCEED
    end
    return FAIL
end

# PORT: editor.c transposeCharsEditor
@pce function transposeCharsEditor(e::Editor)::status
    caret = valInt(e.caret)

    @MustBeEditable e
    if caret >= 1 && caret < e.text_buffer.size
        c1 = Fetch(e, caret - 1)
        c2 = Fetch(e, caret)
        characterTextBuffer(e.text_buffer, toInt(caret - 1), toInt(c2))
        characterTextBuffer(e.text_buffer, toInt(caret), toInt(c1))
        return SUCCEED
    end
    return FAIL
end

# ── FILES ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c saveBufferEditor
@pce function saveBufferEditor(e::Editor, arg::PceInt)::status
    rval = SUCCEED

    if e.text_buffer.modified == ON && isDefault(arg)
        if notNil(e.file)
            if saveEditor(e, DEFAULT)
                CmodifiedTextBuffer(e.text_buffer, OFF)
                sendPCE(e, NAME_report, NAME_status, CtoName("Buffer saved in %N"), e.file)
            else
                sendPCE(
                    e,
                    NAME_report,
                    NAME_error,
                    CtoName("Failed to save buffer into %N"),
                    e.file
                )
                rval = FAIL
            end
        else
            sendPCE(e, NAME_report, NAME_error, CtoName("No current file"))
            rval = FAIL
        end
    else
        sendPCE(e, NAME_report, NAME_status, CtoName("No changes need saving"))
    end

    return rval
end

# ── CHARACTER CASE ──────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c downcaseRegionEditor
@pce function downcaseRegionEditor(e::Editor)::status
    from = e.mark
    to = e.caret

    @MustBeEditable e
    isDefault(from) && return FAIL

    @Before_editor from to
    return downcaseTextBuffer(e.text_buffer, from, sub(to, from))
end

# PORT: editor.c upcaseRegionEditor
@pce function upcaseRegionEditor(e::Editor)::status
    from = e.mark
    to = e.caret

    @MustBeEditable e
    isDefault(from) && return FAIL

    @Before_editor from to
    return upcaseTextBuffer(e.text_buffer, from, sub(to, from))
end

# PORT: editor.c capitaliseRegionEditor
@pce function capitaliseRegionEditor(e::Editor)::status
    from = e.mark
    to = e.caret

    @MustBeEditable e
    isDefault(from) && return FAIL

    @Before_editor from to
    return capitaliseTextBuffer(e.text_buffer, from, sub(to, from))
end

# PORT: editor.c downcasePreviousWordEditor
@pce function downcasePreviousWordEditor(e::Editor, arg::PceInt)::status
    f = getScanTextBuffer(
        e.text_buffer,
        sub(e.caret, ONE),
        NAME_word,
        toInt(1 - UArg_editor(arg)),
        NAME_start
    )

    @MustBeEditable e
    return downcaseTextBuffer(e.text_buffer, f, sub(e.caret, f))
end

# PORT: editor.c upcasePreviousWordEditor
@pce function upcasePreviousWordEditor(e::Editor, arg::PceInt)::status
    f = getScanTextBuffer(
        e.text_buffer,
        sub(e.caret, ONE),
        NAME_word,
        toInt(1 - UArg_editor(arg)),
        NAME_start
    )

    @MustBeEditable e
    return upcaseTextBuffer(e.text_buffer, f, sub(e.caret, f))
end

# PORT: editor.c capitalisePreviousWordEditor
@pce function capitalisePreviousWordEditor(e::Editor, arg::PceInt)::status
    f = getScanTextBuffer(
        e.text_buffer,
        sub(e.caret, ONE),
        NAME_word,
        toInt(1 - UArg_editor(arg)),
        NAME_start
    )

    @MustBeEditable e
    return capitaliseTextBuffer(e.text_buffer, f, sub(e.caret, f))
end

# PORT: editor.c downcaseWordEditor
@pce function downcaseWordEditor(e::Editor, arg::PceInt)::status
    to = getScanTextBuffer(
        e.text_buffer, e.caret, NAME_word, toInt(UArg_editor(arg) - 1), NAME_end
    )

    @MustBeEditable e
    downcaseTextBuffer(e.text_buffer, e.caret, sub(to, e.caret))
    return CaretEditor(e, to)
end

# PORT: editor.c upcaseWordEditor
@pce function upcaseWordEditor(e::Editor, arg::PceInt)::status
    to = getScanTextBuffer(
        e.text_buffer, e.caret, NAME_word, toInt(UArg_editor(arg) - 1), NAME_end
    )

    @MustBeEditable e
    upcaseTextBuffer(e.text_buffer, e.caret, sub(to, e.caret))
    return CaretEditor(e, to)
end

# PORT: editor.c capitaliseWordEditor
@pce function capitaliseWordEditor(e::Editor, arg::PceInt)::status
    to = getScanTextBuffer(
        e.text_buffer, e.caret, NAME_word, toInt(UArg_editor(arg) - 1), NAME_end
    )

    @MustBeEditable e
    capitaliseTextBuffer(e.text_buffer, e.caret, sub(to, e.caret))
    return CaretEditor(e, to)
end

# PORT: editor.c toggleCharCaseEditor
@pce function toggleCharCaseEditor(e::Editor)::status
    caret = valInt(e.caret)

    @MustBeEditable e
    if caret >= 1
        c = Fetch(e, caret - 1) % Int8     # C: `char c`

        if iswupper(c)
            c = towlower(c) % Int8
        elseif iswlower(c)
            c = towupper(c) % Int8
        else
            return SUCCEED
        end

        return characterTextBuffer(e.text_buffer, toInt(caret - 1), toInt(c))
    end

    return FAIL
end

# ── INDENT/UNDENT ───────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c start_of_line as start_of_line_editor
@pce function start_of_line_editor(e::Editor, where_::PceInt)::Int
    tb = e.text_buffer

    isDefault(where_) && (where_ = e.caret)
    where_ = normalise_index_editor(e, where_)

    return valInt(getScanTextBuffer(tb, where_, NAME_line, ZERO, NAME_start))
end

# PORT: editor.c end_of_line as end_of_line_editor
@pce function end_of_line_editor(e::Editor, where_::PceInt)::Int
    tb = e.text_buffer

    isDefault(where_) && (where_ = e.caret)
    where_ = normalise_index_editor(e, where_)

    return valInt(getScanTextBuffer(tb, where_, NAME_line, ZERO, NAME_end))
end

# PORT: editor.c get_region_editor
@pce function get_region_editor(e::Editor, from::Ref{PceInt}, to::Ref{PceInt})::Nothing
    f = normalise_index_editor(e, e.mark)
    t = normalise_index_editor(e, e.caret)
    @Before_editor f t
    from[] = f
    to[] = t
end

# PORT: editor.c blankLineEditor
@pce function blankLineEditor(e::Editor, where_::PceInt)::status
    tb = e.text_buffer
    sol = start_of_line_editor(e, where_)

    while true
        c = fetch_textbuffer(tb, sol) % Int8  # C: `char c`

        if tisblank(tb.syntax, c)
            sol += 1
            continue
        end
        tisendsline(tb.syntax, c) && return SUCCEED
        return FAIL
    end
end

# PORT: editor.c getIndentationEditor
@pce function getIndentationEditor(e::Editor, where_::PceInt, re::PceRegex)::PceInt
    tb = e.text_buffer
    sol = start_of_line_editor(e, where_)

    if isDefault(re)
        eoi = valInt(getSkipBlanksTextBuffer(tb, toInt(sol), NAME_forward, OFF))
    else
        eol = end_of_line_editor(e, where_)
        n = getMatchRegex(re, tb, toInt(sol), toInt(eol))
        eoi = n !== nothing ? sol + valInt(n) : sol
    end

    col = 0
    while sol < eoi
        c = fetch_textbuffer(tb, sol)
        if c == Int('\t')
            col += 1
            col = Round_editor(col, valInt(e.tab_distance))
        elseif c == Int('\b')
            col -= 1
        else
            col += 1
        end
        sol += 1
    end

    return toInt(col)
end

# PORT: editor.c minimize_change
@pce function minimize_change(
    e::Editor, pos::Int, tabsp::Ref{Int}, spacesp::Ref{Int}
)::Int
    tabs = tabsp[]
    spaces = spacesp[]
    match = 0

    for i in 0:(tabs - 1)
        Fetch(e, pos + i) == Int('\t') || break
        match += 1
    end
    if tabs == match
        for i in 0:(spaces - 1)
            Fetch(e, pos + tabs + i) == Int(' ') || break
            match += 1
        end
        spaces -= match - tabs
        tabs = 0
    else
        tabs -= match
    end
    pos += match

    tabsp[] = tabs
    spacesp[] = spaces
    return pos
end

# PORT: editor.c alignEditor
@pce function alignEditor(e::Editor, column::PceInt, where_::PceInt)::status
    tb = e.text_buffer
    here = valInt(normalise_index_editor(e, notDefault(where_) ? where_ : e.caret))
    tabs, spaces = Ref(0), Ref(0)
    col = valInt(column)
    tabd = valInt(e.tab_distance)

    # find text before `here'
    txt = here - 1
    while txt >= 0 && tisblank(tb.syntax, fetch_textbuffer(tb, txt))
        txt -= 1
    end
    txt += 1
    txtcol = valInt(getColumnEditor(e, toInt(txt)))
    @DEBUG NAME_align Cprintf(
        "col = %d; txt = %ld; txtcol = %d\n", col, txt, txtcol
    )

    if col <= txtcol
        tabs[] = 0
        if txt == 0 || tisendsline(tb.syntax, fetch_textbuffer(tb, txt - 1))     # SYNC 11.0.4: 480b20c6c
            spaces[] = 0
        else
            spaces[] = 1
        end
    else
        if tb.indent_tabs == OFF
            tabs[] = 0
        else
            tabs[] = div(col, tabd) - div(txtcol, tabd)
        end
        spaces[] = tabs[] == 0 ? col - txtcol : rem(col, tabd)
    end
    @DEBUG NAME_align Cprintf(
        "Ttx = %d; del = %d, tabs = %d; spaces = %d\n", txt, here - txt, tabs[], spaces[]
    )

    txt = minimize_change(e, txt, tabs, spaces)

    # delete old indent
    delete_textbuffer(tb, txt, here - txt)
    insert_textbuffer(tb, txt, tabs[], str_tab(tb.buffer))
    insert_textbuffer(tb, txt + tabs[], spaces[], str_spc(tb.buffer))

    return SUCCEED
end

# Set the indentation of a line to be `column'

# PORT: editor.c alignOneLineEditor
@pce function alignOneLineEditor(e::Editor, where_::PceInt, column::PceInt)::status
    tb = e.text_buffer
    sol = start_of_line_editor(e, where_)
    tabs, spaces = Ref(0), Ref(0)

    isDefault(column) && (column = e.left_margin)
    col = valInt(column)
    col < 0 && (col = 0)

    sot = sol
    while sot < tb.size && tisblank(tb.syntax, fetch_textbuffer(tb, sot))
        sot += 1
    end

    # delete old indent
    if tb.indent_tabs == OFF
        tabs[] = 0
    else
        tabs[] = div(col, valInt(e.tab_distance))
    end
    spaces[] = tabs[] == 0 ? col : rem(col, valInt(e.tab_distance))

    sol = minimize_change(e, sol, tabs, spaces)

    delete_textbuffer(tb, sol, sot - sol)
    insert_textbuffer(tb, sol, tabs[], str_tab(tb.buffer))
    insert_textbuffer(tb, sol + tabs[], spaces[], str_spc(tb.buffer))

    return SUCCEED
end

# PORT: editor.c alignLineEditor
@pce function alignLineEditor(e::Editor, arg::PceInt)::status  # align line on indentation arg
    @MustBeEditable e
    return alignOneLineEditor(e, e.caret, arg)
end

# PORT: editor.c alignRegionEditor
@pce function alignRegionEditor(e::Editor, arg::PceInt)::status
    rfrom, rto = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
    tb = e.text_buffer

    @MustBeEditable e

    get_region_editor(e, rfrom, rto)
    from = rfrom[]
    e.internal_mark = valInt(rto[])
    while valInt(from) < e.internal_mark
        alignOneLineEditor(e, from, arg)
        from = getScanTextBuffer(tb, from, NAME_line, ONE, NAME_start)
    end

    return SUCCEED
end

# PORT: editor.c indentOneLineEditor
@pce function indentOneLineEditor(e::Editor, where_::PceInt, arg::PceInt)::status
    col =
        valInt(getIndentationEditor(e, where_, DEFAULT)) +
        UArg_editor(arg) * valInt(e.indent_increment)
    return alignOneLineEditor(e, where_, toInt(col))
end

# PORT: editor.c indentLineEditor
@pce function indentLineEditor(e::Editor, arg::PceInt)::status
    @MustBeEditable e
    beginningOfLineEditor(e, DEFAULT)
    indentOneLineEditor(e, e.caret, arg)
    return skipBlanksEditor(e, DEFAULT)
end

# PORT: editor.c undentLineEditor
@pce function undentLineEditor(e::Editor, arg::PceInt)::status
    return indentLineEditor(e, toInt(-UArg_editor(arg)))
end

# PORT: editor.c indentRegionEditor
@pce function indentRegionEditor(e::Editor, arg::PceInt)::status
    from::PceInt = nothing
    to::PceInt = nothing
    tb = e.text_buffer

    @MustBeEditable e
    @SelectionRegion e from to

    e.internal_mark = valInt(to)
    while valInt(from) < e.internal_mark
        indentOneLineEditor(e, from, arg)
        from = getScanTextBuffer(tb, from, NAME_line, ONE, NAME_start)
    end

    return SUCCEED
end

# PORT: editor.c undentRegionEditor
@pce function undentRegionEditor(e::Editor, arg::PceInt)::status
    return indentRegionEditor(e, toInt(-UArg_editor(arg)))
end

# Insert a newline and copy the indentation of the last non-blank line.

# PORT: editor.c newlineAndIndentEditor
@pce function newlineAndIndentEditor(e::Editor, arg::PceInt)::status
    tb = e.text_buffer

    @MustBeEditable e

    endOfLineEditor(e, DEFAULT)
    newlineEditor(e, arg)
    index = e.caret
    while true
        index = getScanTextBuffer(tb, index, NAME_line, toInt(-1), NAME_start)
        if !blankLineEditor(e, index)
            alignLineEditor(e, getIndentationEditor(e, index, DEFAULT))
            endOfLineEditor(e, DEFAULT)
            break
        end
        index != ZERO || break
    end

    return SUCCEED
end

# ── FILL/JUSTIFY ────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c autoFillModeEditor
@pce function autoFillModeEditor(e::Editor, arg::PceInt)::status
    if isDefault(arg)
        val = e.fill_mode == ON ? OFF : ON
    else
        val = UArg_editor(arg) > 0 ? ON : OFF
    end

    @assign e fill_mode val
    sendPCE(
        e,
        NAME_report,
        NAME_status,
        CtoName("%sAuto Fill"),
        val == ON ? CtoName("") : CtoName("No ")
    )
    return SUCCEED
end

# PORT: editor.c setFillColumnEditor
@pce function setFillColumnEditor(e::Editor, arg::PceInt)::status
    if isDefault(arg)
        sendPCE(
            e,
            NAME_report,
            NAME_inform,
            CtoName("Left margin: %d, Right margin: %d"),
            e.left_margin,
            e.right_margin
        )
    elseif UArg_editor(arg) > 0
        @assign e right_margin arg
    else
        @assign e left_margin toInt(-UArg_editor(arg))
    end

    return SUCCEED
end

# PORT: editor.c fillEditor
@pce function fillEditor(
    e::Editor,
    from::PceInt,
    to::PceInt,
    left_margin::PceInt,
    right_margin::PceInt,
    justify::BoolObj
)::status
    tb = e.text_buffer
    rm = valInt(isDefault(right_margin) ? e.right_margin : right_margin)
    lm = valInt(isDefault(left_margin) ? e.left_margin : left_margin)
    pos = start_of_line_editor(e, normalise_index_editor(e, from))

    @MustBeEditable e
    end_ = valInt(normalise_index_editor(e, to))
    if end_ > 0 && tisendsline(tb.syntax, fetch_textbuffer(tb, end_ - 1))
        end_ -= 1
    end

    while pos < end_
        p0 = pos

        @DEBUG NAME_fill Cprintf("fill: region = %d ... %d\n", pos, end_)
        # skip the separator
        while pos < end_ && parsep_line_textbuffer(tb, pos)
            p = pos
            pos = scan_textbuffer(tb, pos, NAME_line, 1, Int('a'))
            pos <= p && break              # end of file?
        end
        ep = scan_textbuffer(tb, pos, NAME_paragraph, 0, Int('z'))  # end of paragraph
        fetch_textbuffer(tb, ep - 1) == Int('\n') && (ep -= 1)
        ep = min(ep, end_)
        e.internal_mark = ep
        col = 0                            # Do the first line: keep indent
        while pos < e.internal_mark && tisblank(tb.syntax, fetch_textbuffer(tb, pos))
            if fetch_textbuffer(tb, pos) == Int('\t')
                col = Round_editor(col + 1, valInt(e.tab_distance))
            else
                col += 1
            end
            pos += 1
        end
        @DEBUG NAME_fill Cprintf("Filling first paragraph line from %d\n", pos)
        pos = fill_line_textbuffer(tb, pos, e.internal_mark, col, rm, justify == ON)

        # do the lines of the paragraph
        while pos < e.internal_mark && !parsep_line_textbuffer(tb, pos)
            alignOneLineEditor(e, toInt(pos), toInt(lm))
            pos = valInt(getSkipBlanksTextBuffer(tb, toInt(pos), NAME_forward, OFF))
            @DEBUG NAME_fill Cprintf("Next paragraph line from %d\n", pos)
            pos = fill_line_textbuffer(tb, pos, e.internal_mark, lm, rm, justify == ON)
        end
        @DEBUG NAME_fill Cprintf(
            "%s end\n", pos < e.internal_mark ? "Paragraph" : "Region"
        )
        # correct end for inserts/deletes
        end_ += e.internal_mark - ep
        pos = max(pos, p0 + 1)             # ensure progress
    end

    changedTextBuffer(tb)                  # Not a neat place!
    return SUCCEED
end

# PORT: editor.c fillRegionEditor
@pce function fillRegionEditor(e::Editor)::status
    from::PceInt = nothing
    to::PceInt = nothing
    tb = e.text_buffer

    @MustBeEditable e
    @SelectionRegion e from to
    from = getScanTextBuffer(tb, from, NAME_line, ZERO, NAME_start)
    return fillEditor(e, from, to, DEFAULT, DEFAULT, OFF)
end

# PORT: editor.c fillParagraphEditor
@pce function fillParagraphEditor(e::Editor, arg::PceInt)::status
    tb = e.text_buffer
    from = getScanTextBuffer(tb, add(e.caret, ONE), NAME_paragraph, ZERO, NAME_start)
    to = getScanTextBuffer(tb, sub(e.caret, ONE), NAME_paragraph, ZERO, NAME_end)
    justify = isDefault(arg) ? OFF : ON

    return fillEditor(e, from, to, DEFAULT, DEFAULT, justify)
end

# PORT: editor.c justifyParagraphEditor
@pce function justifyParagraphEditor(e::Editor)::status
    tb = e.text_buffer
    from = getScanTextBuffer(tb, add(e.caret, ONE), NAME_paragraph, ZERO, NAME_start)
    to = getScanTextBuffer(tb, sub(e.caret, ONE), NAME_paragraph, ZERO, NAME_end)

    return fillEditor(e, from, to, DEFAULT, DEFAULT, ON)
end

# PORT: editor.c justifyRegionEditor
@pce function justifyRegionEditor(e::Editor)::status
    tb = e.text_buffer
    from = e.mark
    to = e.caret

    from = getScanTextBuffer(tb, from, NAME_line, ZERO, NAME_start)
    @Before_editor from to
    return fillEditor(e, from, to, DEFAULT, DEFAULT, ON)
end

# PORT: editor.c insertSelfFillEditor
@pce function insertSelfFillEditor(e::Editor, times::PceInt, chr::PceInt)::status
    tb = e.text_buffer
    s = LocalString(true, 1)
    c = Ref{UInt32}(0)

    @MustBeEditable e

    isDefault(times) && (times = ONE)

    !insert_character(e, chr, c) && return FAIL

    str_store(s, 0, c[])
    s.s_size = 1
    insert_textbuffer(e.text_buffer, Caret(e), valInt(times), s)

    le = getScanTextBuffer(tb, e.caret, NAME_line, ZERO, NAME_end)
    if valInt(getColumnEditor(e, le)) > valInt(e.right_margin)
        re = getClassVariableValueObject(e, NAME_autoFillRegex)

        !instanceOfObject(re, GD.ClassRegex) && (re = DEFAULT)
        sendPCE(e, NAME_autoFill, e.caret, re)
    end

    if tisclosebrace(e.text_buffer.syntax, c[]) &&
        getClassVariableValueObject(e, NAME_showOpenBracket) == ON
        showMatchingBracketEditor(e, sub(e.caret, ONE))
    end

    return SUCCEED
end

# PORT: editor.c autoFillEditor
@pce function autoFillEditor(e::Editor, caret::PceInt, re::PceRegex)::status
    tb = e.text_buffer

    isDefault(caret) && (caret = e.caret)  # (C does not use it after this)

    from = getScanTextBuffer(tb, e.caret, NAME_line, ZERO, NAME_start)
    to = getScanTextBuffer(tb, sub(e.caret, ONE), NAME_paragraph, ZERO, NAME_end)

    if isDefault(re)
        lm = getIndentationEditor(e, from, DEFAULT)
    else
        eol = end_of_line_editor(e, from)
        n = getMatchRegex(re, tb, from, toInt(eol))

        if n !== nothing
            from = add(from, n)
            lm = getColumnEditor(e, from)
            @DEBUG NAME_fill Cprintf(
                "autofill: n=%d, from=%d, lm=%d\n", valInt(n), valInt(from), valInt(lm)
            )
        else
            @DEBUG NAME_fill Cprintf("autofill regex %s did not match\n", pp(re))
            lm = getIndentationEditor(e, from, DEFAULT)
        end
    end

    fillEditor(e, from, to, lm, DEFAULT, OFF)

    return SUCCEED
end

# ── SEARCHING ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c findCutBufferEditor
@pce function findCutBufferEditor(e::Editor, arg::PceInt)::status
    start = normalise_index_editor(e, e.caret)
    ign = e.exact_case == OFF
    buffer = UArg_editor(arg) - 1

    if buffer < 0 || buffer > 7
        sendPCE(
            e, NAME_report, NAME_error, CtoName("Illegal cut buffer: %d"), toInt(buffer + 1)
        )
        return FAIL
    end

    found = getPCE(getDisplayGraphical(e), NAME_cutBuffer, toInt(buffer))
    if found === nothing
        sendPCE(
            e,
            NAME_report,
            NAME_warning,
            CtoName("Failed to get cut buffer %d"),
            toInt(buffer + 1)
        )
        return FAIL
    end
    str = StringObj(found)

    hit_start = find_textbuffer(
        e.text_buffer, valInt(start), str.data, 1, Int('a'), !ign, false
    )
    if hit_start < 0
        sendPCE(e, NAME_report, NAME_warning, CtoName("Failed search: %s"), str)
        return FAIL
    end

    selection_editor(
        e, toInt(hit_start), toInt(hit_start + str.data.s_size), NAME_highlight
    )
    ensureVisibleEditor(e, toInt(hit_start), toInt(hit_start + str.data.s_size))

    return SUCCEED
end

# PORT: editor.c isisearchingEditor
@pce function isisearchingEditor(e::Editor)::status
    if e.focus_function == NAME_Isearch || e.focus_function == NAME_StartIsearch
        return SUCCEED
    end

    return FAIL
end

# PORT: editor.c StartIsearchEditor
@pce function StartIsearchEditor(e::Editor, id::EventId)::status
    cmd = getKeyBindingEditor(e, characterName(id))

    if cmd != NAME_isearchForward && cmd != NAME_isearchBackward
        @assign e search_string NIL
    end
    @assign e focus_function NAME_Isearch

    return IsearchEditor(e, id)
end

# PORT: editor.c beginIsearchEditor
@pce function beginIsearchEditor(e::Editor, direction::Name)::status
    @assign e search_direction direction
    @assign e search_wrapped NIL
    @assign e search_wrapped_warned OFF
    @assign e search_base e.caret
    @assign e search_origin e.caret
    @assign e focus_function NAME_StartIsearch

    selection_editor(e, e.caret, e.caret, NAME_highlight)
    sendPCE(
        e, NAME_report, NAME_status, CtoName("ISearch %s (type to search)"), direction
    )

    return SUCCEED
end

# PORT: editor.c abortIsearchEditor
@pce function abortIsearchEditor(e::Editor, save_mark::BoolObj)::status
    if isisearchingEditor(e)
        @assign e focus_function NIL
        changedHitsEditor(e)
        if save_mark == ON
            selection_editor(e, e.search_origin, DEFAULT, NAME_inactive)
        else
            selection_editor(e, DEFAULT, DEFAULT, NAME_inactive)
        end
    end

    return SUCCEED
end

# PORT: editor.c endIsearchEditor
@pce function endIsearchEditor(e::Editor, save_mark::BoolObj)::status
    if isisearchingEditor(e)
        abortIsearchEditor(e, save_mark)
        if save_mark !== nothing       # C tests the pointer: true for @off as well
            msg = CtoName("Mark saved where search started")
        else
            msg = NAME_
        end

        sendPCE(e, NAME_report, NAME_status, msg)
    end

    return SUCCEED
end

# Tab is a character in an editor, so an editor that is an item in a dialog is left with Control-Tab, as in GTK and Cocoa.
# Elsewhere, as in PceEmacs, the editor is not one of several items and these commands fail.

# PORT: editor.c focusEditor
@pce function focusEditor(e::Editor, direction::Name)::status
    isNil(e.device) && return FAIL
    sw = getWindowGraphical(e)
    (sw === nothing || !instanceOfObject(sw, GD.ClassDialog)) && return FAIL

    return sendPCE(e.device, NAME_advance, e, DEFAULT, direction)
end

# PORT: editor.c focusNextEditor
@pce function focusNextEditor(e::Editor)::status
    return focusEditor(e, NAME_forwards)
end

# PORT: editor.c focusPreviousEditor
@pce function focusPreviousEditor(e::Editor)::status
    return focusEditor(e, NAME_backwards)
end

# PORT: editor.c isearchForwardEditor
@pce function isearchForwardEditor(e::Editor)::status
    return beginIsearchEditor(e, NAME_forward)
end

# PORT: editor.c isearchBackwardEditor
@pce function isearchBackwardEditor(e::Editor)::status
    return beginIsearchEditor(e, NAME_backward)
end

# PORT: editor.c changedHitsEditor
@pce function changedHitsEditor(e::Editor)::status
    if notNil(e.search_string) && (len = valInt(getSizeCharArray(e.search_string))) > 0
        start = valInt(e.text_image.start)
        end_ = valInt(e.text_image.var"end")
        tb = e.text_buffer
        s = e.search_string.data
        ec = e.exact_case == ON

        while start < end_
            if match_textbuffer(tb, start, s, ec, false)
                ChangedRegionEditor(e, toInt(start), toInt(start + len))
                start += len
            end
            start += 1
        end
    end

    return SUCCEED
end

# PORT: editor.c showIsearchHitEditor
@pce function showIsearchHitEditor(ed::Editor, start::PceInt, end_::PceInt)::status
    s = valInt(start)
    e = valInt(end_)

    if ed.search_direction == NAME_forward
        caret = toInt(max(s, e))
        mark = toInt(min(s, e))
        wrapped = valInt(caret) < valInt(ed.search_origin)
    else
        caret = toInt(min(s, e))
        mark = toInt(max(s, e))
        wrapped = valInt(caret) > valInt(ed.search_origin)
    end

    changedHitsEditor(ed)
    selection_editor(ed, mark, caret, NAME_highlight)
    ensureVisibleEditor(ed, mark, caret)

    if wrapped
        if isNil(ed.search_wrapped)
            @assign ed search_wrapped NAME_wrapped
        end
    else
        if ed.search_wrapped == NAME_wrapped
            @assign ed search_wrapped NAME_overWrapped
        end
    end

    if isNil(ed.search_wrapped)
        fmt = "Isearch %s %I%s"
    else
        fmt = "Isearch %s (%s) %s"
    end

    sendPCE(
        ed,
        NAME_report,
        NAME_status,
        CtoName(fmt),
        ed.search_direction,
        ed.search_wrapped,
        ed.search_string
    )

    return SUCCEED
end

# PORT: editor.c extendSearchStringToWordEditor
@pce function extendSearchStringToWordEditor(e::Editor)::status
    tb = e.text_buffer
    size = isNil(e.search_string) ? ZERO : getSizeCharArray(e.search_string)

    if e.search_direction == NAME_forward
        end_ = e.caret
        start = sub(end_, size)
    else
        start = e.caret
        end_ = add(start, size)
    end

    end_ = getScanTextBuffer(tb, end_, NAME_word, ZERO, NAME_end)
    changedHitsEditor(e)
    @assign e search_string getContentsTextBuffer(tb, start, sub(end_, start))
    return showIsearchHitEditor(e, start, end_)
end

# PORT: editor.c backwardDeleteCharSearchStringEditor
@pce function backwardDeleteCharSearchStringEditor(e::Editor)::status
    if notNil(e.search_string)
        size = getSizeCharArray(e.search_string)

        if size == ONE
            @assign e search_string NIL
        else
            deleteString(e.search_string, sub(size, ONE), DEFAULT)
        end
    end

    return SUCCEED
end

# PORT: editor.c reportFailingIsearchEditor
"""
Report a failing isearch.  The current hit is the longest prefix of the search string that matched; show it as the hit in the text and
the remainder as failed.
"""
@pce function reportFailingIsearchEditor(e::Editor)::status
    len = valInt(getSizeCharArray(e.search_string))
    dist = valInt(e.caret) - valInt(e.mark)
    hit = min(dist < 0 ? -dist : dist, len)
    matched = getSubString(e.search_string, ZERO, toInt(hit))
    failed = getSubString(e.search_string, toInt(hit), DEFAULT)
    msg = newObject(
        GD.ClassMarkup,
        CtoName(
            "Failing ISearch: " *
            "<span foreground=\"ui_window_foreground\" " *
            "background=\"ui_isearch_background\">%s</span>" *
            "<span foreground=\"ui_window_foreground\" " *
            "background=\"ui_isearch_failed_background\">" *
            "%s</span>"
        ),
        matched, failed
    )

    sendPCE(e, NAME_report, NAME_warning, msg)
    doneObject(msg)
    doneObject(matched)
    doneObject(failed)

    return SUCCEED
end

# PORT: editor.c executeSearchEditor
@pce function executeSearchEditor(e::Editor, chr::PceInt, from::PceInt)::status
    fwd = e.search_direction == NAME_forward
    ign = e.exact_case == OFF

    if notDefault(chr)
        if isNil(e.search_string)
            @assign e search_string newObject(GD.ClassString)
        else
            changedHitsEditor(e)
        end

        insertCharacterString(e.search_string, chr, DEFAULT, DEFAULT)
    end

    if isNil(e.search_string) || (l = valInt(getSizeCharArray(e.search_string))) == 0
        sendPCE(e, NAME_report, NAME_warning, CtoName("No search string"))
        abortIsearchEditor(e, OFF)
        return SUCCEED
    end

    if fwd
        times = 1
        start = valInt(e.mark)
    else
        times = -1
        start = valInt(e.caret)
    end
    notDefault(from) && (start = valInt(from))

    isDefault(chr) && e.mark != e.caret && (start += times)

    hit_start = find_textbuffer(
        e.text_buffer, start, e.search_string.data, times, Int('a'), !ign, false
    )
    if hit_start < 0
        if e.search_wrapped_warned == ON
            hit_start = find_textbuffer(
                e.text_buffer, fwd ? 0 : e.text_buffer.size, e.search_string.data, times,
                Int('a'), !ign, false
            )
            @assign e search_wrapped_warned OFF
        end
    end

    if hit_start < 0
        reportFailingIsearchEditor(e)
        if e.search_wrapped_warned == OFF
            @assign e search_wrapped_warned ON
        end

        return SUCCEED
    end
    hit_end = hit_start + l

    if isDefault(chr) && isDefault(from)
        @assign e search_base toInt(fwd ? hit_start : hit_end - 1)
    end

    return showIsearchHitEditor(e, toInt(hit_start), toInt(hit_end))
end

# PORT: editor.c searchDirectionEditor
@pce function searchDirectionEditor(e::Editor, dir::Name)::status
    if dir != e.search_direction
        @assign e search_direction dir

        if dir == NAME_forward
            valInt(e.caret) < valInt(e.mark) &&
                selection_editor(e, e.caret, e.mark, DEFAULT)
            @assign e search_base e.mark
        else
            valInt(e.mark) < valInt(e.caret) &&
                selection_editor(e, e.caret, e.mark, DEFAULT)
            @assign e search_base e.mark
        end
    end

    return SUCCEED
end

# PORT: editor.c IsearchEditor
@pce function IsearchEditor(e::Editor, id::EventId)::status
    cnm = characterName(id)            # TBD: test for character
    cmd = getKeyBindingEditor(e, cnm)
    meta = false

    if instanceOfObject(id, GD.ClassEvent)
        meta = valInt(EventObj(id).buttons) & BUTTON_meta != 0
        id = EventObj(id).id
    end
    chr = id

    if cmd == NAME_keyboardQuit        # give the search up
        selection_editor(e, e.search_origin, e.search_origin, NAME_inactive)
        endIsearchEditor(e, OFF)

        return FAIL
    end
    if cmd == NAME_isearchForward
        searchDirectionEditor(e, NAME_forward)
        return executeSearchEditor(e, DEFAULT, DEFAULT)
    end
    if cmd == NAME_isearchBackward
        searchDirectionEditor(e, NAME_backward)
        return executeSearchEditor(e, DEFAULT, DEFAULT)
    end
    if cmd == NAME_backwardDeleteChar ||
        cmd == NAME_backwardDeleteCharUntabify ||
        cmd == NAME_cutOrBackwardDeleteChar ||
        cnm == NAME_backspace      # also if re-bound
        changedHitsEditor(e)
        backwardDeleteCharSearchStringEditor(e)
        if notNil(e.search_string)
            executeSearchEditor(e, DEFAULT, e.search_base)
        else
            e.caret = e.search_origin  # re-start
            beginIsearchEditor(e, e.search_direction)
        end

        return SUCCEED
    end

    if !isInteger(id) || meta
        endIsearchEditor(e, ON)
        return FAIL
    end

    c = valInt(chr)
    if c == ESC
        endIsearchEditor(e, ON)
        return SUCCEED
    elseif c == Control(Int('W'))
        extendSearchStringToWordEditor(e)
        return SUCCEED
    elseif c == Control(Int('M'))
        chr = toInt(Control(Int('J')))
        return executeSearchEditor(e, chr, DEFAULT)
    elseif c == Control(Int('J')) || c == Control(Int('I'))
        return executeSearchEditor(e, chr, DEFAULT)
    elseif c == Control(Int('L')) || c == Control(Int('@'))
        endIsearchEditor(e, ON)
        return FAIL
    end

    tisprint(e.text_buffer.syntax, valInt(chr)) &&
        return executeSearchEditor(e, chr, DEFAULT)

    endIsearchEditor(e, ON)
    return FAIL
end

# ── DABBREV ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c get_dabbrev_target
@pce function get_dabbrev_target(e::Editor)::Union{Nothing, Name}
    caret = e.caret
    tb = e.text_buffer
    sow = getScanTextBuffer(tb, caret, NAME_word, ZERO, NAME_start)
    s = PceString()

    for n in valInt(sow):(valInt(caret) - 1)
        if !tisalnum(tb.syntax, fetch_textbuffer(tb, n))
            sendPCE(e, NAME_report, NAME_warning, CtoName("Not at end of word"))
            return nothing
        end
    end

    @assign e dabbrev_origin sow
    str_sub_text_buffer(tb, s, valInt(sow), valInt(caret) - valInt(sow))
    return StringToName(s)
end

# PORT: editor.c dabbrevExpandEditor
@pce function dabbrevExpandEditor(e::Editor)::status
    @MustBeEditable e

    target = get_dabbrev_target(e)
    target === nothing && return FAIL
    @assign e dabbrev_target target
    @assign e dabbrev_mode NAME_user0
    @assign e dabbrev_candidates NIL
    @DEBUG NAME_editor Cprintf("dabbrev target = %s\n", pp(target))

    if notNil(e.dabbrev_reject)
        clearChain(e.dabbrev_reject)
    else
        @assign e dabbrev_reject newObject(GD.ClassChain)
    end
    appendChain(e.dabbrev_reject, target)

    @assign e dabbrev_pos sub(e.caret, toInt(target.data.s_size + 1))
    @assign e focus_function NAME_DabbrevExpand

    @DEBUG NAME_editor Cprintf("starting DabbrevExpand\n")

    return DabbrevExpandEditor(e, DEFAULT)
end

# PORT: editor.c get_dabbrev_hit_editor
@pce function get_dabbrev_hit_editor(e::Editor, start::Int)::Union{Nothing, Name}
    tb = e.text_buffer
    size = tb.size
    s = PceString()

    end_ = start
    while end_ < size
        c = fetch_textbuffer(tb, end_)
        tisalnum(tb.syntax, c) || break
        end_ += 1
    end
    str_sub_text_buffer(tb, s, start, end_ - start)
    return StringToName(s)
end

# PORT: editor.c get_case_pattern
@pce function get_case_pattern(syntax::SyntaxTable, s::PceString)::Name
    size = s.s_size

    if size > 0 && tisupper(syntax, str_fetch(s, 0))       # C reads the closing 0 of an empty text
        for i in 1:(size - 1)
            tislower(syntax, str_fetch(s, i)) && return NAME_capitalised
        end
        return NAME_upper
    end

    return NAME_lower
end

# PORT: editor.c fix_case_and_insert
@pce function fix_case_and_insert(
    tb::TextBuffer, where_::Int, insert::PceString, pattern::Name, ec::Bool
)::Nothing
    insert.s_size == 0 && return nothing

    if ec
        insert_textbuffer(tb, where_, 1, insert)
    else
        size = insert.s_size
        copy = LocalString(insert.s_iswide, insert.s_size)

        str_cpy(copy, insert)
        if pattern == NAME_upper
            str_upcase(copy, 0, size)
        elseif pattern == NAME_capitalised
            str_upcase(copy, 0, 1)
            str_downcase(copy, 1, size)
        else
            str_downcase(copy, 0, size)
        end

        insert_textbuffer(tb, where_, 1, copy)
    end
    return nothing
end

# PORT: editor.c nextDabbrevMode
@pce function nextDabbrevMode(e::Editor)::Union{Nothing, Name}
    if isNil(e.dabbrev_mode)
        @assign e dabbrev_mode NAME_user0
    elseif e.dabbrev_mode == NAME_user0
        @assign e dabbrev_mode NAME_backwards
    elseif e.dabbrev_mode == NAME_backwards
        @assign e dabbrev_mode NAME_forwards
    elseif e.dabbrev_mode == NAME_forwards
        @assign e dabbrev_mode NAME_user1
    elseif e.dabbrev_mode == NAME_user1
        @assign e dabbrev_mode NAME_user2
    elseif e.dabbrev_mode == NAME_user2
        @assign e dabbrev_mode NAME_user3
    else
        return nothing
    end

    return e.dabbrev_mode
end

# PORT: editor.c dabbrev_reject
@pce function dabbrev_reject(e::Editor, candidate::Name)::Bool
    ec = isOn(e.exact_case)
    local cell

    @for_cell cell e.dabbrev_reject begin
        reject = Name(cell.value)

        ec && reject == candidate && return true
        !ec && str_icase_eq(candidate.data, reject.data) && return true
    end

    return false
end

# PORT: editor.c DabbrevExpandEditor
@pce function DabbrevExpandEditor(e::Editor, id::EventId)::status
    pos = valInt(e.dabbrev_pos)
    target = e.dabbrev_target.data
    ec = isOn(e.exact_case)
    tb = e.text_buffer
    local hit::PceAny = nothing
    local c

    if notDefault(id)
        cmd = getKeyBindingEditor(e, characterName(id))

        if equalName(cmd, NAME_keyboardQuit)
            start = add(e.dabbrev_origin, toInt(target.s_size))

            deleteTextBuffer(tb, start, sub(e.caret, start))
            keyboardQuitEditor(e, DEFAULT)
            @assign e focus_function NIL

            return SUCCEED
        end

        cmd != NAME_dabbrevExpand && return FAIL
    end

    mode::Union{Nothing, Name} = e.dabbrev_mode
    while true
        @DEBUG NAME_editor Cprintf("Starting search\n")
        if mode == NAME_backwards || mode == NAME_forwards
            dir = e.dabbrev_mode == NAME_backwards ? -1 : 1
            hit_pos = find_textbuffer(tb, pos, target, dir, Int('a'), ec, false)

            if hit_pos < 0
                mode = nextDabbrevMode(e)
                continue
            end

            if hit_pos != 0 && tisalnum(tb.syntax, fetch_textbuffer(tb, hit_pos - 1))
                pos = hit_pos + dir    # hit is not at start of word
                continue
            end

            hit = convert(PceAny, get_dabbrev_hit_editor(e, hit_pos))
            @DEBUG NAME_editor Cprintf("Dabbrev search hit at %zd = %s\n", hit_pos, pp(hit))
            pos = dir < 0 ? hit_pos - 1 : hit_pos + target.s_size
            @assign e dabbrev_pos toInt(pos)
        elseif !(
            notNil(e.dabbrev_candidates) &&
            (hit = getDeleteHeadChain(e.dabbrev_candidates)) !== nothing
        )
            again = false              # C's `goto next` out of the inner loop

            while mode !== nothing
                ch = getPCE(e, NAME_dabbrevCandidates, mode, e.dabbrev_target)

                if instanceOfObject(ch, GD.ClassChain)
                    @for_cell c Chain(ch) begin
                        dabbrev_reject(e, c.value) && deleteCellChain(ch, c)
                    end
                end

                if !instanceOfObject(ch, GD.ClassChain) || emptyChain(Chain(ch))
                    mode = nextDabbrevMode(e)
                    if mode == NAME_backwards || mode == NAME_forwards
                        again = true
                        break
                    end
                else
                    @assign e dabbrev_candidates ch

                    break
                end
            end
            again && continue

            if mode !== nothing
                hit = getDeleteHeadChain(e.dabbrev_candidates)
            else
                sendPCE(e, NAME_report, NAME_warning, CtoName("Dabbrev: no more hits"))
                @assign e focus_function NIL
                return SUCCEED
            end
        end

        # Avoid returning the same result twice
        dabbrev_reject(e, hit) && continue
        appendChain(e.dabbrev_reject, hit)

        @DEBUG NAME_editor Cprintf("Dabbrev: inserting completion\n")
        deleteTextBuffer(tb, e.dabbrev_origin, sub(e.caret, e.dabbrev_origin))
        fix_case_and_insert(
            tb, valInt(e.dabbrev_origin), Name(hit).data,
            get_case_pattern(tb.syntax, target),
            str_prefix(Name(hit).data, target) ? true : ec
        )
        return SUCCEED
    end
end

# PORT: editor.c getDabbrevCandidatesEditor
@pce function getDabbrevCandidatesEditor(e::Editor, mode::Name, target::CharArray)::PceAny
    return NIL
end

# ── SCROLLING ───────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c scrollToEditor
# SYNC: 11.1.0 xpce ad7dc10b5
@pce function scrollToEditor(e::Editor, pos::PceInt, screenline::PceInt)::status
    isDefault(pos) && (pos = toInt(e.text_buffer.size))

    centerTextImage(e.text_image, normalise_index_editor(e, pos), screenline)
    return ensureCaretInWindowEditor(e)
end

# PORT: editor.c centerWindowEditor
@pce function centerWindowEditor(e::Editor, pos::PceInt)::status
    centerTextImage(e.text_image, normalise_index_editor(e, pos), DEFAULT)
    ComputeGraphical(e.text_image)
    updateCursorEditor(e)

    return SUCCEED
end

# PORT: editor.c scrollDownEditor
@pce function scrollDownEditor(e::Editor, arg::PceInt)::status
    unit = NAME_line

    if isDefault(arg)
        arg = toInt(SCROLL_PAGE_PROM)
        unit = NAME_page
    end

    return sendPCE(e, NAME_scrollVertical, NAME_backwards, unit, arg)
end

# PORT: editor.c scrollUpEditor
@pce function scrollUpEditor(e::Editor, arg::PceInt)::status
    unit = NAME_line

    if isDefault(arg)
        arg = toInt(SCROLL_PAGE_PROM)
        unit = NAME_page
    end

    return sendPCE(e, NAME_scrollVertical, NAME_forwards, unit, arg)
end

# PORT: editor.c scrollOneLineUpEditor
@pce function scrollOneLineUpEditor(e::Editor, arg::PceInt)::status
    return scrollUpEditor(e, toInt(UArg_editor(arg)))
end

# PORT: editor.c scrollOneLineDownEditor
@pce function scrollOneLineDownEditor(e::Editor, arg::PceInt)::status
    return scrollDownEditor(e, toInt(UArg_editor(arg)))
end

# PORT: editor.c lineToTopOfWindowEditor
@pce function lineToTopOfWindowEditor(e::Editor, arg::PceInt)::status
    centerTextImage(
        e.text_image, normalise_index_editor(e, e.caret), toInt(UArg_editor(arg) - 1)
    )

    return ensureCaretInWindowEditor(e)
end

# PORT: editor.c recenterEditor
@pce function recenterEditor(e::Editor, arg::PceInt)::status
    centerTextImage(e.text_image, normalise_index_editor(e, e.caret), arg)
    updateCursorEditor(e)

    return SUCCEED
end

# PORT: editor.c scrollVerticalEditor
@pce function scrollVerticalEditor(e::Editor, dir::Name, unit::Name, amount::PceInt)::status
    tb = e.text_buffer

    (isNil(tb) || isNil(e.text_image)) && return FAIL      # editor has been destroyed

    endIsearchEditor(e, OFF)
    markStatusEditor(e, NAME_inactive)

    if unit == NAME_file
        if dir == NAME_goto
            if tb.size < MAXPRECISESCROLLING &&
                (start = getScrollStartTextImage(e.text_image, dir, unit, amount)) !==
               nothing
                startTextImage(e.text_image, start, ZERO)

                return ensureCaretInWindowEditor(e)
            elseif tb.size < MAXLINEBASEDSCROLLING
                size = valInt(countLinesEditor(e, ZERO, toInt(tb.size)))
                view_ = valInt(getLinesTextImage(e.text_image))
                target = div((size - view_) * valInt(amount), 1000)

                target < 0 && (target = 0)

                cp = start_of_line_n_textbuffer(tb, target + 1)            # character-position
                centerTextImage(e.text_image, toInt(cp), ONE)
                ensureCaretInWindowEditor(e)
            else
                h = trunc(Int, Float64(tb.size) * Float64(valInt(amount)) / 1000.0)   # avoid integer arithmetic overflow

                scrollToEditor(e, toInt(h), DEFAULT)
            end
        end
    else
        if (start = getScrollStartTextImage(e.text_image, dir, unit, amount)) !== nothing
            startTextImage(e.text_image, start, ZERO)

            return ensureCaretInWindowEditor(e)
        end
    end

    return SUCCEED
end

# PORT: editor.c showScrollBarEditor
@pce function showScrollBarEditor(e::Editor, show::BoolObj, sb::PceAny)::status
    if isDefault(sb) || sb == e.scroll_bar
        computeBoundingBoxDevice(e)
        DisplayedGraphical(e.scroll_bar, show)
        geometryEditor(e, DEFAULT, DEFAULT, e.area.w, e.area.h)
    end

    return SUCCEED
end

# ── SELECTION/REGION/MARK ───────────────────────────────────────────────────────────────────────────────

# PORT: editor.c internalMarkEditor
@pce function internalMarkEditor(e::Editor, mark::PceInt)::status
    isDefault(mark) && (mark = e.caret)

    e.internal_mark = valInt(normalise_index_editor(e, mark))

    return SUCCEED
end

# PORT: editor.c getInternalMarkEditor
@pce function getInternalMarkEditor(e::Editor)::PceInt
    return toInt(e.internal_mark)
end

# PORT: editor.c selectionOriginEditor
@pce function selectionOriginEditor(e::Editor, where_::PceInt)::status
    endIsearchEditor(e, OFF)
    @assign e selection_origin where_

    return selectionExtendEditor(e, where_)
end

# PORT: editor.c selectionExtendEditor
@pce function selectionExtendEditor(e::Editor, where_::PceInt)::status
    from = valInt(e.selection_origin)
    to = valInt(where_)
    syntax = e.text_buffer.syntax

    WordKind(c) = tisalnum(syntax, c)
    LineKind(c) = tisendsline(syntax, c)

    if to < from
        tmp = to
        to = from + 1
        from = tmp
    end

    if equalName(e.selection_unit, NAME_word)
        while from > 0 && WordKind(Fetch(e, from - 1))
            from -= 1
        end

        while to < e.text_buffer.size && WordKind(Fetch(e, to))
            to += 1
        end
    elseif equalName(e.selection_unit, NAME_line)
        while from > 0 && !LineKind(Fetch(e, from - 1))
            from -= 1
        end
        if !LineKind(Fetch(e, to))
            while to < e.text_buffer.size && !LineKind(Fetch(e, to))
                to += 1
            end
        end
        to += 1
    end

    # Snap endpoints to grapheme-cluster boundaries so that a base character and its following combining mark(s) are never split
    # between selected and unselected.  A combining mark has zero display width (uchar_display_width() == 0).
    #
    #  - from: retract while the character AT from is a combiner (we would be starting the selection mid-cluster).
    #  - to: advance while the character AT to is a combiner (we would be ending the selection mid-cluster).
    size = e.text_buffer.size
    while from > 0 && uchar_display_width(Fetch(e, from) % UInt32) == 0
        from -= 1
    end
    while to < size && uchar_display_width(Fetch(e, to) % UInt32) == 0
        to += 1
    end

    if valInt(where_) < valInt(e.selection_origin)         # swap
        tmp = from
        from = to
        to = tmp
    end
    return selection_editor(e, toInt(from), toInt(to), NAME_active)
end

# PORT: editor.c selection_editor
@pce function selection_editor(e::Editor, from::PceInt, to::PceInt, status_::Name)::status
    isDefault(from) && (from = e.mark)
    isDefault(to) && (to = e.caret)
    if isDefault(status_)
        if e.mark_status == NAME_highlight
            status_ = NAME_inactive
        else
            status_ = e.mark_status
        end
    end

    from = normalise_index_editor(e, from)
    to = normalise_index_editor(e, to)

    if from != e.mark || to != e.caret || status_ != e.mark_status
        e.caret != e.mark && ChangedRegionEditor(e, e.mark, e.caret)

        @assign e mark from
        @assign e caret to             # TBD: allow redefinition of ->caret
        @assign e mark_status status_

        from != to && ChangedRegionEditor(e, from, to)
    end

    return SUCCEED
end

# PORT: editor.c selectLineEditor
@pce function selectLineEditor(e::Editor, line::PceInt, newline::BoolObj)::status
    tb = e.text_buffer

    if notDefault(line)
        from = toInt(start_of_line_n_textbuffer(tb, valInt(line)))
    else
        from = getScanTextBuffer(tb, e.caret, NAME_line, ZERO, NAME_start)
    end

    to = getScanTextBuffer(tb, from, NAME_line, ZERO, NAME_end)
    newline == ON && (to = add(to, ONE))

    selection_editor(e, to, from, NAME_highlight)          # put caret at start
    return ensureVisibleEditor(e, from, to)
end

# PORT: editor.c selectionEditor
@pce function selectionEditor(e::Editor, from::PceInt, to::PceInt, status_::Name)::status
    selection_editor(e, from, to, status_)
    e.mark != e.caret && normaliseEditor(e, e.mark, e.caret)

    return SUCCEED
end

# PORT: editor.c getSelectionEditor
@pce function getSelectionEditor(e::Editor)::Union{Nothing, Point}
    f = e.mark
    t = e.caret

    if f != t
        @Before_editor f t
        return answerObject(GD.ClassPoint, f, t)
    end

    return nothing
end

# PORT: editor.c getSelectionStartEditor
@pce function getSelectionStartEditor(e::Editor)::PceInt
    e.mark != e.caret && return e.mark

    return nothing
end

# PORT: editor.c getSelectionEndEditor
@pce function getSelectionEndEditor(e::Editor)::PceInt
    e.mark != e.caret && return e.caret

    return nothing
end

# PORT: editor.c getSelectedEditor
@pce function getSelectedEditor(e::Editor)::Union{Nothing, StringObj}
    f = e.mark
    t = e.caret

    if f != t
        @Before_editor f t
        return getContentsTextBuffer(e.text_buffer, f, sub(t, f))
    end

    return nothing
end

# ── SELECTION EDITS ─────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c deleteSelectionEditor
@pce function deleteSelectionEditor(e::Editor)::status
    @MustBeEditable e
    @SelectionRegion e from to
    rval = deleteTextBuffer(e.text_buffer, from, sub(to, from))
    rval && selection_editor(e, from, from, NAME_inactive)

    return rval
end

# ── X CUT BUFFERS ───────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c selectionToCutBufferEditor
@pce function selectionToCutBufferEditor(e::Editor, arg::PceInt)::status
    buffer = UArg_editor(arg) - 1

    if buffer < 0 || buffer > 7
        sendPCE(
            e, NAME_report, NAME_error, CtoName("Illegal cut buffer: %d"), toInt(buffer + 1)
        )
        return FAIL
    end

    !HasSelection(e) && return FAIL    # no selection

    return sendPCE(
        getDisplayGraphical(e), NAME_cutBuffer, toInt(buffer), getSelectedEditor(e)
    )
end

# PORT: editor.c insertCutBufferEditor
@pce function insertCutBufferEditor(e::Editor, arg::PceInt)::status
    buffer = UArg_editor(arg) - 1

    @MustBeEditable e

    if buffer < 0 || buffer > 7
        sendPCE(
            e, NAME_report, NAME_error, CtoName("Illegal cut buffer: %d"), toInt(buffer + 1)
        )
        return FAIL
    end

    str = getPCE(getDisplayGraphical(e), NAME_cutBuffer, toInt(buffer))
    if str === nothing
        sendPCE(
            e,
            NAME_report,
            NAME_warning,
            CtoName("Failed to get cut buffer %d"),
            toInt(buffer + 1)
        )
        return FAIL
    end

    return insertEditor(e, CharArray(str))
end

# ── PROGRAM EDITS ───────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c appendEditor
@pce function appendEditor(e::Editor, str::CharArray)::status
    e.left_margin != ZERO && alignOneLineEditor(e, getLengthEditor(e), e.left_margin)
    appendTextBuffer(e.text_buffer, str, ONE)
    e.auto_newline == ON && newlineEditor(e, ONE)
    return CaretEditor(e, DEFAULT)
end

# PORT: editor.c insertEditor
@pce function insertEditor(e::Editor, str::CharArray)::status
    return insertTextBuffer(e.text_buffer, e.caret, str, ONE)
end

# PORT: editor.c formatEditor
@pce function formatEditor(
    e::Editor, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    s = PceString()

    @TRY str_writefv(s, fmt, argc, argv)
    insert_textbuffer(e.text_buffer, Caret(e), 1, s)
    str_unalloc(s)

    return SUCCEED
end

# PORT: editor.c appendfEditor
@pce function appendfEditor(
    e::Editor, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    s = PceString()

    @TRY str_writefv(s, fmt, argc, argv)
    insert_textbuffer(e.text_buffer, e.text_buffer.size, 1, s)
    str_unalloc(s)

    return SUCCEED
end

# PORT: editor.c printEditor
@pce function printEditor(e::Editor, str::CharArray)::status
    insertEditor(e, str)
    e.auto_newline == ON && newlineEditor(e, ONE)

    return SUCCEED
end

# PORT: editor.c clearEditor
@pce function clearEditor(e::Editor)::status
    clearTextBuffer(e.text_buffer)
    selection_editor(e, ZERO, ZERO, NAME_inactive)
    @assign e file NIL

    return SUCCEED
end

# PORT: editor.c deleteEditor
@pce function deleteEditor(e::Editor, from::PceInt, to::PceInt)::status
    @Before_editor from to
    return deleteTextBuffer(e.text_buffer, from, sub(to, from))
end

# PORT: editor.c deleteLineEditor
@pce function deleteLineEditor(e::Editor, line::PceInt)::status
    from = getScanTextBuffer(e.text_buffer, ZERO, NAME_line, sub(line, ONE), NAME_start)
    to = getScanTextBuffer(e.text_buffer, from, NAME_line, ZERO, NAME_end)

    return deleteTextBuffer(e.text_buffer, from, sub(add(to, ONE), from))
end

# PORT: editor.c replaceLineEditor
@pce function replaceLineEditor(e::Editor, str::CharArray)::status
    from = getScanTextBuffer(e.text_buffer, e.caret, NAME_line, ZERO, NAME_start)
    to = getScanTextBuffer(e.text_buffer, from, NAME_line, ZERO, NAME_end)

    deleteTextBuffer(e.text_buffer, from, sub(to, from))
    insertTextBuffer(e.text_buffer, from, str, ONE)
    return CaretEditor(e, from)
end

# PORT: editor.c sortEditor
@pce function sortEditor(e::Editor, from::PceInt, to::PceInt)::status
    return sortTextBuffer(e.text_buffer, from, to)
end

# PORT: editor.c getWordEditor
@pce function getWordEditor(e::Editor, where_::PceInt)::Union{Nothing, StringObj}
    tb = e.text_buffer

    isDefault(where_) && (where_ = e.caret)
    where_ = normalise_index_editor(e, where_)

    where_ = getScanTextBuffer(tb, where_, NAME_word, ZERO, NAME_start)
    to = getScanTextBuffer(tb, where_, NAME_word, ZERO, NAME_end)

    return getContentsTextBuffer(e.text_buffer, where_, sub(to, where_))
end

# PORT: editor.c getLineEditor
@pce function getLineEditor(e::Editor, where_::PceInt)::Union{Nothing, StringObj}
    tb = e.text_buffer

    isDefault(where_) && (where_ = e.caret)
    where_ = normalise_index_editor(e, where_)

    where_ = getScanTextBuffer(tb, where_, NAME_line, ZERO, NAME_start)
    to = getScanTextBuffer(tb, where_, NAME_line, ZERO, NAME_end)

    return getContentsTextBuffer(e.text_buffer, where_, sub(to, where_))
end

# PORT: editor.c getReadLineEditor
@pce function getReadLineEditor(e::Editor)::Union{Nothing, StringObj}
    e.caret == getLengthEditor(e) && return nothing
    to = getScanTextBuffer(e.text_buffer, e.caret, NAME_line, ZERO, NAME_end)
    rval = getContentsTextBuffer(e.text_buffer, e.caret, sub(to, e.caret))
    CaretEditor(e, add(to, ONE))

    return rval
end

# PORT: editor.c getFirstLineEditor
@pce function getFirstLineEditor(e::Editor)::Union{Nothing, StringObj}
    ComputeGraphical(e.text_image)

    return getLineEditor(e, getStartTextImage(e.text_image, ONE))
end

# PORT: editor.c getColumnEditor
@pce function getColumnEditor(e::Editor, where_::PceInt)::PceInt
    tb = e.text_buffer

    isDefault(where_) && (where_ = e.caret)
    where_ = normalise_index_editor(e, where_)

    sol = valInt(getScanTextBuffer(tb, where_, NAME_line, ZERO, NAME_start))
    col = 0
    while sol < valInt(where_)
        c = fetch_textbuffer(tb, sol)
        if c == Int('\t')
            col += 1
            col = Round_editor(col, valInt(e.tab_distance))
        else
            col += uchar_display_width(c % UInt32)
        end
        sol += 1
    end

    return toInt(col)
end

# PORT: editor.c getVisualColumnEditor
@pce function getVisualColumnEditor(e::Editor)::PceInt
    return getColumnEditor(e, DEFAULT)
end

# PORT: editor.c getColumnLocationEditor
@pce function getColumnLocationEditor(e::Editor, c::PceInt, from::PceInt)::PceInt
    tb = e.text_buffer
    size = tb.size
    dcol = valInt(c)

    isDefault(from) && (from = e.caret)
    pos = valInt(getScanTextBuffer(tb, from, NAME_line, ZERO, NAME_start))

    col = 0
    while col < dcol && pos < size
        ch = fetch_textbuffer(tb, pos)
        if ch == Int('\n')
            return toInt(pos)
        elseif ch == Int('\t')
            col += 1
            col = Round_editor(col, valInt(e.tab_distance))
            pos += 1
        else
            w = uchar_display_width(ch % UInt32)
            col + w > dcol && break    # would overshoot wide char boundary
            col += w
            pos += 1
        end
    end
    return toInt(pos)
end

# PORT: editor.c columnEditor
@pce function columnEditor(e::Editor, c::PceInt)::status
    return CaretEditor(e, getColumnLocationEditor(e, c, e.caret))
end

# PORT: editor.c lineNumberEditor
@pce function lineNumberEditor(e::Editor, line::PceInt)::status
    return CaretEditor(
        e, getScanTextBuffer(e.text_buffer, ZERO, NAME_line, sub(line, ONE), NAME_start)
    )
end

# PORT: editor.c getLineNumberEditor
@pce function getLineNumberEditor(e::Editor, where_::PceInt)::PceInt
    isDefault(where_) && (where_ = e.caret)
    where_ = normalise_index_editor(e, where_)

    return getLineNumberTextBuffer(e.text_buffer, where_)
end

# ── FILES ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c loadEditor
@pce function loadEditor(e::Editor, file::SourceSink)::status
    tb = e.text_buffer

    clearTextBuffer(tb)
    rval = insertFileTextBuffer(tb, ZERO, file, ONE)
    if rval
        editable = sendPCE(file, NAME_access, NAME_write) ? ON : OFF

        @assign e file file
        sendPCE(e, NAME_editable, editable)
        CaretEditor(e, ZERO)
        CmodifiedTextBuffer(tb, OFF)
        resetUndoTextBuffer(tb)
    end

    return rval
end

# PORT: editor.c saveEditor
@pce function saveEditor(e::Editor, file::SourceSink)::status
    isDefault(file) && (file = e.file)

    isNil(file) && return FAIL

    if instanceOfObject(file, GD.ClassFile) && existsFile(file, DEFAULT)
        @TRY sendPCE(file, NAME_backup)
    end

    @TRY saveTextBuffer(e.text_buffer, file, DEFAULT, DEFAULT)
    @assign e file file

    return SUCCEED
end

# ── ATTRIBUTES ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c boldFontEditor
"""
The bold font to use with font.  For a mono font it must have the same pitch, and the same ascent and descent: we make a copy that has.
Returns NIL to simulate bold.
"""
@pce function boldFontEditor(e::Editor, font::FontObj, bold::FontObj)::FontObj
    if notNil(bold)
        isDefault(bold) &&
            (bold = FontObj(newObject(GD.ClassFont, font.family, NAME_bold, font.points)))

        if font.family == NAME_mono
            cmp = NAME_x
            af = getAdvanceFont(font, cmp)
            ab = getAdvanceFont(bold, cmp)

            if af != ab
                Cprintf(
                    "%s: mono fonts %s and %s need to have the same pitch (%s != %s). Using simulated bold\n",
                    pp(e), pp(font), pp(bold), pp(af), pp(ab)
                )
                bold = NIL
            elseif font.ascent != bold.ascent || font.descent != bold.descent
                bold = getCopyFont(bold)
                @assign bold ascent font.ascent
                @assign bold descent font.descent
            end
        end
    end

    return bold
end

# PORT: editor.c fontEditor
@pce function fontEditor(e::Editor, font::FontObj, bold::FontObj)::status
    bold = boldFontEditor(e, font, bold)

    @assign e bold_font bold
    if e.font != font
        @assign e font font
        td = valNum(e.tab_distance) * valNum(getAvgCharWidthFont(e.font))
        tabDistanceTextImage(e.text_image, toNum(td))
        setGraphical(e, DEFAULT, DEFAULT, e.size.w, e.size.h)
        updateStyleCursorEditor(e)
        ChangedEditor(e)
    end

    return SUCCEED
end

# PORT: editor.c fontsChangedEditor
"The font changed in place: see `display_manager ->fonts_changed`. Recompute what we derived from its metrics."
@pce function fontsChangedEditor(e::Editor)::status
    td = valNum(e.tab_distance) * valNum(getAvgCharWidthFont(e.font))

    if notNil(e.bold_font) && e.font.family == NAME_mono
        # the copy made by boldFontEditor() is not reloaded
        @assign e bold_font boldFontEditor(e, e.font, DEFAULT)
    end
    tabDistanceTextImage(e.text_image, toNum(td))
    updateStyleCursorEditor(e)
    ChangedEntireTextImage(e.text_image)

    return ChangedEditor(e)
end

# PORT: editor.c tabDistanceEditor
@pce function tabDistanceEditor(e::Editor, tab::PceInt)::status
    if e.tab_distance != tab
        @assign e tab_distance tab
        d = valNum(tab) * valNum(getAvgCharWidthFont(e.font))
        tabDistanceTextImage(e.text_image, toNum(d))
        ChangedEditor(e)
    end

    return SUCCEED
end

# PORT: editor.c tabStopsEditor
@pce function tabStopsEditor(e::Editor, v::PceVector)::status
    return tabStopsTextImage(e.text_image, v)              # character -> pixels?
end

# PORT: editor.c getTabStopsEditor
@pce function getTabStopsEditor(e::Editor)::PceVector
    return e.text_image.tab_stops
end

# PORT: editor.c wrapEditor
@pce function wrapEditor(e::Editor, wrap::Name)::status
    return sendPCE(e.text_image, NAME_wrap, wrap)
end

# PORT: editor.c getWrapEditor
@pce function getWrapEditor(e::Editor)::Name
    return e.text_image.wrap
end

# PORT: editor.c backgroundEditor
@pce function backgroundEditor(e::Editor, bg::PceAny)::status
    return backgroundTextImage(e.text_image, bg)
end

# PORT: editor.c colourEditor
@pce function colourEditor(e::Editor, c::PceAny)::status
    return colourGraphical(e.text_image, c)
end

# ── CHANGE NOTIFICATIONS ────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c update_index_on_insert
@inline function update_index_on_insert(i::Int, w::Int, a::Int)::Int
    a > 0 && return i > w ? i + a : i                      # insert

    i > w && return i > w - a ? i + a : w                  # delete before i

    return i
end

# PORT: editor.c update_caret_on_insert
@inline function update_caret_on_insert(i::Int, w::Int, a::Int)::Int
    a > 0 && return i >= w ? i + a : i                     # insert

    i > w && return i > w - a ? i + a : w                  # delete before i

    return i
end

# PORT: editor.c InsertEditor
@pce function InsertEditor(e::Editor, where_::PceInt, amount::PceInt)::status
    w = valInt(where_)
    a = valInt(amount)
    s = valInt(e.mark_ring.size)

    @assign e caret toInt(update_caret_on_insert(valInt(e.caret), w, a))
    @assign e mark toInt(update_index_on_insert(valInt(e.mark), w, a))

    p = elementsOf(e.mark_ring)
    for i in 1:s
        notNil(p[i]) && (p[i] = toInt(update_caret_on_insert(valInt(p[i]), w, a)))
    end

    e.internal_mark = update_index_on_insert(e.internal_mark, w, a)

    InsertTextImage(e.text_image, where_, amount)
    if notNil(e.kill_location)
        @assign e kill_location NIL
    end

    return SUCCEED
end

# PORT: editor.c ChangedRegionEditor
@pce function ChangedRegionEditor(e::Editor, from::PceInt, to::PceInt)::status
    @Before_editor from to
    ChangedRegionTextImage(e.text_image, from, to)
    if notNil(e.kill_location)
        @assign e kill_location NIL
    end

    return SUCCEED
end

# PORT: editor.c ChangedFragmentListEditor
@pce function ChangedFragmentListEditor(e::Editor)::status
    if notNil(e.selected_fragment) && isFreeingObj(e.selected_fragment)    # HACK ...
        @assign e selected_fragment NIL
        requestComputeGraphical(e.text_image, DEFAULT)
    end

    notNil(e.margin) && requestComputeGraphical(e.margin, DEFAULT)

    resetFragmentCache(e.fragment_cache, e.text_buffer)

    return SUCCEED
end

# PORT: editor.c ChangedEditor
@pce function ChangedEditor(e::Editor)::status
    ChangedRegionEditor(e, ZERO, getLengthEditor(e))

    return SUCCEED
end

# ── DELEGATION ──────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c referenceEditor
@pce function referenceEditor(e::Editor, ref::Point)::status
    return referenceGraphical(e, ref)
end

# ── VISUAL ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c getContainsEditor
@pce function getContainsEditor(e::Editor)::Union{Nothing, Chain}
    return nothing
end

# PORT: editor.c getMasterEditor
@pce function getMasterEditor(e::Editor)::PceAny
    instanceOfObject(e.device, GD.ClassView) && return e.device

    return e
end

# ── CLASS DECLARATION ──────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: editor.c T_align as T_align_editor
const T_align_editor = ["column=int", "index=[int]"]
# PORT: editor.c T_scrollVertical as T_scrollVertical_editor
const T_scrollVertical_editor = [
    "direction={forwards,backwards,goto}", "unit={file,page,line}", "amount=int"
]
# PORT: editor.c T_showScrollBar as T_showScrollBar_editor
const T_showScrollBar_editor = ["show=[bool]", "which=[scroll_bar]"]
# PORT: editor.c T_formatAchar_array_argumentAany_XXX as T_formatAchar_array_argumentAany_XXX_editor
const T_formatAchar_array_argumentAany_XXX_editor = [
    "format=char_array", "argument=any ..."
]
# PORT: editor.c T_style as T_style_editor
const T_style_editor = ["fragment=name", "style=style*"]
# PORT: editor.c T_fromADintD_toADintD as T_fromADintD_toADintD_editor
const T_fromADintD_toADintD_editor = ["from=[int]", "to=[int]"]
# PORT: editor.c T_fromAint_toAint as T_fromAint_toAint_editor
const T_fromAint_toAint_editor = ["from=int", "to=int"]
# PORT: editor.c T_fill as T_fill_editor
const T_fill_editor = [
    "from=int", "to=int", "left_margin=[int]", "right_margin=[int]", "justify=[bool]"
]
# PORT: editor.c T_indentation as T_indentation_editor
const T_indentation_editor = ["index=[int]", "skip=[regex]"]
# PORT: editor.c T_electricCaret as T_electricCaret_editor
const T_electricCaret_editor = ["index=int", "seconds=[num]"]
# PORT: editor.c T_int_int as T_int_int_editor
const T_int_int_editor = ["int", "int"]
# PORT: editor.c T_keyBinding as T_keyBinding_editor
const T_keyBinding_editor = ["key=name", "action=name|code"]
# PORT: editor.c T_selectLine as T_selectLine_editor
const T_selectLine_editor = ["line=[int]", "newline=[bool]"]
# PORT: editor.c T_linesADintD_columnADintD as T_linesADintD_columnADintD_editor
const T_linesADintD_columnADintD_editor = ["lines=[int]", "column=[int]"]
# PORT: editor.c T_initialise as T_initialise_editor
const T_initialise_editor = [
    "text=[text_buffer]", "width=[int]", "height=[int]", "margin=[int]"
]
# PORT: editor.c T_timesADintD_characterADcharD as T_timesADintD_characterADcharD_editor
const T_timesADintD_characterADcharD_editor = ["times=[int]", "character=[char]"]
# PORT: editor.c T_geometry as T_geometry_editor
const T_geometry_editor = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: editor.c T_selection as T_selection_editor
const T_selection_editor = [
    "mark=[int]", "caret=[int]", "status=[{active,inactive,highlight}]"
]
# PORT: editor.c T_mark as T_mark_editor
const T_mark_editor = ["mark=[int]", "status=[{active,inactive,highlight}]"]
# PORT: editor.c T_scrollTo as T_scrollTo_editor
const T_scrollTo_editor = ["index=[int]", "screenline=[int]"]
# PORT: editor.c T_autoFill as T_autoFill_editor
const T_autoFill_editor = ["from=[int]", "skip=[regex]"]
# PORT: editor.c T_dabbrevCandidates as T_dabbrevCandidates_editor
const T_dabbrevCandidates_editor = ["mode={user0,user1,user2,user3}", "target=char_array"]
# PORT: editor.c T_font as T_font_editor
const T_font_editor = ["font=font", "bold=[font]*"]
# PORT: editor.c T_hoverFragmentIcon as T_hoverFragmentIcon_editor
const T_hoverFragmentIcon_editor = ["fragment=fragment*", "icon_area=[area]"]

# Instance Variables

# PORT: editor.c var_editor
const var_editor = vardecl[
    SV(NAME_textBuffer, "text_buffer", IV_GET | IV_STORE, textBufferEditor,
        NAME_delegate, "Underlying text"),
    IV(NAME_textImage, "text_image", IV_GET,
        NAME_components, "Screen/redisplay management"),
    IV(NAME_scrollBar, "scroll_bar", IV_GET,
        NAME_components, "Scrollbar for the text"),
    IV(NAME_margin, "text_margin*", IV_GET,
        NAME_components, "Margin for annotations"),
    IV(NAME_textCursor, "text_cursor", IV_GET,
        NAME_components, "The caret"),
    IV(NAME_labelText, "markup_text*", IV_GET,
        NAME_components, "Markup text object that displays the label"),
    IV(NAME_font, "font", IV_GET,
        NAME_appearance, "Default font for the text"),
    IV(NAME_boldFont, "font*", IV_GET,
        NAME_appearance, "Default bold font for the text"),
    IV(NAME_size, "size", IV_GET,
        NAME_area, "Size of editor in character units"),
    IV(NAME_caret, "int", IV_GET,
        NAME_caret, "0-based caret index"),
    IV(NAME_mark, "int", IV_GET,
        NAME_caret, "0-based mark index"),
    SV(NAME_markStatus, "{active,inactive,highlight}", IV_GET | IV_STORE,
        markStatusEditor,
        NAME_caret, "Status of the mark/region"),
    IV(NAME_markRing, "vector", IV_GET,
        NAME_caret, "Ring of old marks"),
    SV(NAME_tabDistance, "characters=int", IV_GET | IV_STORE, tabDistanceEditor,
        NAME_appearance, "Distance between tabs"),
    IV(NAME_selectionStyle, "[style]", IV_GET,
        NAME_appearance, "Feedback for the <-selection"),
    SV(NAME_nfdStyle, "style*", IV_GET | IV_STORE, nfdStyleEditor,
        NAME_appearance, "Style for NFD grapheme clusters (@nil to disable)"),
    SV(NAME_selectedFragment, "fragment*", IV_GET | IV_STORE,
        selectedFragmentEditor,
        NAME_selection, "The current fragment"),
    SV(NAME_selectedFragmentStyle, "style", IV_GET | IV_STORE,
        selectedFragmentStyleEditor,
        NAME_appearance, "Style for the current fragment"),
    IV(NAME_styles, "sheet", IV_GET,
        NAME_appearance, "Style-name to style-object mapping"),
    IV(NAME_bindings, "key_binding", IV_BOTH,
        NAME_accelerator, "key_binding table"),
    IV(NAME_focusFunction, "name*", IV_BOTH,
        NAME_editContinue, "Method in focus of keystrokes"),
    IV(NAME_fillMode, "bool", IV_BOTH,
        NAME_mode, "If @on, automatically insert newlines"),
    IV(NAME_exactCase, "bool", IV_BOTH,
        NAME_case, "Search/replace uses exact case"),
    IV(NAME_killLocation, "int*", IV_NONE,
        NAME_internal, "Status for handling kill commands"),
    IV(NAME_searchDirection, "{forward,backward}", IV_NONE,
        NAME_internal, "Current direction of search"),
    IV(NAME_searchString, "string*", IV_BOTH,
        NAME_internal, "Current target of search"),
    IV(NAME_searchOrigin, "int", IV_NONE,
        NAME_internal, "Index where search started"),
    IV(NAME_searchBase, "int", IV_NONE,
        NAME_internal, "Index where last change was done"),
    IV(NAME_searchWrapped, "{wrapped,over_wrapped}*", IV_NONE,
        NAME_internal, "Wrapped search state"),
    IV(NAME_searchWrappedWarned, "bool", IV_NONE,
        NAME_internal, "Isearch hit end of buffer"),
    IV(NAME_selectionUnit, "{character,word,line}", IV_BOTH,
        NAME_selection, "Multiclick processing for the selection"),
    SV(NAME_selectionOrigin, "int", IV_GET | IV_STORE, selectionOriginEditor,
        NAME_selection, "Where the selection started"),
    IV(NAME_editable, "bool", IV_BOTH,
        NAME_mode, "If @on, text may be changed by user"),
    IV(NAME_errorMessage, "code*", IV_BOTH,
        NAME_report, "What to do with feedback/errors"),
    IV(NAME_modifiedMessage, "code*", IV_BOTH,
        NAME_report, "Forward changes to <->modified"),
    IV(NAME_leftMargin, "int", IV_BOTH,
        NAME_fill, "Auto-indent margin width"),
    IV(NAME_rightMargin, "int", IV_BOTH,
        NAME_fill, "Auto-fill margin"),
    IV(NAME_indentIncrement, "int", IV_BOTH,
        NAME_indentation, "Indent/undent amount"),
    IV(NAME_autoNewline, "bool", IV_BOTH,
        NAME_mode, "If @on, append newline after ->append"),
    IV(NAME_file, "source_sink*", IV_GET,
        NAME_file, "Associated file"),
    IV(NAME_dabbrevTarget, "name*", IV_NONE,
        NAME_internal, "Dynamic abbreviation target"),
    IV(NAME_dabbrevReject, "chain*", IV_NONE,
        NAME_internal, "Rejected alternatives"),
    IV(NAME_dabbrevPos, "int*", IV_NONE,
        NAME_internal, "Caret index at start of dabbrev"),
    IV(NAME_dabbrevOrigin, "int*", IV_NONE,
        NAME_internal, "Caret index of start of target"),
    IV(NAME_dabbrevMode, "{user0,backwards,forwards,user1,user2,user3}*",
        IV_NONE,
        NAME_internal, "Current dabbrev search mode"),
    IV(NAME_dabbrevCandidates, "chain*", IV_NONE,
        NAME_internal, "Current dabbrev candidates"),
    SV(NAME_placeholder, "char_array*", IV_GET | IV_STORE, placeholderEditor,
        NAME_appearance, "Text shown while I hold none"),
    SV(NAME_focusBorder, "bool", IV_GET | IV_STORE, focusBorderEditor,
        NAME_appearance, "Look of a field: rounded, with a focus border"),
    IV(NAME_internalMark, "alien:int", IV_NONE,
        NAME_internal, "Additional mark for internal use"),
    IV(NAME_fragmentCache, "alien:FragmentCache", IV_NONE,
        NAME_cache, "Cache to compute fragment attributes"),
    IV(NAME_isearchCache, "alien:ISearchCache", IV_NONE,
        NAME_cache, "Keep track of highlighting search hits")
]

# PORT: editor.c send_editor
const send_editor = senddecl[
    SM(NAME_geometry, 4, T_geometry_editor, geometryEditor,
        DEFAULT, "Resize the image"),
    SM(NAME_initialise, 4, T_initialise_editor, initialiseEditor,
        DEFAULT, "Create from text_buffer, W, H and margin"),
    SM(NAME_requestGeometry, 4, T_geometry_editor, requestGeometryEditor,
        DEFAULT, "Map size to character units"),
    SM(NAME_unlink, 0, nothing, unlinkEditor,
        DEFAULT, "Unlink from buffer, margin, etc."),
    SM(NAME_lostTextBuffer, 0, nothing, lostTextBufferEditor,
        DEFAULT, "<-text_buffer is being freed"),
    SM(NAME_keyBinding, 2, T_keyBinding_editor, keyBindingEditor,
        NAME_accelerator, "Set a local key binding"),
    SM(NAME_fontsChanged, 0, nothing, fontsChangedEditor,
        NAME_appearance, "The font changed in place: recompute"),
    SM(NAME_font, 2, T_font_editor, fontEditor,
        NAME_appearance, "Set font and bold font"),
    SM(NAME_style, 2, T_style_editor, styleEditor,
        NAME_appearance, "Set style associated with name"),
    SM(NAME_styles, 1, "sheet", stylesEditor,
        NAME_appearance, "Associate new name --> style object map"),
    SM(NAME_tabStops, 1, "vector*", tabStopsEditor,
        NAME_appearance, "Set tab-stops (vector of pixels)"),
    SM(NAME_background, 1, "colour", backgroundEditor,
        NAME_appearance, "Background colour for the text"),
    SM(NAME_colour, 1, "colour", colourEditor,
        NAME_appearance, "Foreground colour for the text"),
    SM(NAME_wrap, 1, "{none,character,word}", wrapEditor,
        NAME_appearance, "Wrap mode for long lines"),
    SM(NAME_Size, 1, "pixels=size", SizeEditor,
        NAME_area, "Set size in pixels (trap window resize)"),
    SM(NAME_backwardChar, 1, "[int]", backwardCharEditor,
        NAME_caret, "Move characters backward"),
    SM(NAME_backwardParagraph, 1, "[int]", backwardParagraphEditor,
        NAME_caret, "Move paragraphs backward"),
    SM(NAME_backwardSentence, 1, "[int]", backwardSentenceEditor,
        NAME_caret, "Move sentences backward"),
    SM(NAME_backwardTerm, 1, "[int]", backwardTermEditor,
        NAME_caret, "Move Prolog terms backward"),
    SM(NAME_backwardWord, 1, "[int]", backwardWordEditor,
        NAME_caret, "Move words backward"),
    SM(NAME_beginningOfLine, 1, "[int]", beginningOfLineEditor,
        NAME_caret, "Move lines backward"),
    SM(NAME_caret, 1, "index=[int]", caretEditor,
        NAME_caret, "Put the caret at 0-based index"),
    SM(NAME_column, 1, "column=int", columnEditor,
        NAME_caret, "Move caret to column at current line"),
    SM(NAME_endOfLine, 1, "[int]", endOfLineEditor,
        NAME_caret, "Move lines forward"),
    SM(NAME_exchangePointAndMark, 0, nothing, exchangePointAndMarkEditor,
        NAME_caret, "Exchange caret with mark"),
    SM(NAME_forwardChar, 1, "[int]", forwardCharEditor,
        NAME_caret, "Move characters forward"),
    SM(NAME_forwardParagraph, 1, "[int]", forwardParagraphEditor,
        NAME_caret, "Move paragraphs forward"),
    SM(NAME_forwardSentence, 1, "[int]", forwardSentenceEditor,
        NAME_caret, "Move sentences forward"),
    SM(NAME_forwardTerm, 1, "[int]", forwardTermEditor,
        NAME_caret, "Move Prolog terms forward"),
    SM(NAME_forwardWord, 1, "[int]", forwardWordEditor,
        NAME_caret, "Move words forward"),
    SM(NAME_nextLine, 2, T_linesADintD_columnADintD_editor, nextLineEditor,
        NAME_caret, "Move lines downward; place caret at column"),
    SM(NAME_pointToBottomOfFile, 1, "[int]", pointToBottomOfFileEditor,
        NAME_caret, "Move to end of file"),
    SM(NAME_pointToBottomOfWindow, 1, "[int]", pointToBottomOfWindowEditor,
        NAME_caret, "Scroll caret to bottom of window"),
    SM(NAME_pointToMark, 0, nothing, pointToMarkEditor,
        NAME_caret, "Move to mark"),
    SM(NAME_pointToTopOfFile, 1, "[int]", pointToTopOfFileEditor,
        NAME_caret, "Move to start of file "),
    SM(NAME_pointToTopOfWindow, 1, "[int]", pointToTopOfWindowEditor,
        NAME_caret, "Move to 1st character of window"),
    SM(NAME_previousLine, 2, T_linesADintD_columnADintD_editor, previousLineEditor,
        NAME_caret, "Move lines upward; place caret at column"),
    SM(NAME_setMark, 1, "[int]", setMarkEditor,
        NAME_caret, "Set mark at point"),
    SM(NAME_capitalisePreviousWord, 1, "[int]", capitalisePreviousWordEditor,
        NAME_case, "Capitalise n word before caret"),
    SM(NAME_capitaliseRegion, 0, nothing, capitaliseRegionEditor,
        NAME_case, "Capitalise words in region"),
    SM(NAME_capitaliseWord, 1, "[int]", capitaliseWordEditor,
        NAME_case, "Capitalise n words from caret"),
    SM(NAME_downcasePreviousWord, 1, "[int]", downcasePreviousWordEditor,
        NAME_case, "Lower-case n words before caret"),
    SM(NAME_downcaseRegion, 0, nothing, downcaseRegionEditor,
        NAME_case, "Put region in lower case"),
    SM(NAME_downcaseWord, 1, "[int]", downcaseWordEditor,
        NAME_case, "Loser-case n words after caret"),
    SM(NAME_toggleCharCase, 0, nothing, toggleCharCaseEditor,
        NAME_case, "Toggle case of character before caret"),
    SM(NAME_upcasePreviousWord, 1, "[int]", upcasePreviousWordEditor,
        NAME_case, "Uppercase n words before caret"),
    SM(NAME_upcaseRegion, 0, nothing, upcaseRegionEditor,
        NAME_case, "Put region in uppercase"),
    SM(NAME_upcaseWord, 1, "[int]", upcaseWordEditor,
        NAME_case, "Uppercase n words after caret"),
    SM(NAME_dabbrevExpand, 0, nothing, dabbrevExpandEditor,
        NAME_complete, "Dynamically expand word"),
    SM(NAME_backwardDeleteChar, 1, "[int]", backwardDeleteCharEditor,
        NAME_delete, "Delete characters backward"),
    SM(NAME_backwardKillWord, 1, "[int]", backwardKillWordEditor,
        NAME_delete, "Kill words backward"),
    SM(NAME_clear, 0, nothing, clearEditor,
        NAME_delete, "Clear the contents"),
    SM(NAME_delete, 2, T_fromAint_toAint_editor, deleteEditor,
        NAME_delete, "Delete range [from, to)"),
    SM(NAME_deleteBlankLines, 0, nothing, deleteBlankLinesEditor,
        NAME_delete, "Delete blank lines around point"),
    SM(NAME_deleteChar, 1, "[int]", deleteCharEditor,
        NAME_delete, "Delete characters forward"),
    SM(NAME_copy, 0, nothing, copyEditor,
        NAME_selection, "Copy selection"),
    SM(NAME_cut, 0, nothing, cutEditor,
        NAME_selection, "Copy and delete selection"),
    SM(NAME_paste, 1, "which=[{primary,clipboard}]", pasteEditor,
        NAME_selection, "Paste the selection or clipboard value"),
    SM(NAME_cutOrDeleteChar, 1, "[int]", cutOrDeleteCharEditor,
        NAME_delete, "Cut selection or delete characters forward"),
    SM(NAME_cutOrBackwardDeleteChar, 1, "[int]", cutOrBackwardDeleteCharEditor,
        NAME_delete, "Cut selection or delete characters backward"),
    SM(NAME_deleteHorizontalSpace, 1, "[int]", deleteHorizontalSpaceEditor,
        NAME_delete, "Delete blanks around caret"),
    SM(NAME_deleteSelection, 0, nothing, deleteSelectionEditor,
        NAME_delete, "Delete the selection"),
    SM(NAME_grab, 2, T_fromAint_toAint_editor, grabEditor,
        NAME_delete, "Add text to the kill-buffer"),
    SM(NAME_kill, 2, T_fromAint_toAint_editor, killEditor,
        NAME_delete, "Delete text and add it to the kill-buffer"),
    SM(NAME_killLine, 1, "[int]", killLineEditor,
        NAME_delete, "Kill lines forward"),
    SM(NAME_killOrGrabRegion, 1, "[int]", killOrGrabRegionEditor,
        NAME_delete, "Kill or grab (with arg) region"),
    SM(NAME_killParagraph, 1, "[int]", killParagraphEditor,
        NAME_delete, "Kill paragraphs"),
    SM(NAME_killSentence, 1, "[int]", killSentenceEditor,
        NAME_delete, "Kill sentences forward"),
    SM(NAME_killTerm, 1, "[int]", killTermEditor,
        NAME_delete, "Kill Prolog terms"),
    SM(NAME_killWord, 1, "[int]", killWordEditor,
        NAME_delete, "Kill words forward"),
    SM(NAME_reference, 1, "point", referenceEditor,
        NAME_dialogItem, "Set reference as dialog_item"),
    SM(NAME_DabbrevExpand, 1, "event|event_id", DabbrevExpandEditor,
        NAME_editContinue, "Focus function"),
    SM(NAME_Isearch, 1, "event|event_id", IsearchEditor,
        NAME_editContinue, "Focus function"),
    SM(NAME_StartIsearch, 1, "event|event_id", StartIsearchEditor,
        NAME_editContinue, "Focus function"),
    SM(NAME_WantsKeyboardFocus, 0, nothing, succeedObject,
        NAME_event, "Test if ready to accept input (true)"),
    SM(NAME_cuaKeyAsPrefix, 1, "event|event_id", cuaKeyAsPrefixEditor,
        NAME_event, "Test whether to use as prefix or cut/copy command"),
    SM(NAME_event, 1, "event", eventEditor,
        NAME_event, "Handle a general event"),
    SM(NAME_hoverFragmentIcon, 2, T_hoverFragmentIcon_editor, hoverFragmentIconEditor,
        NAME_event, "User hovers fragment icon in margin"),
    SM(NAME_label, 1, "char_array", labelEditor,
        NAME_label, "Set the label; a markup is shown with its markup"),
    SM(NAME_load, 1, "file=source_sink", loadEditor,
        NAME_file, "Clear editor and load a file"),
    SM(NAME_save, 1, "file=[file]", saveEditor,
        NAME_file, "Save to current or given file"),
    SM(NAME_saveBuffer, 1, "always=[int]", saveBufferEditor,
        NAME_file, "Save to current <-file"),
    SM(NAME_fill, 5, T_fill_editor, fillEditor,
        NAME_fill, "Fill (from, to) using left- and rightmargin [justify]"),
    SM(NAME_fillParagraph, 1, "justify=[int]", fillParagraphEditor,
        NAME_fill, "Fill paragraph around point"),
    SM(NAME_fillRegion, 0, nothing, fillRegionEditor,
        NAME_fill, "Fill paragraphs in region"),
    SM(NAME_fillSelection, 0, nothing, fillRegionEditor,
        NAME_fill, "Compat: ->fill_region"),
    SM(NAME_justifyParagraph, 0, nothing, justifyParagraphEditor,
        NAME_fill, "Justify paragraph around point"),
    SM(NAME_justifyRegion, 0, nothing, justifyRegionEditor,
        NAME_fill, "Justify region"),
    SM(NAME_setFillColumn, 1, "[int]", setFillColumnEditor,
        NAME_fill, "Set fill column to argument"),
    SM(NAME_appendf, 2, T_formatAchar_array_argumentAany_XXX_editor, appendfEditor,
        NAME_format, "Formatted append (see `string ->format')"),
    SM(NAME_format, 2, T_formatAchar_array_argumentAany_XXX_editor, formatEditor,
        NAME_format, "Formatted insert (see `string ->format')"),
    SM(NAME_align, 2, T_align_editor, alignEditor,
        NAME_indentation, "Align here [caret] to indicated column"),
    SM(NAME_alignLine, 1, "column=[int]", alignLineEditor,
        NAME_indentation, "Align line to argument"),
    SM(NAME_alignRegion, 1, "column=[int]", alignRegionEditor,
        NAME_indentation, "Align region to argument"),
    SM(NAME_indentLine, 1, "[int]", indentLineEditor,
        NAME_indentation, "Indent line by <-indent_increment"),
    SM(NAME_indentRegion, 1, "[int]", indentRegionEditor,
        NAME_indentation, "Indent lines in region by <-indent_increment"),
    SM(NAME_indentSelection, 1, "[int]", indentRegionEditor,
        NAME_indentation, "Compat: ->indent_region"),
    SM(NAME_newlineAndIndent, 1, "[int]", newlineAndIndentEditor,
        NAME_indentation, "Start a newline and indent"),
    SM(NAME_undentLine, 1, "[int]", undentLineEditor,
        NAME_indentation, "Unindent line by <-indent_increment"),
    SM(NAME_undentRegion, 1, "[int]", undentRegionEditor,
        NAME_indentation, "Unindent lines in region by <-indent_increment"),
    SM(NAME_undentSelection, 1, "[int]", undentRegionEditor,
        NAME_indentation, "Compat: ->undent_region"),
    SM(NAME_append, 1, "text=char_array", appendEditor,
        NAME_insert, "Append text (left_margin, auto_newline)"),
    SM(NAME_insert, 1, "text=char_array", insertEditor,
        NAME_insert, "Insert text at caret (moves caret)"),
    SM(NAME_insertCutBuffer, 1, "[int]", insertCutBufferEditor,
        NAME_insert, "Insert value of X cut-buffer"),
    SM(NAME_insertQuoted, 2, T_timesADintD_characterADcharD_editor, insertQuotedEditor,
        NAME_insert, "Insert typed character n times (no fill)"),
    SM(NAME_insertSelf, 2, T_timesADintD_characterADcharD_editor, insertSelfEditor,
        NAME_insert, "Insert typed character n times"),
    SM(NAME_insertSelfFill, 2, T_timesADintD_characterADcharD_editor, insertSelfEditor,
        NAME_insert, "Insert char n times; adjust margins"),
    SM(NAME_autoFill, 2, T_autoFill_editor, autoFillEditor,
        NAME_insert, "Fill after ->insert_self_fill detected a long line"),
    SM(NAME_newline, 1, "[int]", newlineEditor,
        NAME_insert, "Insert newlines"),
    SM(NAME_openLine, 1, "[int]", openLineEditor,
        NAME_insert, "Insert newlines after caret"),
    SM(NAME_print, 1, "text=string", printEditor,
        NAME_insert, "Insert text at caret (auto_newline)"),
    SM(NAME_typed, 1, "event|event_id", typedEditor,
        NAME_insert, "Process a keystroke"),
    SM(NAME_showLabel, 1, "show=bool", showLabelEditor,
        NAME_appearance, "Show/unshow the label"),
    SM(NAME_yank, 1, "[int]", yankEditor,
        NAME_insert, "Yank current kill-buffer"),
    SM(NAME_justOneSpace, 0, nothing, justOneSpaceEditor,
        NAME_layout, "Replace blanks with a single space"),
    SM(NAME_deleteLine, 1, "line=int", deleteLineEditor,
        NAME_line, "Delete given line number"),
    SM(NAME_lineNumber, 1, "line=int", lineNumberEditor,
        NAME_line, "Move caret to start of line"),
    SM(NAME_replaceLine, 1, "text=char_array", replaceLineEditor,
        NAME_line, "Replace given line number by string"),
    SM(NAME_autoFillMode, 1, "[int]", autoFillModeEditor,
        NAME_mode, "Toggle auto_fill mode"),
    SM(NAME_switchCaseMode, 1, "[int]", switchCaseModeEditor,
        NAME_mode, "Toggle exact/either case search"),
    SM(NAME_ChangedFragmentList, 0, nothing, ChangedFragmentListEditor,
        NAME_repaint, "Notify change in text_buffers fragment list"),
    SM(NAME_ChangedRegion, 2, T_int_int_editor, ChangedRegionEditor,
        NAME_repaint, "Notify change (start, length)"),
    SM(NAME_InsertEditor, 2, T_int_int_editor, InsertEditor,
        NAME_repaint, "Notify insert (start, length)"),
    SM(NAME_compute, 0, nothing, computeEditor,
        NAME_repaint, "Recompute the editor"),
    SM(NAME_electricCaret, 2, T_electricCaret_editor, electricCaretEditor,
        NAME_report, "Temporary display caret at location"),
    SM(NAME_report, 3, T_report, reportEditor,
        NAME_report, "Report message (using <-error_message)"),
    SM(NAME_showCaretAt, 1, "index=[int]", showCaretAtEditor,
        NAME_report, "Display caret at indicated position"),
    SM(NAME_showCaret, 1, "show=bool", showCaretEditor,
        NAME_caret, "Show/hide the caret"),
    SM(NAME_showMatchingBracket, 1, "index=[int]", showMatchingBracketEditor,
        NAME_report, "->electric_caret on matching bracket"),
    SM(NAME_undefined, 0, nothing, undefinedEditor,
        NAME_report, "Warn binding is not defined"),
    SM(NAME_keyboardQuit, 0, nothing, keyboardQuitEditor,
        NAME_reset, "Cancel current operation"),
    SM(NAME_lineToTopOfWindow, 1, "[int]", lineToTopOfWindowEditor,
        NAME_scroll, "Scroll caret to top of window"),
    SM(NAME_normalise, 2, T_fromADintD_toADintD_editor, normaliseEditor,
        NAME_scroll, "Try to make range visible"),
    SM(NAME_recenter, 1, "[int]", recenterEditor,
        NAME_scroll, "Scroll caret to center of window"),
    SM(NAME_scrollDown, 1, "[int]", scrollDownEditor,
        NAME_scroll, "Scroll lines (1 screen) downward"),
    SM(NAME_scrollOneLineDown, 1, "[int]", scrollOneLineDownEditor,
        NAME_scroll, "Scroll lines (1 line) downward"),
    SM(NAME_scrollOneLineUp, 1, "[int]", scrollOneLineUpEditor,
        NAME_scroll, "Scroll lines (1 line) upward"),
    SM(NAME_scrollTo, 2, T_scrollTo_editor, scrollToEditor,
        NAME_scroll, "Set start of window to index"),
    SM(NAME_scrollUp, 1, "[int]", scrollUpEditor,
        NAME_scroll, "Scroll lines (1 screen) upward"),
    SM(NAME_scrollVertical, 3, T_scrollVertical_editor, scrollVerticalEditor,
        NAME_scroll, "Trap scroll_bar request"),
    SM(NAME_showScrollBar, 2, T_showScrollBar_editor, showScrollBarEditor,
        NAME_scroll, "Control visibility of the <-scroll_bar"),
    SM(NAME_bubbleScrollBar, 1, "scroll_bar", bubbleScrollBarEditor,
        NAME_scroll, "Update bubble of given scroll_bar object"),
    SM(NAME_findCutBuffer, 1, "[int]", findCutBufferEditor,
        NAME_search, "Find string in X-cut buffer"),
    SM(NAME_isearchBackward, 0, nothing, isearchBackwardEditor,
        NAME_search, "Start incremental search backward"),
    SM(NAME_focusNext, 0, nothing, focusNextEditor,
        NAME_focus, "Pass the keyboard focus to the next item"),
    SM(NAME_focusPrevious, 0, nothing, focusPreviousEditor,
        NAME_focus, "Pass the keyboard focus to the previous item"),
    SM(NAME_isearchForward, 0, nothing, isearchForwardEditor,
        NAME_search, "Start incremental search forward"),
    SM(NAME_internalMark, 1, "[int]", internalMarkEditor,
        NAME_caret, "Mark for program-use"),
    SM(NAME_selectLine, 2, T_selectLine_editor, selectLineEditor,
        NAME_selection, "Select given line number"),
    SM(NAME_selection, 3, T_selection_editor, selectionEditor,
        NAME_selection, "Make [from, to) the selection"),
    SM(NAME_mark, 2, T_mark_editor, markEditor,
        NAME_selection, "Set mark and region-status"),
    SM(NAME_markWholeBuffer, 0, nothing, markWholeBufferEditor,
        NAME_selection, "Set point at start and mark at end of buffer"),
    SM(NAME_selectionExtend, 1, "to=int", selectionExtendEditor,
        NAME_selection, "Extend the selection"),
    SM(NAME_selectionToCutBuffer, 1, "buffer=[0..9]", selectionToCutBufferEditor,
        NAME_selection, "Copy the selection to an X-cut buffer"),
    SM(NAME_sort, 2, T_fromADintD_toADintD_editor, sortEditor,
        NAME_sort, "Sort range [from, to) by line"),
    SM(NAME_gosmacsTranspose, 0, nothing, gosmacsTransposeEditor,
        NAME_transpose, "Transpose characters before caret"),
    SM(NAME_transposeChars, 0, nothing, transposeCharsEditor,
        NAME_transpose, "Transpose characters around caret"),
    SM(NAME_transposeLines, 0, nothing, transposeLinesEditor,
        NAME_transpose, "Transpose line with line above"),
    SM(NAME_transposeTerms, 0, nothing, transposeTermsEditor,
        NAME_transpose, "Transpose Prolog terms around point"),
    SM(NAME_transposeWord, 0, nothing, transposeWordEditor,
        NAME_transpose, "Transpose words around caret"),
    SM(NAME_undo, 0, nothing, undoEditor,
        NAME_undo, "Undo last interactive command"),
    SM(NAME_marginWidth, 1, "pixels=int", marginWidthEditor,
        NAME_visualisation, "Set width of annotation margin"),
    SM(NAME_cursorUp, 2, T_linesADintD_columnADintD_editor, cursorUpEditor,
        NAME_caret, "Handle cursor up-arrow"),
    SM(NAME_cursorDown, 2, T_linesADintD_columnADintD_editor, cursorDownEditor,
        NAME_caret, "Handle cursor down-arrow"),
    SM(NAME_cursorLeft, 1, "[int]", cursorLeftEditor,
        NAME_caret, "Handle cursor left-arrow"),
    SM(NAME_cursorRight, 1, "[int]", cursorRightEditor,
        NAME_caret, "Handle cursor right-arrow"),
    SM(NAME_cursorEnd, 1, "[int]", cursorEndEditor,
        NAME_caret, "Handle 'end'-key"),
    SM(NAME_cursorHome, 1, "[int]", cursorHomeEditor,
        NAME_caret, "Handle 'home'-key"),
    SM(NAME_cursorPageUp, 1, "[int]", cursorPageUpEditor,
        NAME_caret, "Handle 'page-up'-key"),
    SM(NAME_cursorPageDown, 1, "[int]", cursorPageDownEditor,
        NAME_caret, "Handle 'page-down'-key")
]

# Get Methods

# PORT: editor.c get_editor
const get_editor = getdecl[
    GM(NAME_contains, 0, "visual", nothing, getContainsEditor,
        DEFAULT, "Visuals contained (fails)"),
    GM(NAME_convert, 1, "editor", "view", getConvertEditor,
        DEFAULT, "The `view <-editor'"),
    GM(NAME_master, 0, "editor|view", nothing, getMasterEditor,
        DEFAULT, "Principal visual I'm part of (self or view)"),
    GM(NAME_keyBinding, 1, "action=name|code", "key=name|event_id",
        getKeyBindingEditor,
        NAME_accelerator, "Function for specified key"),
    GM(NAME_tabStops, 0, "vector*", nothing, getTabStopsEditor,
        NAME_appearance, "Vector with tab-stop positions in pixels (or @nil)"),
    GM(NAME_wrap, 0, "{none,character,word}", nothing, getWrapEditor,
        NAME_appearance, "Wrap mode for long lines"),
    GM(NAME_height, 0, "character=int", nothing, getHeightEditor,
        NAME_area, "Height in character units"),
    GM(NAME_size, 0, "characters=size", nothing, getSizeEditor,
        NAME_area, "Size in character units"),
    GM(NAME_width, 0, "characters=int", nothing, getWidthEditor,
        NAME_area, "Width in character units"),
    GM(NAME_column, 1, "column=0..", "index=[int]", getColumnEditor,
        NAME_caret, "Column point is at"),
    GM(NAME_visualColumn, 0, "column=0..", nothing, getVisualColumnEditor,
        NAME_caret, "Visual column of caret (0-based; CJK=2, combining=0)"),
    GM(NAME_upDownColumn, 0, "column=int", nothing, getUpDownColumnEditor,
        NAME_caret, "Saved X-infor for ->cursor_up/->cursor_down"),
    GM(NAME_indentation, 2, "column=int", T_indentation_editor, getIndentationEditor,
        NAME_indentation, "Column of first non-blank character"),
    GM(NAME_FetchFunction, 0, "alien:FetchFunction", nothing,
        getFetchFunctionEditor,
        NAME_internal, "Pointer to C-function to fetch char"),
    GM(NAME_MarginFunction, 0, "alien:MarginFunction", nothing,
        getMarginFunctionEditor,
        NAME_internal, "Pointer to C-function to fetch margins"),
    GM(NAME_RewindFunction, 0, "alien:RewindFunction", nothing,
        getRewindFunctionEditor,
        NAME_internal, "Pointer to C-function to rewind object"),
    GM(NAME_ScanFunction, 0, "alien:ScanFunction", nothing, getScanFunctionEditor,
        NAME_internal, "Pointer to C-function to scan for char-type"),
    GM(NAME_SeekFunction, 0, "alien:SeekFunction", nothing, getSeekFunctionEditor,
        NAME_internal, "Pointer to C-function to seek to position"),
    GM(NAME_lineNumber, 1, "line=int", "index=[int]", getLineNumberEditor,
        NAME_line, "Line number point is at"),
    GM(NAME_firstLine, 0, "line=string", nothing, getFirstLineEditor,
        NAME_read, "New string with text of first window line"),
    GM(NAME_line, 1, "line=string", "index=[int]", getLineEditor,
        NAME_read, "New string with text of current line"),
    GM(NAME_readLine, 0, "line=string", nothing, getReadLineEditor,
        NAME_read, "As <-line, moves caret to next"),
    GM(NAME_word, 1, "word=string", "index=[int]", getWordEditor,
        NAME_read, "New string with text of current word"),
    GM(NAME_first, 0, "line=int", nothing, getFirstEditor,
        NAME_scroll, "Line-number (1-based) of the first line on the window"),
    GM(NAME_label, 0, "char_array", nothing, getLabelEditor,
        NAME_label, "Current value of the label (name or markup)"),
    GM(NAME_length, 0, "int", nothing, getLengthEditor,
        NAME_scroll, "Length of contents (# characters)"),
    GM(NAME_linesVisible, 0, "point", nothing, getLinesVisibleEditor,
        NAME_scroll, "New point with first and last visible line"),
    GM(NAME_start, 1, "int", "[int]", getStartEditor,
        NAME_scroll, "Start of nth-1 visible line (for scroll_bar)"),
    GM(NAME_view, 0, "int", nothing, getViewEditor,
        NAME_scroll, "Length of view (for scroll_bar)"),
    GM(NAME_selected, 0, "string", nothing, getSelectedEditor,
        NAME_selection, "New string with contents of selection"),
    GM(NAME_selection, 0, "point", nothing, getSelectionEditor,
        NAME_selection, "New point with start and end of selection"),
    GM(NAME_selectionEnd, 0, "int", nothing, getSelectionEndEditor,
        NAME_selection, "Index for end of selection"),
    GM(NAME_selectionStart, 0, "int", nothing, getSelectionStartEditor,
        NAME_selection, "Index for start of selection"),
    GM(NAME_internalMark, 0, "int", nothing, getInternalMarkEditor,
        NAME_caret, "Mark for program use"),
    GM(NAME_showLabel, 0, "bool", nothing, getShowLabelEditor,
        NAME_appearance, "Bool indicating if label is visible"),
    GM(NAME_marginWidth, 0, "pixels=int", nothing, getMarginWidthEditor,
        NAME_visualisation, "Width of annotation margin"),
    GM(NAME_dabbrevCandidates, 2, "chain*", T_dabbrevCandidates_editor,
        getDabbrevCandidatesEditor, NAME_complete,
        "Get alternative dabbrev candidates")
]

# Resources

# PORT: editor.c rc_editor
const rc_editor = classvardecl[
    RC(NAME_background, "colour", "ui_window_background",
        "Colour/fill pattern of the background"),
    RC(NAME_caretModifier, "modifier", "",
        "Modify caret using this modifier"),
    RC(NAME_cursor, "cursor", "text",
        "Default cursor"),
    RC(NAME_exactCase, "bool", "@off",
        "Search/replace case"),
    RC(NAME_fillMode, "bool", "@off",
        "If @on, auto-fill"),
    RC(NAME_autoFillRegex, "regex*", "regex('[^\n]*\t *')",
        "If not @nil, skip this"),
    RC(NAME_font, "font", "tt",
        "Default font"),
    RC(NAME_labelFont, "font", "label",
        "Font used to display the label"),
    RC(NAME_indentIncrement, "int", "2",
        "Indent/undent amount"),
    RC(NAME_isearchStyle, "style*",
        "style(background := ui_isearch_background)",
        "Style for the hit of an incremental search (@nil: as the selection)"),
    RC(NAME_isearchOtherStyle, "style*",
        "style(background := ui_isearch_other_background)",
        "Style for its other matches on the page (@nil for none)"),
    RC(NAME_keyBinding, "string", "",
        "`Key = selector' binding list"),
    RC(NAME_accentColour, "colour", "ui_accent",
        "Colour of the box if the editor has the focus"),
    RC(NAME_borderColour, "colour", "ui_separator",
        "Colour of the box around the editor"),
    RC(NAME_pen, "0..", UXWIN("0", "1"),
        "Thickness of box around editor"),
    RC(NAME_placeholderOpacity, "0.0..1.0", "0.5",
        "How much of the text colour <-placeholder is written in"),
    RC(NAME_rightMargin, "int", "72",
        "Auto-fill margin width"),
    RC(NAME_selectModifier, "modifier", "s",
        "Modify selection using this modifier"),
    RC(NAME_selectionStyle, "[style]",
        "style(background := ui_text_selection_background)",
        "Style for <-selection"),
    RC(NAME_nfdStyle, "style*", "@nil",
        "Style for NFD grapheme clusters (default off)"),
    RC(NAME_insertDeletesSelection, "bool", "@on",
        "->insert_self and ->paste delete the selection"),
    RC(NAME_caretMovesOnSelect, "bool", "@on",
        "The caret is moved if a selection is made"),
    RC(NAME_autoCopy, "bool", UXWINMAC("@on", "@off", "@off"),
        "Automatically copy selected text to the clipboard"),
    RC(NAME_showOpenBracket, "bool", "@on",
        "Show open-bracket when inserting close-bracket"),
    RC(NAME_size, "size", "size(40,20)",
        "Default size in `characters x lines'"),
    RC(NAME_tabDistance, "int", "8",
        "Distance between tab stops (characters)")
]

# Class Declaration

# PORT: editor.c editor_termnames
const editor_termnames = [NAME_textBuffer, NAME_width, NAME_height, NAME_marginWidth]

# PORT: editor.c editor_decls
const editor_decls = ClassDecl(
    var_editor, send_editor, get_editor, rc_editor, 4, editor_termnames
)

# PORT: editor.c makeClassEditor
@pce function makeClassEditor(class::Class)::status
    declareClass(class, editor_decls)

    setCloneFunctionClass(class, SendFunc(cloneEditor))
    setLoadStoreFunctionClass(class, SendFunc(loadFdEditor), SendFunc(storeEditor))
    setRedrawFunctionClass(class, SendFunc(RedrawAreaEditor))
    delegateClass(class, NAME_textBuffer)
    delegateClass(class, NAME_margin)

    return SUCCEED
end

# ── KILLING ─────────────────────────────────────────────────────────────────────────────────────────────

# PORT: editor.c TextKillRing
function TextKillRing()::PceVector
    if S_editor.TextKillRing === nothing
        ring = PceVector(globalObject(NAME_textKillRing, GD.ClassVector))      # @text_kill_ring
        S_editor.TextKillRing = ring
        fillVector(ring, NIL, ZERO, toInt(9))
    end

    return S_editor.TextKillRing::PceVector
end

# PORT: editor.c appendKill
@pce function appendKill(ca::CharArray)::status
    ring = TextKillRing()
    old = getElementVector(ring, ZERO)

    if isNil(old)
        elementVector(ring, ZERO, ca)
    else
        elementVector(ring, ZERO, getAppendCharArray(old, ca))
    end

    return SUCCEED
end

# PORT: editor.c prependKill
@pce function prependKill(ca::CharArray)::status
    ring = TextKillRing()
    old = getElementVector(ring, ZERO)

    if isNil(old)
        elementVector(ring, ZERO, ca)
    else
        elementVector(ring, ZERO, getAppendCharArray(ca, old))
    end

    return SUCCEED
end

# PORT: editor.c newKill
@pce function newKill(ca::CharArray)::status
    ring = TextKillRing()

    shiftVector(ring, ONE)
    elementVector(ring, ZERO, ca)

    return SUCCEED
end

# PORT: editor.c killRegister
"C asks for element 0 whatever `which` is."
@pce function killRegister(which::PceInt)::Union{Nothing, CharArray}
    isDefault(which) && (which = ZERO)

    ca = getElementVector(TextKillRing(), ZERO)
    ca !== nothing && notNil(ca) && return CharArray(ca)

    return nothing
end
