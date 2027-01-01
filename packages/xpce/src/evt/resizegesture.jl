# UPSTREAM: swipl-devel packages/xpce/src/evt/resizegesture.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: resizegesture.c initialiseResizeGesture
@pce function initialiseResizeGesture(
    g::ResizeGesture, button::Name, modifier::Modifier
)::status
    ms = getClassVariableValueObject(g, NAME_minSize)

    initialiseGesture(g, button, modifier)

    @assign g h_mode NAME_keep
    @assign g v_mode NAME_keep
    @assign g min_size (ms !== nothing ? ms : newObject(GD.ClassSize))

    return SUCCEED
end

# PORT: resizegesture.c verifyResizeGesture
@pce function verifyResizeGesture(g::ResizeGesture, ev::EventObj)::status
    frac = valInt(getClassVariableValueObject(g, NAME_marginFraction))
    mx = valInt(getClassVariableValueObject(g, NAME_marginWidth))
    X, Y = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

    instanceOfObject(ev.receiver, GD.ClassGraphical) || return FAIL
    gr = Graphical(ev.receiver)
    isNil(gr.device) && return FAIL

    get_xy_event(ev, ev.receiver, ON, X, Y)
    x, y = valInt(X[]), valInt(Y[])
    w = valInt(gr.area.w)
    h = valInt(gr.area.h)

    if x < div(w, frac) && x < mx                          # determine horizontal-mode
        @assign g h_mode NAME_left
    elseif x > div((frac - 1) * w, frac) && x > w - mx
        @assign g h_mode NAME_right
    else
        @assign g h_mode NAME_keep
    end

    if y < div(h, frac) && y < mx                          # determine vertical-mode
        @assign g v_mode NAME_top
    elseif y > div((frac - 1) * h, frac) && y > h - mx
        @assign g v_mode NAME_bottom
    else
        @assign g v_mode NAME_keep
    end

    g.h_mode == NAME_keep && g.v_mode == NAME_keep && return FAIL

    return SUCCEED
end

"C's static table `cursors` of `setCursorResizeGesture`: h_mode, v_mode, cursor."
const cursors_resizegesture = (
    (NAME_left, NAME_top, NAME_topLeftCorner),
    (NAME_right, NAME_top, NAME_topRightCorner),
    (NAME_left, NAME_bottom, NAME_bottomLeftCorner),
    (NAME_right, NAME_bottom, NAME_bottomRightCorner),
    (NAME_keep, NAME_top, NAME_topSide),
    (NAME_keep, NAME_bottom, NAME_bottomSide),
    (NAME_left, NAME_keep, NAME_leftSide),
    (NAME_right, NAME_keep, NAME_rightSide)
)

# PORT: resizegesture.c setCursorResizeGesture
@pce function setCursorResizeGesture(g::ResizeGesture, sw::PceWindow)::status
    for (h_mode, v_mode, cursor) in cursors_resizegesture
        if g.h_mode == h_mode && g.v_mode == v_mode
            sendPCE(sw, NAME_focusCursor, cursor)
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: resizegesture.c setPointerResizeGesture
@pce function setPointerResizeGesture(g::ResizeGesture, gr::Graphical, ev::EventObj)::status
    hm, vm = g.h_mode, g.v_mode
    px, py = ZERO, ZERO                    # keep compiler happy

    w = gr.area.w
    h = gr.area.h
    if hm == NAME_keep || vm == NAME_keep
        rx, ry = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

        get_xy_event(ev, gr, ON, rx, ry)
        cx, cy = rx[], ry[]
        if hm == NAME_keep && vm == NAME_top
            px, py = cx, ZERO
        elseif hm == NAME_keep && vm == NAME_bottom
            px, py = cx, h
        elseif hm == NAME_left && vm == NAME_keep
            px, py = ZERO, cy
        elseif hm == NAME_right && vm == NAME_keep
            px, py = w, cy
        else
            @pceassert false                               # NOTREACHED
        end
    else
        if hm == NAME_left && vm == NAME_top
            px, py = ZERO, ZERO
        elseif hm == NAME_right && vm == NAME_top
            px, py = w, ZERO
        elseif hm == NAME_left && vm == NAME_bottom
            px, py = ZERO, h
        elseif hm == NAME_right && vm == NAME_bottom
            px, py = w, h
        else
            @pceassert false                               # NOTREACHED
        end
    end
    pos = tempObject(GD.ClassPoint, px, py)
    pointerGraphical(gr, pos)
    considerPreserveObject(pos)

    return SUCCEED
end

# PORT: resizegesture.c initiateResizeGesture
@pce function initiateResizeGesture(g::ResizeGesture, ev::EventObj)::status
    setCursorResizeGesture(g, ev.window)
    setPointerResizeGesture(g, ev.receiver, ev)

    return SUCCEED
end

# PORT: resizegesture.c dragResizeGesture
@pce function dragResizeGesture(g::ResizeGesture, ev::EventObj)::status
    gr = Graphical(ev.receiver)
    X, Y = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)
    hm, vm = g.h_mode, g.v_mode

    x = valInt(gr.area.x)
    y = valInt(gr.area.y)
    w = valInt(gr.area.w)
    h = valInt(gr.area.h)

    get_xy_event(ev, gr, ON, X, Y)
    ex, ey = valInt(X[]), valInt(Y[])

    if notNil(g.min_size)
        if hm == NAME_left && ex > w - valInt(g.min_size.w)
            ex = w - valInt(g.min_size.w)
        end
        if hm == NAME_right && ex < valInt(g.min_size.w)
            ex = valInt(g.min_size.w)
        end
        if vm == NAME_top && ey > h - valInt(g.min_size.h)
            ey = h - valInt(g.min_size.h)
        end
        if vm == NAME_bottom && ey < valInt(g.min_size.h)
            ey = valInt(g.min_size.h)
        end
    end

    if notNil(g.max_size)
        if hm == NAME_left && ex < w - valInt(g.max_size.w)
            ex = w - valInt(g.max_size.w)
        end
        if hm == NAME_right && ex > valInt(g.max_size.w)
            ex = valInt(g.max_size.w)
        end
        if vm == NAME_top && ey < h - valInt(g.max_size.h)
            ey = h - valInt(g.max_size.h)
        end
        if vm == NAME_bottom && ey > valInt(g.max_size.h)
            ey = valInt(g.max_size.h)
        end
    end

    if hm == NAME_left && vm == NAME_top
        sx, sy, sw, sh = x + ex, y + ey, w - ex, h - ey
    elseif hm == NAME_right && vm == NAME_top
        sx, sy, sw, sh = x, y + ey, ex, h - ey
    elseif hm == NAME_left && vm == NAME_bottom
        sx, sy, sw, sh = x + ex, y, w - ex, ey
    elseif hm == NAME_right && vm == NAME_bottom
        sx, sy, sw, sh = x, y, ex, ey
    elseif hm == NAME_keep && vm == NAME_top
        sx, sy, sw, sh = x, y + ey, w, h - ey
    elseif hm == NAME_keep && vm == NAME_bottom
        sx, sy, sw, sh = x, y, w, ey
    elseif hm == NAME_left && vm == NAME_keep
        sx, sy, sw, sh = x + ex, y, w - ex, h
    elseif hm == NAME_right && vm == NAME_keep
        sx, sy, sw, sh = x, y, ex, h
    else
        @pceassert false                                   # NOTREACHED
        return FAIL
    end

    return sendPCE(gr, NAME_doSet, toInt(sx), toInt(sy), toInt(sw), toInt(sh))
end

# PORT: resizegesture.c terminateResizeGesture
@pce function terminateResizeGesture(g::ResizeGesture, ev::EventObj)::status
    return dragResizeGesture(g, ev)
end

# ── class declaration ─────────────────────────────────

# PORT: resizegesture.c T_initialise as T_initialise_resizegesture
const T_initialise_resizegesture = [
    "button=[button_name]", "modifier=[modifier]"
]

# PORT: resizegesture.c var_resizeGesture as var_resizeGesture_resizegesture
const var_resizeGesture_resizegesture = vardecl[
    IV(NAME_hMode, "{left,keep,right}", IV_BOTH, NAME_mode, "Horizontal resize mode"),
    IV(NAME_vMode, "{top,keep,bottom}", IV_BOTH, NAME_mode, "Vertical resize mode"),
    IV(
        NAME_minSize, "size*", IV_BOTH,
        NAME_constraint, "Specify minimum size of the graphical"
    ),
    IV(
        NAME_maxSize, "size*", IV_BOTH,
        NAME_constraint, "Specify maximum size of the graphical"
    )
]

# PORT: resizegesture.c send_resizeGesture as send_resizeGesture_resizegesture
const send_resizeGesture_resizegesture = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_resizegesture, initialiseResizeGesture,
        DEFAULT, "Create from button and modifier"
    ),
    SM(
        NAME_drag, 1, "event", dragResizeGesture,
        NAME_event, "Changes the appropriate edges"
    ),
    SM(
        NAME_initiate, 1, "event", initiateResizeGesture,
        NAME_event, "Set cursor and warp pointer"
    ),
    SM(
        NAME_terminate, 1, "event", terminateResizeGesture,
        NAME_event, "Equivalent to ->drag"
    ),
    SM(
        NAME_verify, 1, "event", verifyResizeGesture,
        NAME_event, "Test margins and set modes"
    )
]

# PORT: resizegesture.c rc_resizeGesture as rc_resizeGesture_resizegesture
const rc_resizeGesture_resizegesture = classvardecl[
    RC(NAME_button, "button_name", "middle", "Active on which button (middle)"),
    RC(NAME_marginFraction, "int", "4", "Cursor must be within 1/fraction from edge"),
    RC(NAME_marginWidth, "int", "15", "Cursor must be within <max> from edge"),
    RC(NAME_minSize, "size", "size(3,3)", "Minimum size of graphical")
]

# PORT: resizegesture.c get_resizeGesture as get_resizeGesture_resizegesture
const get_resizeGesture_resizegesture = nothing

# PORT: resizegesture.c resizeGesture_termnames as resizeGesture_termnames_resizegesture
const resizeGesture_termnames_resizegesture = Name[NAME_button, NAME_modifier]

# PORT: resizegesture.c resizeGesture_decls as resizeGesture_decls_resizegesture
const resizeGesture_decls_resizegesture = ClassDecl(
    var_resizeGesture_resizegesture,
    send_resizeGesture_resizegesture,
    get_resizeGesture_resizegesture,
    rc_resizeGesture_resizegesture,
    2,
    resizeGesture_termnames_resizegesture
)

# PORT: resizegesture.c makeClassResizeGesture
@pce function makeClassResizeGesture(class::Class)::status
    return declareClass(class, resizeGesture_decls_resizegesture)
end
