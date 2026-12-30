# ORIGINAL: txt/terminal.c, the parts that need no window: cells and columns, clusters, keys, mouse reports, the walk over the
# lines. Expected values are worked out from the C, whose lines are named. What the later parts of the port define (rlc_send() and
# the state of the client) is a stand-in here.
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
const OWNED = Ref(false)
define_function(:rlc_client_owns_terminal, b -> OWNED[])
define_function(:rlc_selection_on_input, b -> false)
define_function(:rlc_has_selection, b -> false)
define_function(:rlc_request_redraw, b -> nothing)
define_function(:hostWcWidth, c -> 1)
const TEXT_ = Ref("")
define_function(:UTF8ToName, s -> (TEXT_[]=s; nothing))
define_function(:UTF8ToString, s -> (TEXT_[]=s; nothing))
replace_function(:typed_char, nothing)
replace_function(:typedKeyBinding, false)
replace_function(:getFunctionKeyBinding, nothing)

cell(c, width) = X.text_char_terminal(UInt32(c), X.text_flags(X.TF_DEFAULT; width=width))
"A line of the ring with these characters: a wide one takes two cells, a combining one is a cell without a column."
function line(s; kw...)
    text = X.text_char_terminal[]
    for c in s
        w = X.uchar_display_width(UInt32(c))
        push!(text, cell(c, w))
        w == 2 && push!(text, cell(0, 0))
    end
    return X.rlc_text_line(; text=text, size=length(text), kw...)
end
buffer(lines...; kw...) = X.rlc_data(;
    magic=X.RLC_MAGIC, lines=collect(X.rlc_text_line, lines), height=length(lines),
    last=length(lines) - 1, width=80, window_size=24, cw=8.0, ch=16, kw...
)
image(b; h=100) = bare(
    X.TerminalImage, Graphical_;
    data=b, focus_function=X.NIL, area=area(0, 0, 400, h), device=X.NIL
)
ucs(s) = UInt32[UInt32.(collect(s)); 0]

# a, e with an accent of its own, a wide character, b: six cells, five columns
const MIXED = "ae\u0301日b"

@testset "the flags of a cell (terminal.h 78-101)" begin
    zero_ = X.text_flags(0x00000000)
    @test X.TF_DEFAULT.raw == 0xffffff00
    @test (X.TF_DEFAULT.width, X.TF_DEFAULT.fg, X.TF_DEFAULT.bg) == (0, 4095, 4095)
    @test X.text_flags(zero_; width=2).raw == 0x2
    @test X.text_flags(zero_; bold=true).raw == 0x4
    @test X.text_flags(zero_; underline=true).raw == 0x8
    @test X.text_flags(zero_; inverse=true).raw == 0x10
    @test X.text_flags(zero_; link=true).raw == 0x20
    @test X.text_flags(zero_; strike=true).raw == 0x40
    @test X.text_flags(zero_; italic=true).raw == 0x80
    @test X.text_flags(zero_; fg=1).raw == 0x100
    @test X.text_flags(zero_; bg=1).raw == 0x100000
    c = X.with_flags(cell('a', 1); link=true, fg=7)
    @test (c.code, c.flags.width, c.flags.link, c.flags.fg, c.flags.bg) ==
        (0x61, 1, true, 7, 4095)
end

@testset "a line is a record, its assignment copies the fields" begin
    from = line("ab"; softreturn=true, line_no=3, eol_erased=true, fold_head=true)
    to = X.rlc_text_line(; line_no=9, folded=true)
    X.copy_text_line!(to, from)
    @test to.text === from.text
    @test all(getfield(to, f) === getfield(from, f) for f in fieldnames(X.rlc_text_line))
end

@testset "the ring (terminal.c 88-90, 148)" begin
    b = buffer(line(""), line(""), line(""), line(""))
    @test [X.NextLine(b, i) for i in 0:3] == [1, 2, 3, 0]
    @test [X.PrevLine(b, i) for i in 0:3] == [3, 0, 1, 2]
    @test [X.Bounds(v, 0, 5) for v in (-1, 3, 6)] == [0, 3, 5]
    @test X.LINE_CELL_CAPACITY(b) == 241
end

@testset "cells and columns (terminal.c 167-267)" begin
    tl = line(MIXED)
    @test tl.size == 6
    @test [X.tc_display_width(c) for c in tl.text] == [1, 1, 0, 1, 1, 1]
    @test [X.rlc_vcol_to_cell(tl, v) for v in (0, 1, 2, 3, 4, 5, 7)] ==
        [0, 1, 3, 4, 5, 6, 8]
    @test [X.rlc_cell_to_vcol(tl, c) for c in (0, 1, 2, 3, 4, 5, 6, 8)] ==
        [0, 1, 2, 2, 3, 4, 5, 7]
    empty_ = X.rlc_text_line()
    @test X.rlc_vcol_to_cell(empty_, 4) == 4
    @test X.rlc_cell_to_vcol(empty_, 4) == 4
end

@testset "clusters (terminal.c 273-328)" begin
    tl = line(MIXED)
    @test [X.rlc_snap_start(tl, c) for c in 0:6] == [0, 1, 1, 3, 3, 5, 6]
    @test [X.rlc_snap_end(tl, c) for c in 0:6] == [0, 1, 3, 3, 5, 5, 6]
    @test [X.rlc_cluster_next(tl, c) for c in (0, 1, 3, 5, 6)] == [1, 3, 5, 6, 6]
    @test [X.rlc_cluster_prev(tl, c) for c in 0:6] == [0, 0, 0, 1, 1, 3, 5]
    empty_ = X.rlc_text_line()
    @test (X.rlc_snap_start(empty_, 3), X.rlc_snap_end(empty_, 3)) == (3, 3)
    @test (X.rlc_cluster_next(empty_, 3), X.rlc_cluster_prev(empty_, 3)) == (3, 0)
end

@testset "the notches of the wheel (terminal.c 743-762)" begin
    notches = Ref(9)
    turn(rot) = (ev=event(X.NAME_wheel); ev.rotation=rot; X.rlc_wheel_notches(ev, notches))
    @test !turn(X.NIL)
    @test turn(int(30)) && notches[] == 2
    @test turn(int(-15)) && notches[] == -1
    @test turn(int(7)) && notches[] == 1
    @test turn(int(-7)) && notches[] == -1
    @test !turn(int(0)) && notches[] == 0
end

@testset "the wheel on the alternate screen (terminal.c 774-795)" begin
    b = buffer(line(""); alt_scroll=true)
    ti = image(b)
    ev = event(X.NAME_wheel; buttons=0)
    ev.rotation = int(15)
    @test !X.rlc_alt_scroll(ti, ev)                          # the normal screen is up
    b.saved.lines = X.rlc_text_line[]
    @test X.rlc_alt_scroll(ti, ev)
    @test sent() == ["\e[A", "\e[A", "\e[A"]
    b.app_escape = true
    ev.rotation = int(-30)
    @test X.rlc_alt_scroll(ti, ev)
    @test sent() == fill("\eOB", 6)
    ev.buttons = int(X.BUTTON_shift)
    @test !X.rlc_alt_scroll(ti, ev)
    @test isempty(sent())
end

@testset "one mouse report in the four encodings (terminal.c 903-940)" begin
    b = buffer(line(""))
    b.mouse_encoding = 1006
    X.rlc_mouse_report(b, 0, 4, 2, false)
    X.rlc_mouse_report(b, 2, 4, 2, true)
    @test sent() == ["\e[<0;5;3M", "\e[<2;5;3m"]
    b.mouse_encoding = 1015
    X.rlc_mouse_report(b, 0, 4, 2, false)
    X.rlc_mouse_report(b, 16, 4, 2, true)                    # which button came up is not said: 16|3, +32
    @test sent() == ["\e[32;5;3M", "\e[51;5;3M"]
    b.mouse_encoding = 1005
    X.rlc_mouse_report(b, 0, 200, 2, false)
    @test sent() == ["\e[M é#"]
    b.mouse_encoding = 0
    X.rlc_mouse_report(b, 0, 4, 2, false)
    X.rlc_mouse_report(b, 0, 223, 2, false)                  # past what a byte can hold
    X.rlc_mouse_report(b, 0, 222, 2, false)
    @test SENT == [UInt8[27, 91, 77, 32, 37, 35], UInt8[27, 91, 77, 32, 255, 35]]
    empty!(SENT)
end

@testset "which mouse events the application gets (terminal.c 966-1014)" begin
    b = buffer(line(""); mouse_encoding=1006)
    ti = image(b)
    AT[] = (40, 20)                                          # column (40-8)/8, row 20/16
    down, up = event(X.NAME_msLeftDown; buttons=0), event(X.NAME_msLeftUp; buttons=0)
    drag, move = event(X.NAME_msLeftDrag; buttons=0), event(X.NAME_locMove; buttons=0)
    @test !X.rlc_mouse_event(ti, down)                       # it did not ask
    b.mouse_tracking = 9
    b.sel_anchored = true
    b.sel_end_char = 1
    @test X.rlc_mouse_event(ti, down)
    @test !b.sel_anchored && b.sel_end_char == 0             # the press drops our selection (11.0.4: 7878165cc)
    @test !X.rlc_mouse_event(ti, up)
    @test sent() == ["\e[<0;5;2M"]
    b.mouse_tracking = 1000
    @test X.rlc_mouse_event(ti, up)
    @test !X.rlc_mouse_event(ti, drag)
    @test sent() == ["\e[<0;5;2m"]
    b.mouse_tracking = 1002
    @test !X.rlc_mouse_event(ti, move)
    @test X.rlc_mouse_event(ti, drag)                        # still in the cell of the last report
    @test isempty(sent())
    AT[] = (48, 20)
    @test X.rlc_mouse_event(ti, drag)
    @test sent() == ["\e[<32;6;2M"]
    b.mouse_tracking = 1003
    AT[] = (0, 0)                                            # in the margin: column 0
    @test X.rlc_mouse_event(ti, move)
    @test sent() == ["\e[<35;1;1M"]
    @test X.rlc_mouse_event(
        ti, event(X.NAME_msRightDown; buttons=X.BUTTON_control | X.BUTTON_meta)
    )
    @test sent() == ["\e[<26;1;1M"]
    @test !X.rlc_mouse_event(ti, event(X.NAME_msLeftDown; buttons=X.BUTTON_shift))
    @test !X.rlc_mouse_event(ti, event(X.NAME_keyboard; buttons=0))
    wheel = event(X.NAME_wheel; buttons=0)
    wheel.rotation = int(-30)
    @test X.rlc_mouse_event(ti, wheel)
    @test sent() == ["\e[<65;1;1M", "\e[<65;1;1M"]
end

@testset "how far a drag scrolls (terminal.c 1083-1102)" begin
    b = buffer(line(""))
    ti = image(b)
    @test [X.rlc_drag_scroll_lines(ti, y) for y in (-1, -17, 0, 99, 100, 132)] ==
        [-1, -2, 0, 0, 1, 3]
    b.window_size = 2
    @test [X.rlc_drag_scroll_lines(ti, y) for y in (-200, 300)] == [-2, 2]
    b.saved.lines = X.rlc_text_line[]
    @test X.rlc_drag_scroll_lines(ti, -1) == 0
end

@testset "the sequences of keys (terminal.c 1369-1483)" begin
    @test [
        X.function_key_number(n) for n in (X.NAME_f1, X.NAME_f12, X.NAME_f24, X.NAME_pageUp)
    ] == [1, 12, 24, 0]
    @test X.final_seq(Int('A'), 0, false) == "\e[A"
    @test X.final_seq(Int('A'), 0, true) == "\eOA"
    @test X.final_seq(Int('A'), 5, true) == "\e[1;5A"
    @test X.tilde_seq(3, 0) == "\e[3~"
    @test X.tilde_seq(5, 2) == "\e[5;2~"
    @test [X.shifted_modifier(m) for m in (0, 2, 5)] == [2, 2, 6]
    modifier(bts) = X.xterm_modifier(event(X.NAME_f1; buttons=bts))
    @test modifier(0) == 0
    @test modifier(X.BUTTON_shift) == 2
    @test modifier(X.BUTTON_meta) == 3
    @test modifier(X.BUTTON_control) == 5
    @test modifier(X.BUTTON_shift | X.BUTTON_meta | X.BUTTON_control) == 8
end

@testset "which keys belong to the client (terminal.c 1411-1424)" begin
    b = buffer(line(""))
    ti = image(b)
    owns(id, bts=0) = X.clientOwnsKeyTerminalImage(ti, event(id; buttons=bts))
    @test !owns(int(3)) && !owns(X.NAME_pageUp)
    OWNED[] = true
    @test owns(int(3)) && owns(X.NAME_f5) && owns(X.NAME_pageDown)
    @test !owns(int(97)) && !owns(X.NAME_pageUp, X.BUTTON_shift)
    OWNED[] = false
    b.saved.lines = X.rlc_text_line[]
    @test owns(X.NAME_pageUp) && !owns(int(3))
end

@testset "->typed (terminal.c 1485-1655)" begin
    b = buffer(line(""))
    ti = image(b)
    SEND[] = (args...) -> false                              # ->delete_selection has nothing to delete
    typed(id, bts=0) = (calls(); X.typedTerminalImage(ti, event(id; buttons=bts)); sent())
    @test typed(X.NAME_cursorUp) == ["\e[A"]
    @test typed(X.NAME_cursorLeft, X.BUTTON_control) == ["\e[1;5D"]
    @test typed(X.NAME_f1) == ["\eOP"]
    @test typed(X.NAME_f5) == ["\e[15~"]
    @test typed(X.NAME_f12) == ["\e[24~"]
    @test typed(X.NAME_f13) == ["\e[1;2P"]
    @test typed(X.NAME_f24) == ["\e[24;2~"]
    @test typed(X.NAME_DEL) == ["\e[3~"]
    @test typed(X.NAME_insert) == ["\e[2~"]
    @test typed(X.NAME_TAB, X.BUTTON_shift) == ["\e[Z"]
    @test typed(X.NAME_TAB, X.BUTTON_shift | X.BUTTON_control) == ["\e[1;6Z"]
    @test typed(int(Int('x')), X.BUTTON_meta) == ["\ex"]
    @test typed(int(Int(' ')), X.BUTTON_meta | X.BUTTON_control) == ["\e\0"]
    b.app_escape = true
    @test typed(X.NAME_end) == ["\eOF"]
    # a character goes through typed_char()
    char(id, bts=0) = (typed(id, bts); only(said(:typed_char))[2])
    @test char(int(Int('a'))) == Int('a')
    @test char(X.NAME_BS) == 127
    @test char(X.NAME_RET) == 13
    @test char(X.NAME_TAB) == 9
    @test char(X.NAME_ESC) == 27
    @test char(int(Int(' ')), X.BUTTON_control) == 0
    @test !X.typedTerminalImage(ti, event(X.NAME_msLeftUp; buttons=0))
    SEND[] = (args...) -> true
end

@testset "a place in the text and the start of a search (terminal.c 1939-1990)" begin
    pos = [X.rlc_pos(0, 0), X.rlc_pos(0, 1), X.rlc_pos(0, 3), X.rlc_pos(1, 0)]
    @test X.rlc_index_at(pos, 3, 0, 1) == 1
    @test X.rlc_index_at(pos, 3, 0, 2) == 2                  # the next one on the line
    @test X.rlc_index_at(pos, 3, 0, 4) == -1
    @test X.rlc_index_at(pos, 3, 1, 0) == 3
    @test X.rlc_index_at(pos, 2, 1, 0) == -1
    b = buffer(line(""))
    b.isearch.base_char = 3
    start(fwd, repeat) = X.rlc_isearch_start(b, pos, 3, fwd, repeat)
    @test (start(true, false), start(true, true), start(false, true)) == (2, 3, 1)
    b.isearch.base_line = 7                                  # scrolled out
    @test (start(true, false), start(false, false)) == (0, 3)
    @test (start(true, true), start(false, true)) == (0, 3)      # no step of a repeat: terminal.c:1977-1978
end

@testset "characters and columns (terminal.c 2727-2759)" begin
    @test all(
        X.not_a_character(UInt32(c)) for
        c in (0xD800, 0xDFFF, 0xFDD0, 0xFDEF, 0xFFFE, 0x1FFFF, 0x110000)
    )
    @test !any(
        X.not_a_character(UInt32(c)) for
        c in (0x41, 0xD7FF, 0xE000, 0xFDF0, 0xFFFD, 0x10FFFD)
    )
    b = buffer(line(""))
    ti = image(b)
    width(c) = X.valInt(X.getCwidthTerminalImage(ti, int(Int(c))))
    @test (width('a'), width('日'), width(0x301)) == (1, 2, 0)
    @test X.getCwidthTerminalImage(ti, int(0xffff % Int)) === nothing
    b.cw = 0.0
    @test X.getCwidthTerminalImage(ti, int(Int('a'))) === nothing
end

@testset "a paste between its brackets (terminal.c 2775-2790)" begin
    b = buffer(line(""))
    @test X.rlc_send_pasted(b, "ab", 2)
    b.bracketed_paste_mode = true
    @test X.rlc_send_pasted(b, "ab", 2)
    @test sent() == ["ab", "\e[200~", "ab", "\e[201~"]
    b.bracketed_paste_mode = false
    pasted(s) = (X.rlc_send_pasted(b, s, ncodeunits(s)); only(sent()))
    @test pasted("a\r\nb\nc\rd\r\n") == "a\rb\rc\rd\r"      # each line break is one CR
    @test pasted("\ta\e[201~é\x03\x7f\x1fb\n") == "\ta[201~éb\r"
end

@testset "the marks of a new block (terminal.c 3477-3491)" begin
    a = X.rlc_new_anchors()
    @test all(
        getfield(a, f) == (f in (:continued, :hidden_lines) ? 0 : -1) for
        f in fieldnames(X.rlc_anchors)
    )
end

@testset "the tables (terminal.c 4042-4596)" begin
    d = X.terminal_image_decls
    @test (d.nvar, d.nsend, d.nget, d.nclassvars, d.term_arity) ==
        (38, Sys.iswindows() ? 47 : 46, 25, 24, 2)
    colours = d.class_variables[end]
    @test colours.name == X.NAME_ansiColours
    @test startswith(colours.value, "vector(colour(ansi_black),colour(ansi_red),")
    @test endswith(colours.value, ",colour(ansi_bright_cyan),colour(ansi_bright_white))")
    @test count("colour(", colours.value) == 16
    t = X.terminal_block_decls
    @test (t.nvar, t.nsend, t.nget, t.nclassvars, t.term_arity) == (5, 9, 5, 0, 1)
end

@testset "texts that end with 0 (terminal.c 4634-4708)" begin
    @test (X.ucslen(ucs("")), X.ucslen(ucs("añ日"))) == (0, 3)
    to = fill(UInt32(7), 5)
    X.ucscpy(to, ucs("ab"))
    @test to == UInt32[97, 98, 0, 7, 7]
    @test X.ucscmp(ucs("ab"), ucs("ab")) == 0
    @test X.ucscmp(ucs("ab"), ucs("ac")) == -1
    @test X.ucscmp(ucs("ab"), ucs("a")) == 98
    X.TCHAR2Name(ucs("añ日"))
    @test TEXT_[] == "añ日"
    X.TCHAR2Name(ucs("a"^5000))                              # cut 8 bytes before the end of 4 * 1024
    @test TEXT_[] == "a"^4088
    X.TCHAR2String(ucs("a"^5000))
    @test TEXT_[] == "a"^5000
    X.TCHAR2String(@view ucs("añ日")[2:end])
    @test TEXT_[] == "ñ日"
end

@testset "from pixels to a cell (terminal.c 4872-4911)" begin
    b = buffer(line(MIXED))
    function at(x)
        l, c = Ref(9), Ref(9)
        X.rlc_translate_mouse(b, x, 5, l, c)
        return (l[], c[])
    end
    # the margin is one cell of 8 pixels
    @test [at(x) for x in (8, 15, 16, 24, 32, 40, 48, 300)] ==
        [(0, 0), (0, 0), (0, 1), (0, 3), (0, 4), (0, 5), (0, 6), (0, 6)]
    @test at(0) == (0, 0)
end

@testset "over the lines of the ring (terminal.c 4793-4796, 4946-4985)" begin
    b = buffer(line("ab"; softreturn=true), line("c"), line("d"))
    @test [X.rlc_logical_start(b, l) for l in 0:2] == [0, 0, 2]
    @test X.rlc_cluster_distance(b, 0, 0, 0, 2) == 2
    @test X.rlc_cluster_distance(b, 0, 0, 1, 1) == 3         # a soft wrap costs nothing
    @test X.rlc_cluster_distance(b, 0, 0, 2, 1) == 5         # the newline costs a step
    @test X.rlc_cluster_distance(b, 0, 1, 0, 1) == 0
    @test X.rlc_cluster_distance(b, 2, 0, 0, 0) == 1         # stops at the end of the buffer
    @test X.rlc_cluster_distance(buffer(line(MIXED)), 0, 0, 0, 6) == 4
    X.rlc_changed_line(b, 1, X.CHG_CLEAR)                    # one bit in C
    @test !b.lines[2].changed
    X.rlc_changed_line(b, 1, X.CHG_CHANGED)
    @test b.lines[2].changed
    X.rlc_changed_line(b, 1, 0)
    @test b.lines[2].changed
end

# test_terminal.pl of 11.0.4 (7878165cc): shift_double_click_selects_a_word, a_reported_press_drops_our_selection
@testset "Shift and the left button (terminal.c 1350-1370 of 11.0.4)" begin
    for (f, answer) in (
        (:mapWheelMouseEvent, false), (:isPopupEvent, false),
        (:endIsearchTerminalImage, true),
        (:rlc_fold_at_gutter, nothing), (:stopDragScrollTerminalImage, true),
        (:rlc_caret_to_selection_end, true)
    )
        define_function(f, (args...) -> answer)
    end
    foreach(
        f -> replace_function(f, nothing),
        (
            :rlc_extend_selection,
            :rlc_start_selection,
            :rlc_word_selection,
            :rlc_line_selection
        )
    )
    b = buffer(line(""))
    ti = image(b)
    function press(buttons, click)
        CLICK[] = click
        calls()
        ev = event(X.NAME_msLeftDown; buttons=buttons)
        ev.window = X.NIL
        @test X.eventTerminalImage(ti, ev)
        return first.(calls())
    end
    @test press(X.BUTTON_shift, X.NAME_single) == [:rlc_start_selection]     # nothing to extend
    b.sel_anchored = true
    @test press(X.BUTTON_shift, X.NAME_single) == [:rlc_extend_selection]
    @test press(X.BUTTON_shift, X.NAME_double) == [:rlc_extend_selection]
    @test press(0, X.NAME_double) == [:rlc_word_selection]
    b.mouse_tracking = 1000                                                  # an application takes the mouse
    @test press(X.BUTTON_shift, X.NAME_single) == [:rlc_extend_selection]
    @test press(X.BUTTON_shift, X.NAME_double) == [:rlc_word_selection]
    @test press(X.BUTTON_shift, X.NAME_triple) == [:rlc_line_selection]
    CLICK[] = X.NAME_single
end
