# ORIGINAL: THR-A18's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-A18.py — the mutation battery of THR-A18 (src/pl-thread.jl: GCREQUEST_*, PL_THREAD_CANCEL_*, C_STACK_MIN,
# gc_sig_request, signalGCThreadCond, gc_running, cancelGCThread, GCthread, pl_gc_wait1_va, pl_gc_clear1_va, pl_gc_stop0_va,
# cleanupThreads!, stack_avail, require_c_stack, clear_low_c_stack; src/pl-incl.jl: the `c_stack_low` member the 13-argument constructor
# of PL_thread_info fills and the gc_* members `thread_state{T}()` fills), run ONCE, in CI (.github/workflows/mutation.yml; locally:
# tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as THR-A17.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`
# and `targets`. Killed by test/core_lang/test_thr_a18_swipl.jl (each id names its testset).
# Verdicts: written by the battery, not yet run.
# Every `old` is counted exactly once in its file by `python3 -I ~/backups/lk-reports/mutchk.py` (no Julia run): RE-FIT any that
# `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the A18 test, plus every test that runs the code the mutants touch: alloc_thread, the PL_thread_info
# constructor and `thread_state{T}()` (test_thr_t2, t3, t4, t7, a3, a7, a15, a17: they build the records and the thread table).
# NOT LISTED (with its reason):
#   * `PL_cleanup_fork` has one statement (`return nothing`): nothing to mutate.
#   * `pl_gc_wait1_va`: a mutant of `if req == 0` (never wait, or wait when a request is there) makes the task spin or sleep forever:
#     the battery would give a TIMEOUT, not a verdict (mutate_drive.py: TIMEOUT blocks a commit). The waiting itself is killed through
#     the waiter task of r07 (`continue` -> `return FFALSE`) and through the loop's unlock (r07 `!islocked`).
#   * `require_c_stack`'s `info.c_stack_low = true` and `PL_resource_error`: see the `equivalent=` rows A18-M93 to M95.
TARGETS = [
    "test/core_lang/test_thr_a18_swipl.jl",
    "test/core_lang/test_thr_t2_class_a_swipl.jl",
    "test/core_lang/test_thr_t3_class_a_swipl.jl",
    "test/core_lang/test_thr_t4_class_a_swipl.jl",
    "test/core_lang/test_thr_t7_class_a_swipl.jl",
    "test/core_lang/test_thr_a3_class_a_swipl.jl",
    "test/core_lang/test_thr_a7_class_a_swipl.jl",
    "test/core_lang/test_thr_a15_swipl.jl",
    "test/core_lang/test_thr_a17_swipl.jl",
]
TH = "src/pl-thread.jl"
IN = "src/pl-incl.jl"
CT = "nothing, nothing, UInt64(0), UInt64(0), nothing, UInt64(0), false, nothing, 0,\n        nothing, 0.0, 0\n    )"
TS = "AbstractLocalData[], 0, false, false, 0, gc_lock, Threads.Condition(gc_lock)"
GCT = "        lock(ts.gc_mutex)\n        try\n            if !ts.gc_starting                      # COMPARE_AND_SWAP_INT(&GC_starting, false, true)\n                ts.gc_starting = true\n                won = true\n            end\n        finally\n            unlock(ts.gc_mutex)\n        end\n"
SYM = 'Symbol("abort")'   # the atom, spelled so that the D-0164 whole-token filter accepts it
WAIT = "        if (req & GCREQUEST_ABORT) != 0\n            action = mk_sym(T, " + SYM + ")\n        elseif (req & GCREQUEST_AGC) != 0\n            action = mk_sym(T, :garbage_collect_atoms)\n        elseif (req & GCREQUEST_CGC) != 0\n            action = mk_sym(T, :garbage_collect_clauses)\n"
MUTANTS = [
    # ---- constants (r01) ----
    dict(id="A18-M1 GCREQUEST_AGC is 8 (KILL r01)", file=TH, targets=TARGETS,
         old="const GCREQUEST_AGC = 1 ", new="const GCREQUEST_AGC = 8 "),
    dict(id="A18-M2 GCREQUEST_CGC is 8 (KILL r01)", file=TH, targets=TARGETS,
         old="const GCREQUEST_CGC = 2 ", new="const GCREQUEST_CGC = 8 "),
    dict(id="A18-M3 GCREQUEST_ABORT is 8 (KILL r01)", file=TH, targets=TARGETS,
         old="const GCREQUEST_ABORT = 4 ", new="const GCREQUEST_ABORT = 8 "),
    dict(id="A18-M4 PL_THREAD_CANCEL_FAILED is 3 (KILL r01)", file=TH, targets=TARGETS,
         old="const PL_THREAD_CANCEL_FAILED = 0 ", new="const PL_THREAD_CANCEL_FAILED = 3 "),
    dict(id="A18-M6 PL_THREAD_CANCEL_MUST_JOIN is 1 (KILL r01, r05)", file=TH, targets=TARGETS,
         old="const PL_THREAD_CANCEL_MUST_JOIN = 2 ", new="const PL_THREAD_CANCEL_MUST_JOIN = 1 "),
    dict(id="A18-M7 C_STACK_MIN is 16 KiB (KILL r01)", file=TH, targets=TARGETS,
         old="const C_STACK_MIN = 32 * 1024", new="const C_STACK_MIN = 16 * 1024"),
    # ---- the members and their defaults (r01) ----
    dict(id="A18-M8 a made record starts with the C stack low (KILL r01)", file=IN, targets=TARGETS,
         old=CT, new="nothing, nothing, UInt64(0), UInt64(0), nothing, UInt64(0), true, nothing, 0,\n        nothing, 0.0, 0\n    )"),
    dict(id="A18-M9 the database starts with a collector thread id 1 (KILL r01)", file=IN, targets=TARGETS,
         old=TS, new="AbstractLocalData[], 1, false, false, 0, gc_lock, Threads.Condition(gc_lock)"),
    dict(id="A18-M10 the database starts with a start under way (KILL r01)", file=IN, targets=TARGETS,
         old=TS, new="AbstractLocalData[], 0, true, false, 0, gc_lock, Threads.Condition(gc_lock)"),
    dict(id="A18-M11 the database starts with the request mutex made (KILL r01)", file=IN, targets=TARGETS,
         old=TS, new="AbstractLocalData[], 0, false, true, 0, gc_lock, Threads.Condition(gc_lock)"),
    dict(id="A18-M12 the database starts with a request pending (KILL r01)", file=IN, targets=TARGETS,
         old=TS, new="AbstractLocalData[], 0, false, false, 1, gc_lock, Threads.Condition(gc_lock)"),
    dict(id="A18-M13 the condition is over a lock of its own (KILL r01: gc_cond.lock; r03: the waiter is never woken)", file=IN, targets=TARGETS,
         old=TS, new="AbstractLocalData[], 0, false, false, 0, gc_lock, Threads.Condition()"),
    # ---- gc_sig_request (r02) ----
    dict(id="A18-M14 the atom collection signal stands for the clause bit (KILL r02)", file=TH, targets=TARGETS,
         old="    if sig == SIG_ATOM_GC\n        return GCREQUEST_AGC", new="    if sig == SIG_ATOM_GC\n        return GCREQUEST_CGC"),
    dict(id="A18-M15 the clause collection signal stands for the atom bit (KILL r02)", file=TH, targets=TARGETS,
         old="    elseif sig == SIG_CLAUSE_GC\n        return GCREQUEST_CGC", new="    elseif sig == SIG_CLAUSE_GC\n        return GCREQUEST_AGC"),
    dict(id="A18-M16 the stop signal stands for the clause bit (KILL r02)", file=TH, targets=TARGETS,
         old="    elseif sig == SIG_PLABORT\n        return GCREQUEST_ABORT", new="    elseif sig == SIG_PLABORT\n        return GCREQUEST_CGC"),
    dict(id="A18-M17 the stop signal test also takes SIG_GC (KILL r02)", file=TH, targets=TARGETS,
         old="    elseif sig == SIG_PLABORT\n        return GCREQUEST_ABORT", new="    elseif sig == SIG_PLABORT || sig == SIG_GC\n        return GCREQUEST_ABORT"),
    dict(id="A18-M18 another signal is no assertion error (KILL r02, r03)", file=TH, targets=TARGETS,
         old="    @assert false \"gc_sig_request: $sig is no collector signal\"\n    return 0", new="    return 0"),
    # ---- signalGCThreadCond (r03) ----
    dict(id="A18-M19 a request replaces the word (KILL r03)", file=TH, targets=TARGETS,
         old="ts.gc_requests |= gc_sig_request(sig)", new="ts.gc_requests = gc_sig_request(sig)"),
    dict(id="A18-M20 a request is masked into the word (KILL r03)", file=TH, targets=TARGETS,
         old="ts.gc_requests |= gc_sig_request(sig)", new="ts.gc_requests &= gc_sig_request(sig)"),
    dict(id="A18-M21 the waiter is not woken (KILL r03, r07)", file=TH, targets=TARGETS,
         old="        notify(ts.gc_cond; all=false)\n", new="        nothing\n"),
    dict(id="A18-M22 every waiter is woken (KILL r03: two waiters)", file=TH, targets=TARGETS,
         old="notify(ts.gc_cond; all=false)", new="notify(ts.gc_cond; all=true)"),
    dict(id="A18-M23 the request mutex is left locked (KILL r03)", file=TH, targets=TARGETS,
         old="    finally\n        unlock(ts.gc_mutex)\n    end\n    return true\nend", new="    finally\n    end\n    return true\nend"),
    dict(id="A18-M24 the call answers false (KILL r03)", file=TH, targets=TARGETS,
         old="    end\n    return true\nend\n\n# PORT: pl-thread.c gc_running", new="    end\n    return false\nend\n\n# PORT: pl-thread.c gc_running"),
    # ---- gc_running (r04) ----
    dict(id="A18-M25 the id 0 is read in the thread table (KILL r04: index 0)", file=TH, targets=TARGETS,
         old="    if tid > 0 && tid <= length(ts.infos)", new="    if tid >= 0 && tid <= length(ts.infos)"),
    dict(id="A18-M26 the last thread is not read (KILL r04)", file=TH, targets=TARGETS,
         old="    if tid > 0 && tid <= length(ts.infos)", new="    if tid > 0 && tid < length(ts.infos)"),
    dict(id="A18-M27 the main thread is not read (KILL r04)", file=TH, targets=TARGETS,
         old="    if tid > 0 && tid <= length(ts.infos)", new="    if tid > 1 && tid <= length(ts.infos)"),
    dict(id="A18-M30 a freed slot is read (KILL r04)", file=TH, targets=TARGETS,
         old="        if info !== nothing && info.status == PL_THREAD_RUNNING", new="        if info.status == PL_THREAD_RUNNING"),
    dict(id="A18-M32 a reserved thread counts (KILL r04)", file=TH, targets=TARGETS,
         old="info !== nothing && info.status == PL_THREAD_RUNNING", new="info !== nothing && info.status != PL_THREAD_UNUSED"),
    dict(id="A18-M33 the answer is the id 1 (KILL r04)", file=TH, targets=TARGETS,
         old="        if info !== nothing && info.status == PL_THREAD_RUNNING\n            return tid", new="        if info !== nothing && info.status == PL_THREAD_RUNNING\n            return 1"),
    dict(id="A18-M34 no collector thread answers 1 (KILL r04)", file=TH, targets=TARGETS,
         old="    return 0\nend\n\n# PORT: pl-thread.c cancelGCThread", new="    return 1\nend\n\n# PORT: pl-thread.c cancelGCThread"),
    # ---- cancelGCThread (r05) ----
    dict(id="A18-M35 the stop request is not made (KILL r05)", file=TH, targets=TARGETS,
         old="    signalGCThreadCond(gd, tid, SIG_PLABORT)\n    return PL_THREAD_CANCEL_MUST_JOIN", new="    return PL_THREAD_CANCEL_MUST_JOIN"),
    dict(id="A18-M36 the request made is the atom collection (KILL r05)", file=TH, targets=TARGETS,
         old="    signalGCThreadCond(gd, tid, SIG_PLABORT)", new="    signalGCThreadCond(gd, tid, SIG_ATOM_GC)"),
    dict(id="A18-M37 the answer is the failure (KILL r05, r09)", file=TH, targets=TARGETS,
         old="    signalGCThreadCond(gd, tid, SIG_PLABORT)\n    return PL_THREAD_CANCEL_MUST_JOIN", new="    signalGCThreadCond(gd, tid, SIG_PLABORT)\n    return PL_THREAD_CANCEL_FAILED"),
    dict(id="A18-M38 the answer is the join done (KILL r05)", file=TH, targets=TARGETS,
         old="    signalGCThreadCond(gd, tid, SIG_PLABORT)\n    return PL_THREAD_CANCEL_MUST_JOIN", new="    signalGCThreadCond(gd, tid, SIG_PLABORT)\n    return PL_THREAD_CANCEL_JOINED"),
    # ---- GCthread (r06) ----
    dict(id="A18-M39 a collector id of 0 starts no thread (KILL r06)", file=TH, targets=TARGETS,
         old="    if ts.gc_id <= 0\n        won = false", new="    if ts.gc_id < 0\n        won = false"),
    dict(id="A18-M40 only the id 0 asks for a start (KILL r06: the id -1)", file=TH, targets=TARGETS,
         old="    if ts.gc_id <= 0\n        won = false", new="    if ts.gc_id == 0\n        won = false"),
    dict(id="A18-M42 a start under way is started again (KILL r06)", file=TH, targets=TARGETS,
         old="            if !ts.gc_starting                      # COMPARE_AND_SWAP_INT(&GC_starting, false, true)", new="            if ts.gc_starting                      # COMPARE_AND_SWAP_INT(&GC_starting, false, true)"),
    dict(id="A18-M43 the start is never won (KILL r06)", file=TH, targets=TARGETS,
         old="                ts.gc_starting = true\n                won = true", new="                ts.gc_starting = true"),
    dict(id="A18-M44 the start is won whatever the swap said (KILL r06: the start under way)", file=TH, targets=TARGETS,
         old="            end\n        finally\n            unlock(ts.gc_mutex)\n        end\n        if won", new="            end\n            won = true\n        finally\n            unlock(ts.gc_mutex)\n        end\n        if won"),
    dict(id="A18-M45 the start is made when it was not won (KILL r06)", file=TH, targets=TARGETS,
         old="        if won\n            if !ts.gc_initialized", new="        if !won\n            if !ts.gc_initialized"),
    dict(id="A18-M46 the first start does not mark the mutex made (KILL r06)", file=TH, targets=TARGETS,
         old="                ts.gc_initialized = true            # pthread_mutex_init, pthread_cond_init", new="                ts.gc_initialized = false           # pthread_mutex_init, pthread_cond_init"),
    dict(id="A18-M48 a later start keeps the requests (KILL r06)", file=TH, targets=TARGETS,
         old="            else\n                ts.gc_requests = 0\n            end", new="            else\n            end"),
    dict(id="A18-M50 the failed start leaves the start under way (KILL r06)", file=TH, targets=TARGETS,
         old="        ts.gc_starting = false                          # GC_starting = false", new="        ts.gc_starting = true                           # GC_starting = false"),
    dict(id="A18-M51 the answer is 0 (KILL r06)", file=TH, targets=TARGETS,
         old="    return ts.gc_id\nend", new="    return 0\nend"),
    dict(id="A18-M53 the swap is made without the request mutex (single task: not observable)", file=TH, targets=TARGETS,
         old=GCT, new="        if !ts.gc_starting\n            ts.gc_starting = true\n            won = true\n        end\n",
         equivalent="the mutex only serialises two tasks that call GCthread at once (the compare-and-swap, pl-thread.jl:3513-3522); a test of one task cannot tell it from its absence, and the answer and every field are the same"),
    # ---- $gc_wait (r07) ----
    dict(id="A18-M54 the stop test is inverted (KILL r07: with the stop request set the loop in pl_gc_wait1_va never ends, so the time-out of r07 is the kill)",
         expect="hang", site="pl_gc_wait1_va", file=TH, targets=TARGETS,
         old="        if (req & GCREQUEST_ABORT) != 0\n            action = mk_sym(T, " + SYM + ")", new="        if (req & GCREQUEST_ABORT) == 0\n            action = mk_sym(T, " + SYM + ")"),
    dict(id="A18-M55 the stop request answers the atom collection (KILL r07)", file=TH, targets=TARGETS,
         old="            action = mk_sym(T, " + SYM + ")", new="            action = mk_sym(T, :garbage_collect_atoms)"),
    dict(id="A18-M58 the stop request is tried after the atom collection (KILL r07: requests 7, 5, 6)", file=TH, targets=TARGETS,
         old=WAIT, new="        if (req & GCREQUEST_AGC) != 0\n            action = mk_sym(T, :garbage_collect_atoms)\n        elseif (req & GCREQUEST_ABORT) != 0\n            action = mk_sym(T, " + SYM + ")\n        elseif (req & GCREQUEST_CGC) != 0\n            action = mk_sym(T, :garbage_collect_clauses)\n"),
    dict(id="A18-M59 the clause collection is tried before the atom collection (KILL r07: request 3)", file=TH, targets=TARGETS,
         old=WAIT, new="        if (req & GCREQUEST_ABORT) != 0\n            action = mk_sym(T, " + SYM + ")\n        elseif (req & GCREQUEST_CGC) != 0\n            action = mk_sym(T, :garbage_collect_clauses)\n        elseif (req & GCREQUEST_AGC) != 0\n            action = mk_sym(T, :garbage_collect_atoms)\n"),
    dict(id="A18-M60 a request word without a bit of ours ends the call (KILL r07: the woken waiter reads 0 first)", file=TH, targets=TARGETS,
         old="        else\n            continue\n        end", new="        else\n            return FFALSE\n        end"),
    dict(id="A18-M61 the answer is always true (KILL r07: stop against garbage_collect_atoms)", file=TH, targets=TARGETS,
         old="        return PL_unify_atom(ld, A1, action) ? FTRUE : FFALSE\n    end\nend\n\n# PORT: pl-thread.c $gc_clear", new="        PL_unify_atom(ld, A1, action)\n        return FTRUE\n    end\nend\n\n# PORT: pl-thread.c $gc_clear"),
    # ---- $gc_clear (r08) ----
    dict(id="A18-M63 the atom action clears the clause bit (KILL r08)", file=TH, targets=TARGETS,
         old="        mask = GCREQUEST_AGC\n", new="        mask = GCREQUEST_CGC\n"),
    dict(id="A18-M64 the clause action clears the atom bit (KILL r08)", file=TH, targets=TARGETS,
         old="        mask = GCREQUEST_CGC\n    else", new="        mask = GCREQUEST_AGC\n    else"),
    dict(id="A18-M65 the atom test names the clause action (KILL r08)", file=TH, targets=TARGETS,
         old="    if sym_key(action) == sym_key(mk_sym(T, :garbage_collect_atoms))", new="    if sym_key(action) == sym_key(mk_sym(T, :garbage_collect_clauses))"),
    dict(id="A18-M66 the clear sets the bit (KILL r08)", file=TH, targets=TARGETS,
         old="ts.gc_requests &= ~mask", new="ts.gc_requests |= mask"),
    dict(id="A18-M68 the clear empties the word (KILL r08: the stop bit stays)", file=TH, targets=TARGETS,
         old="ts.gc_requests &= ~mask", new="ts.gc_requests = 0"),
    dict(id="A18-M69 another atom is no domain error (KILL r08)", file=TH, targets=TARGETS,
         old="        return PL_domain_error(ld, \"action\", A1) ? FTRUE : FFALSE", new="        PL_domain_error(ld, \"action\", A1)\n        return FTRUE"),
    dict(id="A18-M71 a non-atom is no error (KILL r08: the integer and the variable)", file=TH, targets=TARGETS,
         old="    action === nothing && return FFALSE\n    local mask::Int", new="    local mask::Int"),
    # ---- $gc_stop (r09) ----
    dict(id="A18-M73 a running collector thread is not asked (KILL r09)", file=TH, targets=TARGETS,
         old="    if tid != 0\n        return cancelGCThread", new="    if tid == 0\n        return cancelGCThread"),
    dict(id="A18-M74 a registered collector thread is asked, running or not (KILL r09)", file=TH, targets=TARGETS,
         old="    tid = gc_running(gd)\n    if tid != 0", new="    tid = gd.thread.gc_id\n    if tid != 0"),
    dict(id="A18-M75 the cancel answer is read as the failure (KILL r09)", file=TH, targets=TARGETS,
         old="cancelGCThread(gd, tid) != PL_THREAD_CANCEL_FAILED ? FTRUE : FFALSE", new="cancelGCThread(gd, tid) == PL_THREAD_CANCEL_FAILED ? FTRUE : FFALSE"),
    dict(id="A18-M76 without a collector thread the call succeeds (KILL r09)", file=TH, targets=TARGETS,
         old="    end\n    return FFALSE\nend\n\n# PORT: pl-thread.c cleanupThreads", new="    end\n    return FTRUE\nend\n\n# PORT: pl-thread.c cleanupThreads"),
    # ---- cleanupThreads! (r10) ----
    dict(id="A18-M77 the queues are not destroyed (KILL r10)", file=TH, targets=TARGETS,
         old="        destroyHTable(qt)\n        ts.queue_table = nothing", new="        ts.queue_table = nothing"),
    dict(id="A18-M78 the queue table is kept (KILL r10)", file=TH, targets=TARGETS,
         old="        destroyHTable(qt)\n        ts.queue_table = nothing\n    end", new="        destroyHTable(qt)\n    end"),
    dict(id="A18-M80 the alias table is kept (KILL r10)", file=TH, targets=TARGETS,
         old="    empty!(ts.thread_table)\n", new="    nothing\n"),
    dict(id="A18-M81 the thread records are kept (KILL r10)", file=TH, targets=TARGETS,
         old="    empty!(ts.infos)                                # PL_free(GD->thread.threads)\n    push!(ts.infos, nothing)\n", new="    ts.infos[1] = nothing\n"),
    dict(id="A18-M82 the slot of the main thread is kept (KILL r10)", file=TH, targets=TARGETS,
         old="    empty!(ts.infos)                                # PL_free(GD->thread.threads)\n    push!(ts.infos, nothing)\n", new="    empty!(ts.infos)                                # PL_free(GD->thread.threads)\n    push!(ts.infos, nothing)\n    push!(ts.infos, nothing)\n"),
    dict(id="A18-M83 the main thread's record is kept (KILL r10)", file=TH, targets=TARGETS,
         old="    empty!(ts.infos)                                # PL_free(GD->thread.threads)\n    push!(ts.infos, nothing)\n", new="    first_info = ts.infos[1]\n    empty!(ts.infos)                                # PL_free(GD->thread.threads)\n    push!(ts.infos, first_info)\n"),
    dict(id="A18-M84 the queue numbers are forgotten (KILL r10)", file=TH, targets=TARGETS,
         old="        ts.queue_table = nothing\n    end\n    mt = ts.mutex_table", new="        ts.queue_table = nothing\n        empty!(ts.queue_refs)\n    end\n    mt = ts.mutex_table"),
    # ---- stack_avail, require_c_stack, clear_low_c_stack (r12) ----
    dict(id="A18-M88 the C stack has no room (KILL r12)", file=TH, targets=TARGETS,
         old="    return typemax(UInt)\nend", new="    return UInt(0)\nend"),
    dict(id="A18-M90 a request is met when it is smaller than the room (KILL r12: the mark goes up and the error is raised)", file=TH, targets=TARGETS,
         old="    if !info.c_stack_low && needed > stack_avail(ld)", new="    if !info.c_stack_low && needed < stack_avail(ld)"),
    dict(id="A18-M91 a request of the whole room is not met (KILL r12)", file=TH, targets=TARGETS,
         old="    if !info.c_stack_low && needed > stack_avail(ld)", new="    if !info.c_stack_low && needed >= stack_avail(ld)"),
    dict(id="A18-M92 the check answers false (KILL r12)", file=TH, targets=TARGETS,
         old="    return true\nend\n\n# PORT: pl-thread.c clear_low_c_stack", new="    return false\nend\n\n# PORT: pl-thread.c clear_low_c_stack"),
    dict(id="A18-M93 the mark is read on the main record (not observable: the error branch is never taken)", file=TH, targets=TARGETS,
         old="    info = ld.thread_info\n    if !info.c_stack_low && needed > stack_avail(ld)", new="    info = ld.GD.thread.infos[1]\n    if !info.c_stack_low && needed > stack_avail(ld)",
         equivalent="`stack_avail` answers `typemax(UInt)` (pl-thread.jl:3643), so `needed > stack_avail(ld)` is false for every `needed` and the record is read only for the `!info.c_stack_low &&` operand that is then not used (require_c_stack, pl-thread.jl:3652)"),
    dict(id="A18-M94 the mark is not tested before the error (not observable: the error branch is never taken)", file=TH, targets=TARGETS,
         old="    if !info.c_stack_low && needed > stack_avail(ld)", new="    if needed > stack_avail(ld)",
         equivalent="`needed > stack_avail(ld)` is never true (`stack_avail` is `typemax(UInt)`, pl-thread.jl:3643), so the mark operand decides nothing (pl-thread.jl:3652)"),
    dict(id="A18-M95 the mark is set without the error (not observable: the branch is never taken)", file=TH, targets=TARGETS,
         old="        return PL_resource_error(ld, \"c_stack\")", new="        return true",
         equivalent="the branch `needed > stack_avail(ld)` is never taken (`stack_avail` is `typemax(UInt)`, pl-thread.jl:3643): pl-thread.jl:3653-3654 is dead code until `stack_avail` can answer a real size"),
    dict(id="A18-M96 the C stack mark is not cleared (KILL r12)", file=TH, targets=TARGETS,
         old="        info.c_stack_low = false", new="        info.c_stack_low = true"),
    dict(id="A18-M97 the mark is cleared only when the room is below the largest (KILL r12)", file=TH, targets=TARGETS,
         old="    if info.c_stack_low && stack_avail(ld) > C_STACK_MIN", new="    if info.c_stack_low && stack_avail(ld) < C_STACK_MIN"),
    dict(id="A18-M99 the mark is cleared on the main record (KILL r12: the engine's own record, ld2)", file=TH, targets=TARGETS,
         old="    info = ld.thread_info\n    if info.c_stack_low && stack_avail(ld) > C_STACK_MIN", new="    info = ld.GD.thread.infos[1]\n    if info.c_stack_low && stack_avail(ld) > C_STACK_MIN"),
    dict(id="A18-M100 the mark is cleared whether it is up or not (not observable: a mark that is down stays down)", file=TH, targets=TARGETS,
         old="    if info.c_stack_low && stack_avail(ld) > C_STACK_MIN", new="    if stack_avail(ld) > C_STACK_MIN",
         equivalent="with the mark down, `info.c_stack_low = false` writes the value it holds; the operand only skips a write (clear_low_c_stack, pl-thread.jl:3664-3666)"),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thr_a19_swipl.jl'], ['A18-M1', 'A18-M2', 'A18-M3', 'A18-M25', 'A18-M26', 'A18-M27', 'A18-M30', 'A18-M32', 'A18-M33', 'A18-M34', 'A18-M39', 'A18-M40', 'A18-M42', 'A18-M43', 'A18-M44', 'A18-M45', 'A18-M46', 'A18-M48', 'A18-M50', 'A18-M51', 'A18-M53']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
