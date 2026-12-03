# THR-TL1 handoff (THR-TL1f, Sonnet, edit-only, 2026-12-03): TOP BLOCK, supersedes the blocks below
Forced hand-back at the context cap. Nothing run, nothing pushed. Report ~/backups/lk-reports/thr_tl1f.md (steps 1-5; this block is the step 6 state).
- COMMITS on wip/thr-tl1 (base b517c0a9): 3c83d842 (docstring of pl_thread_local_clause_count: answers 0 for a thread that never used it);
  16825239 (tools/mutants/TL1.py, 48 mutants, every old counted exactly once by a python3 -I script, targets exist, `python3 -I tools/test_mutate_ci.py` OK);
  37efd419 (docs/architecture.md THREAD-LOCAL section at the end of the file: call path and the ledger TL-BLOCKS, TL-GET-LD, TL-GEN-COPY, TL-UNALLOC,
  TL-TH1AA, TL-ALLOC); cf620c7a (the unused helpers _eline and _eraised removed from test/db/test_thread_local_off_swipl.jl; _epi KEPT: _eperm_static
  uses it; _eperm_static and _el are never called themselves: left for a clean-up); this handoff commit.
- STEP 1: test/thread/test_thread_local.jl read against test/term_under_test.jl and test_thread_create.jl: no change needed (lk_term_type, lk_sym, lk_gnd,
  lk_eq, lk_answer are in term_under_test.jl; mk_nil, mk_var, mk_expr are exported; the header and the helpers follow the create test's form).
- TL1.py: declared equivalents TL1-GD2 (GLOBAL_LD's type test: TLD_set_LD is the only writer and is typed) and TL1-LC2 (P_LOCALISED is read nowhere in src/
  or test/). setThreadLocalDefinition! stays in TH1AA.py (E1-E7). Left out with reasons in the list header: the @lock of localDefinition, setDefaultSupervisor of
  the copy (the run blocks forever), first_clause/last_clause of the copy, empty!(v) of cleanupLocalDefinitions, the `cc != 0` test of `$local_definitions/2` (no oracle row:
  probe swipl for a live thread with an empty copy, then add the row and the mutant). TARGETS = 6 thread/db files + 9 visibility/reload/load files + queues, engines, thread_exit.
- END CHECKS DONE: `git diff --check 770912ee..HEAD` clean; `python3 -I tools/test_mutate_ci.py` OK (25 tests); pubscan 770912ee..HEAD: private-id 0, one line in each of its two other classes, BOTH in the older commit 8dc55823 (the previous
  handoff's own list of banned words; text in history, line 35 below is reworded in this commit).
- END CHECKS NOT DONE (blocked by the cap, the next agent runs them): the field-count script (copy ~/backups/lk-reports/measure15_fieldcount.py, point R at
  ~/code/lk-thrtl1/src/ with sed; expect gd 87/87, ld 173/173); the scan for one-line `)::T where {...} =` methods and the forward-type-reference scan over every changed src file
  (`git diff --name-only 770912ee..HEAD -- src`); one more pubscan after this commit.
- RUN-LOOP CALLEE ALLOCCHECK (read, not run). test/static_analysis_body.jl `call_path` testset (line ~286): the labels in `path` (I_ENTER ... I_CALLATM; NOT S_VIRGIN, NOT S_THREAD_LOCAL)
  are checked; `span_callees` reads from the optimized `PL_next_solution_guarded` every callee the spans call without inlining, `_sa_span_violations` AllocChecks each and a callee is a
  violation unless `SPAN_CALLEE_EXEMPT` (test/static_analysis_manifest.jl ~7301) names it with a kind (:growth, :cold, :error, :builtin); an exempt entry no span calls fails the stale test.
  Findings by reading src/pl-wam.jl: (1) setDefaultSupervisor is called only at S_VIRGIN (line ~6769) and hasClausesDefinition, num_visible_clauses (gd form) and getClauses are not called from
  any label of the loop: none is a span callee, so none needs an entry; GLOBAL_LD is reached only through those readers and from PL_next_solution (outside the loop): no entry. (2) The labels
  `depart_alerted` (line 5114) and `I_LCALL` (line 5994) call `getProcDefinedDefinition`, whose thread-local branch (src/pl-wam.jl 2733) calls `getLocalProcDefinition` -> `localDefinition`
  -> `localiseDefinition` (new vectors, a new Definition: allocates). Sites carrying a `getProcDefinedDefinition` frame are already covered by the testset's `cold` frames; but a CALL
  the loop does not inline reaches the call-site pass: the entry is `(LK.localDefinition, :cold, "THR-TL1: a thread's first call of a thread-local predicate, once per (predicate, thread)
  (pl-wam.c localDefinition via getProcDefinedDefinition, called from I_LCALL and depart_alerted)")`. WHICH function is the callee depends on inlining (localDefinition when
  getLocalProcDefinition is inlined into getProcDefinedDefinition, else getLocalProcDefinition): the Julia gate reads the line `a span callee allocates: <method instance>` of the
  `call_path` run and adds EXACTLY that function (adding both fails the stale test). No entry is needed if the run prints no such line.
- RISKS by reading: (a) the guesses above are decided by the gate; (b) every PL_next_solution call does one IdDict read and two writes: tools/bench_tl1.jl decides; (c) the TL1 mutants
  aimed at test_thread_local.jl rows are "written to be caught": a survivor is a finding, not proof; (d) TL1-NS2 (no binding in PL_next_solution) is aimed at the kcall rows of
  test_clause_ref_swipl.jl 815-820 and Q6: confirm they read through a gd-only reader.
- STILL TO DO elsewhere (not this step): THR-FLIP, THR-WAIT1, THR-GC1, the Julia gate (fmt, check, per-file x3, type discipline, inventory regeneration), the bench run, the TL1 battery.

# THR-TL1 handoff (THR-TL1e, Sonnet, edit-only, 2026-12-03): superseded by the block above
Forced hand-back at the 150k cap (reading cost). Nothing run, nothing pushed. Report ~/backups/lk-reports/thr_tl1e.md.
- DONE and committed: b14897c7 step 1 (manifest rows for all 19 THR-TL1 functions that had none, plus `TLD_set_LD` with `Nothing`;
  hasClausesDefinition, isDefinedProcedure, isDefinedOrAutoloadProcedure noalloc true -> false: AllocCheck's classify.jl counts
  `jl_eqtable_get`, the IdDict read inside GLOBAL_LD, as a runtime call that may allocate); 90309c2c step 2 (tools/bench_tl1.jl, written
  not run: `julia --project=. tools/bench_tl1.jl [--runs=N] [--variant=old|new] [--ungated] [row-filter]`; rows rgen_read_*,
  hasClauses_*, pns_entry, tls_roundtrip(info); thresholds 1.10 group / 1.30 row; the OLD variants are written beside the new ones).
- THE CALL-PATH RISK (step 1): test/static_analysis_body.jl line ~286 AllocChecks the callees of the run loop's labels; any callee that
  reaches GLOBAL_LD (setDefaultSupervisor, hasClausesDefinition, num_visible_clauses gd form, getClauses) may now be flagged there:
  the Julia gate decides; if flagged, either exempt GLOBAL_LD as a callee in SPAN_CALLEE_EXEMPT with the reason (an IdDict lookup,
  no allocation) or pass the `ld` down (those callers run inside the loop, where `ld` is in scope).
- STEP 3 DRAFT (blocked at the cap: the Write to test/ was refused): the whole new test file is in
  evidence/THR-TL1/test_thread_local.jl.draft. FIRST ACTION of the next agent: copy it to test/thread/test_thread_local.jl
  (`git mv` is not possible: use Write with its content), then check: (a) `lk_answer`, `mk_nil`, `lk_eq` names against test/term_under_test.jl
  (test_thread_create.jl uses lk_answer, lk_eq, mk_var, `LK.fresh_var_keys!`; `mk_nil(_P)` is in the manifest rows `mk_nil, Tuple{Type{T}}`);
  (b) the `tl_ready` wait: the main queue is made by `tl_poll` (tl01 runs it first), as test_thread_create.jl tc01 does;
  (c) tl03's count of `main` is 1 because tl02 left tl_p(99) in main; (d) a header comment line over 92 columns is fine for `#` lines
  (the existing thread tests have them). Then delete the .draft. Oracle values (swipl 10.1.20, probes in the session scratchpad,
  quoted in the draft's header): t1 exited(r([1,11])) / exited(r([2,12])) / main []; t2 exited(r([])) / [99]; t4 counts 3, 0, 2(main),
  fail, fail; sizes pos / fail / pos; `$local_definitions` [main-2,tl_w-3]; after the join [main-1]; thread_self main. The two
  count predicates need a MODULE-QUALIFIED head (`user:tl_p(_)`): they are not transparent (probed: unqualified fails).
  Verified by reading: the main thread is tid 1 with no record (src/pl-thread.jl:1110, unify_thread_id answers `main` for `nothing`).
  Docstring slip in src/pl-thread.jl pl_thread_local_clause_count: it says "fails ... a thread that never used it" but upstream
  (pl-thread.c:8216-8243) and the code answer 0: reword the docstring to "answers 0 for a thread that never used it".
- STEPS LEFT, in order: 3 (copy the draft, commit); 4 tools/mutants/TL1.py (format of tools/mutants/THC2.py; each `old` exactly once;
  TARGETS: test_thread_local.jl, test_thread_local_off_swipl.jl, test_thread_create.jl, test_nth_clause_swipl.jl,
  test_reload_blocks_swipl.jl, test_clause_ref_swipl.jl + per-directory greps of tests that run the changed reload_generation sites
  (git grep, never recursive over src); `python3 -I tools/test_mutate_ci.py`); 5 docs: a THREAD-LOCAL section with its DIVERGES ledger
  in docs/architecture.md (generated blocks not hand-edited); remove `_eline`, `_eraised`, `_epi` from test/db/test_thread_local_off_swipl.jl
  (lines 60-64 there: check `_epi` is not used by the function at lines 62-63 first); 6 end checks (git diff --check; pubscan
  770912ee..HEAD; test_mutate_ci; field-count script with R at this worktree: gd 87/87, ld 173/173; one-line `)::T where {...} =` scan;
  forward-type-reference scan).
- RULES the next agent must keep (from the DISPATCH block): marker `# PORT: pl-x.c cname as julia_name`; `# UPSTREAM:` header names every
  C file; long-form methods; term-scope header `ALL — ... src/x.jl`; no Symbol('true') literals; commit subject category (UPSTREAM:/TEST:/ADDED:/
  DOC:... `UPSTREAM: <file> <functions> (swipl-devel <sha>)`); the wording rules of the brief apply to commits, docs and handoffs
  (write 'blocks forever', 'invalid memory', 'left out', 'no entry').
- STILL TO DO elsewhere (not this step): FLIP, WAIT1, GC1, the Julia gate, the bench run.

# THR-TL1 handoff (THR-TL1d, Opus, edit-only, 2026-12-03): superseded by the block above
Forced hand-back at the 150k cap. Piece C is EDITED but UNCOMMITTED in the worktree (base 2dd52ff7); nothing run, nothing pushed.
FIRST ACTION of the next agent: read `git diff` in pieces, apply the ONE pending edit below, scan for banned words, `git add -A` alone,
then commit: `UPSTREAM: pl-thread.h pl-builtin.h pl-global.h GET_LD as a task-local current local data, LD->reload.generation moved to the local data (swipl-devel 18168e62)`.
- PENDING EDIT (blocked by the cap): test/db/test_reload_blocks_swipl.jl Q6b, wrap the line
  `        @test ld.reload_generation == LK.GEN_RELOAD && all(cl -> cl.generation_erased == LK.GEN_RELOAD, _rb_list(def))`
  after `&&` (continuation indented 12 spaces): it is over the 92 margin.
- src (scripted edits, every match count asserted; scripts in the session scratchpad, lost): field `reload_generation` dropped from
  PL_global_data (pl-global.jl struct + pl-setup.jl ctor arg) and added to PL_local_data BEFORE `reload_nesting` (upstream `reload` struct order)
  with ctor arg GEN_INVALID; field-count script (R -> lk-thrtl1/src): gd 87/87, ld 173/173 (were 88/88, 172/172).
  src/pl-thread.jl: new section before "ENGINES: THE THREAD BLOB": `const PL_ldata` (task-local key), `GLOBAL_LD()` (reads
  `current_task().storage` without creating it: no allocation), `TLD_set_LD(ld)`, `GET_LD(gd)` (nothing unless the current ld is a
  PL_local_data{T} whose `GD === gd`), ORIGINAL `_ld_reload_generation(gd)` (GEN_INVALID with no current ld); header `# UPSTREAM: ... src/pl-builtin.h`.
  copy_local_data! gets a comment only: upstream copy_local_data (pl-thread.c:2263-2330 at 18168e62) does NOT copy reload.generation.
  pl-wam.jl PL_next_solution: `saved = GLOBAL_LD(); TLD_set_LD(ld); try <old loop, reindented 4> finally TLD_set_LD(saved) end`.
  Readers with ld: pl-index.jl firstClause!/nextClause! `ld.reload_generation::gen_t`; pl-inline.jl visibleClause(ld,..); pl-proc.jl
  num_visible_clauses ld form and the primary_index key; pl-srcfile.jl startReconsultFile/endReconsult write `ld.reload_generation`.
  gd-only readers via `_ld_reload_generation(gd)`: hasClausesDefinition (fast-path test + `rgen` for the walk), num_visible_clauses gd
  form (`rgen` hoisted before the `if`), getClauses (`rgen` hoisted before the walk), setDefaultSupervisor (2 sites).
  `_predicate_number_of_clauses`: `ld = GET_LD(gd); ld === nothing || (def = getLocalProcDefinition(gd, ld, def))` after the P_FOREIGN test.
  Comments: pl-global.jl 144/181/429/939, pl-index.jl 69/107/2622, pl-inline.jl 72/107, pl-proc.jl, pl-supervisor.jl, pl-thread.jl 123.
- mutant lists refit (each old now counts exactly 1; checked against HEAD: only these changed): LB6A.py A6d A6b A10 A10b A10c; PR1c.py F6,
  plus F7 F9 F17 (stale since e074ae2a's get_predicate_attribute routing: count 0 before this step); TX1.py H4 H5 (4 texts);
  OVFDICT1.py M1-M3 (PL_next_solution's handler reindented: OLD and news +4 spaces). Pre-existing count!=1 problems in ~25 OTHER lists
  (ARGINL, AV6, BLOB1, FRAMEWATCH, LB2c, MOD1, TH1E, THC1, V9g, ...) are NOT from this step (HEAD counts equal).
- tests: test/db/test_reload_blocks_swipl.jl: `_rb_end!`, r04 rows, r04b (hasfield rows now: ld HAS the field, gd has NOT), r07, Q1 read
  `ld.reload_generation`; Q6 binds `ld` with `TLD_set_LD` in try/finally (the gd-only readers read GET_LD; outside a query they see
  GEN_INVALID); NEW Q6b (no current ld, another ld of the same gd, an ld of another database, then the reload's own ld as control).
  test/db/test_clause_ref_swipl.jl 815-820 read/write `ld.reload_generation` (kcall goes through PL_next_solution, so GET_LD is bound).
- RISKS by reading: (1) hasClausesDefinition is noalloc=true in test/static_analysis_manifest.jl:1603: GLOBAL_LD's `get(::IdDict, ...)`
  is a ccall (jl_eqtable_get) that AllocCheck may flag; if so exempt GLOBAL_LD as a callee or mark the row false with the reason.
  (2) every PL_next_solution call now does one IdDict get + two sets: bench it. (3) Julia callers that start a reload and then call a
  gd-only reader outside any query now read GEN_INVALID (only test_reload_blocks Q6 did; fixed by the binding).
- STILL TO DO in piece C: manifest rows for GLOBAL_LD, TLD_set_LD, GET_LD, _ld_reload_generation (test/static_analysis_manifest.jl,
  near copy_local_data!'s row ~2871); the BENCH harness (write only); then pieces D and E as in the THR-TL1d brief.
- Report file ~/backups/lk-reports/thr_tl1d.md was created but could not be updated after the cap (the hook allows evidence/ only).

# THR-TL1 handoff (THR-TL1c, Opus, edit-only, 2026-12-03): superseded by the block above
Worktree ~/code/lk-thrtl1, branch wip/thr-tl1. Nothing run (no Julia), nothing pushed. Report: ~/backups/lk-reports/thr_tl1c.md.
- 29ae4ddb piece B (committed by the dispatcher). Field-count script at 29ae4ddb: gd 88/88, ld 172/172; PL_code_data 10 fields, both
  positional sites 10 args (pl-global.jl:1168, pl-supervisor.jl initSupervisors): no fix needed.
- e074ae2a piece 2: `$local_definitions/2`; get_predicate_attribute's five getProcDefinition keys + `indexed`; assert_term's second read;
  tbl_implementation; tl25-tl29 rows; `_TLO_DIVERGES`, `_TLO_KERNEL_DIFF`, `_NTH_OFF` empty; TH1AA.py holds 7 successor mutants
  (TH1AA-E1..E7; an empty list fails tools/test_mutate_ci.py `check_lists`: "no mutant").
- localiseDefinition's supervisor (risk named by THR-TL1b) CLOSED BY READING: the copy has P_THREAD_LOCAL cleared, so
  createSupervisor -> dynamicSupervisor gives `code_data.dynamic`; equalSupervisors(thread_local, dynamic) is false (shared blocks by
  identity) -> `def.codes = dynamic`, as upstream.
- Upstream getProcDefinition callers with NO kernel entry (nothing to route): pl-comp.c 7687 wouldBindToDefinition, 7743/7818/7829
  $xr_member, 8460 $vm_assert; pl-proc.c 2799/4368/4389 check_definition/check_procedure/list_generations, 4135-4146
  copy_predicate_clauses; pl-srcfile.c:1856 $clause_from_source; pl-transaction.c:811 pred_generations; pl-trace.c 1568/2348/2369;
  pl-wam.c:1422 callBreakHook; pl-modul.c:1440 sizeof_module (the kernel's own count walks no definition).
- LEFT: `_predicate_number_of_clauses(gd, def)` (boot_image.jl reader, gd only) to route through getLocalProcDefinition once piece C's
  GET_LD exists; pieces C (reload_generation move), D (test_thread_local.jl, TL1.py, manifest), E (end checks).
- THR-TL1c forced hand-back at the 150k cap during piece C's reading (no piece C edit made; worktree clean at 8c5ac0bf + this file).
  PIECE C NOTES (read, for the next agent; option A):
  * Sites (grep at 8c5ac0bf): gd-only readers pl-proc.jl 205/212 (hasClausesDefinition), 3090/3098/3115 (num_visible_clauses gd form),
    pl-supervisor.jl 137 (getClauses), 330/333 (setDefaultSupervisor); readers with ld: pl-inline.jl 110, pl-index.jl 671/697,
    pl-proc.jl 3284 (`primary_index` key: ld in scope), writers pl-srcfile.jl 272/805; field pl-global.jl:354, init pl-setup.jl:708;
    comments pl-global.jl 144/181/429/940/1248, pl-index.jl 68-69/107/2623, pl-inline.jl 72/107, pl-thread.jl 123.
    Tests reading it: test/db/test_reload_blocks_swipl.jl, test/db/test_clause_ref_swipl.jl; mutant lists LB6A.py, TX1.py, PR1c.py.
  * Where to bind GET_LD: every Prolog run goes through PL_next_solution (pl-wam.jl:3304; load_file! runs through query_answers;
    start_thread -> callProlog; an engine's resume is a PL_next_solution call in the caller's task, upstream's PL_set_engine), so
    set the task-local current local data there and restore it in a `finally` (save/restore = PL_set_engine back). Outside any
    query (Julia-API callers) GET_LD is `nothing`: the readers then use GEN_INVALID (no reload in progress), and
    `_predicate_number_of_clauses` keeps the master definition. PL_open_query already sets `ld.GD = gd` (pl-wam.jl:3040).
  * Upstream for the header: pl-incl.h GET_LD / GLOBAL_LD (TLD_get(PL_ldata)), pl-global.h `reload.generation` in PL_local_data,
    pl-thread.c copy_local_data (read these at the pin before writing the port markers).

# THR-TL1 handoff (THR-TL1b, Opus, edit-only; forced hand-back at the 150k cap, 2026-12-03)
Worktree ~/code/lk-thrtl1, branch wip/thr-tl1. Nothing run (no Julia), nothing pushed.

## Committed
- 00e80919 piece A (data layer + ported functions; sizeof_thread counts sizeof_local_definitions (pl-thread.c:3170);
  the tl8 reference reworded away). The THR-TL1a notes for piece A hold.

## UNCOMMITTED, UNSTAGED in the worktree: piece B (the cap hook blocked `git add` before the commit)
FIRST ACTION of the next agent: review `git diff` (to a file, read in pieces), `git add -A` alone, then commit:
`UPSTREAM: pl-vmi.c pl-wam.c pl-proc.c S_THREAD_LOCAL, the thread-local call path and setThreadLocalDefinition's O_ENGINES body (swipl-devel 18168e62)`.
Scan the diff for the banned words first (the absence hook blocks claims of that kind about Julia: write "left out").
- src/pl-vmi.jl: `S_THREAD_LOCAL` const + `_CODE_TABLE` row after I_CUTCHP (pl-vmi.c:3499); `python3 -I tools/renumber_vmi.py`
  ran: S_THREAD_LOCAL = 162, the rows after it +1; it rewrote tools/mutants/AR1.py, TAB1MIN.py, TB6.py (numbers); the TB6-V1
  prose "163" -> "164" by hand; `--check` 0 mismatches. Header comment names S_THREAD_LOCAL.
- test/core_lang/test_cont_boot_swipl.jl: tail 66 -> 67, comments.
- src/pl-incl.jl `PL_code_data.thread_local` (after incr_dynamic); src/pl-supervisor.jl initSupervisors row, _shared_supervisor,
  header comments; src/pl-global.jl positional PL_code_data 9 -> 10 `code[]`. (Field-count script NOT rerun.)
- src/pl-wam.jl: getProcDefinedDefinition's O_PLMT branch; S_VIRGIN's thread-local elseif (pl-vmi.c:3344-3348); the
  `@label S_THREAD_LOCAL` block (before S_INCR_DYNAMIC) and `:S_THREAD_LOCAL` in the dispatch tuple; the section comment.
- src/pl-proc.jl: setThreadLocalDefinition! = the O_ENGINES body (refusal with clauses, early returns, new_ldef_vector,
  P_DYNAMIC|P_TRANSACT|P_VOLATILE|P_THREAD_LOCAL, codes = code_data.thread_local, local->static refused "predicate is
  thread-local"); `_hasLocalClausesDefinition` deleted; redefineProcedure: `def = getLocalProcDefinition(gd, ld, def)` then
  hasClausesDefinition; assertProcedure!, pl_retract1_va, retractall, $foreign_predicate_source sites via getLocalProcDefinition.
  KEPT (upstream has them): removeClausesPredicate! P_THREAD_LOCAL return, abolishProcedure! thread_local branch,
  pl-srcfile.jl 278/314/909.
- src/pl-comp.jl: the four `# getProcDefinition(proc)` sites (compileClause, 4051, 4268, assert_term!) via getLocalProcDefinition.
- src/pl-modul.jl unallocModule: destroyLocalDefinitions for a thread-local def whose share count is <= 1 (upstream
  unallocProcedure -> destroyDefinition -> destroyLocalDefinitions, pl-proc.c:233-237); named in its comment.
- src/pl-thread.jl: "NOT WIRED YET" comment updated.
- tools/mutants/TH1AA.py: MUTANTS = [] (retired, successors go to TL1.py); LB2c.py LB2-85 refit to the new text;
  test/static_analysis_manifest.jl: the _hasLocalClausesDefinition row deleted.
- test/db/test_thread_local_off_swipl.jl: tl13-tl19 now exact rows (_TLO_KERNEL_DIFF keeps tl20 only), `_TLO_DIVERGES = ["tl20"]`,
  length 1, controls list grows, the white-box testset rewritten for the O_ENGINES body. Its header comment (lines 1-24) is
  still the `#else` story: REWRITE it.

## Left for piece B (next agent)
- test_nth_clause_swipl.jl `_NTH_OFF` (rows that differed by the `#else` body: t02 t03 t06 t09 t17 per TH1AA notes) -> exact.
- tl20: port `$local_definitions/2` (pl-proc.c:4230-4290, registered under O_ENGINES pl-proc.c:4426) -> `_TLO_DIVERGES` empty.
- get_predicate_attribute's getProcDefinition sites (pl-proc.c:3685-3720: number_of_clauses, last_modified_generation,
  number_of_rules, size, erased_clauses) in pl_get_predicate_attribute3_va / _predicate_number_of_clauses: not yet routed.
- other upstream getProcDefinition callers (pl-comp.c 1995/2010/2264/4972/5002/7596/7687/7743/7818/7829/8460, pl-index.c:3985,
  pl-modul.c:1440, pl-srcfile.c:1856, pl-tabling.c:7326, pl-trace.c, pl-transaction.c:811): check each kernel counterpart.
- field-count script; forward-type scan (pl-modul.jl calls destroyLocalDefinitions defined in pl-thread.jl: a call, not a
  signature, fine).
## Then pieces C (reload_generation move + GET_LD task-local + bench harness, decision OPTION A in the brief), D (rows
test/thread/test_thread_local.jl, mutants TL1.py incl. TH1AA successors, manifest rows), E (end checks) as in the THR-TL1b brief.
