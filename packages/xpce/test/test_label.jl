# ORIGINAL: test of packages/xpce/src/men/label.jl. The expected values are read from label.c (no xpce runs here).
include("booted_items.jl")

label(args...) = X.Label(new(:ClassLabel, X.DEFAULT, args...))
size_of(lb) = (X.ComputeGraphical(lb); numbers(lb.area)[3:4])

@testset "create and size" begin
    lb = label()
    @test str(lb.name) == "reporter" && str(lb.selection) == "" && lb.wrap == X.NAME_extend
    X.selectionLabel(lb, name("hello"))
    # 25 characters and one more, 8 wide, and the border of 1 at both sides
    @test size_of(lb) == (26 * 8 + 2, 18)
    X.lengthLabel(lb, int(2))
    @test size_of(lb) == (5 * 8 + 8 + 2, 18)     # the text and one character
    X.widthLabel(lb, int(100))
    @test size_of(lb) == (100, 18)
    X.borderLabel(lb, int(3))
    @test size_of(lb) == (100, 22)
    X.borderLabel(lb, int(1))
    X.selectionLabel(lb, image(40, 10))
    @test size_of(lb) == (100, div(10 * 98 + 20, 40) + 2)
    X.widthLabel(lb, X.DEFAULT)
    @test size_of(lb) == (42, 12)
    @test X.geometryLabel(lb, X.DEFAULT, X.DEFAULT, int(0), X.DEFAULT) &&
        X.isDefault(lb.width)
    @test X.geometryLabel(lb, X.DEFAULT, X.DEFAULT, int(60), X.DEFAULT) &&
        lb.width == int(60)
end

@testset "reference" begin
    lb = label(name("hello"))
    p = X.getReferenceLabel(lb)
    @test (X.valInt(p.x), X.valInt(p.y)) == (0, 12)
    X.selectionLabel(lb, image(40, 10))
    @test X.valInt(X.getReferenceLabel(lb).y) == 12                          # the height: 10 and the border
end

@testset "text" begin
    lb = label(name("hello"))
    @test X.formatLabel(lb, name("%s-%d"), 2, X.PceAny[X.instance(name("a")), int(3)]) &&
        str(lb.selection) == "a-3"
    @test X.clearLabel(lb) && str(lb.selection) == ""
    X.selectionLabel(lb, name("Loading"))
    @test X.reportLabel(lb, X.NAME_done, X.DEFAULT, 0, X.PceAny[]) &&
        str(lb.selection) == "Loading done"
    X.selectionLabel(lb, name("Loading "))
    @test X.reportLabel(lb, X.NAME_done, name("ok"), 0, X.PceAny[]) &&
        str(lb.selection) == "Loading ok"
    @test X.reportLabel(lb, X.NAME_status, X.DEFAULT, 0, X.PceAny[]) &&
        str(lb.selection) == ""
    # a name has no ->append: a string takes its place
    X.selectionLabel(lb, name("ab"))
    @test X.catchAllLabelv(lb, X.NAME_append, 1, X.PceAny[X.instance(name("c"))]) &&
        str(lb.selection) == "abc"
    @test X.instanceOfObject(lb.selection, X.GD.ClassString)
end

@testset "draw" begin
    lb = label(new(:ClassString, name("a\nb")))
    X.lengthLabel(lb, int(2))
    w, h = size_of(lb)
    drawn()
    text(s, flags=0) =
        (:str_label, s, 0, FONT, 1, 1, w - 2, h - 2, X.NAME_left, X.NAME_top, flags)
    @test X.RedrawAreaLabel(lb, lb.area) && drawn() == [text("a\nb")]
    X.@assign lb wrap X.NAME_clip
    X.@assign lb active X.OFF
    X.RedrawAreaLabel(lb, lb.area)
    @test drawn() ==
        [
        (:d_clip, 1, 1, w - 2, h - 2), text("a\u00b6b", X.LABEL_INACTIVE), (:d_clip_done,)
    ]
    X.@assign lb active X.ON
    X.@assign lb wrap X.NAME_extend
    X.@assign lb message new(:ClassMessage, lb, X.NAME_clear)
    X.statusLabel(lb, X.NAME_preview)
    X.RedrawAreaLabel(lb, lb.area)
    @test drawn() == [text("a\nb"), (:r_complement, 1, 1, w - 2, h - 2)]
    @test X.executeLabel(lb) && str(lb.selection) == "" && lb.status == X.NAME_inactive

    m = record(X.CharArray, :ClassMarkup)
    lb.selection = m
    rw, rh = Ref(0), Ref(0)
    X.text_size_label(lb, X.CharArray(name("ab")).data, rw, rh)
    @test (rw[], rh[]) == (41, 15)               # cut, not rounded up as in dialogitem.c
    X.draw_text_label(lb, X.CharArray(name("ab")).data, 3, 4, 50, 20)
    (f, spec, x, y), = drawn()
    @test (f, x, y) == (:r_markup, 3, 4) && !spec.inactive && spec.accelerator == 0
end
