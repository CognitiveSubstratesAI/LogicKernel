# UPSTREAM: swipl-devel packages/xpce/src/evt/resizetabslice.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: resizetabslice.c resize_table_slice_gesture as ResizeTableSliceGesture
@NewClass struct ResizeTableSliceGesture
    ABSTRACT_GESTURE
    mode::Name                     # column,row
    row::PceInt                    # Number of the row
    column::PceInt                 # Number of the column
    min_size::Size                 # Minimum size of cell
end

# PORT: resizetabslice.c initialiseResizeTableSliceGesture
@pce function initialiseResizeTableSliceGesture(
    g::ResizeTableSliceGesture, mode::Name, button::Name, modifier::Modifier
)::status
    ms = getClassVariableValueObject(g, NAME_minSize)

    initialiseGesture(g, button, modifier)

    @assign g mode mode
    @assign g min_size (ms !== nothing ? ms : newObject(GD.ClassSize))

    return SUCCEED
end

# PORT: resizetabslice.c getTableFromEvent
@pce function getTableFromEvent(ev::EventObj)::Union{Nothing, Table}
    instanceOfObject(ev.receiver, GD.ClassDevice) || return nothing
    tab = Device(ev.receiver).layout_manager
    instanceOfObject(tab, GD.ClassTable) || return nothing

    return Table(tab)
end

# PORT: resizetabslice.c verifyResizeTableSliceGesture
@pce function verifyResizeTableSliceGesture(
    g::ResizeTableSliceGesture, ev::EventObj
)::status
    frac = valInt(getClassVariableValueObject(g, NAME_marginFraction))
    mx = valInt(getClassVariableValueObject(g, NAME_marginWidth))
    X, Y = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

    (tab = getTableFromEvent(ev)) === nothing && return FAIL
    (down = getCellFromPositionTable(tab, ev, ON)) === nothing && return FAIL

    if instanceOfObject(down, GD.ClassTableCell)
        cell = TableCell(down)

        (isNil(cell.column) || isNil(cell.row)) && return FAIL

        cn = valInt(cell.column)
        rn = valInt(cell.row)
    else
        pt = Point(down)

        cn = valInt(pt.x)
        rn = valInt(pt.y)
    end

    row = TableRow(getRowTable(tab, toInt(rn), ON))        # play safe
    col = TableColumn(getColumnTable(tab, toInt(cn), ON))  # play safe

    get_xy_event(ev, ev.receiver, ON, X, Y)
    ex, ey = valInt(X[]), valInt(Y[])
    x = valInt(col.position)
    y = valInt(row.position)
    w = valInt(col.width)
    h = valInt(row.width)

    @assign g row NIL                                      # play safe
    @assign g column NIL

    if g.mode == NAME_column
        if ex < x + div(w, frac) && ex < x + mx            # determine horizontal-mode
            cmin, cmax = Ref(0), Ref(0)

            table_column_range(tab, cmin, cmax)
            cn <= cmin[] && return FAIL
            @assign g column toInt(cn - 1)
        elseif ex > x + div((frac - 1) * w, frac) && ex > x + w - mx
            @assign g column toInt(cn)
        else
            return FAIL
        end
    else                                                   # if ( g->mode == NAME_row )
        if ey < y + div(h, frac) && ey < y + mx            # determine vertical-mode
            rmin, rmax = Ref(0), Ref(0)

            table_row_range(tab, rmin, rmax)
            rn <= rmin[] && return FAIL
            @assign g row toInt(rn - 1)
        elseif ey > y + div((frac - 1) * h, frac) && ey > y + h - mx
            @assign g row toInt(rn)
        else
            return FAIL
        end
    end

    return SUCCEED
end

# PORT: resizetabslice.c setCursorResizeTableSliceGesture
@pce function setCursorResizeTableSliceGesture(
    g::ResizeTableSliceGesture, sw::PceWindow
)::status
    av = PceAny[g.mode == NAME_column ? NAME_sbHDoubleArrow : NAME_sbVDoubleArrow]

    return sendv(sw, NAME_focusCursor, 1, av)
end

# PORT: resizetabslice.c setPointerResizeTableSliceGesture
@pce function setPointerResizeTableSliceGesture(
    g::ResizeTableSliceGesture, ev::EventObj
)::status
    tab = getTableFromEvent(ev)

    if tab !== nothing
        cx, cy = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)
        px, py = ZERO, ZERO                # keep compiler happy

        get_xy_event(ev, ev.receiver, ON, cx, cy)

        if g.mode == NAME_column
            col = TableColumn(getColumnTable(tab, g.column, ON))

            px = add(col.position, col.width)
            py = cy[]
        else
            row = TableRow(getRowTable(tab, g.row, ON))

            py = add(row.position, row.width)
            px = cx[]
        end

        pos = tempObject(GD.ClassPoint, px, py)
        pointerGraphical(ev.receiver, pos)
        considerPreserveObject(pos)

        return SUCCEED
    end

    return FAIL
end

# PORT: resizetabslice.c initiateResizeTableSliceGesture
@pce function initiateResizeTableSliceGesture(
    g::ResizeTableSliceGesture, ev::EventObj
)::status
    setCursorResizeTableSliceGesture(g, ev.window)
    setPointerResizeTableSliceGesture(g, ev)

    return SUCCEED
end

# PORT: resizetabslice.c dragResizeTableSliceGesture
@pce function dragResizeTableSliceGesture(g::ResizeTableSliceGesture, ev::EventObj)::status
    tab = getTableFromEvent(ev)

    if tab !== nothing
        cx, cy = Ref{PceInt}(ZERO), Ref{PceInt}(ZERO)

        get_xy_event(ev, ev.receiver, ON, cx, cy)
        if g.mode == NAME_column
            col = TableColumn(getColumnTable(tab, g.column, ON))
            nw = valInt(cx[]) - valInt(col.position)

            nw = maxPCE(valInt(g.min_size.w), nw)
            sendPCE(tab, NAME_userResizeSlice, col, toInt(nw))
        else
            row = TableRow(getRowTable(tab, g.row, ON))
            nh = valInt(cy[]) - valInt(row.position)

            nh = maxPCE(valInt(g.min_size.h), nh)
            sendPCE(tab, NAME_userResizeSlice, row, toInt(nh))
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: resizetabslice.c terminateResizeTableSliceGesture
@pce function terminateResizeTableSliceGesture(
    g::ResizeTableSliceGesture, ev::EventObj
)::status
    return dragResizeTableSliceGesture(g, ev)
end

# ── class declaration ─────────────────────────────────

# PORT: resizetabslice.c T_initialise as T_initialise_resizetabslice
const T_initialise_resizetabslice = [
    "mode=[{row,column}]", "button=[button_name]", "modifier=[modifier]"
]

# PORT: resizetabslice.c var_resizeGesture as var_resizeGesture_resizetabslice
const var_resizeGesture_resizetabslice = vardecl[
    IV(NAME_mode, "{column,row}", IV_BOTH, NAME_mode, "Resize rows or columns"),
    IV(NAME_row, "int*", IV_GET, NAME_event, "Row we are resizing"),
    IV(NAME_column, "int*", IV_GET, NAME_event, "Column we are resizing"),
    IV(NAME_minSize, "size*", IV_BOTH, NAME_constraint, "Minimum size of the row/column")
]

# PORT: resizetabslice.c send_resizeGesture as send_resizeGesture_resizetabslice
const send_resizeGesture_resizetabslice = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_resizetabslice, initialiseResizeTableSliceGesture,
        DEFAULT, "Create from button and modifier"
    ),
    SM(
        NAME_drag, 1, "event", dragResizeTableSliceGesture,
        NAME_event, "Changes the appropriate edges"
    ),
    SM(
        NAME_initiate, 1, "event", initiateResizeTableSliceGesture,
        NAME_event, "Set cursor and warp pointer"
    ),
    SM(
        NAME_terminate, 1, "event", terminateResizeTableSliceGesture,
        NAME_event, "Equivalent to ->drag"
    ),
    SM(
        NAME_verify, 1, "event", verifyResizeTableSliceGesture,
        NAME_event, "Test margins and set modes"
    )
]

# PORT: resizetabslice.c rc_resizeGesture as rc_resizeGesture_resizetabslice
const rc_resizeGesture_resizetabslice = classvardecl[
    RC(NAME_button, "button_name", "middle", "Active on which button (middle)"),
    RC(NAME_marginFraction, "int", "4", "Cursor must be within 1/fraction from edge"),
    RC(NAME_marginWidth, "int", "15", "Cursor must be within <max> from edge"),
    RC(NAME_minSize, "size", "size(10,10)", "Minimum size of cell")
]

# PORT: resizetabslice.c get_resizeGesture as get_resizeGesture_resizetabslice
const get_resizeGesture_resizetabslice = nothing

# PORT: resizetabslice.c resizeGesture_termnames as resizeGesture_termnames_resizetabslice
const resizeGesture_termnames_resizetabslice = Name[NAME_mode, NAME_button, NAME_modifier]

# PORT: resizetabslice.c resizeGesture_decls as resizeGesture_decls_resizetabslice
const resizeGesture_decls_resizetabslice = ClassDecl(
    var_resizeGesture_resizetabslice,
    send_resizeGesture_resizetabslice,
    get_resizeGesture_resizetabslice,
    rc_resizeGesture_resizetabslice,
    3,
    resizeGesture_termnames_resizetabslice
)

# PORT: resizetabslice.c makeClassResizeTableSliceGesture
@pce function makeClassResizeTableSliceGesture(class::Class)::status
    return declareClass(class, resizeGesture_decls_resizetabslice)
end
