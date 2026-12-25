#!/usr/bin/env python3
# tools/mutants/S13ACQ.py - the acquire hooks' argument and PL_put_blob's answer (pl-atom.c lookupBlob, pl-fli.c
# PL_put_blob/PL_new_blob, time.c and memfile.c acquire). NOT RUN (edit-only).
W = "test/core_lang/test_s13acq_wb.jl"
B = "test/core_lang/test_blobhooks_s13cq.jl"
P = "test/core_lang/test_fli_api1_cells.jl"
S = "test/foreign/test_s13fblob_swipl.jl"
D = "test/core_lang/test_s13b1d_wb.jl"
C = "test/library/test_s13ctime_swipl.jl"
M = "test/library/test_s13cmemf_swipl.jl"
TARGETS = [W, B, P, S, D, C, M]
F = "src/pl-fli.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13ACQ-1 PL_put_blob: every atom is new (KILL found: no hook, false)', F,
      '    return _fli_blob_symbol!(ld, w), new\n',
      '    return _fli_blob_symbol!(ld, w), true\n', [W, P, S]),
    m('S13ACQ-2 PL_new_blob drops the object (KILL the caller\'s object by each function)', F,
      'return first(_fli_lookupBlob(ld, blob, len, type, data))',
      'return first(_fli_lookupBlob(ld, blob, len, type, nothing))', [W, D, C, M]),
    m('S13ACQ-3 lookupBlob hands no bytes where there is no object (KILL the copy or the caller\'s bytes)',
      "src/pl-atom.jl",
      '_call_acquire(acquire, data === nothing ? a.name : data, a.atom, atoms',
      '_call_acquire(acquire, data, a.atom, atoms', [W, B]),
    m('S13ACQ-4 the alarm does not get its symbol (KILL the hooks store the atom in the object)',
      "packages/clib/time.jl",
      '    ev.symbol = symbol\n', '', [W, D, C]),
    m('S13ACQ-5 the memory file does not get its symbol (KILL the hooks store the atom in the object)',
      "packages/clib/memfile.jl",
      '    mf.symbol = symbol\n', '', [W, D, M]),
]
