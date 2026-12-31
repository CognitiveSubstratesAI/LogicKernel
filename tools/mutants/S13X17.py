# ORIGINAL: S13X17's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X17.py — the mutation battery of packages/xpce/src/txt/editor.jl, editor.c to line 3660.
#   tools/mutate.sh run tools/mutants/S13X17.py packages/xpce/test/test_editor.jl
# Functions that send to the editor have no test and no row here. From line 3662 on: S13X17B.py.
F = "packages/xpce/src/txt/editor.jl"
TARGETS = ["packages/xpce/test/test_editor.jl"]
MUTANTS = [
    dict(id="E1 a selection needs no two ends", file=F, targets=TARGETS,
         old='''HasSelection(e::Editor)::Bool = e.mark != e.caret && ''', new='''HasSelection(e::Editor)::Bool = '''),
    dict(id="E2 a region backwards has its first character only behind", file=F, targets=TARGETS,
         old='''(l > h && i >= h && i < l)''', new='''(l > h && i > h && i < l)'''),
    dict(id="E3 the default argument is 0", file=F, targets=TARGETS,
         old='''isDefault(arg) ? 1 : valInt(arg)''', new='''isDefault(arg) ? 0 : valInt(arg)'''),
    dict(id="E4 rounding goes down", file=F, targets=TARGETS,
         old='''div(n + (r - 1), r) * r''', new='''div(n, r) * r'''),
    dict(id="E5 a region is not put in order", file=F, targets=TARGETS,
         old='''if valInt($f) > valInt($t)''', new='''if valInt($f) < valInt($t)'''),
    dict(id="E6 the cache does not start again when back", file=F, targets=TARGETS,
         old='''    if i < fc.index ''', new='''    if false && i < fc.index '''),
    dict(id="E7 a fragment is active on the character behind it", file=F, targets=TARGETS,
         old='''i >= c.fragment.start + c.fragment.length''', new='''i > c.fragment.start + c.fragment.length'''),
    dict(id="E8 the first cell stays in the chain", file=F, targets=TARGETS,
         old='''prev === nothing ? (fc.active = c.next)''', new='''prev === nothing ? nothing'''),
    dict(id="E9 the longer fragment gives the background", file=F, targets=TARGETS,
         old='''isDefault(bg) || len < bgl''', new='''isDefault(bg) || len > bgl'''),
    dict(id="E10 a hidden fragment is shown", file=F, targets=TARGETS,
         old='''if st.attributes & TXT_HIDDEN != 0''', new='''if false'''),
    dict(id="E11 the margins do not add up", file=F, targets=TARGETS,
         old='''lm += valInt(st.left_margin)''', new='''lm = valInt(st.left_margin)'''),
    dict(id="E12 no end is told", file=F, targets=TARGETS,
         old='''    @label out_eof
    eof[] = 1''', new='''    @label out_eof
    eof[] = 0'''),
    dict(id="E13 an index before the text stays", file=F, targets=TARGETS,
         old='''    if index < 0
        index = 0''', new='''    if index < 0
        index = -1'''),
    dict(id="E14 the selection is not marked", file=F, targets=TARGETS,
         old='''tc.attributes ⊻= TXT_HIGHLIGHTED''', new='''tc.attributes ⊻= 0x00'''),
    dict(id="E15 the bold attribute stays", file=F, targets=TARGETS,
         old='''tc.attributes &= ~TXT_BOLDEN''', new='''tc.attributes &= 0xff'''),
    dict(id="E16 the base character is no part of the cluster", file=F, targets=TARGETS,
         old='''uchar_display_width(Fetch(e, index + 1) % UInt32) == 0''', new='''uchar_display_width(Fetch(e, index + 1) % UInt32) == 9'''),
    dict(id="E17 an index may be past the text", file=F, targets=TARGETS,
         old='''valInt(index) > e.text_buffer.size && return toInt(e.text_buffer.size)''', new='''false && return index'''),
    dict(id="E18 a cluster ends at its base character", file=F, targets=TARGETS,
         old='''while pos < size && uchar_display_width(''', new='''while false && uchar_display_width('''),
    dict(id="E19 a cluster starts at its last mark", file=F, targets=TARGETS,
         old='''while pos > 0 && uchar_display_width(''', new='''while false && uchar_display_width('''),
    dict(id="E20 transposes at the end of the text", file=F, targets=TARGETS,
         old='''if caret >= 1 && caret < e.text_buffer.size''', new='''if caret >= 1'''),
    dict(id="E21 gosmacs transposes from the first character on", file=F, targets=TARGETS,
         old='''    if caret >= 2
''', new='''    if caret >= 1
'''),
    dict(id="E22 a wide char has a case", file=F, targets=TARGETS,
         old='''c = Fetch(e, caret - 1) % Int8     # C: `char c`''', new='''c = Fetch(e, caret - 1)'''),
    dict(id="E23 an upper case letter stays", file=F, targets=TARGETS,
         old='''c = towlower(c) % Int8''', new='''c = c'''),
    dict(id="E24 the blanks before the caret stay", file=F, targets=TARGETS,
         old='''    while f > 0 && tisblank(syntax, Fetch(e, f - 1))''', new='''    while false'''),
    dict(id="E25 every line is blank", file=F, targets=TARGETS,
         old='''        tisendsline(tb.syntax, c) && return SUCCEED
        return FAIL''', new='''        return SUCCEED'''),
    dict(id="E26 a tab indents by one", file=F, targets=TARGETS,
         old='''col = Round_editor(col, valInt(e.tab_distance))
        elseif c == Int('\\b')''', new='''col += 0
        elseif c == Int('\\b')'''),
    dict(id="E27 the spaces that stand there are added again", file=F, targets=TARGETS,
         old='''spaces -= match - tabs''', new='''spaces -= 0'''),
    dict(id="E28 the tabs that stand there are added again", file=F, targets=TARGETS,
         old='''        tabs -= match
''', new='''        tabs -= 0
'''),
    dict(id="E29 a column below 0 is used", file=F, targets=TARGETS,
         old='''    col < 0 && (col = 0)
''', new=''''''),
    dict(id="E30 always tabs", file=F, targets=TARGETS,
         old='''    if tb.indent_tabs == OFF
        tabs[] = 0
    else
        tabs[] = div(col, valInt(e.tab_distance))''', new='''    if false
        tabs[] = 0
    else
        tabs[] = div(col, valInt(e.tab_distance))'''),
    dict(id="E31 a region is indented on its first line only", file=F, targets=TARGETS,
         old='''        indentOneLineEditor(e, from, arg)
        from = getScanTextBuffer(tb, from, NAME_line, ONE, NAME_start)''', new='''        indentOneLineEditor(e, from, arg)
        from = to'''),
    dict(id="E32 a region is aligned on its first line only", file=F, targets=TARGETS,
         old='''        alignOneLineEditor(e, from, arg)
        from = getScanTextBuffer(tb, from, NAME_line, ONE, NAME_start)''', new='''        alignOneLineEditor(e, from, arg)
        from = rto[]'''),
    dict(id="E33 a negative fill column is the right margin", file=F, targets=TARGETS,
         old='''elseif UArg_editor(arg) > 0
        @assign e right_margin arg''', new='''elseif true
        @assign e right_margin arg'''),
    dict(id="E34 the search that starts is none", file=F, targets=TARGETS,
         old='''e.focus_function == NAME_Isearch || e.focus_function == NAME_StartIsearch''', new='''e.focus_function == NAME_Isearch'''),
    dict(id="E35 the character of the call is not used", file=F, targets=TARGETS,
         old='''    else
        c[] = valInt(chr) % UInt32''', new='''    else
        c[] = 0'''),
]
