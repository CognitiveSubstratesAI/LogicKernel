# ORIGINAL: S13X33's mutant list — no swipl-devel counterpart.
# tools/mutants/S13X33.py — the mutation battery of packages/xpce/src/txt/terminal.jl, terminal_2.jl and terminal_3.jl.
#   tools/mutate.sh run tools/mutants/S13X33.py packages/xpce/test/test_terminal.jl
# The format is mutate_drive.py's.
SRC = "packages/xpce/src/txt/"
TARGETS = ["packages/xpce/test/test_terminal.jl"]
FILES = {'A': 'terminal.jl', 'B': 'terminal_2.jl', 'C': 'terminal_3.jl'}


def _m(id, old, new):
    return dict(id=id, file=SRC + FILES[id[0]], targets=TARGETS, old=old, new=new)


MUTANTS = [
    _m('A1 the background starts a bit early', 's === :bg && return Int(r >> 20)', 's === :bg && return Int(r >> 19)'),
    _m('A2 strike and italic change places', 'UInt32(strike) << 6 |', 'UInt32(strike) << 7 |'),
    _m('A3 a copied line forgets its wrap', '    dst.softreturn = src.softreturn\n', ''),
    _m('A4 the ring has one line more', 'i < b.height - 1 ? i + 1 : 0', 'i < b.height ? i + 1 : 0'),
    _m('A5 the ring goes back to the wrong end', 'i > 0 ? i - 1 : b.height - 1', 'i > 0 ? i - 1 : b.height'),
    _m('A6 the right half of a wide character has no column', 'tc.code == 0 && return 1           #', 'tc.code == 0 && return 0           #'),
    _m('A7 a wide base counts two columns', 'tc.flags.width == 2 && return 1    #', 'tc.flags.width == 2 && return 2    #'),
    _m('A8 the placeholder is skipped like a mark', 'text[cell + 1].flags.width == 0 &&\n                  text[cell + 1].code != 0', 'text[cell + 1].flags.width == 0'),
    _m('A9 no cells past the end', '    col < vcol && (cell += vcol - col) #', '    #'),
    _m('A10 no columns past the end', '    cell > lim && (col += cell - lim)  #', '    #'),
    _m('A11 a small turn is no notch', 'n == 0 && (n = if deg > 0\n        1\n    elseif deg < 0\n', 'n == 0 && (n = if false\n        1\n    elseif false\n'),
    _m('A12 the wheel scrolls one line', 'const WHEEL_LINES = 3', 'const WHEEL_LINES = 1'),
    _m('A14 the report counts columns from 0', '    col += 1                           # the wire format is 1-based\n', ''),
    _m('A15 every release is a press', "release ? 'm' : 'M'", "'M'"),
    _m('A16 the button that came up is told', 'release && (cb = (cb & ~3) | MOUSE_BUTTON_NONE)', 'false && (cb = (cb & ~3) | MOUSE_BUTTON_NONE)'),
    _m('A17 column 224 is reported', 'const MOUSE_MAX_X10 = 223 ', 'const MOUSE_MAX_X10 = 224 '),
    _m('A18 X10 hears of releases', 'b.mouse_tracking == 9 && return false', 'false && return false'),
    _m('A19 mode 1000 hears of drags', 'b.mouse_tracking < 1002 && return false', 'b.mouse_tracking < 1000 && return false'),
    _m('A20 mode 1002 hears of moves', 'b.mouse_tracking < 1003 && return false', 'b.mouse_tracking < 1002 && return false'),
    _m('A21 a cell is reported again', 'col[] == b.mouse_col && row[] == b.mouse_row && return true', 'false && return true'),
    _m('A22 motion is not marked', '        cb |= MOUSE_MOTION\n', ''),
    _m('A23 no margin under the mouse', 'col = trunc(Int, (valInt(x[]) - b.cw) / b.cw)', 'col = trunc(Int, valInt(x[]) / b.cw)'),
    _m('A24 a drag below scrolls a line less', 'lines = 1 + div(y - h, b.ch)', 'lines = div(y - h, b.ch)'),
    _m('A25 a drag is not limited to the window', 'abs(lines) > b.window_size && (lines =', 'false && (lines ='),
    _m('B1 Page Up is never the client\'s', '(rlc_alt_screen(b) || rlc_client_owns_terminal(b))', 'false'),
    _m('B2 every number belongs to the client', 'isInteger(ev.id) && valInt(ev.id) < 32', 'isInteger(ev.id)'),
    _m('B3 meta is told as shift', 'b & BUTTON_meta != 0 && (m |= 0x2)', 'b & BUTTON_meta != 0 && (m |= 0x1)'),
    _m('B4 application keys are CSI', 'return string(S_ESC, "O", Char(final))', 'return string(S_ESC, "[", Char(final))'),
    _m('B5 shift is added twice', 'return (m | 0x1) + 1', 'return m + 2'),
    _m('B6 control-space is a space', 'btns & BUTTON_control != 0 && (chr = 0)', 'false && (chr = 0)'),
    _m('B8 F13 is F1', '            mod = shifted_modifier(mod)\n', ''),
    _m('B9 F5 is F6', 'tilde[fn - 5 + 1]', 'tilde[fn - 5 + 2]'),
    _m('B11 alt sends no ESC', 'btns & BUTTON_meta != 0 && chr >= 0 && chr < 128', 'false'),
    _m('B12 the place must be exact', 'pos[i + 1].cell >= cell && return i', 'pos[i + 1].cell == cell && return i'),
    _m('B13 a repeat stays', 'repeat && (start += fwd ? 1 : -1)', 'false && (start += fwd ? 1 : -1)'),
    _m('B14 a lost base starts at the other end', 'start < 0 && return fwd ? 0 : len', 'start < 0 && return fwd ? len : 0'),
    _m('B15 surrogates are characters', '(c >= 0xD800 && c <= 0xDFFF) ||', 'false ||'),
    _m('B16 only plane 0 has non-characters at its end', 'c & 0xFFFE == 0xFFFE ', 'c == 0xFFFE '),
    _m('B17 the paste is not closed', '    b.bracketed_paste_mode && rlc_send(b, bsm_end, ncodeunits(bsm_end))\n', ''),
    _m('C1 a new block has a continuation', 'a.cont_char = ANCHOR_NONE', 'a.cont_char = 0'),
    _m('C3 a name is not cut', 'o - 1 < size - 8 || break', 'o - 1 < size || break'),
    _m('C5 every mask changes a line', 'changed |= mask & 0x1 != 0', 'changed |= mask != 0'),
    _m('C6 a cell owns the first pixel of the next one', '(col + w) * trunc(Int, b.cw) > x && break', '(col + w) * trunc(Int, b.cw) >= x && break'),
    _m('C8 a hard line is part of the one above', 'b.lines[PrevLine(b, line) + 1].softreturn', 'true'),
    _m('C9 a newline costs nothing', 'tl.softreturn || (n += 1)', 'false && (n += 1)'),
]
