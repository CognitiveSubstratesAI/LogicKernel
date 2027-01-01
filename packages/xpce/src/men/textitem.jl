# UPSTREAM: swipl-devel packages/xpce/src/men/textitem.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static variables of textitem.c: `Completer`, `combo_fresh_search` and the `origin` of `eventTextItem`."
mutable struct textitem_state
    Completer::Union{Nothing, Browser}
    combo_fresh_search::Bool           # see eventTextItem()
    origin::PceInt                     # Multithread dubious!
end
const S_textitem = textitem_state(nothing, false, nothing)

# PORT: textitem.c initialiseTextItem
@pce function initialiseTextItem(
    ti::TextItem, name::Name, val::PceAny, msg::Code
)::status
    isDefault(name) && (name = getClassNameObject(ti))
    isDefault(val) && (val = NAME_)

    createDialogItem(ti, name)

    @assign ti message msg
    @assign ti value_set DEFAULT
    @assign ti value_width DEFAULT
    @assign ti print_name CtoString("")
    @assign ti placeholder NIL

    @assign ti advance NAME_next
    @assign ti show_label ON
    @assign ti value_text newObject(GD.ClassText)
    @assign ti editable ON

    @assign ti default_value val
    @assign ti selection getDefaultTextItem(ti)
    @assign ti type getSelectionTypeTextItem(ti)
    @assign ti auto_value_align OFF
    @assign ti hor_stretch toInt(100)
    @assign ti style NAME_normal
    @assign ti icon NIL
    @assign ti icon_message NIL

    c = getClassVariableValueObject(ti, NAME_textColour)
    if c !== nothing && notDefault(c)
        vt = ti.value_text
        @assign vt colour c
    end

    str = getPCE(ti, NAME_printNameOfValue, val)
    str !== nothing && valueString(ti.print_name, str)

    obtainClassVariablesObject(ti)
    resetTextItem(ti)

    return requestComputeGraphical(ti, DEFAULT)
end

# PORT: textitem.c unlinkTextItem
@pce function unlinkTextItem(ti::TextItem)::status
    detachTimerTextItem(ti)

    return unlinkDialogItem(ti)
end

# PORT: textitem.c RedrawAreaTextItem
@pce function RedrawAreaTextItem(ti::TextItem, a::Area)::status
    fw = valInt(getAvgCharWidthFont(ti.value_text.font))
    vt = ti.value_text
    flags = 0
    rx, ry, rw, rh, rlw, rlh = Ref(0), Ref(0), Ref(0), Ref(0), Ref(0), Ref(0)

    initialiseDeviceGraphical(ti, rx, ry, rw, rh)
    x, y, h = rx[], ry[], rh[]

    al = valInt(getAscentFont(ti.label_font))
    av = valInt(getAscentFont(vt.font)) + valInt(vt.border)
    am = max(al, av)

    compute_label_text_item(ti, rlw, rlh)
    lw = rlw[]
    if ti.show_label == ON
        RedrawLabelDialogItem(
            ti,
            accelerator_code(ti.accelerator),
            x, y + am - al, lw - fw, h,
            ti.label_format, NAME_top,
            ti.active == ON ? 0 : LABEL_INACTIVE
        )
    end

    tx = x + lw
    ty = y + am - av
    tw = valInt(vt.area.w)
    th = valInt(vt.area.h)

    if ti.editable == ON && ti.active == ON
        flags |= TEXTFIELD_EDITABLE
    end
    flags |= combo_flags(ti)

    clrw = text_item_clear_width(ti)

    ws_entry_field(
        ti, tx, ty, tw + text_item_combo_width(ti) + clrw, th,
        text_item_combo_width(ti), flags
    )

    if vt.string.data.s_size == 0 && notNil(ti.placeholder)
        c = getClassVariableValueObject(ti, NAME_placeholderColour)
        if c === nothing || !instanceOfObject(c, GD.ClassColour)
            c = GD.GREY50_COLOUR
        end
        old = r_colour(c)
        b = valInt(vt.border)
        str_string(
            ti.placeholder.data, vt.font,
            tx + valInt(vt.x_offset) + b, ty + b, tw - 2 * b, th - 2 * b,
            vt.format, NAME_top, NIL, 0
        )
        r_colour(old)
    end

    if notDefault(vt.colour)
        old = r_colour(vt.colour)
        repaintText(vt, tx, ty, tw, th)
        r_colour(old)
    else
        repaintText(vt, tx, ty, tw, th)
    end

    if clear_icon_shown(ti)
        ci = ti.clear_image
        iw = valInt(ci.size.w)
        ih = valInt(ci.size.h)
        ix = tx + tw + div(clrw - iw, 2)
        iy = ty + div(th - ih, 2)

        r_image(ci, 0, 0, ix, iy, iw, ih)
    end

    icw = text_item_icon_width(ti)
    if icw > 0
        ic = ti.icon
        iw = valInt(ic.size.w)
        ih = valInt(ic.size.h)
        ix = tx + tw + text_item_combo_width(ti) + clrw + div(icw - iw, 2)
        iy = ty + div(th - ih, 2)

        ti.active == OFF && r_push_group()                # greyed out, as a button
        r_image(ic, 0, 0, ix, iy, iw, ih)
        ti.active == OFF && r_pop_group_with_alpha(INACTIVE_ALPHA)
    end

    return RedrawAreaGraphical(ti, a)
end

# PORT: textitem.c updateShowCaretTextItem
@pce function updateShowCaretTextItem(ti::TextItem)::status
    old = ti.value_text.show_caret

    if ti.editable == OFF              # read-only: focus, but no caret
        if old != OFF
            showCaretText(ti.value_text, OFF)
            return requestComputeGraphical(ti, DEFAULT)
        end
        return SUCCEED
    end

    if ti.status != NAME_inactive
        sw = getWindowGraphical(ti)
        active = sw !== nothing && sw.input_focus == ON

        showCaretText(ti.value_text, active ? ON : NAME_passive)
    else
        showCaretText(ti.value_text, OFF)
    end

    if ti.value_text.show_caret == ON  # we draw the text
        caret_blink_damage(ti.value_text, ti)
    end

    if old != ti.value_text.show_caret
        sendPCE(ti, NAME_activate, ti.value_text.show_caret == ON ? ON : OFF)

        return requestComputeGraphical(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c activateTextItem
@pce function activateTextItem(ti::TextItem, val::BoolObj)::status
    if getClassVariableValueObject(ti, NAME_autoSelect) == ON
        if val == ON
            sendPCE(
                ti.value_text, NAME_selection, ZERO, getSizeCharArray(ti.value_text.string)
            )
            sendPCE(ti, NAME_caret, DEFAULT)
        else
            sendPCE(ti.value_text, NAME_selection, NIL)
        end
    end

    return SUCCEED
end

# PORT: textitem.c selectAllTextItem
@pce function selectAllTextItem(ti::TextItem)::status
    sendPCE(ti.value_text, NAME_selectAll)

    return requestComputeGraphical(ti, DEFAULT)
end

# PORT: textitem.c statusTextItem
@pce function statusTextItem(ti::TextItem, stat::Name)::status
    if ti.status != stat
        incdec =
            ti.status == NAME_increment ||
            ti.status == NAME_decrement ||
            stat == NAME_increment ||
            stat == NAME_decrement
        @assign ti status stat

        updateShowCaretTextItem(ti)

        incdec && changedDialogItem(ti)                   # ensure redraw
    end

    return SUCCEED
end

# PORT: textitem.c compute_label_text_item
@pce function compute_label_text_item(ti::TextItem, lw::Ref{Int}, lh::Ref{Int})::Nothing
    if ti.show_label == ON
        isDefault(ti.label_font) && obtainClassVariablesObject(ti)

        dia_label_size(ti, lw, lh, nothing)
        lw[] += valInt(getAvgCharWidthFont(ti.label_font))
        notDefault(ti.label_width) && (lw[] = max(valInt(ti.label_width), lw[]))
    else
        lw[] = lh[] = 0
    end
end

# PORT: textitem.c computeTextItem
@pce function computeTextItem(ti::TextItem)::status
    if notNil(ti.request_compute)
        b = getClassVariableValueObject(ti, NAME_border)
        cwb = text_item_combo_width(ti)
        clrw = text_item_clear_width(ti)
        icw = text_item_icon_width(ti)
        vt = ti.value_text
        lw, lh = Ref(0), Ref(0)

        obtainClassVariablesObject(ti)
        fontText(vt, ti.value_font)
        borderText(vt, b)
        if notDefault(ti.value_width)
            vw = toInt(valInt(ti.value_width) - cwb - clrw - icw)
            marginText(vt, vw, NAME_clip)
        else
            lengthText(vt, ti.length)
        end
        ComputeGraphical(vt)

        compute_label_text_item(ti, lw, lh)
        al = valInt(getAscentFont(ti.label_font))
        av = valInt(getAscentFont(vt.font)) + valInt(vt.border)
        am = max(al, av)
        vta = vt.area
        @assign vta x toInt(lw[])
        @assign vta y toInt(am - av)

        h = max(lh[], valInt(vt.area.h))
        w = lw[] + valInt(vt.area.w) + cwb + clrw + icw

        ti.pen != ZERO && (h = max(h, am + 1 + valInt(ti.pen)))

        @CHANGING_GRAPHICAL ti begin
            area = ti.area
            @assign area w toInt(w)
            @assign area h toInt(h)
            changedDialogItem(ti)
        end

        @assign ti request_compute NIL
    end

    return SUCCEED
end

# PORT: textitem.c getReferenceTextItem
@pce function getReferenceTextItem(ti::TextItem)::Union{Nothing, Point}
    ref::PceAny = getReferenceDialogItem(ti)

    if ref === nothing
        vt = ti.value_text

        ComputeGraphical(vt)
        ry = valInt(getAscentFont(vt.font)) + valInt(vt.border)

        ti.show_label == ON && (ry = max(valInt(getAscentFont(ti.label_font)), ry))

        ref = answerObject(GD.ClassPoint, ZERO, toInt(ry))
    end

    return ref
end

# PORT: textitem.c pasteTextItem
@pce function pasteTextItem(ti::TextItem, buffer::Name)::status
    oldm = getModifiedTextItem(ti)
    @TRY pasteText(ti.value_text, buffer)
    newm = getModifiedTextItem(ti)
    requestComputeGraphical(ti, DEFAULT)
    if oldm != newm && hasSendMethodObject(ti.device, NAME_modifiedItem)
        sendPCE(ti.device, NAME_modifiedItem, ti, newm)
    end

    return SUCCEED
end

# ── COMPLETION ────────────────────────────────────────────────────────────────────────

# PORT: textitem.c CompletionBrowser
@pce function CompletionBrowser()::Browser
    if S_textitem.Completer === nothing
        Completer = Browser(globalObject(NAME_completer, GD.ClassBrowser))
        S_textitem.Completer = Completer
        client = newObject(GD.ClassObtain, Completer, NAME_client)
        quit = newObject(GD.ClassMessage, client, NAME_keyboardQuit)

        attributeObject(Completer, NAME_client, NIL)
        attributeObject(Completer, NAME_prefix, NAME_)
        attributeObject(Completer, NAME_autoHide, ZERO)
        sendPCE(
            Completer, NAME_selectMessage,
            newObject(
                GD.ClassMessage, client, NAME_selectedCompletion,
                newObject(GD.ClassObtain, Arg(1), NAME_key)
            )
        )
        sendPCE(Completer, NAME_cancelMessage, quit)
        sendPCE(getPCE(Completer, NAME_tile), NAME_border, ZERO)
        sendPCE(Completer, NAME_kind, NAME_popup)
        lb = Completer.list_browser
        @assign lb drop_unrenderable ON
        sendPCE(Completer, NAME_create)

        kb = getPCE(Completer, NAME_keyBinding)
        functionKeyBinding(kb, CtoName("\\C-g"), quit)
        functionKeyBinding(kb, CtoName("\\e"), quit)
        functionKeyBinding(kb, CtoName("SPC"), NAME_extendPrefix)

        protectObject(Completer)
        protectObject(Completer.frame)
    end

    return S_textitem.Completer
end

# PORT: textitem.c completerShownDialogItem
@pce function completerShownDialogItem(di::PceAny)::status
    Completer = S_textitem.Completer
    Completer !== nothing &&
        getAttributeObject(Completer, NAME_client) == di && return SUCCEED

    return FAIL
end

# PORT: textitem.c destroyCompleter
@pce function destroyCompleter(c::Browser)::Nothing
    di = getAttributeObject(c, NAME_client)

    if di !== nothing
        sw = getWindowGraphical(di)

        if sw !== nothing
            grabPointerWindow(sw, OFF)
            focusWindow(sw, NIL, NIL, NIL, NIL)
        end
    end

    S_textitem.combo_fresh_search = false
    sendPCE(c, NAME_clear)
    sendPCE(c, NAME_client, NIL)
    sendPCE(c, NAME_show, OFF)
    sendPCE(c, NAME_transientFor, NIL)
    di !== nothing && changedDialogItem(di)               # combo indicator or cycle face
end

# PORT: textitem.c destroyCompleterFrame
@pce function destroyCompleterFrame(fr::FrameObj)::Bool
    Completer = S_textitem.Completer
    if Completer !== nothing && getFrameWindow(Completer, OFF) == fr
        destroyCompleter(Completer)
        return true
    end

    return false
end

# PORT: textitem.c focusLostCompleterFrame
"""
    focusLostCompleterFrame(fr)

The frame fr lost the keyboard focus, e.g., because the user clicked in another application, which we never hear about.
Close the completer of an item in fr.
"""
@pce function focusLostCompleterFrame(fr::FrameObj)::Nothing
    Completer = S_textitem.Completer
    if Completer !== nothing
        di = getAttributeObject(Completer, NAME_client)

        if di !== nothing && notNil(di) && instanceOfObject(di, GD.ClassGraphical) &&
            getFrameGraphical(di) == fr
            destroyCompleter(Completer)
        end
    end
end

# PORT: textitem.c quitCompleterDialogItem
@pce function quitCompleterDialogItem(di::PceAny)::status
    completerShownDialogItem(di) && destroyCompleter(CompletionBrowser())

    return SUCCEED
end

# PORT: textitem.c appendCompletionItem
"""
    appendCompletionItem(c, key, label, tag, font, style)

A completion may be a dict_item with a tooltip (->help_message), a <-style or a `font` attribute and a menu item may have
a tooltip and a font. The completer shows a copy holding these. A font is shown using a style named after the item's
<-style or the font. Items whose font cannot show the label are dropped (see `list_browser<-drop_unrenderable`).
"""
@pce function appendCompletionItem(
    c::Browser, key::PceAny, label::PceAny, tag::PceAny, font::PceAny, style::Name
)::Union{Nothing, DictItem}
    di = DictItem(newObject(GD.ClassDictItem, key, label))

    tag !== nothing && attributeObject(di, NAME_helpTag, tag)
    if font !== nothing && instanceOfObject(font, GD.ClassFont)
        lb = c.list_browser

        if isDefault(style)            # fonts are reusable
            style = CtoName(string("font_0x", string(instance(font).address; base=16)))
        end
        if getValueSheet(lb.styles, style) === nothing
            sendPCE(lb, NAME_style, style, newObject(GD.ClassStyle, DEFAULT, font))
        end
    end
    notDefault(style) && @assign di style style
    sendPCE(c, NAME_append, di)

    return di
end

# PORT: textitem.c appendCompletion
@pce function appendCompletion(c::Browser, val::PceAny)::Nothing
    pn = getPCE(val, NAME_printName)

    if instanceOfObject(val, GD.ClassDictItem)
        vdi = DictItem(val)
        tag = getAttributeObject(vdi, NAME_helpTag)
        font = getAttributeObject(vdi, NAME_font)

        if tag !== nothing || font !== nothing || notDefault(vdi.style)
            appendCompletionItem(c, pn, DEFAULT, tag, font, vdi.style)
            return nothing
        end
    end

    sendPCE(c, NAME_append, pn)
end

# PORT: textitem.c selectCompletionDialogItem
@pce function selectCompletionDialogItem(
    item::PceAny, matches::Chain, searchstring::CharArray, autohide::PceInt
)::status
    c = CompletionBrowser()
    di = DialogItem(item)

    ComputeGraphical(di)

    if isDefault(di.label_width)
        lw = valInt(getPCE(di, NAME_labelWidth))
    else
        lw = valInt(di.label_width)
    end
    fw = valInt(di.area.w) - lw
    if instanceOfObject(di, GD.ClassMenu)
        fw = combo_box_width_menu(di, fw)
    elseif instanceOfObject(di, GD.ClassTextItem)
        fw -= text_item_icon_width(di) # not below the icon
    end
    fw = max(fw, 50)

    isDefault(searchstring) && (searchstring = CharArray(NIL))
    if isDefault(autohide)
        autohide = notNil(searchstring) ? getSizeCharArray(searchstring) : ZERO
    end

    sendPCE(c, NAME_client, di)
    sendPCE(c, NAME_autoHide, autohide)
    if notNil(matches)
        sendPCE(c, NAME_clear)

        val::PceAny = nothing
        @for_chain matches val appendCompletion(c, val)
    end

    # lines of the browser
    lines = valInt(getSizeChain(c.list_browser.dict.members))
    ml = getClassVariableValueObject(item, NAME_comboBoxHeight)
    if ml !== nothing && isInteger(ml)
        maxlines = max(1, valInt(ml))
    else
        maxlines = 6
    end

    lines > maxlines && (lines = maxlines)                # class-variable?
    # height of the browser
    bh = lines * valInt(getHeightFont(c.list_browser.font))
    bh += 2 * TXT_X_MARGIN + 2

    fr = getFrameGraphical(di)
    pos = Point(getPCE(di, NAME_framePosition))
    offsetPoint(pos, toInt(lw), di.area.h)

    sendPCE(c, NAME_transientFor, fr)
    sendPCE(c.frame, NAME_set, pos.x, pos.y, toInt(fw), toInt(bh))
    @DEBUG NAME_completer Cprintf(
        "Completer %s, frame %s at %d,%d; frame at %d,%d\n",
        pp(c), pp(c.frame),
        valInt(pos.x), valInt(pos.y),
        valInt(c.frame.area.x), valInt(c.frame.area.y)
    )

    sendPCE(c, NAME_open)
    if (sw = getWindowGraphical(di)) !== nothing
        grabPointerWindow(sw, ON)
        focusWindow(sw, di, DEFAULT, DEFAULT, NIL)
    end
    sendPCE(c, NAME_cancelSearch)
    if isDefault(searchstring)
        sendPCE(c, NAME_extendPrefix)
    elseif notNil(searchstring)
        lb = c.list_browser
        @assign lb search_string newObject(
            GD.ClassString, GD.name_procent_s, searchstring
        )
        executeSearchListBrowser(c.list_browser) || sendPCE(c, NAME_cancelSearch)
    end

    return SUCCEED
end

# PORT: textitem.c completerInspectTarget
"""
    completerInspectTarget(sw, ev)

While the completer of a dialog item is shown, the window of the item grabs the pointer. The inspect handlers of the display
(tooltips) must see the completer rather than what is below it in this window. Return the list_browser of the completer if the
event is inside it, NIL if the completer of an item of `sw` is shown but the event is elsewhere and NULL if no such completer
is shown. We cannot use the focus of `sw`: moving over the completer passes the focus to the gesture of its list_browser (see
forwardCompletionEvent()).
"""
@pce function completerInspectTarget(
    sw::PceWindow, ev::EventObj
)::Union{Nothing, Graphical}
    Completer = S_textitem.Completer

    if Completer !== nothing &&
        (client = getAttributeObject(Completer, NAME_client)) !== nothing &&
        instanceOfObject(client, GD.ClassGraphical) &&
        getWindowGraphical(client) == sw
        lb = Completer.list_browser

        insideEvent(ev, lb) && return lb
        return NIL
    end

    return nothing
end

# PORT: textitem.c forwardCompletionEvent
"""
    forwardCompletionEvent(ev)

Forward an event to the completer to initiate preview of the object below the pointer as well as `drag-scrolling'. After
sending the left-down, the completer will obtain focus and process further events.
"""
@pce function forwardCompletionEvent(ev::EventObj)::status
    Completer = S_textitem.Completer

    if Completer !== nothing
        lb = Completer.list_browser
        sb = lb.scroll_bar

        if sb.status != NAME_inactive
            postEvent(ev, lb.scroll_bar, DEFAULT)
            return SUCCEED
        end

        if insideEvent(ev, lb.text_image) &&
            !insideEvent(ev, sb)   # HACK: they can overlap a bit
            if isAEvent(ev, NAME_msLeftDrag) ||
                isAEvent(ev, NAME_locMove)
                ev2 = EventObj(answerObject(GD.ClassEvent, NAME_msLeftDown))
                sw = PceWindow(ev2.window)

                @DEBUG NAME_comboBox Cprintf(
                    "Sending artificial ms_left_down to %s\n", pp(lb)
                )
                postEvent(ev2, lb, DEFAULT)
                notNil(sw) && @assign sw focus_button NIL # Hack to keep the focus
                return SUCCEED
            end
        elseif insideEvent(ev, sb) && isDownEvent(ev)
            sw = PceWindow(ev.window)

            @DEBUG NAME_comboBox Cprintf("Initiating scrollbar\n")
            postEvent(ev, lb.scroll_bar, DEFAULT)
            notNil(sw) && @assign sw focus_button NIL     # Hack to keep the focus
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: textitem.c selectCompletionTextItem
@pce function selectCompletionTextItem(
    ti::TextItem, matches::Chain, prefix::CharArray, searchstring::CharArray,
    autohide::PceInt
)::status
    c = CompletionBrowser()

    (isDefault(prefix) || isNil(prefix)) && (prefix = CharArray(NAME_))

    sendPCE(c, NAME_prefix, prefix)

    text_item_combo_width(ti) != 0 && changedDialogItem(ti)

    return selectCompletionDialogItem(ti, matches, searchstring, autohide)
end

# PORT: textitem.c enterCompleterTextItem
@pce function enterCompleterTextItem(ti::TextItem)::status
    if completerShownDialogItem(ti)
        sendPCE(CompletionBrowser(), NAME_enter)

        quitCompleterDialogItem(ti)
    end

    return SUCCEED
end

# PORT: textitem.c selectedCompletionTextItem
@pce function selectedCompletionTextItem(
    ti::TextItem, value::CharArray, apply::BoolObj
)::status
    c = CompletionBrowser()
    prefix = getPCE(c, NAME_prefix)

    displayedValueTextItem(ti, getAppendCharArray(prefix, value))
    quitCompleterDialogItem(ti)

    apply != OFF && sendPCE(ti, NAME_apply, ON)

    return SUCCEED
end

# PORT: textitem.c completions
"""
    completions(ti, prefix, all, dirp, filep, filesp)

Determine the completions. `Prefix' is the text entered sofar. Dirp will be filled with the `common prefix' that is not to
be shown in the browser. Filep is the start of the text typed. Filesp is a chain of possible vaues.
"""
@pce function completions(
    ti::TextItem, prefix::CharArray, all::BoolObj,
    dirp::Ref{PceAny}, filep::Ref{PceAny}, filesp::Ref{PceAny}
)::status
    split = getPCE(ti, NAME_splitCompletion, prefix)

    if split !== nothing
        if all == ON
            if instanceOfObject(split, GD.ClassTuple)
                t = PceTuple(split)
                @assign t second NAME_
            else
                split = instance(NAME_)
            end
        end

        if (files = getPCE(ti, NAME_completions, split)) !== nothing &&
            (files = checkType(files, GD.TypeChain, NIL)) !== nothing
            if instanceOfObject(split, GD.ClassTuple)
                dirp[] = PceTuple(split).first
                filep[] = PceTuple(split).second
            else
                dirp[] = NIL
                filep[] = split
            end

            filesp[] = files

            return SUCCEED
        end
    end

    return FAIL
end

# PORT: textitem.c completeTextItem
@pce function completeTextItem(ti::TextItem, id::EventId)::status
    c = CompletionBrowser()

    if completerShownDialogItem(ti)
        sendPCE(c, NAME_extendPrefix)
    else
        rdir, rfile, rfiles = ntuple(_ -> Ref{PceAny}(nothing), 3)

        if completions(ti, ti.value_text.string, OFF, rdir, rfile, rfiles)
            dir, file, files = rdir[], rfile[], rfiles[]
            ignore_case = getClassVariableValueObject(ti, NAME_searchIgnoreCase)

            dirmode = notNil(dir)
            dirmode || (dir = instance(NAME_))

            if (t = getCompleteNameChain(files, file, DEFAULT, ignore_case)) !== nothing
                unique = getSizeChain(t.first) == ONE

                path = answerObject(GD.ClassString, CtoName("%s%s"), dir, t.second)
                unique && dirmode && sendPCE(ti, NAME_indicateDirectory, path)
                if equalCharArray(path, ti.value_text.string, ignore_case)
                    if unique
                        errorPce(path, NAME_soleCompletion)
                    else
                        sendPCE(
                            ti, NAME_selectCompletion,
                            t.first,
                            dirmode ? dir : DEFAULT,
                            file
                        )
                    end
                else
                    displayedValueTextItem(ti, path)
                end
                doneObject(path)
                doneObject(t)
            else
                errorPce(file, NAME_completeNoMatch)
            end
        elseif isInteger(id)
            sendPCE(ti, NAME_insertSelf, ONE, id)
        end
    end

    return SUCCEED
end

# PORT: textitem.c completeOrNextTextItem
@pce function completeOrNextTextItem(ti::TextItem, id::EventId)::status
    if ti.style == NAME_comboBox
        return sendPCE(ti, NAME_complete, id)
    else
        return sendPCE(ti, NAME_next)
    end
end

# PORT: textitem.c getSplitCompletionTextItem
@pce function getSplitCompletionTextItem(ti::TextItem, base::CharArray)::CharArray
    return base
end

# PORT: textitem.c getCompletionsTextItem
@pce function getCompletionsTextItem(ti::TextItem, base::PceAny)::Union{Nothing, Chain}
    isNil(ti.value_set) && return nothing
    isDefault(ti.value_set) && return getValueSetType(ti.type, NIL)
    instanceOfObject(ti.value_set, GD.ClassChain) && return ti.value_set
    if isFunction(ti.value_set) &&
        (rval = getForwardReceiverFunction(ti.value_set, ti, base)) !== nothing
        return rval
    end

    return nothing
end

# PORT: textitem.c indicateDirectoryTextItem
@pce function indicateDirectoryTextItem(ti::TextItem, dir::StringObj)::status
    return SUCCEED
end

# ── COMBO-BOX HANDLING ────────────────────────────────────────────────────────────────

# PORT: textitem.c getHasCompletionsTextItem
@pce function getHasCompletionsTextItem(ti::TextItem)::BoolObj
    isNil(ti.value_set) && return OFF
    if isDefault(ti.value_set)
        if (vset = getValueSetType(ti.type, NIL)) !== nothing
            rval = ON

            vset.size == ONE && getHeadChain(vset) == DEFAULT && (rval = OFF)

            doneObject(vset)

            return rval
        end
        return OFF
    end

    return ON
end

# PORT: textitem.c styleTextItem
@pce function styleTextItem(ti::TextItem, style::Name)::status
    if isDefault(style)
        if getPCE(ti, NAME_hasCompletions) == ON
            style = NAME_comboBox
        else
            style = NAME_normal
        end
    end

    return assignGraphical(ti, NAME_style, style)
end

# PORT: textitem.c typeTextItem
@pce function typeTextItem(ti::TextItem, type::PceType)::status
    @assign ti type type
    sendPCE(ti, NAME_style, DEFAULT)
    return SUCCEED
end

# PORT: textitem.c valueSetTextItem
@pce function valueSetTextItem(ti::TextItem, set::PceAny)::status
    @assign ti value_set set
    sendPCE(ti, NAME_style, DEFAULT)
    return SUCCEED
end

# PORT: textitem.c combo_flags
@pce function combo_flags(ti::TextItem)::Int
    flags = 0

    if ti.style == NAME_comboBox
        flags |= TEXTFIELD_COMBO

        completerShownDialogItem(ti) && (flags |= TEXTFIELD_COMBO_DOWN)
    elseif ti.style == NAME_stepper
        flags |= TEXTFIELD_STEPPER
        if ti.status == NAME_increment
            flags |= TEXTFIELD_INCREMENT
        elseif ti.status == NAME_decrement
            flags |= TEXTFIELD_DECREMENT
        end
    end

    return flags
end

# PORT: textitem.c icon_area_width
"""
    icon_area_width(ti, img)

Width of an icon area at the right of the field: the clear image or the buttons of a combo box or stepper. These take the
same room, so their icons are equally far from the edge.
"""
@pce function icon_area_width(ti::TextItem, img::Union{Nothing, Image})::Int
    iw = img !== nothing && instanceOfObject(img, GD.ClassImage) ? valInt(img.size.w) : 22
    ex = unsafe_trunc(Int, valNum(getExFont(ti.value_text.font)))

    return iw + 1 * ex
end

# PORT: textitem.c text_item_combo_width
"""
    text_item_combo_width(ti)

The completer is shared with class menu (a ->kind: cycle menu opens it as its combo box), so its client is a dialog_item
that need not be a text_item and need not have a <->style at all.
"""
@pce function text_item_combo_width(ti::TextItem)::Int
    instanceOfObject(ti, GD.ClassTextItem) || return 0

    if ti.style == NAME_comboBox || ti.style == NAME_stepper
        return icon_area_width(ti, getClassVariableValueObject(ti, NAME_clearImage))
    end

    return 0
end

# PORT: textitem.c text_item_clear_width
"""
    text_item_clear_width(ti)

Width reserved at the right for the optional clear-field image. The space is reserved as soon as a <-clear_image is set (and
the style is `normal') so the field does not reflow when the icon appears; the icon itself is only painted/clickable while the
field is non-empty.

A field the user cannot type in cannot be cleared either, so one that is not <-editable reserves nothing and shows nothing: the
whole width is for the text. `->editable' asks for a recompute, as this changes the width the field asks its dialog for.
"""
@pce function text_item_clear_width(ti::TextItem)::Int
    if notNil(ti.clear_image) && ti.style == NAME_normal && ti.editable == ON
        return icon_area_width(ti, ti.clear_image)
    end

    return 0
end

# PORT: textitem.c text_item_icon_width
"""
    text_item_icon_width(ti)

Width of the area right of the field that shows <-icon. Clicking it runs <-icon_message, e.g., to browse for a file.
"""
@pce function text_item_icon_width(ti::TextItem)::Int
    instanceOfObject(ti.icon, GD.ClassImage) && return icon_area_width(ti, ti.icon)

    return 0
end

# PORT: textitem.c iconTextItem
@pce function iconTextItem(ti::TextItem, image::Image)::status
    if ti.icon != image
        @assign ti icon image
        requestComputeGraphical(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c clear_icon_shown
@pce function clear_icon_shown(ti::TextItem)::Bool
    return text_item_clear_width(ti) > 0 && getSizeCharArray(ti.value_text.string) != ZERO
end

# PORT: textitem.c clearImageTextItem
@pce function clearImageTextItem(ti::TextItem, image::PceAny)::status
    if isDefault(image)
        image = getClassVariableValueObject(ti, NAME_clearImage)
        if image === nothing || !instanceOfObject(image, GD.ClassImage)
            image = NIL
        end
    end

    if ti.clear_image != image
        @assign ti clear_image image
        requestComputeGraphical(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c showComboBoxTextItem
@pce function showComboBoxTextItem(ti::TextItem, val::BoolObj)::status
    if val == OFF
        return quitCompleterDialogItem(ti)
    else
        dir, file, files = ntuple(_ -> Ref{PceAny}(nothing), 3)

        if completions(ti, ti.value_text.string, ON, dir, file, files) &&
            !emptyChain(files[]) &&
            sendPCE(
                ti, NAME_selectCompletion,
                files[], dir[], ti.value_text.string, ZERO
            )
            S_textitem.combo_fresh_search = true
            return SUCCEED
        end

        return FAIL
    end
end

# ── EVENT HANDLING ────────────────────────────────────────────────────────────────────

# PORT: textitem.c getIncDecTextItem
@pce function getIncDecTextItem(ti::TextItem, ev::EventObj)::Union{Nothing, Name}
    if ti.style == NAME_stepper
        X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
        r = valInt(ti.area.w) - text_item_icon_width(ti)

        get_xy_event(ev, ti, OFF, X, Y)
        x = valInt(X[])
        y = valInt(Y[])

        if x >= r - text_item_combo_width(ti) && x < r &&
            y >= 0 && y <= valInt(ti.area.h)
            if y < div(valInt(ti.area.h), 2)
                return NAME_increment
            else
                return NAME_decrement
            end
        end
    end

    return nothing
end

# PORT: textitem.c attachTimerTextItem
@pce function attachTimerTextItem(ti::TextItem)::status
    delay = getClassVariableValueObject(ti, NAME_repeatDelay)

    if delay !== nothing
        t = newObject(
            GD.ClassTimer, delay, newObject(GD.ClassMessage, ti, NAME_repeat)
        )
        attributeObject(ti, NAME_Timer, t)
        startTimer(t, NAME_once, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c detachTimerTextItem
@pce function detachTimerTextItem(ti::TextItem)::status
    if (t = getAttributeObject(ti, NAME_Timer)) !== nothing
        freeObject(t)
        deleteAttributeObject(ti, NAME_Timer)
    end

    return SUCCEED
end

# PORT: textitem.c repeatTextItem
@pce function repeatTextItem(ti::TextItem)::status
    i = getClassVariableValueObject(ti, NAME_repeatInterval)

    if ti.status == NAME_increment ||
        ti.status == NAME_decrement
        sendPCE(ti, ti.status)
    end

    if (t = getAttributeObject(ti, NAME_Timer)) !== nothing
        intervalTimer(t, i)
        statusTimer(t, NAME_once)
    end

    return SUCCEED
end

# PORT: textitem.c getPointedTextItem
@pce function getPointedTextItem(ti::TextItem, pos::Union{Nothing, Point})::PceInt
    pos === nothing && return nothing  # event not on my window

    return get_pointed_text(
        ti.value_text,
        valInt(pos.x) - valInt(ti.value_text.area.x),
        valInt(pos.y), true
    )
end

# PORT: textitem.c eventTextItem
@pce function eventTextItem(ti::TextItem, ev::EventObj)::status
    if ti.editable == ON &&
        isAEvent(ev, NAME_msLeft) &&
        (incdec = getIncDecTextItem(ti, ev)) !== nothing
        if isUpEvent(ev)
            sendPCE(ti, incdec)
            detachTimerTextItem(ti)
            statusTextItem(ti, NAME_active)
        else
            if isDownEvent(ev)
                sendPCE(ti, NAME_keyboardFocus, ON)
                attachTimerTextItem(ti)
            end

            statusTextItem(ti, incdec)
        end

        return SUCCEED
    end

    if completerShownDialogItem(ti)
        c = CompletionBrowser()
        lb = c.list_browser

        if isAEvent(ev, NAME_keyboard)
            kb = ti.editable == ON ? KeyBindingTextItem() : KeyBindingTextItemView()
            f = getFunctionKeyBinding(kb, ev)

            if f != NAME_complete && f != NAME_keyboardQuit
                if S_textitem.combo_fresh_search &&       # the combo box starts at the
                    getFunctionKeyBinding(lb.key_binding, ev) == NAME_insertSelf
                    sendPCE(lb, NAME_cancelSearch)        # current value: typing starts
                    S_textitem.combo_fresh_search = false # a new search
                end
                postEvent(ev, lb, DEFAULT)

                f = getFunctionKeyBinding(lb.key_binding, ev)
                if f == NAME_backwardDeleteChar
                    autohide = getAttributeObject(lb.device, NAME_autoHide)

                    if autohide != ZERO
                        ss = lb.search_string
                        if isNil(ss) || valInt(autohide) > valInt(getSizeCharArray(ss))
                            quitCompleterDialogItem(ti)
                        end
                    end
                end

                return SUCCEED
            end

            return sendPCE(ti, NAME_typed, ev)
        end

        forwardCompletionEvent(ev) && return SUCCEED

        if isAEvent(ev, NAME_msLeftDown) && !insideEvent(ev, lb)
            return quitCompleterDialogItem(ti)
        end

        return SUCCEED
    end

    eventGraphical(ti, ev) && return SUCCEED              # recognisers

    if ti.status != NAME_inactive
        if isAEvent(ev, NAME_keyboard)
            return sendPCE(ti, NAME_typed, ev)
        else
            if ti.editable == ON && isAEvent(ev, NAME_msMiddleUp)
                return sendPCE(ti, NAME_paste, NAME_primary)
            end
        end
    end

    eventDialogItem(ti, ev) && return SUCCEED             # TBD: does recognisers again

    ti.active == OFF && return FAIL

    if isAEvent(ev, NAME_msLeftDown)
        # upstream: if ( 1 /* WantsKeyboardFocusTextItem(ti) */ ) ... else return alertGraphical(ti)
        X, Y = Ref{PceInt}(nothing), Ref{PceInt}(nothing)
        wasactive = ti.status == NAME_active
        icw = text_item_icon_width(ti)
        r = valInt(ti.area.w) - icw    # right of the field

        if icw > 0
            if get_xy_event(ev, ti, ON, X, Y) && begin
                x, y = valInt(X[]), valInt(Y[])
                y >= 0 && y <= valInt(ti.area.h) && x <= valInt(ti.area.w) && x > r
            end
                notNil(ti.icon_message) && forwardReceiverCode(ti.icon_message, ti, ti)
                return SUCCEED
            end
        end

        sendPCE(ti, NAME_keyboardFocus, ON)

        if (cbw = text_item_combo_width(ti)) > 0 && ti.editable == ON
            if get_xy_event(ev, ti, ON, X, Y) && begin
                x, y = valInt(X[]), valInt(Y[])
                y >= 0 && y <= valInt(ti.area.h) && x <= r && x >= r - cbw
            end
                val = completerShownDialogItem(ti) ? OFF : ON

                sendPCE(ti, NAME_showComboBox, val)
                return SUCCEED
            end
        end

        if clear_icon_shown(ti)
            clrw = text_item_clear_width(ti)

            if get_xy_event(ev, ti, ON, X, Y) && begin
                x, y = valInt(X[]), valInt(Y[])
                y >= 0 && y <= valInt(ti.area.h) && x <= r && x >= r - clrw
            end
                sendPCE(ti, NAME_clear)
                return SUCCEED
            end
        end

        if getMulticlickEvent(ev) == NAME_double
            sendPCE(ti, NAME_selectAll)
            return SUCCEED
        else
            origin = getPointedTextItem(ti, getPositionEvent(ev, ti))
            S_textitem.origin = origin
            if origin !== nothing && wasactive
                sendPCE(ti.value_text, NAME_selection, NIL)
                sendPCE(ti, NAME_caret, origin)

                return SUCCEED
            end
        end
    elseif isAEvent(ev, NAME_msLeftDrag)
        here = getPointedTextItem(ti, getPositionEvent(ev, ti))

        if here !== nothing
            sendPCE(ti.value_text, NAME_selection, S_textitem.origin, here)
            sendPCE(ti, NAME_caret, here)
        end
    elseif isAEvent(ev, NAME_msLeftUp)
        if notNil(ti.selection) && getClassVariableValueObject(ti, NAME_autoCopy) == ON
            sendPCE(ti, NAME_copy)
        end
    elseif isAEvent(ev, NAME_focus)
        if isAEvent(ev, NAME_obtainKeyboardFocus)
            sendPCE(ti, NAME_status, NAME_active)
            if ti.editable == ON
                ws_enable_text_input(ti, ON)
            else                       # no caret to say so
                sendPCE(ti, NAME_activate, ON)
            end
        elseif isAEvent(ev, NAME_releaseKeyboardFocus)
            sendPCE(ti, NAME_status, NAME_inactive)
            if ti.editable == ON
                ws_enable_text_input(ti, OFF)
            else
                sendPCE(ti, NAME_activate, OFF)
            end
        end

        return updateShowCaretTextItem(ti)
    end

    return FAIL
end

# PORT: textitem.c keyboardQuitTextItem
@pce function keyboardQuitTextItem(ti::TextItem)::status
    quitCompleterDialogItem(ti)
    sendPCE(ti, NAME_alert)

    return SUCCEED
end

# PORT: textitem.c executeTextItem
@pce function executeTextItem(ti::TextItem)::status
    av = PceAny[ON]

    return qadSendv(ti, NAME_apply, 1, av)
end

# PORT: textitem.c keyTextItem
@pce function keyTextItem(ti::TextItem, key::Name)::status
    if ti.accelerator == key && WantsKeyboardFocusTextItem(ti)
        return sendPCE(ti, NAME_keyboardFocus, ON)
    end

    return FAIL
end

# PORT: textitem.c stepTextItem
"""
    stepTextItem(ti, id)

As a spin box on Windows, Gnome and MacOS, Up and Down step the value of an item that can be stepped (int_item, float_item),
and Page-Up and Page-Down take ten steps. An item that cannot fails ->increment and ->decrement, so it handles these keys as
usual.
"""
@pce function stepTextItem(ti::TextItem, id::EventId)::status
    key::PceAny = id
    times = ONE

    if instanceOfObject(id, GD.ClassEvent)
        ev = EventObj(id)

        valInt(ev.buttons) &
        (BUTTON_control | BUTTON_meta | BUTTON_gui | BUTTON_shift) != 0 && return FAIL
        key = ev.id
    end

    if key == NAME_cursorUp || key == NAME_pageUp
        dir = NAME_increment
    elseif key == NAME_cursorDown || key == NAME_pageDown
        dir = NAME_decrement
    else
        return FAIL
    end
    (key == NAME_pageUp || key == NAME_pageDown) && (times = toInt(10))

    return ti.editable == ON && sendPCE(ti, dir, times)
end

# PORT: textitem.c typedTextItem
@pce function typedTextItem(ti::TextItem, id::EventId)::status
    stepTextItem(ti, id) && return SUCCEED

    return typedKeyBinding(
        ti.editable == ON ? KeyBindingTextItem() : KeyBindingTextItemView(), id, ti
    )
end

# PORT: textitem.c nextTextItem
@pce function nextTextItem(ti::TextItem)::status
    return sendPCE(ti.device, NAME_advance, ti)
end

# PORT: textitem.c previousTextItem
@pce function previousTextItem(ti::TextItem)::status
    return sendPCE(ti.device, NAME_advance, ti, DEFAULT, NAME_backwards)
end

# PORT: textitem.c enterTextItem
@pce function enterTextItem(ti::TextItem, id::EventId)::status
    dev = ti.device

    if isDefault(id)
        ev = getValueVar(GD.EVENT)

        id = instanceOfObject(ev, GD.ClassEvent) ? getIdEvent(ev) : toInt(Int('\r'))
    end

    if !(
        notNil(dev) &&
        !instanceOfObject(dev, GD.ClassEditor) &&     # HACK
        sendPCE(dev, NAME_typed, id, ON)
    ) && !isFreedObj(ti)
        modified = getModifiedTextItem(ti) == ON
        av = PceAny[OFF]

        if qadSendv(ti, NAME_apply, 1, av) && !isFreedObj(ti)
            if ti.advance == NAME_clear
                modified && selectionTextItem(ti, NAME_)
            elseif ti.advance == NAME_next
                nextTextItem(ti)
            end
        end
    end

    return SUCCEED
end

# PORT: textitem.c getModifiedTextItem
@pce function getModifiedTextItem(ti::TextItem)::BoolObj
    return equalCharArray(ti.print_name, ti.value_text.string, OFF) ? OFF : ON
end

# PORT: textitem.c modifiedTextItem
@pce function modifiedTextItem(ti::TextItem, val::BoolObj)::status
    if val == OFF
        getSelectionTextItem(ti)
    else
        deleteString(ti.print_name, ZERO, DEFAULT)        # is ->clear
    end

    return SUCCEED
end

# ── SELECTION, ETC. ───────────────────────────────────────────────────────────────────

# PORT: textitem.c defaultTextItem
@pce function defaultTextItem(ti::TextItem, def::PceAny)::status
    if ti.default_value != def
        @assign ti default_value def

        return restoreTextItem(ti)
    end

    return SUCCEED
end

# PORT: textitem.c getDefaultTextItem
@pce function getDefaultTextItem(ti::TextItem)::PceAny
    return checkType(ti.default_value, GD.TypeAny, ti)
end

# PORT: textitem.c restoreTextItem
@pce function restoreTextItem(ti::TextItem)::status
    val = getDefaultTextItem(ti)
    val === nothing && return FAIL
    return sendPCE(ti, NAME_selection, val)
end

# PORT: textitem.c applyTextItem
@pce function applyTextItem(ti::TextItem, always::BoolObj)::status
    if instanceOfObject(ti.message, GD.ClassCode) &&
        (always == ON || getModifiedTextItem(ti) == ON) &&
        (val = getv(ti, NAME_selection, 0, PceAny[])) !== nothing
        return forwardReceiverCode(ti.message, ti, val)
    end

    return FAIL
end

# PORT: textitem.c getSelectionTypeTextItem
@pce function getSelectionTypeTextItem(ti::TextItem)::Union{Nothing, PceType}
    val = ti.selection

    isObject(val) && return nameToType(getClassNameObject(val))
    isInteger(val) && return GD.TypeInt
    isBoolean(val) && return GD.TypeBool

    return GD.TypeAny
end

# PORT: textitem.c getPrintNameOfValueTextItem
@pce function getPrintNameOfValueTextItem(
    ti::TextItem, val::PceAny
)::Union{Nothing, CharArray}
    if isObject(val) && (rval = getv(val, NAME_printName, 0, PceAny[])) !== nothing
        return rval
    end
    (rval = checkType(val, GD.TypeCharArray, NIL)) !== nothing && return rval

    return CtoCharArray(pp(val))
end

# PORT: textitem.c getSelectionTextItem
@pce function getSelectionTextItem(ti::TextItem)::PceAny
    enterCompleterTextItem(ti)

    if getModifiedTextItem(ti) == ON ||
        !sendPCE(ti.type, NAME_validate, ti.selection)
        ok = 0

        if (value = getPCE(ti.type, NAME_check, ti.value_text.string)) !== nothing
            valueString(ti.print_name, ti.value_text.string)
            @assign ti selection value
            ok += 1
        elseif (set = getCompletionsTextItem(ti, ti.value_text.string)) !== nothing
            cell::Cell = set.head

            @for_cell cell set begin
                pn = getv(ti, NAME_printNameOfValue, 1, PceAny[cell.value])
                if pn !== nothing && equalCharArray(ti.value_text.string, pn, OFF)
                    value = cell.value

                    if instanceOfObject(value, GD.ClassDictItem)
                        value = DictItem(value).key       # see appendCompletion()
                    end
                    valueString(ti.print_name, ti.value_text.string)
                    @assign ti selection value
                    ok += 1
                    break
                end
            end
        end

        if ok == 0 &&                  # better '' ---> @default??
            includesType(ti.type, GD.TypeDefault) &&
            ti.value_text.string.data.s_size == 0
            @assign ti selection DEFAULT
            ok += 1
        end

        if ok == 0
            errorPce(ti, NAME_cannotConvertText, ti.value_text.string, ti.type)
            return nothing
        end
    end

    return ti.selection
end

# PORT: textitem.c clearTextItem
@pce function clearTextItem(ti::TextItem)::status
    modified = getSizeCharArray(ti.value_text.string) != ZERO

    stringText(ti.value_text, NAME_)
    # valueString(ti->print_name, (CharArray) NAME_); must indicate as modified!
    if modified && hasSendMethodObject(ti.device, NAME_modifiedItem)
        sendPCE(ti.device, NAME_modifiedItem, ti, ON)
    end

    quitCompleterDialogItem(ti)
    return requestComputeGraphical(ti, DEFAULT)
end

# PORT: textitem.c selectionTextItem
@pce function selectionTextItem(ti::TextItem, selection::PceAny)::status
    if ti.selection != selection
        sel = getv(ti.type, NAME_check, 1, PceAny[selection])
        sel === nothing && return FAIL

        if ti.selection != sel
            pn = getv(ti, NAME_printNameOfValue, 1, PceAny[sel])
            pn === nothing && return FAIL
            @assign ti selection sel
            valueString(ti.print_name, pn)
            doneObject(pn)
        end
    end

    return resetTextItem(ti)
end

# PORT: textitem.c placeholderTextItem
@pce function placeholderTextItem(ti::TextItem, placeholder::CharArray)::status
    if ti.placeholder != placeholder
        @assign ti placeholder placeholder
        requestComputeGraphical(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c resetTextItem
@pce function resetTextItem(ti::TextItem)::status
    quitCompleterDialogItem(ti)

    if !equalCharArray(ti.value_text.string, ti.print_name, OFF)
        stringText(ti.value_text, ti.print_name)
        requestComputeGraphical(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c displayedValueTextItem
@pce function displayedValueTextItem(ti::TextItem, txt::CharArray)::status
    if !equalCharArray(ti.value_text.string, txt, OFF)
        oldm = getModifiedTextItem(ti)
        @TRY stringText(ti.value_text, txt)
        newm = getModifiedTextItem(ti)
        requestComputeGraphical(ti, DEFAULT)
        if oldm != newm && hasSendMethodObject(ti.device, NAME_modifiedItem)
            sendPCE(ti.device, NAME_modifiedItem, ti, newm)
        end
    end

    return SUCCEED
end

# PORT: textitem.c getDisplayedValueTextItem
@pce function getDisplayedValueTextItem(ti::TextItem)::CharArray
    return ti.value_text.string
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: textitem.c editableTextItem
@pce function editableTextItem(ti::TextItem, val::BoolObj)::status
    if ti.editable != val
        @assign ti editable val
        val == OFF && notNil(ti.device) && sendPCE(ti.device, NAME_advance, ti)
        requestComputeGraphical(ti, DEFAULT)              # the clear icon comes and goes
        updateShowCaretTextItem(ti)    # and so does the caret
        changedDialogItem(ti)
    end

    return SUCCEED
end

# PORT: textitem.c lengthTextItem
@pce function lengthTextItem(ti::TextItem, w::PceInt)::status
    @assign ti hor_stretch ZERO

    if ti.length != w
        @assign ti length w
        valueWidthTextItem(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c showLabelTextItem
@pce function showLabelTextItem(ti::TextItem, val::BoolObj)::status
    if ti.show_label != val
        @assign ti show_label val
        requestComputeGraphical(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c valueFontTextItem
@pce function valueFontTextItem(ti::TextItem, font::FontObj)::status
    if ti.value_font != font
        @assign ti value_font font
        requestComputeGraphical(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c getLabelWidthTextItem
@pce function getLabelWidthTextItem(ti::TextItem)::PceInt
    lw, lh = Ref(0), Ref(0)

    obtainClassVariablesObject(ti)
    compute_label_text_item(ti, lw, lh)
    return toInt(lw[])
end

# PORT: textitem.c labelWidthTextItem
@pce function labelWidthTextItem(ti::TextItem, w::PceInt)::status
    if ti.show_label == ON && ti.label_width != w
        @assign ti label_width w
        requestComputeGraphical(ti, DEFAULT)
    end

    return SUCCEED
end

# PORT: textitem.c valueWidthTextItem
@pce function valueWidthTextItem(ti::TextItem, val::PceInt)::status
    @assign ti value_width val

    if notDefault(val) && instanceOfObject(ti.value_font, GD.ClassFont)
        ex = getAvgCharWidthFont(ti.value_font)
        chars = div(
            valInt(val) - text_item_combo_width(ti) - text_item_icon_width(ti), valInt(ex)
        )

        chars < 2 && (chars = 2)

        @assign ti length toInt(chars)
    end
    requestComputeGraphical(ti, DEFAULT)

    return SUCCEED
end

# PORT: textitem.c geometryTextItem
@pce function geometryTextItem(
    ti::TextItem, x::PceInt, y::PceInt, w::PceInt, h::PceInt
)::status
    if notDefault(w)
        lw, lh = Ref(0), Ref(0)

        compute_label_text_item(ti, lw, lh)
        vw = valInt(w) - lw[]
        vw < 15 && (vw = 15)
        valueWidthTextItem(ti, toInt(vw))
    end

    return geometryGraphical(ti, x, y, DEFAULT, DEFAULT)
end

# ── DELEGATE TO TEXT ──────────────────────────────────────────────────────────────────

# PORT: textitem.c catchAllTextItem
@pce function catchAllTextItem(
    ti::TextItem, sel::Name, argc::Int, argv::AbstractVector{PceAny}
)::status
    if qadSendv(ti.value_text, NAME_hasSendMethod, 1, PceAny[sel])
        old = getModifiedTextItem(ti)
        rval = vm_send(ti.value_text, sel, nothing, argc, argv)

        if rval
            requestComputeGraphical(ti, DEFAULT)
            if (new_ = getModifiedTextItem(ti)) != old &&
                hasSendMethodObject(ti.device, NAME_modifiedItem)
                sendPCE(ti.device, NAME_modifiedItem, ti, new_)
            end
        end

        return rval
    end

    return errorPce(ti, NAME_noBehaviour, CtoName("->"), sel)
end

# PORT: textitem.c getCatchAllTextItem
@pce function getCatchAllTextItem(
    t::TextItem, sel::Name, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    if qadSendv(t.value_text, NAME_hasGetMethod, 1, PceAny[sel])
        pce = GD.PCE
        @assign pce last_error NIL

        return vm_get(t.value_text, sel, nothing, argc, argv)
    end

    errorPce(t, NAME_noBehaviour, CtoName("<-"), sel)
    return nothing
end

# PORT: textitem.c hasSendMethodTextItem
@pce function hasSendMethodTextItem(t::TextItem, sel::Name)::status
    if hasSendMethodObject(t, sel) ||
        hasSendMethodObject(t.value_text, sel)
        return SUCCEED
    end

    return FAIL
end

# PORT: textitem.c hasGetMethodTextItem
@pce function hasGetMethodTextItem(t::TextItem, sel::Name)::status
    if hasGetMethodObject(t, sel) ||
        hasGetMethodObject(t.value_text, sel)
        return SUCCEED
    end

    return FAIL
end

# PORT: textitem.c getSendMethodTextItem
@pce function getSendMethodTextItem(ti::TextItem, sel::Name)::Union{Nothing, PceTuple}
    (t = getSendMethodObject(ti, sel)) !== nothing && return t

    return getSendMethodObject(ti.value_text, sel)
end

# PORT: textitem.c getGetMethodTextItem
@pce function getGetMethodTextItem(ti::TextItem, sel::Name)::Union{Nothing, PceTuple}
    (t = getGetMethodObject(ti, sel)) !== nothing && return t

    return getGetMethodObject(ti.value_text, sel)
end

# ── MISCELLANEOUS ─────────────────────────────────────────────────────────────────────

# PORT: textitem.c WantsKeyboardFocusTextItem
@pce function WantsKeyboardFocusTextItem(ti::TextItem)::status
    if ti.displayed == ON &&
        ti.active == ON &&
        ti.editable == ON &&
        notNil(ti.device)
        return SUCCEED
    end

    return FAIL
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: textitem.c T_initialise as T_initialise_textitem
const T_initialise_textitem = [
    "name=[name]", "default=[any|function]", "message=[code]*"
]
# PORT: textitem.c T_selectCompletion as T_selectCompletion_textitem
const T_selectCompletion_textitem = [
    "value_set=chain", "prefix=[char_array]*", "search=[char_array]*", "auto_hide=[0..]"
]
# PORT: textitem.c T_geometry as T_geometry_textitem
const T_geometry_textitem = ["x=[int]", "y=[int]", "width=[int]", "height=[int]"]
# PORT: textitem.c T_selectedCompletion as T_selectedCompletion_textitem
const T_selectedCompletion_textitem = ["item=char_array", "apply=[bool]"]
# PORT: textitem.c T_catchAll as T_catchAll_textitem
const T_catchAll_textitem = ["selector=name", "argument=unchecked ..."]

# Instance Variables

# PORT: textitem.c var_textItem
const var_textItem = vardecl[
    SV(
        NAME_status, "{inactive,active,preview,execute,increment,decrement}",
        IV_GET | IV_STORE | IV_REDEFINE, statusTextItem,
        NAME_event, "Status for event-processing"
    ),
    SV(
        NAME_selection, "any", IV_NONE | IV_STORE, selectionTextItem,
        NAME_selection, "Current value"
    ),
    IV(NAME_default, "any|function", IV_NONE, NAME_apply, "The default value"),
    SV(
        NAME_placeholder, "char_array*", IV_GET | IV_STORE, placeholderTextItem,
        NAME_appearance, "Indicate intended usage"
    ),
    IV(
        NAME_printName, "char_array", IV_NONE,
        NAME_textual, "Text-representation of <->selection"
    ),
    SV(
        NAME_type, "type", IV_BOTH | IV_STORE, typeTextItem,
        NAME_type, "Value-type of the selection"
    ),
    SV(
        NAME_valueSet, "[chain|function]*", IV_GET | IV_STORE, valueSetTextItem,
        NAME_complete, "Set of possible values"
    ),
    IV(
        NAME_advance, "{next,clear,none}", IV_BOTH,
        NAME_action, "If `next', proceed to next in window"
    ),
    SV(
        NAME_length, "int", IV_GET | IV_STORE, lengthTextItem,
        NAME_area, "Length of entry field in characters"
    ),
    SV(
        NAME_valueFont, "font", IV_GET | IV_STORE, valueFontTextItem,
        NAME_appearance, "Font for entry field"
    ),
    SV(
        NAME_showLabel, "bool", IV_GET | IV_STORE, showLabelTextItem,
        NAME_appearance, "Whether label is visible"
    ),
    IV(
        NAME_valueText, "text", IV_GET,
        NAME_visualisation, "Graphical text object for selection"
    ),
    SV(
        NAME_editable, "bool", IV_GET | IV_STORE, editableTextItem,
        NAME_event, "TextItem may be edited"
    ),
    IV(
        NAME_valueWidth, "[int]", IV_NONE,
        NAME_layout, "Width of the value-part in pixels"
    ),
    IV(NAME_horStretch, "0..100", IV_BOTH, NAME_layout, "Horizontal stretchability"),
    IV(
        NAME_style, "{normal,combo_box,stepper}", IV_GET,
        NAME_appearance, "Show plain/combo-box/stepper"
    ),
    SV(
        NAME_clearImage, "[image]*", IV_GET | IV_STORE, clearImageTextItem,
        NAME_appearance, "Image at the right that clears the field when clicked"
    ),
    SV(
        NAME_icon, "image*", IV_GET | IV_STORE, iconTextItem,
        NAME_appearance, "Image right of the field that runs <-icon_message"
    ),
    IV(
        NAME_iconMessage, "code*", IV_BOTH,
        NAME_action, "Executed with the item when <-icon is clicked"
    )
]

# Send Methods

# PORT: textitem.c send_textItem
const send_textItem = senddecl[
    SM(NAME_unlink, 0, nothing, unlinkTextItem, DEFAULT, "Detach repeat timer"),
    SM(NAME_compute, 0, nothing, computeTextItem, DEFAULT, "Compute desired size"),
    SM(
        NAME_geometry, 4, T_geometry_textitem, geometryTextItem, DEFAULT, "Resize the image"
    ),
    SM(
        NAME_initialise, 3, T_initialise_textitem, initialiseTextItem,
        DEFAULT, "Create from label, selection and message"
    ),
    SM(
        NAME_activate, 1, "bool", activateTextItem,
        NAME_event, "Set active status of caret"
    ),
    SM(
        NAME_selectAll, 0, nothing, selectAllTextItem,
        NAME_selection, "Select all text (double-click)"
    ),
    SM(
        NAME_quitCompleter, 0, nothing, quitCompleterDialogItem,
        NAME_abort, "Remove completer"
    ),
    SM(NAME_reset, 0, nothing, quitCompleterDialogItem, NAME_abort, "Remove completer"),
    SM(
        NAME_enter, 1, "[event_id]", enterTextItem,
        NAME_action, "Default handling for RETURN"
    ),
    SM(
        NAME_execute, 0, nothing, executeTextItem, NAME_action, "Execute related message"
    ),
    SM(
        NAME_apply, 1, "[bool]", applyTextItem,
        NAME_apply, "->execute if <-modified or @on"
    ),
    SM(
        NAME_default, 1, "any|function", defaultTextItem,
        NAME_apply, "Set variable -default and ->selection"
    ),
    SM(NAME_modified, 1, "bool", modifiedTextItem, NAME_apply, "Reset modified flag"),
    SM(
        NAME_restore, 0, nothing, restoreTextItem,
        NAME_apply, "Set ->selection to <-default"
    ),
    SM(
        NAME_valueWidth, 1, "int", valueWidthTextItem,
        NAME_area, "Set width of value-part in pixels"
    ),
    SM(
        NAME_width, 1, "characters=int", lengthTextItem,
        NAME_area, "Equivalent to ->length"
    ),
    SM(
        NAME_next, 0, nothing, nextTextItem,
        NAME_caret, "Advance to next item in same <-device"
    ),
    SM(
        NAME_previous, 0, nothing, previousTextItem,
        NAME_caret, "Move back to previous item in same <-device"
    ),
    SM(
        NAME_style, 1, "[{normal,combo_box,stepper}]", styleTextItem,
        DEFAULT, "Set style or termine default style"
    ),
    SM(
        NAME_complete, 1, "[event_id]", completeTextItem,
        NAME_complete, "Complete current value"
    ),
    SM(
        NAME_completeOrNext, 1, "[event_id]", completeOrNextTextItem,
        NAME_complete, "->complete or advance to next item"
    ),
    SM(
        NAME_indicateDirectory, 1, "text=string", indicateDirectoryTextItem,
        NAME_complete, "Indicate current value is a `directory'"
    ),
    SM(
        NAME_keyboardQuit, 0, nothing, keyboardQuitTextItem,
        NAME_complete, "Remove completer and ->alert"
    ),
    SM(
        NAME_selectCompletion, 4, T_selectCompletion_textitem, selectCompletionTextItem,
        NAME_complete, "Select candidate expansion using browser"
    ),
    SM(
        NAME_selectedCompletion, 2, T_selectedCompletion_textitem,
        selectedCompletionTextItem,
        NAME_complete, "Handle selection from browser"
    ),
    SM(
        NAME_showComboBox, 1, "bool", showComboBoxTextItem,
        NAME_complete, "Show the combo-box browser"
    ),
    SM(
        NAME_WantsKeyboardFocus, 0, nothing, WantsKeyboardFocusTextItem,
        NAME_event, "Test if ready to accept input"
    ),
    SM(NAME_event, 1, "event", eventTextItem, NAME_event, "Process user event"),
    SM(
        NAME_typed, 1, "event|event_id", typedTextItem,
        NAME_event, "Process event with given id"
    ),
    SM(
        NAME_key, 1, "key=name", keyTextItem,
        NAME_accelerator, "Request keyboard if accelerator is typed"
    ),
    SM(NAME_repeat, 0, nothing, repeatTextItem, DEFAULT, "Repeat in/decrement"),
    SM(
        NAME_increment, 1, "times=[int]", failObject,
        NAME_selection, "(virtual) Increment the selection by steps"
    ),
    SM(
        NAME_decrement, 1, "times=[int]", failObject,
        NAME_selection, "(virtual) Decrement the selection by steps"
    ),
    SM(
        NAME_labelWidth, 1, "[int]", labelWidthTextItem,
        NAME_layout, "Width of label in pixels"
    ),
    SM(NAME_clear, 0, nothing, clearTextItem, NAME_selection, "Clear entry field"),
    SM(
        NAME_paste, 1, "which=[{primary,clipboard}]", pasteTextItem,
        NAME_selection, "Paste primary selection or clipboard"
    ),
    SM(
        NAME_displayedValue, 1, "char_array", displayedValueTextItem,
        NAME_textual, "Visible (typed) textual value"
    ),
    SM(
        NAME_catchAll, 2, T_catchAll_textitem, catchAllTextItem,
        NAME_delegate, "Delegate to <-value_text"
    ),
    SM(
        NAME_hasSendMethod, 1, "name", hasSendMethodTextItem,
        DEFAULT, "Test if text or <-value_text defines method"
    ),
    SM(
        NAME_hasGetMethod, 1, "name", hasGetMethodTextItem,
        DEFAULT, "Test if text or <-value_text defines method"
    )
]

# Get Methods

# PORT: textitem.c get_textItem
const get_textItem = getdecl[
    GM(
        NAME_reference, 0, "point", nothing, getReferenceTextItem,
        DEFAULT, "Baseline of label"
    ),
    GM(
        NAME_default, 0, "any", nothing, getDefaultTextItem,
        NAME_apply, "Current default value"
    ),
    GM(
        NAME_modified, 0, "bool", nothing, getModifiedTextItem,
        NAME_apply, "Test if item has been modified"
    ),
    GM(
        NAME_completions, 1, "chain", "char_array|tuple", getCompletionsTextItem,
        NAME_complete, "Chain of `files' for dir/file"
    ),
    GM(
        NAME_splitCompletion, 1, "char_array|tuple", "value=char_array",
        getSplitCompletionTextItem,
        NAME_complete, "Split value in `directory'- and `file' part"
    ),
    GM(
        NAME_hasCompletions, 0, "bool", nothing, getHasCompletionsTextItem,
        NAME_complete, "Return @on if item can generate completions"
    ),
    GM(
        NAME_labelWidth, 0, "int", nothing, getLabelWidthTextItem,
        NAME_layout, "Width required to display label"
    ),
    GM(
        NAME_selection, 0, "any", nothing, getSelectionTextItem,
        NAME_selection, "Current value of the selection"
    ),
    GM(
        NAME_pointed, 1, "index=int", "at=point", getPointedTextItem,
        NAME_event, "Convert position to character index"
    ),
    GM(
        NAME_displayedValue, 0, "char_array", nothing, getDisplayedValueTextItem,
        NAME_textual, "Visible (typed) textual value"
    ),
    GM(
        NAME_printNameOfValue, 1, "char_array", "any", getPrintNameOfValueTextItem,
        NAME_textual, "Determine printable representation"
    ),
    GM(
        NAME_catchAll, 2, "unchecked", T_catchAll_textitem, getCatchAllTextItem,
        NAME_delegate, "Delegate to <-value_text"
    ),
    GM(
        NAME_sendMethod, 1, "tuple", "name", getSendMethodTextItem,
        NAME_delegate, "Get send_method from self or <-value_text"
    ),
    GM(
        NAME_getMethod, 1, "tuple", "name", getGetMethodTextItem,
        NAME_delegate, "Get get_method from self or <-value_text"
    )
]

# Resources

# PORT: textitem.c rc_textItem
const rc_textItem = classvardecl[
    RC(NAME_border, "0..", "1.5mm", "Border around <-value_text"),
    RC(NAME_length, "int", "25", "Width of area for selection (chars)"),
    RC(NAME_pen, "0..", "1", "Thickness of line below selection"),
    RC(
        NAME_autoCopy, "bool", UXWINMAC("@on", "@off", "@off"),
        "Automatically copy selected text to the clipboard"
    ),
    RC(
        NAME_autoSelect, "bool", "@off",
        "Automatically select all text when ->activate'd"
    ),
    RC(NAME_searchIgnoreCase, "bool", "@on", "@on: ignore case for completion"),
    RC(NAME_repeatDelay, "num", "0.35", "Time to wait until start of repeat"),
    RC(NAME_repeatInterval, "num", "0.06", "Interval between repeats"),
    RC(NAME_look, RC_REFINE, UXWIN("xpce", "win"), nothing),
    RC(NAME_placeholderColour, "colour", "ui_placeholder", "Colour for the placeholder"),
    RC(NAME_elevation, RC_REFINE, UXWIN("0.25mm", "@_txt_height"), nothing),
    RC(NAME_textColour, "[colour]", "@default", "Colour to use for the text"),
    RC(
        NAME_comboBoxHeight, "1..", "6",
        "Maximum height of the combo-box shown for completions"
    ),
    RC(
        NAME_clearImage, "image*", "image('tool/clear-text.svg', 22, 22)",
        "Default image for ->clear_image(@default)"
    )
]

# Class Declaration

# PORT: textitem.c textItem_termnames
const textItem_termnames = [NAME_label, NAME_value, NAME_message]

# PORT: textitem.c textItem_decls
const textItem_decls = ClassDecl(
    var_textItem, send_textItem, get_textItem, rc_textItem, 3, textItem_termnames
)

# PORT: textitem.c makeClassTextItem
@pce function makeClassTextItem(class::Class)::status
    declareClass(class, textItem_decls)
    setRedrawFunctionClass(class, SendFunc(RedrawAreaTextItem))

    return SUCCEED
end
