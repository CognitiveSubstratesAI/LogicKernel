# ORIGINAL: gra/coords.c, the affine maps between a graphical, its devices and the window. The objects are bare records with
# just the slots the functions read, so nothing of xpce is booted. Expected values are worked out from the C.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))

const X = XPCE

bare(T) = T(X.instance(UInt(0), UInt(0), UInt(0), X.slotcount(T)))
function bareclass(tree_index, neighbour_index)
    c = bare(X.Class)
    c.tree_index = tree_index
    c.neighbour_index = neighbour_index
    return c
end
function bare(T, class)
    o = bare(T)
    o.class = class
    return o
end

const Graphical_ = bareclass(1, 50)
const Device_ = bareclass(2, 20)
const Window_ = bareclass(3, 4)
const Figure_ = bareclass(5, 6)
const Other_ = bareclass(60, 61)
X.GD.ClassGraphical = Graphical_
X.GD.ClassDevice = Device_
X.GD.ClassWindow = Window_
X.GD.ClassFigure = Figure_
X.instance(X.NIL).class = X.instance(Other_)
X.instance(X.DEFAULT).class = X.instance(Other_)

function point(x, y)
    p = bare(X.Point)
    p.x = X.toInt(x)
    p.y = X.toInt(y)
    return p
end
function area(x, y, w, h)
    a = bare(X.Area)
    a.x, a.y, a.w, a.h = X.toInt(x), X.toInt(y), X.toInt(w), X.toInt(h)
    return a
end
function matrix(xx, xy, yx, yy, tx, ty)
    t = bare(X.Transform)
    t.xx, t.xy, t.yx, t.yy = X.toNum(xx), X.toNum(xy), X.toNum(yx), X.toNum(yy)
    t.tx, t.ty = X.toNum(tx), X.toNum(ty)
    return t
end
function window()
    w = bare(X.PceWindow, Window_)
    w.device = X.NIL
    w.offset = point(100, 200)
    return w
end
function figure(device, transform)
    f = bare(X.Figure, Figure_)
    f.device = device
    f.offset = point(10, 20)
    f.transform = transform
    return f
end
function graphical(device)
    g = bare(X.Graphical, Graphical_)
    g.device = device
    g.area = area(3, 4, 5, 6)
    return g
end

"Calls `f` with two `double *` and returns its verdict and what it wrote."
function out2(f, args...)
    a, b = Ref(NaN), Ref(NaN)
    return (f(args..., a, b), a[], b[])
end
"The same with four `int *`."
function out4(f, args...)
    r = (Ref(-1), Ref(-1), Ref(-1), Ref(-1))
    return (f(args..., r...), getindex.(r))
end

const quarter = matrix(0.0, -1.0, 1.0, 0.0, 0.0, 0.0)       # (x, y) -> (-y, x)

@testset "aff: composition and inverse" begin
    W = X.aff()
    X.aff_identity(W)
    X.aff_pre_translate(W, 10.0, 20.0)
    @test out2(X.aff_apply, W, 1.0, 2.0)[2:3] == (11.0, 22.0)
    # M * T(10, 20): the translation goes through M as well
    X.aff_pre_compose_transform(W, matrix(2.0, 0.0, 0.0, 4.0, 5.0, 7.0))
    @test out2(X.aff_apply, W, 1.0, 2.0)[2:3] == (27.0, 95.0)
    # W * T(1, 1): moves by W's linear part
    X.aff_post_translate(W, 1.0, 1.0)
    @test out2(X.aff_apply, W, 1.0, 2.0)[2:3] == (29.0, 99.0)
    inv = X.aff()
    @test X.aff_invert(W, inv)
    @test out2(X.aff_apply, inv, 29.0, 99.0)[2:3] == (1.0, 2.0)
    X.aff_identity(W)
    W.yy = 0.0
    @test !X.aff_invert(W, inv)
end

@testset "device to window: the window's own offset does not count" begin
    w = window()
    f = figure(w, X.NIL)
    @test out2(X.windowToDeviceLocalCoord, f, 11.0, 22.0) == (true, 1.0, 2.0)
    @test out2(X.graphicalToWindowCoord, graphical(f), 1.0, 1.0) == (true, 14.0, 25.0)
end

@testset "device to window: the transform comes before the offset" begin
    w = window()
    f = figure(w, quarter)
    gr = graphical(f)
    # (1, 1) -> (4, 5) in the figure -> (-5, 4) -> (5, 24)
    @test out2(X.graphicalToWindowCoord, gr, 1.0, 1.0) == (true, 5.0, 24.0)
    @test out2(X.windowToGraphicalCoord, gr, 5.0, 24.0) == (true, 1.0, 1.0)
    @test out4(X.deviceLocalAreaToWindowAABB, f, 3, 4, 5, 6) == (true, (0, 23, 6, 5))
end

@testset "outward rounding" begin
    f = figure(window(), matrix(0.5, 0.0, 0.0, 0.5, 0.0, 0.0))
    # x: 1.5 .. 4.0 -> 1 .. 4; y: 2.0 .. 4.5 -> 2 .. 5
    @test out4(X.deviceLocalAreaToWindowAABB, f, 3, 4, 5, 5) == (true, (11, 22, 3, 3))
end

@testset "no window, singular transform" begin
    lost = figure(X.NIL, X.NIL)
    @test !out2(X.windowToDeviceLocalCoord, lost, 1.0, 2.0)[1]
    @test !out2(X.graphicalToWindowCoord, graphical(lost), 1.0, 2.0)[1]
    @test !out4(X.deviceLocalAreaToWindowAABB, lost, 1, 2, 3, 4)[1]
    flat = figure(window(), matrix(1.0, 0.0, 0.0, 0.0, 0.0, 0.0))
    @test !out2(X.windowToDeviceLocalCoord, flat, 1.0, 2.0)[1]
    @test !out2(X.windowToGraphicalCoord, graphical(flat), 1.0, 2.0)[1]
end

@testset "graphicalToDeviceCoord: where the walk stops" begin
    w = window()
    outer = figure(w, X.NIL)
    inner = figure(outer, quarter)
    gr = graphical(inner)

    t = Ref{X.Device}(X.NIL)              # NIL: up to the window
    @test out2(X.graphicalToDeviceCoord, gr, t, 1.0, 1.0) == (true, 15.0, 44.0)
    @test t[] == w
    t = Ref{X.Device}(X.DEFAULT)
    @test out2(X.graphicalToDeviceCoord, gr, t, 1.0, 1.0) == (true, 15.0, 44.0)
    @test t[] == w
    t = Ref{X.Device}(outer)              # a given device: not further
    @test out2(X.graphicalToDeviceCoord, gr, t, 1.0, 1.0) == (true, 5.0, 24.0)
    @test t[] == outer
    t = Ref{X.Device}(inner)              # its own device: the area's origin only
    @test out2(X.graphicalToDeviceCoord, gr, t, 1.0, 1.0) == (true, 4.0, 5.0)
    t = Ref{X.Device}(figure(w, X.NIL))   # no ancestor
    @test !out2(X.graphicalToDeviceCoord, gr, t, 1.0, 1.0)[1]
    @test out2(X.graphicalToDeviceCoord, gr, nothing, 1.0, 1.0) == (true, 15.0, 44.0)

    t = Ref{X.Device}(X.NIL)
    @test out4(X.graphicalToDeviceAreaAABB, gr, t, 0, 0, 5, 6) == (true, (10, 43, 6, 5))
    @test t[] == w
    t = Ref{X.Device}(figure(w, X.NIL))
    @test !out4(X.graphicalToDeviceAreaAABB, gr, t, 0, 0, 5, 6)[1]
end

@testset "hasTransformInDeviceChain" begin
    w = window()
    one = figure(w, matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0))
    @test !X.hasTransformInDeviceChain(w)
    @test !X.hasTransformInDeviceChain(one)        # the identity is no transform
    turned = figure(one, quarter)
    @test X.hasTransformInDeviceChain(turned)
    @test X.hasTransformInDeviceChain(figure(turned, X.NIL))
    @test X.deviceChainHasTransform(graphical(turned))
    @test !X.deviceChainHasTransform(turned)       # its own transform does not count
end
