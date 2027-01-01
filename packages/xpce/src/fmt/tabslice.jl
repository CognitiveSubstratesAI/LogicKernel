# UPSTREAM: swipl-devel packages/xpce/src/fmt/tabslice.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1998-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: tabslice.c initialiseTableSlice
@pce function initialiseTableSlice(c::TableSlice)::status
    initialiseVectorv(c, 0, PceAny[])

    @assign c background DEFAULT
    @assign c selected OFF
    @assign c end_group OFF
    @assign c name NIL
    @assign c index ZERO
    @assign c width ZERO
    @assign c reference ZERO
    @assign c position ZERO
    @assign c fixed OFF
    @assign c displayed ON

    return SUCCEED
end

# PORT: tabslice.c findNamedSlice
@pce function findNamedSlice(v::PceVector, name::Name)::PceAny
    @for_vector v slice begin
        if instanceOfObject(slice, GD.ClassTableSlice) && TableSlice(slice).name == name
            return slice
        end
    end

    return nothing
end

# PORT: tabslice.c endGroupTableSlice
@pce function endGroupTableSlice(slice::TableSlice, end_::BoolObj)::status
    if slice.end_group != end_
        @assign slice end_group end_
        notNil(slice.table) && changedTable(slice.table)
    end

    return SUCCEED
end

# PORT: tabslice.c rubberTableSlice
@pce function rubberTableSlice(slice::TableSlice, rubber::Rubber)::status
    if isDefault(rubber)
        if instanceOfObject(slice, GD.ClassTableColumn)
            return computeRubberTableColumn(slice)
        else
            return computeRubberTableRow(slice)
        end
    else
        if slice.rubber != rubber                          # equalRubber?
            @assign slice rubber rubber
            notNil(slice.table) && changedTable(slice.table)
        end
    end

    return SUCCEED
end

# PORT: tabslice.c widthTableSlice
@pce function widthTableSlice(slice::TableSlice, width::PceInt)::status
    if notDefault(width)
        @assign slice width width
        @assign slice fixed ON
    else
        @assign slice fixed OFF
    end

    notNil(slice.table) && return requestComputeLayoutManager(slice.table, DEFAULT)

    return SUCCEED
end

# PORT: tabslice.c displayedTableSlice
@pce function displayedTableSlice(slice::TableSlice, val::BoolObj)::status
    if slice.displayed != val
        @assign slice displayed val

        notNil(slice.table) && return requestComputeLayoutManager(slice.table, DEFAULT)
    end

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# Instance Variables

# PORT: tabslice.c var_table_slice
const var_table_slice = vardecl[
    IV(NAME_table, "table*", IV_GET, NAME_organisation, "Table I belong to"),
    IV(NAME_background, "[colour]", IV_GET, NAME_colour, "Default background of the cells"),
    IV(
        NAME_selected, "bool", IV_GET,
        NAME_selection, "If @on, all cells in the row/column are selected"
    ),
    IV(
        NAME_alignment, "{top,bottom,left,right,center,reference,stretch}", IV_GET,
        NAME_layout, "Default alignment of cells"
    ),
    SV(
        NAME_endGroup, "bool", IV_GET | IV_STORE, endGroupTableSlice,
        NAME_appearance, "Row/column ends a group (rules)"
    ),
    IV(NAME_name, "name*", IV_BOTH, NAME_name, "Name of the column/row"),
    IV(NAME_index, "int", IV_GET, NAME_position, "X/Y position for column/row"),
    IV(NAME_fixed, "bool", IV_BOTH, NAME_layout, "<-width and <-reference are fixed"),
    IV(NAME_width, "0..", IV_GET, NAME_layout, "Total width/height of the column/row"),
    IV(NAME_reference, "int", IV_GET, NAME_layout, "Location of the reference"),
    IV(NAME_position, "int", IV_GET, NAME_layout, "X/Y-offset of the column/row"),
    IV(NAME_rubber, "rubber*", IV_GET, NAME_layout, "How to handle forced width/height"),
    SV(
        NAME_displayed, "bool", IV_GET | IV_STORE, displayedTableSlice,
        NAME_visibility, "If @on, row/column is visible"
    )
]

# Send Methods

# PORT: tabslice.c send_table_slice
const send_table_slice = senddecl[
    SM(
        NAME_initialise, 0, nothing, initialiseTableSlice,
        DEFAULT, "Initialise abstract instance"
    ),
    SM(
        NAME_width, 1, "[int]", widthTableSlice,
        NAME_layout, "Set (fixed) width of the table slice"
    ),
    SM(NAME_rubber, 1, "[rubber]*", rubberTableSlice, DEFAULT, nothing)
]

# Get Methods

# PORT: tabslice.c get_table_slice
const get_table_slice = nothing

# Resources

# PORT: tabslice.c rc_table_slice
const rc_table_slice = nothing

# Class Declaration

# PORT: tabslice.c table_slice_decls
const table_slice_decls = ClassDecl(
    var_table_slice, send_table_slice, get_table_slice, rc_table_slice, 0, nothing
)

# PORT: tabslice.c makeClassTableSlice
@pce function makeClassTableSlice(class::Class)::status
    return declareClass(class, table_slice_decls)
end

# ── COLUMN ───────────────────────────────────────────────────────────────────────────

# PORT: tabslice.c getIf as getIf_tabslice
@pce function getIf_tabslice(cell::PceAny, method::Name, def::PceAny)::PceAny
    if hasGetMethodObject(cell, method)
        rval = getv(cell, method, 0, PceAny[])
        rval !== nothing && return rval
    end

    return def
end

# PORT: tabslice.c initialiseTableColumn
@pce function initialiseTableColumn(col::TableColumn, halign::Name)::status
    initialiseTableSlice(col)

    isDefault(halign) && (halign = NAME_left)

    @assign col alignment halign

    return SUCCEED
end

# PORT: tabslice.c unlinkTableColumn
@pce function unlinkTableColumn(col::TableColumn)::status
    if notNil(col.table) && !isFreeingObj(col.table)
        sendPCE(col.table, NAME_delete, col)
    end

    return unlinkVector(col)
end

# PORT: tabslice.c changedImageTableColumn
@pce function changedImageTableColumn(col::TableColumn)::Nothing
    tab = col.table

    if notNil(tab) && notNil(tab.device)
        changedImageGraphical(tab.device, col.position, ZERO, col.width, tab.area.h)
    end
end

# PORT: tabslice.c halignTableColumn
@pce function halignTableColumn(col::TableColumn, halign::Name)::status
    @assign col alignment halign

    return SUCCEED
end

# PORT: tabslice.c getHalignTableColumn
@pce function getHalignTableColumn(col::TableColumn)::Union{Nothing, Name}
    return col.alignment
end

# PORT: tabslice.c backgroundTableColumn
@pce function backgroundTableColumn(col::TableColumn, bg::PceAny)::status
    if col.background != bg
        @assign col background bg
        changedImageTableColumn(col)
    end

    return SUCCEED
end

# PORT: tabslice.c selectedTableColumn
@pce function selectedTableColumn(col::TableColumn, selected::BoolObj)::status
    if col.selected != selected
        @assign col selected selected
        changedImageTableColumn(col)
    end

    return SUCCEED
end

# PORT: tabslice.c getCellTableColumn
@pce function getCellTableColumn(col::TableColumn, y::PceInt)::Union{Nothing, TableCell}
    tab = col.table
    row = getElementVector(tab.rows, y)

    row !== nothing && notNil(row) && return getCellTableRow(row, col.index)

    return nothing
end

# PORT: tabslice.c computeTableColumn
"""
Set the <-width of the column to the max of the width of the graphicals. If objects have
horizontal alignment, maximize left and right sides and sum.
"""
@pce function computeTableColumn(col::TableColumn)::status
    tab = col.table
    ymin = valInt(getLowIndexVector(tab.rows))
    ymax = valInt(getHighIndexVector(tab.rows))
    l = r = w = 0

    for y in ymin:ymax
        cell = getCellTableColumn(col, toInt(y))

        if cell !== nothing && cell.col_span == ONE && notNil(cell.image)
            gr = cell.image
            px, py = Ref(0), Ref(0)

            ComputeGraphical(gr)
            table_cell_padding(cell, px, py)
            grw = valInt(gr.area.w)

            if getHalignTableCell(cell) == NAME_reference
                ref = getIf_tabslice(gr, NAME_reference, nothing)
                rx = ref !== nothing ? valInt(Point(ref).x) : 0

                l = max(l, px[] + rx)
                r = max(r, px[] + grw - rx)
            else
                w = max(w, 2 * px[] + grw)
            end
        end
    end

    w = max(w, l + r)
    @assign col width toInt(w)
    @assign col reference toInt(l)
    @DEBUG NAME_table Cprintf("Column %d set to width = %d\n", valInt(col.index), w)

    return SUCCEED
end

# PORT: tabslice.c forAllTableColumn
@pce function forAllTableColumn(col::TableColumn, code::Code)::status
    tab = col.table
    ymin = valInt(getLowIndexVector(tab.rows))
    ymax = valInt(getHighIndexVector(tab.rows))

    for y in ymin:ymax
        cell = getCellTableColumn(col, toInt(y))

        if cell !== nothing
            av = PceAny[cell, toInt(y)]

            forwardCodev(code, 2, av) || return FAIL
        end
    end

    return SUCCEED
end

# PORT: tabslice.c computeRubberTableColumn
@pce function computeRubberTableColumn(col::TableColumn)::status
    tab = col.table
    ymin = valInt(getLowIndexVector(tab.rows))
    ymax = valInt(getHighIndexVector(tab.rows))
    stretches = [stretch() for _ in ymin:ymax]
    nstretches = 0
    joined = stretch()

    for y in ymin:ymax
        cell = getCellTableColumn(col, toInt(y))

        if cell !== nothing && cell.col_span == ONE
            nstretches += 1
            cell_stretchability(cell, NAME_column, stretches[nstretches])
        end
    end

    if nstretches > 0
        join_stretches(stretches, nstretches, joined)
        r = Rubber(
            newObject(GD.ClassRubber, ONE, toInt(joined.stretch), toInt(joined.shrink))
        )
        @assign r minimum toInt(joined.minimum)
        @assign r maximum toInt(joined.maximum)
        @assign r natural toInt(joined.ideal)

        @assign col rubber r
    else
        @assign col rubber NIL
    end

    return SUCCEED
end

# Type declarations

# PORT: tabslice.c T_halign as T_halign_tabslice
const T_halign_tabslice = "{left,right,center,reference,stretch}"

# PORT: tabslice.c T_defhalign as T_defhalign_tabslice
const T_defhalign_tabslice = "[{left,right,center,reference,stretch}]"

# Instance Variables

# PORT: tabslice.c var_table_column
const var_table_column = vardecl[
    IV(
    NAME_alignment, T_halign_tabslice, IV_GET | IV_REDEFINE,
    NAME_layout, "Default alignment of cells"
)
]

# Send Methods

# PORT: tabslice.c send_table_column
const send_table_column = senddecl[
    SM(
        NAME_initialise, 1, T_defhalign_tabslice, initialiseTableColumn,
        DEFAULT, "Initialise table column"
    ),
    SM(NAME_unlink, 0, nothing, unlinkTableColumn, DEFAULT, "Remove from <-table"),
    SM(NAME_background, 1, "[colour]", backgroundTableColumn, NAME_colour, nothing),
    SM(NAME_selected, 1, "bool", selectedTableColumn, NAME_selection, nothing),
    SM(
        NAME_halign, 1, T_halign_tabslice, halignTableColumn,
        NAME_alignment, "Default horizontal alignment"
    ),
    SM(
        NAME_compute, 0, nothing, computeTableColumn,
        NAME_layout, "Compute dimensions of the column"
    ),
    SM(
        NAME_forAll, 1, "code", forAllTableColumn,
        NAME_iterate, "Run code on all cells in column"
    )
]

# Get Methods

# PORT: tabslice.c get_table_column
const get_table_column = getdecl[
    GM(
        NAME_halign, 0, T_halign_tabslice, nothing, getHalignTableColumn,
        NAME_alignment, "Default horizontal alignment"
    ),
    GM(
        NAME_cell, 1, "table_cell", "int", getCellTableColumn,
        NAME_contents, "Cell at indicated row"
    )
]

# Resources

# PORT: tabslice.c rc_table_column
const rc_table_column = nothing

# Class Declaration

# PORT: tabslice.c table_column_decls
const table_column_decls = ClassDecl(
    var_table_column, send_table_column, get_table_column, rc_table_column, 0, nothing
)

# PORT: tabslice.c makeClassTableColumn
@pce function makeClassTableColumn(class::Class)::status
    return declareClass(class, table_column_decls)
end

# ── ROW ──────────────────────────────────────────────────────────────────────────────

# PORT: tabslice.c initialiseTableRow
@pce function initialiseTableRow(col::TableRow, valign::Name)::status
    initialiseTableSlice(col)

    isDefault(valign) && (valign = NAME_top)

    @assign col alignment valign

    return SUCCEED
end

# PORT: tabslice.c unlinkTableRow
@pce function unlinkTableRow(row::TableRow)::status
    if notNil(row.table) && !isFreeingObj(row.table)
        sendPCE(row.table, NAME_delete, row)
    end

    return unlinkVector(row)
end

# PORT: tabslice.c valignTableRow
@pce function valignTableRow(col::TableRow, valign::Name)::status
    @assign col alignment valign

    return SUCCEED
end

# PORT: tabslice.c getHalignTableRow
@pce function getHalignTableRow(col::TableRow)::Union{Nothing, Name}
    return col.alignment
end

# PORT: tabslice.c changedImageTableRow
@pce function changedImageTableRow(row::TableRow)::Nothing
    tab = row.table

    if notNil(tab) && notNil(tab.device)
        changedImageGraphical(tab.device, ZERO, row.position, tab.area.w, row.width)
    end
end

# PORT: tabslice.c backgroundTableRow
@pce function backgroundTableRow(row::TableRow, bg::PceAny)::status
    if row.background != bg
        @assign row background bg
        changedImageTableRow(row)
    end

    return SUCCEED
end

# PORT: tabslice.c selectedTableRow
@pce function selectedTableRow(row::TableRow, selected::BoolObj)::status
    if row.selected != selected
        @assign row selected selected
        changedImageTableRow(row)
    end

    return SUCCEED
end

# PORT: tabslice.c getCellTableRow
@pce function getCellTableRow(row::TableRow, x::PceAny)::Union{Nothing, TableCell}
    if !isInteger(x)
        if notNil(row.table)
            col = findNamedSlice(row.table.columns, x)

            if col !== nothing
                x = TableColumn(col).index
            else
                return nothing
            end
        else
            return nothing                                 # error
        end
    end

    cell = getElementVector(row, x)
    cell !== nothing && notNil(cell) && return cell

    return nothing
end

# PORT: tabslice.c cellTableRow
@pce function cellTableRow(row::TableRow, col::PceInt, cell::TableCell)::status
    old = getCellTableRow(row, col)

    if old !== nothing
        if old != cell
            notNil(cell) && freeObject(old)
        else
            return SUCCEED                                 # no change
        end
    end

    return elementVector(row, col, cell)
end

# PORT: tabslice.c indexTableRow
@pce function indexTableRow(row::TableRow, index::PceInt)::status
    @for_vector_i row e i begin
        # DIVERGES: @nil is passed over, forced: it has no slot `row` here
        if notNil(e)
            cell = TableCell(e)
            if cell.row == row.index && cell.column == toInt(i)
                @assign cell row index
            end
        end
    end

    @assign row index index

    return SUCCEED
end

# PORT: tabslice.c computeTableRow
@pce function computeTableRow(row::TableRow)::status
    xmin = valInt(getLowIndexVector(row))
    xmax = valInt(getHighIndexVector(row))
    t = b = h = 0

    for x in xmin:xmax
        cell = getCellTableRow(row, toInt(x))

        if cell !== nothing && cell.row_span == ONE && notNil(cell.image)
            gr = cell.image
            px, py = Ref(0), Ref(0)

            ComputeGraphical(gr)
            table_cell_padding(cell, px, py)
            grh = valInt(gr.area.h)

            if getValignTableCell(cell) == NAME_reference
                ref = getIf_tabslice(gr, NAME_reference, nothing)
                ry = ref !== nothing ? valInt(Point(ref).y) : 0

                t = max(t, py[] + ry)
                b = max(b, py[] + grh - ry)
            else
                h = max(h, 2 * py[] + grh)
            end
        end
    end

    h = max(h, t + b)
    @assign row width toInt(h)
    @assign row reference toInt(t)

    return SUCCEED
end

# PORT: tabslice.c computeRubberTableRow
@pce function computeRubberTableRow(row::TableRow)::status
    Cprintf("computeRubberTableRow(): Not implemented")

    return FAIL
end

# PORT: tabslice.c appendTableRow
@pce function appendTableRow(r::TableRow, cell::TableCell)::status
    i = valInt(getHighIndexVector(r))

    if notNil(r.table)
        return sendPCE(r.table, NAME_append, cell, toInt(i + 1), r.index)
    else
        cs = valInt(cell.col_span)

        i += 1
        @assign cell column toInt(i)
        while cs > 0
            cs -= 1
            cellTableRow(r, toInt(i), cell)
            i += 1
        end

        return SUCCEED
    end
end

# Type declarations

# PORT: tabslice.c T_valign as T_valign_tabslice
const T_valign_tabslice = "{top,bottom,center,reference,stretch}"

# PORT: tabslice.c T_defvalign as T_defvalign_tabslice
const T_defvalign_tabslice = "[{top,bottom,center,reference,stretch}]"

# Instance Variables

# PORT: tabslice.c var_table_row
const var_table_row = vardecl[
    IV(
    NAME_alignment, T_valign_tabslice, IV_GET | IV_REDEFINE,
    NAME_layout, "Default alignment of cells"
)
]

# Send Methods

# PORT: tabslice.c send_table_row
const send_table_row = senddecl[
    SM(
        NAME_initialise, 1, T_defvalign_tabslice, initialiseTableRow,
        DEFAULT, "Initialise table column"
    ),
    SM(NAME_unlink, 0, nothing, unlinkTableRow, DEFAULT, "Remove from <-table"),
    SM(NAME_background, 1, "[colour]", backgroundTableRow, NAME_colour, nothing),
    SM(NAME_selected, 1, "bool", selectedTableRow, NAME_selection, nothing),
    SM(
        NAME_valign, 1, T_valign_tabslice, valignTableRow,
        NAME_alignment, "Default vertical alignment"
    ),
    SM(
        NAME_compute, 0, nothing, computeTableRow,
        NAME_layout, "Compute dimensions of the row"
    ),
    SM(
        NAME_height, 1, "[int]", widthTableSlice,
        NAME_layout, "Set (fixed) height of the table row"
    ),
    SM(NAME_append, 1, "table_cell", appendTableRow, NAME_cell, "Append cell to row")
]

# Get Methods

# PORT: tabslice.c get_table_row
const get_table_row = getdecl[
    GM(
        NAME_valign, 0, T_valign_tabslice, nothing, getHalignTableRow,
        NAME_alignment, "Default horizontal alignment"
    ),
    GM(
        NAME_cell, 1, "table_cell", "int|name", getCellTableRow,
        NAME_contents, "Cell at indicated column"
    )
]

# Resources

# PORT: tabslice.c rc_table_row
const rc_table_row = nothing

# Class Declaration

# PORT: tabslice.c table_row_decls
const table_row_decls = ClassDecl(
    var_table_row, send_table_row, get_table_row, rc_table_row, 0, nothing
)

# PORT: tabslice.c makeClassTableRow
@pce function makeClassTableRow(class::Class)::status
    return declareClass(class, table_row_decls)
end
