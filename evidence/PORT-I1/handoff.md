# PORT-I1 handoff (wip/port-i1, worktree ~/code/lk-porti1, base b92506e8)

Edit-only step, no Julia run. Forced hand-back at the 150k cap, piece 1 committed, piece 2 drafted but NOT applied to src.

## Committed
- 1e31060c `UPSTREAM: pl-comp.c clause_term_position (swipl-devel 18168e62)`: `pl_clause_term_position3_va`, `find_code1`,
  `find_if_then_end`, `add_node`, `add_1_if_not_at_end` in src/pl-comp.jl (after `pl_break_pc3_va`), registered after `$break_pc`;
  five manifest rows in test/static_analysis_manifest.jl (PORT-I1). UNRUN.

## Drafted, not applied (file ~/backups/lk-reports/_p2.jl, ready to splice)
`_CA1_NAMES`, `lookup_vmi`, `pl_vmi_property2_va`, `unify_vmi`, `pl_fetch_vm4_va`. To apply: insert before the line
`# ── assert/1, assertz/1, asserta/1 (pl-comp.c) ─` in src/pl-comp.jl; register `$vmi_property`/2 (PL_FA_VARARGS) and `$fetch_vm`/4
(PL_FA_TRANSPARENT | PL_FA_VARARGS) in the PL_extension list BEFORE the `$break_pc` row (upstream table order).
KNOWN BUG in the draft to fix first: `av + nargs` is used as a scratch term reference but is not allocated; allocate
`tmp = PL_new_term_ref(ld)` after `av = PL_new_term_refs(ld, nargs)` and use `tmp` in its place (a python replace of "av + nargs" by "tmp").
Then: manifest rows for `lookup_vmi`, `pl_vmi_property2_va`, `unify_vmi`, `pl_fetch_vm4_va` (Tuple{LD,Int,Int,LK.foreign_context{T}} form
for the pl_ ones; `unify_vmi`: Tuple{GD, LD, Int, LK.Code{T}, Vector{LK.procedure{D}}...} check the alias names in the manifest block at ~2591).
`_CA1_NAMES` is a module-level const tuple: check tools/lint_globals.jl accepts it (comment, not docstring, above it).

## Findings
- tests/library/test_source_info.pl (10 tests): `clause_bp/7` calls `$break_pc` (done), `$fetch_vm/4`, `$clause_term_position/3` (done in 1e31060c),
  then library prolog_breakpoints:range; expected check values: i_call(QPI) with QPI = `Name/Arity` module-qualified or not (strip_module), `b_unify_var(_)`,
  `i_atom(_)`, `i_cut`, `i_exit`, `i_enter`. So the 10 should move once `$fetch_vm/4` is spliced and run (prediction, unrun).
- tests/debug/test_d_break.pl (path is tests/debug/, 2 tests): needs `$break_at/3` and the `D_BREAK` run-loop instruction (pl-vmi.c:272-300: it saves the
  instruction in a break table keyed by the code address, calls `prolog:break_hook`/the PLEV_BREAK event, then executes the replaced instruction; pl-vmi.c:2751
  handles a fast choice point upgraded by D_BREAK; pl-gc.c:1979 and pl-gc.c:3797 `get_vmi_state`/`restore_vmi_state` for GC during the callback; pl-comp.c:5423,
  5525, 5603, 5994, 6024, 6439 handle D_BREAK in the code walkers; pl-comp.h:101,111 `fetchop`). The kernel declares no `D_BREAK` (pl-vmi.jl; pl-gcwalk.jl:86 and
  the pl-comp.jl comments that name D_BREAK as left out). That is a run-loop and GC-walker change, a VM step of its own: not started. `$current_break/2` and `$break_at/3` follow it.
- `$vm_assert/3` (pl-comp.c:8421, vm_compile) and `$xr_member/2` (pl-comp.c:7693) are not needed by either file; left out.
- Upstream `$clause_term_position`'s `I_EXIT*` arm does `continue` without advancing `PC` when `loc != nextpc`; ported as is, with the comment
  "see the private register"; the oracle was NOT probed for it (add a timeout-guarded probe row before any test row on setup_call_cleanup clauses).
- Test rows still to write: test/db/test_clause_vm_swipl.{pl,out,jl} modelled on test/db/test_break_pc_swipl.{pl,out,jl} (rows: `$clause_term_position` on s0..s11 of that
  file's clauses at every `$break_pc` NextPC, error rows (bad PC, erased ref), `$fetch_vm` over every PC of the same clauses incl. a predicate indicator first argument,
  `$vmi_property(i_call, break(B))`/`argv(L)`, an unknown vmi -> existence_error(vmi, X)); the .out from `~/.local/bin/swipl` 10.1.20. Mutants: tools/mutants/FETCHVM.py,
  TARGETS = the new test file + test/db/test_break_pc_swipl.jl + any test running `$clause_term_position`/`$fetch_vm`/`$vmi_property` (per-directory greps), each `old` once.

## PORT-I1b state (agent 2, forced hand-back at the 150k cap)
- DONE, committed 67dda623 `UPSTREAM: pl-comp.c fetch_vm, vmi_property (swipl-devel 18168e62)`: the draft file had NO `pl_fetch_vm4_va`
  (it ended at `unify_vmi`), so it was written fresh; `tmp = PL_new_term_ref(ld)` scratch fix; `ca1_name` (const tuple, one name per line),
  `lookup_vmi` (returns `Union{Nothing, code_info}`), `pl_vmi_property2_va`, `unify_vmi(gd, ld, t, PC, procs::Vector{Procedure{T}})`,
  `pl_fetch_vm4_va` spliced before the assert/1 banner in src/pl-comp.jl; `$vmi_property`/2 and `$fetch_vm`/4 registered before `$break_pc`;
  4 manifest rows (lookup_vmi Tuple{T}; unify_vmi Tuple{GD, LD, Int, PCd, Vector{PR}}). No new `# UPSTREAM:` header lines (a new header
  changes the generated docs/port_inventory.md table, which needs a Julia run: `port_check.jl --write-inventory` is for the Julia gate; the PORT
  count for pl-comp.c grew by 5 (1e31060c) + 5 (67dda623) and the inventory table is NOT regenerated: gate item).
- NOT DONE (next agent, in this order): (2) test/db/test_clause_vm_swipl.{pl,out,jl}; (3) tools/mutants/FETCHVM.py; (4) the operand-kind reading
  below; (5) end scans (diff --check, pubscan b92506e8..HEAD, `python3 -I tools/test_mutate_ci.py`, measure15_fieldcount.py with R sed-ed to
  ~/code/lk-porti1/src, one-line `)::T where {...} =` scan and forward-type-reference scan over src/pl-comp.jl; no struct changed).
- ROW PLAN for (2) (modelled on test/db/test_break_pc_swipl.{pl,jl,out}: same `err/2`, same driver, `kernel_lines`, `enc`, `_bs_names`; rename
  the consts to `_CV_*`; header `# TERM TYPES PER CHUNK: ALL — ...: src/pl-comp.jl`, the model's is REFERENCE; the three term types need the
  model's `lk_term_type` include replaced as the repo's ALL-type tests do: open one, e.g. test/db/test_nth_clause_swipl.jl):
  clauses s0..s11, dy1, dy2 as the model; add s12("str"), s13(1.5), s14(100000000000000000000), s15(f(a,"x",1.5)),
  s16(X) :- X = f(1.5,"s",12345678901234567890123), s17(X) :- (X = 1 *-> true ; fail), s18(X) :- (X = 1 -> true), s19(X) :- lists:append(X,[],_),
  then `:- set_prolog_flag(optimise, true).` and s20(X,Y) :- Y is X*2+1 (CA1_AFUNC), and s21(7) (h_smallint alone, so a tagged-word
  difference fails one row only). Helpers: `vml(Ref,PC,L) :- ('$fetch_vm'(Ref,PC,N,I) -> L=[PC-I|T], vml(Ref,N,T) ; L=[])`, `vm/2`, `vm2/2`,
  `vmp(PI,L)` (same over a predicate indicator; only dy1/1 and user:dy1/1, whose supervisor is the shared S_DYNAMIC block; a single-clause static
  predicate's supervisor has a clause-reference operand upstream prints as a pointer: NO row), `bounds(Ref,PC,[PC|T])`,
  `ctp1(Ref,B,R)` (catch + failed), `ctpall(P,L)` = every instruction boundary incl. 0 and the code length through `'$clause_term_position'/3`.
  Rows: vm of every clause above; fetch_vm with bound instruction `i_enter` (s7 PC 0), a wrong instruction, a wrong NextPC, PC -1, PC 1000,
  PC `a`, unbound ref, ref `1`, erased ref, PC = code length (fails); `$vmi_property` break(B) and argv(L) over a list of instruction names
  (i_call, i_depart, i_enter, i_exit, i_exitfact, i_cut, h_atom, h_functor, h_float, h_mpz, h_string, b_unify_var, b_unify_fc, b_functor,
  c_ifthenelse, c_or, c_not, i_callm, a_func, s_list, t_try_atom, t_delay, i_fcalldet1, i_fail, i_true, a_add, l_atom, b_unify_exit, i_nop,
  i_context, h_void_n, h_smallint, b_smallint: CHECK each against src/pl-vmi.jl's table first, the python check was blocked by the cap),
  nosuch vmi (existence_error), property foo(_) (domain_error), property foo (type_error), unbound vmi, vmi `1`, break(maybe), argv([proc]),
  argv([data]), argv([proc|T]); ctpall over s0..s11 (+ s11 clause 2, dy2, s17..s19), a bad PC, an erased ref, an unbound ref, a non-integer PC.
  The .out: build file = DRIVER (copy from the model .jl) + `:- initialization((fz_run('<pl>', [t0,...]), halt)).`, run
  `timeout 20 ~/.local/bin/swipl -q <file>`; if it blocks forever (the `$clause_term_position` I_EXIT* arm), bisect the rows, drop the
  guilty one and name it here. Never run the kernel.
- READING (4), partly done: the kernel's operand kinds with no value to print: CA1_FOREIGN (I_FCALLDET*/I_FCALLNDET*: only in the supervisors of
  foreign predicates), CA1_CLAUSEREF (S_TRUSTME, S_LIST, S_CALLWRAPPER, S_TABLED: supervisors), CA1_WORD (no kernel instruction declares it),
  CA1_TRIE_NODE (T_DELAY: trie code), and CA1_DATA of S_CALLWRAPPER/S_TABLED/T_TRY_ATOM/T_ATOM. A python comparison of the kernel table and
  pl-vmi.c found the operand kinds equal for all 225 shared instructions (kernel-only T_TRY_FLOAT; upstream-only D_BREAK, H/B/T_SMALLINTW,
  A_INTEGERW, B_THROW). STILL TO WRITE for test_source_info.pl: its clause_bp/7 only needs i_call, b_unify_var, i_atom, i_cut, i_exit, i_enter
  on ordinary clauses (see Findings), none of the unreachable kinds; which of the 10 could still fail: those needing `$break_at` are not in
  that file; list by reading git -C ~/code/swipl-devel-pin show 18168e629eab:tests/library/test_source_info.pl.
- RISKS by reading: (a) `*_SMALLINT` operand is the tagged word, printed as an int64: equal to upstream's only if the kernel's tag layout is
  upstream's (s21 row isolates it); (b) `unify_definition(... GP_QUALIFY|GP_NAMEARITY)` output form `user:g/1` vs `g/1` is the oracle's to say;
  (c) the `exit` shared supervisor block length differs (comment in the code); (d) JuliaFormatter was not run: lines > 92 were reflowed by hand;
  (e) nothing compiled or run.
- Daemon: none used; lanes.conf untouched.

## Final scans NOT yet run
`git diff --check`; `bash ~/backups/lk-tools/pubscan.sh b92506e8..HEAD`; `python3 -I tools/test_mutate_ci.py`; field-count script; forward-type-reference and
one-line-`where` scans over src/pl-comp.jl. (No struct changed, so the field-count script is expected equal.)

## Daemon
No daemon used by this step (no Julia run). lanes.conf untouched.

## PORT-I1c state (agent 3)
- (1) READING of tests/library/test_source_info.pl at the pin 18168e62, DONE. The file has ONE test per `bp/2` fact; 10 tests, all through
  `ide_test/1`: hu1/1, hu2/1, hu3/1, ssu1/1, nsu1/1, ssu2/1, ssu3/1, ssu4/1, ssu5/1, ssu6/2. Per clause `clause_bp/7` runs `'$break_pc'/3`,
  then `'$fetch_vm'/4` (VMI), `'$clause_term_position'/3`, and `check_bp/2`, whose arms name ONLY: i_call(QPI), i_depart(QPI),
  b_unify_var(_), i_atom(_), i_cut, i_exit, i_enter; any other break-point instruction raises (no matching `=>` rule). Operand kinds those
  instructions need: CA1_LPROC (i_call, i_depart: printed `Name/Arity`, the test strips a module), CA1_VAR (b_unify_var, i_atom), none.
  EXACT LIST of the tests that could still fail because the kernel cannot print an operand kind (CA1_FOREIGN of I_FCALL*, CA1_CLAUSEREF of
  S_TRUSTME/S_LIST/S_CALLWRAPPER/S_TABLED, CA1_WORD, CA1_TRIE_NODE of T_DELAY, CA1_DATA of S_CALLWRAPPER/S_TABLED/T_TRY_ATOM/T_ATOM): NONE of the
  10. The clauses are ordinary user clauses (hu*, ssu*, nsu1): no supervisor, no foreign code, no trie is read. (`file_string/2` is a tabled
  predicate, but the test never fetches its VM code.) What else can fail those 10 is outside these two predicates: the `$`/1 control
  construct around `clause_bp`, `prolog_breakpoints:range/3`, `clause_info/5` (library(prolog_clause)), plunit's `cleanup(cleanup)` with
  `abolish_module_tables/1`, tabling of `file_string/2`; the `=>` bodies' instructions (i_ssu_choice/i_ssu_commit are no break points).
  The `$vmi_property` list of the previous handoff was checked against the kernel's table (src/pl-vmi.jl `_CODE_TABLE`, 225 entries): every
  name in it is declared (python: names lower-cased); the kernel has NO entry for `i_usercall0` and `i_ssu_det` (not in the plan's list;
  not used by a row here); `d_break` is left out (named in the DIVERGES comment of `pl_vmi_property2_va`).
- (2) DONE 5bf3c859 + 9375f635: test/db/test_clause_vm_swipl.{pl,out,jl}, 45 rows t0-t44, header `TERM TYPES PER CHUNK: ALL`. The .out is
  `timeout 20 swipl -q` (10.1.20) through the model's DRIVER: no row blocked forever (exit 0). Rows: t0-t8 `$fetch_vm` errors/bound
  arguments (PC -1, past the end, `a`, the code length fails, erased ref fails, ref `1`, bound i_enter, wrong NextPC, i_call operand),
  t9-t17 `$vmi_property` (i_enter, i_exit, i_call, b_unify_var, i_atom, i_cut, h_atom; nosuch vmi; property foo(_)), t18-t31 the VM of
  s0, s2, s7, s11, dy2, s12 (string), s14 (big integer), s15 (functor/float/string), s17 (`*->`), s18 (`->`), s19 (`lists:append`),
  s20 (optimise), s21 (smallint) and the supervisor of dy1/1, t32-t44 `$clause_term_position` over every boundary of s0, s2, s3, s7,
  s17, s18, s22 (nested if-then-else in a condition), s23 (if-then with or/not/if-then/if-then-else in the body), s5, s9, dy2, plus a bad
  PC and an unbound ref. NO row on a clause with setup_call_cleanup (or a catch/3 before the last goal): the I_EXIT* arm.
  Not tested on the kernel. Oracle facts that the Julia gate should expect to differ first: (i) t31 prints `0-s_virgin, 1-i_exit` for the
  never-called dynamic dy1/1 (the kernel's supervisor for it may be another shared block); (ii) t28 prints the `i_departm` module operand and a
  `lists:append/3` procedure operand; (iii) t29/t19 print `b_smallint`/`h_smallint` words (tag layout, risk (a) below).
- (3) DONE 7afdc1bc: tools/mutants/FETCHVM.py, 48 mutants (FETCHVM-1..48); each `old` occurs exactly once in src/pl-comp.jl
  (python count); `python3 -I tools/mutate_ci.py plan` reads it (count=48, TARGETS = the new test, test_break_pc_swipl.jl,
  test/compile/test_body_code_swipl.jl); `python3 -I tools/test_mutate_ci.py` OK (25 tests). Mutants that may survive (decided by reading,
  not measured): FETCHVM-37 (the `<` for `<=` at the negation's end: killed only if a boundary equals endloc), FETCHVM-35.
- (4) END CHECKS, run: `git diff --check` clean; `pubscan.sh b92506e8..HEAD` commits=8, all three counts 0;
  field counts equal (gd 87/87, ld 179/179: no struct changed); no one-line `)::T where {...} =` and no new struct among the added lines
  of src/pl-comp.jl; every type in the added signatures (Code, Clause, Procedure, code_info, control_t, term_t, foreign_t,
  PL_global_data, PL_local_data) is defined in a file included before pl-comp.jl (pl-incl.jl, pl-vmi.jl, pl-global.jl, SWI-Prolog.jl).
- LEFT FOR THE JULIA GATE: `warm.sh fmt` (lines were reflowed by hand) and `check`; the new test on the three term types (one file at a
  time) and `tools/pkgtest_way.sh test/db/test_clause_vm_swipl.jl`; test_break_pc_swipl.jl and test_body_code_swipl.jl; `warm.sh inventory`
  (docs/port_inventory.md, architecture.md block, r2_owners.tsv: the PORT markers grew by 10); `test/test_type_discipline.jl`; the D_BREAK
  decision (the kernel declares no D_BREAK; `'$vmi_property'(d_break, _)` is an existence error here, left as a DIVERGES); push of
  `mutants/PORT-I1` at the WIP SHA once the list is final, then branch-gate, then `gate/` and `mutants/` at the same SHA.
- RISKS by reading: as in the PORT-I1b list above (a) tag layout of the smallint operand, (b) the `user:g/1` form for CA1_PROC (the oracle
  shows `lists:append/3` qualified and i_call's CA1_LPROC unqualified), (c) shared `exit` supervisor length, (d) fmt not run, (e) nothing
  compiled; and (f) a row that now fails by an exception rather than a wrong answer would stop its own line only if the harness's
  `refused` path is taken (a Julia error propagates out of the testset: look at the first error, not the count).
