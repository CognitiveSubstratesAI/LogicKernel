#!/usr/bin/env python3
# tools/mutants/S13NAMES3.py - the C names of swipl-devel's smaller packages that had no marker. NOT RUN (edit-only).
U = "test/library/test_s13rows_urinul_swipl.jl"
TARGETS = [U]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13NAMES3-1 base_ranges parses every base again (KILL the last base of the thread is not kept)',
      "packages/clib/uri.jl",
      '    if last === nothing || !_wcscmp_eq(last, s)\n',
      '    if true\n'),
]
