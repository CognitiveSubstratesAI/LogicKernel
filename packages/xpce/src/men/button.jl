# UPSTREAM: swipl-devel packages/xpce/src/men/button.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: button.c initialiseButton
@pce function initialiseButton(b::Button, name::Name, msg::Message, acc::Name)::status
    createDialogItem(b, name)

    @assign b default_button OFF
    @assign b danger OFF
    @assign b show_focus_border ON

    @assign b message msg
    if notDefault(acc)                 # fixed: see ->accelerator
        @assign b accelerator normaliseAccelerator(acc)
        @assign b accelerator_fixed ON
    end

    return requestComputeGraphical(b, DEFAULT)
end

# The character of accelerator `a` that is underlined in a label, or 0.  As on Windows, Gnome and
# KDE, the underlines are only shown while Alt (Option on MacOS) is held, unless the class
# variable dialog_item.accelerator_cues says `always` (or `never`).  The window system reports Alt
# through acceleratorCuesFrame().  A popup opened from the keyboard shows them anyway: see
# accelerator_key().

"The static variables of button.c: `alt_held`, and those of `keyButton`."
mutable struct button_state
    alt_held::Bool
    ret::Union{Nothing, Name}
    esc::Union{Nothing, Name}
    cmd_period::Union{Nothing, Name}
end
const S_button = button_state(false, nothing, nothing, nothing)

# PORT: button.c accelerator_cues
@pce function accelerator_cues()::Name
    mode = getClassVariableValueClass(GD.ClassDialogItem, NAME_acceleratorCues)

    return mode !== nothing ? mode : NAME_alt
end

# PORT: button.c accelerator_code
@pce function accelerator_code(a::Name)::Int
    mode = accelerator_cues()

    (mode == NAME_never || (mode == NAME_alt && !S_button.alt_held)) && return 0

    return accelerator_key(a)
end

# PORT: button.c acceleratorCuesFrame
"""
    acceleratorCuesFrame(fr, held)

Alt went down or up in frame `fr`. Redraw it if the underlines change. That includes the windows displayed inside its
windows, such as the dialogs on the tabs of a tabbed_window, which are not members of the frame, and the open popups, which
are frames of their own. A freed frame left in <-frames of the display has a NIL <-members, but keeps its <-kind as names
are not reset.
"""
@pce function acceleratorCuesFrame(fr::Union{Nothing, FrameObj}, held::Bool)::status
    if S_button.alt_held != held
        S_button.alt_held = held

        if fr !== nothing && notNil(fr) && !isFreeingObj(fr) &&
            accelerator_cues() == NAME_alt
            agenda = Chain(answerObject(GD.ClassChain))
            cell::Cell = fr.members.head

            @for_cell cell fr.members appendChain(agenda, cell.value)
            if notNil(fr.display)
                fc::Cell = fr.display.frames.head
                @for_cell fc fr.display.frames begin
                    pf = FrameObj(fc.value)

                    if pf != fr && pf.kind == NAME_popup &&
                        !onFlag(pf, F_FREED | F_FREEING) && notNil(pf.members)
                        @for_cell cell pf.members appendChain(agenda, cell.value)
                    end
                end
            end

            while (dev = getDeleteHeadChain(agenda)) !== nothing
                instanceOfObject(dev, GD.ClassWindow) && sendPCE(dev, NAME_redraw)

                graphicals = Device(dev).graphicals
                @for_cell cell graphicals begin
                    if instanceOfObject(cell.value, GD.ClassDevice)
                        appendChain(agenda, cell.value)
                    end
                end
            end

            doneObject(agenda)
        end
    end

    return SUCCEED
end

# PORT: button.c accelerator_key
@pce function accelerator_key(a::Name)::Int
    if isName(a)
        s = name_chars(a)

        if char_at(s, 0) == Int('\\') && char_at(s, 1) == Int('e') &&
            isalpha_char(char_at(s, 2)) && char_at(s, 3) == EOS
            return char_at(s, 2)
        end
        char_at(s, 1) == EOS && isalpha_char(char_at(s, 0)) && return char_at(s, 0)
    end

    return 0
end

# Draw face of the button. This is really a mess. There are simply too many style and other
# options. In addition, the Motif/Gtk choice to draw a large sunken region around the
# focus/default button make the mess even bigger. We generally should not do that for all buttons
# (i.e. not for closely stacked buttons in a button-bar, which means normally not for buttons
# having images.
#
# The face of a button: a flat rounded box.  The default button is filled with the accent colour.
# A pressed button is darker, an inactive one faded.  The keyboard focus is shown by a wider
# border in the accent colour or, on the default button, a white ring inside the border.  Both
# stay inside the area of the button.
#
# A danger button (->danger) starts a destructive action.  It uses <-danger_colour for its border
# and label or, if it is the default button, as fill with a label in <-danger_foreground.

# PORT: button.c is_pressed
@pce function is_pressed(b::Button)::Bool
    return b.status == NAME_preview || b.status == NAME_execute
end

# PORT: button.c accent_face
@pce function accent_face(b::Button, defb::Bool)::Bool
    return defb && b.active == ON && !is_pressed(b)
end

# PORT: button.c danger_face
@pce function danger_face(b::Button)::Bool
    return b.danger == ON && b.active == ON
end

# PORT: button.c label_colour
"Colour of the label, or NULL to use the default"
@pce function label_colour(b::Button, defb::Bool)::PceAny
    accent_face(b, defb) && return getClassVariableValueObject(
        b, b.danger == ON ? NAME_dangerForeground : NAME_selectedForeground
    )
    danger_face(b) && return getClassVariableValueObject(b, NAME_dangerColour)

    return nothing
end

# PORT: button.c draw_generic_button_face
@pce function draw_generic_button_face(
    b::Button, x::Int, y::Int, w::Int, h::Int, up::Bool, defb::Bool, focus::Bool
)::Nothing
    r = valInt(b.radius)
    pen = valInt(b.pen)
    accent = accent_face(b, defb)

    if is_pressed(b)
        fill = getClassVariableValueObject(b, NAME_pressedColour)
    elseif accent
        fill = getClassVariableValueObject(
            b, b.danger == ON ? NAME_dangerColour : NAME_accentColour
        )
    else
        fill = getClassVariableValueObject(b, NAME_faceColour)
    end
    if accent
        border = fill
    elseif focus
        border = getClassVariableValueObject(b, NAME_accentColour)
        pen += 1
    elseif danger_face(b)
        border = getClassVariableValueObject(b, NAME_dangerColour)
    else
        border = getClassVariableValueObject(b, NAME_borderColour)
    end

    b.active == OFF && r_push_group()
    old = r_colour(border)
    r_dash(NAME_none)
    r_thickness(pen)
    r_smooth_box(x, y, w, h, r, fill)
    b.active == OFF && r_pop_group_with_alpha(INACTIVE_ALPHA)

    if focus && accent                 # ring inside the accent face
        m = pen + 1

        r_colour(label_colour(b, defb))
        r_thickness(1)
        r_smooth_box(x + m, y + m, w - 2 * m, h - 2 * m, max(0, r - m), NIL)
    end

    r_thickness(1)
    r_colour(old)
end

# A button with a popup shows a marker at its right: <-popup_image or a down chevron.  If the
# button also has a message it is a split button: a line separates the label, which runs the
# message, from the marker, which opens the popup.  See on_popup_marker().

# PORT: button.c popup_marker_width
@pce function popup_marker_width(b::Button)::Int
    ex = valNum(getExFont(b.label_font))

    notNil(b.popup_image) && return valInt(b.popup_image.size.w) + unsafe_trunc(Int, ex)

    return unsafe_trunc(Int, ex * 2.5 + 0.5)
end

# PORT: button.c draw_button_popup_indicator
@pce function draw_button_popup_indicator(
    b::Button, x::Int, y::Int, w::Int, h::Int, up::Bool
)::Int
    rm = popup_marker_width(b)         # required right margin
    ex = valNum(getExFont(b.label_font))

    if notNil(b.popup_image)
        iw = valInt(b.popup_image.size.w)
        ih = valInt(b.popup_image.size.h)

        r_image(b.popup_image, 0, 0, x + w - rm, y + div(h - ih, 2), iw, ih)
    else
        cw = ex * 0.9                  # the chevron
        ch = cw * 0.5
        cx = x + w - rm + (rm - cw) / 2.0 - (b.message != NIL ? 0 : ex * 0.3)
        cy = y + (h - ch) / 2.0
        old::PceAny = nothing

        b.active == OFF && (old = r_colour(ws_3d_grey()))         # as the inactive label
        r_chevron(cx, cy, cw, max(1.5, ex / 5.0))
        old !== nothing && r_colour(old)

        if notNil(b.message)           # split button
            c = r_colour(getClassVariableValueObject(b, NAME_separatorColour))

            r_thickness(1)
            r_line(x + w - rm, y + h / 4.0, x + w - rm, y + h - h / 4.0)
            r_colour(c)
        end
    end

    return rm
end

# PORT: button.c on_popup_marker
"""
    on_popup_marker(b, ev)

True if `ev` is on the popup marker, so it opens the popup. A button without a message is all marker.
"""
@pce function on_popup_marker(b::Button, ev::EventObj)::Bool
    X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

    isNil(b.popup) && return false
    isNil(b.message) && return true

    return get_xy_event(ev, b, ON, X, Y) &&
           valInt(X[]) >= valInt(b.area.w) - popup_marker_width(b)
end

# PORT: button.c RedrawAreaButton
@pce function RedrawAreaButton(b::Button, a::Area)::status
    rm = 0                             # right-margin
    flags = 0
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)

    b.active == OFF && (flags |= LABEL_INACTIVE)

    up = b.status == NAME_active || b.status == NAME_inactive
    defb = b.default_button == ON
    initialiseDeviceGraphical(b, rx, ry, rw, rh)
    x, y, w, h = NormaliseArea(rx[], ry[], rw[], rh[])

    if (sw = getWindowGraphical(b)) !== nothing
        kbf = sw.keyboard_focus == b   # Button has keyboard focus
        focus = sw.input_focus == ON
    else
        kbf = focus = false            # should not happen
    end

    draw_generic_button_face(b, x, y, w, h, up, defb, kbf && focus)

    old::PceAny = nothing
    lc = label_colour(b, defb)
    lc !== nothing && (old = r_colour(lc))

    if notNil(b.popup) && !instanceOfObject(b.label, GD.ClassImage)
        rm = draw_button_popup_indicator(b, x, y, w, h, up)
    end

    RedrawLabelDialogItem(
        b, accelerator_code(b.accelerator), x, y, w - rm, h, NAME_center, NAME_center, flags
    )
    old !== nothing && r_colour(old)

    return RedrawAreaGraphical(b, a)
end

# PORT: button.c computeButton
@pce function computeButton(b::Button)::status
    if notNil(b.request_compute)
        rw, rh, isimage = Ref(0), Ref(0), Ref(false)

        @TRY obtainClassVariablesObject(b)

        dia_label_size(b, rw, rh, isimage)
        w, h = rw[], rh[]

        if isimage[]
            w += 4
            h += 4
        else                           # sync with draw_button_popup_indicator()
            size = Size(getClassVariableValueObject(b, NAME_size))

            h += 6
            w += 10 + valInt(b.radius)
            if notNil(b.popup)
                w += popup_marker_width(b)
                if notNil(b.message)   # room between label and separator
                    w += valInt(getExFont(b.label_font))
                end
            end
            w = max(valInt(size.w), w)
            h = max(valInt(size.h), h)
        end

        @CHANGING_GRAPHICAL b begin
            area = b.area
            @assign area w toInt(w)
            @assign area h toInt(h)
        end

        @assign b request_compute NIL
    end

    return SUCCEED
end

# PORT: button.c getReferenceButton
@pce function getReferenceButton(b::Button)::Union{Nothing, Point}
    ref::PceAny = getReferenceDialogItem(b)

    if ref === nothing && !instanceOfObject(b.label, GD.ClassImage)
        rx = 0

        ComputeGraphical(b)
        fh = valInt(getHeightFont(b.label_font))
        ascent = valInt(getAscentFont(b.label_font))
        h = valInt(b.area.h)

        ref = answerObject(GD.ClassPoint, toInt(rx), toInt(div(h - fh, 2) + ascent))
    end

    return ref
end

# PORT: button.c statusButton
@pce function statusButton(b::Button, stat::Name)::status
    if stat != b.status
        oldstat = b.status

        @assign b status stat

        # These are equal: do not redraw
        if !(
            (stat == NAME_active || stat == NAME_inactive) &&
            (oldstat == NAME_active || oldstat == NAME_inactive)
        )
            changedDialogItem(b)
        end
    end

    return SUCCEED
end

# PORT: button.c makeButtonGesture
@pce function makeButtonGesture()::status
    isdefined(GD, :GESTURE_button) && return SUCCEED

    gesture = globalObject(
        NAME_ButtonGesture, GD.ClassClickGesture,
        NAME_left, DEFAULT, DEFAULT,
        newObject(GD.ClassMessage, GD.RECEIVER, NAME_execute),
        newObject(GD.ClassMessage, GD.RECEIVER, NAME_status, NAME_preview),
        newObject(GD.ClassMessage, GD.RECEIVER, NAME_cancel)
    )

    @pceassert gesture !== nothing
    GD.GESTURE_button = ClickGesture(gesture)
    return SUCCEED
end

# PORT: button.c WantsKeyboardFocusButton
@pce function WantsKeyboardFocusButton(b::Button)::status
    return b.active == ON
end

# PORT: button.c eventButton
@pce function eventButton(b::Button, ev::EventObj)::status
    eventDialogItem(b, ev) && return SUCCEED

    if b.active == ON
        infocus = getKeyboardFocusGraphical(b) == ON

        makeButtonGesture()

        if infocus && isAEvent(ev, NAME_keyboard) &&
            valInt(ev.buttons) & (BUTTON_control | BUTTON_meta | BUTTON_gui) == 0
            if notNil(b.popup) && (    # Down, or the button only has a popup
                ev.id == NAME_cursorDown ||
                (
                    isNil(b.message) &&
                    (
                        ev.id == NAME_RET || ev.id == toInt(13) ||
                        ev.id == toInt(Int(' '))
                    )
                )
            )
                return keyboardPopupGesture(b)
            end

            if ev.id == NAME_RET || ev.id == toInt(13) ||
                ev.id == toInt(Int(' '))              # Return, Space: press
                sendPCE(b, NAME_execute)
                return SUCCEED
            end
        end

        if isAEvent(ev, NAME_msLeftDown) && !infocus
            sendPCE(b, NAME_keyboardFocus, ON)
        end

        if isAEvent(ev, NAME_msLeftDown) && on_popup_marker(b, ev)
            return postPopupGestureEvent(ev)
        end

        if isAEvent(ev, NAME_focus)
            changedDialogItem(b)
            return SUCCEED
        end

        return eventGesture(GD.GESTURE_button, ev)
    end

    return FAIL
end

# Return runs the default button.  Escape, and Command-period on MacOS, run a button named
# `cancel`, as in the dialogs of Windows, Gnome and MacOS.

# PORT: button.c keyButton
@pce function keyButton(b::Button, key::Name)::status
    if b.active == ON
        if S_button.ret === nothing
            S_button.ret = CtoName("RET")
            S_button.esc = CtoName("\\e")
            S_button.cmd_period = CtoName("\\s-.")
        end

        if (key == S_button.esc || key == S_button.cmd_period) && b.name == NAME_cancel
            return sendPCE(b, NAME_execute)
        end

        if b.accelerator == key && notNil(b.popup) && isNil(b.message)
            return keyboardPopupGesture(b)
        end

        if b.accelerator == key || (b.default_button == ON && key == S_button.ret)
            return sendPCE(b, NAME_execute)
        end
    end

    return FAIL
end

# PORT: button.c executeButton
@pce function executeButton(b::Button)::status
    if notNil(b.message)
        d = getDisplayGraphical(b)

        addCodeReference(b)
        d !== nothing && busyCursorDisplay(d, DEFAULT, DEFAULT)
        statusButton(b, NAME_execute)
        sendPCE(b, NAME_forward)
        d !== nothing && busyCursorDisplay(d, NIL, DEFAULT)

        isFreedObj(b) || statusButton(b, NAME_inactive)
        delCodeReference(b)
    end

    return SUCCEED
end

# PORT: button.c forwardButton
@pce function forwardButton(b::Button)::status
    isNil(b.message) && return SUCCEED

    notDefault(b.message) && return forwardReceiverCode(b.message, b)

    return sendPCE(b.device, b.name)
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: button.c defaultButtonButton
@pce function defaultButtonButton(b::Button, val::BoolObj)::status
    isDefault(val) && (val = ON)

    if hasSendMethodObject(b.device, NAME_defaultButton)
        return sendPCE(b.device, NAME_defaultButton, b)
    else
        @assign b default_button val
    end

    return SUCCEED
end

# PORT: button.c isApplyButton
@pce function isApplyButton(b::Button)::status
    b.name == NAME_apply && return SUCCEED

    if instanceOfObject(b.message, GD.ClassMessage)
        m = Message(b.message)

        m.selector == NAME_apply && return SUCCEED
    end

    return FAIL
end

# PORT: button.c radiusButton
@pce function radiusButton(b::Button, radius::PceInt)::status
    return assignGraphical(b, NAME_radius, radius)
end

# PORT: button.c popupButton
@pce function popupButton(b::Button, p::PopupObj)::status
    return assignGraphical(b, NAME_popup, p)
end

# PORT: button.c getPopupButton
@pce function getPopupButton(b::Button, create::BoolObj)::Union{Nothing, PopupObj}
    if notNil(b.popup) || create != ON
        return b.popup
    else
        p = newObject(GD.ClassPopup, b.label)

        sendPCE(
            p, NAME_append,
            newObject(
                GD.ClassMenuItem,
                b.name,
                newObject(GD.ClassMessage, Arg(1), NAME_execute),
                b.label
            )
        )
        popupButton(b, p)
        return p
    end
end

# PORT: button.c labelButton
@pce function labelButton(b::Button, label::PceAny)::status
    if b.label != label
        ltype = instanceOfObject(label, GD.ClassImage)
        sametype = instanceOfObject(b.label, GD.ClassImage) == ltype

        if !sametype
            @assign b radius (ltype ? ZERO : getClassVariableValueObject(b, NAME_radius))
            @assign b show_focus_border (ltype ? OFF : ON)
        end
        assignGraphical(b, NAME_label, label)
    end

    return SUCCEED
end

# PORT: button.c dangerButton
@pce function dangerButton(b::Button, val::BoolObj)::status
    return assignGraphical(b, NAME_danger, val)
end

# PORT: button.c showFocusBorderButton
@pce function showFocusBorderButton(b::Button, show::BoolObj)::status
    return assignGraphical(b, NAME_showFocusBorder, show)
end

# PORT: button.c shadowButton
@pce function shadowButton(b::Button, shadow::PceInt)::status
    return assignGraphical(b, NAME_shadow, shadow)
end

# PORT: button.c popupImageButton
@pce function popupImageButton(b::Button, img::Image)::status
    return assignGraphical(b, NAME_popupImage, img)
end

# PORT: button.c getSelectionButton
@pce function getSelectionButton(b::Button)::Union{Nothing, Name}
    return b.label
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: button.c T_initialise as T_initialise_button
const T_initialise_button = ["name=name", "message=[code]*", "label=[name]"]

# Instance Variables

# PORT: button.c var_button
const var_button = vardecl[
    SV(
        NAME_radius, "int", IV_GET | IV_STORE, radiusButton,
        NAME_appearance, "Rounding radius for corners"
    ),
    SV(
        NAME_shadow, "int", IV_GET | IV_STORE, shadowButton,
        NAME_appearance, "Shadow shown around the box"
    ),
    SV(
        NAME_popupImage, "image*", IV_GET | IV_STORE, popupImageButton,
        NAME_appearance, "Indication that button has a popup menu"
    ),
    SV(
        NAME_defaultButton, "[bool]", IV_GET | IV_STORE, defaultButtonButton,
        NAME_accelerator, "Button is default button for its <-device"
    ),
    SV(
        NAME_danger, "bool", IV_GET | IV_STORE, dangerButton,
        NAME_appearance, "Button starts a destructive action"
    ),
    SV(
        NAME_showFocusBorder, "bool", IV_GET | IV_STORE, showFocusBorderButton,
        NAME_appearance, "Show wide border around focus/default button"
    )
]

# Send Methods

# PORT: button.c send_button
const send_button = senddecl[
    SM(
        NAME_compute, 0, nothing, computeButton,
        DEFAULT, "Compute desired size (from command)"
    ),
    SM(NAME_event, 1, "event", eventButton, DEFAULT, "Process an event"),
    SM(
        NAME_initialise, 3, T_initialise_button, initialiseButton,
        DEFAULT, "Create from name and command"
    ),
    SM(
        NAME_status, 1, "{inactive,active,preview,execute}", statusButton,
        DEFAULT, "Status for event-processing"
    ),
    SM(NAME_popup, 1, "popup*", popupButton, DEFAULT, "Associated popup menu"),
    SM(
        NAME_key, 1, "key=name", keyButton,
        NAME_accelerator, "Handle accelerator key `name'"
    ),
    SM(NAME_execute, 0, nothing, executeButton, NAME_action, "->forward and deal with UI"),
    SM(NAME_forward, 0, nothing, forwardButton, NAME_action, "Perform associated action"),
    SM(NAME_font, 1, "font", labelFontDialogItem, NAME_appearance, "same as ->label_font"),
    SM(
        NAME_WantsKeyboardFocus, 0, nothing, WantsKeyboardFocusButton,
        NAME_event, "Test if ready to accept input"
    ),
    SM(
        NAME_label, 1, "char_array|image*", labelButton,
        NAME_label, "Sets the visible label"
    ),
    SM(
        NAME_selection, 1, "char_array|image*", labelButton,
        NAME_label, "Equivalent to ->label"
    ),
    SM(
        NAME_isApply, 0, nothing, isApplyButton,
        NAME_apply, "Test if button ->apply the dialog"
    )
]

# Get Methods

# PORT: button.c get_button
const get_button = getdecl[
    GM(
        NAME_popup, 1, "popup*", "create=[bool]", getPopupButton,
        DEFAULT, "Associated popup (make one if create = @on)"
    ),
    GM(
        NAME_reference, 0, "point", nothing, getReferenceButton,
        DEFAULT, "Left, baseline of label"
    ),
    GM(
        NAME_selection, 0, "name", nothing, getSelectionButton,
        NAME_label, "Equivalent to <-label"
    )
]

# Resources

# PORT: button.c rc_button
const rc_button = classvardecl[
    RC(NAME_look, RC_REFINE, UXWIN("xpce", "win"), nothing),
    RC(NAME_alignment, "{column,left,center,right}", "center", "Alignment in the row"),
    RC(NAME_labelFont, "font", "normal", "Default font for labels"),
    RC(NAME_labelSuffix, "name", "", "Ensured suffix of label"),
    RC(NAME_pen, "0..", "1", "Thickness of box"),
    RC(
        NAME_selectedForeground, "colour", "ui_selection_foreground",
        "Label colour of the default button"
    ),
    RC(
        NAME_selectedBackground, "colour", "ui_selection_background",
        "Background when in preview mode (Windows menu-bar)"
    ),
    RC(
        NAME_separatorColour, "colour", "ui_inactive",
        "Line between the label and popup marker of a split button"
    ),
    RC(NAME_popupImage, "image*", "@nil", "Image to indicate presence of popup menu"),
    RC(NAME_radius, "0..", "4", "Rounding radius of box"),
    RC(NAME_faceColour, "colour", "ui_button_background", "Fill of the button"),
    RC(
        NAME_pressedColour, "colour", "ui_button_pressed",
        "Fill of the button while it is pressed"
    ),
    RC(NAME_borderColour, "colour", "ui_separator", "Outline of the button"),
    RC(
        NAME_accentColour, "colour", "ui_accent",
        "Fill of the default button and colour of the focus ring"
    ),
    RC(
        NAME_dangerColour, "colour", "ui_danger",
        "Border and label of a danger button; fill if it is the default"
    ),
    RC(
        NAME_dangerForeground, "colour", "ui_danger_foreground",
        "Label of a danger button that is the default button"
    ),
    RC(NAME_shadow, "int", "0", "Shadow shown around the box"),
    RC(NAME_size, "size", UXWIN("size(50,20)", "size(80,24)"), "Minimum size in pixels"),
    RC(
        NAME_elevation, RC_REFINE,
        UXWIN("button", "elevation(@nil, 2, @_dialog_bg)"), nothing
    )
]

# Class Declaration

# PORT: button.c button_termnames
const button_termnames = [NAME_label, NAME_message, NAME_accelerator]

# PORT: button.c button_decls
const button_decls = ClassDecl(
    var_button, send_button, get_button, rc_button, 3, button_termnames
)

# PORT: button.c makeClassButton
@pce function makeClassButton(class::Class)::status
    declareClass(class, button_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaButton))

    return SUCCEED
end
