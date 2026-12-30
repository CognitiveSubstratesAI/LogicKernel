# UPSTREAM: swipl-devel packages/xpce/src/men/dialogitem.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── the C library's tests of a `char`, which is negative from 0x80 ─────────────────────────

isalnum_char(c::Integer)::Bool = @ccall(isalnum((c % Int32)::Cint)::Cint) != 0
isalpha_char(c::Integer)::Bool = @ccall(isalpha((c % Int32)::Cint)::Cint) != 0
isupper_char(c::Integer)::Bool = @ccall(isupper((c % Int32)::Cint)::Cint) != 0
islower_char(c::Integer)::Bool = @ccall(islower((c % Int32)::Cint)::Cint) != 0
isdigit_char(c::Integer)::Bool = @ccall(isdigit((c % Int32)::Cint)::Cint) != 0
isspace_char(c::Integer)::Bool = @ccall(isspace((c % Int32)::Cint)::Cint) != 0

"C's `s[i]` of a `char *`: signed, 0 from the end of the text on."
@inline char_at(s::Vector{charA}, i::Int)::Int = i < length(s) ? Int(s[i + 1] % Int8) : 0

"C's `strName(name)` as bytes, the 0 at the end included. Of a wide name the bytes of its characters, as in C."
function name_chars(name)::Vector{charA}
    d = Name(name).data
    isstrA(d) && return charA[d.s_textA[(d.offset + 1):(d.offset + d.s_size)]; 0x00]
    return charA[reinterpret(charA, d.s_textW[(d.offset + 1):(d.offset + d.s_size)]); 0x00]
end

# ── CREATE/DESTROY ─────────────────────────────────────────────────────────────────

# PORT: dialogitem.c createDialogItem
@pce function createDialogItem(obj::PceAny, name::Name)::status
    di = DialogItem(obj)

    initialiseGraphical(di, ZERO, ZERO, ZERO, ZERO)

    isDefault(name) && (name = getClassNameObject(di))
    nameDialogItem(di, name)

    @assign di status NAME_inactive
    # upstream has these six as a comment, they are NIL already: message, popup, above, below, right, left
    @assign di reference DEFAULT
    @assign di label_width DEFAULT
    @assign di auto_label_align ON
    @assign di auto_value_align ON
    @assign di auto_align ON
    @assign di accelerator DEFAULT
    @assign di accelerator_fixed OFF

    return SUCCEED
end

# PORT: dialogitem.c unlinkDialogItem
@pce function unlinkDialogItem(di::DialogItem)::status
    return unlinkGraphical(di)
end

# Size and draw a label that is text.  A markup label is laid out by Pango, see class markup and
# r_markup().  `acc' is the letter to underline or 0.

# PORT: dialogitem.c dia_text_label_size
@pce function dia_text_label_size(
    label::CharArray, font::FontObj, w::Ref{Int}, h::Ref{Int}
)::Nothing
    if instanceOfObject(label, GD.ClassMarkup)
        m = markup_spec(label, font, 0.0, NAME_left, false, NAME_none, 0.0, false, 0)
        mw, mh = Ref(0.0), Ref(0.0)

        r_markup_extents(m, mw, mh)
        w[] = unsafe_trunc(Int, mw[] + 0.999)
        h[] = unsafe_trunc(Int, mh[] + 0.999)
    else
        str_size(label.data, font, w, h)
    end
end

# PORT: dialogitem.c dia_draw_text_label
@pce function dia_draw_text_label(
    label::CharArray, acc::Int, font::FontObj, x::Int, y::Int, w::Int, h::Int,
    hadjust::Name, vadjust::Name, flags::Int
)::Nothing
    if instanceOfObject(label, GD.ClassMarkup)
        m = markup_spec(
            label, font, 0.0, NAME_left, false, NAME_none, 0.0,
            (flags & LABEL_INACTIVE) != 0, acc
        )
        mw, mh = Ref(0), Ref(0)

        dia_text_label_size(label, font, mw, mh)
        x += if hadjust == NAME_center
            div(w - mw[], 2)
        elseif hadjust == NAME_right
            w - mw[]
        else
            0
        end
        y += if vadjust == NAME_center
            div(h - mh[], 2)
        elseif vadjust == NAME_bottom
            h - mh[]
        else
            0
        end
        r_markup(m, x, y)
    else
        str_label(label.data, acc, font, x, y, w, h, hadjust, vadjust, flags)
    end
end

# PORT: dialogitem.c RedrawLabelDialogItem
@pce function RedrawLabelDialogItem(
    obj::PceAny, acc::Int, x::Int, y::Int, w::Int, h::Int,
    hadjust::Name, vadjust::Name, flags::Int
)::status
    di = DialogItem(obj)

    if instanceOfObject(di.label, GD.ClassImage)
        i = Image(di.label)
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
            iy = y + div(h - ih, 2)
        else
            iy = y + h - ih
        end

        r_image(i, 0, 0, ix, iy, iw, ih)
    elseif instanceOfObject(di.label, GD.ClassCharArray)
        dia_draw_text_label(
            di.label, acc, di.label_font, x, y, w, h, hadjust, vadjust, flags
        )
    end

    return SUCCEED
end

# PORT: dialogitem.c dia_label_size
"`isimage` may be `nothing` (C: NULL)."
@pce function dia_label_size(
    obj::PceAny, w::Ref{Int}, h::Ref{Int}, isimage::Union{Nothing, Ref{Bool}}
)::status
    di = DialogItem(obj)

    if instanceOfObject(di.label, GD.ClassImage)
        i = Image(di.label)

        w[] = valInt(i.size.w)
        h[] = valInt(i.size.h)
        isimage !== nothing && (isimage[] = true)
    else
        isimage !== nothing && (isimage[] = false)

        if instanceOfObject(di.label, GD.ClassCharArray)
            dia_text_label_size(di.label, di.label_font, w, h)
        else
            w[] = h[] = 0
        end
    end

    return SUCCEED
end

# PORT: dialogitem.c deviceDialogItem
@pce function deviceDialogItem(di::DialogItem, dev::Device)::status
    if di.device != dev && notNil(di.device)
        gr = Graphical(di)

        aboveGraphical(gr, NIL)
        belowGraphical(gr, NIL)
        rightGraphical(gr, NIL)
        leftGraphical(gr, NIL)
    end

    return deviceGraphical(di, dev)
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: dialogitem.c labelDialogItem
@pce function labelDialogItem(di::DialogItem, label::PceAny)::status
    return assignGraphical(di, NAME_label, label)
end

# PORT: dialogitem.c labelFontDialogItem
@pce function labelFontDialogItem(di::DialogItem, font::FontObj)::status
    return assignGraphical(di, NAME_labelFont, font)
end

# PORT: dialogitem.c getLabelNameDialogItem
@pce function getLabelNameDialogItem(di::DialogItem, name::Name)::Union{Nothing, CharArray}
    label::PceAny = GetLabelNameName(name)

    if label === nothing || !instanceOfObject(label, GD.ClassCharArray)
        label = name                   # play safe
    end

    if (suffix = getClassVariableValueObject(di, NAME_labelSuffix)) !== nothing
        label = getEnsureSuffixCharArray(label, suffix)
    end

    return label
end

# The letter an item called `name` prefers as accelerator.  See char_array<-mnemonic.

# PORT: dialogitem.c getMnemonicNameDialogItem
@pce function getMnemonicNameDialogItem(
    di::DialogItem, name::Name
)::Union{Nothing, CharArray}
    return getPCE(name, NAME_mnemonic)
end

# PORT: dialogitem.c nameDialogItem
@pce function nameDialogItem(di::DialogItem, name::Name)::status
    label = getPCE(di, NAME_labelName, name)

    @assign di name name
    label === nothing && (label = name)

    return sendv(di, NAME_label, 1, PceAny[label])
end

# PORT: dialogitem.c lookDialogItem
@pce function lookDialogItem(di::DialogItem, look::Name)::status
    return assignGraphical(di, NAME_look, look)
end

# ->accelerator: a letter (`s` or `\es`) or @nil fixes the accelerator; `dialog
# ->assign_accelerators` keeps it and gives the other items other letters.  @default makes it
# automatic again.  The dialog reassigns its accelerators to account for the change.

# PORT: dialogitem.c normaliseAccelerator
@pce function normaliseAccelerator(acc::PceAny)::PceAny
    if isName(acc)
        s = name_chars(acc)

        if char_at(s, 0) != 0 && char_at(s, 1) == 0 && isalnum_char(s[1])
            return CtoKeyword(String(charA[UInt8('\\'), UInt8('e'), tolower(s[1]) % charA]))
        end
    end

    return acc
end

# Reassign the accelerators of the dialog of `gr` after one of its items fixed or released its
# accelerator.

# PORT: dialogitem.c reassignAcceleratorsOf
@pce function reassignAcceleratorsOf(gr::Graphical)::Nothing
    sw = getWindowGraphical(gr)

    if sw !== nothing && instanceOfObject(sw, GD.ClassDialog) && !isFreeingObj(sw)
        sendPCE(sw, NAME_assignAccelerators)
    end
end

# PORT: dialogitem.c acceleratorDialogItem
@pce function acceleratorDialogItem(di::DialogItem, acc::Name)::status
    @assign di accelerator_fixed (isDefault(acc) ? OFF : ON)
    assignGraphical(di, NAME_accelerator, normaliseAccelerator(acc))
    reassignAcceleratorsOf(di)

    return SUCCEED
end

# PORT: dialogitem.c fixedAccelerator
"True if obj has an accelerator its program fixed.  See ->accelerator."
@pce function fixedAccelerator(obj::PceAny)::Bool
    instanceOfObject(obj, GD.ClassDialogItem) &&
        return DialogItem(obj).accelerator_fixed == ON
    instanceOfObject(obj, GD.ClassLabelBox) && return LabelBox(obj).accelerator_fixed == ON
    instanceOfObject(obj, GD.ClassMenuItem) && return MenuItem(obj).mnemonic_fixed == ON

    return false
end

# PORT: dialogitem.c currentAccelerator
"""
    currentAccelerator(obj)

The current accelerator of obj, @nil if it has none. For a menu_item this is its <-mnemonic: its <-accelerator is the
shortcut shown at the right.
"""
@pce function currentAccelerator(obj::PceAny)::PceAny
    instanceOfObject(obj, GD.ClassMenuItem) && return MenuItem(obj).mnemonic
    if hasGetMethodObject(obj, NAME_accelerator) &&
        (acc = getPCE(obj, NAME_accelerator)) !== nothing
        return acc
    end

    return NIL                         # e.g., a plain graphical
end

# PORT: dialogitem.c autoAccelerator
"Set an automatically assigned accelerator.  It is not fixed, so it is reassigned if needed."
@pce function autoAccelerator(obj::PceAny, acc::PceAny)::Nothing
    if instanceOfObject(obj, GD.ClassDialogItem)
        assignGraphical(obj, NAME_accelerator, acc)
    elseif instanceOfObject(obj, GD.ClassLabelBox)
        lb = LabelBox(obj)

        if lb.accelerator != acc
            @assign lb accelerator acc
            changedDialogItem(lb)
        end
    elseif instanceOfObject(obj, GD.ClassMenuItem)
        mi = MenuItem(obj)
        @assign mi mnemonic acc
    else
        sendPCE(obj, NAME_accelerator, acc)
    end
end

# The accelerator of an item without a ->key of its own, such as a slider, moves the keyboard
# focus to it.

# PORT: dialogitem.c keyDialogItem
@pce function keyDialogItem(di::DialogItem, key::Name)::status
    if di.active == ON && isName(di.accelerator) &&
        di.accelerator == key &&
        sendPCE(di, NAME_WantsKeyboardFocus)
        return sendPCE(di, NAME_keyboardFocus, ON)
    end

    return FAIL
end

# PORT: dialogitem.c backgroundDialogItem
@pce function backgroundDialogItem(di::DialogItem, bg::PceAny)::status
    return assignGraphical(di, NAME_background, bg)
end

# PORT: dialogitem.c labelFormatDialogItem
@pce function labelFormatDialogItem(di::DialogItem, format::Name)::status
    return assignGraphical(di, NAME_labelFormat, format)
end

# ── DRAWING HELPERS ───────────────────────────────────────────────────────────────

# PORT: dialogitem.c r_pill
"""
    r_pill(x, y, w, h, fill)

Fill a pill: a rectangle with fully rounded ends. The ends are drawn as discs because r_arc() is anti-aliased and r_box()
is not.
"""
@pce function r_pill(x::Int, y::Int, w::Int, h::Int, fill::PceAny)::Nothing
    r_arc(x, y, h, h, 0, 360, NAME_none, fill)
    r_arc(x + w - h, y, h, h, 0, 360, NAME_none, fill)
    w > h && r_box(x + div(h, 2), y, w - h, h, 0, fill)
end

# PORT: dialogitem.c r_pill_outline
"Outline of a pill, used to show the keyboard focus"
@pce function r_pill_outline(x::Int, y::Int, w::Int, h::Int)::Nothing
    r = div(h, 2)

    r_arc(x, y, h, h, 90, 180, NAME_none, NIL)
    r_arc(x + w - h, y, h, h, 270, 180, NAME_none, NIL)
    r_line(x + r, y, x + w - r, y)
    r_line(x + r, y + h, x + w - r, y + h)
end

# PORT: dialogitem.c r_chevron
"""
    r_chevron(x, y, w, pen)

A down chevron, the marker of a control that opens a list, in the current colour. Its top-left is at x,y, it is w wide and
w/2 high.
"""
@pce function r_chevron(x::Float64, y::Float64, w::Float64, pen::Float64)::Nothing
    pts = fpoint[fpoint(x, y), fpoint(x + w / 2.0, y + w / 2.0), fpoint(x + w, y)]
    old = r_thickness(pen)

    r_dash(NAME_none)
    r_polygon(pts, 3, false)
    r_thickness(old)
end

# PORT: dialogitem.c hasInputFocusDialogItem
"""
    hasInputFocusDialogItem(obj)

True if the item has the keyboard focus of a window that has the input focus, i.e., keys typed now go to it.
"""
@pce function hasInputFocusDialogItem(obj::PceAny)::Bool
    sw = getWindowGraphical(obj)

    return sw !== nothing && sw.keyboard_focus == Graphical(obj) && sw.input_focus == ON
end

# ── EVENT_HANDLING ─────────────────────────────────────────────────────────────────

# SDL names the Tab key `TAB'; Shift-Tab moves backwards.  Cursor left and right move as well,
# which is what makes a row of buttons navigable.

# PORT: dialogitem.c advanceEventDialogItem
@pce function advanceEventDialogItem(obj::PceAny, ev::EventObj)::status
    if (
        ev.id == NAME_TAB || ev.id == toInt(Int('\t')) ||
        ev.id == NAME_cursorRight ||
        ev.id == NAME_cursorLeft
    ) && getKeyboardFocusGraphical(obj) == ON
        shift = valInt(ev.buttons) & BUTTON_shift != 0
        dir = if ev.id == NAME_cursorLeft || (ev.id != NAME_cursorRight && shift)
            NAME_backwards
        else
            NAME_forwards
        end
        dev = Graphical(obj).device

        valInt(ev.buttons) & (BUTTON_control | BUTTON_meta | BUTTON_gui) != 0 && return FAIL

        sendPCE(dev, NAME_advance, obj, DEFAULT, dir)

        return SUCCEED
    end

    return FAIL
end

# PORT: dialogitem.c eventDialogItem
@pce function eventDialogItem(obj::PceAny, ev::EventObj)::status
    di = DialogItem(obj)

    eventGraphical(di, ev) && return SUCCEED
    advanceEventDialogItem(obj, ev) && return SUCCEED

    if di.active == ON && notNil(di.popup) && isDownEvent(ev) &&
        sendPCE(popupGesture(), NAME_event, ev)
        return SUCCEED
    end

    return FAIL
end

# PORT: dialogitem.c statusDialogItem
@pce function statusDialogItem(di::DialogItem, stat::Name)::status
    @assign di status stat
    changedDialogItem(di)

    return SUCCEED
end

# PORT: dialogitem.c cancelDialogItem
@pce function cancelDialogItem(di::DialogItem)::status
    return sendPCE(di, NAME_status, NAME_inactive)
end

# ── REPAINT ────────────────────────────────────────────────────────────────────────────

# PORT: dialogitem.c changedDialogItem
@pce function changedDialogItem(obj::PceAny)::status
    di = DialogItem(obj)

    @CHANGING_GRAPHICAL di changedEntireImageGraphical(di)

    return SUCCEED
end

# PORT: dialogitem.c showDialogItem
@pce function showDialogItem(di::DialogItem, val::BoolObj)::status
    if val == OFF
        sw = getWindowGraphical(di)

        if sw !== nothing && sw.keyboard_focus == di
            sendPCE(di.device, NAME_advance, di)
        end
    end

    return DisplayedGraphical(di, val)
end

# PORT: dialogitem.c getShowDialogItem
@pce function getShowDialogItem(di::DialogItem)::BoolObj
    return di.displayed
end

# ── POSITIONS ─────────────────────────────────────────────────────────────────────────

# PORT: dialogitem.c getReferenceDialogItem
@pce function getReferenceDialogItem(obj::PceAny)::Union{Nothing, Point}
    i = DialogItem(obj)

    ComputeGraphical(i)
    notDefault(i.reference) && return i.reference

    return nothing
end

# PORT: dialogitem.c resetDialogItem
@pce function resetDialogItem(i::DialogItem)::status
    sendPCE(i, NAME_status, NAME_inactive)

    return SUCCEED
end

# PORT: dialogitem.c openDialogItem
@pce function openDialogItem(di::DialogItem)::status
    if isNil(di.device)
        d = newObject(GD.ClassDialog)
        d === nothing && return FAIL
        @TRY sendPCE(d, NAME_append, di)
    end

    return sendPCE(di.device, NAME_open)
end

# ── COMMUNICATION ────────────────────────────────────────────────────────────────────

# PORT: dialogitem.c getModifiedDialogItem
@pce function getModifiedDialogItem(di::Dialog)::BoolObj
    return OFF
end

# PORT: dialogitem.c modifiedDialogItem
@pce function modifiedDialogItem(di::PceAny, modified::BoolObj)::status
    d = Dialog(di)

    modified == ON && return sendPCE(d.device, NAME_modifiedItem, d, ON)

    return SUCCEED
end

# ── ACCELERATORS ──────────────────────────────────────────────────────────────────────

# PORT: dialogitem.c ACC_WSEP
const ACC_WSEP = 0
# PORT: dialogitem.c ACC_UPPER
const ACC_UPPER = 1
# PORT: dialogitem.c ACC_LOWER
const ACC_LOWER = 2
# PORT: dialogitem.c ACC_DIGIT
const ACC_DIGIT = 3

# PORT: dialogitem.c abin
mutable struct abin
    acc::Int
    index::Int
    mode::Int                          # ACC_UPPER, ACC_ALNUM
    label::Vector{charA}               # TBD: wide-character version
    object::PceAny
end
abin() = abin(0, 0, ACC_WSEP, charA[0x00], nothing)

# PORT: dialogitem.c acc_index
"`used` holds a flag for each character: C's `used[c]` is `used[c + 1]`."
function acc_index(a::abin, used::Union{Nothing, Vector{UInt8}})::status
    if a.mode == ACC_WSEP
        i = 0
        if a.index >= 0                # resume at the next word
            i = a.index
            while char_at(a.label, i) != 0 && !isspace_char(char_at(a.label, i))
                i += 1
            end
            while char_at(a.label, i) != 0 && isspace_char(char_at(a.label, i))
                i += 1
            end
        end

        while true
            acc = char_at(a.label, i)

            if isalpha_char(acc)
                acc = tolower(acc)

                if !(used !== nothing && used[acc + 1] != 0)
                    a.index = i
                    a.acc = acc
                    return SUCCEED
                end
            end
            while char_at(a.label, i) != 0 && !isspace_char(char_at(a.label, i))
                i += 1
            end
            while char_at(a.label, i) != 0 && isspace_char(char_at(a.label, i))
                i += 1
            end
            char_at(a.label, i) != 0 || break
        end

        a.mode = ACC_UPPER
    end

    if a.mode == ACC_UPPER
        i = a.index + 1
        while char_at(a.label, i) != 0
            acc = char_at(a.label, i)

            if isupper_char(acc)
                acc = tolower(acc)

                if !(used !== nothing && used[acc + 1] != 0)
                    a.index = i
                    a.acc = acc
                    return SUCCEED
                end
            end
            i += 1
        end

        a.mode = ACC_LOWER
    end

    if a.mode == ACC_LOWER
        i = a.index + 1
        while char_at(a.label, i) != 0
            acc = char_at(a.label, i)

            if islower_char(acc) && !(used !== nothing && used[acc + 1] != 0)
                a.index = i
                a.acc = acc
                return SUCCEED
            end
            i += 1
        end

        a.mode = ACC_DIGIT
    end

    i = a.index + 1
    while char_at(a.label, i) != 0
        acc = char_at(a.label, i)

        if isdigit_char(acc) && !(used !== nothing && used[acc + 1] != 0)
            a.index = i
            a.acc = acc
            return SUCCEED
        end
        i += 1
    end

    return FAIL
end

# PORT: dialogitem.c wantsAccelerator
"""
    wantsAccelerator(obj)

True if obj wants an automatic accelerator. For an object that knows whether its accelerator is fixed, that is all its
program did not fix. For others, all that do not have @nil.
"""
@pce function wantsAccelerator(obj::PceAny)::Bool
    if instanceOfObject(obj, GD.ClassDialogItem) ||
        instanceOfObject(obj, GD.ClassLabelBox) ||
        instanceOfObject(obj, GD.ClassMenuItem)
        return !fixedAccelerator(obj)
    end

    if hasSendMethodObject(obj, NAME_accelerator) &&
        hasGetMethodObject(obj, NAME_accelerator)
        acc0 = getPCE(obj, NAME_accelerator)
        return !isNil(acc0)
    end

    return false
end

# PORT: dialogitem.c keyedButton
"""
    keyedButton(obj)

The default button and the cancel button are run by Return and Escape, so they do not need a letter, as in the dialogs of
Windows and Gnome.
"""
@pce function keyedButton(obj::PceAny)::Bool
    return instanceOfObject(obj, GD.ClassButton) &&
           (Button(obj).default_button == ON || Button(obj).name == NAME_cancel)
end

# PORT: dialogitem.c accelerator_label
"The label of obj as a narrow C string, or NULL."
@pce function accelerator_label(obj::PceAny, label_method::Name)::Union{Nothing, String}
    if hasGetMethodObject(obj, label_method) &&
        (lbl = getPCE(obj, label_method)) !== nothing &&
        (
            !instanceOfObject(lbl, GD.ClassMarkup) ||         # use the plain text
            (lbl = getPCE(lbl, NAME_text)) !== nothing
        ) &&
        (!instanceOfObject(lbl, GD.ClassCharArray) || !CharArray(lbl).data.s_iswide)
        return toCharp(lbl)
    end

    return nothing
end

# PORT: dialogitem.c preferred_letter
"The letter obj prefers according to <-mnemonic_name for its name, if that is in label `s`, or 0."
@pce function preferred_letter(obj::PceAny, s::String)::Int
    if hasGetMethodObject(obj, NAME_mnemonicName) &&
        (
            name = if instanceOfObject(obj, GD.ClassMenuItem)
                MenuItem(obj).value
            else
                getPCE(obj, NAME_name)
            end
        ) !== nothing &&
        isName(name) &&
        (mn = getPCE(obj, NAME_mnemonicName, name)) !== nothing &&
        instanceOfObject(mn, GD.ClassCharArray) &&
        (mc = toCharp(mn)) !== nothing
        m = cstr(mc)

        if char_at(m, 0) != 0 && char_at(m, 1) == 0 && isalnum_char(m[1])
            c = tolower(m[1])

            for ch in cstr(s)
                ch == 0x00 && break
                tolower(ch) == c && return c
            end
        end
    end

    return 0
end

# PORT: dialogitem.c markAccelerator
"Mark accelerator `acc`, if it is <prefix><char>, in `taken`."
@pce function markAccelerator(acc::PceAny, taken::Vector{UInt8})::Nothing
    if isName(acc)
        a = name_chars(acc)

        if char_at(a, 0) == Int('\\') && char_at(a, 1) == Int('e') &&
            char_at(a, 2) != 0 && char_at(a, 3) == 0
            taken[tolower(a[3]) + 1] = 1
        end
    end
end

# Assign accelerators to the objects, avoiding the characters marked in `taken`, an array of
# ACC_CHARSETSIZE flags, if not NULL.  The characters assigned are added to `taken`.  This allows
# for sets of objects that share the accelerators of another set, such as the items on the tabs of
# a dialog, which share the items around the tabs.
#
# Fixed accelerators (see ->accelerator) are kept and reserved first. Then buttons get theirs, as
# they are used most and have short labels, and then the other objects, each preferring the first
# letter of a word of its label.

# PORT: dialogitem.c strongAccelerator
"""
    strongAccelerator(obj)

True if obj has a strong accelerator: one that is fixed or its preferred letter. Another dialog yields a weak (automatic)
letter to it.
"""
@pce function strongAccelerator(obj::PceAny)::Bool
    fixedAccelerator(obj) && return true

    acc = currentAccelerator(obj)
    acc !== nothing && isName(acc) || return false
    a = name_chars(acc)

    return char_at(a, 0) == Int('\\') && char_at(a, 1) == Int('e') &&
           char_at(a, 2) != 0 && char_at(a, 3) == 0 &&
           (s = accelerator_label(obj, NAME_label)) !== nothing &&
           preferred_letter(obj, s) == tolower(a[3])
end

# PORT: dialogitem.c assignAcceleratorsTaken
@pce function assignAcceleratorsTaken(
    objects::Chain, prefix::Name, label_method::Name,
    taken::Union{Nothing, Vector{UInt8}}
)::status
    return assignAcceleratorsSoft(objects, prefix, label_method, taken, nothing)
end

# PORT: dialogitem.c assignAcceleratorsSoft
"""
    assignAcceleratorsSoft(objects, prefix, label_method, taken, soft)

As assignAcceleratorsTaken(), where the letters marked in `soft` are avoided as well, except for a preferred letter. These
are the weak letters of other dialogs. `taken` and `soft` hold ACC_CHARSETSIZE flags: C's `taken[c]` is `taken[c + 1]`.
"""
@pce function assignAcceleratorsSoft(
    objects::Chain, prefix::Name, label_method::Name,
    taken::Union{Nothing, Vector{UInt8}}, soft::Union{Nothing, Vector{UInt8}}
)::status
    size = valInt(objects.size)
    bins = [abin() for _ in 1:size]
    a = 1                              # C's pointer `a`: the next free bin

    taken === nothing && (taken = zeros(UInt8, ACC_CHARSETSIZE))
    cell::Cell = objects.head
    @for_cell cell objects begin
        if fixedAccelerator(cell.value)
            markAccelerator(currentAccelerator(cell.value), taken)
        end
    end
    used = taken[1:ACC_CHARSETSIZE]

    # Passes 0 and 1 give the buttons and then the other objects their preferred letter (see
    # <-mnemonic_name).  Passes 2 and 3 do the rest automatically.
    done = Chain(answerObject(GD.ClassChain))
    for pass in 0:3
        if pass == 2 && soft !== nothing                 # automatic: avoid soft
            for n in 1:ACC_CHARSETSIZE
                soft[n] != 0 && (used[n] = taken[n] = 1)
            end
        end

        @for_cell cell objects begin
            if !wantsAccelerator(cell.value) ||
                (pass % 2 == 0) != instanceOfObject(cell.value, GD.ClassButton) ||
                memberChain(done, cell.value)
                continue
            end
            if keyedButton(cell.value)
                autoAccelerator(cell.value, NIL)
                continue
            end

            s = accelerator_label(cell.value, label_method)
            if pass < 2
                if s !== nothing && (pc = preferred_letter(cell.value, s)) != 0 &&
                    used[pc + 1] == 0
                    used[pc + 1] = taken[pc + 1] = 1
                    autoAccelerator(cell.value, prefixed_keyword(prefix, pc))
                    appendChain(done, cell.value)
                end
                continue
            end

            if s !== nothing
                b = bins[a]
                b.label = cstr(s)
                b.index = -1
                b.mode = ACC_WSEP
                if acc_index(b, taken)
                    used[tolower(b.acc) + 1] += 0x01
                    b.object = cell.value
                    @DEBUG NAME_accelerator Cprintf(
                        "Proposing %c for %s\n", b.acc, pp(cell.value)
                    )
                    a += 1
                else
                    autoAccelerator(cell.value, NIL)
                end
            else
                autoAccelerator(cell.value, NIL)
            end
        end
    end

    size = a - 1
    @DEBUG NAME_accelerator Cprintf(
        "Trying to find accelerators for %d objects\n", size
    )

    for n in 1:size
        acc = bins[n].acc

        if used[acc + 1] > 1
            for m in (n + 1):size
                if acc == bins[m].acc
                    if acc_index(bins[m], used)
                        used[bins[m].acc + 1] = 1
                    else
                        bins[m].acc = 0
                    end

                    used[acc + 1] -= 0x01
                end
            end
        end
    end

    for n in 1:size
        acc = bins[n].acc

        if acc > 0
            taken[acc + 1] = 1
            autoAccelerator(bins[n].object, prefixed_keyword(prefix, acc))
        else
            autoAccelerator(bins[n].object, NIL)
        end
    end

    doneObject(done)

    return SUCCEED
end

"C's `snprintf(buf, sizeof(buf), \"%s%c\", strName(prefix), c)` into `char buf[100]`, and `CtoKeyword(buf)`."
function prefixed_keyword(prefix::Name, c::Int)::Name
    s = name_chars(prefix)
    n = findfirst(==(0x00), s)::Int - 1
    b = charA[s[1:n]; c % charA]

    return CtoKeyword(String(b[1:min(length(b), 99)]))
end

# PORT: dialogitem.c assignAccelerators
@pce function assignAccelerators(objects::Chain, prefix::Name, label_method::Name)::status
    return assignAcceleratorsTaken(objects, prefix, label_method, nothing)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Instance Variables

# PORT: dialogitem.c var_dialogItem
const var_dialogItem = vardecl[
    SV(
        NAME_label, "char_array|image*", IV_GET | IV_STORE, labelDialogItem,
        NAME_label, "Label of the item"
    ),
    SV(
        NAME_labelFont, "font*", IV_GET | IV_STORE, labelFontDialogItem,
        NAME_label, "Font used for the label if not an image"
    ),
    IV(NAME_labelWidth, "[int]", IV_NONE, NAME_layout, "Width of the label in pixels"),
    SV(
        NAME_labelFormat, "{left,center,right}", IV_GET | IV_STORE, labelFormatDialogItem,
        NAME_layout, "Align labels in their box"
    ),
    SV(
        NAME_background, "colour*", IV_GET | IV_STORE, backgroundDialogItem,
        NAME_appearance, "Opaque background for item"
    ),
    SV(
        NAME_status, "{inactive,active,preview,execute}", IV_GET | IV_STORE,
        statusDialogItem,
        NAME_event, "Status for event-processing"
    ),
    IV(NAME_message, "[code]*", IV_BOTH, NAME_action, "Associated command"),
    IV(NAME_popup, "popup*", IV_BOTH, NAME_menu, "Associated popup menu"),
    SV(
        NAME_look, "{xpce,win}", IV_GET | IV_STORE, lookDialogItem,
        NAME_appearance, "Look-and-feel switch"
    ),
    IV(
        NAME_autoAlign, "bool", IV_BOTH,
        NAME_layout, "Item is automatically placed by its dialog"
    ),
    IV(NAME_reference, "[point]", IV_SEND, NAME_layout, "Reference point for alignment"),
    IV(NAME_above, "graphical*", IV_GET, NAME_layout, "DialogItem above me"),
    IV(NAME_below, "graphical*", IV_GET, NAME_layout, "DialogItem below me"),
    IV(NAME_right, "graphical*", IV_GET, NAME_layout, "DialogItem right of me"),
    IV(NAME_left, "graphical*", IV_GET, NAME_layout, "DialogItem left of me"),
    IV(
        NAME_alignment, "{column,left,center,right}", IV_BOTH,
        NAME_layout, "Align in columns or right of item to the left"
    ),
    IV(NAME_autoLabelAlign, "bool", IV_BOTH, NAME_layout, "Automatically align label"),
    IV(NAME_autoValueAlign, "bool", IV_BOTH, NAME_layout, "Automatically align value"),
    SV(
        NAME_accelerator, "[name]*", IV_GET | IV_STORE, acceleratorDialogItem,
        NAME_accelerator, "Alt-key; a letter or @nil fixes it, @default: auto"
    ),
    IV(
        NAME_acceleratorFixed, "bool", IV_GET,
        NAME_accelerator, "@on if ->accelerator fixed it"
    )
]

# Send Methods

# PORT: dialogitem.c send_dialogItem
const send_dialogItem = senddecl[
    SM(NAME_initialise, 1, "name=name", createDialogItem, DEFAULT, "Create from name"),
    SM(
        NAME_key, 1, "key=name", keyDialogItem,
        NAME_accelerator, "Focus me if key is my accelerator"
    ),
    SM(NAME_device, 1, "device*", deviceDialogItem, DEFAULT, "Device I'm displayed on"),
    SM(NAME_name, 1, "name", nameDialogItem, DEFAULT, "Change <-name, update <-label"),
    SM(NAME_reset, 0, nothing, resetDialogItem, DEFAULT, "Change status to `inactive'"),
    # upstream has the row of ->unlink (unlinkDialogItem) as a comment: "empty these days"
    SM(NAME_default, 1, "any", virtualObject, NAME_apply, "Virtual method"),
    SM(
        NAME_modified, 1, "bool", modifiedDialogItem,
        NAME_apply, "Forward modification to associated <-device"
    ),
    SM(
        NAME_cancel, 0, nothing, cancelDialogItem,
        NAME_event, "Cancel operation (enter inactive state)"
    ),
    SM(NAME_event, 1, "event", eventDialogItem, NAME_event, "Process an event"),
    SM(NAME_labelWidth, 1, "[int]", virtualObject, NAME_layout, "Virtual method"),
    SM(NAME_valueWidth, 1, "[int]", virtualObject, NAME_layout, "Virtual method"),
    SM(
        NAME_open, 0, nothing, openDialogItem,
        NAME_organisation, "Create dialog with this item and ->open"
    ),
    SM(
        NAME_show, 1, "bool", showDialogItem,
        NAME_organisation, "Equivalent to <->displayed"
    )
]

# Get Methods

# PORT: dialogitem.c get_dialogItem
const get_dialogItem = getdecl[
    GM(NAME_default, 0, "any", nothing, getVirtualObject, NAME_apply, "Virtual method"),
    GM(
        NAME_modified, 0, "bool", nothing, getModifiedDialogItem,
        NAME_apply, "Virtual method (return @off)"
    ),
    GM(
        NAME_labelName, 1, "name", "name", getLabelNameDialogItem,
        NAME_label, "Determine default-label from the name"
    ),
    GM(
        NAME_mnemonicName, 1, "char_array", "name", getMnemonicNameDialogItem,
        NAME_accelerator, "Preferred accelerator letter for item called name"
    ),
    GM(NAME_labelWidth, 0, "int", nothing, getVirtualObject, NAME_layout, "Virtual method"),
    GM(
        NAME_reference, 0, "point", nothing, getReferenceDialogItem,
        NAME_layout, "Reference point for alignment"
    ),
    GM(NAME_valueWidth, 0, "int", nothing, getVirtualObject, NAME_layout, "Virtual method"),
    GM(
        NAME_show, 0, "bool", nothing, getShowDialogItem,
        NAME_organisation, "Equivalent to <-displayed"
    )
]

# Resources

# PORT: dialogitem.c rc_dialogItem
const rc_dialogItem = classvardecl[
    RC(
        NAME_acceleratorCues, "{alt,always,never}", "alt",
        "When to underline accelerators: while Alt is held, always or never"
    ),
    RC(NAME_alignment, "{column,left,center,right}", "column", "Alignment in the row"),
    RC(NAME_background, "colour*", "@_dialog_bg", "Background of the item"),
    RC(NAME_elevation, "elevation*", "1", "3-D elevation"),
    RC(NAME_labelFont, "font", "label", "Default font for labels"),
    RC(
        NAME_labelFormat, "{left,center,right}", "right",
        "Alignment of the label in its box"
    ),
    RC(NAME_labelSuffix, "name", ":", "Ensured suffix of label"),
    RC(NAME_look, nothing, UXWIN("xpce", "win"), "Look-and-feel switch"),
    RC(NAME_selectionHandles, RC_REFINE, "@nil", nothing),
    RC(NAME_valueFont, "font", "normal", "Default font for values")
]

# Class Declaration

# PORT: dialogitem.c dialogItem_termnames
const dialogItem_termnames = [NAME_label]

# PORT: dialogitem.c dialogItem_decls
const dialogItem_decls = ClassDecl(
    var_dialogItem, send_dialogItem, get_dialogItem, rc_dialogItem, 1, dialogItem_termnames
)

# PORT: dialogitem.c makeClassDialogItem
@pce function makeClassDialogItem(class::Class)::status
    return declareClass(class, dialogItem_decls)
end
