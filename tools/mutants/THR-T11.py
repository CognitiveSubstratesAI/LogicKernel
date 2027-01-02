# ORIGINAL: THR-B1's mutant list of THR-T11 (the inference counter's safepoint, INFERENCE_SAFEPOINT_MASK and inference_safepoint (src/pl-wam.jl)) — LK-ONLY.
# tools/mutants/THR-T11.py — the mutation battery of THR-T11 (re-fit on wip/thrb1: the lists of the chain were never written), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's `id`, `file`, `old` (must occur EXACTLY once),
# `new`, optional `equivalent` and `targets`. The ids name the rows that are written to kill them (read, not run): the battery's verdict is
# the evidence. Every `old` was counted in its file with a throwaway `python3 -I` script (a text count, no Julia): RE-FIT any that
# `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): every file that exercises the mutated code, not only the step's own: the class-A files T1-T4 and T6-T11 (the
# thread table, the queues and the signal poll run under all of them), test_thr_b1_swipl.jl (rows b1-b17), test_thread_exit_swipl.jl
# (thread_exit/1 ends through start_thread) and, for the counter in the machine loop, the VM test files
# that run calls (the depth and inference limits, the collector's driver and statistics, the signal setup, the arithmetic instructions).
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
    'test/core_lang/test_depth_limit_swipl.jl',
    'test/core_lang/test_g1c_wiring_swipl.jl',
    'test/core_lang/test_gc_driver.jl',
    'test/core_lang/test_gc_stats_swipl.jl',
    'test/core_lang/test_setup_signals.jl',
    'test/core_lang/test_arith_vmi_swipl.jl',
    'test/core_lang/test_gc_vmi_state.jl',
]
T = "src/pl-thread.jl"
W = "src/pl-wam.jl"
MUTANTS = [
    dict(
        id='T11-M1 the safepoint constant is 0x3ffe (KILL T11 r03, b16: the mask is pinned and the crossing moves)',
        file=W,
        old='const INFERENCE_SAFEPOINT_MASK = 0x3fff ',
        new='const INFERENCE_SAFEPOINT_MASK = 0x3ffe ',
    ),
    dict(
        id='T11-M2 the call site never calls the safepoint (KILL T11 r03/r04, b16 sweep)',
        file=W,
        old='(dc_inf & INFERENCE_SAFEPOINT_MASK) == 0 && inference_safepoint(ld)',
        new='false && inference_safepoint(ld)',
        # run 52658231576: cut at the job limit after many files; the file that names the row first
        targets=['test/core_lang/test_thr_t11_class_a_swipl.jl', *[t for t in TARGETS if not t.endswith('t11_class_a_swipl.jl')]],
    ),
    dict(
        id='T11-M3 the clause-retry site never calls the safepoint (KILL b16 sweep: the crossing on a retry)',
        file=W,
        old='(dj_inf & INFERENCE_SAFEPOINT_MASK) == 0 && inference_safepoint(ld)',
        new='false && inference_safepoint(ld)',
    ),
    dict(
        id='T11-M4 the safepoint does not re-arm ALERT_SIGNAL (KILL T11 r03, r04, b16)',
        file=W,
        old='    is_signalled(ld) &&\n        (@atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) | ALERT_SIGNAL)\n',
        new='    nothing\n',
    ),
    dict(
        id='T11-M5 the safepoint re-arms ALERT_SIGNAL with nothing pending (KILL T11 r03: alerted stays 0)',
        file=W,
        old='    is_signalled(ld) &&\n        (@atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) | ALERT_SIGNAL)\n',
        new='    @atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) | ALERT_SIGNAL\n',
    ),
    dict(
        id='T11-M6 the Julia safepoint is not called',
        file=W,
        old='    (alarms || Threads.nthreads() > 1) && GC.safepoint()\n',
        new='    nothing\n',
        equivalent='src/pl-wam.jl inference_safepoint: `GC.safepoint()` stops the task only while another thread asks for a collection: a test cannot observe it',
    ),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/foreign/test_query.jl'], ['T11-M2', 'T11-M3']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
# S13SURV2: with the workload off all the files do not fit the job's limit. The file the rows' labels name goes first (a row
# that waits for ever ends it by test/file_deadline.jl); M6, declared equivalent, must survive and runs that file alone.
_T11 = 'test/core_lang/test_thr_t11_class_a_swipl.jl'
for _m in MUTANTS:
    _i = _m['id'].split()[0]
    if _i == 'T11-M2':  # S13OWED9: the file whose rows all end under this fault (b1's earlier testsets wait for ever)
        _m['targets'] = ['test/core_lang/test_s13owed9_b16_wb.jl']
    elif _i in ('T11-M3', 'T11-M4'):
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = [_T11, *[x for x in _t if x != _T11]]
    elif _i == 'T11-M6':
        _m['targets'] = [_T11]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS + ['test/core_lang/test_s13owed9_b16_wb.jl']))
