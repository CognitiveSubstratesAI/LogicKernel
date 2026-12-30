#!/usr/bin/env python3
# tools/mutants/S13DIVSUP.py - departures found line by line in pl-supervisor.c, pl-zip.c, pl-gvar.c, pl-hash.c, pl-util.c,
# pl-sys.c, pl-dwim.c, pl-flag.c and pl-term.c. NOT RUN (edit-only).
T = "test/core_lang/test_s13divsup_swipl.jl"
TARGETS = [T]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13DIVSUP-1 nb_current/2 unifies the name before the value (KILL row t0)', "src/pl-gvar.jl",
      'if PL_unify(ld, A2, tmp) && PL_unify_atom(ld, A1, _atom_value(ld, name))',
      'if PL_unify_atom(ld, A1, _atom_value(ld, name)) && PL_unify(ld, A2, tmp)'),
]
