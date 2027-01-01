# ORIGINAL: evt/resizetabslice.c: the border of which column or row is dragged. Expected values are worked out from the C.
include("bare_events.jl")

const Table_ = bareclass(40, 41)
const Cell_ = bareclass(42, 43)
X.GD.ClassTable = Table_
X.GD.ClassTableCell = Cell_
CLASSVAR[X.rawptr(X.NAME_marginFraction)] = int(4)
CLASSVAR[X.rawptr(X.NAME_marginWidth)] = int(15)
const table = bare(X.Table, Table_)
const col = bare(X.TableColumn, Other_; position=int(10), width=int(40))
const row = bare(X.TableRow, Other_; position=int(5), width=int(20))
const FOUND = Ref{Any}(nothing)                              # what is below the pointer
const ASKED = Any[]
define_function(:getCellFromPositionTable, (tab, ev, onborder) -> FOUND[])
define_function(:getColumnTable, (tab, x, create) -> (push!(ASKED, (x, create)); col))
define_function(:getRowTable, (tab, y, create) -> (push!(ASKED, (y, create)); row))
define_function(:table_column_range, (tab, from, to) -> (from[]=1; to[]=5; nothing))
define_function(:table_row_range, (tab, from, to) -> (from[]=1; to[]=5; nothing))
define_function(:tempObject, (class, x, y) -> point(X.valInt(x), X.valInt(y)))
const POINTED = Any[]
define_function(:pointerGraphical, (gr, p) -> (push!(POINTED, xy(p)); true))
define_function(:considerPreserveObject, o -> nothing)
replace_function(:sendv)

const ev = event(X.NAME_msLeftDown; on=bare(X.Device, Device_; layout_manager=table))
slice(mode; slots...) =
    gesture(X.ResizeTableSliceGesture; mode=mode, min_size=size_(10, 10), slots...)
cell(c, r) = bare(X.TableCell, Cell_; column=c, row=r)

@testset "the border" begin
    g = slice(X.NAME_column)
    function at(p)
        AT[] = p
        X.verifyResizeTableSliceGesture(g, ev) || return nothing
        return g.mode == X.NAME_column ? X.valInt(g.column) : X.valInt(g.row)
    end
    @test at((19, 0)) === nothing                              # nothing there
    FOUND[] = cell(int(2), int(3))
    @test at((19, 0)) == 1 && X.isNil(g.row)                   # the left border is that of the column before
    @test at((20, 0)) === nothing && at((40, 0)) === nothing && at((41, 0)) == 2
    @test last(ASKED, 2) == [(int(3), X.ON), (int(2), X.ON)]
    FOUND[] = cell(int(1), int(3))
    @test at((19, 0)) === nothing && X.isNil(g.column) && at((41, 0)) == 1      # there is none before the first
    FOUND[] = cell(X.NIL, int(3))
    @test at((41, 0)) === nothing
    FOUND[] = point(4, 1)                                      # no cell: a place in the table
    @test at((41, 0)) == 4
    g.mode = X.NAME_row
    @test at((0, 9)) === nothing && at((0, 21)) == 1
    FOUND[] = point(4, 2)
    @test at((0, 9)) == 1 && at((0, 10)) === nothing && at((0, 20)) === nothing &&
        at((0, 21)) == 2
    @test !X.verifyResizeTableSliceGesture(g, event(X.NAME_msLeftDown))         # no device
    @test !X.verifyResizeTableSliceGesture(
        g, event(X.NAME_msLeftDown; on=bare(X.Device, Device_; layout_manager=X.NIL))
    )
end

@testset "drag" begin
    AT[] = (100, 90)
    g = slice(X.NAME_column; column=int(2), row=X.NIL)
    calls()
    @test X.initiateResizeTableSliceGesture(g, ev)
    @test calls() ==
        [(:sendv, window, X.NAME_focusCursor, 1, [X.rawptr(X.NAME_sbHDoubleArrow)])]
    @test pop!(POINTED) == (50, 90)
    @test X.dragResizeTableSliceGesture(g, ev) &&
        said() == [(table, X.NAME_userResizeSlice, col, int(90))]
    AT[] = (15, 90)
    @test X.terminateResizeTableSliceGesture(g, ev) && last(only(said())) == int(10)            # the least
    r = slice(X.NAME_row; row=int(2), column=X.NIL)
    @test X.initiateResizeTableSliceGesture(r, ev) && pop!(POINTED) == (15, 25)
    @test last(only(calls())) == [X.rawptr(X.NAME_sbVDoubleArrow)]
    @test X.dragResizeTableSliceGesture(r, ev) &&
        said() == [(table, X.NAME_userResizeSlice, row, int(85))]
    @test !X.dragResizeTableSliceGesture(r, event(X.NAME_msLeftDrag))
    NEW[] = (class, args...) -> size_(7, 7)
    @test X.initialiseResizeTableSliceGesture(r, X.NAME_column, X.NAME_middle, X.DEFAULT)
    @test r.mode == X.NAME_column && r.button == X.NAME_middle &&
        X.valInt(r.min_size.w) == 7
end
