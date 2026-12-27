# ORIGINAL: S13THRC's mutant list: no swipl-devel counterpart.
# tools/mutants/S13THRC.py: `magic` of an engine and the CPU time of the threads that ended (src/pl-thread.jl, src/pl-prims.jl).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. The readers of `magic` in
# `_acquire_ldata` and `markAtomsOnStacks` have their rows in S13ENGR.py, THR-A19.py and S13AGM1.py.
# Verdicts: written for the battery, not yet run (NOT RUN).
OWN = "test/core_lang/test_s13thrc_wb.jl"
ENGR = "test/core_lang/test_s13engr_wb.jl"
THX = "test/core_lang/test_s13thx_swipl.jl"
T3 = "test/core_lang/test_thr_t3_class_a_swipl.jl"
T8 = "test/core_lang/test_thr_t8_class_a_swipl.jl"
T9 = "test/core_lang/test_thr_t9_class_a_swipl.jl"
T10 = "test/core_lang/test_thr_t10_class_a_swipl.jl"
REST1 = "test/core_lang/test_thr_rest1_class_a_swipl.jl"
PROCPS = "test/core_lang/test_s13procps_swipl.jl"
TARGETS = [OWN, ENGR, THX, T3, T8, T9, T10, REST1, PROCPS]
T = "src/pl-thread.jl"
P = "src/pl-prims.jl"
MUTANTS = [
    dict(id="S13THRC-1 alloc_thread leaves the magic set (KILL R1, R2, R3)", file=T,
         old="    @atomic ld.magic = UInt64(0)                    # memset", new="    # memset"),
    dict(id="S13THRC-2 initialise_thread does not set the magic (KILL R1)", file=T,
         old="    @atomic ld.magic = LD_MAGIC                     # info->thread_data", new="    # info->thread_data"),
    dict(id="S13THRC-3 freePrologThread! leaves the magic set (KILL R1)", file=T,
         old="    @atomic ld.magic = UInt64(0)                        # ld->magic = 0", new="    # ld->magic = 0"),
    dict(id="S13THRC-4 PL_set_engine takes an engine that is not started (KILL R2)", file=T,
         old="if (@atomic e.magic) != LD_MAGIC || e.thread_info.status", new="if e.thread_info.status"),
    dict(id="S13THRC-5 the exit hooks run for a thread that never started (KILL R3)", file=T,
         old="        if (@atomic ld.magic) != 0                      # if ( ld->stacks", new="        if true                      # if ( ld->stacks"),
    dict(id="S13THRC-6 joined_by_creator without a valid creator (KILL R4)", file=T,
         old="if creator !== nothing && _acquire_ldata(ld, creator) !== nothing", new="if creator !== nothing"),
    dict(id="S13THRC-7 a join adds no CPU time (KILL R5)", file=T,
         old="            ld.child_cputime += info.statistics.cputime\n", new=""),
    dict(id="S13THRC-8 cputime leaves the children out (KILL R5)", file=P,
         old="v.f = st.user_cputime + ld.child_cputime ", new="v.f = st.user_cputime "),
    dict(id="S13THRC-9 thread_cputime is 0.0 (KILL R5)", file=P,
         old="v.f = _query_gd(ld).statistics_thread_cputime", new="v.f = 0.0"),
    dict(id="S13THRC-10 the CPU time of an ended thread is not added up (KILL R6)", file=T,
         old="        gd.statistics_thread_cputime += info.statistics.cputime ", new="        # "),
    dict(id="S13THRC-11 the time before the start is charged (KILL R6)", file=T,
         old="return max(now - info.cputime_base, 0.0)", new="return now"),
    dict(id="S13THRC-12 a negative CPU time (KILL R6)", file=T,
         old="return max(now - info.cputime_base, 0.0)", new="return now - info.cputime_base"),
    dict(id="S13THRC-13 the base of another OS thread is used (KILL R6)", file=T,
         old="    info.tid == info.cputime_tid || return 0.0\n", new=""),
    dict(id="S13THRC-14 a moved task is charged the clock of its first OS thread (KILL R6, with a second OS thread)", file=T,
         old="    info.task === current_task() && Int(gettid()) != info.tid && return 0.0\n", new=""),
    dict(id="S13THRC-15 an engine is charged CPU time (KILL R6)", file=T,
         old="info.is_engine ? 0.0 : _cputime_since_start(", new="_cputime_since_start("),
    dict(id="S13THRC-16 start_thread keeps no base (KILL R7)", file=T,
         old="# early to get exit code ok\n    _keep_cputime_base!(gd, info)\n", new="# early to get exit code ok\n"),
    dict(id="S13THRC-17 an attached thread keeps no base (KILL R7)", file=T,
         old="    _keep_cputime_base!(gd, info)\n    info.detached || (info.task", new="    info.detached || (info.task"),
    dict(id="S13THRC-18 free_thread_info drops the engine's data without freeing it (KILL R8)", file=T,
         old="        free_prolog_thread(gd, data::PL_local_data{T})   # free_prolog_thread(info->thread_data)",
         new="        info.thread_data = nothing"),
]
