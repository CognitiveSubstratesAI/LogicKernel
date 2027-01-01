#!/usr/bin/env python3
# tools/mutants/S13DIVMISC2.py - departures found line by line in pl-event.c, pl-transaction.c, pl-wrap.c, pl-coverage.c,
# pl-zip.c, pl-supervisor.c and pl-dbref.c. NOT RUN (edit-only).
T = "test/core_lang/test_s13divmisc2_swipl.jl"
TARGETS = [T]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('S13DIVMISC2-1 an unlistened listener is still called (KILL row t1)', "src/pl-event.jl",
      'ev = _next_callback(cbs, ev, rest)          # ev = ev->next',
      'ev = isempty(rest) ? nothing : first(rest)'),
    m('S13DIVMISC2-2 a listener added while the event runs is not called (KILL row t0)', "src/pl-event.jl",
      'return i < length(cbs) ? cbs[i + 1] : nothing',
      'return isempty(rest) ? nothing : first(rest)'),
    m('S13DIVMISC2-3 an arity-0 wrapped implementation of name() is a compound (KILL row t4)', "src/pl-wrap.jl",
      'if def.arity == 0                                       # the atom, also for the head `name()`',
      'if false                                       # the atom, also for the head `name()`'),
]

# S13DIVMISC2-3: equivalent, with the code that makes it so
next(x for x in MUTANTS if x["id"].startswith("S13DIVMISC2-3 "))["equivalent"] = (
    "For arity 0 unify_wrapped gives the same atom: src/pl-wrap.jl:357-370 takes PL_unify_functor(t, clo, "
    "0) for a head name() and PL_unify_atom for an atom head, and src/pl-fli.jl:276-284 binds or compares "
    "the atom itself for arity 0. The branch is kept as the C's (pl-wrap.c, the else of "
    "def->functor->arity > 0)."
)
