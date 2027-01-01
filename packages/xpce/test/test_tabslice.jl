# ORIGINAL: test of packages/xpce/src/fmt/tabslice.jl. The expected values are worked out from tabslice.c (no xpce runs here).
include("booted_boxes.jl")

@testset "make" begin                                      # tabslice.c initialiseTableSlice, -Column, -Row
    col, r = held(X.TableColumn(new(:ClassTableColumn))),
    held(X.TableRow(new(:ClassTableRow)))
    @test col.alignment == X.NAME_left && r.alignment == X.NAME_top
    @test held(X.TableRow(new(:ClassTableRow, X.NAME_center))).alignment == X.NAME_center
    for s in (col, r)
        @test all(==(X.ZERO), (s.index, s.width, s.reference, s.position))
        @test s.displayed == X.ON && all(==(X.OFF), (s.fixed, s.selected, s.end_group))
        @test X.isDefault(s.background) && X.isNil(s.name)
    end
end

@testset "attributes" begin                                # tabslice.c endGroup-, width-, displayedTableSlice
    tab, _ = four()
    layout_of(tab)
    col = column(tab, 1)
    @test X.endGroupTableSlice(col, X.ON) && col.end_group == X.ON && tab.changed == X.ON
    @test X.isNil(tab.request_compute)
    @test X.widthTableSlice(col, int(80)) && col.fixed == X.ON &&
        tab.request_compute == X.ON
    @test X.widthTableSlice(col, X.DEFAULT) && col.fixed == X.OFF && col.width == int(80)
    @test layout_of(tab)[3] == 113
    @test X.displayedTableSlice(col, X.OFF) && tab.request_compute == X.ON
    @test X.selectedTableColumn(col, X.ON) && col.selected == X.ON
    @test X.backgroundTableRow(row(tab, 1), c("bg")) && row(tab, 1).background == c("bg")
    X.@assign col name name("left")
    @test X.getColumnTable(tab, name("left"), X.OFF) == col
    @test X.getColumnTable(tab, name("right"), X.OFF) === nothing
end

@testset "cells" begin                                     # tabslice.c getCell-, cell-, index-, appendTableRow
    tab, cells = four()
    X.computeTable(tab)
    X.@assign column(tab, 2) name name("second")
    @test X.getCellTableRow(row(tab, 1), int(2)) == cells[2]
    @test X.getCellTableRow(row(tab, 1), name("second")) == cells[2]
    @test X.getCellTableRow(row(tab, 1), int(3)) === nothing
    @test X.getCellTableColumn(column(tab, 2), int(2)) == cells[4]
    r = held(X.TableRow(new(:ClassTableRow)))
    wide, small = cell(box(0, 0, 1, 1)), cell(box(0, 0, 1, 1))
    X.colSpanTableCell(wide, int(2))
    @test X.appendTableRow(r, wide) && X.appendTableRow(r, small)
    @test r.size == int(3) && slots((wide, small), :column) == [1, 3]
    @test X.getCellTableRow(r, int(2)) == wide
    gap = table()
    first_, last_ = put!(gap, 1, 1, 9, 9), put!(gap, 3, 1, 9, 9)
    @test X.indexTableRow(row(gap, 1), int(4))             # C reads the slots of the @nil between them
    @test slots((first_, last_), :row) == [4, 4] && row(gap, 1).index == int(4)
end

@testset "compute" begin                                   # tabslice.c computeTableColumn, computeTableRow
    tab, cells = four()
    layout_of(tab)
    @test slots((column(tab, 1), column(tab, 2)), :width) == [50, 60]
    @test slots((row(tab, 1), row(tab, 2)), :width) == [24, 34]
    X.halignTableCell(cells[3], X.NAME_reference)          # a box has no <-reference: its left side
    X.valignTableCell(cells[3], X.NAME_reference)
    @test X.computeTableColumn(column(tab, 1)) && X.computeTableRow(row(tab, 2))
    @test (column(tab, 1).width, column(tab, 1).reference) == (int(50), int(5))
    @test (row(tab, 2).width, row(tab, 2).reference) == (int(34), int(2))
    @test X.computeRubberTableColumn(column(tab, 1)) && column(tab, 1).rubber.level == X.ONE
    empty_ = X.getColumnTable(tab, int(7), X.ON)
    @test X.rubberTableSlice(empty_, X.DEFAULT) && X.isNil(empty_.rubber)
end

@testset "for all" begin                                   # tabslice.c forAllTableColumn
    tab, _ = four()
    X.computeTable(tab)
    is_row(y) = new(:ClassEqual, X.GD.ARG[2], int(y))
    @test !X.forAllTableColumn(column(tab, 1), is_row(1))  # it stops where the code fails
    single = table()
    put!(single, 1, 1, 9, 9)
    X.computeTable(single)
    @test X.forAllTableColumn(column(single, 1), is_row(1))
end
