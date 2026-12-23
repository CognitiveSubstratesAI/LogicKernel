# COMP6 handoff: stack S03 COMP-WAM (edit-only; nothing run, nothing pushed). PARTLY DONE: the next agent finishes steps 3-6.

Branch `wip/s03-comp-wam`, worktree `/home/shivaji1012/code/lk-lane-s03`, base main 202366c80. Tip SHA: `git log -1` (the last commit is this handoff).
The agent hit the 150k cap after step 3 was half done. Verified at the start: `function uncachableException` 1, `function callBreakHook` 1 (step 0 OK).

## Step 1: lane-leftrows18 (done)
`git cherry` shows 27 `+` commits, but 20 of them are on main in a FIXED shape (a content check by function name: every function they add is
already defined on main or in the stack: PL_license, resolveModule, PL_new_nil_ref, in_foreign_frame, PL_free_term_ref, del_type_units,
PL_blob_gc_released, pl_prolog_skip_level2_va, pushForMark/popForMark, PL_winitialise!, giveVersionInfo/check_home/findHome*, pl_atom_references2_va,
pl_atom_completions2_va, claimAtomSlot, functor_space (pl_current_functor_va moved to src/pl-pro.jl), the LEFTROWS9/10/13 mutant lists and
test_atom_api_swipl.jl rows). Those 20 were NOT picked (the first try, ae8e72c6f, conflicted against main's fixed copy; `--skip`).
PICKED (7 + 1 refit commit), oldest first:
- 7416a0439 pl-wam.c pl-wam rows: conflict in src/pl-wam.jl and the manifest: HEAD's side kept (wamgap1/wam1 carry PL_open_signal_foreign_frame,
  PL_query_arguments, findStartChoice, isCaughtInOuterQuery, dbg_except_unwind_ltop); added from the lane only `loffset`, `chp_chars`, `dbgRedoFrame`
  (inserted before dbg_except_unwind_ltop) and their 3 manifest rows; the lane's `# PORT: pl-wam.c do_undo as Undo!` removed from pl-inline.jl
  (do_undo has its own marker in pl-wam.jl:221); kept `__do_undo as Undo!` and `raiseSignal as raiseGcSignal!`.
- dd353a2a6 DOC LEFTROWS18 state, 2d5dcd854 pl-trace.c valid_choice/clear_skip/put_frame_port/put_frame_message (PL_put_choice: HEAD's copy kept, its manifest
  row dropped as a duplicate), da524acfe DOC, 8b580ed7d test_leftrows18.jl (conflict in pl-wam.jl: HEAD's, plus the one `Int(REDO_PORT)` edit),
  429c0021c LEFTROWS18.py, ba6de7443 DOC.
- 6aec048dd MODIFIED: LEFTROWS18 test + mutants refit to the carried copies (isCaughtInOuterQuery is `(ld, qid, ball)` and answers a frame INDEX: 4 test calls and one
  `rc == cfr`; the no_free_before row removed with mutant S4; 13 mutant rows re-fitted). LEFTROWS18.py: 75 rows, chkmut 0 problems.

## Step 2: pl-comp.jl hand join (done, coherent)
src/pl-comp.jl 5340-5430: `pl_current_break2_va` closed, then `pl_break_pc3_va` once, then the `$vm_assert` group. One definition each of
pl_break_at3_va, pl_current_break2_va, pl_xr_member2_va, pl_break_pc3_va; the extension rows at 5717-5727 once each. No conflict text in src/test/tools/docs.

## Step 3: dedupe (HALF DONE; the working tree holds UNCOMMITTED edits, committed with this handoff)
- DONE (in the working tree): the duplicate `print_unhandled_exception` of the wam2 lane (the second copy, 4189) removed from src/pl-wam.jl: WAMGAP1's (line ~4009) stays;
  its manifest row in `_manifest_wam2` removed (comment kept); tools/mutants/WAM2B.py rows WM-U4/WM-U5 re-fitted to WAMGAP1's multi-line halt test (WM-U1..U3, U6, U7 match unchanged).
  test_wam2b_swipl.jl's print_unhandled_exception rows stay (same signature `(ld, qid, ex)`).
- DONE: WAM1: test/core_lang/test_wam1_swipl.jl cut to the grow_trail_ptr testset (the protect_var, unify_gl, put_call_goal testsets deleted: WAMGAP1's test file covers the
  wamgap1 versions); tools/mutants/WAM1.py cut to its 7 grow_trail_ptr rows (31 rows of the removed copies deleted, reason in the header).
- NOT DONE:
  a. tools/mutants/WAM1.py TARGETS must also name test/core_lang/test_wamgap1_swipl.jl (it exercises grow_trail_ptr: D-0238), and WAMGAP1.py's TARGETS (`[W, HALT, TEX, EXC, FQ, W2]`)
     must name test_wam1_swipl.jl (grow_trail_ptr) and test/core_lang/test_wam2b_swipl.jl (print_unhandled_exception), test_leftrows18.jl (isCaughtInOuterQuery etc.)
     where those rows mutate shared code: check each file's TARGETS against `git grep -l <function> -- test`.
  b. test/core_lang/test_wam2_swipl.jl: mechanical refit to the carried signatures: `LK.exception_hook(db.gd, ld, ` -> `LK.exception_hook(ld, ` (11 calls; HEAD:
     `exception_hook(ld, pqid, fr, catchfr_ref)::Bool`, same argument order; `exception_term == exception_bin` after a raise, so the rows read the same ball) and
     `LK.isCaughtInOuterQuery(db.gd, ld, ` -> `LK.isCaughtInOuterQuery(ld, ` (4 calls; it answers a frame INDEX or -1 or 0). resourceException(ld,t), PL_set_query_data(ld,qid,off,data),
     PL_query_data(ld,qid,off), resumeAfterException(ld,clear,nothing), suspendTrace(ld,bool) already match HEAD.
  c. tools/mutants/WAM2.py: 38 of its 63 rows have an `old` string that no longer occurs exactly once (rows of exception_hook, isCaughtInOuterQuery, resourceException,
     PL_set_query_data/PL_query_data, the b_throw loop, pool/push rows: wam1's text is replaced by wamgap1's/main's). Re-fit each `old` to the code in src/pl-wam.jl
     (exception_hook at `^function exception_hook`; isCaughtInOuterQuery ~4009+; resourceException ~3972; PL_set_query_data ~3464) or delete the row with the reason at the row.
     The check script (python3 -I, scratchpad /tmp/claude-1000/s/999818198650/scratchpad/chkmut.py, may be gone) loads each file with runpy, `MUTANTS`, and requires
     `open(m["file"]).read().count(m["old"]) == 1`, unique ids, new != old, <= 256 rows. WAM2-hook-success-inverted has `old` count 2: make it unique.
  d. tools/mutants/COMP3B.py: COMP3-XR8 (old count 3) and COMP3-XR9 (old count 2): make `old` unique. tools/mutants/SMALLGAP5.py: SG5-E3 (old count 0): re-fit to the
     is_yieled_exception text now in src/pl-wam.jl.
  e. `suspendTrace` is defined TWICE in src/pl-trace.jl (lines ~774 and ~1021): delete one (the stack's wam1 pick and main's): keep main's copy, check the manifest row once.
  f. test/static_analysis_manifest.jl duplicate scan (python regex over `(LK.name, Tuple{..}, bool)` rows): after the edit above NO duplicate row remains (one dup was print_unhandled_exception).
     The 33 names without a def-looking line (`_trie_*`, `_vmi_*`, `_c_long`, ... `pl_error`) were not added by this stack (not in the stack's added-row list).

## Step 4 mutant files (chkmut over the 18 files touched or added vs main, before the step-3 edits)
CHEAPROWS 30, COMP3B 52 (2 bad), COMP4 87, COMPGAP1 29, COMPP1 25, FindallAlloc 4, LEFTROWS18 75, LandA2 11, P3 43, REMGAP1 46, SMALLGAP5 13 (1 bad), TX1 96, VMIPLAN1 51,
WAM1 7 (was 40), WAM2 63 (38 bad), WAM2B 48, WAM3 37, WAMGAP1 108. Run `python3 -I tools/mutate_ci.py plan tools/mutants/<F>.py` on each after the fixes (plan checks the matrix size, ids and TARGETS only; the old-count check is chkmut's).

## Steps 5 and 6 (NOT DONE)
- `# PORT:` marker check vs main, definition directly after, names unique; the count against STACKPLAN S03's 72 (row in ~/code/lk-channel-tool/evidence/STACKPLAN.tsv); no function/struct/const
  defined twice in src/ (suspendTrace is one: item e); the `end`-balance script over changed src files; evidence/COMP6/struct_fields_added.txt (diff the struct bodies of
  pl-incl.jl, pl-global.jl, pl-gc.jl against main); the add/add list `git diff --diff-filter=A --name-only 202366c80 HEAD -- src` (flag pl-bf.jl, pl-main.jl, pl-rsort.jl).
- Term scan over added lines and all commit messages of 202366c80..HEAD: the D-0164 terms and the banned words listed in the COMP6 brief (item 6), including the upper-case
  form of the "port status" phrase COMP5 saw in added comments (reword to "no code yet"); edit comments first and commit, then `git filter-branch --msg-filter` on this branch only
  (delete refs/original). Known: the LEFTROWS18 commit messages and test/mutant comments carry "NOT RUN"/"nothing run" (fine); check the comments added by the wam1/wam2 picks.
  One comment I wrote in src/pl-wam.jl (loffset) was already reworded to "has no code here".

## Owed gates (nothing run)
fmt; check incl. the Pkg.test-way run; each new or changed test file on all three term types (test_leftrows18.jl, test_wam1_swipl.jl, test_wam2_swipl.jl, test_wam2b_swipl.jl, test_wamgap1_swipl.jl, ...);
test/test_type_discipline.jl; tools/pkgtest_way.sh one file at a time; regeneration (docs/port_inventory.md, docs/r2_owners.tsv, docs/architecture.md R2 block, pkgtest_costs/unit_costs rows, code graph);
boot pin (`_BI_KERNEL_MISSING_FOREIGN`, main's 132 kept; lanes owe -1 COMP4, -2 CHEAPROWS: measured at the gate); mutants push; gate push. Functions written by me (b): 0.
No daemon used. A daemon is not needed for the remaining edit-only steps.
