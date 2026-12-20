# KILL5 handoff: THR-REST1 survivors (wip/kill4-s04e)

Battery row (VERDICTS/s04e9.tsv): 46 mutants, 34 killed, 11 survivors: TR1-S1, S2, M7, M9, M22, S3, M34, M35, M38, M40, M41. TR1-M42 is TIDY1's.
All new rows are appended to test/core_lang/test_thr_rest1_class_a_swipl.jl (the only file of T1). No src edit. The edit-only agent could not run Julia:
NOTHING BELOW IS RUN. First-run risk is stated per row.

| survivor | commit | row | asserts | first-run risk |
|---|---|---|---|---|
| TR1-M38, M40, M41 | 90ae681ee | r10 | thread_affinity(main,_,New) raises domain_error(cpu_affinity,[]) for [], domain_error(not_less_than_zero,-1) for [-1], existence_error(cpu,100000) for [100000]; an unknown thread (alias nonexist, number 99999) raises existence_error(thread,T). Formals queried from swipl 10.1.20 on 2026-12-20. No mask is set. | the rows need `sched_getaffinity(info.tid)` of main to succeed before New is read (main's `info.tid` is 0 unless set elsewhere: 0 means the calling thread). A syscall error would show as a different formal. |
| TR1-M34, M35 | 36487d05c | r11 | `LK.get_cpuset` called directly: [0] and [n-1] give BitSet([0]) and BitSet([n-1]) with no exception pending; [n] (n = `LK.CpuCount()`) returns nothing with existence_error(cpu,n) pending; [-1] returns nothing with domain_error(not_less_than_zero,-1). | reads the pending ball as `LK.child(lk_answer(ld, LK.PL_exception(ld, 0)), 2)` (formal = child 2 of `error(F,C)`), as rules_common does at its line 85. |
| TR1-M22 | 3c70e78ba | r12 | forThreadLocalDataUnsuspended visits a record that is RUNNING and not in its exit hooks (then also one in its exit hooks, in id order). The `old` text of TR1-M22 is in this function (pl-thread.jl:3343), not in $debug_thread_class, so no REST1 row reached it; THR-A15 r04 (test_thr_a15_swipl.jl) holds the same assertion and fails with the mutant in place, but THR-REST1's TARGETS do not list that file. The list's id text is fixed. | `LK.alloc_thread(gd)` on the `_RDB` database of rest1's `_gd_ld` (a15 uses a bare `PL_global_data`); `i2.thread_data` must be non-nothing. |
| TR1-S1 | 2ce6927e2 | r13 | plants `ld.statistics.user_cputime = -1.0`, asks thread_statistics(main, runtime, [R,D]): R integer, R >= 0 and the field is >= 0.0 afterwards; the same for system_time / system_cputime. A stale clock gives R < 0. | `ld.statistics` fields assignable from the test (src assigns them: `tld.statistics.user_cputime = ...`); `_thread_ld(ld, main_info) === ld` when main asks (the premise of r05's main rows). |
| TR1-S3 | 9c1371eae | r14 | a worker created with an empty option list (no alias) runs set_thread(self, alias(r14a)); main sees is_thread(r14a) and is_thread(number), sends by number, joins with `true`, then is_thread(r14a) fails. swipl 10.1.20 answers the same. Under the mutant the worker is still released by the by-number send, so no 120 s wait. | thread_create/3 with `[]`; `highest_allocated` names the new record (as `_spawn`). |
| TR1-M9 | 314cbbcb4 | r15 | `$thread_local_predicate_size/3` with the flag P_THREAD_LOCAL cleared by hand on a definition whose vector still holds a worker's instance (the state resetProcedure! leaves) FAILS; with the flag restored it answers an integer. In this port `def.local_` is its own member, so the flag test is redundant for every state but that one. | builds its own `_RDB`, `_rproc(db, head).definition`, `def.flags &= ~LK.P_THREAD_LOCAL` then restores it. The state is reachable by `abolish` of a thread-local predicate only through the global definition; the row sets it directly. |
| TR1-S2 | (none) | | EQUIVALENT, evidence/KILL5/equiv.md: programSpace(ld) is the constant 0. | |
| TR1-M7 | (none) | | EQUIVALENT, evidence/KILL5/equiv.md: the two branches call the same function; nothing below it takes L_THREAD. | |

Tag texts fixed in tools/mutants/THR-REST1.py (ids only, `old`/`new` untouched, each `old` counted once with `python3 -I`: 46 mutants, every `old` found once):
TR1-M22 (site named), TR1-S1, TR1-S3 (no longer expected survivors), TR1-M34/M35 (KILL r11), TR1-M38/M40/M41 (KILL r10), TR1-M9 (KILL r15), TR1-S2 and TR1-M7
(EQUIVALENT with the file). The header block "EXPECTED SURVIVORS" of that file still lists S1 and S3: the dispatcher may drop them. `equivalent=` is NOT
set on S2/M7 (instruction: no list edits beyond tag texts); the dispatcher decides whether the driver should carry it.
TARGETS note (D-0238): TR1-M22's mutated code is exercised by test_thr_a15_swipl.jl too; TR1-S1/S3/M34-M41 need only the REST1 file.

## Commands for the dispatcher (lane clone ~/code/lk-lane-kill4, HEAD after the last commit of this step)

    tools/warm.sh fmt
    tools/warm.sh check
    for impl in <the three term types of tools/warm.sh file's [impl] argument>; do tools/warm.sh file test/core_lang/test_thr_rest1_class_a_swipl.jl $impl; done
    tools/warm.sh file test/test_type_discipline.jl
    tools/pkgtest_way.sh test/core_lang/test_thr_rest1_class_a_swipl.jl      # ONE at a time, ~3 GB

The file's header says "TERM TYPES PER CHUNK: ALL". `warm.sh file PATH` with no impl runs every implementation (usage line 24-25 of tools/warm.sh).
Then push mutants/KILL5 at the same SHA as gate/kill5 and run the THR-REST1 battery again: expect the 9 rows above killed, S2 and M7 still surviving
(recorded equivalent). Not run by this agent: fmt, check, any test file.
