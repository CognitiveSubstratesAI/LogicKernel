# ORIGINAL: TABWAIT1's mutant list — no swipl-devel counterpart.
# tools/mutants/TABWAIT1.py — the mutation battery of the wait-for graph of the threads of shared tables (src/pl-tabling.jl: register_waiting,
# unregister_waiting, thread_waits_for_trie, stat_deadlock, is_deadlock, wait_for_table_to_complete), `cv_wait` (src/pl-thread.jl) and the
# `$trie_property` wait/deadlock branches and the trie constructor's counters (src/pl-trie.jl). Run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as LEFTROWS11.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` and `targets`. Each id names the testset of test/core_lang/test_tabwait1.jl that kills it. Verdicts: written by the battery, not yet
# run (no Julia was run by the coding agent).
# TARGETS (audit D-0238): the graph functions have no caller in src/ (claim_answer_table, TH1, is their one caller upstream), so
# test_tabwait1.jl is their only target; test_tabling_sdg_swipl.jl and test_tabling_min_swipl.jl are listed as the older tabling tests that
# build tries and tables in the same database. The trie rows widen to the `$trie_property` and trie tests that build every trie.
# NOT LISTED (with its reason):
#   * the exit of the cycle (`tid == mytid`) of `stat_deadlock` and `is_deadlock`: a changed one never leaves a cycle.
#   * the loop conditions of `stat_deadlock`, `is_deadlock` and `wait_for_table_to_complete` (`while true`, `atrie.tid != 0 || break`) and the
#     lock wait of `cv_wait`/`wait(cond)` (a changed one does not stop the walk or the wait).
#   * `PL_handle_signals(ld) < 0` of `wait_for_table_to_complete` and `cv_wait(...) == CV_INTR`: the interrupted branch needs a signal raised in a
#     thread; no row reaches it (the KNOWN DIFFERENCE named in the test header).
GRAPH_TARGETS = [
    "test/core_lang/test_tabwait1.jl",
    "test/core_lang/test_tabling_sdg_swipl.jl",
    "test/core_lang/test_tabling_min_swipl.jl",
]
TRIE_TARGETS = GRAPH_TARGETS + [
    "test/core_lang/test_trie_property_idg_swipl.jl",
    "test/core_lang/test_tabling_idg_swipl.jl",
    "test/core_lang/test_tabling_answers_swipl.jl",
    "test/core_lang/test_trie_gen_swipl.jl",     # TAB-S08C: the t-rows of its .pl program read the two wait-graph counters of `$trie_property`
]
TH1_TARGETS = [
    "test/core_lang/test_th1_tabwait.jl",     # TH1: the thread test (several waiters on one condition)
    "test/core_lang/test_tabwait1.jl",
]
TARGETS = TRIE_TARGETS + [TH1_TARGETS[0]]      # the file's list: every target of a row (`plan` refuses a row target outside it)
F = "src/pl-tabling.jl"
FT = "src/pl-thread.jl"
FR = "src/pl-trie.jl"
MUTANTS = [
    # register_waiting
    dict(id="TABWAIT1-R1 register_waiting stores no table (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="    ta[tid] = atrie\n\n    return nothing",
         new="    ta[tid] = nothing\n\n    return nothing"),
    dict(id="TABWAIT1-R2 register_waiting grows the array one slot too late: a thread one past the end finds no slot (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="    if n0 < tid\n        resize!(ta, tid)",
         new="    if n0 < tid - 1\n        resize!(ta, tid)"),
    dict(id="TABWAIT1-R3 register_waiting leaves the first new slot unset (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="        for i in (n0 + 1):tid\n            ta[i] = nothing",
         new="        for i in (n0 + 2):tid\n            ta[i] = nothing"),
    dict(id="TABWAIT1-R4 register_waiting registers under the thread below (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="    ta[tid] = atrie\n\n    return nothing",
         new="    ta[tid - 1] = atrie\n\n    return nothing"),
    # unregister_waiting
    dict(id="TABWAIT1-U1 unregister_waiting keeps the entry (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="    gd.tabling_waiting[tid] = nothing\n",
         new="    gd.tabling_waiting[tid] = atrie\n"),
    dict(id="TABWAIT1-U2 unregister_waiting clears the entry of the thread above (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="    gd.tabling_waiting[tid] = nothing\n",
         new="    gd.tabling_waiting[tid + 1] = nothing\n"),
    # thread_waits_for_trie
    dict(id="TABWAIT1-W1 thread_waits_for_trie answers nothing for every thread (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="        return ta[tid]\n",
         new="        return nothing\n"),
    dict(id="TABWAIT1-W2 thread_waits_for_trie reads thread 0 too (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="    if 1 <= tid <= length(ta)\n",
         new="    if 0 <= tid <= length(ta)\n"),
    dict(id="TABWAIT1-W3 thread_waits_for_trie reads a negative thread id (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="    if 1 <= tid <= length(ta)\n",
         new="    if tid <= length(ta)\n"),
    dict(id="TABWAIT1-W4 thread_waits_for_trie reads one slot beyond the array (KILL `tw01`)",
         file=F, targets=GRAPH_TARGETS,
         old="    if 1 <= tid <= length(ta)\n",
         new="    if 1 <= tid <= length(ta) + 1\n"),
    # stat_deadlock
    dict(id="TABWAIT1-S1 stat_deadlock counts the asked table twice (KILL `tw03`, `tw04`, `tw05`)",
         file=F, targets=GRAPH_TARGETS,
         old="    atrie.stats_deadlock += 1                           # TRIE_STAT_INC(atrie, deadlock)",
         new="    atrie.stats_deadlock += 2                           # TRIE_STAT_INC(atrie, deadlock)"),
    dict(id="TABWAIT1-S2 stat_deadlock counts a table of the chain twice (KILL `tw04`, `tw05`)",
         file=F, targets=GRAPH_TARGETS,
         old="            t.stats_deadlock += 1                       # TRIE_STAT_INC(t, deadlock)",
         new="            t.stats_deadlock += 2                       # TRIE_STAT_INC(t, deadlock)"),
    dict(id="TABWAIT1-S3 stat_deadlock counts no table of the chain (KILL `tw04`, `tw05`)",
         file=F, targets=GRAPH_TARGETS,
         old="            t.stats_deadlock += 1                       # TRIE_STAT_INC(t, deadlock)\n            tid = t.tid\n        end\n\n        if t === nothing || tid == 0\n            return nothing",
         new="            tid = t.tid\n        end\n\n        if t === nothing || tid == 0\n            return nothing"),
    dict(id="TABWAIT1-S5 stat_deadlock follows its own thread instead of the table's owner (KILL `tw05`)",
         file=F, targets=GRAPH_TARGETS,
         old="            t.stats_deadlock += 1                       # TRIE_STAT_INC(t, deadlock)\n            tid = t.tid",
         new="            t.stats_deadlock += 1                       # TRIE_STAT_INC(t, deadlock)\n            tid = mytid"),
    dict(id="TABWAIT1-S6 stat_deadlock stops at the first table that is waited for, not at a missing one (KILL `tw05`)",
         file=F, targets=GRAPH_TARGETS,
         old="        if t === nothing || tid == 0\n            return nothing",
         new="        if t !== nothing || tid == 0\n            return nothing"),
    dict(id="TABWAIT1-S7 stat_deadlock does not stop at an owner of 0: the next lookup of thread 0 finds nothing and ends the walk",
         file=F, targets=GRAPH_TARGETS,
         old="        if t === nothing || tid == 0\n            return nothing",
         new="        if t === nothing\n            return nothing",
         equivalent="thread_waits_for_trie(gd, 0) is nothing (the `1 <= tid` guard, src/pl-tabling.jl thread_waits_for_trie), so the walk ends at the next lookup with the same counters; upstream's MSB(0) is the case the test avoids"),
    # is_deadlock
    dict(id="TABWAIT1-I1 is_deadlock answers true when nobody waits (KILL `tw02`)",
         file=F, targets=GRAPH_TARGETS,
         old="        if t === nothing || tid == 0\n            return false",
         new="        if t === nothing || tid == 0\n            return true"),
    dict(id="TABWAIT1-I2 is_deadlock does not count the cycle (KILL `tw03`, `tw04`)",
         file=F, targets=GRAPH_TARGETS,
         old="            stat_deadlock(gd, atrie)\n            return true",
         new="            return true"),
    dict(id="TABWAIT1-I3 is_deadlock answers false for a cycle (KILL `tw03`, `tw04`)",
         file=F, targets=GRAPH_TARGETS,
         old="            stat_deadlock(gd, atrie)\n            return true",
         new="            stat_deadlock(gd, atrie)\n            return false"),
    dict(id="TABWAIT1-I4 is_deadlock follows its own thread: any waiting owner is a cycle (KILL `tw02`)",
         file=F, targets=GRAPH_TARGETS,
         old="        if t !== nothing\n            tid = t.tid\n        end\n\n        if t === nothing || tid == 0\n            return false",
         new="        if t !== nothing\n            tid = mytid\n        end\n\n        if t === nothing || tid == 0\n            return false"),
    dict(id="TABWAIT1-I6 is_deadlock reads the owner of the table instead of the asker's thread: the chain starts one step on (KILL `tw03`)",
         file=F, targets=GRAPH_TARGETS,
         old="    mytid = atrie.tid\n    tid = mytid\n\n    while true\n        t = thread_waits_for_trie(gd, tid)\n        if t !== nothing\n            tid = t.tid\n        end\n\n        if t === nothing || tid == 0\n            return false",
         new="    mytid = atrie.tid\n    tid = mytid + 1\n\n    while true\n        t = thread_waits_for_trie(gd, tid)\n        if t !== nothing\n            tid = t.tid\n        end\n\n        if t === nothing || tid == 0\n            return false"),
    # wait_for_table_to_complete
    dict(id="TABWAIT1-C1 wait_for_table_to_complete answers false after the wait (KILL `tw06`)",
         file=F, targets=GRAPH_TARGETS,
         old="        atrie.tid != 0 || break\n    end\n\n    return true",
         new="        atrie.tid != 0 || break\n    end\n\n    return false"),
    dict(id="TABWAIT1-C2 wait_for_table_to_complete waits on a condition of its own, not the table mutex's (KILL `tw06`)",
         file=F, targets=GRAPH_TARGETS,
         old="        if cv_wait(ld, gd.tabling_cvar) == CV_INTR",
         new="        if cv_wait(ld, Threads.Condition(gd.tabling_cvar.lock)) == CV_INTR"),
    # cv_wait
    dict(id="TABWAIT1-V1 cv_wait gives a deadline of now: it answers CV_TIMEDOUT at once (KILL `tw07`)",
         file=FT, targets=GRAPH_TARGETS,
         old="    return cv_timedwait(ld, nothing, cv, nothing, nothing)",
         new="    return cv_timedwait(ld, nothing, cv, 0.0, nothing)"),
    # $trie_property
    dict(id="TABWAIT1-P1 $trie_property wait reads the deadlock counter (KILL `tw08`)",
         file=FR, targets=TRIE_TARGETS,
         old="return PL_unify_int64(ld, arg, tr.stats_wait) ? FTRUE : FFALSE",
         new="return PL_unify_int64(ld, arg, tr.stats_deadlock) ? FTRUE : FFALSE"),
    dict(id="TABWAIT1-P2 $trie_property deadlock reads the wait counter (KILL `tw08`)",
         file=FR, targets=TRIE_TARGETS,
         old="return PL_unify_int64(ld, arg, tr.stats_deadlock) ? FTRUE : FFALSE\n    elseif name == sym_key(mk_sym(T, :invalidated))",
         new="return PL_unify_int64(ld, arg, tr.stats_wait) ? FTRUE : FFALSE\n    elseif name == sym_key(mk_sym(T, :invalidated))"),
    dict(id="TABWAIT1-P3 a new trie starts with a wait count of 1 (KILL `tw08`)",
         file=FR, targets=TRIE_TARGETS,
         old="        0, 0, 0                                                 # tid, stats_wait, stats_deadlock (TABWAIT1)",
         new="        0, 1, 0                                                 # tid, stats_wait, stats_deadlock (TABWAIT1)"),
    dict(id="TABWAIT1-P4 a new trie starts with a deadlock count of 1 (KILL `tw08`)",
         file=FR, targets=TRIE_TARGETS,
         old="        0, 0, 0                                                 # tid, stats_wait, stats_deadlock (TABWAIT1)",
         new="        0, 0, 1                                                 # tid, stats_wait, stats_deadlock (TABWAIT1)"),
    # TH1 (audit D-1445 item 2): the lock call of the guarded section of the wait, in `cv_timedwait` (src/pl-thread.jl:1142), the Timer callback that
    # ends a 0.25 s slice. Without it `notify` runs with the condition's lock not held (a ConcurrencyViolationError in the Timer's task), so no slice
    # wakes a waiter: test_th1_tabwait.jl th02 (the owner clears tid and does not broadcast) fails on its 30 s deadline, a plain test failure.
    # TARGETS: the thread test and test_tabwait1.jl. Other callers of `cv_timedwait` (the message-queue tests of test/thread) would run to their own
    # timeout under this mutant: this is a KILL row (the thread test kills it), widen the list to them only if it SURVIVES.
    # NOT LISTED (race not reliably observable): a mutant of `cv_broadcast` or of `notify(cond; all=true)` in the timer: a waiter that misses a wake-up
    # is woken by the next slice, as in the C, so no thread row fails reliably: those stay "no thread test".
    dict(id="TABWAIT1-TH1a cv_timedwait: the clock does not notify the waiter at the end of a slice (KILL `th02` of test_th1_tabwait.jl)",
         file="src/os/pl-os.jl", targets=TH1_TARGETS,
         old="        notify(cond)\n    finally\n        unlock(cond)\n    end\n    return true\n",
         new="    finally\n        unlock(cond)\n    end\n    return true\n"),
]
