# UPSTREAM: swipl-devel packages/xpce/src/men/diagroup.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1996-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── CREATE ───────────────────────────────────────────────────────────────────────────

# PORT: diagroup.c initialiseDialogGroup
@pce function initialiseDialogGroup(g::DialogGroup, name::Name, kind::Name)::status
    initialiseDevice(g)

    isDefault(name) && (name = getClassNameObject(g))

    @assign g label DEFAULT            # see nameDialogGroup()
    @assign g size DEFAULT
    @assign g border getClassVariableValueObject(g, NAME_border)
    @assign g auto_align ON
    @assign g elevation NIL

    nameDialogGroup(g, name)

    notDefault(kind) && return qadSendv(g, NAME_kind, 1, PceAny[kind])

    return SUCCEED
end

# ── COMPUTE ──────────────────────────────────────────────────────────────────────────

# PORT: diagroup.c compute_label_size_dialog_group
@pce function compute_label_size_dialog_group(
    g::DialogGroup, w::Ref{Int}, h::Ref{Int}
)::Nothing
    if instanceOfObject(g.label, GD.ClassImage)
        i = Image(g.label)

        w[] = valInt(i.size.w)
        h[] = valInt(i.size.h)
    else
        if instanceOfObject(g.label, GD.ClassCharArray)
            dia_text_label_size(g.label, g.label_font, w, h)
        else
            w[] = h[] = 0
        end
    end
end

# PORT: diagroup.c label_gap
"Space between a label `above` the box and the box"
@pce function label_gap(g::DialogGroup, th::Int)::Int
    return div(th, 3)
end

# PORT: diagroup.c compute_label as compute_label_diagroup
"Each of `x`, `y`, `w` and `h` may be `nothing` (C: NULL)."
@pce function compute_label_diagroup(
    g::DialogGroup, x::Union{Nothing, Ref{Int}}, y::Union{Nothing, Ref{Int}},
    w::Union{Nothing, Ref{Int}}, h::Union{Nothing, Ref{Int}}
)::Nothing
    if notNil(g.label)
        rtw, rth = Ref(0), Ref(0)

        compute_label_size_dialog_group(g, rtw, rth)
        tw, th = rtw[], rth[]

        w !== nothing && (w[] = tw)
        h !== nothing && (h[] = th)
        if y !== nothing
            if g.label_format == NAME_above
                y[] = -(th + label_gap(g, th))
            elseif g.label_format == NAME_top
                y[] = 0
            elseif g.label_format == NAME_bottom
                y[] = -th
            elseif g.label_format == NAME_hotSpot &&
                instanceOfObject(g.label, GD.ClassImage)
                img = Image(g.label)

                if notNil(img.hot_spot)
                    y[] = -valInt(img.hot_spot.y)
                else
                    y[] = div(-th, 2)
                end
            else                       # center
                y[] = div(-th, 2)
            end
        end
        if x !== nothing
            if g.label_format == NAME_above
                x[] = div(valInt(g.radius), 2)
            else
                x[] = valInt(g.radius) + valInt(getAvgCharWidthFont(g.label_font))
            end
        end
    else
        x !== nothing && (x[] = 0)
        y !== nothing && (y[] = 0)
        w !== nothing && (w[] = 0)
        h !== nothing && (h[] = 0)
    end
end

# PORT: diagroup.c computeDialogGroup
@pce function computeDialogGroup(g::DialogGroup)::status
    if notNil(g.request_compute)
        rlx, rly, rlw, rlh = Ref(0), Ref(0), Ref(0), Ref(0)
        a = g.area

        obtainClassVariablesObject(g)
        border = isDefault(g.border) ? g.gap : g.border

        @CHANGING_GRAPHICAL g begin
            computeGraphicalsDevice(g)
            compute_label_diagroup(g, rlx, rly, rlw, rlh)
            lx, ly, lw = rlx[], rly[], rlw[]

            if isDefault(g.size)       # implicit size
                if isNil(g.layout_manager) ||
                    !qadSendv(g.layout_manager, NAME_computeBoundingBox, 0, PceAny[])
                    clearArea(a)
                    @for_cell cell g.graphicals begin
                        gr = Graphical(cell.value)

                        unionNormalisedArea(a, gr.area)
                    end
                end
                relativeMoveArea(a, g.offset)

                x = valInt(a.x) - valInt(border.w)
                y = valInt(a.y) - valInt(border.h)
                w = valInt(a.w) + 2 * valInt(border.w)
                h = valInt(a.h) + 2 * valInt(border.h)
            else                       # explicit size
                x = valInt(g.offset.x)
                y = valInt(g.offset.y)
                w = valInt(g.size.w)
                h = valInt(g.size.h)
            end

            w < 2 * lx + lw && (w = 2 * lx + lw)

            if ly < 0
                h -= ly
                y += ly
            end

            @assign a x toInt(x)
            @assign a y toInt(y)
            @assign a w toInt(w)
            @assign a h toInt(h)
        end

        @assign g request_compute NIL
    end

    return SUCCEED
end

# ── GEOMETRY ─────────────────────────────────────────────────────────────────────────

# PORT: diagroup.c geometryDialogGroup
@pce function geometryDialogGroup(
    g::DialogGroup, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(w) || notDefault(h)
        isDefault(w) && (w = getWidthGraphical(g))

        if isDefault(h)
            ly = Ref(0)

            compute_label_diagroup(g, nothing, ly, nothing, nothing)
            h = getHeightGraphical(g)
            ly[] < 0 && (h = toInt(valInt(h) + ly[]))
        end

        sz = newObject(GD.ClassSize, w, h)
        qadSendv(g, NAME_size, 1, PceAny[sz])
        doneObject(sz)
    end

    return geometryDevice(g, x, y, w, h)
end

# PORT: diagroup.c sizeDialogGroup
@pce function sizeDialogGroup(g::DialogGroup, s::Size)::status
    g.size == s && return SUCCEED
    notDefault(g.size) && notDefault(s) && equalSize(g.size, s) && return SUCCEED

    if notDefault(g.size) && notDefault(s)
        copySize(g.size, s)
    else
        @assign g size s
    end

    sendPCE(g, NAME_layoutDialog)

    return requestComputeGraphical(g, DEFAULT)
end

# ── LAYOUT ───────────────────────────────────────────────────────────────────────────

# PORT: diagroup.c layoutDialogDialogGroup
@pce function layoutDialogDialogGroup(g::DialogGroup)::status
    obtainClassVariablesObject(g)

    if notNil(g.layout_manager)
        if notNil(g.layout_manager.request_compute)
            qadSendv(g.layout_manager, NAME_compute, 0, PceAny[])
        end
    else
        layoutDialogDevice(g, g.gap, g.size, g.border)
    end

    return SUCCEED
end

# PORT: diagroup.c gapDialogGroup
@pce function gapDialogGroup(g::DialogGroup, gap::Size)::status
    if !equalSize(gap, g.gap)
        @assign g gap gap
        if isNil(g.request_compute) && notNil(g.device)
            sendPCE(g, NAME_layoutDialog)
        end
    end

    return SUCCEED
end

# PORT: diagroup.c borderDialogGroup
@pce function borderDialogGroup(g::DialogGroup, border::Size)::status
    if (isDefault(border) && notDefault(g.border)) ||
        (notDefault(border) && isDefault(g.border)) ||
        (notDefault(border) && notDefault(g.border) && !equalSize(border, g.border))
        @assign g border border
        if isNil(g.request_compute) && notNil(g.device)
            sendPCE(g, NAME_layoutDialog)
        end
    end

    return SUCCEED
end

# ── NAME/LABEL ───────────────────────────────────────────────────────────────────────

# PORT: diagroup.c nameDialogGroup
@pce function nameDialogGroup(g::DialogGroup, name::Name)::status
    @assign g name name

    if notNil(g.label) && (label = getPCE(g, NAME_labelName, name)) !== nothing
        # C: `label ? label : name`, where label is never NULL
        labelDialogGroup(g, label)
    end

    return SUCCEED
end

# PORT: diagroup.c ChangedLabelDialogGroup
@pce function ChangedLabelDialogGroup(g::DialogGroup)::status
    requestComputeGraphical(g, DEFAULT)

    return changedEntireImageGraphical(g)
end

# PORT: diagroup.c labelDialogGroup
@pce function labelDialogGroup(g::DialogGroup, label::PceAny)::status
    if g.label != label
        @assign g label label
        qadSendv(g, NAME_ChangedLabel, 0, PceAny[])
    end

    return SUCCEED
end

# PORT: diagroup.c labelFontDialogGroup
@pce function labelFontDialogGroup(g::DialogGroup, font::FontObj)::status
    if g.label_font != font
        @assign g label_font font
        qadSendv(g, NAME_ChangedLabel, 0, PceAny[])
    end

    return SUCCEED
end

# PORT: diagroup.c showLabelDialogGroup
@pce function showLabelDialogGroup(g::DialogGroup, show::BoolObj)::status
    if (show == OFF && isNil(g.label)) || (show == ON && notNil(g.label))
        return SUCCEED
    end

    if show == OFF
        labelDialogGroup(g, NIL)
    else
        @assign g label DEFAULT
        nameDialogGroup(g, g.name)
    end

    return SUCCEED
end

# PORT: diagroup.c labelFormatDialogGroup
@pce function labelFormatDialogGroup(g::DialogGroup, fmt::Name)::status
    if g.label_format != fmt
        @assign g label_format fmt
        qadSendv(g, NAME_ChangedLabel, 0, PceAny[])
    end

    return SUCCEED
end

# PORT: diagroup.c getMnemonicNameDialogGroup
@pce function getMnemonicNameDialogGroup(
    g::DialogGroup, name::Name
)::Union{Nothing, CharArray}
    return getPCE(name, NAME_mnemonic)
end

# PORT: diagroup.c getLabelNameDialogGroup
@pce function getLabelNameDialogGroup(
    g::DialogGroup, name::Name
)::Union{Nothing, CharArray}
    label::PceAny = getPCE(name, NAME_labelName)

    if label !== nothing &&
        (suffix = getClassVariableValueObject(g, NAME_labelSuffix)) !== nothing
        label = getEnsureSuffixCharArray(label, suffix)
    end

    return label
end

# PORT: diagroup.c radiusDialogGroup
@pce function radiusDialogGroup(g::DialogGroup, radius::PceInt)::status
    return assignGraphical(g, NAME_radius, radius)
end

# PORT: diagroup.c elevationDialogGroup
@pce function elevationDialogGroup(d::DialogGroup, e::Elevation)::status
    return assignGraphical(d, NAME_elevation, e)
end

# ── KIND ─────────────────────────────────────────────────────────────────────────────

# PORT: diagroup.c kindDialogGroup
@pce function kindDialogGroup(g::DialogGroup, kind::Name)::status
    if kind == NAME_box
        @assign g pen toInt(1)
        @assign g border getClassVariableValueObject(g, NAME_border)
        nameDialogGroup(g, g.name)
    elseif kind == NAME_group
        @assign g pen toInt(0)
        @assign g border newObject(GD.ClassSize)
        @assign g label NIL
    else
        return FAIL
    end

    return requestComputeGraphical(g, DEFAULT)
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# PORT: diagroup.c RedrawLabelDialogGroup
@pce function RedrawLabelDialogGroup(
    g::DialogGroup, acc::Int, x::Int, y::Int, w::Int, h::Int,
    hadjust::Name, vadjust::Name, flags::Int
)::status
    if instanceOfObject(g.label, GD.ClassImage)
        i = Image(g.label)
        iw = valInt(i.size.w)
        ih = valInt(i.size.h)

        if hadjust == NAME_left
            ix = x
        elseif hadjust == NAME_center
            ix = x + div(w - iw, 2)
        else
            ix = x + w - iw
        end

        if vadjust == NAME_top
            iy = y
        elseif vadjust == NAME_center
            iy = y + div(1 + h - ih, 2)
        else
            iy = y + h - ih
        end

        r_image(i, 0, 0, ix, iy, iw, ih)
    elseif instanceOfObject(g.label, GD.ClassCharArray)
        dia_draw_text_label(
            g.label, acc, g.label_font, x, y, w, h, hadjust, vadjust, flags
        )
    end

    return SUCCEED
end

# PORT: diagroup.c RedrawAreaDialogGroup
@pce function RedrawAreaDialogGroup(g::DialogGroup, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    rlx, rly, rlw, rlh = Ref(0), Ref(0), Ref(0), Ref(0)
    obg::PceAny = NIL
    bg::PceAny = NIL

    initialiseDeviceGraphical(g, rx, ry, rw, rh)
    compute_label_diagroup(g, rlx, rly, rlw, rlh)
    x, y, w, h = rx[], ry[], rw[], rh[]
    lx, ly, lw, lh = rlx[], rly[], rlw[], rlh[]

    if g.pen != ZERO || notNil(g.elevation)
        fill::PceAny = NIL

        if notNil(g.elevation) && notDefault(g.elevation.background)
            fill = g.elevation.background
        end
        bg = fill
        eh = valInt(g.pen)
        old = r_colour(getClassVariableValueObject(g, NAME_borderColour))
        r_thickness(eh)
        r_dash(g.texture)
        r_smooth_box(x, y - ly, w, h + ly, valInt(g.radius), fill)
        r_thickness(1)
        r_colour(old)
    else
        eh = 0
    end

    if notNil(g.label) && g.label != NAME_
        if g.label_format != NAME_above
            ex = valInt(getAvgCharWidthFont(g.label_font))

            r_clear(x + lx - div(ex, 2), y, lw + ex, lh)
        end
        RedrawLabelDialogGroup(
            g, 0, x + lx, y, lw, lh, NAME_center, NAME_center,
            g.active == ON ? 0 : LABEL_INACTIVE
        )
    end

    ax, ay = a.x, a.y
    offset = g.offset
    ox = valInt(offset.x)
    oy = valInt(offset.y)

    d_clip(x + eh, y - ly + eh, w - 2 * eh, h - 2 * eh + ly)      # check if needed!
    a.x = toInt(valInt(a.x) - ox)
    a.y = toInt(valInt(a.y) - oy)
    r_offset(ox, oy)

    notNil(bg) && (obg = r_background(bg))

    notNil(g.layout_manager) && qadSendv(g.layout_manager, NAME_RedrawArea, 1, PceAny[a])

    @for_cell cell g.graphicals begin
        gr = Graphical(cell.value)

        gr.displayed == ON && overlapArea(a, gr.area) && RedrawArea(gr, a)
    end
    notNil(obg) && r_background(obg)

    r_offset(-ox, -oy)
    a.x = ax
    a.y = ay
    d_clip_done()

    return RedrawAreaGraphical(g, a)
end

# ── DIALOG INTEGRATION ───────────────────────────────────────────────────────────────

# PORT: diagroup.c eventDialogGroup
@pce function eventDialogGroup(g::DialogGroup, ev::EventObj)::status
    if isAEvent(ev, NAME_obtainKeyboardFocus)
        return sendPCE(g, NAME_advance)
    else
        return eventDevice(g, ev)
    end
end

# PORT: diagroup.c getDefaultButtonDialogGroup
@pce function getDefaultButtonDialogGroup(
    g::DialogGroup, delegate::BoolObj
)::Union{Nothing, Button}
    @for_cell cell g.graphicals begin
        if instanceOfObject(cell.value, GD.ClassButton)
            b = Button(cell.value)

            b.default_button == ON && return b
        end
    end

    if delegate != OFF
        d = g.device
        while notNil(d)
            if hasGetMethodObject(d, NAME_defaultButton)
                return getPCE(d, NAME_defaultButton)
            end
            d = d.device
        end
    end

    return nothing
end

# PORT: diagroup.c applyDialogGroup
@pce function applyDialogGroup(g::DialogGroup, always::BoolObj)::status
    @for_chain g.graphicals di sendPCE(di, NAME_apply, always)
    if (defb = getPCE(g, NAME_defaultButton)) !== nothing
        sendPCE(defb, NAME_active, OFF)
    end

    return SUCCEED
end

# PORT: diagroup.c restoreDialogGroup
@pce function restoreDialogGroup(g::DialogGroup)::status
    @for_chain g.graphicals di sendPCE(di, NAME_restore)
    if (defb = getPCE(g, NAME_defaultButton)) !== nothing
        sendPCE(defb, NAME_active, OFF)
    end

    return SUCCEED
end

# PORT: diagroup.c modifiedItemDialogGroup
@pce function modifiedItemDialogGroup(g::DialogGroup, gr::Graphical, m::BoolObj)::status
    if m == ON
        if (b = getPCE(g, NAME_defaultButton, OFF)) !== nothing
            sendPCE(b, NAME_active, ON)
            sendPCE(b, NAME_isApply) && return SUCCEED
        end

        notNil(g.device) && return sendPCE(g.device, NAME_modifiedItem, gr, ON)
    end

    return FAIL
end

# ── DIALOG ───────────────────────────────────────────────────────────────────────────

# PORT: diagroup.c appendDialogGroup
@pce function appendDialogGroup(g::DialogGroup, item::Graphical, where_::Name)::status
    return appendDialogItemDevice(g, item, where_)
end

# PORT: diagroup.c keyDialogGroup
"""
An accelerator key: offer it to my items. A tab only does so while it is on top. See `dialog
->assign_accelerators`.
"""
@pce function keyDialogGroup(g::DialogGroup, key::Name)::status
    instanceOfObject(g, GD.ClassTab) && Tab(g).status != NAME_onTop && return FAIL

    @for_cell cell g.graphicals begin
        sendPCE(cell.value, NAME_key, key) && return SUCCEED
    end

    return FAIL
end

# PORT: diagroup.c openDialogGroup
@pce function openDialogGroup(g::DialogGroup)::status
    if isNil(g.device)
        d = newObject(GD.ClassDialog)
        d === nothing && return FAIL
        @TRY sendPCE(d, NAME_append, g)
    end

    return sendPCE(g.device, NAME_open)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: diagroup.c T_kind as T_kind_diagroup
const T_kind_diagroup = "kind=[{box,group}]"

# PORT: diagroup.c T_initialise as T_initialise_diagroup
const T_initialise_diagroup = ["name=[name]", T_kind_diagroup]

# PORT: diagroup.c T_geometry as T_geometry_diagroup
const T_geometry_diagroup = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# PORT: diagroup.c T_append as T_append_diagroup
const T_append_diagroup = ["item=graphical", "relative_to_last=[{below,right,next_row}]"]

# PORT: diagroup.c T_modifiedItem as T_modifiedItem_diagroup
const T_modifiedItem_diagroup = ["item=graphical", "modified=bool"]

# Instance Variables

# PORT: diagroup.c var_diagroup
const var_diagroup = vardecl[
    IV(NAME_label, "[name|image|markup]*", IV_GET, NAME_label, "Displayed label"),
    SV(
        NAME_labelFont, "font", IV_GET | IV_STORE, labelFontDialogGroup,
        NAME_appearance, "Font used to display textual label"
    ),
    SV(
        NAME_labelFormat, "{above,top,center,bottom,hot_spot}", IV_GET | IV_STORE,
        labelFormatDialogGroup, NAME_appearance, "Alignment of label with top"
    ),
    SV(
        NAME_elevation, "elevation*", IV_GET | IV_STORE, elevationDialogGroup,
        NAME_appearance, "Elevation from background"
    ),
    SV(
        NAME_radius, "0..", IV_GET | IV_STORE, radiusDialogGroup,
        NAME_appearance, "Radius for the corners"
    ),
    IV(NAME_size, "[size]", IV_GET, NAME_area, "Size of the contents"),
    SV(
        NAME_gap, "size", IV_GET | IV_STORE, gapDialogGroup,
        NAME_appearance, "Distance between the items"
    ),
    SV(
        NAME_border, "[size]", IV_GET | IV_STORE, borderDialogGroup,
        NAME_appearance, "Space around the items"
    ),
    IV(NAME_autoAlign, "bool", IV_BOTH, NAME_layout, "Automatically align in dialog (@on)"),
    IV(
        NAME_alignment, "{column,left,center,right}", IV_BOTH,
        NAME_layout, "Align in columns or right of item to the left"
    )
]

# Send Methods

# PORT: diagroup.c send_diagroup
const send_diagroup = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_diagroup, initialiseDialogGroup,
        DEFAULT, "Create a new group of dialog items"
    ),
    SM(
        NAME_geometry, 4, T_geometry_diagroup, geometryDialogGroup,
        DEFAULT, "Move/resize dialog group"
    ),
    SM(NAME_position, 1, "point", positionGraphical, NAME_area, "Top-left corner of tab"),
    SM(NAME_x, 1, "int", xGraphical, NAME_area, "Left-side of object"),
    SM(NAME_y, 1, "int", yGraphical, NAME_area, "Top-side of object"),
    SM(
        NAME_size, 1, "[size]", sizeDialogGroup,
        NAME_area, "Size, @default implies minimal size"
    ),
    SM(
        NAME_layoutDialog, 0, nothing, layoutDialogDialogGroup,
        NAME_layout, "(Re)compute layout of dialog_items"
    ),
    SM(
        NAME_label, 1, "name|image|markup", labelDialogGroup,
        NAME_name, "Change visual label"
    ),
    SM(NAME_name, 1, "name", nameDialogGroup, NAME_name, "Change <-name, update <-label"),
    SM(
        NAME_kind, 1, T_kind_diagroup, kindDialogGroup,
        NAME_appearance, "Set standard default appearance"
    ),
    SM(
        NAME_reference, 1, "point", referenceGraphical,
        NAME_layout, "Dialog item integration"
    ),
    SM(
        NAME_append, 2, T_append_diagroup, appendDialogGroup,
        NAME_organisation, "Append dialog_item {below,right,next_row} last"
    ),
    SM(NAME_compute, 0, nothing, computeDialogGroup, NAME_update, "Recompute area"),
    SM(
        NAME_ChangedLabel, 0, nothing, ChangedLabelDialogGroup,
        NAME_update, "Add label-area to the update"
    ),
    SM(NAME_event, 1, "event", eventDialogGroup, NAME_event, "Process an event"),
    SM(
        NAME_apply, 1, "always=[bool]", applyDialogGroup,
        NAME_apply, "->apply all changed items"
    ),
    SM(
        NAME_modifiedItem, 2, T_modifiedItem_diagroup, modifiedItemDialogGroup,
        NAME_apply, "Indicates item has changed state"
    ),
    SM(
        NAME_restore, 0, nothing, restoreDialogGroup,
        NAME_apply, "->restore all items to their <-default"
    ),
    SM(
        NAME_showLabel, 1, "bool", showLabelDialogGroup,
        NAME_appearance, "Whether label is visible"
    ),
    SM(
        NAME_key, 1, "key=name", keyDialogGroup,
        NAME_accelerator, "Offer accelerator key to my items"
    ),
    SM(
        NAME_open, 0, nothing, openDialogGroup,
        NAME_organisation, "Create dialog with this item and ->open"
    )
]

# Get Methods

# PORT: diagroup.c get_diagroup
const get_diagroup = getdecl[
    GM(
        NAME_position, 0, "point", nothing, getPositionGraphical,
        NAME_area, "Top-left corner of tab"
    ),
    GM(NAME_x, 0, "int", nothing, getXGraphical, NAME_area, "Left-side of tab"),
    GM(NAME_y, 0, "int", nothing, getYGraphical, NAME_area, "Top-side of tab"),
    GM(
        NAME_labelName, 1, "name", "name", getLabelNameDialogGroup,
        NAME_label, "Determine default-label from the name"
    ),
    GM(
        NAME_mnemonicName, 1, "char_array", "name", getMnemonicNameDialogGroup,
        NAME_accelerator, "Preferred accelerator letter for item called name"
    ),
    GM(
        NAME_defaultButton, 1, "button", "delegate=[bool]", getDefaultButtonDialogGroup,
        NAME_accelerator, "Current Button connected to `RET'"
    )
]

# Resources

# PORT: diagroup.c rc_diagroup
const rc_diagroup = classvardecl[
    RC(NAME_alignment, "{column,left,center,right}", "column", "Alignment in the row"),
    RC(
        NAME_borderColour, "colour", "ui_separator",
        "Colour of the box of a group of kind `box`"
    ),
    RC(NAME_radius, "0..", "6", "Radius for the corners"),
    RC(NAME_gap, "size", "size(3.8mm,2mm)", "Distance between items in X and Y"),
    RC(
        NAME_border, "[size]", "size(3mm,3mm)",
        "Distance around the items in a box (@default: <-gap)"
    ),
    RC(NAME_labelFont, "font", "label", "Font used to display the label"),
    RC(
        NAME_labelFormat, "{above,top,center,bottom}", "above",
        "Position of the label: above the box or on its top-line"
    ),
    RC(NAME_labelSuffix, "name", "", "Ensured suffix of label")
]

# PORT: diagroup.c diagroup_decls
const diagroup_decls = ClassDecl(
    var_diagroup, send_diagroup, get_diagroup, rc_diagroup, ARGC_INHERIT, nothing
)

# PORT: diagroup.c makeClassDialogGroup
@pce function makeClassDialogGroup(class::Class)::status
    declareClass(class, diagroup_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaDialogGroup))

    return SUCCEED
end
