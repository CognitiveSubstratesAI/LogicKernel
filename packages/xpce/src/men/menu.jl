# UPSTREAM: swipl-devel packages/xpce/src/men/menu.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static variable of menu.c."
mutable struct menu_state
    GESTURE_menu::PceAny
end
const S_menu = menu_state(nothing)

# PORT: menu.c is_cycle_menu
"A cycle menu shows only the selection, in a combo box. ->kind is the authority; <-feedback is kept consistent."
@inline is_cycle_menu(m)::Bool = m.kind == NAME_cycle

# PORT: menu.c initialiseMenu
@pce function initialiseMenu(m::Menu, name::Name, kind::Name, msg::Code)::status
    createDialogItem(m, name)

    @assign m message msg
    @assign m members newObject(GD.ClassChain)
    @assign m multiple_selection OFF

    @assign m preview NIL
    @assign m focus_item NIL

    @assign m columns ONE
    @assign m max_value_width NIL

    @assign m left_offset ZERO
    @assign m right_offset ZERO
    @assign m label_area NIL
    @assign m item_offset newObject(GD.ClassPoint)
    @assign m item_size newObject(GD.ClassSize)
    obtainClassVariablesObject(m)

    isDefault(kind) && (kind = Name(getClassVariableValueObject(m, NAME_kind)))
    kindMenu(m, kind)

    return requestComputeGraphical(m, NAME_assignAccelerators)
end

# PORT: menu.c unlinkMenu
@pce function unlinkMenu(m::Menu)::status
    if notNil(m.members)               # <-members is @nil if ->initialise failed: a failed
        @for_cell cell m.members begin # ->initialise is still followed by ->unlink
            mi = MenuItem(cell.value)

            @assign mi menu NIL
            # A pull-right of the item refers back to it through <-context.  That cycle keeps
            # the item alive; break it so the item, and with it the pull-right, is freed.  See
            # unlinkMenuItem().
            if notNil(mi.popup) && mi.popup.context == mi
                @assign mi.popup context NIL
            end
        end
        clearChain(m.members)
    end

    return unlinkDialogItem(m)
end

# ── COMPUTING ────────────────────────────────────────────────────────────────────────

# PORT: menu.c rows_and_cols
@pce function rows_and_cols(m::Menu, rows::Ref{Int}, cols::Ref{Int})::Nothing
    size = valInt(getSizeChain(m.members))

    cols[] = valInt(m.columns)
    cols[] = min(cols[], size)
    rows[] = cols[] == 0 ? 0 : div(size + cols[] - 1, cols[])

    @DEBUG NAME_columns Cprintf("%d rows; %d cols\n", rows[], cols[])
end

# PORT: menu.c x_gap
@pce function x_gap(m::Menu)::Int
    iw = valInt(m.item_size.w)
    gx = valInt(m.gap.w)
    vw = valInt(m.value_width)
    gap = iw + gx > vw ? gx : vw - iw

    return gap == 0 ? -valInt(m.pen) : gap
end

# PORT: menu.c y_gap
@pce function y_gap(m::Menu)::Int
    gap = valInt(m.gap.h)

    return gap == 0 ? -valInt(m.pen) : gap
end

# PORT: menu.c area_menu_item
@pce function area_menu_item(
    m::Menu, mi::MenuItem, x::Ref{Int}, y::Ref{Int}, w::Ref{Int}, h::Ref{Int}
)::Nothing
    w[] = valInt(m.item_size.w)
    h[] = valInt(m.item_size.h)

    x[] = valInt(m.item_offset.x) + valInt(m.margin)
    y[] = valInt(m.item_offset.y)

    if !is_cycle_menu(m)
        index = valInt(getIndexChain(m.members, mi)) - 1             # 0-based
        rows, cols = Ref(0), Ref(0)
        gx = x_gap(m)
        gy = y_gap(m)

        w[] += gx                      # when pen != 0 or box feedback
        h[] += gy

        rows_and_cols(m, rows, cols)
        if m.layout == NAME_horizontal
            x[] += rem(index, rows[]) * w[]
            y[] += div(index, rows[]) * h[]
        else
            x[] += div(index, rows[]) * w[]
            y[] += rem(index, rows[]) * h[]
        end
    end
end

# PORT: menu.c computeLabelMenu
@pce function computeLabelMenu(m::Menu)::status
    obtainClassVariablesObject(m)
    if isDefault(m.show_label)
        @assign m show_label getClassVariableValueObject(m, NAME_showLabel)
    end

    if m.show_label == ON
        rw, rh = Ref(0), Ref(0)

        isNil(m.label_area) && @assign m label_area newObject(GD.ClassArea)

        dia_label_size(m, rw, rh, nothing)
        w = rw[] + valInt(getAvgCharWidthFont(m.label_font))
        setArea(m.label_area, DEFAULT, DEFAULT, toInt(w), toInt(rh[]))

        iox = w                        # label left of the (first) item
        ioy = 0
    else
        @assign m label_area NIL
        iox = ioy = 0
    end

    if notDefault(m.label_width) && valInt(m.label_width) > iox
        iox = valInt(m.label_width)
    end

    @assign m.item_offset x toInt(iox)
    @assign m.item_offset y toInt(ioy)

    return SUCCEED
end

# PORT: menu.c is_markup_label
"A label that is a markup object is laid out by Pango, see class markup and r_markup()."
@inline is_markup_label(mi)::Bool = instanceOfObject(mi.label, GD.ClassMarkup)

# PORT: menu.c markup_spec_menu_item
"C fills the struct of its caller; here it is the result. If `width` > 0, a longer label ends in an ellipsis."
@pce function markup_spec_menu_item(m::Menu, mi::MenuItem, width::Float64)::markup_spec
    return markup_spec(
        CharArray(mi.label),
        getFontMenuItemMenu(m, mi),
        width,
        NAME_left,
        false,
        width > 0.0 ? NAME_end : NAME_none,
        0.0,
        !(mi.active == ON && m.active == ON),
        0
    )
end

# PORT: menu.c markup_size_menu_item
@pce function markup_size_menu_item(
    m::Menu, mi::MenuItem, w::Ref{Int}, h::Ref{Int}
)::Nothing
    mw, mh = Ref(0.0), Ref(0.0)

    s = markup_spec_menu_item(m, mi, 0.0)
    r_markup_extents(s, mw, mh)
    w[] = unsafe_trunc(Int, mw[] + 0.999)
    h[] = unsafe_trunc(Int, mh[] + 0.999)
end

# PORT: menu.c size_menu_item
@pce function size_menu_item(m::Menu, mi::MenuItem, w::Ref{Int}, h::Ref{Int})::Nothing
    if instanceOfObject(mi.label, GD.ClassImage)
        image = Image(mi.label)

        w[] = valInt(image.size.w)
        h[] = valInt(image.size.h)
    elseif is_markup_label(mi)
        f = getFontMenuItemMenu(m, mi)

        markup_size_menu_item(m, mi, w, h)
        w[] += valInt(getAvgCharWidthFont(f))
    elseif isName(mi.label)
        f = getFontMenuItemMenu(m, mi)
        fw = valInt(getAvgCharWidthFont(f))

        str_size(CharArray(mi.label).data, f, w, h)
        w[] += fw
    else
        w[] = h[] = 0
    end
end

# PORT: menu.c cycle_marker_width
"The width of the chevron area at the right of a `cycle` menu"
@pce function cycle_marker_width(m::Menu)::Int
    return unsafe_trunc(Int, valNum(getExFont(m.value_font)) * 2.5 + 0.5)
end

# PORT: menu.c computeItemsMenu
@pce function computeItemsMenu(m::Menu)::status
    w = h = 0
    iw, ih = Ref(0), Ref(0)
    rm = lm = 0
    border = valInt(m.border)
    popup = instanceOfObject(m, GD.ClassPopup) ? 0 : 1

    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        size_menu_item(m, mi, iw, ih)
        w = max(w, iw[])
        h = max(h, ih[])

        if notNil(mi.popup)
            popup += 1                 # C: `!popup++`, true for the first one
            if popup == 1
                pw, ph = Ref(0.0), Ref(0.0)

                compute_popup_indicator(m, mi, pw, ph)
                rm = unsafe_trunc(Int, max(rm, pw[] + border))
            end
        end
    end

    w += 2 * border
    h += 2 * border

    if is_cycle_menu(m)
        lm = div(valInt(getExFont(m.value_font)), 2)
        rm = cycle_marker_width(m)
        h += 4
    elseif m.kind == NAME_choice
        ex = valInt(getExFont(m.value_font))

        lm = rm = ex                   # room inside the box of an item
        h += 4
    elseif notNil(m.on_image) || notNil(m.off_image)
        mw = max(mark_width(m, m.on_image), mark_width(m, m.off_image))
        mh = max(mark_height(m, m.on_image), mark_height(m, m.off_image))

        lm = mw + 4
        h = max(h, mh + 2 * border)
    end

    if isDefault(m.accelerator_font)
        @assign m accelerator_font getClassVariableValueObject(m, NAME_acceleratorFont)
    end

    if notNil(m.accelerator_font)
        am = 0
        f = m.accelerator_font

        @for_cell cell m.members begin
            mi = MenuItem(cell.value)

            if isName(mi.accelerator)
                aw, ah = Ref(0), Ref(0)

                str_size(mi.accelerator.data, f, aw, ah)
                am = max(am, aw[])
            end
        end

        rm += am + valInt(getAvgCharWidthFont(f))
    end

    w += lm + rm
    if is_cycle_menu(m) && notNil(m.max_value_width)
        w = max(lm + rm, min(w, valInt(m.max_value_width)))
    end

    @assign m.item_size w toInt(w)
    @assign m.item_size h toInt(h)
    @assign m right_offset toInt(rm)
    @assign m left_offset toInt(lm)

    return SUCCEED
end

# PORT: menu.c computeMenu
@pce function computeMenu(m::Menu)::status
    if notNil(m.request_compute)
        if m.request_compute == NAME_assignAccelerators
            sendPCE(m, NAME_assignAccelerators)
        end
        m.multiple_selection == OFF && ensureSingleSelectionMenu(m)

        computeLabelMenu(m)
        computeItemsMenu(m)

        if m.show_label == ON
            a = m.label_area

            if valInt(m.item_size.h) > valInt(a.h)
                @assign a h m.item_size.h                  # centre on the first item
            end

            x = valInt(a.x)
            y = valInt(a.y)
            w = valInt(a.w)
            h = valInt(a.h)
        else
            x = y = w = h = 0
        end

        ix = valInt(m.item_offset.x)
        iy = valInt(m.item_offset.y)

        if is_cycle_menu(m)
            iw = valInt(m.item_size.w)
            ih = valInt(m.item_size.h)
            iw = max(iw, valInt(m.value_width))
        else
            rows, cols = Ref(0), Ref(0)
            pen = valInt(m.pen)

            rows_and_cols(m, rows, cols)
            if m.layout == NAME_horizontal
                iw = rows[] * (valInt(m.item_size.w) + x_gap(m)) + pen
                ih = cols[] * (valInt(m.item_size.h) + y_gap(m)) + pen
            else
                iw = cols[] * (valInt(m.item_size.w) + x_gap(m)) + pen
                ih = rows[] * (valInt(m.item_size.h) + y_gap(m)) + pen
            end
        end

        iw += 2 * valInt(m.margin)

        aw = max(x + w, ix + iw)
        ah = max(y + h, iy + ih)

        @CHANGING_GRAPHICAL m begin
            @assign m.area w toInt(aw)
            @assign m.area h toInt(ah)
            changedEntireImageGraphical(m)
        end

        @assign m request_compute NIL
    end

    return SUCCEED
end

# PORT: menu.c getReferenceMenu
@pce function getReferenceMenu(m::Menu)::Union{Nothing, Point}
    ref::PceAny = getReferenceDialogItem(m)

    if ref === nothing
        ComputeGraphical(m)

        if m.show_label == ON
            h = valInt(m.label_area.h)
            fh = valInt(getHeightFont(m.label_font))
            ascent = valInt(getAscentFont(m.label_font))
            ry = div(h - fh, 2) + ascent
        else
            first = getHeadChain(m.members)

            if first !== nothing &&
                instanceOfObject(MenuItem(first).label, GD.ClassCharArray)
                mi = MenuItem(first)
                f = getFontMenuItemMenu(m, mi)
                vw, vh = Ref(0), Ref(0)
                ih = valInt(m.item_size.h)

                if is_markup_label(mi)
                    markup_size_menu_item(m, mi, vw, vh)
                else
                    str_size(CharArray(mi.label).data, f, vw, vh)
                end
                vy = if m.vertical_format == NAME_top
                    0
                elseif m.vertical_format == NAME_center
                    div(ih - vh[], 2)
                else
                    ih - vh[]
                end
                ry = vy + valInt(getAscentFont(f))
            else
                ry = valInt(m.item_offset.y) + valInt(m.item_size.h)
            end
        end

        ref = answerObject(GD.ClassPoint, ZERO, toInt(ry))
    end

    return ref
end

# ── CHANGES ──────────────────────────────────────────────────────────────────────────

# PORT: menu.c ChangedItemMenu
@pce function ChangedItemMenu(m::Menu, mi::MenuItem)::status
    x, y, w, h = Ref(0), Ref(0), Ref(0), Ref(0)

    computeMenu(m)
    area_menu_item(m, mi, x, y, w, h)
    return changedImageGraphical(m, toInt(x[]), toInt(y[]), toInt(w[]), toInt(h[]))
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# PORT: menu.c item_mark_y
@pce function item_mark_y(m::Menu, y::Int, h::Int, mh::Int)::Int
    m.vertical_format == NAME_top && return y
    m.vertical_format == NAME_center && return y + div(h - mh, 2)

    return y + (h - mh)
end

# PORT: menu.c compute_popup_indicator
@pce function compute_popup_indicator(
    m::Menu, mi::MenuItem, w::Ref{Float64}, h::Ref{Float64}
)::status
    if notNil(mi.popup)
        ex = valNum(getExFont(m.label_font))

        w[] = ex + 4
        h[] = w[]

        return SUCCEED
    end

    w[] = h[] = 0

    return FAIL
end

# PORT: menu.c popup_indicator_width
@pce function popup_indicator_width(m::Menu, mi::MenuItem)::Int
    iw, ih = Ref(0.0), Ref(0.0)

    compute_popup_indicator(m, mi, iw, ih)

    return unsafe_trunc(Int, iw[] + 0.5)
end

# PORT: menu.c draw_popup_indicator
"`x`, `y`, `w` and `h` are the area of the menu item, `b` is the border."
@pce function draw_popup_indicator(
    m::Menu, mi::MenuItem, x::Int, y::Int, w::Int, h::Int, b::Int
)::Nothing
    riw, rih = Ref(0.0), Ref(0.0)

    instanceOfObject(m, GD.ClassPopup) || return nothing

    compute_popup_indicator(m, mi, riw, rih)
    iw, ih = riw[], rih[]
    iy = if m.vertical_format == NAME_top
        Float64(y)
    elseif m.vertical_format == NAME_center
        y + (h - ih) / 2
    else
        y + h - ih
    end
    ix = x + w - b - iw

    # Windows style ">" chevron
    cw = iw * 0.35
    ch = ih * 0.55
    cx = ix + (iw - cw) / 2
    cy = iy + (ih - ch) / 2
    pen = r_thickness(max(1.0, ih / 8.0))
    r_dash(NAME_none)
    r_line(cx, cy, cx + cw, cy + ch / 2)
    r_line(cx + cw, cy + ch / 2, cx, cy + ch)
    r_thickness(pen)
end

# PORT: menu.c indicator_size
"Size of the radio button or check box of a marked menu. By default it scales with the value font."
@pce function indicator_size(m::Menu)::Int
    sz = getClassVariableValueObject(m, NAME_indicatorSize)

    isInteger(sz) && return valInt(sz)

    return max(10, div(valInt(getHeightFont(m.value_font)) * 4, 5))
end

# PORT: menu.c mark_width
@pce function mark_width(m::Menu, mark::PceAny)::Int
    instanceOfObject(mark, GD.ClassImage) && return valInt(Image(mark).size.w)
    mark == NAME_marked && return indicator_size(m)

    return 0
end

# PORT: menu.c mark_height
@pce function mark_height(m::Menu, mark::PceAny)::Int
    instanceOfObject(mark, GD.ClassImage) && return valInt(Image(mark).size.h)

    return indicator_size(m)
end

# PORT: menu.c segment_radius
"Radius of the track and the item boxes of a `choice` menu"
@pce function segment_radius(m::Menu)::Int
    return min(6, div(valInt(m.item_size.h), 3))
end

# PORT: menu.c draw_cycle_face
"""
The face of a `cycle` menu: a flat rounded box as a button, with a chevron at the right. It looks pressed while its list
is shown and shows the keyboard focus by a wider border in the accent colour.
"""
@pce function draw_cycle_face(m::Menu, x::Int, y::Int, w::Int, h::Int)::Nothing
    pen = 1
    rm = cycle_marker_width(m)
    ex = valNum(getExFont(m.value_font))
    cw = ex * 0.9

    if completerShownDialogItem(m)
        fill = getClassVariableValueObject(m, NAME_segmentPressed)
    else
        fill = getClassVariableValueObject(m, NAME_segmentBackground)
    end
    if hasInputFocusDialogItem(m)
        border = getClassVariableValueObject(m, NAME_accentColour)
        pen = 2
    else
        border = getClassVariableValueObject(m, NAME_segmentBorder)
    end

    m.active == OFF && r_push_group()
    old = r_colour(border)
    r_thickness(pen)
    r_dash(NAME_none)
    r_smooth_box(x, y, w, h, segment_radius(m), fill)
    m.active == OFF && r_pop_group_with_alpha(INACTIVE_ALPHA)
    r_colour(m.active == ON ? old : ws_3d_grey())          # as the label
    r_chevron(
        x + w - rm + (rm - cw) / 2.0 - ex * 0.3, y + (h - cw / 2.0) / 2.0,
        cw, max(1.5, ex / 5.0)
    )
    r_thickness(1)
    r_colour(old)
end

# PORT: menu.c draw_check_stroke
@pce function draw_check_stroke(x::Float64, y::Float64, d::Float64)::Nothing
    pts = fpoint[
        fpoint(x + d * 0.24, y + d * 0.52),
        fpoint(x + d * 0.43, y + d * 0.71),
        fpoint(x + d * 0.77, y + d * 0.31)
    ]

    r_thickness(max(1.5, d / 8.0))
    r_polygon(pts, 3, false)
end

# PORT: menu.c draw_indicator
"""
Draw the standard indicator: a radio button for a single selection menu, a check box for multiple selection and just a
check mark in a popup. `hot` is used while the user presses the item.
"""
@pce function draw_indicator(
    m::Menu, x::Int, y::Int, d::Int, selected::Bool, hot::Bool, fg::PceAny
)::Nothing
    accent = getClassVariableValueObject(m, NAME_accentColour)
    old = r_current_colour()

    r_dash(NAME_none)
    if instanceOfObject(m, GD.ClassPopup)
        if selected
            r_colour(fg)
            draw_check_stroke(x, y, d)
        end
    else
        border = hot ? accent : getClassVariableValueObject(m, NAME_indicatorBorder)
        bg = getClassVariableValueObject(m, NAME_indicatorBackground)
        mark = getClassVariableValueObject(m, NAME_selectedForeground)

        if m.multiple_selection == ON
            if selected
                r_thickness(0)
                r_smooth_box(x, y, d, d, d / 5.0, accent)
                r_colour(mark)
                draw_check_stroke(x, y, d)
            else
                r_thickness(1)
                r_colour(border)
                r_smooth_box(x, y, d, d, d / 5.0, bg)
            end
        else
            if selected
                dd = d * 0.4

                r_thickness(0)
                r_arc(x, y, d, d, 0, 360, NAME_none, accent)
                r_arc(x + (d - dd) / 2, y + (d - dd) / 2, dd, dd, 0, 360, NAME_none, mark)
            else
                r_thickness(1)
                r_colour(border)
                r_arc(x, y, d, d, 0, 360, NAME_none, bg)
            end
        end
    end
    r_thickness(1)
    r_colour(old)
end

# PORT: menu.c draw_separator
@pce function draw_separator(m::Menu, x1::Int, y1::Int, x2::Int, y2::Int)::Nothing
    old = r_colour(getClassVariableValueObject(m, NAME_segmentBorder))

    r_thickness(1)
    r_dash(NAME_none)
    r_line(x1, y1, x2, y2)
    r_colour(old)
end

# PORT: menu.c label_room
"The width available for the label of an item"
@pce function label_room(m::Menu, mi::MenuItem, w::Int)::Int
    f = getFontMenuItemMenu(m, mi)
    b = valInt(m.border)

    return w - (valInt(m.left_offset) + valInt(m.right_offset)) - 2 * b -
           valInt(getAvgCharWidthFont(f))
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: menu.c label_shown
"""
A cycle menu may be narrower than its labels, see ->max_value_width. label_shown() puts the label of `mi` as we show it in `buf`,
which must be wide and have room for one more character than the label, and returns true if it ends in an ellipsis. A markup label
gets the ellipsis from Pango, so `buf` may be NULL for it.
"""
@pce function label_shown(m::Menu, mi::MenuItem, buf::Union{Nothing, PceString})::Bool
    if is_cycle_menu(m) && notNil(m.max_value_width) && is_markup_label(mi)
        w, h = Ref(0), Ref(0)          # Pango adds the ellipsis

        markup_size_menu_item(m, mi, w, h)
        return w[] > label_room(m, mi, valInt(m.item_size.w))
    end
    if is_cycle_menu(m) && notNil(m.max_value_width) &&
        instanceOfObject(mi.label, GD.ClassCharArray)
        s = CharArray(mi.label).data
        tmp = buf === nothing ? LocalString(true, s.s_size + 1) : buf

        return str_ellipsize(
            s, getFontMenuItemMenu(m, mi), label_room(m, mi, valInt(m.item_size.w)),
            NAME_end, tmp
        )
    end

    return false
end

# PORT: menu.c RedrawMenuItem
@pce function RedrawMenuItem(
    m::Menu, mi::MenuItem, x::Int, y::Int, w::Int, h::Int
)::status
    b = valInt(m.border)
    lm = valInt(m.left_offset)
    rm = valInt(m.right_offset)
    leftmark::PceAny = NIL
    pen = valInt(m.pen)
    radius = 0
    fill::PceAny = NIL
    colour::PceAny = mi.colour
    active = mi.active == ON && m.active == ON
    lblflags = active ? 0 : LABEL_INACTIVE
    is_popup = instanceOfObject(m, GD.ClassPopup)
    saved = r_current_colour()

    @DEBUG NAME_menu Cprintf("Redraw %s at %d %d %d %d\n", pp(mi.value), x, y, w, h)

    if mi.active == OFF
        c2 = getClassVariableValueObject(m, NAME_inactiveColour)

        c2 !== nothing && notNil(c2) && (colour = c2)

        r_colour(colour)
    end

    if m.kind == NAME_choice           # the box of one item
        bg::PceAny = NIL

        if mi.selected == ON
            bg = getClassVariableValueObject(m, NAME_accentColour)
            colour = getClassVariableValueObject(m, NAME_selectedForeground)
        elseif m.preview == mi
            bg = getClassVariableValueObject(m, NAME_segmentPressed)
        end

        if notNil(bg)
            r = segment_radius(m) - 1

            active || r_push_group()
            r_thickness(0)
            r_smooth_box(x + 2, y + 2, w - 4, h - 4, r, bg)
            active || r_pop_group_with_alpha(INACTIVE_ALPHA)
            r_thickness(1)
        end
    elseif m.preview == mi && is_popup
        if m.preview_feedback == NAME_colour
            fg = getClassVariableValueObject(m, NAME_selectedForeground)
            sbg = getClassVariableValueObject(m, NAME_selectedBackground)
            mx = valInt(m.margin) + 1

            r_thickness(0)
            r_smooth_box(x + mx, y + 1, w - 2 * mx, h - 2, 4, sbg)
            r_thickness(1)
            colour = fg
            r_colour(fg)
        else
            if m.preview_feedback == NAME_box
                pen += 1
            elseif m.preview_feedback == NAME_roundedBox
                radius = 10
                pen += 1
            elseif m.preview_feedback == NAME_invertedRoundedBox
                fill = GD.BLACK_COLOUR
                radius = 10
            end
        end
    end

    if mi.end_group == ON
        if m.layout == NAME_vertical
            draw_separator(m, x + b, y + h - 1, x + w - b, y + h - 1)
        else
            draw_separator(m, x + w - 1, y + b, x + w - 1, y + h - b)
        end
    end

    if pen != 0 || notNil(fill)
        r_thickness(pen)
        r_dash(m.texture)
        r_box(x, y, w, h, radius, fill)
        notNil(fill) && r_swap_background_and_foreground()
    end

    notNil(mi.popup) && draw_popup_indicator(m, mi, x, y, w, h, b)

    if m.kind != NAME_choice && !is_cycle_menu(m)
        leftmark = mi.selected == ON ? m.on_image : m.off_image
    end

    if notNil(leftmark)
        mw = mark_width(m, leftmark)
        mh = mark_height(m, leftmark)
        my = item_mark_y(m, y, h, mh)

        !active && !is_popup && r_push_group()
        if instanceOfObject(leftmark, GD.ClassImage)
            r_image(leftmark, 0, 0, x + b, my, mw, mh)
        else
            draw_indicator(
                m, x + b, my, mw, mi.selected == ON, m.preview == mi,
                isDefault(colour) ? r_current_colour() : colour
            )
        end
        !active && !is_popup && r_pop_group_with_alpha(INACTIVE_ALPHA)
    end

    if notNil(m.accelerator_font) && isName(mi.accelerator)
        f = m.accelerator_font
        fw = valInt(getAvgCharWidthFont(f))
        old::PceAny = nothing

        notDefault(m.accelerator_colour) && (old = r_colour(m.accelerator_colour))
        str_label(
            mi.accelerator.data, 0, f, x, y, w - fw, h,
            NAME_right, m.vertical_format, lblflags
        )
        old !== nothing && r_colour(old)
    end

    ix = x + lm
    iw = w - (lm + rm)
    iy = y
    ih = h

    if isDefault(colour) && is_cycle_menu(m)
        c2 = getClassVariableValueObject(m, NAME_textColour)
        instanceOfObject(c2, GD.ClassColour) && (colour = c2)
    end
    notDefault(colour) && r_colour(colour)
    notDefault(mi.background) && r_fill(ix, iy, iw, ih, mi.background)

    ix += b
    iy += b
    iw -= 2 * b
    ih -= 2 * b

    if is_markup_label(mi)
        f = getFontMenuItemMenu(m, mi)
        fw = valInt(getAvgCharWidthFont(f))
        room = iw - fw
        rmw, rmh = Ref(0), Ref(0)

        markup_size_menu_item(m, mi, rmw, rmh)
        lw, lh = rmw[], rmh[]          # C: mw and mh
        s = markup_spec_menu_item(m, mi, lw > room ? Float64(room) : 0.0)
        s.accelerator =
            if instanceOfObject(m, GD.ClassPopup) &&
                getAttributeObject(m, NAME_keyboard) !== nothing
                accelerator_key(mi.mnemonic)
            else
                accelerator_code(mi.mnemonic)
            end
        lw > room && (lw = room)
        lx = ix + div(fw, 2)           # C: mx and my
        if m.format == NAME_center
            lx += div(room - lw, 2)
        elseif m.format == NAME_right
            lx += room - lw
        end
        ly = iy
        if m.vertical_format == NAME_center
            ly += div(ih - lh, 2)
        elseif m.vertical_format != NAME_top
            ly += ih - lh
        end
        r_markup(s, lx, ly)
    elseif instanceOfObject(mi.label, GD.ClassCharArray)
        f = getFontMenuItemMenu(m, mi)
        fw = valInt(getAvgCharWidthFont(f))
        str = CharArray(mi.label).data
        buf = LocalString(true, str.s_size + 1)

        label_shown(m, mi, buf) && (str = buf)         # label followed by an ellipsis

        acc =
            if instanceOfObject(m, GD.ClassPopup) &&
                getAttributeObject(m, NAME_keyboard) !== nothing
                accelerator_key(mi.mnemonic)
            else
                accelerator_code(mi.mnemonic)
            end
        str_label(
            str, acc, f, ix + div(fw, 2), iy, iw - fw, ih,
            m.format, m.vertical_format, lblflags
        )
    elseif instanceOfObject(mi.label, GD.ClassImage)
        image = Image(mi.label)

        bw = valInt(image.size.w)
        bh = valInt(image.size.h)
        bx = if m.format == NAME_left
            ix
        elseif m.format == NAME_center
            ix + div(iw - bw, 2)
        else
            ix + iw - bw
        end
        by = if m.vertical_format == NAME_top
            iy
        elseif m.vertical_format == NAME_center
            iy + div(ih - bh, 2)
        else
            iy + ih - bh
        end

        r_image(mi.label, 0, 0, bx, by, bw, bh)
    end

    notNil(fill) && r_swap_background_and_foreground()

    r_colour(saved)

    if has_focus_ring(m) && hasInputFocusDialogItem(m) && getFocusItemMenu(m) == mi
        draw_focus_ring(m, mi, x, y, w, h)
    end

    return SUCCEED
end

# PORT: menu.c draw_choice_track
"The track of a `choice` menu: a rounded box around all items."
@pce function draw_choice_track(m::Menu, x::Int, y::Int, w::Int, h::Int)::Nothing
    bg = getClassVariableValueObject(m, NAME_segmentBackground)
    old = r_colour(getClassVariableValueObject(m, NAME_segmentBorder))

    m.active == OFF && r_push_group()
    r_thickness(1)
    r_dash(NAME_none)
    r_smooth_box(x, y, w, h, segment_radius(m), bg)
    m.active == OFF && r_pop_group_with_alpha(INACTIVE_ALPHA)
    r_colour(old)
end

# PORT: menu.c draw_choice_separator
"Separate two adjacent items of a `choice` menu, unless one of them is filled."
@pce function draw_choice_separator(
    m::Menu, prev::MenuItem, px::Int, py::Int, mi::MenuItem, x::Int, y::Int, w::Int, h::Int
)::Nothing
    if prev.selected == ON || mi.selected == ON || m.preview == prev || m.preview == mi
        return nothing
    end

    if py == y && px < x
        draw_separator(m, x, y + div(h, 4), x, y + h - div(h, 4))
    elseif px == x && py < y
        draw_separator(m, x + div(w, 8), y, x + w - div(w, 8), y)
    end
end

# PORT: menu.c draw_popup_frame
"""
The frame of a popup: a flat outline in the class variable border_colour with corners rounded by the class variable
radius. The corners outside it are made transparent, so the popup window is rounded too. This is done after every redraw,
as highlighting an item paints into the corners. Without a compositor the window cannot be transparent and the corners
are square (see ws_rounded_popups()).
"""
@pce function draw_popup_frame(m::Menu, x::Int, y::Int, w::Int, h::Int)::Nothing
    fr = getFrameGraphical(m)
    ri = getClassVariableValueObject(m, NAME_radius)
    c = getClassVariableValueObject(m, NAME_borderColour)
    r = ri !== nothing && isInteger(ri) && ws_rounded_popups(fr) ? valInt(ri) : 0
    s = popupShadow(m, fr)

    if s !== nothing                   # the margin around me holds
        sm = extentShadow(s)           # the shadow

        r_clear_outside(x - sm, y - sm, w + 2 * sm, h + 2 * sm, x, y, w, h, r)
        r_drop_shadow(s, NAME_box, x, y, w, h, r)
    end

    old = r_colour(c !== nothing && instanceOfObject(c, GD.ClassColour) ? c : DEFAULT)
    r_thickness(1)
    r_dash(NAME_none)
    r_rounded_frame(x, y, w, h, r, s !== nothing ? NIL : DEFAULT)
    r_colour(old)
end

# PORT: menu.c RedrawAreaMenu
@pce function RedrawAreaMenu(m::Menu, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    gx = x_gap(m)
    gy = y_gap(m)
    z = getClassVariableValueObject(m, NAME_elevation)

    initialiseDeviceGraphical(m, rx, ry, rw, rh)
    x, y, w, h = NormaliseArea(rx[], ry[], rw[], rh[])

    if m.show_label == ON
        flags = m.active == ON ? 0 : LABEL_INACTIVE
        lw = isDefault(m.label_width) ? valInt(m.label_area.w) : valInt(m.label_width)
        lw -= valInt(getAvgCharWidthFont(m.label_font))

        RedrawLabelDialogItem(
            m, accelerator_code(m.accelerator),
            x + valInt(m.label_area.x), y + valInt(m.label_area.y),
            lw, valInt(m.label_area.h), m.label_format, m.vertical_format, flags
        )
    end

    bx = cx = x + valInt(m.item_offset.x)
    by = cy = y + valInt(m.item_offset.y)
    iw = valInt(m.item_size.w)
    ih = valInt(m.item_size.h)

    if is_cycle_menu(m)
        sel = getItemSelectionMenu(m)

        iw = max(iw, valInt(m.value_width))
        draw_cycle_face(m, cx, by, iw, ih)

        sel !== nothing && RedrawMenuItem(m, sel, cx, cy, iw, ih)
    else
        rrows, rcols = Ref(0), Ref(0)
        n = 1
        prev::Union{Nothing, MenuItem} = nothing
        px = py = 0

        ax = valInt(a.x)
        ay = valInt(a.y)
        aw = valInt(a.w)
        ah = valInt(a.h)
        ax += x - valInt(m.area.x)
        ay += y - valInt(m.area.y)
        rows_and_cols(m, rrows, rcols)
        rows, cols = rrows[], rcols[]

        if z !== nothing && notNil(z) && !instanceOfObject(m, GD.ClassPopup)
            r_3d_box(cx, cy, w - (cx - x), h - (cy - y), 0, z, true)
        end
        cx += valInt(m.margin)
        bx = cx

        if m.pen != ZERO
            iw += gx + 1
            ih += gy + 1
            gx = gy = -1
        end

        if m.kind == NAME_choice && rows > 0
            if m.layout == NAME_horizontal
                tw = rows * (iw + gx) - gx
                th = cols * (ih + gy) - gy
            else
                tw = cols * (iw + gx) - gx
                th = rows * (ih + gy) - gy
            end
            draw_choice_track(m, cx, cy, tw, th)
        end

        @for_cell cell m.members begin
            mi = MenuItem(cell.value)

            if OverlapArea(ax, ay, aw, ah, cx, cy, iw, ih)
                if prev !== nothing && m.kind == NAME_choice
                    draw_choice_separator(m, prev, px, py, mi, cx, cy, iw, ih)
                end
                RedrawMenuItem(m, mi, cx, cy, iw, ih)
            end
            prev = mi
            px = cx
            py = cy

            if m.layout == NAME_vertical
                if rows == 1 || (n > 1 && rem(n, rows) == 0)
                    cy = by
                    cx += iw + gx
                else
                    cy += ih + gy
                end
            else
                if rows == 1 || (n > 1 && rem(n, rows) == 0)
                    cx = bx
                    cy += ih + gy
                else
                    cx += iw + gx
                end
            end
            n += 1
        end

        instanceOfObject(m, GD.ClassPopup) && draw_popup_frame(m, x, y, w, h)
    end

    return RedrawAreaGraphical(m, a)
end

# ── COMPUTING ────────────────────────────────────────────────────────────────────────

# PORT: menu.c getFontMenuItemMenu
@pce function getFontMenuItemMenu(m::Menu, mi::MenuItem)::FontObj
    notDefault(mi.font) && return mi.font

    return m.value_font
end

# PORT: menu.c getLabelWidthMenu
@pce function getLabelWidthMenu(m::Menu)::PceInt
    ComputeGraphical(m)

    return m.show_label == ON ? m.label_area.w : ZERO
end

# PORT: menu.c labelWidthMenu
@pce function labelWidthMenu(m::Menu, w::PceInt)::status
    return assignGraphical(m, NAME_labelWidth, w)
end

# ── EVENT HANDLING ───────────────────────────────────────────────────────────────────

# PORT: menu.c statusMenu
@pce function statusMenu(m::Menu, stat::Name)::status
    @assign m status stat

    return SUCCEED
end

# PORT: menu.c getItemFromEventMenu
@pce function getItemFromEventMenu(m::Menu, ev::EventObj)::Union{Nothing, MenuItem}
    X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
    rows, cols = Ref(0), Ref(0)

    rows_and_cols(m, rows, cols)

    ComputeGraphical(m)
    get_xy_event(ev, m, ON, X, Y)
    x = valInt(X[]) - valInt(m.item_offset.x)
    y = valInt(Y[]) - valInt(m.item_offset.y)
    (x < 0 || y < 0) && return nothing
    @DEBUG NAME_event Cprintf("event at %d,%d\n", x, y)

    x = div(x, valInt(m.item_size.w) + x_gap(m))
    y = div(y, valInt(m.item_size.h) + y_gap(m))
    @DEBUG NAME_event Cprintf("item at %d,%d; rows = %d\n", x, y, rows[])

    if m.layout == NAME_horizontal
        index = x + y * rows[] + 1
    else
        index = y + x * rows[] + 1
    end

    return getNth1Chain(m.members, toInt(index))
end

# ── KEYBOARD ─────────────────────────────────────────────────────────────────────────

# Marked and choice menus can be operated from the keyboard.  The arrow keys move between the
# items: in a single selection menu they move the selection, in a multiple selection menu the
# focus item, which Space toggles.  The focus item is shown with a ring.

# PORT: menu.c has_focus_ring
@pce function has_focus_ring(m::Menu)::Bool
    return (m.kind == NAME_marked || m.kind == NAME_choice) &&
           !instanceOfObject(m, GD.ClassPopup)
end

# PORT: menu.c getFocusItemMenu
@pce function getFocusItemMenu(m::Menu)::Union{Nothing, MenuItem}
    first::Union{Nothing, MenuItem} = nothing

    if notNil(m.focus_item) && m.focus_item.menu == m && m.focus_item.active == ON
        return m.focus_item
    end

    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        if mi.active == ON
            mi.selected == ON && return mi
            first === nothing && (first = mi)
        end
    end

    return first
end

# PORT: menu.c focusItemMenu
@pce function focusItemMenu(m::Menu, mi::MenuItem)::status
    if m.focus_item != mi
        old = m.focus_item

        @assign m focus_item mi
        notNil(old) && old.menu == m && ChangedItemMenu(m, old)
        notNil(mi) && ChangedItemMenu(m, mi)
    end

    return SUCCEED
end

# PORT: menu.c neighbour_item
"The active item before or after `from` or NULL if there is none."
@pce function neighbour_item(m::Menu, from::MenuItem, dir::Name)::Union{Nothing, MenuItem}
    prev::Union{Nothing, MenuItem} = nothing
    found = false

    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        if found
            mi.active == ON && return mi
            continue
        end
        if mi == from
            dir == NAME_backwards && return prev
            found = true
            continue
        end
        mi.active == ON && (prev = mi)
    end

    return nothing
end

# PORT: menu.c keyboardEventCycleMenu
"""
A cycle menu is a combo box: as on Windows, Gnome and MacOS, Up and Down select the previous or next value and Space,
Alt-Down and F4 open the list. Return is left to the default button.
"""
@pce function keyboardEventCycleMenu(m::Menu, ev::EventObj)::status
    mods = valInt(ev.buttons) & (BUTTON_control | BUTTON_meta | BUTTON_gui)
    id = ev.id

    (m.active != ON || !hasInputFocusDialogItem(m)) && return FAIL

    if (id == NAME_cursorDown && mods == BUTTON_meta) ||
        (mods == 0 && (id == toInt(Int(' ')) || id == NAME_f4))
        return openComboBoxMenu(m)
    end

    if mods == 0 && (id == NAME_cursorDown || id == NAME_cursorUp)
        if nextMenu(m, id == NAME_cursorDown ? NAME_up : NAME_down) &&
            !sendPCE(m.device, NAME_modifiedItem, m, ON)
            forwardMenu(m, m.message, ev)
        end
        return SUCCEED
    end

    return FAIL
end

# PORT: menu.c keyboardEventMenu
@pce function keyboardEventMenu(m::Menu, ev::EventObj)::status
    is_cycle_menu(m) && return keyboardEventCycleMenu(m, ev)

    (m.active != ON || !has_focus_ring(m) || !hasInputFocusDialogItem(m)) && return FAIL
    fi = getFocusItemMenu(m)
    fi === nothing && return FAIL

    if ev.id == NAME_cursorLeft || ev.id == NAME_cursorUp
        dir = NAME_backwards
    elseif ev.id == NAME_cursorRight || ev.id == NAME_cursorDown
        dir = NAME_forwards
    elseif ev.id == toInt(Int(' ')) || (ev.id == toInt(13) && m.multiple_selection == ON)
        return executeMenuItem(m, fi, ev)
    else
        return FAIL
    end

    to = neighbour_item(m, fi, dir)
    to === nothing && return FAIL      # at the end: advance to next item

    m.multiple_selection == ON && return focusItemMenu(m, to)

    return executeMenuItem(m, to, ev)
end

# PORT: menu.c draw_focus_ring
"Draw the focus ring around item `mi` that is drawn at x,y,w,h"
@pce function draw_focus_ring(
    m::Menu, mi::MenuItem, x::Int, y::Int, w::Int, h::Int
)::Nothing
    old = r_colour(getClassVariableValueObject(m, NAME_accentColour))

    if m.kind == NAME_marked
        lw, lh = Ref(0), Ref(0)

        size_menu_item(m, mi, lw, lh)
        w = min(w, valInt(m.left_offset) + 2 * valInt(m.border) + lw[])
        r = 4
    else
        r = segment_radius(m)
    end

    r_thickness(1)
    r_dash(NAME_none)
    r_smooth_box(x, y, w, h, r, NIL)
    r_colour(old)
end

# PORT: menu.c menuGesture
"""
The gesture of a menu. As the gesture of a button, but it ignores the Alt key: Alt-click selects only the item clicked in
a menu with multiple selection. See soloMenuItem().
"""
@pce function menuGesture()::PceAny
    if S_menu.GESTURE_menu === nothing
        S_menu.GESTURE_menu = globalObject(
            NAME_MenuGesture, GD.ClassClickGesture,
            NAME_left,
            newObject(GD.ClassModifier, NAME_up, NAME_up, DEFAULT, NAME_up),
            DEFAULT,
            newObject(GD.ClassMessage, GD.RECEIVER, NAME_execute),
            newObject(GD.ClassMessage, GD.RECEIVER, NAME_status, NAME_preview),
            newObject(GD.ClassMessage, GD.RECEIVER, NAME_cancel)
        )
    end

    return S_menu.GESTURE_menu
end

# PORT: menu.c eventMenu
@pce function eventMenu(m::Menu, ev::EventObj)::status
    if completerShownDialogItem(m)
        lb = CompletionBrowser().list_browser

        if isAEvent(ev, NAME_keyboard) # up, down, RET, ESC, search
            return postEvent(ev, lb, DEFAULT)
        end
        forwardCompletionEvent(ev) && return SUCCEED
        if isAEvent(ev, NAME_msLeftDown) && !insideEvent(ev, lb)
            return quitCompleterDialogItem(m)
        end

        return SUCCEED
    end

    keyboardEventMenu(m, ev) && return SUCCEED

    eventDialogItem(m, ev) && return SUCCEED

    if m.active == ON
        if isAEvent(ev, NAME_focus)
            changedDialogItem(m)
            return SUCCEED
        end

        if isAEvent(ev, NAME_msLeftDown) && has_focus_ring(m) &&
            getKeyboardFocusGraphical(m) != ON
            sendPCE(m, NAME_keyboardFocus, ON)
        end

        if is_cycle_menu(m) && ev.id == NAME_wheel
            rot = ev.rotation

            if notNil(rot)
                notches = wheelStepsEvent(ev, m, 1.0)

                notches == 0.0 && return SUCCEED           # smooth_scroll: a fraction
                if nextMenu(m, notches < 0 ? NAME_up : NAME_down)
                    if !sendPCE(m.device, NAME_modifiedItem, m, ON)
                        forwardMenu(m, m.message, ev)
                    end
                    return SUCCEED
                end
            end
        end

        return eventGesture(menuGesture(), ev)
    end

    return FAIL
end

# PORT: menu.c WantsKeyboardFocusMenu
@pce function WantsKeyboardFocusMenu(m::Menu)::status
    m.active != ON && return FAIL
    is_cycle_menu(m) && return SUCCEED

    return has_focus_ring(m) && getFocusItemMenu(m) !== nothing
end

# PORT: menu.c forwardMenu
@pce function forwardMenu(m::Menu, msg::Code, ev::EventObj)::status
    mi = getItemSelectionMenu(m)
    mi === nothing && return FAIL

    if notDefault(mi.message)
        if notNil(mi.message)
            forwardReceiverCode(mi.message, m, mi.value, ev)
            return SUCCEED
        end
        return SUCCEED
    end

    if notNil(m.message) && notDefault(m.message)
        val = getPCE(m, NAME_selection)
        val !== nothing && forwardReceiverCode(m.message, m, val, ev)
    end

    return SUCCEED
end

# PORT: menu.c selectedCompletionMenu
@pce function selectedCompletionMenu(m::Menu, di::DictItem)::status
    selectionMenu(m, di.key)
    quitCompleterDialogItem(m)
    if !sendPCE(m.device, NAME_modifiedItem, m, ON)
        ev = EventObj(getValueVar(GD.EVENT))
        forwardMenu(m, m.message, ev)
    end

    return SUCCEED
end

# PORT: menu.c keyboardQuitMenu
@pce function keyboardQuitMenu(m::Menu)::status
    quitCompleterDialogItem(m)

    return SUCCEED
end

# PORT: menu.c combo_box_width_menu
"""
Width of the list of a cycle menu that is opened as a combo box. If ->max_value_width makes the menu narrower than its
labels, the list is as wide as the widest label, so it shows them in full.
"""
@pce function combo_box_width_menu(m::Menu, w::Int)::Int
    if is_cycle_menu(m) && notNil(m.max_value_width)
        lw = 0

        @for_cell cell m.members begin
            iw, ih = Ref(0), Ref(0)

            size_menu_item(m, cell.value, iw, ih)
            lw = max(lw, iw[])
        end
        lw += valInt(m.left_offset) + valInt(m.right_offset) + 2 * valInt(m.border)

        w = max(w, lw)
    end

    return w
end

# PORT: menu.c openComboBoxMenu
@pce function openComboBoxMenu(m::Menu)::status
    c = CompletionBrowser()
    selection::PceAny = NIL

    sendPCE(c, NAME_clear)
    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        if mi.active == ON
            font = getAttributeObject(mi, NAME_previewFont)

            font === nothing && notDefault(mi.font) && (font = mi.font)
            di = appendCompletionItem(
                c, mi.value, mi.label, getAttributeObject(mi, NAME_helpTag), font, DEFAULT
            )
            mi.selected == ON && (selection = di)
        end
    end

    notNil(selection) && sendPCE(c, NAME_selection, selection)

    selectCompletionDialogItem(m, NIL, NIL, ZERO)
    if notNil(selection)               # now we know the browser's size
        sendPCE(c.list_browser, NAME_normalise, selection)
    end

    changedDialogItem(m)

    return SUCCEED
end

# PORT: menu.c executeMenuItem
@pce function executeMenuItem(m::Menu, mi::MenuItem, ev::EventObj)::status
    focusItemMenu(m, mi)

    if m.multiple_selection == ON
        toggleMenu(m, mi)
        sendPCE(m.device, NAME_modifiedItem, m, ON)

        if notDefault(mi.message)
            notNil(mi.message) && forwardReceiverCode(mi.message, m, mi, mi.selected, ev)
        elseif !modifiedMenu(m, ON) && notNil(m.message) && notDefault(m.message)
            forwardReceiverCode(m.message, m, mi.value, mi.selected, ev)
        end
    else
        selectionMenu(m, mi)
        sendPCE(m.device, NAME_modifiedItem, m, ON)

        if notDefault(mi.message)
            notNil(mi.message) && forwardReceiverCode(mi.message, m, mi.value, ev)
        elseif !modifiedMenu(m, ON)
            forwardMenu(m, m.message, ev)
        end
    end

    return SUCCEED
end

# PORT: menu.c soloMenuItem
"""
Alt-click or double-click on an item of a menu with multiple selection selects only this item. Doing so again on the item
while it is the only one selected restores the selection from before. The first click of a double-click toggled the item:
undo that first.
"""
@pce function soloMenuItem(m::Menu, mi::MenuItem, ev::EventObj, undo_click::Bool)::status
    saved = getAttributeObject(m, NAME_soloSelection)
    only = true

    undo_click && toggleMenu(m, mi)

    @for_cell cell m.members begin
        mi2 = MenuItem(cell.value)

        if (mi2 == mi) != (mi2.selected == ON)
            only = false
            break
        end
    end

    if only && saved !== nothing && instanceOfObject(saved, GD.ClassChain)
        @for_cell cell m.members begin
            mi2 = MenuItem(cell.value)

            sendPCE(m, NAME_selected, mi2, memberChain(saved, mi2) ? ON : OFF)
        end
        deleteAttributeObject(m, NAME_soloSelection)
    else
        sel = newObject(GD.ClassChain)

        @for_cell cell m.members begin
            mi2 = MenuItem(cell.value)

            mi2.selected == ON && appendChain(sel, mi2)
            sendPCE(m, NAME_selected, mi2, mi2 == mi ? ON : OFF)
        end
        attributeObject(m, NAME_soloSelection, sel)
    end

    sendPCE(m.device, NAME_modifiedItem, m, ON)
    if !modifiedMenu(m, ON) && notNil(m.message) && notDefault(m.message)
        forwardReceiverCode(m.message, m, mi.value, mi.selected, ev)
    end

    return SUCCEED
end

# PORT: menu.c executeMenu
@pce function executeMenu(m::Menu, ev::EventObj)::status
    is_cycle_menu(m) && return openComboBoxMenu(m)

    isDefault(ev) && (ev = EventObj(getValueVar(GD.EVENT)))                    # @event
    mi = getItemFromEventMenu(m, ev)
    (mi !== nothing && mi.active == ON) || return FAIL

    if m.multiple_selection == ON && instanceOfObject(ev, GD.ClassEvent)
        valInt(ev.buttons) & BUTTON_meta != 0 && return soloMenuItem(m, mi, ev, false)
        if valInt(ev.buttons) & CLICK_TYPE_mask == CLICK_TYPE_double
            return soloMenuItem(m, mi, ev, true)
        end
    end

    return executeMenuItem(m, mi, ev)
end

# ── SELECTION ────────────────────────────────────────────────────────────────────────

# PORT: menu.c getItemSelectionMenu
@pce function getItemSelectionMenu(m::Menu)::Union{Nothing, MenuItem}
    if m.multiple_selection == OFF
        @for_cell cell m.members begin
            mi = MenuItem(cell.value)

            mi.selected == ON && return mi
        end
    end

    return nothing
end

# PORT: menu.c getSelectionMenu
@pce function getSelectionMenu(m::Menu)::PceAny
    ComputeGraphical(m)

    if m.multiple_selection == OFF
        mi = getItemSelectionMenu(m)
        mi === nothing && return nothing
        @assign m selection mi.value
    else
        ch = answerObject(GD.ClassChain)

        @for_cell cell m.members begin
            item = MenuItem(cell.value)

            item.selected == ON && appendChain(ch, item.value)
        end
        @assign m selection ch
    end

    return m.selection
end

# PORT: menu.c findMenuItemMenu
@pce function findMenuItemMenu(m::Menu, spec::PceAny)::Union{Nothing, MenuItem}
    if instanceOfObject(spec, GD.ClassMenuItem)
        mi = MenuItem(spec)

        mi.menu == m && return mi
    else
        @for_cell cell m.members begin
            MenuItem(cell.value).value == spec && return cell.value
        end

        @for_cell cell m.members begin
            hasValueMenuItem(cell.value, spec) && return cell.value
        end
    end

    return nothing
end

# PORT: menu.c index_item_menu
@pce function index_item_menu(m::Menu, spec::PceAny)::Int
    if instanceOfObject(spec, GD.ClassMenuItem)
        n = 1

        @for_cell cell m.members begin
            cell.value == spec && return n
            n += 1
        end
    else
        n = 1                          # exact match
        @for_cell cell m.members begin
            MenuItem(cell.value).value == spec && return n
            n += 1
        end

        n = 1                          # equal string representation
        @for_cell cell m.members begin
            hasValueMenuItem(cell.value, spec) && return n
            n += 1
        end
    end

    return 0
end

# PORT: menu.c previewMenu
@pce function previewMenu(m::Menu, mi::Union{Nothing, MenuItem})::status
    item = mi === nothing ? MenuItem(NIL) : mi

    if m.preview != item
        notNil(m.preview) && ChangedItemMenu(m, m.preview)
        @assign m preview item
        notNil(m.preview) && ChangedItemMenu(m, m.preview)
    end

    return SUCCEED
end

# PORT: menu.c clearSelectionMenu
@pce function clearSelectionMenu(m::Menu)::status
    return selectionMenu(m, nothing)   # not very nice!
end

# PORT: menu.c IS_SET
const IS_SET = 0x01
# PORT: menu.c NEEDS_SET
const NEEDS_SET = 0x02

# PORT: menu.c selectionMenu
"C takes `is_set` from the stack if it can; word 0 collects what is no member."
@pce function selectionMenu(m::Menu, selection::PceAny)::status
    size = valInt(m.members.size)

    @DEBUG NAME_popup Cprintf("selectionMenu(%s, %s)\n", pp(m), pp(selection))

    is_set = pceMalloc(size + 1)

    is_set[1] = 0
    n = 1
    @for_cell cell m.members begin
        is_set[n + 1] = MenuItem(cell.value).selected == ON ? IS_SET : 0x00
        n += 1
    end

    if selection !== nothing
        if instanceOfObject(selection, GD.ClassChain)
            @for_cell cell Chain(selection) begin
                is_set[index_item_menu(m, cell.value) + 1] |= NEEDS_SET
            end
        else
            is_set[index_item_menu(m, selection) + 1] |= NEEDS_SET
        end

        @assign m selection selection
    end

    n = 1
    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        if is_set[n + 1] & NEEDS_SET != 0
            is_set[n + 1] & IS_SET == 0 && @assign mi selected ON
        else
            is_set[n + 1] & IS_SET != 0 && @assign mi selected OFF
        end
        n += 1
    end

    # 2nd pass to avoid a call-back through ensureSingleSelectionMenu
    n = 1
    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        if is_set[n + 1] & NEEDS_SET != 0
            is_set[n + 1] & IS_SET == 0 && ChangedItemMenu(m, mi)
        else
            is_set[n + 1] & IS_SET != 0 && ChangedItemMenu(m, mi)
        end
        n += 1
    end

    pceFree(is_set)

    return SUCCEED
end

# PORT: menu.c selectedMenu
@pce function selectedMenu(m::Menu, mi::MenuItem, val::BoolObj)::status
    if mi.selected != val
        @assign mi selected val
        ChangedItemMenu(m, mi)
    end

    return SUCCEED
end

# PORT: menu.c getSelectedMenu
@pce function getSelectedMenu(m::Menu, mi::MenuItem)::Union{Nothing, BoolObj}
    return mi.selected
end

# PORT: menu.c toggleMenu
@pce function toggleMenu(m::Menu, mi::MenuItem)::status
    @CHANGING_GRAPHICAL m begin
        @assign mi selected (mi.selected == ON ? OFF : ON)
        ChangedItemMenu(m, mi)
    end

    return SUCCEED
end

# PORT: menu.c getNextMenu
@pce function getNextMenu(m::Menu, direction::Name)::Union{Nothing, MenuItem}
    skipping = true

    if direction == NAME_up || isDefault(direction)
        next = MenuItem(NIL)

        @for_cell cell m.members begin
            mi = MenuItem(cell.value)

            if skipping
                mi.active == ON && isNil(next) && (next = mi)
                mi.selected == ON && (skipping = false)
            elseif mi.active == ON
                next = mi
                break
            end
        end

        notNil(next) && return next
    else
        prev = MenuItem(NIL)

        @for_cell cell m.members begin
            mi = MenuItem(cell.value)

            if mi.selected == ON
                notNil(prev) && return prev
            end
            mi.active == ON && (prev = mi)
        end
        notNil(prev) && return prev
    end

    return nothing
end

# PORT: menu.c nextMenu
@pce function nextMenu(m::Menu, direction::Name)::status
    next = getNextMenu(m, direction)
    if next !== nothing
        next.selected != ON && return selectionMenu(m, next)
        return SUCCEED
    end

    return FAIL
end

# ── MEMBERS ──────────────────────────────────────────────────────────────────────────

# PORT: menu.c append_menu
@pce function append_menu(m::Menu, mi::MenuItem, where_::PceAny)::status
    notNil(mi.menu) && return errorPce(mi, NAME_alreadyShown, mi, mi.menu)

    if where_ == NAME_head
        prependChain(m.members, mi)
    elseif where_ == NAME_tail
        appendChain(m.members, mi)
    else
        insertBeforeChain(m.members, mi, where_)
    end

    @assign mi menu m

    return requestComputeGraphical(m, NAME_assignAccelerators)
end

# PORT: menu.c appendMenu
@pce function appendMenu(m::Menu, mi::PceAny)::status
    return append_menu(m, mi, NAME_tail)
end

# PORT: menu.c prependMenu
@pce function prependMenu(m::Menu, mi::PceAny)::status
    return append_menu(m, mi, NAME_head)
end

# PORT: menu.c insertBeforeMenu
@pce function insertBeforeMenu(m::Menu, mi::MenuItem, mi2::MenuItem)::status
    before::PceAny = mi2

    if isName(before)
        before = getMemberMenu(m, before)
        before === nothing && (before = NIL)
    end

    return append_menu(m, mi, before)
end

# PORT: menu.c deleteMenu
@pce function deleteMenu(m::Menu, obj::PceAny)::status
    mi = findMenuItemMenu(m, obj)
    mi === nothing && return FAIL

    @assign mi menu NIL
    m.focus_item == mi && @assign m focus_item NIL
    deleteChain(m.members, mi)
    return requestComputeGraphical(m, NAME_assignAccelerators)
end

# PORT: menu.c clearMenu
@pce function clearMenu(m::Menu)::status
    @GcProtect m begin
        @for_cell cell m.members begin
            mi = MenuItem(cell.value)

            @assign mi menu NIL
        end
        clearChain(m.members)
    end
    @assign m focus_item NIL

    return requestComputeGraphical(m, DEFAULT)
end

# PORT: menu.c membersMenu
@pce function membersMenu(m::Menu, members::Chain)::status
    sendPCE(m, NAME_clear)
    @for_chain members val @TRY sendPCE(m, NAME_append, val)

    return SUCCEED
end

# PORT: menu.c memberMenu
@pce function memberMenu(m::Menu, obj::PceAny)::status
    return findMenuItemMenu(m, obj) !== nothing
end

# PORT: menu.c getMemberMenu
@pce function getMemberMenu(m::Menu, obj::PceAny)::Union{Nothing, MenuItem}
    return findMenuItemMenu(m, obj)
end

# ── ACTIVATE ─────────────────────────────────────────────────────────────────────────

# PORT: menu.c updateMenu
@pce function updateMenu(m::Menu, context::PceAny)::status
    changed = false

    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        if notNil(mi.condition)
            a = forwardReceiverCode(mi.condition, mi, context) ? ON : OFF

            if a != mi.active
                changed = true
                qadSendv(mi, NAME_active, 1, PceAny[a])
            end
        end
    end

    changed && @CHANGING_GRAPHICAL m changedEntireImageGraphical(m)

    return SUCCEED
end

# PORT: menu.c activeItemMenu
@pce function activeItemMenu(m::Menu, obj::PceAny, val::BoolObj)::status
    mi = findMenuItemMenu(m, obj)
    mi === nothing && return FAIL

    @CHANGING_GRAPHICAL m begin
        @assign mi active val
        changedEntireImageGraphical(m)
    end

    return SUCCEED
end

# PORT: menu.c onMenu
@pce function onMenu(m::Menu, obj::PceAny)::status
    return activeItemMenu(m, obj, ON)
end

# PORT: menu.c offMenu
@pce function offMenu(m::Menu, obj::PceAny)::status
    return activeItemMenu(m, obj, OFF)
end

# PORT: menu.c getActiveItemMenu
@pce function getActiveItemMenu(m::Menu, obj::PceAny)::Union{Nothing, BoolObj}
    mi = findMenuItemMenu(m, obj)

    return mi === nothing ? nothing : mi.active
end

# PORT: menu.c isOnMenu
@pce function isOnMenu(m::Menu, obj::PceAny)::status
    return getActiveItemMenu(m, obj) == ON
end

# PORT: menu.c isOffMenu
@pce function isOffMenu(m::Menu, obj::PceAny)::status
    return getActiveItemMenu(m, obj) == OFF
end

# PORT: menu.c activeAllItemsMenu
@pce function activeAllItemsMenu(m::Menu, val::BoolObj)::status
    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        @assign mi active val
    end

    @CHANGING_GRAPHICAL m changedEntireImageGraphical(m)

    return SUCCEED
end

# PORT: menu.c allOnMenu
@pce function allOnMenu(m::Menu)::status
    return activeAllItemsMenu(m, ON)
end

# PORT: menu.c allOffMenu
@pce function allOffMenu(m::Menu)::status
    return activeAllItemsMenu(m, OFF)
end

# ── KIND ─────────────────────────────────────────────────────────────────────────────

# ->kind defines how the menu presents its items:
#
#   cycle   Only the selection, in a combo box
#   marked  Items with a radio button (single) or check box (multiple)
#   choice  Items side by side in one box
#   popup   The items of a popup menu
#
# Whether the user may select one or more items is the orthogonal ->multiple_selection.  ->kind
# resets it to @off, and `toggle' is the old name for a `marked' menu with multiple selection.

# PORT: menu.c kindMenu
@pce function kindMenu(m::Menu, kind::Name)::status
    multiple = OFF

    if kind == NAME_toggle
        kind = NAME_marked
        multiple = ON
    end

    @assign m kind kind
    @assign m pen ZERO

    if kind == NAME_cycle
        @assign m on_image NIL
        @assign m off_image NIL
        @assign m feedback NAME_showSelectionOnly
        @assign m layout NAME_horizontal
        @assign m accelerator_font NIL
        @assign m auto_value_align OFF
        @assign m border toInt(4)
    else
        # the items of a choice have the width of their own labels
        @assign m auto_value_align (kind == NAME_choice ? OFF : ON)

        if kind == NAME_marked
            @assign m on_image getClassVariableValueObject(m, NAME_onImage)
            @assign m off_image getClassVariableValueObject(m, NAME_offImage)
            @assign m feedback NAME_image
        elseif kind == NAME_choice
            @assign m on_image NIL
            @assign m off_image NIL
            @assign m feedback NAME_box
        else                           # popup
            if instanceOfObject(m, GD.ClassPopup)
                defaultPopupImages(m)
            else
                @assign m on_image NIL
                @assign m off_image NIL
            end
            @assign m feedback NAME_image
        end
    end

    multipleSelectionMenu(m, multiple)

    return requestComputeGraphical(m, DEFAULT)
end

# PORT: menu.c getKindMenu
@pce function getKindMenu(m::Menu)::Union{Nothing, Name}
    m.kind == NAME_marked && m.multiple_selection == ON && return NAME_toggle

    return m.kind
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: menu.c ensureSingleSelectionMenu
@pce function ensureSingleSelectionMenu(m::Menu)::status
    first = MenuItem(NIL)
    sel = 0

    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        mi.active == ON && isNil(first) && (first = mi)
        if mi.selected == ON
            sel > 0 && selectedMenuItem(mi, OFF)
            sel += 1
        end
    end

    if sel == 0
        if notNil(first)
            @DEBUG NAME_popup Cprintf("%s: selecting first\n", pp(m))
            return selectionMenu(m, first)
        end

        return FAIL
    end

    return SUCCEED
end

# PORT: menu.c multipleSelectionMenu
@pce function multipleSelectionMenu(m::Menu, val::BoolObj)::status
    val == ON && is_cycle_menu(m) && return FAIL           # a combo box selects one value

    assignGraphical(m, NAME_multipleSelection, val)

    getPCE(m, NAME_selection)          # update <-selection

    return SUCCEED
end

# PORT: menu.c layoutMenu
@pce function layoutMenu(m::Menu, or::Name)::status
    return assignGraphical(m, NAME_layout, or)
end

# PORT: menu.c columnsMenu
@pce function columnsMenu(m::Menu, n::PceInt)::status
    return assignGraphical(m, NAME_columns, n)
end

# PORT: menu.c valueFontMenu
@pce function valueFontMenu(m::Menu, font::FontObj)::status
    return assignGraphical(m, NAME_valueFont, font)
end

# PORT: menu.c valueWidthMenu
@pce function valueWidthMenu(m::Menu, w::PceInt)::status
    return assignGraphical(m, NAME_valueWidth, w)
end

# PORT: menu.c getValueWidthMenu
@pce function getValueWidthMenu(m::Menu)::PceInt
    ComputeGraphical(m)
    return m.item_size.w
end

# PORT: menu.c maxValueWidthMenu
@pce function maxValueWidthMenu(m::Menu, w::PceInt)::status
    return assignGraphical(m, NAME_maxValueWidth, w)
end

# PORT: menu.c getEllipsizedLabelMenu
"Full label of the selection if a cycle menu shows it with an ellipsis, so it can be used as a tooltip."
@pce function getEllipsizedLabelMenu(m::Menu)::Union{Nothing, CharArray}
    ComputeGraphical(m)
    mi = getItemSelectionMenu(m)
    if mi !== nothing && label_shown(m, mi, nothing)
        is_markup_label(mi) && return getPCE(mi.label, NAME_text)
        return mi.label
    end

    return nothing
end

# PORT: menu.c showLabelMenu
@pce function showLabelMenu(m::Menu, val::BoolObj)::status
    return assignGraphical(m, NAME_showLabel, val)
end

# PORT: menu.c offImageMenu
@pce function offImageMenu(m::Menu, image::Image)::status
    return assignGraphical(m, NAME_offImage, image)
end

# PORT: menu.c onImageMenu
@pce function onImageMenu(m::Menu, image::Image)::status
    return assignGraphical(m, NAME_onImage, image)
end

# PORT: menu.c borderMenu
@pce function borderMenu(m::Menu, b::PceInt)::status
    return assignGraphical(m, NAME_border, b)
end

# PORT: menu.c gapMenu
@pce function gapMenu(m::Menu, gap::Size)::status
    return assignGraphical(m, NAME_gap, gap)
end

# PORT: menu.c formatMenu
@pce function formatMenu(m::Menu, name::Name)::status
    return assignGraphical(m, NAME_format, name)
end

# PORT: menu.c verticalFormatMenu
@pce function verticalFormatMenu(m::Menu, name::Name)::status
    return assignGraphical(m, NAME_verticalFormat, name)
end

# PORT: menu.c feedbackMenu
"->feedback is the old way to choose the presentation. It maps to ->kind, keeping ->multiple_selection."
@pce function feedbackMenu(m::Menu, feedback::Name)::status
    kind = if feedback == NAME_showSelectionOnly
        NAME_cycle
    elseif feedback == NAME_box
        NAME_choice
    else
        NAME_marked
    end
    multiple = m.multiple_selection

    if instanceOfObject(m, GD.ClassPopup)
        return assignGraphical(m, NAME_feedback, feedback)
    end

    @TRY kindMenu(m, kind)
    kind != NAME_cycle && multipleSelectionMenu(m, multiple)

    return SUCCEED
end

# PORT: menu.c marginMenu
@pce function marginMenu(m::Menu, margin::PceInt)::status
    return assignGraphical(m, NAME_margin, margin)
end

# PORT: menu.c sortMenu
@pce function sortMenu(m::Menu, msg::Code)::status
    sortChain(m.members, msg, OFF)

    return requestComputeGraphical(m, NAME_assignAccelerators)
end

# ── VISUALISER ───────────────────────────────────────────────────────────────────────

# PORT: menu.c getContainsMenu
@pce function getContainsMenu(m::Menu)::Union{Nothing, Chain}
    return m.members
end

# ── COMMUNICATION ────────────────────────────────────────────────────────────────────

# PORT: menu.c getModifiedMenu
@pce function getModifiedMenu(m::Menu)::Union{Nothing, BoolObj}
    if m.multiple_selection == OFF
        mi = getItemSelectionMenu(m)

        return mi !== nothing && m.selection == mi.value ? OFF : ON
    else
        size = valInt(m.members.size)

        instanceOfObject(m.selection, GD.ClassChain) || return ON

        is_set = zeros(UInt8, size + 1)                    # C: the stack or pceMalloc()

        @for_cell cell Chain(m.selection) begin
            is_set[index_item_menu(m, cell.value) + 1] += 0x01
        end

        n = 1
        @for_cell cell m.members begin
            item = MenuItem(cell.value)

            if (is_set[n + 1] != 0 && item.selected == OFF) ||
                (is_set[n + 1] == 0 && item.selected == ON)
                return ON
            end
            n += 1
        end

        return OFF
    end
end

# PORT: menu.c modifiedMenu
@pce function modifiedMenu(m::Menu, val::BoolObj)::status
    if val == OFF
        getSelectionMenu(m)
    else
        return modifiedDialogItem(m, ON)
    end

    return SUCCEED
end

# PORT: menu.c getDefaultMenu
@pce function getDefaultMenu(m::Menu)::PceAny
    notNil(m.default_value) && return checkType(m.default_value, GD.TypeAny, m)

    return nothing
end

# PORT: menu.c defaultMenu
@pce function defaultMenu(m::Menu, def::PceAny)::status
    if m.default_value != def
        @assign m default_value def

        restoreMenu(m)
    end

    return SUCCEED
end

# PORT: menu.c restoreMenu
@pce function restoreMenu(m::Menu)::status
    val = getDefaultMenu(m)
    val === nothing && return FAIL
    return sendPCE(m, NAME_selection, val)
end

# PORT: menu.c applyMenu
@pce function applyMenu(m::Menu, always::BoolObj)::status
    if instanceOfObject(m.message, GD.ClassCode) &&
        (always == ON || getModifiedMenu(m) == ON) &&
        (val = getPCE(m, NAME_selection)) !== nothing
        forwardReceiverCode(m.message, m, val)
        return SUCCEED
    end

    return FAIL
end

# ── ACCELERATORS ─────────────────────────────────────────────────────────────────────

# PORT: menu.c getMenuBarMenu
"""
The menu bar a popup is on, however deep in pull-rights it sits: a popup on the bar has the bar as its <-context, and one
on a pull-right has the menu_item that opens it. Fails for a popup that is not on a menu bar at all -- one posted by a
popup_gesture, say.
"""
@pce function getMenuBarMenu(m::Menu)::Union{Nothing, MenuBar}
    for _ in 1:20
        instanceOfObject(m, GD.ClassPopup) || break
        ctx = PopupObj(m).context

        instanceOfObject(ctx, GD.ClassMenuBar) && return ctx
        instanceOfObject(ctx, GD.ClassMenuItem) || break
        m = MenuItem(ctx).menu
    end

    return nothing
end

# PORT: menu.c assignAcceletatorsMenu
"""
The items of a popup have their own mnemonics. A menu in a dialog has an accelerator for the menu as a whole, assigned
with those of the other items of the dialog, that moves the keyboard focus to it. Its items getting their own as well led
to clashes with the other items. A native menu bar draws no underlines and has no Alt-<char> mnemonics, so neither do its
popups. Mnemonics fixed by the program are kept. The <-accelerator of the items, the shortcut shown at the right, is not
affected.
"""
@pce function assignAcceletatorsMenu(m::Menu)::status
    mb = getMenuBarMenu(m)

    if (mb !== nothing && ws_has_native_menubar(mb)) || !instanceOfObject(m, GD.ClassPopup)
        # one may be left from before the popup reached the bar
        @for_cell cell m.members begin
            mi = MenuItem(cell.value)

            if instanceOfObject(mi, GD.ClassMenuItem) && mi.mnemonic_fixed != ON
                @assign mi mnemonic NIL
            end
        end

        return SUCCEED
    end

    return assignAccelerators(m.members, CtoName("\\e"), NAME_label)
end

# PORT: menu.c keyMenu
@pce function keyMenu(m::Menu, key::Name)::status
    if !instanceOfObject(m, GD.ClassPopup)
        if m.active == ON && isName(m.accelerator) && m.accelerator == key
            if sendPCE(m, NAME_WantsKeyboardFocus)
                return sendPCE(m, NAME_keyboardFocus, ON)
            end
        end
    end

    @for_cell cell m.members begin
        mi = MenuItem(cell.value)

        if mi.mnemonic == key
            ev = EventObj(getValueVar(GD.EVENT))
            return executeMenuItem(m, mi, ev)
        end
    end

    return FAIL
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: menu.c T_activeItem as T_activeItem_menu
const T_activeItem_menu = ["item=member:menu_item", "active=bool"]

# PORT: menu.c T_selected as T_selected_menu
const T_selected_menu = ["item=member:menu_item", "selected=bool"]

# PORT: menu.c T_initialise as T_initialise_menu
const T_initialise_menu = ["name=[name]", "kind=[name]", "message=[code]*"]

# PORT: menu.c T_insertBefore as T_insertBefore_menu
const T_insertBefore_menu = ["item=menu_item", "before=name|menu_item"]

# Instance Variables

# PORT: menu.c var_menu
const var_menu = vardecl[
    IV(
        NAME_selection, "values=any|chain", IV_NONE,
        NAME_selection, "Value(s) of currently selected menu_items"
    ),
    IV(NAME_members, "items=chain", IV_GET, NAME_organisation, "Menu items (alternatives)"),
    IV(NAME_default, "value=any|chain|function*", IV_NONE, NAME_apply, "Default value"),
    SV(
        NAME_kind, "kind={cycle,marked,choice,toggle,popup}", IV_STORE, kindMenu,
        NAME_appearance, "Presentation of the items"
    ),
    SV(
        NAME_preview, "item=menu_item*", IV_GET | IV_STORE, previewMenu,
        NAME_event, "Item in `preview' state"
    ),
    IV(
        NAME_focusItem, "item=menu_item*", IV_NONE,
        NAME_event, "Item operated by the keyboard"
    ),
    IV(
        NAME_previewFeedback,
        "feedback={box,rounded_box,inverted_rounded_box,invert,colour}",
        IV_BOTH,
        NAME_appearance, "Feedback given to item in preview state"
    ),
    SV(
        NAME_feedback,
        "feedback={box,image,show_selection_only}",
        IV_GET | IV_STORE,
        feedbackMenu,
        NAME_appearance, "Old name for ->kind: image, box or show_selection_only"
    ),
    SV(
        NAME_multipleSelection, "multiple=bool", IV_GET | IV_STORE, multipleSelectionMenu,
        NAME_selection, "If @on, more than one item may be selected"
    ),
    SV(
        NAME_showLabel, "show=bool", IV_GET | IV_STORE, showLabelMenu,
        NAME_appearance, "Whether label is visible"
    ),
    SV(
        NAME_valueFont, "font=font", IV_GET | IV_STORE, valueFontMenu,
        NAME_appearance, "Font for value"
    ),
    SV(
        NAME_valueWidth, "width=0..", IV_GET | IV_STORE, valueWidthMenu,
        NAME_layout, "Minimum width for values"
    ),
    SV(
        NAME_maxValueWidth, "width=0..*", IV_GET | IV_STORE, maxValueWidthMenu,
        NAME_layout, "Maximum width of a cycle menu; longer values are ellipsized"
    ),
    SV(
        NAME_layout, "orientation={horizontal,vertical}", IV_GET | IV_STORE, layoutMenu,
        NAME_appearance, "Horizontal or vertical layout"
    ),
    SV(
        NAME_columns, "number=1..", IV_GET | IV_STORE, columnsMenu,
        NAME_appearance, "Number of columns"
    ),
    SV(
        NAME_format, "alignment={left,center,right}", IV_GET | IV_STORE, formatMenu,
        NAME_appearance, "Horizontal alignment of items in box"
    ),
    SV(
        NAME_verticalFormat,
        "alignment={top,center,bottom}",
        IV_GET | IV_STORE,
        verticalFormatMenu,
        NAME_appearance, "Vertical alignment of items (and decorations) in box"
    ),
    SV(NAME_gap, "size", IV_GET | IV_STORE, gapMenu, NAME_layout, "Gap between items"),
    SV(
        NAME_border, "width=0..", IV_GET | IV_STORE, borderMenu,
        NAME_appearance, "Width of border around item"
    ),
    SV(
        NAME_onImage, "image=image|{marked}*", IV_GET | IV_STORE, onImageMenu,
        NAME_appearance, "Left mark if selected equals @on"
    ),
    SV(
        NAME_offImage, "image=image|{marked}*", IV_GET | IV_STORE, offImageMenu,
        NAME_appearance, "Left mark if selected equals @off"
    ),
    IV(
        NAME_acceleratorFont, "font=font*", IV_GET,
        NAME_appearance, "When not @nil, font for accelerators"
    ),
    IV(
        NAME_acceleratorColour, "colour=[colour]", IV_BOTH,
        NAME_appearance, "Colour used to draw accelerators"
    ),
    SV(
        NAME_margin, "margin=0..", IV_GET | IV_STORE, marginMenu,
        NAME_appearance, "Extra margin at left and right side of values (for popup)"
    ),
    IV(
        NAME_leftOffset, "offset=0..", IV_GET,
        NAME_update, "Offset of item in its box (left-side)"
    ),
    IV(
        NAME_rightOffset, "offset=0..", IV_GET,
        NAME_update, "Offset of item in its box (right-side)"
    ),
    IV(NAME_itemOffset, "offset=point", IV_GET, NAME_update, "Offset of the first item"),
    IV(NAME_itemSize, "size=size", IV_GET, NAME_update, "Size of item-box"),
    IV(
        NAME_labelArea, "area=area*", IV_GET,
        NAME_update, "Area for the label (if show_label equals @on)"
    )
]

# Send Methods

# PORT: menu.c send_menu
const send_menu = senddecl[
    SM(NAME_compute, 0, nothing, computeMenu, DEFAULT, "Compute desired size"),
    SM(
        NAME_status, 1, "{inactive,active,preview,execute}", statusMenu,
        DEFAULT, "Status for event-processing"
    ),
    SM(NAME_event, 1, "event", eventMenu, DEFAULT, "Process an event"),
    SM(
        NAME_WantsKeyboardFocus, 0, nothing, WantsKeyboardFocusMenu,
        NAME_event, "Test if ready to accept keyboard input"
    ),
    SM(
        NAME_initialise, 3, T_initialise_menu, initialiseMenu,
        DEFAULT, "Create from label, kind and message"
    ),
    SM(NAME_unlink, 0, nothing, unlinkMenu, DEFAULT, "Unlink from menu-items"),
    SM(
        NAME_assignAccelerators, 0, nothing, assignAcceletatorsMenu,
        NAME_accelerator, "Assign accelerators for the items"
    ),
    SM(NAME_key, 1, "key=name", keyMenu, NAME_accelerator, "Handle accelerator key `name'"),
    SM(
        NAME_activeAllItems, 1, "active=bool", activeAllItemsMenu,
        NAME_active, "(De)activate all items in the menu"
    ),
    SM(
        NAME_activeItem, 2, T_activeItem_menu, activeItemMenu,
        NAME_active, "(De)activate item in menu"
    ),
    SM(NAME_allOff, 0, nothing, allOffMenu, NAME_active, "Deactivate all menu_items"),
    SM(NAME_allOn, 0, nothing, allOnMenu, NAME_active, "Activate all menu_items"),
    SM(
        NAME_isOff, 1, "item=member:menu_item", isOffMenu,
        NAME_active, "Test if item is off"
    ),
    SM(NAME_isOn, 1, "item=member:menu_item", isOnMenu, NAME_active, "Test if item is on"),
    SM(
        NAME_off, 1, "item=member:menu_item", offMenu,
        NAME_active, "Deactivate a menu_item or value"
    ),
    SM(
        NAME_on, 1, "item=member:menu_item", onMenu,
        NAME_active, "Activate a menu_item or value"
    ),
    SM(
        NAME_update, 1, "context=[any]", updateMenu,
        NAME_active, "Evaluate each item's condition"
    ),
    SM(
        NAME_apply, 1, "always=[bool]", applyMenu,
        NAME_apply, "->execute if <-modified or @on"
    ),
    SM(
        NAME_default, 1, "value=any|chain|function", defaultMenu,
        NAME_apply, "Set variable -default and ->selection"
    ),
    SM(NAME_modified, 1, "modified=bool", modifiedMenu, NAME_apply, "Reset modified flag"),
    SM(NAME_restore, 0, nothing, restoreMenu, NAME_apply, "Set ->selection to <-default"),
    SM(
        NAME_execute, 1, "event=[event]", executeMenu,
        NAME_execute, "Change selection and forward message"
    ),
    SM(
        NAME_append, 1, "item=menu_item", appendMenu,
        NAME_items, "Append a menu_item, value or popup"
    ),
    SM(NAME_clear, 0, nothing, clearMenu, NAME_items, "Delete all menu_items"),
    SM(
        NAME_delete, 1, "item=member:menu_item", deleteMenu,
        NAME_items, "Delete a menu_item or value"
    ),
    SM(
        NAME_member, 1, "item=member:menu_item", memberMenu,
        NAME_items, "Test if menu_item or value is member"
    ),
    SM(
        NAME_members, 1, "chain", membersMenu,
        NAME_items, "->clear and ->append members of chain"
    ),
    SM(
        NAME_prepend, 1, "item=menu_item", prependMenu,
        NAME_items, "Prepend a menu_item, value or popup"
    ),
    SM(
        NAME_insertBefore, 2, T_insertBefore_menu, insertBeforeMenu,
        NAME_items, "Insert item before another one"
    ),
    SM(NAME_sort, 1, "[code]", sortMenu, NAME_items, "Sort members (see `chain ->sort')"),
    SM(
        NAME_labelWidth, 1, "width=[int]", labelWidthMenu,
        NAME_layout, "Set width in pixels used for label"
    ),
    SM(
        NAME_focusItem, 1, "item=member:menu_item*", focusItemMenu,
        NAME_event, "Set the item operated by the keyboard"
    ),
    SM(
        NAME_ChangedItem, 1, "changed=menu_item", ChangedItemMenu,
        NAME_repaint, "Handle change of item"
    ),
    SM(
        NAME_clearSelection, 0, nothing, clearSelectionMenu,
        NAME_selection, "Clear the selection"
    ),
    SM(
        NAME_next, 1, "direction=[{down,up}]", nextMenu,
        NAME_selection, "Set selection to next (`cycle')"
    ),
    SM(
        NAME_selected, 2, T_selected_menu, selectedMenu,
        NAME_selection, "(De)select a single menu_item or value"
    ),
    SM(
        NAME_selection, 1, "selection=member:menu_item|chain*", selectionMenu,
        NAME_selection, "Select menu_item or value (or chain)"
    ),
    SM(
        NAME_selectedCompletion, 1, "dict_item", selectedCompletionMenu,
        NAME_internal, "Handle combo_box message"
    ),
    SM(NAME_keyboardQuit, 0, nothing, keyboardQuitMenu, NAME_complete, "Remove completer")
]

# Get Methods

# PORT: menu.c get_menu
const get_menu = getdecl[
    GM(
        NAME_contains, 0, "items=chain", nothing, getContainsMenu,
        DEFAULT, "Chain with menu_items contained"
    ),
    GM(NAME_reference, 0, "point", nothing, getReferenceMenu, DEFAULT, "Baseline of label"),
    GM(
        NAME_focusItem, 0, "item=menu_item", nothing, getFocusItemMenu,
        NAME_event, "Item operated by the keyboard"
    ),
    GM(
        NAME_kind, 0, "kind={cycle,marked,choice,toggle,popup}", nothing, getKindMenu,
        NAME_appearance, "Presentation; `toggle' if marked with multiple selection"
    ),
    GM(
        NAME_activeItem, 1, "active=bool", "item=member:menu_item", getActiveItemMenu,
        NAME_active, "Active value if indicated item"
    ),
    GM(
        NAME_default, 0, "value=any|chain", nothing, getDefaultMenu,
        NAME_apply, "Current default value"
    ),
    GM(
        NAME_modified, 0, "modified=bool", nothing, getModifiedMenu,
        NAME_apply, "If @on, menu has been modified"
    ),
    GM(
        NAME_itemFromEvent, 1, "item=menu_item", "event=event", getItemFromEventMenu,
        NAME_event, "Find item on which event occurred"
    ),
    GM(
        NAME_member, 1, "member=menu_item", "value=any", getMemberMenu,
        NAME_items, "Find menu_item with given value"
    ),
    GM(
        NAME_labelWidth, 0, "width=int", nothing, getLabelWidthMenu,
        NAME_layout, "Minimum width for label in pixels"
    ),
    GM(
        NAME_valueWidth, 0, "width=int", nothing, getValueWidthMenu,
        NAME_layout, "Minimum width for value in pixels"
    ),
    GM(
        NAME_ellipsizedLabel, 0, "char_array", nothing, getEllipsizedLabelMenu,
        NAME_layout, "Full label of the selection if shown with an ellipsis"
    ),
    GM(
        NAME_selected, 1, "selected=bool", "item=member:menu_item", getSelectedMenu,
        NAME_selection, "Find out if menu_item or value is selected"
    ),
    GM(
        NAME_menuBar, 0, "menu_bar", nothing, getMenuBarMenu,
        NAME_organisation, "The menu bar I am a popup of"
    ),
    GM(
        NAME_selection, 0, "values=any|chain*", nothing, getSelectionMenu,
        NAME_selection, "Get current selection (menu_item<-value or chain)"
    )
]

# Resources

# PORT: menu.c rc_menu
const rc_menu = classvardecl[
    RC(NAME_acceleratorFont, "font*", "@nil", "Show the accelerators"),
    RC(
        NAME_acceleratorColour, "colour", "ui_accelerator",
        "Colour to draw the accelerators"
    ),
    RC(NAME_border, "int", "2", "Border around each item"),
    RC(NAME_feedback, "name", "image", "Type of feedback for selection"),
    RC(
        NAME_format, "{left,center,right}", "left",
        "Adjust items {left,center,right} in their box"
    ),
    RC(NAME_gap, "size", "size(0,0)", "Gap between items (XxY)"),
    RC(NAME_kind, "name", "marked", "Default menu kind"),
    RC(NAME_layout, "name", "horizontal", "Layout of the menu: {horizontal,vertical}"),
    RC(NAME_margin, "0..", "0", "Margin to the left and right"),
    RC(
        NAME_offImage, "{marked}|image*", "marked",
        "Marker for items not in selection (marked: radio button or check box)"
    ),
    RC(
        NAME_onImage, "{marked}|image*", "marked",
        "Marker for items in selection (marked: radio button or check box)"
    ),
    RC(NAME_pen, "0..", "0", "Thickness of pen around items"),
    RC(NAME_previewFeedback, "name", "box", "Indication item is in preview state"),
    RC(NAME_showLabel, "bool", "@on", "Show the label"),
    RC(NAME_valueWidth, "int", "0", "Minimum width for popup menu"),
    RC(NAME_textColour, "[colour]", "@default", "Colour to use for the text"),
    RC(
        NAME_verticalFormat, "{top,center,bottom}", "center",
        "Adjust items {top,center,bottom} in their box"
    ),
    RC(
        NAME_selectedForeground, "colour", "ui_selection_foreground",
        "Text colour for selected item"
    ),
    RC(
        NAME_selectedBackground, "colour", "ui_selection_background",
        "Background colour for selected item"
    ),
    RC(NAME_elevation, RC_REFINE, "0", nothing),
    RC(NAME_valueFont, RC_REFINE, "normal", nothing),
    RC(
        NAME_comboBoxHeight, "1..", "6",
        "Maximum height of the combo-box shown for completions"
    ),
    RC(
        NAME_accentColour, "colour", "ui_accent",
        "Fill of a selected radio button, check box or segment"
    ),
    RC(
        NAME_indicatorSize, "[0..]", "@default",
        "Size of radio buttons and check boxes (@default: from value_font)"
    ),
    RC(
        NAME_indicatorBorder, "colour", "ui_inactive",
        "Outline of an unselected radio button or check box"
    ),
    RC(
        NAME_indicatorBackground, "colour", "ui_window_background",
        "Fill of an unselected radio button or check box"
    ),
    RC(
        NAME_segmentBackground, "colour", "ui_button_background",
        "Background of a choice menu"
    ),
    RC(
        NAME_segmentBorder, "colour", "ui_separator",
        "Outline of a choice menu and the lines between its segments"
    ),
    RC(
        NAME_segmentPressed, "colour", "ui_button_pressed",
        "Fill of a segment of a choice menu while pressed"
    )
]

# Class Declaration

# PORT: menu.c menu_termnames
const menu_termnames = [NAME_label, NAME_kind, NAME_message]

# PORT: menu.c menu_decls
const menu_decls = ClassDecl(
    var_menu, send_menu, get_menu, rc_menu, 3, menu_termnames
)

# PORT: menu.c makeClassMenu
@pce function makeClassMenu(class::Class)::status
    declareClass(class, menu_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaMenu))

    return SUCCEED
end
