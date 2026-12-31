# UPSTREAM: swipl-devel packages/xpce/src/men/tab.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1996-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# Geometry of the label row: each label is a pill (see draw_label()) PILL_VPAD above and
# below its text, PILL_HGAP from its neighbours and PILL_GAP above the box with the
# contents. The text starts half the height of the pill (its radius) from the ends.

# PORT: tab.c PILL_VPAD
const PILL_VPAD = 3
# PORT: tab.c PILL_HGAP
const PILL_HGAP = 2
# PORT: tab.c PILL_GAP
const PILL_GAP = 5

# ── CREATE ───────────────────────────────────────────────────────────────────────────

# PORT: tab.c initialiseTab
@pce function initialiseTab(t::Tab, name::Name)::status
    @assign t label_offset ZERO
    @assign t icon NIL
    @assign t label_limit NIL
    @assign t shown_label NIL
    @assign t status NAME_onTop
    @assign t size DEFAULT

    obtainClassVariablesObject(t)
    initialiseDialogGroup(t, name, DEFAULT)

    return SUCCEED
end

# ── COMPUTE ──────────────────────────────────────────────────────────────────────────

# PORT: tab.c close_button_size
"""
Room for the close button: a cross beside the text rather than a button around it, so it is
drawn a little smaller than the label is tall and is centred in the pill of the label.
"""
@pce function close_button_size(label_height::Int)::Int
    s = div(label_height * 55, 100)

    return s < 6 ? 6 : s
end

# PORT: tab.c pill_height
@pce function pill_height(lh::Int)::Int
    return lh - PILL_GAP
end

# PORT: tab.c pill_padding
"Room between the start of the label and its text"
@pce function pill_padding(lh::Int)::Int
    return PILL_HGAP + div(pill_height(lh), 2)
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c ICON_SCALE
const ICON_SCALE = 0.8

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c icon_size as icon_size_tab
"""
The <-icon is drawn a little lower than the text (ICON_SCALE of its height), keeping its aspect
ratio, and centred in the half circle at the left end of the pill, as the close button is in the
one at the right end.
"""
@pce function icon_size_tab(t::Tab, iw::Ref{Int}, ih::Ref{Int})::Nothing
    img = t.icon
    fh = trunc(Int, valInt(getHeightFont(t.label_font)) * ICON_SCALE + 0.5)
    w = valInt(img.size.w)
    h = valInt(img.size.h)

    ih[] = fh
    iw[] = h > 0 ? div(w * fh + div(h, 2), h) : fh
end

# PORT: tab.c text_left
"""
Room between the ends of the label and its text: the icon and close button, or else the
radius of the pill.
"""
@pce function text_left(t::Tab, lh::Int)::Int
    if notNil(t.icon)
        iw, ih = Ref(0), Ref(0)
        ex = valInt(getAvgCharWidthFont(t.label_font))

        icon_size_tab(t, iw, ih)
        return PILL_HGAP + div(pill_height(lh) - ih[], 2) + iw[] + div(ex, 2)
    end

    return pill_padding(lh)
end

# PORT: tab.c text_right
@pce function text_right(t::Tab, lh::Int)::Int
    if t.closable == ON
        ph = pill_height(lh)
        s = close_button_size(ph)
        ex = valInt(getAvgCharWidthFont(t.label_font))

        return PILL_HGAP + div(ph + s, 2) + div(ex, 2)
    end

    return pill_padding(lh)
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c natural_label_size
"The size of my label box if it shows all of my label"
@pce function natural_label_size(t::Tab, wp::Ref{Int}, hp::Ref{Int})::Nothing
    minsize = Size(getClassVariableValueObject(t, NAME_labelSize))
    ex = valInt(getAvgCharWidthFont(t.label_font))

    if notNil(t.label) && t.label != NAME_
        rw, rh = Ref(0), Ref(0)

        compute_label_size_dialog_group(t, rw, rh)
        w, h = rw[], rh[]
        h += 2 * PILL_VPAD + PILL_GAP
        h = max(h, valInt(minsize.h))
        w += text_left(t, h) + text_right(t, h)
    else                               # no label: the box shrinks to its minimum rather than
        # keeping the size of a label it no longer has
        h = valInt(getHeightFont(t.label_font)) + 2 * PILL_VPAD + PILL_GAP
        h = max(h, valInt(minsize.h))
        w = 2 * ex + text_left(t, h) + text_right(t, h) - 2 * pill_padding(h)
    end

    wp[] = max(w, valInt(minsize.w))
    hp[] = h
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c naturalLabelWidthTab
@pce function naturalLabelWidthTab(t::Tab)::Int
    w, h = Ref(0), Ref(0)

    obtainClassVariablesObject(t)
    natural_label_size(t, w, h)

    return w[]
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c computeLabelTab
"""
A label wider than <-label_limit is shortened by <-ellipsize_label to the room the box leaves
for its text.
"""
@pce function computeLabelTab(t::Tab)::status
    if notNil(t.label_size)
        minsize = Size(getClassVariableValueObject(t, NAME_labelSize))
        shown::PceAny = NIL
        rw, rh = Ref(0), Ref(0)

        natural_label_size(t, rw, rh)
        w, h = rw[], rh[]
        if notNil(t.label_limit) && w > valInt(t.label_limit)
            w = max(valInt(t.label_limit), valInt(minsize.w))
            room = w - text_left(t, h) - text_right(t, h)
            if room > 0
                s = getPCE(t, NAME_ellipsizeLabel, toInt(room))

                s !== nothing && s != t.label && (shown = s)
            end
        end
        @assign t shown_label shown

        if t.label_size != minsize
            setSize(t.label_size, toInt(w), toInt(h))
        else                           # do not write the class-variable!
            @assign t label_size newObject(GD.ClassSize, toInt(w), toInt(h))
        end
    end

    return SUCCEED
end

# PORT: tab.c labelHeightTab
"""
A tab stack may be told to drop the label of a tab that is the only one in it, leaving the
whole of the stack to the tab's contents. The label still has a size -- it gets it back as
soon as there is a second tab -- so the height it takes is asked for here rather than read
off <-label_size, both below and by whoever lays a stack out.
"""
@pce function labelHeightTab(t::Tab)::Int
    if instanceOfObject(t.device, GD.ClassTabStack) && !labelsShownTabStack(t.device)
        return 0
    end

    return valInt(t.label_size.h)
end

# PORT: tab.c getLabelHeightTab
@pce function getLabelHeightTab(t::Tab)::PceInt
    return toInt(labelHeightTab(t))
end

# PORT: tab.c label_width_tab
@pce function label_width_tab(t::Tab)::Int
    return labelHeightTab(t) == 0 ? 0 : valInt(t.label_size.w)
end

# PORT: tab.c getLabelAreaTab
"The pill of my label, relative to my area"
@pce function getLabelAreaTab(t::Tab)::Union{Nothing, Area}
    lh = labelHeightTab(t)

    if lh > 0
        return answerObject(
            GD.ClassArea,
            toInt(valInt(t.label_offset) + PILL_HGAP), ZERO,
            toInt(valInt(t.label_size.w) - 2 * PILL_HGAP), toInt(pill_height(lh))
        )
    end

    return nothing
end

# PORT: tab.c getLabelButtonAreaTab
@pce function getLabelButtonAreaTab(t::Tab)::Union{Nothing, Area}
    lh = labelHeightTab(t)

    if lh > 0
        ph = pill_height(lh)           # centred in the right end
        s = close_button_size(ph)      # of the pill

        return answerObject(
            GD.ClassArea,
            toInt(
                valInt(t.label_offset) + valInt(t.label_size.w) - PILL_HGAP - div(ph + s, 2)
            ),
            toInt(div(ph - s, 2)), toInt(s), toInt(s)
        )
    end

    return nothing
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c getEllipsizeLabelTab
"""
My label shortened to fit `width` pixels. This one puts the ellipsis at the end; a subclass may
know better where it goes, e.g., at the start of a file name. Fails for a label that is not
plain text, which is then clipped.
"""
@pce function getEllipsizeLabelTab(t::Tab, width::PceInt)::Union{Nothing, CharArray}
    if instanceOfObject(t.label, GD.ClassCharArray) &&
        !instanceOfObject(t.label, GD.ClassMarkup)
        return getPCE(t.label, NAME_ellipsize, t.label_font, width, NAME_end)
    end

    return nothing
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c getEllipsizedLabelTab
"The full label if it is shown shortened, e.g., for a tooltip"
@pce function getEllipsizedLabelTab(t::Tab)::Union{Nothing, CharArray}
    ComputeGraphical(t)

    notNil(t.shown_label) && return t.label

    return nothing
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c labelLimitTab
@pce function labelLimitTab(t::Tab, limit::PceInt)::status
    if t.label_limit != limit
        @assign t label_limit limit
        qadSendv(t, NAME_ChangedLabel, 0, PceAny[])
    end

    return SUCCEED
end

# PORT: tab.c getCloseButtonAreaTab
@pce function getCloseButtonAreaTab(t::Tab)::Union{Nothing, Area}
    t.closable == ON && return getLabelButtonAreaTab(t)

    return nothing
end

# PORT: tab.c computeTab
@pce function computeTab(t::Tab)::status
    if notNil(t.request_compute)
        a = t.area

        obtainClassVariablesObject(t)
        computeLabelTab(t)
        computeGraphicalsDevice(t)

        if isDefault(t.size)           # implicit size
            clearArea(a)
            @for_cell cell t.graphicals begin
                gr = Graphical(cell.value)

                unionNormalisedArea(a, gr.area)
            end
            relativeMoveArea(a, t.offset)

            w = valInt(a.w) + 2 * valInt(t.gap.w)
            h = valInt(a.h) + 2 * valInt(t.gap.h)
        else                           # explicit size
            w = valInt(t.size.w)
            h = valInt(t.size.h)
        end

        h += labelHeightTab(t)
        x = valInt(t.offset.x)
        y = valInt(t.offset.y) - labelHeightTab(t)

        @CHANGING_GRAPHICAL t begin
            @assign a x toInt(x)
            @assign a y toInt(y)
            @assign a w toInt(w)
            @assign a h toInt(h)
        end

        @assign t request_compute NIL
    end

    return SUCCEED
end

# ── GEOMETRY ─────────────────────────────────────────────────────────────────────────

# PORT: tab.c geometryTab
@pce function geometryTab(t::Tab, x::PceInt, y::PceInt, w::PceInt, h::PceInt)::status
    if notDefault(w) || notDefault(h)
        isDefault(w) && (w = getWidthGraphical(t))
        isDefault(h) && (h = getHeightGraphical(t))

        sz = newObject(GD.ClassSize, w, h)
        qadSendv(t, NAME_size, 1, PceAny[sz])
    end

    geometryDevice(t, x, y, w, h)
    requestComputeGraphical(t, DEFAULT)

    return SUCCEED
end

# ── NAME/LABEL ───────────────────────────────────────────────────────────────────────

# PORT: tab.c changedLabelImageTab
@pce function changedLabelImageTab(t::Tab)::status
    old = t.displayed

    t.displayed = ON
    changedImageGraphical(
        t, t.label_offset, ZERO, t.label_size.w, add(t.label_size.h, ONE)
    )
    t.displayed = old

    return SUCCEED
end

# PORT: tab.c ChangedLabelTab
@pce function ChangedLabelTab(t::Tab)::status
    if isDefault(t.label_size)
        lw = lh = ZERO
    else
        lw = t.label_size.w
        lh = t.label_size.h
    end

    changedLabelImageTab(t)
    @assign t request_compute ON
    computeTab(t)
    changedLabelImageTab(t)

    if notDefault(t.label_size) &&
        (t.label_size.w != lw || t.label_size.h != lh) &&
        instanceOfObject(t.device, GD.ClassTabStack)
        sendPCE(t.device, NAME_layoutLabels)
    end

    return SUCCEED
end

# PORT: tab.c iconTab
"""
->icon: an image left of the text of the label, drawn a little lower than the text. See icon_size().
"""
@pce function iconTab(t::Tab, img::Image)::status
    if t.icon != img
        @assign t icon img
        qadSendv(t, NAME_ChangedLabel, 0, PceAny[])
    end

    return SUCCEED
end

# PORT: tab.c closableTab
@pce function closableTab(t::Tab, val::BoolObj)::status
    if t.closable != val
        @assign t closable val
        requestComputeGraphical(t, DEFAULT)            # the label box changes width
        if instanceOfObject(t.device, GD.ClassTabStack)
            sendPCE(t.device, NAME_layoutLabels)
        end
    end

    return SUCCEED
end

# PORT: tab.c labelOffsetTab
@pce function labelOffsetTab(t::Tab, offset::PceInt)::status
    if t.label_offset != offset
        chl = valInt(t.label_offset)
        chr = chl + valInt(t.label_size.w)

        @assign t label_offset offset
        if valInt(offset) < chl
            chl = valInt(offset)       # shift left
        else
            chr = valInt(offset) + valInt(t.label_size.w)      # shift right
        end

        changedImageGraphical(t, toInt(chl), ZERO, toInt(chr), t.label_size.h)
    end

    return SUCCEED
end

# PORT: tab.c statusTab
"""
Hack! Maybe we should make hidden tabs non-displayed, and make the tab_stack handle the
redraw?
"""
@pce function statusTab(t::Tab, stat::Name)::status
    assignGraphical(t, NAME_status, stat)

    displayedGraphical(t, stat == NAME_hidden ? OFF : ON)

    return SUCCEED
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# The look of a tab. The label of a tab is a pill: a box with a half circle at each end. The
# pill of the tab on top has an edge in the accent colour (<-indicator_colour,
# <-indicator_width). The pills of the hidden tabs are filled with the background moved a
# little towards the text colour and have a dimmed label, which works for light and dark
# themes alike. The contents of the tab on top are in a flat rounded box below the labels.

# PORT: tab.c BOX_RADIUS
const BOX_RADIUS = 6                   # corners of the contents box

# PORT: tab.c hidden_fill_factor
@pce function hidden_fill_factor()::Num
    return toNum(0.08)
end

# PORT: tab.c hidden_label_factor
@pce function hidden_label_factor()::Num
    return toNum(0.35)
end

# PORT: tab.c draw_contents
@pce function draw_contents(t::Tab, a::Area, x::Int, y::Int, w::Int, h::Int)::Nothing
    ax, ay = a.x, a.y
    offset = t.offset
    ox = valInt(offset.x)
    oy = valInt(offset.y)
    old = r_colour(getClassVariableValueObject(t, NAME_borderColour))

    r_thickness(1)
    r_dash(NAME_none)
    r_smooth_box(x, y, w, h, BOX_RADIUS, NIL)
    r_colour(old)

    d_clip(x + 1, y + 1, w - 2, h - 2)
    @assign a x toInt(valInt(a.x) - ox)
    @assign a y toInt(valInt(a.y) - oy)
    r_offset(ox, oy)

    @for_cell cell t.graphicals RedrawArea(cell.value, a)

    r_offset(-ox, -oy)
    @assign a x ax
    @assign a y ay
    d_clip_done()
end

# SYNC: 11.1.0 xpce f3f062c63
# PORT: tab.c draw_label
@pce function draw_label(
    t::Tab, x::Int, y::Int, lw::Int, lh::Int, on_top::Bool, lflags::Int
)::Nothing
    px = x + PILL_HGAP                 # the pill
    py = y
    pw = lw - 2 * PILL_HGAP
    ph = pill_height(lh)
    fg = r_colour(DEFAULT)
    bg = r_background(DEFAULT)
    lfg::PceAny = nothing

    r_colour(fg)
    r_background(bg)
    r_dash(NAME_none)
    if on_top
        c = getClassVariableValueObject(t, NAME_indicatorColour)
        iw = getClassVariableValueObject(t, NAME_indicatorWidth)

        if c !== nothing && instanceOfObject(c, GD.ClassColour) &&
            iw !== nothing && valInt(iw) > 0
            r_colour(c)
            r_thickness(valInt(iw))
            r_smooth_box(px, py, pw, ph, ph / 2.0, NIL)
            r_thickness(1)
            r_colour(fg)
        end
    elseif instanceOfObject(bg, GD.ClassColour) && instanceOfObject(fg, GD.ClassColour)
        r_thickness(0)
        r_smooth_box(
            px, py, pw, ph, ph / 2.0, getMixColour(bg, fg, hidden_fill_factor())
        )
        r_thickness(1)
        lfg = getMixColour(fg, bg, hidden_label_factor())
    end

    if notNil(t.icon)
        riw, rih = Ref(0), Ref(0)

        icon_size_tab(t, riw, rih)
        ih = rih[]
        lfg !== nothing && r_push_group()              # dimmed as the label
        r_image(t.icon, 0, 0, px + div(ph - ih, 2), py + div(ph - ih, 2), riw[], ih)
        lfg !== nothing && r_pop_group_with_alpha(1.0 - valNum(hidden_label_factor()))
    end

    lfg !== nothing && r_colour(lfg)
    if notNil(t.shown_label)
        dia_draw_text_label(
            t.shown_label, 0, t.label_font,
            x + text_left(t, lh), py,
            lw - text_left(t, lh) - text_right(t, lh), ph,
            t.label_format, NAME_center, lflags
        )
    else
        RedrawLabelDialogGroup(
            t, 0,
            x + text_left(t, lh), py,
            lw - text_left(t, lh) - text_right(t, lh), ph,
            t.label_format, NAME_center, lflags
        )
    end
    lfg !== nothing && r_colour(fg)
end

# PORT: tab.c RedrawAreaTab
@pce function RedrawAreaTab(t::Tab, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    lh = labelHeightTab(t)
    lw = label_width_tab(t)
    loff = valInt(t.label_offset)
    lflags = t.active == OFF ? LABEL_INACTIVE : 0

    initialiseDeviceGraphical(t, rx, ry, rw, rh)
    x, y, w, h = rx[], ry[], rw[], rh[]

    lh > 0 && draw_label(t, x + loff, y, lw, lh, t.status == NAME_onTop, lflags)
    t.status == NAME_onTop && draw_contents(t, a, x, y + lh, w, h - lh)

    return RedrawAreaGraphical(t, a)
end

# ── EVENT ────────────────────────────────────────────────────────────────────────────

# PORT: tab.c inEventAreaTab
@pce function inEventAreaTab(t::Tab, X::PceInt, Y::PceInt)::status
    x = valInt(X) - valInt(t.offset.x)
    y = valInt(Y) - valInt(t.offset.y)

    if y < 0                           # tab-bar
        if y > -labelHeightTab(t) &&
            x > valInt(t.label_offset) &&
            x < valInt(t.label_offset) + label_width_tab(t)
            return SUCCEED
        end
    else
        t.status == NAME_onTop && return SUCCEED
    end

    return FAIL
end

# PORT: tab.c eventTab
@pce function eventTab(t::Tab, ev::EventObj)::status
    X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    @TRY get_xy_event(ev, t, OFF, X, Y)
    x, y = valInt(X[]), valInt(Y[])

    if y < 0                           # tab-bar
        if y > -valInt(t.label_size.h) &&
            x > valInt(t.label_offset) &&
            x < valInt(t.label_offset) + valInt(t.label_size.w)
            postNamedEvent(ev, t, DEFAULT, NAME_labelEvent) && return SUCCEED
        end

        return FAIL                    # pass to next one
    end

    t.status == NAME_onTop && return eventDialogGroup(t, ev)

    return FAIL
end

# PORT: tab.c labelEventTab
@pce function labelEventTab(t::Tab, ev::EventObj)::status
    if isAEvent(ev, NAME_msLeftDown) && t.active != OFF
        sendPCE(t.device, NAME_onTop, t)
        return SUCCEED
    end

    return FAIL
end

# PORT: tab.c flashTab
@pce function flashTab(t::Tab, a::Area, time::PceInt)::status
    notDefault(a) && return flashDevice(t, a, DEFAULT)

    la = answerObject(
        GD.ClassArea, t.label_offset, neg(t.label_size.h), t.label_size.w, t.label_size.h
    )

    flashDevice(t, la, DEFAULT)
    doneObject(la)

    return SUCCEED
end

# PORT: tab.c activeTab
@pce function activeTab(t::Tab, active::BoolObj)::status
    if t.active != active
        @assign t active active
        qadSendv(t, NAME_ChangedLabel, 0, PceAny[])
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: tab.c T_geometry as T_geometry_tab
const T_geometry_tab = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: tab.c T_flash as T_flash_tab
const T_flash_tab = ["area=[area]", "time=[num]"]

# Instance Variables

# PORT: tab.c var_tab
const var_tab = vardecl[
    IV(NAME_labelSize, "size", IV_GET, NAME_layout, "Size of the label-box"),
    SV(
        NAME_labelOffset, "int", IV_GET | IV_STORE, labelOffsetTab,
        NAME_layout, "X-Offset of label-box"
    ),
    IV(
        NAME_editableLabel, "bool", IV_BOTH,
        NAME_appearance, "Label can be edited in place"
    ),
    SV(
        NAME_closable, "bool", IV_GET | IV_STORE, closableTab,
        NAME_appearance, "Label carries a button to close me"
    ),
    SV(
        NAME_icon, "image*", IV_GET | IV_STORE, iconTab,
        NAME_appearance, "Image left of the text of my label"
    ),
    SV(
        NAME_status, "{on_top,hidden}", IV_GET | IV_STORE, statusTab,
        NAME_appearance, "Currently displayed status"
    ),
    IV(NAME_previousTop, "name*", IV_NONE, NAME_update, "Name of tab on top before me"),
    SV(
        NAME_labelLimit, "int*", IV_GET | IV_STORE, labelLimitTab,
        NAME_layout, "Widest my label box may be (set by the tab_stack)"
    ),
    IV(
        NAME_shownLabel, "char_array*", IV_GET,
        NAME_layout, "My label as shown if it is shortened"
    ),
    SV(
        NAME_labelFormat, "{left,center,right}", IV_GET | IV_STORE | IV_REDEFINE,
        labelFormatDialogGroup, NAME_appearance, "Alignment of label in box"
    )
]

# Send Methods

# PORT: tab.c send_tab
const send_tab = senddecl[
    SM(NAME_initialise, 1, "name=[name]", initialiseTab, DEFAULT, "Create a new tab-entry"),
    SM(NAME_geometry, 4, T_geometry_tab, geometryTab, DEFAULT, "Move/resize tab"),
    SM(NAME_event, 1, "event", eventTab, NAME_event, "Process event"),
    SM(
        NAME_labelEvent, 1, "event", labelEventTab,
        NAME_event, "Process event event on label"
    ),
    SM(NAME_flash, 2, T_flash_tab, flashTab, NAME_report, "Flash label of the tab"),
    SM(NAME_position, 1, "point", positionGraphical, NAME_area, "Top-left corner of tab"),
    SM(NAME_x, 1, "int", xGraphical, NAME_area, "Left-side of tab"),
    SM(NAME_y, 1, "int", yGraphical, NAME_area, "Top-side of tab"),
    SM(NAME_compute, 0, nothing, computeTab, NAME_update, "Recompute area"),
    SM(NAME_active, 1, "bool", activeTab, NAME_event, "Enable/disable the tab"),
    SM(
        NAME_ChangedLabel, 0, nothing, ChangedLabelTab,
        NAME_update, "Add label-area to the update"
    ),
    SM(
        NAME_fontsChanged, 0, nothing, ChangedLabelTab,
        NAME_appearance, "Recompute the label after the font changed in place"
    )
]

# Get Methods

# PORT: tab.c get_tab
const get_tab = getdecl[
    GM(
        NAME_position, 0, "point", nothing, getPositionGraphical,
        NAME_area, "Top-left corner of tab"
    ),
    GM(NAME_x, 0, "int", nothing, getXGraphical, NAME_area, "Left-side of tab"),
    GM(NAME_y, 0, "int", nothing, getYGraphical, NAME_area, "Top-side of tab"),
    GM(
        NAME_ellipsizeLabel, 1, "char_array", "width=int", getEllipsizeLabelTab,
        NAME_layout, "My label shortened by an ellipsis to fit width pixels"
    ),
    GM(
        NAME_ellipsizedLabel, 0, "char_array", nothing, getEllipsizedLabelTab,
        NAME_layout, "My full label if it is shown shortened"
    ),
    GM(
        NAME_labelHeight, 0, "int", nothing, getLabelHeightTab,
        NAME_layout, "Height my label takes (0 if it is not shown)"
    ),
    GM(
        NAME_closeButtonArea, 0, "area", nothing, getCloseButtonAreaTab,
        NAME_layout, "Where my close button goes, relative to my area"
    ),
    GM(
        NAME_labelArea, 0, "area", nothing, getLabelAreaTab,
        NAME_layout, "The box of my label, relative to my area"
    ),
    GM(
        NAME_labelButtonArea, 0, "area", nothing, getLabelButtonAreaTab,
        NAME_layout, "Where a button on my label goes, relative to my area"
    )
]

# Resources

# PORT: tab.c rc_tab
const rc_tab = classvardecl[
    RC(NAME_inactiveColour, "colour*", "@nil", nothing),
    RC(NAME_gap, "size", "size(15, 8)", "Distance between items in X and Y"),
    RC(NAME_labelFont, "font", "normal", "Font used to display the label"),
    RC(NAME_labelFormat, "{left,center,right}", "left", "Alignment of label in box"),
    RC(NAME_labelSize, "size", "size(50, 24)", "Size of box for label"),
    RC(NAME_editableLabel, "bool", "@off", "Label can be edited in place"),
    RC(NAME_closable, "bool", "@off", "Label carries a button to close the tab"),
    RC(
        NAME_indicatorColour, "colour*", "ui_accent",
        "Colour of the edge of the label of the tab on top"
    ),
    RC(NAME_indicatorWidth, "0..", "2", "Width of this edge")
]

# PORT: tab.c tab_decls
const tab_decls = ClassDecl(var_tab, send_tab, get_tab, rc_tab, ARGC_INHERIT, nothing)

# PORT: tab.c makeClassTab
@pce function makeClassTab(class::Class)::status
    declareClass(class, tab_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaTab))
    setInEventAreaFunctionClass(class, SendFunc(inEventAreaTab))

    return SUCCEED
end
