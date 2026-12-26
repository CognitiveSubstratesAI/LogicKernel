# ORIGINAL: S13MAINLD's mutant list: no swipl-devel counterpart.
# tools/mutants/S13MAINLD.py: the main thread's engine in its task's slot (src/pl-thread.jl _TLD_set_main!, _set_main_engine!, _database_ld,
# PL_thread_destroy_engine, PL_create_engine; the boot in src/pl-qlf.jl; the copy in src/gd_template.jl) and the readers of the slot.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# Verdicts: written for the battery, not yet run (NOT RUN).
OWN = "test/core_lang/test_s13mainld_wb.jl"
T3 = "test/core_lang/test_thr_t3_class_a_swipl.jl"
A24 = "test/core_lang/test_thra24_swipl.jl"
FL4 = "test/core_lang/test_s13divflag4_swipl.jl"
TPL = "test/db/test_gd_template.jl"
CT = "test/core_text/test_ctype1_swipl.jl"
ENC = "test/core_lang/test_flag_encoding_swipl.jl"
SIG = "test/files/test_s13divstr_signal_swipl.jl"
GC10 = "test/thread/test_s13gct10_wb.jl"
TARGETS = [OWN, T3, A24, FL4, TPL, CT, ENC, SIG, GC10]
TH = "src/pl-thread.jl"
GL = "src/pl-global.jl"
QL = "src/pl-qlf.jl"
GT = "src/gd_template.jl"
ST = "src/os/pl-stream.jl"
CP = "src/os/pl-ctype-pred.jl"
MUTANTS = [
    dict(id="S13MAINLD-1 the constructor writes no slot (KILL R1)", file=GL, targets=[OWN, T3, FL4, TPL, SIG],
         old="    _TLD_set_main!(gd, ld)  # initPrologThreads (pl-thread.c:1022)",
         new="    # initPrologThreads (pl-thread.c:1022)"),
    dict(id="S13MAINLD-2 a further engine takes the slot when the record holds one (KILL R8)", file=TH, targets=[OWN, T3],
         old="    (data === nothing || data === ld) || return nothing         # if ( threads_ready ) return;\n", new=""),
    dict(id="S13MAINLD-3 a task attached to another thread loses its engine (KILL R4)", file=TH, targets=[OWN, T3],
         old="    (me === nothing || me.thread_info === info) || return nothing\n    TLD_set_LD(ld) ",
         new="    TLD_set_LD(ld) "),
    dict(id="S13MAINLD-4 the engine made first stays the main one (KILL R8)", file=TH, targets=[OWN, T3],
         old="    (me === nothing || me.thread_info === info) || return nothing\n    TLD_set_LD(ld) ",
         new="    me === nothing || return nothing\n    TLD_set_LD(ld) "),
    dict(id="S13MAINLD-5 the open count of the engine before it stays (KILL R8)", file=TH, targets=[OWN, T3],
         old="    me === ld || (info.open_count = 1)              # info->open_count = 1\n", new=""),
    dict(id="S13MAINLD-6 the engine the record takes does not get the slot (KILL R8)", file=TH, targets=[OWN, T3, A24],
         old="        me !== nothing && me !== ld && me.thread_info === main && TLD_set_LD(ld)\n", new=""),
    dict(id="S13MAINLD-7 a task attached to nothing runs the main engine (KILL R6)", file=TH, targets=[OWN, FL4],
         old="    GLOBAL_LD() === nothing && return nothing       # !HAS_LD\n", new=""),
    dict(id="S13MAINLD-8 a task attached to another database has no engine here (KILL R7)", file=TH, targets=[OWN, FL4],
         old="    main = info.thread_data\n    return main isa PL_local_data{T} ? main : nothing\n", new="    return nothing\n"),
    dict(id="S13MAINLD-9 the end of an engine beside the main one frees the record (KILL R8)", file=TH, targets=[OWN, T3, A24],
         old="        if info.thread_data === ld                  # the engine's term type",
         new="        if info.thread_data !== nothing             # the engine's term type"),
    dict(id="S13MAINLD-10 the main thread's own engine is not freed (KILL R4)", file=TH, targets=[OWN, T3, A24],
         old="        if info.thread_data === ld                  # the engine's term type",
         new="        if info.thread_data === ld && info.pl_tid != 1  # the engine's term type"),
    dict(id="S13MAINLD-11 PL_create_engine puts the engine back that the record does not hold (KILL R8)", file=TH, targets=[OWN, T3, A24],
         old="    _set_main_engine!(_query_gd(ldmain), ldmain)    # threads[1]->thread_data, before `current` is read: it is the engine put back\n",
         new=""),
    dict(id="S13MAINLD-12 the boot's engine stays in the slot (KILL R2)", file=QL, targets=[OWN],
         old="        TLD_set_LD(me)                                            # and the calling task has the engine it came with, also when the boot throws\n",
         new=""),
    dict(id="S13MAINLD-13 the copy's main thread was attached to as often as the source's (KILL R7)", file=GT, targets=[OWN, TPL],
         old="        f === :open_count && (v = :(info.pl_tid == 1 ? 1 : $v)) ", new="        "),
    dict(id="S13MAINLD-14 initEncoding asks the process without an engine (KILL R6)", file=CP, targets=[OWN, CT, ENC],
         old="    ld isa PL_local_data || return ENC_ANSI                 # !HAS_LD\n",
         new="    ld isa PL_local_data || return process_encoding()       # !HAS_LD\n"),
    dict(id="S13MAINLD-15 a stream of another database is of the slot's engine (KILL R9)", file=ST, targets=[OWN, SIG],
         old="    return Base.invokelatest(S__calling_engine, own, ld)::AbstractLocalData\n", new="    return ld\n"),
]
