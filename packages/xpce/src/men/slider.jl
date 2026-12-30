# UPSTREAM: swipl-devel packages/xpce/src/men/slider.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: slider.c SLIDER_HEIGHT
const SLIDER_HEIGHT = 20
# PORT: slider.c VALUE_GAP
const VALUE_GAP = 20

# PORT: slider.c OL_BAR_HEIGHT
const OL_BAR_HEIGHT = 5

# PORT: slider.c initialiseSlider
@pce function initialiseSlider(
    s::Slider, name::Name, low::PceAny, high::PceAny, def::PceAny, msg::Message
)::status
    createDialogItem(s, name)

    @assign s label_width DEFAULT
    @assign s show_label ON
    @assign s show_value ON
    @assign s low low
    @assign s high high
    @assign s message msg
    @assign s width toInt(200)
    @assign s drag OFF
    @assign s step DEFAULT
    @assign s page_step DEFAULT
    @assign s format DEFAULT

    @assign s default_value def
    if !restoreSlider(s)
        @assign s selection s.low
        displayedValueSlider(s, s.low)
    end

    return requestComputeGraphical(s, DEFAULT)
end

# PORT: slider.c convert_value
"""
Numbers are tagged doubles: isInteger() is true for 0.5 too. A value may also be a real
object. A slider between two whole numbers edits integers.
"""
@pce function convert_value(val::PceAny)::Float64
    isNum(val) && return valNum(val)
    instanceOfObject(val, GD.ClassReal) && return valReal(val)

    return 0.0
end

# PORT: slider.c int_slider
@pce function int_slider(s::Slider)::Bool
    l = convert_value(s.low)
    h = convert_value(s.high)

    return isNum(s.low) && isNum(s.high) && l == floor(l) && h == floor(h)
end

"C's `PRIdPTR` of <inttypes.h>."
const PRIdPTR_slider = Sys.iswindows() ? "lld" : "ld"

# C's `snprintf(buf, size, fmt, v)`: the text it leaves in `buf`, at most `size - 1` bytes.
for T in (:Int, :Cdouble)
    @eval function csnprintf_slider(size::Int, fmt::String, v::$T)::String
        buf = zeros(UInt8, size)
        @ccall $CSNPRINTF(buf::Ptr{UInt8}, size::Csize_t, fmt::Cstring; v::$T)::Cint
        return String(buf[1:(findfirst(iszero, buf)::Int - 1)])
    end
end

# PORT: slider.c format_value
"""
A real value is shown with two decimals by default, so the value keeps its width while it
changes. See compute_slider().

C fills the `buf` of `size` bytes its caller gives; here the text is the answer.
"""
@pce function format_value(s::Slider, size::Int, val::PceAny)::String
    v = convert_value(val)

    if int_slider(s)
        return csnprintf_slider(
            size, isDefault(s.format) ? "%$(PRIdPTR_slider)" : strName(s.format),
            unsafe_trunc(Int, round(v, RoundNearestTiesAway))
        )
    else
        return csnprintf_slider(size, isDefault(s.format) ? "%.2f" : strName(s.format), v)
    end
end

# PORT: slider.c RedrawAreaSlider
@pce function RedrawAreaSlider(s::Slider, a::Area)::status
    rx, ry, rw, rh = Ref(0), Ref(0), Ref(0), Ref(0)
    ny, vx, vy, lx, ly = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)
    sx, sy, hx, hy = Ref(0), Ref(0), Ref(0), Ref(0)
    bw = SLIDER_HEIGHT
    lv = Float32(convert_value(s.low))
    hv = Float32(convert_value(s.high))
    dv = Float32(convert_value(s.displayed_value))
    lflags = s.active == ON ? 0 : LABEL_INACTIVE

    if dv < lv
        dv = lv
    elseif dv > hv
        dv = hv
    end

    if hv > lv
        vv = rfloat((Float32(valInt(s.width) - bw) * (dv - lv)) / (hv - lv))
    else
        vv = 0
    end

    initialiseDeviceGraphical(s, rx, ry, rw, rh)
    x, y, w, h = NormaliseArea(rx[], ry[], rw[], rh[])
    r_thickness(valNum(s.pen))
    r_dash(s.texture)

    compute_slider(s, ny, vx, vy, lx, ly, sx, sy, hx, hy)
    r_clear(x, y, w, h)

    if s.show_label == ON
        ex = valInt(getAvgCharWidthFont(s.label_font))

        RedrawLabelDialogItem(
            s, accelerator_code(s.accelerator),
            x, y + ny[], vx[] - ex, 0,
            s.label_format, NAME_top, lflags
        )
    end

    by = y + sy[] + div(SLIDER_HEIGHT - OL_BAR_HEIGHT, 2)
    wx = valInt(s.width) - vv - bw
    kx = x + sx[] + vv                 # the knob
    hbw = div(bw, 2)

    s.active == OFF && r_push_group()  # faded, as the label
    r_thickness(0)
    r_box(x + sx[], by, vv + hbw, OL_BAR_HEIGHT, 10, GD.BLUE_COLOUR)
    r_box(kx + bw - hbw, by, wx + hbw, OL_BAR_HEIGHT, 10, GD.GREY50_COLOUR)
    r_dash(NAME_none)
    r_thickness(1)
    r_arc(kx, y + sy[], bw, bw, 0, 360, NAME_chord, GD.WHITE_COLOUR)
    if hasInputFocusDialogItem(s)      # focus: a ring inside the knob
        old = r_colour(GD.BLUE_COLOUR)

        r_thickness(2)
        r_arc(kx + 2, y + sy[] + 2, bw - 4, bw - 4, 0, 360, NAME_none, NIL)
        r_thickness(1)
        r_colour(old)
    end
    s.active == OFF && r_pop_group_with_alpha(INACTIVE_ALPHA)

    if s.show_value == ON
        str = PceString()

        buf = "[" * format_value(s, 99, s.displayed_value) * "]"
        str_set_ascii(str, buf)
        str_label(
            str, 0, s.value_font, x + vx[], y + vy[], 0, 0, NAME_left, NAME_top, lflags
        )
        buf = format_value(s, 100, s.low)
        str_set_ascii(str, buf)
        str_label(
            str, 0, s.value_font, x + lx[], y + ly[], 0, 0, NAME_left, NAME_top, lflags
        )
        buf = format_value(s, 100, s.high)
        str_set_ascii(str, buf)
        str_label(
            str, 0, s.value_font, x + hx[], y + hy[], 0, 0, NAME_left, NAME_top, lflags
        )
    end

    return RedrawAreaGraphical(s, a)
end

# PORT: slider.c compute_label_slider
@pce function compute_label_slider(s::Slider, lw::Ref{Int}, lh::Ref{Int})::Nothing
    if s.show_label == ON
        isDefault(s.label_font) && obtainClassVariablesObject(s)

        dia_label_size(s, lw, lh, nothing)
        lw[] += valInt(getAvgCharWidthFont(s.label_font))
        notDefault(s.label_width) && (lw[] = max(valInt(s.label_width), lw[]))
    else
        lw[] = lh[] = 0
    end
end

# PORT: slider.c compute_slider
@pce function compute_slider(
    s::Slider, ny::Ref{Int}, vx::Ref{Int}, vy::Ref{Int}, lx::Ref{Int}, ly::Ref{Int},
    sx::Ref{Int}, sy::Ref{Int}, hx::Ref{Int}, hy::Ref{Int}
)::Nothing
    hv = s.show_value == ON ? valInt(getHeightFont(s.value_font)) : 0
    hl = Ref(0)

    compute_label_slider(s, vx, hl)
    hm = max(hl[], max(hv, SLIDER_HEIGHT))

    ny[] = div(hm - hl[], 2)
    sy[] = div(hm - SLIDER_HEIGHT, 2)
    vy[] = ly[] = hy[] = div(hm - hv, 2)

    if s.show_value == ON
        rshw, slw, sh, rtw, cw = Ref(0), Ref(0), Ref(0), Ref(0), 4
        str = PceString()

        # room for the value: the widest of the bounds
        buf = "[" * format_value(s, 99, s.high) * "]"
        str_set_ascii(str, buf)
        str_size(str, s.value_font, rshw, sh)
        buf = "[" * format_value(s, 99, s.low) * "]"
        str_set_ascii(str, buf)
        str_size(str, s.value_font, rtw, sh)
        shw = rshw[]
        rtw[] > shw && (shw = rtw[])
        buf = format_value(s, 100, s.low)
        str_set_ascii(str, buf)
        str_size(str, s.value_font, slw, sh)
        if convert_value(s.low) < 0.0
            tw = unsafe_trunc(Int, c_width(UInt32('-'), s.value_font) + slw[])
            tw > shw && (shw = tw)
        end

        lx[] = vx[] + shw + cw
        sx[] = lx[] + slw[] + cw
        hx[] = sx[] + valInt(s.width) + cw
    else
        lx[] = sx[] = vx[]
        hx[] = sx[] + valInt(s.width)
    end
end

# PORT: slider.c computeSlider
@pce function computeSlider(s::Slider)::status
    if notNil(s.request_compute)
        ny, vx, vy, lx, ly = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)
        sx, sy, hx, hy = Ref(0), Ref(0), Ref(0), Ref(0)
        sw, sh = Ref(0), Ref(0)

        obtainClassVariablesObject(s)
        compute_slider(s, ny, vx, vy, lx, ly, sx, sy, hx, hy)
        h = SLIDER_HEIGHT
        s.show_label == ON && (h = max(h, ny[] + valInt(getHeightFont(s.label_font))))
        s.show_value == ON && (h = max(h, vy[] + valInt(getHeightFont(s.value_font))))

        if s.show_value == ON
            str = PceString()

            buf = format_value(s, 100, s.high)
            str_set_ascii(str, buf)
            str_size(str, s.value_font, sw, sh)
            w = hx[] + sw[]
        else
            w = hx[]
        end

        @CHANGING_GRAPHICAL s begin
            area = s.area
            @assign area w toInt(w)
            @assign area h toInt(h)
        end

        @assign s request_compute NIL
    end

    return SUCCEED
end

# PORT: slider.c getReferenceSlider
@pce function getReferenceSlider(s::Slider)::Union{Nothing, Point}
    ref::PceAny = getReferenceDialogItem(s)

    if ref === nothing
        ny, vx, vy, lx, ly = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)
        sx, sy, hx, hy = Ref(0), Ref(0), Ref(0), Ref(0)

        ComputeGraphical(s)
        compute_slider(s, ny, vx, vy, lx, ly, sx, sy, hx, hy)

        if s.show_label == ON          # the baseline of the label
            ascent = valInt(getAscentFont(s.label_font))
            ref = answerObject(GD.ClassPoint, ZERO, toInt(ascent + ny[]))
        elseif s.show_value == ON      # the baseline of the values
            ascent = valInt(getAscentFont(s.value_font))
            ref = answerObject(GD.ClassPoint, ZERO, toInt(ascent + vy[]))
        else                           # the bar at the middle of a text
            descent = valInt(getDescentFont(s.label_font))

            ascent = valInt(getAscentFont(s.label_font))
            ref = answerObject(
                GD.ClassPoint, ZERO,
                toInt(sy[] + div(SLIDER_HEIGHT, 2) + div(ascent - descent, 2))
            )
        end
    end

    return ref
end

# PORT: slider.c getLabelWidthSlider
@pce function getLabelWidthSlider(s::Slider)::PceInt
    lw, lh = Ref(0), Ref(0)

    compute_label_slider(s, lw, lh)
    return toInt(lw[])
end

# PORT: slider.c labelWidthSlider
@pce function labelWidthSlider(s::Slider, w::PceInt)::status
    if s.show_label == ON && s.label_width != w
        @assign s label_width w
        @CHANGING_GRAPHICAL s requestComputeGraphical(s, DEFAULT)
    end

    return SUCCEED
end

# PORT: slider.c geometrySlider
@pce function geometrySlider(
    s::Slider, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(w)
        ComputeGraphical(s)
        extra = valInt(s.area.w) - valInt(s.width)
        width = valInt(w) - extra

        if width < 20
            w = toInt(valInt(w) + 20 - width)
            width = 20
        end

        widthSlider(s, toInt(width))
    end

    return geometryGraphical(s, x, y, w, DEFAULT)
end

# ── EVENT HANDLING ───────────────────────────────────────────────────────────────────

# PORT: slider.c displayedValueSlider
@pce function displayedValueSlider(s::Slider, val::PceAny)::status
    if s.displayed_value != val
        @assign s displayed_value val

        changedDialogItem(s)
    end

    return SUCCEED
end

# PORT: slider.c WantsKeyboardFocusSlider
@pce function WantsKeyboardFocusSlider(s::Slider)::status
    return s.active == ON
end

# PORT: slider.c keyValueSlider
"Set the value from the keyboard and apply it as a mouse release does."
@pce function keyValueSlider(s::Slider, v::Float64)::status
    l = convert_value(s.low)
    h = convert_value(s.high)

    v < l && (v = l)
    v > h && (v = h)
    v = round(v * 1e9, RoundNearestTiesAway) / 1e9     # no 0.23000000000000004
    val::PceAny = if int_slider(s)
        toInt(unsafe_trunc(Int, round(v, RoundNearestTiesAway)))
    else
        CtoReal(v)
    end
    convert_value(s.displayed_value) == convert_value(val) && return SUCCEED

    sendPCE(s, NAME_displayedValue, val)
    sendPCE(s.device, NAME_modifiedItem, s, ON) || applySlider(s, ON)

    return SUCCEED
end

# PORT: slider.c keySlider
"""
The keys of a slider on Windows, Gnome, KDE and MacOS: the cursor keys move by <-step,
Page-Up and Page-Down by <-page_step and Home and End go to the ends. By default, an integer
slider steps by one, a real slider by a hundredth of the range, and a page is a tenth of the
range.
"""
@pce function keySlider(s::Slider, ev::EventObj)::status
    id = ev.id
    l = convert_value(s.low)
    h = convert_value(s.high)
    v = convert_value(s.displayed_value)
    step = if notDefault(s.step)
        convert_value(s.step)
    else
        int_slider(s) ? 1.0 : (h - l) / 100.0
    end
    page = if notDefault(s.page_step)
        convert_value(s.page_step)
    elseif int_slider(s)
        max(1.0, round((h - l) / 10.0, RoundNearestTiesAway))
    else
        (h - l) / 10.0
    end

    if !isName(id) ||
        valInt(ev.buttons) & (BUTTON_control | BUTTON_meta | BUTTON_gui) != 0
        return FAIL
    end

    (id == NAME_cursorRight || id == NAME_cursorUp) && return keyValueSlider(s, v + step)
    (id == NAME_cursorLeft || id == NAME_cursorDown) && return keyValueSlider(s, v - step)
    id == NAME_pageUp && return keyValueSlider(s, v + page)
    id == NAME_pageDown && return keyValueSlider(s, v - page)
    id == NAME_cursorHome && return keyValueSlider(s, l)
    id == NAME_end && return keyValueSlider(s, h)

    return FAIL
end

# PORT: slider.c eventSlider
@pce function eventSlider(s::Slider, ev::EventObj)::status
    if s.active == ON && isAEvent(ev, NAME_keyboard) &&
        getKeyboardFocusGraphical(s) == ON &&
        keySlider(s, ev)
        return SUCCEED
    end

    eventDialogItem(s, ev) && return SUCCEED

    s.active == OFF && return FAIL

    if isAEvent(ev, NAME_focus)
        changedDialogItem(s)
        return SUCCEED
    end

    if isAEvent(ev, NAME_msLeftDown)
        getKeyboardFocusGraphical(s) != ON && sendPCE(s, NAME_keyboardFocus, ON)
        return sendPCE(s, NAME_focus)
    end

    if isAEvent(ev, NAME_msLeft) && hasModifierEvent(ev, findGlobal(NAME_ModifierAllUp))
        ny, vx, vy, lx, ly = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)
        rsx, sy, hx, hy = Ref(0), Ref(0), Ref(0), Ref(0)
        X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)

        get_xy_event(ev, s, ON, X, Y)
        ex = valInt(X[])
        compute_slider(s, ny, vx, vy, lx, ly, rsx, sy, hx, hy)
        sx = rsx[]
        se = sx + valInt(s.width)

        ex < sx && (ex = sx)
        ex > se && (ex = se)

        if int_slider(s)
            val::PceAny = toInt(
                div((ex - sx) * (valInt(s.high) - valInt(s.low)), se - sx) + valInt(s.low)
            )
        else                           # in single precision, as in C
            l = Float32(convert_value(s.low))
            h = Float32(convert_value(s.high))

            val = CtoReal(Float64((Float32(ex - sx) * (h - l) / Float32(se - sx)) + l))
        end

        sendPCE(s, NAME_displayedValue, val)
        if isUpEvent(ev) && !sendPCE(s.device, NAME_modifiedItem, s, ON)
            applySlider(s, ON)         # TBD: or ->modified_item!
        elseif s.drag == ON && instanceOfObject(s.message, GD.ClassCode)
            forwardReceiverCode(s.message, s, s.displayed_value)
        end
    elseif isAEvent(ev, NAME_areaCancel)
        sendv(s, NAME_displayedValue, 1, PceAny[s.selection])
    end

    return FAIL
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: slider.c valueFontSlider
@pce function valueFontSlider(s::Slider, font::FontObj)::status
    return assignGraphical(s, NAME_valueFont, font)
end

# PORT: slider.c showLabelSlider
@pce function showLabelSlider(s::Slider, val::BoolObj)::status
    return assignGraphical(s, NAME_showLabel, val)
end

# PORT: slider.c showValueSlider
@pce function showValueSlider(s::Slider, val::BoolObj)::status
    return assignGraphical(s, NAME_showValue, val)
end

# PORT: slider.c formatSlider
@pce function formatSlider(s::Slider, val::Name)::status
    return assignGraphical(s, NAME_format, val)
end

# PORT: slider.c lowSlider
@pce function lowSlider(s::Slider, val::PceAny)::status
    return assignGraphical(s, NAME_low, val)
end

# PORT: slider.c selectionSlider
@pce function selectionSlider(s::Slider, val::PceAny)::status
    t = getTypeSlider(s)

    if checkType(val, t, s) !== nothing
        @assign s selection val
        displayedValueSlider(s, val)

        return SUCCEED
    end

    return errorPce(t, NAME_unexpectedType, val)
end

# PORT: slider.c highSlider
@pce function highSlider(s::Slider, val::PceAny)::status
    return assignGraphical(s, NAME_high, val)
end

# PORT: slider.c widthSlider
@pce function widthSlider(s::Slider, val::PceInt)::status
    return assignGraphical(s, NAME_width, val)
end

# PORT: slider.c getWidthSlider
@pce function getWidthSlider(s::Slider)::PceInt
    return s.width
end

# ── COMMUNICATION ────────────────────────────────────────────────────────────────────

# PORT: slider.c getSelectionSlider
@pce function getSelectionSlider(s::Slider)::PceAny
    @assign s selection s.displayed_value

    return s.selection
end

# PORT: slider.c getModifiedSlider
@pce function getModifiedSlider(s::Slider)::BoolObj
    return s.selection == s.displayed_value ? OFF : ON
end

# PORT: slider.c modifiedSlider
@pce function modifiedSlider(s::Slider, val::BoolObj)::status
    val == OFF && displayedValueSlider(s, s.selection)

    return SUCCEED
end

# PORT: slider.c getTypeSlider
@pce function getTypeSlider(s::Slider)::PceType
    int_slider(s) && return GD.TypeInt

    return GD.TypeReal
end

# PORT: slider.c getDefaultSlider
@pce function getDefaultSlider(s::Slider)::PceAny
    return checkType(s.default_value, getTypeSlider(s), s)
end

# PORT: slider.c defaultSlider
@pce function defaultSlider(s::Slider, val::PceAny)::status
    if s.default_value != val
        @assign s default_value val

        return restoreSlider(s)
    end

    return SUCCEED
end

# PORT: slider.c restoreSlider
@pce function restoreSlider(s::Slider)::status
    val = getDefaultSlider(s)
    val !== nothing && return selectionSlider(s, val)

    return FAIL
end

# PORT: slider.c applySlider
@pce function applySlider(s::Slider, always::BoolObj)::status
    if instanceOfObject(s.message, GD.ClassCode) &&
        (always == ON || getModifiedSlider(s) == ON) &&
        (val = getSelectionSlider(s)) !== nothing
        forwardReceiverCode(s.message, s, val)
        return SUCCEED
    end

    return FAIL
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: slider.c T_initialise as T_initialise_slider
const T_initialise_slider = [
    "name", "low=int|real", "high=int|real", "value=int|real|function", "message=[code]*"
]

# PORT: slider.c T_geometry as T_geometry_slider
const T_geometry_slider = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]

# Instance Variables

# PORT: slider.c var_slider
const var_slider = vardecl[
    SV(
        NAME_selection, "int|real", IV_GET | IV_STORE, selectionSlider,
        NAME_selection, "Current selection"
    ),
    IV(
        NAME_default, "int|real|function", IV_NONE,
        NAME_apply, "The default selection or function to get it"
    ),
    SV(
        NAME_displayedValue, "int|real", IV_GET | IV_STORE, displayedValueSlider,
        NAME_selection, "Currently displayed value"
    ),
    SV(
        NAME_valueFont, "font", IV_GET | IV_STORE, valueFontSlider,
        NAME_appearance, "Font for current selection"
    ),
    SV(
        NAME_showLabel, "bool", IV_GET | IV_STORE, showLabelSlider,
        NAME_appearance, "Whether label is shown"
    ),
    SV(
        NAME_showValue, "bool", IV_GET | IV_STORE, showValueSlider,
        NAME_appearance, "Whether selection is shown"
    ),
    SV(
        NAME_format, "[name]", IV_GET | IV_STORE, formatSlider,
        NAME_appearance, "Format for the printed values"
    ),
    SV(
        NAME_low, "int|real", IV_GET | IV_STORE, lowSlider,
        NAME_selection, "Minimum of range"
    ),
    SV(
        NAME_high, "int|real", IV_GET | IV_STORE, highSlider,
        NAME_selection, "Maximum of range"
    ),
    SV(NAME_width, "int", IV_NONE | IV_STORE, widthSlider, NAME_area, "Length of the bar"),
    IV(NAME_drag, "bool", IV_BOTH, NAME_event, "Send messages while dragging"),
    IV(NAME_step, "[int|real]", IV_BOTH, NAME_event, "Change of the cursor keys"),
    IV(NAME_pageStep, "[int|real]", IV_BOTH, NAME_event, "Change of Page-Up and Page-Down")
]

# Send Methods

# PORT: slider.c send_slider
const send_slider = senddecl[
    SM(NAME_compute, 0, nothing, computeSlider, DEFAULT, "Compute desired size"),
    SM(
        NAME_WantsKeyboardFocus, 0, nothing, WantsKeyboardFocusSlider,
        NAME_event, "Test if ready to accept input"
    ),
    SM(NAME_event, 1, "event", eventSlider, DEFAULT, "Process an event"),
    SM(NAME_geometry, 4, T_geometry_slider, geometrySlider, DEFAULT, "Adjust <-width"),
    SM(
        NAME_initialise, 5, T_initialise_slider, initialiseSlider,
        DEFAULT, "Create from label, low, high, default and message"
    ),
    SM(
        NAME_apply, 1, "always=[bool]", applySlider,
        NAME_apply, "->execute if <-modified or @on"
    ),
    SM(
        NAME_default, 1, "value=int|real|function", defaultSlider,
        NAME_apply, "Set variable -default and ->selection"
    ),
    SM(NAME_modified, 1, "bool", modifiedSlider, NAME_apply, "Reset modified flag"),
    SM(NAME_restore, 0, nothing, restoreSlider, NAME_apply, "Set ->selection to <-default"),
    SM(
        NAME_labelWidth, 1, "pixels=[int]", labelWidthSlider,
        NAME_layout, "Set width of label in pixels"
    )
]

# Get Methods

# PORT: slider.c get_slider
const get_slider = getdecl[
    GM(
        NAME_reference, 0, "point", nothing, getReferenceSlider,
        DEFAULT, "Baseline of label"
    ),
    GM(
        NAME_default, 0, "int|real", nothing, getDefaultSlider,
        NAME_apply, "Current default value"
    ),
    GM(
        NAME_modified, 0, "bool", nothing, getModifiedSlider,
        NAME_apply, "If @on, slider has been modified"
    ),
    GM(NAME_width, 0, "int", nothing, getWidthSlider, NAME_area, "Get width of bar"),
    GM(
        NAME_labelWidth, 0, "int", nothing, getLabelWidthSlider,
        NAME_layout, "Get minimal width required for label"
    ),
    GM(
        NAME_selection, 0, "int|real", nothing, getSelectionSlider,
        NAME_selection, "Current value of the selection"
    )
]

# Resources

# PORT: slider.c rc_slider
const rc_slider = classvardecl[
    RC(NAME_look, RC_REFINE, "xpce", nothing),
    RC(
        NAME_inactiveColour, RC_REFINE, "@nil",
        "@nil: an inactive slider fades rather than using fixed colours"
    )
]

# Class Declaration

# PORT: slider.c slider_termnames
const slider_termnames = [NAME_label, NAME_low, NAME_high, NAME_selection, NAME_message]

# PORT: slider.c slider_decls
const slider_decls = ClassDecl(
    var_slider, send_slider, get_slider, rc_slider, 5, slider_termnames
)

# PORT: slider.c makeClassSlider
@pce function makeClassSlider(class::Class)::status
    declareClass(class, slider_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaSlider))

    return SUCCEED
end
