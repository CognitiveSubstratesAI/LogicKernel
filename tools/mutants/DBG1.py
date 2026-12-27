# ORIGINAL: DBG1's mutant list — the callers of the backtrace printing (LB7): printMessagev (src/pl-error.jl, pl-error.c:1112), put_environment
# (src/pl-cont.jl, pl-cont.c:216) and printCrashContext (src/pl-init.jl, pl-init.c:2151-2230), target af9e2e7e.
# Format: tools/mutate_drive.py's (as LB7T.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Verdicts: written by the battery, not yet run. Each `old` was counted in its source at wip/lb7-s13 (a text count with python3 -I, each 1);
# RE-FIT any that `tools/warm.sh fmt` rewraps. TARGETS (audit D-0238): the DBG1 test file, which has a row for each mutant, plus the LB7 file for
# the backtrace text every caller stands on (test/core_lang/test_lb7_backtrace.jl) and, for put_environment, the continuation run file
# (test/core_lang/test_cont_run_swipl.jl: every `shift_for_copy` row passes through the mutated function).
# NOT mutated: the running guard (INIT2b-A1, A2), the thread alias text (the row accepts any name), and the `tracePort`/`traceAction` `g` depth rule `def_arg ? 5 : num_arg`: that function
# and the interrupt handler's `g` (pl-trace.c:2076) do not exist in the kernel yet (evidence/DBG1/handoff.md), so there is nothing to mutate.
TD = ["test/core_lang/test_dbg1_callers.jl"]
TL = TD + ["test/core_lang/test_lb7_backtrace.jl"]
TC = TD + ["test/core_lang/test_cont_run_swipl.jl"]
TARGETS = TD + ["test/core_lang/test_lb7_backtrace.jl", "test/core_lang/test_cont_run_swipl.jl"]
E = "src/pl-error.jl"
C = "src/pl-cont.jl"
I = "src/pl-init.jl"
MUTANTS = [
    # ── printMessagev (pl-error.c:1112) ──
    dict(id="DBG1-1 the recursive-call branch collects no backtrace", file=E, targets=TL,
         old="                    bt = PL_backtrace_string(ld, 5, PL_BT_SAFE)\n",
         new="                    bt = nothing\n"),
    dict(id="DBG1-2 the backtrace of the recursive call has depth 4", file=E, targets=TL,
         old="                    bt = PL_backtrace_string(ld, 5, PL_BT_SAFE)\n",
         new="                    bt = PL_backtrace_string(ld, 4, PL_BT_SAFE)\n"),
    dict(id="DBG1-3 the backtrace of the recursive call has depth 6", file=E, targets=TL,
         old="                    bt = PL_backtrace_string(ld, 5, PL_BT_SAFE)\n",
         new="                    bt = PL_backtrace_string(ld, 6, PL_BT_SAFE)\n"),
    dict(id="DBG1-4 the backtrace of the recursive call has flags 0, not 1", file=E, targets=TL,
         old="                    bt = PL_backtrace_string(ld, 5, PL_BT_SAFE)\n",
         new="                    bt = PL_backtrace_string(ld, 5, 0)\n"),
    dict(id="DBG1-5 the backtrace of the recursive call is not collected", file=E, targets=TL,
         old="                    bt === nothing || _qlf_Sdprintf!(ld, bt)\n",
         new="                    nothing\n"),
    # ── put_environment (pl-cont.c:216) ──
    dict(id="DBG1-6 the shift_check line collects no backtrace", file=C, targets=TC,
         old="                    bt = PL_backtrace_string(ld, 10, PL_BT_SAFE)\n",
         new="                    bt = nothing\n"),
    dict(id="DBG1-7 the shift_check backtrace has depth 9", file=C, targets=TC,
         old="                    bt = PL_backtrace_string(ld, 10, PL_BT_SAFE)\n",
         new="                    bt = PL_backtrace_string(ld, 9, PL_BT_SAFE)\n"),
    dict(id="DBG1-8 the shift_check backtrace has depth 11", file=C, targets=TC,
         old="                    bt = PL_backtrace_string(ld, 10, PL_BT_SAFE)\n",
         new="                    bt = PL_backtrace_string(ld, 11, PL_BT_SAFE)\n"),
    dict(id="DBG1-9 the shift_check backtrace has flags 0, not 1", file=C, targets=TC,
         old="                    bt = PL_backtrace_string(ld, 10, PL_BT_SAFE)\n",
         new="                    bt = PL_backtrace_string(ld, 10, 0)\n"),
    dict(id="DBG1-10 the shift_check line names clause 0", file=C, targets=TC,
         old='                        "Shift: clause $(clauseNo(ld, cl, gen_t(0))) of " *\n',
         new='                        "Shift: clause $(0) of " *\n'),
    dict(id="DBG1-11 the shift_check line is written whatever the flag", file=C, targets=TC,
         old="                if truePrologFlag(ld, PLFLAG_SHIFT_CHECK)\n",
         new="                if true\n"),
    # ── printCrashContext (pl-init.c:2151-2230) ──
    dict(id="DBG1-14 a running collection does not make the walk safe", file=I, targets=TD,
         old="        btflags |= PL_BT_SAFE\n",
         new="        btflags |= 0\n"),
    dict(id="DBG1-15 the section with arguments is always written", file=I, targets=TD,
         old="    if (btflags & PL_BT_SAFE) == 0\n",
         new="    if true\n"),
    dict(id="DBG1-16 the section with arguments uses the safe flag", file=I, targets=TD,
         old="        bt = PL_backtrace_string(ld, 10, btflags)\n",
         new="        bt = PL_backtrace_string(ld, 10, PL_BT_SAFE)\n"),
    dict(id="DBG1-17 the section without arguments has depth 9", file=I, targets=TD,
         old="    bt = PL_backtrace_string(ld, 10, PL_BT_SAFE)\n    bt === nothing || _init_Serror!(ld, bt)\n    if",
         new="    bt = PL_backtrace_string(ld, 9, PL_BT_SAFE)\n    bt === nothing || _init_Serror!(ld, bt)\n    if"),
    dict(id="DBG1-18 the section with arguments has depth 11", file=I, targets=TD,
         old="        bt = PL_backtrace_string(ld, 10, btflags)\n",
         new="        bt = PL_backtrace_string(ld, 11, btflags)\n"),
    dict(id="DBG1-19 the SWIPL_DEBUG_GC_STACK lines are never written", file=I, targets=TD,
         old='    if getenv3("SWIPL_DEBUG_GC_STACK") !== nothing\n',
         new="    if false\n"),
    dict(id="DBG1-20 the SWIPL_DEBUG_GC_STACK lines are written without the variable", file=I, targets=TD,
         old='    if getenv3("SWIPL_DEBUG_GC_STACK") !== nothing\n',
         new="    if true\n"),
    dict(id="DBG1-21 the shift line is written for a zero counter", file=I, targets=TD,
         old="        if ld.shift_status.inferences != 0\n",
         new="        if true\n"),
    dict(id="DBG1-22 the collection line is written for a zero counter", file=I, targets=TD,
         old="        if ld.gc.inferences != 0\n",
         new="        if true\n"),
    dict(id="DBG1-23 the shift line prints no saved C backtrace", file=I, targets=TD,
         old='            print_backtrace_named(ld, "SHIFT")\n',
         new="            nothing\n"),
    dict(id="DBG1-24 the collection line prints no saved C backtrace", file=I, targets=TD,
         old='            print_backtrace_named(ld, "GC")\n',
         new="            nothing\n"),
    dict(id="DBG1-25 the saved C backtrace of the report is not printed", file=I, targets=TD,
         old="    print_backtrace_named(ld, btname)\n",
         new="    nothing\n"),
    dict(id="DBG1-26 the inferences line reads the collection counter", file=I, targets=TD,
         old='    _init_Serror!(ld, string("Inferences: ", ld.statistics.inferences, "\\n"))\n',
         new='    _init_Serror!(ld, string("Inferences: ", ld.gc.inferences, "\\n"))\n'),
    dict(id="DBG1-27 the collection line reads the shift counter", file=I,  targets=TD,
         old="string(\n                \"Running GC: \", ld.gc.stats.totals.collections,",
         new="string(\n                \"Running GC: \", ld.shift_status.inferences,"),
]
