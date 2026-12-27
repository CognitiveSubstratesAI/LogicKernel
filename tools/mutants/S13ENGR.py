# ORIGINAL: S13ENGR2's mutant list: no swipl-devel counterpart.
# tools/mutants/S13ENGR.py: an engine whose stacks were freed (src/pl-wam.jl updateAlerted, src/pl-thread.jl PL_set_engine and _acquire_ldata)
# and debugmode's message (src/pl-trace.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# Verdicts: written for the battery, not yet run (NOT RUN).
OWN = "test/core_lang/test_s13engr_wb.jl"
T3 = "test/core_lang/test_thr_t3_class_a_swipl.jl"
T8 = "test/core_lang/test_thr_t8_class_a_swipl.jl"
T10 = "test/core_lang/test_thr_t10_class_a_swipl.jl"
A3 = "test/core_lang/test_thr_a3_class_a_swipl.jl"
REST1 = "test/core_lang/test_thr_rest1_class_a_swipl.jl"
GC = "test/core_lang/test_s13entergc_wb.jl"
DBG = "test/core_lang/test_debug_flag_swipl.jl"
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
TARGETS = [OWN, T3, T8, T10, A3, REST1, GC, DBG, *ROWS]
W = "src/pl-wam.jl"
TH = "src/pl-thread.jl"
TR = "src/pl-trace.jl"
MUTANTS = [
    dict(id="S13ENGR-1 updateAlerted: the wakeup list is read without stacks (KILL R1: the slot is gone)",
         file=W, targets=[OWN, T3, T8],
         old="        if !isempty(ld.slots)                           # ld->stacks.local.base",
         new="        if true                                         # ld->stacks.local.base"),
    dict(id="S13ENGR-2 PL_set_engine: an engine that ended and is not detached is accepted (KILL R2)",
         file=TH, targets=[OWN, T3],
         old="if (@atomic e.magic) != LD_MAGIC || e.thread_info.status == PL_THREAD_UNUSED ",
         new="if e.thread_info.status == PL_THREAD_UNUSED "),
    dict(id="S13ENGR-3 debugmode: the message is sent on the engine of another thread (KILL ROWS)",
         file=TR, targets=ROWS,
         old="    if set && ld === me ",
         new="    if set "),
    dict(id="S13ENGR-4 debugmode: the calling engine sends no message (KILL R3, the control rows; test_debug_flag_swipl.jl counts them)",
         file=TR, targets=[OWN, DBG],
         old="    if set && ld === me ",
         new="    if false "),
    dict(id="S13ENGR-5 update_debug_mode_from_class: the calling engine is not handed on (KILL R3)",
         file=TH, targets=[OWN],
         old="rc = debugmode(ld, debug_thread_class(ld, class), old, UInt32(0), me)",
         new="rc = debugmode(ld, debug_thread_class(ld, class), old, UInt32(0))"),
    dict(id="S13ENGR-6 set_thread_class: the calling engine is not named (KILL ROWS)",
         file=TH, targets=ROWS,
         old="update_debug_mode_from_class(tld, nothing, ld)",
         new="update_debug_mode_from_class(tld, nothing)"),
    dict(id="S13ENGR-7 _acquire_ldata: an engine whose stacks were freed is handed out (KILL R4)",
         file=TH, targets=[OWN, GC],
         old="return (@atomic e.magic) == LD_MAGIC ? e : nothing ",
         new="return e "),
    dict(id="S13ENGR-8 PL_thread_raise: the engine's stacks are not asked (KILL R4)",
         file=TH, targets=[OWN, T10],
         old="tld = _acquire_ldata(ld, info)\n            tld === nothing && return false ",
         new="tld = _thread_ld(ld, info)\n            tld === nothing && return false "),
    dict(id="S13ENGR-9 forThreadLocalDataUnsuspended: an engine whose stacks were freed is visited (KILL R4)",
         file=TH, targets=[OWN, GC],
         old="tld = _acquire_ldata(ld, info)\n                if tld !== nothing\n                    lock(",
         new="tld = _thread_ld(ld, info)\n                if tld !== nothing\n                    lock("),
    dict(id="S13ENGR-10 $debug_thread_class/4: a thread in its exit hooks is not counted (KILL R4)",
         file=TH, targets=[OWN, REST1],
         old="(info.status == PL_THREAD_RUNNING || info.in_exit_hooks)\n                matching += 1",
         new="(info.status == PL_THREAD_RUNNING)\n                matching += 1"),
    dict(id="S13ENGR-11 $debug_thread_class/4: the mode of an engine whose stacks were freed is set (KILL R4)",
         file=TH, targets=[OWN, REST1],
         old="                tld = _acquire_ldata(ld, info)\n                if tld !== nothing\n                    old = Ref(false)",
         new="                tld = _thread_ld(ld, info)\n                if tld !== nothing\n                    old = Ref(false)"),
]
