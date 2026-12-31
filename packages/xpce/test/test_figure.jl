# ORIGINAL: gra/figure.c, the device with a background, a transform and a visible member. Expected values are worked out
# from the C.
include("bare_records.jl")

const Figure_ = bareclass(10, 11)
const Graphical_ = bareclass(5, 20)
const Transform_ = bareclass(30, 31)
X.GD.ClassTransform = Transform_
X.GD.ClassGraphical = Graphical_

const LOCAL = Ref((1, 2, 3, 4))                              # the union of the members, in the figure's own coordinates
const SHADOW = Ref{Any}(nothing)
function setarea(a, v)
    a.x, a.y, a.w, a.h = int.(v)
    return true
end
replace_function(:DisplayedGraphical)
replace_function(:requestComputeDevice)
replace_function(:changedEntireImageGraphical)
replace_function(:changedAreaGraphical)
replace_function(:computeGraphicalsDevice)
replace_function(:computeLayoutDevice)
replace_function(:setGraphical)
replace_function(:DeviceGraphical)
replace_function(:assignGraphical)
replace_function(:getModifyElevation, (e, _, _) -> e)
replace_function(:qadSendv)
replace_function(:RedrawArea)
replace_function(:RedrawAreaGraphical)
replace_function(:r_offset, nothing)
replace_function(:r_push_transform, nothing)
replace_function(:r_pop_transform, nothing)
replace_function(:r_clip_path, nothing)
replace_function(:d_clip_done, nothing)
replace_function(:r_fill, nothing)
replace_function(:r_box, nothing)
replace_function(:r_3d_box, nothing)
replace_function(:r_drop_shadow, nothing)
replace_function(:ComputeGraphical)
define_function(:r_thickness, p -> nothing)
define_function(:r_dash, t -> nothing)
define_function(:r_transform_save, (x, y) -> (x, y))
define_function(:toShadow, s -> SHADOW[])
define_function(
    :newObject, (class, args...) -> (t=bare(X.Transform, class); X.identityTransform(t); t)
)
define_function(:initialiseDeviceGraphical, function (f, x, y, w, h)
    x[], y[], w[], h[] = numbers(f.area)
    return true
end)
define_function(:increaseArea, (a, n) -> begin
    x, y, w, h = numbers(a)
    m = X.valInt(n)
    setarea(a, (x - m, y - m, w + 2m, h + 2m))
end)
# device.c: the area becomes the union of the members, in the coordinates of the parent
define_function(
    :computeBoundingBoxDevice,
    d -> begin
        x, y, w, h = LOCAL[]
        setarea(d.area, (x + X.valInt(d.offset.x), y + X.valInt(d.offset.y), w, h))
    end
)

member(name) = bare(X.Graphical, Graphical_; name=name, displayed=X.OFF)
function figure(members...)
    f = bare(
        X.Figure, Figure_; graphicals=chain(members...), offset=point(10, 20), device=X.NIL
    )
    f.area = area(0, 0, 0, 0)
    f.local_area = area(0, 0, 0, 0)
    f.pen = f.border = f.radius = X.ZERO
    f.transform =
        f.background = f.elevation = f.clip_path = f.clip_area = f.layout_manager = X.NIL
    f.status = X.NAME_allActive
    f.request_compute = X.NIL
    f.badBoundingBox = X.ON
    return f
end
matrix(v...) = (t=bare(X.Transform, Transform_); X.set_transform(t, v...); t)
quarter() = matrix(0.0, -1.0, 1.0, 0.0, 0.0, 0.0)
names(seen) = first.(seen)

@testset "status" begin
    a, b, c = member(X.NAME_box), member(X.NAME_circle), member(X.NAME_line)
    f = figure(a, b, c)
    @test !X.nextStatusFigure(f)                               # all are visible: there is no next
    @test X.statusFigure(f, X.NAME_circle) && f.status == X.NAME_circle
    @test calls() == [
        (:DisplayedGraphical, a, X.OFF), (:DisplayedGraphical, b, X.ON),
        (:DisplayedGraphical, c, X.OFF),
        (:requestComputeDevice, f, X.DEFAULT)
    ]
    @test X.nextStatusFigure(f) && f.status == X.NAME_line
    @test X.nextStatusFigure(f) && f.status == X.NAME_box      # after the last one the first
    f.status = X.NAME_pen
    @test !X.nextStatusFigure(f)
    calls()
    # as upstream: all_active shows the members and leaves the slot
    @test X.statusFigure(f, X.NAME_allActive) && f.status == X.NAME_pen
    @test all(s[3] == X.ON for s in calls()[1:3])
end

@testset "display" begin
    f = figure()
    g = member(X.NAME_box)
    @test X.displayFigure(f, g, point(3, 4))
    @test calls() == [
        (:setGraphical, g, int(3), int(4), X.DEFAULT, X.DEFAULT), (:DeviceGraphical, g, f),
        (:DisplayedGraphical, g, X.ON)
    ]
    f.status = X.NAME_circle
    @test X.displayFigure(f, g, X.DEFAULT)
    @test calls() == [(:DeviceGraphical, g, f), (:DisplayedGraphical, g, X.OFF)]
    f.status = X.NAME_box
    @test X.displayFigure(f, g, X.DEFAULT) && last(calls())[3] == X.ON
end

@testset "bounding box" begin
    f = figure()
    calls()
    @test X.computeBoundingBoxFigure(f)
    @test numbers(f.area) == (11, 22, 3, 4) && numbers(f.local_area) == (1, 2, 3, 4)
    @test calls() == [(:changedAreaGraphical, f, int(0), int(0), int(0), int(0))]
    @test X.computeBoundingBoxFigure(f) && isempty(calls())    # the same area
    f.transform = quarter()
    @test X.computeBoundingBoxFigure(f)
    @test numbers(f.area) == (4, 21, 4, 3) && numbers(f.local_area) == (1, 2, 3, 4)
    @test calls() == [(:changedAreaGraphical, f, int(11), int(22), int(3), int(4))]
    f.transform = matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
    f.border = int(5)
    f.pen = int(1)
    @test X.computeBoundingBoxFigure(f) && numbers(f.area) == (5, 16, 15, 16)
    f.badBoundingBox = X.OFF
    calls()
    @test X.computeBoundingBoxFigure(f) && isempty(calls())
end

@testset "compute" begin
    f = figure()
    @test X.computeFigure(f) && isempty(calls())
    f.request_compute = X.DEFAULT
    @test X.computeFigure(f) && X.isNil(f.request_compute)
    @test names(calls()) ==
        [:computeGraphicalsDevice, :computeLayoutDevice, :changedAreaGraphical]
    # with a pen or a background the outline is repainted as well
    f = figure()
    f.background = X.DEFAULT
    f.request_compute = X.DEFAULT
    @test X.computeFigure(f)
    @test count(==(:changedAreaGraphical), names(calls())) == 2
end

@testset "draw the members" begin
    a, b = member(X.NAME_box), member(X.NAME_circle)
    f = figure(a, b)
    r = area(15, 25, 30, 40)
    X.RedrawChildrenFigure(f, r)
    seen = calls()
    @test names(seen) ==
        [:r_offset, :RedrawArea, :RedrawArea, :r_offset, :RedrawAreaGraphical]
    @test seen[1][2:3] == (10, 20) && seen[4][2:3] == (-10, -20)
    @test numbers(r) == (15, 25, 30, 40)

    f.transform = quarter()
    f.local_area = area(1, 2, 3, 4)
    f.layout_manager = bare(X.LayoutManager, Other_)
    f.clip_path = bare(X.Path, Other_; kind=X.NAME_poly, points=chain(), offset=point(1, 2),
        radius=int(3), closed=X.ON, fill_rule=X.NAME_winding, interpolation=X.NIL)
    X.RedrawChildrenFigure(f, r)
    seen = calls()
    @test names(seen) == [
        :r_offset, :qadSendv, :r_push_transform, :ComputeGraphical, :r_clip_path,
        :RedrawArea, :RedrawArea,
        :d_clip_done, :r_pop_transform, :qadSendv, :r_offset, :RedrawAreaGraphical
    ]
    @test seen[5][3:end] == (1.0, 2.0, 3.0, true, X.NAME_winding)
    @test seen[2][3] == X.NAME_redrawBackground && seen[10][3] == X.NAME_redrawForeground
    @test numbers(r) == (15, 25, 30, 40)
    X.Path(f.clip_path).kind = X.NAME_smooth                           # smooth without points between: no clip
    @test !X.clipPathChildren(f)
end

@testset "draw the box" begin
    f = figure()
    f.area = area(1, 2, 3, 4)
    calls()
    @test X.isNil(X.RedrawBoxFigure(f, f.area)) && isempty(calls())
    bg = bare(X.Image, Other_)
    f.background = bg
    @test X.RedrawBoxFigure(f, f.area) == bg && calls() == [(:r_fill, 1, 2, 3, 4, bg)]
    f.radius = int(6)
    @test X.RedrawBoxFigure(f, f.area) == bg && calls() == [(:r_box, 1, 2, 3, 4, 6, bg)]
    e = bare(X.Elevation, Other_; background=X.DEFAULT)
    f.elevation = e
    @test X.RedrawBoxFigure(f, f.area) == X.DEFAULT &&
        calls() == [(:r_3d_box, 1, 2, 3, 4, 6, e, true)]
end

@testset "transform" begin
    f = figure()
    calls()
    @test X.scaleFigureMethod(f, X.toNum(2.0), X.DEFAULT) && X.notNil(f.transform)
    t = f.transform
    @test names(calls()) == [:requestComputeDevice, :changedEntireImageGraphical]
    @test X.translateFigure(f, int(3), int(4)) && f.transform == t      # the one transform of the figure
    @test X.valNum.((t.xx, t.yy, t.tx, t.ty)) == (2.0, 2.0, 6.0, 8.0)
    calls()
    @test X.transformFigure(f, t)                              # the same one: still painted again
    @test names(calls()) == [:requestComputeDevice, :changedEntireImageGraphical]
end

@testset "background, blend and border" begin
    f = figure()
    e = bare(X.Elevation, Other_)
    bg = bare(X.Image, Other_)
    f.elevation = e
    calls()
    @test X.backgroundFigure(f, bg) && f.background == bg
    @test calls() == [
        (:getModifyElevation, e, X.NAME_colour, bg), (:changedEntireImageGraphical, f)
    ]
    @test X.backgroundFigure(f, bg) && isempty(calls())
    @test X.backgroundFigure(f, X.NIL) &&
        first(calls()) == (:getModifyElevation, e, X.NAME_colour, X.DEFAULT)
    @test X.borderFigure(f, X.ZERO) && isempty(calls())
    @test X.borderFigure(f, X.ONE) && calls() == [(:requestComputeDevice, f, X.DEFAULT)]
    f.blend = X.NAME_box
    @test X.blendFigure(f, X.NAME_box) && isempty(calls())
end
