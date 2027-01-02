#!/usr/bin/env python3
# tools/mutants/S13QLFREAD.py - the scratch arrays of `wctobuffer` (pl-text.c) and of `loadPredicate` (pl-qlf.c). NOT RUN (edit-only).
W = "test/core_text/test_s13qlfread_wb.jl"
Q = "test/files/test_qlf_swipl.jl"
L = "test/core_lang/test_qlfb9_load.jl"
TARGETS = [W, Q, L]


def m(i, file, old, new, targets):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13QLFREAD-1 wctobuffer keeps the whole scratch room in the buffer', "src/os/pl-text.jl",
      '    resize!(buf, n0 + max(n, 0))\n', '    resize!(buf, n0 + PL_MB_LEN_MAX)\n', [W]),
    m('S13QLFREAD-2 a loaded clause keeps the scratch code vector (the next clause empties it)', "src/pl-qlf.jl",
      '                clause.codes = copy(b.codes)             # memcpy: the clause owns its vectors\n',
      '                clause.codes = b.codes\n', [Q, L]),
]
