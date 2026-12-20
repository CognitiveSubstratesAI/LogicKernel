# ORIGINAL: THR-B1's mutant list of THR-T10 (thread_signal/2, sig_pending/1, sig_remove/2, $sig_unblock/0, executeThreadSignals, cleanThreadSignals) — LK-ONLY.
# tools/mutants/THR-T10.py — the mutation battery of THR-T10 (re-fit on wip/thrb1: the lists of the chain were never written), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's `id`, `file`, `old` (must occur EXACTLY once),
# `new`, optional `equivalent` and `targets`. The ids name the rows that are written to kill them (read, not run): the battery's verdict is
# the evidence. Every `old` was counted in its file with a throwaway `python3 -I` script (a text count, no Julia): RE-FIT any that
# `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): every file that exercises the mutated code, not only the step's own: the class-A files T1-T4 and T6-T11 (the
# thread table, the queues and the signal poll run under all of them), test_thr_b1_swipl.jl (rows b1-b17), test_thread_exit_swipl.jl
# (thread_exit/1 ends through start_thread).
TARGETS = [
    'test/core_lang/test_thr_t1_class_a_swipl.jl',
    'test/core_lang/test_thr_t2_class_a_swipl.jl',
    'test/core_lang/test_thr_t3_class_a_swipl.jl',
    'test/core_lang/test_thr_t4_class_a_swipl.jl',
    'test/core_lang/test_thr_t6_class_a_swipl.jl',
    'test/core_lang/test_thr_t7_class_a_swipl.jl',
    'test/core_lang/test_thr_t8_class_a_swipl.jl',
    'test/core_lang/test_thr_t9_class_a_swipl.jl',
    'test/core_lang/test_thr_t10_class_a_swipl.jl',
    'test/core_lang/test_thr_t11_class_a_swipl.jl',
    'test/core_lang/test_thr_b1_swipl.jl',
    'test/core_lang/test_thread_exit_swipl.jl',
]
T = "src/pl-thread.jl"
W = "src/pl-wam.jl"
MUTANTS = [
    dict(
        id='T10-M1 a queued signal replaces the queue (KILL T10 r01: the first goal is lost)',
        file=T,
        old='        if tld.thread_sig_head === nothing              # if ( !ld->thread.sig_head )',
        new='        if true                                         # if ( !ld->thread.sig_head )',
    ),
    dict(
        id='T10-M2 the recorded goal of a queued signal is erased at once (EQUIVALENT, declared, pending audit: equivalent in every sequential run, differs only through a race)',
        file=T,
        old='        sg = nothing\n        raiseGcSignal!(tld, SIG_THREAD_SIGNAL)',
        new='        raiseGcSignal!(tld, SIG_THREAD_SIGNAL)',
        equivalent="src/pl-thread.jl:6776 (pl_thread_signal2_va): with `sg` kept, the line `PL_erase(sg.goal::record{T})` runs, and PL_erase is `Nothing = nothing` (src/pl-fli.jl:2602), `sg` is not read after it; the typeassert holds while `sg.goal` is the record made at 6738. NAMED RACE: `sg` is already linked into the target's queue (6761-6767), executeThreadSignals (src/pl-thread.jl:7012-7056) takes no L_THREAD and sets `sg.goal = nothing` (7034); a target on another Julia thread that takes the node before the check at 6776 makes the typeassert a TypeError with L_THREAD held. Every signal of test_thr_t10_class_a_swipl.jl goes to the calling thread (raiseGcSignal! only sets two bit fields), so no test can reach the window; a CAUGHT here would be that race, not a deterministic kill (EQUIV1 arguments.md)",
    ),
    dict(
        id='T10-M3 thread_signal/2 raises no signal (KILL T10 r01, b7)',
        file=T,
        old='        raiseGcSignal!(tld, SIG_THREAD_SIGNAL)          # raiseSignal(ld, SIG_THREAD_SIGNAL)\n',
        new='',
    ),
    dict(
        id='T10-M4 a signal to a thread that ended is queued (KILL T10 r03 e1)',
        file=T,
        old='    elseif !is_alive(info.status)\n        rc = PL_error(',
        new='    elseif false\n        rc = PL_error(',
    ),
    dict(
        id='T10-M5 the integer branch of thread_signal/2 takes 0 (KILL T10 r03)',
        file=T,
        old='        if sig >= 1 && sig < SIG_ATOM_GC\n',
        new='        if sig >= 0 && sig < SIG_ATOM_GC\n',
    ),
    dict(
        id='T10-M6 unblocking raises the signal only when none was blocked (KILL T10 r04)',
        file=T,
        old='    unblocked != 0 && raiseGcSignal!(ld, SIG_THREAD_SIGNAL)\n',
        new='    unblocked == 0 && raiseGcSignal!(ld, SIG_THREAD_SIGNAL)\n',
    ),
    dict(
        id='T10-M7 updatePendingThreadSignals raises for a blocked signal (KILL T10 r04)',
        file=T,
        old='        if !sg.blocked\n            raiseGcSignal!(ld, SIG_THREAD_SIGNAL)\n            break',
        new='        if sg.blocked\n            raiseGcSignal!(ld, SIG_THREAD_SIGNAL)\n            break',
    ),
    dict(
        id='T10-M8 cleanThreadSignals drops the live signals (KILL T10 r01, r05)',
        file=T,
        old='        if sg.goal === nothing\n            if prev === nothing',
        new='        if sg.goal !== nothing\n            if prev === nothing',
    ),
    dict(
        id='T10-M9 sig_pending lists an erased goal too (KILL T10 r02)',
        file=T,
        old='            if sg.goal !== nothing                      # if ( sg->goal )',
        new='            if true                                     # if ( sg->goal )',
    ),
    dict(
        id='T10-M10 sig_remove removes nothing from the queue (KILL T10 r02)',
        file=T,
        old='                sg.goal = nothing\n                PL_erase(rec)\n',
        new='',
    ),
    dict(
        id='T10-M11 sig_remove ignores the module of the pattern (KILL T10 r02)',
        file=T,
        old='rec !== nothing && sg.module_ == m ',
        new='rec !== nothing ',
    ),
]
