# UPSTREAM: swipl-devel packages/xpce/src/evt/edittextgest.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: edittextgest.c initialiseEditTextGesture
@pce function initialiseEditTextGesture(
    g::EditTextGesture, button::Name, modifier::Modifier
)::status
    initialiseGesture(g, button, modifier)
    @assign g selection_origin ZERO
    @assign g activate OFF

    return SUCCEED
end

# PORT: edittextgest.c eventEditTextGesture
@pce function eventEditTextGesture(g::EditTextGesture, ev::EventObj)::status
    t = ev.receiver

    if getPCE(t, NAME_showCaret) == ON && isAEvent(ev, NAME_keyboard)
        return sendPCE(t, NAME_typed, ev)
    elseif isAEvent(ev, NAME_obtainKeyboardFocus)
        return sendPCE(t, NAME_showCaret, ON)
    elseif isAEvent(ev, NAME_releaseKeyboardFocus)
        return sendPCE(t, NAME_showCaret, OFF)
    end

    return eventGesture(g, ev)
end

# PORT: edittextgest.c initiateEditTextGesture
@pce function initiateEditTextGesture(g::EditTextGesture, ev::EventObj)::status
    t = ev.receiver
    origin = getPCE(t, NAME_pointed, getPositionEvent(ev, DEFAULT))

    getMulticlickEvent(ev) != NAME_single && return FAIL

    if origin !== nothing
        @assign g selection_origin origin
        sendPCE(t, NAME_caret, origin)
        sendPCE(t, NAME_selection, NIL)
        @assign g activate ON

        return SUCCEED
    end

    return FAIL
end

# PORT: edittextgest.c dragEditTextGesture
@pce function dragEditTextGesture(g::EditTextGesture, ev::EventObj)::status
    t = ev.receiver
    end_ = getPCE(t, NAME_pointed, getPositionEvent(ev, DEFAULT))

    if notNil(g.max_drag_distance)
        sw = ev.window

        if instanceOfObject(sw, GD.ClassWindow) &&
            valInt(getDistanceEvent(PceWindow(sw).focus_event, ev)) >
           valInt(g.max_drag_distance)
            @assign g activate OFF
        end
    end

    if end_ !== nothing
        sendPCE(t, NAME_selection, g.selection_origin, end_)
        sendPCE(t, NAME_caret, end_)

        return SUCCEED
    end

    return FAIL
end

# PORT: edittextgest.c terminateEditTextGesture
@pce function terminateEditTextGesture(g::EditTextGesture, ev::EventObj)::status
    t = ev.receiver

    if instanceOfObject(t, GD.ClassText) && notNil(TextObj(t).selection)
        sendPCE(t, NAME_copy)
    end

    if g.activate == ON
        sw = getWindowGraphical(t)
        sw !== nothing && sendPCE(sw, NAME_keyboardFocus, t)
    end

    return SUCCEED
end

# ── class declaration ─────────────────────────────────

# PORT: edittextgest.c T_initialise as T_initialise_edittextgest
const T_initialise_edittextgest = [
    "button=[button_name]", "modifier=[modifier]"
]

# PORT: edittextgest.c var_editTextGesture
const var_editTextGesture = vardecl[
    IV(NAME_selectionOrigin, "int", IV_BOTH, NAME_internal, "Where the selection started"),
    IV(NAME_maxDragDistance, "int*", IV_BOTH, NAME_cancel, "Click if dragged less"),
    IV(NAME_activate, "bool", IV_BOTH, NAME_internal, "@on: activate on ->terminate")
]

# PORT: edittextgest.c send_editTextGesture
const send_editTextGesture = senddecl[
    SM(
        NAME_event, 1, "event", eventEditTextGesture,
        DEFAULT, "Handle typing and selection management"
    ),
    SM(NAME_drag, 1, "event", dragEditTextGesture, DEFAULT, "Extend selection"),
    SM(
        NAME_initialise, 2, T_initialise_edittextgest, initialiseEditTextGesture,
        DEFAULT, "Create from button and modifier"
    ),
    SM(
        NAME_initiate, 1, "event", initiateEditTextGesture,
        DEFAULT, "Clear selection and set caret"
    ),
    SM(NAME_terminate, 1, "event", terminateEditTextGesture, DEFAULT, "Activate on click")
]

# PORT: edittextgest.c rc_editTextGesture
const rc_editTextGesture = classvardecl[
    RC(NAME_button, "button_name", "left", "Active on which button (middle)"),
    RC(NAME_cursor, "[cursor]", "@default", "Cursor while active"),
    RC(NAME_maxDragDistance, "int*", "5", "Cancel after dragging this far")
]

# PORT: edittextgest.c get_editTextGesture
const get_editTextGesture = nothing

# PORT: edittextgest.c editTextGesture_termnames
const editTextGesture_termnames = Name[NAME_button, NAME_modifier]

# PORT: edittextgest.c editTextGesture_decls
const editTextGesture_decls = ClassDecl(
    var_editTextGesture,
    send_editTextGesture,
    get_editTextGesture,
    rc_editTextGesture,
    2,
    editTextGesture_termnames
)

# PORT: edittextgest.c makeClassEditTextGesture
@pce function makeClassEditTextGesture(class::Class)::status
    return declareClass(class, editTextGesture_decls)
end
