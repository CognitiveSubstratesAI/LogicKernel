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
