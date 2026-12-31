# ORIGINAL: test of packages/xpce/src/fmt/table.jl. The expected values are worked out from table.c (no xpce runs here).
include("booted_boxes.jl")

boxes_and_lines() = [d for d in drawn() if d[1] in (:r_box, :r_line)]
pair(t) = (t=X.PceTuple(t); (X.valInt(t.first), X.valInt(t.second)))
at(tab, x, y) = X.getCellTable(tab, int(x), int(y))
"Column and row of these cells."
where_(cells) = [(X.valInt(cl.column), X.valInt(cl.row)) for cl in cells]
columns(tab) = [column(tab, x) for x in 1:2]
rows(tab) = [row(tab, y) for y in 1:2]

@testset "make" begin                                      # table.c initialiseTable, assignTable to cellSpacingTable
    tab = table()
    @test tab.border == X.ONE && tab.frame == name("void") && tab.rules == X.NAME_none
    @test X.isDefault(tab.width) && tab.changed == X.OFF
    @test (tab.current.x, tab.current.y) == (X.ONE, X.ONE)
    X.@assign tab request_compute X.NIL
    @test X.rulesTable(tab, X.NAME_all) && tab.rules == X.NAME_all
    @test tab.changed == X.ON && X.isNil(tab.request_compute)
    @test X.borderTable(tab, int(3)) && tab.border == int(3) && tab.request_compute == X.ON
    @test X.cellPaddingTable(tab, int(4)) && X.valInt(tab.cell_padding.h) == 4
    @test X.cellSpacingTable(tab, int(6)) && X.valInt(tab.cell_spacing.w) == 6
    @test !X.assignTable(tab, name("no_slot"), X.NIL, 0)
end

@testset "fill" begin                                      # table.c appendTable, nextRowTable, advance_table
    tab = table()
    wide = cell(box(0, 0, 9, 9))
    X.colSpanTableCell(wide, int(2))
    X.rowSpanTableCell(wide, int(2))
    @test X.appendTable(tab, wide, X.DEFAULT, X.DEFAULT)
    @test (tab.current.x, tab.current.y) == (int(3), int(1))
    @test all(p -> at(tab, p...) == wide, ((1, 1), (2, 1), (1, 2), (2, 2)))
    @test X.nextRowTable(tab, X.ON) && row(tab, 1).end_group == X.ON
    @test (tab.current.x, tab.current.y) == (int(3), int(2))   # behind the cell that spans
    @test pair(X.getColumnRangeTable(tab)) == (1, 2) &&
        pair(X.getRowRangeTable(tab)) == (1, 2)
end

@testset "layout" begin                                    # table.c computeColsTable to placeCellsTable
    tab, cells = four()
    @test layout_of(tab) == (0, 0, 113, 61)
    @test X.isNil(tab.request_compute) && tab.changed == X.OFF
    @test slots(columns(tab), :position) == [1, 52] &&
        slots(rows(tab), :position) == [1, 26]
    @test numbers(cells[4].image.area) == (57, 28, 20, 20)
    @test X.computeBoundingBoxTable(tab) && numbers(tab.device.area) == (0, 0, 113, 61)
    X.frameTable(tab, X.NAME_box)
    X.borderTable(tab, int(3))
    @test layout_of(tab) == (0, 0, 119, 67) && slots(columns(tab), :position) == [4, 55]
    X.widthTable(tab, int(219))
    @test layout_of(tab)[3] == 219 && sum(slots(columns(tab), :width)) == 210
end

@testset "fixed and hidden columns" begin                  # table.c computeColsTable, userResizeSliceTable
    tab, cells = four()
    layout_of(tab)
    @test X.userResizeSliceTable(tab, column(tab, 1), int(80))
    @test column(tab, 1).fixed == X.ON && column(tab, 2).fixed == X.OFF
    @test layout_of(tab)[3] == 143
    X.userResizeSliceTable(tab, column(tab, 2), int(80))   # the last one: the width of the table
    @test tab.width == int(162)
    tab, cells = four()
    layout_of(tab)
    X.displayedTableSlice(column(tab, 1), X.OFF)
    @test layout_of(tab)[3] == 62
    @test X.isNil(cells[1].image.device) && cells[2].image.device == tab.device
end

@testset "spanned cells" begin                             # table.c span to stretchRowsSpannedCell
    tab = table()
    put!(tab, 1, 1, 30, 20), put!(tab, 2, 1, 50, 10)
    two, three = cell(box(0, 0, 200, 10)), cell(box(0, 0, 9, 9))
    X.colSpanTableCell(three, int(3))
    X.colSpanTableCell(two, int(2))
    X.appendTable(tab, three, int(1), int(2))
    X.appendTable(tab, two, int(1), int(3))
    @test values_of(X.getSpannedCellsTable(tab, X.NAME_colSpan)) == [two, three]
    @test X.getSpannedCellsTable(tab, X.NAME_rowSpan) === nothing
    layout_of(tab)
    @test sum(slots(columns(tab), :width)) >= 200          # wide enough for the cell of two columns
end

@testset "delete" begin                                    # table.c deleteCell-, deleteRow-, deleteColumn-, deleteRowsTable
    tab, cells = four()
    layout_of(tab)
    @test X.deleteTable(tab, cells[2], X.ON) && at(tab, 2, 1) === nothing &&
        X.isNil(cells[2].layout_manager)
    @test X.isNil(cells[2].image.device)
    @test X.deleteTable(tab, row(tab, 1), X.ON) && pair(X.getRowRangeTable(tab)) == (1, 1)
    @test at(tab, 1, 1) == cells[3] && where_(cells[3:4]) == [(1, 1), (2, 1)]
    @test !X.deleteTable(tab, X.NIL, X.ON)
    tab, cells = four()                                    # the unlink of a cell deletes it with `keep` @default: not kept
    gr = held(cells[1].image)
    @test X.freeObject(cells[1]) && at(tab, 1, 1) === nothing && X.onFlag(gr, X.F_FREED)
    tab, cells = four()
    layout_of(tab)
    @test X.deleteTable(tab, column(tab, 1), X.ON) &&
        pair(X.getColumnRangeTable(tab)) == (1, 1)
    @test at(tab, 1, 2) == cells[4] && where_(cells[[2, 4]]) == [(1, 1), (1, 2)]
    @test tab.columns.size == X.ONE && column(tab, 1).index == X.ONE
    tab, cells = four()
    @test X.deleteRowsTable(tab, int(2), X.DEFAULT, X.ON) &&
        pair(X.getRowRangeTable(tab)) == (1, 1)
    @test (tab.current.x, tab.current.y) == (int(1), int(2))
    @test X.deleteRowsTable(tab, X.DEFAULT, X.DEFAULT, X.ON) && tab.rows.size == X.ZERO
    @test (tab.current.x, tab.current.y) == (X.ONE, X.ONE)
end

@testset "insert" begin                                    # table.c insertRowTable, insertColumnTable
    tab, cells = four()
    layout_of(tab)
    @test X.insertRowTable(tab, int(2), X.DEFAULT) &&
        pair(X.getRowRangeTable(tab)) == (1, 3)
    @test where_(cells) == [(1, 1), (2, 1), (1, 3), (2, 3)] && at(tab, 1, 2) === nothing
    @test X.insertColumnTable(tab, int(1), X.DEFAULT)
    @test where_(cells) == [(2, 1), (3, 1), (2, 3), (3, 3)]
    @test [column(tab, x).index for x in 1:3] == map(int, 1:3)
    gap = table()
    ends = (put!(gap, 1, 1, 9, 9), put!(gap, 3, 1, 9, 9))
    @test X.insertRowTable(gap, int(1), X.DEFAULT)         # C reads the slots of the @nil between them
    @test where_(ends) == [(1, 2), (3, 2)]
    tab = table()                                          # a cell that spans the new row grows
    tall = cell(box(0, 0, 9, 9))
    X.rowSpanTableCell(tall, int(2))
    X.appendTable(tab, tall, int(1), int(1))
    X.insertRowTable(tab, int(2), X.DEFAULT)
    @test tall.row_span == int(3) && at(tab, 1, 2) == tall && at(tab, 1, 3) == tall
end

@testset "selection" begin                                 # table.c clearSelection- to getSelectionTable, sortRowsTable
    tab, cells = four()
    @test X.getSelectionTable(tab) === nothing
    @test X.selectionTable(tab, cells[2]) &&
        values_of(X.getSelectionTable(tab)) == [cells[2]]
    @test X.selectTable(tab, new(:ClassChain, cells[3], cells[1]))
    @test values_of(X.getSelectionTable(tab)) == cells[1:3]
    @test X.selectionTable(tab, X.NIL) && X.getSelectionTable(tab) === nothing
    @test X.sortRowsTable(tab, X.Code(X.NIL), int(2), int(9)) && where_(cells)[3] == (1, 2)   # one row
end

@testset "places" begin                                    # table.c getCellFromPositionTable, getCellsInRegionTable
    tab, cells = four()
    found(x, y, border=X.OFF) = X.getCellFromPositionTable(tab, point(x, y), border)
    @test found(10, 10) == cells[1] && found(60, 30) == cells[4]
    @test found(52, 10) === nothing && found(52, 10, X.ON) == cells[1]
    @test found(200, 10) === nothing
    X.deleteCellTable(tab, cells[2], X.ON)
    p = X.Point(found(60, 10))
    @test (p.x, p.y) == (int(2), int(1))
    @test values_of(X.getCellsInRegionTable(tab, area(1, 1, 2, 2))) == cells[[1, 3, 4]]
    @test values_of(X.getCellsInRegionTable(tab, area(3, 3, -2, -1))) == cells[3:4]
end

@testset "frame" begin                                     # table.c RedrawFrameTable, frame_border, r_hline, r_vline
    all_ = area(0, 0, 500, 500)
    for (kind, border, seen) in (
        (name("void"), 1, []), (X.NAME_box, 3, [(:r_box, 0, 0, 119, 67, 0, X.NIL)]),
        (X.NAME_above, 1, [(:r_line, 0, 0, 112, 0)]),
        (X.NAME_below, 3, [(:r_box, 0, 61, 113, 3, 0, X.GD.BLACK_COLOUR)]),
        (X.NAME_hsides, 1, [(:r_line, 0, 0, 112, 0), (:r_line, 0, 62, 112, 62)]),
        (X.NAME_vsides, 1, [(:r_line, 0, 0, 0, 61), (:r_line, 114, 0, 114, 61)])
    )
        tab, _ = four()
        X.frameTable(tab, kind)
        X.borderTable(tab, int(border))
        layout_of(tab)
        drawn()
        @test X.redrawForegroundTable(tab, all_) && boxes_and_lines() == seen
        X.redrawForegroundTable(tab, area(400, 400, 5, 5))
        @test isempty(drawn())
    end
end

@testset "rules" begin                                     # table.c RedrawRulesTableCell
    tab, cells = four()
    layout_of(tab)
    drawn()
    ruled(i, style) = (X.RedrawRulesTableCell(cells[i], style, 1); boxes_and_lines())
    @test ruled(1, X.NAME_all) == [(:r_box, 1, 1, 50, 24, 0, X.NIL)]
    @test ruled(1, X.NAME_cols) == [(:r_line, 51, 0, 51, 25)] &&
        isempty(ruled(2, X.NAME_cols))
    @test ruled(1, X.NAME_rows) == [(:r_line, 1, 25, 51, 25)] &&
        isempty(ruled(3, X.NAME_rows))
    @test isempty(ruled(1, X.NAME_groups))
    X.@assign column(tab, 1) end_group X.ON
    @test ruled(1, X.NAME_groups) == [(:r_line, 51, 0, 51, 25)]
    X.@assign row(tab, 1) end_group X.ON
    @test ruled(1, X.NAME_groups) == [(:r_line, 51, 0, 51, 25), (:r_line, 1, 25, 51, 25)]
    X.@assign cells[1] selected X.ON                       # drawn once, thicker
    X.RedrawRulesTableCell(cells[1], X.NAME_all, 1)
    @test [d[1:2] for d in drawn()] == [(:r_thickness, 2), (:r_box, 1)]
end

@testset "background" begin                                # table.c getBackground- to RedrawBackgroundTable
    tab, cells = four()
    layout_of(tab)
    X.@assign row(tab, 1) background c("row")
    X.@assign cells[1] background c("cell")
    drawn()
    X.redrawBackgroundTable(tab, area(0, 0, 500, 500))
    @test drawn_by(:r_fill) == [(1, 1, 50, 24, c("cell")), (52, 1, 60, 24, c("row"))]
    X.@assign column(tab, 2) background c("column")
    @test X.getBackgroundTableCell(cells[2]) == c("row")
    @test X.isDefault(X.getBackgroundTableCell(cells[4]))  # as in C: what the row has
    X.@assign row(tab, 1) selected X.ON
    @test [X.getSelectedTableCell(cl) for cl in cells] == [X.ON, X.ON, X.OFF, X.OFF]
end
