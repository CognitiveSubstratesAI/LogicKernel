# ORIGINAL: test of packages/xpce/src/txt/textbuffer.jl. The expected values are read from textbuffer.c (no xpce runs here).
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE
include(joinpath(@__DIR__, "ws_stand_ins.jl"))
X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])

new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)
int(i) = X.toInt(Int(i))
val(x) = x === nothing ? nothing : X.valInt(x)
"A string object of any characters."
function str(s)
    p = X.PceString()
    X.str_set_utf8(p, s)
    return X.StringObj(X.StringToString(p))
end
buffer(s) = X.TextBuffer(new(:ClassTextBuffer, str(s)))
chars(o) = String(
    Char[
        Char(X.str_fetch(X.StringObj(o).data, i)) for
        i in 0:(X.StringObj(o).data.s_size - 1)
    ]
)
content(tb) = chars(X.getContentsTextBuffer(tb, X.DEFAULT, X.DEFAULT))
insert!!(tb, at, s, n=1) = X.insertTextBuffer(tb, int(at), str(s), int(n))
scan(tb, from, unit, n, az) = X.scan_textbuffer(tb, from, unit, n, Int(az))
name(x) = x === nothing ? nothing : X.strName(x)

@testset "textbuffer.c the gap buffer" begin
    @test X.ROUND(0, 256) == 0 && X.ROUND(1, 256) == 256 && X.ROUND(257, 256) == 512
    tb = buffer("hello world")
    @test content(tb) == "hello world" && val(X.getSizeTextBuffer(tb)) == 11
    @test tb.modified == X.OFF && val(tb.generation) == 2           # the clear and the insert
    @test (tb.gap_start, tb.gap_end, tb.allocated) == (11, 256, 256)
    @test tb.changed_start == 11 && tb.changed_end == 0
    @test insert!!(tb, 5, ", big", 2) && tb.gap_start == 15 && tb.gap_end == 250
    @test X.Index(tb, 15) == 250 && X.Index(tb, 14) == 14 &&
        X.fetch_textbuffer(tb, 15) == Int(' ')
    @test tb.modified == X.ON && val(tb.generation) == 3
    @test content(tb) == "hello, big, big world" && X.Index(tb, 15) == 15     # reading moved the gap out of the way
    @test X.fetch_textbuffer(tb, -1) == X.EOB && X.fetch_textbuffer(tb, tb.size) == X.EOB
    @test val(X.getCharacterTextBuffer(tb, int(0))) == Int('h')
    @test X.getCharacterTextBuffer(tb, int(99)) === nothing
    @test chars(X.getSubTextBuffer(tb, int(10), int(18))) == ", big wo"
    @test chars(X.getContentsTextBuffer(tb, int(7), int(3))) == "big"
    @test chars(X.getContentsTextBuffer(tb, int(17), int(99))) == "orld"

    @test X.appendTextBuffer(tb, str("x"^300), X.DEFAULT) && tb.allocated == 512 &&
        tb.size == 321
    @test content(tb) == "hello, big, big world" * "x"^300
    @test X.contentsTextBuffer(tb, str("new")) && content(tb) == "new" &&
        tb.allocated == 256
    @test X.CAppendTextBuffer(tb, "er") && content(tb) == "newer"
    @test insert!!(tb, 99, "!") && content(tb) == "newer!"          # the index is normalised
    @test X.clearTextBuffer(tb) && tb.size == 0 && content(tb) == ""
    @test X.formatTextBuffer(tb, str("%d-%s"), 2, X.PceAny[int(7), X.NAME_word]) &&
        content(tb) == "7-word"
end

@testset "textbuffer.c deleting" begin
    at(s, where_, n) =
        (tb=buffer(s); X.deleteTextBuffer(tb, int(where_), int(n)); content(tb))
    @test at("hello", 1, 2) == "hlo"
    @test at("hello", 5, -2) == "hel" && at("hello", 1, -5) == "ello"
    @test at("hello", 3, 99) == "hel" && at("hello", 7, 4) == "hello" &&
        at("hello", 10, 2) == "hello"
    tb = buffer("a\nb\nc")
    @test tb.lines == 2 && X.deleteTextBuffer(tb, int(1), X.DEFAULT) && tb.lines == 1 &&
        content(tb) == "ab\nc"
    @test insert!!(tb, 0, "\n", 3) && tb.lines == 4
    @test X.characterTextBuffer(tb, int(0), int('z')) && tb.lines == 3 &&
        content(tb) == "z\n\nab\nc"
    @test !X.characterTextBuffer(tb, int(99), int('z'))
end

@testset "textbuffer.c wide text" begin
    tb = buffer("abc")
    @test !tb.buffer.s_iswide && insert!!(tb, 1, "α") && tb.buffer.s_iswide
    @test content(tb) == "aαbc" && X.fetch_textbuffer(tb, 1) == 0x3b1 &&
        length(tb.buffer.s_textW) == 256
    @test insert!!(tb, 0, "xy") && content(tb) == "xyaαbc"         # narrow text into wide
    @test X.characterTextBuffer(tb, int(0), int(0x1f600)) && content(tb) == "😀yaαbc"
    tb = buffer("abc")
    @test X.characterTextBuffer(tb, int(2), int(0x3b2)) && tb.buffer.s_iswide &&
        content(tb) == "abβ"
    # C's fits_iso_latin_1() succeeds if a character is above 0xff
    @test X.fits_iso_latin_1(UInt32[0x61, 0x100], 2) &&
        !X.fits_iso_latin_1(UInt32[0x61, 0x100], 1)
    @test !X.demoteTextBuffer(tb) && tb.buffer.s_iswide
    tb = buffer("αβ")
    X.room_text_buffer(tb, 1, 0)
    @test X.demoteTextBuffer(tb) && !tb.buffer.s_iswide && content(tb) == "\u00b1\u00b2"

    tb = buffer("one")
    copy_ = X.TextBuffer(X.getClone2Object(tb))
    @test content(copy_) == "one" && insert!!(tb, 3, "!") && content(copy_) == "one" &&
        content(tb) == "one!"
    @test copy_.undo_buffer === nothing && copy_.changed_start == 3 &&
        copy_.changed_end == 0
end

@testset "textbuffer.c scanning characters, words and lines" begin
    s = "one two\nthree (four five) six\n"
    tb = buffer(s)
    @test scan(tb, 5, X.NAME_character, 3, 'a') == 8 &&
        scan(tb, 29, X.NAME_character, 9, 'a') == 30
    @test scan(tb, 2, X.NAME_character, -9, 'a') == 0
    @test scan(tb, 0, X.NAME_word, 0, 'z') == 3 && scan(tb, 0, X.NAME_word, 1, 'z') == 7
    @test scan(tb, 0, X.NAME_word, 1, 'a') == 4 && scan(tb, 5, X.NAME_word, 0, 'a') == 4
    @test scan(tb, 1, X.NAME_word, 0, 'a') == 0 && scan(tb, 5, X.NAME_word, -1, 'a') == 0
    @test scan(tb, 10, X.NAME_word, -1, 'z') == 0                   # C counts `amount` down here: to the start
    @test scan(tb, 10, X.NAME_line, 0, 'a') == 8 && scan(tb, 0, X.NAME_line, 1, 'a') == 8
    @test scan(tb, 10, X.NAME_line, -1, 'a') == 0 && scan(tb, 0, X.NAME_line, 9, 'a') == 30
    @test scan(tb, 8, X.NAME_line, 0, 'z') == 29 && scan(tb, 0, X.NAME_line, 1, 'z') == 29
    @test scan(tb, 10, X.NAME_line, -1, 'z') == 0                   # C goes over the line end and on to the start
    @test scan(tb, 0, X.NAME_size, 1, 'a') == 0                     # no such unit
    @test val(X.getScanTextBuffer(tb, int(0), X.NAME_word, X.DEFAULT, X.DEFAULT)) == 7
    @test val(X.getScanTextBuffer(tb, int(10), X.NAME_line, int(-1), X.DEFAULT)) == 0

    @test val(X.getLineNumberTextBuffer(tb, int(8))) == 2 &&
        val(X.getLineNumberTextBuffer(tb, X.DEFAULT)) == 3
    @test val(X.getCountLinesTextBuffer(tb, int(8), int(29))) == 0
    @test val(X.getCountLinesTextBuffer(tb, int(7), int(30))) == 2
    X.room_text_buffer(tb, 3, 0)
    @test val(X.getCountLinesTextBuffer(tb, int(1), int(30))) == 2 && tb.gap_start == 3
    @test [X.start_of_line_n_textbuffer(tb, i) for i in 0:4] == [0, 0, 8, 30, 30]
end

@testset "textbuffer.c terms, brackets and quotes" begin
    tb = buffer("one two\nthree (four five) six\n")
    @test scan(tb, 8, X.NAME_term, 1, 'z') == 13 && scan(tb, 13, X.NAME_term, 1, 'z') == 25
    @test scan(tb, 13, X.NAME_term, 1, 'a') == 14 && scan(tb, 13, X.NAME_term, 2, 'z') == 29
    @test scan(tb, 25, X.NAME_term, -1, 'a') == 14 &&
        scan(tb, 26, X.NAME_term, -1, 'z') == 25
    @test scan(tb, 25, X.NAME_term, -2, 'a') == 8 && scan(tb, 5, X.NAME_term, 0, 'a') == 5
    bracket(tb, i, c=X.DEFAULT) = val(X.getMatchingBracketTextBuffer(tb, int(i), c))
    @test bracket(tb, 14) == 24 && bracket(tb, 24) == 14 && bracket(tb, 0) === nothing
    tb = buffer("([a] {b} (c))]")
    @test bracket(tb, 0) == 12 && bracket(tb, 12) == 0 && bracket(tb, 1) == 3 &&
        bracket(tb, 9) == 11
    @test bracket(tb, 13, int(')')) === nothing                     # `(` ... `]`: nothing matches before the start
    deep = buffer("("^1500 * ")"^1500)
    @test bracket(deep, 0) == 2999 && bracket(deep, 2999) == 0

    tb = buffer("x \"abc\" y")
    quote_(i, way) = val(X.getMatchingQuoteTextBuffer(tb, int(i), way))
    @test quote_(2, X.NAME_forward) == 6 && quote_(6, X.NAME_backward) == 2
    @test quote_(3, X.NAME_forward) === nothing && quote_(6, X.NAME_forward) === nothing
    in_(i, from=X.DEFAULT) = X.inStringTextBuffer(tb, int(i), from)
    @test !in_(1) && in_(3) && in_(6) && !in_(8) && !in_(4, int(3))
    state(tb, f, t) = (
        r=X.PceTuple(X.getScanSyntaxTextBuffer(tb, int(f), int(t)));
        (name(r.first), val(r.second))
    )
    @test state(tb, 0, 4) == ("string", 2) && state(tb, 0, 1) == ("code", 0) &&
        state(tb, 0, 9) == ("code", 2)

    blank(tb, i, way, nl) = val(X.getSkipBlanksTextBuffer(tb, int(i), way, nl))
    tb = buffer("a  \n b")
    @test blank(tb, 1, X.DEFAULT, X.DEFAULT) == 5 &&
        blank(tb, 1, X.NAME_forward, X.OFF) == 3
    @test blank(tb, 5, X.NAME_backward, X.ON) == 1 &&
        blank(tb, 5, X.NAME_backward, X.OFF) == 4
end

@testset "textbuffer.c comments and keywords" begin
    t = X.SyntaxTable(new(:ClassSyntaxTable))
    X.addSyntaxSyntaxTable(t, int('%'), X.NAME_commentStart, X.DEFAULT)
    X.addSyntaxSyntaxTable(t, int('\n'), X.NAME_commentEnd, X.DEFAULT)
    X.addSyntaxSyntaxTable(t, int('/'), X.NAME_commentStart, int('*'))      # the context is the second character
    X.addSyntaxSyntaxTable(t, int('*'), X.NAME_commentEnd, int('/'))
    with(s) = (tb=buffer(s); X.@assign(tb, syntax, t); tb)
    skip_(tb, i, to=X.DEFAULT, layout=X.DEFAULT) =
        val(X.getSkipCommentTextBuffer(tb, int(i), to, layout))

    tb = with("a % c\n  b")
    @test skip_(tb, 1) == 8 && skip_(tb, 2, X.DEFAULT, X.OFF) == 5 && skip_(tb, 0) == 0
    @test skip_(tb, 7, int(0)) == 0
    tb = with("a /* c */ b")
    @test skip_(tb, 2, X.DEFAULT, X.OFF) == 9 && skip_(tb, 1) == 10
    @test skip_(tb, 8, int(0), X.OFF) == 1
    inside(i) = X.inCommentTextBuffer(tb, int(i), X.DEFAULT)
    @test !inside(1) && inside(4) && inside(8) && inside(9) && !inside(10)     # 9: C asks `>=`
    state(tb, f, to) = (
        r=X.PceTuple(X.getScanSyntaxTextBuffer(tb, int(f), int(to)));
        (name(r.first), val(r.second))
    )
    @test state(tb, 0, 5) == ("comment", 2) && state(tb, 0, 10) == ("code", 2)
    @test state(with("a % c\n  b"), 0, 4) == ("comment", 2) &&
        state(with("a % c\n  b"), 0, 8) == ("code", 2)

    tb = with("end ends x")
    words = new(:ClassVector, X.NAME_code, X.NAME_end, X.CtoName("for"))        # sorted
    @test X.kw_char(X.NAME_end, 1) == Int('n') && X.kw_char(X.NAME_end, 3) == 0
    X.@assign t keywords words
    r = Ref(0)
    @test X.match_keyword(tb, 0, r) == X.NAME_end && r[] == 3
    @test X.match_keyword(tb, 4, r) === nothing && X.match_keyword(tb, 9, r) === nothing

    "Argument `k` (start, end, type) of every message of ->for_all_syntax."
    function syntax_args(tb, k, types=X.DEFAULT)
        ch = X.Chain(new(:ClassChain))
        X.addCodeReference(ch)
        msg = new(:ClassMessage, ch, X.NAME_append, X.Arg(k))
        X.forAllSyntaxTextBuffer(tb, msg, X.DEFAULT, X.DEFAULT, types) || return nothing
        return [X.getNth1Chain(ch, int(i)) for i in 1:val(ch.size)]
    end
    tb = with("end % c\nx end")
    @test name.(syntax_args(tb, 3)) == ["keyword", "comment", "keyword"]
    @test val.(syntax_args(tb, 1)) == [0, 4, 10] && val.(syntax_args(tb, 2)) == [3, 7, 13]
    @test val.(syntax_args(tb, 1, new(:ClassChain, X.NAME_comment))) == [4]
    # textbuffer.c callSyntaxTextBuffer() tells only the types asked for: the comment is not one of them here
    @test val.(syntax_args(tb, 1, new(:ClassChain, X.NAME_keyword))) == [0, 10]

    tb = buffer("aab")
    @test X.match_syntax(tb, 0, codeunits("aa")) && !X.match_syntax(tb, 0, codeunits("ab"))    # `here` stays, as in C
end

@testset "textbuffer.c finding" begin
    tb = buffer("abcABC abc")
    find(from, s, args...) = val(X.getFindTextBuffer(tb, int(from), str(s), args...))
    @test find(0, "abc", X.DEFAULT, X.DEFAULT, X.DEFAULT, X.DEFAULT) == 3
    @test find(0, "abc", int(1), X.NAME_start, X.ON, X.OFF) == 0 &&
        find(1, "abc", int(1), X.NAME_start, X.ON, X.OFF) == 7
    @test find(0, "abc", int(2), X.NAME_start, X.ON, X.OFF) == 0    # C does not move on after a hit
    @test find(1, "ABC", int(1), X.NAME_start, X.OFF, X.OFF) == 3 &&
        find(0, "abc", int(1), X.NAME_start, X.ON, X.ON) == 7
    @test find(9, "abc", int(-1), X.DEFAULT, X.ON, X.OFF) == 7 &&
        find(6, "abc", int(-1), X.NAME_end, X.ON, X.OFF) == 3
    @test find(0, "abd", int(1), X.DEFAULT, X.DEFAULT, X.DEFAULT) === nothing &&
        find(4, "abc", int(0), X.DEFAULT, X.ON, X.OFF) == 4
end

@testset "textbuffer.c case, transpose, sort, fill" begin
    tb = buffer("hello WORLD")
    @test X.capitaliseTextBuffer(tb, int(0), int(99)) && content(tb) == "Hello World"
    @test X.upcaseTextBuffer(tb, int(1), int(2)) && content(tb) == "HELlo World"
    @test X.downcaseTextBuffer(tb, int(0), int(7)) && content(tb) == "hello world"
    tb = buffer("abcdef")
    @test X.transposeTextBuffer(tb, int(0), int(2), int(4), int(6)) &&
        content(tb) == "efcdab"
    @test X.transposeTextBuffer(tb, int(5), int(3), int(1), int(0)) &&
        content(tb) == "dafceb"
    tb = buffer("abcdef")
    @test X.transpose_textbuffer(tb, 5, 3, 1, 0) && content(tb) == "debcaf"
    @test !X.transpose_textbuffer(tb, 0, 3, 2, 5)

    tb = buffer("c\na\nb\n")
    @test X.sortTextBuffer(tb, X.DEFAULT, X.DEFAULT) && content(tb) == "a\nb\nc\n" &&
        tb.lines == 3
    tb = buffer("x\nc\na\nz\n")
    @test X.sortTextBuffer(tb, int(3), int(6)) && content(tb) == "x\na\nc\nz\n"

    tb = buffer("aaa bbb ccc")
    @test X.fill_line_textbuffer(tb, 0, 11, 0, 7, false) == 8 &&
        content(tb) == "aaa bbb\nccc" && tb.lines == 1
    tb = buffer("  aaa   bbb ccc")
    @test X.fill_line_textbuffer(tb, 0, 15, 0, 9, true) == 10 &&
        content(tb) == "aaa   bbb\nccc"
    tb = buffer("aaaaaa")
    @test X.fill_line_textbuffer(tb, 0, 6, 0, 3, false) == 7 && content(tb) == "aaaaaa\n"
    tb = buffer("a. b")
    @test X.fill_line_textbuffer(tb, 0, 4, 0, 9, false) == 5 && content(tb) == "a.  b"    # two spaces after a sentence
end

@testset "textbuffer.c sentences and paragraphs" begin
    @test X.rgx.charW === X.charW                                   # one type in C: else the engine takes no string
    tb = buffer("Hi there. Go on. End")
    @test X.ends_sentence(tb, 8) && !X.ends_sentence(tb, 7) && !X.ends_sentence(tb, 19)
    @test scan(tb, 0, X.NAME_sentence, 0, 'z') == 8 &&
        scan(tb, 0, X.NAME_sentence, 1, 'z') == 15
    @test scan(tb, 12, X.NAME_sentence, 0, 'a') == 8 &&
        scan(tb, 12, X.NAME_sentence, -1, 'z') == 0
end

@testset "textbuffer.c LSP positions" begin
    tb = buffer("one two\nthree")
    @test val(X.getLspColumnTextBuffer(tb, int(10))) == 2 &&
        val(X.getLspColumnTextBuffer(tb, int(3))) == 3
    @test val(X.getLspColumnTextBuffer(tb, int(-1))) == 5           # a size_t: the end of the text
    @test val(X.getLspOffsetTextBuffer(tb, int(1), int(2))) == 10 &&
        val(X.getLspOffsetTextBuffer(tb, int(0), X.DEFAULT)) == 0
    # the line it found is where the next search starts (xpce 691b348c4)
    lines = buffer("a\nbb\nccc\ndddd\n")
    at(l) = val(X.getLspOffsetTextBuffer(lines, int(l), X.DEFAULT))
    @test at(2) == 5 && (lines.lsp_line, lines.lsp_sol) == (2, 5)
    @test at(3) == 9 && (lines.lsp_line, lines.lsp_sol) == (3, 9) && at(1) == 2 &&
        at(3) == 9
    X.start_change(lines, 9)                               # at the line itself: it still starts there
    @test (lines.lsp_line, lines.lsp_sol) == (3, 9)
    X.start_change(lines, 8)
    @test (lines.lsp_line, lines.lsp_sol) == (0, 0) && at(3) == 9
    @test at(40) == 14 && (lines.lsp_line, lines.lsp_sol) == (3, 9)    # the end of the text is not remembered
    # a syntax_table made from another one has its line comment (xpce 01798d3b0)
    from = X.SyntaxTable(new(:ClassSyntaxTable))
    X.@assign from line_comment X.CtoName("//")
    X.@assign from qq_start X.CtoName("{|")
    to = X.SyntaxTable(new(:ClassSyntaxTable, X.DEFAULT, from))
    @test to.line_comment == X.CtoName("//") && to.qq_start == X.CtoName("{|") &&
        X.isNil(to.qq_end)
    @test to.sentence_end == from.sentence_end && to.paragraph_end == from.paragraph_end
    tb = buffer("a😀b\nc")
    @test val(X.getLspColumnTextBuffer(tb, int(2))) == 3 &&
        val(X.getLspOffsetTextBuffer(tb, int(0), int(3))) == 2
    @test X.u16_range_length(tb, 0, 3) == 4 && X.u16_range_length(buffer("abc"), 0, 3) == 3
    pos = X.lsp_pos(0, 0)
    X.update_lsp_pos_text_buffer(tb, 0, 5, pos)
    @test (pos.line, pos.pos) == (1, 1)
    X.update_lsp_pos_text_buffer(tb, 5, 4, pos)
    @test (pos.line, pos.pos) == (1, 0)
    @test X.isNil(X.getLspChangesTextBuffer(tb, X.DEFAULT))
    @test X.lspChangesTextBuffer(tb, X.ON) &&
        X.getLspChangesTextBuffer(tb, X.DEFAULT) === nothing
end

# the last one: it takes shift_fragments() away
@testset "a cleared buffer tells its editors (textbuffer.c:2642-2666 of 11.0.4, 19a6065a9)" begin
    shifts = Tuple{Int, Int}[]
    foreach(Base.delete_method, methods(X.shift_fragments))
    Core.eval(
        X,
        :(
            shift_fragments(args...) =
                $((tb, from, shift) -> (push!(shifts, (from, shift)); true))(args...)
        )
    )
    tb = X.TextBuffer(X.newObject(X.GD.ClassTextBuffer, X.CtoString("hello")))
    empty!(shifts)
    @test X.clear_textbuffer(tb) && shifts == [(0, -5)]
    @test X.clear_textbuffer(tb) && length(shifts) == 1    # nothing was cut
end
