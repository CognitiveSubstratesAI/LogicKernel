# ORIGINAL: txt/terminal.c 8977-12956: what a client writes and what the terminal makes of it. The parser rlc_putansi() is fed whole
# texts; then the lines of the ring, the caret and the state are looked at. Expected values are worked out from the C, whose lines are
# named. Needs txt/terminal_4.jl and terminal_5.jl (the line buffer, the palette, the folded view), which run as they are.
include("bare_events.jl")

const SENT = Vector{UInt8}[]
define_function(
    :rlc_send, (b, buffer, count) -> (push!(SENT, Vector{UInt8}(buffer)[1:count]); count)
)
"What the client got since the last question, one string a call."
function sent()
    all_ = [String(copy(s)) for s in SENT]
    empty!(SENT)
    return all_
end
define_function(:hostWcWidth, c -> 1)
"The texts that became names since the last question."
const TEXTS = String[]
texts() = (seen=copy(TEXTS); empty!(TEXTS); seen)
define_function(:UTF8ToName, s -> (push!(TEXTS, s); X.NAME_directory))
define_function(:CtoName, s -> (push!(TEXTS, s); X.NAME_host))
define_function(:UTF8ToString, s -> (push!(TEXTS, s); nothing))
# the names of the port get their text when xpce starts, so the name of the host is made here
const HOSTNAME = bare(
    X.Name,
    Other_;
    data=X.PceString(length("terminal"), false, false, 0, Vector{UInt8}("terminal\0"))
)
define_function(:getHostnamePce, p -> HOSTNAME)
X.GD.PCE = bare(X.Pce, Other_)
define_function(:addCodeReference, o -> nothing)
define_function(:freeableObj, o -> nothing)
define_function(:markAnswerStack, () -> nothing)
define_function(:rewindAnswerStack, (mark, o) -> nothing)
replace_function(:rlc_restamp_folds, nothing)
replace_function(:rlc_update, nothing)
define_function(:rlc_request_redraw, b -> nothing)

const Colour_ = bareclass(41, 42)
X.GD.ClassColour = Colour_
colour(rgba) = bare(X.Colour, Colour_; rgba=int(Int(rgba)))
const MADE = colour(0xff010203)
replace_function(:ws_pixel_to_colour, MADE)

# the blocks of a terminal, without the chain of adt/chain.c
const BLOCKS = Any[]
define_function(:appendChain, (ch, o) -> (push!(BLOCKS, o); true))
define_function(:getTailChain, ch -> isempty(BLOCKS) ? nothing : BLOCKS[end])
X.GD.ClassTerminalBlock = Other_

"A terminal of `width` columns and 5 rows with 50 lines of scroll back, as rlc_make_buffer() leaves it (terminal.c 7716-7746)."
function terminal(; width=10, rows=5, height=50, blocks=X.NIL)
    b = X.rlc_data(;
        magic=X.RLC_MAGIC, height=height, width=width, window_size=rows,
        scroll_bottom=rows - 1,
        autowrap=true, alt_scroll=true, mouse_col=-1, mouse_row=-1, sgr_flags=X.TF_DEFAULT,
        lines=[X.rlc_text_line(; adjusted=true) for _ in 1:height], cw=8.0, ch=16
    )
    X.rlc_init_tabs(b)
    X.palette_init(b)
    b.object = bare(
        X.TerminalImage, Graphical_;
        data=b, focus_function=X.NIL, area=area(0, 0, 400, 100), device=X.NIL,
        blocks=blocks,
        working_directory=X.NIL, host=X.NIL, colour=X.DEFAULT,
        background=colour(0xffff8040),
        hover_message=X.NIL, hover_link=X.NIL
    )
    return b
end
"The client writes `s`."
function feed(b, s)
    for c in s
        X.rlc_putansi(b, Int(c))
    end
    return b
end
"The text of line `i` of the ring; the right half of a wide character is not shown."
function row(b, i)
    tl = b.lines[i + 1]
    tl.size == 0 && return ""
    return String([Char(tc.code) for tc in tl.text[1:(tl.size)] if tc.code != 0])
end
"Lines `0:n-1` after the client wrote `s` on a new terminal."
rows(n, s; kw...) = (b=feed(terminal(; kw...), s); [row(b, i) for i in 0:(n - 1)])
"Cell and line of the caret."
caret(b) = (b.caret_x, b.caret_y)
ucs(s) = UInt32[UInt32.(collect(s)); 0]

@testset "characters and control characters (terminal.c 11340-11376)" begin
    b = feed(terminal(), "ab\r\ncd")
    @test [row(b, 0), row(b, 1)] == ["ab", "cd"]
    @test (caret(b), b.last, b.lines[1].softreturn) == ((2, 1), 1, false)
    @test rows(1, "ab\0\x7f\x01c") == ["abc"]
    @test caret(feed(terminal(), "ab\b\b\b")) == (0, 0)       # stays at the left edge
    empty!(CALLS)
    b = feed(terminal(), "\a")
    @test said() == [(b.object, X.NAME_alert)]
    b = feed(terminal(), "\x0f")
    @test b.shift_in
    @test !feed(b, "\x0e").shift_in
end

@testset "the end of a row (terminal.c 9277-9333, 10063-10142)" begin
    b = feed(terminal(), "abcdefghij")
    @test (caret(b), b.lines[1].softreturn) == ((10, 0), false) # the wrap is pending
    feed(b, "\e[6n")
    @test sent() == ["\e[1;10R"]                              # ... and nobody is told
    feed(b, "k")
    @test [row(b, 0), row(b, 1)] == ["abcdefghij", "k"]
    @test (caret(b), b.lines[1].softreturn) == ((1, 1), true)
    @test rows(2, "abcdefghij\e[CX") == ["abcdefghiX", ""]    # motion cancels the wrap
    b = feed(terminal(), "\e[?7labcdefghijkl")                # DECAWM off
    @test ([row(b, 0), row(b, 1)], caret(b)) == (["abcdefghil", ""], (9, 0))
end

@testset "wide and combining characters (terminal.c 10020-10115)" begin
    b = feed(terminal(), "abcdefghi日")
    @test [row(b, 0), row(b, 1)] == ["abcdefghi ", "日"]      # does not fit in one column
    @test (b.lines[1].size, b.lines[2].size, b.caret_x) == (10, 2, 2)
    @test [tc.flags.width for tc in b.lines[2].text[1:2]] == [2, 0]
    b = feed(terminal(), "e\u0301x\e[6n")
    @test (b.lines[1].size, b.caret_x) == (3, 3)
    @test sent() == ["\e[1;3R"]                               # three cells, two columns
    @test rows(1, "\u0301a") == ["a"]                         # nothing to attach to
    @test rows(1, "ab\e[1;2H\u0301") == ["a\u0301b"]          # b is not written over
end

@testset "SGR (terminal.c 9884-9935)" begin
    b = feed(terminal(), "\e[1;3;4;7;9m")
    f = b.sgr_flags
    @test (f.bold, f.italic, f.underline, f.inverse, f.strike) ==
        (true, true, true, true, true)
    f = feed(b, "\e[22;23;24;27;29m").sgr_flags
    @test f == X.TF_DEFAULT
    fgbg(s) = (g=feed(terminal(), s).sgr_flags; (g.fg, g.bg))
    @test fgbg("\e[31;42m") == (1, 2)
    @test fgbg("\e[91;102m") == (9, 10)
    @test fgbg("\e[31;42;39;49m") == (4095, 4095)
    @test fgbg("\e[31;42m\e[m") == (4095, 4095)
    @test fgbg("\e[38;5;9;48;5;1m") == (9, 1)
    @test !feed(terminal(), "\e[38;5;9m").sgr_flags.strike    # the 9 is the colour's
    @test fgbg("\e[38;5;300m") == (4095, 4095)                # terminal.c 6979-6981
    @test fgbg("\e[>4;31m") == (4095, 4095)                   # XTMODKEYS is not SGR
    b = feed(terminal(), "\e[38;5;196m\e[48;2;1;2;3m")
    @test (b.sgr_flags.fg, b.sgr_flags.bg) == (16, 17)        # the first free slots of the palette
    @test (b.palette[17], b.palette[18]) == (0xffff0000, 0xff010203)
    @test feed(b, "\e[0;48;5;196m").sgr_flags.bg == 16        # found again
    @test feed(b, "\e[0;1;38;5m").sgr_flags.fg == 8           # too few numbers: rlc_sgr(38)
    b = feed(terminal(), "\e[1ma\e[0mb")
    @test [tc.flags.bold for tc in b.lines[1].text[1:2]] == [true, false]
end

@testset "erasing (terminal.c 9634-9880)" begin
    @test rows(1, "abcdef\e[3D\e[K") == ["abc"]
    @test rows(1, "abcdef\e[3D\e[1K") == ["    ef"]
    @test rows(1, "abcdef\e[3D\e[2K") == [""]
    @test rows(1, "abcdef\e[3D\e[7K") == ["abcdef"]
    @test caret(feed(terminal(), "abcdef\e[3D\e[2K")) == (3, 0)
    @test rows(1, "abcdef\e[1;2H\e[3X") == ["a   ef"]
    @test rows(1, "ae\u0301cdef\e[1;2H\e[2X") == ["a  def"]   # the accent goes, the columns stay
    @test rows(3, "aa\r\nbb\r\ncc\e[2;1H\e[J") == ["aa", "", ""]
    @test feed(terminal(), "aa\r\nbb\r\ncc\e[2;1H\e[J").last == 1
    @test rows(3, "aa\r\nbb\r\ncc\e[2;1H\e[1J") == ["", " b", "cc"]
    b = feed(terminal(), "aa\r\nbb\e[2J")
    @test ([row(b, 0), row(b, 1)], caret(b), b.last) == (["", ""], (0, 0), 0)
    b = feed(terminal(), "\e[44mab\e[K")                      # bce
    tl = b.lines[1]
    @test (tl.eol_erased, tl.eol_flags.bg, tl.eol_flags.width, tl.size) == (true, 4, 1, 2)
    @test X.rlc_eol_flags(tl) == tl.eol_flags
    @test !feed(b, "\e[0m\e[K").lines[1].eol_erased
    @test X.rlc_eol_flags(tl) == X.TF_DEFAULT
end

@testset "saved lines (terminal.c 9613-9629)" begin
    b = feed(terminal(; rows=2), "1\r\n2\r\n3")
    @test (b.first, b.window_start, b.last) == (0, 1, 2)
    feed(b, "\e[3J")
    @test (b.first, b.window_start, b.last, row(b, 2)) == (1, 1, 2, "3")
end

@testset "inserting, deleting, repeating (terminal.c 10159-10229, 11661-11669)" begin
    @test rows(1, "abcdef\e[1;2H\e[2P") == ["adef"]
    @test rows(1, "a日cdef\e[1;2H\e[2P") == ["acdef"]         # two columns, one character
    @test rows(1, "abcdef\e[1;2H\e[2@") == ["a  bcdef"]
    @test rows(2, "abcdefghij\e[1;2H\e[2@") == ["a  bcdefgh", ""] # past the margin is lost
    @test rows(1, "a\e[3b") == ["aaaa"]
    @test rows(1, "\e[3b") == [""]
    @test rows(1, "abc\e[1;1H\e[4hX\e[4lY") == ["XYbc"]       # IRM on and off
end

const FIVE = "1\r\n2\r\n3\r\n4\r\n5"
@testset "moving the caret (terminal.c 9196-9360, 9484-9530)" begin
    b = feed(terminal(), FIVE)
    at(s) = caret(feed(b, s))
    @test at("\e[2;4H") == (3, 1)
    @test at("\e[A") == (3, 0)
    @test at("\e[2B") == (3, 2)
    @test at("\e[2D") == (1, 2)
    @test at("\e[99C") == (9, 2)
    @test at("\e[5G") == (4, 2)
    @test at("\e[4d") == (4, 3)
    @test at("\e[H") == (0, 0)
    @test at("\e[99;99f") == (9, 4)
    @test at("\eE") == (0, 5)                                 # scrolls: line 5, row 4
    @test b.window_start == 1
end

@testset "the scrolling region (terminal.c 8983-9092, 9208-9232)" begin
    b = feed(terminal(), FIVE * "\e[2;4r")
    five(b) = [row(b, i) for i in 0:4]
    @test (b.scroll_top, b.scroll_bottom, caret(b)) == (1, 3, (0, 0))
    feed(b, "\e[4;1H\n")
    @test (five(b), b.caret_y, b.window_start) == (["1", "3", "4", "", "5"], 3, 0)
    feed(b, "\e[2;1H\eM")
    @test (five(b), b.caret_y) == (["1", "", "3", "4", "5"], 1)
    feed(b, "\e[3;3r")                                        # one row is no region
    @test (b.scroll_top, b.scroll_bottom) == (1, 3)
    feed(b, "\e[r")
    @test (b.scroll_top, b.scroll_bottom) == (0, 4)
    feed(b, "\e[1;1H\e[M")
    @test five(b) == ["", "3", "4", "5", ""]
    feed(b, "\e[2;1H\e[2L")
    @test five(b) == ["", "", "", "3", "4"]
    b = feed(terminal(), FIVE * "\e[2;4r\e[1;1H\e[M")         # outside the region
    @test five(b) == ["1", "2", "3", "4", "5"]
    @test five(feed(terminal(), FIVE * "\e[M")) == ["1", "2", "3", "4", ""] # the last row is inside
end

@testset "scrolling the window (terminal.c 9104-9129)" begin
    b = feed(terminal(), FIVE * "\e[S")
    @test (b.window_start, b.last, caret(b)) == (1, 5, (1, 5))
    @test row(b, 0) == "1"                                    # in the scroll back
    feed(b, "\e[T")
    @test [row(b, i) for i in 1:5] == ["", "2", "3", "4", "5"]
    @test b.window_start == 1
    @test caret(feed(terminal(), FIVE * "\e[2;1H\e[S")) == (0, 2) # the row it was on
end

"Upstream's `folded_screen` (tests/test_terminal.pl): `top`, a query whose seven lines of output are folded away, and a second one."
function folded_screen()
    b = terminal(; rows=6)
    feed(
        b, "top\r\n?- one.\r\n" * join("h$i\r\n" for i in 1:7) * "?- two.\r\nt1\r\nt2\r\nt3"
    )
    b.lines[2].fold_head = true
    for i in 2:8
        b.lines[i + 1].folded = true
    end
    b.folds = 1
    b.window_start = 0
    return b
end
"The rows the window shows."
shown(b) = [row(b, X.rlc_view_line_at_row(b, r)) for r in 0:(b.window_size - 1)]
"What the fold hides, and where its marker is."
hidden(b) =
    ([row(b, i) for i in 2:8], [i - 1 for i in eachindex(b.lines) if b.lines[i].fold_head])

@testset "a closed fold: the screen is rows, not lines (tests/test_terminal.pl of 11.1.0)" begin
    after(s) = shown(feed(folded_screen(), s))
    kept = (["h$i" for i in 1:7], [1])
    @test after("") == ["top", "?- one.", "?- two.", "t1", "t2", "t3"]
    @test after("\e[3;1HXX") == ["top", "?- one.", "XX two.", "t1", "t2", "t3"]
    # newlines, CUU and RI
    b = feed(folded_screen(), "\e[Hr0\e[K\r\nr1\e[K\r\nr2\e[K\r\nr3\e[K")
    @test (shown(b), hidden(b)) == (["r0", "r1", "r2", "r3", "t2", "t3"], kept)
    @test after("\e[3;1H\e[AXX\e[3;1H\eMYY") ==
        ["top", "YY one.", "?- two.", "t1", "t2", "t3"]
    # a line feed on the bottom row of a region
    b = feed(folded_screen(), "\e[2;4r\e[4;1H\nXX")
    @test (shown(b), hidden(b)) == (["top", "?- two.", "t1", "XX", "t2", "t3"], kept)
    # a region that starts below the fold: its first line is the one its first row shows
    b = feed(folded_screen(), "\e[3;5r\e[T")
    @test (shown(b), hidden(b)) == (["top", "?- one.", "", "?- two.", "t1", "t3"], kept)
    # CUU counts rows over a closed fold: what is written lands on the marker's line, not on a hidden one
    b = feed(folded_screen(), "\e[3;1H\e[AXX")
    @test (shown(b), hidden(b)) == (["top", "XX one.", "?- two.", "t1", "t2", "t3"], kept)
    # IL and DL
    b = feed(folded_screen(), "\e[2;4r\e[2;1H\e[L")
    @test (shown(b), hidden(b)) == (["top", "", "?- one.", "?- two.", "t2", "t3"], kept)
    feed(b, "\e[2;1H\e[M")
    @test (shown(b), hidden(b)) == (["top", "?- one.", "?- two.", "", "t2", "t3"], kept)
    # SU of the whole window
    b = feed(folded_screen(), "\e[2;1H\e[SXX")
    @test (shown(b), hidden(b)) == (["?- one.", "XX two.", "t1", "t2", "t3", ""], kept)
    # CSI s, CSI u and the report of the position
    @test after("\e[3;1H\e[s\e[6;1HZZ\e[uXX") ==
        ["top", "?- one.", "XX two.", "t1", "t2", "ZZ"]
    sent()
    feed(folded_screen(), "\e[3;1H\e[6n")
    @test sent() == ["\e[3;1R"]
end

@testset "output while the view is scrolled back (tests/test_terminal_osc.pl of 11.1.0)" begin
    function out(b, s)
        X.rlc_begin_output(b)
        feed(b, s)
        X.rlc_end_output(b)
        return [row(b, i) for i in b.window_start:(b.window_start + 4)]
    end
    function scrolled_back()
        new = feed(terminal(), join("$i\r\n" for i in 1:20))      # not `b`: that would be the `b` below
        X.rlc_set_view(new, 0)
        return new
    end
    view_ = ["1", "2", "3", "4", "5"]
    @test out(scrolled_back(), "one\r\ntwo\r\nthree\r\n") == view_
    b = scrolled_back()
    @test out(b, "\e[Htop") == view_                          # home, on the screen
    @test row(b, b.screen_start) == "top"
    @test out(scrolled_back(), "\e[H\e[2J") == view_
    X.rlc_attach_view(b)
    @test b.window_start == 16 && row(b, 16) == "top"
end

@testset "large arguments (tests/test_terminal_limits.pl of 11.1.0)" begin
    @test strip(rows(1, "abc\r\e[2147483647@")[1]) == ""
    @test strip(rows(1, "abc\r\e[99999999999999999999@")[1]) == ""
    @test feed(terminal(), "\e[99999999999999999999").argv[1] == X.INT_MAX
    @test feed(terminal(), "\e[2147483640").argv[1] == X.INT_MAX # above (INT_MAX-9)/10 before the last digit
    @test feed(terminal(), "\e[2147483639").argv[1] == 2147483639
    b = feed(terminal(), "\e[2147483647Bx")
    @test (b.last, b.window_start, row(b, 5)) == (5, 1, "x")
    @test rows(1, "abc\r\e[2@") == ["  abc"] && rows(1, "abc\r\e[0@") == [" abc"]
end

@testset "the link under the pointer is told (terminal.c rlc_update_hover)" begin
    b = feed(terminal(; width=40), "\e]8;;http://a\e\\link\e]8;;\e\\ text")
    ti = b.object
    ti.link_message = CODE = bare(X.Code, Other_)
    changed = Ref(false)
    hover(x, y) = (
        (b.hover_x, b.hover_y, b.hover_valid)=(x, y, true);
        X.rlc_update_hover(ti, changed);
        said(:forwardReceiverCode)
    )
    empty!(CALLS)
    @test hover(12, 5) == [] && ti.armed_link == X.ON         # nobody asked
    ti.hover_message = CODE
    texts()
    @test hover(12, 5) == [(CODE, ti, X.NAME_directory, int(5))] && texts() == ["http://a"]
    @test ti.hover_link == X.NAME_directory
    @test hover(20, 6) == []                                  # the same link
    @test hover(8 + 6 * 8, 5) == [(CODE, ti, X.NIL, X.NIL)] && X.isNil(ti.hover_link)
    @test hover(8 + 7 * 8, 5) == []
end

@testset "tabs (terminal.c 9369-9475)" begin
    @test rows(1, "a\tb"; width=40) == ["a" * " "^7 * "b"]
    after(s) = caret(feed(terminal(; width=40), s))[1]
    @test after("\t") == 8
    @test after("\e[2I") == 16
    @test feed(terminal(; width=40), "\t").lines[1].size == 8 # a tab writes blanks
    @test feed(terminal(; width=40), "\e[2I").lines[1].size == 0 # writes nothing
    @test after("\e[1;20H\e[Z") == 16
    @test after("\e[1;20H\e[2Z") == 8
    @test after("\e[1;20H\e[9Z") == 0
    @test after("\e[3g\t") == 39
    @test after("\e[3g\e[1;5H\eH\r\t") == 4                   # HTS
    @test after("\e[3g\e[1;5H\eH\e[g\r\t") == 39              # TBC of this column
    b = terminal(; width=40)
    @test [X.rlc_is_tab_stop(b, c) for c in (0, 7, 8, 1016, 1023, 1024, 1025)] ==
        [true, false, true, true, false, true, false]
end

@testset "the saved caret and cursor (terminal.c 9533-9586)" begin
    b = feed(terminal(), "ab\e7\e[31m\r\nxy\e8")
    @test (caret(b), b.sgr_flags.fg) == ((2, 0), 4095)
    b = feed(terminal(), "\e[31m\e[3;3H\e8")                  # nothing saved: home
    @test (caret(b), b.sgr_flags.fg) == ((0, 0), 4095)
    b = feed(terminal(), "\e[2;4H\e[s\e[31m\e[H\e[u")
    @test (caret(b), b.sgr_flags.fg) == ((3, 1), 1)           # the position alone
    feed(b, "\e[H\e[<u")                                      # the keyboard protocol of kitty
    @test (caret(b), row(b, 0)) == ((0, 0), "")
end

@testset "modes and resets (terminal.c 9142-9185, 10543-10686)" begin
    b = feed(terminal(), "\e[?1h\e[?25l\e[?1004h\e[?1007l\e[?2004h\e=")
    @test (b.app_escape, b.hide_caret, b.focus_inout_events, b.alt_scroll) ==
        (true, true, true, false)
    @test (b.bracketed_paste_mode, b.app_keypad_mode) == (true, true)
    feed(b, "\e[?1000h\e[?1006h\e[?1002l\e[?1005l")           # not the ones in effect
    @test (b.mouse_tracking, b.mouse_encoding) == (1000, 1006)
    feed(b, "\e[?1000l\e[?1006l")
    @test (b.mouse_tracking, b.mouse_encoding) == (0, 0)
    feed(b, "\e[2;3r\e[?7l\e[4h\e[31m\e[!p")                  # DECSTR
    @test (b.app_escape, b.app_keypad_mode, b.hide_caret, b.insert_mode, b.autowrap) ==
        (false, false, false, false, true)
    @test (b.scroll_top, b.scroll_bottom, b.sgr_flags) == (0, 4, X.TF_DEFAULT)
    @test (b.bracketed_paste_mode, b.focus_inout_events) == (true, true)
    feed(b, "abc\e[3g\ec")                                    # RIS
    @test (b.bracketed_paste_mode, b.focus_inout_events, b.alt_scroll) ==
        (false, false, true)
    @test (row(b, 0), caret(b), b.last_char, X.rlc_is_tab_stop(b, 8)) ==
        ("", (0, 0), 0, true)
end

@testset "the alternate screen (terminal.c 10470-10530, 10598-10612, 10663-10674)" begin
    b = feed(terminal(), "one\r\ntwo\e[?1049h")
    @test (b.saved.height, row(b, 0), caret(b)) == (2, "", (0, 0))
    feed(b, "\e[?1049hless\r\nx\r\ny")                        # twice is once
    @test (b.saved.height, row(b, 0)) == (2, "less")
    feed(b, "\e[?1049l")
    @test ([row(b, 0), row(b, 1), row(b, 2)], caret(b), b.last) ==
        (["one", "two", ""], (3, 1), 1)
    @test b.saved.lines === nothing
    # the selection goes with the text it was made over (test_terminal.pl the_alternate_screen_drops_the_selection)
    for switch in ("\e[?1049h", "\e[?1049l")
        X.rlc_set_selection(b, 0, 0, 0, 2)
        b.sel_anchored = true
        feed(b, switch)
        @test (b.sel_end_char, b.sel_anchored) == (0, false)
    end
    feed(b, "\e[?1049l")                                      # nothing to come back to
    @test row(b, 0) == "one"
end

@testset "sequences that are swallowed (terminal.c 11440-11515, 11814-11826)" begin
    @test rows(1, "\ePabc\edef\e\\X") == ["X"]                  # DCS
    @test rows(1, "\ePabc\aX") == ["X"]
    @test rows(1, "\e[1\$pX") == ["X"]
    @test rows(1, "\e[!\"pX") == ["X"]
    @test feed(terminal(), "\e[4h\e[!\"p").insert_mode        # not DECSTR
    @test rows(1, "\e(0\e)BX") == ["X"]
    b = feed(terminal(), "\e(0\e)B")
    @test (b.G0, b.G1) == (X.G_GRAPHICS, X.G_ASCII)
    @test rows(1, "\e]xX") == ["X"]
    empty!(CALLS)
    @test rows(1, "\e]4;1;rgb:ff/00/00\aX") == ["X"]          # OSC 4 is not acted on
    @test isempty(said())
    b = feed(terminal(), "\e[c\e[>c\e[=c")
    @test sent() == ["\e[?1;2c", "\e[>0;10;0c"]
end

@testset "directories: OSC 7 and OSC 9;9 (terminal.c 10776-10910)" begin
    texts()
    empty!(CALLS)
    b = feed(terminal(), "\e]7;file:///home/x%20y/é\e\\")
    @test texts() == ["/home/x y/é"]
    @test said() == [(b.object, X.NAME_workingDirectory, X.NAME_directory, X.NIL)]
    b = feed(terminal(), "\e]7;file://far.org/x\a")
    @test texts() == ["far.org", "/x"]
    @test said() == [(b.object, X.NAME_workingDirectory, X.NAME_directory, X.NAME_host)]
    b = feed(terminal(), "\e]9;9;C:\\dir\a")
    @test texts() == ["C:\\dir"]
    @test length(said()) == 1
    feed(terminal(), "\e]9;hello\a")
    @test isempty(said())
    feed(terminal(), "\e]7;http://x/\a")                     # @nil already: no news
    @test isempty(said())
    host = Ref{X.PceAny}(nothing)
    for url in (
        "http://x/", "file://", "file:///a%zz", "file:///a%4", "file:///a%00", "file://é/x"
    )
        @test X.isNil(X.osc7_directory(ucs(url), host))
    end
    @test X.osc7_local_host("")
    @test X.osc7_local_host("localhost")
    @test X.osc7_local_host("terminal.example.org")           # our name is `terminal' here
    @test !X.osc7_local_host("terminals")
end

@testset "colours: OSC 10 and 11 (terminal.c 10695-10752, 11256-11300)" begin
    empty!(CALLS)
    b = feed(terminal(), "\e]10;?\a\e]11;?\e\\")
    @test sent() == ["\e]10;rgb:0000/0000/0000\e\\", "\e]11;rgb:ffff/8080/4040\e\\"]
    feed(b, "\e]11;rgb:ff/80/00\a")
    @test calls() ==
        [(:ws_pixel_to_colour, 0xffff8000), (:sendPCE, b.object, X.NAME_background, MADE)]
    feed(b, "\e]10;rgb:1/2/3\a")
    @test calls() ==
        [(:ws_pixel_to_colour, 0xff112233), (:sendPCE, b.object, X.NAME_colour, MADE)]
    out = Ref(0x00000000)
    spec(s) = X.parse_rgb_spec(ucs(s), out) ? out[] : nothing
    @test spec("rgb:fff/800/000") == 0xffff8000
    @test spec("rgb:FFFF/8000/0000") == 0xffff8000
    @test all(
        s -> spec(s) === nothing,
        ("#ffffff", "rgb:1/2", "rgb:1/2/3/4", "rgb:/1/2", "rgb:12345/1/1")
    )
end

# the tests of terminal_osc52 (tests/test_terminal_osc.pl of 11.0.4); "aGVsbG8=" is hello
@testset "the clipboard: OSC 52 (terminal.c 11757-11905 of 11.0.4)" begin
    define_function(:CurrentDisplay, o -> X.NAME_display)
    CLASSVAR[X.rawptr(X.NAME_clipboardWrite)] = X.ON
    "What a new terminal sent to the display for `s`, the text of it, and its first row."
    function osc52(s)
        empty!(CALLS)
        texts()
        b = feed(terminal(), s)
        said_ = [c[3:end] for c in calls() if c[1] == :sendPCE && c[3] == X.NAME_selection]
        return ([c[2] for c in said_], texts(), row(b, 0), b.cmdstat == X.CMD_INITIAL)
    end
    set(where_...) = (collect(where_), ["hello"], "", true)
    unset = ([], String[], "", true)
    @test osc52("\e]52;c;aGVsbG8=\a") == set(X.NAME_clipboard)
    @test osc52("\e]52;c;aGVsbG8=\e\\") == set(X.NAME_clipboard)
    @test osc52("\e]52;;aGVsbG8\e\\") == set(X.NAME_clipboard)       # no targets; no padding
    @test osc52("\e]52;p;aGVsbG8=\e\\") == set(X.NAME_primary)
    @test osc52("\e]52;s;aGVsbG8=\e\\") == set(X.NAME_primary)
    @test osc52("\e]52;pc;aGVsbG8=\e\\") == set(X.NAME_clipboard, X.NAME_primary)
    @test osc52("\e]52;q0;aGVsbG8=\e\\") == unset                   # targets that set nothing
    @test osc52("\e]52;c;w6kg4pyT\e\\")[2] == ["\u00e9 \u2713"]
    @test osc52("\e]52;c;" * "eHh4"^5000 * "\e\\")[2:4] == (["x"^15000], "", true)
    @test osc52("\e]52;c;not*base64\e\\") == unset
    @test osc52("\e]52;c;aGVs=G8\e\\") == unset                      # only padding after padding
    @test osc52("\e]52;c;?\e\\") == unset                           # refused
    @test osc52("\e]52;c;\e\\") == unset
    @test osc52("\e]52;c;aGV\exsbG8=\e\\") == unset                  # an ESC that starts no ST
    @test osc52("\e]52;c;aGV\u00e9sbG8=\a") == unset
    @test osc52("\e]52;c;aGVsbG8=\aafter")[3] == "after"
    CLASSVAR[X.rawptr(X.NAME_clipboardWrite)] = X.OFF
    @test osc52("\e]52;c;aGVsbG8=\a") == unset
    delete!(CLASSVAR, X.rawptr(X.NAME_clipboardWrite))
end

@testset "hyperlinks: OSC 8 (terminal.c 10285-10391, 11235-11250)" begin
    b = feed(terminal(), "\e]8;id=1;http://a\e\\x\e[0;1my\e]8;;\e\\z")
    tl = b.lines[1]
    @test [tc.flags.link for tc in tl.text[1:3]] == [true, true, false]
    hr = tl.links
    @test (hr.link, hr.start, hr.length, hr.autolink, hr.next) ==
        (ucs("http://a"), 0, 2, false, nothing)
    @test b.link_url === nothing
    b = feed(terminal(), "\e]8;;u\a" * "abcdefghijkl")        # over the end of the row
    first_, second = b.lines[1].links, b.lines[2].links
    @test (first_.length, second.length) == (10, 2)
    b.armed_href = second
    @test X.rlc_href_armed(b, 0, first_)
    @test X.rlc_href_armed(b, 1, second)
    b.lines[1].softreturn = false
    @test !X.rlc_href_armed(b, 0, first_)
    @test feed(terminal(), "\e]8;bad\ax").lines[1].links === nothing
end

@testset "prompt marks: OSC 133 as sent (terminal.c 11099-11106, 11295-11309)" begin
    empty!(CALLS)
    b = feed(
        terminal(), "\e]133;A\a\e]133;A;k=s\a\e]133;B\a\e]133;C\a\e]133;D;0\a\e]133;Z\a"
    )
    @test said() == [
        (b.object, X.NAME_promptMark, X.NAME_prompt, X.OFF),
        (b.object, X.NAME_promptMark, X.NAME_prompt, X.ON),
        (b.object, X.NAME_promptMark, X.NAME_input, X.OFF),
        (b.object, X.NAME_promptMark, X.NAME_output, X.OFF),
        (b.object, X.NAME_promptMark, X.NAME_end, X.OFF)
    ]
    @test [X.osc133_kind(ucs(s)) for s in ("A", "A;k=s", "A;aid=1;k=c", "A;k", "k=s")] ==
        [0, Int('s'), Int('c'), 0, 0]
end

NEW[] =
    (class, args...) -> bare(
        X.TerminalBlock, class; anchors=X.rlc_new_anchors(), folded=X.OFF, running=X.OFF
    )
@testset "prompt marks: the blocks they build (terminal.c 11077-11216)" begin
    empty!(BLOCKS)
    b = terminal(; blocks=chain())
    mark(b, kind, more=X.OFF) = X.promptMarkTerminalImage(b.object, kind, more)
    @test mark(b, X.NAME_prompt)
    feed(b, "?- ")
    @test mark(b, X.NAME_input)
    @test (b.input_active, b.prompt_marks, b.input_line, b.input_char) == (true, true, 0, 3)
    feed(b, "a.\r\n")
    @test mark(b, X.NAME_output)
    a = BLOCKS[1].anchors
    @test (a.prompt_line, a.prompt_char, a.input_line, a.input_char) == (0, 0, 0, 3)
    @test (a.output_line, a.output_char, a.end_line) == (1, 0, -1)
    @test (X.isOn(BLOCKS[1].running), b.input_active) == (true, false)
    feed(b, "yes\r\n")
    @test mark(b, X.NAME_end)
    @test ((a.end_line, a.end_char), X.isOn(BLOCKS[1].running)) == ((2, 0), false)
    @test mark(b, X.NAME_prompt)
    @test (length(BLOCKS), BLOCKS[2].anchors.prompt_line, b.next_block_id) == (2, 2, 2)
    feed(b, "\r\n")
    @test mark(b, X.NAME_prompt)                              # the same prompt, drawn again
    @test (length(BLOCKS), BLOCKS[2].anchors.prompt_line) == (2, 3)

    # a command of two lines
    empty!(BLOCKS)
    b = terminal(; blocks=chain())
    mark(b, X.NAME_prompt)
    feed(b, "?- ")
    mark(b, X.NAME_input)
    feed(b, "a,\r\n")
    mark(b, X.NAME_output)
    mark(b, X.NAME_end)
    mark(b, X.NAME_prompt, X.ON)
    a = BLOCKS[1].anchors
    @test (length(BLOCKS), a.continued, a.output_line, a.end_line) == (1, true, -1, -1)
    feed(b, "|  ")
    mark(b, X.NAME_input)
    @test (a.input_line, a.input_char, a.cont_char, b.input_line) == (0, 3, 3, 1)

    # nothing on the alternate screen
    feed(b, "\e[?1049h")
    b.prompt_marks = false
    @test mark(b, X.NAME_prompt)
    @test (length(BLOCKS), b.prompt_marks) == (1, false)
end

@testset "blocks and the lines they name (terminal.c 11024-11041)" begin
    b = feed(terminal(), FIVE)
    function alive(; kw...)
        a = X.rlc_new_anchors()
        for (field, line) in kw
            setproperty!(a, field, line)
        end
        return X.block_alive(b, bare(X.TerminalBlock, Other_; anchors=a))
    end
    @test alive(; prompt_line=0)
    @test !alive()
    @test !alive(; prompt_line=7)                             # not a line of the buffer
    @test alive(; prompt_line=0, end_line=4)
    @test !alive(; prompt_line=0, end_line=7)                 # it lost its end
    @test !X.block_alive(b, bare(X.TerminalBlock, Other_; anchors=nothing))
end

@testset "bytes of the client (terminal.c 11854-11904)" begin
    b = terminal()
    client(bytes) = X.processClientOutputTerminalImage(b.object, bytes, length(bytes))
    @test client(UInt8['a', 0xc3])
    @test (row(b, 0), b.incomplete_cnt) == ("a", 1)
    @test client(UInt8[0xa9, 'b'])                            # the rest of é
    @test (row(b, 0), b.incomplete_cnt) == ("aéb", 0)
    @test client(UInt8[0xff])                                 # no UTF-8: the byte itself
    @test row(b, 0) == "aébÿ"
    @test !client(UInt8[])                                    # end of file
end

@testset "a text that is too long comes out (terminal.c 11457-11487)" begin
    b = feed(terminal(; width=80, height=100), "\e]0;" * repeat("a", 4095) * "b")
    @test (b.cmdstat, b.link_len) == (X.CMD_INITIAL, 4095)
    @test b.last_char == Int('a')                             # C drops the character that did not fit
end

# from here on the pty has a program
const PID = Ref(0)
replace_function(:rlc_foreground_process, (args...) -> PID[])
replace_function(:startTimer)
@testset "the program that has the terminal (terminal.c rlc_foreground_command to rlc_expect_foreground_change)" begin
    b = terminal()
    ti = b.object
    empty!(CALLS)
    @test X.getForegroundCommandTerminalImage(ti) === nothing
    @test X.checkForegroundTerminalImage(ti) && said() == []  # there was none and there is none
    PID[] = getpid()
    @test X.checkForegroundTerminalImage(ti) && said() == [(ti, X.NAME_foregroundChanged)]
    @test X.checkForegroundTerminalImage(ti) && said() == []  # told once
    if Sys.islinux()
        X.getForegroundCommandTerminalImage(ti)
        @test texts()[end] == readchomp("/proc/self/comm")
    end
    if !Sys.iswindows()
        X.GD.ClassTimer = X.GD.ClassMessage = Other_          # what newObject() gets here
        TIMER = bare(X.PceTimer, Other_)
        NEW[] = (class, args...) -> TIMER
        ti.foreground_timer = X.NIL
        X.rlc_expect_foreground_change(b)
        @test ti.foreground_timer == TIMER &&
            said(:startTimer) == [(TIMER, X.NAME_once, X.DEFAULT)]
        X.rlc_expect_foreground_change(b)
        @test length(said(:startTimer)) == 1                  # the same timer again
        NEW[] = (class, args...) -> bare(X.Graphical, class)
    end
    ti.data = nothing                                         # after ->unlink
    @test X.checkForegroundTerminalImage(ti) &&
        X.getForegroundCommandTerminalImage(ti) === nothing
    @test X.foregroundChangedTerminalImage(ti)
end
