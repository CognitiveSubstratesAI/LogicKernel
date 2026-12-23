# VMID3 handoff (piece D of evidence/VMIPLAN1/plan.md, third agent; wip/compplan1, edit-only, nothing run in Julia)

Read evidence/VMID1/handoff.md (upstream sites) and evidence/VMID2/handoff.md (oracle, program) first. Base: ef113632f.

## Done (committed in the commit that carries this file)
1. TEST ROWS: a new testset pair at the END of test/core_lang/test_vmiplan1_swipl.jl (`_VI_PINNED`/`_VI_CASES` untouched):
   `_VP_PROGRAM` (= evidence/VMID2/prog.pl), `_VP_DRIVER` (= `_VI_DRIVER` + drv.pl's vp_* part), `_VP_CASES` (8 goals x classic/true/false
   + `p_after none` = 25), `_VP_PINNED` (26 lines; checked equal to evidence/VMID2/swipl_out.txt by a python compare, byte for byte),
   harness `_vp_swipl_lines`, `_vp_run_case!` (mirrors '$profile'/4 + activateProfiler: ports_control, resetProfiler, active = PROF_CPU,
   updateAlerted, sum_ok = false, callProlog, then INACTIVE + updateAlerted, PL_clear_exception on failure), `_vp_report`, `_vp_kernel`,
   `_vp_rows`; testset 1 (kernel lines == pins + guards: length 26, Exits > 0 rows, `false` rows with Exits 0, classic == true, p_after ==
   p_m8 false, one `none`, Redos 2 in p_m1, `<recursive>` edge in p_m3); testset 2 (live swipl == pins; skipped with an @info when
   swipl is not on PATH or LOGICKERNEL_NO_SWIPL=1, as the existing third testset). The harness was checked by reading against the
   source: `sum_ok` exists (src/pl-incl.jl:3048), `PROFC_CLASSIC/TRUE/FALSE` and `PROF_CPU/PROF_INACTIVE` exist, `PL_clear_exception`
   (src/pl-fli.jl:1943), `resetProfiler` refuses nothing while inactive. The lines are LONGER than 92 columns in places (long @test
   lines): `tools/warm.sh fmt` rewraps them; re-run mutchk after fmt (mutant `old` texts are in src, not the test).
2. MANIFEST CHECK (owed by VMID2): no new function came with VMID1/VMID2 (`git diff 4ce294564 HEAD -- src` adds no `function`; the
   new label `exit_profile` is inside PL_next_solution_guarded). `updateAlerted` (static_analysis_manifest.jl:1707), `newChoice` (421),
   `call_internal_det_foreign` (1824), `PL_open_query` (1963/1964), `profResumeParent`/`profFail`/`profSetHandle`/`prof_node_at`
   (4772, 4819-4824) keep their signatures: NO manifest row added. The two records `localFrame` and `choice` gained a field: a
   static-analysis row exists per method, not per field; `warm.sh check` decides.
3. MUTANTS: tools/mutants/VMIPLAN1.py m38-m51 (14), each `old` exactly once (mutchk: 51 mutants, bad 0, union==TARGETS):
   m38 updateAlerted no ALERT_PROFILE; m39 depart mask without it; m40 depart_alerted profCall dropped; m41 exit_continue never to
   exit_profile; m42 exit_det_error to next_instruction; m43 exit_profile without profResumeParent; m44 exit_watched without it; m45
   I_EXITQUERY resumes NULL; m46 I_EXITQUERY no profiler block; m47 newChoice stores 0; m48 deep_backtrack profFail dropped; m49
   i_metacall_clause stores 0; m50 depart_or_retry_continue keeps the frame's prof_node; m51 S_VIRGIN profSetHandle dropped.
   TARGETS = `PT` = test_vmiplan1_swipl.jl + test/core_lang/test_prof_swipl.jl (the only files that set `ld.profile.active`; every
   other file runs these lines with the profiler inactive, where the mutants are the identity); `PT[1:]` added to TARGETS.
   The KILL names in each id are PREDICTIONS from reading (nothing ran). The risky predictions: m50 (a stale node in a reused frame
   record: the frame pool may not reuse a record between p_m8 and p_after: if it survives, say so and decide equivalent-or-new-row
   at the battery read), m45/m46 (top-level resume to 0 is the identity: only p_m8's nested query kills), m49. Left out on purpose:
   `call_internal_det_foreign`'s `!LD->profile.active` test (no profiled case calls a `$`-named foreign predicate: a candidate for
   a row with `$` goals) and PL_open_query's top-frame profCall (visible only as the `$c_call_prolog` caller entries).
4. SIX VERIFIED-ABSENCE RECORDS, UNCOMMITTED in the WORKSPACE repo (~/code/CognitiveSubstratesAI/workflows/absence_verified/, not
   touched by this step; they go in with the workspace's next commit): `alert_`, `alert_profile`, `alert_wakeup`, `int32`,
   `debugger`, `l1c` (all present, written 2026-12-12 19:59).

## Left / gate steps owed (order of VMID1's handoff; nothing pushed, nothing run)
1. `tools/warm.sh fmt` (then mutchk again: P3-36 and VMIPLAN1 `old` texts of src lines fmt rewraps), `tools/warm.sh check` (includes the
   Pkg.test-way run).
2. `julia tools/port_check.jl --write-inventory`: rows 195 (pl-incl.h -> pl-incl.jl 318|35) and 274 (pl-vmi.c -> pl-wam.jl 273|167) are
   VMID1's GUESSES; take its numbers.
3. Per-file runs on all three term types: test/core_lang/test_vmiplan1_swipl.jl (NOTE: its header says `TERM TYPES PER CHUNK: REFERENCE`
   and pins `_VI`; the brief's rule is ALL: the file is a one-term-type harness like its pieces A-C; decide at the gate),
   test/core_lang/test_prof_swipl.jl, P3's and TX1's targets for the refit lines; test/test_type_discipline.jl;
   `tools/pkgtest_way.sh test/core_lang/test_vmiplan1_swipl.jl` (one at a time).
4. EXPECTED RISKS in the new testset (first run is the real test): a mismatch is traced to its upstream cause, not re-pinned. Candidates:
   the `<recursive>`/`$c_call_prolog` rows depend on what `PL_open_query`'s top frame charges (top profCall); `none`-case p_after
   needs `updateAlerted` untouched by the run.
5. Push `mutants/VMIPLAN1` at the WIP SHA once fmt is in, `lk_gate_evidence.sh`, D-0164 grep, then `gate/<step>` and `mutants/VMIPLAN1`
   at the same SHA; the alloc bench only with the dispatcher's go (hot-path stores listed in VMID1's handoff).
