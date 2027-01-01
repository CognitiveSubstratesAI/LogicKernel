# ORIGINAL: test of packages/xpce/src/txt/editor.jl. The expected values are worked out from editor.c (no xpce runs here).
# The editor is a bare record of struct Editor (a real one needs a display) that is not attached to its text buffer:
# caret, mark and internal_mark do not follow an insert or a delete here, as they do in an editor that is.
include(joinpath(@__DIR__, "booted_items.jl"))

function text(s)
    p = X.PceString()
    X.str_set_utf8(p, s)
    return X.StringObj(X.StringToString(p))
end
"An editor on this text; the buffer is held, so that its last fragment does not free it."
function editor(s; caret=0, mark=0, status=X.NAME_inactive)
    tb = X.TextBuffer(new(:ClassTextBuffer, text(s)))
    X.addCodeReference(tb)
    tb.indent_tabs = X.ON
    e = record(X.Editor, :ClassEditor)
    fill!(X.instance(e).slots, X.NIL)
    e.internal_mark = 0
    e.text_buffer = tb
    e.caret = int(caret)
    e.mark = int(mark)
    e.mark_status = status
    e.editable = X.ON
    e.tab_distance = int(8)
    e.indent_increment = int(2)
    e.left_margin = int(0)
    e.right_margin = int(72)
    e.selection_style = X.Style(X.DEFAULT)
    e.font = X.FontObj(X.NAME_unknown)
    e.styles = X.Sheet(new(:ClassSheet))
    e.fragment_cache = X.newFragmentCache(e)
    e.isearch_cache = X.newISearchCache(e)
    return e
end
function content(e)
    s = X.getContentsTextBuffer(e.text_buffer, X.DEFAULT, X.DEFAULT).data
    return String(Char[Char(X.str_fetch(s, i)) for i in 0:(s.s_size - 1)])
end
"The text after `f(e, args...)`, and what it answered."
function after(f, s, args...; kw...)
    e = editor(s; kw...)
    ok = f(e, args...)
    return content(e), ok
end
function fragment(e, start, len, style; kw...)
    st = X.Style(new(:ClassStyle))
    for (k, v) in kw
        setproperty!(st, k, v)
    end
    X.valueSheet(e.styles, name(style), st)
    f = X.Fragment(new(:ClassFragment, e.text_buffer, int(start), int(len), name(style)))
    X.addCodeReference(f)
    return f
end

@testset "editor.c macros" begin
    @test (X.Round_editor(0, 8), X.Round_editor(1, 8), X.Round_editor(8, 8)) == (0, 8, 8)
    @test X.InRegion(2, 2, 4) && X.InRegion(3, 2, 4) && !X.InRegion(4, 2, 4)
    @test X.InRegion(2, 4, 2) && !X.InRegion(4, 4, 2) && !X.InRegion(2, 2, 2)
    @test X.UArg_editor(X.DEFAULT) == 1 && X.UArg_editor(int(-3)) == -3
    @test X.HasSelection(editor("abc"; caret=1, mark=2, status=X.NAME_active))
    @test !X.HasSelection(editor("abc"; caret=1, mark=1, status=X.NAME_active))
    @test !X.HasSelection(editor("abc"; caret=1, mark=2))
end

@testset "editor.c the fragment cache" begin
    e = editor("hello world")
    fc = e.fragment_cache
    @test (fc.index, fc.attributes, fc.initial_state) == (-1, 0, true)
    fragment(e, 2, 6, "big"; left_margin=int(3), background=X.NAME_line)
    fragment(
        e, 3, 2, "small"; left_margin=int(4), right_margin=int(1), background=X.NAME_word
    )
    fragment(e, 9, 2, "hidden"; attributes=Int(X.TXT_HIDDEN))
    X.resetFragmentCache(fc, e.text_buffer)
    X.indexFragmentCache(fc, e, 0)
    @test (fc.index, fc.left_margin, fc.active) == (0, 0, nothing)
    X.indexFragmentCache(fc, e, 2)
    @test fc.left_margin == 3 && fc.background == X.NAME_line
    X.indexFragmentCache(fc, e, 3)                     # both: margins add up, the shorter one gives the background
    @test (fc.left_margin, fc.right_margin) == (7, 1) && fc.background == X.NAME_word
    X.indexFragmentCache(fc, e, 5)                     # past the small one, which is first in the chain
    @test (fc.left_margin, fc.right_margin) == (3, 0) && fc.background == X.NAME_line
    X.indexFragmentCache(fc, e, 8)
    @test fc.left_margin == 0 && fc.active === nothing && X.isDefault(fc.background)
    X.indexFragmentCache(fc, e, 9)                     # goes on behind the hidden one
    @test fc.index == 11
    X.indexFragmentCache(fc, e, 4)                     # back: from the start again
    @test (fc.index, fc.left_margin) == (4, 7)
    l, r = Ref(-1), Ref(-1)
    X.margin_editor(e, l, r)
    @test (l[], r[]) == (7, 1)
end

@testset "editor.c scan_editor" begin
    e = editor("ab  cd")
    BL = Int(X.BL)
    eof = Ref(-1)
    scan(i, dir, how) = (X.scan_editor(e, i, dir, how, BL, eof), eof[])
    @test scan(0, 1, X.TEXT_SCAN_FOR) == (2, 0)
    @test scan(4, 1, X.TEXT_SCAN_FOR) == (6, 1)
    @test scan(5, -1, X.TEXT_SCAN_FOR) == (3, 0)
    @test scan(1, -1, X.TEXT_SCAN_FOR) == (0, 1)
    @test scan(2, 1, X.TEXT_SKIP_OVER) == (4, 0)
    @test scan(3, -1, X.TEXT_SKIP_OVER) == (1, 0)
end

@testset "editor.c fetch_editor" begin
    fetch(e, i) = (X.seek_editor(e, i); tc=X.text_char(); (X.fetch_editor(e, tc), tc))
    e = editor("hello"; mark=2, caret=4, status=X.NAME_active)
    next, tc = fetch(e, 2)
    @test next == 3 && (tc.value, tc.type, tc.index) == (Int('l'), X.CHAR_ASCII, 2)
    @test tc.attributes == X.TXT_HIGHLIGHTED && tc.font == e.font
    @test fetch(e, 4)[2].attributes == 0
    e.mark_status = X.NAME_inactive
    @test fetch(e, 2)[2].attributes == 0
    # bold: with a bold font the font says it and the attribute goes
    fragment(e, 0, 2, "bold"; attributes=Int(X.TXT_BOLDEN))
    X.resetFragmentCache(e.fragment_cache, e.text_buffer)
    @test fetch(e, 0)[2].attributes == X.TXT_BOLDEN
    e.bold_font = X.FontObj(X.NAME_bold)
    tc = fetch(e, 1)[2]
    @test tc.attributes == 0 && tc.font == X.NAME_bold
    # the style for a base character with its combining marks
    e = editor("xe\u0301y")
    st = X.Style(new(:ClassStyle))
    st.background = X.NAME_word
    e.nfd_style = st
    @test [fetch(e, i)[2].background == X.NAME_word for i in 0:3] ==
        [false, true, true, false]
end

@testset "editor.c index, clusters, lines" begin
    e = editor("abc")
    @test [X.valInt(X.normalise_index_editor(e, int(i))) for i in (-1, 2, 4)] == [0, 2, 3]
    @test X.valInt(X.getLengthEditor(e)) == 3 &&
        X.valInt(X.getFetchEditor(e, int(1))) == Int('b')
    @test X.valInt(X.countLinesEditor(editor("a\nb\nc"), int(0), int(5))) == 2
    tb = editor("e\u0301x").text_buffer
    @test [X.grapheme_cluster_end(tb, i) for i in (0, 2, 3)] == [2, 3, 3]
    @test [X.grapheme_cluster_start(tb, i) for i in (0, 2, 3)] == [0, 0, 2]
end

@testset "editor.c delete, transpose, case" begin
    @test after(X.deleteCharEditor, "e\u0301xy", X.DEFAULT) == ("xy", true)
    @test after(X.deleteCharEditor, "e\u0301xy", int(2)) == ("y", true)
    @test after(X.backwardDeleteCharEditor, "e\u0301xy", X.DEFAULT; caret=2) == ("xy", true)
    @test after(X.transposeCharsEditor, "abcd"; caret=2) == ("acbd", true)
    @test after(X.transposeCharsEditor, "abcd"; caret=4) == ("abcd", false)
    @test after(X.gosmacsTransposeEditor, "abcd"; caret=2) == ("bacd", true)
    @test after(X.gosmacsTransposeEditor, "abcd"; caret=1) == ("abcd", false)
    @test after(X.toggleCharCaseEditor, "aBc"; caret=1) == ("ABc", true)
    @test after(X.toggleCharCaseEditor, "aBc"; caret=2) == ("abc", true)
    @test after(X.toggleCharCaseEditor, "aBc"; caret=0) == ("aBc", false)
    @test after(X.toggleCharCaseEditor, "\u00e9"; caret=1) == ("\u00e9", true)   # a negative `char` has no case
    @test after(X.upcaseRegionEditor, "hello world"; mark=8, caret=2) ==
        ("heLLO WOrld", true)
    @test after(X.downcaseRegionEditor, "HELLO"; mark=1, caret=3) == ("HelLO", true)
    @test after(X.upcasePreviousWordEditor, "hello world", X.DEFAULT; caret=5) ==
        ("HELLO world", true)
    # the caret stands already where these two put it, so nothing is sent to the bare record
    @test after(X.deleteHorizontalSpaceEditor, "a   b", X.DEFAULT; caret=1) == ("ab", true)
    @test after(X.justOneSpaceEditor, "a   b"; caret=2) == ("a b", true)
end

@testset "editor.c indent" begin
    e = editor("ab\n\tcd\n  ef")
    @test (X.start_of_line_editor(e, int(5)), X.end_of_line_editor(e, int(5))) == (3, 6)
    indentation(s, at) = X.valInt(X.getIndentationEditor(editor(s), int(at), X.DEFAULT))
    @test indentation("ab\n\tcd\n  ef", 4) == 8 && indentation("ab\n\tcd\n  ef", 8) == 2
    @test indentation("  \tx", 0) == 8
    @test X.blankLineEditor(editor("ab\n \t\nx"), int(3))
    @test !X.blankLineEditor(editor("ab\n \t\nx"), int(0))
    function minimize(s, tabs, spaces)
        t, p = Ref(tabs), Ref(spaces)
        return X.minimize_change(editor(s), 0, t, p), t[], p[]
    end
    @test minimize("\t  ef", 1, 3) == (3, 0, 1)
    @test minimize("\t  ef", 2, 3) == (1, 1, 3)
    @test after(X.alignOneLineEditor, "  ef", int(0), int(10)) == ("\t  ef", true)
    @test after(X.alignOneLineEditor, "  ef", int(0), int(-5)) == ("ef", true)
    # the start of the buffer is 0, not 1 (editor.c:3210 of 11.0.4, 480b20c6c)
    @test after(X.alignEditor, "  ef", int(0), int(2)) == ("ef", true)
    @test after(X.alignEditor, "a  b", int(0), int(3)) == ("a b", true)
    # a column below 0 is column 0: nothing is inserted, and a mark after the line start stays (11.1.0: c(7,6,3,13))
    e = editor("  ef\nabcdefgh"; caret=7)
    f = fragment(e, 6, 3, "bold")
    @test X.alignOneLineEditor(e, int(5), int(-5))
    @test (content(e), X.valInt(e.caret), f.start, f.length) == ("  ef\nabcdefgh", 7, 6, 3)
    e = editor("  ef")
    e.text_buffer.indent_tabs = X.OFF
    @test X.alignOneLineEditor(e, int(0), int(10)) && content(e) == " "^10 * "ef"
    @test after(
        X.indentRegionEditor, "a\nb\nc", X.DEFAULT; mark=0, caret=5, status=X.NAME_active
    ) ==
        ("  a\n  b\nc", true)
    @test after(X.alignRegionEditor, "a\nb\nc", int(1); mark=5, caret=0) ==
        (" a\n b\nc", true)
end

@testset "editor.c the rest without methods" begin
    e = editor("abc")
    @test X.buttons() == 0
    c = Ref{UInt32}(0)
    @test X.insert_character(e, int(97), c) && c[] == 97
    @test X.setFillColumnEditor(e, int(5)) && X.valInt(e.right_margin) == 5
    @test X.setFillColumnEditor(e, int(-3)) && X.valInt(e.left_margin) == 3
    @test X.valInt(e.right_margin) == 5
    @test !X.isisearchingEditor(e)
    e.focus_function = X.NAME_StartIsearch
    @test X.isisearchingEditor(e)
    @test X.ReceiverOfEditor(e) == e && X.getMarginWidthEditor(e) == X.ZERO
    @test X.getShowLabelEditor(e) == X.OFF && X.getLabelEditor(e) === nothing
    @test X.getRewindFunctionEditor(e) === nothing
end

# ── From editor.c:3662 on. The functions that need a display or a computed text_image are noted, not run ─────────────────

"The editor of `editor()` with a text_image that notes the region that changed; request_compute is @on, so nobody computes it."
function shown(s; kw...)
    e = editor(s; kw...)
    ti = record(X.TextImage, :ClassTextImage)
    fill!(X.instance(ti).slots, X.NIL)
    ti.start = int(0)
    ti.var"end" = int(length(s))
    ti.w = ti.h = ti.inserted = 0
    ti.map = X.text_screen(0, 0, 0, X.text_line[])
    ti.request_compute = X.ON
    ti.change_start, ti.change_end = X.INFINITE, 0
    e.text_image = ti
    return e
end
"The region that changed since the last call: its start and end."
function changed(e)
    ti = e.text_image
    region = (ti.change_start, ti.change_end)
    ti.change_start, ti.change_end = X.INFINITE, 0
    return region
end
const UNCHANGED = (X.INFINITE, 0)
selected(e) = (X.valInt(e.mark), X.valInt(e.caret), e.mark_status)
argument(a) = X.isInteger(a) ? X.valInt(a) : str(a)
"What was reported to the editor: the kind, the format and the arguments."
const REPORTS = Any[]
function reports()
    seen = copy(REPORTS)
    empty!(REPORTS)
    return seen
end
standin(
    :reportEditor, function (e, kind, fm, argc, argv)
        push!(REPORTS, (str(kind), str(fm), map(argument, argv[1:argc])...))
        return true
    end
)
X.realiseClass(X.GD.ClassEditor)

@testset "editor.c an insert moves the indexes" begin       # C 5106-5176
    @test [X.update_index_on_insert(i, 5, 2) for i in 4:6] == [4, 5, 8]
    @test [X.update_caret_on_insert(i, 5, 2) for i in 4:6] == [4, 7, 8]
    @test [X.update_index_on_insert(i, 2, -3) for i in (2, 4, 5, 6, 10)] == [2, 2, 2, 3, 7]
    @test [X.update_caret_on_insert(i, 2, -3) for i in (2, 4, 5, 6, 10)] == [2, 2, 2, 3, 7]

    e = shown("hello world"; caret=5, mark=5)
    e.mark_ring = X.PceVector(new(:ClassVector, int(3), X.NIL, int(8)))
    e.internal_mark = 9
    X.@assign e kill_location X.NAME_line
    ring() = [
        X.isNil(m) ? nothing : X.valInt(m) for
        m in (X.getElementVector(e.mark_ring, int(i)) for i in 1:3)
    ]
    @test X.InsertEditor(e, int(5), int(2))                 # the caret goes along, the mark does not
    @test (X.valInt(e.mark), X.valInt(e.caret), e.internal_mark) == (5, 7, 11)
    @test ring() == [3, nothing, 10] && X.isNil(e.kill_location)
    @test X.InsertEditor(e, int(2), int(-4))
    @test (X.valInt(e.mark), X.valInt(e.caret), e.internal_mark) == (2, 3, 7)
    @test ring() == [2, nothing, 6]
end

@testset "editor.c the selection" begin                     # C 4434-4640
    e = shown("abcdef"; mark=1, caret=3, status=X.NAME_highlight)
    @test X.selection_editor(e, X.DEFAULT, int(9), X.DEFAULT)       # a highlight does not stay
    @test selected(e) == (1, 6, X.NAME_inactive) && changed(e) == (1, 6)
    @test X.selection_editor(e, int(1), int(6), X.NAME_inactive) && changed(e) == UNCHANGED
    @test X.selection_editor(e, int(4), int(2), X.NAME_active)
    @test selected(e) == (4, 2, X.NAME_active) && changed(e) == (1, 6)
    @test X.selection_editor(e, int(3), int(3), X.DEFAULT) && changed(e) == (2, 4)
    @test selected(e) == (3, 3, X.NAME_active)

    function extend(s, unit, origin, to)
        e = shown(s)
        e.selection_unit = unit
        X.selectionOriginEditor(e, int(origin)) || return nothing
        X.selectionExtendEditor(e, int(to)) || return nothing
        return selected(e)[1:2]
    end
    @test extend("abcdefgh", X.NAME_character, 2, 5) == (2, 5)
    @test extend("abcdefgh", X.NAME_character, 5, 2) == (6, 2)      # backwards: the origin's character is part of it
    @test extend("foo bar baz", X.NAME_word, 5, 5) == (4, 7)
    @test extend("foo bar baz", X.NAME_word, 5, 9) == (4, 11)
    @test extend("foo bar baz", X.NAME_word, 5, 1) == (7, 0)
    @test extend("ab\ncde\nf", X.NAME_line, 4, 4) == (3, 7)
    @test extend("ab\ncde\nf", X.NAME_line, 2, 2) == (0, 3)
    @test extend("ae\u0301x", X.NAME_character, 2, 2) == (1, 3)     # not between a character and its mark
    @test extend("ae\u0301x", X.NAME_character, 0, 2) == (0, 3)

    e = shown("hello world"; mark=8, caret=2, status=X.NAME_active)
    p = X.getSelectionEditor(e)
    @test (X.valInt(p.x), X.valInt(p.y)) == (2, 8)
    @test X.valInt(X.getSelectionStartEditor(e)) == 8 &&
        X.valInt(X.getSelectionEndEditor(e)) == 2
    @test str(X.getSelectedEditor(e)) == "llo wo"
    @test X.deleteSelectionEditor(e) && content(e) == "herld" &&
        selected(e) == (2, 2, X.NAME_inactive)
    @test X.getSelectionEditor(e) === nothing && X.getSelectedEditor(e) === nothing
    @test X.getSelectionStartEditor(e) === nothing && X.getSelectionEndEditor(e) === nothing
    @test isempty(reports()) && !X.deleteSelectionEditor(e)
    @test reports() == [("warning", "No selection")]

    @test X.internalMarkEditor(e, int(99)) && X.valInt(X.getInternalMarkEditor(e)) == 5
    @test X.internalMarkEditor(e, X.DEFAULT) && e.internal_mark == 2
    @test !X.selectionToCutBufferEditor(e, int(9)) && !X.insertCutBufferEditor(e, int(0))
    @test reports() ==
        [("error", "Illegal cut buffer: %d", 9), ("error", "Illegal cut buffer: %d", 0)]
    @test !X.selectionToCutBufferEditor(e, int(8)) && isempty(reports())      # no selection
end

note(:CaretEditor, true)
note(:ensureVisibleEditor, true)
@testset "editor.c edits by program" begin                  # C 4686-4960
    drawn()
    e = shown("ab\ncde\nf"; caret=4)
    @test X.selectLineEditor(e, int(2), X.ON) && selected(e) == (7, 3, X.NAME_highlight)
    @test drawn() == [(:ensureVisibleEditor, e, int(3), int(7))]
    @test X.selectLineEditor(e, X.DEFAULT, X.OFF) && selected(e) == (6, 3, X.NAME_highlight)
    drawn()
    @test X.selectionEditor(e, int(1), int(1), X.NAME_active) && isempty(drawn())
    @test X.selectionEditor(e, int(1), int(4), X.NAME_active)
    @test drawn() == [(:ensureVisibleEditor, e, int(1), int(4))]

    e = editor("ab")
    e.auto_newline = X.ON
    @test X.appendEditor(e, text("cd")) && content(e) == "\nabcd"   # the caret of this record stays at 0
    @test [d[1] for d in drawn()] == [:CaretEditor]
    e = editor("ab"; caret=1)
    e.auto_newline = X.OFF
    @test X.printEditor(e, text("X")) && content(e) == "aXb"
    e.auto_newline = X.ON
    @test X.printEditor(e, text("Y")) && content(e) == "a\nYXb"
    @test after(X.insertEditor, "ab", text("X"); caret=1) == ("aXb", true)
    argv = X.PceAny[name("q"), int(3)]
    @test after(X.formatEditor, "ab", text("%s-%d"), 2, argv; caret=1) == ("aq-3b", true)
    @test after(X.appendfEditor, "ab", text("%s-%d"), 2, argv; caret=1) == ("abq-3", true)
    @test after(X.deleteEditor, "abcdef", int(4), int(1)) == ("aef", true)
    @test after(X.deleteLineEditor, "a\nbb\nc", int(2)) == ("a\nc", true)
    drawn()
    @test after(X.replaceLineEditor, "a\nbb\nc", text("XYZ"); caret=3) ==
        ("a\nXYZ\nc", true)
    @test [(d[1], X.valInt(d[3])) for d in drawn()] == [(:CaretEditor, 2)]
    e = shown("abcd"; mark=1, caret=2)
    X.@assign e file X.NAME_file
    @test X.clearEditor(e) && e.text_buffer.size == 0 && X.isNil(e.file) &&
        selected(e) == (0, 0, X.NAME_inactive)
    @test !X.saveEditor(e, X.DEFAULT)                       # no file

    @test str(X.getWordEditor(editor("foo bar baz"), int(5))) == "bar"
    @test str(X.getWordEditor(editor("foo bar baz"; caret=9), X.DEFAULT)) == "baz"
    e = editor("ab\ncde\nf"; caret=4)
    @test str(X.getLineEditor(e, X.DEFAULT)) == "cde" &&
        str(X.getLineEditor(e, int(0))) == "ab"
    @test str(X.getReadLineEditor(e)) == "de" && X.valInt(only(drawn())[3]) == 7
    @test X.getReadLineEditor(editor("ab"; caret=2)) === nothing
    @test X.valInt(X.getLineNumberEditor(e, X.DEFAULT)) == 2 &&
        X.valInt(X.getLineNumberEditor(e, int(7))) == 3
    @test X.lineNumberEditor(e, int(3)) && X.valInt(only(drawn())[3]) == 7
    @test X.columnEditor(e, int(2)) && X.valInt(only(drawn())[3]) == 5
end

@testset "editor.c columns" begin                           # C 4838-4925
    s = "a\tb\u4e2de\u0301x"                                # a tab, a wide character, a combining mark
    column(s, i) = X.valInt(X.getColumnEditor(editor(s), int(i)))
    @test [column(s, i) for i in 0:7] == [0, 1, 8, 9, 11, 12, 12, 13]
    @test column("12345678\tx", 9) == 16 && column("ab\n\tc", 5) == 9
    @test X.valInt(X.getVisualColumnEditor(editor("a\tb"; caret=2))) == 8
    location(c, from) =
        X.valInt(X.getColumnLocationEditor(editor("a\tb\u4e2dx\nq"; caret=6), int(c), from))
    @test [location(c, int(0)) for c in (0, 1, 2, 8, 9, 10, 11, 12, 99)] ==
        [0, 1, 2, 2, 3, 3, 4, 5, 5]
    @test [location(c, X.DEFAULT) for c in (0, 1, 5)] == [6, 7, 7]
end

const COMMAND = Ref{Any}(nothing)
standin(:getKeyBindingEditor, (e, key) -> COMMAND[])
note(:reportFailingIsearchEditor, true)
"An editor that searches from its caret on for what is typed."
function searching(s; direction=X.NAME_forward, target=nothing, kw...)
    e = shown(s; kw...)
    e.exact_case = X.ON
    e.search_direction = direction
    e.search_origin = e.search_base = e.caret
    e.search_wrapped_warned = X.OFF
    e.focus_function = X.NAME_Isearch
    target === nothing || X.@assign e search_string text(target)
    COMMAND[] = nothing
    drawn()
    reports()
    return e
end
@testset "editor.c incremental search" begin                # C 3662-4037
    hits(s, target) = (e=searching(s; target); X.changedHitsEditor(e); changed(e))
    @test hits("abcabcx", "bc") == (1, 6) && hits("abc", "x") == UNCHANGED
    @test hits("aaaa", "a") == (0, 3)                       # the character behind a hit is passed over
    e = searching("aBc"; target="b")
    e.exact_case = X.OFF
    @test X.changedHitsEditor(e) && changed(e) == (1, 2)

    e = searching("foo bar foo")
    @test X.executeSearchEditor(e, int('b'), X.DEFAULT) &&
        selected(e) == (4, 5, X.NAME_highlight)
    @test reports() == [("status", "Isearch %s %I%s", "forward", nothing, "b")]
    @test X.executeSearchEditor(e, int('a'), X.DEFAULT) &&
        selected(e) == (4, 6, X.NAME_highlight)
    @test str(e.search_string) == "ba" && X.valInt(e.search_base) == 0
    drawn()
    @test X.executeSearchEditor(e, X.DEFAULT, X.DEFAULT)    # no second one: told first
    @test [d[1] for d in drawn()] == [:reportFailingIsearchEditor] &&
        e.search_wrapped_warned == X.ON
    e.search_origin = int(8)
    reports()
    @test X.executeSearchEditor(e, X.DEFAULT, X.DEFAULT)    # then from the start on
    @test selected(e) == (4, 6, X.NAME_highlight) && e.search_wrapped_warned == X.OFF
    @test e.search_wrapped == X.NAME_wrapped && X.valInt(e.search_base) == 4
    @test reports() == [("status", "Isearch %s (%s) %s", "forward", "wrapped", "ba")]
    e.search_origin = int(0)
    @test X.showIsearchHitEditor(e, int(4), int(6)) &&
        e.search_wrapped == X.NAME_overWrapped

    e = searching("foo bar foo"; direction=X.NAME_backward, caret=11, mark=11)
    @test X.executeSearchEditor(e, int('o'), X.DEFAULT) &&
        selected(e) == (11, 10, X.NAME_highlight)
    @test X.executeSearchEditor(e, X.DEFAULT, X.DEFAULT) &&
        selected(e) == (10, 9, X.NAME_highlight)
    @test X.valInt(e.search_base) == 9                      # hit_end - 1
    e = searching("foo")
    @test X.executeSearchEditor(e, X.DEFAULT, X.DEFAULT) &&
        reports() == [("warning", "No search string")]
    @test X.isNil(e.focus_function)

    e = searching("abcdef"; direction=X.NAME_backward, mark=3, caret=1)
    @test X.searchDirectionEditor(e, X.NAME_forward) && selected(e)[1:2] == (1, 3) &&
        X.valInt(e.search_base) == 1
    @test X.searchDirectionEditor(e, X.NAME_backward) && selected(e)[1:2] == (3, 1) &&
        X.valInt(e.search_base) == 3

    e = searching("foo barbaz x"; target="ba", mark=4, caret=6)
    @test X.extendSearchStringToWordEditor(e) && str(e.search_string) == "barbaz"
    @test selected(e) == (4, 10, X.NAME_highlight)
    X.@assign e search_string text("ba")
    @test X.backwardDeleteCharSearchStringEditor(e) && str(e.search_string) == "b"
    @test X.backwardDeleteCharSearchStringEditor(e) && X.isNil(e.search_string)
    @test X.backwardDeleteCharSearchStringEditor(e)

    for save in (X.ON, X.OFF)                               # C tests the pointer, so @off tells the same
        e = searching("abcdef"; mark=3, caret=4)
        e.search_origin = int(1)
        @test X.endIsearchEditor(e, save) && X.isNil(e.focus_function)
        @test selected(e) == (save == X.ON ? 1 : 3, 4, X.NAME_inactive)
        @test reports() == [("status", "Mark saved where search started")]
        @test X.endIsearchEditor(e, save) && isempty(reports())
    end
end

@testset "editor.c a key while searching" begin             # C 3960-4037
    function key(s, id, cmd=nothing; kw...)
        e = searching(s; kw...)
        COMMAND[] = cmd
        return X.IsearchEditor(e, id), selected(e)..., str(e.focus_function)
    end
    on, off = X.NAME_highlight, X.NAME_inactive
    @test key("foo bar", int('b')) == (true, 4, 5, on, "_isearch")
    @test key("a\nb", int(10))[1:4] == (true, 1, 2, on)
    @test key("a\nb", int(13))[1:4] == (true, 1, 2, on)     # return searches for a newline
    @test key("a\tb", int(9))[1:4] == (true, 1, 2, on)
    @test key("abc", int(27); caret=2, mark=2) == (true, 2, 2, off, nothing)
    @test key("abc", int(12); caret=2, mark=2) == (false, 2, 2, off, nothing)       # Control-L
    @test key("abc", int(0); caret=2, mark=2) == (false, 2, 2, off, nothing)        # Control-@
    @test key("abc", int(1); caret=2, mark=2) == (false, 2, 2, off, nothing)        # not printable
    @test key("abc", X.NAME_cursorUp; caret=2, mark=2) == (false, 2, 2, off, nothing)
    @test key("foo barbaz", int(23); target="ba", mark=4, caret=6)[1:4] == (true, 4, 10, on)    # Control-W
    @test key("a b a", int(19), X.NAME_isearchForward; target="a", mark=0, caret=1)[1:4] ==
        (true, 4, 5, on)
    @test key("a b a", int(18), X.NAME_isearchBackward; target="a", mark=4, caret=5)[1:4] ==
        (true, 1, 0, on)

    e = searching("foo bar"; mark=4, caret=5)
    e.search_origin = int(1)
    COMMAND[] = X.NAME_keyboardQuit
    @test !X.IsearchEditor(e, int(7)) && selected(e) == (1, 1, off) &&
        X.isNil(e.focus_function)
    e = searching("foo bar"; target="b", mark=4, caret=5)
    e.search_origin = int(1)
    COMMAND[] = X.NAME_backwardDeleteChar
    @test X.IsearchEditor(e, int(8)) && selected(e) == (1, 1, on) &&
        X.isNil(e.search_string)   # starts again
    @test e.focus_function == X.NAME_StartIsearch
    e = searching("foo bar"; target="ba", mark=4, caret=6)
    e.search_base = int(3)                                  # searches again from the character behind it
    COMMAND[] = X.NAME_backwardDeleteChar
    @test X.IsearchEditor(e, int(8)) && selected(e) == (4, 5, on) &&
        str(e.search_string) == "b"
end

@testset "editor.c keyboard-quit by its row" begin          # C 2603-2611, 5663: the row passes no argument
    e = searching("abcdef"; mark=2, caret=4, status=X.NAME_active)
    @test X.sendPCE(e, X.NAME_keyboardQuit) && X.isNil(e.focus_function)
    @test selected(e) == (2, 4, X.NAME_inactive) && reports() == [("warning", "Quit")]
    @test X.keyboardQuitEditor(e, X.DEFAULT) && reports() == [("warning", "Quit")]
    @test X.valInt(X.getPCE(editor("a\tb"; caret=2), X.NAME_visualColumn)) == 8
    @test (
        length(X.var_editor),
        length(X.send_editor),
        length(X.get_editor),
        length(X.rc_editor)
    ) == (51, 170, 37, 26)
end

@testset "editor.c dynamic abbreviation" begin              # C 4039-4283
    syntax = editor("").text_buffer.syntax
    pattern(s) = X.get_case_pattern(syntax, text(s).data)
    @test map(pattern, ("abc", "Abc", "ABC", "A1", "aBC", "")) == (
        X.NAME_lower, X.NAME_capitalised, X.NAME_upper, X.NAME_upper, X.NAME_lower,
        X.NAME_lower
    )
    function fixed(s, pattern, ec)
        e = editor("xy")
        X.fix_case_and_insert(e.text_buffer, 1, text(s).data, pattern, ec)
        return content(e)
    end
    @test fixed("fOo", X.NAME_upper, false) == "xFOOy" &&
        fixed("fOo", X.NAME_capitalised, false) == "xFooy"
    @test fixed("fOo", X.NAME_lower, false) == "xfooy" &&
        fixed("fOo", X.NAME_upper, true) == "xfOoy"
    @test fixed("", X.NAME_upper, false) == "xy"

    e = editor("")
    modes = [X.nextDabbrevMode(e) for _ in 1:7]
    @test modes[1:6] == [
        X.NAME_user0,
        X.NAME_backwards,
        X.NAME_forwards,
        X.NAME_user1,
        X.NAME_user2,
        X.NAME_user3
    ]
    @test modes[7] === nothing && e.dabbrev_mode == X.NAME_user3
    @test str(X.get_dabbrev_hit_editor(editor("foo barbaz x"), 4)) == "barbaz"
    X.@assign e dabbrev_reject new(:ClassChain, name("Foo"))
    e.exact_case = X.ON
    @test X.dabbrev_reject(e, name("Foo")) && !X.dabbrev_reject(e, name("foo"))
    e.exact_case = X.OFF
    @test X.dabbrev_reject(e, name("foo")) && !X.dabbrev_reject(e, name("fo"))
    @test X.isNil(X.getDabbrevCandidatesEditor(e, X.NAME_user0, name("a")))

    reports()
    @test X.get_dabbrev_target(editor("foo ,"; caret=5)) === nothing
    @test reports() == [("warning", "Not at end of word")]
    e = shown("foobar x foo"; caret=12)
    e.exact_case = X.ON
    @test X.dabbrevExpandEditor(e) && content(e) == "foobar x foobar"
    @test (str(e.dabbrev_target), X.valInt(e.dabbrev_origin), X.valInt(e.dabbrev_pos)) ==
        ("foo", 9, -1)
    @test e.dabbrev_mode == X.NAME_backwards && e.focus_function == X.NAME_DabbrevExpand
    e.caret = int(15)                                       # the record does not follow the insert
    @test X.DabbrevExpandEditor(e, X.DEFAULT) && content(e) == "foobar x foobar"
    @test reports() == [("warning", "Dabbrev: no more hits")] && X.isNil(e.focus_function)
    COMMAND[] = X.NAME_forwardChar
    @test !X.DabbrevExpandEditor(e, int('x'))
    COMMAND[] = X.NAME_keyboardQuit                         # what was typed stays
    e.focus_function = X.NAME_DabbrevExpand
    @test X.DabbrevExpandEditor(e, int(7)) && content(e) == "foobar x foo" &&
        X.isNil(e.focus_function)

    e = shown("foobar x Fo"; caret=11)
    e.exact_case = X.OFF
    @test X.dabbrevExpandEditor(e) && content(e) == "foobar x Foobar"
    e = shown("fooBar x foo"; caret=12)                     # begins as the target: taken as it is
    e.exact_case = X.OFF
    @test X.dabbrevExpandEditor(e) && content(e) == "fooBar x fooBar"
    e = shown("barfoox x foo"; caret=13)                    # a hit inside a word is none
    e.exact_case = X.ON
    reports()
    @test X.dabbrevExpandEditor(e) && content(e) == "barfoox x foo"
    @test reports() == [("warning", "Dabbrev: no more hits")]
end

note(:getScrollStartTextImage, nothing)
note(:getLinesTextImage, int(2))
note(:startTextImage, true)
note(:centerTextImage, true)
note(:ensureCaretInWindowEditor, true)
@testset "editor.c scrolling" begin                         # C 4290-4425
    e = shown("\n"^10; mark=2, caret=4, status=X.NAME_active)
    drawn()
    @test X.scrollVerticalEditor(e, X.NAME_goto, X.NAME_file, int(500)) &&
        e.mark_status == X.NAME_inactive
    # line (10 - 2) * 500 / 1000 = 4 counted from 0
    @test [d for d in drawn() if d[1] == :centerTextImage] ==
        [(:centerTextImage, e.text_image, int(4), X.ONE)]
    @test X.scrollVerticalEditor(e, X.NAME_forwards, X.NAME_file, int(1)) &&
        isempty(drawn())
    @test X.scrollVerticalEditor(e, X.NAME_forwards, X.NAME_line, int(1))
    @test [d[1] for d in drawn()] == [:getScrollStartTextImage]
    @test X.scrollToEditor(e, X.DEFAULT, int(1))
    @test drawn() == [
        (:centerTextImage, e.text_image, int(10), int(1)), (:ensureCaretInWindowEditor, e)
    ]
    # beyond the text: its end (xpce ad7dc10b5)
    @test X.scrollToEditor(e, int(500), int(1)) &&
        drawn()[1] == (:centerTextImage, e.text_image, int(10), int(1))
    @test X.lineToTopOfWindowEditor(e, int(3)) &&
        drawn()[1] == (:centerTextImage, e.text_image, int(4), int(2))
    @test !X.scrollVerticalEditor(editor("a"), X.NAME_goto, X.NAME_file, int(1))    # no text_image
    @test X.showScrollBarEditor(e, X.ON, X.NAME_line)      # not its scroll_bar: nothing to do
end

note(:getScrollStartTextImage, int(6))
@testset "editor.c scrolling to a known start" begin        # C 4378-4381, 4404-4409
    e = shown("\n"^10)
    for (dir, unit) in ((X.NAME_goto, X.NAME_file), (X.NAME_forwards, X.NAME_line))
        drawn()
        @test X.scrollVerticalEditor(e, dir, unit, int(1))
        @test drawn()[2:3] == [
            (:startTextImage, e.text_image, int(6), X.ZERO), (:ensureCaretInWindowEditor, e)
        ]
    end
end

note(:scrollVerticalEditor, true)
@testset "editor.c scroll commands" begin                   # C 4308-4350
    e = shown("abc")
    function scrolled(f, arg)
        drawn()
        f(e, arg) || return nothing
        _, _, dir, unit, amount = only(drawn())
        return str(dir), str(unit), X.valInt(amount)
    end
    @test scrolled(X.scrollDownEditor, X.DEFAULT) == ("backwards", "page", 900)
    @test scrolled(X.scrollDownEditor, int(3)) == ("backwards", "line", 3)
    @test scrolled(X.scrollUpEditor, X.DEFAULT) == ("forwards", "page", 900)
    @test scrolled(X.scrollUpEditor, int(3)) == ("forwards", "line", 3)
    @test scrolled(X.scrollOneLineUpEditor, X.DEFAULT) == ("forwards", "line", 1)
    @test scrolled(X.scrollOneLineDownEditor, X.DEFAULT) == ("backwards", "line", 1)
end

const WIDER = Ref{Any}(nothing)
standin(:getAdvanceFont, (f, s) -> X.toNum(f == WIDER[] ? 9.0 : 8.0))
standin(:ws_clone_ws_font, ref -> nothing)
@testset "editor.c the bold font" begin                     # C 4989-5018
    e = editor("")
    font(family, style) = X.FontObj(new(:ClassFont, family, style, int(12)))
    mono, bold = font(X.NAME_mono, X.NAME_normal), font(X.NAME_mono, X.NAME_bold)
    for f in (mono, bold)
        f.ascent, f.descent = int(12), int(4)
    end
    @test X.isNil(X.boldFontEditor(e, mono, X.NIL)) &&
        X.boldFontEditor(e, mono, bold) == bold
    @test X.boldFontEditor(e, mono, X.DEFAULT) == bold      # mono, bold, of the same points
    mono.ascent = int(13)
    copy = X.boldFontEditor(e, mono, bold)
    @test copy != bold && X.valInt(copy.ascent) == 13 && X.valInt(copy.descent) == 4
    @test X.valInt(bold.ascent) == 12
    WIDER[] = bold
    @test X.isNil(X.boldFontEditor(e, mono, bold))          # another pitch: simulated
    @test X.boldFontEditor(e, FONT, bold) == bold           # no matter for a font that is not mono
end

@testset "editor.c the kill ring" begin                     # C 5916-5982
    @test X.killRegister(X.DEFAULT) === nothing
    @test X.appendKill(text("a")) && str(X.killRegister(X.DEFAULT)) == "a"
    @test X.newKill(text("b")) && X.appendKill(text("c")) &&
        str(X.killRegister(X.DEFAULT)) == "bc"
    @test X.prependKill(text("x")) && str(X.killRegister(X.DEFAULT)) == "xbc"
    ring = X.TextKillRing()
    @test str(X.getElementVector(ring, int(1))) == "a" && X.valInt(ring.size) == 10
    @test str(X.killRegister(int(1))) == "xbc"              # element 0 whatever is asked for, as in C
end

@testset "editor.c the rest" begin
    e = editor("abc")
    @test X.getMasterEditor(e) == e && X.getContainsEditor(e) === nothing
    @test !X.focusNextEditor(e) && !X.focusPreviousEditor(e)        # in no device
end
