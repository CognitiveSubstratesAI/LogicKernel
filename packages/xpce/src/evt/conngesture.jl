# UPSTREAM: swipl-devel packages/xpce/src/evt/conngesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1995-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: conngesture.c initialiseConnectGesture
@pce function initialiseConnectGesture(
    g::ConnectGesture, button::Name, modifier::Modifier, link::Link
)::status
    initialiseGesture(g, button, modifier)
    @assign g line newObject(GD.ClassLine)
    @assign g link (isDefault(link) ? newObject(GD.ClassLink) : link)
    @assign g from_handle DEFAULT
    @assign g to_handle DEFAULT
    @assign g from_indicators newObject(GD.ClassChain)
    @assign g to_indicators newObject(GD.ClassChain)
    @assign g mark getClassVariableValueObject(g, NAME_mark)

    return SUCCEED
end

# PORT: conngesture.c verifyConnectGesture
@pce function verifyConnectGesture(g::ConnectGesture, ev::EventObj)::status
    instanceOfObject(ev.receiver, GD.ClassGraphical) || return FAIL
    gr = Graphical(ev.receiver)
    (isNil(gr.device) || isNil(g.link)) && return FAIL

    isNil(g.device) && @assign g device gr.device

    return SUCCEED
end

# PORT: conngesture.c initiateConnectGesture
@pce function initiateConnectGesture(g::ConnectGesture, ev::EventObj)::status
    verifyConnectGesture(g, ev)                            # safety for redefinition

    dev = g.device
    pos = Point(getPositionEvent(ev, dev))
    sendPCE(g.line, NAME_copy, g.link.line)
    sendPCE(g.line, NAME_texture, NAME_dotted)
    sendPCE(g.line, NAME_points, pos.x, pos.y, pos.x, pos.y)
    sendPCE(dev, NAME_display, g.line)
    sendPCE(
        g, NAME_indicate, ev.receiver, ev, g.link.from, g.from_indicators, NAME_fromHandle
    )

    return SUCCEED
end

# PORT: conngesture.c getPointedConnectGesture
@pce function getPointedConnectGesture(
    g::ConnectGesture, ev::EventObj
)::Union{Nothing, Chain}
    return getPointedObjectsDevice(g.device, ev, DEFAULT)
end

# PORT: conngesture.c dragConnectGesture
@pce function dragConnectGesture(g::ConnectGesture, ev::EventObj)::status
    dev = g.device
    pos = getPositionEvent(ev, dev)
    pointed = getPCE(g, NAME_pointed, ev)

    sendPCE(g.line, NAME_end, pos)
    if instanceOfObject(pointed, GD.ClassChain)
        @for_cell cell Chain(pointed) begin
            gr = cell.value

            if gr != ev.receiver
                handles = getHandlesGraphical(gr, DEFAULT, g.link.to, DEFAULT)

                if handles !== nothing
                    doneObject(handles)
                    sendPCE(
                        g, NAME_indicate, gr, ev, g.link.to, g.to_indicators, NAME_toHandle
                    )
                    @assign g to gr
                    doneObject(pointed)
                    return SUCCEED
                end
            end
        end
    end

    @assign g to NIL
    @for_cell cell g.to_indicators begin
        DeviceGraphical(cell.value, NIL)
    end

    return SUCCEED
end

# PORT: conngesture.c terminateConnectGesture
@pce function terminateConnectGesture(g::ConnectGesture, ev::EventObj)::status
    sendPCE(g, NAME_drag, ev)
    DeviceGraphical(g.line, NIL)
    @for_cell cell g.to_indicators begin
        DeviceGraphical(cell.value, NIL)
    end
    @for_cell cell g.from_indicators begin
        DeviceGraphical(cell.value, NIL)
    end

    if notNil(g.to)
        sendPCE(g, NAME_connect, ev.receiver, g.to, g.link, g.from_handle, g.to_handle)
        @assign g to NIL
        @assign g device NIL
    end

    @assign g from_handle DEFAULT
    @assign g to_handle DEFAULT
    @assign g device NIL

    return SUCCEED
end

# PORT: conngesture.c indicateConnectGesture
@pce function indicateConnectGesture(
    g::ConnectGesture, gr::Graphical, ev::EventObj, kind::Name, chain::Chain, slot::Name
)::status
    pos = getPositionEvent(ev, gr.device)

    @for_cell cell chain begin
        nameGraphical(cell.value, NAME_unused)
    end

    h = nothing
    if chain == g.from_indicators && notDefault(g.from_handle)
        h = getHandleGraphical(gr, g.from_handle)
    end
    if h !== nothing
        sendPCE(g, NAME_indicateHandle, gr, h.name, chain)
    elseif (handles = getHandlesGraphical(gr, pos, kind, toInt(10))) !== nothing
        h = Handle(getHeadChain(handles))
        sendPCE(g, NAME_indicateHandle, gr, h.name, chain)
        slotObject(g, slot, h.name)
        doneObject(handles)
    elseif (handles = getHandlesGraphical(gr, pos, kind, DEFAULT)) !== nothing
        @for_cell cell handles begin
            h = Handle(cell.value)
            sendPCE(g, NAME_indicateHandle, gr, h.name, chain)
        end
        slotObject(g, slot, DEFAULT)
        doneObject(handles)
    end

    @for_cell cell chain begin
        gr = Graphical(cell.value)

        gr.name == NAME_unused && DeviceGraphical(gr, NIL)
    end

    return SUCCEED
end

# PORT: conngesture.c indicateHandleConnectGesture
@pce function indicateHandleConnectGesture(
    g::ConnectGesture, gr::Graphical, name::Name, ch::Chain
)::status
    dev = g.device
    pos = getHandlePositionGraphical(gr, name, dev)

    pos === nothing && return FAIL

    @for_cell cell ch begin
        bm = BitmapObj(cell.value)
        if bm.name == NAME_unused
            centerGraphical(bm, pos)
            sendPCE(dev, NAME_display, bm)
            @assign bm name NAME_used
            return SUCCEED
        end
    end

    bm = BitmapObj(newObject(GD.ClassBitmap, g.mark))
    centerGraphical(bm, pos)
    sendPCE(dev, NAME_display, bm)
    @assign bm name NAME_used
    appendChain(ch, bm)

    return SUCCEED
end

# PORT: conngesture.c connectConnectGesture
@pce function connectConnectGesture(
    g::ConnectGesture, gr1::Graphical, gr2::Graphical, link::Link, fh::Name, th::Name
)::status
    return sendPCE(gr1, NAME_connect, gr2, link, fh, th)
end

# ── class declaration ─────────────────────────────────

# PORT: conngesture.c T_indicateHandle as T_indicateHandle_conngesture
const T_indicateHandle_conngesture = [
    "at=graphical", "handle=name", "indicators=chain"
]

# PORT: conngesture.c T_indicate as T_indicate_conngesture
const T_indicate_conngesture = [
    "at=graphical", "near=event", "handle_kind=name", "indicators=chain",
    "variable={to_handle,from_handle}"
]

# PORT: conngesture.c T_initialise as T_initialise_conngesture
const T_initialise_conngesture = [
    "button=[button_name]", "modifier=[modifier]", "link=[link]"
]

# PORT: conngesture.c T_connect as T_connect_conngesture
const T_connect_conngesture = [
    "from=graphical", "to=graphical", "link=link", "from_handle=[name]", "to_handle=[name]"
]

# PORT: conngesture.c var_connectGesture
const var_connectGesture = vardecl[
    IV(NAME_device, "device*", IV_BOTH, NAME_context, "Device used for feedback"),
    IV(NAME_line, "line", IV_GET, NAME_feedback, "Line for feedback (cf. outline)"),
    IV(NAME_mark, "image", IV_BOTH, NAME_feedback, "Image used to mark handles"),
    IV(NAME_link, "link*", IV_BOTH, NAME_connection, "Link used to connect the graphicals"),
    IV(
        NAME_fromIndicators, "chain", IV_GET,
        NAME_feedback, "Chain of bitmaps to indicate handles"
    ),
    IV(
        NAME_toIndicators, "chain", IV_GET,
        NAME_feedback, "Chain of bitmaps to indicate handles"
    ),
    IV(NAME_fromHandle, "[name]", IV_GET, NAME_connection, "Name of handle at from side"),
    IV(NAME_toHandle, "[name]", IV_GET, NAME_connection, "Name of handle at to side"),
    IV(NAME_to, "graphical*", IV_GET, NAME_connection, "Graphical at to side (target)")
]

# PORT: conngesture.c send_connectGesture
const send_connectGesture = senddecl[
    SM(NAME_drag, 1, "event", dragConnectGesture, DEFAULT, "Drag to next position"),
    SM(
        NAME_initialise, 3, T_initialise_conngesture, initialiseConnectGesture,
        DEFAULT, "Create from button, modifier and link"
    ),
    SM(NAME_initiate, 1, "event", initiateConnectGesture, DEFAULT, "Initiate connect"),
    SM(NAME_terminate, 1, "event", terminateConnectGesture, DEFAULT, "Finish the connect"),
    SM(
        NAME_verify, 1, "event", verifyConnectGesture,
        DEFAULT, "Verify object connected is displayed on a device"
    ),
    SM(
        NAME_connect, 5, T_connect_conngesture, connectConnectGesture,
        NAME_execute, "Connect the receiver with the target"
    ),
    SM(
        NAME_indicate, 5, T_indicate_conngesture, indicateConnectGesture,
        NAME_feedback, "Indicate possible connectionpoints"
    ),
    SM(
        NAME_indicateHandle, 3, T_indicateHandle_conngesture, indicateHandleConnectGesture,
        NAME_feedback, "Indicate position of named handle"
    )
]

# PORT: conngesture.c get_connectGesture
const get_connectGesture = getdecl[
    GM(
    NAME_pointed, 1, "chain", "event", getPointedConnectGesture,
    NAME_event, "Find the graphicals covered by the mouse"
),
]

# PORT: conngesture.c rc_connectGesture
const rc_connectGesture = classvardecl[
    RC(NAME_button, "button_name", "left", "Active on which button (left)"),
    RC(NAME_mark, "image", "@mark_handle_image", "Marker for handle position"),
    RC(NAME_modifier, "modifier", "", "Modifier (none)")
]

# PORT: conngesture.c connectGesture_termnames
const connectGesture_termnames = Name[NAME_button, NAME_modifier, NAME_link]

# PORT: conngesture.c connectGesture_decls
const connectGesture_decls = ClassDecl(
    var_connectGesture,
    send_connectGesture,
    get_connectGesture,
    rc_connectGesture,
    3,
    connectGesture_termnames
)

# PORT: conngesture.c makeClassConnectGesture
@pce function makeClassConnectGesture(class::Class)::status
    return declareClass(class, connectGesture_decls)
end
