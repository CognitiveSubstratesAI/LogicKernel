# UPSTREAM: swipl-devel packages/xpce/src/fmt/table.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1998-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: table.c initialiseTable
@pce function initialiseTable(tab::Table)::status
    initialiseLayoutManager(tab)

    @assign tab rows newObject(GD.ClassVector)
    @assign tab columns newObject(GD.ClassVector)
    @assign tab current newObject(GD.ClassPoint, ONE, ONE)
    @assign tab area newObject(GD.ClassArea)
    @assign tab changed OFF
    @assign tab width DEFAULT

    obtainClassVariablesObject(tab)

    return SUCCEED
end

# ── ITERATIONS ───────────────────────────────────────────────────────────────────────

# PORT: table.c for_cells_table
"""
`@for_cells_table tab cell code endrowcode`: iterates over the contents of the table, doing
`code` for each cell and `endrowcode` after each row. `row` and `col` hold the current row
and column number.
"""
macro for_cells_table(tab, c, code, endrowcode)
    X = @__MODULE__
    return esc(
        quote
            local _nrows = $X.valInt($tab.rows.size)
            local _roff = $X.valInt($tab.rows.offset) + 1
            for row in _roff:(_nrows + _roff - 1)
                local _trow = $X.TableRow(
                    ($tab.rows.elements::Vector{$X.PceAny})[row - _roff + 1]
                )

                if $X.notNil(_trow)
                    local _ncols = $X.valInt(_trow.size)
                    local _coff = $X.valInt(_trow.offset) + 1
                    for col in _coff:(_ncols + _coff - 1)
                        local $c = $X.TableCell(
                            (_trow.elements::Vector{PceAny})[col - _coff + 1]
                        )

                        if $X.notNil($c) &&
                            $X.valInt($c.column) == col &&
                            $X.valInt($c.row) == row
                            $code
                        end
                    end
                end
                $endrowcode
            end
        end
    )
end

# NOTE: This method may only be used after all columns have been established!
# RedrawRulesTable() is ok as this is done after compute, which establishes all column
# objects.

# PORT: table.c for_displayed_cells_table
macro for_displayed_cells_table(tab, c, code, endrowcode)
    X = @__MODULE__
    return esc(
        quote
            local _nrows = $X.valInt($tab.rows.size)
            local _roff = $X.valInt($tab.rows.offset) + 1
            local _cvoff = $X.valInt($tab.columns.offset) + 1
            for row in _roff:(_nrows + _roff - 1)
                local _trow = $X.TableRow(
                    ($tab.rows.elements::Vector{$X.PceAny})[row - _roff + 1]
                )

                if $X.notNil(_trow) && _trow.displayed == $X.ON
                    local _ncols = $X.valInt(_trow.size)
                    local _coff = $X.valInt(_trow.offset) + 1
                    for col in _coff:(_ncols + _coff - 1)
                        local _tcol = $X.TableColumn(
                            ($tab.columns.elements::Vector{$X.PceAny})[col - _cvoff + 1]
                        )
                        if $X.notNil(_tcol) && _tcol.displayed == $X.ON
                            local $c = $X.TableCell(
                                (_trow.elements::Vector{PceAny})[col - _coff + 1]
                            )

                            if $X.notNil($c) &&
                                $X.valInt($c.column) == col &&
                                $X.valInt($c.row) == row
                                $code
                            end
                        end
                    end
                end
                $endrowcode
            end
        end
    )
end

# PORT: table.c for_rows_table
macro for_rows_table(tab, r, code)
    X = @__MODULE__
    return esc(
        quote
            local _nrows = $X.valInt($tab.rows.size)
            local _roff = $X.valInt($tab.rows.offset) + 1
            for crow in _roff:(_nrows + _roff - 1)
                local $r = $X.TableRow(
                    ($tab.rows.elements::Vector{$X.PceAny})[crow - _roff + 1]
                )
                # DIVERGES: @nil is passed over, forced: it has none of a row's slots here
                if $X.notNil($r)
                    $code
                end
            end
        end
    )
end

# PORT: table.c for_cols_table
"To be used inside `@for_rows_table`: as in C the first column is the `_roff` of the rows."
macro for_cols_table(tab, c, code)
    X = @__MODULE__
    return esc(
        quote
            local _ncols = $X.valInt($tab.columns.size)
            local _coff = $X.valInt($tab.columns.offset) + 1
            # DIVERGES: not before the first element, forced: there is nothing to read here
            for ccol in max(_roff, _coff):(_ncols + _coff - 1)
                local $c = $X.TableColumn(
                    ($tab.columns.elements::Vector{$X.PceAny})[ccol - _coff + 1]
                )
                # DIVERGES: @nil is passed over, as in @for_rows_table
                if $X.notNil($c)
                    $code
                end
            end
        end
    )
end

# PORT: table.c table_of_cell as table_of_cell_table
@pce function table_of_cell_table(cell::TableCell)::Union{Nothing, Table}
    tab = cell.layout_manager

    isNil(tab) && return nothing

    return tab
end

# ── PARTS ────────────────────────────────────────────────────────────────────────────

# PORT: table.c getRowTable
@pce function getRowTable(tab::Table, y::PceAny, create::BoolObj)::Union{Nothing, TableRow}
    if isInteger(y)
        row = getElementVector(tab.rows, y)

        row !== nothing && isNil(row) && (row = nothing)

        if row === nothing && create == ON
            row = newObject(GD.ClassTableRow)
            elementVector(tab.rows, y, row)
            r = TableRow(row)
            @assign r table tab
            @assign r index y
        end

        return row
    end

    return findNamedSlice(tab.rows, y)
end

# PORT: table.c getColumnTable
@pce function getColumnTable(
    tab::Table, x::PceAny, create::BoolObj
)::Union{Nothing, TableColumn}
    if isInteger(x)
        col = getElementVector(tab.columns, x)

        col !== nothing && isNil(col) && (col = nothing)

        if col === nothing && create == ON
            col = newObject(GD.ClassTableColumn)
            elementVector(tab.columns, x, col)
            c = TableColumn(col)
            @assign c table tab
            @assign c index x
        end

        return col
    end

    return findNamedSlice(tab.columns, x)
end

# PORT: table.c getCellTable
@pce function getCellTable(tab::Table, x::PceAny, y::PceAny)::Union{Nothing, TableCell}
    row = getRowTable(tab, y, OFF)

    if row !== nothing && notNil(row)
        cell::PceAny = nothing

        if isInteger(x)
            cell = getElementVector(row, x)
        else
            col = getColumnTable(tab, x, OFF)
            col !== nothing && (cell = getElementVector(row, col.index))
        end

        cell !== nothing && notNil(cell) && return cell
    end

    return nothing
end

# ── BUILDING ─────────────────────────────────────────────────────────────────────────

# PORT: table.c table_row_range
@pce function table_row_range(tab::Table, ymin::Ref{Int}, ymax::Ref{Int})::Nothing
    rows = tab.rows

    ymin[] = valInt(getLowIndexVector(rows))
    ymax[] = valInt(getHighIndexVector(rows))
    return nothing
end

# PORT: table.c table_column_range
@pce function table_column_range(tab::Table, xmin::Ref{Int}, xmax::Ref{Int})::Nothing
    rows = tab.rows
    low = high = 0
    ymin, ymax = Ref(0), Ref(0)
    first = true

    table_row_range(tab, ymin, ymax)

    for y in ymin[]:ymax[]
        row = getElementVector(rows, toInt(y))

        if row !== nothing && notNil(row)
            l = valInt(getLowIndexVector(row))
            h = valInt(getHighIndexVector(row))

            if first
                low = l
                high = h
                first = false
            else
                low = min(low, l)
                high = max(high, h)
            end
        end
    end

    xmin[] = low
    xmax[] = high
    return nothing
end

# PORT: table.c getColumnRangeTable
@pce function getColumnRangeTable(tab::Table)::Union{Nothing, PceTuple}
    cmin, cmax = Ref(0), Ref(0)

    table_column_range(tab, cmin, cmax)

    return answerObject(GD.ClassTuple, toInt(cmin[]), toInt(cmax[]))
end

# PORT: table.c getRowRangeTable
@pce function getRowRangeTable(tab::Table)::Union{Nothing, PceTuple}
    rmin, rmax = Ref(0), Ref(0)

    table_row_range(tab, rmin, rmax)

    return answerObject(GD.ClassTuple, toInt(rmin[]), toInt(rmax[]))
end

# PORT: table.c appendTable
@pce function appendTable(tab::Table, cell::TableCell, x::PceInt, y::PceInt)::status
    cspan = valInt(cell.col_span)
    rspan = valInt(cell.row_span)

    isDefault(x) && (x = tab.current.x)
    isDefault(y) && (y = tab.current.y)

    if notNil(tab.device) && notNil(cell.image)
        sendPCE(tab.device, NAME_display, cell.image)
    end

    @assign cell layout_manager tab
    @assign cell column x
    @assign cell row y

    for dy in 0:(rspan - 1)
        cy = toInt(valInt(y) + dy)
        row = getRowTable(tab, cy, ON)

        for dx in 0:(cspan - 1)
            cx = toInt(valInt(x) + dx)

            cellTableRow(row, cx, cell)
        end
    end

    advance_table(tab)
    requestComputeLayoutManager(tab, DEFAULT)

    return changedTable(tab)
end

# PORT: table.c nextRowTable
@pce function nextRowTable(tab::Table, end_group::BoolObj)::status
    if end_group == ON
        r = getRowTable(tab, tab.current.y, ON)

        sendPCE(r, NAME_endGroup, ON)
    end

    @assign tab.current x ONE
    @assign tab.current y add(tab.current.y, ONE)
    advance_table(tab)

    return SUCCEED
end

# PORT: table.c advance_table
"""
advance_table() skips over spanned cells to find the first free location (starting from the
current) in the table
"""
@pce function advance_table(tab::Table)::Nothing
    c = tab.current
    row = getRowTable(tab, c.y, ON)

    if row !== nothing
        cx = valInt(c.x)

        while getCellTableRow(row, toInt(cx)) !== nothing
            cx += 1
        end

        @assign c x toInt(cx)
    end
    return nothing
end

# PORT: table.c removeCellImageTable
"""
Big question is what to do with the graphicals. The ideal is to leave this to the
incremental garbage collector, but graphicals use many cyclic structures, which are not
handled correctly by the garbage collector. For now we will destroy them if they are not
locked.
"""
@pce function removeCellImageTable(tab::Table, cell::TableCell, keep::BoolObj)::status
    gr = cell.image

    if notNil(gr)
        DeviceGraphical(gr, NIL)
        if keep != ON && !onFlag(gr, F_PROTECTED | F_LOCKED | F_FREED)
            qadSendv(gr, NAME_destroy, 0, PceAny[])
        end
    end

    return SUCCEED
end

# PORT: table.c deleteCellTable
@pce function deleteCellTable(tab::Table, cell::TableCell, keep::BoolObj)::status
    if EQ(cell.layout_manager, tab)
        tx = valInt(cell.column) + valInt(cell.col_span)
        ty = valInt(cell.row) + valInt(cell.row_span)

        addCodeReference(cell)
        removeCellImageTable(tab, cell, keep)

        for y in valInt(cell.row):(ty - 1)
            row = getRowTable(tab, toInt(y), OFF)

            if row !== nothing
                for x in valInt(cell.column):(tx - 1)
                    elementVector(row, toInt(x), NIL)
                end
            end
        end

        @assign cell layout_manager NIL
        delCodeReference(cell)

        changedTable(tab)
        requestComputeLayoutManager(tab, DEFAULT)
    end

    return SUCCEED
end

# ── INSERT/DELETE ROW/COLUMN ─────────────────────────────────────────────────────────

# Delete a row/column. Shift the cells, updating their X/Y coordinate. Cells spanning the
# deleted row/column span a row/column less after the deletion, so they span the same columns.

# PORT: table.c deleteRowTable
@pce function deleteRowTable(tab::Table, row::TableRow, keep::BoolObj)::status
    rown = valInt(row.index)
    rmin, rmax = Ref(0), Ref(0)

    table_row_range(tab, rmin, rmax)
    # deal with cells spanned over this row
    @for_vector_i row e i begin
        cell = TableCell(e)
        if notNil(cell) && i == valInt(cell.column)
            addCodeReference(cell)
            if cell.row_span != ONE
                cell.row == row.index && @assign cell row inc(cell.row)
                @assign cell row_span dec(cell.row_span)
            elseif cell.row == row.index && notNil(cell.image)
                removeCellImageTable(tab, cell, keep)
            end
            freeObject(cell)
            delCodeReference(cell)
        end
    end

    @assign row table NIL                                  # detach to avoid recursion!

    # delete the row itself
    for i in rown:rmax[]
        r2 = getRowTable(tab, toInt(i + 1), OFF)

        if r2 !== nothing
            indexTableRow(r2, toInt(i))
            elementVector(tab.rows, toInt(i), r2)
        else
            elementVector(tab.rows, toInt(i), NIL)
        end
    end

    # decrement the row-range
    rangeVector(tab.rows, DEFAULT, toInt(rmax[] - 1))

    changedTable(tab)
    return requestComputeLayoutManager(tab, DEFAULT)
end

# PORT: table.c deleteColumnTable
@pce function deleteColumnTable(tab::Table, col::TableColumn, keep::BoolObj)::status
    coln = valInt(col.index)
    rmin, rmax = Ref(0), Ref(0)

    table_row_range(tab, rmin, rmax)
    cmax = valInt(getHighIndexVector(tab.columns))

    # update the rows
    for y in rmin[]:rmax[]
        row = getRowTable(tab, toInt(y), OFF)

        if row !== nothing
            xmax = valInt(getHighIndexVector(row))

            cell = getCellTableRow(row, col.index)
            if cell !== nothing && cell.row == toInt(y)
                if cell.col_span != ONE
                    cell.column == col.index && @assign cell column inc(cell.column)
                    @assign cell col_span dec(cell.col_span)
                elseif cell.column == col.index && notNil(cell.image)
                    !isFreeingObj(col) && elementVector(col, toInt(y), cell)

                    removeCellImageTable(tab, cell, keep)
                end
            end

            for x in coln:xmax
                cell = getCellTableRow(row, toInt(x + 1))
                if cell !== nothing
                    cell.column == toInt(x + 1) && @assign cell column toInt(x)
                    elementVector(row, toInt(x), cell)
                else
                    elementVector(row, toInt(x), NIL)
                end
            end

            xmax >= coln && rangeVector(row, DEFAULT, toInt(xmax - 1))
        end
    end

    @assign col table NIL                                  # detach to avoid recursion!

    # remove from tab->columns
    for x in coln:(cmax - 1)
        e = getElementVector(tab.columns, toInt(x + 1))

        if e !== nothing
            c2 = TableColumn(e)
            # DIVERGES: @nil gets no index, forced: it has no such slot here
            notNil(c2) && @assign c2 index toInt(x)
            elementVector(tab.columns, toInt(x), c2)
        else
            elementVector(tab.columns, toInt(x), NIL)
        end
    end
    rangeVector(tab.columns, DEFAULT, toInt(cmax - 1))

    changedTable(tab)
    return requestComputeLayoutManager(tab, DEFAULT)
end

# PORT: table.c deleteTable
@pce function deleteTable(tab::Table, obj::PceAny, keep::BoolObj)::status
    instanceOfObject(obj, GD.ClassTableCell) && return deleteCellTable(tab, obj, keep)
    instanceOfObject(obj, GD.ClassTableRow) && return deleteRowTable(tab, obj, keep)
    instanceOfObject(obj, GD.ClassTableColumn) && return deleteColumnTable(tab, obj, keep)

    return FAIL
end

# PORT: table.c deleteRowsTable
"""
This one uses a different algorithm if the full table is deleted, as a partial delete
requires a lot of work to deal properly with spanning.
"""
@pce function deleteRowsTable(
    tab::Table, from::PceInt, to::PceInt, keep::BoolObj
)::status
    rmin, rmax = Ref(0), Ref(0)

    table_row_range(tab, rmin, rmax)
    f = isDefault(from) ? rmin[] : max(rmin[], valInt(from))
    t = isDefault(to) ? rmax[] : min(rmax[], valInt(to))

    if f == rmin[] && t == rmax[]                          # full delete
        for y in rmin[]:rmax[]
            r = getRowTable(tab, toInt(y), OFF)

            if r !== nothing
                @for_vector_i r e i begin
                    cell = TableCell(e)
                    if notNil(cell) &&
                        i == valInt(cell.column) &&
                        cell.row == r.index &&
                        notNil(cell.image)
                        addCodeReference(cell)
                        removeCellImageTable(tab, cell, keep)
                        freeObject(cell)
                        delCodeReference(cell)
                    end
                end
                @assign r table NIL
                freeObject(r)
            end
        end

        clearVector(tab.rows)
        setPoint(tab.current, ONE, ONE)

        changedTable(tab)

        return requestComputeLayoutManager(tab, DEFAULT)
    else                                                   # partial delete
        for y in t:-1:f
            r = getRowTable(tab, toInt(y), OFF)

            r !== nothing && deleteRowTable(tab, r, keep)
        end

        return setPoint(tab.current, ONE, toInt(f))
    end
end

# PORT: table.c insertRowTable
@pce function insertRowTable(tab::Table, at::PceInt, newrow::TableRow)::status
    ymin, ymax = Ref(0), Ref(0)
    here = valInt(at)

    table_row_range(tab, ymin, ymax)
    for y in ymax[]:-1:here
        r2 = getRowTable(tab, toInt(y), OFF)

        if r2 !== nothing
            indexTableRow(r2, toInt(y + 1))
            elementVector(tab.rows, toInt(y + 1), r2)
        else
            elementVector(tab.rows, toInt(y + 1), NIL)
        end
    end

    elementVector(tab.rows, at, NIL)
    if isDefault(newrow)
        newrow = TableRow(getPCE(tab, NAME_row, at, ON))
    else
        elementVector(tab.rows, at, newrow)
        @assign newrow table tab
        @assign newrow index at
        indexTableRow(newrow, at)

        @for_vector newrow e begin
            cell = TableCell(e)
            if notNil(cell)
                @assign cell layout_manager tab
                @assign cell row at

                if notNil(tab.device) &&
                    notNil(cell.image) &&
                    cell.image.device != tab.device
                    sendPCE(tab.device, NAME_display, cell.image)
                end
            end
        end
    end

    movedrow = getRowTable(tab, toInt(here + 1), OFF)
    if movedrow !== nothing
        @for_vector_i movedrow e i begin
            cell = TableCell(e)
            # DIVERGES: @nil is passed over, forced: it has none of a cell's slots here
            if notNil(cell) &&
                cell.row_span != ONE &&
                cell.column == toInt(i) &&
                valInt(cell.row) < here
                @assign cell row_span inc(cell.row_span)

                x = i
                while x < i + valInt(cell.col_span)
                    cellTableRow(newrow, toInt(x), cell)
                    x += 1
                end
            end
        end
    end

    changedTable(tab)
    return requestComputeLayoutManager(tab, DEFAULT)
end

# PORT: table.c insertColumnTable
@pce function insertColumnTable(tab::Table, at::PceInt, new_::TableColumn)::status
    ymin, ymax = Ref(0), Ref(0)
    here = valInt(at)

    table_row_range(tab, ymin, ymax)
    cmax = valInt(getHighIndexVector(tab.columns))

    # make room in row structures
    for y in ymin[]:ymax[]
        row = getRowTable(tab, toInt(y), OFF)

        if row !== nothing
            xmax = valInt(getHighIndexVector(row))

            for x in xmax:-1:here
                cell = getCellTableRow(row, toInt(x))

                if cell !== nothing
                    if cell.column == toInt(x) && cell.row == toInt(y)
                        @assign cell column toInt(x + 1)
                    end
                    elementVector(row, toInt(x + 1), cell)
                else
                    elementVector(row, toInt(x + 1), NIL)
                end
            end

            elementVector(row, at, NIL)
        end
    end

    # update tab<-columns
    for x in cmax:-1:here
        e = getElementVector(tab.columns, toInt(x))

        # DIVERGES: @nil gets no index, forced: it has no such slot here
        if e !== nothing && notNil(e)
            col = TableColumn(e)
            @assign col index toInt(x + 1)
        else
            e = NIL
        end

        elementVector(tab.columns, toInt(x + 1), e)
    end

    # fix spanned cells
    for y in ymin[]:ymax[]
        row = getRowTable(tab, toInt(y), OFF)

        if row !== nothing
            cell = getCellTableRow(row, toInt(here + 1))

            if cell !== nothing &&
                cell.col_span != ONE &&
                cell.row == toInt(y) &&
                valInt(cell.column) < here
                @assign cell col_span inc(cell.col_span)

                y2 = y
                while y2 < y + valInt(cell.row_span)
                    r2 = getRowTable(tab, toInt(y2), ON)

                    @DEBUG NAME_colSpan Cprintf(
                        "Copying spanned cell to %s %d\n", pp(at), y2
                    )

                    cellTableRow(r2, at, cell)
                    y2 += 1
                end
            end
        end
    end

    # make room and insert a new column
    elementVector(tab.columns, at, NIL)
    if isDefault(new_)
        getColumnTable(tab, at, ON)
    else
        elementVector(tab.columns, at, new_)
        @assign new_ table tab
        @assign new_ index at

        @for_vector_i new_ e i begin
            cell = TableCell(e)
            if notNil(cell)
                appendTable(tab, cell, at, toInt(i))
                elementVector(new_, toInt(i), NIL)
            end
        end
        clearVector(new_)
    end

    changedTable(tab)
    return requestComputeLayoutManager(tab, DEFAULT)
end

# ── SORTING ──────────────────────────────────────────────────────────────────────────

# PORT: table.c sortRowsTable
"""
Sort a range of rows in the table:

(1) Sort the underlying row-structures.
"""
@pce function sortRowsTable(tab::Table, cmp::Code, from::PceInt, to::PceInt)::status
    rows = tab.rows
    ymin_, ymax_ = Ref(0), Ref(0)

    table_row_range(tab, ymin_, ymax_)                     # determine row-range
    ymin, ymax = ymin_[], ymax_[]
    notDefault(from) && (ymin = max(ymin, valInt(from)))
    notDefault(to) && (ymax = min(ymax, valInt(to)))
    ymax <= ymin && return SUCCEED

    for y in ymin:ymax                                     # check row-spanned references
        r = getRowTable(tab, toInt(y), OFF)

        if r !== nothing
            @for_vector r e begin
                cell = TableCell(e)
                notNil(cell) && cell.row != r.index && errorPce(tab, NAME_spannedRow, cell)
            end
        end
    end

    sendPCE(rows, NAME_sort, cmp, toInt(ymin), toInt(ymax))

    for y in ymin:ymax                                     # correct row-offsets
        r = getRowTable(tab, toInt(y), OFF)

        if r !== nothing
            @assign r index toInt(y)

            @for_vector r e begin
                cell = TableCell(e)
                notNil(cell) && @assign cell row r.index
            end
        end
    end

    changedTable(tab)
    return requestComputeLayoutManager(tab, DEFAULT)
end

# ── SELECTION ────────────────────────────────────────────────────────────────────────

# PORT: table.c clearSelectionTable
@pce function clearSelectionTable(tab::Table)::status
    @for_cells_table(
        tab,
        cell,
        begin
            cell.selected == ON && sendPCE(cell, NAME_selected, OFF)
        end,
        nothing
    )

    return SUCCEED
end

# PORT: table.c selectTable
@pce function selectTable(tab::Table, selection::PceAny)::status
    if instanceOfObject(selection, GD.ClassChain)
        ch = Chain(selection)
        rval = SUCCEED

        @for_cell cell ch begin
            selectTable(tab, cell.value) || (rval = FAIL)
        end

        return rval
    elseif isNil(selection)
        return SUCCEED
    else
        return sendPCE(selection, NAME_selected, ON)
    end
end

# PORT: table.c selectionTable
@pce function selectionTable(tab::Table, selection::PceAny)::status
    clearSelectionTable(tab)

    return selectTable(tab, selection)
end

# PORT: table.c getSelectionTable
@pce function getSelectionTable(tab::Table)::Union{Nothing, Chain}
    rval::PceAny = nothing

    @for_cells_table(
        tab,
        cell,
        begin
            if cell.selected == ON
                if rval === nothing
                    rval = answerObject(GD.ClassChain, cell)
                else
                    appendChain(rval, cell)
                end
            end
        end,
        nothing
    )

    return rval
end

# ── EVENT ────────────────────────────────────────────────────────────────────────────

# PORT: table.c getCellFromPositionTable
@pce function getCellFromPositionTable(
    tab::Table, pos::PceAny, onborder::BoolObj
)::PceAny
    if instanceOfObject(pos, GD.ClassPoint)
        pt = Point(pos)
    elseif notNil(tab.device)
        pt = getPositionEvent(pos, tab.device)
    else
        return nothing
    end

    ComputeLayoutManager(tab)                              # make sure it is up-to-date

    x = valInt(pt.x)
    y = valInt(pt.y)

    if onborder == ON                                      # X/Y tolerance
        tx = valInt(tab.cell_spacing.w)
        ty = valInt(tab.cell_spacing.h)

        tx > 0 && (tx = (tx + 1) ÷ 2)
        ty > 0 && (ty = (ty + 1) ÷ 2)
    else
        tx = ty = 0
    end

    @for_rows_table tab row begin
        ry = valInt(row.position)
        rh = valInt(row.width)

        if ry - ty < y && ry + rh + ty >= y
            @for_cols_table tab col begin
                cx = valInt(col.position)
                cw = valInt(col.width)

                if cx - tx < x && cx + cw + tx >= x
                    c = getCellTableRow(row, col.index)
                    c !== nothing && return c
                    return answerObject(GD.ClassPoint, col.index, row.index)
                end
            end
        end
    end

    return nothing
end

# PORT: table.c getCellsInRegionTable
@pce function getCellsInRegionTable(tab::Table, reg::Area)::Union{Nothing, Chain}
    minx = valInt(reg.x)
    maxx = minx + valInt(reg.w)
    miny = valInt(reg.y)
    maxy = miny + valInt(reg.h)
    rval = answerObject(GD.ClassChain)

    maxx < minx && ((maxx, minx) = (minx, maxx))
    maxy < miny && ((maxy, miny) = (miny, maxy))

    for y in miny:(maxy - 1)
        row = getRowTable(tab, toInt(y), OFF)

        if row !== nothing
            for x in minx:(maxx - 1)
                cell = getCellTableRow(row, toInt(x))

                if cell !== nothing && cell.column == toInt(x) && cell.row == toInt(y)
                    appendChain(rval, cell)
                end
            end
        end
    end

    return rval
end

# PORT: table.c userResizeSliceTable
@pce function userResizeSliceTable(tab::Table, slice::TableSlice, size::PceInt)::status
    if instanceOfObject(slice, GD.ClassTableColumn)
        xmin, xmax = Ref(0), Ref(0)

        table_column_range(tab, xmin, xmax)
        if valInt(slice.index) >= xmax[]
            tabw = valInt(size) + valInt(slice.position)

            sendPCE(tab, NAME_width, toInt(tabw))
        else
            for i in xmin[]:xmax[]
                col = getColumnTable(tab, toInt(i), OFF)

                col !== nothing &&
                    @assign col fixed (i <= valInt(slice.index) ? ON : OFF)
            end

            sendPCE(slice, NAME_width, size)
        end
    else
        ymin, ymax = Ref(0), Ref(0)

        table_row_range(tab, ymin, ymax)
        if valInt(slice.index) >= ymax[]
            tabh = valInt(size) + valInt(slice.position)

            sendPCE(tab, NAME_height, toInt(tabh))
        else
            sendPCE(slice, NAME_height, size)
        end
    end

    return SUCCEED
end

# ── LAYOUT ───────────────────────────────────────────────────────────────────────────

# PORT: table.c changedTable
@pce function changedTable(tab::Table)::status
    @assign tab changed ON

    if notNil(tab.device)
        a = tab.area

        changedImageGraphical(tab.device, a.x, a.y, a.w, a.h)
    end

    return SUCCEED
end

# Computing the table layout. This process consists of the following stages:
#
#   # Determine row/column-dimensions
#   In the first phase, the dimensions of the individual rows and columns is computed, *only*
#   considering non-spanned cells.
#
#   # Resolve spanning cells
#   This two considers rows and columns in separate and similar stages. We first collect all
#   spanning cells. Then, we sort them to increasing number of spanned rows/columns. Then we
#   resolve each of the cells in turn, only making columns/cells wider. Currently, the space
#   is spread equally over the affected rows/columns.

# PORT: table.c span
@pce function span(cell::TableCell, which::Name)::Int
    return valInt(which == NAME_colSpan ? cell.col_span : cell.row_span)
end

# PORT: table.c addSpannedCell
@pce function addSpannedCell(rval::Ref{PceAny}, tc::TableCell, which::Name)::Nothing
    if rval[] === nothing
        rval[] = answerObject(GD.ClassChain, tc)
    else
        ch = Chain(rval[])
        myspan = span(tc, which)

        @for_cell cell ch begin
            if span(cell.value, which) > myspan
                insertBeforeChain(ch, tc, cell.value)
                return nothing
            end
        end
        appendChain(ch, tc)
    end
    return nothing
end

# PORT: table.c getSpannedCellsTable
"""
Return a chain holding all col/row spanning cells in ascending order; `which` is one of
NAME_rowSpan or NAME_colSpan
"""
@pce function getSpannedCellsTable(tab::Table, which::Name)::Union{Nothing, Chain}
    rval = Ref{PceAny}(nothing)

    @for_cells_table(
        tab,
        c,
        begin
            span(c, which) > 1 && addSpannedCell(rval, c, which)
        end,
        nothing
    )

    return rval[]
end

# PORT: table.c slice_stretchability
@pce function slice_stretchability(slice::TableSlice, s::stretch)::Nothing
    if notNil(slice.rubber)
        r = slice.rubber

        s.ideal = isDefault(r.natural) ? valInt(slice.width) : valInt(r.natural)
        s.minimum = isNil(r.minimum) ? 0 : valInt(r.minimum)
        s.maximum = isNil(r.maximum) ? INT_MAX : valInt(r.maximum)
        s.stretch = valInt(r.stretch)
        s.shrink = valInt(r.shrink)
    else
        s.ideal = valInt(slice.width)
        s.minimum = s.ideal
        s.maximum = INT_MAX
        s.stretch = 100
        s.shrink = 0
    end

    slice.fixed == ON && (s.stretch = s.shrink = 0)        # how to interact with <-rubber
    return nothing
end

# PORT: table.c cell_stretchability
"C's valInt(@nil) is 0: the address, read as a double, is less than 1."
@pce function cell_stretchability(cell::TableCell, which::Name, s::stretch)::Nothing
    if notNil(cell.image)
        px, py = Ref(0), Ref(0)

        table_cell_padding(cell, px, py)

        if which == NAME_column
            s.ideal = valInt(cell.image.area.w) + 2 * px[]
        else
            s.ideal = valInt(cell.image.area.h) + 2 * py[]
        end

        s.minimum = s.ideal
        s.maximum = INT_MAX
        s.stretch = 100
        s.shrink = 0
    end

    r = which == NAME_column ? cell.hrubber : cell.vrubber

    if notNil(r)
        notDefault(r.natural) && (s.ideal = valInt(r.natural))
        notDefault(r.minimum) && (s.minimum = isNil(r.minimum) ? 0 : valInt(r.minimum))
        notDefault(r.maximum) && (s.maximum = isNil(r.maximum) ? 0 : valInt(r.maximum))
        s.stretch = valInt(r.stretch)
        s.shrink = valInt(r.shrink)
    end
    return nothing
end

# PORT: table.c stretch_table_slices
"""
`v` is the <-rows or <-columns of the table, `from` and `span` the range, `into` the desired
total width, `spacing` the desired distance between slices; `always`: do not negotiate.
"""
@pce function stretch_table_slices(
    tab::Table, v::PceVector, from::Int, span::Int, into::stretch, spacing::Int, always::Int
)::Nothing
    to = from + span
    stretches = [stretch() for _ in 1:span]
    nslices = 0
    joined = stretch()
    maxshrink = 0
    maxstretch = 0

    for i in from:(to - 1)
        e = getElementVector(v, toInt(i))

        if e !== nothing && notNil(e) && TableSlice(e).displayed == ON
            s = stretches[i - from + 1]
            slice_stretchability(e, s)
            maxshrink = max(maxshrink, s.shrink)
            maxstretch = max(maxstretch, s.stretch)
            nslices += 1
        end
    end

    nslices == 0 && return nothing

    if always != 0 && (maxshrink == 0 || maxstretch == 0)
        for i in from:(to - 1)
            s = stretches[i - from + 1]

            maxstretch == 0 && (s.stretch = 1)
            maxshrink == 0 && (s.shrink = 1)
        end
    end

    @DEBUG NAME_table begin
        Cprintf(
            "%s: Stretching %d slices from %d into %d+%d-%d\n",
            pp(tab), nslices, from, into.ideal, into.stretch, into.shrink
        )
        for i in from:(to - 1)
            s = stretches[i - from + 1]
            Cprintf("\tcol %d: %d-%d+%d\n", i, s.ideal, s.shrink, s.stretch)
        end
    end

    tmp = [stretch(), into]                                # into is only read
    sum_stretches(stretches, nslices, tmp[1])
    join_stretches(tmp, 2, joined)

    @DEBUG NAME_table Cprintf(
        "Summed = %d+%d-%d, joined = %d+%d-%d\n",
        tmp[1].ideal, tmp[1].stretch, tmp[1].shrink,
        joined.ideal, joined.stretch, joined.shrink
    )

    ngaps = nslices - 1
    width = joined.ideal - ngaps * spacing

    distribute_stretches(stretches, nslices, width)

    for i in from:(to - 1)
        slice = getElementVector(v, toInt(i))

        if slice !== nothing && notNil(slice) && TableSlice(slice).displayed == ON
            av = PceAny[slice, toInt(stretches[i - from + 1].size)]

            if instanceOfObject(slice, GD.ClassTableColumn)
                sel = NAME_stretchedColumn
            else
                sel = NAME_stretchedRow
            end

            qadSendv(tab, sel, 2, av)
        end
    end
    return nothing
end

# PORT: table.c stretchedSliceTable
@pce function stretchedSliceTable(tab::Table, slice::TableSlice, width::PceInt)::status
    @assign slice width width

    return SUCCEED
end

# PORT: table.c stretchColsSpannedCell
@pce function stretchColsSpannedCell(cell::TableCell)::Nothing
    if notNil(cell.image)
        x = valInt(cell.column)
        span = valInt(cell.col_span)
        tab = Table(cell.layout_manager)
        colspacing = valInt(tab.cell_spacing.w)
        s = stretch()

        cell_stretchability(cell, NAME_column, s)

        stretch_table_slices(tab, tab.columns, x, span, s, colspacing, 0)
    end
    return nothing
end

# PORT: table.c stretchRowsSpannedCell
@pce function stretchRowsSpannedCell(cell::TableCell)::Nothing
    if notNil(cell.image)
        y = valInt(cell.row)
        span = valInt(cell.row_span)
        tab = Table(cell.layout_manager)
        rowspacing = valInt(tab.cell_spacing.w)
        s = stretch()

        cell_stretchability(cell, NAME_row, s)

        stretch_table_slices(tab, tab.rows, y, span, s, rowspacing, 0)
    end
    return nothing
end

# PORT: table.c computeRowsTable
@pce function computeRowsTable(tab::Table)::status
    ymin, ymax = Ref(0), Ref(0)
    rowspacing = valInt(tab.cell_spacing.h)
    tborder, bborder = Ref(0), Ref(0)

    frame_border(tab, tborder, nothing, bborder, nothing)
    table_row_range(tab, ymin, ymax)

    for y in ymin[]:ymax[]
        row = getRowTable(tab, toInt(y), OFF)

        row !== nothing && row.fixed != ON && sendPCE(row, NAME_compute)
    end

    spanned = getSpannedCellsTable(tab, NAME_rowSpan)
    if spanned !== nothing
        @for_cell cell spanned begin
            stretchRowsSpannedCell(cell.value)
        end
        freeObject(spanned)
    end

    cy = tborder[] + max(0, rowspacing)
    for y in ymin[]:ymax[]
        row = getRowTable(tab, toInt(y), OFF)

        if row !== nothing && row.width != ZERO && row.displayed == ON
            if cy != valInt(row.position)
                changedTable(tab)
                @assign row position toInt(cy)
            end

            cy += valInt(row.width) + rowspacing
        end
    end
    cy += bborder[]
    rowspacing < 0 && (cy -= rowspacing)

    if cy != valInt(tab.area.h)
        changedTable(tab)
        @assign tab.area h toInt(cy)
    end

    return SUCCEED
end

# PORT: table.c computeColsTable
@pce function computeColsTable(tab::Table)::status
    xmin, xmax = Ref(0), Ref(0)
    colspacing = valInt(tab.cell_spacing.w)
    lborder, rborder = Ref(0), Ref(0)

    frame_border(tab, nothing, rborder, nothing, lborder)
    table_column_range(tab, xmin, xmax)

    for x in xmin[]:xmax[]
        col = getColumnTable(tab, toInt(x), ON)

        col !== nothing && col.fixed != ON && sendPCE(col, NAME_compute)
    end

    if notDefault(tab.width)
        wc = valInt(tab.width) - lborder[] - rborder[] - 2 * colspacing
        s = stretch(wc, wc, wc, 0, 0, 0)

        stretch_table_slices(
            tab,
            tab.columns,                                   # column vector
            xmin[],                                        # first column
            xmax[] - xmin[] + 1,                           # last column
            s,                                             # width to distribute
            colspacing,                                    # distance between columns
            1                                              # force alignment
        )
    end

    spanned = getSpannedCellsTable(tab, NAME_colSpan)
    if spanned !== nothing && isDefault(tab.width)         # TBD: When to negotiate?
        @for_cell cell spanned begin
            stretchColsSpannedCell(cell.value)
        end
        freeObject(spanned)
    end

    cx = lborder[] + max(0, colspacing)
    for x in xmin[]:xmax[]
        col = getColumnTable(tab, toInt(x), ON)

        if col.displayed == ON
            if cx != valInt(col.position)
                changedTable(tab)
                @assign col position toInt(cx)
            end
            cx += valInt(col.width) + colspacing
        end
    end
    cx += rborder[]
    colspacing < 0 && (cx -= colspacing)

    if cx != valInt(tab.area.w)
        changedTable(tab)
        @assign tab.area w toInt(cx)
    end

    return SUCCEED
end

# PORT: table.c computeTable
@pce function computeTable(tab::Table)::status
    if notNil(tab.request_compute)
        a = Area(static_instance(slotcount(Area)))         # C: a struct on the stack
        a.class = tab.area.class
        a.x, a.y, a.w, a.h = tab.area.x, tab.area.y, tab.area.w, tab.area.h

        @assign tab request_compute NAME_computing

        computeColsTable(tab)
        computeRowsTable(tab)

        if tab.changed == ON
            dev = tab.device

            if notNil(dev) && tab.border != ZERO
                unionNormalisedArea(a, tab.area)
                @DEBUG NAME_table Cprintf(
                    "Changed %d %d %d %d\n",
                    valInt(a.x), valInt(a.y), valInt(a.w), valInt(a.h)
                )
                changedImageGraphical(dev, a.x, a.y, a.w, a.h)
            end

            @assign tab changed OFF
        end

        placeCellsTable(tab)

        @assign tab request_compute NIL
    end

    return SUCCEED
end

# PORT: table.c computeBoundingBoxTable
@pce function computeBoundingBoxTable(tab::Table)::status
    notNil(tab.device) && copyArea(tab.device.area, tab.area)

    return SUCCEED
end

# PORT: table.c placeCellsTable
@pce function placeCellsTable(tab::Table)::status
    ymin = valInt(getLowIndexVector(tab.rows))
    ymax = valInt(getHighIndexVector(tab.rows))
    xmin = valInt(getLowIndexVector(tab.columns))
    xmax = valInt(getHighIndexVector(tab.columns))

    for y in ymin:ymax
        row = getRowTable(tab, toInt(y), OFF)

        if row !== nothing
            for x in xmin:xmax
                cell = getCellTableRow(row, toInt(x))
                col = getColumnTable(tab, toInt(x), OFF)

                if cell !== nothing && cell.column == col.index && cell.row == row.index
                    if row.displayed == ON && col.displayed == ON
                        placeImageTableCell(cell)
                    else
                        if notNil(cell.image) && notNil(cell.image.device)
                            qadSendv(cell.image, NAME_device, 1, PceAny[NIL])
                        end
                    end
                end
            end
        end
    end

    return SUCCEED
end

# ── REDRAW ───────────────────────────────────────────────────────────────────────────

# PORT: table.c r_hline
@pce function r_hline(x::Int, y::Int, w::Int, b::Int)::Nothing
    if b == 1
        r_thickness(1)
        r_line(x, y, x + w - b, y)
    elseif b > 1
        r_thickness(0)
        r_box(x, y, w, b, 0, GD.BLACK_COLOUR)
    end
    return nothing
end

# PORT: table.c r_vline
@pce function r_vline(x::Int, y::Int, h::Int, b::Int)::Nothing
    if b == 1
        r_thickness(1)
        r_line(x, y, x, y + h)
    elseif b > 1
        r_thickness(0)
        r_box(x, y, b, h, 0, GD.BLACK_COLOUR)
    end
    return nothing
end

# PORT: table.c frame_border
@pce function frame_border(
    tab::Table, tb::Union{Nothing, Ref{Int}}, rb::Union{Nothing, Ref{Int}},
    bb::Union{Nothing, Ref{Int}}, lb::Union{Nothing, Ref{Int}}
)::Nothing
    border = valInt(tab.border)
    t = r = b = l = 0

    if tab.frame == NAME_box
        t = r = b = l = border
    elseif tab.frame == NAME_above
        t = border
    elseif tab.frame == NAME_below
        b = border
    elseif tab.frame == NAME_hsides
        t = b = border
    elseif tab.frame == NAME_vsides
        r = l = border
    end

    tb !== nothing && (tb[] = t)
    rb !== nothing && (rb[] = r)
    bb !== nothing && (bb[] = b)
    lb !== nothing && (lb[] = l)
    return nothing
end

# PORT: table.c RedrawFrameTable
@pce function RedrawFrameTable(tab::Table, a::Area)::status
    if tab.border != ZERO
        a = tab.area
        x = valInt(a.x)
        y = valInt(a.y)
        w = valInt(a.w)
        h = valInt(a.h)
        b = valInt(tab.border)

        r_dash(NAME_none)
        r_thickness(b)

        if tab.frame == NAME_box
            r_box(x, y, w, h, 0, NIL)
        elseif tab.frame == NAME_above
            r_hline(x, y, w, b)                            # deal with thick lines
        elseif tab.frame == NAME_below
            r_hline(x, y + h - b, w, b)
        elseif tab.frame == NAME_hsides
            r_hline(x, y, w, b)
            r_hline(x, y + h - b, w, b)
        elseif tab.frame == NAME_vsides
            r_vline(x, y, h, b)
            r_vline(x + w - b, y, h, b)
        end
    end

    return SUCCEED
end

# PORT: table.c getBackgroundTableCell
@pce function getBackgroundTableCell(cell::TableCell)::PceAny
    notDefault(cell.background) && return cell.background

    tab = table_of_cell_table(cell)
    if tab !== nothing
        row = getRowTable(tab, cell.row, OFF)
        row !== nothing && notDefault(row.background) && return row.background
        col = getColumnTable(tab, cell.column, OFF)
        col !== nothing && notDefault(col.background) && return row.background
    end

    return nothing
end

# PORT: table.c getSelectedTableCell
@pce function getSelectedTableCell(cell::TableCell)::BoolObj
    cell.selected == ON && return ON

    tab = table_of_cell_table(cell)
    if tab !== nothing
        row = getRowTable(tab, cell.row, OFF)
        row !== nothing && row.selected == ON && return ON
        col = getColumnTable(tab, cell.column, OFF)
        col !== nothing && col.selected == ON && return ON
    end

    return OFF
end

# PORT: table.c NOSIDES
const NOSIDES = 0
# PORT: table.c BOX_SIDES
const BOX_SIDES = 0x0f             # top, right, bottom, left
# PORT: table.c VSIDES
const VSIDES = 0x05
# PORT: table.c HSIDES
const HSIDES = 0x0a
# PORT: table.c RSIDES
const RSIDES = 0x04
# PORT: table.c BSIDES
const BSIDES = 0x02
# PORT: table.c RBSIDES
const RBSIDES = 0x06

# PORT: table.c RedrawRulesTableCell
@pce function RedrawRulesTableCell(cell::TableCell, style::Name, b::Int)::Nothing
    tab = Table(cell.layout_manager)
    d = table_cell_dimensions()
    sides::Int = NOSIDES

    dims_table_cell(cell, d)
    if getSelectedTableCell(cell) == ON
        r_thickness(b + 1)
        r_box(d.x, d.y, d.w, d.h, 0, NIL)
    end
    if notNil(cell.note_mark)
        mw = valInt(cell.note_mark.size.w)
        mh = valInt(cell.note_mark.size.h)

        mw > d.w && (mw = d.w)                             # clip the image
        mh > d.h && (mh = d.h)

        @DEBUG NAME_noteMark Cprintf(
            "%s: note_mark %s at %d,%d, size %dx%d\n",
            pp(cell), pp(cell.note_mark), d.x + d.w - mw, d.y, mw, mh
        )
        r_image(cell.note_mark, 0, 0, d.x + d.w - mw, d.y, mw, mh)
    end

    if style == NAME_all
        cell.selected != ON && (sides = BOX_SIDES)         # already done
    elseif style == NAME_cols
        sides = RSIDES
    elseif style == NAME_rows
        sides = BSIDES
    elseif style == NAME_groups
        rown = valInt(cell.row) + valInt(cell.row_span) - 1
        coln = valInt(cell.column) + valInt(cell.col_span) - 1
        row = getRowTable(tab, toInt(rown), ON)
        col = getColumnTable(tab, toInt(coln), ON)

        if row.end_group == ON
            sides = col.end_group == ON ? RBSIDES : BSIDES
        else
            col.end_group == ON && (sides = RSIDES)
        end
    end

    if sides != BOX_SIDES && sides != NOSIDES
        if sides & BSIDES != 0
            rmin, rmax = Ref(0), Ref(0)

            table_row_range(tab, rmin, rmax)
            valInt(cell.row) + valInt(cell.row_span) > rmax[] && (sides &= ~Int(BSIDES))
        end
        if sides & RSIDES != 0
            cmin, cmax = Ref(0), Ref(0)

            table_column_range(tab, cmin, cmax)
            valInt(cell.column) + valInt(cell.col_span) > cmax[] &&
                (sides &= ~Int(RSIDES))
        end
    end

    if sides == BOX_SIDES
        r_thickness(b)
        r_box(d.x, d.y, d.w, d.h, 0, NIL)
    elseif sides == HSIDES
        r_hline(d.x, d.y, d.w, b)
        r_hline(d.x, d.y + d.h - b, d.w, b)
    elseif sides == VSIDES
        r_vline(d.x, d.y, d.h, b)
        r_vline(d.x + d.w - b, d.y, d.h, b)
    elseif sides == RSIDES
        rowspacing = valInt(tab.cell_spacing.h)
        colspacing = valInt(tab.cell_spacing.w)

        r_vline(
            d.x + d.w + (colspacing - b) ÷ 2,
            d.y - (rowspacing + 1) ÷ 2,
            d.h + rowspacing,
            b
        )
    elseif sides == BSIDES
        rowspacing = valInt(tab.cell_spacing.h)
        colspacing = valInt(tab.cell_spacing.w)

        r_hline(
            d.x - colspacing ÷ 2,
            d.y + d.h + (rowspacing - b) ÷ 2,
            d.w + colspacing,
            b
        )
    elseif sides == RBSIDES
        rowspacing = valInt(tab.cell_spacing.h)
        colspacing = valInt(tab.cell_spacing.w)

        r_vline(
            d.x + d.w + (colspacing - b) ÷ 2,
            d.y - (rowspacing + 1) ÷ 2,
            d.h + rowspacing,
            b
        )
        r_hline(
            d.x - colspacing ÷ 2,
            d.y + d.h + (rowspacing - b) ÷ 2,
            d.w + colspacing,
            b
        )
    end
    return nothing
end

# PORT: table.c RedrawRulesTable
@pce function RedrawRulesTable(tab::Table, a::Area)::status
    b = valInt(tab.border)

    r_dash(NAME_none)
    r_thickness(b)

    @for_displayed_cells_table(tab, cell, RedrawRulesTableCell(cell, tab.rules, b), nothing)

    return SUCCEED
end

# PORT: table.c RedrawBackgroundTableCell
@pce function RedrawBackgroundTableCell(cell::TableCell)::Nothing
    d = table_cell_dimensions()

    dims_table_cell(cell, d)
    bg = getBackgroundTableCell(cell)
    bg !== nothing && r_fill(d.x, d.y, d.w, d.h, bg)
    return nothing
end

# PORT: table.c RedrawBackgroundTable
@pce function RedrawBackgroundTable(tab::Table, a::Area)::status
    @for_displayed_cells_table(tab, cell, RedrawBackgroundTableCell(cell), nothing)

    return SUCCEED
end

# PORT: table.c redrawBackgroundTable
@pce function redrawBackgroundTable(tab::Table, a::Area)::status
    overlapArea(a, tab.area) && RedrawBackgroundTable(tab, a)

    return SUCCEED
end

# PORT: table.c redrawForegroundTable
@pce function redrawForegroundTable(tab::Table, a::Area)::status
    if overlapArea(a, tab.area)
        RedrawFrameTable(tab, a)
        RedrawRulesTable(tab, a)
    end

    return SUCCEED
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: table.c assignTable
@pce function assignTable(tab::Table, slot::Name, value::PceAny, compute::Int)::status
    class = classOfObject(tab)
    var = getInstanceVariableClass(class, slot)

    if var !== nothing
        if getGetVariable(var, tab) != value
            setSlotInstance(tab, var, value)
            changedTable(tab)
            compute != 0 && requestComputeLayoutManager(tab, DEFAULT)
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: table.c borderTable
@pce function borderTable(tab::Table, border::PceInt)::status
    return assignTable(tab, NAME_border, border, 1)
end

# PORT: table.c frameTable
@pce function frameTable(tab::Table, frame::Name)::status
    return assignTable(tab, NAME_frame, frame, 1)
end

# PORT: table.c rulesTable
@pce function rulesTable(tab::Table, rules::Name)::status
    return assignTable(tab, NAME_rules, rules, 0)
end

# PORT: table.c widthTable
@pce function widthTable(tab::Table, width::PceInt)::status
    return assignTable(tab, NAME_width, width, 1)
end

# PORT: table.c cellPaddingTable
@pce function cellPaddingTable(tab::Table, padding::PceAny)::status
    isInteger(padding) && (padding = answerObject(GD.ClassSize, padding, padding))

    return assignTable(tab, NAME_cellPadding, padding, 1)
end

# PORT: table.c cellSpacingTable
@pce function cellSpacingTable(tab::Table, spacing::PceAny)::status
    isInteger(spacing) && (spacing = answerObject(GD.ClassSize, spacing, spacing))

    return assignTable(tab, NAME_cellSpacing, spacing, 1)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# PORT: table.c T_append as T_append_table
const T_append_table = ["cell=table_cell", "x=[int]", "y=[int]"]

# PORT: table.c T_xy as T_xy_table
const T_xy_table = ["x=int|name", "y=int|name"]

# PORT: table.c T_row as T_row_table
const T_row_table = ["y=int|name", "create=[bool]"]

# PORT: table.c T_col as T_col_table
const T_col_table = ["x=int|name", "create=[bool]"]

# PORT: table.c T_sort as T_sort_table
const T_sort_table = ["compare=code", "from=[int]", "to=[int]"]

# PORT: table.c T_deleteRows as T_deleteRows_table
const T_deleteRows_table = ["from=[int]", "to=[int]", "keep=[bool]"]

# PORT: table.c T_insert_column as T_insert_column_table
const T_insert_column_table = ["at=int", "new=table_column"]

# PORT: table.c T_frame as T_frame_table
const T_frame_table = "{void,above,below,hsides,vsides,box}"

# PORT: table.c T_rules as T_rules_table
const T_rules_table = "{none,groups,rows,cols,all}"

# PORT: table.c T_stretchedColumn as T_stretchedColumn_table
const T_stretchedColumn_table = ["column=table_column", "width=int"]

# PORT: table.c T_stretchedRow as T_stretchedRow_table
const T_stretchedRow_table = ["column=table_row", "height=int"]

# PORT: table.c T_resizeSlice as T_resizeSlice_table
const T_resizeSlice_table = ["slice=table_slice", "size=int"]

# PORT: table.c T_getCell as T_getCell_table
const T_getCell_table = ["at=point|event", "allow_border=[bool]"]

# PORT: table.c T_delete as T_delete_table
const T_delete_table = ["what=table_cell|table_row|table_column", "keep=[bool]"]

# PORT: table.c T_insertRow as T_insertRow_table
const T_insertRow_table = ["at=int", "row=[table_row]"]

# Instance Variables

# PORT: table.c var_table
const var_table = vardecl[
    IV(NAME_rows, "vector", IV_GET, NAME_contents, "Vector holding the rows"),
    IV(NAME_columns, "vector", IV_GET, NAME_contents, "Vector holding column info"),
    SV(
        NAME_border, "0..", IV_GET | IV_STORE, borderTable,
        NAME_appearance, "Thickness of border-lines"
    ),
    SV(
        NAME_frame, T_frame_table, IV_GET | IV_STORE, frameTable,
        NAME_appearance, "Parts of the frame painted"
    ),
    SV(
        NAME_rules, T_rules_table, IV_GET | IV_STORE, rulesTable,
        NAME_appearance, "Rules painted"
    ),
    IV(
        NAME_cellPadding, "size", IV_GET,
        NAME_appearance, "Area around contents of the cell"
    ),
    IV(NAME_cellSpacing, "size", IV_GET, NAME_appearance, "Space between the cells"),
    IV(NAME_current, "point", IV_BOTH, NAME_caret, "Current inserting/append location"),
    SV(
        NAME_width, "[0..]", IV_GET | IV_STORE, widthTable,
        NAME_appearance, "Total width of the table"
    ),
    IV(NAME_area, "area", IV_GET, NAME_internal, "Occupied area"),
    IV(
        NAME_changed, "bool", IV_NONE,
        NAME_internal, "A change has been made affecting the layout"
    )
]

# Send Methods

# PORT: table.c send_table
const send_table = senddecl[
    SM(NAME_initialise, 0, nothing, initialiseTable, DEFAULT, "Create a table"),
    SM(NAME_append, 3, T_append_table, appendTable, NAME_cell, "Append a cell"),
    SM(
        NAME_nextRow, 1, "end_group=[bool]", nextRowTable,
        NAME_cell, "Start next row (group)"
    ),
    SM(
        NAME_insertRow, 2, T_insertRow_table, insertRowTable,
        NAME_cell, "Insert row at the specified index"
    ),
    SM(
        NAME_insertColumn, 2, T_insert_column_table, insertColumnTable,
        NAME_cell, "Insert new column at the specified index"
    ),
    SM(
        NAME_delete, 2, T_delete_table, deleteTable,
        NAME_cell, "Delete a cell, row or column"
    ),
    SM(
        NAME_deleteRows, 3, T_deleteRows_table, deleteRowsTable,
        NAME_cell, "Delete a all rows"
    ),
    SM(
        NAME_sortRows, 3, T_sort_table, sortRowsTable,
        NAME_order, "Sort rows in indicated range"
    ),
    SM(NAME_cellPadding, 1, "int|size", cellPaddingTable, DEFAULT, nothing),
    SM(NAME_cellSpacing, 1, "int|size", cellSpacingTable, DEFAULT, nothing),
    SM(
        NAME_compute, 0, nothing, computeTable,
        NAME_compute, "Compute column and row dimensions"
    ),
    SM(
        NAME_computeBoundingBox, 0, nothing, computeBoundingBoxTable,
        NAME_compute, "Compute the bounding box"
    ),
    SM(NAME_placeCells, 0, nothing, placeCellsTable, NAME_compute, "Place all cells"),
    SM(
        NAME_redrawBackground, 1, "area", redrawBackgroundTable,
        NAME_redraw, "Redraw the background (no-op)"
    ),
    SM(
        NAME_redrawForeground, 1, "area", redrawForegroundTable,
        NAME_redraw, "Redraw the foreground (lines and marks)"
    ),
    SM(
        NAME_selection, 1, "table_cell|chain*", selectionTable,
        NAME_selection, "Specify the selection"
    ),
    SM(
        NAME_stretchedColumn, 2, T_stretchedColumn_table, stretchedSliceTable,
        NAME_compute, "Column has been stretched to this width"
    ),
    SM(
        NAME_stretchedRow, 2, T_stretchedRow_table, stretchedSliceTable,
        NAME_compute, "Row has been stretched to this width"
    ),
    SM(
        NAME_userResizeSlice, 2, T_resizeSlice_table, userResizeSliceTable,
        NAME_event, "User request to resize row/column"
    )
]

# Get Methods

# PORT: table.c get_table
const get_table = getdecl[
    GM(
        NAME_column, 2, "table_column", T_col_table, getColumnTable,
        NAME_contents, "Column at specified X"
    ),
    GM(
        NAME_row, 2, "table_row", T_row_table, getRowTable,
        NAME_contents, "Row at specified Y"
    ),
    GM(
        NAME_cell, 2, "table_cell", T_xy_table, getCellTable,
        NAME_contents, "Contents at specified location"
    ),
    GM(
        NAME_selection, 0, "chain", nothing, getSelectionTable,
        NAME_selection, "Chain holding selected cells"
    ),
    GM(
        NAME_cellFromPosition, 2, "table_cell|point", T_getCell_table,
        getCellFromPositionTable,
        NAME_find, "Translate coordinate to cell or point"
    ),
    GM(
        NAME_cellsInRegion, 1, "chain", "area", getCellsInRegionTable,
        NAME_find, "Find all cells in a row/column region"
    ),
    GM(
        NAME_columnRange, 0, "tuple", nothing, getColumnRangeTable,
        NAME_dimension, "Lowest/Highest defined column index"
    ),
    GM(
        NAME_rowRange, 0, "tuple", nothing, getRowRangeTable,
        NAME_dimension, "Lowest/Highest defined row index"
    )
]

# Resources

# PORT: table.c rc_table
const rc_table = classvardecl[
    RC(NAME_border, "0..", "1", "Default thickness of lines around cells"),
    RC(NAME_frame, T_frame_table, "void", "Parts of the frame painted"),
    RC(NAME_rules, T_rules_table, "none", "Rules painted"),
    RC(NAME_cellPadding, "size", "size(5,2)", "Default space around cell contents"),
    RC(NAME_cellSpacing, "size", "size(1,1)", "Distance between the cells")
]

# Class Declaration

# PORT: table.c table_decls
const table_decls = ClassDecl(var_table, send_table, get_table, rc_table, 0, nothing)

# PORT: table.c makeClassTable
@pce function makeClassTable(class::Class)::status
    return declareClass(class, table_decls)
end
