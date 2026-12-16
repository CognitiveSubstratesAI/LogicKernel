# THR-TL1 handoff (THR-TL1c, Opus, edit-only, 2026-12-03): TOP BLOCK, supersedes the blocks below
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
