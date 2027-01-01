# ORIGINAL: test of packages/xpce/src/men/labelbox.jl. The expected values are worked out from labelbox.c (no xpce runs here).
include("booted_groups.jl")

label_box(args...) = held(X.LabelBox(new(:ClassLabelBox, name("size"), args...)))
label_of(lb) = refs((w, h, y) -> X.compute_label_labelbox(lb, w, h, y), 3)

@testset "make" begin                                      # labelbox.c initialiseLabelBox
    lb = label_box()
    @test str(lb.label) == "Size:" && lb.pen == int(0) && X.isNil(lb.message)
    @test lb.modified == X.OFF && lb.auto_label_align == X.ON && X.isDefault(lb.label_width)
    @test X.isDefault(lb.accelerator) && lb.accelerator_fixed == X.OFF
    @test lb.label_format == X.NAME_right
    @test X.acceleratorLabelBox(lb, name("s")) && lb.accelerator_fixed == X.ON
    @test str(lb.accelerator) == "\\es"
    @test X.acceleratorLabelBox(lb, X.DEFAULT) && lb.accelerator_fixed == X.OFF
end

@testset "label" begin                                     # labelbox.c compute_label to getLabelWidthLabelBox
    lb = label_box()
    @test label_of(lb) == (5 * 8 + 8, 16, 0)
    show!(lb, held(button("apple", X.NIL)))                # its base line is at 15, that of the label at 12
    @test label_of(lb) == (48, 16, 15 - 12)
    @test X.labelWidthLabelBox(lb, int(100)) && X.getLabelWidthLabelBox(lb) == int(100)
    @test X.labelWidthLabelBox(lb, int(10)) && X.getLabelWidthLabelBox(lb) == int(48)
    @test X.labelFormatLabelBox(lb, X.NAME_left)           # labelbox.c labelFormatLabelBox: sets label_width
    @test lb.label_width == X.NAME_left && lb.label_format == X.NAME_right
end

@testset "area" begin                                      # labelbox.c computeLabelBox, layoutDialogLabelBox
    lb = label_box()
    @test computed(lb) == (-48, 0, 48, 16)                 # as high as the label
    show!(lb, box(0, 0, 30, 20))
    @test computed(lb) == (-48, 0, 30 + 48, 20)
    lb.border = size_(3, 2)
    @test computed(lb) == (-3 - 48, -2, 36 + 48, 24)
    lb.size = size_(200, 50)
    @test computed(lb) == (-48, 0, 200, 50)
    @test X.layoutDialogLabelBox(lb) && X.valInt(lb.size.w) == 200         # put back
    p = X.getReferenceLabelBox(lb)
    @test (X.valInt(p.x), X.valInt(p.y)) == (0, 12)
    q = point(5, 6)
    X.attributeObject(lb, X.NAME_reference, q)
    @test X.getReferenceLabelBox(lb) == q
end

@testset "drawing" begin                                   # labelbox.c RedrawAreaLabelBox
    lb = label_box()
    show!(lb, box(0, 0, 30, 20))
    X.@assign lb label_format X.NAME_right
    computed(lb)
    drawn()
    a = area(-100, -100, 400, 400)
    @test X.RedrawAreaLabelBox(lb, a)
    @test (:str_label, "Size:", 0, FONT, -48, 0, 48 - 8, 16, X.NAME_right, X.NAME_top, 0) in
        drawn()
    @test numbers(a) == (-100, -100, 400, 400)
end

@testset "modified and apply" begin                        # labelbox.c keyLabelBox, modifiedLabelBox to applyLabelBox
    lb = label_box()
    wrap = show!(lb, bool_item(X.ON, X.NIL))
    X.@assign wrap accelerator name("\\ew")
    lb.active = X.OFF
    @test !X.keyLabelBox(lb, name("\\ew")) && wrap.displayed_value == X.ON
    lb.active = X.ON
    @test !X.keyLabelBox(lb, name("\\ex")) && X.keyLabelBox(lb, name("\\ew"))
    @test wrap.displayed_value == X.OFF && lb.modified == X.ON             # the item told its device
    @test X.modifiedLabelBox(lb, X.OFF) && lb.modified == X.OFF
    @test X.modifiedItemLabelBox(lb, wrap, X.OFF) && lb.modified == X.OFF
    @test X.modifiedItemLabelBox(lb, wrap, X.ON) && lb.modified == X.ON
    @test !X.defaultLabelBox(lb, int(3)) && X.getDefaultLabelBox(lb) == int(3)    # ->selection is virtual
    @test X.defaultLabelBox(lb, int(3))                    # no change
    @test !X.applyLabelBox(lb, X.ON)                       # no message
end
