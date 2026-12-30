# UPSTREAM: swipl-devel packages/xpce/src/evt/clickgesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: clickgesture.c initialiseClickGesture
@pce function initialiseClickGesture(
    g::ClickGesture, button::Name, modifier::Modifier, multi::Name, execute::Code,
    preview::Code,
    cancel::Code
)::status
    isDefault(execute) && (execute = Code(NIL))
    isDefault(preview) && (preview = Code(NIL))
    isDefault(cancel) && (cancel = Code(NIL))

    @TRY initialiseGesture(g, button, modifier)
    @assign g down_position newObject(GD.ClassPoint)
    @assign g multiclick multi
    @assign g execute_message execute
    @assign g preview_message preview
    @assign g cancel_message cancel

    return SUCCEED
end

# PORT: clickgesture.c verifyClickGesture
@pce function verifyClickGesture(g::ClickGesture, ev::EventObj)::status
    if isDefault(g.multiclick) || getMulticlickEvent(ev) == g.multiclick
        pt = getPositionEvent(ev, DEFAULT)

        if pt !== nothing
            copyPoint(g.down_position, pt)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: clickgesture.c initiateClickGesture
@pce function initiateClickGesture(g::ClickGesture, ev::EventObj)::status
    if notNil(g.preview_message)
        return forwardReceiverCode(g.preview_message, getMasterEvent(ev), ev)
    end

    return SUCCEED
end

# PORT: clickgesture.c dragClickGesture
@pce function dragClickGesture(g::ClickGesture, ev::EventObj)::status
    if notNil(g.max_drag_distance)
        sw = ev.window

        if instanceOfObject(sw, GD.ClassWindow) &&
            valInt(getDistanceEvent(PceWindow(sw).focus_event, ev)) >
           valInt(g.max_drag_distance)
            sendPCE(g, NAME_cancel, ev)
        end
    end

    return SUCCEED
end

# PORT: clickgesture.c cancelClickGesture
@pce function cancelClickGesture(g::ClickGesture, ev::EventObj)::status
    notNil(g.cancel_message) &&
        forwardReceiverCode(g.cancel_message, getMasterEvent(ev), ev)

    return cancelGesture(g, ev)
end

# PORT: clickgesture.c terminateClickGesture
"""
<-max_drag_distance may be @nil, which is no number: C's `valInt` of that address is 0.
"""
@pce function terminateClickGesture(g::ClickGesture, ev::EventObj)::status
    if insideEvent(ev, DEFAULT) ||
        valInt(getDistancePoint(g.down_position, getPositionEvent(ev, DEFAULT))) <
       (isInteger(g.max_drag_distance) ? valInt(g.max_drag_distance) : 0)
        if notNil(g.execute_message)
            if getMulticlickEvent(ev) == NAME_single
                forwardReceiverCode(g.execute_message, getMasterEvent(ev), ev)
            else
                d = getDisplayGraphical(ev.window)

                busyCursorDisplay(d, DEFAULT, DEFAULT)
                forwardReceiverCode(g.execute_message, getMasterEvent(ev), ev)
                busyCursorDisplay(d, NIL, DEFAULT)
            end
        end
    else
        sendPCE(g, NAME_cancel, ev)
    end

    return SUCCEED
end

# ── class declaration ─────────────────────────────────

# PORT: clickgesture.c T_initialise as T_initialise_clickgesture
const T_initialise_clickgesture = [
    "button=[button_name]", "modifier=[modifier]", "multiple=[{single,double,triple}]",
    "message=[code]*", "preview=[code]*", "cancel=[code]*"
]

# PORT: clickgesture.c var_clickGesture
const var_clickGesture = vardecl[
    IV(
        NAME_multiclick, "[{single,double,triple}]", IV_BOTH,
        NAME_modifier, "Demand single, double or triple click"
    ),
    IV(NAME_downPosition, "point", IV_GET, NAME_internal, "Position of the down event"),
    IV(
        NAME_executeMessage, "code*", IV_BOTH,
        NAME_action, "Message sent on up inside area"
    ),
    IV(NAME_previewMessage, "code*", IV_BOTH, NAME_feedback, "Message sent on down"),
    IV(
        NAME_cancelMessage, "code*", IV_BOTH,
        NAME_feedback, "Message sent on up outside area"
    ),
    IV(
        NAME_executeCursor, "cursor*", IV_BOTH,
        NAME_feedback, "Cursor displayed while message is executed"
    ),
    IV(
        NAME_maxDragDistance, "int*", IV_BOTH,
        NAME_cancel, "Cancel after dragging this far"
    )
]

# PORT: clickgesture.c send_clickGesture
const send_clickGesture = senddecl[
    SM(
        NAME_cancel, 1, "event", cancelClickGesture,
        DEFAULT, "Cancel this gesture and try the next"
    ),
    SM(NAME_drag, 1, "event", dragClickGesture, DEFAULT, "Does nothing"),
    SM(
        NAME_initialise, 6, T_initialise_clickgesture, initialiseClickGesture,
        DEFAULT, "Create from button, modifier, multi, ..."
    ),
    SM(NAME_initiate, 1, "event", initiateClickGesture, DEFAULT, "Send preview message"),
    SM(
        NAME_terminate, 1, "event", terminateClickGesture,
        DEFAULT, "Send execute or cancel message"
    ),
    SM(
        NAME_verify, 1, "event", verifyClickGesture,
        DEFAULT, "Verify modifier and multiclick"
    )
]

# PORT: clickgesture.c rc_clickGesture
const rc_clickGesture = classvardecl[
    RC(NAME_button, "button_name", "left", "Active on which button (left)"),
    RC(NAME_cursor, "[cursor]", "@default", "Cursor while active"),
    RC(NAME_executeCursor, "cursor*", "watch", "Cursor while running execute_message"),
    RC(NAME_maxDragDistance, "int*", "5", "Cancel after dragging this far"),
    RC(NAME_modifier, "modifier", "", "Condition on shift, control and meta")
]

# PORT: clickgesture.c get_clickGesture
const get_clickGesture = nothing

# PORT: clickgesture.c clickGesture_termnames
const clickGesture_termnames = Name[
    NAME_button, NAME_modifier, NAME_multiclick, NAME_executeMessage, NAME_previewMessage,
    NAME_cancelMessage
]

# PORT: clickgesture.c clickGesture_decls
const clickGesture_decls = ClassDecl(
    var_clickGesture,
    send_clickGesture,
    get_clickGesture,
    rc_clickGesture,
    6,
    clickGesture_termnames
)

# PORT: clickgesture.c makeClassClickGesture
@pce function makeClassClickGesture(class::Class)::status
    return declareClass(class, clickGesture_decls)
end
