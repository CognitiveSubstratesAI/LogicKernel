# ORIGINAL: S13X19's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X19.py — the mutation battery of packages/xpce/src/txt/: keybinding.jl, textimage.jl, textmargin.jl.
#   tools/mutate.sh run tools/mutants/S13X19.py packages/xpce/test/test_textimage.jl
TXT = "packages/xpce/src/txt/"
TARGETS = [
    "packages/xpce/test/test_keybinding.jl",
    "packages/xpce/test/test_textimage.jl",
    "packages/xpce/test/test_textmargin.jl",
]
MUTANTS = [
    dict(id="K1 a table inherits nothing", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''                appendChain(kb.defaults, kb2)
''', new='''                nothing
'''),
    dict(id="K2 none does not hide a binding", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''        cmd == NAME_none && return nothing             # hides an inherited binding
''', new=''''''),
    dict(id="K3 a character from 128 on is unbound", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''c >= 128 && inserts_printable(kb) && return NAME_insertSelf''',
         new='''c >= 0x110000 && inserts_printable(kb) && return NAME_insertSelf'''),
    dict(id="K4 the default function is not set", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''            @assign kb default_function row.function
''', new='''            nothing
'''),
    dict(id="K5 insert stops before the tilde", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''for i in Int(' '):(DEL - 1)''', new='''for i in Int(' '):(DEL - 2)'''),
    dict(id="K6 a digit argument ends at 8", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''for digit in '0':'9'
''', new='''for digit in '0':'8'
'''),
    dict(id="K7 <-binding looks in the table alone", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''        add_matching_bindings(cell.value, func, ch)
''', new='''        nothing
'''),
    dict(id="K8 a sequence hidden by none is bound", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''return cmd !== nothing && cmd != NAME_none''', new='''return cmd !== nothing'''),
    dict(id="K9 a quoted key keeps the status", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''        reset |= RESET_STATUS
''', new=''''''),
    dict(id="K10 a reset keeps the argument", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''    @assign kb argument DEFAULT

    return SUCCEED
''', new='''    return SUCCEED
'''),
    dict(id="K11 a lookup does not fill the table again", file=TXT + "keybinding.jl", targets=TARGETS[:1],
         old='''        initialiseKeyBinding(kb, name, argc, argv) || return nothing

''', new=''''''),
    dict(id="I1 a delete ahead moves by one less", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''w + a < v && return v - a''', new='''w + a < v && return v - a + 1'''),
    dict(id="I2 the last line does not move with an insert", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''for line in 0:(ti.map.length)                  # Last as well!!''', new='''for line in 0:(ti.map.length - 1)'''),
    dict(id="I3 a tab stop at x is passed over", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''            if s >= x
''', new='''            if s > x + 1
'''),
    dict(id="I4 wrap at one pixel more", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''        if x >= right_margin
''', new='''        if x > right_margin
'''),
    dict(id="I5 word wrap never breaks at a blank", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''ti.wrap == NAME_word && last_break > 0''', new='''ti.wrap == NAME_word && last_break > 1000'''),
    dict(id="I7 the line's height leaves the descent out", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''    l.h = ascent + descent
''', new='''    l.h = ascent
'''),
    dict(id="I8 a line keeps its layout when the text changed", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''(l.var"end" < ti.change_start || l.start >= ti.change_end)''', new='''true'''),
    dict(id="I9 end of file is not seen", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''                eof_in_window = ON
''', new='''                eof_in_window = OFF
'''),
    dict(id="I10 the column is one too low", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''                x[] = li + 1
''', new='''                x[] = li
'''),
    dict(id="I11 the skipped lines are not counted", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''            startline -= 1
            skip += 1
''', new='''            startline -= 1
'''),
    dict(id="I12 a paragraph starts at its newline", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''return eof[] != 0 ? index : index + 1''', new='''return index'''),
    dict(id="I13 lines up: one line short", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''            n = i + 1 - lines
''', new='''            n = i + 2 - lines
'''),
    dict(id="I14 the caret goes down two lines", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''        ly += ud
''', new='''        ly += ud + 1
'''),
    dict(id="I15 cut lines are not marked", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''                l.ends_because |= END_CUT
''', new=''''''),
    dict(id="I16 end of line is behind the newline", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''return toInt(l.var"end" - 1)''', new='''return toInt(l.var"end")'''),
    dict(id="I17 enough is visible at once", file=TXT + "textimage.jl", targets=TARGETS[1:2],
         old='''        if v >= minv
''', new='''        if v >= 0
'''),
    dict(id="M1 the icon sticks to the top of the line", file=TXT + "textmargin.jl", targets=TARGETS[2:],
         old='''iy = y + div(tl.h - ah, 2)''', new='''iy = y'''),
    dict(id="M2 icons do not wrap", file=TXT + "textmargin.jl", targets=TARGETS[2:],
         old='''                    btm = y
                end
                if y == tl.y''', new='''                end
                if y == tl.y'''),
    dict(id="M3 the larger factor scales the icon", file=TXT + "textmargin.jl", targets=TARGETS[2:],
         old='''f = min(mw / max(mw, iw), mh / max(mh, ih))''', new='''f = max(mw / max(mw, iw), mh / max(mh, ih))'''),
    dict(id="M4 find returns nothing", file=TXT + "textmargin.jl", targets=TARGETS[2:],
         old='''func(m, x, iy, fragment, ctx) && return fragment''', new='''func(m, x, iy, fragment, ctx) && return nothing'''),
    dict(id="M5 the right edge is outside the icon", file=TXT + "textmargin.jl", targets=TARGETS[2:],
         old='''ex <= x + iw[]''', new='''ex < x + iw[]'''),
    dict(id="M6 forAll goes on after a failure", file=TXT + "textmargin.jl", targets=TARGETS[2:],
         old='''func(m, x, iy, fragment, ctx) || return nothing''', new='''func(m, x, iy, fragment, ctx)'''),
]
