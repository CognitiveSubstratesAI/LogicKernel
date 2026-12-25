# ORIGINAL: SETUP1's mutant list — initPrologLocalData!, alert_handler and freePrologLocalData! of pl-setup.c (src/pl-setup.jl); no swipl-devel counterpart.
# tools/mutants/SETUP1.py — the mutation battery of SETUP1, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT3.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_setup1_swipl.jl EXPECTED to kill the mutant (state: evidence/SETUP1/handoff.md).
# Every `old` was checked (python3 -I text count, mutchk.py) to occur EXACTLY once in its source file, ids unique, new != old, the TARGETS files present with @test.
# TARGETS (audit D-0238): since S13FR3 `freePrologThread!` calls freePrologLocalData! (tools/mutants/S13FR3.py has its mutants); otherwise no caller but test_setup1_swipl.jl (grep of src/, test/, tools/ for
# initPrologLocalData!, alert_handler, freePrologLocalData!: the definitions, the manifest rows and this test).
# None of these can stall: no loop is made unbounded, no wait is added.
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * the order of `free_undo_data` and `cleanAbortHooks`: they release disjoint state and neither calls `updateAlerted`; the order of `free_coverage_data` before
#     `free_undo_data` is observable (it recomputes `alerted` while the undo goals are still scheduled) and killed by F5.
#   * the order of the first five writes of initPrologLocalData!: disjoint fields; only `updateAlerted` (last) reads two of them, and I6/I7 kill its absence.
SETUP1T = "test/core_lang/test_setup1_swipl.jl"
TARGETS = [SETUP1T]
T1 = [SETUP1T]
SETUP = "src/pl-setup.jl"
SP = " "


def m(id, old, new, targets=T1, file=SETUP):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- initPrologLocalData! ----
    m("SETUP1-I1 the depth limit is left as it was (KILL 'the start-up values': depth_info_limit)",
      "ld.depth_info_limit = DEPTH_NO_LIMIT  ", "ld.depth_info_limit = ld.depth_info_limit  "),
    m("SETUP1-I2 the inference limit is left as it was (KILL 'the start-up values': inference_limit_limit)",
      "ld.inference_limit_limit = INFERENCE_NO_LIMIT", "ld.inference_limit_limit = ld.inference_limit_limit"),
    m("SETUP1-I3 the break level starts at 0 (KILL 'the start-up values': -1)",
      "ld.break_level = -1 ", "ld.break_level = 0 "),
    m("SETUP1-I4 write_attributes starts at 0 (KILL 'the start-up values': PL_WRT_ATTVAR_IGNORE)",
      "ld.prolog_flag_write_attributes = PL_WRT_ATTVAR_IGNORE", "ld.prolog_flag_write_attributes = 0"),
    m("SETUP1-I5 the transaction base starts at 0 (KILL 'the start-up values': GEN_INFINITE)",
      "ld.transaction.gen_base = GEN_INFINITE", "ld.transaction.gen_base = 0"),
    m("SETUP1-I6 updateAlerted is not called (KILL 'updateAlerted(LD) is the last call': stale limit bits, the signal bit)",
      "    updateAlerted(ld) " + SP * 38 + "# updateAlerted(LD)", "    nothing " + SP * 38 + "# updateAlerted(LD)"),
    m("SETUP1-I7 the depth limit bit is written, not recomputed (KILL 'updateAlerted(LD) is the last call')",
      "    updateAlerted(ld) " + SP * 38 + "# updateAlerted(LD)", "    @atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) | ALERT_DEPTHLIMIT " + SP * 38 + "# updateAlerted(LD)"),
    m("SETUP1-I8 the transaction base is written to the start generation (KILL 'the start-up values': gen_base)",
      "ld.transaction.gen_base = GEN_INFINITE", "ld.transaction.gen_start = GEN_INFINITE"),
    # ---- alert_handler ----
    m("SETUP1-A1 the record's own handler is answered (KILL 'the saved handler token': SIGH_HUP; 'the records initSignals! builds')",
      "        return sh.saved_handler ", "        return sh.handler "),
    m("SETUP1-A2 the test is inverted (KILL 'the saved handler token')",
      "if sh.saved_handler != SIGH_NONE", "if sh.saved_handler == SIGH_NONE"),
    m("SETUP1-A3 the first record is read (KILL 'the saved handler token': signals 10 and 12 differ)",
      "    sh = handlers[SIGNAL_INDEX(sig)] " + SP * 23 + "# &GD->signals", "    sh = handlers[SIGNAL_INDEX(MINSIGNAL)] " + SP * 23 + "# &GD->signals"),
    m("SETUP1-A4 the answer where nothing is saved is a token (KILL 'the saved handler token': SIGH_NONE)",
      "    end\n    return SIGH_NONE\nend\n\n# PORT: pl-setup.c freePrologLocalData", "    end\n    return SIGH_ALERT\nend\n\n# PORT: pl-setup.c freePrologLocalData"),
    m("SETUP1-A5 a saved token that is not SIGH_NONE is refused too (KILL 'the saved handler token': SIGH_TERMINATE)",
      "if sh.saved_handler != SIGH_NONE", "if sh.saved_handler > SIGH_TERMINATE"),
    # ---- freePrologLocalData! ----
    m("SETUP1-F1 the coverage data is not released (KILL 'coverage, undo goals, reset hooks': coverage.active)",
      "    free_coverage_data(ld) ", "    nothing "),
    m("SETUP1-F2 the scheduled undo goals are kept (KILL 'coverage, undo goals, reset hooks': undo_scheduled)",
      "    free_undo_data(ld) ", "    nothing "),
    m("SETUP1-F3 the reset hooks are kept (KILL 'coverage, undo goals, reset hooks': fli_unwind_hooks)",
      "    cleanAbortHooks(ld) ", "    nothing "),
    m("SETUP1-F5 the undo goals are released before the coverage data (KILL 'coverage, undo goals, reset hooks': ALERT_UNDO is still set after upstream's order)",
      "    free_coverage_data(ld)" + SP * 34 + "# free_coverage_data(ld)\n    free_undo_data(ld)" + SP * 38 + "# free_undo_data(ld)",
      "    free_undo_data(ld)" + SP * 38 + "# free_undo_data(ld)\n    free_coverage_data(ld)" + SP * 34 + "# free_coverage_data(ld)"),
]
