# THR-TL1-EDIT handoff (piece 1 of 3, edit-only, Sonnet; hand-back at the 150k cap)

Worktree ~/code/lk-lane-thrtl1, branch wip/thr-tl1-s02, base wip/s02-r1 3a693834c. Nothing run (no Julia, no warm.sh), nothing pushed.
Helper for conflict hunks (not in the repo): a python script that keeps one side of every `<<<<<<<` block; use `git checkout --ours <file>`
where the whole file is s02-r1's.

## Commits on wip/thr-tl1-s02 (above 3a693834c)
1. 84595ff30 (series 00e80919f, piece A): ONLY evidence/THR-TL1/handoff.md. Every src hunk is dropped: s02-r1 already has the same code
   (P_LOCALISED, MAX_BLOCKS, local_definitions, definition.local_, thread_local_definitions, localDefinition, destroyLocalDefinition,
   getLocalProcDefinition, getProcDefinitionForThread, register/unregisterLocalDefinition, new/free_ldef_vector, destroyLocalDefinitions,
   localiseDefinition, cleanupLocalDefinitions, sizeof_local_definitions, $thread_local_clause_count/3, $thread_local_predicate_size/3).
2. ec65b955c (series 29ae4ddb8, piece B): the S_THREAD_LOCAL opcode. In: pl-vmi.jl (S_THREAD_LOCAL = code(162), table row, everything after +1),
   PL_code_data.thread_local (pl-incl.jl, and the 10-argument constructor in pl-global.jl), supervisor block + `_shared_supervisor`
   (pl-supervisor.jl), `:S_THREAD_LOCAL` in VMI_RUN and the `@label S_THREAD_LOCAL` (pl-wam.jl), setThreadLocalDefinition! sets
   `def.codes = def.code_data.thread_local` (pl-proc.jl; s02-r1's body kept otherwise), unallocModule drops the per-thread definitions
   (pl-modul.jl; adapted: `def.local_`, `destroyLocalDefinitions(gd, def)`), renumbered AR1.py/TAB1MIN.py/TB6.py, test_cont_boot tail 66 -> 67,
   TH1AA.py's ten old rows retired (their `old` text occurs 0 times on s02-r1), one assertion `nd.codes === nd.code_data.thread_local`
   in test_thread_local_off_swipl.jl's white-box testset.
   Out (s02-r1's side, D-1477 (2)): the series' duplicate localDefinition/destroyLocalDefinition/getLocalProcDefinition/getProcDefinitionForThread,
   the setThreadLocalDefinition! body, the getProcDefinition sites, LB2c.py LB2-85 (stays RETIRED as on s02-r1), `_TLO_KERNEL_DIFF`.
   Also fixed: test/core_lang/test_tabling_min_swipl.jl:585 asserted `S_INCR_DYNAMIC == I_CUTCHP + 1` (the series missed it; now
   S_THREAD_LOCAL == I_CUTCHP + 1 and S_INCR_DYNAMIC == S_THREAD_LOCAL + 1). This file is a CHANGED test file: per-file runs owed.
   `python3 -I tools/renumber_vmi.py --check` -> `renumber_vmi --check: 225 opcodes, 0 mismatches, 0 unresolved`.
3. (this handoff commit)

## Piece 1b (THR-TL1-EDIT2): DONE, commits above 8d29197fe (nothing run: no Julia, no warm.sh, no push)
- ba8109836 (series e074ae2aa, partial): src/pl-comp.jl, src/pl-proc.jl, test_nth_clause_swipl.jl, test_thread_local_off_swipl.jl taken whole from s02-r1
  (`_NTH_VM_PENDING`, `_TLO_VM_PENDING = ["tl23"]`, `_tlo_accept` untouched; both pending sets are the landing slots, do not empty them before a gate shows the rows exact).
  Taken: src/pl-tabling.jl tbl_implementation (both sites `getProcDefinition(gd, ld, proc)`, s02-r1's 4-argument form) and tools/mutants/TH1AA.py: seven rows E1-E7
  fitted to s02-r1's setThreadLocalDefinition! (def.local_, def.code_data.thread_local); each `old` counted exactly once in src/pl-proc.jl by a python text count
  (7 of 7), `python3 -I tools/test_mutate_ci.py`: 25 tests OK. The series' `:indexed` arm (unify_index_pattern) is NOT taken (s02-r1: NotPortedError R3).
- 922922119, 95f9b4d37 (series 8c5ac0bf2, 2dd52ff7e): the series' own handoff notes in evidence/THR-TL1/handoff.md; they describe the GET_LD plan, void since D-1478.
- 40301fa3f DROPPED (D-1478 (1)). Recorded in the message of ab7b30920 and in docs/architecture.md (TL-GET-LD): the 23 voided TL1.py rows GD1 GD2 TS1 GT1 GT2 NS1 NS2 NS3 RG1 RG2 RD1-RD13.
  DROPPED with it (D-1478 (1c); list for the A-entry): b14897c73 (every function row it adds already exists on s02-r1's manifest; its three noalloc flags existed only
  for GLOBAL_LD), 90309c2c4 (tools/bench_tl1.jl measures GLOBAL_LD/reload.generation only), tl08 of test_thread_local.jl (GET_LD), the LB6A/OVFDICT1/PR1c/TX1 re-aims and the
  test_clause_ref/test_reload_blocks edits of 40301fa3f (not picked, so nothing to re-aim: reload_generation is still gd.reload_generation).
- be367fc6e (series 3c83d8429, adapted): docstrings of pl_thread_local_clause_count3_va (answers 0 for a thread that never localised it; body at src/pl-thread.jl:5598)
  and pl_thread_local_predicate_size3_va (fails when the thread has no instance).
- ab7b30920 (series 37efd4196, adapted): docs/architecture.md section appended at the end (TL-UNALLOC, TL-TH1AA, TL-GET-LD = the divergence row for the drop).
  The older text at docs/architecture.md:6879-6888 (kernel MULTI_THREADED=OFF, `#else` body, `_NTH_OFF`) is STALE since s02-r1 itself (not touched here).
- cf620c7a2 NOT picked: `_eline` is used at test_thread_local_off_swipl.jl:310 on s02-r1; `_eraised` (:76) looks unused, harmless; leave.
- `python3 -I tools/renumber_vmi.py --check` after the last commit that touched pl-vmi.jl (commit 2) and again at the end: `renumber_vmi --check: 225 opcodes, 0 mismatches, 0 unresolved`.
- Not picked yet: 8dc55823f + b517c0a96 (piece 2: test/thread/test_thread_local.jl; tl01-tl07 are two-thread rows, tl08 is void; s02-r1's test_thread_local_off_swipl.jl
  rows tl25-tl31 already do two threads, so check overlap BEFORE adding the file; `git show b517c0a96:test/thread/test_thread_local.jl`), 168252399 (piece 3, TL1.py), cc7abc450 (series DOC handoff, nothing to carry).

## Piece 3 state: TL1.py row check (series 168252399, 48 rows, through one python extractor on the tree after ba8109836..ab7b30920)
- 48 rows; 23 void (stated refusal above); 25 apply. Of the 25, 4 have `old` occurring exactly once on this tree (ST1, ST2, SZ1, TZ2; check that they hit the intended function and not a same-text twin),
  21 occur 0 times and need re-fit to s02-r1's bodies: LD1 LD2 LD3 GL1 GL2 (src/pl-wam.jl: localDefinition, getLocalProcDefinition), LC1-LC5 CL1 CL2 TC1-TC4 TZ1 (src/pl-thread.jl:
  localiseDefinition, cleanupLocalDefinitions, thread_local_clause_count3_va / predicate_size3_va), LD21 LD22 LD23 NC1 (src/pl-proc.jl: pl_local_definitions2_va, the nth_clause site).
  The count of rows that will apply after the re-fit is 25 (non-empty); the extractor is `exec` of the file text, `m['old']` counted with str.count in `m['file']` (script: scratchpad, 15 lines).
- TARGETS (18) include files not on s02-r1: test/thread/test_thread_create.jl, test/files/test_reload_swipl.jl, test/core_lang/test_queues_swipl.jl, test/core_lang/test_engines_swipl.jl;
  re-aim by behaviour (D-0238): test_message_queue_class_a_swipl.jl, test_queue_timeout_class_a_swipl.jl, test_th1b_locks.jl, test_thread_exit_swipl.jl, test_thread_local_off_swipl.jl, test_nth_clause_swipl.jl, and test_thread_local.jl once piece 2 lands.
  Next agent: `git show 168252399:tools/mutants/TL1.py`, drop the 23 void rows, re-fit the 21 rows one by one (read each target function body, copy the exact text), each `old` exactly once by script, then
  `python3 -I tools/mutate_ci.py plan tools/mutants/TL1.py` and `python3 -I tools/test_mutate_ci.py`.

## Piece 2 (THR-TL1-EDIT3): DONE, commit 925e152ad (test/thread/test_thread_local.jl; nothing run)
Overlap, row by row (series tl01-tl08 vs s02-r1): tl01, tl02 KEPT (the off file's tl25-tl31 read through clause/2, predicate_property and
`$local_definitions` and never CALL the predicate from the thread); tl03 (count/size) covered by test_thr_rest1 r06; tl04/tl05 (`$local_definitions`,
exit frees the copy) covered by test_thr_t14 and tl28 of the off file; tl06 not a thread-local row; tl07 KEPT (a3 asserts only the 0); tl08 VOID (GET_LD, D-1478).
The file has tl01-tl05: tl01 two threads assert and CALL (swipl `r([1,11],[2,12],[])`), tl02 a new thread's call sees none (`r([],[99])`), tl03 an instance without
clauses fails (`r(yes,no,[5],[1])`), tl04 two live threads (`r([1],[2])`), tl05 kernel-only sizeof_local_definitions over one and two held copies. The four swipl
lines are from swipl 10.1.20 (run twice here, identical) and are checked live when swipl is on PATH. It is a standalone file (own program, `ld.GD = gd`,
`TLD_set_LD(ld)`, as `_tlo_load` of the off file); the series' draft used `pl_thread_create`/`pl_thread_join` FLI functions that s02-r1 does not have
(threads here are Prolog `thread_create/3`). No list edit: test files are found by glob, pkgtest_costs.tsv/unit_costs.tsv are never hand-edited, no new src
function, no manifest row. `_TLO_VM_PENDING = ["tl23"]` and `_NTH_VM_PENDING` untouched (the new rows do not use them; the gate decides).
OWED (never run): `tools/warm.sh file test/thread/test_thread_local.jl` on the three term types, then `tools/pkgtest_way.sh test/thread/test_thread_local.jl`.
Risks to read first if the file is red: (1) `_tlt_show` for the term-kind constants (VAR/SYM/GND are used as the off file's `_tlo_enc` does); (2) tl04 needs
`thread_send_message(Alias, go)` to a thread alias; (3) tl05 assumes the chain holds only the predicates the main thread localised in a FRESH kernel
(`ld.thread_local_definitions === nothing` first); (4) `# TERM TYPES PER CHUNK: ALL` names three src files (pl-wam, pl-thread, pl-proc).

## Piece 3 (THR-TL1-EDIT3): DONE, commit e26bfbfc8 (tools/mutants/TL1.py; python only)
One extractor (exec of the file text, `m["old"]` counted with str.count in `m["file"]`): series file 48 rows; void 23 (GD1 GD2 TS1 GT1 GT2 NS1 NS2 NS3 RG1 RG2 RD1-RD13,
the stated refusal, listed in the file header and in docs/architecture.md TL-GET-LD); applying 25; rows in the new file 25; rows whose `old` occurs exactly once 25
(zero 0, more than once 0); `python3 -I tools/mutate_ci.py plan tools/mutants/TL1.py` -> count=25, 22 targets, all of them present on this tree; `python3 -I tools/test_mutate_ci.py` -> 25 tests OK.
TARGETS re-aimed by behaviour: test_thread_create -> test_thr_t8_class_a_swipl.jl + the two thread/ queue files; test_queues -> test_message_queue_class_a_swipl.jl;
test_engines -> test_s02_eng_swipl.jl; test_reload_swipl -> none (only the void RD rows read it). Added TW: test_thr_t14, test_thr_rest1, test_thr_a3, test_pr1.
Changes of meaning: LC2 is no longer `equivalent` (test_thr_t14 reads P_LOCALISED); LC5 is "the copy starts with one more clause" (the master's count is always 0);
TC4/TC1/TC2 re-fitted to `info = get_thread(ld, A2, false)`; LD22 reads `gd.thread.infos[1]`. SZ1 and TZ2 occurred once on this tree (the twin text of the merged tree is not here).
The mutants are written, never run: each `new` compiles only if the gate runs them; the battery is CI's (push mutants/TL1 at the gate's SHA).
LEFT for the gate agent: fmt, check, per-file runs (test_thread_local.jl, test_cont_boot_swipl.jl, test_tabling_min_swipl.jl, test_thread_local_off_swipl.jl, test_nth_clause_swipl.jl) on three
term types, pkgtest_way one at a time, test_type_discipline.jl, mutants/TL1 + gate/ at the same SHA. wip/place1's VMI1 lines (above) still owed when place1 lands.

## Daemon, pins, forbidden edits
- `PL_code_data.thread_local` (commit 2) is a struct change: the warm daemon restarts itself at the first run (announce it in the A-entry before that run).
  No `PL_local_data`/`PL_global_data` change is made (D1 = drop).
- Boot pin `_BI_KERNEL_MISSING_FOREIGN` untouched (stays 100): the three registrations already exist on s02-r1. ABSTRACT_FIELD_ALLOWED and ANY_ALLOWED untouched.
- Gate order when all pieces are in: fmt, check, per-file runs of every changed test file (test_cont_boot_swipl.jl, test_tabling_min_swipl.jl,
  test_thread_local_off_swipl.jl, test_nth_clause_swipl.jl, test_thread_local.jl) on three term types, tools/pkgtest_way.sh one at a time,
  test_type_discipline.jl, push mutants/TL1 then gate.

Number of functions written (b): 0 beyond the cherry-pick (S_THREAD_LOCAL label + supervisor + unallocModule hook).
