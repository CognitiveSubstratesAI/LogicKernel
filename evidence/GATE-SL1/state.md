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
