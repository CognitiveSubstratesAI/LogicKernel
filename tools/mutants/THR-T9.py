# ORIGINAL: THR-B1's mutant list of THR-T9 (thread_join/2, thread_detach/1, unify_thread_status, pthread_join_interruptible, exitPrologThreads!) — LK-ONLY.
# tools/mutants/THR-T9.py — the mutation battery of THR-T9 (re-fit on wip/thrb1: the lists of the chain were never written), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's `id`, `file`, `old` (must occur EXACTLY once),
# `new`, optional `equivalent` and `targets`. The ids name the rows that are written to kill them (read, not run): the battery's verdict is
# the evidence. Every `old` was counted in its file with a throwaway `python3 -I` script (a text count, no Julia): RE-FIT any that
# `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): every file that exercises the mutated code, not only the step's own: the class-A files T1-T4 and T6-T11 (the
# thread table, the queues and the signal poll run under all of them), test_thr_b1_swipl.jl (rows b1-b17), test_thread_exit_swipl.jl
# (thread_exit/1 ends through start_thread).
TARGETS = [
    'test/core_lang/test_sync10121_queue.jl',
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
        id='T9-M1 the join of the calling thread is not refused as such (KILL b5, T9 r02)',
        file=T,
        old='            info === ld.thread_info || info.detached || info.joining_by != 0 ||\n            info.task === nothing\n        refused ||',
        new='            info.detached || info.joining_by != 0 ||\n            info.task === nothing\n        refused ||',
    ),
    dict(
        id='T9-M2 the message of the join of the calling thread (KILL b5)',
        file=T,
        old='elseif info === ld.thread_info\n            "Cannot join self"',
        new='elseif info === ld.thread_info\n            "Cannot join myself"',
    ),
    dict(
        id='T9-M3 the message of the join of a detached thread (KILL b6)',
        file=T,
        old='elseif info.detached\n            "Cannot join detached thread"',
        new='elseif info.detached\n            "Cannot join detached"',
    ),
    dict(
        id='T9-M4 the message of a join of a thread being joined (KILL T9 r02)',
        file=T,
        old='msg = if info.joining_by != 0\n            "Already being joined"',
        new='msg = if info.joining_by != 0\n            "Being joined"',
    ),
    dict(
        id='T9-M5 the join refusal names another operation (KILL b5, b6, T9 r02)',
        file=T,
        old="ERR_PERMISSION, mk_sym(T, :join), mk_sym(T, :thread),\n            A1\n        ",
        new="ERR_PERMISSION, mk_sym(T, :detach), mk_sym(T, :thread),\n            A1\n        ",
    ),
    dict(
        id='T9-M6 the join names another predicate in the context of its refusals (KILL b5, b6)',
        file=T,
        old='ld, "thread_join", 2, msg, ERR_PERMISSION',
        new='ld, "thread_detach", 2, msg, ERR_PERMISSION',
    ),
    dict(
        id='T9-M7 a join keeps the record (KILL b8 alias reuse, b9, T9 r01)',
        file=T,
        old='        end\n        free_thread_info(gd, info)\n    else\n',
        new='        end\n    else\n',
    ),
    dict(
        id='T9-M8 the status exited/1 is read back as exception/1 (KILL b3, b4)',
        file=T,
        old='mk_sym(T, :exited), 1) &&',
        new='mk_sym(T, :exception), 1) &&',
    ),
    dict(
        id='T9-M9 a thread that succeeded joins as false (KILL b1)',
        file=T,
        old='return PL_unify_atom(ld, status, mk_sym(T, Symbol("true")))',
        new='return PL_unify_atom(ld, status, mk_sym(T, Symbol("false")))',
    ),
    dict(
        id='T9-M10 thread_detach/1 detaches nothing (KILL T9 r02: `@test ok && info.detached` right after thread_detach/1; the join of w1 that follows waited forever and is now guarded by info.detached)',
        file=T,
        old='                    info.detached = true                # pthread_detach(info->tid) succeeded',
        new='                    info.detached = false               # pthread_detach(info->tid) succeeded',
    ),
    dict(
        id='T9-M11 a thread being joined is detached (KILL T9 r02)',
        file=T,
        old='        joining = info !== nothing && !info.detached && info.joining_by != 0\n',
        new='        joining = false\n',
    ),
    dict(
        id='T9-M12 a failing signal handler does not interrupt the join wait (KILL T9 r05)',
        file=T,
        old='PL_handle_signals(ld) < 0 && return Int(Libc.EINTR)',
        new='PL_handle_signals(ld) < -99 && return Int(Libc.EINTR)',
    ),
    dict(
        id='T9-M13 exitPrologThreads! takes the join the wrong way round (KILL qu08)',
        file=T,
        old='                    info.joining_by == 0\n                swapped &&',
        new='                    info.joining_by != 0\n                swapped &&',
    ),
    dict(
        id='T9-M14 exitPrologThreads! leaves a thread that ended with an exception (KILL qu08)',
        file=T,
        old='                st == PL_THREAD_EXCEPTION\n                PL_LOCK(gd, L_THREAD)\n                swapped',
        new='                false\n                PL_LOCK(gd, L_THREAD)\n                swapped',
    ),
    dict(
        id='T9-M15 exitPrologThreads! visits a record whose local data is freed (KILL T9 r06 f)',
        file=T,
        old='info !== nothing && info.thread_data !== nothing && i != me\n            st = info.status\n',
        new='info !== nothing && i != me\n            st = info.status\n',
    ),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thr_a3_class_a_swipl.jl'], ['T9-M8', 'T9-M9']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
