# UPSTREAM: swipl-devel packages/xpce/src/fmt/tabcell.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1998-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── (TYPE) UTIL ──────────────────────────────────────────────────────────────────────

# PORT: tabcell.c table_of_cell as table_of_cell_tabcell
@pce function table_of_cell_tabcell(cell::TableCell)::Union{Nothing, Table}
    tab = cell.layout_manager

    isNil(tab) && return nothing

    return tab
end

# ── CREATE ───────────────────────────────────────────────────────────────────────────

# PORT: tabcell.c initialiseTableCell
@pce function initialiseTableCell(c::TableCell, image::Graphical)::status
    initialiseLayoutInterface(c, image)

    @assign c halign DEFAULT
    @assign c valign DEFAULT
    @assign c col_span ONE
    @assign c row_span ONE
    @assign c cell_padding DEFAULT
    @assign c selected OFF
    @assign c background DEFAULT

    return SUCCEED
end

# PORT: tabcell.c unlinkTableCell
@pce function unlinkTableCell(cell::TableCell)::status
    tab = table_of_cell_tabcell(cell)

    # DIVERGES: C's call gives one argument and deleteTable() has two, forced: a call here needs both, so `keep` is @default,
    # what `keep=[bool]` (table.c:1882) stands for when it is not given
    tab !== nothing && qadSendv(tab, NAME_delete, 2, PceAny[cell, DEFAULT])

    return unlinkLayoutInterface(cell)
end

# PORT: tabcell.c getConvertTableCell
@pce function getConvertTableCell(
    context::PceAny, image::Graphical
)::Union{Nothing, LayoutInterface}
    return answerObject(GD.ClassTableCell, image)
end

# ── MODIFIED ─────────────────────────────────────────────────────────────────────────

# PORT: tabcell.c modifiedImageTableCell
@pce function modifiedImageTableCell(c::TableCell)::status
    tab = table_of_cell_tabcell(c)

    if tab !== nothing && notNil(tab.device)
        d = table_cell_dimensions()

        dims_table_cell(c, d)
        changedImageGraphical(tab.device, toInt(d.x), toInt(d.y), toInt(d.w), toInt(d.h))
    end

    return SUCCEED
end

# ── ATTRIBUTES ───────────────────────────────────────────────────────────────────────

# PORT: tabcell.c imageTableCell
@pce function imageTableCell(c::TableCell, gr::Graphical)::status
    if c.image != gr
        old = c.image
        tab = table_of_cell_tabcell(c)

        if notNil(old) && !onFlag(old, F_FREEING | F_FREED)
            qadSendv(old, NAME_layoutInterface, 1, PceAny[NIL])
            sendPCE(old, NAME_destroy)
        end
        @assign c image gr
        qadSendv(gr, NAME_layoutInterface, 1, PceAny[c])
        if tab !== nothing && notNil(tab.device)
            sendPCE(tab.device, NAME_display, gr)
        end

        requestComputeLayoutManager(c.layout_manager, DEFAULT)
    end

    return SUCCEED
end

# PORT: tabcell.c selectedTableCell
@pce function selectedTableCell(c::TableCell, selected::BoolObj)::status
    if c.selected != selected
        @assign c selected selected
        modifiedImageTableCell(c)
    end

    return SUCCEED
end

# PORT: tabcell.c backgroundTableCell
@pce function backgroundTableCell(c::TableCell, bg::PceAny)::status
    if c.background != bg
        @assign c background bg
        modifiedImageTableCell(c)
    end

    return SUCCEED
end

# PORT: tabcell.c noteMarkTableCell
@pce function noteMarkTableCell(c::TableCell, mark::Image)::status
    if c.note_mark != mark
        @assign c note_mark mark
        modifiedImageTableCell(c)
    end

    return SUCCEED
end

# PORT: tabcell.c halignTableCell
@pce function halignTableCell(c::TableCell, align::Name)::status
    if c.halign != align
        @assign c halign align

        # or placeImageTableCell()?
        requestComputeLayoutManager(c.layout_manager, DEFAULT)
    end

    return SUCCEED
end

# PORT: tabcell.c valignTableCell
@pce function valignTableCell(c::TableCell, align::Name)::status
    if c.valign != align
        @assign c valign align

        requestComputeLayoutManager(c.layout_manager, DEFAULT)
    end

    return SUCCEED
end

# PORT: tabcell.c hrubberTableCell
@pce function hrubberTableCell(c::TableCell, r::Rubber)::status
    if c.hrubber != r
        @assign c hrubber r

        requestComputeLayoutManager(c.layout_manager, DEFAULT)
    end

    return SUCCEED
end

# PORT: tabcell.c vrubberTableCell
@pce function vrubberTableCell(c::TableCell, r::Rubber)::status
    if c.vrubber != r
        @assign c vrubber r

        requestComputeLayoutManager(c.layout_manager, DEFAULT)
    end

    return SUCCEED
end

# PORT: tabcell.c cellPaddingTableCell
@pce function cellPaddingTableCell(c::TableCell, padding::Size)::status
    if !(
        c.cell_padding == padding || (
            classOfObject(c.cell_padding) == classOfObject(padding) &&
            equalSize(c.cell_padding, padding)
        )
    )
        @assign c cell_padding padding

        requestComputeLayoutManager(c.layout_manager, DEFAULT)
    end

    return SUCCEED
end

# PORT: tabcell.c getHalignTableCell
@pce function getHalignTableCell(cell::TableCell)::Union{Nothing, Name}
    notDefault(cell.halign) && return cell.halign

    tab = table_of_cell_tabcell(cell)
    if tab !== nothing && notNil(tab.columns)
        col = getColumnTable(tab, cell.column, OFF)

        col !== nothing && return col.alignment
    end

    return NAME_left
end

# PORT: tabcell.c getValignTableCell
@pce function getValignTableCell(cell::TableCell)::Union{Nothing, Name}
    notDefault(cell.valign) && return cell.valign

    tab = table_of_cell_tabcell(cell)
    if tab !== nothing && notNil(tab.rows)
        row = getRowTable(tab, cell.row, OFF)

        row !== nothing && return row.alignment
    end

    return NAME_top
end

# PORT: tabcell.c getTableTableCell
@pce function getTableTableCell(cell::TableCell)::Union{Nothing, Table}
    return table_of_cell_tabcell(cell)
end

# PORT: tabcell.c colSpanTableCell
@pce function colSpanTableCell(cell::TableCell, span::PceInt)::status
    if cell.col_span != span
        tab = table_of_cell_tabcell(cell)

        if tab !== nothing
            fx = valInt(cell.column)
            w = valInt(span)
            ow = valInt(cell.col_span)
            tx = max(w, ow) + fx

            y = valInt(cell.row)
            while y < valInt(cell.row) + valInt(cell.row_span)
                row = getRowTable(tab, toInt(y), ON)

                for x in (fx + 1):(tx - 1)
                    e::PceAny = x - fx < w ? cell : NIL

                    cellTableRow(row, toInt(x), e)
                end
                y += 1
            end

            @assign cell col_span span
            changedTable(tab)                              # changed line-pattern
            requestComputeLayoutManager(tab, DEFAULT)
        else
            @assign cell col_span span
        end
    end

    return SUCCEED
end

# PORT: tabcell.c rowSpanTableCell
@pce function rowSpanTableCell(cell::TableCell, span::PceInt)::status
    if cell.row_span != span
        tab = table_of_cell_tabcell(cell)

        if tab !== nothing
            fy = valInt(cell.row)
            h = valInt(span)
            oh = valInt(cell.row_span)
            ty = max(h, oh) + fy

            for y in (fy + 1):(ty - 1)
                row = getRowTable(tab, toInt(y), ON)

                x = valInt(cell.column)
                while x < valInt(cell.column) + valInt(cell.col_span)
                    e::PceAny = y - fy < h ? cell : NIL

                    cellTableRow(row, toInt(x), e)
                    x += 1
                end
            end

            @assign cell row_span span
            changedTable(tab)                              # changed line-pattern
            requestComputeLayoutManager(tab, DEFAULT)
        else
            @assign cell row_span span
        end
    end

    return SUCCEED
end

# ── COMPUTE ──────────────────────────────────────────────────────────────────────────

# PORT: tabcell.c table_cell_padding
@pce function table_cell_padding(
    cell::TableCell, pxptr::Ref{Int}, pyptr::Ref{Int}
)::Nothing
    if notDefault(cell.cell_padding)
        size = cell.cell_padding
    else
        tab = table_of_cell_tabcell(cell)
        tab === nothing && return nothing                  # should not happen
        size = tab.cell_padding
    end

    pxptr[] = valInt(size.w)
    pyptr[] = valInt(size.h)
    return nothing
end

# PORT: tabcell.c dims_table_cell
@pce function dims_table_cell(cell::TableCell, dims::table_cell_dimensions)::Nothing
    ncols = valInt(cell.col_span)
    nrows = valInt(cell.row_span)
    tab = table_of_cell_tabcell(cell)
    x = valInt(cell.column)
    y = valInt(cell.row)
    px, py = Ref(dims.px), Ref(dims.py)

    table_cell_padding(cell, px, py)
    dims.px, dims.py = px[], py[]

    row = getRowTable(tab, cell.row, ON)                   # play safe
    col = getColumnTable(tab, cell.column, ON)

    dims.x = valInt(col.position)
    dims.y = valInt(row.position)
    dims.rx = valInt(col.reference)
    dims.ry = valInt(row.reference)

    w = valInt(col.width)
    h = valInt(row.width)

    if ncols > 1 || nrows > 1
        rowspace = valInt(tab.cell_spacing.h)
        colspace = valInt(tab.cell_spacing.w)
        # cells spanned

        for n in 1:(ncols - 1)
            w += colspace + valInt(getColumnTable(tab, toInt(x + n), ON).width)
        end
        for n in 1:(nrows - 1)
            h += rowspace + valInt(getRowTable(tab, toInt(y + n), ON).width)
        end
    end

    dims.w = w
    dims.h = h
    return nothing
end

# PORT: tabcell.c getAreaTableCell
@pce function getAreaTableCell(c::TableCell)::Union{Nothing, Area}
    tab = table_of_cell_tabcell(c)

    if tab !== nothing && notNil(tab.device)
        d = table_cell_dimensions()

        ComputeGraphical(tab.device)                       # make sure area is up-to-date
        dims_table_cell(c, d)
        return answerObject(GD.ClassArea, toInt(d.x), toInt(d.y), toInt(d.w), toInt(d.h))
    end

    return nothing
end

# ── LAYOUT ───────────────────────────────────────────────────────────────────────────

# PORT: tabcell.c getIf as getIf_tabcell
@pce function getIf_tabcell(cell::PceAny, method::Name, def::PceAny)::PceAny
    if hasGetMethodObject(cell, method)
        rval = getv(cell, method, 0, PceAny[])
        rval !== nothing && return rval
    end

    return def
end

# PORT: tabcell.c placeImageTableCell
@pce function placeImageTableCell(cell::TableCell)::status
    gr = cell.image
    tab = table_of_cell_tabcell(cell)
    d = table_cell_dimensions()
    ref::PceAny = nothing
    halign = getHalignTableCell(cell)
    valign = getValignTableCell(cell)

    ComputeGraphical(gr)                                   # make sure

    av = PceAny[nothing, nothing, DEFAULT, DEFAULT]        # x, y, width, height

    dims_table_cell(cell, d)

    if halign == NAME_left                                 # determine X-placement
        grx = d.x + d.px
    elseif halign == NAME_right
        grx = d.x + d.w - d.px - valInt(gr.area.w)
    elseif halign == NAME_center
        grx = d.x + (d.w - valInt(gr.area.w) + 1) ÷ 2
    elseif halign == NAME_stretch
        grx = d.x + d.px
        av[3] = toInt(d.w - 2 * d.px)
    else                                                   # halign == NAME_reference
        ref = getIf_tabcell(gr, NAME_reference, NIL)

        if notNil(ref)
            grx = d.x + d.rx - valInt(Point(ref).x)
        else
            grx = d.x + d.px
        end
    end

    if valign == NAME_top                                  # determine Y-placement
        gry = d.y + d.py
    elseif valign == NAME_bottom
        gry = d.y + d.h - d.py - valInt(gr.area.h)
    elseif valign == NAME_center
        gry = d.y + (d.h - valInt(gr.area.h) + 1) ÷ 2
    elseif valign == NAME_stretch
        gry = d.y + d.py
        av[4] = toInt(d.h - 2 * d.py)
    else                                                   # valign == NAME_reference
        ref === nothing && (ref = getIf_tabcell(gr, NAME_reference, NIL))

        if notNil(ref)
            gry = d.y + d.ry - valInt(Point(ref).y)
        else
            gry = d.y + d.py
        end
    end

    av[1] = toInt(grx)
    av[2] = toInt(gry)

    if instanceOfObject(gr, GD.ClassWindow) && notNil(PceWindow(gr).decoration)  # HACK
        gr = Graphical(PceWindow(gr).decoration)
    end

    qadSendv(gr, NAME_doSet, 4, av)
    gr.device != tab.device && sendPCE(tab.device, NAME_display, gr)

    return SUCCEED
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────

# Type declarations

# Instance Variables

# PORT: tabcell.c var_table_cell
const var_table_cell = vardecl[
    IV(NAME_column, "int*", IV_GET, NAME_location, "X-location in table environment"),
    IV(NAME_row, "int*", IV_GET, NAME_location, "Y-location in table environment"),
    SV(
        NAME_halign, "[{left,center,right,reference,stretch}]", IV_NONE | IV_STORE,
        halignTableCell,
        NAME_layout, "Horizontal alignment of <-image in cell"
    ),
    SV(
        NAME_valign, "[{top,center,bottom,reference,stretch}]", IV_NONE | IV_STORE,
        valignTableCell,
        NAME_layout, "Vertical alignment of <-image in cell"
    ),
    SV(
        NAME_hrubber, "rubber*", IV_GET | IV_STORE, hrubberTableCell,
        NAME_layout, "Horizontal stretchability"
    ),
    SV(
        NAME_vrubber, "rubber*", IV_GET | IV_STORE, vrubberTableCell,
        NAME_layout, "Vertical stretchability"
    ),
    SV(
        NAME_colSpan, "1..", IV_GET | IV_STORE, colSpanTableCell,
        NAME_layout, "Number of columns spanned"
    ),
    SV(
        NAME_rowSpan, "1..", IV_GET | IV_STORE, rowSpanTableCell,
        NAME_layout, "Number of rows spanned"
    ),
    SV(
        NAME_cellPadding, "[size]", IV_GET | IV_STORE, cellPaddingTableCell,
        NAME_layout, "Size around contents of the cell"
    ),
    SV(
        NAME_selected, "bool", IV_GET | IV_STORE, selectedTableCell,
        NAME_selection, "Is cell selected?"
    ),
    SV(
        NAME_background, "[colour]", IV_GET | IV_STORE, backgroundTableCell,
        NAME_colour, "Backround colour for the cell"
    ),
    SV(
        NAME_noteMark, "image*", IV_GET | IV_STORE, noteMarkTableCell,
        NAME_appearance, "Image painted in the top-right corner"
    )
]

# Send Methods

# PORT: tabcell.c send_table_cell
const send_table_cell = senddecl[
    SM(
        NAME_initialise, 1, "graphical", initialiseTableCell,
        DEFAULT, "Initialise abstract instance"
    ),
    SM(NAME_unlink, 0, nothing, unlinkTableCell, DEFAULT, "Remove <-image from device"),
    SM(
        NAME_image, 1, "graphical", imageTableCell,
        NAME_content, "Replace the graphical in the cell"
    )
]

# Get Methods

# PORT: tabcell.c get_table_cell
const get_table_cell = getdecl[
    GM(
        NAME_convert, 1, "table_cell", "graphical", getConvertTableCell,
        DEFAULT, "Convert graphical object"
    ),
    GM(
        NAME_halign, 0, "{left,center,right,reference,stretch}", nothing,
        getHalignTableCell,
        DEFAULT, "Current horizontal alignment"
    ),
    GM(
        NAME_valign, 0, "{top,center,bottom,reference,stretch}", nothing,
        getValignTableCell,
        DEFAULT, "Current vertical alignment"
    ),
    GM(
        NAME_table, 0, "table", nothing, getTableTableCell,
        DEFAULT, "The <-layout_manager if not @nil"
    ),
    GM(
        NAME_area, 0, "area", nothing, getAreaTableCell,
        NAME_area, "Area in device coordinates"
    )
]

# Resources

# PORT: tabcell.c rc_table_cell
const rc_table_cell = nothing

# Class Declaration

# PORT: tabcell.c table_cell_termnames
const table_cell_termnames = [NAME_image]

# PORT: tabcell.c table_cell_decls
const table_cell_decls = ClassDecl(
    var_table_cell, send_table_cell, get_table_cell, rc_table_cell, 1, table_cell_termnames
)

# PORT: tabcell.c makeClassTableCell
@pce function makeClassTableCell(class::Class)::status
    return declareClass(class, table_cell_decls)
end
