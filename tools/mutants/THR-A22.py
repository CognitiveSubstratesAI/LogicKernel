# ORIGINAL: THR-A22's mutant list — no swipl-devel counterpart.
# tools/mutants/THR-A22.py — the mutation battery of THR-A22 (src/pl-thread.jl, section "THR-A22": the owner/count recursive mutex
# `recursiveMutexOwned` with recursiveMutexInit/Delete/Lock/TryLock/Unlock, link_mutexes, msg_statistics), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as THR-A20.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`
# and `targets`. Killed by test/core_lang/test_thr_a22_swipl.jl (each id names its testset).
# Verdicts: written by the battery, not yet run.
# Every `old` is counted exactly once in its file by `python3 -I ~/backups/lk-reports/mutchk.py` (no Julia run): RE-FIT any that
# `tools/warm.sh fmt` rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the A22 test only: the functions of this piece have no other caller (the owner/count struct, `link_mutexes` and
# `msg_statistics` are called by nothing else; the chain `gd.thread.mutexes` is also read by the THR-A20 test, whose rows do not call
# `link_mutexes`, so a mutant of this piece cannot reach it).
# NO MUTANT CAN HANG: a row that leaves a lock held makes a later `lock` of the same task a re-entry (a ReentrantLock); the only other
# task a test uses locks a free mutex once and ends.
TARGETS = [
    "test/core_lang/test_thr_a22_swipl.jl",
]
TH = "src/pl-thread.jl"
MUTANTS = [
    # ---- recursiveMutexOwned / recursiveMutexInit (r01) ----
    dict(id="A22-M1 recursiveMutexOwned(): a new mutex starts with count 1 (KILL r01)", file=TH, targets=TARGETS,
         old="recursiveMutexOwned(ReentrantLock(), nothing, UInt32(0))", new="recursiveMutexOwned(ReentrantLock(), nothing, UInt32(1))"),
    dict(id="A22-M2 recursiveMutexInit: the owner is kept (KILL r01)", file=TH, targets=TARGETS,
         old="    m.owner = nothing                               # m->owner = 0\n    m.count = UInt32(0)", new="    m.count = UInt32(0)"),
    dict(id="A22-M3 recursiveMutexInit: the count is kept (KILL r01)", file=TH, targets=TARGETS,
         old="    m.count = UInt32(0)                             # m->count = 0\n", new=""),
    dict(id="A22-M4 recursiveMutexInit: the lock is kept (KILL r01)", file=TH, targets=TARGETS,
         old="    m.lock = ReentrantLock()                        # pthread_mutex_init(&(m->lock), attr)\n    return 0\nend\n\n# PORT: pl-thread.c recursiveMutexDelete",
         new="    return 0\nend\n\n# PORT: pl-thread.c recursiveMutexDelete"),
    dict(id="A22-M5 recursiveMutexInit: answers 1 (KILL r01)", file=TH, targets=TARGETS,
         old="    m.count = UInt32(0)                             # m->count = 0\n    m.lock = ReentrantLock()                        # pthread_mutex_init(&(m->lock), attr)\n    return 0",
         new="    m.count = UInt32(0)                             # m->count = 0\n    m.lock = ReentrantLock()                        # pthread_mutex_init(&(m->lock), attr)\n    return 1"),
    # ---- recursiveMutexDelete (r01, r04) ----
    dict(id="A22-M6 recursiveMutexDelete: an owned mutex answers 0 (KILL r01)", file=TH, targets=TARGETS,
         old="m.owner !== nothing && return EBUSY", new="m.owner !== nothing && return 0"),
    dict(id="A22-M7 recursiveMutexDelete: a mutex without an owner answers EBUSY (KILL r01)", file=TH, targets=TARGETS,
         old="m.owner !== nothing && return EBUSY", new="m.owner === nothing && return EBUSY"),
    dict(id="A22-M8 recursiveMutexDelete: a held lock without an owner answers 0 (KILL r01)", file=TH, targets=TARGETS,
         old="    m.owner !== nothing && return EBUSY             # if ( m->owner != 0 ) return EBUSY\n    return islocked(m.lock) ? EBUSY : 0", new="    m.owner !== nothing && return EBUSY             # if ( m->owner != 0 ) return EBUSY\n    return 0"),
    dict(id="A22-M9 recursiveMutexDelete: the held-lock answer is inverted (KILL r01)", file=TH, targets=TARGETS,
         old="    m.owner !== nothing && return EBUSY             # if ( m->owner != 0 ) return EBUSY\n    return islocked(m.lock) ? EBUSY : 0", new="    m.owner !== nothing && return EBUSY             # if ( m->owner != 0 ) return EBUSY\n    return islocked(m.lock) ? 0 : EBUSY"),
    # ---- recursiveMutexLock (r02) ----
    dict(id="A22-M10 recursiveMutexLock: the lock is not taken (KILL r02)", file=TH, targets=TARGETS,
         old="        lock(m.lock)                                # result = pthread_mutex_lock(&(m->lock))", new="        nothing"),
    dict(id="A22-M11 recursiveMutexLock: the owner is not recorded (KILL r02)", file=TH, targets=TARGETS,
         old="        m.owner = self\n        m.count = UInt32(1)\n    end\n    return result\nend\n\n# PORT: pl-thread.c recursiveMutexTryLock",
         new="        m.count = UInt32(1)\n    end\n    return result\nend\n\n# PORT: pl-thread.c recursiveMutexTryLock"),
    dict(id="A22-M12 recursiveMutexLock: the first count is 0 (KILL r02)", file=TH, targets=TARGETS,
         old="        m.owner = self\n        m.count = UInt32(1)\n    end\n    return result\nend\n\n# PORT: pl-thread.c recursiveMutexTryLock",
         new="        m.owner = self\n        m.count = UInt32(0)\n    end\n    return result\nend\n\n# PORT: pl-thread.c recursiveMutexTryLock"),
    dict(id="A22-M13 recursiveMutexLock: the owner's second lock does not count (KILL r02)", file=TH, targets=TARGETS,
         old="        m.count += UInt32(1)\n    else\n        lock(m.lock)", new="        nothing\n    else\n        lock(m.lock)"),
    dict(id="A22-M14 recursiveMutexLock: the owner's second lock counts 2 (KILL r02)", file=TH, targets=TARGETS,
         old="        m.count += UInt32(1)\n    else\n        lock(m.lock)", new="        m.count += UInt32(2)\n    else\n        lock(m.lock)"),
    dict(id="A22-M15 recursiveMutexLock: the owner test is never true (KILL r02)", file=TH, targets=TARGETS,
         old="    if m.owner === self                             # pthread_equal(self, m->owner)\n        m.count += UInt32(1)\n    else\n        lock(m.lock)",
         new="    if false                                        # pthread_equal(self, m->owner)\n        m.count += UInt32(1)\n    else\n        lock(m.lock)"),
    dict(id="A22-M16 recursiveMutexLock: answers 1 (KILL r02)", file=TH, targets=TARGETS,
         old="    result = 0\n    self = current_task()\n    if m.owner === self                             # pthread_equal(self, m->owner)\n        m.count += UInt32(1)\n    else\n        lock(m.lock)",
         new="    result = 1\n    self = current_task()\n    if m.owner === self                             # pthread_equal(self, m->owner)\n        m.count += UInt32(1)\n    else\n        lock(m.lock)"),
    # ---- recursiveMutexTryLock (r03) ----
    dict(id="A22-M17 recursiveMutexTryLock: a lock another task holds answers 0 (KILL r03)", file=TH, targets=TARGETS,
         old="result = trylock(m.lock) ? 0 : EBUSY", new="result = trylock(m.lock) ? 0 : 0"),
    dict(id="A22-M18 recursiveMutexTryLock: the trylock answer is inverted (KILL r03)", file=TH, targets=TARGETS,
         old="result = trylock(m.lock) ? 0 : EBUSY", new="result = trylock(m.lock) ? EBUSY : 0"),
    dict(id="A22-M19 recursiveMutexTryLock: a taken lock does not make the owner (KILL r03)", file=TH, targets=TARGETS,
         old="        if result == 0\n            m.owner = self", new="        if result != 0\n            m.owner = self"),
    dict(id="A22-M20 recursiveMutexTryLock: the owner is not recorded (KILL r03)", file=TH, targets=TARGETS,
         old="            m.owner = self\n            m.count = UInt32(1)\n        end\n    end\n    return result",
         new="            m.count = UInt32(1)\n        end\n    end\n    return result"),
    dict(id="A22-M21 recursiveMutexTryLock: the first count is 0 (KILL r03)", file=TH, targets=TARGETS,
         old="            m.owner = self\n            m.count = UInt32(1)\n        end\n    end\n    return result",
         new="            m.owner = self\n            m.count = UInt32(0)\n        end\n    end\n    return result"),
    dict(id="A22-M22 recursiveMutexTryLock: the owner's second lock sets the count to 1 (KILL r03)", file=TH, targets=TARGETS,
         old="        m.count += UInt32(1)\n    else\n        result = trylock", new="        m.count = UInt32(1)\n    else\n        result = trylock"),
    dict(id="A22-M23 recursiveMutexTryLock: the owner test is never true (KILL r03)", file=TH, targets=TARGETS,
         old="    if m.owner === self                             # pthread_equal(self, m->owner)\n        m.count += UInt32(1)\n    else\n        result = trylock",
         new="    if false                                        # pthread_equal(self, m->owner)\n        m.count += UInt32(1)\n    else\n        result = trylock"),
    # ---- recursiveMutexUnlock (r02, r04) ----
    dict(id="A22-M24 recursiveMutexUnlock: the count goes down by 2 (KILL r02)", file=TH, targets=TARGETS,
         old="m.count -= UInt32(1)                        # --m->count", new="m.count -= UInt32(2)                        # --m->count"),
    dict(id="A22-M25 recursiveMutexUnlock: the lock goes at count 1 (KILL r02)", file=TH, targets=TARGETS,
         old="if m.count < 1", new="if m.count < 2"),
    dict(id="A22-M26 recursiveMutexUnlock: the owner is kept after the last unlock (KILL r02)", file=TH, targets=TARGETS,
         old="            m.owner = nothing                       # m->owner = 0\n            unlock(m.lock)", new="            unlock(m.lock)"),
    dict(id="A22-M27 recursiveMutexUnlock: the lock is not released (KILL r02)", file=TH, targets=TARGETS,
         old="            unlock(m.lock)                          # result = pthread_mutex_unlock(&(m->lock))", new="            nothing"),
    dict(id="A22-M28 recursiveMutexUnlock: a mutex without an owner is reported (KILL r02)", file=TH, targets=TARGETS,
         old="    elseif m.owner !== nothing                      # !pthread_equal(m->owner, 0)", new="    elseif true                                     # !pthread_equal(m->owner, 0)"),
    dict(id="A22-M29 recursiveMutexUnlock: another owner's mutex answers 0 (KILL r04)", file=TH, targets=TARGETS,
         old="        result = -1\n    end\n    return result\nend\n\n# PORT: pl-thread.c link_mutexes", new="        result = 0\n    end\n    return result\nend\n\n# PORT: pl-thread.c link_mutexes"),
    dict(id="A22-M30 recursiveMutexUnlock: the owner test is never true (KILL r02)", file=TH, targets=TARGETS,
         old="    if m.owner === self                             # pthread_equal(self, m->owner)\n        m.count -= UInt32(1)",
         new="    if false                                        # pthread_equal(self, m->owner)\n        m.count -= UInt32(1)"),
    dict(id="A22-M31 recursiveMutexUnlock: the first text is changed (KILL r04)", file=TH, targets=TARGETS,
         old=",not done!!\\n\"", new=",not done!\\n\""),
    dict(id="A22-M32 recursiveMutexUnlock: owner and caller are swapped in the second text (KILL r04)", file=TH, targets=TARGETS,
         old="$(objectid(m.owner)) , unlocking is $(objectid(self))", new="$(objectid(self)) , unlocking is $(objectid(m.owner))"),
    dict(id="A22-M33 recursiveMutexUnlock: the second text loses its tab (KILL r04)", file=TH, targets=TARGETS,
         old="\"\\tlocking thread was", new="\"locking thread was"),
    dict(id="A22-M34 recursiveMutexUnlock: the first text is not reported (KILL r04)", file=TH, targets=TARGETS,
         old="        report(\"unlocking unowned mutex $(string(objectid(m), base = 16)),not done!!\\n\")\n", new=""),
    # ---- link_mutexes (r05) ----
    dict(id="A22-M35 link_mutexes: the old chain is kept (KILL r05)", file=TH, targets=TARGETS,
         old="    empty!(chain)                                   # GD->thread.mutexes = _PL_mutexes\n", new=""),
    dict(id="A22-M36 link_mutexes: the table is chained in reverse (KILL r05)", file=TH, targets=TARGETS,
         old="append!(chain, gd.mutexes)  ", new="append!(chain, reverse(gd.mutexes))  "),
    dict(id="A22-M37 link_mutexes: the head of the table is left out (KILL r05)", file=TH, targets=TARGETS,
         old="append!(chain, gd.mutexes)  ", new="append!(chain, gd.mutexes[2:end])  "),
    dict(id="A22-M38 link_mutexes: nothing is chained (KILL r05)", file=TH, targets=TARGETS,
         old="    append!(chain, gd.mutexes)                      # m->next = m+1 for every entry but the last\n", new=""),
    dict(id="A22-M39 link_mutexes: the table is prepended (EQUIVALENT)", file=TH, targets=TARGETS,
         old="append!(chain, gd.mutexes)  ", new="prepend!(chain, gd.mutexes)  ",
         equivalent="the chain was emptied by `empty!(chain)` on the line before, so `prepend!` and `append!` of the table give the same vector (pl-thread.jl, link_mutexes)"),
    dict(id="A22-M40 link_mutexes: the chain is the table itself (KILL r05)", file=TH, targets=TARGETS,
         old="    chain = gd.thread.mutexes\n    empty!(chain)", new="    chain = gd.mutexes\n    empty!(chain)"),
    # ---- msg_statistics (r06) ----
    dict(id="A22-M41 msg_statistics: unified and skipped are swapped (KILL r06)", file=TH, targets=TARGETS,
         old="unified: $unified, skipped: $skipped", new="unified: $skipped, skipped: $unified"),
    dict(id="A22-M42 msg_statistics: getmsg and unified are swapped (KILL r06)", file=TH, targets=TARGETS,
         old="get_message: $getmsg, unified: $unified", new="get_message: $unified, unified: $getmsg"),
    dict(id="A22-M43 msg_statistics: the text has no newline (KILL r06)", file=TH, targets=TARGETS,
         old="skipped: $skipped\\n\")", new="skipped: $skipped\")"),
    dict(id="A22-M44 msg_statistics: nothing is reported (KILL r06)", file=TH, targets=TARGETS,
         old="    _qlf_Sdprintf!(ld, \"get_message: $getmsg, unified: $unified, skipped: $skipped\\n\")\n", new=""),
    dict(id="A22-M45 msg_statistics: the label is changed (KILL r06)", file=TH, targets=TARGETS,
         old="\"get_message: $getmsg", new="\"get_msg: $getmsg"),
]

# ---- THREAD7 (audit D-0238 re-check): test files that run the mutated code and were not in the lists above. Each row below
# gets the files named in its group; TARGETS (the baseline) gets their union. Chosen by `git grep -lw <function>` over test/ and
# a read of the matching line (a testset title or a comment alone did not count); a widely shared function (setupProlog,
# compileClause, assert_term, the PL_thread_info constructor) is left to the files that test its mutated branch.
_T7_GROUPS = [
    (['test/core_lang/test_thr_a20_swipl.jl'], ['A22-M2', 'A22-M3', 'A22-M4', 'A22-M5', 'A22-M6', 'A22-M7', 'A22-M8', 'A22-M9', 'A22-M10', 'A22-M11', 'A22-M12', 'A22-M13', 'A22-M14', 'A22-M15', 'A22-M16', 'A22-M17', 'A22-M18', 'A22-M19', 'A22-M20', 'A22-M21', 'A22-M22', 'A22-M23', 'A22-M24', 'A22-M25', 'A22-M26', 'A22-M27', 'A22-M28', 'A22-M29', 'A22-M30', 'A22-M31', 'A22-M32', 'A22-M33', 'A22-M34']),
]
_T7_IDS = {i: g for g, ids in _T7_GROUPS for i in ids}
for _m in MUTANTS:
    _g = _T7_IDS.get(_m['id'].split()[0])
    if _g is not None:
        _t = list(_m.get('targets') or TARGETS)
        _m['targets'] = _t + [x for x in _g if x not in _t]
TARGETS = list(TARGETS) + [x for g, _ in _T7_GROUPS for x in g if x not in TARGETS]
TARGETS = list(dict.fromkeys(TARGETS))
