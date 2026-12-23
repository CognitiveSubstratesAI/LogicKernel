# STACK-LANES1 state — finished edit-only lanes collected on one linear branch (edit-only, NOT RUN)

Branch `wip/stack-lanes1` (worktree ~/code/lk-lane-stackall1), base `wip/lane-stack-l78` 8371ec413 (= stack-c1 ec694e9b4 + leftrows8 +
leftrows7 to 6ab645a2c + uint64 cvt rows; see evidence/STACK-L78/state.md). Replay: `git cherry-pick -x` in `git rev-list --reverse` order,
one lane per batch. Verification per batch (script, python3 -I): `git diff --check` clean; no conflict markers; per changed .jl file the
block-opener-minus-`end` delta of HEAD vs the batch's base equals the lane tip's delta vs stack-c1 (so no `end` was dropped); no duplicate
definition / `# PORT:` marker / manifest row beyond what the lane or base already had.
docs/port_inventory.md: hand-edited counts are dropped where a lane touched them (base version kept); `warm.sh inventory` regenerates at the gate.

## Lane 1: wip/lane-claB2 (tip bfc946978) — 4 commits replayed (brief said 3), 0 skipped, no conflict
b11b2cdc4 89e033e69 701e398aa bfc946978 (original SHAs; replay SHAs in `git log`). Files: src/pl-atom.jl, src/pl-fli.jl, src/pl-init.jl,
src/os/pl-prologflag.jl, test/core_lang/test_atom_api_swipl.jl, test_fli_cla_wb.jl, test_lb7_swipl.jl, test/static_analysis_manifest.jl.

## Lane 2: wip/lane-leftrows2 (tip 18544d57d) — 4 commits replayed, 0 skipped, no conflict
4b808eaba 12daab9dc 3f67fa176 18544d57d. Files: src/os/pl-string.jl, src/os/pl-utf8.jl, src/pl-string.jl, test/core_text/test_os_string_utf8.jl,
test/static_analysis_manifest.jl, evidence/LEFTROWS2, tools/mutants/LEFTROWS2.py. Checks as above: clean. (Its state file carries one open design question.)

## Lane 3: wip/lane-leftrows3 (tip 624198e64) — 8 commits replayed, 0 skipped, no conflict
ab781adaf 967e51534 85b458e42 0a7c5a19e 135de07c6 cea5d36e7 08060691f 624198e64. Files: src/os/pl-prologflag.jl, src/pl-index.jl, src/pl-load.jl,
src/pl-modul.jl, src/pl-op.jl, src/pl-read.jl, src/pl-setup.jl, test/core_text/test_code_class_swipl.jl, manifest, evidence/LEFTROWS3, tools/mutants/LEFTROWS3.py.
Checks clean. Note: src/pl-setup.jl (initModules call) is touched here; leftrows7d's pl-setup commit stays out of this stack.

## Lane 4: wip/lane-leftrows4 (tip bdf52a8e8) — 9 commits replayed, 0 skipped, no conflict
efd2b4fca a122528c6 84af3890d 7989dafc5 97bef3b6c ba5ceac5d e7cea670a 060dfef80 bdf52a8e8. Files: src/pl-gmp.jl, src/pl-setup.jl (also touched by lane 3,
merged automatically in separate hunks), test/core_lang/test_gmp.jl, test_setup_signals.jl, manifest, evidence/LEFTROWS4, tools/mutants/LEFTROWS4.py. Checks clean.

## Lane 5: wip/lane-leftrows5 (tip c16dc911f) — 9 commits replayed, 0 skipped, no conflict
5a3a9d7da b18eb1353 ad7ad8793 3903155f7 0e7f829c9 38b3b3921 350820f72 9fa90e99d c16dc911f. Files: src/pl-global.jl, src/pl-trace.jl, src/pl-wam.jl, tests
test_g1c_wiring_swipl, test_meta_predicate_swipl, test_notrace_swipl, test_atom_text_swipl, test_boot_image_swipl, test_exceptions_swipl, test_query, manifest,
evidence/LEFTROWS5, tools/mutants/LEFTROWS5.py. Checks clean. The lane edits those seven test files (existing ones among them): the gate runs each on all three term types.

## Lane 6: wip/lane-leftrows6 (tip 5869fa4fd at replay time; brief named 36f57e9fe) — 8 commits replayed, 0 skipped, no conflict
6d16d7b9c 0490304c0 ffae2762a f5e34cb2e afb64de1c 83e039c2e 36f57e9fe 5869fa4fd (the last, the S6/S7 zero-divide rows, arrived after the brief). Files: src/pl-arith.jl,
src/pl-dict.jl, test/core_lang/test_arith_leftrows6.jl, test_dict_resort_leftrows6.jl, manifest, evidence/LEFTROWS6, tools/mutants/LEFTROWS6.py. Checks clean.

## Lane 7a: wip/lane-claproc (tip 867ba9178) — 5 commits replayed, 0 skipped, ONE CONFLICT (resolved)
420684a77 (conflict) 7a07c9710 696d46fa9 8e5285a47 867ba9178. Files: src/pl-proc.jl, src/pl-trace.jl, test/core_lang/test_set_max_len.jl,
test_util_clause_no.jl, manifest, evidence/CLAPROC2, tools/mutants/CLAPROC2.py and CLAPROC2U.py.
- CONFLICT in 420684a77 (`set_max_len`, pl-trace.c): lane leftrows5 (5a3a9d7da, in this stack) and lane claproc BOTH ported `set_max_len` with a
  different body (leftrows5: `len = ncodeunits(s)`; claproc: strlen = bytes before the first NUL). Same signature, same `# PORT:` marker, same manifest row
  `(LK.set_max_len, Tuple{Base.RefValue{Cint}, String}, false)`. Resolution: ONE definition, claproc's (it equals leftrows5's on every NUL-free string, and
  leftrows5's own test rows in test_notrace_swipl.jl:404-420 hold none with a NUL, so they pass on either; claproc's CLAPROC2.py mutant `old` strings and
  its NUL rows in test_set_max_len.jl need its text). leftrows5's four-row manifest block (portPrompt, set_max_len, initTracer, suspendTrace) kept, claproc's
  duplicate row dropped; claproc's header line "Since CLAPROC2: set_max_len" kept. Cost: the leftrows5 DIVERGES comment for set_max_len is gone (claproc's
  DIVERGES replaces it). The commit message still reads "manifest row, inventory counts" although its manifest/inventory parts are not in the replay.
  The Julia gate must confirm: both test_notrace_swipl.jl and test_set_max_len.jl pass, the manifest holds the row once.
- docs/port_inventory.md: claproc's 696d46fa9 raised the two pl-util.c rows (0 -> 3 ported); DROPPED here (base version restored in the DOC commit
  below), `warm.sh inventory` regenerates it.

## Lane 7b: wip/lane-leftrows9 (tip be4e64807, stacked on claproc 867ba9178) — 6 commits replayed, 5 already in the stack (claproc) + 1 skipped by hand
Replayed: 9512f54ce bf5ca032b c4266de62 547a3df3e 90f3c9c6b be4e64807. Skipped: the five claproc commits (7a07c9710 696d46fa9 8e5285a47 867ba9178 by patch-id; 420684a77 is the
conflict-resolved one of lane 7a: `git cherry` shows it "+" because the resolution changed its patch-id, picking it again conflicted the same way, so it was
cancelled with `git cherry-pick` and left out: its content is already in the stack).
- ONE conflict: bf5ca032b in docs/port_inventory.md (hand/generated counts) -> base version kept (`git checkout HEAD -- docs/port_inventory.md`). The other
  replayed commits of the lane also moved the pl-copyterm.c and pl-index.c rows of docs/port_inventory.md (41/20 -> 45/24, 111/34 -> 114/37, and the
  matching second-table rows): reverted to the stack's version in the DOC commit below; `warm.sh inventory` regenerates.
- Files: src/pl-copyterm.jl, src/pl-index.jl, src/pl-modul.jl, src/pl-proc.jl (also claproc's pl-util.c rows; merged), test/core_lang/test_index_delete_clause.jl,
  test_util_predicate_name.jl, manifest, evidence/LEFTROWS9 (state + `test_index_delete_clause.jl.draft`), tools/mutants/LEFTROWS9.py, CLAPROC2U.py (extended).
- Checks: no markers, `git diff --check` clean, no duplicate rows/definitions; the block-delta check differs only for the two claproc test files, which the
  lane tip contains but the base already had (an artifact of the check, not of the merge).

## Final state / what the gate step must run
Branch wip/stack-lanes1 = stack-l78 (stack-c1 + leftrows8 + leftrows7 to 6ab645a2c + uint64 cvt rows) + claB2 (4) + leftrows2 (4) + leftrows3 (8) +
leftrows4 (9) + leftrows5 (9) + leftrows6 (8) + claproc (5, one resolved conflict) + leftrows9 (6), each lane followed by its DOC progress commit.
No Julia was run. Gate step, in order:
1. `tools/warm.sh fmt`, then `tools/warm.sh inventory` (regenerates docs/port_inventory.md and the counts we dropped), then `tools/warm.sh check` (the Pkg.test-way run
   included); the pin/floor files the checks name (PORT counts, manifest row count, boot-image pin) move with the rows of 8 lanes: update them from the check's output.
2. Per-file runs on all three term types, one at a time, EVERY changed or new test file of the stack: the five of STACK-L78 (test_fli_left8_wb, test_error_rows,
   test_gvar_destroy, test_os_rows, test_ressymbol_rows) plus test/core_lang/test_atom_api_swipl.jl, test_fli_cla_wb.jl, test_lb7_swipl.jl (claB2),
   test/core_text/test_os_string_utf8.jl (leftrows2), test/core_text/test_code_class_swipl.jl (leftrows3), test/core_lang/test_gmp.jl, test_setup_signals.jl
   (leftrows4), test_g1c_wiring_swipl.jl, test_meta_predicate_swipl.jl, test_notrace_swipl.jl, test/core_text/test_atom_text_swipl.jl, test/db/test_boot_image_swipl.jl,
   test/foreign/test_exceptions_swipl.jl, test_query.jl (leftrows5), test_arith_leftrows6.jl, test_dict_resort_leftrows6.jl (leftrows6), test_set_max_len.jl,
   test_util_clause_no.jl (claproc), test_index_delete_clause.jl, test_util_predicate_name.jl (leftrows9); then test/test_type_discipline.jl.
   Use `git diff --name-only wip/stack-c1 HEAD -- test` for the exact list.
3. `tools/pkgtest_way.sh <file>` for each changed test file, one at a time.
4. Mutant lists to push at the WIP SHA (TARGETS must exist): LEFTROWS8, LEFTROWS7, LEFTROWS2..6, LEFTROWS9, CLAPROC2, CLAPROC2U (every `old` string must still occur once
   after fmt: `set_max_len` text in CLAPROC2.py is the claproc one, which is the one in the file). TARGETS per D-0238: lanes 3/4/5/9 share pl-setup.jl, pl-index.jl,
   pl-trace.jl: add the other lane's test files for mutants of the shared functions.
5. The scan, then gate/ and mutants/ at the SAME SHA.
Daemons: this agent started and used no daemon and no Julia process.

## Second pass (agent stackall2): lanes added after the first final state above
### Lane 1b: wip/lane-claB2 (tip 0f23c05e6) — 2 commits replayed (e49ce4154, 0f23c05e6), 0 skipped, no conflict
Files: evidence/CLAB2/state.md, tools/mutants/CLAB2.py, tools/mutants/LandA2.py, test/core_lang/test_fli_cla_wb.jl, test_lb7_swipl.jl. Checks (block-opener delta, diff --check,
no markers, no duplicate definition/PORT/manifest row/testset): clean. The two test files are changed: all three term types at the gate.
### Lane 2b: wip/lane-leftrows2 (tip b6a6a934c) — 1 commit replayed (b6a6a934c), 0 skipped, no conflict
Files: test/core_text/test_os_string_utf8.jl, tools/mutants/LEFTROWS2.py. Checks clean (the test file is changed: three term types at the gate).
### Lane 3b: wip/lane-leftrows7 (tip 0905ebf82, above 6ab645a2c) — 7 commits replayed, 0 skipped, NO textual conflict
8c9de4713 dafb1f72a 7f8df5d81 933990e0c a0706c3c3 e9b39e262 0905ebf82 (replay SHAs: `git log --grep 'cherry picked from commit <sha>'`).
Files: src/os/pl-os.jl, src/pl-global.jl, src/pl-setup.jl, test/static_analysis_manifest.jl, test/core_lang/test_os_dir_cache.jl (new), evidence/LEFTROWS7/state.md,
tools/mutants/LEFTROWS7D.py. The three auto-merged files (pl-global.jl, pl-setup.jl, manifest) were verified by hand, not only by the git merge:
- struct `PL_global_data{T}` (src/pl-global.jl) has 83 fields; the positional constructor in `setupProlog` (src/pl-setup.jl:721) has 83 arguments (script
  counts both from the files; for the 56 arguments with a `# name` comment the name equals the field in the same position, the three others differ only in
  `files.x` vs `files_x`); `os_dir_table` sits right after `os_temp_counter` in both. Other constructor sites: none (tests use `PL_global_data{T}()`,
  the template copy `copy_global_data` is @generated from the fields, default policy `:deep`; `canonical_dir` holds Strings and UInts).
- `git diff wip/lane-leftrows7 HEAD` on src/os/pl-os.jl, test_os_dir_cache.jl, LEFTROWS7D.py, evidence/LEFTROWS7/state.md: empty; on pl-global.jl: only leftrows5's three
  `debugstatus_*` fields (a lane already in the stack).
- block-opener delta per changed .jl file equals the lane's; `git diff --check` clean; no markers; no duplicate definition / PORT marker / manifest row.
Gate: test_os_dir_cache.jl is NEW (all three term types, pkgtest_way) and test_gd_template.jl (template copy over the new field) should be run too; mutant list
LEFTROWS7D joins LEFTROWS7 (every `old` string must occur once after fmt).

## Third pass (agent stackall3): lane wip/lane-leftrows10 (tip 4aaba4009, started on claB2's old tip bfc946978; 17 own commits, none already in the stack)
### Batch (a): pl-prims + pl-init commits — 7 replayed (e21079131 9ef20dd64 529c15d46 772229c01 78baec46c b9afaabf7 7aab50a80), 0 skipped, NO conflict
Files: src/pl-prims.jl, src/pl-init.jl, test/core_lang/test_lb7_swipl.jl (changed: three term types + pkgtest_way at the gate), test/core_lang/test_walks_cells.jl
(changed: same), test/static_analysis_manifest.jl, evidence/LEFTROWS10/state.md (new), tools/mutants/LEFTROWS10.py (new). Checks: block-opener delta head vs 83349d92d equals
lane delta for all five .jl files; `git diff --check` clean; no markers; no duplicate definition/PORT marker/manifest row/testset (per file and across src/*.jl for the 12 added
function names and 26 added PORT lines); PL_global_data 83 fields = 83 constructor arguments (src/pl-setup.jl:721). docs/port_inventory.md: untouched by the batch.
### Batch (b): pl-atom / pl-fli / pl-prims marker commits — 10 replayed (30dace5e4 d7278105d c435c62cf 2bf1dd9f4 142b85798 7028da394 2cf22c456 f7f53259c 150bbf738 4aaba4009), 0 skipped, NO conflict
(pl-fli.jl and the manifest auto-merged; replay SHAs: `git log --grep 'cherry picked from commit <sha>'`.) Files added to batch (a)'s: src/pl-atom.jl, src/pl-fli.jl,
test/core_lang/test_atom_api_swipl.jl (changed: three term types + pkgtest_way). Checks as for (a), all clean: block-opener delta equals the lane's for the eight changed .jl files,
diff --check, no markers, no duplicates (24 added function names, 51 added PORT lines across src), PL_global_data 83 fields = 83 constructor arguments. Against the lane tip
4aaba4009: src/pl-atom.jl, src/pl-init.jl, tools/mutants/LEFTROWS10.py, evidence/LEFTROWS10/state.md, test_walks_cells.jl identical; the differences in src/pl-fli.jl,
src/pl-prims.jl (qp_statistics UsedMemory/FreeMemory) and the manifest are only the other lanes' rows/edits (the three removed manifest lines are other lanes' rows
rewritten with additions; each row still occurs once). docs/port_inventory.md: untouched by the lane's replayed commits, base version kept; `warm.sh inventory` regenerates at the gate.
Lane replay final: 17 commits (7 + 10), plus two DOC progress commits. Not in this stack: thread lanes, leftrows11, leftrows12, claB.
Gate additions for lane 10: mutant list LEFTROWS10 (I1-I31, A1-A4, C1-C18, D1-D4, E1-E15; every `old` string once after fmt; TARGETS must cover test_lb7_swipl.jl,
test_walks_cells.jl, test_atom_api_swipl.jl); test files changed by this lane: test_lb7_swipl.jl, test_walks_cells.jl, test_atom_api_swipl.jl (all three term types, pkgtest_way, one at a time).
The lane's code is marked NOT RUN / UNTESTED in its commits: the gate's `check` and per-file runs are its first execution; `claimAtomSlot` changes `reserveAtom` (live path), so test_atom_*
and the wider atom tests matter. Two of lane 10's files (test_lb7_swipl.jl, test_atom_api_swipl.jl) are also edited by claB2 (lane 1/1b): both sets of testsets must be present once.

## Fourth pass (agent stackall4): lane wip/lane-leftrows11 (tip 1fd9470fa, base ec694e9b4 = stack-c1)
7 own commits replayed with `cherry-pick -x`, 0 skipped (`git cherry` showed all seven "+", none in the stack), NO conflict:
292a87a6c ebc71b0f4 210e26445 91af5c6b1 42e964c15 caeb52133 1fd9470fa (replay SHAs: `git log --grep 'cherry picked from commit <sha>'`;
39d93c8bf 366943f58 534f0c5e3 c436e4c28 187ec523d 6e58ab35d a06f1eac2).
Files: src/os/pl-file.jl (+237), src/os/pl-prologflag.jl (2 markers), src/pl-prof.jl (note 6), test/core_lang/test_file_leftrows11.jl (NEW, 312 lines),
test/static_analysis_manifest.jl (+15 rows: PL_get_stream, tryGetStream, closeFiles, file_name_to_atom, get_nonblank, pl_get1_va, pl_get2_va, size_stream,
pl_size_stream2_va, sys_io_stream, readLine, write_stream_ref, acquire_stream_ref, save_stream_ref, load_stream_ref), evidence/LEFTROWS11/state.md,
tools/mutants/LEFTROWS11.py (35 mutants). docs/port_inventory.md: not touched by the lane (the lane left inventory to the gate).
Checks (script, python3 -I): block-opener delta HEAD vs 353040d02 equals the lane's vs ec694e9b4 for all five .jl files (-1, 0, 0, -9 (new test file), 0);
`git diff --check` clean; no conflict markers; the 14 added functions each defined once across src/*.jl src/os/*.jl; the 17 added `# PORT:` lines occur once
(two substring hits are `PL_get_stream_from_blob` / `size_stream as pl_size_stream2_va`, different markers); no duplicate manifest row; no duplicate @testset name in the new
test file. PL_global_data untouched (no field change; 83 fields as before).
Gate additions for lane 11:
- Per-file x3 term types for test/core_lang/test_file_leftrows11.jl (NEW), then `tools/pkgtest_way.sh test/core_lang/test_file_leftrows11.jl`; test/test_type_discipline.jl.
- Mutant list LEFTROWS11 (tools/mutants/LEFTROWS11.py): every `old` string once after fmt; TARGETS must exist and (D-0238) cover every test that exercises src/os/pl-file.jl
  (the lane's own file plus the stream/IO tests that call the touched paths: get/1,2, readLine, closeFiles, tryGetStream, sys_io_stream; check the file's existing
  stream tests, e.g. test_file_*, test_stream_*).
- `tools/warm.sh fmt`, `tools/warm.sh inventory` (regenerates pl-file.c, pl-prof.c rows), `tools/warm.sh check` (Pkg.test-way included).
- The lane's code is NOT RUN: the gate's check and per-file run are its first execution; its state file lists "rows most likely to fail first".
- AllocCheck booleans of the 15 new manifest rows are guesses (all `false`): the static-analysis step of `check` may need them flipped.
- The lane's state notes `closeFiles`/blob hooks touch stream teardown: the wider stream tests matter at the gate.
Daemons: this agent started and used no daemon and no Julia process.

## Fifth pass (agent stackall5): lane wip/lane-leftrows12 (tip fc55c1656, base ec694e9b4 = stack-c1)
11 own commits (the brief said 10) replayed with `cherry-pick -x`, 0 skipped (`git cherry` showed all eleven "+", none in the stack), NO conflict
(test/static_analysis_manifest.jl and src/pl-prims.jl auto-merged): 9621228bf b3c111e3d f9892ab67 c71e34b52 1a3233de8 ffc181354 b10250067 0f571ed38 acf083502 dafe726c7 fc55c1656
(replay SHAs: 910b5b5c5 6347a8f10 685e4392d 7b06b7d6d cbf023849 cc09417c0 79cd7f476 49ba537b7 ffaff2dbb 2e1893708 433e2934d; stack HEAD before: 37d202045).
Files: src/pl-trie.jl (extern_indirect_no_shift), src/pl-funct.jl (functor_space) + src/pl-prims.jl (statistics(functor_space, X) reads it; non-zero answer is the
accepted ruling), src/pl-write.jl ($needs_quotes/1, $put_quoted/4, unregistered), src/pl-zip.jl (Sseek_zip_entry), src/os/pl-glob.jl (sort_expand, compareBagEntries markers),
src/pl-bisim.jl (cmp_leaf_r), test/core_lang/test_leftrows12.jl (NEW, 276 lines), test/static_analysis_manifest.jl (+9 rows), evidence/LEFTROWS12/state.md,
tools/mutants/LEFTROWS12.py (29 mutants). docs/port_inventory.md and docs/architecture.md: not touched by the lane (diff stack vs 37d202045 over docs/ is empty).
Checks (script in the agent scratchpad, python3 -I): block-opener-minus-end delta per changed .jl file, lane (ec694e9b4..tip) vs stack (37d202045..HEAD): 0 = 0 for all nine
files; the +/- lines of each of the eleven changed files are byte-identical between the two diffs; `git diff --check` clean; no conflict markers in the added lines;
the 10 added functions (compareBagEntries sort_expand cmp_leaf_r functor_space extern_indirect_no_shift needs_quotes pl_needs_quotes1_va put_quoted_codes
pl_put_quoted_codes4_va Sseek_zip_entry) each defined once across src/*.jl src/os/*.jl; the 11 added `# PORT:` lines each occur once (the two count-2 hits are the
substring `needs_quotes` / `put_quoted_codes` inside the `... as pl_..._va` marker); the 9 manifest rows each once; no duplicate @testset name in the new test file.
No struct touched: PL_global_data fields unchanged (83 = 83 constructor arguments).
Gate additions for lane 12:
- `tools/warm.sh fmt` FIRST (the lane's lines are long: the commits were never formatted), then the other items.
- Per-file x3 term types for test/core_lang/test_leftrows12.jl (NEW), then `tools/pkgtest_way.sh test/core_lang/test_leftrows12.jl`; test/test_type_discipline.jl.
- Neighbour tests (D-0238, files that exercise the touched code), per-file x3: test_trie_swipl, test_sys_swipl, test_gc_stats_swipl (statistics), test_lb2b_swipl,
  test_expand_user_swipl (pl-glob), test_bisim_swipl (pl-bisim).
- Mutant list tools/mutants/LEFTROWS12.py: every `old` string once after fmt (fmt may reflow the long lines); TARGETS must exist and cover those neighbour files too
  (the lane's own TARGETS were set per D-0238; re-check after the stack's other lanes).
- `tools/warm.sh inventory` (regenerates the pl-indirect.c, pl-funct.c, pl-write.c, pl-zip.c, pl-glob.c, pl-bisim.c rows), then `tools/warm.sh check` (Pkg.test-way included).
- The lane's code is NOT RUN: the gate's check and per-file run are its first execution; its state file lists the rows most likely to fail first. The AllocCheck booleans
  of the 9 new manifest rows are the lane's guesses.
Daemons: this agent started and used no daemon and no Julia process.

## Sixth pass (agent stackall6): lane wip/lane-leftrows12, the 10 commits after fc55c1656 (lane tip 564e3b571)
10 commits replayed with `cherry-pick -x`, 0 skipped (`git cherry` showed all ten "+"; no `cherry picked from` trailer for any of them in the stack), NO conflict
(test/static_analysis_manifest.jl and src/pl-string.jl auto-merged): 944e30da0 d39d6afd3 ca394d2a6 1c813ded9 c3f5c57dc 04731ea6d 3dd0895fa 0c8dad80e 37e5e7bcd 564e3b571
(replay SHAs: 638e89abb 8a8b0f4cc 67ff5348e a22d80fe5 c33db0a00 f10fca289 0c63e58d9 ed6f38aab 210548ab9 78cb0398b; stack HEAD before: 9811f1148). All ten carry the
`Co-Authored-By: Claude Sonnet 5.5` trailer. The absence-claim hook did not block a commit.
Files: src/pl-funct.jl (+pl_current_functor_va), src/pl-pro.jl (+pl_call_no_catch1_va, pl_can_yield0_va), src/pl-string.jl and src/os/pl-locale.jl (header notes only),
test/core_lang/test_leftrows12.jl (+144: cmp_leaf_r, pl-pro and pl_current_functor testsets, helper `_l12_cf`), test/static_analysis_manifest.jl (+3 rows),
tools/mutants/LEFTROWS12.py (now 43 mutants: B1, N1-N7, CF1-CF6 added), evidence/LEFTROWS12/state.md. docs/, src/pl-global.jl, src/pl-setup.jl: not touched.
Checks (python3 -I script in the agent scratchpad): the +/- lines of each of the eight changed files are byte-identical between the lane diff (fc55c1656..tip) and the stack
diff (9811f1148..HEAD); block-opener-minus-end delta lane = stack = 0 for the six .jl files; `git diff --check` clean; no conflict markers; the 3 added src functions and
the test helper each defined once across src/*.jl src/os/*.jl (and the test file); the 3 added `# PORT:` lines once; the 3 manifest rows once each; no duplicate @testset
name in test_leftrows12.jl (10 testsets). No struct touched: PL_global_data fields unchanged (83 = 83 constructor arguments).
Gate additions (on top of the Fifth pass's lane-12 list):
- test/core_lang/test_leftrows12.jl is now bigger: per-file x3 term types and `tools/pkgtest_way.sh` on the final file. Rows likely to fail first (evidence/LEFTROWS12/state.md,
  "THIRD AGENT" section): (i) `ld.debugstatus_debugging = true` before `throw/1` in the `$call_no_catch` row; (ii) `PL_open_query` with `PL_Q_ALLOW_YIELD` on a 0-arity user
  predicate (`$can_yield`); (iii) the `callProlog` lTop assertion; the cmp_leaf_r row reading `valPtr(ld.slots[t+1]) + 1..4` (needs a gstack compound word); the
  pl_current_functor rows (`_l12_cf` slot arithmetic, unregistered port, `lk_expr_fx` defined in the testset).
- Neighbour tests added: test/core_lang/test_top1_pro.jl (TARGETS of N1-N7) and test/core_lang/test_bisim_swipl.jl (TARGETS of B1), per-file x3, to the Fifth pass's list.
- tools/mutants/LEFTROWS12.py: 43 mutants now (29 before); every `old` string once after fmt; CF1-CF6 TARGETS = test_leftrows12.jl only (unregistered port).
- Manifest rows (pl_call_no_catch1_va, pl_can_yield0_va, pl_current_functor_va): AllocCheck booleans are `false` guesses; `warm.sh inventory` regenerates the pl-pro.c / pl-funct.c rows.
Daemons: this agent started and used no daemon and no Julia process.

## Seventh pass (agent stackall7): lane wip/lane-leftrows13 (tip cc1100d9a, base ec694e9b4 = stack-c1)
6 own commits replayed with `cherry-pick -x`, 0 skipped (`git cherry` showed all six "+", none in the stack), NO conflict (test/static_analysis_manifest.jl auto-merged):
4dd446839 4585ab9e8 2cf3a2243 3190e2229 b7adae5dc cc1100d9a (replay SHAs: 69e6fb39d 7da3ad70d be7c9ad58 b3f81eda3 314976c76 b29991228; stack HEAD before: 6cde72459).
All six carry the `Co-Authored-By: Claude Sonnet 5.5` trailer; the absence-claim hook did not block a commit.
Files: src/pl-srcfile.jl (+175: destroySourceFile!, clearSourceAdmin, cleanupSourceFiles!, freeList!, LOCKSRCFILE/UNLOCKSRCFILE, ...), src/pl-incl.jl (`SF_MAGIC_DESTROYING`),
src/pl-qlf.jl (+126: qlfPutInt64/Int32/Double, PL_qlf_put_*, PL_qlf_get_atom, qlfCleanup, mp_cpsign, mpz_hdr_size), test/static_analysis_manifest.jl (+24 rows),
test/core_lang/test_srcfile_qlf_leftrows13.jl (NEW, 415 lines, 17 testsets), tools/mutants/LEFTROWS13.py (NEW, 61 mutants), evidence/LEFTROWS13/state.md.
docs/ not touched. src/pl-qlf.jl: the stack carries NO cla-qlf (stack-cla1 is separate); lane 13 only adds to pl-qlf.jl, the auto-merge touched nothing else there.
Checks (python3 -I scripts in the agent scratchpad sa7/): the +/- lines of each of the seven changed files are byte-identical between the lane diff (ec694e9b4..cc1100d9a)
and the stack diff (6cde72459..HEAD); block-opener-minus-end delta lane = stack for the four .jl files and the new test file (0, 0, 0, 0, -3); `git diff --check` clean;
no conflict markers in the added lines; the 20 added src functions (plus the one-line `mp_cpsign`, `zigzag_encode`, `mpz_hdr_size` forms) each defined once across
src/*.jl src/os/*.jl; the 23 added `# PORT:` lines once each; the 24 manifest rows once each; no duplicate @testset name in the new test file. No struct touched
(PL_global_data fields unchanged; pl-global.jl and pl-setup.jl not touched by the lane).
Gate additions for lane 13:
- `tools/warm.sh fmt` first (the lane's code was never formatted: the lane's state says "aligned comments"), then `warm.sh inventory` (pl-srcfile.c / pl-qlf.c rows; docs untouched here), `warm.sh check`.
- Per-file x3 term types for test/core_lang/test_srcfile_qlf_leftrows13.jl (NEW), then `tools/pkgtest_way.sh test/core_lang/test_srcfile_qlf_leftrows13.jl`; test/test_type_discipline.jl.
- Neighbour tests (D-0238): the lane changed `registerSourceFile!`/`indexToSourceFile`: test/db/test_source_file_swipl.jl and every test that consults a file, per-file x3.
- Mutant list tools/mutants/LEFTROWS13.py: 61 mutants, every `old` string once after fmt; TARGETS must exist and cover test_source_file_swipl.jl for the pl-srcfile.jl mutants.
- Rows likely to fail first (evidence/LEFTROWS13/state.md): (i) `clearSourceAdmin`: `lookupProcedure(... "$clear_source_admin" ...)` creates an undefined procedure on a bare boot;
  `PL_call_predicate` then raises, the test must `PL_clear_exception` after the false row; (ii) `registerSourceFile!` loop over `files_array[index].magic` from `no_hole_before`;
  (iii) `LK.freeList!` has two manifest rows (Vector{PR}, Vector{module_t{T}}); (iv) AllocCheck booleans of the 24 rows are all `false` guesses; (v) `PL_qlf_put_atom`: its
  `return true` is dead code (field typed Nothing), a JET row check is named in the lane's state; (vi) `mpz_hdr_size` assumes 8-byte limbs.
- The lane's code is NOT RUN: the gate's check and per-file run are its first execution.
- Open questions carried from the lane's state (for the dispatcher): pl-srcfile.c / pl-qlf.c rows ported on wip/d387 (old marker form) are still LEFT in PORT_QUEUE.md; `releaseSourceFile`
  does not yet call `destroySourceFile!` + `clearSourceAdmin` (would change test_source_file_swipl.jl's pinned answers; lane recommends doing it on the d387 line). The `$qlf_*` refusal shells
  and `PL_qlf_get_int64/int32/double` (need qlfGetInt64/32/Double, only on d387) stay out of this stack.
Daemons: this agent started and used no daemon and no Julia process.

## Eighth pass (agent stackall8): fast-forward of lane wip/lane-leftrows16, replay of lane wip/lane-leftrows15
### Lane 16: wip/lane-leftrows16 (tip 43dd89298) — FAST-FORWARD from f4e4e45db (verified `git merge-base --is-ancestor`), 7 commits, no cherry-pick
c3d481bff 6246b9094 5f89a2db2 f38540204 1d3069891 4088cbca7 43dd89298 (the lane's own SHAs are the stack's; no replay SHA).
Files: src/pl-modul.jl (+53: cleanupModules!, empty_module, unallocModuleSymbol), src/pl-init.jl (+105: getVarFromStream, loadStateOptions, findRelHome, PL_set_resource_db_mem,
`# PORT: pl-init.c warning`), test/static_analysis_manifest.jl (+7 rows), test/core_lang/test_leftrows16.jl (NEW, 195 lines), tools/mutants/LEFTROWS16.py (NEW), evidence/LEFTROWS16/state.md (NEW).
Checks (python3 -I script in the agent scratchpad sa8/chk.py): `git diff --check f4e4e45db..HEAD` clean; no conflict markers; the 7 added functions each defined once across
src/*.jl src/os/*.jl; the 8 added `# PORT:` lines once each; no duplicate manifest row; block-opener-minus-end delta unchanged (the lane's diff IS the stack diff here: +/- lines identical).
### Lane 15: wip/lane-leftrows15 (tip 88ec14a25, base ec694e9b4 = stack-c1) — 8 commits replayed with `cherry-pick -x`, 0 skipped (`git cherry` showed all eight "+"), NO conflict
(src/pl-index.jl, src/pl-proc.jl, src/pl-dict.jl, src/pl-fli.jl and test/static_analysis_manifest.jl auto-merged; stack HEAD before: 43dd89298).
Lane SHA -> replay SHA: 6bbe6d25e -> 6d819cde0; f2aaada5c -> a24d4d93f; 0b70f231e -> 39f1e86a8; 4a9bfbc8e -> 6b4696676; fdcb738e4 -> f1a5ea999; ec28e5727 -> 231db9c59;
0dec91a4e -> 3bbc464bf; 88ec14a25 -> d540ec033. All eight carry the `Co-Authored-By: Claude Sonnet 5.5` trailer; the absence-claim hook did not block a commit.
Files: src/pl-proc.jl (+130: pl_set_candidate_indexes2_va, init_dict_keys, put_args, put_hints, pl_candidate_indexes3_va; unregistered), src/pl-index.jl (sort_indexes! + the call in
set_candidate_indexes!: CHANGED BEHAVIOUR of an existing function), src/pl-dict.jl (PL_put_dict), src/pl-fli.jl (PL_put_bool), test/static_analysis_manifest.jl (+8 rows),
test/db/test_index_leftrows15.jl (NEW, 419 lines), test/foreign/test_put_dict_leftrows15.jl (NEW, 186 lines), tools/mutants/LEFTROWS15.py (NEW), evidence/LEFTROWS15/state.md (NEW).
docs/ not touched. No struct touched (PL_global_data unchanged).
Checks (script sa8/chk.py): +/- lines of each of the nine changed files byte-identical between the lane diff (ec694e9b4..88ec14a25) and the stack diff (43dd89298..HEAD); block-opener-minus-end
delta lane = stack for every file; `git diff --check` clean; no conflict markers; the 8 added functions (PL_put_bool PL_put_dict init_dict_keys pl_candidate_indexes3_va
pl_set_candidate_indexes2_va put_args put_hints sort_indexes!) each defined once across src/*.jl src/os/*.jl; the 8 added `# PORT:` lines once each; no duplicate manifest row.
No two lanes ported the same function (leftrows16 vs leftrows15 have no overlap); no body conflict, so no question of that kind.
Gate additions (on top of the earlier lists):
- `tools/warm.sh fmt` first (aligned comments in pl-init.jl, pl-proc.jl, the manifest), then `warm.sh inventory` (pl-modul.c, pl-init.c, pl-index.c, pl-fli.c, pl-dict.c rows), `warm.sh check` (Pkg.test-way included).
- Per-file x3 term types, one at a time: test/core_lang/test_leftrows16.jl (NEW), test/db/test_index_leftrows15.jl (NEW), test/foreign/test_put_dict_leftrows15.jl (NEW), then
  test/db/test_jit.jl and test/db/test_index_swipl.jl (`sort_indexes!` now runs inside `set_candidate_indexes!`: the `indexed` lists of the JIT tests must not change; neighbours reaching it:
  test_index_argv.jl, test_reload_blocks_swipl.jl, test/core_lang/test_tagged_ints.jl); test/test_type_discipline.jl; `tools/pkgtest_way.sh <file>` for each of the three new files, one at a time.
- Mutant lists LEFTROWS15 (S1-S6, P1-P10, B1, B2, D1-D8, C1-C21; TARGETS: its two test files, S1-S6 also test_jit.jl and test_index_swipl.jl) and LEFTROWS16 (M1-M7, I1-I13; I13 equivalent);
  every `old` string once after fmt.
- Rows likely to fail first (lane states, NOT RUN): lane 16: (i) `cleanupModules!` rows (`ld.modules_source = a.index` assumes a plain Int field; a second `setupProlog` of the same term type in one process);
  (ii) `_l16_vars` over `Sopen_string` (Sgetc may need a lock); (iii) `findRelHome` boundary row `fits(PATH_MAX-23, 20)`; (iv) `PL_set_resource_db_mem` dead-code under JET.
  Lane 15: (i) test_index_leftrows15 `putSlotValue!(ld, a + 1, term, pvm)` slot arithmetic, c/3 speedups and order, `fixed_indexes` initial false; (ii) `pl_set_candidate_indexes2_va` control_t type;
  (iii) PL_put_dict: `_PL_get_arg` / `PL_get_name_arity` on a dict, Mark/Undo!/DiscardMark pairing, the duplicate-key row; (iv) the `$candidate_indexes` rows (`_lr_cand` term references, dict layout
  dict(Tag, V1, K1, ...), Float32 speedups at atol 1e-4); (v) the manifest AllocCheck booleans of both lanes (15 new rows, all `false` guesses).
Daemons: this agent started and used no daemon and no Julia process.

## Second pass (agent stackall2): lanes added after the first final state above
### Lane 1b: wip/lane-claB2 (tip 0f23c05e6) — 2 commits replayed (e49ce4154, 0f23c05e6), 0 skipped, no conflict
Files: evidence/CLAB2/state.md, tools/mutants/CLAB2.py, tools/mutants/LandA2.py, test/core_lang/test_fli_cla_wb.jl, test_lb7_swipl.jl. Checks (block-opener delta, diff --check,
no markers, no duplicate definition/PORT/manifest row/testset): clean. The two test files are edited: all three term types at the gate.
