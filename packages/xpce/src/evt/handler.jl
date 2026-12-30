# UPSTREAM: swipl-devel packages/xpce/src/evt/handler.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: handler.c initialiseHandler
@pce function initialiseHandler(
    h::Handler, id::PceAny, msg::Message, reg::RegionObj
)::status
    @assign h active ON
    @assign h event id
    @assign h message msg
    @assign h region reg

    return SUCCEED
end

# PORT: handler.c eventHandler
@pce function eventHandler(h::Handler, ev::EventObj)::status
    @DEBUG NAME_post Cprintf("eventHandler(%s, %s)\n", pp(h), pp(ev))

    if isAEvent(ev, h.event)
        if isDefault(h.region)
            isNil(h.message) && return SUCCEED
            return forwardReceiverCodev(h.message, getMasterEvent(ev), 1, PceAny[ev])
        else
            gr = Graphical(ev.receiver)

            if insideRegion(h.region, gr.area, getAreaPositionEvent(ev, gr)) == SUCCEED
                if notNil(h.message)
                    return forwardReceiverCodev(
                        h.message, getMasterEvent(ev), 1, PceAny[ev]
                    )
                end
                return SUCCEED
            end
        end
    end

    return FAIL
end

# ── class declaration ─────────────────────────────────

# PORT: handler.c T_initialise as T_initialise_handler
const T_initialise_handler = [
    "event=event_id", "message=code*", "restrict_to=[region]"
]

# PORT: handler.c var_handler
const var_handler = vardecl[
    IV(NAME_event, "event_id", IV_GET, NAME_condition, "Type of the event"),
    IV(NAME_message, "code*", IV_BOTH, NAME_action, "Code executed when event matches"),
    IV(
        NAME_region, "[region]", IV_BOTH,
        NAME_condition, "Region of graphical the event must be in"
    )
]

# PORT: handler.c send_handler
const send_handler = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_handler, initialiseHandler,
        DEFAULT, "Create from event-type, message and region"
    ),
    SM(NAME_event, 1, "event", eventHandler, NAME_event, "Process an event")
]

# PORT: handler.c get_handler
const get_handler = nothing

# PORT: handler.c rc_handler
const rc_handler = nothing

# PORT: handler.c handler_termnames
const handler_termnames = Name[NAME_event, NAME_message, NAME_region]

# PORT: handler.c handler_decls
const handler_decls = ClassDecl(
    var_handler, send_handler, get_handler, rc_handler, 3, handler_termnames
)

# PORT: handler.c makeClassHandler
@pce function makeClassHandler(class::Class)::status
    return declareClass(class, handler_decls)
end
