# UPSTREAM: swipl-devel packages/xpce/src/evt/browserselgesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: browserselgesture.c browser_select_gesture as BrowserSelectGesture
@NewClass struct BrowserSelectGesture
    ABSTRACT_GESTURE
    saved_selection::PceAny        # Saved selection for cancel
    scrolling::BoolObj             # We are redirecting events
end

# PORT: browserselgesture.c initialiseBrowserSelectGesture
@pce function initialiseBrowserSelectGesture(g::BrowserSelectGesture)::status
    initialiseGesture(g, NAME_left, newObject(GD.ClassModifier, DEFAULT, DEFAULT, NAME_up))
    @assign g scrolling OFF

    return SUCCEED
end

# PORT: browserselgesture.c get_list_browser
@pce function get_list_browser(ev::EventObj)::Union{Nothing, ListBrowser}
    instanceOfObject(ev.receiver, GD.ClassListBrowser) && return ListBrowser(ev.receiver)
    instanceOfObject(ev.receiver, GD.ClassBrowser) &&
        return Browser(ev.receiver).list_browser

    return nothing
end

# PORT: browserselgesture.c eventBrowserSelectGesture
@pce function eventBrowserSelectGesture(g::BrowserSelectGesture, ev::EventObj)::status
    lb = get_list_browser(ev)

    # Handle the browsers scrollbar
    if g.scrolling == ON
        sendPCE(lb.scroll_bar, NAME_event, ev)
        isUpEvent(ev) && @assign g scrolling OFF

        return SUCCEED
    end
    if isDownEvent(ev) && insideEvent(ev, lb.scroll_bar)
        @assign g scrolling ON
        sendPCE(lb.scroll_bar, NAME_event, ev)

        return SUCCEED
    end

    rval = eventGesture(g, ev)

    if g.status == NAME_active && (isAEvent(ev, NAME_locMove) || isAEvent(ev, NAME_wheel))
        sendPCE(g, NAME_drag, ev)

        return SUCCEED
    end

    return rval
end

# PORT: browserselgesture.c verifyBrowserSelectGesture
@pce function verifyBrowserSelectGesture(g::BrowserSelectGesture, ev::EventObj)::status
    get_list_browser(ev) !== nothing && return SUCCEED

    return FAIL
end

# PORT: browserselgesture.c BUTTON_toggle_select
"""
Toggle an item in the selection. MacOS uses Control-click to ask for a popup (see `isPopupEvent`), so it uses
Command-click here, which is what the platform uses anyway.
"""
const BUTTON_toggle_select = Sys.isapple() ? (BUTTON_control | BUTTON_gui) : BUTTON_control

# PORT: browserselgesture.c selectBrowserSelectGesture
@pce function selectBrowserSelectGesture(g::BrowserSelectGesture, ev::EventObj)::status
    lb = get_list_browser(ev)

    if lb !== nothing && (di = getDictItemListBrowser(lb, ev)) !== nothing
        if lb.multiple_selection == OFF
            sendPCE(lb, NAME_changeSelection, NAME_set, di)
        else
            if valInt(ev.buttons) & BUTTON_shift != 0
                sendPCE(lb, NAME_changeSelection, NAME_extend, di)
            elseif valInt(ev.buttons) & BUTTON_toggle_select != 0
                sendPCE(lb, NAME_changeSelection, NAME_toggle, di)
            else
                sendPCE(lb, NAME_changeSelection, NAME_set, di)
            end
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: browserselgesture.c initiateBrowserSelectGesture
@pce function initiateBrowserSelectGesture(g::BrowserSelectGesture, ev::EventObj)::status
    lb = get_list_browser(ev)

    lb === nothing && return FAIL

    if instanceOfObject(lb.selection, GD.ClassChain)
        @assign g saved_selection getCopyChain(lb.selection)
    else
        @assign g saved_selection lb.selection
    end

    selectBrowserSelectGesture(g, ev) && return SUCCEED

    sendPCE(lb, NAME_changeSelection, NAME_clear)

    return SUCCEED
end

# PORT: browserselgesture.c dragBrowserSelectGesture
@pce function dragBrowserSelectGesture(g::BrowserSelectGesture, ev::EventObj)::status
    return selectBrowserSelectGesture(g, ev)
end

# PORT: browserselgesture.c terminateBrowserSelectGesture
@pce function terminateBrowserSelectGesture(g::BrowserSelectGesture, ev::EventObj)::status
    lb = get_list_browser(ev)

    if lb !== nothing
        if !insideEvent(ev, lb)                            # cancel action
            sendPCE(lb, NAME_changeSelection, NAME_cancel, g.saved_selection)
        else
            if notNil(lb.open_message) && getMulticlickEvent(ev) == NAME_double
                forwardListBrowser(lb, NAME_open)
            else
                forwardListBrowser(lb, NAME_select)
            end
        end
    end
    @assign g saved_selection NIL
    @assign g scrolling OFF                                # make sure!

    return SUCCEED
end

# ── class declaration ─────────────────────────────────

# PORT: browserselgesture.c var_browser_select_gesture
const var_browser_select_gesture = vardecl[
    IV(
        NAME_savedSelection, "dict_item|chain*", IV_GET,
        NAME_cancel, "Selection is saved on ->initiate"
    ),
    IV(
        NAME_scrolling, "bool", IV_NONE,
        NAME_event, "If @on, redirect events to the scroll_bar"
    )
]

# PORT: browserselgesture.c send_browser_select_gesture
const send_browser_select_gesture = senddecl[
    SM(NAME_event, 1, "event", eventBrowserSelectGesture, DEFAULT, "Process an event"),
    SM(NAME_drag, 1, "event", dragBrowserSelectGesture, DEFAULT, "Drag to next position"),
    SM(
        NAME_initialise, 0, nothing, initialiseBrowserSelectGesture,
        DEFAULT, "Create from button and modifier"
    ),
    SM(
        NAME_initiate, 1, "event", initiateBrowserSelectGesture,
        DEFAULT, "Initiate browser_select"
    ),
    SM(
        NAME_terminate, 1, "event", terminateBrowserSelectGesture,
        DEFAULT, "Finish the browser_select"
    ),
    SM(
        NAME_verify, 1, "event", verifyBrowserSelectGesture,
        DEFAULT, "Verify receiver is a list_browser"
    )
]

# PORT: browserselgesture.c rc_browser_select_gesture
const rc_browser_select_gesture = classvardecl[
    RC(NAME_button, "button_name", "middle", "Active on which button (middle)"),
    RC(
        NAME_dragScroll, "{self,device,search}*", "self",
        "Scroll when dragging outside the area"
    )
]

# PORT: browserselgesture.c get_browser_select_gesture
const get_browser_select_gesture = nothing

# PORT: browserselgesture.c browser_select_gesture_decls
const browser_select_gesture_decls = ClassDecl(
    var_browser_select_gesture,
    send_browser_select_gesture,
    get_browser_select_gesture,
    rc_browser_select_gesture,
    0,
    nothing
)

# PORT: browserselgesture.c makeClassBrowserSelectGesture
@pce function makeClassBrowserSelectGesture(class::Class)::status
    return declareClass(class, browser_select_gesture_decls)
end
