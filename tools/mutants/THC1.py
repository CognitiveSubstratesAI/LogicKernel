# ORIGINAL: the THC1 mutant list (THR-C1: thread_create/3, start_thread, thread_join/2, thread_detach/1, is_thread/1 in src/pl-thread.jl)
# — LK-ONLY, written for the kernel's port of pl-thread.c at 18168e62 (alloc_thread, free_thread_info, set_thread_completion,
# start_thread, pl_thread_create, thread_join, thread_detach, is_thread; aliasThread's "Alias name already taken").
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's: `id`, `file`, `old`
# (must occur EXACTLY once), `new`, `targets`. The "aimed by" lists name the rows of test/thread/test_thread_create.jl (tc01-tc12) each
# mutant is WRITTEN to be caught by (read, not run): the battery's verdict is the evidence. Every `old` was counted in its file with a
# throwaway `python3 -I` script (a text count, no Julia).
# A "drop the lock" mutant removes the lock AND its unlock (the unlock alone would be refused by `countingMutexUnlock`); it is killed by
# tc12's held lock (the site must wait), the pattern of test_lock_sites.jl ls12.
# LEFT OUT of the list, with the reason (no row can tell them apart today; a survivor there would prove nothing):
#   * start_thread's L_THREAD around `status = RUNNING` and around `threads_finished` (no row holds the lock while a thread starts or ends:
#     alloc_thread, which every create calls first, would block on the held lock before the Task exists);
#   * set_thread_completion's `info.detached` branch (a detached thread's record is freed at its end: its return value is never read);
#   * pl_thread_join's `joining_by != 0` test (two joiners of one thread at once: a THR-C2 row with a thread that waits on a queue);
#   * the `ok && (info.status = PL_THREAD_JOINED)` store (free_thread_info sets UNUSED right after: equivalent on every row);
#   * freePrologThread!'s queue removal in start_thread's `finally` (no row sends to a child's own queue: piece 3 adds that row).
# TARGETS (audit D-0238): the new file; the engines' file (alloc_thread's slot is shared with _create_engine, free_thread_info's unalias with
# engines' aliases); test_lock_sites.jl and test_th1b_locks.jl (L_THREAD's counts).
TARGETS = [
    "test/thread/test_thread_create.jl",
    "test/core_lang/test_engines_swipl.jl",
    "test/thread/test_lock_sites.jl",
    "test/thread/test_th1b_locks.jl",
]
TC = ["test/thread/test_thread_create.jl"]
TE = TC + ["test/core_lang/test_engines_swipl.jl"]
TL = TC + ["test/thread/test_lock_sites.jl", "test/thread/test_th1b_locks.jl"]
T = "src/pl-thread.jl"

def _nolock(region):
    "The region with its one `PL_LOCK(gd, L_THREAD)` and its one `PL_UNLOCK(gd, L_THREAD)` line removed (a drop-the-lock mutant)."
    out = region.replace("    PL_LOCK(gd, L_THREAD)\n", "", 1).replace("    PL_UNLOCK(gd, L_THREAD)\n", "", 1)
    assert out.count("L_THREAD") == region.count("L_THREAD") - 2
    return out


# the locked regions, lock line to unlock line (src/pl-thread.jl: alloc_thread, free_thread_info, set_thread_completion)
_A1 = '    PL_LOCK(gd, L_THREAD)\n    gd.thread.highest_id += 1\n    info = PL_thread_info{T}(\n        gd.thread.highest_id, 0, false, true, false, false, 0, PL_THREAD_RESERVED,\n        ld, nothing, :user, nothing, nothing, 0, 0, false, nothing\n    )                                                   # info->status = PL_THREAD_RESERVED; info->debug = true\n    push!(gd.thread.infos, info)                        # GD->thread.threads[i] = info (index = pl_tid)\n    ld.thread_info = info                               # ld->thread.info = info\n    gd.statistics_threads_created += 1\n    ld.thread_seq_id = gd.statistics_threads_created    # ld->thread.seq_id = ATOMIC_INC(&GD->statistics.threads_created)\n    PL_UNLOCK(gd, L_THREAD)\n    return info\n'
_F3 = '    PL_LOCK(gd, L_THREAD)\n    if info.symbol !== nothing\n        th = symbol_thread_handle(gd, info.symbol)\n        if th !== nothing\n            th.info = nothing\n            (th.alias !== nothing && !info.is_engine) && unalias_thread!(gd, th)\n        end\n    end\n    info.return_value = nothing                         # (the records are dropped by the garbage collector: PL_erase)\n    info.goal = nothing\n    gd.thread.infos[info.pl_tid] = nothing\n    PL_UNLOCK(gd, L_THREAD)\n    return nothing\n'
_C5 = '    PL_LOCK(gd, L_THREAD)\n    if rc\n        info.status = PL_THREAD_SUCCEEDED\n    elseif ex != 0\n        a = PL_new_term_ref(ld)\n        b = PL_new_term_ref(ld)\n        if info.detached\n            info.return_value = nothing\n            info.status = PL_THREAD_EXCEPTION\n        elseif classify_exception(ld, ex) == EXCEPT_THREAD_EXIT &&\n               _PL_get_arg(ld, 1, ex, a) &&             # get rid of unwind()\n               _PL_get_arg(ld, 1, a, b)                 # get rid of thread_exit()\n            info.return_value = PL_record(ld, b)\n            info.status = PL_THREAD_EXITED\n        else\n            info.return_value = PL_record(ld, ex)\n            info.status = PL_THREAD_EXCEPTION\n        end\n    else\n        info.status = PL_THREAD_FAILED\n    end\n    PL_UNLOCK(gd, L_THREAD)\n    return nothing\n'

MUTANTS = [
    # alloc_thread
    dict(id="THC1-A1 alloc_thread takes no L_THREAD (pl-thread.c:1004-1060) (aimed by tc12: the held lock)",
         file=T, targets=TL, old=_A1, new=_nolock(_A1)),
    dict(id="THC1-A2 alloc_thread does not set the thread's info in its local data: thread_self/1 in the child answers main (aimed by tc04 s1)",
         file=T, targets=TE,
         old="    ld.thread_info = info                               # ld->thread.info = info\n",
         new="    nothing\n"),
    dict(id="THC1-A3 alloc_thread counts no threads_created (aimed by tc02's count)",
         file=T, targets=TC,
         old="    gd.statistics_threads_created += 1\n    ld.thread_seq_id",
         new="    ld.thread_seq_id"),
    # free_thread_info
    dict(id="THC1-F1 free_thread_info keeps the alias: a second thread cannot take it (aimed by tc03's second create)",
         file=T, targets=TE,
         old="            (th.alias !== nothing && !info.is_engine) && unalias_thread!(gd, th)\n",
         new="            nothing\n"),
    dict(id="THC1-F2 free_thread_info keeps the slot: a joined thread still exists (aimed by tc05 i3/x1, tc07 d3)",
         file=T, targets=TE,
         old="    gd.thread.infos[info.pl_tid] = nothing\n    PL_UNLOCK(gd, L_THREAD)\n    return nothing\nend\n\n# PORT: pl-thread.c make_thread_options\n",
         new="    PL_UNLOCK(gd, L_THREAD)\n    return nothing\nend\n\n# PORT: pl-thread.c make_thread_options\n"),
    dict(id="THC1-F3 free_thread_info takes no L_THREAD (pl-thread.c free_thread_info) (aimed by tc12: the held lock)",
         file=T, targets=TL, old=_F3, new=_nolock(_F3)),
    # set_thread_completion
    dict(id="THC1-C1 a thread whose goal succeeded is FAILED (aimed by tc02 j1, tc01, tc03, tc04)",
         file=T, targets=TC,
         old="    if rc\n        info.status = PL_THREAD_SUCCEEDED\n",
         new="    if rc\n        info.status = PL_THREAD_FAILED\n"),
    dict(id="THC1-C2 a thread whose goal failed is SUCCEEDED (aimed by tc02 j2)",
         file=T, targets=TC,
         old="    else\n        info.status = PL_THREAD_FAILED\n    end\n    PL_UNLOCK(gd, L_THREAD)\n",
         new="    else\n        info.status = PL_THREAD_SUCCEEDED\n    end\n    PL_UNLOCK(gd, L_THREAD)\n"),
    dict(id="THC1-C3 thread_exit/1 is not told from an exception: exception(unwind(thread_exit(bar))) (aimed by tc02 j4)",
         file=T, targets=TC,
         old="        elseif classify_exception(ld, ex) == EXCEPT_THREAD_EXIT &&\n",
         new="        elseif classify_exception(ld, ex) == EXCEPT_ABORT &&\n"),
    dict(id="THC1-C4 an exception is recorded as EXITED (aimed by tc02 j3, j5)",
         file=T, targets=TC,
         old="            info.return_value = PL_record(ld, ex)\n            info.status = PL_THREAD_EXCEPTION\n",
         new="            info.return_value = PL_record(ld, ex)\n            info.status = PL_THREAD_EXITED\n"),
    dict(id="THC1-C5 set_thread_completion takes no L_THREAD (aimed by tc12: the held lock)",
         file=T, targets=TL, old=_C5, new=_nolock(_C5)),
    # start_thread
    dict(id="THC1-S1 start_thread takes the thread_start event as failed: the goal never runs, the status is false (aimed by tc01's count, tc02 j1)",
         file=T, targets=TC,
         old="        if rval\n            rval = callEventHook(gd, ld, PLEV_THREAD_START, info)\n        end\n",
         new="        if rval\n            rval = false\n        end\n"),
    dict(id="THC1-S2 start_thread counts no threads_finished (aimed by tc02's count)",
         file=T, targets=TC,
         old="        gd.statistics_threads_finished += 1             # GD->statistics.threads_finished++ (freePrologThread, pl-thread.c:816-818)\n",
         new="        nothing\n"),
    dict(id="THC1-S3 a detached thread's record is not freed at its end (aimed by tc07 d3: existence_error, is_thread false)",
         file=T, targets=TC,
         old="        release && free_thread_info(gd, info)           # if ( info->detached ) free_thread_info(info)\n",
         new="        nothing\n"),
    # pl_thread_create
    dict(id="THC1-P1 thread_create accepts a goal that is not callable (aimed by tc10 c2)",
         file=T, targets=TC,
         old="    ldold = ld\n    PL_is_callable(ld, goal) ||\n",
         new="    ldold = ld\n    true ||\n"),
    dict(id="THC1-P2 thread_create drops the bound-id check: the error comes from the id's unification without the '2-nd argument' context (aimed by tc10 c1)",
         file=T, targets=TC,
         old="        if idname === nothing || alias === nothing || sym_key(idname) != sym_key(alias::T)\n",
         new="        if false\n"),
    dict(id="THC1-P3 thread_create ignores the alias option (aimed by tc03, tc04: the id is not the alias)",
         file=T, targets=TC,
         old="    create_thread_handle(gd, info)\n    if alias !== nothing\n",
         new="    create_thread_handle(gd, info)\n    if false\n"),
    dict(id="THC1-P4 thread_create ignores detached(true) (aimed by tc07 d3: the join succeeds)",
         file=T, targets=TC,
         old="    info.detached = vals[3] === nothing ? false : vals[3]::Bool\n",
         new="    info.detached = false\n"),
    # aliasThread!
    dict(id="THC1-L1 aliasThread! takes a used alias (aimed by tc03: the second create succeeds)",
         file=T, targets=TE,
         old="    if haskey(gd.thread.thread_table, sym_key(name)) || haskey(gd.message_queues, sym_key(name))   # queueTable && lookupHTableWP(queueTable, name)\n",
         new="    if haskey(gd.message_queues, sym_key(name))   # queueTable && lookupHTableWP(queueTable, name)\n"),
    # pl_thread_join
    dict(id="THC1-J1 thread_join joins a detached thread (aimed by tc06 d2)",
         file=T, targets=TC,
         old="    if info === nothing || info === ld.thread_info || info.detached || info.joining_by != 0\n",
         new="    if info === nothing || info === ld.thread_info || info.joining_by != 0\n"),
    dict(id="THC1-J2 thread_join's 'Cannot join self' message is lost (aimed by tc08 m1)",
         file=T, targets=TC,
         old='              tid == self ? "Cannot join self" : ""\n',
         new='              ""\n'),
    dict(id="THC1-J3 thread_join does not unify the status (aimed by tc02 j1-j4)",
         file=T, targets=TC,
         old="        rval = unify_thread_status(gd, ld, A2, info, status)\n",
         new="        rval = true\n"),
    dict(id="THC1-J4 thread_join keeps the joined thread's record (aimed by tc05 i3, x1)",
         file=T, targets=TC,
         old="        info.joining_by = 0\n        free_thread_info(gd, info)\n",
         new="        info.joining_by = 0\n"),
    # pl_thread_detach
    dict(id="THC1-D1 thread_detach does not mark the thread detached (aimed by tc06 d2: the join succeeds)",
         file=T, targets=TC,
         old="        info.detached = true\n    end\n    PL_UNLOCK(gd, L_THREAD)\n    return FTRUE\n",
         new="    end\n    PL_UNLOCK(gd, L_THREAD)\n    return FTRUE\n"),
    # pl_is_thread
    dict(id="THC1-I1 is_thread/1 answers the opposite (aimed by tc09 i1, i2; tc04 i3)",
         file=T, targets=TC,
         old="    return get_thread(_query_gd(ld), ld, A1, false) != 0 ? FTRUE : FFALSE\n",
         new="    return get_thread(_query_gd(ld), ld, A1, false) == 0 ? FTRUE : FFALSE\n"),
]
