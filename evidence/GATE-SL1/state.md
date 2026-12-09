# GATE-SL1 state (gate step on wip/stack-lanes1, third warm slot, Sonnet; first agent, forced hand-back at the 150k cap)

Base HEAD 17e4395c7. Everything below is UNCOMMITTED in the worktree ~/code/lk-lane-stackall1 unless the final report says otherwise
(the commit hook wants the whole tree staged; the Pkg.test-way part of `check` was not reached yet).
Third-slot daemon: started by `warm.sh check` (LOGICKERNEL_WARM_THIRD=1), still up at hand-back; a `warm.sh check` (log
~/backups/lk-reports/gsl1_check10.log, the 10th run) was running in the background when the cap hit: read its log first.

## Done (first-load defects of the never-compiled stack; each is a smallest fix)
1. LEFTROWS12 `pl_current_functor_va` (pl-funct.jl loads before PL_local_data/control_t): moved unchanged to the end of src/pl-pro.jl;
   `# UPSTREAM: ... src/pl-funct.c` added to pl-pro.jl's header.
2. claB2/leftrows10 `is_identifier_text`, `extend_alternatives` (signature names PL_chars_t, defined in os/pl-text.jl, loaded AFTER pl-fli.jl): moved
   unchanged to the end of src/os/pl-text.jl; `# UPSTREAM: ... src/pl-atom.c` added there.
3. `printMessage` (src/pl-error.jl): one-line `...::Bool where {T} =` bound `where` to the return type: long form.
4. `put_int64` (src/pl-gmp.jl): same trap: `put_int64(::Type{T}, l) where {T} = mk_gnd(T, l)::T`.
5. src/pl-trace.jl: the const table `PL_predicates_from_trace` named `pl_prolog_skip_level2_va` before its definition: table moved to the end of the file.
6. Docstring `$SWI_HOME_DIR`/`$SWIPL` (src/pl-init.jl) and `$get_dict_ex/3` (src/pl-dict.jl) interpolated: escaped `\$`.
7. test/core_lang/test_leftrows12.jl:313 `:true` -> `Symbol("true")` (check_bool_atoms).
8. TERM TYPES lines: test_file_leftrows11.jl: ALL -> REFERENCE (the ALL form's regex wants `src/<file>.jl`, `src/os/pl-file.jl` does not match; same as
   test_os_rows.jl / test_os_dir_cache.jl); test_srcfile_qlf_leftrows13.jl: the ALL line now names src/pl-srcfile.jl, src/pl-qlf.jl.
9. Blue formatting of every .jl changed vs wip/lane-stack-l78 (73 files; 41 rewritten, incl. the lanes' tests and the manifest): done through
   warm.sh send (warm.sh fmt only sees uncommitted files).
10. port_check violations (all fixed in the last run's inventory: exit 0): MARKER-MALFORMED (pl-prims.jl atomic_list_concat second marker -> comment;
    PLARCH marker -> comment, pl-version.h is not in the pin's tree), DIVERGES-ORPHAN in test_lb7 (-> "NOT PORTED:"), DEF-MISMATCH
    (`unicode_type_t as S_ASCII`, `growArithStack as _number_alloc!`, pl-init.jl `version` marker moved below `PLVERSION_TAG`), MARKER-ORPHAN
    pl-init.jl `warning` (stacked marker dropped: `vwarning as warning` stays), UPSTREAM headers added for foreign markers (pl-dict.jl pl-fli.c,
    pl-fli.jl os/pl-file.c, pl-global.jl os/pl-os.c, pl-proc.jl pl-index.c), docs/port_inventory.md and docs/architecture.md regenerated
    (`warm.sh inventory`) plus the 9 hand rows of docs/architecture.md "what is here" extended with the new upstream files.

## OPEN QUESTION (design) for the dispatcher
Q1. leftrows15's `sort_indexes!` (src/pl-index.jl) and its CALL inside `set_candidate_indexes!` (CHANGED live behaviour): `sort_indexes` is NOT in
    pl-index.c at the pin 18168e62 (its `set_candidate_indexes` :3465-3494 does not sort; the existing `sortIndexes!` is already ported); it IS in
    swipl-devel's current tree (:3486, called :3518) and in af9e2e7e (target, :4032/:4065). The lane cited line numbers of the newer tree "at the pin".
    I turned the PORT marker into a `# NOT AT THE PIN:` comment so port_check passes; behaviour unchanged from the lane. Options: (a) keep (target-version
    port, recommended while the target is af9e2e7e: swipl 10.1.20's answers in test_index_leftrows15.jl came from a tree that sorts?) and tell
    port_check by a marker form the checker accepts; (b) remove the call and the S1-S6 rows. The rows of test_index_leftrows15.jl and test_jit/test_index_swipl
    decide at the per-file runs.

## RESULT of check run 10 (read after the hand-back)
Green: source greps, term scopes (332 files), meta tests, Blue, port_check (475 files clean). RED: the manifest step, "DUPLICATE manifest entry"
(test/static_analysis_manifest.jl, rows added by different lanes for the same method): zigzag_encode(Int64), qlfPutInt64/Int32/Double(.., IOSTREAM),
PL_qlf_put_int64/int32/double, mp_cpsign(Int64,Int64), mpz_hdr_size(Int64) (leftrows13 vs leftrows4/earlier rows), write_stream_ref(IOSTREAM, stream_ref, Int64)
(leftrows11 vs earlier), dir_key(String,Int64) and _stat_id(String) (leftrows7, twice each). Fix: drop the duplicate row, keep one (check which lane's
AllocCheck boolean is right). Nothing after the manifest step has run yet (static step, Pkg.test-way list).

## NOT DONE (next agent, in this order)
1. Read ~/backups/lk-reports/gsl1_check10.log. Remaining `check` stages not yet seen green: port_check after my fixes (inventory itself said clean), format, then
   the Pkg.test-way run ("over budget, left to the branch-gate": the list is in the log; the per-file `tools/pkgtest_way.sh` is run one at a time later).
   Then COMMIT (one or several FIXED/MODIFIED/ENHANCED commits; the hook wants all changes staged: `git add -A` once, so group by message): suggested
   subjects: `FIXED: first-load defects of the stacked lanes (placement of pl_current_functor_va, is_identifier_text, extend_alternatives, trace table; where-bound returns; docstring interpolation)`,
   `MODIFIED: Blue formatting of the stacked lanes`, `ENHANCED: inventory and architecture rows of the stacked lanes`, `FIXED: port_check markers of the stacked lanes`. The tree is one
   change set, so a single commit with a 6-line body is acceptable if the hook refuses a split.
2. Per-file runs x3 (tools/warm.sh file <f>, LOGICKERNEL_WARM_THIRD=1, ONE at a time), in the order of the brief: test/core_text/test_os_string_utf8.jl,
   test/core_lang/test_leftrows16.jl, test/db/test_index_leftrows15.jl, test/foreign/test_put_dict_leftrows15.jl, test/core_lang/test_arith_leftrows6.jl,
   test_dict_resort_leftrows6.jl, test_gmp.jl, test_setup_signals.jl, test/core_text/test_code_class_swipl.jl, test_srcfile_qlf_leftrows13.jl, test_leftrows12.jl,
   then the rest of `git diff --name-only wip/lane-stack-l78 HEAD -- test` (test_file_leftrows11, test_os_dir_cache, test_walks_cells, test_atom_api_swipl, test_lb7_swipl,
   test_fli_cla_wb, test_g1c_wiring_swipl, test_meta_predicate_swipl, test_notrace_swipl, test_set_max_len, test_util_clause_no, test_util_predicate_name,
   test_index_delete_clause, test_atom_text_swipl, test_boot_image_swipl, test_exceptions_swipl, test_query), plus test_jit, test_index_swipl, test_gd_template.
   NONE of these has been run yet (the package only loaded for the first time in run 7).
3. Manifest AllocCheck booleans / pins that `check`'s static step names; test/test_type_discipline.jl; tools/pkgtest_way.sh per file; mutant lists (TARGETS exist, `old` strings once after fmt).
4. Known risk rows from the lane states (see evidence/STACK-LANES1/state.md passes 3-8).
Note for the next agent: the first full-package precompile after a src edit takes ~10 min, a Revise reload of a changed `const`/macro file restarts the
daemon work (~9 min for check's term-scope stage once): a `warm.sh check` runs past the 180 s foreground mark: run it in the foreground, it is backgrounded by
the harness and a notification follows; to wait use `timeout 175 tail --pid=<pid> -f /dev/null`.

## GATE-SL2 (second agent) stage 1: manifest duplicates
Cause: the 20 "DUPLICATE" lines were type-free rows written inside per-term-type blocks (`_index_entry_points(T)` x2 types, `_manifest_zip/filesex/lb7(T)` x3):
one copy per type. Fix: removed them from those blocks and listed each ONCE in the main `_DISPATCH_MANIFEST_TUPLE` (after `_limbs64`). No AllocCheck
boolean disagreed (only one textual row existed per method): zigzag_encode, qlfPut{Int64,Int32,Double}, PL_qlf_put_{int64,int32,double}, mp_cpsign,
mpz_hdr_size, write_stream_ref, Sseek_zip_entry, dir_key, _stat_id, getVarFromStream = false; cleanupForeign = true (kept).
Stage 1b (check run gsl2_check1: duplicates gone; manifest_defined found 3 REAL uncovered methods): `_c_strlen(b)` (the default-index forwarding method, lane added `i::Int=1`)
-> manifest row `(LK._c_strlen, Tuple{Vector{UInt8}}, true)`; local closures `hex` in `write_stream_ref`/`save_stream_ref` (src/os/pl-file.jl) -> one top-level
`_stream_ref_hex(n::Int)` (marked ORIGINAL) + manifest row (false).
Stage 1 RESULT: `warm.sh check` GREEN (gsl2_check2.log: PASS format, port_check, manifest, term scopes, meta files, inert guard, source greps, 1695 s). The Pkg.test-way
list stays "over budget (estimate 2220s > 120s)": per-file `tools/pkgtest_way.sh` later. Next: commit, then per-file runs.
Stage 2: committed 98196240b (check green). Per-file runs follow.

## GATE-SL2 stage 3: per-file runs (commit 98196240b is the check-green commit; later edits are uncommitted until stated)
- home tree: `home/` (gitignored) did not exist in this worktree: every file that builds a PL_global_data failed with "boot_global_data: .../home/boot/init.pl is missing".
  Built through the daemon (`warm.sh send` of a snippet that includes tools/build_home.jl, `build_home()`): environment, not a code defect.
- test_os_string_utf8.jl: test bug `0xe9 - 0x20ac` is UInt16 arithmetic (wraps to 0xe03d); the engine's -8131 is C's int difference: test now `Int(0xe9) - Int(0x20ac)`. 100/100.
- test_dict_resort_leftrows6.jl: green (81, 5m31s).
- test_gmp.jl:159 (3 term types): `copy(::BigInt)` returns THE SAME object in Julia (copy(x) === x), so `PL_get_mpz`'s "fresh integer" was shared, and
  `PL_unify_mpz`'s number shared the caller's integer (clearNumber is a no-op, so only aliasing, no corruption). Engine fix (src/pl-gmp.jl): `Base.GMP.MPZ.set` (a real copy) in PL_get_mpz,
  PL_get_mpq's integer branch and PL_unify_mpz.

## GATE-SL2 HAND-BACK (150k cap) — state at the end
Commit 98196240b = check-green commit (all stage-1 work). UNCOMMITTED after it (src/pl-gmp.jl, src/os/pl-os.jl, test/core_text/test_os_string_utf8.jl,
test/core_text/test_code_class_swipl.jl, test/core_lang/test_setup_signals.jl, this file; the commit hook wants all staged, `git add -A` first): a final `warm.sh check` is needed
again (src edited; _stat_id / PL_get_mpz keep their manifest rows). Per-file results (3 term types each, `warm.sh file`, third slot; logs ~/backups/lk-reports/gsl2_f_*.log):
- GREEN: test_os_string_utf8 (100), test_leftrows16 (252, after the _stat_id fix), test_index_leftrows15 (840: sort_indexes! kept, all S1-S6 rows pass: Q1 = keep, no `indexed`
  list changed), test_put_dict_leftrows15 (309), test_arith_leftrows6 (510), test_dict_resort_leftrows6 (81, 5m31), test_gmp (267, after the MPZ.set fix), test_os_dir_cache (564),
  test_code_class_swipl (453, after the Int() fix), test_file_leftrows11 (315).
- test_setup_signals.jl: after my line-23 baseline fix, 2 MORE failures remain (3 types, 1 each): line 62 `!is_signalled(ld) && !pendingGcSignal(ld, SIG_GC)` after
  `sh.handler = SIGH_INTERRUPT; pl_signal_handler!(gd, ld, SIG_GC)`, and line 70 `ld.gc.sig_pending == 0` (value 0x40 = bit 6 = SIG_TUNE_GC = SIG_PROLOG_OFFSET+6).
  Hypothesis (NOT verified): a collection raises SIG_TUNE_GC pending (grep SIG_TUNE_GC src/pl-gc.jl; upstream's garbageCollect raises it), so an at-once SIG_GC leaves TUNE_GC
  pending: engine right, the test must drain with handleSignals(ld) or expect it; check the c0+3 expectation too. Decide by reading pl-gc.jl, then fix.
- test_srcfile_qlf_leftrows13.jl: failures at :385 (`PL_qlf_get_atom` error text "(at index -1)" vs the test's "(at index 0)") and :394 (text "(at index 1)" expected): compare
  with upstream pl-qlf.c:4886 and the Julia index base, fix engine to upstream's number or the test's expectation. 3 types.
- test_leftrows12.jl: log gsl2_f_test_leftrows12.log has 48 KB of failures: NOT READ yet. test_walks_cells.jl: running when I stopped (runner task bkx8x02w8: then
  test_atom_api_swipl, test_lb7_swipl, test_fli_cla_wb, test_g1c_wiring_swipl follow; read gsl2_f_*.log for each).
- NOT RUN: test_meta_predicate_swipl, test_notrace_swipl, test_set_max_len, test_util_clause_no, test_util_predicate_name, test_index_delete_clause, test_atom_text_swipl,
  test_boot_image_swipl, test_exceptions_swipl, test_query, test_jit, test_index_swipl, test_gd_template, test_error_rows, test_fli_left8_wb, test_gvar_destroy, test_os_rows,
  test_ressymbol_rows, test_term_id_var_number_swipl, test_nth_clause_swipl, test_open_close_swipl, test_r2_status; test_type_discipline.jl; tools/pkgtest_way.sh per file; final check; mutants.
- Runner (regenerate if gone): per file `LOGICKERNEL_WARM_THIRD=1 tools/warm.sh file <f> > ~/backups/lk-reports/gsl2_f_<name>.log`, wrapped in
  `systemd-run --user --scope -p MemoryMax=6G -p MemorySwapMax=0 -p TasksMax=512 bash <script>` (the hook wants the scope even for a bash script).
- Hook notes: commit 98196240b needed `# allow-absence-claim: <reason>` (the absence hook matched the repo's own "NOT PORTED:" marker lines in the diff).
- Daemon: THIRD-slot daemon (pid 530968 at last look) is UP (started by warm.sh check), busy with runner bkx8x02w8 (test_walks_cells onward).
- test_leftrows16.jl:189 (3 types): `_stat_id` (src/os/pl-os.jl) let Julia's stat throw IOError ENAMETOOLONG (path with PATH_MAX-sized components); upstream's `statfunc(...) == 0` is a plain failure: engine fix, IOError -> nothing.
- test_setup_signals.jl:23 (3 types): test bug, the second loop pass (SIG_TUNE_GC) compared against c0 after SIG_GC's pass had collected once: baseline taken per pass. test_code_class_swipl.jl:162-164: PL_totitle takes Int (pl-read.c's int), the test passed UInt16 literals: Int(0x1c4) etc.

## GATE-SL3 (third agent) — per-file results on all three term types (`warm.sh file`, third slot; logs ~/backups/lk-reports/gsl2_f_*.log, gsl3_f_*.log, summary gsl3_summary.log)
Commit 244f0e1ba (TEST: readers of four files). Uncommitted/committed with this state file: test_leftrows12 (lookupFunctorDef word, blob-named functors), test_notrace_swipl (`_pp(Int(..))`),
test_fli_left8_wb (e reference above b), test_boot_image_swipl (pin 148). NONE of these four re-run yet after the edit.
GREEN (3 types, 0 failures, 0 SKIP; "Warning" lines in nth_clause/term_id/meta_predicate logs are swipl's own singleton/redefine warnings from the test .pl): test_jit (24129, 13m), test_gd_template (621),
test_query (395), test_exceptions_swipl (288), test_setup_signals (147, after fix), test_srcfile_qlf_leftrows13 (444, after fix), test_atom_api_swipl (1029, after fix), test_meta_predicate_swipl (222),
test_set_max_len (22), test_util_clause_no (81), test_util_predicate_name (66), test_index_delete_clause (120), test_atom_text_swipl (783), test_error_rows (210), test_gvar_destroy (78), test_os_rows (54),
test_ressymbol_rows (84), test_term_id_var_number_swipl (135), test_nth_clause_swipl (672, 14m), test_open_close_swipl (2208), test_r2_status (128), test_lb7_swipl (1353), test_walks_cells, test_fli_cla_wb (1032),
test_g1c_wiring_swipl (351), plus the SL2 greens.
FIXED, NOT RE-RUN: test_leftrows12 (3 causes fixed: PL_new_atom_nchars(ld,-1,codeunits) + `_atom_word!` for lookupFunctorDef; `:true`/`:false` are Bools: `_l12_opt(T,::Bool)`; utf8casecmp of equal strings is -1 in
C (pl-glob.c:749, the 0 arm is unreachable: engine right, test expects -1); pl_current_functor enumerates blob-named functors: helper tolerates). test_notrace_swipl: portPrompt takes Int, the port masks are UInt16 -> test converts.
test_fli_left8_wb: after freeing c, b IS the last reference (`p+1 == lTop`), so the test freed it for real: a new reference e above b first. test_boot_image_swipl: `PIN (_BI_KERNEL_MISSING_FOREIGN)` measured 148 on all
three types (was 183): guards only_k/missing_prolog passed, pin now 148 (lanes register 35 more foreign rows).
setup_signals cause (engine right): gc_stat_end! raises SIG_TUNE_GC by TIMING (`gc_percentage > 0.2`, pl-gc.c:611), only alt_interned failed by chance; test now says "quiet" = nothing pending but possibly TUNE_GC.
qlf_leftrows13 cause (engine right): Sopen_string has no seek and no position, Stell64 = -1 at the pin (pl-stream.c:2144-2170): text "(at index -1)"; a second row with a position stream gives 1.
atom_api cause: the no-such-prefix atom was itself created as an atom; swipl's global_atom drops an unreferenced atom, this kernel never unregisters one (DIVERGES in src/pl-fli.jl): the row passes a string prefix.
STILL FAILING (engine decision, Q1 of this file): test_index_swipl.jl:634,639,643,649,650 (3 types): determinism lines differ (ours det/nondet swapped on ~8 calls, e.g. line 1105 p14, 4170 p33, 4191 p34) and
`index count: ours 166, swipl 174`; answers identical. Suspect: sort_indexes! in set_candidate_indexes! (src/pl-index.jl:2678) is NOT in V10.1.20's pl-index.c (git show V10.1.20:src/pl-index.c has no sort_indexes;
setIndexes does not sort), yet the oracle swipl 10.1.20 answers `'$set_candidate_indexes'(c/3,10)` on 100 static facts c(I mod 2, I mod 3, I) with [3],[1,2],[2],[1] (sorted by speedup): so 10.1.20 orders them
somewhere else (candidate_indexes' own qsort of assessments, pl-index.c:3398, or the combination placement): the engine's candidate_indexes! probably returns another order and sort_indexes! was added to hide it.
NEXT: (1) comment out the call at pl-index.jl:2678, run test_index_swipl and test_index_leftrows15 (840 rows) on the free daemon; if test_index_swipl turns green and only leftrows15's order rows fail, fix candidate_indexes!'s ordering
against V10.1.20 :3304-3460 (print the oracle hint list for the lane's c/e/f/s predicates), drop sort_indexes! and its testset; (2) test_type_discipline.jl fails 2 testsets: `no Any` allowlist hit pl-init.jl:1043 (an `Any` the stack added: type it
or allowlist it), and `no unchecked memory access` counts differ from the allowlist (found has os/pl-os.jl unsafe_string 1 / unsafe_load 1, os/pl-locale.jl, pl-gmp.jl ccall 2 etc.: print found vs want, update the allowlist rows or remove the new accesses);
(3) re-run leftrows12, notrace_swipl, fli_left8_wb, boot_image, then tools/pkgtest_way.sh for every changed .jl test file (list: ~/backups/lk-reports/gsl3_changed_tests.txt, 33 files, one at a time), `warm.sh fmt`, `warm.sh check`, commit.
Runner: finished; THIRD-slot daemon (pid 530968) UP and IDLE at hand-back (no job of mine running; the other lanes' daemons not mine).

## GATE-SL6 (sixth agent) — first-slot daemon (pid 530968), logs ~/backups/lk-reports/gsl6_*
1. The four files fixed in 0abfb0209, re-run on all three term types (`warm.sh file`): GREEN, 0 failures, 0 SKIP: test_leftrows12 (564), test_notrace_swipl (279),
   test_fli_left8_wb (1407 pass, 9 broken = the file's own `@test_broken`, 3 per type), test_boot_image_swipl (228).
2. test/test_type_discipline.jl (found vs want, printed by a snippet over `unchecked_uses`): `Any` hit pl-init.jl:1043 = `emacs_module_init(::Any)`; unchecked access: ONLY new row is
   `os/pl-string.jl ccall` 3 (int_mbscoll: mbsrtowcs x2, wcscoll, a port of pl-string.c) — the brief's os/pl-os.jl and pl-gmp.jl rows are already allowlisted and equal (1/1/4 and 2).
   Fixes: `emacs_module_init(::Ptr{Cvoid})` (upstream's `struct emacs_runtime *ert`; test_lb7_swipl.jl now `Ptr{Cvoid}(5)` and `@test_throws MethodError` for an Int; manifest row
   `Tuple{Ptr{Cvoid}}`); allowlist row "os/pl-string.jl ccall" => 3 with the bounds argument. test_type_discipline: 45/45.
3. test_index_swipl.jl (determinism lines 634/639, index lines 643/649/650 on all three types). CONFIRMED against the TARGET source (`git show af9e2e7e:src/pl-index.c`):
   `sort_indexes` is at :4032 (stable insertion sort by decreasing speedup), called by `set_candidate_indexes` at :4065 before `setIndexes`; V10.1.20 has neither (its
   `get_existing_index(&org, ..)` advances a `from` pointer instead, so the oracle never sorts). The engine's `sort_indexes!` (src/pl-index.jl:2638) is the same loop (1-based).
   EXPERIMENT (one-off snippet over the warm daemon, `sort_indexes!` redefined as a no-op for the run and restored from the file text afterwards; no src edit): with it a no-op the
   WHOLE test passes against swipl 10.1.20 (32/32; 6373 lines; determinism of every call equal; 174 indexes, 173 bit-identical speedups); with it: 5 determinism lines differ, 9 indexes
   are realised differently and the oracle reports 8 more (174 against 166). So the difference IS the target's sort, nothing else: engine and candidate_indexes! order agree with the target.
   FIX (test only): `_XKNOWN_DET` (5 lines), `_XKNOWN_IDX_OURS` (9) and `_XKNOWN_IDX_SWIPL` (17: those nine with swipl's flags + the 8 extra) pinned EXACT with a comment citing swipl's value and
   the reason; `_xidx_residual` matches the equal indexes and the residual is compared to the pins; the "speedup bit-identical" count runs over the matched ones. CHECKLIST (known-difference rule):
   [ ] when PIN1 moves the oracle to a swipl-devel with `sort_indexes` (V11.x), DELETE `_XKNOWN_*`, `_xidx_residual` and compare plainly (test/db/test_index_swipl.jl, "KNOWN DIFFERENCE TO THE ORACLE").
4. SUSPECTED PORT GAPS found while confirming (NOT changed, src/ is out of scope for this step; both are index code of the TARGET commits 057cecfe / 7f2b203e that this engine does not carry):
   a. src/pl-index.jl:2610-2627 `get_existing_index(org, from, hints)` is V10.1.20's (advances `from`, skips only ISDEADCI); the target's (057cecfe, pl-index.c:4005-4018) takes no `from` and skips
      `UNUSABLECI(ci)` (= dead or `invalid`). With the sort the `from` advance can miss an existing index that the sort moved before the cursor (only when `clause_indexes` is non-empty
      at `set_candidate_indexes!`; NOT checked whether any test reaches it).
   b. src/pl-index.jl:2016 (`assess_remove_duplicates!`): the target (7f2b203e, pl-index.c:3176-3184) refuses an argument for `var_count/size > MAX_VAR_FRAC` only if ALSO `var_count*size > clause_count`
      (a catch-all clause in a small table stays indexable); the engine still has the V10.1.20 condition. The oracle is 10.1.20, so no differential here can show it (needs a target-version oracle or a hand-written row).
5. HAND-BACK of GATE-SL6 (forced at the 150k cap; NOTHING of this step is committed: the commit hook refuses a subset and src/ needs test evidence). UNCOMMITTED in the worktree: this file,
   src/pl-init.jl (`emacs_module_init(::Ptr{Cvoid})`), test/core_lang/test_lb7_swipl.jl, test/db/test_index_swipl.jl (pins; `warm.sh fmt` already ran), test/static_analysis_manifest.jl (row
   `Tuple{Ptr{Cvoid}}`), test/test_type_discipline.jl (allowlist row "os/pl-string.jl ccall" => 3; 45/45 before the manifest edit). NOT YET RUN after the edits:
   - `warm.sh file test/db/test_index_swipl.jl` (3 types): was running in the daemon when the cap hit, log ~/backups/lk-reports/gsl6_f_test_index_swipl.log (Test Summary + "indexed, only ours/swipl"
     lines: if a pin is off, copy the printed tuples into `_XKNOWN_IDX_*`). `warm.sh file test/core_lang/test_lb7_swipl.jl` (3 types, ~20 min). Then ONE `warm.sh check` (~30 min), `git add -A`,
     commit, then tools/pkgtest_way.sh for test_index_swipl.jl and test_lb7_swipl.jl.
   - tools/pkgtest_way.sh series started in a capped scope over 34 files, cheap first (gsl3_changed_tests.txt minus static_analysis_manifest.jl and test_index_swipl.jl): per-file logs
     ~/backups/lk-reports/gsl6_pk_<name>.log, one line per file in ~/backups/lk-reports/gsl6_pk_summary.log ("<name> exit N <s>s", then DONE). READ THAT FILE FIRST; the first run precompiles
     (~10 min). test_lb7_swipl is in this series on the OLD test text only if it runs before the edit is staged: re-run it by hand.

## GATE-SL8 (eighth agent) — finishing GATE-SL6
1. `warm.sh file test/core_lang/test_lb7_swipl.jl` (WARM_TIMEOUT_S=3600, daemon pid 530968): GREEN on all three term types, 451/451 each (1353 total, 5m24s), 0 SKIP/Warning
   lines; log ~/backups/lk-reports/gsl8_f_test_lb7_swipl.log. No pin needed fixing. test_index_swipl.jl was 108/108 (gsl6_f_test_index_swipl.log).
2. Next: one `warm.sh check` (only while no other check/pkgtest_way runs anywhere), commit, then the serialized pkgtest_way series (35 files: the gsl6 list with the three OOM@3G files
   re-run, plus test_index_swipl.jl and test_lb7_swipl.jl) with LOGICKERNEL_INERT_MEM_MAX=5G; summary ~/backups/lk-reports/gsl6_pk_summary.log.
3. `warm.sh check` PASS (423s; ~/backups/lk-reports/gsl8_check.log) after two formatter fixes: test_leftrows12.jl and test_setup_signals.jl (committed earlier) were not Blue-clean;
   JuliaFormatter is NOT idempotent on test_leftrows12.jl line ~443 (the first pass moved a `try` block, the second moved it again, the third is stable): run `format` twice on it.
   `warm.sh fmt` formats only files that differ from HEAD, so it missed both. Formatting-only changes to those two files.
4. COMMIT a77c29c3b (src/pl-init.jl, 5 test files, state). pkgtest_way series (serialized, LOGICKERNEL_INERT_MEM_MAX=5G, no OOM: first file peak 3271 MiB) over 35 files, summary
   ~/backups/lk-reports/gsl6_pk_summary.log (section "GATE-SL8 series start"): 34 PASS, 1 FAIL twice the same way: test/core_lang/test_fli_left8_wb.jl — the INERT-TESTSET guard
   (test/inert_testset_guard.jl via tools/pkgtest_way.jl): two leaf testsets pass 0 assertions (only `@test_skip`): "PL_open_resource (pl-fli.c:5383) NOT RUN: needs the `$rc` module"
   (test_fli_left8_wb.jl:423-427) and "PL_license (pl-fli.c:6118) NOT RUN" (:500-503). warm.sh file does not apply the guard, so the three-type runs were green. FIX (not done, the brief
   says stop): delete both testsets and keep the NOT RUN comments (the guard text: "make them assert, or DELETE them"), then rerun only that file in pkgtest_way.
