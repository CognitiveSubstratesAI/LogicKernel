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

## Piece 2 (tests; NOT done)
tl01-tl08 test/thread/test_thread_local.jl (series commits 9, 10, 14 files: evidence/THR-TL1/test_thread_local.jl.draft then the rename), 3c83d8429 docstring
(s02-r1 has its own docstring at pl-thread.jl:5580: take it), manifest rows (b14897c73: take s02-r1's rows, add only rows for functions that exist after
resolution; check `git log wip/s02-r1 -- test/static_analysis_manifest.jl`), cf620c7a2, tools/bench_tl1.jl (90309c2c4, written not run; it uses GLOBAL_LD
-> read it, it probably needs the D1 re-aim), docs/architecture.md section (37efd4196: merge with s02-r1's THREAD-LOCAL text at line 6882).
_TLO_VM_PENDING / _NTH_VM_PENDING: leave as is until a gate run shows the rows exact.
test/compile/test_vmi_property_swipl.jl (wip/place1, not an ancestor): when place1 lands, add `vmi_name(s_thread_local).` between i_cutchp and
s_incr_dynamic in the .pl and the line `s_thread_local -(false,[])` in the .out (257 -> 258 lines); VMI1.py:42 "224 rows" -> 225.

## Piece 3 (TL1.py; NOT done)
Series commit 168252399 (48 rows). D-1478 conditions: record the drop of 40301fa3f as a divergence row (no evidence/divergences dir exists in the repo:
write it in the commit message of the drop and here), the 23 voided rows: GD1 GD2 TS1 GT1 GT2 NS1 NS2 NS3 RG1 RG2 RD1 RD2 RD3 RD4 RD5 RD6 RD7 RD8 RD9
RD10 RD11 RD12 RD13. Series commits 6 (40301fa3f GET_LD / reload.generation to the local data) and its dependents are NOT picked: GLOBAL_LD, TLD_set_LD, GET_LD
are not on this branch and must not be added; later commits that read the moved field (the tests test_clause_ref_swipl.jl, test_reload_blocks_swipl.jl edits,
tools/mutants LB6A/OVFDICT1/PR1c/TX1 re-aims, bench_tl1.jl's GLOBAL_LD parts) are re-aimed to gd.reload_generation or dropped. Order: re-run
`python3 -I tools/mutate_ci.py plan tools/mutants/TL1.py` and the count of rows whose `old` occurs exactly once, both from one python extractor, show both
non-empty; the six rows that occur twice need more context (TL1-GD2, TS1, GT1, GT2 are in the voided set; SZ1 and TZ2 need one more line); five TARGETS files
are not on s02-r1 (test/thread/test_thread_create.jl, test/files/test_reload_swipl.jl, test/core_lang/test_queues_swipl.jl, test/core_lang/test_engines_swipl.jl; test_thread_local.jl
arrives with piece 2): re-aim by behaviour (D-0238), s02-r1 has test_message_queue_class_a_swipl.jl, test_queue_timeout_class_a_swipl.jl, test_th1b_locks.jl, test_thread_exit_swipl.jl.

## Daemon, pins, forbidden edits
- `PL_code_data.thread_local` (commit 2) is a struct change: the warm daemon restarts itself at the first run (announce it in the A-entry before that run).
  No `PL_local_data`/`PL_global_data` change is made (D1 = drop).
- Boot pin `_BI_KERNEL_MISSING_FOREIGN` untouched (stays 100): the three registrations already exist on s02-r1. ABSTRACT_FIELD_ALLOWED and ANY_ALLOWED untouched.
- Gate order when all pieces are in: fmt, check, per-file runs of every changed test file (test_cont_boot_swipl.jl, test_tabling_min_swipl.jl,
  test_thread_local_off_swipl.jl, test_nth_clause_swipl.jl, test_thread_local.jl) on three term types, tools/pkgtest_way.sh one at a time,
  test_type_discipline.jl, push mutants/TL1 then gate.

Number of functions written (b): 0 beyond the cherry-pick (S_THREAD_LOCAL label + supervisor + unallocModule hook).
