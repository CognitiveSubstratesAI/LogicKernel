# ORIGINAL: test of packages/xpce/src/men/diagroup.jl. The expected values are worked out from diagroup.c (no xpce runs here).
include("booted_groups.jl")

@testset "make" begin                                      # diagroup.c initialiseDialogGroup, kindDialogGroup
    g = group("size", X.NAME_box)
    @test str(g.label) == "Size" && g.pen == int(1) && g.auto_align == X.ON
    @test (X.valInt(g.border.w), X.valInt(g.border.h)) == (9, 6)
    @test X.isDefault(g.size) && X.isNil(g.elevation) && g.label_format == X.NAME_above
    g = group("size", X.NAME_group)
    @test X.isNil(g.label) && g.pen == int(0)
    @test (X.valInt(g.border.w), X.valInt(g.border.h)) == (0, 0)
    @test !X.kindDialogGroup(g, name("other"))
end

@testset "place of the label" begin                        # diagroup.c compute_label
    g = group("size", X.NAME_box)                          # Size: 32 x 16, radius 6
    place_of(g) = refs((x, y, w, h) -> X.compute_label_diagroup(g, x, y, w, h), 4)
    @test X.label_gap(g, 16) == 5
    @test place_of(g) == (3, -(16 + 5), 32, 16)            # above
    for (format, y) in (X.NAME_top => 0, X.NAME_center => -8, X.NAME_bottom => -16)
        g.label_format = format
        @test place_of(g) == (6 + 8, y, 32, 16)
    end
    img = image(10, 12)
    X.@assign g label img
    g.label_format = X.NAME_hotSpot
    img.hot_spot = X.NIL
    @test place_of(g) == (14, -6, 10, 12)
    img.hot_spot = point(4, 9)
    @test place_of(g) == (14, -9, 10, 12)
    X.@assign g label X.NIL
    @test place_of(g) == (0, 0, 0, 0)
end

@testset "area" begin                                      # diagroup.c computeDialogGroup
    g = group("size", X.NAME_box)
    show!(g, box(0, 0, 60, 20))
    @test computed(g) == (-9, -6 - 21, 60 + 2 * 9, 20 + 2 * 6 + 21)
    g.label_format = X.NAME_top                            # nothing above the box
    @test computed(g) == (-9, -6, 78, 32)
    g.label_format = X.NAME_above
    g.size = size_(100, 50)                                # the size is given
    @test computed(g) == (0, -21, 100, 50 + 21)
    g.size = size_(20, 50)                                 # the label needs more
    @test computed(g) == (0, -21, 2 * 3 + 32, 71)
end

@testset "label" begin                                     # diagroup.c nameDialogGroup to getLabelNameDialogGroup
    g = group("size", X.NAME_box)
    @test X.showLabelDialogGroup(g, X.OFF) && X.isNil(g.label)
    @test X.nameDialogGroup(g, name("other")) && X.isNil(g.label) && str(g.name) == "other"
    @test X.showLabelDialogGroup(g, X.ON) && str(g.label) == "Other"
    @test X.labelDialogGroup(g, name("Text")) && str(g.label) == "Text"
    @test X.showLabelDialogGroup(g, X.ON) && str(g.label) == "Text"        # it is shown
    @test str(X.getLabelNameDialogGroup(g, name("size"))) == "Size"
    @test X.labelFormatDialogGroup(g, X.NAME_top) && g.label_format == X.NAME_top
    @test X.radiusDialogGroup(g, int(2)) && g.radius == int(2)
end

@testset "gap and border" begin                            # diagroup.c sizeDialogGroup to borderDialogGroup
    g = group("size", X.NAME_box)
    old, same = g.gap, size_(10, 8)
    @test X.gapDialogGroup(g, same) && g.gap == old        # equal: nothing is set
    @test X.gapDialogGroup(g, size_(1, 2)) && X.valInt(g.gap.w) == 1
    old = g.border
    @test X.borderDialogGroup(g, size_(9, 6)) && g.border == old
    @test X.borderDialogGroup(g, X.DEFAULT) && X.isDefault(g.border)
    b = size_(3, 4)
    @test X.borderDialogGroup(g, b) && g.border == b
    s = size_(100, 50)
    @test X.sizeDialogGroup(g, s) && g.size == s
    @test X.sizeDialogGroup(g, size_(80, 40)) && g.size == s && X.valInt(s.w) == 80       # copied
end

@testset "drawing" begin                                   # diagroup.c RedrawLabelDialogGroup, RedrawAreaDialogGroup
    g = group("size", X.NAME_box)
    show!(g, box(0, 0, 60, 20))
    computed(g)
    drawn()
    a = area(-100, -100, 400, 400)
    @test X.RedrawAreaDialogGroup(g, a)
    seen = drawn()
    @test (:r_smooth_box, -9, -6, 78, 32, 6, X.NIL) in seen &&
        (:r_colour, c("border")) in seen
    @test (
        :str_label, "Size", 0, FONT, -9 + 3, -27, 32, 16, X.NAME_center, X.NAME_center, 0
    ) in seen
    @test (:d_clip, -9 + 1, -6 + 1, 78 - 2, 53 - 2 - 21) in seen
    @test numbers(a) == (-100, -100, 400, 400)             # put back
    img = image(10, 10)
    X.@assign g label img
    label_at(h, v) =
        (drawn(); X.RedrawLabelDialogGroup(g, 0, 0, 0, 20, 21, h, v, 0); drawn()[1][5:6])
    @test label_at(X.NAME_left, X.NAME_top) == (0, 0)
    @test label_at(X.NAME_center, X.NAME_center) == (5, 6)
    @test label_at(X.NAME_right, X.NAME_bottom) == (10, 11)
end

@testset "the items" begin                                 # diagroup.c getDefaultButtonDialogGroup to keyDialogGroup
    g, outer = group("size", X.NAME_group), group("outer", X.NAME_group)
    ok, wrap = show!(g, held(button("ok"))), show!(g, bool_item(X.ON, X.NIL))
    @test X.getDefaultButtonDialogGroup(g, X.OFF) === nothing
    @test !X.modifiedItemDialogGroup(g, wrap, X.ON) &&
        !X.modifiedItemDialogGroup(g, wrap, X.OFF)
    X.@assign ok default_button X.ON
    @test X.getDefaultButtonDialogGroup(g, X.OFF) == ok
    show!(outer, held(button("other")))
    show!(outer, g)
    X.@assign ok default_button X.OFF
    other = X.Button(X.getHeadChain(outer.graphicals))
    X.@assign other default_button X.ON
    @test X.getDefaultButtonDialogGroup(g, X.OFF) === nothing
    @test X.getDefaultButtonDialogGroup(g, X.ON) == other  # asked of the device
    X.@assign wrap displayed_value X.OFF
    @test X.restoreDialogGroup(g) && wrap.displayed_value == X.ON
    X.@assign wrap accelerator name("\\ew")
    @test !X.keyDialogGroup(g, name("\\ex")) && wrap.displayed_value == X.ON
    @test X.keyDialogGroup(g, name("\\ew")) && wrap.displayed_value == X.OFF
    t = tab("edit")                                        # a tab does so only on top
    show!(t, wrap)
    X.@assign t status X.NAME_hidden
    @test !X.keyDialogGroup(t, name("\\ew")) && wrap.displayed_value == X.OFF
    X.@assign t status X.NAME_onTop
    @test X.keyDialogGroup(t, name("\\ew")) && wrap.displayed_value == X.ON
end

@testset "a scrolled group puts the redrawn area back (diagroup.c RedrawAreaDialogGroup)" begin
    g = group("size", X.NAME_box)
    show!(g, box(0, 0, 60, 20))
    computed(g)
    g.offset.x, g.offset.y = int(3), int(4)
    drawn()
    a = area(-100, -100, 400, 400)
    @test X.RedrawAreaDialogGroup(g, a)
    drawn()
    @test numbers(a) == (-100, -100, 400, 400)
end
