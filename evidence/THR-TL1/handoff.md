# THR-TL1 handoff (THR-TL1a, Opus, edit-only; forced hand-back at the 150k cap, 2026-12-03)
Worktree ~/code/lk-thrtl1, branch wip/thr-tl1, base 770912ee. NOTHING COMMITTED: the cap hook blocked every git command
before the first commit. The edits below are UNSTAGED in the worktree; this file is untracked. Nothing run, nothing pushed.

## Uncommitted edits (piece A: the data layer + the ported functions, NOT wired into the call path)
- src/pl-incl.jl: `P_LOCALISED = FLAG64(12)`; `MAX_BLOCKS = 20`; `mutable struct local_definitions{D}` (blocks vector of
  MAX_BLOCKS, a ReentrantLock standing for the CAS; DIVERGES named); `definition{T}` gets a 16th field
  `impl_local::Union{Nothing, local_definitions{definition{T}}}`, the 11-arg outer constructor passes `nothing`.
  FIX BEFORE COMMIT: the local_definitions comment names "row: test_thread_local.jl tl8": write that row or reword.
- src/pl-global.jl: LD field `thread_local_definitions::Vector{Union{Nothing, definition{T}}}` appended last, constructor
  entry `Union{Nothing, definition{T}}[]`. Field-count script (measure15_fieldcount.py with R = this worktree's src):
  gd 88/88, ld 172/172 (equal).
- src/pl-wam.jl (after getProcDefinedDefinition): ports of pl-wam.c localDefinition, destroyLocalDefinition,
  getLocalProcDefinition, getProcDefinitionForThread (pl-wam.c:1663-1730).
- src/pl-thread.jl (before the FLIP table): ports of pl-thread.c registerLocalDefinition, unregisterLocalDefinition,
  new_ldef_vector(::Type{T}), destroyLocalDefinitions(gd, ld, def), free_ldef_vector, localiseDefinition(gd, ld, def),
  cleanupLocalDefinitions(ld), sizeof_local_definitions(ld), pl_thread_local_clause_count, pl_thread_local_predicate_size;
  both predicates added to `PL_predicates_from_thread_create` (the THR-FLIP table, unregistered);
  `cleanupLocalDefinitions(ld)` called in freePrologThread! after the exit hooks (upstream pl-thread.c:792), the
  freePrologThread DIVERGES comment no longer lists it.
- NOT APPLIED (blocked mid-edit): sizeof_thread (pl-thread.jl ~1360) should add `size += sizeof_local_definitions(eld)`
  after the trail line and its comment drop "the thread-local definitions (... src/pl-proc.jl `new_ldef_vector` note)" from
  the NOT counted list (upstream pl-thread.c:3170).

## Next agent, in order
1. Review the diff (`git -C ~/code/lk-thrtl1 diff`), apply the sizeof_thread edit, fix the tl8 comment, commit piece A
   (subject ends `(swipl-devel 18168e62)`), write ~/backups/lk-reports/thr_tl1a.md (not created by A: Write was blocked).
2. Piece B, wiring (one commit): S_THREAD_LOCAL opcode (pl-vmi.c:3499, between I_CUTCHP and S_INCR_DYNAMIC in
   `_CODE_TABLE`; then `python3 -I tools/renumber_vmi.py`, test/core_lang/test_cont_boot_swipl.jl tail 66 -> 67 and its
   count comment), the run-loop label + the dispatch tuple in pl-wam.jl, `PL_code_data.thread_local` block (struct change:
   initSupervisors, `_shared_supervisor`, the positional PL_code_data at pl-global.jl ~1168), getProcDefinedDefinition's
   O_PLMT branch, the S_VIRGIN branch (pl-vmi.c:3344-3348), setThreadLocalDefinition! -> the O_ENGINES body
   (pl-proc.c:3799-3828), destroyDefinition's call of destroyLocalDefinitions (pl-proc.c:237: the kernel has no
   destroyDefinition: find where a definition is dropped), the #else-model sites to retire: pl-proc.jl
   `_hasLocalClausesDefinition` (221), 1246, 1364, 1634-1666, pl-srcfile.jl 278/314/909, assert/retract through
   getLocalProcDefinition (pl-proc.c:4038 and the assert path). test/db/test_thread_local_off_swipl.jl tl13-tl19 then
   become exact rows (kernel == oracle), `_TLO_DIVERGES` empties; also test_nth_clause_swipl.jl `_NTH_OFF`.
3. DESIGN QUESTION (reload_generation move, audit D-0416 item 3): the sites with `ld` in scope move mechanically
   (pl-index.jl 671/697, pl-inline.jl 110, pl-srcfile.jl 272/805, pl-proc.jl 3132 and 3295). Five readers have ONLY `gd`:
   hasClausesDefinition (pl-proc.jl 205/212), num_visible_clauses gd form (3107/3115), getClauses (pl-supervisor.jl 135),
   setDefaultSupervisor (328/331), _hasLocalClausesDefinition (231, retired by piece B). hasClausesDefinition is called by
   isDefinedProcedure(gd, proc), which ~200 test files call. Options: (A) a GET_LD port: a task-local current local data
   set where a query/thread/engine is entered, read by the gd-only readers (all cold paths: S_VIRGIN, undefined-procedure
   check); (B) an `ld` argument through every gd-only reader and isDefinedProcedure (~200 test files edited);
   (C) keep `gd.reload_generation` until THR-FLIP. Recommendation: (A) for the five gd-only readers, (B) nowhere; the hot
   readers (pl-index, pl-inline) take `ld.reload_generation` directly. Then the bench harness (not run).
4. Rows test/thread/test_thread_local.jl (oracle ~/.local/bin/swipl 10.1.20), mutants tools/mutants/TL1.py, manifest rows
   for every new function, port_check SPLIT_PORTS if needed, end scans (diff --check, pubscan, test_mutate_ci.py,
   forward-type and one-line-where scans).
