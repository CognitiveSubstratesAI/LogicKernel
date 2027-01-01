#!/usr/bin/env python3
"""S13UPFAIL: upstream's test_answer.pl, test_bomb.pl, test_signals.pl and the goal of test_thread_exit.pl, run by the command line."""
T = "test/core_lang/test_s13upfail.jl"
TARGETS = [T]
MUTANTS = [
    dict(id="S13UPFAIL-1 the command line installs no handler for the system's signals (KILL: test_signals.pl ends by SIGTERM)",
         file="src/pl-init.jl", targets=[T], workload="on",
         old="    os_signals && initOSSignals!(gd, ld)                            # setupProlog",
         new="    false && initOSSignals!(gd, ld)                            # setupProlog"),
    dict(id="S13UPFAIL-2 $initialise does not run, so init_debug_flags does not (KILL: test_answer.pl)",
         file="src/pl-init.jl", targets=[T], workload="on",
         old="    return query_loop(gd, ld, mk_sym(T, Symbol(\"\\$initialise\")), false) == 1",
         new="    return true"),
    dict(id="S13UPFAIL-3 the alarm's sleep does not end at its time (KILL: test_bomb.pl)",
         file="packages/clib/time.jl", targets=[T], workload="on",
         old="    ns = isfinite(secs) ? ", new="    ns = false ? "),
]
