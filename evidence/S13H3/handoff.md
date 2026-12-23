# S13H3 handoff (wip/s13j in /home/shivaji1012/code/lk-lane-kill3, base gate/s13i 120531a56)

NO RUN HAPPENED (edit-only step: no Julia, no daemon). Every commit is read from the C and the sources, UNRUN.
The CI logs of run 50718304969 (gate/s13i) were read with workflows/ci_job_log.sh (job 156504458555 = Julia 1 files 2/3).

Commits on wip/s13j (nothing pushed):
- 12439c07d item 1 test_wam2b_swipl: PL_open_query asserts `fli_context > environment_frame` (pl-wam.c, same at the pin). The nested rows
  (PL_can_yield q2 inside q1; `_w_pue` with a parent query) opened the inner query straight after the outer one, with no foreign frame
  above the outer query's frame. A foreign predicate called by the outer query holds one, so the rows now `PL_open_foreign_frame` before the
  inner query and discard it after. Engine untouched.
- 05ebfa3af item 2 test_lane_d_swipl: `load_file!` returns `(status, ball)` (src/pl-wam.jl:1337; the third result went with R1f's loader).
  `_ld_kernel` (:1610) and `_ld_refuses` (:1669) destructured three. Both take two now.
- a9c48eb5d item 4 test_thr_a9 vs put_frame_port: SETTLED, the engine side was wrong. The pin's cmake/BuildType.cmake (lines 125-135) says
  "No build type below defines NDEBUG, so assert() is live in a released binary" (also pl-incl.h:405 only no-ops assert under NO_ASSERT_H).
  So `default: assert(0); return false;` in put_frame_port raises. The sibling site src/pl-gc.jl:95 (makeMoreStackSpace, same default arm)
  has `@assert false` then `return false`. src/pl-trace.jl put_frame_port: `@assert false` restored before `return false`. test_leftrows18
  :457 and :494 (put_frame_message reaches put_frame_port with 0x020) are now `@test_throws AssertionError`; test_thr_a9 :299-:300 untouched
  (already `_asserts`). This REVERSES 6c6ac29b0 (S13H2 item 3: "no-op in a release build" was a wrong premise).

Items not finished (the next agent starts here):
- item 3 test_file2_class_a: NOT FIXED, needs a run. Read: pl_cgc_params6_va (src/pl-proc.jl:3627) matches pin pl-proc.c:2333-2343 line by line.
  CI (job 156504458555) shows, for the calls that expect FTRUE: rc 0x0 with A1..A3 bound to (8, 0.03, 1.0), i.e. the three unifies pass, and
  the gd fields stay (8, 0.03, 1.0) after calls with A4..A6 = (3,0.5,2.0), (1,2,1.0): A4's store did not happen. In the second testset the
  call (7, :b, 2.0) DID store A4=7 (gd reads (7,0.03,1.0)), so PL_get_integer_ex(A4) passes when A5 is an atom and fails (or the A4 store is
  lost) when A5/A6 are valid floats. Also :128: 10000000000 gives type_error(integer) not representation_error(int), so PL_is_integer(A4) was
  false there. Suspect: the term refs `_f2_cgc` makes (PL_new_term_refs then PL_put_integer / PL_put_float on slots a+3..a+5): a float put
  (`_slot_store!` -> `_vword!`) next to the integer slot, or `_slot_older_than_fli`. Probe on the daemon: after the six puts print
  PL_get_integer(ld, a+3), PL_is_integer(ld, a+3), PL_get_float(ld, a+4) before calling pl_cgc_params6_va. If the reads fail there, the
  bug is in the put (engine: PL_put_float/_slot_store!), not in `$cgc_params`.
- item 5 test_zero_exports: bagof (botop) allocates 11034, pin 11031 (reference type only; findall is not reported). Not found. Read so far:
  the pin comment (test_zero_exports.jl:409-415) names C_FASTCOND's three writes (V9d condition slot, tagged word, no Int64 box).
  Candidate: commit 40d2ac736 "UPSTREAM: pl-vmi.c B_EQ_VV B_EQ_VC B_NEQ_VV B_NEQ_VC debug_eq_vv debug_neq_vv I_FAIL I_TRUE C_FASTCOND A_ADD_FC"
  (the only S13-line commit that names C_FASTCOND; C_FASTCOND is src/pl-wam.jl:7218-7223): read its diff for a re-introduced box
  (`mk_gnd`) in the three condition-slot writes. Second candidate: `305c26bae` (slow_unify cached field). Evidence needs `@allocations`
  or Profile.Allocs on the daemon.
- item 6 test_lint_globals: not started.
- item 7 comp4_break c01: not started. CI shows c01's layout: ours `[(0,H_FUNCTOR),(2,H_FIRSTVAR),(4,H_POP),(5,I_ENTER),(6,L_NOLCO),(8,L_VAR),(11,I_LCALL),(13,B_VAR1),(14,I_DEPART),(16,I_EXIT)]`
  against swipl's `[(0,I_ENTER),(1,B_UNIFY_VAR),(3,H_FUNCTOR),(5,H_FIRSTVAR),(7,H_POP),(8,B_UNIFY_EXIT),(9,L_NO...`: swipl keeps the body unification
  as B_UNIFY_VAR ... B_UNIFY_EXIT after I_ENTER; ours moved it into the head (the head-unification move). Read pl-comp.c compileBody /
  the `Var = Term` body-goal path at the pin (flag `optimise_unify`: the move happens only when the flag is true and the clause is not
  a ... ) against src/pl-comp.jl compileBody. Test rows after c01 (~55) fail from the same layout.

Convention notes for the next agent: the lane has hooks that block recursive greps over src without CODEMAP; use the `# allow-grep-search: <reason>`
comment on a scoped grep. The context cap hook fires at 150k.

Check list before any push: `tools/warm.sh fmt`, `check`, `warm.sh file` on test_wam2b_swipl, test_lane_d_swipl, test_leftrows18,
test_thr_a9_swipl (three term types each), test/test_type_discipline.jl, then `tools/pkgtest_way.sh <file>` per edited file.
