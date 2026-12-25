#!/usr/bin/env python3
# tools/mutants/S13MBTEXT.py - PL_mb_text without an `ld` argument and PL_get_text's CVT_VARIABLE (pl-text.c).
# NOT RUN (edit-only).
W = "test/foreign/test_s13mbtext_wb.jl"
B = "test/foreign/test_s13fblob_swipl.jl"
TARGETS = [W, B]
F = "src/os/pl-text.jl"


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13MBTEXT-1 the engine of the task is not taken', F,
      'engine === nothing || return _mb_text_engine(engine, text, flags)',
      'engine === nothing || nothing', [W]),
    m('S13MBTEXT-2 the recode without ld answers the wrong way', F,
      'return _mb_text_recode(text, target) < 0',
      'return _mb_text_recode(text, target) > 0', [W]),
    m('S13MBTEXT-3 the engine is taken without CVT_EXCEPTION', F,
      'if (flags & CVT_EXCEPTION) != 0\n        engine = PL_current_engine()',
      'if true\n        engine = PL_current_engine()', [W]),
    m('S13MBTEXT-4 the demotion result is dropped', F,
      'return PL_demote_text(text)                         # return',
      'PL_demote_text(text); return true                   # return'),
    m('S13MBTEXT-5 CVT_VARIABLE is not read', F,
      'elseif (flags & CVT_VARIABLE) != 0 && k == DU_CELL',
      'elseif false && k == DU_CELL', [W]),
    m('S13MBTEXT-6 any unbound variable is named', F,
      'elseif (flags & CVT_VARIABLE) != 0 && k == DU_CELL',
      'elseif k == DU_CELL', [W]),
    m('S13MBTEXT-7 the name is not canonical', F,
      'Vector{UInt8}(codeunits(s)), length(s), ENC_ISO_LATIN_1, true, PL_CHARS_LOCAL\n        )\n    elseif (flags & (CVT_WRITE',
      'Vector{UInt8}(codeunits(s)), length(s), ENC_ISO_LATIN_1, false, PL_CHARS_LOCAL\n        )\n    elseif (flags & (CVT_WRITE', [W]),
]
