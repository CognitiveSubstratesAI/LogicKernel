# UPSTREAM: swipl-devel packages/xpce/src/evt/mvolgesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: mvolgesture.c initialiseMoveOutlineGesture
@pce function initialiseMoveOutlineGesture(
    g::MoveOutlineGesture, button::Name, modifier::Modifier
)::status
    initialiseMoveGesture(g, button, modifier)

    obtainClassVariablesObject(g)
    @assign g outline newObject(GD.ClassBox)
    sendPCE(g.outline, NAME_texture, getClassVariableValueObject(g, NAME_texture))
    sendPCE(
        g.outline, NAME_recogniser, newObject(GD.ClassMoveGesture, g.button, g.modifier)
    )

    return SUCCEED
end

# PORT: mvolgesture.c initiateMoveOutlineGesture
@pce function initiateMoveOutlineGesture(g::MoveOutlineGesture, ev::EventObj)::status
    instanceOfObject(ev.receiver, GD.ClassGraphical) || return FAIL
    gr = Graphical(ev.receiver)

    sendPCE(g.outline, NAME_area, gr.area)
    sendPCE(gr.device, NAME_display, g.outline)
    postEvent(ev, g.outline, DEFAULT)

    return SUCCEED
end

# PORT: mvolgesture.c dragMoveOutlineGesture
@pce function dragMoveOutlineGesture(g::MoveOutlineGesture, ev::EventObj)::status
    postEvent(ev, g.outline, DEFAULT)

    return SUCCEED
end

# PORT: mvolgesture.c terminateMoveOutlineGesture
@pce function terminateMoveOutlineGesture(g::MoveOutlineGesture, ev::EventObj)::status
    sendPCE(g, NAME_drag, ev)
    a = g.outline.area
    sendPCE(ev.receiver, NAME_doSet, a.x, a.y, a.w, a.h)
    sendPCE(g.outline, NAME_device, NIL)

    return SUCCEED
end

# ── class declaration ─────────────────────────────────

# PORT: mvolgesture.c T_initialise as T_initialise_mvolgesture
const T_initialise_mvolgesture = [
    "button=[button_name]", "modifier=[modifier]"
]

# PORT: mvolgesture.c var_moveOutlineGesture
const var_moveOutlineGesture = vardecl[
    IV(NAME_outline, "box", IV_GET, NAME_feedback, "The outline moved"),
]

# PORT: mvolgesture.c send_moveOutlineGesture
const send_moveOutlineGesture = senddecl[
    SM(
        NAME_drag, 1, "event", dragMoveOutlineGesture,
        DEFAULT, "Drag outline to next position"
    ),
    SM(
        NAME_initialise, 2, T_initialise_mvolgesture, initialiseMoveOutlineGesture,
        DEFAULT, "Create from button and modifier"
    ),
    SM(
        NAME_initiate, 1, "event", initiateMoveOutlineGesture,
        DEFAULT, "Display outline and change cursor"
    ),
    SM(
        NAME_terminate, 1, "event", terminateMoveOutlineGesture,
        DEFAULT, "Move object and undisplay outline"
    )
]

# PORT: mvolgesture.c rc_moveOutlineGesture
const rc_moveOutlineGesture = classvardecl[
    RC(NAME_button, "button_name", "middle", "Active on which button (middle)"),
    RC(NAME_cursor, "cursor", "fleur", "Cursor while active"),
    RC(NAME_texture, "texture_name", "dotted", "Texture of the outline box")
]

# PORT: mvolgesture.c get_moveOutlineGesture
const get_moveOutlineGesture = nothing

# PORT: mvolgesture.c moveOutlineGesture_termnames
const moveOutlineGesture_termnames = Name[NAME_button, NAME_modifier]

# PORT: mvolgesture.c moveOutlineGesture_decls
const moveOutlineGesture_decls = ClassDecl(
    var_moveOutlineGesture,
    send_moveOutlineGesture,
    get_moveOutlineGesture,
    rc_moveOutlineGesture,
    2,
    moveOutlineGesture_termnames
)

# PORT: mvolgesture.c makeClassMoveOutlineGesture
@pce function makeClassMoveOutlineGesture(class::Class)::status
    return declareClass(class, moveOutlineGesture_decls)
end
