# ORIGINAL: THR-A20's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-A20.py — the mutation battery of THR-A20 (src/pl-thread.jl, section "THR-A20": markAtomsMessageQueue,
# markAtomsThreadMessageQueue, markAtomsMessageQueues, initSimpleMutex, allocSimpleMutex, deleteSimpleMutex, freeSimpleMutex,
# recursive_attr, recursiveMutexInit/Delete/Lock/TryLock/Unlock), run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as THR-A19.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`
# and `targets`. Killed by test/core_lang/test_thr_a20_swipl.jl (each id names its testset).
# Verdicts: written by the battery, not yet run.
# Every `old` is counted exactly once in its file by `python3 -I ~/backups/lk-reports/mutchk.py` (no Julia run): RE-FIT any that
# `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the A20 test only: the functions of this piece have no other caller (no existing test calls them). The new
# `thread_state` field `mutexes` is built by the constructor every test of a thread database goes through; a mutant of that line is not listed
# (the replacement of `counting_mutex[]` by a value of another type does not construct, which is a load error, not a verdict).
# NO MUTANT CAN HANG: every row changes a lock call of a SINGLE task (a ReentrantLock, so a left-over hold is a re-entry, not a wait); the one
# test that hands a lock to another task checks that the lock is free first.
# NOT LISTED (with its reason):
#   * a `lock(gm)` moved after `unlock(ts.queueTable_mutex)` in markAtomsMessageQueues: no test can tell the two orders apart (it is the
#     order against a concurrent `message_queue_destroy/1`, which needs a second thread).
#   * `Int(v)` -> `Int(v) + 1` in markAtomsMessageQueues is listed (the last queue is out of bounds); a shift by one that stays in bounds
#     is the same queue table with the numbers shifted, which the slot test (`queue_refs[2] = nothing`) tells.
TARGETS = [
    "test/core_lang/test_thr_a20_swipl.jl",
]
TH = "src/pl-thread.jl"
MUTANTS = [
    # ---- markAtomsMessageQueue (r01) ----
    dict(id="A20-M1 markAtomsMessageQueue: the last message is not visited (KILL r01)", file=TH, targets=TARGETS,
         old="    while msg !== nothing\n        mark(msg.message::record{T})", new="    while msg !== nothing && msg.next !== nothing\n        mark(msg.message::record{T})"),
    dict(id="A20-M2 markAtomsMessageQueue: the message is handed over, not its record (KILL r01)", file=TH, targets=TARGETS,
         old="mark(msg.message::record{T})                # markAtomsRecord(msg->message)", new="mark(msg)                                   # markAtomsRecord(msg->message)"),
    dict(id="A20-M3 markAtomsMessageQueue: the walk starts at the tail (KILL r01)", file=TH, targets=TARGETS,
         old="    msg = queue.head\n    while msg !== nothing\n        mark(msg.message::record{T})", new="    msg = queue.tail\n    while msg !== nothing\n        mark(msg.message::record{T})"),
    dict(id="A20-M4 markAtomsMessageQueue: only the head is visited (KILL r01)", file=TH, targets=TARGETS,
         old="        msg = msg.next\n    end\n    return nothing\nend\n\n# ORIGINAL: the `mark` of the function above", new="        msg = nothing\n    end\n    return nothing\nend\n\n# ORIGINAL: the `mark` of the function above"),
    dict(id="A20-M5 _mark_record_nothing: the default mark raises (KILL r01)", file=TH, targets=TARGETS,
         old="_mark_record_nothing(_)::Nothing = nothing", new='_mark_record_nothing(_)::Nothing = error("marked")'),
    # ---- markAtomsThreadMessageQueue (r02) ----
    dict(id="A20-M6 markAtomsThreadMessageQueue: a thread with no queue is walked (KILL r02)", file=TH, targets=TARGETS,
         old="    q === nothing && return nothing\n    lock((q::message_queue{T}).gc_mutex)", new="    q === nothing && nothing\n    lock((q::message_queue{T}).gc_mutex)"),
    dict(id="A20-M7 markAtomsThreadMessageQueue: gc_mutex is not locked (KILL r02)", file=TH, targets=TARGETS,
         old="    lock((q::message_queue{T}).gc_mutex)            # simpleMutexLock(&q->gc_mutex)", new="    nothing                                         # simpleMutexLock(&q->gc_mutex)"),
    dict(id="A20-M8 markAtomsThreadMessageQueue: gc_mutex is not unlocked (KILL r02)", file=TH, targets=TARGETS,
         old="        unlock((q::message_queue{T}).gc_mutex)      # simpleMutexUnlock(&q->gc_mutex)", new="        nothing                                     # simpleMutexUnlock(&q->gc_mutex)"),
    dict(id="A20-M9 markAtomsThreadMessageQueue: gc_mutex is released only after an error (KILL r02)", file=TH, targets=TARGETS,
         old="    finally\n        unlock((q::message_queue{T}).gc_mutex)", new="    catch\n        unlock((q::message_queue{T}).gc_mutex)"),
    dict(id="A20-M10 markAtomsThreadMessageQueue: the mark function is not passed on (KILL r02)", file=TH, targets=TARGETS,
         old="        markAtomsMessageQueue(q::message_queue{T}, mark)\n    finally", new="        markAtomsMessageQueue(q::message_queue{T})\n    finally"),
    # ---- markAtomsMessageQueues (r03) ----
    dict(id="A20-M11 markAtomsMessageQueues: the missing table is not tested (KILL r03)", file=TH, targets=TARGETS,
         old="    if qt !== nothing                               # if ( queueTable )", new="    if true                                         # if ( queueTable )"),
    dict(id="A20-M12 markAtomsMessageQueues: queueTable_mutex is not locked (KILL r03)", file=TH, targets=TARGETS,
         old="                lock(ts.queueTable_mutex)           # simpleMutexLock(&queueTable_mutex)", new="                nothing                             # simpleMutexLock(&queueTable_mutex)"),
    dict(id="A20-M13 markAtomsMessageQueues: queueTable_mutex stays locked at the end of the table (KILL r03)", file=TH, targets=TARGETS,
         old='                finally\n                    unlock(ts.queueTable_mutex)\n                end\n', new='                finally\n                    q === nothing || unlock(ts.queueTable_mutex)\n                end\n'),
    dict(id="A20-M14 markAtomsMessageQueues: queueTable_mutex stays locked at a freed slot (KILL r03)", file=TH, targets=TARGETS,
         old='                finally\n                    unlock(ts.queueTable_mutex)\n                end\n', new='                finally\n                    (found && q === nothing) || unlock(ts.queueTable_mutex)\n                end\n'),
    dict(id="A20-M15 markAtomsMessageQueues: the slot is the one after the queue's number (KILL r03)", file=TH, targets=TARGETS,
         old='(q = ts.queue_refs[Int(v)])    # message', new='(q = ts.queue_refs[Int(v) + 1])    # message'),
    dict(id="A20-M16 markAtomsMessageQueues: every value names the first queue (KILL r03)", file=TH, targets=TARGETS,
         old='(q = ts.queue_refs[Int(v)])    # message', new='(q = ts.queue_refs[1])    # message'),
    dict(id="A20-M17 markAtomsMessageQueues: a freed slot is walked (KILL r03)", file=TH, targets=TARGETS,
         old='                q === nothing && continue\n                try\n                    markAtomsMessageQueue(q, mark)', new='                q === missing && continue\n                try\n                    markAtomsMessageQueue(q, mark)'),
    dict(id="A20-M18 markAtomsMessageQueues: the queue's gc_mutex is not locked (KILL r03)", file=TH, targets=TARGETS,
         old='                    q === nothing || lock(q.gc_mutex)       # simpleMutexLock(&q->gc_mutex)\n', new=''),
    dict(id="A20-M19 markAtomsMessageQueues: queueTable_mutex is held during the walk (KILL r03)", file=TH, targets=TARGETS,
         old='                finally\n                    unlock(ts.queueTable_mutex)\n                end\n                found || break\n                q === nothing && continue\n                try\n                    markAtomsMessageQueue(q, mark)\n                finally\n', new='                catch\n                    unlock(ts.queueTable_mutex)\n                    rethrow()\n                end\n                (found && q !== nothing) || unlock(ts.queueTable_mutex)\n                found || break\n                q === nothing && continue\n                try\n                    markAtomsMessageQueue(q, mark)\n                finally\n                    unlock(ts.queueTable_mutex)\n'),
    dict(id="A20-M20 markAtomsMessageQueues: the queue's gc_mutex stays locked (KILL r03)", file=TH, targets=TARGETS,
         old='                    unlock(q.gc_mutex)              # simpleMutexUnlock(&q->gc_mutex)\n', new='                    nothing                         # simpleMutexUnlock(&q->gc_mutex)\n'),
    dict(id="A20-M21 markAtomsMessageQueues: the queue's gc_mutex is released only after an error (KILL r03)", file=TH, targets=TARGETS,
         old='                finally\n                    unlock(q.gc_mutex)', new='                catch\n                    unlock(q.gc_mutex)'),
    dict(id="A20-M22 markAtomsMessageQueues: the mark function is not passed on (KILL r03)", file=TH, targets=TARGETS,
         old='                    markAtomsMessageQueue(q, mark)\n                finally', new='                    markAtomsMessageQueue(q)\n                finally'),
    dict(id="A20-M23 markAtomsMessageQueues: the enumerator is not freed (KILL r03)", file=TH, targets=TARGETS,
         old="        finally\n            freeTableEnum(e)\n        end", new="        finally\n            nothing\n        end"),
    # ---- initSimpleMutex / allocSimpleMutex (r04, r05, r06) ----
    dict(id="A20-M24 initSimpleMutex: the count is not reset (KILL r05)", file=TH, targets=TARGETS,
         old="    m.count = 0\n    m.lock_count = 0", new="    m.lock_count = 0"),
    dict(id="A20-M25 initSimpleMutex: the count starts at one (KILL r04)", file=TH, targets=TARGETS,
         old="    m.count = 0\n    m.lock_count = 0", new="    m.count = 1\n    m.lock_count = 0"),
    dict(id="A20-M26 initSimpleMutex: lock_count is not reset (KILL r05)", file=TH, targets=TARGETS,
         old="    m.lock_count = 0\n    m.collisions = 0", new="    m.collisions = 0"),
    dict(id="A20-M27 initSimpleMutex: collisions is not reset (KILL r05)", file=TH, targets=TARGETS,
         old="    m.collisions = 0                                # O_CONTENTION_STATISTICS", new="    nothing                                         # O_CONTENTION_STATISTICS"),
    dict(id="A20-M28 initSimpleMutex: the owner is not cleared (KILL r05)", file=TH, targets=TARGETS,
         old="    @atomic m.owner = nothing\n    PL_LOCK(gd, L_MUTEX)", new="    PL_LOCK(gd, L_MUTEX)"),
    dict(id="A20-M29 initSimpleMutex: L_MUTEX is not taken (KILL r04)", file=TH, targets=TARGETS,
         old="    PL_LOCK(gd, L_MUTEX)\n    try\n        pushfirst!(gd.thread.mutexes, m)", new="    try\n        pushfirst!(gd.thread.mutexes, m)"),
    dict(id="A20-M30 initSimpleMutex: the mutex goes last on the chain (KILL r04)", file=TH, targets=TARGETS,
         old="        pushfirst!(gd.thread.mutexes, m)            # m->next", new="        push!(gd.thread.mutexes, m)                 # m->next"),
    dict(id="A20-M31 initSimpleMutex: L_MUTEX is not released (KILL r04)", file=TH, targets=TARGETS,
         old="    finally\n        PL_UNLOCK(gd, L_MUTEX)\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c allocSimpleMutex",
         new="    finally\n        nothing\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c allocSimpleMutex"),
    dict(id="A20-M32 allocSimpleMutex: the new mutex is not put on the chain (KILL r04)", file=TH, targets=TARGETS,
         old="    m = counting_mutex(name)\n    initSimpleMutex(gd, m)", new="    m = counting_mutex(name)\n    nothing"),
    dict(id="A20-M33 allocSimpleMutex: the name is lost (KILL r04)", file=TH, targets=TARGETS,
         old="    m = counting_mutex(name)\n    initSimpleMutex(gd, m)", new='    m = counting_mutex("")\n    initSimpleMutex(gd, m)'),
    # ---- deleteSimpleMutex / freeSimpleMutex (r04, r05, r06) ----
    dict(id="A20-M34 deleteSimpleMutex: L_MUTEX is not taken (KILL r04)", file=TH, targets=TARGETS,
         old="function deleteSimpleMutex(gd::PL_global_data, m::counting_mutex)::Nothing\n    PL_LOCK(gd, L_MUTEX)", new="function deleteSimpleMutex(gd::PL_global_data, m::counting_mutex)::Nothing\n    nothing"),
    dict(id="A20-M35 deleteSimpleMutex: L_MUTEX is not released (KILL r04)", file=TH, targets=TARGETS,
         old="    finally\n        PL_UNLOCK(gd, L_MUTEX)\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c freeSimpleMutex",
         new="    finally\n        nothing\n    end\n    return nothing\nend\n\n# PORT: pl-thread.c freeSimpleMutex"),
    dict(id="A20-M36 deleteSimpleMutex: the head is the one removed (KILL r04)", file=TH, targets=TARGETS,
         old="            if chain[i] === m\n", new="            if i == 1\n"),
    dict(id="A20-M37 deleteSimpleMutex: the first slot is cut, not the mutex's (KILL r04)", file=TH, targets=TARGETS,
         old="                deleteat!(chain, i)                 # m->next->prev", new="                deleteat!(chain, 1)                 # m->next->prev"),
    dict(id="A20-M38 deleteSimpleMutex: every entry of the mutex is removed (KILL r05)", file=TH, targets=TARGETS,
         old="                deleteat!(chain, i)                 # m->next->prev = m->prev; m->prev->next = m->next\n                break\n", new="                deleteat!(chain, i)                 # m->next->prev = m->prev; m->prev->next = m->next\n"),
    dict(id="A20-M39 deleteSimpleMutex: the chain is left alone (KILL r04)", file=TH, targets=TARGETS,
         old="                deleteat!(chain, i)                 # m->next->prev", new="                nothing                             # m->next->prev"),
    dict(id="A20-M40 freeSimpleMutex: the mutex is not taken off the chain (KILL r04)", file=TH, targets=TARGETS,
         old="    deleteSimpleMutex(gd, m)\n    return nothing\nend\n\n# DIVERGES: Linux's values", new="    nothing\n    return nothing\nend\n\n# DIVERGES: Linux's values"),
    dict(id="A20-M41 deleteSimpleMutex: the comparison is `==` (EQUIVALENT)", file=TH, targets=TARGETS,
         old="            if chain[i] === m\n", new="            if chain[i] == m\n",
         equivalent="`counting_mutex` defines no `==` (src/pl-incl.jl:3866-3882 has the constructor and `deepcopy_internal` only), so `==` on two of them is the default `===` (pl-thread.jl, deleteSimpleMutex)"),
    # ---- recursive_attr and recursiveMutexInit (r07) ----
    dict(id="A20-M42 EBUSY is 17 (KILL r07)", file=TH, targets=TARGETS,
         old="const EBUSY = 16", new="const EBUSY = 17"),
    dict(id="A20-M43 PTHREAD_MUTEX_RECURSIVE is 0 (KILL r07)", file=TH, targets=TARGETS,
         old="const PTHREAD_MUTEX_RECURSIVE = 1", new="const PTHREAD_MUTEX_RECURSIVE = 0"),
    dict(id="A20-M44 recursive_attr: the return code is 1 (KILL r07)", file=TH, targets=TARGETS,
         old="    return (0, PTHREAD_MUTEX_RECURSIVE)", new="    return (1, PTHREAD_MUTEX_RECURSIVE)"),
    dict(id="A20-M45 recursiveMutexInit: no new lock (KILL r07)", file=TH, targets=TARGETS,
         old="    rc != 0 && return rc\n    m.lock = ReentrantLock()                        # pthread_mutex_init(&(m->lock), attr)", new="    rc != 0 && return rc\n    nothing                                         # pthread_mutex_init(&(m->lock), attr)"),
    dict(id="A20-M46 recursiveMutexInit: the attribute's code test is inverted (KILL r07)", file=TH, targets=TARGETS,
         old="    rc != 0 && return rc\n    m.lock", new="    rc != 0 || return rc\n    m.lock"),
    dict(id="A20-M47 recursiveMutexInit: the answer is 1 (KILL r07)", file=TH, targets=TARGETS,
         old="    rc != 0 && return rc\n    m.lock = ReentrantLock()                        # pthread_mutex_init(&(m->lock), attr)\n    return 0", new="    rc != 0 && return rc\n    m.lock = ReentrantLock()                        # pthread_mutex_init(&(m->lock), attr)\n    return 1"),
    dict(id="A20-M48 recursiveMutexInit: the attribute's code test is dead (EQUIVALENT)", file=TH, targets=TARGETS,
         old="    rc, _ = recursive_attr()\n    rc != 0 && return rc\n", new="    rc, _ = recursive_attr()\n",
         equivalent="`recursive_attr` answers the return code 0 in every case (pl-thread.jl, recursive_attr: the constant pair `(0, PTHREAD_MUTEX_RECURSIVE)`), so `rc != 0` is false and the early return never runs"),
    # ---- recursiveMutexDelete / Lock (r08) ----
    dict(id="A20-M49 recursiveMutexDelete: the answers are swapped (KILL r08)", file=TH, targets=TARGETS,
         old="    return islocked(m.lock) ? EBUSY : 0\nend", new="    return islocked(m.lock) ? 0 : EBUSY\nend"),
    dict(id="A20-M50 recursiveMutexDelete: a locked mutex is destroyed (KILL r08)", file=TH, targets=TARGETS,
         old="    return islocked(m.lock) ? EBUSY : 0\nend", new="    return 0\nend"),
    dict(id="A20-M51 recursiveMutexLock: the lock is not taken (KILL r08)", file=TH, targets=TARGETS,
         old="    lock(m.lock)\n    return 0", new="    nothing\n    return 0"),
    dict(id="A20-M52 recursiveMutexLock: the answer is 1 (KILL r08)", file=TH, targets=TARGETS,
         old="    lock(m.lock)\n    return 0", new="    lock(m.lock)\n    return 1"),
    # ---- recursiveMutexTryLock (r09) ----
    dict(id="A20-M53 recursiveMutexTryLock: the answers are swapped (KILL r09)", file=TH, targets=TARGETS,
         old="    return trylock(m.lock) ? 0 : EBUSY", new="    return trylock(m.lock) ? EBUSY : 0"),
    dict(id="A20-M54 recursiveMutexTryLock: a busy mutex answers 0 (KILL r09)", file=TH, targets=TARGETS,
         old="    return trylock(m.lock) ? 0 : EBUSY", new="    return trylock(m.lock) ? 0 : 0"),
    dict(id="A20-M55 recursiveMutexTryLock: a busy mutex answers EPERM (KILL r09)", file=TH, targets=TARGETS,
         old="    return trylock(m.lock) ? 0 : EBUSY", new="    return trylock(m.lock) ? 0 : EPERM"),
    dict(id="A20-M56 recursiveMutexTryLock: the lock is only looked at (KILL r09)", file=TH, targets=TARGETS,
         old="    return trylock(m.lock) ? 0 : EBUSY", new="    return islocked(m.lock) ? EBUSY : 0"),
    # ---- recursiveMutexUnlock (r08, r09) ----
    dict(id="A20-M57 recursiveMutexUnlock: the lock is not released (KILL r08)", file=TH, targets=TARGETS,
         old="    try\n        unlock(m.lock)\n    catch err", new="    try\n        nothing\n    catch err"),
    dict(id="A20-M58 recursiveMutexUnlock: a mutex that is not held answers 0 (KILL r08)", file=TH, targets=TARGETS,
         old="        return EPERM\n    end\n    return 0\nend", new="        return 0\n    end\n    return 0\nend"),
    dict(id="A20-M59 recursiveMutexUnlock: a released mutex answers EPERM (KILL r08)", file=TH, targets=TARGETS,
         old="        return EPERM\n    end\n    return 0\nend", new="        return EPERM\n    end\n    return EPERM\nend"),
    dict(id="A20-M60 recursiveMutexUnlock: every error is raised again (KILL r08)", file=TH, targets=TARGETS,
         old="        err isa ErrorException || rethrow()", new="        false || rethrow()"),
    dict(id="A20-M61 recursiveMutexUnlock: every error is the not-held answer (EQUIVALENT)", file=TH, targets=TARGETS,
         old="        err isa ErrorException || rethrow()", new="        true || rethrow()",
         equivalent="`unlock` of a `ReentrantLock` raises an `ErrorException` (\"unlock from wrong thread\" / \"unlock count must match lock count\") and nothing else in the cases a test can build; an interrupt of the task is not a test case. A different exception type would make r08 fail on the ORIGINAL code (risk spot (a) of the handoff), not tell the two apart"),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thr_a22_swipl.jl'], ['A20-M32', 'A20-M33', 'A20-M42', 'A20-M45', 'A20-M46', 'A20-M47', 'A20-M48', 'A20-M49', 'A20-M50', 'A20-M51', 'A20-M52', 'A20-M53', 'A20-M54', 'A20-M55', 'A20-M56', 'A20-M57', 'A20-M58', 'A20-M59', 'A20-M60', 'A20-M61']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
