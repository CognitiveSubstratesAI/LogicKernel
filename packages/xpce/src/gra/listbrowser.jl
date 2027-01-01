# UPSTREAM: swipl-devel packages/xpce/src/gra/listbrowser.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"""
The changing statics of listbrowser.c: the `current_…` variables of the fetch functions and
`g` of selectBrowserGesture().  The runs are a vector of `markup_run`, a struct of
sdl/sdldraw.h, which loads after this file.
"""
mutable struct listbrowser_state
    current_dict::Union{Nothing, PceDict}         # Currently displayed dict
    current_cell::Union{Nothing, Cell}            # Cell of this item
    current_item::Int                             # Index of current name
    current_index::Int                            # Current location
    current_name::Union{Nothing, PceString}       # Working on this name
    current_search::Int                           # search feedback
    current_atts::UInt8                           # Attributes for it
    current_font::Union{Nothing, FontObj}         # Current font
    current_colour::Union{Nothing, Colour}        # Current colour
    current_background::PceAny                    # Current background
    current_underline::PceAny                     # Current underline
    current_image::Union{Nothing, Image}          # Image to flag line
    current_icon_gap::Int                         # Space after the image
    current_selected::Union{Nothing, Style}       # Selected: its style or @default
    current_text::Union{Nothing, StringObj}       # Text of a markup label
    current_runs::Union{Nothing, Vector}          # Runs of a markup label
    current_run_count::Int                        # Number of runs
    g::PceAny
end
const S_listbrowser = listbrowser_state(
    nothing, nothing, 0, 0, nothing, 0, 0x00, nothing, nothing, nothing, nothing, nothing,
    0, nothing, nothing, nothing, 0, nothing
)

# PORT: listbrowser.c swap as swap_listbrowser
macro swap_listbrowser(x, y)
    return esc(:(($x, $y) = ($y, $x)))
end

# ── create ─────────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c initialiseListBrowser
@pce function initialiseListBrowser(
    lb::ListBrowser, dict::PceDict, w::PceInt, h::PceInt
)::status
    isDefault(dict) && (dict = PceDict(newObject(GD.ClassDict)))

    notNil(dict.browser) &&
        return errorPce(lb, NAME_alreadyShown, dict, dict.browser)

    @assign lb size newObject(GD.ClassSize)
    copySize(lb.size, getClassVariableValueObject(lb, NAME_size))
    notDefault(w) && @assign lb.size w w
    notDefault(h) && @assign lb.size h h

    initialiseDevice(lb)

    @assign lb pen getClassVariableValueObject(lb, NAME_pen)
    @assign lb dict dict
    @assign dict browser lb
    @assign lb status NAME_inactive
    @assign lb key_binding newObject(GD.ClassKeyBinding, NIL, NAME_listBrowser)
    @assign lb select_message NIL
    @assign lb open_message NIL
    @assign lb cancel_message NIL
    @assign lb multiple_selection OFF
    @assign lb selection NIL
    lb.selection_depth = 0
    lb.selection_dirty = 0
    lb.selection_before = NIL
    @assign lb start ZERO
    @assign lb search_string NIL
    @assign lb search_origin ZERO
    @assign lb search_hit toInt(-1)
    @assign lb label_text NIL
    @assign lb styles newObject(GD.ClassSheet)
    @assign lb drop_unrenderable OFF
    @assign lb focus_border ON
    @assign lb icon_gap getClassVariableValueObject(lb, NAME_iconGap)
    @assign lb selection_style getClassVariableValueObject(lb, NAME_selectionStyle)

    lb.start_cell = NILCell

    @assign lb font getClassVariableValueObject(lb, NAME_font)
    fw = valInt(getAvgCharWidthFont(lb.font))
    fh = valInt(getHeightFont(lb.font))
    iw = valInt(lb.size.w) * fw + 2 * TXT_X_MARGIN
    ih = valInt(lb.size.h) * fh + 2 * TXT_Y_MARGIN

    @assign lb text_image newObject(GD.ClassTextImage, lb, toInt(iw), toInt(ih))
    @assign lb.text_image wrap NAME_none
    @assign lb scroll_bar newObject(GD.ClassScrollBar, lb, NAME_vertical)

    sendPCE(lb.text_image, NAME_cursor, getClassVariableValueObject(lb, NAME_cursor))
    sendPCE(lb.text_image, NAME_set, lb.scroll_bar.area.w, ZERO, DEFAULT, toInt(ih))
    displayDevice(lb, lb.scroll_bar, DEFAULT)
    displayDevice(lb, lb.text_image, DEFAULT)
    notNil(lb.scroll_bar) && (iw += valInt(getMarginScrollBar(lb.scroll_bar)))

    doSetGraphical(lb, DEFAULT, DEFAULT, toInt(iw), toInt(ih))

    return SUCCEED
end

# PORT: listbrowser.c unlinkListBrowser
@pce function unlinkListBrowser(lb::ListBrowser)::status
    if notNil(lb.dict)
        @assign lb.dict browser NIL
        @assign lb dict NIL
    end

    return unlinkDevice(lb)
end

# PORT: listbrowser.c lbReceiver
@pce function lbReceiver(lb::ListBrowser)::PceAny
    instanceOfObject(lb.device, GD.ClassBrowser) && return lb.device

    return lb
end

# ── redraw ─────────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c RedrawAreaListBrowser
@pce function RedrawAreaListBrowser(lb::ListBrowser, a::Area)::status
    obg = r_background(getClassVariableValueObject(lb, NAME_background))

    RedrawAreaDevice(lb, a)
    if lb.pen != ZERO
        x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)
        th = valInt(lb.text_image.area.y)

        initialiseDeviceGraphical(lb, x, y, w, h)
        y[] += th
        h[] -= th

        if h[] > 0
            field = lb.focus_border == ON
            focus = field && hasInputFocusGraphical(lb)
            old = r_colour(
                getClassVariableValueObject(
                    lb, focus ? NAME_accentColour : NAME_borderColour
                )
            )

            r_thickness(valInt(lb.pen) + (focus ? 1 : 0))
            r_dash(NAME_none)
            r_rounded_frame(x[], y[], w[], h[], field ? FIELD_RADIUS : 0, obg)
            r_thickness(1)
            r_colour(old)
        end
    end

    r_background(obg)

    return SUCCEED
end

# ── load/save ──────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c storeListBrowser
@pce function storeListBrowser(lb::ListBrowser, file::FileObj)::status
    return storeSlotsObject(lb, file)
end

# PORT: listbrowser.c loadListBrowser
@pce function loadListBrowser(lb::ListBrowser, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(lb, fd, def)

    if !isBoolean(lb.focus_border)     # saved before it existed
        @assign lb focus_border ON
    end
    if !isInteger(lb.icon_gap)
        @assign lb icon_gap getClassVariableValueObject(lb, NAME_iconGap)
    end

    isNil(lb.status) && @assign lb status NAME_inactive

    lb.start_cell = NILCell

    return SUCCEED
end

# ── label ──────────────────────────────────────────────────────────────────────────────

# The label is displayed by a markup_text, see labelMarkup().

# PORT: listbrowser.c labelListBrowser
@pce function labelListBrowser(lb::ListBrowser, lbl::CharArray)::status
    markup = labelMarkup(lbl)

    @TRY markup !== nothing
    showLabelListBrowser(lb, ON)
    @TRY sendPCE(lb.label_text, NAME_markup, markup)
    geometryListBrowser(lb, DEFAULT, DEFAULT, DEFAULT, DEFAULT)

    return SUCCEED
end

# PORT: listbrowser.c getLabelListBrowser
@pce function getLabelListBrowser(lb::ListBrowser)::Union{Nothing, CharArray}
    if notNil(lb.label_text)
        markup = lb.label_text.markup

        instanceOfObject(markup, GD.ClassMarkup) && return markup
        text = getPCE(lb.label_text, NAME_text)
        text !== nothing && return getValueCharArray(text)
    end

    return nothing
end

# PORT: listbrowser.c showLabelListBrowser
@pce function showLabelListBrowser(lb::ListBrowser, val::BoolObj)::status
    if isNil(lb.label_text)
        if val == ON
            @assign lb label_text newObject(
                GD.ClassMarkupText,
                labelMarkup(GetLabelNameName(lb.name)),
                lb.area.w,
                getClassVariableValueObject(lb, NAME_labelFont)
            )
            sendPCE(lb.label_text, NAME_ellipsize, NAME_end)
            displayDevice(lb, lb.label_text, DEFAULT)
            return geometryListBrowser(
                lb, DEFAULT, DEFAULT,
                add(lb.text_image.area.x, lb.text_image.area.w),
                lb.text_image.area.h
            )
        else
            return SUCCEED
        end
    end

    if lb.label_text.displayed != val
        DisplayedGraphical(lb.label_text, val)
        return geometryListBrowser(lb, DEFAULT, DEFAULT, DEFAULT, DEFAULT)
    end

    return SUCCEED
end

# PORT: listbrowser.c getShowLabelListBrowser
@pce function getShowLabelListBrowser(lb::ListBrowser)::BoolObj
    notNil(lb.label_text) && return lb.label_text.displayed

    return OFF
end

# ── typing ─────────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c statusListBrowser
@pce function statusListBrowser(lb::ListBrowser, stat::Name)::status
    if lb.status != stat
        @assign lb status stat
        ws_enable_text_input(lb, stat == NAME_active ? ON : OFF)

        # avoid unnecessary flickering (hack)
        z = getClassVariableValueObject(lb.text_image, NAME_elevation)
        if !(z !== nothing && notNil(z))
            penGraphical(lb.text_image, stat == NAME_active ? add(lb.pen, ONE) : lb.pen)
        end
    end

    return SUCCEED
end

# PORT: listbrowser.c nextListBrowser
@pce function nextListBrowser(lb::ListBrowser)::status
    return sendPCE(lb.device, NAME_advance, lb)
end

# PORT: listbrowser.c previousListBrowser
@pce function previousListBrowser(lb::ListBrowser)::status
    return sendPCE(lb.device, NAME_advance, lb, DEFAULT, NAME_backwards)
end

# PORT: listbrowser.c extendPrefixOrNextListBrowser
@pce function extendPrefixOrNextListBrowser(lb::ListBrowser)::status
    if notNil(lb.search_string)
        ext = lb.search_string

        extendPrefixListBrowser(lb)
        lb.search_string != ext && return SUCCEED
    end

    return nextListBrowser(lb)
end

# The text image covers the list, so its cursor is the one shown.
# Keep our own as well: it is shown while we have the focus.

# PORT: listbrowser.c cursorListBrowser
@pce function cursorListBrowser(lb::ListBrowser, cursor::CursorObj)::status
    sendPCE(lb.text_image, NAME_cursor, cursor)
    @assign lb cursor cursor
    sw = getWindowGraphical(lb)
    sw !== nothing && updateCursorWindow(sw)

    return SUCCEED
end

# PORT: listbrowser.c WantsKeyboardFocusListBrowser
@pce function WantsKeyboardFocusListBrowser(lb::ListBrowser)::status
    notNil(lb.dict) && getSizeChain(lb.dict.members) != ZERO && return SUCCEED

    return FAIL
end

# ── scrollbar ──────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c getViewListBrowser
@pce function getViewListBrowser(lb::ListBrowser)::PceInt
    return divPCE(getViewTextImage(lb.text_image), toInt(BROWSER_LINE_WIDTH))
end

# PORT: listbrowser.c getLengthListBrowser
@pce function getLengthListBrowser(lb::ListBrowser)::PceInt
    return notNil(lb.dict) ? lb.dict.members.size : ZERO
end

# ── geometry ───────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c geometryListBrowser
@pce function geometryListBrowser(
    lb::ListBrowser, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    pen = valInt(lb.pen)

    (isDefault(w) || isDefault(h)) && computeBoundingBoxDevice(lb)

    isDefault(x) && (x = lb.area.x)
    isDefault(y) && (y = lb.area.y)
    isDefault(w) && (w = lb.area.w)
    isDefault(h) && (h = lb.area.h)

    valInt(w) < 50 && (w = toInt(50))
    valInt(h) < 20 && (h = toInt(20))

    sw = isNil(lb.scroll_bar) ? 0 : valInt(getMarginScrollBar(lb.scroll_bar))
    iw = valInt(w) - abs(sw)

    fw = valInt(getAvgCharWidthFont(lb.font))
    fh = valInt(getHeightFont(lb.font))

    @assign lb.size w toInt(div(iw - 2 * TXT_X_MARGIN, fw))
    @assign lb.size h toInt(div(valInt(h) - 2 * TXT_Y_MARGIN, fh))

    ix = sw < 0 ? -sw : 0
    if getShowLabelListBrowser(lb) == ON
        sendPCE(lb.label_text, NAME_set, ZERO, ZERO, w)
        ComputeGraphical(lb.label_text)
        iy = valInt(lb.label_text.area.h) - pen
    else
        iy = 0
    end
    ih = valInt(h) - iy

    sendPCE(lb.text_image, NAME_set, toInt(ix), toInt(iy), toInt(iw), toInt(ih))
    notNil(lb.scroll_bar) && placeScrollBar(lb.scroll_bar, lb.text_image)

    return geometryDevice(lb, x, y, DEFAULT, DEFAULT)
end

# PORT: listbrowser.c SizeListBrowser
@pce function SizeListBrowser(lb::ListBrowser, size::Size)::status
    return doSetGraphical(lb, DEFAULT, DEFAULT, size.w, size.h)
end

# PORT: listbrowser.c requestGeometryListBrowser
@pce function requestGeometryListBrowser(
    lb::ListBrowser, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(w)
        w = mul(w, getAvgCharWidthFont(lb.font))
        notNil(lb.scroll_bar) && (w = add(w, getMarginScrollBar(lb.scroll_bar)))
        w = add(w, toInt(2 * TXT_X_MARGIN))
    end

    if notDefault(h)
        h = mul(h, getHeightFont(lb.font))
        h = add(h, toInt(2 * TXT_Y_MARGIN))
    end

    receiver = lbReceiver(lb)
    if instanceOfObject(receiver, GD.ClassWindow)
        v = PceWindow(receiver)
        b = (valInt(v.tile.border) + valInt(v.pen)) * 2

        notDefault(w) && (w = add(w, toInt(b)))
        notDefault(h) && (h = add(h, toInt(b)))

        requestGeometryWindow(v, x, y, w, h)
    else
        requestGeometryGraphical(lb, x, y, w, h)
    end

    return SUCCEED
end

# PORT: listbrowser.c getSizeListBrowser
@pce function getSizeListBrowser(lb::ListBrowser)::Size
    return lb.size
end

# PORT: listbrowser.c getWidthListBrowser
@pce function getWidthListBrowser(lb::ListBrowser)::PceInt
    return lb.size.w
end

# PORT: listbrowser.c getHeightListBrowser
@pce function getHeightListBrowser(lb::ListBrowser)::PceInt
    return lb.size.h
end

# ── fetch ──────────────────────────────────────────────────────────────────────────────

# <-drop_unrenderable: an item whose style has a font that does not provide all characters
# of the label, e.g., the name of a symbol font or a font for another script in its own
# font, is dropped.  We find out when it is displayed, so fonts are only loaded for the
# items that are seen.  We cannot delete it while the text is being laid out, so we collect
# it and delete it from a timer.

# PORT: listbrowser.c font_shows_label
@pce function font_shows_label(f::FontObj, s::PceString)::Bool
    for i in 0:(s.s_size - 1)
        sendPCE(f, NAME_member, toInt(str_fetch(s, i)), OFF) || return false
    end

    return true
end

# PORT: listbrowser.c drop_item_later
@pce function drop_item_later(lb::ListBrowser, di::DictItem)::Nothing
    pending = getAttributeObject(lb, NAME_unrenderable)

    if pending === nothing
        pending = newObject(GD.ClassChain)
        attributeObject(lb, NAME_unrenderable, pending)
    end
    if !memberChain(pending, di)
        appendChain(pending, di)
        if Chain(pending).size == ONE
            t = newObject(
                GD.ClassTimer, toNum(0.0),
                newObject(GD.ClassMessage, lb, NAME_dropUnrenderableItems)
            )
            startTimer(t, NAME_once, DEFAULT)
        end
    end
end

# PORT: listbrowser.c dropUnrenderableItemsListBrowser
@pce function dropUnrenderableItemsListBrowser(lb::ListBrowser)::status
    pending = getAttributeObject(lb, NAME_unrenderable)

    if pending !== nothing
        while (v = getDeleteHeadChain(pending)) !== nothing
            di = DictItem(v)
            !isFreedObj(di) && di.dict == lb.dict && deleteDict(lb.dict, di)
        end
    end

    return SUCCEED
end

# A label that is a markup is shown as its text, where the runs that Pango finds for the
# markup change the font, colours and underline of the item's style.  The selection and
# search feedback are on top of that.  See ws_markup_runs().

# PORT: listbrowser.c clear_current_markup
@pce function clear_current_markup()::Nothing
    S = S_listbrowser
    if S.current_text !== nothing
        doneObject(S.current_text)
        S.current_text = nothing
    end
    S.current_runs = nothing
    S.current_run_count = 0
end

# PORT: listbrowser.c compute_current
@pce function compute_current(lb::ListBrowser)::Nothing
    S = S_listbrowser
    clear_current_markup()

    if notNil(S.current_cell)
        di = DictItem(S.current_cell.value)
        label = getLabelDictItem(di)
        style = nothing

        @pceassert valInt(di.index) == S.current_item
        S.current_name = label !== nothing ? label.data : nothing

        notDefault(di.style) && (style = getValueSheet(lb.styles, di.style))
        if style !== nothing
            style = Style(style)
            S.current_font = style.font
            S.current_colour = style.colour
            S.current_background = style.background
            S.current_underline = style.underline
            S.current_atts = style.attributes % UInt8
            S.current_image = style.icon

            if isDefault(S.current_font)
                S.current_font = lb.font
            elseif lb.drop_unrenderable == ON && S.current_name !== nothing &&
                !font_shows_label(S.current_font, S.current_name)
                S.current_font = lb.font
                drop_item_later(lb, di)
            end
        else
            S.current_font = lb.font
            S.current_colour = DEFAULT
            S.current_background = DEFAULT
            S.current_underline = DEFAULT
            S.current_atts = 0x00
            S.current_image = NIL
        end

        if label !== nothing && instanceOfObject(label, GD.ClassMarkup)
            text = Ref{Union{Nothing, StringObj}}(S.current_text)
            runs = Ref{Union{Nothing, Vector{markup_run}}}(nothing)
            count = Ref(S.current_run_count)
            shown = ws_markup_runs(label, S.current_font, text, runs, count)
            S.current_text = text[]
            S.current_runs = runs[]
            S.current_run_count = count[]
            shown && (S.current_name = S.current_text.data)
        end

        S.current_selected = selectedListBrowser(lb, di) ? lb.selection_style : nothing

        if di.index == lb.search_hit
            S.current_search = lb.search_string.data.s_size
        else
            S.current_search = 0
        end
    else
        S.current_name = nothing       # past the end
        S.current_atts = 0x00
        S.current_font = lb.font
        S.current_colour = DEFAULT
        S.current_background = DEFAULT
        S.current_underline = DEFAULT
        S.current_image = NIL
        S.current_selected = nothing
        S.current_search = 0
    end
end

# PORT: listbrowser.c apply_markup_run
"Apply the run of the markup label at character `i`."
@pce function apply_markup_run(tc::text_char, i::Int)::Nothing
    S = S_listbrowser
    for r in 1:(S.current_run_count)
        run = (S.current_runs::Vector{markup_run})[r]

        i < run.start && break
        if i < run.var"end"
            tc.font = run.font
            notDefault(run.colour) && (tc.colour = run.colour)
            notDefault(run.background) && (tc.background = run.background)
            notDefault(run.underline) && (tc.underline = run.underline)
            break
        end
    end
end

# PORT: listbrowser.c apply_style
@pce function apply_style(tc::text_char, s::Style)::Nothing
    tc.attributes |= s.attributes % UInt8
    notDefault(s.font) && (tc.font = s.font)
    notDefault(s.colour) && (tc.colour = s.colour)
    notDefault(s.background) && (tc.background = s.background)
    notDefault(s.underline) && (tc.underline = s.underline)
end

# PORT: listbrowser.c find_cell_dict
@pce function find_cell_dict(dict::PceDict, item::PceInt)::Cell
    if notNil(dict)
        @for_cell c dict.members begin
            DictItem(c.value).index == item && return c
        end
    end

    return NILCell
end

# PORT: listbrowser.c seek_list_browser
@pce function seek_list_browser(obj::PceAny, index::Int)::Nothing
    S = S_listbrowser
    lb = ListBrowser(obj)
    item = div(index, BROWSER_LINE_WIDTH)
    d = lb.dict

    isNil(d) && return nothing

    if item != S.current_item || d != S.current_dict
        if item < S.current_item || d != S.current_dict
            S.current_cell = find_cell_dict(lb.dict, toInt(item))
            @pceassert S.current_cell !== nothing
            S.current_dict = d
        else
            while item > S.current_item && notNil(S.current_cell)
                S.current_cell = S.current_cell.next
                S.current_item += 1
            end
            @pceassert S.current_cell !== nothing
        end

        S.current_item = item

        compute_current(lb)
    end

    S.current_index = index
end

# PORT: listbrowser.c scan_list_browser
@pce function scan_list_browser(
    obj::PceAny, from::Int, dir::Int, how::Int, category::Int, eof::Ref{Int}
)::Int
    lb = ListBrowser(obj)
    item = div(from, BROWSER_LINE_WIDTH)

    @pceassert dir > 0 && how == TEXT_SCAN_FOR && category == EL

    eof[] = Int(isNil(lb.dict) || item + 1 >= valInt(lb.dict.members.size))

    return (item + 1) * BROWSER_LINE_WIDTH - 1
end

# PORT: listbrowser.c fetch_list_browser
@pce function fetch_list_browser(obj::PceAny, tc::text_char)::Int
    S = S_listbrowser
    lb = ListBrowser(obj)
    index = S.current_index
    pos = rem(S.current_index, BROWSER_LINE_WIDTH)
    S.current_index += 1

    if S.current_name !== nothing
        len = S.current_name.s_size

        if pos <= len
            if pos == 0
                if notNil(S.current_image)
                    tc.value = S.current_image
                    tc.type = CHAR_IMAGE
                    tc.gap = S.current_icon_gap
                else
                    tc.value = GD.NULL_IMAGE
                    tc.type = CHAR_IMAGE
                end
            else
                tc.value = Int(str_fetch(S.current_name, pos - 1))
                tc.type = CHAR_ASCII
            end
        else                           # if ( pos == len+1 )
            tc.value = Int('\n')
            tc.type = CHAR_ASCII
            S.current_index = (div(index, BROWSER_LINE_WIDTH) + 1) * BROWSER_LINE_WIDTH
        end
    else
        tc.value = EOB
        tc.type = CHAR_ASCII
    end

    tc.font = S.current_font
    tc.attributes = S.current_atts
    tc.colour = S.current_colour
    tc.background = S.current_background
    tc.underline = S.current_underline
    tc.index = index

    S.current_run_count > 0 && pos > 0 && apply_markup_run(tc, pos - 1)

    if S.current_selected !== nothing
        if isDefault(S.current_selected)
            tc.attributes ⊻= TXT_HIGHLIGHTED
        else
            apply_style(tc, S.current_selected)
        end
    end

    if pos > 0 && pos <= S.current_search
        s = getClassVariableValueObject(lb, NAME_isearchStyle)

        if s !== nothing && notDefault(s)
            apply_style(tc, s)
        else
            tc.attributes ⊻= TXT_HIGHLIGHTED
        end
    end

    return S.current_index
end

# PORT: listbrowser.c rewind_list_browser
@pce function rewind_list_browser(obj::PceAny)::Nothing
    S = S_listbrowser
    lb = ListBrowser(obj)

    @assign lb start normalise_index_listbrowser(lb, lb.start)

    if isNil(lb.start_cell) ||
        !isProperObject(lb.start_cell.value) ||
        DictItem(lb.start_cell.value).index != lb.start
        lb.start_cell = find_cell_dict(lb.dict, lb.start)
    end

    S.current_cell = lb.start_cell
    S.current_item = valInt(lb.start)
    S.current_dict = lb.dict
    compute_current(lb)

    gap = getPCE(lb, NAME_iconGap)
    S.current_icon_gap = gap !== nothing && isInteger(gap) ? valInt(gap) : 0
end

# PORT: listbrowser.c getSeekFunctionListBrowser
@pce function getSeekFunctionListBrowser(lb::ListBrowser)::SeekFunction
    @DEBUG NAME_SeekFunction Cprintf(
        "seek_list_browser = 0x%p\n", objectid(seek_list_browser)
    )
    return SeekFunction(seek_list_browser)
end

# PORT: listbrowser.c getScanFunctionListBrowser
@pce function getScanFunctionListBrowser(lb::ListBrowser)::ScanFunction
    return ScanFunction(scan_list_browser)
end

# PORT: listbrowser.c getFetchFunctionListBrowser
@pce function getFetchFunctionListBrowser(lb::ListBrowser)::FetchFunction
    return FetchFunction(fetch_list_browser)
end

# PORT: listbrowser.c getMarginFunctionListBrowser
@pce function getMarginFunctionListBrowser(
    lb::ListBrowser
)::Union{Nothing, MarginFunction}
    return nothing
end

# PORT: listbrowser.c getRewindFunctionListBrowser
@pce function getRewindFunctionListBrowser(lb::ListBrowser)::RewindFunction
    return RewindFunction(rewind_list_browser)
end

# ── redraw ─────────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c computeListBrowser
@pce function computeListBrowser(lb::ListBrowser)::status
    if notNil(lb.request_compute)
        computeTextImage(lb.text_image)
        requestComputeGraphical(lb.scroll_bar, DEFAULT)    # TBD: where to put?
        return computeDevice(lb)
    end

    return SUCCEED
end

# PORT: listbrowser.c normalise_index as normalise_index_listbrowser
@pce function normalise_index_listbrowser(lb::ListBrowser, index::PceInt)::PceInt
    size = notNil(lb.dict) ? lb.dict.members.size : ZERO

    valInt(index) >= valInt(size) && (index = sub(size, ONE))

    valInt(index) < 0 && return ZERO

    return index
end

# ── searching ──────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c getExtendPrefixDict
@pce function getExtendPrefixDict(
    dict::PceDict, pref::CharArray, ign_case::BoolObj
)::Union{Nothing, StringObj}
    common = LocalString(pref.data.s_iswide, LINESIZE)
    hit = 0

    common.s_size = 0

    @for_cell c dict.members begin
        label = getTextLabelDictItem(c.value)

        if label !== nothing
            name = label.data
            if name.s_size > LINESIZE || name.s_iswide != common.s_iswide    # TBD
            # C: continue
            elseif ign_case == OFF
                if str_prefix(name, pref.data)
                    if hit == 0
                        str_cpy(common, name)
                    else
                        common.s_size = str_common_length(common, name)
                    end
                    hit += 1
                end
            else
                if str_icase_prefix(name, pref.data)
                    if hit == 0
                        str_cpy(common, name)
                        str_downcase(common, 0, common.s_size)
                    else
                        common.s_size = str_icase_common_length(common, name)
                    end
                    hit += 1
                end
            end
        end
    end

    return StringToString(common)
end

# PORT: listbrowser.c extendPrefixListBrowser
@pce function extendPrefixListBrowser(lb::ListBrowser)::status
    if notNil(lb.dict)
        ext = getExtendPrefixDict(
            lb.dict,
            isNil(lb.search_string) ? CtoName("") : lb.search_string,
            getClassVariableValueObject(lb, NAME_searchIgnoreCase)
        )

        @assign lb search_string ext
        executeSearchListBrowser(lb)
    end

    return SUCCEED
end

# PORT: listbrowser.c extendToCurrentListBrowser
@pce function extendToCurrentListBrowser(lb::ListBrowser)::status
    if notNil(lb.search_string)
        if notNil(lb.dict) &&
            (di = getFindIndexDict(lb.dict, lb.search_hit)) !== nothing
            @assign lb search_string newObject(
                GD.ClassString, GD.name_procent_s, getTextLabelDictItem(di)
            )
            return executeSearchListBrowser(lb)
        end
    end

    return FAIL
end

# PORT: listbrowser.c cancelSearchListBrowser
@pce function cancelSearchListBrowser(lb::ListBrowser)::status
    @assign lb caret NIL
    @assign lb search_string NIL
    @assign lb search_origin ZERO
    if valInt(lb.search_hit) >= 0
        if notNil(lb.dict) &&
            (di = getFindIndexDict(lb.dict, lb.search_hit)) !== nothing
            ChangeItemListBrowser(lb, di)
        end
        @assign lb search_hit toInt(-1)
    end

    return SUCCEED
end

# PORT: listbrowser.c executeSearchListBrowser
@pce function executeSearchListBrowser(lb::ListBrowser)::status
    isNil(lb.dict) && return FAIL
    di = getFindPrefixDict(
        lb.dict, lb.search_string, lb.search_origin,
        getClassVariableValueObject(lb, NAME_searchIgnoreCase)
    )
    di === nothing && return FAIL

    if valInt(lb.search_hit) >= 0
        old = getFindIndexDict(lb.dict, lb.search_hit)

        old !== nothing && ChangeItemListBrowser(lb, old)
    end
    @assign lb search_hit di.index
    normaliseListBrowser(lb, di)
    return ChangeItemListBrowser(lb, di)
end

# PORT: listbrowser.c repeatSearchListBrowser
@pce function repeatSearchListBrowser(
    lb::ListBrowser, chr::PceInt, ev::EventObj
)::status
    if notNil(lb.search_string)
        oldorg = lb.search_origin

        @assign lb search_origin add(lb.search_hit, ONE)
        if !executeSearchListBrowser(lb)
            @assign lb search_origin oldorg
            return FAIL
        end
        return SUCCEED
    end

    return FAIL
end
# its row passes no argument (listbrowser.c:2156); neither is read
repeatSearchListBrowser(lb) = repeatSearchListBrowser(lb, DEFAULT, DEFAULT)

# PORT: listbrowser.c backwardDeleteCharListBrowser
@pce function backwardDeleteCharListBrowser(lb::ListBrowser)::status
    ss = lb.search_string

    if notNil(ss)
        size = valInt(getSizeCharArray(ss))

        if size > 1
            deleteString(ss, toInt(size - 1), DEFAULT)
            return executeSearchListBrowser(lb)
        end

        cancelSearchListBrowser(lb)
    end

    return FAIL
end

# PORT: listbrowser.c insertSelfListBrowser
@pce function insertSelfListBrowser(
    lb::ListBrowser, times::PceInt, chr::PceInt
)::status
    isDefault(times) && (times = ONE)

    if isDefault(chr)
        ev = getValueVar(GD.EVENT)

        if instanceOfObject(ev, GD.ClassEvent) && isAEvent(ev, NAME_printable)
            c = valInt(getIdEvent(ev)) % uchar_t
        else
            return errorPce(lb, NAME_noCharacter)
        end
    else
        c = valInt(chr) % uchar_t
    end

    s = LocalString(c > 0xff, valInt(times))
    for i in 0:(valInt(times) - 1)
        str_store(s, i, c)
    end

    if isNil(lb.search_string)
        @assign lb search_string StringToString(s)
        isOn(getClassVariableValueObject(lb, NAME_clearSelectionOnSearch)) &&
            clearSelectionListBrowser(lb)
    else
        if !instanceOfObject(lb.search_string, GD.ClassString)
            @assign lb search_string newObject(
                GD.ClassString, GD.name_procent_s, lb.search_string
            )
        end
        str_insert_string(lb.search_string, DEFAULT, s)
    end

    if !executeSearchListBrowser(lb)
        ss = lb.search_string
        size = valInt(getSizeCharArray(ss))

        if size > 1
            deleteString(ss, toInt(size - 1), DEFAULT)
        else
            cancelSearchListBrowser(lb)
        end

        return FAIL
    end

    return SUCCEED
end

# PORT: listbrowser.c enterListBrowser
@pce function enterListBrowser(lb::ListBrowser)::status
    isNil(lb.dict) && return FAIL

    di = getFindIndexDict(lb.dict, lb.search_hit)
    if di !== nothing
        sendPCE(lb, NAME_changeSelection, NAME_set, di)
        return forwardListBrowser(lb, NAME_open)
    end

    return forwardListBrowser(lb, NAME_open)
end

# ── event handling ─────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c typedListBrowser
@pce function typedListBrowser(lb::ListBrowser, ev::PceAny)::status
    return typedKeyBinding(lb.key_binding, ev, lbReceiver(lb))
end

# PORT: listbrowser.c getDictItemListBrowser
@pce function getDictItemListBrowser(
    lb::ListBrowser, ev::EventObj
)::Union{Nothing, DictItem}
    if insideEvent(ev, lb.text_image)
        where_ = getIndexTextImage(lb.text_image, ev)

        where_ !== nothing && notNil(lb.dict) &&
            return getFindIndexDict(
                lb.dict, toInt(div(valInt(where_), BROWSER_LINE_WIDTH))
            )
    end

    return nothing
end

# PORT: listbrowser.c selectBrowserGesture
@pce function selectBrowserGesture()::PceAny
    if S_listbrowser.g === nothing
        S_listbrowser.g = globalObject(
            NAME_browserSelectGesture, GD.ClassBrowserSelectGesture
        )
    end

    return S_listbrowser.g
end

# ->focus_border: @on (default) gives the list the look of a text entry field: rounded
# corners and an accent border while it has the keyboard focus.  A browser sets it to @off:
# its list fills the window.

# PORT: listbrowser.c focusBorderListBrowser
@pce function focusBorderListBrowser(lb::ListBrowser, val::BoolObj)::status
    if lb.focus_border != val
        @assign lb focus_border val
        changedEntireImageGraphical(lb)
    end

    return SUCCEED
end

# PORT: listbrowser.c eventListBrowser
@pce function eventListBrowser(lb::ListBrowser, ev::EventObj)::status
    if isAEvent(ev, NAME_focus)
        lb.focus_border == ON && changedEntireImageGraphical(lb)    # focus border
        isAEvent(ev, NAME_activateKeyboardFocus) &&
            return sendPCE(lb, NAME_status, NAME_active)
        if isAEvent(ev, NAME_deactivateKeyboardFocus)
            cancelSearchListBrowser(lb)
            return sendPCE(lb, NAME_status, NAME_inactive)
        end
    end

    eventDevice(lb, ev) && return SUCCEED

    isAEvent(ev, NAME_keyboard) && return sendPCE(lb, NAME_typed, ev)

    mapWheelMouseEvent(ev, lb) && return SUCCEED

    if isAEvent(ev, NAME_button)
        di = getDictItemListBrowser(lb, ev)

        isDownEvent(ev) && getKeyboardFocusGraphical(lb) != ON &&
            sendPCE(lb, NAME_keyboardFocus, ON)

        if di !== nothing && notNil(lb.popup) && isPopupEvent(ev)
            sendPCE(popupGesture(), NAME_context, di)

            if !postEvent(ev, lb, popupGesture())
                sendPCE(popupGesture(), NAME_context, NIL)
            else
                return SUCCEED
            end
        else
            return postEvent(ev, lb, selectBrowserGesture())
        end
    end

    return FAIL
end

# ── edit functions ─────────────────────────────────────────────────────────────────────

# ->selection_changed is sent once after an operation that changed the selection, however it
# was changed: by the mouse, the keyboard, or a method.  Operations nest (e.g.,
# ->change_selection: set deselects and selects), so we count the depth and send only when
# the outermost one completes and the selection differs from what it was when it started.
# It is sent to the browser if we are part of one, so that subclasses of both classes can
# redefine it.

# PORT: listbrowser.c selectionSize
@pce function selectionSize(sel::PceAny)::Int
    isNil(sel) && return 0
    instanceOfObject(sel, GD.ClassChain) && return valInt(Chain(sel).size)
    return 1
end

# PORT: listbrowser.c selectionMember
@pce function selectionMember(sel::PceAny, di::PceAny)::Bool
    instanceOfObject(sel, GD.ClassChain) && return memberChain(sel, di)
    return sel == di
end

# PORT: listbrowser.c sameSelection
@pce function sameSelection(s1::PceAny, s2::PceAny)::Bool
    selectionSize(s1) != selectionSize(s2) && return false

    if instanceOfObject(s1, GD.ClassChain)
        ch = Chain(s1)

        @for_cell c ch begin
            selectionMember(s2, c.value) || return false
        end
        return true
    end

    return isNil(s1) || selectionMember(s2, s1)
end

# PORT: listbrowser.c beginSelectionChange
@pce function beginSelectionChange(lb::ListBrowser)::Nothing
    depth = lb.selection_depth
    lb.selection_depth = depth + 1
    if depth == 0
        sel = lb.selection

        if instanceOfObject(sel, GD.ClassChain)
            sel = instance(getCopyChain(sel))
            addCodeReference(sel)
        end
        lb.selection_before = sel
    end
end

# PORT: listbrowser.c endSelectionChange
@pce function endSelectionChange(lb::ListBrowser)::Nothing
    lb.selection_depth -= 1
    if lb.selection_depth == 0
        before = lb.selection_before
        changed = lb.selection_dirty != 0 && !sameSelection(before, lb.selection)

        lb.selection_before = NIL
        lb.selection_dirty = 0
        if instanceOfObject(before, GD.ClassChain)
            delCodeReference(before)
            freeableObj(before)
        end

        changed && !isFreeingObj(lb) &&
            sendPCE(lbReceiver(lb), NAME_selectionChanged)
    end
end

# PORT: listbrowser.c selectionChangedListBrowser
@pce function selectionChangedListBrowser(lb::ListBrowser)::status
    return SUCCEED
end

# PORT: listbrowser.c changeSelectionListBrowser_
@pce function changeSelectionListBrowser_(
    lb::ListBrowser, action::Name, di::DictItem
)::status
    cancelSearchListBrowser(lb)

    if action == NAME_cancel
        @assign lb selection_origin NIL

        clearSelectionListBrowser(lb)
        if instanceOfObject(di, GD.ClassChain)
            ch = Chain(di)

            @for_cell c ch begin
                selectListBrowser(lb, c.value)
            end
        elseif instanceOfObject(di, GD.ClassDictItem)
            selectListBrowser(lb, di)
        end

        instanceOfObject(lb.cancel_message, GD.ClassCode) &&
            forwardReceiverCode(lb.cancel_message, lbReceiver(lb))

        return SUCCEED
    end

    action != NAME_clear && isDefault(di) &&
        return errorPce(di, NAME_unexpectedType, nameToType(NAME_dictItem))

    if action == NAME_set
        clearSelectionListBrowser(lb)
        selectListBrowser(lb, di)
        @assign lb selection_origin di.index
    elseif action == NAME_toggle
        if selectedListBrowser(lb, di)
            deselectListBrowser(lb, di)
        else
            selectListBrowser(lb, di)
            @assign lb selection_origin di.index
        end
    elseif action == NAME_extend
        if isNil(lb.selection) || isNil(lb.selection_origin)
            selectListBrowser(lb, di)
            @assign lb selection_origin di.index
        else
            ch = Chain(lb.selection)

            low = valInt(di.index)
            high = valInt(lb.selection_origin)
            low > high && @swap_listbrowser low high

            @for_cell c ch begin
                di2 = DictItem(c.value)

                if valInt(di2.index) < low || valInt(di2.index) > high
                    deselectListBrowser(lb, di2)
                end
            end

            cell = find_cell_dict(lb.dict, toInt(low))
            if cell !== nothing
                while notNil(cell)
                    di2 = DictItem(cell.value)

                    selectListBrowser(lb, di2)
                    valInt(di2.index) == high && break
                    cell = cell.next
                end
            else
                clearSelectionListBrowser(lb)
                selectListBrowser(lb, di)
                @assign lb selection_origin di.index
            end
        end
    else                               # clear
        clearSelectionListBrowser(lb)
        @assign lb selection_origin NIL
    end

    return SUCCEED
end

# PORT: listbrowser.c changeSelectionListBrowser
@pce function changeSelectionListBrowser(
    lb::ListBrowser, action::Name, di::DictItem
)::status
    beginSelectionChange(lb)
    rc = changeSelectionListBrowser_(lb, action, di)
    endSelectionChange(lb)

    return rc
end

# PORT: listbrowser.c forwardListBrowser
@pce function forwardListBrowser(lb::ListBrowser, action::Name)::status
    if notNil(lb.selection)
        notNil(lb.select_message) &&
            forwardReceiverCode(lb.select_message, lbReceiver(lb), lb.selection)

        if action == NAME_open
            if notNil(lb.open_message)
                d = getDisplayGraphical(lb)

                busyCursorDisplay(d, DEFAULT, DEFAULT)
                forwardReceiverCode(lb.open_message, lbReceiver(lb), lb.selection)
                busyCursorDisplay(d, NIL, DEFAULT)
            end
        end
    end

    return SUCCEED
end

# ── selection handling ─────────────────────────────────────────────────────────────────

# PORT: listbrowser.c selectedListBrowser
@pce function selectedListBrowser(lb::ListBrowser, di::DictItem)::status
    instanceOfObject(lb.selection, GD.ClassChain) &&
        return memberChain(lb.selection, di)

    notNil(lb.selection) && lb.selection == di && return SUCCEED

    return FAIL
end

# PORT: listbrowser.c deselectListBrowser
@pce function deselectListBrowser(lb::ListBrowser, di::DictItem)::status
    beginSelectionChange(lb)
    if instanceOfObject(lb.selection, GD.ClassChain)
        if deleteChain(lb.selection, di)
            ChangeItemListBrowser(lb, di)
            lb.selection_dirty = 1
        end
    elseif notNil(lb.selection) && lb.selection == di
        @assign lb selection NIL
        ChangeItemListBrowser(lb, di)
        lb.selection_dirty = 1
    end
    endSelectionChange(lb)

    return SUCCEED
end

# PORT: listbrowser.c selectListBrowser
@pce function selectListBrowser(lb::ListBrowser, di::DictItem)::status
    selectedListBrowser(lb, di) && return SUCCEED

    beginSelectionChange(lb)
    if lb.multiple_selection == ON
        appendChain(lb.selection, di)
        ChangeItemListBrowser(lb, di)
    else
        notNil(lb.selection) && deselectListBrowser(lb, lb.selection)
        @assign lb selection di
        ChangeItemListBrowser(lb, di)
    end
    lb.selection_dirty = 1
    endSelectionChange(lb)

    return SUCCEED
end

# PORT: listbrowser.c clearSelectionListBrowser
@pce function clearSelectionListBrowser(lb::ListBrowser)::status
    beginSelectionChange(lb)
    if instanceOfObject(lb.selection, GD.ClassChain)
        ch = Chain(lb.selection)

        while notNil(ch.head)
            deselectListBrowser(lb, ch.head.value)
        end
    elseif notNil(lb.selection)
        deselectListBrowser(lb, lb.selection)
    end
    endSelectionChange(lb)

    return SUCCEED
end

# PORT: listbrowser.c selectionListBrowser
@pce function selectionListBrowser(lb::ListBrowser, obj::PceAny)::status
    beginSelectionChange(lb)
    clearSelectionListBrowser(lb)

    if instanceOfObject(obj, GD.ClassChain)
        ch = Chain(obj)

        @for_cell c ch begin
            sendv(lb, NAME_select, 1, PceAny[c.value])
        end
    elseif notNil(obj)
        selectListBrowser(lb, obj)
    end
    endSelectionChange(lb)

    return SUCCEED
end

# PORT: listbrowser.c getSelectionListBrowser
@pce function getSelectionListBrowser(lb::ListBrowser)::PceAny
    notNil(lb.selection) && return lb.selection

    return nothing
end

# ── scrolling ──────────────────────────────────────────────────────────────────────────

# Scrolling stops when the last item is on the bottom line: there is nothing below it to
# show.  <-size is how many lines fit.

# PORT: listbrowser.c scrollToListBrowser
@pce function scrollToListBrowser(lb::ListBrowser, index::PceInt)::status
    size = notNil(lb.dict) ? valInt(lb.dict.members.size) : 0
    last = size - valInt(lb.size.h)

    isDefault(index) && (index = toInt(size))
    valInt(index) > last && (index = toInt(last))
    index = normalise_index_listbrowser(lb, index)

    @assign lb start index
    return startTextImage(lb.text_image, mul(index, toInt(BROWSER_LINE_WIDTH)), ZERO)
end

# PORT: listbrowser.c normaliseListBrowser
@pce function normaliseListBrowser(lb::ListBrowser, di::DictItem)::status
    here = valInt(di.index)

    computeListBrowser(lb)
    start = div(valInt(lb.text_image.start), BROWSER_LINE_WIDTH)
    last = div(valInt(lb.text_image.var"end") - 1, BROWSER_LINE_WIDTH)

    here >= start && here <= last && return SUCCEED
    here == start - 1 && return scrollDownListBrowser(lb, ONE)
    here == last + 1 && return scrollUpListBrowser(lb, ONE)

    return scrollToListBrowser(
        lb, toInt(here - div(valInt(getLinesTextImage(lb.text_image)), 2))
    )
end

# PORT: listbrowser.c scrollUpListBrowser
@pce function scrollUpListBrowser(lb::ListBrowser, arg::PceInt)::status
    lines = isDefault(arg) ? sub(getLinesTextImage(lb.text_image), ONE) : arg

    isDefault(arg) && cancelSearchListBrowser(lb)
    return scrollToListBrowser(lb, add(lb.start, lines))
end

# PORT: listbrowser.c scrollDownListBrowser
@pce function scrollDownListBrowser(lb::ListBrowser, arg::PceInt)::status
    lines = isDefault(arg) ? sub(getLinesTextImage(lb.text_image), ONE) : arg

    isDefault(arg) && cancelSearchListBrowser(lb)
    return scrollToListBrowser(lb, sub(lb.start, lines))
end

# PORT: listbrowser.c recenterListBrowser
@pce function recenterListBrowser(lb::ListBrowser, arg::PceInt)::status
    cancelSearchListBrowser(lb)

    return SUCCEED
end

# PORT: listbrowser.c scrollVerticalListBrowser
@pce function scrollVerticalListBrowser(
    lb::ListBrowser, dir::Name, unit::Name, amount::PceInt
)::status
    if unit == NAME_file
        if dir == NAME_goto
            size = isNil(lb.dict) ? 0 : valInt(lb.dict.members.size)
            view = valInt(getLinesTextImage(lb.text_image))
            h = div((size - view) * valInt(amount), 1000)

            h < 0 && (h = 0)

            scrollToListBrowser(lb, toInt(h))
        end
    elseif unit == NAME_page
        d = div(valInt(getLinesTextImage(lb.text_image)) * valInt(amount), 1000)

        d < 1 && (d = 1)

        if dir == NAME_forwards
            scrollUpListBrowser(lb, toInt(d))
        else
            scrollDownListBrowser(lb, toInt(d))
        end
    elseif unit == NAME_line
        if dir == NAME_forwards
            scrollUpListBrowser(lb, amount)
        else
            scrollDownListBrowser(lb, amount)
        end
    end

    return SUCCEED
end

# PORT: listbrowser.c showScrollBarListBrowser
@pce function showScrollBarListBrowser(
    lb::ListBrowser, show::BoolObj, sb::ScrollBar
)::status
    if isDefault(sb) || sb == lb.scroll_bar
        computeBoundingBoxDevice(lb)
        DisplayedGraphical(lb.scroll_bar, show)
        geometryListBrowser(lb, DEFAULT, DEFAULT, lb.area.w, lb.area.h)
    end

    return SUCCEED
end

# ── line up/down ───────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c onPage
@pce function onPage(di::DictItem, start::Int, end_::Int)::status
    valInt(di.index) >= start && valInt(di.index) <= end_ && return SUCCEED

    return FAIL
end

# PORT: listbrowser.c nextLineListBrowser
@pce function nextLineListBrowser(lb::ListBrowser, lines::PceInt)::status
    if notNil(lb.dict)
        times = isDefault(lines) ? 1 : valInt(lines)
        di = nothing

        times == 0 && return SUCCEED

        if valInt(lb.search_hit) >= 0  # Searching
            newi = normalise_index_listbrowser(lb, toInt(valInt(lb.search_hit) + times))

            di = getNth0Chain(lb.dict.members, newi)
            if di !== nothing
                lbl = getTextLabelDictItem(di)
                di2 = getNth0Chain(lb.dict.members, lb.search_hit)
                ign_case = getClassVariableValueObject(lb, NAME_searchIgnoreCase)

                ChangeItemListBrowser(lb, di2)

                if !prefixCharArray(lbl, lb.search_string, ign_case) ||
                    getSizeCharArray(lb.search_string) == ZERO
                    @assign lb search_string newObject(
                        GD.ClassString, GD.name_procent_s, lbl
                    )
                    @assign lb search_origin newi
                end
                @assign lb search_hit newi
            end
        else
            start = div(valInt(lb.text_image.start), BROWSER_LINE_WIDTH)
            last = div(valInt(lb.text_image.var"end") - 1, BROWSER_LINE_WIDTH)
            caret = -1

            if notNil(lb.caret)
                caret = valInt(lb.caret)
            elseif instanceOfObject(lb.selection, GD.ClassDictItem)
                if onPage(lb.selection, start, last)
                    caret = valInt(DictItem(lb.selection).index)
                end
            elseif instanceOfObject(lb.selection, GD.ClassChain)
                ch = Chain(lb.selection)

                @for_cell c ch begin
                    di2 = DictItem(c.value)

                    if onPage(di2, start, last)
                        caret = valInt(di2.index)
                        break
                    end
                end
            end
            if caret >= 0
                caret = valInt(normalise_index_listbrowser(lb, toInt(caret)))
            else
                caret = start
            end

            caret += times
            caret = valInt(normalise_index_listbrowser(lb, toInt(caret)))
            di = getNth0Chain(lb.dict.members, toInt(caret))

            if di !== nothing
                @assign lb caret toInt(caret)

                ev = getValueVar(GD.EVENT)
                if lb.multiple_selection == ON && instanceOfObject(ev, GD.ClassEvent)
                    if valInt(EventObj(ev).buttons) & BUTTON_shift != 0
                        sendPCE(lb, NAME_changeSelection, NAME_extend, di)
                    else
                        sendPCE(lb, NAME_changeSelection, NAME_set, di)
                    end
                else
                    sendPCE(lb, NAME_changeSelection, NAME_set, di)
                end
            end
        end

        if di !== nothing
            normaliseListBrowser(lb, di)
            return ChangeItemListBrowser(lb, di)
        end

        return FAIL
    end

    return FAIL
end

# PORT: listbrowser.c previousLineListBrowser
@pce function previousLineListBrowser(lb::ListBrowser, lines::PceInt)::status
    if isDefault(lines)
        lines = toInt(-1)
    else
        lines = neg(lines)
    end

    return nextLineListBrowser(lb, lines)
end

# ── attributes ─────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c dictListBrowser
@pce function dictListBrowser(lb::ListBrowser, dict::PceDict)::status
    lb.dict == dict && return SUCCEED

    notNil(dict) && notNil(dict.browser) &&
        return errorPce(lb, NAME_alreadyShown, dict, dict.browser)

    notNil(lb.dict) && @assign lb.dict browser NIL
    @assign lb dict dict
    notNil(dict) && @assign dict browser lb
    scrollToListBrowser(lb, ZERO)
    lb.start_cell = NILCell

    return ChangedListBrowser(lb)
end

# PORT: listbrowser.c fontListBrowser
@pce function fontListBrowser(lb::ListBrowser, font::FontObj)::status
    if lb.font != font
        @assign lb font font
        setGraphical(lb, DEFAULT, DEFAULT, lb.size.w, lb.size.h)
        return ChangedListBrowser(lb)
    end

    return SUCCEED
end

# PORT: listbrowser.c styleListBrowser
@pce function styleListBrowser(lb::ListBrowser, name::Name, style::Style)::status
    valueSheet(lb.styles, name, style)
    ChangedListBrowser(lb)

    return SUCCEED
end

# <-icon_gap is the space between the icon of an item's style and its label.  It is asked
# for on each redraw, so a subclass may refine the get method.

# PORT: listbrowser.c iconGapListBrowser
@pce function iconGapListBrowser(lb::ListBrowser, gap::PceInt)::status
    if lb.icon_gap != gap
        @assign lb icon_gap gap
        ChangedListBrowser(lb)
    end

    return SUCCEED
end

# PORT: listbrowser.c getIconGapListBrowser
@pce function getIconGapListBrowser(lb::ListBrowser)::PceInt
    return lb.icon_gap
end

# PORT: listbrowser.c selectionStyleListBrowser
@pce function selectionStyleListBrowser(lb::ListBrowser, style::Style)::status
    if lb.selection_style != style
        @assign lb selection_style style
        ChangedListBrowser(lb)
    end

    return SUCCEED
end

# PORT: listbrowser.c multipleSelectionListBrowser
@pce function multipleSelectionListBrowser(lb::ListBrowser, val::BoolObj)::status
    if lb.multiple_selection != val
        beginSelectionChange(lb)
        if val == ON
            if isNil(lb.selection)
                @assign lb selection newObject(GD.ClassChain)
            else
                @assign lb selection newObject(GD.ClassChain, lb.selection)
            end
        else
            if emptyChain(lb.selection)
                @assign lb selection NIL
            else
                ch = Chain(lb.selection)
                start = true

                @for_cell c ch begin
                    if start
                        start = false
                    else
                        deselectListBrowser(lb, c.value)
                    end
                end
                @assign lb selection Chain(lb.selection).head.value
            end
        end
        @assign lb multiple_selection val
        endSelectionChange(lb)
    end

    return SUCCEED
end

# ── change notifications ───────────────────────────────────────────────────────────────

# PORT: listbrowser.c DeleteItemListBrowser
@pce function DeleteItemListBrowser(lb::ListBrowser, di::DictItem)::status
    where_ = mul(di.index, toInt(BROWSER_LINE_WIDTH))

    deselectListBrowser(lb, di)
    if di.index == lb.start && notNil(lb.start_cell)
        lb.start_cell = lb.start_cell.next
    end
    if valInt(di.index) <= valInt(lb.start) && lb.start != ZERO
        @assign lb start sub(lb.start, ONE)
    end

    S_listbrowser.current_dict = nothing    # clears cache
    return InsertTextImage(lb.text_image, where_, toInt(-BROWSER_LINE_WIDTH))
end

# PORT: listbrowser.c InsertItemListBrowser
@pce function InsertItemListBrowser(lb::ListBrowser, di::DictItem)::status
    where_ = mul(di.index, toInt(BROWSER_LINE_WIDTH))

    S_listbrowser.current_dict = nothing    # clears cache
    return InsertTextImage(lb.text_image, where_, toInt(BROWSER_LINE_WIDTH))
end

# PORT: listbrowser.c ClearListBrowser
@pce function ClearListBrowser(lb::ListBrowser)::status
    if !isFreeingObj(lb)
        size = isNil(lb.dict) ? 0 : valInt(lb.dict.members.size)

        lb.start_cell = NILCell
        @assign lb start ZERO

        beginSelectionChange(lb)
        if instanceOfObject(lb.selection, GD.ClassChain)
            if !emptyChain(lb.selection)
                clearChain(lb.selection)
                lb.selection_dirty = 1
            end
        elseif notNil(lb.selection)
            @assign lb selection NIL
            lb.selection_dirty = 1
        end
        endSelectionChange(lb)

        S_listbrowser.current_dict = nothing    # clears cache
        InsertTextImage(lb.text_image, ZERO, toInt(size * -BROWSER_LINE_WIDTH))
    end

    return SUCCEED
end

# PORT: listbrowser.c ChangeItemListBrowser
@pce function ChangeItemListBrowser(lb::ListBrowser, di::DictItem)::status
    from = mul(di.index, toInt(BROWSER_LINE_WIDTH))
    to = add(from, toInt(BROWSER_LINE_WIDTH))

    return ChangedRegionTextImage(lb.text_image, from, to)
end

# PORT: listbrowser.c ChangedListBrowser
@pce function ChangedListBrowser(lb::ListBrowser)::status
    S_listbrowser.current_dict = nothing    # clears cache
    ChangedRegionTextImage(lb.text_image, ZERO, toInt(PCE_MAX_INT))

    return SUCCEED
end

# ── delegation ─────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c tabStopsListBrowser
@pce function tabStopsListBrowser(lb::ListBrowser, v::PceVector)::status
    return tabStopsTextImage(lb.text_image, v)
end

# PORT: listbrowser.c backgroundListBrowser
@pce function backgroundListBrowser(lb::ListBrowser, bg::PceAny)::status
    return backgroundTextImage(lb.text_image, bg)
end

# avoid capture by device

# PORT: listbrowser.c clearListBrowser
@pce function clearListBrowser(lb::ListBrowser)::status
    notNil(lb.dict) && sendPCE(lb.dict, NAME_clear)

    return SUCCEED
end

# PORT: listbrowser.c getMemberListBrowser
@pce function getMemberListBrowser(
    lb::ListBrowser, key::PceAny
)::Union{Nothing, DictItem}
    notNil(lb.dict) && return getMemberDict(lb.dict, key)

    return nothing
end

# PORT: listbrowser.c referenceListBrowser
@pce function referenceListBrowser(lb::ListBrowser, ref::Point)::status
    return referenceGraphical(lb, ref)
end

# ── visual ─────────────────────────────────────────────────────────────────────────────

# PORT: listbrowser.c getContainsListBrowser
@pce function getContainsListBrowser(lb::ListBrowser)::Union{Nothing, Chain}
    notNil(lb.dict) && return answerObject(GD.ClassChain, lb.dict)

    return nothing
end

# PORT: listbrowser.c getMasterListBrowser
@pce function getMasterListBrowser(lb::ListBrowser)::PceAny
    instanceOfObject(lb.device, GD.ClassBrowser) && return lb.device

    return lb
end

# ── class declaration ──────────────────────────────────────────────────────────────────

# Type declarations

# PORT: listbrowser.c T_scrollVertical as T_scrollVertical_listbrowser
const T_scrollVertical_listbrowser = [
    "{forwards,backwards,goto}", "{file,page,line}", "int"
]

# PORT: listbrowser.c T_showScrollBar as T_showScrollBar_listbrowser
const T_showScrollBar_listbrowser = ["show=[bool]", "which=[scroll_bar]"]

# PORT: listbrowser.c T_changeSelection as T_changeSelection_listbrowser
const T_changeSelection_listbrowser = [
    "action={set,toggle,extend,clear,cancel}", "context=[dict_item|chain]"
]

# PORT: listbrowser.c T_initialise as T_initialise_listbrowser
const T_initialise_listbrowser = ["dict=[dict]", "width=[int]", "height=[int]"]

# PORT: listbrowser.c T_style as T_style_listbrowser
const T_style_listbrowser = ["style_name=name", "style=style"]

# PORT: listbrowser.c T_insertSelf as T_insertSelf_listbrowser
const T_insertSelf_listbrowser = ["times=[int]", "character=[char]"]

# PORT: listbrowser.c T_xADintD_yADintD_widthADintD_heightADintD as T_xADintD_yADintD_widthADintD_heightADintD_listbrowser
const T_xADintD_yADintD_widthADintD_heightADintD_listbrowser = [
    "x=[int]", "y=[int]", "width=[int]", "height=[int]"
]

# Instance Variables

# PORT: listbrowser.c var_listBrowser
const var_listBrowser = vardecl[
    SV(
        NAME_dict, "dict*", IV_GET | IV_STORE, dictListBrowser,
        NAME_delegate, "Associated dict object (table of items)"
    ),
    IV(
        NAME_textImage, "text_image", IV_GET,
        NAME_components, "TextImage used to display textlines"
    ),
    IV(
        NAME_scrollBar, "scroll_bar", IV_GET,
        NAME_components, "Scrollbar used to scroll window"
    ),
    IV(
        NAME_labelText, "markup_text*", IV_GET,
        NAME_components, "Markup text object that displays the label"
    ),
    SV(
        NAME_status, "{active,inactive}", IV_GET | IV_STORE, statusListBrowser,
        NAME_event, "Handle typing?"
    ),
    IV(NAME_keyBinding, "key_binding", IV_BOTH, NAME_accelerator, "Key binding table"),
    SV(
        NAME_selection, "chain|member:dict_item*", IV_NONE | IV_STORE, selectionListBrowser,
        NAME_selection, "Selected items"
    ),
    SV(
        NAME_selectionStyle, "[style]", IV_GET | IV_STORE, selectionStyleListBrowser,
        NAME_appearance, "Style for selection feedback"
    ),
    SV(
        NAME_multipleSelection, "bool", IV_GET | IV_STORE, multipleSelectionListBrowser,
        NAME_selection, "If @on, multiple items may be selected"
    ),
    IV(NAME_selectMessage, "code*", IV_BOTH, NAME_action, "Send on left-click on item"),
    IV(
        NAME_openMessage, "code*", IV_BOTH,
        NAME_action, "Send on keyboard selection or double click"
    ),
    IV(
        NAME_cancelMessage, "code*", IV_BOTH,
        NAME_action, "Send on drag-select with `up' outside browser"
    ),
    IV(NAME_popup, "popup*", IV_BOTH, NAME_menu, "Associated popup menu"),
    SV(
        NAME_font, "font", IV_GET | IV_STORE, fontListBrowser,
        NAME_appearance, "Font for displayed items"
    ),
    IV(NAME_styles, "sheet", IV_GET, NAME_appearance, "Name --> style mapping"),
    IV(
        NAME_dropUnrenderable, "bool", IV_BOTH,
        NAME_appearance, "Drop items whose style font cannot show the label"
    ),
    SV(
        NAME_focusBorder, "bool", IV_GET | IV_STORE, focusBorderListBrowser,
        NAME_appearance, "Look of a field: rounded, with a focus border"
    ),
    SV(
        NAME_iconGap, "0..", IV_NONE | IV_STORE, iconGapListBrowser,
        NAME_appearance, "Pixels between the icon and the label of an item"
    ),
    IV(NAME_size, "characters=size", IV_GET, NAME_area, "Size in characters/lines"),
    IV(NAME_start, "int", IV_GET, NAME_scroll, "Object on top-row of display"),
    IV(NAME_searchOrigin, "int", IV_NONE, NAME_search, "Start of incremental search"),
    IV(NAME_searchHit, "int", IV_NONE, NAME_search, "Current hit"),
    IV(NAME_searchString, "char_array*", IV_NONE, NAME_search, "Current search string"),
    IV(NAME_caret, "int*", IV_NONE, NAME_keyboard, "Location for ->next_line"),
    IV(
        NAME_selectionOrigin, "int*", IV_NONE,
        NAME_keyboard, "Origin for ->change_selection: extend"
    ),
    IV(
        NAME_startCell, "alien:Cell", IV_NONE,
        NAME_cache, "Cell reference to top-row of display"
    ),
    IV(
        NAME_selectionDepth, "alien:int", IV_NONE,
        NAME_selection, "Nesting of selection changes"
    ),
    IV(
        NAME_selectionDirty, "alien:int", IV_NONE,
        NAME_selection, "Selection changed in this nesting"
    ),
    IV(
        NAME_selectionBefore, "alien:Any", IV_NONE,
        NAME_selection, "Selection when the nesting started"
    )
]

# Send Methods

# PORT: listbrowser.c send_listBrowser
const send_listBrowser = senddecl[
    SM(NAME_compute, 0, nothing, computeListBrowser, DEFAULT, "Recompute the image"),
    SM(
        NAME_dropUnrenderableItems, 0, nothing, dropUnrenderableItemsListBrowser,
        NAME_internal, "Delete the items found to be unrenderable"
    ),
    SM(
        NAME_geometry, 4, T_xADintD_yADintD_widthADintD_heightADintD_listbrowser,
        geometryListBrowser,
        DEFAULT, "Resize the text_image"
    ),
    SM(
        NAME_initialise, 3, T_initialise_listbrowser, initialiseListBrowser,
        DEFAULT, "Create from dict, width and height"
    ),
    SM(
        NAME_requestGeometry, 4, T_xADintD_yADintD_widthADintD_heightADintD_listbrowser,
        requestGeometryListBrowser,
        DEFAULT, "Map size to character units"
    ),
    SM(NAME_unlink, 0, nothing, unlinkListBrowser, DEFAULT, "Unlink from dict and device"),
    SM(
        NAME_typed, 1, "event|event_id", typedListBrowser,
        NAME_accelerator, "Handle keyboard events"
    ),
    SM(
        NAME_showLabel, 1, "show=bool", showLabelListBrowser,
        NAME_appearance, "Show/unshow the label"
    ),
    SM(
        NAME_style, 2, T_style_listbrowser, styleListBrowser,
        NAME_appearance, "Set style associated with name"
    ),
    SM(
        NAME_tabStops, 1, "vector*", tabStopsListBrowser,
        NAME_appearance, "Set tab-stops (pixels)"
    ),
    SM(
        NAME_background, 1, "[colour]", backgroundListBrowser,
        NAME_appearance, "Background colour"
    ),
    SM(
        NAME_Size, 1, "pixels=size", SizeListBrowser,
        NAME_area, "Set size in pixels (trap window resize)"
    ),
    SM(
        NAME_extendPrefixOrNext, 0, nothing, extendPrefixOrNextListBrowser,
        NAME_caret, "->extend_prefix or ->next"
    ),
    SM(
        NAME_next, 0, nothing, nextListBrowser,
        NAME_caret, "Move caret to next item (`device ->advance')"
    ),
    SM(
        NAME_previous, 0, nothing, previousListBrowser,
        NAME_caret, "Move caret to previous item (`device ->advance')"
    ),
    SM(
        NAME_reference, 1, "point", referenceListBrowser,
        NAME_dialogItem, "Set reference as dialog_item"
    ),
    SM(
        NAME_clear, 0, nothing, clearListBrowser,
        NAME_edit, "Remove all items from the associated dict"
    ),
    SM(
        NAME_WantsKeyboardFocus, 0, nothing, WantsKeyboardFocusListBrowser,
        NAME_event, "Test if ready to accept input (non-empty)"
    ),
    SM(NAME_event, 1, "event", eventListBrowser, NAME_event, "Handle arbitrary event"),
    SM(
        NAME_label, 1, "char_array", labelListBrowser,
        NAME_label, "Set the label; a markup is shown with its markup"
    ),
    SM(
        NAME_ChangeItem, 1, "dict_item", ChangeItemListBrowser,
        NAME_repaint, "Handle changed item from dict"
    ),
    SM(NAME_Clear, 0, nothing, ClearListBrowser, NAME_repaint, "Handle clear from dict"),
    SM(
        NAME_DeleteItem, 1, "dict_item", DeleteItemListBrowser,
        NAME_repaint, "Handle deleted item from dict"
    ),
    SM(
        NAME_InsertItem, 1, "dict_item", InsertItemListBrowser,
        NAME_repaint, "Handle inserted item from dict"
    ),
    SM(
        NAME_normalise, 1, "member:dict_item", normaliseListBrowser,
        NAME_scroll, "Make specified item visible"
    ),
    SM(
        NAME_scrollDown, 1, "[int]", scrollDownListBrowser,
        NAME_scroll, "Scroll lines down (default one window)"
    ),
    SM(
        NAME_scrollTo, 1, "[int]", scrollToListBrowser,
        NAME_scroll, "Make nth-1 item start of window"
    ),
    SM(
        NAME_scrollUp, 1, "[int]", scrollUpListBrowser,
        NAME_scroll, "Scroll lines up (default one window)"
    ),
    SM(
        NAME_recenter, 1, "[int]", recenterListBrowser,
        NAME_scroll, "Recenter current line (to be implemented)"
    ),
    SM(
        NAME_scrollVertical, 3, T_scrollVertical_listbrowser, scrollVerticalListBrowser,
        NAME_scroll, "Handle scroll_bar request"
    ),
    SM(
        NAME_showScrollBar, 2, T_showScrollBar_listbrowser, showScrollBarListBrowser,
        NAME_scroll, "Control visibility of the <-scroll_bar"
    ),
    SM(
        NAME_nextLine, 1, "[int]", nextLineListBrowser,
        NAME_selection, "Set selection to next item"
    ),
    SM(
        NAME_previousLine, 1, "[int]", previousLineListBrowser,
        NAME_selection, "Set selection to previous item"
    ),
    SM(
        NAME_backwardDeleteChar, 0, nothing, backwardDeleteCharListBrowser,
        NAME_search, "Undo last search extension"
    ),
    SM(
        NAME_cancelSearch, 0, nothing, cancelSearchListBrowser,
        NAME_search, "Cancel the current search operation"
    ),
    SM(
        NAME_enter, 0, nothing, enterListBrowser,
        NAME_search, "Select current item as double-click"
    ),
    SM(
        NAME_extendPrefix, 0, nothing, extendPrefixListBrowser,
        NAME_search, "Extend search with common part"
    ),
    SM(
        NAME_extendToCurrent, 0, nothing, extendToCurrentListBrowser,
        NAME_search, "Extend search to current item"
    ),
    SM(
        NAME_insertSelf, 2, T_insertSelf_listbrowser, insertSelfListBrowser,
        NAME_search, "Start/Continue incremental search"
    ),
    SM(
        NAME_keyboardQuit, 0, nothing, cancelSearchListBrowser,
        NAME_search, "Equivalent to ->cancel_search"
    ),
    SM(
        NAME_repeatSearch, 0, nothing, repeatSearchListBrowser,
        NAME_search, "Repeat with same string"
    ),
    SM(
        NAME_changeSelection, 2, T_changeSelection_listbrowser, changeSelectionListBrowser,
        NAME_selection, "Hook in selection management"
    ),
    SM(
        NAME_cursor, 1, "cursor*", cursorListBrowser,
        NAME_cursor, "Cursor shown over the list"
    ),
    SM(
        NAME_selectionChanged, 0, nothing, selectionChangedListBrowser,
        NAME_selection, "Called after the selection changed (hook)"
    ),
    SM(
        NAME_deselect, 1, "member:dict_item", deselectListBrowser,
        NAME_selection, "Unselect (remove from selection) item"
    ),
    SM(
        NAME_select, 1, "member:dict_item", selectListBrowser,
        NAME_selection, "Select (add to selection) item"
    ),
    SM(
        NAME_selected, 1, "member:dict_item", selectedListBrowser,
        NAME_selection, "Test if item is selected"
    )
]

# Get Methods

# PORT: listbrowser.c get_listBrowser
const get_listBrowser = getdecl[
    GM(
        NAME_contains, 0, "chain", nothing, getContainsListBrowser,
        DEFAULT, "Dict visualised"
    ),
    GM(
        NAME_master, 0, "device", nothing, getMasterListBrowser,
        DEFAULT, "Principal visual I'm part of (self or browser)"
    ),
    GM(
        NAME_selection, 0, "chain|dict_item", nothing, getSelectionListBrowser,
        DEFAULT, "Current value of selection"
    ),
    GM(
        NAME_showLabel, 0, "bool", nothing, getShowLabelListBrowser,
        NAME_appearance, "Bool indicating if label is visible"
    ),
    GM(
        NAME_height, 0, "characters=int", nothing, getHeightListBrowser,
        NAME_area, "Height in character units"
    ),
    GM(
        NAME_width, 0, "characters=int", nothing, getWidthListBrowser,
        NAME_area, "Width in character units"
    ),
    GM(
        NAME_dictItem, 1, "dict_item", "event", getDictItemListBrowser,
        NAME_event, "DictItem on which event occurred"
    ),
    GM(
        NAME_FetchFunction, 0, "alien:FetchFunction", nothing, getFetchFunctionListBrowser,
        NAME_internal, "Pointer to C-function to fetch char"
    ),
    GM(
        NAME_MarginFunction, 0, "alien:MarginFunction", nothing,
        getMarginFunctionListBrowser,
        NAME_internal, "Pointer to C-function to fetch margins"
    ),
    GM(
        NAME_RewindFunction, 0, "alien:RewindFunction", nothing,
        getRewindFunctionListBrowser,
        NAME_internal, "Pointer to C-function to rewind object"
    ),
    GM(
        NAME_ScanFunction, 0, "alien:ScanFunction", nothing, getScanFunctionListBrowser,
        NAME_internal, "Pointer to C-function to scan for char-type"
    ),
    GM(
        NAME_SeekFunction, 0, "alien:SeekFunction", nothing, getSeekFunctionListBrowser,
        NAME_internal, "Pointer to C-function to seek to position"
    ),
    GM(
        NAME_iconGap, 0, "0..", nothing, getIconGapListBrowser,
        NAME_appearance, "Pixels between the icon and the label of an item"
    ),
    GM(
        NAME_label, 0, "char_array", nothing, getLabelListBrowser,
        NAME_label, "Current value of the label (name or markup)"
    ),
    GM(
        NAME_member, 1, "dict_item", "any", getMemberListBrowser,
        NAME_member, "DictItem with given key"
    ),
    GM(
        NAME_length, 0, "int", nothing, getLengthListBrowser,
        NAME_scroll, "Length of contents (for scroll_bar)"
    ),
    GM(
        NAME_view, 0, "int", nothing, getViewListBrowser,
        NAME_scroll, "Length of view (for scroll_bar)"
    )
]

# Resources

# PORT: listbrowser.c rc_listBrowser
const rc_listBrowser = classvardecl[
    RC(
        NAME_background, "colour", "ui_window_background",
        "Colour/fill pattern of the background"
    ),
    RC(NAME_clearSelectionOnSearch, "bool", "@on", "@on: clear selection when searching"),
    RC(NAME_cursor, "cursor", "arrow", "Default cursor"),
    RC(NAME_font, "font", "normal", "Default font"),
    RC(
        NAME_isearchStyle, "[style]", "style(background := ui_isearch_background)",
        "Style for the hit of an incremental search (@default: inverse)"
    ),
    RC(NAME_labelFont, "font", "label", "Font used to display the label"),
    RC(
        NAME_accentColour, "colour", "ui_accent",
        "Colour of the box if the list_browser has the focus"
    ),
    RC(
        NAME_borderColour, "colour", "ui_separator",
        "Colour of the box around list_browser"
    ),
    RC(NAME_pen, "0..", "1", "Thickness of box around list_browser"),
    RC(NAME_iconGap, "0..", "4", "Pixels between the icon and the label of an item"),
    RC(NAME_searchIgnoreCase, "bool", "@on", "@on: ignore case when searching"),
    RC(NAME_selectionStyle, "[style]", "@_select_style", "Style object for <-selection"),
    RC(NAME_size, "size", "size(15,10)", "Default size in `characters x lines'")
]

# Class Declaration

# PORT: listbrowser.c listBrowser_termnames
const listBrowser_termnames = [NAME_dict, NAME_width, NAME_height]

# PORT: listbrowser.c listBrowser_decls
const listBrowser_decls = ClassDecl(
    var_listBrowser, send_listBrowser, get_listBrowser, rc_listBrowser,
    3, listBrowser_termnames
)

# PORT: listbrowser.c makeClassListBrowser
@pce function makeClassListBrowser(class::Class)::status
    declareClass(class, listBrowser_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadListBrowser), SendFunc(storeListBrowser))
    setRedrawFunctionClass(class, SendFunc(RedrawAreaListBrowser))
    delegateClass(class, NAME_dict)

    return SUCCEED
end
