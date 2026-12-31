# ORIGINAL: S13DIVTHR3's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DIVTHR3.py: src/pl-thread.jl from the message queue predicates to its end, src/pl-mutex.jl and src/pl-atom.jl against the C,
# function by function: the repairs it made. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`,
# `targets`. NOT RUN (edit-only).
T3 = "test/core_lang/test_thr_t3_class_a_swipl.jl"
T7 = "test/core_lang/test_thr_t7_class_a_swipl.jl"
T8 = "test/core_lang/test_thr_t8_class_a_swipl.jl"
A24 = "test/core_lang/test_thra24_swipl.jl"
A26 = "test/core_lang/test_thra26_swipl.jl"
S02 = "test/core_lang/test_s02_eng_swipl.jl"
REST1 = "test/core_lang/test_thr_rest1_class_a_swipl.jl"
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
TARGETS = [T3, T7, T8, A24, A26, S02, REST1, *ROWS]
T = "src/pl-thread.jl"

MUTANTS = [
    dict(id="S13DIVTHR3-1 an engine copies the engine that makes it (KILL A24 r02)", file=T, targets=[A24],
         old="    if main !== nothing && main.thread_data !== nothing\n        ldmain = main.thread_data::PL_local_data{T}\n    end\n", new=""),
    dict(id="S13DIVTHR3-2 an engine starts without the thread initialisation goals (KILL S02)", file=T, targets=[S02],
         old="        PL_call_predicate(gd, ldnew, MODULE_system(gd), PL_Q_NORMAL, init0, 0)\n", new=""),
    dict(id="S13DIVTHR3-3 the limit of the record does not reach the stacks (KILL T3 r04, S02 r02)", file=T, targets=[T3, S02],
         old="        _set_stack_limit_bytes!(ld, min(info.stack_limit, typemax(Int) >> 5))\n", new=""),
    dict(id="S13DIVTHR3-4 a thread's record gets no limit without the option (KILL T8)", file=T, targets=[T8],
         old="        info.stack_limit = _stack_limit_bytes(ldold) ", new="        _stack_limit_bytes(ldold) "),
    dict(id="S13DIVTHR3-5 a registered caller does not wait for the lock of another area (KILL A26 r09b)", file=T, targets=[A26],
         old="    lock_ = twf === nothing || twf.locked !== m         # do we", new="    lock_ = twf === nothing || twf.registered === nothing         # do we"),
    dict(id="S13DIVTHR3-6 a wakeup is lost when the area's lock is not free (KILL A26 r09b)", file=T, targets=[A26],
         old="        Threads.@spawn _alert_broadcast(cond, every)\n", new="        nothing\n"),
    dict(id="S13DIVTHR3-7 a named queue keeps its slot when it is destroyed (KILL T7)", file=T, targets=[T7],
         old="        if v != NULL_VALUE && !q.anonymous\n", new="        if false\n"),
    dict(id="S13DIVTHR3-8 an anonymous queue leaves its slot when it is destroyed (KILL T7)", file=T, targets=[T7],
         old="        if v != NULL_VALUE && !q.anonymous\n", new="        if v != NULL_VALUE\n"),
    dict(id="S13DIVTHR3-9 thread_statistics/3 answers the database's messages (KILL REST1 r03)", file=T, targets=[REST1],
         old="            elseif key === :warnings || key === :errors\n                counted = true\n", new="            elseif false\n                counted = true\n"),
    dict(id="S13DIVTHR3-10 the system time of another thread is read from /proc (KILL REST1 r03 when it is not 0)", file=T, targets=[REST1],
         old="        tld.statistics.system_cputime = ThreadCPUTime(CPU_SYSTEM)\n", new="        tld.statistics.system_cputime = 1.0\n"),
    dict(id="S13DIVTHR3-11 a thread at rest has user time (KILL REST1 r03)", file=T, targets=[REST1, *ROWS],
         old="                elseif info.has_tid                     # if ( info->has_tid )\n", new="                elseif true\n"),
    dict(id="S13DIVTHR3-12 a blob as a key raises a Julia error (KILL REST1 r03)", file=T, targets=[REST1],
         old="    key = k === nothing || is_blob(k) ? :_ ", new="    key = k === nothing ? :_ "),
]
