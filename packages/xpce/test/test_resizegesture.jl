# ORIGINAL: evt/resizegesture.c: which sides are taken, and the area they give. Expected values are worked out from the C.
include("bare_events.jl")

const POINTED = Any[]
define_function(:tempObject, (class, x, y) -> point(X.valInt(x), X.valInt(y)))
define_function(:pointerGraphical, (gr, p) -> (push!(POINTED, (gr, xy(p))); true))
define_function(:considerPreserveObject, o -> nothing)
CLASSVAR[X.rawptr(X.NAME_marginFraction)] = int(4)
CLASSVAR[X.rawptr(X.NAME_marginWidth)] = int(15)
const K, L, R = X.NAME_keep, X.NAME_left, X.NAME_right
const T, B = X.NAME_top, X.NAME_bottom
const ev = event(X.NAME_msLeftDown)                          # on 10,20 100 x 40

@testset "initialise" begin
    g = gesture(X.ResizeGesture)
    NEW[] = (class, args...) -> size_(0, 0)
    calls()
    @test X.initialiseResizeGesture(g, X.NAME_middle, X.DEFAULT) &&
        g.button == X.NAME_middle
    @test g.h_mode == K && g.v_mode == K && last(calls()) == (:newObject, Size_)
    CLASSVAR[X.rawptr(X.NAME_minSize)] = X.rawptr(size_(3, 3))
    @test X.initialiseResizeGesture(g, X.NAME_middle, X.DEFAULT) &&
        X.valInt(g.min_size.w) == 3
end

@testset "the sides" begin
    g = gesture(X.ResizeGesture)
    sides(at) = (AT[]=at; X.verifyResizeGesture(g, ev) ? (g.h_mode, g.v_mode) : nothing)
    @test sides((14, 20)) == (L, K) && sides((15, 20)) === nothing              # 15 pixels
    @test sides((86, 20)) == (R, K) && sides((85, 20)) === nothing
    @test sides((50, 9)) == (K, T) && sides((50, 10)) === nothing               # a quarter
    @test sides((50, 31)) == (K, B) && sides((50, 30)) === nothing
    @test sides((0, 0)) == (L, T) && sides((99, 39)) == (R, B)
    @test !X.verifyResizeGesture(
        g, event(X.NAME_msLeftDown; on=bare(X.Graphical, Graphical_; device=X.NIL))
    )
    @test !X.verifyResizeGesture(g, event(X.NAME_msLeftDown; on=point(1, 2)))
end

@testset "cursor and pointer" begin
    g = gesture(X.ResizeGesture)
    AT[] = (33, 22)
    function start(h, v)
        g.h_mode, g.v_mode = h, v
        calls()
        empty!(POINTED)
        @test X.initiateResizeGesture(g, ev)
        s = only(said())
        @test s[1:2] == (window, X.NAME_focusCursor)
        @test only(POINTED)[1] == receiver
        return (s[3], only(POINTED)[2])
    end
    @test start(L, T) == (X.NAME_topLeftCorner, (0, 0)) &&
        start(R, T) == (X.NAME_topRightCorner, (100, 0))
    @test start(L, B) == (X.NAME_bottomLeftCorner, (0, 40)) &&
        start(R, B) == (X.NAME_bottomRightCorner, (100, 40))
    @test start(K, T) == (X.NAME_topSide, (33, 0)) &&
        start(K, B) == (X.NAME_bottomSide, (33, 40))
    @test start(L, K) == (X.NAME_leftSide, (0, 22)) &&
        start(R, K) == (X.NAME_rightSide, (100, 22))
    g.h_mode, g.v_mode = K, K
    @test !X.setCursorResizeGesture(g, window) && isempty(said())
end

@testset "drag" begin
    g = gesture(X.ResizeGesture; min_size=size_(3, 3), max_size=X.NIL)
    function to(h, v, at)
        g.h_mode, g.v_mode = h, v
        AT[] = at
        calls()
        @test X.dragResizeGesture(g, ev)
        s = only(said())
        @test s[1:2] == (receiver, X.NAME_doSet)
        return X.valInt.(s[3:end])
    end
    @test to(L, T, (30, 5)) == (40, 25, 70, 35) && to(R, T, (120, 5)) == (10, 25, 120, 35)
    @test to(L, B, (30, 60)) == (40, 20, 70, 60) && to(R, B, (120, 60)) == (10, 20, 120, 60)
    @test to(K, T, (30, 5)) == (10, 25, 100, 35) && to(K, B, (30, 60)) == (10, 20, 100, 60)
    @test to(L, K, (30, 5)) == (40, 20, 70, 40) && to(R, K, (120, 5)) == (10, 20, 120, 40)
    @test to(L, T, (200, 200)) == (107, 57, 3, 3) && to(R, B, (-9, -9)) == (10, 20, 3, 3)     # the least
    g.max_size = size_(80, 30)
    @test to(L, T, (-9, -9)) == (30, 30, 80, 30) && to(R, B, (200, 200)) == (10, 20, 80, 30)  # the most
    g.min_size = X.NIL
    @test to(R, B, (-9, -9)) == (10, 20, -9, -9)
    g.h_mode, g.v_mode = R, K
    AT[] = (50, 1)
    calls()
    @test X.terminateResizeGesture(g, ev) && last(only(said())) == int(40)
    SEND[] = (args...) -> false
    @test !X.dragResizeGesture(g, ev)                          # the answer of ->do_set
end
