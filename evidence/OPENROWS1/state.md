# OPEN-ROWS-1 (audit D-1311 (3), (4)) — state, worktree ~/code/lk-open-rows-1, branch wip/open-rows-1 (base origin/main 6ef672048)

## Piece 1: put/1,2 (pl-file.c)
- Decision by LOGIC: put/1,2 are NOT on main. Upstream (pin 18168e62, src/os/pl-file.c:3505-3518, table lines 6401-6402):
  `PRED_IMPL("put", 2, put2, 0) { return put_code(A1, A2); }` and `PRED_IMPL("put", 1, put1, 0) { return put_code(0, A1); }`.
  Main has put_code/1,2 (src/os/pl-file.jl:2036-2065, `put_code`, `pl_put_code2_va`, `pl_put_code1_va`) and put_char/1,2 (alias,
  registered in PL_predicates_from_file) but NO "put" registration (git grep `"put"` / `PL_extension("put"` in src boot packages: zero;
  searched `put_char`, `put_code`, `put/1`, `put2`, `pl_put`: only put_code/put_char/put_byte exist).
- Coded: `pl_put2_va`, `pl_put1_va` (src/os/pl-file.jl after pl_put_code1_va), registered in PL_predicates_from_file
  (flags 0 | PL_FA_VARARGS, no PL_FA_ISO, as upstream), DIVERGES-header list in the table comment extended.
- Manifest rows: test/static_analysis_manifest.jl after pl_put_code1_va (flag false: they call put_code which touches streams).
- Test rows: test/core_lang/test_lb5_swipl.jl lb114-lb120 (7 rows) + pins; expected lines produced by swipl itself (LC_ALL=C.UTF-8,
  the file's own program + driver text, `swipl -q drv.pl`), all 7 pinned. UNRUN on the kernel.
- No type/thread/memory divergence (same body as put_code).
- Queued run: `tools/warm.sh file test/core_lang/test_lb5_swipl.jl` on all three term types; `tools/warm.sh check`; then
  `tools/pkgtest_way.sh test/core_lang/test_lb5_swipl.jl`.

## Piece 2: '$predefine_foreign'/1 (pl-comp.c:5268-5285)
- NOT on main before this piece (git grep "predefine" in src test boot packages: only unrelated comments; docs/r2_upstream.tsv:166 lists it).
- C path established: pl-comp.c:5277 `get_procedure(A1, &proc, 0, GP_NAMEARITY|GP_DEFINE)` then `set(proc->definition, P_FOREIGN)`; the only
  caller is library/qsave.pl:787 (`'$add_directive_wic'('$predefine_foreign'(M:Name/Arity))`, a saved state). The definition gets P_FOREIGN
  and NO function and the supervisor is untouched: pl-supervisor.c:235 undefSupervisor returns NULL when PROC_DEFINED is set
  (P_FOREIGN is in PROC_DEFINED, src/pl-incl.jl:269 as upstream), so createSupervisor falls to staticSupervisor, a predicate with no
  clauses: the call FAILS (no existence error). Julia: the same functions (pl-supervisor.jl:152 undefSupervisor, :301 createSupervisor);
  `'$get_predicate_attribute'(_, foreign, V)` reads the flag (pl-proc.jl:3149), `number_of_clauses` fails for P_FOREIGN (pl-proc.jl:3156).
- Measured on swipl 10.1.20 (the pin is 11.1.0-dev; same C): `'$predefine_foreign'(user:foo/1)` true; foreign(1); defined(1); no number_of_clauses;
  `foo(1)` FAILS; `(_)` instantiation_error(context system:'$predefine_foreign'/1); `pf/x` type_error(integer,x); `atom_length/2`
  permission_error(modify,static_procedure,atom_length/2); second call true; assertz on it permission_error (context assertz/1).
- Coded: `pl_predefine_foreign1_va` (src/pl-comp.jl after pl_compile_predicates1_va), registered in PL_predicates_from_comp after
  compile_predicates/1 (flags PL_FA_TRANSPARENT|VARARGS, upstream's). DIVERGES (declared in the header): the unqualified context module
  is `user` (as compile_predicates/1). No type/thread/memory divergence beyond that (a plain flag write, as upstream's `set`).
- UNVERIFIED on the kernel (never run): the rows' kernel answers; in particular `get_functor`'s answer for a bare atom (p08), the
  context term of the errors, and whether the static supervisor of an empty foreign-flagged definition fails as swipl's does (p01/p02).
- Manifest row after pl_compile_predicates1_va; test: ONE differential block in test/db/test_nth_clause_swipl.jl: rows p01-p08, p10
  (live swipl comparison, as the file's other rows) + error-kind counts bumped (instantiation 6->7, type 11->12, permission 14->16)
  + two assertions on swipl's own p01/p07 lines.
- Queued: `tools/warm.sh file test/db/test_nth_clause_swipl.jl` on all three term types; `tools/warm.sh check`;
  `tools/pkgtest_way.sh test/db/test_nth_clause_swipl.jl`; the boot-image/registration tests that count registered predicates
  (test/db/test_boot_image_swipl.jl, test_qlf) with the same.

## Piece 3: `# UPSTREAM: ... src/pl-util.c` header on src/pl-proc.jl — DONE (OPEN-ROWS-1b, edit-only, NOT RUN)
- Done: src/pl-proc.jl:3 header, :10 comment below the PIN1 ledger, ~:336 sentence fixed; docs/architecture.md:802 row (middle column + upstream column now names `src/pl-util.c`), :8394 sentence fixed. NOT run: `tools/warm.sh inventory` (docs/port_inventory.md is generated and now DRIFTS, so INVENTORY-DRIFT/COVERAGE-DRIFT stay until it is regenerated), `tools/warm.sh check`.
- Design note kept below.
- Which pl-util.c functions live in pl-proc.jl: `predicateName` (pl-util.c:137) as `_autoload_predicate_name` (pl-proc.jl:333-348, an
  `# ORIGINAL (AUTOLOAD1 A3)` comment) and `isUserSystemPredicate` (pl-util.c:295) inlined in it (the P_LOCKED + isCurrentProcedure(user) test).
  The other pl-util.c functions (procedureName, text/atom/string_summary, functorName, keyName, sourceFileName, generationName, clauseNo,
  notImplemented, setInteger) are NOT in pl-proc.jl (text_summary/atom_summary are in src/pl-modul.jl:1277; pl-cont.jl has its own predicateName).
- To do: (a) add `# UPSTREAM: swipl-devel src/pl-util.c @ 18168e629eab` as line 3 of src/pl-proc.jl (after pl-proc.h; FIRST line fixes the path, so after the two);
  list `predicateName` (as `_autoload_predicate_name`) and `isUserSystemPredicate` (inlined) in a comment line below the PIN1 ledger line (NOT between UPSTREAM lines);
  (b) fix the false sentence at pl-proc.jl:333-334 ("pl-util.c is not among this file's UPSTREAM headers");
  (c) tools/port_check.jl checks "What is here now" in docs/architecture.md (WHATS-HERE-UPSTREAM): the row for src/pl-proc.jl must name pl-util.c too (grep "pl-proc" docs/architecture.md; hand-kept table);
  (d) docs/port_inventory.md is GENERATED from the headers: do NOT hand-edit; queue `julia --project=. tools/port_check.jl --write-inventory` (or `tools/warm.sh inventory`) then `tools/warm.sh check`.
  No new file. A `# PORT: pl-util.c` marker is NOT added (the rule: `as` only for names Julia cannot spell; the function is `_autoload_predicate_name`).

## Commits (local, branch wip/open-rows-1, base origin/main 6ef672048)
- 87ee45426 ADDED: put/1,2   - ace34ebf9 ADDED: '$predefine_foreign'/1   (state file committed with piece 3 note after these)
## Run NOTHING was run (no Julia, no daemon). Queued: warm.sh file for test_lb5_swipl.jl and test_nth_clause_swipl.jl on all three term types, warm.sh check, pkgtest_way.sh on both files, test_type_discipline.jl, inventory.

## RUN (OPEN-ROWS-1-RUN, 2026-12-08) — commits 8f4ada19f (branch tip before the run) -> 5dd80e882 (run fixes) -> this note
- Daemon: first start 11:30Z (plain slot), lost when the formatter changed const PL_predicates_from_comp (restart refused: two other daemons);
  second start with LOGICKERNEL_WARM_THIRD=1 (ready pid 1848845), home/ built with tools/build_home.jl via warm.sh send.
- Formatter vs origin/main (snippet, as `warm.sh fmt` diffs against HEAD): src/pl-comp.jl (the `$predefine_foreign` PL_extension row wrapped) and
  test/db/test_nth_clause_swipl.jl reflowed; the other four changed .jl files were clean.
- warm.sh file, all three term types, rc 0: test_lb5_swipl.jl 438/438 (60 min), test_nth_clause_swipl.jl 672/672 (17 min), test_qlf_swipl.jl (2 min),
  test_type_discipline.jl 45/45 (11 min). Warnings in the logs are swipl's own stderr of the tests' temp programs (Redefined static procedure tlf/1, r/1 clauses not together), no SKIP.
- test_boot_image_swipl.jl FAILED first: `missing_foreign == _BI_KERNEL_MISSING_FOREIGN` 184 == 187 on all three types (put/1,2 and '$predefine_foreign'/1 are registered now,
  three fewer missing foreign rows): pin 187 -> 184 with a dated comment (not loosened); rerun 228/228.
- test_r2_status.jl FAILED first: floor line 578 (>= 144) and the architecture.md block (inventory drift). `warm.sh inventory` regenerated docs/port_inventory.md and docs/architecture.md;
  docs/r2_owners.tsv lost pred:put/1, pred:put/2 (S2a); r2_collect on the tree: 840 rows, 142 owned, 39 NO OWNER, floor 144 -> 142 with a dated comment; rerun 128/128.
  The same two owner lines are removed on wip/cla-file (identical lines, so they merge; the floor 142 is for ONE of the chains: a stack of both is 142 as well, not 140).
  The boot-image pin, by contrast, is derived per chain: CLAFILE's own put/1,2 change to it (if any) and this 187 -> 184 (three registrations) must be reconciled when both stack: put/1,2 count once.
- warm.sh check PASS (1664 s; Pkg.test-way run left "over budget" by the check, so run by hand): tools/pkgtest_way.sh (LOGICKERNEL_INERT_MEM_MAX=5G, one at a time) PASSED for
  test_r2_status (69 s), test_boot_image_swipl (650 s), test_nth_clause_swipl (985 s), test_lb5_swipl (787 s), peak <= 2.3 GB.
- NOT run: static analysis, mutants, bench (D-0220). Gate evidence: see the marker line below.
