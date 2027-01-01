# UPSTREAM: swipl-devel packages/xpce/src/men/labelbox.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── CREATE ───────────────────────────────────────────────────────────────────────────

# PORT: labelbox.c initialiseLabelBox
@pce function initialiseLabelBox(lb::LabelBox, name::Name, msg::Code)::status
    @assign lb label_width DEFAULT

    initialiseDialogGroup(lb, name, DEFAULT)

    isDefault(msg) && (msg = Code(NIL))

    @assign lb pen toInt(0)
    @assign lb border newObject(GD.ClassSize)
    @assign lb auto_label_align ON
    @assign lb message msg
    @assign lb modified OFF
    @assign lb accelerator DEFAULT
    @assign lb accelerator_fixed OFF

    return SUCCEED
end

# PORT: labelbox.c acceleratorLabelBox
"""
A label_box is a compound dialog item. Its accelerator moves the keyboard focus to its first
part that takes it. See `dialog ->assign_accelerators`.
"""
@pce function acceleratorLabelBox(lb::LabelBox, acc::Name)::status
    @assign lb accelerator_fixed (isDefault(acc) ? OFF : ON)
    new_ = normaliseAccelerator(acc)
    if lb.accelerator != new_
        @assign lb accelerator new_
        changedDialogItem(lb)
    end
    reassignAcceleratorsOf(lb)

    return SUCCEED
end

# PORT: labelbox.c keyLabelBox
@pce function keyLabelBox(lb::LabelBox, key::Name)::status
    lb.active == OFF && return FAIL

    if isName(lb.accelerator) && lb.accelerator == key
        return sendPCE(lb, NAME_advance, NIL, OFF, NAME_forwards)
    end

    @for_cell cell lb.graphicals begin
        sendPCE(cell.value, NAME_key, key) && return SUCCEED
    end

    return FAIL
end

# ── LABEL ────────────────────────────────────────────────────────────────────────────

# PORT: labelbox.c compute_label as compute_label_labelbox
"`y` may be `nothing` (C: NULL)."
@pce function compute_label_labelbox(
    lb::LabelBox, w::Ref{Int}, h::Ref{Int}, y::Union{Nothing, Ref{Int}}
)::Nothing
    compute_label_size_dialog_group(lb, w, h)

    if w[] > 0
        if instanceOfObject(lb.label_font, GD.ClassFont)
            w[] += valInt(getAvgCharWidthFont(lb.label_font))
        else
            w[] += 5
        end
    end

    if notDefault(lb.label_width) && w[] < valInt(lb.label_width)
        w[] = valInt(lb.label_width)
    end

    if y !== nothing
        y[] = 0

        if instanceOfObject(lb.label, GD.ClassCharArray)
            gr::PceAny = getHeadChain(lb.graphicals)

            while gr !== nothing && notNil(gr)
                pt = getPCE(gr, NAME_reference)

                if pt !== nothing
                    ry = valInt(Point(pt).y)
                    af = valInt(getAscentFont(lb.label_font))

                    ry > af && (y[] = ry - af)

                    break
                end
                gr = getPCE(gr, NAME_right)
            end
        end
    end
end

# PORT: labelbox.c labelWidthLabelBox
@pce function labelWidthLabelBox(lb::LabelBox, w::PceInt)::status
    if lb.label_width != w
        @assign lb label_width w
        return requestComputeDevice(lb, DEFAULT)
    end

    return SUCCEED
end

# PORT: labelbox.c labelFormatLabelBox
@pce function labelFormatLabelBox(lb::LabelBox, fmt::Name)::status
    if lb.label_format != fmt
        @assign lb label_width fmt
        return requestComputeDevice(lb, DEFAULT)
    end

    return SUCCEED
end

# PORT: labelbox.c getLabelWidthLabelBox
@pce function getLabelWidthLabelBox(lb::LabelBox)::PceInt
    w, h = Ref(0), Ref(0)

    compute_label_labelbox(lb, w, h, nothing)

    return toInt(w[])
end

# ── COMPUTE ──────────────────────────────────────────────────────────────────────────

# PORT: labelbox.c computeLabelBox
@pce function computeLabelBox(lb::LabelBox)::status
    if notNil(lb.request_compute)
        a = lb.area
        rlw, rlh = Ref(0), Ref(0)

        obtainClassVariablesObject(lb)
        border = isDefault(lb.border) ? lb.gap : lb.border
        compute_label_labelbox(lb, rlw, rlh, nothing)
        lw, lh = rlw[], rlh[]
        computeGraphicalsDevice(lb)

        if isDefault(lb.size)          # implicit size
            clearArea(a)
            @for_cell cell lb.graphicals begin
                gr = Graphical(cell.value)

                unionNormalisedArea(a, gr.area)
            end
            relativeMoveArea(a, lb.offset)

            x = valInt(a.x) - valInt(border.w)
            y = valInt(a.y) - valInt(border.h)
            w = valInt(a.w) + 2 * valInt(border.w)
            h = valInt(a.h) + 2 * valInt(border.h)

            w += lw
            x -= lw
        else                           # explicit size
            x = valInt(lb.offset.x)
            y = valInt(lb.offset.y)
            w = valInt(lb.size.w)
            h = valInt(lb.size.h)
            x -= lw
        end

        h = max(h, lh)
        w = max(w, lw)

        @CHANGING_GRAPHICAL lb begin
            @assign a x toInt(x)
            @assign a y toInt(y)
            @assign a w toInt(w)
            @assign a h toInt(h)
        end

        @assign lb request_compute NIL
    end

    return SUCCEED
end

# ── GEOMETRY ─────────────────────────────────────────────────────────────────────────

# PORT: labelbox.c geometryLabelBox
@pce function geometryLabelBox(
    lb::LabelBox, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(w) || notDefault(h)
        lw, lh = Ref(0), Ref(0)

        compute_label_labelbox(lb, lw, lh, nothing)

        isDefault(w) && (w = getWidthGraphical(lb))
        isDefault(h) && (h = getHeightGraphical(lb))

        sz = newObject(GD.ClassSize, w, h)
        qadSendv(lb, NAME_size, 1, PceAny[sz])
        doneObject(sz)
    end

    return geometryDevice(lb, x, y, w, h)
end

# PORT: labelbox.c layoutDialogLabelBox
@pce function layoutDialogLabelBox(lb::LabelBox)::status
    lw, lh = Ref(0), Ref(0)

    obtainClassVariablesObject(lb)
    compute_label_labelbox(lb, lw, lh, nothing)

    if notDefault(lb.size)
        lb.size.w = toInt(valInt(lb.size.w) - lw[])
    end
    layoutDialogDevice(lb, lb.gap, lb.size, lb.border)
    if notDefault(lb.size)
        lb.size.w = toInt(valInt(lb.size.w) + lw[])
    end

    return SUCCEED
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# PORT: labelbox.c RedrawAreaLabelBox
@pce function RedrawAreaLabelBox(lb::LabelBox, a::Area)::status
    dev = Device(lb)
    ctx = device_draw_context(ZERO, ZERO, ZERO, ZERO)

    if EnterRedrawAreaDevice(dev, a, ctx)
        lw, lh, ly, sx = Ref(0), Ref(0), Ref(0), 5

        compute_label_labelbox(lb, lw, lh, ly)
        if instanceOfObject(lb.label_font, GD.ClassFont)
            sx = valInt(getAvgCharWidthFont(lb.label_font))
        end

        RedrawLabelDialogGroup(
            lb, accelerator_code(lb.accelerator),
            -lw[], ly[], lw[] - sx, lh[],
            lb.label_format, NAME_top, 0
        )

        @for_cell cell dev.graphicals begin
            gr = Graphical(cell.value)

            gr.displayed == ON && overlapArea(a, gr.area) && RedrawArea(gr, a)
        end

        ExitRedrawAreaDevice(dev, a, ctx)
    end

    return RedrawAreaGraphical(dev, a)
end

# PORT: labelbox.c getReferenceLabelBox
@pce function getReferenceLabelBox(lb::LabelBox)::Union{Nothing, Point}
    pt = getAttributeObject(lb, NAME_reference)

    pt !== nothing && instanceOfObject(pt, GD.ClassPoint) && return pt

    obtainClassVariablesObject(lb)

    return answerObject(GD.ClassPoint, ZERO, getAscentFont(lb.label_font))
end

# ── MODIFIED/APPLY ───────────────────────────────────────────────────────────────────

# PORT: labelbox.c modifiedLabelBox
@pce function modifiedLabelBox(lb::LabelBox, m::BoolObj)::status
    @assign lb modified m

    if m == ON && notNil(lb.device)
        sendPCE(lb.device, NAME_modifiedItem, lb, ON)
    end

    return SUCCEED
end

# PORT: labelbox.c modifiedItemLabelBox
@pce function modifiedItemLabelBox(lb::LabelBox, item::Graphical, m::BoolObj)::status
    m == ON && sendPCE(lb, NAME_modified, ON)

    return SUCCEED
end

# PORT: labelbox.c defaultLabelBox
@pce function defaultLabelBox(lb::LabelBox, def::PceAny)::status
    if lb.default_value != def
        @assign lb default_value def

        return restoreLabelBox(lb)
    end

    return SUCCEED
end

# PORT: labelbox.c getDefaultLabelBox
@pce function getDefaultLabelBox(lb::LabelBox)::PceAny
    return checkType(lb.default_value, GD.TypeAny, lb)
end

# PORT: labelbox.c restoreLabelBox
@pce function restoreLabelBox(lb::LabelBox)::status
    val = getDefaultLabelBox(lb)
    val === nothing && return FAIL
    return sendPCE(lb, NAME_selection, val)
end

# PORT: labelbox.c applyLabelBox
@pce function applyLabelBox(lb::LabelBox, always::BoolObj)::status
    if instanceOfObject(lb.message, GD.ClassCode) &&
        (always == ON || lb.modified == ON) &&
        (val = getv(lb, NAME_selection, 0, PceAny[])) !== nothing
        return forwardReceiverCode(lb.message, lb, val)
    end

    return FAIL
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: labelbox.c T_initialise as T_initialise_labelbox
const T_initialise_labelbox = ["name=[name]", "message=[code]*"]

# PORT: labelbox.c T_modifiedItem as T_modifiedItem_labelbox
const T_modifiedItem_labelbox = ["item=graphical", "modified=bool"]

# PORT: labelbox.c T_geometry as T_geometry_labelbox
const T_geometry_labelbox = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# Instance Variables

# PORT: labelbox.c var_label_box
const var_label_box = vardecl[
    SV(
        NAME_labelFormat, "{left,center,right}", IV_GET | IV_STORE | IV_REDEFINE,
        labelFormatLabelBox, NAME_layout, "Align label in its box"
    ),
    IV(NAME_labelWidth, "[int]", IV_NONE, NAME_layout, "Width of the label"),
    IV(NAME_autoLabelAlign, "bool", IV_BOTH, NAME_layout, "Automatically align label"),
    IV(NAME_message, "code*", IV_BOTH, NAME_action, "Associated action"),
    IV(NAME_default, "any|function", IV_NONE, NAME_apply, "The default value"),
    IV(NAME_modified, "bool", IV_GET, NAME_apply, "Item has been modified"),
    SV(
        NAME_accelerator, "[name]*", IV_GET | IV_STORE, acceleratorLabelBox,
        NAME_accelerator, "Key that moves the focus to the first part"
    ),
    IV(
        NAME_acceleratorFixed, "bool", IV_GET,
        NAME_accelerator, "@on if ->accelerator fixed it"
    )
]

# Send Methods

# PORT: labelbox.c send_label_box
const send_label_box = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_labelbox, initialiseLabelBox,
        DEFAULT, "Create a label_box"
    ),
    SM(
        NAME_geometry, 4, T_geometry_labelbox, geometryLabelBox,
        DEFAULT, "Move/resize label box"
    ),
    SM(
        NAME_key, 1, "name", keyLabelBox,
        NAME_accelerator, "Handle my accelerator or offer to my parts"
    ),
    SM(NAME_compute, 0, nothing, computeLabelBox, NAME_update, "Recompute area"),
    SM(
        NAME_labelWidth, 1, "[int]", labelWidthLabelBox,
        NAME_layout, "Specify width of the label"
    ),
    SM(
        NAME_layoutDialog, 0, nothing, layoutDialogLabelBox,
        NAME_layout, "(Re)compute layout of dialog_items"
    ),
    SM(
        NAME_modified, 1, "bool", modifiedLabelBox,
        NAME_apply, "Forward to all <-graphicals"
    ),
    SM(
        NAME_default, 1, "any|function", defaultLabelBox,
        NAME_apply, "Set variable -default and ->selection"
    ),
    SM(
        NAME_restore, 0, nothing, restoreLabelBox,
        NAME_apply, "Set ->selection to <-default"
    ),
    SM(
        NAME_apply, 1, "[bool]", applyLabelBox,
        NAME_apply, "->execute if <-modified or @on"
    ),
    SM(NAME_selection, 1, "any", failObject, NAME_selection, "Virtual method"),
    SM(
        NAME_modifiedItem, 2, T_modifiedItem_labelbox, modifiedItemLabelBox,
        NAME_apply, "Indicates item has changed state"
    )
]

# Get Methods

# PORT: labelbox.c get_label_box
const get_label_box = getdecl[
    GM(
        NAME_reference, 0, "point", nothing, getReferenceLabelBox,
        DEFAULT, "Left, baseline of label"
    ),
    GM(
        NAME_labelWidth, 0, "int", nothing, getLabelWidthLabelBox,
        NAME_layout, "Current width of the label"
    ),
    GM(
        NAME_default, 0, "any", nothing, getDefaultLabelBox,
        NAME_apply, "Current default value"
    ),
    GM(NAME_selection, 0, "any", nothing, getFailObject, NAME_selection, "Virtual method")
]

# Resources

# PORT: labelbox.c rc_label_box
const rc_label_box = classvardecl[
    RC(
        NAME_labelFormat, "{left,center,right}", "right",
        "Alignment of the label in its box"
    ),
    RC(NAME_labelSuffix, "name", ":", "Ensured suffix of label")
]

# PORT: labelbox.c label_box_decls
const label_box_decls = ClassDecl(
    var_label_box, send_label_box, get_label_box, rc_label_box, ARGC_INHERIT, nothing
)

# PORT: labelbox.c makeClassLabelBox
@pce function makeClassLabelBox(class::Class)::status
    declareClass(class, label_box_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaLabelBox))

    return SUCCEED
end
