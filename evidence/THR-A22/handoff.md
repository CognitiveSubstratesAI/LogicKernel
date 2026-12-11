# THR-A22: owner/count recursive mutex, link_mutexes, msg_statistics (edit-only, nothing run) - ALL PIECES WRITTEN; GATE LEFT

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched. No daemon was used: none to report.
Commits over 8e3135bb2 (THR-A20 handoff): d9f9ccf42 (UPSTREAM: code + manifest rows), a3fef35b3 (TEST: test file, THR-A22.py, cost rows), then this DOC commit.

## The census names (8) and what became of them
- recursiveMutexDelete/Lock/TryLock/Unlock: THR-A20 had coded the pl-mutex.h macro forms (RECURSIVE_MUTEXES, a Linux build) as methods on `recursiveMutex`
  with `PORT: pl-mutex.h` markers. The pl-thread.c bodies (lines 6801-6870 at the pin) are the `#ifndef RECURSIVE_MUTEXES` forms over owner + count:
  now coded as methods on a new struct `recursiveMutexOwned` (lock, owner::Union{Nothing,Task}, count::UInt32) with `PORT: pl-thread.c` markers; plus an
  unmarked `recursiveMutexInit(::recursiveMutexOwned)` (the `#else` branch). `recursiveMutexUnlock(m, report)`: `report` receives the two Sdprintf texts.
- write_thread_handle, release_thread_handle, save_thread, load_thread: SKIPPED, they need the `thread_handle` struct (wip/threads-j1, src/pl-global.jl).
- From the census CODE list instead: link_mutexes (coded; it is NOT Windows-only, pl-thread.c:341 is outside USE_CRITICAL_SECTIONS), msg_statistics
  (coded; O_QUEUE_STATS, counters as arguments, text collected by `_qlf_Sdprintf!`).
- Skipped with reasons: resizeThreadMax (the thread table's doubling array; this line grows `infos` by one: another lane's representation),
  activate_interactor / suspend_interactor / PL_destroy_engine (engine lane, wip/thr-q1: `has_tid`), attachConsole (calls Prolog `user:attach_console/0`;
  needs a booted database to test), deleteMutexes (USE_CRITICAL_SECTIONS only: Windows).
- Dedup: ONE git grep over 45 thread-related wip refs (wip/thr*, wip/lane-thr*, wip/threads*, wip/gcplan1, wip/measure-23, wip/atomgc) for
  `PORT: pl-thread.c <12 names>`: every name found is on this branch only (the other refs hold the names in comments, and thr-q1 holds the interactor logic inline). (Not all 1442 wip refs: the group is the thread lanes.)
- Correction to the THR-A20 comment (pl-thread.jl "LEFT FOR A LATER PIECE"): link_mutexes is not a Windows function.

## What exists
- src/pl-thread.jl section "THR-A22" (7 methods + struct), test/static_analysis_manifest.jl rows (inline, as THR-A20's; there is no `_manifest_thra22` function:
  A20 has none either).
- test/core_lang/test_thr_a22_swipl.jl, 6 testsets (TERM TYPES PER CHUNK: ALL): r01 Owned/Init/Delete, r02 Lock/Unlock of the owner (count, wrap),
  r03 TryLock, r04 Unlock of another task's mutex (report texts, -1, Delete), r05 link_mutexes, r06 msg_statistics. Another task is only used to
  lock a FREE mutex and end (`_owned_by_gone_task`); no row waits.
- tools/mutants/THR-A22.py: 45 rows, one `equivalent=` (M39 prepend! after empty!). `python3 -I ~/backups/lk-reports/mutchk.py` -> bad 0, union==TARGETS True.
- Cost rows 3.0 (GUESS) in test/pkgtest_costs.tsv and test/unit_costs.tsv.

## Gate order
1. `tools/warm.sh fmt`; mutchk for THR-A22.py again (fmt may rewrap the `recursiveMutexUnlock` signature or the `report(` call: re-fit).
2. `tools/warm.sh check` (includes the Pkg.test-way run, D-0222).
3. test_thr_a22_swipl.jl on all three term types; test_thr_a20_swipl.jl (shares `EBUSY`, `recursiveMutexInit`); test/test_type_discipline.jl.
4. `tools/pkgtest_way.sh test/core_lang/test_thr_a22_swipl.jl`, one at a time.
5. Push `mutants/THR-A22` at the WIP SHA, branch-gate, D-0164 term grep, then `gate/thr-a22` and `mutants/THR-A22` at the SAME SHA; measured seconds into the cost rows.

## Risk spots (untested)
(a) `recursiveMutexUnlock(m, report::F = _mark_record_nothing)::Int where {F}`: a default-argument method with a `where` clause; the manifest has both arities.
(b) r04: a lock held by an ended task: `trylock` from another task must answer false (Julia's ReentrantLock); `unlock` by a non-holder is never called there.
(c) r02 wrap row: `lock(m.lock)` by the test, owner set by hand; `unlock` at count 1.
(d) r05 assumes a new `PL_global_data{_P}()` has an EMPTY `gd.thread.mutexes` and `length(gd.mutexes) > L_GENERATION`; r06 assumes `ld.messages` accepts `(:error, atom)` and a fresh ld compares by `==` on `mk_sym`.
(e) Merge: pl-thread.jl is appended at the end of the A20 section only (no struct change in this piece, so no conflict at src/pl-incl.jl); wip/threads-j1 defining `recursiveMutex*` again would clash on the generic names only if it adds the same method signatures.
(f) `EBUSY` is A20's const (16), reused.
