"""S13PKNAMES: packages/libedit/winconsole4pl.c and the package names without a marker."""
W = 'packages/libedit/winconsole4pl.jl'
T1 = 'test/core_lang/test_s13pknames_wb.jl'
TARGETS = [T1]


def m(i, file, old, new, targets=(T1,)):
    return dict(id='S13PKNAMES-' + i, file=file, old=old, new=new, targets=list(targets))


MUTANTS = [
    m('W1', W, '        c.allocated = false\n', '        nothing\n'),
    m('W2', W, "    while len > 0 && msgw[len] in (UInt16('\\r'), UInt16('\\n'), UInt16('.'), UInt16(' '))", "    while len > 0 && msgw[len] in (UInt16('\\r'), UInt16('\\n'))"),
    m('W3', W, 'cols - 1, rows - 1) ||', 'cols, rows) ||'),
    m('W4', W, '(cols < 2 || rows < 2)', '(cols < 2 && rows < 2)'),
    m('W5', W, '    c.hOut != C_NULL && return PL_permission_error', '    false && return PL_permission_error'),
    m('W6', W, 'mode | WINCON_EXTENDED_FLAGS)', 'mode)'),
    m('W7', W, 'mode &= ~(WINCON_QUICK_EDIT_MODE | WINCON_MOUSE_INPUT)', 'mode &= ~WINCON_MOUSE_INPUT'),
    m('W8', W, '        free_wincon(w, c)\n        return false                                        # exception', '        return false                                        # exception'),
    m('W9', W, '    c.hProcess != C_NULL && w.close_handle(c.hProcess)\n', ''),
    m('W10', W, 'timeout < 0 ? Int(WIN32_INFINITE) : timeout', 'timeout'),
    m('W11', W, '    rc == WINCON_WAIT_TIMEOUT && return false\n', ''),
    m('W12', W, 'UInt32(i == 0)', 'UInt32(1)'),
    m('W13', W, '        done += written\n', '        done = n\n'),
    m('W14', W, '        written == 0 && break\n', '        written == 0 && return false\n'),
    m('W15', W, 'csbi.X - csbi.Left)', 'csbi.X)'),
    m('W16', W, 'row > csbi.Bottom - csbi.Top)', 'row > csbi.Bottom)'),
    m('W17', W, 'csbi.Right, csbi.Top + row)', 'csbi.Right, row)'),
    m('W18', W, '                push!(text, ch)\n            end\n            continue\n', '                nothing\n            end\n            continue\n'),
    m('W19', W, "    while !isempty(text) && text[end] == UInt16(' ')\n        pop!(text)\n    end\n", ''),
    m('W20', W, '            err = w.last_error()\n            free_wincon(w, c)\n', '            err = w.last_error()\n'),
]
