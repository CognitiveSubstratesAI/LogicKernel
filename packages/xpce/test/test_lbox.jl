# ORIGINAL: test of packages/xpce/src/box/lbox.jl. The expected values are worked out from lbox.c (no xpce runs here).
include("booted_boxes.jl")

lbox(w) = held(X.LBox(new(:ClassLBox, int(w))))
compute(lb) = (X.@assign lb request_compute X.ON; X.computeLBox(lb))

@testset "make" begin                                      # lbox.c initialiseLBox, getItemWidthLBox
    lb = lbox(300)
    @test map(
        X.valInt, (lb.left_margin, lb.right_margin, lb.top_sep, lb.item_sep, lb.label_sep)
    ) ==
        (40, 20, 5, 10, 5)
    @test X.isDefault(lb.label_width) && lb.area.w == int(300)
    @test X.getItemWidthLBox(lb) == int(240) && X.getItemWidthLBox(lbox(50)) == int(0)
    @test held(X.LBox(new(:ClassLBox))).area.w == int(0)
end

@testset "items" begin                                     # lbox.c appendLBox, getLabelItem, computeLBox, PlaceLBox
    lb, label, first_, second = lbox(300),
    box(0, 0, 10, 12), box(0, 0, 30, 20),
    box(0, 0, 30, 8)
    @test X.appendLBox(lb, label, first_)
    @test X.getLabelItem(first_) == label && X.getLabelItem(label) === nothing
    @test X.appendLBox(lb, X.DEFAULT, second)              # there is no <-new_label
    @test X.isNil(X.getLabelItem(second))
    @test values_of(lb.graphicals) == [label, first_, second]
    @test compute(lb) && X.isNil(lb.request_compute)
    @test numbers(label.area) == (25, 5, 10, 12)
    @test numbers(first_.area) == (40, 5, 240, 20) &&
        numbers(second.area) == (40, 35, 240, 8)
    @test lb.area.h == int(48)
end

@testset "a label that is higher" begin                    # lbox.c computeLBox
    lb, label, item_ = lbox(300), box(0, 0, 10, 50), box(0, 0, 30, 20)
    X.appendLBox(lb, label, item_)
    X.appendLBox(lb, X.DEFAULT, box(0, 0, 30, 20))
    compute(lb)
    @test lb.area.h == int(90)
    narrow = lbox(50)                                      # no room for the items: nothing moves
    b = box(3, 4, 30, 20)
    X.appendLBox(narrow, X.DEFAULT, b)
    @test compute(narrow) && numbers(b.area) == (3, 4, 30, 20) &&
        X.isNil(narrow.request_compute)
end

@testset "a new item" begin                                # lbox.c getNewItemLBox, getNewLabelLBox
    lb = lbox(300)
    @test X.getNewLabelLBox(lb) === nothing
    @test X.appendLBox(lb, X.DEFAULT, X.DEFAULT)
    pb = values_of(lb.graphicals)[1]
    @test X.instanceOfObject(pb, X.GD.ClassParBox) && X.ParBox(pb).line_width == int(240)
end

@testset "width" begin                                     # lbox.c geometryLBox
    lb, item_ = lbox(300), box(0, 0, 30, 20)
    X.appendLBox(lb, X.DEFAULT, item_)
    @test compute(lb)                                      # nothing waits: the new width lays the items out itself
    @test numbers(item_.area) == (40, 5, 240, 20)
    @test X.geometryLBox(lb, X.DEFAULT, X.DEFAULT, int(200), X.DEFAULT)
    @test lb.area.w == int(200) && numbers(item_.area) == (40, 5, 140, 20) &&
        lb.area.h == int(30)
end
