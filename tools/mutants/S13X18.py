# ORIGINAL: S13X18's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X18.py — the mutation battery of packages/xpce/src/txt/: textbuffer.jl, undo.jl, fragment.jl, textcursor.jl
# and the character type of the regular expression engine.
#   tools/mutate.sh run tools/mutants/S13X18.py packages/xpce/test/test_textbuffer.jl
# undo.jl and fragment.jl run inside every insert and delete of a text buffer, so the mutants of textbuffer.jl run their tests too.
TXT = "packages/xpce/src/txt/"
T = "packages/xpce/test/"
UNDO = [T + "test_undo.jl", T + "test_textbuffer.jl"]
FRAGMENT = [T + "test_fragment.jl", T + "test_textbuffer.jl"]
CURSOR = [T + "test_textcursor.jl"]
TARGETS = [
    "packages/xpce/test/test_textbuffer.jl",
    "packages/xpce/test/test_undo.jl",
    "packages/xpce/test/test_fragment.jl",
    "packages/xpce/test/test_textcursor.jl",
    "packages/xpce/test/test_rgx.jl",
]
BUFFER = TARGETS[:3]
MUTANTS = [
    dict(id="R1 the engine has a character type of its own", file="packages/xpce/src/rgx/regcustom.jl",
         targets=[T + "test_textbuffer.jl", T + "test_rgx.jl"],
         old='''const charW = UInt32''', new='''const charW = Int32'''),
    dict(id="B1 the gap moves up without its last character", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''Address(tb, tb.gap_start, tb.gap_end, shift)''', new='''Address(tb, tb.gap_start, tb.gap_end, shift - 1)'''),
    dict(id="B2 an insert leaves the fragments", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''    shift && shift_fragments(tb, where_, grow)
''', new=''''''),
    dict(id="B3 a delete past the start does nothing", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''            length = -where_
''', new='''            length = 0
'''),
    dict(id="B4 a fragment loses what is deleted behind it", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''f.length += (to - (f.start + f.length)) + shift''', new='''f.length += shift'''),
    dict(id="B5 a fragment moves by the whole delete", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''f.start -= -shift - reduce''', new='''f.start -= -shift'''),
    dict(id="B6 a comment of two characters is code", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''            state = SST_COMMENT2
''', new='''            state = SST_PLAIN
'''),
    dict(id="B7 a keyword ends one character early", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''end_[] = here + i + 1''', new='''end_[] = here + i'''),
    dict(id="B8 every syntax type is asked for", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''    if isDefault(types) || memberChain(types, type)
''', new='''    if true
'''),
    dict(id="B9 a character of two UTF-16 units counts once", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''                    !isA && chr > 0xffff && (pos.pos += 1)
''', new=''''''),
    dict(id="B10 transpose leaves the middle mirrored", file=TXT + "textbuffer.jl", targets=BUFFER,
         old='''    mirror_textbuffer(tb, f1 + t2 - f2 + 1, t2 + f1 - t1 - 1)
''', new=''''''),
    dict(id="U1 an insert at the end of the last one is a cell of its own", file=TXT + "undo.jl", targets=UNDO,
         old='''            if i.where + i.len == where_
''', new='''            if false
'''),
    dict(id="U2 a change backwards adds its UTF-16 length", file=TXT + "undo.jl", targets=UNDO,
         old='''uc.u16_len = u16_range_length(tb, where_, len)
                    @DEBUG''', new='''uc.u16_len += u16_range_length(tb, where_, len)
                    @DEBUG'''),
    dict(id="U3 no checkpoint is kept", file=TXT + "undo.jl", targets=UNDO,
         old='''        ub.checkpoint = ub.head
''', new='''        ub.checkpoint = NOCHECKPOINT
'''),
    dict(id="U4 a cell may grow into its own bytes", file=TXT + "undo.jl", targets=UNDO,
         old='''(ub.tail.address <= cell.address && SizeAfter(ub, size))''',
         new='''(ub.tail.address <= cell.address && SizeAfter(ub, size - cell.size))'''),
    dict(id="U5 a sequence may fill the whole buffer", file=TXT + "undo.jl", targets=UNDO,
         old='''Between(ub, ub.free, ub.lastmark.address) >= ub.size ÷ 2''',
         new='''Between(ub, ub.free, ub.lastmark.address) >= ub.size'''),
    dict(id="U6 too much text starts the changes again", file=TXT + "undo.jl", targets=UNDO,
         old='''            else
                @assign tb lsp_changes NIL
''', new='''            else
                @assign tb lsp_changes DEFAULT
'''),
    dict(id="F1 the smallest fragment first, from the start", file=TXT + "fragment.jl", targets=FRAGMENT,
         old='''b.next.length > f.length''', new='''b.next.length < f.length'''),
    dict(id="F2 the smallest fragment first, from the end", file=TXT + "fragment.jl", targets=FRAGMENT,
         old='''b.length < f.length''', new='''b.length > f.length'''),
    dict(id="F3 the last fragment is not replaced", file=TXT + "fragment.jl", targets=FRAGMENT,
         old='''        @assign f.textbuffer last_fragment f.prev
''', new='''        @assign f.textbuffer last_fragment NIL
'''),
    dict(id="C1 ->image drops the hot spot", file=TXT + "textcursor.jl", targets=CURSOR,
         old='''imageTextCursor(c, image, TextCursor(c).hot_spot)''', new='''imageTextCursor(c, image, NIL)'''),
    dict(id="C2 the style image needs nothing", file=TXT + "textcursor.jl", targets=CURSOR,
         old='''    if style == NAME_image && (isNil(c.image) || isNil(c.hot_spot))
''', new='''    if false
'''),
]
