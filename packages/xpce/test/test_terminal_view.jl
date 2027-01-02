# ORIGINAL: txt/terminal.c 4988-8975, what needs no window: the ring of lines, folding, the order of the selection, matches,
# links, the palette, the arithmetic of the view, rlc_resize(). Expected values are worked out from the C, whose lines are named.
# What the later parts of the port define is a stand-in here, as are the functions that draw.
include("bare_events.jl")

const SENT = Vector{UInt8}[]
define_function(:rlc_send, function (b, buffer, count)
    push!(SENT, Vector{UInt8}(buffer)[1:count])
    return count
end)
"How often the client got which sequence since the last question."
function sent()
    all_ = [String(copy(s)) for s in SENT]
    empty!(SENT)
    return isempty(all_) ? nothing : (length(all_), only(unique(all_)))
end

"A string object with this text."
str(s) = bare(
    X.StringObj, Other_;
    data=X.PceString(length(s), true, false, 0, UInt32.(collect(s)))
)
text_of(s) = String([Char(X.str_fetch(s.data, i)) for i in 0:(s.data.s_size - 1)])
define_function(:TCHAR2String, t -> str(Char.(t[1:(end - 1)])))
define_function(:tisalnum, (table, c) -> X.iswalnum(c))
define_function(:hostWcWidth, c -> 1)

# what the parts after line 8975 define: rlc_add_link() as at 10271-10285, the others only note the call
define_function(
    :rlc_add_link, function (tl, link, start, len, autolink)
        tl.links = X.href(copy(link), start, len, autolink, tl.links)
        return tl.links
    end
)
define_function(:rlc_check_links, tl -> nothing)
define_function(:rlc_init_tabs, b -> nothing)
define_function(:rlc_href_armed, (b, line, hr) -> false)
for f in (:rlc_expire_blocks, :rlc_erase_display, :rlc_save_screen, :rlc_restore_screen)
    replace_function(f, nothing)
end

# drawing
for f in (
    :changedEntireImageGraphical, :changedImageGraphical, :rlc_place_caret, :r_fill,
    :s_print_utf8_scaled
)
    replace_function(f)
end
define_function(:r_underline, (args...) -> nothing)
const GLYPH = Ref(8.0)
define_function(:c_width, (c, font) -> GLYPH[])
define_function(:text_caret_style, font -> X.NAME_block)
const CARET = Ref((0.0, 16.0))
define_function(:text_caret_area, function (style, x, y, w, h, b, ax, ay, aw, ah)
    ay[], ah[] = CARET[]
    return nothing
end)

# a pattern that matches `www.` and letters
const FOUND_ = Ref((0, 0))
const SEARCHES = Ref(0)
define_function(
    :search_ucs_regex,
    function (re, text, len, from)
        SEARCHES[] += 1
        m = match(r"www\.[a-z]+", String(Char.(text[(from + 1):len])))
        m === nothing && return false
        FOUND_[] = (from + m.offset - 1, from + m.offset - 1 + length(m.match))
        return true
    end
)
define_function(:regex_register, function (re, n, from, to)
    n == 0 || return false
    from[], to[] = FOUND_[]
    return true
end)
X.GD.ClassTuple = bareclass(40, 41)

cell(c, width) = X.text_char_terminal(UInt32(c), X.text_flags(X.TF_DEFAULT; width=width))
"A line of the ring with these characters: a wide one takes two cells, a combining one is a cell without a column."
function line(s; kw...)
    text = X.text_char_terminal[]
    for c in s
        w = X.uchar_display_width(UInt32(c))
        push!(text, cell(c, w))
        w == 2 && push!(text, cell(0, 0))
    end
    return X.rlc_text_line(; text=text, size=length(text), adjusted=true, kw...)
end
soft(s; kw...) = line(s; softreturn=true, kw...)
@testset "which lines a repaint has painted (terminal.c rlc_line_painted)" begin
    painted(lt, lb; full=true, ay=0, ah=100) =
        X.rlc_line_painted(lt, lb, 0, 40, full, ay, ah)
    @test painted(0, 16) && painted(16, 32; ay=16, ah=16)
    @test !painted(0, 16; ay=1) && !painted(16, 32; ay=0, ah=31) &&
        !painted(0, 16; full=false)
    @test painted(32, 48; ay=30, ah=10)                       # the last row sticks out of the terminal
    @test painted(48, 64; full=false, ah=0)                   # below it: nothing to paint
end

"A terminal with these lines in the first slots of a ring of `height`."
function terminal(lines...; height=length(lines), kw...)
    ring = collect(X.rlc_text_line, lines)
    while length(ring) < height
        push!(ring, X.rlc_text_line(; adjusted=true))
    end
    b = X.rlc_data(;
        magic=X.RLC_MAGIC, lines=ring, height=height, last=length(lines) - 1, width=80,
        window_size=24, cw=8.0, ch=16, cb=12, kw...
    )
    N = X.NIL
    b.object = bare(
        X.TerminalImage, Graphical_;
        data=b, area=area(0, 0, 400, 300), device=N, font=N, syntax=N, focus_function=N,
        search_string=N, selection_string=N, search_word=X.OFF, exact_case=X.ON,
        auto_links=N,
        armed_fold=X.OFF, blocks=N, scroll_bar=N, hover_message=N, hover_link=N
    )
    return b
end
ucs(s) = UInt32[UInt32.(collect(s)); 0]
"The text of a slot of the ring."
function at(b, i)
    tl = b.lines[i + 1]
    return if tl.text === nothing
        nothing
    else
        String([Char(c.code) for c in tl.text[1:(tl.size)]])
    end
end
"The slots from the first line to the last, each with its text and whether it goes on in the next."
function rows(b)
    out = Tuple{Int, Union{Nothing, String}, Bool}[]
    i = b.first
    while true
        push!(out, (i, at(b, i), b.lines[i + 1].softreturn))
        i == b.last && return out
        i = X.NextLine(b, i)
    end
end
selection(b) = (b.sel_start_line, b.sel_start_char, b.sel_end_line, b.sel_end_char)
function select!(b, sl, sc, el, ec)
    b.sel_start_line, b.sel_start_char, b.sel_end_line, b.sel_end_char = sl, sc, el, ec
    return b
end
"The links of a line: start, length, target."
function links(tl)
    out = Tuple{Int, Int, String}[]
    hr = tl.links
    while hr !== nothing
        push!(out, (hr.start, hr.length, String(Char.(hr.link[1:(end - 1)]))))
        hr = hr.next
    end
    return out
end
"What `f` answers through this many `int *`."
function through(f, n, args...)
    refs = [Ref(-9) for _ in 1:n]
    ok = f(args..., refs...)
    return ok === false ? false : Tuple(r[] for r in refs)
end

const MIXED = "ae\u0301日b"

@testset "lines of a ring that has wrapped (terminal.c 5336-5346, 8475-8497)" begin
    b = terminal(line("c"), line("d"), line(""), line("a"), line("b"); first=3, last=1)
    @test [X.rlc_count_lines(b, 3, t) for t in (3, 4, 0, 1)] == [0, 1, 2, 3]
    @test (X.rlc_add_lines(b, 4, 2), X.rlc_add_lines(b, 0, -2), X.rlc_add_lines(b, 1, 0)) ==
        (1, 3, 1)
    @test X.rlc_between(b, 3, 1, 0)
    @test X.rlc_between(b, 3, 1, 1)
    @test !X.rlc_between(b, 3, 1, 2)
    @test !X.rlc_between(b, 4, 1, 3)
end

@testset "the selection in the order of the text (terminal.c 4747-4777, 5184-5198)" begin
    b = terminal(line("c"), line("d"), line(""), line("a"), line("b"); first=3, last=1)
    @test X.rlc_sel_lt(b, 4, 2, 0, 1)
    @test !X.rlc_sel_lt(b, 0, 1, 4, 2)
    @test X.rlc_sel_lt(b, 4, 1, 4, 2)
    @test !X.rlc_sel_lt(b, 4, 2, 4, 2)
    @test (X.rlc_min(b, 0, 4), X.rlc_max(b, 0, 4)) == (4, 0)
    select!(b, 0, 1, 4, 2)
    @test through(X.rlc_selection_range, 4, b) == (4, 2, 0, 1)
    select!(b, 4, 2, 0, 1)
    @test through(X.rlc_selection_range, 4, b) == (4, 2, 0, 1)
end

@testset "the text of a region (terminal.c 5522-5593)" begin
    b = terminal(soft("ab"), line("日c"), line("d"))
    read(args...) = X.rlc_read_from_window(b, args...)
    @test read(0, 1, 2, 1, "\r\n", 0) == ucs("b日c\r\nd")
    @test read(0, 0, 0, 99, "\n", 0) == ucs("ab")
    @test read(1, 0, 0, 0, "\n", 0) === nothing
    @test read(0, 2, 0, 1, "\n", 0) === nothing
    b = terminal(line("ab"), soft("> cd"), line("ef"))
    @test read(0, 0, 2, 2, "\n", 2) == ucs("ab\ncdef")       # a wrapped line has no prompt
    b = terminal(line("c"), line("a"), line("b"); first=1, last=0)
    @test read(1, 0, 0, 1, "\n", 0) == ucs("a\nb\nc")
end

@testset "the buffer as one text (terminal.c 5774-5862)" begin
    b = terminal(soft("ab"), line("日c"), line("d"))
    len, pos = Ref(0), Ref(X.rlc_pos[])
    text = X.rlc_buffer_text(b, len, pos)
    @test text == ucs("ab日c\nd")
    @test len[] == 6
    @test [(p.line, p.cell) for p in pos[]] ==
        [(0, 0), (0, 1), (1, 0), (1, 2), (1, 3), (2, 0), (2, 1)]
    @test X.rlc_pos_start(b, text, pos[], 6, 4) == X.rlc_pos(2, 0)
    @test X.rlc_pos_end(pos[], 4) == X.rlc_pos(1, 3)
    @test X.rlc_pos_start(b, text, pos[], 6, 6) == X.rlc_pos(2, 1)
end

@testset "finding a string (terminal.c 5870-5891, 6354-6380)" begin
    s = "abcABc abc"
    b = terminal(line(s))
    find(here, times, az=('a'), exact=true, word=false) =
        X.ucs_find(b, ucs(s), length(s), here, str("abc").data, times, az, exact, word)
    @test [find(0, n) for n in 1:3] == [0, 7, -1]
    @test (find(0, 1, 'z'), find(0, 2, 'z')) == (3, 10)
    @test [find(0, n, 'a', false) for n in 1:4] == [0, 3, 7, -1]
    @test find(0, 1, 'a', true, true) == 7
    @test (find(10, -1), find(10, -2), find(10, -3)) == (7, 0, -1)
    @test find(4, 0) == 4
    @test X.ucs_find(b, ucs("aaa"), 3, 0, str("aa").data, 2, 'a', true, false) == 1
end

@testset "the matches on the page (terminal.c 5914-6018)" begin
    b = terminal(line("foo x"), soft("a fo"), line("o foo"))
    spans = Vector{X.rlc_span}(undef, X.MAX_MATCH_SPANS)
    function matches(max=X.MAX_MATCH_SPANS)
        n = X.rlc_match_spans(b, spans, max)
        return [(s.line, s.from, s.to) for s in spans[1:n]]
    end
    @test isempty(matches())
    b.object.selection_string = str("foo")
    @test matches() == [(0, 0, 3), (1, 2, 4), (2, 0, 1), (2, 2, 5)]
    @test matches(2) == [(0, 0, 3), (1, 2, 4)]
    b.window_start = 2                 # its logical line starts above the page
    @test matches() == [(1, 2, 4), (2, 0, 1), (2, 2, 5)]
    b.window_start = 0
    b.window_size = 2                  # ... and ends below it
    @test matches() == [(0, 0, 3), (1, 2, 4), (2, 0, 1), (2, 2, 5)]
    b.object.focus_function = X.NAME_Isearch # a search owns the overlay
    @test isempty(matches())
    b.object.search_string = str("x")
    @test matches() == [(0, 4, 5)]

    b = terminal(line("aaa"))
    b.object.selection_string = str("aa")
    @test matches() == [(0, 0, 3)]
    b = terminal(line("food foo"))
    b.object.selection_string = str("foo")
    @test matches() == [(0, 0, 3), (0, 5, 8)]
    b.object.search_word = X.ON
    @test matches() == [(0, 5, 8)]
end

@testset "what of a selection is looked for (terminal.c 5641-5755)" begin
    long = "x"^101
    b = terminal(line("ab    c"), line(long))
    needle(args...) = X.rlc_selection_needle(select!(b, args...))
    @test needle(0, 0, 0, 2) == ucs("ab")
    @test needle(0, 0, 0, 0) === nothing
    @test needle(0, 2, 0, 5) === nothing
    @test needle(0, 0, 1, 2) === nothing
    @test needle(1, 0, 1, 100) == ucs("x"^100)
    @test needle(1, 0, 1, 101) === nothing
    @test needle(0, 0, 0, 1) === nothing
    b.sel_word = true                  # one character can be a word
    @test needle(0, 0, 0, 1) == ucs("a")
    b.sel_word = false
    b.saved.lines = X.rlc_text_line[]
    @test needle(0, 0, 0, 2) === nothing
    b.saved.lines = nothing

    @test X.rlc_str_eq_tchar(str("ab").data, ucs("ab"))
    @test !X.rlc_str_eq_tchar(str("ab").data, ucs("abc"))
    @test !X.rlc_str_eq_tchar(str("abc").data, ucs("ab"))

    select!(b, 0, 0, 0, 2)
    X.rlc_update_selection_string(b)
    @test text_of(b.object.selection_string) == "ab"
    @test b.changed == X.CHG_CHANGED
    b.changed = 0
    X.rlc_update_selection_string(b)   # the same text: nothing to repaint
    @test b.changed == 0
    X.rlc_update_selection_string(select!(b, 0, 0, 0, 0))
    @test X.isNil(b.object.selection_string)
    @test b.changed == X.CHG_CHANGED
end

@testset "selecting with the mouse (terminal.c 5261-5271, 5349-5506)" begin
    b = terminal(line("foo bar, x"), line("y"))
    px(c) = 8 + 8 * c
    X.rlc_start_selection(b, px(5), 5)
    @test selection(b) == (0, 5, 0, 5)
    @test (b.sel_org_line, b.sel_org_char, b.sel_unit) == (0, 5, X.SEL_CHAR)
    X.rlc_extend_selection(b, px(2), 5)
    @test selection(b) == (0, 2, 0, 5)
    X.rlc_extend_selection(b, px(8), 5)
    @test selection(b) == (0, 5, 0, 8)

    X.rlc_word_selection(b, px(5), 5)
    @test selection(b) == (0, 4, 0, 7)
    @test (b.sel_unit, b.sel_word) == (X.SEL_WORD, true)
    @test text_of(b.object.selection_string) == "bar"
    X.rlc_word_selection(b, px(7), 5)  # no word there, but the selection starts there (11.0.4: 7878165cc)
    @test selection(b) == (0, 4, 0, 7) && (b.sel_org_char, b.sel_anchored) == (7, true)
    X.rlc_extend_selection(b, px(1), 5)
    @test selection(b) == (0, 0, 0, 7)
    X.rlc_extend_selection(b, px(9), 5)
    @test selection(b) == (0, 7, 0, 10)

    X.rlc_line_selection(b, px(5), 5)
    @test selection(b) == (0, 0, 0, 10)
    @test (b.sel_unit, b.sel_word) == (X.SEL_LINE, false)
    X.rlc_extend_selection(b, px(1), 5)
    @test selection(b) == (0, 0, 0, 80)
    X.rlc_extend_selection(b, px(0), 21)
    @test selection(b) == (0, 0, 1, 80)
    X.rlc_select_all(b)
    @test selection(b) == (0, 0, 1, 80)
    X.rlc_drop_selection(b)            # terminal.c 5486-5496 of 11.0.4
    @test selection(b) == (0, 0, 0, 0) && !b.sel_anchored && b.sel_unit == X.SEL_CHAR
end

"A client that edits a line of two rows behind its prompt; the row below is empty."
input(; kw...) = terminal(
    line("out"), line("?- foo."), line("  bar"), line("");
    prompt_marks=true, input_active=true, input_line=1, input_char=3, caret_y=2,
    caret_x=5, kw...
)

@testset "the input that is edited (terminal.c 4995-5040, 5120-5257)" begin
    b = input()
    @test X.rlc_editing_line(b)
    @test through(X.rlc_input_range, 4, b) == (1, 3, 2, 5)
    @test through(X.rlc_first_input, 4, b) == (1, 3, 2, 5)
    @test [X.rlc_line_in_input(b, l) for l in 0:3] == [false, true, true, true]
    @test through(X.rlc_input_start, 2, b, 1) == (1, 3)
    @test through(X.rlc_input_start, 2, b, 2) == false
    in_input(args...) = through(X.rlc_selection_in_input, 4, select!(b, args...))
    on_input(args...) = X.rlc_selection_on_input(select!(b, args...))
    @test in_input(1, 6, 1, 4) == (1, 4, 1, 6)
    @test in_input(1, 3, 2, 5) == (1, 3, 2, 5)
    @test in_input(0, 0, 1, 5) == false
    @test in_input(1, 3, 3, 0) == false
    @test on_input(0, 0, 1, 5)
    @test !on_input(1, 0, 1, 3)        # the prompt is not input
    @test !on_input(2, 5, 3, 0)
    b.input_continued = true
    @test through(X.rlc_first_input, 4, b) == false
    b.caret_y = 0
    @test through(X.rlc_input_range, 4, b) == false

    b = input(; caret_y=1, caret_x=3, input_char=7) # nothing typed behind the mark
    b.lines[2].size = 3
    b.lines[3].size = 0
    @test through(X.rlc_input_range, 4, b) == (1, 7, 1, 7)
    b = input(; prompt_marks=false, bracketed_paste_mode=true)
    @test X.rlc_editing_line(b)
    @test [X.rlc_line_in_input(b, l) for l in 0:3] == [false, false, true, false]
end

@testset "asking the client to move its caret (terminal.c 5051-5145)" begin
    b = input()
    sent()
    X.rlc_caret_to(b, 1, 4)            # three clusters, the newline, five
    @test sent() == (9, "\e[D")
    b.app_escape = true
    X.rlc_caret_move(b, 1, 3, 1, 5)
    @test sent() == (2, "\eOC")
    b.app_escape = false
    @test !X.rlc_caret_to_position(b, 0, 1)
    @test sent() === nothing
    @test X.rlc_caret_to_position(b, 1, 0) # in the prompt: the start of the input
    @test sent() == (10, "\e[D")
    @test (b.caret_asked.line, b.caret_asked.chr, b.caret_asked.valid) == (1, 3, true)
    @test X.rlc_caret_to_position(b, 1, 5) # counts from where those keys leave it
    @test sent() == (2, "\e[C")

    b = select!(input(; sel_unit=X.SEL_WORD, sel_org_line=1, sel_org_char=4), 1, 3, 1, 6)
    @test X.rlc_caret_to_selection_end(b, 8 + 8 * 5, 21)
    @test (b.caret_asked.line, b.caret_asked.chr) == (1, 6)
    @test X.rlc_caret_to_selection_end(b, 8 + 8 * 3, 21)
    @test (b.caret_asked.line, b.caret_asked.chr) == (1, 3)
    b.input_active = false
    @test !X.rlc_caret_to_selection_end(b, 8 + 8 * 3, 21)
    sent()
end

@testset "the link under the pointer (terminal.c 5273-5334)" begin
    b = terminal(line("abcdef"))
    tl = b.lines[1]
    X.rlc_add_link(tl, ucs("u"), 2, 2, false)
    for c in 3:4
        tl.text[c] = X.with_flags(tl.text[c]; link=true)
    end
    l, c = Ref(-1), Ref(-1)
    @test X.rlc_href_at(b, 24, 5, l, c) === tl.links
    @test (l[], c[]) == (0, 2)
    @test X.rlc_over_link(b, 32, 5) == ucs("u")
    @test X.rlc_over_link(b, 40, 5) === nothing # the cell is not part of a link
    X.rlc_start_selection(b, 40, 5)
    @test X.rlc_clicked_link(b, 40, 5) == ucs("u") # a click asks the lengths only
    @test X.rlc_clicked_link(b, 32, 5) === nothing # the pointer moved
    X.rlc_start_selection(b, 48, 5)
    @test X.rlc_clicked_link(b, 48, 5) === nothing
end

@testset "links found in the text (terminal.c 6058-6352)" begin
    @test X.rlc_autolink_hash(terminal(line("")), 0, 0) == 0x850c5d1f
    @test X.rlc_autolink_hash(terminal(soft("ab"), line("c")), 0, 1) == 0xcf4baa20
    @test X.rlc_autolink_hash(terminal(soft("a"), line("bc")), 0, 1) == 0x3b13ab92

    b = terminal(soft("x www.a"), line("bc d"), line("www.z"); caret_y=2)
    b.object.auto_links = chain(bare(X.PceRegex, Other_))
    SEARCHES[] = 0
    X.rlc_autolink_page(b)
    @test links(b.lines[1]) == [(2, 5, "www.abc")]
    @test links(b.lines[2]) == [(0, 2, "www.abc")]
    @test isempty(links(b.lines[3]))   # the caret's own line is being written
    flagged(i) = [c.flags.link for c in b.lines[i].text]
    @test flagged(1) == [false, false, true, true, true, true, true]
    @test flagged(2) == [true, true, false, false]
    @test b.lines[1].autolink_hash == b.lines[2].autolink_hash != 0
    @test b.lines[1].changed && b.lines[2].changed
    @test SEARCHES[] == 2
    X.rlc_autolink_page(b)             # the lines hold what they held
    @test SEARCHES[] == 2

    X.rlc_add_link(b.lines[1], ucs("o"), 0, 3, false) # an OSC 8 link keeps its cells
    X.rlc_autolink_reset(b)
    @test links(b.lines[1]) == [(0, 3, "o")]
    @test flagged(1) == [false, false, true, false, false, false, false]
    @test isempty(links(b.lines[2])) && !any(flagged(2))
    @test b.lines[1].autolink_hash == 0
    @test X.rlc_osc8_cell(b.lines[1], 2) && !X.rlc_osc8_cell(b.lines[1], 3)

    pos = [X.rlc_pos(0, i) for i in 0:7]
    @test X.rlc_autolink_taken(b, pos, 7, 3, 5) # its neighbour is in a link
    @test !X.rlc_autolink_taken(b, pos, 7, 4, 5)

    run(n) = terminal((soft("a") for _ in 1:(n - 1))..., line("b"); caret_y=0)
    @test X.rlc_autolink_line(run(256), 0, 0)
    @test !X.rlc_autolink_line(run(257), 0, 0)
end

@testset "the text of the selection for others (terminal.c rlc_selection)" begin
    b = select!(terminal(line("ab"), line("cd")), 0, 0, 1, 2)
    @test X.rlc_selection(b) == ucs(Sys.iswindows() ? "ab\r\ncd" : "ab\ncd")
end

@testset "the target of a link (terminal.c 6166-6212)" begin
    re = bare(X.PceRegex, Other_)
    FOUND_[] = (2, 5)
    target(t) = X.rlc_autolink_target(re, ucs("x abc"), t)
    @test target(X.DEFAULT) == ucs("abc")
    @test target(str("<\\0>")) == ucs("<abc>")
    @test target(str("a\\\\b\\3c\\d\\")) == ucs("a\\bc\\d\\")
    @test target(str("x"^(X.ANSI_MAX_LINK - 1))) == ucs("x"^(X.ANSI_MAX_LINK - 1))
    @test target(str("x"^X.ANSI_MAX_LINK)) === nothing
end

@testset "where the caret is drawn (terminal.c 6386-6420, 7579-7611)" begin
    b = terminal(line("a"), line(MIXED); caret_y=1, caret_x=4)
    @test through(X.rlc_caret_xy, 2, b) == (32, 16)
    b.caret_x = 8
    @test through(X.rlc_caret_xy, 2, b) == (64, 16)
    b.window_size = 1
    @test through(X.rlc_caret_xy, 2, b) == false

    CARET[] = (0.0, 16.0)
    @test X.rlc_caret_below_cell(b) == 0
    CARET[] = (10.0, 8.5)
    @test X.rlc_caret_below_cell(b) == 4
    CARET[] = (10.0, 8.0)
    @test X.rlc_caret_below_cell(b) == 3
    cells(w, h) = through(X.rlc_pixels_to_cells, 2, b, w, h)
    CARET[] = (10.0, 8.5)
    @test cells(400, 100) == (48, 6)
    @test cells(400, 99) == (48, 5)
    @test cells(50, 10) == (18, 1)
    b.cw = 7.5
    @test cells(400, 100) == (51, 6)
    @test through(X.rlc_pty_size, 2, b) == (80, 1)
    b.width = b.window_size = 0
    @test through(X.rlc_pty_size, 2, b) == (80, 25)
end

@testset "Block Elements (terminal.c 6569-6645)" begin
    r = Vector{X.cell_rect}(undef, X.MAX_CELL_RECTS)
    rects(c) = [(q.x, q.y, q.w, q.h) for q in r[1:X.block_element_rects(c, r)]]
    @test rects(0x2580) == [(0, 0, 8, 4)]
    @test rects(0x2581) == [(0, 7, 8, 1)]
    @test rects(0x2588) == [(0, 0, 8, 8)]
    @test rects(0x2589) == [(0, 0, 7, 8)]
    @test rects(0x258f) == [(0, 0, 1, 8)]
    @test rects(0x2590) == [(4, 0, 4, 8)]
    @test rects(0x2594) == [(0, 0, 8, 1)]
    @test rects(0x2595) == [(7, 0, 1, 8)]
    @test rects(0x2596) == [(0, 4, 4, 4)]
    @test rects(0x2599) == [(0, 0, 4, 4), (0, 4, 4, 4), (4, 4, 4, 4)]
    @test rects(0x259f) == [(4, 0, 4, 4), (0, 4, 4, 4), (4, 4, 4, 4)]
    @test all(isempty(rects(c)) for c in (0x257f, 0x2591, 0x2593, 0x25a0))
    @test [X.round_edge(v) for v in (-0.5, -0.4, 0.4, 0.5, 2.6)] == [-1, 0, 0, 1, 3]
    calls()
    X.paint_block_element([X.cell_rect(4, 4, 4, 4)], 1, 10, 20, 9, 17)
    @test said(:r_fill) == [(15, 29, 4, 8, X.NAME_foreground)] # 14.5, 19, 28.5, 37
end

@testset "a run of cells, a call per cluster (terminal.c 6647-6765)" begin
    function painted(s, x0=0)
        cells = line(s).text
        calls()
        X.paint_chunks(
            cells, length(cells), Vector{UInt8}(s), ncodeunits(s), x0, 12, 0, 16, 8,
            X.FontObj(X.instance(X.NIL)), false, X.NAME_none, false, X.NAME_none
        )
        return [(c[1], c[2], c[3], c[6]) for c in said(:s_print_utf8_scaled)]
    end
    GLYPH[] = 8.0
    @test painted("abc", 5) == [("abc", 3, 5, 1.0)]
    @test painted(MIXED) ==
        [("a", 1, 0, 1.0), ("e\u0301", 3, 8, 1.0), ("日", 3, 16, 1.0), ("b", 1, 32, 1.0)]
    GLYPH[] = 32.0
    @test painted("\u23bfa") == [("\u23bf", 3, 0, 0.25), ("a", 1, 8, 1.0)]
    @test painted("\U1f600") == [("\U1f600", 4, 0, 1.0)] # not measured above the BMP
    @test isempty(painted("\u2588"))
end

@testset "the palette (terminal.c 6793-7010)" begin
    @test [X.pal_hash_mix(c) for c in (0x00000000, 0x00000001, 0xffffffff)] ==
        [0x00000000, 0x688990c0, 0x6768824a]
    b = X.rlc_data()
    X.palette_init(b)
    @test (b.palette_size, b.palette_alloc) == (16, 64)
    colour(n) = X.palette_for_xterm256(b, n)
    @test (colour(-1), colour(256), colour(0), colour(15)) == (4095, 4095, 0, 15)
    @test (colour(16), colour(196), colour(231), colour(196)) == (16, 17, 18, 17)
    @test (colour(232), colour(255), colour(110)) == (19, 20, 21)
    @test b.palette[17:22] ==
        [0xff000000, 0xffff0000, 0xffffffff, 0xff080808, 0xffeeeeee, 0xff87afd7]

    b = X.rlc_data()
    X.palette_init(b)
    intern(i) = X.palette_intern_rgb(b, i >> 8, i & 0xff, 0)
    @test [intern(i) for i in 0:4078] == 16:4094
    @test (b.palette_size, b.palette_alloc, length(b.palette_obj)) == (4095, 4095, 4095)
    @test b.palette_hash.cap == 0x00002000 # half full at most
    @test [intern(i) for i in (0, 500, 4078)] == [16, 516, 4094]
    @test !b.palette_full
    @test X.palette_intern_rgb(b, 0, 3, 1) == 19 # the nearest one
    @test b.palette_full && b.palette_size == 4095
    @test X.palette_colour(b, 4095) === nothing
end

@testset "styles over the columns of a line (terminal.c 7271-7329)" begin
    b = terminal(line("abcdef"), line("日b"), line("x"); width=6)
    ti = b.object
    sel, hit, other = (bare(X.Style, Other_) for _ in 1:3)
    ti.selection_style, ti.isearch_style, ti.isearch_other_style = sel, hit, other
    overlay = Vector{Union{Nothing, X.Style}}(nothing, X.MAXLINE)
    function over(l, spans...)
        X.rlc_line_overlay(
            b, l, b.lines[l + 1], X.rlc_line_in_selection(b, l), collect(X.rlc_span, spans),
            length(spans), overlay
        )
        return join(if o === nothing
            '.'
        elseif o == sel
            's'
        elseif o == hit
            'h'
        else
            'o'
        end for o in overlay[1:6])
    end
    select!(b, 0, 2, 0, 4)
    @test over(0, X.rlc_span(0, 1, 3), X.rlc_span(1, 4, 5)) == ".oss.."
    ti.focus_function = X.NAME_Isearch
    @test over(0) == "..hh.."
    ti.focus_function = X.NIL
    select!(b, 0, 2, 2, 1)
    @test [X.rlc_line_in_selection(b, l) for l in 0:2] == [false, true, false]
    @test [over(l) for l in 0:2] == ["..ssss", "ssssss", "s....."]
    select!(b, 0, 0, 0, 0)
    @test over(1, X.rlc_span(1, 0, 2)) == "oo...." # cells of a wide character
    ti.isearch_other_style = X.NIL
    @test over(1, X.rlc_span(1, 0, 2)) == "......"
    @test X.rlc_overlay_width(terminal(line(""); width=2000)) == X.MAXLINE
end

@testset "what a redraw is asked for (terminal.c 7526-7592)" begin
    b = terminal(line("a"), line("b"), line("c"), line("d"))
    b.lines[2].changed = b.lines[3].changed = true
    calls()
    X.rlc_request_redraw(b)
    seen = calls()
    @test [c[1] for c in seen] == [:changedImageGraphical]
    @test X.valInt.(seen[1][3:end]) == (0, 16, 400, 32)
    b.changed = X.CHG_CARET
    b.lines[2].changed = b.lines[3].changed = false
    X.rlc_request_redraw(b)
    @test [c[1] for c in calls()] == [:rlc_place_caret]
    b.changed = X.CHG_CHANGED
    X.rlc_request_redraw(b)
    @test [c[1] for c in calls()] == [:changedEntireImageGraphical, :rlc_place_caret]

    b = terminal((line("$i") for i in 0:4)...; window_size=2, caret_y=4)
    @test X.rlc_normalise(b)
    @test b.window_start == 3
    @test !X.rlc_normalise(b)
end

@testset "the view and the screen (terminal.c rlc_view_pos to rlc_end_output, 11.1.0)" begin
    lines(n; kw...) = terminal((line("$i") for i in 0:(n - 1))...; kw...)
    scrolled(; kw...) = lines(8; window_size=2, window_start=6, caret_y=7, height=20, kw...)
    state(b) = (b.window_start, b.detached)
    b = scrolled()
    X.rlc_set_view(b, 1)
    @test (state(b), b.screen_start) == ((1, true), 6)
    X.rlc_begin_output(b)
    @test (b.window_start, b.view_start, b.in_output) == (6, 1, true) # the output goes to the screen
    X.rlc_begin_output(b)
    @test (b.window_start, b.view_start) == (6, 1)            # once
    X.rlc_input_to_screen(b)
    @test b.detached                                          # an answer to the client moves nothing
    X.rlc_add_line(b)
    b.caret_y = 8
    X.rlc_update(b)
    @test (state(b), b.screen_start, b.in_output) == ((1, true), 7, false) # the view is back
    @test !X.rlc_end_output(b)
    X.rlc_input_to_screen(b)
    @test state(b) == (7, false)                              # input shows the screen
    X.rlc_scroll_lines(b, -3)
    @test (state(b), b.screen_start) == ((4, true), 7)
    X.rlc_scroll_lines(b, 99)
    @test state(b) == (7, false)                              # scrolled back to the end

    b = scrolled()                                            # ->scroll_on_output
    b.object.scroll_on_output = X.ON
    X.rlc_set_view(b, 1)
    X.rlc_begin_output(b)
    @test state(b) == (6, false) && !X.rlc_end_output(b)

    b = scrolled()                                            # a search drives the view
    b.object.focus_function = X.NAME_Isearch
    X.rlc_begin_output(b)
    X.rlc_add_line(b)
    b.caret_y = 8
    X.rlc_update(b)
    @test (state(b), b.screen_start) == ((6, true), 7)

    b = lines(6; window_size=2, window_start=4, caret_y=5)    # a full ring drops the oldest line
    b.sel_start_line = b.sel_end_line = b.sel_org_line = 3
    X.rlc_set_view(b, 0)
    X.rlc_begin_output(b)
    X.rlc_add_line(b)
    @test (b.first, b.last, b.view_start) == (1, 0, 1)
    @test X.rlc_end_output(b) && state(b) == (1, true)

    b = scrolled()                                            # a full screen application starts
    X.rlc_set_view(b, 1)
    X.rlc_begin_output(b)
    b.saved.lines = X.rlc_text_line[]
    @test X.rlc_end_output(b) && state(b) == (6, false)

    GET[] = (o, name, args...) -> name == X.NAME_scrollPastEnd ? X.ON : nothing
    b = scrolled()                                            # past the end, while it shows the caret
    X.rlc_set_view(b, 7)
    @test state(b) == (7, true)
    X.rlc_input_to_screen(b)
    @test state(b) == (7, true)
    X.rlc_begin_output(b)
    @test X.rlc_end_output(b) && state(b) == (7, true)
    X.rlc_begin_output(b)
    b.caret_y = 6
    @test X.rlc_end_output(b) && !b.detached
    GET[] = (args...) -> nothing
end

@testset "a new buffer (terminal.c 7717-7750)" begin
    b = X.rlc_make_buffer(30)
    @test (b.height, length(b.lines), b.width, b.window_size, b.scroll_bottom) ==
        (30, 30, 80, 25, 24)
    @test (b.autowrap, b.alt_scroll, b.mouse_col, b.mouse_row) == (true, true, -1, -1)
    @test (b.changed, b.sgr_flags) == (7, X.TF_DEFAULT)
    @test all(l.adjusted && l.text === nothing for l in b.lines)
    @test b.lines[1] !== b.lines[2]
end

"Six lines, the third and the fourth hidden by a closed fold."
function folded(; kw...)
    b = terminal((line("$i") for i in 0:5)...; folds=1, kw...)
    b.lines[3].folded = b.lines[4].folded = true
    return b
end

@testset "the folded view (terminal.c 8515-8598, 8762-8848)" begin
    GET[] = (args...) -> X.OFF
    b = folded(; window_size=2)
    @test [X.rlc_folded(b, l) for l in 0:5] == [false, false, true, true, false, false]
    @test [X.rlc_view_next(b, l) for l in (0, 1, 4, 5)] == [1, 4, 5, 5]
    @test (
        X.rlc_view_count(b, 0, 5), X.rlc_view_count(b, 1, 4), X.rlc_view_count(b, 4, 4)
    ) == (3, 1, 0)
    @test [X.rlc_view_add(b, 0, n) for n in 0:4] == [0, 1, 4, 5, 5]
    @test [X.rlc_view_add(b, 5, -n) for n in 1:4] == [4, 1, 0, 0]
    @test [X.rlc_view_line_at_row(b, r) for r in (2, 3, 5)] == [4, 5, 1]
    @test X.rlc_last_window_start(b) == 4
    @test (X.rlc_clamp_window_start(b, 5), X.rlc_clamp_window_start(b, 1)) == (4, 1)
    b.window_start = 1
    @test through(X.rlc_scroll_bubble, 3, b) == (3, 1, 2)
    X.rlc_scroll_lines(b, 9)
    @test b.window_start == 4
    X.rlc_scroll_lines(b, -2)
    @test b.window_start == 0
    X.rlc_keep_end_in_view(b, false)
    @test b.window_start == 0
    X.rlc_keep_end_in_view(b, true)
    @test b.window_start == 4
    b.window_size = 3
    @test X.rlc_last_window_start(b) == 1
    b.window_size = 5
    @test X.rlc_last_window_start(b) == 0
    b.folds = 0                        # the bits count only with a closed fold
    @test (X.rlc_view_count(b, 0, 5), X.rlc_view_next(b, 1)) == (5, 2)

    GET[] = (o, name, args...) -> name == X.NAME_scrollPastEnd ? X.ON : nothing
    b = folded(; window_size=2, window_start=1)
    @test X.rlc_clamp_window_start(b, 5) == 5
    @test through(X.rlc_scroll_bubble, 3, b) == (4, 1, 2)
    b.saved.lines = X.rlc_text_line[]
    @test !X.rlc_scroll_past_end(b)
    @test through(X.rlc_scroll_bubble, 3, b) == (2, 0, 2)
    GET[] = (args...) -> nothing
end

"A query with two lines of output and the prompt after it, as one block."
function session(; running=X.OFF, folded=X.ON, output=(1, 0), end_=(3, 0), kw...)
    b = terminal(
        line("?- a."), line("o1"), line("o2"), line("?- "); caret_y=3, caret_x=3, kw...
    )
    tb = bare(
        X.TerminalBlock, Other_;
        terminal=b.object, running=running, folded=folded,
        anchors=X.rlc_anchors(;
            prompt_line=0, input_line=0, input_char=3, output_line=output[1],
            output_char=output[2], end_line=end_[1], end_char=end_[2]
        )
    )
    b.object.blocks = chain(tb)
    return b, tb
end

@testset "the lines a fold hides (terminal.c 8622-8760)" begin
    fold(; kw...) = ((b, tb)=session(; kw...); through(X.rlc_fold_lines, 3, b, tb))
    @test fold() == (0, 1, 2)
    @test fold(; output=(0, 5)) == (0, 1, 2) # behind the command, which stays
    @test fold(; output=(0, 5), end_=(2, 1)) == (0, 1, 2)
    @test fold(; running=X.ON) == false
    @test fold(; output=(3, 0)) == false # it printed nothing
    @test fold(; output=(1, 0), end_=(1, 0)) == false

    b, tb = session(; window_start=2)
    X.rlc_restamp_folds(b)
    @test [l.folded for l in b.lines] == [false, true, true, false]
    @test [l.fold_head for l in b.lines] == [true, false, false, false]
    @test [l.changed for l in b.lines] == [true, true, true, false]
    @test (b.folds, tb.anchors.hidden_lines, b.window_start) == (1, 2, 0)
    @test X.rlc_fold_head_block(b, 0) == tb
    @test X.rlc_fold_head_block(b, 1) === nothing
    calls()
    @test !X.rlc_unfold_line(b, 3)
    @test X.rlc_unfold_line(b, 1)
    @test [(c[1] == tb, c[2]) for c in said()] == [(true, X.NAME_unfold)]

    tb.folded = X.OFF                  # marked, but nothing is hidden
    X.rlc_restamp_folds(b)
    @test (b.folds, b.lines[1].fold_head, b.lines[2].folded) == (0, true, false)
    tb.folded = X.ON
    b.saved.lines = X.rlc_text_line[]  # the window is the application's
    X.rlc_restamp_folds(b)
    @test (b.folds, b.lines[1].fold_head, b.lines[2].folded) == (0, false, false)
end

@testset "shifting the lines of the ring (terminal.c 7782-7845)" begin
    b = terminal(line("a"), line("b"), line("c"); height=5)
    X.rlc_shift_lines_down(b, 1)       # up to the line itself, which is free after it
    @test rows(b) ==
        [(4, "a", false), (0, "b", false), (1, nothing, false), (2, "c", false)]
    @test b.lines[1].line_no == 0
    X.rlc_shift_lines_up(b, 1)
    @test rows(b) == [(0, "a", false), (1, "b", false), (2, "c", false)]
    @test (at(b, 4), b.lines[5].line_no, b.lines[5].adjusted) == (nothing, 4, true)

    b = terminal(line("a"), line("b"), line("c")) # a full ring gives up its oldest line
    X.rlc_shift_lines_down(b, 1)
    @test rows(b) == [(0, "b", false), (1, nothing, false), (2, "c", false)]
    b = terminal(line("a"), line("b"); height=4, window_start=1, caret_y=1)
    X.rlc_shift_lines_up(b, 0)         # one line is left: it goes to slot 0
    @test rows(b) == [(0, "b", false)]
    @test (b.window_start, b.caret_y, at(b, 1), b.lines[2].line_no) == (0, 0, nothing, 1)
end

@testset "links that move with the text (terminal.c 7847-8026)" begin
    function linked(size, given...)
        tl = line("x"^size)
        for (start, len, url) in reverse(given)
            X.rlc_add_link(tl, ucs(url), start, len, false)
        end
        return tl
    end
    l1, l2 = linked(4, (1, 2, "a"), (3, 4, "b"), (6, 1, "c")), linked(6)
    X.update_links(l1, l2, 6)
    @test links(l1) == [(1, 2, "a"), (3, 1, "b")]
    @test links(l2) == [(2, 1, "c"), (0, 3, "b")]

    b = terminal(linked(8, (0, 2, "a"), (1, 4, "b"), (5, 2, "c")))
    b.armed_href = b.lines[1].links
    X.rlc_drop_line_head(b, 0, 2)
    @test links(b.lines[1]) == [(0, 3, "b"), (3, 2, "c")]
    @test (b.lines[1].size, length(b.lines[1].text), b.armed_href) == (6, 6, nothing)

    from, to = linked(3, (1, 2, "a"), (0, 1, "b")), linked(5, (3, 2, "a"))
    b.armed_href = armed = from.links
    X.move_links(b, from, to)          # the first ends where the one of `to` starts
    @test links(to) == [(0, 1, "b"), (1, 4, "a")]
    @test isempty(links(from))
    @test b.armed_href === to.links.next !== armed

    from, to = linked(4, (3, 3, "a"), (5, 1, "b")), linked(6, (2, 1, "a"))
    X.move_links_soft(b, from, to)
    @test links(from) == [(3, 1, "a")]
    @test links(to) == [(1, 1, "b"), (0, 3, "a")]
    from, to = linked(4, (3, 3, "a")), linked(6)
    X.move_links_soft(b, from, to)
    @test links(to) == [(0, 2, "a")]
    X.move_link_positions(to, 3)
    @test links(to) == [(3, 2, "a")]

    source = linked(4, (0, 1, "a"), (2, 1, "b"))
    copied = X.rlc_text_line(; links=X.rlc_copy_links(source.links))
    @test links(copied) == links(source) == [(0, 1, "a"), (2, 1, "b")]
    @test copied.links !== source.links && copied.links.link !== source.links.link
    @test X.rlc_copy_links(nothing) === nothing
end

@testset "a place of the text across a rewrap (terminal.c 8043-8099)" begin
    b = terminal(line("ab"), soft("cdef"), soft("ghij"), line("k"), line("l"))
    save(l, c) = (p=X.rlc_save_textpos(b, l, c); (p.lines_back, p.offset))
    @test (save(0, 1), save(2, 3), save(3, 1), save(4, 0)) ==
        ((2, 1), (1, 7), (1, 9), (0, 0))
    @test X.rlc_restore_textpos(b, X.rlc_textpos(1, 7), -9, -9) == (2, 3)
    @test X.rlc_restore_textpos(b, X.rlc_textpos(1, 4), -9, -9) == (1, 4) # stays at the margin
    @test X.rlc_restore_textpos(b, X.rlc_textpos(1, 99), -9, -9) == (3, 1)
    @test X.rlc_restore_textpos(b, X.rlc_textpos(7, 1), -9, -9) == (0, 1)
    @test X.rlc_restore_textpos(b, X.rlc_textpos(-1, 5), 6, 7) == (6, 7)
    b.last = 3
    @test save(4, 2) == (-1, 2)        # no line of the buffer
end

@testset "rlc_resize: narrower and wider again (terminal.c 8161-8340)" begin
    b = select!(
        terminal(
            line("abcdefghij"), line("x");
            height=10, width=10, window_size=3, caret_y=1, caret_x=1, sel_org_char=4
        ), 0, 5, 0, 9
    )
    block(at_) = bare(
        X.TerminalBlock, Other_;
        terminal=b.object, running=X.OFF, folded=X.OFF,
        anchors=X.rlc_anchors(;
            input_line=X.ANCHOR_NONE, input_char=5, output_line=0, output_char=at_,
            end_line=X.ANCHOR_NONE
        )
    )
    tb, tb2 = block(7), block(9)
    b.object.blocks = chain(tb, tb2)
    marks(a) = (
        a.prompt_line, a.prompt_char, a.input_line, a.input_char, a.output_line,
        a.output_char
    )
    X.rlc_resize(b, 10, 3)
    @test b.changed == 0               # no real change

    X.rlc_resize(b, 4, 3)
    @test rows(b) ==
        [(8, "abcd", true), (9, "efgh", true), (0, "ij", false), (1, "x", false)]
    @test (b.width, b.window_size, b.scroll_top, b.scroll_bottom) == (4, 3, 0, 2)
    @test (b.caret_y, b.caret_x) == (1, 1)
    @test selection(b) == (9, 1, 0, 1)
    @test (b.sel_org_line, b.sel_org_char) == (8, 4)
    @test marks(tb.anchors) == (8, 0, X.ANCHOR_NONE, 5, 9, 3)
    @test marks(tb2.anchors) == (8, 0, X.ANCHOR_NONE, 5, 0, 1)
    @test b.window_start == 9
    @test b.changed == 7

    X.rlc_resize(b, 10, 3)
    @test rows(b) == [(0, "abcdefghij", false), (1, "x", false)]
    @test selection(b) == (0, 5, 0, 9)
    @test marks(tb.anchors) == (0, 0, X.ANCHOR_NONE, 5, 0, 7)
    @test (b.window_start, b.caret_y, b.caret_x) == (0, 1, 1)
    @test all(at(b, i) === nothing for i in 2:9)
end

@testset "rlc_resize: rows that are wrapped, links, a full ring (terminal.c 8208-8305)" begin
    b = terminal(soft("abcdef"), line("gh"), line("x"); height=9, width=6, window_size=3)
    X.rlc_add_link(b.lines[1], ucs("u"), 3, 3, false)
    X.rlc_add_link(b.lines[2], ucs("u"), 0, 1, false)
    b.lines[6] = line("old")           # a slot outside the buffer
    X.rlc_resize(b, 4, 3)
    @test rows(b) == [(0, "abcd", true), (1, "efgh", false), (2, "x", false)]
    @test at(b, 5) === nothing
    @test links(b.lines[1]) == [(3, 1, "u")]
    @test links(b.lines[2]) == [(0, 3, "u")]
    X.rlc_resize(b, 8, 3)
    @test rows(b) == [(1, "abcdefgh", false), (2, "x", false)]
    @test links(b.lines[2]) == [(3, 4, "u")]

    b = terminal(line("abcdef"), line("x"), line("y"); width=6, window_size=2)
    X.rlc_resize(b, 4, 2)              # no slot for a second row: the head scrolls off
    @test rows(b) == [(0, "cdef", false), (1, "x", false), (2, "y", false)]

    b = terminal(soft("abcd"), line("efgh"); height=5, width=4, window_size=2)
    X.rlc_resize(b, 6, 2)              # the two rows become the only line, in slot 0
    @test rows(b) == [(0, "abcdefgh", false)]

    b = terminal(line("ab"); height=5, window_size=2, caret_y=3, caret_x=80)
    X.rlc_resize(b, 25, 2)             # a caret that is on no line of the buffer stays, within the cells of a line
    @test (b.caret_y, b.caret_x) == (3, 75)
    b.saved.lines = X.rlc_text_line[]  # the alternate screen goes and comes back
    calls()
    X.rlc_resize(b, 80, 2)
    @test [c[1] for c in calls()] ==
        [:rlc_erase_display, :rlc_restore_screen, :rlc_save_screen, :rlc_erase_display]
end

@testset "the memory of a line (terminal.c 8344-8470)" begin
    b = terminal(line("ab"), line("c"); height=3, width=10)
    tl = b.lines[1]
    X.rlc_unadjust_line(b, 0)
    @test (length(tl.text), tl.adjusted, tl.size, at(b, 0)) == (31, false, 2, "ab")
    X.rlc_adjust_line(b, 0)
    @test (length(tl.text), tl.adjusted) == (2, true)
    X.rlc_unadjust_line(b, 2)
    @test (length(b.lines[3].text), b.lines[3].size, b.lines[3].text[31].flags.raw) ==
        (31, 0, 0)
    tl.eol_erased = true
    X.rlc_add_link(tl, ucs("u"), 0, 1, false)
    b.armed_href = tl.links
    X.rlc_free_line(b, 0)
    @test (tl.text, tl.links, tl.size, tl.eol_erased, tl.adjusted, b.armed_href) ==
        (nothing, nothing, 0, false, true, nothing)

    b = terminal(line("ab"), line("c"); height=2, width=10)
    calls()
    X.rlc_add_line(b)                  # the oldest line makes room
    @test (b.first, b.last) == (1, 0)
    @test rows(b) == [(1, "c", false), (0, "", false)]
    @test [c[3] for c in calls() if c[1] == :rlc_expire_blocks] == [0]
    @test (length(b.lines[1].text), b.lines[1].adjusted) == (31, false)
end

@testset "another height of the ring (terminal.c 8850-8965)" begin
    b = select!(
        terminal(
            (line(c) for c in ("a", "b", "c", "d", "e"))...;
            height=6, window_size=2, window_start=3, caret_y=4, input_line=1
        ), 0, 0, 1, 1
    )
    calls()
    X.rlc_set_height(b, 3)
    @test rows(b) == [(0, "c", false), (1, "d", false), (2, "e", false)]
    @test [c[3] for c in calls() if c[1] == :rlc_expire_blocks] == [0, 1]
    @test (b.height, length(b.lines), b.caret_y, b.window_start) == (3, 3, 2, 1)
    @test (selection(b), b.input_line) == ((0, 0, 0, 0), X.LINE_DROPPED)
    b.window_start = 0
    select!(b, 1, 0, 2, 1)
    X.rlc_set_height(b, 1)             # the window and one line more: what it is
    @test b.height == 3
    X.rlc_set_height(b, 8)
    @test rows(b) == [(0, "c", false), (1, "d", false), (2, "e", false)]
    @test [l.line_no for l in b.lines] == 0:7
    @test (b.height, b.window_start, selection(b)) == (8, 0, (1, 0, 2, 1))
    @test [X.rlc_remap_line(b, l, 1) for l in (-1, 0, 1, 2, 3, 8)] == [-1, -1, 0, 1, -1, -1]
    @test [X.rlc_remap_kept(b, l, 1) for l in (-1, 0, 2)] == [0, 0, 1]
end

# SYNC 11.0.4: d4049f59b. xpce alone has no streams: any record will do, they are only compared
X.UNDER_KERNEL || @eval mutable struct bare_stream <: X.IOSTREAM end
client_stream() = X.UNDER_KERNEL ? X.IOSTREAM() : bare_stream()
const SHOWN_IN = IdDict{Any, Any}()                        # the frame of a terminal
define_function(:getFrameGraphical, gr -> SHOWN_IN[X.rawptr(gr)])
@testset "debug output aimed at a console (terminal.c 7927-8027 of 11.0.4)" begin
    S = X.S_terminal
    function listed()
        all_, t = [], S.client_terminals
        while t !== nothing
            push!(all_, t)
            t = t.next_client
        end
        return all_
    end
    here, there = bare(X.FrameObj, Other_), bare(X.FrameObj, Other_)
    function console(fr)
        t = X.rlc_make_buffer(5)
        t.object = bare(X.TerminalImage, Other_)
        SHOWN_IN[X.rawptr(t.object)] = fr
        out, err = client_stream(), client_stream()
        X.add_client_terminal(t, out, err)
        return t, out, err
    end
    a, a_out, a_err = console(here)
    b, b_out, b_err = console(there)
    c, c_out, _ = console(nothing)                          # not on a frame
    @test listed() == [c, b, a]
    other = client_stream()
    X.add_client_terminal(c, c_out, other)                  # other streams for the one added last
    @test listed() == [c, b, a] && c.client_err === other

    debugging, X.GD.PCEdebugging = X.GD.PCEdebugging, true
    dropped() =
        [X.isUpdatingConsoleStream(s) for s in (a_out, a_err, b_out, b_err, c_out, other)]
    @test !any(dropped())                                   # no frame is updated
    @test X.setUpdatingFrame(here) === nothing
    @test dropped() == [true, true, false, false, false, false]
    @test !X.isUpdatingConsoleStream(client_stream())
    @test X.setUpdatingFrame(there) == here
    @test dropped() == [false, false, true, true, false, false]
    X.GD.PCEdebugging = false
    @test !any(dropped())
    X.GD.PCEdebugging = true
    @test X.setUpdatingFrame(nothing) == there && !any(dropped()) && !b.in_updating_frame
    X.GD.PCEdebugging = debugging

    X.remove_client_terminal(b)
    @test listed() == [c, a] && b.next_client === nothing
    X.remove_client_terminal(b)                             # it is not there: nothing happens
    @test listed() == [c, a]
    foreach(X.remove_client_terminal, (c, a))
    @test isempty(listed())
end

# from here on nothing is painted
for f in (:rlc_paint_text, :r_clear, :r_background, :rlc_draw_caret, :rlc_update_scrollbar)
    replace_function(f, nothing)
end
@testset "a repaint of a part keeps the other changes (terminal.c rlc_redraw)" begin
    b = terminal(line("a"), line("b"), line("c"); window_size=3)
    marks() = [tl.changed for tl in b.lines]
    foreach(tl -> tl.changed = true, b.lines)
    b.changed = X.CHG_CARET
    X.rlc_redraw(b, 0, 0, 400, 48, area(0, 16, 400, 16))
    @test (marks(), b.changed) == ([true, false, true], X.CHG_CARET)
    X.rlc_redraw(b, 0, 0, 400, 48, area(0, 0, 100, 48))       # not the whole width
    @test (marks(), b.changed) == ([true, false, true], X.CHG_CARET)
    X.rlc_redraw(b, 0, 0, 400, 48, area(0, 0, 400, 48))
    @test (marks(), b.changed) == ([false, false, false], X.CHG_RESET)
end

@testset "an answer to the client leaves a scrolled view (terminal.c rlc_input_to_screen)" begin
    # the client asks while it writes (in_output), and the answer is input: the user's view stays where it is
    b = terminal((line("$i") for i in 1:5)...; window_start=0)
    b.screen_start = 3
    b.detached = true
    b.in_output = true
    X.rlc_input_to_screen(b)
    @test (b.window_start, b.detached) == (0, true)
end
