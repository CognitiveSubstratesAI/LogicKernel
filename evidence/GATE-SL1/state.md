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

## GATE-SL8b (ninth agent; edit-only + git reads, NO Julia, nothing pushed) — what the mutants push needs
Tip read: 03019b106. origin/main = a442a9c61 (stack-c1 landed), 183 commits ahead. Checks below are python3 -I reads of the lists and `tools/mutate_ci.py plan` (prints only).
(a) BRANCH AND TARGETS
- Convention (.github/workflows/mutation.yml header): a push of the SHA to `mutants/<STEP>` runs tools/mutants/<STEP>.py with that file's own `TARGETS`; ONE list per push.
  `mutants/SL1` already exists on origin (G1-FIX-8, tools/mutants/SL1.py): do NOT reuse it. Recommended name: `mutants/STACK-LANES1` (list tools/mutants/STACK-LANES1.py),
  pushed with `gate/stack-lanes1` at the same SHA.
- The stack carries 18 new lists (+ LandA2.py edited), 768 mutants (18 declared equivalent): CLAB2 59, CLAPROC2 9, CLAPROC2U 18, LEFTROWS2 56, LEFTROWS3 32, LEFTROWS4 47,
  LEFTROWS5 20, LEFTROWS6 34, LEFTROWS7 53, LEFTROWS7D 65, LEFTROWS8 72, LEFTROWS9 19, LEFTROWS10 78, LEFTROWS11 35, LEFTROWS12 43, LEFTROWS13 61, LEFTROWS15 47, LEFTROWS16 20.
  Eighteen separate pushes would break the "at most 6 batteries" rule and 768 jobs in one battery is the dispatcher's call: options (1) ONE combined list STACK-LANES1.py
  (runpy each list, concatenate MUTANTS, TARGETS = union), (2) 3-4 grouped lists (e.g. os/init/atom, arith/gmp/dict/index, srcfile/qlf/file, modul/proc/misc). Recommend (2) if the
  runner budget is tight, else (1).
- TARGETS if one combined list: the UNION of every list's TARGETS and every mutant's own `targets` = 80 files, ALL exist at the tip (checked). The list (sorted):
  test/core_lang/: test_arith_curfn_swipl test_arith_leftrows6 test_arith_preds_swipl test_arith_round_swipl test_arith_roundopt_swipl test_arith_swipl test_arith_vmi_swipl
  test_atom_api_swipl test_atom_table test_atom_words test_autoload_trap test_bisim_swipl test_blob test_bootpred_swipl test_context_module_swipl test_declare_destroy_swipl
  test_default_term test_det_swipl test_dict_preds_swipl test_dict_resort_leftrows6 test_dict_set_swipl test_error_rows test_file_leftrows11 test_firstboot_swipl test_fli_cla_wb
  test_fli_left8_wb test_g1c_wiring_swipl test_gc_stats_swipl test_gmp test_gvar_destroy test_gvar_swipl test_index_delete_clause test_lb7_swipl test_leftrows12 test_leftrows16
  test_meta_predicate_swipl test_module_enum_swipl test_module_path test_module_swipl test_os_dir_cache test_os_rows test_pr1_swipl test_prolog_flag_swipl test_q10_swipl
  test_read_dict_swipl test_ressymbol_rows test_set_max_len test_setup_signals test_srcfile_qlf_leftrows13 test_stack_overflow_swipl test_sys_swipl test_term test_top1_pro
  test_top1b_swipl test_trie_swipl test_util_clause_no test_util_predicate_name test_walks_cells test_wrap_swipl (.jl each);
  test/core_text/: test_atom_text_swipl test_code_class_swipl test_os_string_utf8 test_read_term_swipl;
  test/db/: test_boot_image_readers test_boot_messages_swipl test_clause_ref_swipl test_gd_template test_index_leftrows15 test_index_swipl test_jit test_reload_blocks_swipl test_source_file_swipl;
  test/files/: test_expand_user_swipl test_lb2b_swipl test_load_swipl test_qlf_swipl;
  test/foreign/: test_exceptions_swipl test_put_dict_leftrows15 test_query;  test/test_type_discipline.jl.
  (the baseline job runs all of them on the unmutated tree: test_jit takes ~13 min per term type, test_nth_clause-class files are not in the set.) The union is regenerated by the
  python snippet: for each list `runpy.run_path`, collect `TARGETS` and every mutant's `targets`.
(b) WHAT IS MISSING (edits to do before the push; none made here)
 1. `mutate_ci.py plan` REFUSES 8 of the 18 lists as written: a mutant target outside the list's own TARGETS: CLAB2 (test_arith_swipl, test_fli_cla_wb, test_term,
    test_exceptions_swipl, test_type_discipline), CLAPROC2U (test_declare_destroy_swipl, test_util_predicate_name), LEFTROWS5 (test_type_discipline), LEFTROWS10 (TARGETS EMPTY; mutants
    name test_walks_cells, test_lb7_swipl, test_atom_api_swipl, test_atom_table), LEFTROWS12 (TARGETS EMPTY; 8 files), LEFTROWS13 (9 files), LEFTROWS15 (test_index_swipl, test_jit,
    test_put_dict_leftrows15); LEFTROWS8 is refused for a duplicate name: LEFTROWS8-U1..U4 each appear twice (the PL_cvt_i_* mutants and the PL_unify_chars/PL_cvt_o_* mutants):
    rename the second four. A combined list with TARGETS = the union above fixes the target rule; the duplicate needs the rename either way. (tools/test_mutate_ci.py holds every list
    of tools/mutants/ to this rule: it is red on these 8 now.)
 2. STALE `old` strings, 46 mutants whose `old` occurs 0 times in the tip's file (the rule is exactly once): CLAB2 B13-B17 (5); LEFTROWS2 LR2-M6, M7 (2: `mbscoll` now calls
    `int_mbscoll(s1, s2, false)` in a long form); LEFTROWS4 I4, M2, M3, M6, U1, U2 (6: put_int64 now a long-form `where` method, PL_get_mpz/PL_unify_mpz use `Base.GMP.MPZ.set`);
    LEFTROWS5 X3, X4, E1-E4 (6: Blue reflow of pl-wam.jl); LEFTROWS7 R2, E8c, E9 (3); LEFTROWS10 I26, I29, I31, C1-C6, C10-C12 (13: `emacs_module_init(::Ptr{Cvoid})` since a77c29c3b;
    extend_alternatives/is_identifier_text now live in src/os/pl-text.jl:709-722, the list says src/pl-fli.jl: `file` must change too); LEFTROWS11 H2, H3, H6 (3: the local `hex`
    became `_stream_ref_hex`, src/os/pl-file.jl:780-783); LEFTROWS12 CF1-CF6 (6: pl_current_functor_va moved to src/pl-pro.jl:750, `file` must change); LEFTROWS15 C9, C10 (2: Blue
    reflowed the key list to one line, src/pl-proc.jl:3327). Re-fit each against the file text (read the line, do not guess), then count again with python (`old` once).
    No `old` occurs twice. The other 722 occur exactly once.
 3. Src changes with NO mutant in any list (read the commit before writing one; no mutant invented here):
    - src/pl-copyterm.jl (+53/-14, 5d6aebf7b): TrailCyclic, initCyclicCopy, pushForMark, popForMark as named @inline functions on the LIVE copy_term path; "behaviour unchanged".
      Only main's AV6.py touches this file. Options: accept as a behaviour-preserving refactor (D-0107: new invariants and changed behaviour only) or add a few mutants with
      TARGETS = every test that copies cyclic terms (test_copyterm_cells.jl and the AV6 targets).
    - src/os/pl-text.jl (+45): the MOVED is_identifier_text, extend_alternatives (mutants exist under LEFTROWS10-C*, wrong `file`, see 2).
    - src/pl-load.jl cleanupForeign (a no-op stub, manifest row only: equivalent by construction, say so in the list or leave it), src/pl-global.jl (fields of the canonical
      directory cache and a lane's state; read through LEFTROWS7D), src/SWI-Prolog.jl (include lines), header-only edits: src/pl-string.jl, pl-op.jl, os/pl-locale.jl, pl-prof.jl, pl-incl.jl.
    - Per-file mutant counts of the big files are lane-sized (pl-fli 115, pl-os 73, pl-init 67), the thinnest against their added lines: pl-trace.jl +145 / 9 mutants, pl-pro.jl +138 / 7,
      pl-prims.jl +49 / 8, pl-index.jl +202 / 25. Not judged here.
    - GATE-SL3..SL8 fixes that touched src (`_stat_id`, PL_get_mpz/PL_unify_mpz copies, `emacs_module_init(::Ptr{Cvoid})`, `sort_indexes!` kept): the first three have mutants only
      for the unfixed text (stale `old`, see 2), `_stat_id` ENAMETOOLONG row has none.
 4. Mutants of lane lists were written BEFORE fmt, the gate fixes and the moves: each list's `targets` were also written before the stack merged, so D-0238 needs a second look at the
    shared functions (pl-setup.jl, pl-index.jl, pl-trace.jl are touched by several lanes; STACK-LANES1/state.md item 4 says the same).
D-0164 SCAN (bash ~/backups/lk-tools/pubscan.sh a442a9c61..HEAD GATE-SL8b; read-only, no Julia): commits=183 private-id-lines=0 term-lines=25 wording-lines=4.
 private-id 0. The 25 term lines are in 17 (commit,file) groups: identifiers and prose of the engine's own vocabulary (a stream-close message name in src/os/pl-file.jl and its test,
 upstream's names in the signal group listed in lane state notes (LEFTROWS4/7/8/10/11), the hook-list rows of LEFTROWS8's state and message 97ae3563c, one `@assert` text in
 src/pl-fli.jl ae8e72c6f, comments of src/pl-init.jl 04e0d0484 and src/pl-string.jl, two lines of STACK-LANES1/state.md and STACK-L78/state.md that name the scan step itself); none states
 that swipl, the oracle or an upstream program ends abnormally. The gate must still decide whether the scan is satisfied: it is NOT 0/0/0, the committed message 97ae3563c
 (LEFTROWS8) is among the hits, so a clean scan means a reword of that commit (a rebased branch under a NEW name, never a force push) or the dispatcher's ruling that these terms are
 the engine's vocabulary. The 4 wording lines are false positives (a comment saying a function "never returns" in pl-init.jl 04e0d0484, an assert(0) remark in LEFTROWS9.py 8607863f7,
 a mutant comment in LEFTROWS13.py 314976c76, and the GATE-SL2 line above about the integer aliasing in PL_get_mpz, 62ea9d228): same ruling needed. This note itself adds no term.
PENDING AUDIT (suspected port gaps from GATE-SL6, NOT changed, src/ out of scope here; details in the GATE-SL6 section item 4):
 1. src/pl-index.jl get_existing_index (:2610-2627) is V10.1.20's (advances `from`, skips only dead clause indexes); the target's (057cecfe, pl-index.c:4005-4018) takes no `from`
    and skips UNUSABLECI (dead or invalid). With the target's sort_indexes! (kept, Q1) an index moved before the cursor could be missed; not checked whether any test reaches it.
 2. src/pl-index.jl assess_remove_duplicates! (:2016) has V10.1.20's refusal of an argument for `var_count/size > MAX_VAR_FRAC`; the target (7f2b203e, pl-index.c:3176-3184)
    also needs `var_count*size > clause_count` (a catch-all clause in a small table stays indexable). The oracle is 10.1.20, so no differential shows either; needs a target-version
    oracle or hand-written rows.

## GATE-SL8c (tenth agent; edit-only + python3 -I reads, NO Julia, nothing pushed) — the 18 lists made valid
Branch wip/stack-lanes1. Commits (each its own): 522a12475 (1), 57e9c10f0 (2), ea3fc8dfc (3), this DOC (5). Source of the list: SL8b (b) 1 and 2.
1. LEFTROWS8: the PL_unify_chars / PL_cvt_o_* mutants LEFTROWS8-U1..U4 (the second four, lines 150-162) are now LEFTROWS8-UC1..UC4; the PL_cvt_i_* four keep U1..U4. Names only.
2. TARGETS: CLAB2, CLAPROC2U, LEFTROWS5, LEFTROWS10, LEFTROWS12, LEFTROWS13, LEFTROWS15 each end with
   `TARGETS = list(dict.fromkeys(list(globals().get("TARGETS", [])) + [t for m in MUTANTS for t in m.get("targets", [])]))`: the list's own files, in order, then every file a
   mutant names (kept the files already there; LEFTROWS10/12 had none). Every mutant of these lists has its own `targets`, so only the baseline widens (D-0238 reading unchanged).
3. 46 stale `old` strings, ALL re-fitted, 0 removed (same mutation of the same logic; each `old` now occurs exactly once, checked by python reading each file):
   - CLAB2 B13-B17: considerAGCType's condition is two lines since Blue (`atoms.margin != 0 && reg.gc_margin != 0 &&` / `reg.unregistered >= ...`).
   - LEFTROWS2 LR2-M6, M7: `mbscoll`/`mbscasecoll` bodies are on the next line (`int_mbscoll(s1, s2, false|true)`).
   - LEFTROWS4 I4 (put_int64 is `where {T} = mk_gnd(T, l)::T`), M2, M3, M6, U1, U2 (`Base.GMP.MPZ.set(...)` for `copy(...)`; the mutated lines keep the mutation).
   - LEFTROWS5 X3, X4, E1-E4: `ld.gstack[valPtr(w|wa)] ==` and `lookupFunctorDef(...)` are two lines.
   - LEFTROWS7 R2 (`UInt64(0)` has no trailing comma, the mutant's replacement neither), E8c (the call's `)` is on its own line), E9 (`return printMessagev(ld, severity, msg)`).
   - LEFTROWS10 I26 (`emacs_module_init(::Ptr{Cvoid})`), I29, I31 (pl_run_state1_va is an if/elseif chain: the `else nothing` branch becomes "normal"; the second stage `elseif c == CLN_PROLOG`
     names "cleanup_foreign"); C1-C6, C4b, C10-C12 only `file` -> src/os/pl-text.jl (new constant TX): the text was already right there. Their targets (test_atom_api_swipl.jl) are the
     only test that names extend_alternatives/is_identifier_text (grep of test/).
   - LEFTROWS11 H2, H3 (`hex` -> `_stream_ref_hex`), H6 (`gd, ld,` then the text on the next line).
   - LEFTROWS12 CF1-CF6: `file` -> src/pl-pro.jl (PRO); CF3's two swapped `if` blocks re-cut from pl-pro.jl:750 (the `return if PL_error(...) FTRUE else FFALSE end` form); others' text unchanged.
   - LEFTROWS15 C9 (key list's `]` on its own line), C10 (`hash_info=mk_sym(...)`, no spaces).
4. VALIDATION (python3 -I, no Julia): `tools/mutate_ci.py plan tools/mutants/<list>.py` on each of the 18 lists: rc 0 and `count` = CLAB2 59, CLAPROC2 9, CLAPROC2U 18, LEFTROWS2 56, 3 32, 4 47, 5 20, 6 34,
   7 53, 7D 65, 8 72, 9 19, 10 78, 11 35, 12 43, 13 61, 15 47, 16 20 = 768. `python3 -I tools/test_mutate_ci.py`: 25 tests OK (every list of tools/mutants/ held to plan's rule).
   A separate python read of the 18 lists (names unique, every mutant target in the list's TARGETS, `old` occurs exactly once in its file, old != new): 0 failures.
5. NOT DONE: the combined/grouped list (dispatcher's call; its TARGETS = union is now the union of each list's TARGETS, which after item 2 includes every mutant target). No mutant was RUN: that
   each fixed mutation still compiles and is killed is for the battery (an `old` that now matches is no proof the mutated text parses: the reflowed lines were re-cut by hand from the file text).
   The SL8b (b) 3-4 items (src changes with no mutant, D-0238 second look at shared functions) are untouched; so are the pending-audit port gaps and the D-0164 scan note.

## GATE-SL8d (eleventh agent; edit-only + python3 -I reads, NO Julia, nothing pushed) — the combined list, and the mutant-gap table
Branch wip/stack-lanes1r. Audit D-1348 (2) asked for tools/mutants/STACK-LANES1.py, ONE combined list of the 18.
1. THE COMBINED LIST IS REFUSED BY THE BATTERY: tools/mutate_ci.py MATRIX_MAX = 256 (GitHub Actions: a matrix holds at most 256 jobs and a longer one creates NONE; AR1, run 46848581644).
   `python3 -I tools/mutate_ci.py plan` on the combination: rc 1, "768 mutants in the matrix ... at most 256 jobs". tools/test_mutate_ci.py also goes red (25 tests, 1 failure:
   every list of tools/mutants/ is held to MATRIX_MAX). So the file is NOT in tools/mutants/ (a committed one would make the gate's own test red); the working draft is
   evidence/GATE-SL1/STACK-LANES1.py.draft (runs each of the 18 lists with runpy, as tools/mutants/LB4B2.py does for AUTOLOAD1.py, concatenates MUTANTS, TARGETS = union, asserts unique names).
   Measured with the draft: 768 mutants, 18 declared equivalent, 80 TARGETS, all 80 exist, no name collision between lists, the target rule holds (covered_list rc 0, only the 256 cut fails).
   With the tree as committed (draft outside tools/mutants): `python3 -I tools/test_mutate_ci.py` 25 tests OK.
   The push also accepts no IDS (a push has no inputs: the list runs whole), so "select with IDS" works only through workflow_dispatch (three dispatches of the same list, ids <= 256 each).
2. OPTIONS (dispatcher's call; nothing split here):
   (a) FOUR lists, contiguous groups of the 18 in order, each <= 256, each its own push `mutants/<NAME>` at the gate SHA (4 batteries, under the 6-in-flight limit; each baseline runs only its own, smaller TARGETS):
       STACK-LANES1  = CLAB2, CLAPROC2, CLAPROC2U, LEFTROWS2, 3, 4, 5      241 mutants, 35 TARGETS, 2 equivalent
       STACK-LANES1B = LEFTROWS6, 7, 7D, 8, 9                               243 mutants, 38 TARGETS, 9 equivalent
       STACK-LANES1C = LEFTROWS10, 11, 12, 13                               217 mutants, 23 TARGETS, 6 equivalent
       STACK-LANES1D = LEFTROWS15, 16                                        67 mutants,  5 TARGETS, 1 equivalent
       (three lists cannot work: 768 = 3 x 256 needs three exact 256 groups, the contiguous cuts give 241/243/217/..; a non-contiguous exact partition was not searched.)
       Each file would be the draft with `_LISTS` cut to its group (the 18 stay the single source).
   (b) ONE list, three workflow_dispatch runs (mutants = the combined file in the repo, ids = 256 names each, targets = the union): needs the combined file committed, which turns
       test_mutate_ci.py red unless MATRIX_MAX's test is relaxed: not recommended.
   (c) Keep the 18 lists as they are and push them in groups of at most 6 batteries at a time (18 pushes, the SL8b rejection of that stands).
   Recommendation: (a). Raising MATRIX_MAX is not possible (GitHub's limit).
3. MUTANT-GAP TABLE (src changed in the stack vs a442a9c61, no or few mutants; counts = mutants of the 18 lists naming the file; numbers re-measured at 83a8fab52):
   | file | lines added (-removed) | mutants | what | status |
   | src/pl-copyterm.jl | +53 (-14) | 0 | TrailCyclic, initCyclicCopy, pushForMark, popForMark: named @inline functions on the live copy_term path, "behaviour unchanged" (only AV6.py of main touches the file) | gap, later edit-only lane |
   | src/os/pl-os.jl | (lane-sized, 73 mutants) | 0 for the fix | `_stat_id` (the canonical directory cache's stat, ENAMETOOLONG caught as Base.IOError -> `nothing`, pl-os.jl:346): no row for the fix | gap, later edit-only lane |
   | src/pl-load.jl | +12 (-1) | 0 | cleanupForeign, a no-op stub (manifest row; equivalent by construction) | gap (or declared equivalent), later edit-only lane |
   | src/pl-global.jl | +23 (-0) | 0 | fields of the canonical directory cache and a lane's state (read through LEFTROWS7D) | gap, later edit-only lane |
   | src/pl-trace.jl | +145 (-14) | 9 | thinnest against lines added | gap, later edit-only lane |
   | src/pl-pro.jl | +138 (-1) | 13 (7 of the SL8b count + CF1-CF6 re-filed from pl-fli.jl in SL8c) | still thin: 13 mutants, 6 of them one function (pl_current_functor_va) | gap, later edit-only lane |
   | src/pl-prims.jl | +49 (-14) | 8 | thin | gap, later edit-only lane |
   Header-only edits (src/pl-string.jl, pl-op.jl, os/pl-locale.jl, pl-prof.jl, pl-incl.jl) and src/SWI-Prolog.jl include lines need no mutant. pl-index.jl +202 / 25 mutants is not judged here.
   D-0238 second look at the shared functions (pl-setup.jl, pl-index.jl, pl-trace.jl are touched by several lanes) is still open: no mutant's `targets` was widened here.

## GATE-SL8e (twelfth agent; edit-only + python3 -I, NO Julia, nothing pushed) — the four lists (option (a) of SL8d)
Branch wip/stack-lanes1r. Dispatcher chose option (a): four contiguous lists in tools/mutants/, each <= MATRIX_MAX 256, each built as the SL8d draft was
(runpy of its groups' original lists, concatenated MUTANTS, TARGETS = union of its groups' TARGETS and every mutant's own `targets`, unique-name assert at import).
The 18 original lists are untouched (single source). The draft evidence/GATE-SL1/STACK-LANES1.py.draft is SUPERSEDED and removed (git rm).
| list | groups | mutants | declared equivalent | TARGETS |
| STACK-LANES1  | CLAB2, CLAPROC2, CLAPROC2U, LEFTROWS2, 3, 4, 5 | 241 | 2 | 35 |
| STACK-LANES1B | LEFTROWS6, 7, 7D, 8, 9                          | 243 | 9 | 38 |
| STACK-LANES1C | LEFTROWS10, 11, 12, 13                          | 217 | 6 | 23 |
| STACK-LANES1D | LEFTROWS15, 16                                  |  67 | 1 |  5 |
(sum 768, as the combined measurement of SL8d.)
Measured (python3 -I): `tools/mutate_ci.py plan tools/mutants/<NAME>.py` rc 0 for each, count= 241 / 243 / 217 / 67; every TARGETS file exists; no mutant's own
`targets` outside its list's TARGETS (the target rule); names unique within each list; `python3 -I tools/test_mutate_ci.py`: 25 tests OK.
Nothing has RUN on a kernel: no Julia here. The numbers above are plan-level only.
LATER, by the dispatcher/gate agent, at the gate SHA <SHA> (the gate/ push and the four mutants/ pushes at the SAME SHA; at most 6 batteries in flight, so these four
leave two for other lanes; the crash-term grep and branch-gate/check come first, as in the brief of the gate step):
  git push origin <SHA>:refs/heads/mutants/STACK-LANES1
  git push origin <SHA>:refs/heads/mutants/STACK-LANES1B
  git push origin <SHA>:refs/heads/mutants/STACK-LANES1C
  git push origin <SHA>:refs/heads/mutants/STACK-LANES1D
(A push has no inputs, so each list runs whole.)
The mutant-gap table of SL8d section 3 (pl-copyterm, pl-os `_stat_id`, pl-load, pl-global, pl-trace, pl-pro, pl-prims) still stands: none of the four lists closes it; D-0238 second look unchanged.
