# UPSTREAM: swipl-devel packages/xpce/src/evt/movegesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: movegesture.c initialiseMoveGesture
@pce function initialiseMoveGesture(
    g::MoveGesture, button::Name, modifier::Modifier
)::status
    initialiseGesture(g, button, modifier)
    @assign g offset newObject(GD.ClassPoint, ZERO, ZERO)

    return SUCCEED
end

# PORT: movegesture.c verifyMoveGesture
@pce function verifyMoveGesture(g::MoveGesture, ev::EventObj)::status
    gr = ev.receiver

    (!instanceOfObject(gr, GD.ClassGraphical) || isNil(Graphical(gr).device)) && return FAIL

    return SUCCEED
end

# PORT: movegesture.c initiateMoveGesture
@pce function initiateMoveGesture(g::MoveGesture, ev::EventObj)::status
    copyPoint(g.offset, getAreaPositionEvent(ev, DEFAULT))

    return SUCCEED
end

# PORT: movegesture.c dragMoveGesture
@pce function dragMoveGesture(g::MoveGesture, ev::EventObj)::status
    rx, ry = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

    get_xy_event(ev, getPCE(ev.receiver, NAME_device), OFF, rx, ry)
    x, y = rx[], ry[]
    @DEBUG NAME_drag writef("Receiver = %s; x = %d; y = %d\n", ev.receiver, x, y)
    x = sub(x, g.offset.x)
    y = sub(y, g.offset.y)

    sendPCE(ev.receiver, NAME_doSet, x, y)

    return SUCCEED
end

# PORT: movegesture.c terminateMoveGesture
@pce function terminateMoveGesture(g::MoveGesture, ev::EventObj)::status
    return dragMoveGesture(g, ev)
end

# ── class declaration ─────────────────────────────────

# PORT: movegesture.c T_initialise as T_initialise_movegesture
const T_initialise_movegesture = [
    "button=[button_name]", "modifier=[modifier]"
]

# PORT: movegesture.c var_moveGesture
const var_moveGesture = vardecl[
    IV(NAME_offset, "point", IV_GET, NAME_internal, "Offset of down relative to object"),
]

# PORT: movegesture.c send_moveGesture
const send_moveGesture = senddecl[
    SM(NAME_drag, 1, "event", dragMoveGesture, DEFAULT, "Drag to next position"),
    SM(
        NAME_initialise, 2, T_initialise_movegesture, initialiseMoveGesture,
        DEFAULT, "Create from button and modifier"
    ),
    SM(NAME_initiate, 1, "event", initiateMoveGesture, DEFAULT, "Initiate move"),
    SM(NAME_terminate, 1, "event", terminateMoveGesture, DEFAULT, "Finish the move"),
    SM(
        NAME_verify, 1, "event", verifyMoveGesture,
        DEFAULT, "Verify object moved is displayed on a device"
    )
]

# PORT: movegesture.c rc_moveGesture
const rc_moveGesture = classvardecl[
    RC(NAME_button, "button_name", "middle", "Active on which button (middle)"),
    RC(NAME_cursor, "cursor", "fleur", "Cursor while active")
]

# PORT: movegesture.c get_moveGesture
const get_moveGesture = nothing

# PORT: movegesture.c moveGesture_termnames
const moveGesture_termnames = Name[NAME_button, NAME_modifier]

# PORT: movegesture.c moveGesture_decls
const moveGesture_decls = ClassDecl(
    var_moveGesture,
    send_moveGesture,
    get_moveGesture,
    rc_moveGesture,
    2,
    moveGesture_termnames
)

# PORT: movegesture.c makeClassMoveGesture
@pce function makeClassMoveGesture(class::Class)::status
    return declareClass(class, moveGesture_decls)
end
