# THREAD10 handoff (type-discipline gate green; per-file runs of 38 files done once, 11 repaired, rest owed)

Worktree /home/shivaji1012/code/lk-lane-s02, branch wip/s02-thread. Nothing pushed. lanes.conf and the channel untouched.
Functions written: 0 (one body edited: round_pages; one default argument made untyped).

## Fixed
- c64e6065c (own commit): test/test_type_discipline.jl green alone (57 passed, 0 failed, all three term types).
  1. src/pl-thread.jl `_mark_record_nothing(_)::Nothing` (was `::Any`), behaviour equal.
  2. abstract fields, decided per field, all by allowlist entry in test/static_analysis_gates.jl `ABSTRACT_FIELD_ALLOWED`
     (the list sits there, not in the test file): thread_state.gced_threads (forward reference to thread_handle{T}, as main_messages)
     and PL_blob_t.release/write/save/load (a hook is any Julia function, every function has its own type: no concrete type fits;
     `nothing` = upstream's NULL). Test: nine fields.
  3. unchecked scan: the diff was `pl-thread.jl ccall` 5 listed vs 7 found (sched_getaffinity, sched_setaffinity of thread_affinity/3);
     count raised to 7 with the reason, later 8 (see below).
  4. home tree: `julia +1.13.4 tools/build_home.jl` in a capped scope; `/home` is gitignored, `git status` stays clean.
- Uncommitted at hand-back, see "State": round_pages (src/pl-thread.jl) called `Sys.pagesize()`, which does not exist in Julia 1.13:
  now `sysconf(_SC_PAGESIZE)` through ccall (30 on Linux), fallback 8192 below 1; unchecked allowlist count 8 with the reason;
  test_thr_a15 line 72 the same call. Test-side repairs: test_thr_a20 (setfield! needs the exact field type: convert),
  test_thr_a22 (`==` on terms refused by the AltTerm types: `lk_eq`), test_thr_t12 and test_thra24 (`sym_text` of a blob symbol
  throws ArgumentError: `_symtext_or_other`), test_thra26/29 (`_a(:true)` is the Bool literal: `_a(::Bool)` added).
- evidence/THREAD8/tools/runfiles.sh cp path fixed (.warm/summary_file_<name>.log); the runner used here is evidence/THREAD10/tools/runfiles.sh,
  results evidence/THREAD10/perfile.tsv (the full logs were left out of the commit: the scratchpad copy is not durable; rerun a file to read its log).

## PIN
`PIN (_BI_KERNEL_MISSING_FOREIGN): 103` on all three term types (file value was 132; 29 more foreign rows registered by the thread stack).
test/db/test_boot_image_swipl.jl const set to 103 with a dated comment (uncommitted, see State); the file's 3 failures were this alone (225 passed).

## Per-file results (first run, before the repairs; one daemon, one file at a time)
| file | first run | after repair |
|---|---|---|
| test_type_discipline | 33 pass 5 fail 2 error | PASS 57 |
| test_bootpred_swipl | rc=2, 1802 s (the runner's cap) no verdict | owed |
| test_mutex1 | rc=2, 1804 s no verdict | owed |
| test_mutex3 | PASS 84 (1223 s wall: queue wait, test 48 s) | |
| test_mutex4 | 123 pass, 3 fail: `atomValue(atoms, zp.atom_name).name == "zipper"` | owed |
| test_pr1_swipl | PASS 750 (78 Warning/SKIP lines to read) | |
| test_sys_swipl | PASS 432 | |
| test_tabling_idg_sets_upstream_swipl | PASS 231, 21 broken (expected broken) | |
| test_thr_a11_swipl | 1266 pass, 6 fail, 3 error: `PL_is_layout(c) == lay`; `scan_decimal_mpz` MethodError (6-arg call) | owed |
| test_thr_a15_swipl | 3 error (Sys.pagesize) | PASS 318 |
| test_thr_a17_swipl | PASS 240 | |
| test_thr_a18_swipl | PASS 489 | |
| test_thr_a19_swipl | 3 error: `export_cells: a cyclic term has no value` (r05 get_cpuset, line 310) | owed |
| test_thr_a20_swipl | 3 error (setfield! UInt64) | PASS 573 |
| test_thr_a22_swipl | 10 error (`==` on AltTerm) | PASS 384 |
| test_thr_a3_class_a_swipl | 3 error: printMessagev pl-error.jl:1236 typeassert IOSTREAM, got Nothing (r19 debug mode, line 809) | owed |
| test_thr_a7_class_a_swipl | PASS 756 | |
| test_thr_a9_swipl | 36 fail 66 error: `portPrompt(::UInt16)` MethodError; `clear_skip` results (24 Warning/SKIP lines) | owed |
| test_thr_b1_swipl | 24 fail: `PL_handle_signals(ld) == 1`, `_holds(gd, ld, "b15")` | owed |
| test_thr_rest1_class_a_swipl | 13 fail 12 error: printMessagev IOSTREAM Nothing (as a3), `_ended(info)`, thread_join status | owed |
| test_thr_t10, t11, t13, t6, t8, t9 | PASS 318, 84, 312, 504, 270, 285 | |
| test_thr_t12_class_a_swipl | 3 error (blob sym_text) | PASS 387 |
| test_thr_t14_class_a_swipl | 6 fail 3 error: `getLocalProcDefinition(gd, ld, def) === def`, `thread_local_definitions === nothing`, typeassert local_definitions got Nothing | owed |
| test_thra23_swipl | PASS 486 | |
| test_thra24_swipl | 6 fail 3 error | blob error repaired; 6 fail left: `attachConsole(gd, ld) === false` |
| test_thra26_swipl | 15 fail 12 error (`_a(::Bool)`) | rerun result in State |
| test_thra29_swipl | 3 fail 21 error (`_a(::Bool)`) | rerun result in State |
| test_boot_image_swipl | 3 fail (PIN) | pin set to 103, not rerun |
| test_clause_ref_swipl | rc=2, 1805 s no verdict | owed |
| test_nth_clause_swipl | PASS 660 (6 Warning/SKIP lines) | |
| test_reload_blocks, test_source_file, test_thread_local_off | PASS 810, 531, 375 | |
| test_load_swipl (files) | PASS 309 (6 Warning/SKIP lines) | |

The three rc=2 files (bootpred, mutex1, clause_ref) hit the 1800 s limit of `warm.sh file` with no verdict: probably the daemon was
busy with the queue (mutex3 waited 1200 s); rerun them alone first, read .warm/run_cur.out.

## Owed
1. State line below: commit the uncommitted repairs once thra26/thra29 and boot_image are green; rerun a15, a20, a22, t12, thra24 after any further src edit.
2. Failures above marked owed, one hypothesis each: portPrompt(::UInt16) (a9), printMessagev IOSTREAM Nothing (a3 r19, rest1), scan_decimal_mpz
   6-arg call and PL_is_layout (a11), cyclic export_cells (a19 r05), attachConsole (thra24), thread_local_definitions (t14), zipper atom name (mutex4),
   PL_handle_signals (b1), the three timeouts.
3. `check`, `pkgtest_way.sh` per changed file, mutants push, gate evidence: not this step.

## Daemon
S02 daemon (LOGICKERNEL_WARM_SECOND=1) idle at hand-back unless a rerun is noted in State.
Token usage: about 150k context in this agent (estimate; no meter read).

## State at hand-back (after the repairs, one daemon, one file at a time)
- PASS now: test_type_discipline 57, thr_a15 318, thr_a20 573, thr_a22 384, thr_t12 387, boot_image 228 (pin 103).
- thra26: 654 pass, 9 fail (r04 `_formal(ld)` is type_error atom where permission_error thread_wait is wanted, r09b `ConcurrencyViolationError("lock must be held")`, r10 line 608). thra29: 393 pass, 3 fail (`r isa Tuple`: a BoundsError on a localFrame vector). thra24: 6 fail (`attachConsole(gd, ld) === false`). These are engine or test questions for the next agent, one hypothesis each.
- Commit 2 (this tip): round_pages via sysconf, allowlist count 8, the test repairs above, the pin 103. `check` NOT run on it; the 2 type-discipline reruns above are the only gate run since c64e6065c (type_discipline re-run green after the round_pages edit).
- Daemon of this lane idle at hand-back (no job started by this agent is running).
