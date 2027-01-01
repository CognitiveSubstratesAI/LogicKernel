# UPSTREAM: swipl-devel packages/xpce/src/men/boolitem.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# Class bool_item is a dialog item for a boolean value that looks like the switches of
# modern desktops: a knob that slides in a rounded track, which changes colour with the
# value. Changing the value animates the knob using a timer.

# PORT: boolitem.c KNOB_STEP
const KNOB_STEP = 25                   # % of the travel per animation step
# PORT: boolitem.c KNOB_TICK
const KNOB_TICK = 0.016                # seconds between animation steps

# PORT: boolitem.c initialiseBoolItem
@pce function initialiseBoolItem(b::BoolItem, name::Name, def::PceAny, msg::Code)::status
    isDefault(name) && (name = NAME_value)

    createDialogItem(b, name)

    @assign b show_label ON
    @assign b message msg
    @assign b timer NIL
    @assign b default_value (isDefault(def) ? OFF : def)
    if !restoreBoolItem(b)
        @assign b selection OFF
        displayedValueBoolItem(b, OFF)
    end
    @assign b knob_position (b.displayed_value == ON ? toInt(100) : ZERO)

    return requestComputeGraphical(b, DEFAULT)
end

# PORT: boolitem.c unlinkBoolItem
"""
Stop the timer while we still refer to it. Dropping our reference frees it if nothing else
refers to it.
"""
@pce function unlinkBoolItem(b::BoolItem)::status
    if notNil(b.timer)
        stopTimer(b.timer)
        @assign b timer NIL
    end

    return unlinkDialogItem(b)
end

# ── GEOMETRY ─────────────────────────────────────────────────────────────────────────

# PORT: boolitem.c compute_label_bool_item
@pce function compute_label_bool_item(b::BoolItem, lw::Ref{Int}, lh::Ref{Int})::Nothing
    if b.show_label == ON
        isDefault(b.label_font) && obtainClassVariablesObject(b)

        dia_label_size(b, lw, lh, nothing)
        lw[] += valInt(getAvgCharWidthFont(b.label_font))
        notDefault(b.label_width) && (lw[] = max(valInt(b.label_width), lw[]))
    else
        lw[] = lh[] = 0
    end
end

# PORT: boolitem.c knob_pad
@inline knob_pad(sh::Int)::Int = max(2, div(sh, 10))
# PORT: boolitem.c focus_margin
@inline focus_margin(sh::Int)::Int = knob_pad(sh) + 2

# PORT: boolitem.c compute_bool_item
"""
Compute the layout: the label at (0,ly), the track at (sx,sy) of size sw x sh. The track
size is scaled for the display resolution. The track has a margin fm around it for the focus
ring.
"""
@pce function compute_bool_item(
    b::BoolItem, ly::Ref{Int}, sx::Ref{Int}, sy::Ref{Int}, sw::Ref{Int}, sh::Ref{Int}
)::Nothing
    rlw, rlh = Ref(0), Ref(0)

    obtainClassVariablesObject(b)
    compute_label_bool_item(b, rlw, rlh)
    lw, lh = rlw[], rlh[]
    # no label: lay out as if there is one, so the reference is a text baseline
    lh == 0 && (lh = valInt(getHeightFont(b.label_font)))
    sw[] = valInt(b.switch_size.w)
    sh[] = valInt(b.switch_size.h)
    fm = focus_margin(sh[])
    hm = max(lh, sh[] + 2 * fm)

    sx[] = lw + fm
    ly[] = div(hm - lh, 2)
    sy[] = div(hm - sh[], 2)
end

# PORT: boolitem.c computeBoolItem
@pce function computeBoolItem(b::BoolItem)::status
    if notNil(b.request_compute)
        ly, sx, sy, sw, sh = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)
        lw, lh = Ref(0), Ref(0)

        compute_bool_item(b, ly, sx, sy, sw, sh)
        compute_label_bool_item(b, lw, lh)

        fm = focus_margin(sh[])

        @CHANGING_GRAPHICAL b begin
            area = b.area
            @assign area w toInt(sx[] + sw[] + fm)
            @assign area h toInt(max(lh[], sh[] + 2 * fm))
        end

        @assign b request_compute NIL
    end

    return SUCCEED
end

# PORT: boolitem.c getReferenceBoolItem
@pce function getReferenceBoolItem(b::BoolItem)::Union{Nothing, Point}
    ref::PceAny = getReferenceDialogItem(b)

    if ref === nothing
        ly, sx, sy, sw, sh = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)

        ComputeGraphical(b)
        compute_bool_item(b, ly, sx, sy, sw, sh)
        ascent = valInt(getAscentFont(b.label_font))

        ref = answerObject(GD.ClassPoint, ZERO, toInt(ascent + ly[]))
    end

    return ref
end

# PORT: boolitem.c getLabelWidthBoolItem
@pce function getLabelWidthBoolItem(b::BoolItem)::PceInt
    lw, lh = Ref(0), Ref(0)

    compute_label_bool_item(b, lw, lh)
    return toInt(lw[])
end

# PORT: boolitem.c labelWidthBoolItem
@pce function labelWidthBoolItem(b::BoolItem, w::PceInt)::status
    if b.show_label == ON && b.label_width != w
        @assign b label_width w
        @CHANGING_GRAPHICAL b requestComputeGraphical(b, DEFAULT)
    end

    return SUCCEED
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# PORT: boolitem.c RedrawAreaBoolItem
@pce function RedrawAreaBoolItem(b::BoolItem, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    rly, rsx, rsy, rsw, rsh = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)
    pos = valInt(b.knob_position)
    lflags = b.active == ON ? 0 : LABEL_INACTIVE

    initialiseDeviceGraphical(b, rx, ry, rw, rh)
    x, y, w, h = NormaliseArea(rx[], ry[], rw[], rh[])
    compute_bool_item(b, rly, rsx, rsy, rsw, rsh)
    ly, sx, sy, sw, sh = rly[], rsx[], rsy[], rsw[], rsh[]
    r_clear(x, y, w, h)

    if b.show_label == ON
        ex = valInt(getAvgCharWidthFont(b.label_font))

        RedrawLabelDialogItem(
            b, accelerator_code(b.accelerator),
            x, y + ly, sx - focus_margin(sh) - ex, 0,
            b.label_format, NAME_top, lflags
        )
    end

    tx, ty = x + sx, y + sy
    pad = knob_pad(sh)
    d = sh - 2 * pad
    kx = tx + pad + div((sw - sh) * pos, 100)
    track = pos >= 50 ? b.on_colour : b.off_colour

    b.active == OFF && r_push_group()  # faded, as the label
    r_thickness(0)
    r_dash(NAME_none)
    r_pill(tx, ty, sw, sh, track)
    r_arc(kx, ty + pad, d, d, 0, 360, NAME_none, b.knob_colour)
    b.active == OFF && r_pop_group_with_alpha(INACTIVE_ALPHA)

    if hasInputFocusDialogItem(b)
        m = focus_margin(sh) - 1       # a gap, so it shows on the track

        old = r_colour(b.on_colour)
        r_thickness(1)
        r_pill_outline(tx - m, ty - m, sw + 2 * m, sh + 2 * m)
        r_colour(old)
    end
    r_thickness(1)

    return RedrawAreaGraphical(b, a)
end

# ── ANIMATION ────────────────────────────────────────────────────────────────────────

# PORT: boolitem.c knob_target
@pce function knob_target(b::BoolItem)::Int
    return b.displayed_value == ON ? 100 : 0
end

# PORT: boolitem.c animateBoolItem
@pce function animateBoolItem(b::BoolItem)::status
    pos = valInt(b.knob_position)
    target = knob_target(b)

    if pos < target
        pos = min(target, pos + KNOB_STEP)
    elseif pos > target
        pos = max(target, pos - KNOB_STEP)
    end

    @assign b knob_position toInt(pos)
    changedDialogItem(b)

    pos == target && notNil(b.timer) && stopTimer(b.timer)

    return SUCCEED
end

# PORT: boolitem.c move_knob
"""
Move the knob to its target. Animate only if we are displayed, i.e., the user can see it
move.

`->initialise` comes here before `knob_position` has a value: it is @nil then, of which
valInt() makes 0.
"""
@pce function move_knob(b::BoolItem)::Nothing
    valInt(b.knob_position) == knob_target(b) && return nothing

    if getIsDisplayedGraphical(b, DEFAULT) == ON
        if isNil(b.timer)
            @assign b timer newObject(
                GD.ClassTimer, toNum(KNOB_TICK), newObject(GD.ClassMessage, b, NAME_animate)
            )
        end
        startTimer(b.timer, NAME_repeat, DEFAULT)
    else
        @assign b knob_position toInt(knob_target(b))
        changedDialogItem(b)
    end
end

# ── EVENT HANDLING ───────────────────────────────────────────────────────────────────

# PORT: boolitem.c WantsKeyboardFocusBoolItem
@pce function WantsKeyboardFocusBoolItem(b::BoolItem)::status
    return b.active == ON
end

# PORT: boolitem.c toggleBoolItem
@pce function toggleBoolItem(b::BoolItem)::status
    displayedValueBoolItem(b, b.displayed_value == ON ? OFF : ON)

    sendPCE(b.device, NAME_modifiedItem, b, ON) || applyBoolItem(b, ON)

    return SUCCEED
end

# PORT: boolitem.c keyBoolItem
"As a check box on Windows and Gnome, the accelerator focusses and toggles the item."
@pce function keyBoolItem(b::BoolItem, key::Name)::status
    if b.active == ON && isName(b.accelerator) && b.accelerator == key
        sendPCE(b, NAME_keyboardFocus, ON)
        return toggleBoolItem(b)
    end

    return FAIL
end

# PORT: boolitem.c eventBoolItem
@pce function eventBoolItem(b::BoolItem, ev::EventObj)::status
    eventDialogItem(b, ev) && return SUCCEED

    if b.active == ON
        infocus = getKeyboardFocusGraphical(b) == ON

        if isAEvent(ev, NAME_focus)
            changedDialogItem(b)
            return SUCCEED
        end

        if isAEvent(ev, NAME_msLeftDown)
            infocus || sendPCE(b, NAME_keyboardFocus, ON)
            return SUCCEED
        end

        isAEvent(ev, NAME_msLeftUp) && return toggleBoolItem(b)

        if infocus && (ev.id == toInt(Int(' ')) || ev.id == toInt(13))
            return toggleBoolItem(b)
        end
    end

    return FAIL
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: boolitem.c displayedValueBoolItem
@pce function displayedValueBoolItem(b::BoolItem, val::BoolObj)::status
    if b.displayed_value != val
        @assign b displayed_value val
        move_knob(b)
    end

    return SUCCEED
end

# PORT: boolitem.c showLabelBoolItem
@pce function showLabelBoolItem(b::BoolItem, val::BoolObj)::status
    return assignGraphical(b, NAME_showLabel, val)
end

# PORT: boolitem.c switchSizeBoolItem
@pce function switchSizeBoolItem(b::BoolItem, sz::Size)::status
    return assignGraphical(b, NAME_switchSize, sz)
end

# PORT: boolitem.c onColourBoolItem
@pce function onColourBoolItem(b::BoolItem, c::Colour)::status
    return assignGraphical(b, NAME_onColour, c)
end

# PORT: boolitem.c offColourBoolItem
@pce function offColourBoolItem(b::BoolItem, c::Colour)::status
    return assignGraphical(b, NAME_offColour, c)
end

# PORT: boolitem.c knobColourBoolItem
@pce function knobColourBoolItem(b::BoolItem, c::Colour)::status
    return assignGraphical(b, NAME_knobColour, c)
end

# ── COMMUNICATION ────────────────────────────────────────────────────────────────────

# PORT: boolitem.c selectionBoolItem
@pce function selectionBoolItem(b::BoolItem, val::BoolObj)::status
    @assign b selection val

    return displayedValueBoolItem(b, val)
end

# PORT: boolitem.c getSelectionBoolItem
@pce function getSelectionBoolItem(b::BoolItem)::Union{Nothing, BoolObj}
    @assign b selection b.displayed_value

    return b.selection
end

# PORT: boolitem.c getModifiedBoolItem
@pce function getModifiedBoolItem(b::BoolItem)::BoolObj
    return b.selection == b.displayed_value ? OFF : ON
end

# PORT: boolitem.c modifiedBoolItem
@pce function modifiedBoolItem(b::BoolItem, val::BoolObj)::status
    val == OFF && displayedValueBoolItem(b, b.selection)

    return SUCCEED
end

# PORT: boolitem.c getDefaultBoolItem
@pce function getDefaultBoolItem(b::BoolItem)::Union{Nothing, BoolObj}
    return checkType(b.default_value, GD.TypeBool, b)
end

# PORT: boolitem.c defaultBoolItem
@pce function defaultBoolItem(b::BoolItem, val::PceAny)::status
    if b.default_value != val
        @assign b default_value val

        return restoreBoolItem(b)
    end

    return SUCCEED
end

# PORT: boolitem.c restoreBoolItem
@pce function restoreBoolItem(b::BoolItem)::status
    val = getDefaultBoolItem(b)
    val !== nothing && return selectionBoolItem(b, val)

    return FAIL
end

# PORT: boolitem.c applyBoolItem
@pce function applyBoolItem(b::BoolItem, always::BoolObj)::status
    if instanceOfObject(b.message, GD.ClassCode) &&
        (always == ON || getModifiedBoolItem(b) == ON) &&
        (val = getSelectionBoolItem(b)) !== nothing
        forwardReceiverCode(b.message, b, val)
        return SUCCEED
    end

    return FAIL
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: boolitem.c T_initialise as T_initialise_boolitem
const T_initialise_boolitem = [
    "name=[name]", "selection=[bool|function]", "message=[code]*"
]

# Instance Variables

# PORT: boolitem.c var_bool_item
const var_bool_item = vardecl[
    SV(
        NAME_selection, "bool", IV_GET | IV_STORE, selectionBoolItem,
        NAME_selection, "Current selection"
    ),
    IV(
        NAME_default, "bool|function", IV_NONE,
        NAME_apply, "The default selection or function to get it"
    ),
    SV(
        NAME_displayedValue, "bool", IV_GET | IV_STORE, displayedValueBoolItem,
        NAME_selection, "Currently displayed value"
    ),
    SV(
        NAME_showLabel, "bool", IV_GET | IV_STORE, showLabelBoolItem,
        NAME_appearance, "Whether label is shown"
    ),
    SV(
        NAME_switchSize, "size", IV_GET | IV_STORE, switchSizeBoolItem,
        NAME_appearance, "Size of the track (before scaling)"
    ),
    SV(
        NAME_onColour, "colour", IV_GET | IV_STORE, onColourBoolItem,
        NAME_appearance, "Colour of the track if @on"
    ),
    SV(
        NAME_offColour, "colour", IV_GET | IV_STORE, offColourBoolItem,
        NAME_appearance, "Colour of the track if @off"
    ),
    SV(
        NAME_knobColour, "colour", IV_GET | IV_STORE, knobColourBoolItem,
        NAME_appearance, "Colour of the knob"
    ),
    IV(
        NAME_knobPosition, "0..100", IV_GET,
        NAME_appearance, "Position of the knob in % of its travel"
    ),
    IV(NAME_timer, "timer*", IV_NONE, NAME_appearance, "Timer that animates the knob")
]

# Send Methods

# PORT: boolitem.c send_bool_item
const send_bool_item = senddecl[
    SM(NAME_compute, 0, nothing, computeBoolItem, DEFAULT, "Compute desired size"),
    SM(NAME_event, 1, "event", eventBoolItem, DEFAULT, "Process an event"),
    SM(
        NAME_initialise, 3, T_initialise_boolitem, initialiseBoolItem,
        DEFAULT, "Create from label, default and message"
    ),
    SM(
        NAME_unlink, 0, nothing, unlinkBoolItem,
        DEFAULT, "Stop and destroy the animation timer"
    ),
    SM(
        NAME_key, 1, "key=name", keyBoolItem,
        NAME_accelerator, "Toggle if key is my accelerator"
    ),
    SM(
        NAME_WantsKeyboardFocus, 0, nothing, WantsKeyboardFocusBoolItem,
        NAME_event, "Test if ready to accept input (active)"
    ),
    SM(
        NAME_animate, 0, nothing, animateBoolItem,
        NAME_appearance, "Move the knob a step towards its position"
    ),
    SM(
        NAME_toggle, 0, nothing, toggleBoolItem,
        NAME_selection, "Invert the value as if clicked"
    ),
    SM(
        NAME_apply, 1, "always=[bool]", applyBoolItem,
        NAME_apply, "->execute if <-modified or @on"
    ),
    SM(
        NAME_default, 1, "value=bool|function", defaultBoolItem,
        NAME_apply, "Set variable -default and ->selection"
    ),
    SM(NAME_modified, 1, "bool", modifiedBoolItem, NAME_apply, "Reset modified flag"),
    SM(
        NAME_restore, 0, nothing, restoreBoolItem,
        NAME_apply, "Set ->selection to <-default"
    ),
    SM(
        NAME_labelWidth, 1, "pixels=[int]", labelWidthBoolItem,
        NAME_layout, "Set width of label in pixels"
    )
]

# Get Methods

# PORT: boolitem.c get_bool_item
const get_bool_item = getdecl[
    GM(
        NAME_reference, 0, "point", nothing, getReferenceBoolItem,
        DEFAULT, "Baseline of label"
    ),
    GM(
        NAME_default, 0, "bool", nothing, getDefaultBoolItem,
        NAME_apply, "Current default value"
    ),
    GM(
        NAME_modified, 0, "bool", nothing, getModifiedBoolItem,
        NAME_apply, "If @on, the value has been modified"
    ),
    GM(
        NAME_labelWidth, 0, "int", nothing, getLabelWidthBoolItem,
        NAME_layout, "Get minimal width required for label"
    ),
    GM(
        NAME_selection, 0, "bool", nothing, getSelectionBoolItem,
        NAME_selection, "Current value of the selection"
    )
]

# Resources

# PORT: boolitem.c rc_bool_item
const rc_bool_item = classvardecl[
    RC(NAME_switchSize, "size", "size(40,22)", "Size of the track (before scaling)"),
    RC(NAME_onColour, "colour", "ui_accent", "Colour of the track if @on"),
    RC(NAME_offColour, "colour", "grey70", "Colour of the track if @off"),
    RC(NAME_knobColour, "colour", "white", "Colour of the knob"),
    RC(
        NAME_inactiveColour, RC_REFINE, "@nil",
        "@nil: an inactive switch fades rather than using fixed colours"
    )
]

# Class Declaration

# PORT: boolitem.c bool_item_termnames
const bool_item_termnames = [NAME_label, NAME_selection, NAME_message]

# PORT: boolitem.c bool_item_decls
const bool_item_decls = ClassDecl(
    var_bool_item, send_bool_item, get_bool_item, rc_bool_item, 3, bool_item_termnames
)

# PORT: boolitem.c makeClassBoolItem
@pce function makeClassBoolItem(class::Class)::status
    declareClass(class, bool_item_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaBoolItem))

    return SUCCEED
end
