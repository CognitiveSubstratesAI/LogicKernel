# ORIGINAL: S13X17B's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X17B.py — the mutation battery of packages/xpce/src/txt/editor.jl, editor.c from line 3662 to its end.
#   tools/mutate.sh run tools/mutants/S13X17B.py packages/xpce/test/test_editor.jl
# No row: what needs a real editor or a display (cut buffers, load, fonts_changed, tab_distance, the class functions);
# the branch of Control-L and Control-@ (both are control characters, which end the search in the same way behind it).
F = "packages/xpce/src/txt/editor.jl"
TARGETS = ["packages/xpce/test/test_editor.jl"]


def row(id, old, new):
    return dict(id=id, file=F, targets=TARGETS, old=old, new=new)


MUTANTS = [
    # incremental search
    row("G1 a saved mark is not where the search started", "selection_editor(e, e.search_origin, DEFAULT, NAME_inactive)",
        "selection_editor(e, DEFAULT, DEFAULT, NAME_inactive)"),
    row("G2 the end of a search tells nothing", 'CtoName("Mark saved where search started")', "NAME_"),
    row("G3 a hit is not passed over", "                start += len\n", ""),
    row("G4 a hit is changed for one character only", "ChangedRegionEditor(e, toInt(start), toInt(start + len))",
        "ChangedRegionEditor(e, toInt(start), toInt(start + 1))"),
    row("G5 the hits are found in any case", "ec = e.exact_case == ON\n", "ec = true\n"),
    row("G6 a search forward never wraps", "wrapped = valInt(caret) < valInt(ed.search_origin)", "wrapped = false"),
    row("G7 a wrapped search is not told as over", "@assign ed search_wrapped NAME_overWrapped",
        "@assign ed search_wrapped NAME_wrapped"),
    row("G8 the word starts at the caret", "        start = sub(end_, size)\n", "        start = end_\n"),
    row("G9 the last character stays in the search string", "deleteString(e.search_string, sub(size, ONE), DEFAULT)", "nothing"),
    row("G10 an empty search string stays", "        if size == ONE\n", "        if size == ZERO\n"),
    row("G11 the same hit is found again", "isDefault(chr) && e.mark != e.caret && (start += times)", "nothing"),
    row("G12 a failed search does not start again", "            @assign e search_wrapped_warned ON\n",
        "            @assign e search_wrapped_warned OFF\n"),
    row("G13 backwards the base is behind the hit", "toInt(fwd ? hit_start : hit_end - 1)", "toInt(fwd ? hit_start : hit_end)"),
    row("G14 a character moves the base", "    if isDefault(chr) && isDefault(from)\n", "    if isDefault(from)\n"),
    row("G15 the direction changes, the mark stays",
        'valInt(e.caret) < valInt(e.mark) &&\n                selection_editor(e, e.caret, e.mark, DEFAULT)', "nothing"),
    row("G16 quit leaves the selection at the hit", "selection_editor(e, e.search_origin, e.search_origin, NAME_inactive)",
        "nothing"),
    row("G17 a search that lost its string goes on", "            e.caret = e.search_origin  # re-start\n", ""),
    row("G18 return is no newline", "chr = toInt(Control(Int('J')))", "chr = toInt(Control(Int('M')))"),
    row("G19 Control-W is no command", "    elseif c == Control(Int('W'))\n", "    elseif c == -9\n"),
    row("G20 a control character is searched for", 'tisprint(e.text_buffer.syntax, valInt(chr)) &&\n        return', "true && return"),
    row("G21 the row of keyboard_quit has no method", "keyboardQuitEditor(e) = keyboardQuitEditor(e, DEFAULT)\n", ""),
    # dynamic abbreviation
    row("G22 any text before the caret is a target", "        if !tisalnum(tb.syntax, fetch_textbuffer(tb, n))\n", "        if false\n"),
    row("G23 the target is no hit to pass over", "    appendChain(e.dabbrev_reject, target)\n", ""),
    row("G24 the hit is the target only", "        tisalnum(tb.syntax, c) || break\n", "        end_ - start < 3 || break\n"),
    row("G25 one capital is all capitals", "tislower(syntax, str_fetch(s, i)) && return NAME_capitalised", "nothing"),
    row("G26 capitalised is all capitals", "            str_downcase(copy, 1, size)\n", "            str_upcase(copy, 1, size)\n"),
    row("G27 exact text gets the case of the pattern", "    if ec\n        insert_textbuffer(tb, where_, 1, insert)\n",
        "    if false\n        insert_textbuffer(tb, where_, 1, insert)\n"),
    row("G28 no search forwards", "        @assign e dabbrev_mode NAME_forwards\n", "        @assign e dabbrev_mode NAME_user1\n"),
    row("G29 case never matters", "        !ec && str_icase_eq(candidate.data, reject.data) && return true\n",
        "        str_icase_eq(candidate.data, reject.data) && return true\n"),
    row("G30 a hit inside a word is one", "if hit_pos != 0 && tisalnum(tb.syntax, fetch_textbuffer(tb, hit_pos - 1))", "if false"),
    row("G31 a hit that begins as the target gets its case", "str_prefix(Name(hit).data, target) ? true : ec", "ec"),
    row("G32 quit removes the target too", "start = add(e.dabbrev_origin, toInt(target.s_size))", "start = e.dabbrev_origin"),
    # scrolling
    row("G33 down is up", "sendPCE(e, NAME_scrollVertical, NAME_backwards, unit, arg)",
        "sendPCE(e, NAME_scrollVertical, NAME_forwards, unit, arg)"),
    row("G34 one line is a page", "scrollUpEditor(e, toInt(UArg_editor(arg)))", "scrollUpEditor(e, arg)"),
    row("G35 the last line can be the first of the view", "div((size - view_) * valInt(amount), 1000)",
        "div(size * valInt(amount), 1000)"),
    row("G36 lines are counted from 0", "start_of_line_n_textbuffer(tb, target + 1)", "start_of_line_n_textbuffer(tb, target)"),
    row("G37 the first line of a window is 1", "normalise_index_editor(e, e.caret), toInt(UArg_editor(arg) - 1)",
        "normalise_index_editor(e, e.caret), toInt(UArg_editor(arg))"),
    # the selection
    row("G38 the origin's character is not in a selection backwards", "        to = from + 1\n        from = tmp\n",
        "        to = from\n        from = tmp\n"),
    row("G39 a word ends at the caret", "while to < e.text_buffer.size && WordKind(Fetch(e, to))", "while false"),
    row("G40 a line has no end of line", "        to += 1\n    end\n\n    # Snap", "    end\n\n    # Snap"),
    row("G41 a selection starts with a mark", "while from > 0 && uchar_display_width(Fetch(e, from) % UInt32) == 0", "while false"),
    row("G42 a selection ends before a mark", "while to < size && uchar_display_width(Fetch(e, to) % UInt32) == 0", "while false"),
    row("G43 a highlight stays one", "        if e.mark_status == NAME_highlight\n            status_ = NAME_inactive\n",
        "        if false\n            status_ = NAME_inactive\n"),
    row("G44 the old selection is not drawn again", "        e.caret != e.mark && ChangedRegionEditor(e, e.mark, e.caret)\n", ""),
    row("G45 the new selection is not drawn", "        from != to && ChangedRegionEditor(e, from, to)\n", ""),
    row("G46 a line is without its newline", "    newline == ON && (to = add(to, ONE))\n", ""),
    row("G47 the start is the caret", "e.mark != e.caret && return e.mark", "e.mark != e.caret && return e.caret"),
    row("G48 what was deleted stays selected", "    rval && selection_editor(e, from, from, NAME_inactive)\n", ""),
    # edits by program
    row("G49 text is appended at the caret", "insert_textbuffer(e.text_buffer, e.text_buffer.size, 1, s)",
        "insert_textbuffer(e.text_buffer, Caret(e), 1, s)"),
    row("G50 a deleted line leaves its newline", "deleteTextBuffer(e.text_buffer, from, sub(add(to, ONE), from))",
        "deleteTextBuffer(e.text_buffer, from, sub(to, from))"),
    row("G51 the file stays after clear", "NAME_inactive)\n    @assign e file NIL\n", "NAME_inactive)\n"),
    row("G52 the line is read again", "    CaretEditor(e, add(to, ONE))\n", "    CaretEditor(e, to)\n"),
    row("G53 every character is one column", "            col += uchar_display_width(c % UInt32)\n        end\n        sol += 1\n",
        "            col += 1\n        end\n        sol += 1\n"),
    row("G54 half a wide character is a place", "            col + w > dcol && break    # would overshoot wide char boundary\n", ""),
    row("G55 a column goes on in the next line", "        if ch == Int('\\n')\n            return toInt(pos)\n",
        "        if false\n            return toInt(pos)\n"),
    # fonts, changes, the kill ring
    row("G56 fonts of another pitch are used", "            if af != ab\n", "            if false\n"),
    row("G57 the bold font keeps its ascent", "                @assign bold ascent font.ascent\n", ""),
    row("G58 a copy for a font that is not mono", "        if font.family == NAME_mono\n", "        if true\n"),
    row("G59 an insert at the index moves it", "a > 0 && return i > w ? i + a : i ", "a > 0 && return i >= w ? i + a : i "),
    row("G60 an insert at the caret does not move it", "a > 0 && return i >= w ? i + a : i", "a > 0 && return i > w ? i + a : i"),
    row("G61 the ring of marks stays", "        notNil(p[i]) && (p[i] = toInt(update_caret_on_insert(valInt(p[i]), w, a)))\n", ""),
    row("G62 the internal mark stays", "    e.internal_mark = update_index_on_insert(e.internal_mark, w, a)\n", ""),
    row("G63 the ring of kills has nine places", "fillVector(ring, NIL, ZERO, toInt(9))", "fillVector(ring, NIL, ZERO, toInt(8))"),
    row("G64 a kill is put before", "getAppendCharArray(old, ca)", "getAppendCharArray(ca, old)"),
    row("G65 a kill is put behind", "getAppendCharArray(ca, old)", "getAppendCharArray(old, ca)"),
    row("G66 a new kill replaces the last", "    shiftVector(ring, ONE)\n    elementVector(ring, ZERO, ca)\n",
        "    elementVector(ring, ZERO, ca)\n"),
]
