# ORIGINAL: test of packages/xpce/src/box/parbox.jl. The expected values are worked out from parbox.c (no xpce runs here).
include("booted_boxes.jl")

const WORDS = "hello big world"
parbox(w, args...) = held(X.ParBox(new(:ClassParBox, int(w), args...)))
"A parbox of this width with this text: the words and one space of 8 are 40, 8, 24, 8 and 40 wide."
function textbox(w, text=WORDS)
    pb = parbox(w)
    X.cdataParBox(pb, X.CtoString(text), X.DEFAULT, X.DEFAULT, X.NAME_none)
    return pb
end
compute(pb) = (X.@assign pb request_compute X.ON; X.computeParBox(pb); numbers(pb.area))
content(pb, i) = X.getBoxParBox(pb, int(i))
area_of(pb, i) = numbers(X.getBoxAreaParBox(pb, i isa Int ? int(i) : i, X.DEFAULT))
places(pb, boxes) = [numbers(X.getBoxAreaParBox(pb, int(i), X.DEFAULT))[1] for i in boxes]
place(gr) = numbers(gr.area)[1:2]
selection(pb) =
    map(X.valInt, (pb.sel_start_box, pb.sel_start_char, pb.sel_end_box, pb.sel_end_char))
at(x, y) = event(X.NAME_msLeftDown; x=x, y=y)

@testset "make" begin                                      # parbox.c initialise-, append-, clear-, cdataParBox
    pb = held(X.ParBox(new(:ClassParBox)))
    @test pb.line_width == int(500) && pb.alignment == X.NAME_left && pb.auto_crop == X.OFF
    @test X.isNil(pb.sel_start_box) && X.isNil(pb.sel_mark_char)
    gr = box(0, 0, 30, 40)
    pb = parbox(100, X.NAME_right, tbox("a"), grbox(gr))
    @test pb.alignment == X.NAME_right && pb.content.size == int(2)
    @test gr.device == pb && gr.displayed == X.ON
    @test X.clearParBox(pb) && pb.content.size == int(0) && X.isNil(gr.device)
    pb = textbox(100, "  two  words ")
    @test pb.content.size == int(5) && str(X.TBox(content(pb, 2)).text) == "two"
    @test content(pb, 1) == content(pb, 5) && content(pb, 6) === nothing
    for (blanks, size) in ((X.NAME_leading, 4), (X.NAME_trailing, 4), (X.NAME_both, 3))
        pb = parbox(100)
        X.cdataParBox(pb, X.CtoString("  two  words "), X.DEFAULT, X.DEFAULT, blanks)
        @test pb.content.size == int(size)
    end
end

@testset "lines" begin                                     # parbox.c fill_line, compute_line, computeParBox
    pb = textbox(100)
    @test compute(pb) == (0, 0, 100, 32) && X.isNil(pb.request_compute)
    @test area_of(pb, 3) == (48, 0, 24, 16) && area_of(pb, 5) == (0, 16, 40, 16)
    @test area_of(pb, content(pb, 5)) == (0, 16, 40, 16)
    @test X.getBoxAreaParBox(pb, int(9), X.DEFAULT) === nothing
    @test X.getBoxAreaParBox(pb, int(3), device()) === nothing
    X.@assign pb.offset x int(7)
    @test numbers(X.getBoxAreaParBox(pb, int(3), pb)) == (48, 0, 24, 16)
    X.@assign pb.offset x int(0)
    @test compute(textbox(60)) == (0, 0, 60, 48)
    @test compute(textbox(20)) == (0, 0, 40, 48)           # a word that does not fit makes it wider
    @test X.getMinimumWidthParBox(pb) == int(40)
    @test X.valNum(X.getAscentParBox(pb)) == 12
    X.@assign pb auto_crop X.ON
    @test compute(pb) == (0, 0, 72, 32)
end

@testset "a forced break" begin                            # parbox.c fill_line
    br = held(
        X.HBox(
            new(
                :ClassHBox,
                int(0),
                int(12),
                int(4),
                rubber(int(1), int(0), int(0), X.NAME_force)
            )
        )
    )
    pb = parbox(100, X.NAME_justify, tbox("a"), br, tbox("b"))
    @test compute(pb) == (0, 0, 100, 32) && area_of(pb, 3) == (0, 16, 8, 16)
    X.selectionParBox(pb, int(1), int(0), int(3), int(1))
    @test str(X.getSelectedTextParBox(pb)) == "a\nb"
end

@testset "an element that is @nil" begin                   # parbox.c fill_line: C reads what the stack held
    pb = textbox(100)
    X.appendVector(pb.content, 1, X.PceAny[X.NIL])         # its cell is still the one of the line before
    @test compute(pb) == (0, 0, 100, 32)
    pb = parbox(100)                                       # no line before: DIVERGES, C reads what the stack held
    X.appendVector(pb.content, 1, X.PceAny[X.NIL])
    @test_throws Exception compute(pb)
end

@testset "alignment" begin                                 # parbox.c justify_line
    pb = textbox(100)
    for (alignment, xs) in (
        (X.NAME_right, [28, 76, 60]), (X.NAME_center, [14, 62, 30]),
        (X.NAME_justify, [0, 76, 0])
    )
        @test X.alignmentParBox(pb, alignment) && pb.alignment == alignment
        @test places(pb, (1, 3, 5)) == xs
    end
    fill_ = held(
        X.HBox(new(:ClassHBox, int(0), int(0), int(0), rubber(int(3), int(1), int(0))))
    )
    pb = parbox(100, X.NAME_left, tbox("a"), fill_, tbox("b"))
    @test places(pb, (1, 2, 3)) == [0, 8, 92]              # hfill
end

@testset "a justified paragraph's ends are not stretched" begin   # parbox.c fill_line, justify_line
    sp = content(textbox(100, "a b"), 2)
    br = held(
        X.HBox(
            new(
                :ClassHBox,
                int(0),
                int(12),
                int(4),
                rubber(int(1), int(0), int(0), X.NAME_force)
            )
        )
    )
    pb = parbox(100, X.NAME_justify, tbox("a"), sp, tbox("b"))   # the last line
    compute(pb)
    @test places(pb, (1, 3)) == [0, 16]
    pb = parbox(100, X.NAME_justify, tbox("a"), sp, tbox("b"), br, tbox("c"))
    compute(pb)                                            # a line that a forced break ends
    @test places(pb, (1, 3, 5)) == [0, 16, 0]
end

@testset "a graphical at a side of a line with a hfill" begin   # parbox.c justify_line
    fill_ = held(
        X.HBox(new(:ClassHBox, int(0), int(0), int(0), rubber(int(3), int(1), int(0))))
    )
    gr = box(0, 0, 30, 40)
    pb = parbox(100, X.NAME_left, grbox(gr, X.NAME_left), tbox("a"), fill_, tbox("b"))
    compute(pb)
    @test places(pb, (2, 4)) == [35, 92]                   # the graphical takes no room in the line
end

@testset "a graphical at a side" begin                     # parbox.c PlaceAlignedGr, push_shape_graphicals
    gr = box(0, 0, 30, 40)
    pb = parbox(100, X.NAME_left, grbox(gr, X.NAME_left))
    X.cdataParBox(pb, X.CtoString(WORDS), X.DEFAULT, X.DEFAULT, X.NAME_none)
    @test compute(pb) == (0, 0, 100, 48) && place(gr) == (0, 0)
    @test [area_of(pb, i)[1:2] for i in (2, 4, 6)] == [(35, 0), (35, 16), (35, 32)]
    @test area_of(pb, 1) == (0, 0, 30, 40)
    gr = box(0, 0, 30, 40)
    pb = parbox(100, X.NAME_left, grbox(gr, X.NAME_right), tbox("a"))
    @test compute(pb) == (0, 0, 100, 40) && place(gr) == (70, 0)
    gr = box(0, 0, 30, 40)                                 # after text it goes below the line
    pb = parbox(100, X.NAME_left, tbox("a"), grbox(gr, X.NAME_left))
    @test compute(pb) == (0, 0, 100, 56) && place(gr) == (0, 16)
end

@testset "a graphical in the line" begin                   # parbox.c PlaceGrBox
    gr = box(0, 0, 30, 40)
    g = grbox(gr, X.NAME_bottom)
    pb = parbox(100, X.NAME_left, tbox("ab"), g)
    @test compute(pb) == (0, 0, 100, 40)
    @test dims(g) == (30, 36, 4) && place(gr) == (16, 0)
end

@testset "margins" begin                                   # parbox.c init_shape to add_right_margin
    s, lm, lw = X.parshape(), Ref(0), Ref(0)
    X.init_shape(s, parbox(100), 100)
    margins(y) = (X.current_margins(s, y, lm, lw); (lm[], lw[]))
    @test margins(0) == (0, 100) && X.y_extend_shape(s) == 0
    X.add_left_margin(s, 0, 10, 5)
    X.add_left_margin(s, 4, 16, 30)
    X.add_right_margin(s, 0, 30, 80)
    @test margins(0) == (10, 65) && margins(4) == (35, 40) && X.y_extend_shape(s) == 30
    X.clean_margins(s, 10)                                 # what ends there still counts
    @test s.ln == 2
    X.clean_margins(s, 11)
    @test (s.ln, s.rn) == (1, 1) && margins(11) == (35, 40)
    X.clean_margins(s, 31)
    @test (s.ln, s.rn) == (0, 0) && margins(31) == (0, 100)
    X.add_left_margin(s, 0, 10, 5)                         # the cells from number ln on move
    X.add_left_margin(s, 0, 20, 30)
    X.add_left_margin(s, 0, 15, 50)
    @test s.ln == 3 && s.left[1:2] == [X.shape_cell(0, 10, 10), X.shape_cell(0, 15, 55)]
    @test s.left[3] == X.shape_cell()                      # the cell that was there is not moved up
    # C: the third cell is what the stack held; here it bounds no line
    X.add_right_margin(s, 0, 10, 90)
    @test margins(0) == (55, 30)
    @test length(s.left) == length(s.right) == 22          # C: 10
end

@testset "draw" begin                                      # parbox.c RedrawAreaParBox, drawHBox
    pb = textbox(100)
    compute(pb)
    X.selectionParBox(pb, int(1), int(2), int(3), int(1))
    drawn()
    @test X.RedrawAreaParBox(pb, area(0, 0, 100, 32))
    seen = drawn()
    @test [d[2:end] for d in seen if d[1] == :s_printA] ==
        [("he", 0, 12), ("llo", 16, 12), ("b", 48, 12), ("ig", 56, 12)]
    @test [d[2:end] for d in seen if d[1] == :s_print_aligned] == [("world", 0, 28)]
    @test [d[2:5] for d in seen if d[1] == :r_fill] ==
        [(16, 0, 24, 16), (40, 0, 8, 16), (48, 0, 8, 16)]
    @test [d[2:5] for d in seen if d[1] == :r_clear] ==
        [
        (0, 0, 40, 16), (48, 0, 24, 16), (72, 0, 76, 16), (0, 16, 40, 16), (40, 16, 140, 16)
    ]
    X.RedrawAreaParBox(pb, area(0, 20, 100, 12))           # only the second line
    @test [d[2] for d in drawn() if d[1] in (:s_printA, :s_print_aligned)] == ["world"]
end

@testset "selection" begin                                 # parbox.c selectionParBox to getSelectedTextParBox
    pb = textbox(100)
    @test !X.hasSelectionParBox(pb) && X.getSelectionParBox(pb) === nothing
    @test X.getSelectedTextParBox(pb) === nothing &&
        X.selectionParBox(pb, X.NIL, X.NIL, X.NIL, X.NIL)
    @test X.selectionParBox(pb, int(5), int(1), int(1), int(2)) &&
        selection(pb) == (1, 2, 5, 1)
    @test X.hasSelectionParBox(pb) && str(X.getSelectedTextParBox(pb)) == "llo big w"
    pair = X.PceTuple(X.getSelectionParBox(pb))
    ends = (X.Point(pair.first), X.Point(pair.second))
    @test [(X.valInt(p.x), X.valInt(p.y)) for p in ends] == [(1, 2), (5, 1)]
    @test X.selectionParBox(pb, int(3), X.DEFAULT, X.DEFAULT, X.DEFAULT) &&
        selection(pb) == (3, 0, 3, 0)
    @test !X.hasSelectionParBox(pb)
    @test X.selectionParBox(pb, X.NIL, X.DEFAULT, X.DEFAULT, X.DEFAULT) &&
        X.isNil(pb.sel_end_char)
end

@testset "events" begin                                    # parbox.c locate_event_parbox to extendSelectionParBox
    pb = textbox(100)
    compute(pb)
    X.@assign pb displayed X.ON
    @test X.getLocateEventParBox(pb, at(65, 8)) == int(3)
    where_ = X.PceTuple(X.getLocateCharParBox(pb, at(65, 8)))
    @test (where_.first, where_.second) == (int(3), int(2))
    @test X.getLocateEventParBox(pb, at(20, 24)) == int(5)
    @test X.getLocateEventParBox(pb, at(90, 24)) === nothing &&
        !X.markSelectionParBox(pb, at(90, 24))
    @test X.markSelectionParBox(pb, at(65, 8)) && selection(pb) == (3, 2, 3, 2)
    @test X.extendSelectionParBox(pb, at(17, 24)) && selection(pb) == (3, 2, 5, 2)
    @test X.extendSelectionParBox(pb, at(9, 8)) && selection(pb) == (1, 1, 3, 2)
    @test X.selectWordParBox(pb, at(65, 8)) && selection(pb) == (3, 0, 3, 3)
    @test !X.selectWordParBox(pb, at(44, 8))               # a space
    @test X.extendSelectionWordParBox(pb, at(20, 24)) && selection(pb) == (3, 0, 5, 5)
    @test X.extendSelectionWordParBox(pb, at(9, 8)) && selection(pb) == (1, 0, 3, 3)
    @test X.extendSelectionWordParBox(pb, at(44, 8)) && selection(pb) == (3, 0, 3, 3)
    @test X.find_tbox_at_or_before(pb, 2) == 1 && X.find_tbox_at_or_after(pb, 2) == 3
    @test X.find_tbox_at_or_before(pb, 0) == -1 && X.find_tbox_at_or_after(pb, 6) == -1
end

@testset "find" begin                                      # parbox.c for_parbox, for_device_parbox, getFindParBox
    inner = textbox(50, "in")
    dev = device()
    show!(dev, inner)
    pb = parbox(100, X.NAME_left, tbox("a"), grbox(dev), tbox("b"))
    seen = Any[]
    cl = X.testcl(X.Code(X.NIL), nothing, 0)
    @test X.for_parbox(pb, (p, hb, i, cl) -> (push!(seen, (p == inner, i)); 0), cl) == 0
    @test seen == [(false, 1), (false, 2), (true, 1), (false, 3)]
    @test X.for_parbox(pb, (p, hb, i, cl) -> p == inner ? 7 : 0, cl) == 7
    found = X.PceTuple(X.getFindParBox(pb, new(:ClassEqual, X.GD.ARG[2], int(3))))
    @test found.first == pb && found.second == int(3)
    @test X.getFindParBox(pb, new(:ClassEqual, X.GD.ARG[2], int(9))) === nothing
end

@testset "width" begin                                     # parbox.c geometry-, requestGeometry-, lineWidthParBox
    pb = textbox(100)
    compute(pb)
    @test X.geometryParBox(pb, X.DEFAULT, X.DEFAULT, int(200), X.DEFAULT)
    @test numbers(pb.area) == (0, 0, 200, 16) && pb.line_width == int(200)
    @test X.requestGeometryParBox(pb, int(5), int(6), X.DEFAULT, X.DEFAULT)
    @test numbers(pb.area) == (5, 6, 200, 16) &&
        (pb.offset.x, pb.offset.y) == (int(5), int(6))
    @test X.lineWidthParBox(pb, int(-5)) && pb.line_width == int(0)
    @test pb.request_compute == X.NAME_lineWidth
    @test X.autoCropParBox(pb, X.ON) && pb.auto_crop == X.ON
end
