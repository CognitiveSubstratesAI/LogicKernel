# UPSTREAM: swipl-devel packages/xpce/src/evt/rzolgesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: rzolgesture.c initialiseResizeOutlineGesture
@pce function initialiseResizeOutlineGesture(
    g::ResizeOutlineGesture, button::Name, modifier::Modifier
)::status
    initialiseResizeGesture(g, button, modifier)

    obtainClassVariablesObject(g)
    @assign g outline newObject(GD.ClassBox)
    @assign g outline_gesture newObject(GD.ClassResizeGesture, g.button, g.modifier)

    sendPCE(g.outline, NAME_texture, getClassVariableValueObject(g, NAME_texture))

    return SUCCEED
end

# PORT: rzolgesture.c initiateResizeOutlineGesture
@pce function initiateResizeOutlineGesture(g::ResizeOutlineGesture, ev::EventObj)::status
    instanceOfObject(ev.receiver, GD.ClassGraphical) || return FAIL
    gr = Graphical(ev.receiver)

    sendPCE(g.outline, NAME_area, gr.area)
    sendPCE(gr.device, NAME_display, g.outline)
    postEvent(ev, g.outline, g.outline_gesture)

    return SUCCEED
end

# PORT: rzolgesture.c dragResizeOutlineGesture
@pce function dragResizeOutlineGesture(g::ResizeOutlineGesture, ev::EventObj)::status
    postEvent(ev, g.outline, g.outline_gesture)

    return SUCCEED
end

# PORT: rzolgesture.c terminateResizeOutlineGesture
@pce function terminateResizeOutlineGesture(g::ResizeOutlineGesture, ev::EventObj)::status
    postEvent(ev, g.outline, g.outline_gesture)
    a = g.outline.area
    sendPCE(ev.receiver, NAME_doSet, a.x, a.y, a.w, a.h)
    sendPCE(g.outline, NAME_device, NIL)

    return SUCCEED
end

# PORT: rzolgesture.c minSizeResizeOulineGesture
@pce function minSizeResizeOulineGesture(g::ResizeOutlineGesture, sz::Size)::status
    @assign g.outline_gesture min_size sz

    return SUCCEED
end

# PORT: rzolgesture.c maxSizeResizeOulineGesture
@pce function maxSizeResizeOulineGesture(g::ResizeOutlineGesture, sz::Size)::status
    @assign g.outline_gesture max_size sz

    return SUCCEED
end

# ── class declaration ─────────────────────────────────

# PORT: rzolgesture.c T_initialise as T_initialise_rzolgesture
const T_initialise_rzolgesture = [
    "button=[button_name]", "modifier=[modifier]"
]

# PORT: rzolgesture.c var_resizeOutlineGesture
const var_resizeOutlineGesture = vardecl[
    IV(NAME_outline, "box", IV_GET, NAME_feedback, "The outline resized"),
    IV(NAME_outlineGesture, "resize_gesture", IV_GET, NAME_internal, "The outline resized")
]

# PORT: rzolgesture.c send_resizeOutlineGesture
const send_resizeOutlineGesture = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_rzolgesture, initialiseResizeOutlineGesture,
        DEFAULT, "Create from button and modifier"
    ),
    SM(
        NAME_drag, 1, "event", dragResizeOutlineGesture,
        NAME_event, "Drag outline to next position"
    ),
    SM(
        NAME_initiate, 1, "event", initiateResizeOutlineGesture,
        NAME_event, "Display outline and change cursor"
    ),
    SM(
        NAME_terminate, 1, "event", terminateResizeOutlineGesture,
        NAME_event, "Resize object and undisplay outline"
    ),
    SM(
        NAME_maxSize, 1, "size*", maxSizeResizeOulineGesture,
        NAME_constraint, "Specify maximum size of the graphical"
    ),
    SM(
        NAME_minSize, 1, "size*", minSizeResizeOulineGesture,
        NAME_constraint, "Specify minimum size of the graphical"
    )
]

# PORT: rzolgesture.c rc_resizeOutlineGesture
const rc_resizeOutlineGesture = classvardecl[
    RC(NAME_button, "button_name", "middle", "Active on which button (middle)"),
    RC(NAME_texture, "texture_name", "dotted", "Texture of the outline box")
]

# PORT: rzolgesture.c get_resizeOutlineGesture
const get_resizeOutlineGesture = nothing

# PORT: rzolgesture.c resizeOutlineGesture_termnames
const resizeOutlineGesture_termnames = Name[NAME_button, NAME_modifier]

# PORT: rzolgesture.c resizeOutlineGesture_decls
const resizeOutlineGesture_decls = ClassDecl(
    var_resizeOutlineGesture,
    send_resizeOutlineGesture,
    get_resizeOutlineGesture,
    rc_resizeOutlineGesture,
    2,
    resizeOutlineGesture_termnames
)

# PORT: rzolgesture.c makeClassResizeOutlineGesture
@pce function makeClassResizeOutlineGesture(class::Class)::status
    return declareClass(class, resizeOutlineGesture_decls)
end
