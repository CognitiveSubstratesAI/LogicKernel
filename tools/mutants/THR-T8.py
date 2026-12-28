# ORIGINAL: THR-B1's mutant list of THR-T8 (thread_create/3, start_thread, set_thread_completion, freePrologThread!, destroy_thread_message_queue!) — LK-ONLY.
# tools/mutants/THR-T8.py — the mutation battery of THR-T8 (re-fit on wip/thrb1: the lists of the chain were never written), run ONCE, in CI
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
        id='T8-M1 a thread whose goal succeeded is FAILED (KILL b1, T9 r01)',
        file=T,
        old='        if rc\n            info.status = PL_THREAD_SUCCEEDED\n',
        new='        if rc\n            info.status = PL_THREAD_FAILED\n',
    ),
    dict(
        id='T8-M2 a thread whose goal failed is SUCCEEDED (KILL b2, T9 r01)',
        file=T,
        old='        else\n            info.status = PL_THREAD_FAILED\n        end\n    finally\n        PL_UNLOCK(gd, L_THREAD)\n    end\n    return nothing\nend\n',
        new='        else\n            info.status = PL_THREAD_SUCCEEDED\n        end\n    finally\n        PL_UNLOCK(gd, L_THREAD)\n    end\n    return nothing\nend\n',
    ),
    dict(
        id='T8-M3 thread_exit/1 is not told from an exception: the class tested is stop (KILL b4, T9 r01)',
        file=T,
        old='            if classify_exception(ld, ex) == EXCEPT_THREAD_EXIT &&\n',
        new='            if classify_exception(ld, ex) == EXCEPT_ABORT &&\n',
    ),
    dict(
        id='T8-M4 the thread_exit/1 ball keeps its thread_exit() wrapper (KILL b4: exited(thread_exit(foo)))',
        file=T,
        old='                _PL_get_arg(ld, 1, inner, inner)        # get rid of thread_exit()\n',
        new='                true                                    # get rid of thread_exit()\n',
    ),
    dict(
        id='T8-M5 an exception is recorded as EXITED (KILL b3, T9 r01)',
        file=T,
        old='                    info.return_value = PL_record(ld, ex)\n                    info.status = PL_THREAD_EXCEPTION\n',
        new='                    info.return_value = PL_record(ld, ex)\n                    info.status = PL_THREAD_EXITED\n',
    ),
    dict(
        id="T8-M6 a detached thread's exception is recorded like another's",
        file=T,
        old='            if info.detached\n                info.return_value = nothing\n                info.status = PL_THREAD_EXCEPTION\n',
        new='            if false\n                info.return_value = nothing\n                info.status = PL_THREAD_EXCEPTION\n',
        # kills: refuted equivalence (the GitHub battery of 2026-12-20: the mutant's run failed, so a test already kills it)
    ),
    dict(
        id='T8-M7 freePrologThread! counts no finished thread (KILL b1-b4 count, T8)',
        file=T,
        old='        gd.statistics_threads_finished += 1             # GD->statistics.threads_finished++\n',
        new='',
    ),
    dict(
        id='T8-M8 the record of a detached thread is kept at its end (KILL T9 r03 _freed)',
        file=T,
        old='    (detached || acknowledge) && free_thread_info(gd, info) ',
        new='    false && free_thread_info(gd, info) ',
    ),
    dict(
        id="T8-M9 the thread's own queue is not destroyed at its end (KILL T8)",
        file=T,
        old='    q === nothing || destroy_thread_message_queue!(q::message_queue{T})\n',
        new='    nothing\n',
    ),
    dict(
        id='T8-M10 start_thread leaves the status as created (KILL b17: the thread never shows RUNNING, T8)',
        file=T,
        old='        info.status = PL_THREAD_RUNNING\n        PL_UNLOCK(gd, L_THREAD)\n',
        new='        PL_UNLOCK(gd, L_THREAD)\n',
    ),
    dict(
        id='T8-M11 the goal is not run with PL_Q_EXCEPT_THREAD_EXIT (KILL b4, T9 r01)',
        file=T,
        old='PL_Q_CATCH_EXCEPTION | PL_Q_EXCEPT_THREAD_EXIT, ex\n',
        new='PL_Q_CATCH_EXCEPTION, ex\n',
    ),
    dict(
        id='T8-M12 thread_create/3 does not refuse when threads are off (KILL T8 flag row)',
        file=T,
        old='    if !gd.thread_enabled || gd.halt_cleaning != CLN_NORMAL\n',
        new='    if gd.halt_cleaning != CLN_NORMAL\n',
    ),
    dict(
        id='T8-M13 a goal that is no callable is created (KILL T8 type_error row)',
        file=T,
        old='    if !PL_is_callable(ld, A1)\n',
        new='    if false\n',
    ),
    dict(
        id='T8-M14 the option detached(true) is not read (KILL T9 r03 d3)',
        file=T,
        old='    detached = vals[3] === true\n',
        new='    detached = false\n',
    ),
    dict(
        id='T8-M15 a bound id that is not the alias is accepted (KILL T8 uninstantiation row)',
        file=T,
        old='    if !PL_is_variable(ld, A2)\n        idname',
        new='    if false\n        idname',
    ),
    dict(
        id='T8-M16 a taken alias is created (KILL b11)',
        file=T,
        old='        if !aliasThread!(ld, info.pl_tid, mk_sym(T, :thread), alias::T)\n',
        new='        if false\n',
    ),
    dict(
        id='T8-M17 the refused alias keeps the reserved record (KILL b9/b11/b12 count)',
        file=T,
        old='        if !aliasThread!(ld, info.pl_tid, mk_sym(T, :thread), alias::T)\n            end_inherit(ld, ldold)\n            free_thread_info(gd, info)\n            return FFALSE\n',
        new='        if !aliasThread!(ld, info.pl_tid, mk_sym(T, :thread), alias::T)\n            end_inherit(ld, ldold)\n            return FFALSE\n',
    ),
    dict(
        id='T8-M18 the alias error names another message (KILL b11)',
        file=T,
        old='ld, "", 0, "Alias name already taken", ERR_PERMISSION',
        new='ld, "", 0, "Alias taken", ERR_PERMISSION',
    ),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thr_rest1_class_a_swipl.jl', 'test/core_lang/test_thr_t12_class_a_swipl.jl', 'test/core_lang/test_thr_t13_class_a_swipl.jl', 'test/core_lang/test_thr_t14_class_a_swipl.jl'], ['T8-M12', 'T8-M13', 'T8-M14', 'T8-M15', 'T8-M16', 'T8-M17']),
    (['test/core_lang/test_thr_a3_class_a_swipl.jl'], ['T8-M18']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
# M10 and M15 got no verdict with 16 and 17 files each (the jobs were cut): each runs only the file that holds the testset its KILL text names
# (M10: THR-B1 b17 waits for the status RUNNING; M15: THR-T8 r08, the bound id 2 that is not the alias).
_ONE_FILE = {'T8-M10': 'test/core_lang/test_thr_b1_swipl.jl', 'T8-M15': 'test/core_lang/test_thr_t8_class_a_swipl.jl'}
for _m in MUTANTS:
    _f = _ONE_FILE.get(_m['id'].split()[0])
    if _f is not None:
        _m['targets'] = [_f]
