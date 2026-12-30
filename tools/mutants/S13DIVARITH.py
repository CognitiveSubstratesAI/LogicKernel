#!/usr/bin/env python3
# tools/mutants/S13DIVARITH.py - a surrogate is no character code (pl-arith.c arithChar), evaluated and compiled.
# NOT RUN (edit-only).
T = "test/core_lang/test_s13divarith_swipl.jl"
TARGETS = [T]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13DIVARITH-1 the evaluator accepts a surrogate (KILL rows t0, t1)', "src/pl-arith.jl",
      'VALID_CODE_POINT(Int64(chr)) && return Int(chr)      #',
      '0 <= chr <= 0x10ffff && return Int(chr)      #'),
    m('S13DIVARITH-2 the clause compiler accepts a surrogate (KILL row t4)', "src/pl-comp.jl",
      'VALID_CODE_POINT(chr) && return Int(chr)               #',
      '0 <= chr <= 0x10ffff && return Int(chr)               #'),
]
