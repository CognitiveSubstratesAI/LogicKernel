#!/usr/bin/env python3
"""S13ALRACE: row k20 of the library(time) differential (two alarms at one instant). The row tries the rare answer 0-first
again, so a handler that works off one due event per call must still turn it red: it then answers 0-first every time."""
CT = "test/library/test_s13ctime_swipl.jl"
TARGETS = [CT]
T = "packages/clib/time.jl"
MUTANTS = [
    dict(id="S13ALRACE-1 one handler call works off one due event (KILL: k20 answers 0-first at every try)", file=T, targets=[CT],
         old="        PL_call_predicate(gd, ld, m, UInt32(PL_Q_PASS_EXCEPTION), call1, goal)\n",
         new="        PL_call_predicate(gd, ld, m, UInt32(PL_Q_PASS_EXCEPTION), call1, goal)\n        break\n"),
]
