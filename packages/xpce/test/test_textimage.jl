# ORIGINAL: test of packages/xpce/src/txt/textimage.jl. The expected values are worked out from textimage.c (no xpce runs here).
# Its images: text_images.jl.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
include("text_images.jl")

row(ti, i) = (
    l=ti.map.lines[i + 1];
    (l.start, l.var"end", l.length, l.y, l.h, l.base, l.ends_because)
)
xs(ti, i) = (l=ti.map.lines[i + 1]; [Int(c.x) for c in l.chars[1:(l.length + 1)]])
xy(ti, i) = (x=Ref(0); y=Ref(0); X.get_xy_pos(ti, int(i), x, y) ? (x[], y[]) : nothing)

@testset "textimage.c shifting positions over a change" begin
    @test X.update_insert(10, 5, 3) == 13 && X.update_insert(5, 5, 3) == 5 &&
        X.update_insert(4, 5, 3) == 4
    @test X.update_insert(10, 5, -3) == 7 && X.update_insert(7, 5, -3) == 5 &&
        X.update_insert(3, 5, -3) == 3
    @test X.Round_textimage(1, 8) == 8 && X.Round_textimage(16, 16) == 16 &&
        X.Round_textimage(17, 16) == 32
    s = X.text_screen(0, 0, 0, X.text_line[])
    X.ensure_lines_screen(s, 9)
    @test s.allocated == length(s.lines) == 16 && s.lines[16].start == -1 &&
        s.lines[16].allocated == 80
    l = X.text_line()
    X.ensure_chars_line(l, 17)
    @test l.allocated == length(l.chars) == 32
end

@testset "textimage.c tab()" begin
    ti = image(source(""), 200, 100)
    @test X.tab(ti, 5.0f0) == 69 && X.tab(ti, 69.0f0) == 133 && X.tab(ti, 68.0f0) == 69
    @test X.tabStopsTextImage(ti, new(:ClassVector, int(30), int(50)))
    @test X.tab(ti, 5.0f0) == 35 && X.tab(ti, 35.0f0) == 55
    @test X.tab(ti, 34.0f0) == 35                               # a stop exactly at x + 1 is taken
    @test X.tab(ti, 60.0f0) == 66                               # behind the last stop: a thin space
end

@testset "textimage.c the map, wrap: character" begin
    ti = image(source("gggggg\ngg"), 60, 100)
    @test X.computeTextImage(ti) && X.isNil(ti.request_compute)
    # the right margin is 55: the fifth character of a line reaches it
    @test row(ti, 0) == (0, 4, 4, 2, 10, 10, X.END_WRAP) && xs(ti, 0) == [5, 15, 25, 35, 55]
    @test row(ti, 1) == (4, 7, 3, 12, 12, 10, X.END_NL) && xs(ti, 1) == [5, 15, 25, 55]
    @test row(ti, 2) == (7, 10, 3, 24, 12, 10, X.END_NL | X.END_EOF)
    @test row(ti, 3) == (9, 10, 1, 36, 10, 8, X.END_NL | X.END_EOF)        # behind the end: lines of an EOB alone
    @test val(X.getLinesTextImage(ti)) == 9 && val(ti.var"end") == 9 &&
        ti.eof_in_window == X.ON
    @test all(ti.map.lines[i].changed == -1 for i in 1:9) &&
        ti.change_start == X.INFINITE && ti.change_end == 0

    @test xy(ti, 0) == (1, 1) && xy(ti, 5) == (2, 2) && xy(ti, 9) == (3, 3) &&
        xy(ti, 10) === nothing
    @test val(X.getLineTextImage(ti, int(5))) == 2 &&
        X.getLineTextImage(ti, int(10)) === nothing
    p = X.getCharacterPositionTextImage(ti, int(5))
    @test (val(p.x), val(p.y)) == (15, 22)                      # the base line
    b = [Ref(0) for _ in 1:5]
    @test X.get_character_box_textimage(ti, 5, b...) && getindex.(b) == [15, 12, 10, 12, 10]

    @test X.get_index_text_image(ti, 16, 5) == 1 && X.get_index_text_image(ti, 3, 13) == 4
    @test X.get_index_text_image(ti, 30, 13) == 6 && X.get_index_text_image(ti, 90, 13) == 6
    @test X.get_index_text_image(ti, 16, 0) == 0 && X.get_index_text_image(ti, 16, 200) == 8
    l = ti.map.lines[2]
    @test X.char_from_x(l, 0) == 0 && X.char_from_x(l, 15) == 1 &&
        X.char_from_x(l, 54) == 2 && X.char_from_x(l, 60) == 2
    @test X.line_from_y(ti, 0) === ti.map.lines[1] && X.line_from_y(ti, 12) === l
    @test X.line_from_y(ti, 23) === l && X.line_from_y(ti, 500) === ti.map.lines[9]

    @test val(X.getStartTextImage(ti, X.DEFAULT)) == 0 &&
        val(X.getStartTextImage(ti, int(3))) == 7
    @test val(X.getStartTextImage(ti, int(-1))) == 9 && val(X.getViewTextImage(ti)) == 9
end

@testset "textimage.c wrap: none and word" begin
    ti = image(source("gggggg\ngg"), 60, 100; wrap=X.NAME_none)
    X.computeTextImage(ti)
    @test row(ti, 0) == (0, 7, 4, 2, 10, 10, X.END_WRAP | X.END_CUT) &&
        xs(ti, 0) == [5, 15, 25, 35, 55]
    @test row(ti, 1)[1:3] == (7, 10, 3)

    src = source("g\tggg")
    ti = image(src, 60, 100; wrap=X.NAME_word, tabs=20)
    X.computeTextImage(ti)
    @test row(ti, 0)[1:3] == (0, 2, 2) && xs(ti, 0) == [5, 15, 25] &&
        ti.map.lines[1].w == 25
    @test row(ti, 1)[1:3] == (2, 6, 4) && xs(ti, 1) == [5, 15, 25, 35, 55]
    @test X.wrapTextImage(ti, X.NAME_character) && ti.change_end == X.INFINITE
    X.computeTextImage(ti)
    @test row(ti, 0)[1:3] == (0, 4, 4) && row(ti, 1)[1:3] == (4, 6, 2)
    # no blank to break at: as wrap: character
    ti = image(source("gggggg"), 60, 100; wrap=X.NAME_word)
    X.computeTextImage(ti)
    @test row(ti, 0)[1:3] == (0, 4, 4)
    # a character wider than the image stands alone on its line
    ti = image(source("gg"), 15, 100)
    X.computeTextImage(ti)
    @test row(ti, 0)[1:3] == (0, 1, 1) && row(ti, 1)[1:3] == (1, 2, 1)
end

@testset "textimage.c changes" begin
    src = source("gggggg\ngg")
    ti = image(src, 60, 100)
    X.computeTextImage(ti)
    insert!(src, 2, cell())
    @test X.InsertTextImage(ti, int(1), int(1))
    @test (ti.change_start, ti.change_end) == (1, 2) && val(ti.var"end") == 10
    @test row(ti, 0)[1:2] == (0, 5) && row(ti, 1)[1:2] == (5, 8) &&
        row(ti, 2)[1:2] == (8, 11)
    X.computeTextImage(ti)
    @test row(ti, 0)[1:3] == (0, 4, 4) && row(ti, 1)[1:3] == (4, 8, 4) &&
        row(ti, 2)[1:3] == (8, 11, 3)

    @test X.ChangedRegionTextImage(ti, int(3), int(6)) &&
        (ti.change_start, ti.change_end) == (3, 6)
    @test X.geometryTextImage(ti, X.DEFAULT, X.DEFAULT, int(80), X.DEFAULT) &&
        val(X.getWidthTextImage(ti)) == 80
    @test val(X.getHeightTextImage(ti)) == 100 &&
        (ti.change_start, ti.change_end) == (0, X.INFINITE)
    X.computeTextImage(ti)
    @test row(ti, 0)[1:3] == (0, 6, 6)
end

# textimage.c InsertTextImage() moves also the entry after the last line: an unchanged last line takes the next start
# from it
@testset "textimage.c an insert before unchanged lines" begin
    src = source("g\ngggg\ngggg")
    ti = image(src, 60, 34)
    X.computeTextImage(ti)
    @test ti.map.length == 2 && val(ti.var"end") == 7
    insert!(src, 1, cell())
    @test X.InsertTextImage(ti, int(0), int(1))
    X.computeTextImage(ti)
    @test row(ti, 0)[1:2] == (0, 3) && row(ti, 1)[1:2] == (3, 8) && val(ti.var"end") == 8
end

# textimage.c paragraph_start() and ensure_enough_visible()
@testset "textimage.c centring in a later paragraph, going to the end" begin
    # a paragraph starts behind its newline
    ti = image(source("gggggg\ngggggg"), 60, 100)
    @test X.centerTextImage(ti, int(12), int(1)) && val(ti.start) == 7 && ti.map.skip == 1
    # paragraph_start() scans back for the newline and answers the place behind it, 0 without one
    @test X.paragraph_start(ti, 12) == 7 && X.paragraph_start(ti, 3) == 0
    # ensure_enough_visible() (h = 100: a third is 31 or 32 pixels, lines are 10 high): enough is
    # visible from 0; behind the last line break only one line is, so the start goes back to 0
    ti = image(source("gggggg\ngg"), 60, 100)
    X.computeTextImage(ti)
    @test X.ensure_enough_visible(ti, 0) == 0 && X.ensure_enough_visible(ti, 7) == 0
    # one line at the end is less than a third of the window: the start goes back
    ti = image(source("gggggg\ngg"), 60, 100)
    X.computeTextImage(ti)
    @test val(X.getScrollStartTextImage(ti, X.NAME_goto, X.NAME_file, int(1000))) == 0
end

@testset "textimage.c scrolling" begin
    text = "gggggg\ngg"
    ti = image(source(text), 60, 100)
    @test X.centerTextImage(ti, int(7), int(1)) && val(ti.start) == 7 && ti.map.skip == 0
    ti = image(source(text), 60, 100)
    # the line starts inside a paragraph: start at the paragraph and skip its first line
    @test X.centerTextImage(ti, int(5), int(1)) && val(ti.start) == 0 && ti.map.skip == 1 &&
        ti.map.lines[2].y == 2
    @test val(X.getLineTextImage(ti, int(5))) == 1
    # beyond the end: the last character (xpce ad7dc10b5)
    ti = image(source(text), 60, 100)
    X.computeTextImage(ti)
    @test X.clip_to_eof(ti.map, 50) == 9 && X.clip_to_eof(ti.map, 10) == 9 &&
        X.clip_to_eof(ti.map, 5) == 5
    ti = image(source(text), 60, 100)
    @test X.centerTextImage(ti, int(50), int(1)) && val(ti.start) == 9

    ti = image(source(text), 60, 34)
    X.computeTextImage(ti)
    @test ti.map.length == 2 && val(ti.var"end") == 7 && ti.eof_in_window == X.OFF
    at(dir, unit, n) = val(X.getScrollStartTextImage(ti, dir, unit, int(n)))
    @test at(X.NAME_forwards, X.NAME_line, 1) == 4 &&
        at(X.NAME_forwards, X.NAME_line, 0) == 0
    @test at(X.NAME_goto, X.NAME_file, 0) == 0 && at(X.NAME_goto, X.NAME_file, 500) == 4 &&
        at(X.NAME_goto, X.NAME_file, 1000) == 7
    @test at(X.NAME_forwards, X.NAME_file, 1) === nothing
    @test X.ensureVisibleTextImage(ti, int(3)) && val(ti.start) == 0
    @test X.ensureVisibleTextImage(ti, int(8)) && val(ti.start) == 4
    X.startTextImage(ti, int(7), X.DEFAULT)
    @test at(X.NAME_backwards, X.NAME_line, 1) == 4 &&
        at(X.NAME_backwards, X.NAME_line, 2) == 0
    @test X.ensureVisibleTextImage(ti, int(5)) && val(ti.start) == 4
end

@testset "textimage.c the caret up and down" begin
    ti = image(source("gggggg\ngg"), 60, 100)
    move(here, n, column=X.DEFAULT) =
        val(X.getUpDownCursorTextImage(ti, int(here), int(n), column))
    @test val(X.getUpDownColumnTextImage(ti, int(5))) == 15
    @test move(5, 1) == 8 && move(5, -1) == 1 && move(5, -1, int(45)) == 3 &&
        move(0, -1) == 0
    @test val(X.getBeginningOfLineCursorTextImage(ti, int(5))) == 4 &&
        val(X.getEndOfLineCursorTextImage(ti, int(5))) == 6
    @test X.getUpDownColumnTextImage(ti, int(10)) === nothing
end
