# ORIGINAL: gra/device.c, the graphical with members: bounding box, position, selection and the matrix of the dialog layout.
# Expected values are worked out from the C.
include("bare_records.jl")

const Device_ = bareclass(10, 15)
const Graphical_ = bareclass(5, 30)
const Window_ = bareclass(12, 13)
const Chain_ = bareclass(31, 32)
X.GD.ClassDevice = Device_
X.GD.ClassGraphical = Graphical_
X.GD.ClassWindow = Window_
X.GD.ClassChain = Chain_
X.GD.TypeGraphical = bare(X.PceType, Other_)

function setarea(a, v)
    a.x, a.y, a.w, a.h = int.(v)
    return true
end
# adt/area.c
define_function(:clearArea, a -> setarea(a, (0, 0, 0, 0)))
define_function(
    :relativeMoveArea,
    (a, p) -> begin
        x, y, w, h = numbers(a)
        setarea(a, (x + X.valInt(p.x), y + X.valInt(p.y), w, h))
    end
)
define_function(
    :relativeMoveBackArea,
    (a, p) -> begin
        x, y, w, h = numbers(a)
        setarea(a, (x - X.valInt(p.x), y - X.valInt(p.y), w, h))
    end
)
define_function(
    :unionNormalisedArea,
    (a, b) -> begin
        (ax, ay, aw, ah), (bx, by, bw, bh) = numbers(a), numbers(b)
        aw == 0 && ah == 0 && return setarea(a, (bx, by, bw, bh))
        x, y = min(ax, bx), min(ay, by)
        setarea(a, (x, y, max(ax + aw, bx + bw) - x, max(ay + ah, by + bh) - y))
    end
)
define_function(
    :intersectionArea,
    (a, b) -> begin
        (ax, ay, aw, ah), (bx, by, bw, bh) = numbers(a), numbers(b)
        x, y = max(ax, bx), max(ay, by)
        w, h = min(ax + aw, bx + bw) - x, min(ay + ah, by + bh) - y
        (w < 0 || h < 0) && return false
        setarea(a, (x, y, w, h))
    end
)
define_function(:getSizeChain, c -> X.Chain(c).size)
define_function(:checkType, (v, t, ctx) -> v)
const PROPERTIES = Dict{Any, Any}()                          # what a dialog item answers
define_function(
    :getPCE, (o, name) -> get(PROPERTIES, (X.rawptr(o), X.instance(name)), nothing)
)
const PLACED = Any[]
define_function(
    :getMemberHashTable, (t, o) -> any(==(X.rawptr(o)), PLACED) ? X.ON : nothing
)
define_function(:appendHashTable, (t, o, v) -> (push!(PLACED, X.rawptr(o)); true))
replace_function(:sendPCE)
replace_function(:qadSendv)
replace_function(:r_offset, nothing)
replace_function(:clipGraphical, nothing)
replace_function(:unclipGraphical, nothing)
replace_function(:ComputeGraphical)
replace_function(:setGraphical)
replace_function(:changedAreaGraphical)
replace_function(:updateConnectionsGraphical)
replace_function(:getDeleteSuffixName, (n, s) -> n == X.NAME_box ? X.NAME_circle : nothing)
replace_function(:errorPce, false)
replace_function(:CtoName, s -> X.NAME_arrow)
const SIZES = Ref{Any}(s -> s.ideal)                         # what the space is divided into
const DIVIDED = Any[]
define_function(
    :distribute_stretches,
    function (s, n, width)
        push!(DIVIDED, ([(e.ideal, e.stretch, e.shrink) for e in s], n, width))
        foreach(e -> e.size = SIZES[](e), s)
        return true
    end
)

graphical(a...; shown=X.ON) =
    bare(
        X.Graphical,
        Graphical_;
        area=area(a...),
        displayed=shown,
        device=X.NIL,
        name=X.NAME_box
    )
function device(members...; class=Device_)
    d = bare(
        X.Device, class; graphicals=chain(members...), offset=point(10, 20), level=int(2)
    )
    d.area = area(0, 0, 0, 0)
    d.device = d.layout_manager = d.clip_area = d.request_compute = X.NIL
    d.badBoundingBox = X.ON
    return d
end

@testset "bounding box" begin
    d = device(
        graphical(1, 2, 3, 4),
        graphical(-100, -100, 5, 5; shown=X.OFF),
        graphical(10, 10, 5, 5)
    )
    old = Vector{X.PceAny}(nothing, 4)
    @test X.updateBoundingBoxDevice(d, old)
    @test numbers(d.area) == (11, 22, 14, 13) && old == int.([0, 0, 0, 0])
    @test !X.updateBoundingBoxDevice(d, old) && old == int.([11, 22, 14, 13])

    d.area = area(1, 1, 1, 1)
    calls()
    @test X.computeBoundingBoxDevice(d) && d.badBoundingBox == X.OFF
    @test only(calls())[1:4] == (:qadSendv, d, X.NAME_changedUnion, 4)
    d.badBoundingBox = X.ON
    @test X.computeBoundingBoxDevice(d) && isempty(calls())
    # clipped, in the coordinates of the members
    d.badBoundingBox = X.ON
    d.clip_area = area(0, 0, 12, 5)
    @test X.computeBoundingBoxDevice(d) && numbers(d.area) == (11, 22, 11, 3)
    d.badBoundingBox = X.ON
    d.clip_area = area(500, 500, 1, 1)
    @test X.computeBoundingBoxDevice(d) && numbers(d.area) == (11, 22, 0, 0)
end

@testset "coordinates while drawing" begin
    d = device()
    a = area(15, 25, 30, 40)
    ctx = X.device_draw_context(X.ZERO, X.ZERO, X.ZERO, X.ZERO)
    calls()
    @test X.EnterRedrawAreaDevice(d, a, ctx) && numbers(a) == (5, 5, 30, 40)
    X.ExitRedrawAreaDevice(d, a, ctx)
    @test numbers(a) == (15, 25, 30, 40)
    @test calls() == [(:r_offset, 10, 20), (:r_offset, -10, -20)]
    d.clip_area = area(0, 0, 10, 10)
    @test X.EnterRedrawAreaDevice(d, a, ctx) && numbers(a) == (5, 5, 5, 5)
    X.ExitRedrawAreaDevice(d, a, ctx)
    @test first.(calls()) == [:r_offset, :clipGraphical, :unclipGraphical, :r_offset]
    d.clip_area = area(100, 100, 1, 1)
    @test !X.EnterRedrawAreaDevice(d, a, ctx) && numbers(a) == (15, 25, 30, 40)
    calls()
    @test !X.EnterRedrawAreaDevice(d, area(1, 1, 0, 5), ctx) && isempty(calls())
end

@testset "position" begin
    g = graphical(0, 0, 1, 1)
    d = device(g)
    d.area = area(11, 22, 3, 4)
    calls()
    @test X.geometryDevice(d, int(6), X.DEFAULT, int(100), int(100))
    @test numbers(d.area) == (6, 22, 3, 4)                     # the size is that of the members
    @test (X.valInt(d.offset.x), X.valInt(d.offset.y)) == (5, 20)
    @test calls() == [
        (:ComputeGraphical, d),
        (:changedAreaGraphical, d, int(11), int(22), int(3), int(4)),
        (:updateConnectionsGraphical, g, int(1)), (:updateConnectionsGraphical, d, int(1))
    ]
    @test X.geometryDevice(d, int(6), int(22), X.DEFAULT, X.DEFAULT) && length(calls()) == 1
    # the position is that of the reference point, not of the area
    @test X.xDevice(d, int(0))
    @test last(calls()) == (:setGraphical, d, int(1), int(22), X.DEFAULT, X.DEFAULT)
    @test X.positionDevice(d, point(5, 30))
    @test last(calls()) == (:setGraphical, d, int(6), int(32), X.DEFAULT, X.DEFAULT)
end

@testset "selection" begin
    a, b, c = graphical(0, 0, 1, 1), graphical(0, 0, 1, 1), graphical(0, 0, 1, 1)
    d = device(a, b, c)
    calls()
    said() = [(s[2], s[4]) for s in calls() if s[1] == :sendPCE && s[3] == X.NAME_selected]
    @test X.selectionDevice(d, chain(c, a; class=Chain_)) &&
        said() == [(a, X.ON), (b, X.OFF), (c, X.ON)]
    @test X.selectionDevice(d, chain(; class=Chain_)) &&
        said() == [(a, X.OFF), (b, X.OFF), (c, X.OFF)]
    @test X.selectionDevice(d, b) && said() == [(a, X.OFF), (b, X.ON), (c, X.OFF)]
end

@testset "layout manager, members by name" begin
    d = device()
    m1, m2 = bare(X.LayoutManager, Other_), bare(X.LayoutManager, Other_)
    calls()
    @test X.layoutManagerDevice(d, m1) && d.layout_manager == m1
    @test calls() == [(:qadSendv, m1, X.NAME_attach, 1, X.PceAny[X.instance(d)])]
    @test X.layoutManagerDevice(d, m1) && isempty(calls())
    @test X.layoutManagerDevice(d, m2)
    @test [s[2:3] for s in calls()] == [(m1, X.NAME_detach), (m2, X.NAME_attach)]
    @test X.layoutManagerDevice(d, X.NIL) &&
        [s[2:3] for s in calls()] == [(m2, X.NAME_detach)]
    @test X.getCatchAllDevice(d, X.NAME_line) === nothing
    @test last(calls()) == (:errorPce, d, X.NAME_noBehaviour, X.NAME_arrow, X.NAME_line)
end

"A matrix with these columns, each a list of units."
function layout(columns...)
    columns = [collect(X.unit, c) for c in columns]
    return X.PceMatrix(length(columns), length(first(columns)), columns)
end
cell(item=X.NIL; height=0, depth=0, right=0, left=0, h=0, v=0, alignment=X.NAME_column) =
    X.unit(X.Graphical(item), 0, height, depth, right, left, h, v, alignment, UInt(0))

@testset "grow the matrix" begin
    rows, columns = X.S_device.max_rows, X.S_device.max_columns
    X.S_device.max_rows, X.S_device.max_columns = 3, 3
    start() = X.PceMatrix(0, 0, [[cell(; left=10x + y) for y in 0:2] for x in 0:2])
    lefts(m, nx, ny) = [[X.unitAt(m, x, y).left for y in 0:(ny - 1)] for x in 0:(nx - 1)]
    m, nx, ny = start(), Ref(2), Ref(2)
    @test X.shift_x_matrix(m, nx, ny) && (nx[], ny[]) == (3, 2)
    @test lefts(m, 3, 2) == [[0, 0], [0, 1], [10, 11]]
    @test X.isNil(X.unitAt(m, 0, 0).item)
    X.unitAt(m, 0, 0).left = 99                                # the places are copies
    @test X.unitAt(m, 0, 1).left == 0 && X.empty_unit.left == 0
    @test !X.shift_x_matrix(m, nx, ny) && !X.expand_x_matrix(m, nx, ny) && nx[] == 3
    m, nx, ny = start(), Ref(2), Ref(2)
    @test X.shift_y_matrix(m, nx, ny) && (nx[], ny[]) == (2, 3)
    @test lefts(m, 2, 3) == [[0, 0, 1], [0, 10, 11]]
    @test !X.shift_y_matrix(m, nx, ny) && !X.expand_y_matrix(m, nx, ny) && ny[] == 3
    m, nx, ny = start(), Ref(2), Ref(2)
    @test X.expand_x_matrix(m, nx, ny) && X.expand_y_matrix(m, nx, ny)
    @test lefts(m, 3, 3) == [[0, 1, 0], [10, 11, 0], [0, 0, 0]]
    X.free_matrix_columns(m, 2)
    @test isempty(m.units[1]) && isempty(m.units[2]) && length(m.units[3]) == 3
    @test X.grow_max_matrix(3, 2) == 1 &&
        (X.S_device.max_columns, X.S_device.max_rows) == (6, 3)
    @test X.grow_max_matrix(3, 3) == 1 &&
        (X.S_device.max_columns, X.S_device.max_rows) == (6, 6)
    X.S_device.max_rows, X.S_device.max_columns = rows, columns
end

@testset "place the items by their neighbours" begin
    d = device()
    label, field, top, other = ntuple(_ -> graphical(0, 0, 1, 1), 4)
    foreach(g -> g.device = d, (label, field, top, other))
    set(o, name, v) = PROPERTIES[(X.instance(o), X.instance(name))] = X.rawptr(v)
    foreach(g -> set(g, X.NAME_autoAlign, X.ON), (label, field, top))
    # `label` stands right of `field`, which stands below `top`; `other` does not take part
    set(field, X.NAME_left, label)
    set(label, X.NAME_right, field)
    set(top, X.NAME_above, field)
    set(field, X.NAME_below, top)
    set(top, X.NAME_alignment, X.NAME_center)
    m = X.PceMatrix(0, 0, [X.newColumn_device() for _ in 1:X.S_device.max_columns])
    nx, ny = Ref(0), Ref(0)
    @test X.placeDialogItem(d, m, label, 0, 0, nx, ny)
    @test (nx[], ny[]) == (2, 2)
    where_is(g) = [(x, y) for x in 0:1 for y in 0:1 if X.unitAt(m, x, y).item == g]
    @test where_is(label) == [(1, 1)]                          # moved twice: `field` and `top` came to stand before it
    @test where_is(field) == [(0, 1)] && where_is(top) == [(0, 0)]
    @test X.unitAt(m, 1, 1).alignment == X.NAME_left &&
        X.unitAt(m, 0, 0).alignment == X.NAME_center
    @test X.placeDialogItem(d, m, other, 0, 0, nx, ny) && length(PLACED) == 3
end

@testset "columns and rows" begin
    m = layout(
        [cell(; left=3, right=20, h=100), cell(; right=8, h=50)],
        [cell(; left=1, right=30), cell(; right=9, alignment=X.NAME_left)]
    )
    X.determineXColumns(m, size_(10, 7), X.DEFAULT, size_(5, 6))
    @test [X.unitAt(m, x, y).x for x in 0:1 for y in 0:1] == [5, 5, 38, 23]

    empty!(DIVIDED)
    X.stretchColumns(m, size_(10, 7), X.DEFAULT, size_(5, 6))
    @test isempty(DIVIDED)                                     # no size given: nothing to divide
    SIZES[] = s -> s.ideal + 10
    X.stretchColumns(m, size_(10, 7), size_(100, 50), size_(5, 6))
    @test only(DIVIDED) == ([(23, 100, 100), (31, 0, 0)], 2, 80)
    @test X.unitAt(m, 0, 0).right == 30 && X.unitAt(m, 1, 0).right == 40
    @test X.unitAt(m, 0, 1).right == 8                         # C: units[x][0] only

    g = graphical(0, 0, 1, 1)
    rows(v) = layout(
        [cell(g; height=10, depth=5, v=v), cell(g; height=8, depth=2)],
        [cell(; height=10, depth=5), cell(; height=8, depth=2)]
    )
    empty!(DIVIDED)
    m = rows(100)
    X.stretchRows(m, 40)
    @test only(DIVIDED) == ([(15, 100, 100), (10, 0, 0), (0, 0, 0)], 3, 40)
    @test [X.unitAt(m, x, y).depth for x in 0:1 for y in 0:1] == [15, 12, 15, 12]
    # no row wants more: the filler below the last row takes it
    empty!(DIVIDED)
    SIZES[] = s -> s.ideal - 1
    m = rows(0)
    X.stretchRows(m, 40)
    @test only(DIVIDED)[1] == [(15, 0, 0), (10, 0, 0), (0, 1, 0)]
    @test X.unitAt(m, 0, 0).depth == 5 && X.unitAt(m, 0, 1).depth == 2  # a row that may not shrink stays
end

@testset "change an item only when it moves" begin
    g = graphical(1, 2, 3, 4)
    calls()
    @test !X.adjustDialogItem(g, int(1), X.DEFAULT, int(3), X.DEFAULT) && isempty(calls())
    @test X.adjustDialogItem(g, int(1), X.DEFAULT, int(3), int(5))
    @test only(calls()) ==
        (:qadSendv, g, X.NAME_geometry, 4, X.PceAny[int(1), X.DEFAULT, int(3), int(5)])
    w = bare(X.PceWindow, Window_; decoration=g)               # a window with a frame: the frame is told
    @test X.adjustDialogItem(w, int(9), X.DEFAULT, X.DEFAULT, X.DEFAULT) &&
        only(calls())[2] == g
end

@testset "declaration" begin
    for r in X.send_device
        @test r.arity == (
            if r.types isa Vector
                length(r.types)
            elseif r.types === nothing
                0
            else
                1
            end
        )
    end
end
