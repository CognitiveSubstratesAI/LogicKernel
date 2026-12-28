#!/usr/bin/env python3
"""S13UP8: library(time)'s scheduler is a thread of the system (packages/clib/time.jl), so an alarm reaches a goal that calls no predicate.
A sleep that no signal ends is S13CIFIX17-2; a signal that is never noted, or the schedule's lock held during the sleep, stops the engine for ever: no row."""
UP7 = "test/core_lang/test_s13up7.jl"
CT = "test/library/test_s13ctime_swipl.jl"
TARGETS = [UP7, CT]
T = "packages/clib/time.jl"
MUTANTS = [
    dict(id="S13UP8-1 the sleep does not end at its time (KILL: call_with_time_limit/2 ends one long built-in)", file=T, targets=[UP7],
         old="    ns = isfinite(secs) ? ", new="    ns = false ? "),
    dict(id="S13UP8-2 a new event does not wake the scheduler (KILL: the second limit does not come)", file=T, targets=[UP7],
         old="        rc != 0 && _alarm_notify(sched)\n", new="        rc != 0 && nothing\n"),
    dict(id="S13UP8-3 the sleep is a thousand times too long (KILL: the limits do not come)", file=T, targets=[UP7],
         old="                secs = (ev.at - now) / 1.0e6\n", new="                secs = (ev.at - now) / 1.0e3\n"),
]
