# ORIGINAL: test of packages/xpce/src/win/tile.jl. The expected values are worked out from tile.c (no xpce runs here).
include("booted_windows.jl")

"A tile that holds a box of this size."
tile(w, h) = held(X.TileObj(new(:ClassTile, box(0, 0, w, h))))
ideal(t) = (X.valInt(t.idealWidth), X.valInt(t.idealHeight))
across(t) = (X.valInt(t.horStretch), X.valInt(t.horShrink))
down(t) = (X.valInt(t.verStretch), X.valInt(t.verShrink))
spring(ideal, min, max, stretch, shrink) = X.stretch(ideal, min, max, stretch, shrink, -1)
sizes(s) = [x.size for x in s]
"Two tiles of 100 x 50 and 60 x 80 next to one another, and the tile above them."
function pair(relate=X.leftTile)
    a, b = tile(100, 50), tile(60, 80)
    relate(a, b, X.ON)
    return a, b, held(a.super)
end

@testset "make" begin                                      # tile.c initialiseTile
    t = tile(100, 50)
    @test ideal(t) == (100, 50) && numbers(t.area) == (0, 0, 100, 50)
    @test across(t) == (100, 100) == down(t)
    @test X.isDefault(t.canResize) && t.resized == X.NAME_none == t.orientation
    @test t.enforced == X.OFF && X.isNil(t.members) && X.isNil(t.super)
    @test (t.border, t.border_root, t.fixed_border) == (int(4), int(4), int(0))    # rc_tile
    @test X.getRootTile(t) == t && X.getManagerTile(t) === nothing
    @test ideal(held(X.TileObj(new(:ClassTile, box(0, 0, 9, 9), int(5), int(6))))) == (5, 6)
end

@testset "distribute_stretches" begin                      # tile.c distribute_stretches
    s = [spring(10, 0, 100, 1, 1) for _ in 1:3]
    @test X.distribute_stretches(s, 3, 40) && sizes(s) == [13, 13, 14]     # what is over goes outside --> inside
    s = [spring(10, 8, 100, 0, 10), spring(30, 0, 100, 0, 30)]
    @test X.distribute_stretches(s, 2, 20) && sizes(s) == [8, 12]          # the minimum is kept
    s = [spring(10, 0, 12, 1, 1), spring(10, 0, 100, 1, 1)]
    @test X.distribute_stretches(s, 2, 40) && sizes(s) == [12, 28]         # and the maximum
    s = [spring(10, 10, 100, 0, 0), spring(30, 0, 100, 0, 0)]
    @test X.distribute_stretches(s, 2, 30) && sizes(s) == [10, 20]         # only who has something to give
    @test X.distribute_stretches(s, 2, 0) && sizes(s) == [0, 0]
end

@testset "sum and join" begin                              # tile.c sum_stretches, join_stretches
    r = X.stretch()
    X.sum_stretches([spring(10, 1, 100, 5, 6), spring(20, 2, X.INT_MAX, 7, 3)], 2, r)
    @test (r.ideal, r.minimum, r.maximum, r.stretch, r.shrink) == (30, 3, X.INT_MAX, 7, 6)
    X.join_stretches([spring(10, 1, 100, 100, 100), spring(30, 5, 90, 100, 100)], 2, r)
    @test (r.ideal, r.minimum, r.maximum, r.stretch, r.shrink) == (20, 5, 90, 100, 100)
    # a zero is as good as fixed; the shrink of the join is made of the stretches, and the other way round, as in C
    X.join_stretches([spring(10, 0, 100, 0, 100), spring(30, 0, 100, 0, 100)], 2, r)
    @test r.ideal == 20 && (r.shrink, r.stretch) == (0, 100)
    # the ideal leans to the one that gives less: 10 weighs 1000/100, 30, which would shrink, 1000/1000 (tile.c join_stretches)
    X.join_stretches([spring(10, 0, 100, 100, 100), spring(30, 0, 100, 100, 1000)], 2, r)
    @test r.ideal == 12
end

@testset "next to one another" begin                       # tile.c leftTile, computeTile, layoutTile
    a, b, top = pair()
    @test values_of(top.members) == [a, b] && top.orientation == X.NAME_horizontal
    @test a.super == top == b.super && X.getRootTile(b) == top
    @test ideal(top) == (164, 80) && across(top) == (100, 100) == down(top)
    @test X.enforceTile(top, X.ON)
    @test numbers(top.area) == (0, 0, 164, 80)
    @test numbers(a.area) == (4, 4, 95, 72) && numbers(b.area) == (103, 4, 57, 72)
    @test numbers(X.Graphical(a.object).area) == (4, 4, 95, 72)            # ->do_set
    @test a.enforced == X.ON
    # the gap between them
    @test X.getCanResizeTile(a) == X.ON && X.getCanResizeTile(b) == X.OFF
    @test X.getSubTileToResizeTile(top, point(101, 20)) == a
    @test X.getSubTileToResizeTile(top, point(98, 20)) == a                # a bit relaxed
    @test X.getSubTileToResizeTile(top, point(97, 20)) === nothing
    @test X.getSubTileToResizeTile(top, point(500, 20)) === nothing
    @test [numbers(X.Area(r)) for r in values_of(X.getResizeAreasTile(top))] ==
        [(99, 0, 4, 80)]
    # a size given by hand is held
    @test X.widthTile(a, int(70)) && a.resized == X.NAME_width
    @test numbers(a.area) == (4, 4, 70, 72) && numbers(b.area) == (78, 4, 82, 72)
    @test across(a) == (0, 0) && across(b) == (100, 100) &&
        X.ICanResizeTile(a, X.NAME_horizontal)
    @test X.rebalanceTile(top) && across(a) == (92, 100) && across(b) == (108, 100)
    @test ideal(a)[1] == 70 && ideal(b)[1] == 82
    @test X.widthTile(a, int(1)) && ideal(a)[1] == 4                       # at least the border
    @test X.enforceTile(top, X.OFF) && a.enforced == X.OFF
end

@testset "a size the window asks for" begin                # tile.c freezeBeforeTile, set_tile
    a, b, top = pair()
    X.enforceTile(top, X.ON)
    @test X.setTile(b, X.DEFAULT, X.DEFAULT, int(50), X.DEFAULT)
    @test ideal(b)[1] == 50 && across(b) == (100, 100)                     # the last one: nothing is frozen
    @test X.setTile(a, X.DEFAULT, X.DEFAULT, int(80), X.DEFAULT)
    @test across(a) == (0, 0) && a.resized == X.NAME_none
    @test !X.ICanResizeTile(a, X.NAME_horizontal) && X.ICanResizeTile(a, X.NAME_vertical)
end

@testset "above one another" begin                         # tile.c aboveTile, nonDelegatingLeftRightTile
    a, b, top = pair(X.aboveTile)
    @test top.orientation == X.NAME_vertical && ideal(top) == (100, 134)
    c = tile(30, 30)
    @test X.leftTile(c, b, X.OFF)
    row = held(c.super)
    @test values_of(top.members) == [a, row] && values_of(row.members) == [c, b]
    @test ideal(row) == (94, 80) && X.getRootTile(c) == top == row.super
    d = tile(10, 10)
    @test X.rightTile(d, c, X.OFF) && values_of(row.members) == [c, d, b]
    e = tile(10, 10)
    @test X.belowTile(e, top, X.ON) && values_of(X.getRootTile(e).members) == [top, e]
end

@testset "the manager" begin                               # tile.c managerTile, relatedTile, cleanTile
    a, b, top = pair()
    fr = frame(0, 0)
    @test X.managerTileMethod(b, fr) && top.manager == fr && X.getManagerTile(a) == fr
    c = tile(20, 20)
    @test X.aboveTile(c, top, X.ON) && X.getRootTile(a).manager == fr &&
        X.isNil(top.manager)
    @test X.unrelateTile(c) && top.manager == fr && X.isNil(top.super) && X.isNil(c.super)
    note(:redrawGapsFrame)
    drawn()
    @test X.gapColourTile(top, name("c_other")) && drawn() == [(:redrawGapsFrame, fr)]
    @test X.gapColourTile(top, name("c_other")) && isempty(drawn())
    @test X.borderColourTile(a, name("c_other")) && isempty(drawn())       # not the root
    @test X.unrelateTile(b) && X.isNil(a.super) && a.manager == fr && X.isFreedObj(top)
end

@testset "sizes that are too small" begin                  # tile.c shrinkability, tile_minimum, non_empty_tile
    @test X.shrinkability(100, 1) == 1 == X.shrinkability(1, 50)
    @test X.shrinkability(0, 5) == 0 == X.shrinkability(5, 0)
    @test X.tile_minimum(tile(10, 50), true) == 10 &&
        X.tile_minimum(tile(10, 50), false) == 20
    a, b, top = pair()
    @test X.tile_minimum(top, true) == 44 && X.tile_minimum(top, false) == 20
    @test X.gaps_tile(top) == 4
    b.idealWidth = b.horStretch = int(0)
    @test !X.non_empty_tile(top, b) && X.gaps_tile(top) == 0
    @test X.borderTile(top, int(0)) && top.border == int(0) == top.border_root
end

@testset "for all" begin                                   # tile.c forAllTile
    _, _, top = pair()
    @test X.forAllTile(top, held(new(:ClassAnd))) && !X.forAllTile(top, held(new(:ClassOr)))
end
