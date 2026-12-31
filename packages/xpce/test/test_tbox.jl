# ORIGINAL: test of packages/xpce/src/box/tbox.jl. The expected values are worked out from tbox.c (no xpce runs here).
include("booted_boxes.jl")

"A line that is 14 above and 6 below the base line."
line() = (l=X.parline(); l.ascent=14; l.descent=6; l)

@testset "size" begin                                      # tbox.c initialiseTBox, computeTBox, getSpaceTBox
    tb = tbox("hello")
    @test str(tb.text) == "hello" && dims(tb) == (40, 12, 4)
    @test X.getFontTBox(tb) == FONT
    sp = held(X.HBox(X.getSpaceTBox(tb)))
    @test dims(sp) == (8, 12, 4) && sp.rubber == X.findGlobal(X.NAME_spaceRubber)
    other = held(X.FontObj(new(:ClassFont, X.NAME_sans, X.NAME_bold, int(20))))
    @test X.getFontTBox(tbox("a", style(; font=other))) == other
end

@testset "draw" begin                                      # tbox.c drawTBoxSel
    tb = tbox("hello")
    drawn()
    X.drawTBoxSel(tb, 5, 20, 40, line(), 0, 0, X.NIL)
    @test drawn() == [(:r_clear, 5, 6, 40, 20), (:s_print_aligned, "hello", 5, 20)]
    X.drawTBoxSel(tb, 5, 20, 40, line(), 1, 3, SELECTED)
    @test drawn() == [
        (:r_clear, 5, 6, 40, 20), (:r_fill, 13, 6, 16, 20, c("selection")),
        (:s_printA, "h", 5, 20), (:s_printA, "el", 13, 20), (:s_printA, "lo", 29, 20)
    ]
    X.drawTBoxSel(tb, 5, 20, 40, line(), -2, 9, SELECTED)  # no further than the text
    @test drawn() == [
        (:r_clear, 5, 6, 40, 20), (:r_fill, 5, 6, 40, 20, c("selection")),
        (:s_printA, "hello", 5, 20)
    ]
    X.drawTBoxSel(tb, 5, 20, 40, line(), 2, 2, SELECTED)   # nothing is selected
    @test drawn() == [(:r_clear, 5, 6, 40, 20), (:s_print_aligned, "hello", 5, 20)]
end

@testset "style" begin                                     # tbox.c drawTBoxSel
    tb = tbox("ab", style(; colour=c("red"), background=c("bg"), underline=X.ON))
    drawn()
    X.drawTBoxSel(tb, 0, 14, 16, line(), 0, 0, X.NIL)
    @test drawn() == [
        (:r_colour, c("red")), (:r_background, c("bg")), (:r_clear, 0, 0, 16, 20),
        (:r_background, OLD), (:s_print_aligned, "ab", 0, 14), (:r_underline, 0, 14, 16),
        (:r_colour, OLD)
    ]
    X.drawTBoxSel(tbox("ab"), 0, 14, 16, line(), 0, 1, style(; colour=c("white")))
    @test drawn() == [
        (:r_clear, 0, 0, 16, 20), (:r_colour, c("white")), (:s_printA, "a", 0, 14),
        (:r_colour, OLD), (:s_printA, "b", 8, 14)
    ]
end
