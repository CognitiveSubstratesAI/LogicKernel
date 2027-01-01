# ORIGINAL: test of packages/xpce/src/fmt/tabcell.jl. The expected values are worked out from tabcell.c (no xpce runs here).
include("booted_boxes.jl")

@testset "make" begin                                      # tabcell.c initialiseTableCell, getConvertTableCell
    b = box(0, 0, 30, 20)
    cl = cell(b)
    @test cl.image == b && b.layout_interface == cl && cl.col_span == cl.row_span == X.ONE
    @test X.isDefault(cl.halign) && X.isDefault(cl.cell_padding) && cl.selected == X.OFF
    @test X.getTableTableCell(cl) === nothing
    @test X.getHalignTableCell(cl) == X.NAME_left && X.getValignTableCell(cl) == X.NAME_top
    other = box(0, 0, 1, 1)
    @test X.TableCell(X.getConvertTableCell(X.NIL, other)).image == other
end

@testset "alignment" begin                                 # tabcell.c getHalignTableCell, getValignTableCell
    tab, cells = four()
    X.computeTable(tab)
    X.halignTableColumn(column(tab, 1), X.NAME_center)
    X.valignTableRow(row(tab, 1), X.NAME_bottom)
    @test X.getHalignTableCell(cells[1]) == X.NAME_center &&
        X.getValignTableCell(cells[1]) == X.NAME_bottom
    @test X.halignTableCell(cells[1], X.NAME_right) && tab.request_compute == X.ON
    @test X.getHalignTableCell(cells[1]) == X.NAME_right
end

@testset "place" begin                                     # tabcell.c dims_table_cell, placeImageTableCell
    tab, cells = four()
    X.computeTable(tab)
    d = X.table_cell_dimensions()
    X.dims_table_cell(cells[4], d)
    @test (d.x, d.y, d.w, d.h, d.px, d.py) == (52, 26, 60, 34, 5, 2)
    @test numbers(X.getAreaTableCell(cells[1])) == (1, 1, 50, 24)
    placed(cl) = (X.placeImageTableCell(cl); numbers(cl.image.area))
    @test placed(cells[4]) == (57, 28, 20, 20)
    for (align, x, w) in (
        (X.NAME_left, 6, 30), (X.NAME_right, 16, 30), (X.NAME_center, 11, 30),
        (X.NAME_reference, 6, 30), (X.NAME_stretch, 6, 40)
    )
        X.@assign cells[1] halign align
        @test placed(cells[1]) == (x, 3, w, 20)
    end
    for (align, y, h) in (
        (X.NAME_bottom, 13, 10), (X.NAME_center, 8, 10), (X.NAME_stretch, 3, 20)
    )
        X.@assign cells[2] valign align
        @test placed(cells[2]) == (57, y, 50, h)
    end
end

@testset "padding" begin                                   # tabcell.c table_cell_padding, cellPaddingTableCell
    tab, cells = four()
    X.computeTable(tab)
    @test refs((x, y) -> X.table_cell_padding(cells[1], x, y), 2) == (5, 2)
    @test X.cellPaddingTableCell(cells[1], size_(9, 7)) && tab.request_compute == X.ON
    @test refs((x, y) -> X.table_cell_padding(cells[1], x, y), 2) == (9, 7)
    old = cells[1].cell_padding
    @test X.cellPaddingTableCell(cells[1], size_(9, 7)) && cells[1].cell_padding == old
end

@testset "span" begin                                      # tabcell.c colSpanTableCell, rowSpanTableCell
    tab = table()
    cl, _ = put!(tab, 1, 1, 30, 20), put!(tab, 2, 2, 20, 20)
    at(x, y) = X.getCellTable(tab, int(x), int(y))
    @test X.colSpanTableCell(cl, int(2)) && at(2, 1) == cl && cl.col_span == int(2)
    @test X.colSpanTableCell(cl, X.ONE) && at(2, 1) === nothing && at(1, 1) == cl
    @test X.rowSpanTableCell(cl, int(2)) && at(1, 2) == cl && cl.row_span == int(2)
    layout_of(tab)
    d = X.table_cell_dimensions()
    X.dims_table_cell(cl, d)
    @test d.h == X.valInt(row(tab, 1).width) + 1 + X.valInt(row(tab, 2).width)
    @test X.rowSpanTableCell(cl, X.ONE) && at(1, 2) === nothing
end

@testset "a new image" begin                               # tabcell.c imageTableCell, unlinkTableCell
    tab, cells = four()
    X.computeTable(tab)
    b = box(0, 0, 70, 20)
    @test X.imageTableCell(cells[1], b) && cells[1].image == b
    @test b.layout_interface == cells[1] && b.device == tab.device
    @test layout_of(tab)[3] == 143                         # the first column is 80 wide now
    X.freeObject(cells[1])
    @test X.getCellTable(tab, int(1), int(1)) === nothing
end
