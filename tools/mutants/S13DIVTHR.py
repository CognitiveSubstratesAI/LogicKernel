# ORIGINAL: S13DIVTHR's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DIVTHR.py: the reading of src/pl-thread.jl, src/pl-mutex.jl and src/pl-atom.jl against the C, function by function: the
# repairs it made. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN (edit-only).
T2 = "test/core_lang/test_thr_t2_class_a_swipl.jl"
T8 = "test/core_lang/test_thr_t8_class_a_swipl.jl"
T9 = "test/core_lang/test_thr_t9_class_a_swipl.jl"
A18 = "test/core_lang/test_thr_a18_swipl.jl"
GCT = "test/thread/test_s13gct10_wb.jl"
TB = "test/core_lang/test_s13thrblob_wb.jl"
A24 = "test/core_lang/test_thra24_swipl.jl"
A3 = "test/core_lang/test_thr_a3_class_a_swipl.jl"
ROWS = ["test/core_lang/test_s13rows12_wb.jl"]
TARGETS = [T2, T8, T9, A18, GCT, TB, A24, A3, *ROWS]
T = "src/pl-thread.jl"
G = "src/gd_template.jl"
SLOT = [T2, T8, T9]

MUTANTS = [
    dict(id="S13DIVTHR-1 a freed slot is not handed out again (KILL T2 r04)", file=T, targets=SLOT,
         old="    if !isempty(ts.free)                            #", new="    if false                            #"),
    dict(id="S13DIVTHR-2 the slot freed first is handed out first (KILL T2 r04)", file=T, targets=SLOT,
         old="        i = pop!(ts.free) ", new="        i = popfirst!(ts.free) "),
    dict(id="S13DIVTHR-3 a freed slot does not enter the free list (KILL T2 r04)", file=T, targets=SLOT,
         old="    push!(ts.free, info.pl_tid) ", new="    nothing "),
    dict(id="S13DIVTHR-4 cleanupThreads keeps the mutex table (KILL A18 r10)", file=T, targets=[A18],
         old="        destroyHTable(mt)                           # destroyHTableWP(GD->thread.mutexTable)\n        ts.mutex_table = nothing\n",
         new="        nothing\n"),
    dict(id="S13DIVTHR-5 cleanupThreads does not release the mutexes (KILL A18 r10)", file=T, targets=[A18],
         old="        destroyHTable(mt)                           # destroyHTableWP(GD->thread.mutexTable)\n", new=""),
    dict(id="S13DIVTHR-6 cleanupThreads keeps the free list (KILL A18 r10)", file=T, targets=[A18],
         old="    empty!(ts.free)\n", new=""),
    dict(id="S13DIVTHR-7 the collector's slot is lost in a copy (KILL GCT)", file=G, targets=[GCT],
         old="        push!(y.free, stand.pl_tid) ", new="        nothing "),
    dict(id="S13DIVTHR-8 the blob of a thread names no thread (KILL T2, thread_self)", file=T, targets=[T2, TB],
         old="\n            i = er.engine_id\n", new="\n            i = -1\n"),
    dict(id="S13DIVTHR-9 the alias of an ended engine names the thread that has its id (KILL A24 r05)", file=T, targets=[A24, *ROWS],
         old="        oinfo = er === nothing ? nothing : er.info\n", new="        oinfo = er === nothing ? nothing : ts.infos[er.engine_id]\n"),
    dict(id="S13DIVTHR-10 a message to the blob of a thread finds no queue (KILL TB, a detached thread)", file=T, targets=[TB, *ROWS],
         old="            tid = er.engine_id\n", new="            tid = 0\n"),
    dict(id="S13DIVTHR-11 the blob of an ended thread reads the queue of its id (KILL ROWS)", file=T,
         targets=ROWS, old="            if er.info === nothing\n", new="            if false\n"),
    dict(id="S13DIVTHR-12 the table space of a thread is not counted (KILL A3 r12b)", file=T, targets=[A3],
         old="        pool === nothing || (size += pool.size) ", new="        nothing "),
    dict(id="S13DIVTHR-13 the thread counter is kept by initPrologThreads (KILL A18 r10)", file=T, targets=[A18],
         old="    gd.statistics_threads_created = 1               # GD->statistics.threads_created = 1\n", new=""),
    dict(id="S13DIVTHR-14 the classes to debug are kept by initPrologThreads (KILL A18 r10)", file=T, targets=[A18],
         old="    empty!(ts.debug_classes) ", new="    nothing "),
    dict(id="S13DIVTHR-15 the stack limit of thread_create/3 has no effect (KILL T8, stack_limit)", file=T, targets=[T8],
         old="        info.stack_limit = stack < 0 ? typemax(Int) : stack     # (a size_t past 2^63-1)\n", new="        nothing\n"),
]
