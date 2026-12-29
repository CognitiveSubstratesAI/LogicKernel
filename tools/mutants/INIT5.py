# ORIGINAL: INIT5's mutant list — the signal functions of pl-setup.c in src/pl-setup.jl; no swipl-devel counterpart.
# tools/mutants/INIT5.py — the mutation battery of INIT5, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT2.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_init5_swipl.jl EXPECTED to kill the mutant (state: evidence/INIT6/handoff.md).
# Every `old` was checked (python3 -I text count) to occur EXACTLY once in src/pl-setup.jl, ids unique, new != old, every TARGETS file present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (audit D-0238): the ten functions are called by test_init5_swipl.jl alone, except what `initSignals!` reaches: the handler table of every
# database is read by test_q10_swipl.jl (`$on_signal/4`) and test_g1c_wiring_swipl.jl (the collector's two virtual signals); test_halt_swipl.jl reads
# `signal_index` and the signal table and runs the halt family the handlers sit beside. The own test file comes first (the battery stops at the first kill).
# The report names the handlers (abort_handler, terminate_handler), upstream's names: benign, for the D-0164 scan.
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * the failure branch of halt_handler (the `_qlf_Sdprintf!` text and the `abortProlog(ld)` after it): `raise_halt_exception(ld, status, true)` forces,
#     so it always raises and answers true (src/pl-pro.jl); the branch is upstream's out-of-memory path and cannot be reached, so a mutant of its text
#     (the `& PL_CLEANUP_STATUS_MASK` of the message) is not listed. The mutants that make it
#     reachable (INIT5-B2, B4) are listed and killed by the ball.
#   * `return nothing` after each handler: the answer type is `Nothing` and the test reads `=== nothing` only.
INIT5T = "test/core_lang/test_init5_swipl.jl"
HALT1 = "test/core_lang/test_halt_swipl.jl"
G1C = "test/core_lang/test_g1c_wiring_swipl.jl"
Q10 = "test/core_lang/test_q10_swipl.jl"
TARGETS = [INIT5T, HALT1, G1C, Q10]
T = [INIT5T]
TABLE = [INIT5T, Q10, G1C, HALT1]
S = "src/pl-setup.jl"


def m(id, old, new, targets=T, file=S):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- is_fatal_signal ----
    m("INIT5-A1 SIGFPE is not fatal (KILL 'is_fatal_signal': @test is_fatal_signal(8))",
      "sig == 8 && return true", "sig == 8 && return false"),
    m("INIT5-A2 the invalid memory reference signal is not fatal (KILL 'is_fatal_signal': @test is_fatal_signal(11))",
      "sig == 11 && return true", "sig == 11 && return false"),
    m("INIT5-A3 SIGBUS is not fatal (KILL 'is_fatal_signal': @test is_fatal_signal(7))",
      "sig == SIGBUS && return true", "sig == SIGBUS && return false"),
    m("INIT5-A4 SIGILL is not fatal (KILL 'is_fatal_signal': @test is_fatal_signal(4))",
      "sig == 4 && return true", "sig == 4 && return false"),
    m("INIT5-A5 SIGSYS is not fatal (KILL 'is_fatal_signal': @test is_fatal_signal(31))",
      "sig == SIGSYS && return true", "sig == SIGSYS && return false"),
    m("INIT5-A6 every other signal is fatal (KILL 'is_fatal_signal': @test !is_fatal_signal(15), count == 5)",
      "sig == SIGSYS && return true\n    return false", "sig == SIGSYS && return true\n    return true"),
    # ---- abort_handler, halt_handler ----
    m("INIT5-B1 abort_handler raises nothing (KILL 'abort_handler and halt_handler': _i5_ball == unwind(abort))",
      "::Nothing\n    abortProlog(ld) ", "::Nothing\n    nothing "),
    m("INIT5-B2 halt_handler does not force (KILL 'abort_handler and halt_handler': the failure branch raises unwind(abort), not unwind(halt(5)))",
      "raise_halt_exception(ld, gd.halt_status, true)", "raise_halt_exception(ld, gd.halt_status, false)"),
    m("INIT5-B3 halt_handler raises halt(0) (KILL 'abort_handler and halt_handler': unwind(halt(5)), unwind(halt(3)))",
      "raise_halt_exception(ld, gd.halt_status, true)", "raise_halt_exception(ld, 0, true)"),
    m("INIT5-B4 halt_handler calls abortProlog after a successful raise (KILL 'abort_handler and halt_handler': the ball is unwind(abort))",
      "if !raise_halt_exception(ld, gd.halt_status, true)", "if raise_halt_exception(ld, gd.halt_status, true)"),
    # ---- hupHandler ----
    m("INIT5-C1 hupHandler halts with the bare signal (KILL 'hupHandler': [129], [143])",
      "PL_halt(gd, ld, 128 + sig)", "PL_halt(gd, ld, sig)"),
    m("INIT5-C2 hupHandler halts nothing (KILL 'hupHandler': [129])",
      "PL_halt(gd, ld, 128 + sig)\n    return nothing", "nothing\n    return nothing"),
    # ---- terminate_handler ----
    m("INIT5-D1 terminate_handler runs no exit hook (KILL 'terminate_handler': _I5_SEEN == [143])",
      "run_on_halt!(ld, gd.os_exit_hooks, 128 + sig)", "nothing"),
    m("INIT5-D2 the exit hooks get the bare signal (KILL 'terminate_handler': _I5_SEEN == [143], [134])",
      "run_on_halt!(ld, gd.os_exit_hooks, 128 + sig)", "run_on_halt!(ld, gd.os_exit_hooks, sig)"),
    m("INIT5-D3 the kill is the bare signal (KILL 'terminate_handler': gd.halt_exited == [143])",
      "_halt_exit!(gd, 128 + sig)", "_halt_exit!(gd, sig)"),
    m("INIT5-D4 terminate_handler does not end the process (KILL 'terminate_handler': gd.halt_exited == [143])",
      "_halt_exit!(gd, 128 + sig)", "nothing"),
    m("INIT5-D5 terminate_handler runs the halt list, not the exit hooks (KILL 'terminate_handler': _I5_SEEN == [143])",
      "run_on_halt!(ld, gd.os_exit_hooks,", "run_on_halt!(ld, gd.os_on_halt_list,"),
    # ---- cgc_handler ----
    m("INIT5-E1 cgc_handler collects nothing (KILL 'cgc_handler': cl.erased_clauses == 0)",
      "pl_garbage_collect_clauses!(gd, ld)", "nothing"),
    # ---- terminate_on_signal!, initTerminationSignals! ----
    m("INIT5-F1 terminate_on_signal! records the HUP token (KILL 'terminate_on_signal! and initTerminationSignals!': sh.handler == SIGH_TERMINATE)",
      "_signal_install!(handlers, signo, SIGH_TERMINATE, 0)", "_signal_install!(handlers, signo, SIGH_HUP, 0)", TABLE),
    m("INIT5-F2 terminate_on_signal! sets the sync flag (KILL 'terminate_on_signal! and initTerminationSignals!': sh.flags == PLSIG_PREPARED)",
      "_signal_install!(handlers, signo, SIGH_TERMINATE, 0)", "_signal_install!(handlers, signo, SIGH_TERMINATE, PLSIG_SYNC)", TABLE),
    m("INIT5-F3 terminate_on_signal! installs for SIGTERM always (KILL 'terminate_on_signal! and initTerminationSignals!': signal 10, then 6 and 3)",
      "_signal_install!(handlers, signo, SIGH_TERMINATE, 0)", "_signal_install!(handlers, 15, SIGH_TERMINATE, 0)", TABLE),
    m("INIT5-G1 SIGTERM is not a termination signal (KILL 'terminate_on_signal! and initTerminationSignals!': the SIGTERM row, _i5_touched == 3)",
      "terminate_on_signal!(handlers, 15)", "terminate_on_signal!(handlers, 2)", TABLE),
    m("INIT5-G2 SIGABRT is not a termination signal (KILL 'terminate_on_signal! and initTerminationSignals!': the SIGABRT row, _i5_touched == 3)",
      "terminate_on_signal!(handlers, Sys.iswindows() ? 22 : 6)", "terminate_on_signal!(handlers, 2)", TABLE),
    m("INIT5-G3 SIGQUIT is not a termination signal (KILL 'terminate_on_signal! and initTerminationSignals!': the SIGQUIT row, _i5_touched == 3)",
      "terminate_on_signal!(handlers, 3)", "terminate_on_signal!(handlers, 2)", TABLE),
    m("INIT5-G4 initSignals! installs no termination signals (KILL 'terminate_on_signal! and initTerminationSignals!': t[SIGNAL_INDEX(15)]; test_q10_swipl.jl: the $on_signal/4 answer)",
      "initTerminationSignals!(handlers)", "nothing", TABLE),
    # ---- cleanupSignals!, resetSignals ----
    m("INIT5-H1 cleanupSignals! leaves the OS signals (KILL 'cleanupSignals! and resetSignals': flags == 0 for SIGNAMES)",
      "    for (_, sig) in SIGNAMES\n        unprepareSignal!(handlers, sig)\n    end\n", ""),
    m("INIT5-H2 cleanupSignals! leaves the Prolog signals (KILL 'cleanupSignals! and resetSignals': flags == 0 for SIGNAMES_VIRTUAL)",
      "    for (_, sig) in SIGNAMES_VIRTUAL\n        unprepareSignal!(handlers, sig)\n    end\n", ""),
    m("INIT5-H3 resetSignals sets a pending bit (KILL 'cleanupSignals! and resetSignals': sig_pending == 0)",
      "    @atomic :monotonic ld.gc.sig_pending = UInt64(0)  # LD->signal.pending[i] = 0\n", "    @atomic :monotonic ld.gc.sig_pending = UInt64(1)  # LD->signal.pending[i] = 0\n"),
    m("INIT5-H4 resetSignals forgets nothing (KILL 'cleanupSignals! and resetSignals': sig_pending == 0)",
      "    @atomic :monotonic ld.gc.sig_pending = UInt64(0)  # LD->signal.pending[i] = 0\n", "    @atomic :monotonic ld.gc.sig_pending = (@atomic :monotonic ld.gc.sig_pending)  # LD->signal.pending[i] = 0\n"),
]
