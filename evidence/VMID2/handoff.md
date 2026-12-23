# VMID2 handoff (piece D of evidence/VMIPLAN1/plan.md, second agent; wip/compplan1, edit-only, nothing run in Julia)

Forced hand-back at the 150k context cap (hook). Read evidence/VMID1/handoff.md for the upstream sites; this file says what changed since.

## Done (committed)
- e42656b9c UPSTREAM: the VMID1 src diff, reviewed line by line against swipl-devel 18168e629eab (pl-vmi.c 1926, 1995, 2227-2280,
  2380-2389, 3337-3340, 5590-5592, 5716-5718, 6840-6856; pl-wam.c 222-224, 2932-2934, 3016-3021, 3091-3094). Every site matches
  upstream order. ADDED in the review: `call_internal_det_foreign` (src/pl-wam.jl ~1003) now tests `ld.profile.active == PROF_INACTIVE`
  (pl-wam.c:760-762; its old marker said the field did not exist, which was stale); updateAlerted's DIVERGES line names the profile bit.
  Refits for that: tools/mutants/FindallAlloc.py FA1/FA3 (`UInt8('$') &&    # ...`); P3-36, TX1-E4 as VMID1 wrote them. A scan of
  EVERY tools/mutants/*.py `old` against HEAD vs the tree found no other moved text (script logic: count==1 at HEAD, !=1 now).
  mutchk: FindallAlloc 4/Sync2 8/P3 43/TX1 96/VMIPLAN1 37, all bad 0, union==TARGETS.
- No forced divergence added. S_VIRGIN keeps `prof_node_at(...)::call_node{T}` (upstream dereferences the pointer; the frame's node is
  always 0 or fresh from depart_alerted there, so the assert cannot fire unless depart_or_retry_continue's clear is mutated).
- The commit needed six absence records (hook require-verified-absence): written, with the command and result, to
  ~/code/CognitiveSubstratesAI/workflows/absence_verified/{alert_,alert_profile,alert_wakeup,int32,debugger,l1c} — UNCOMMITTED in the
  workspace repo (the dispatcher's tree); they go in with the workspace's next commit.

## Oracle (done, swipl 10.1.20, two runs byte-identical, 2026-12-12) — evidence/VMID2/
prog.pl (the program), drv.pl (the driver: `vp_run(File, Cases)`, `enc/1` = the existing `_VI_DRIVER` encoder), swipl_out.txt (26 lines:
`ok` + one line per case). Run: `LC_ALL=C swipl -q -g "vp_run('<abs>/prog.pl', [p_m1-classic,p_m1-true,p_m1-false, ..., p_m8-false,
p_after-none]),halt" <abs>/drv.pl` (options BEFORE the file: after it they are the script's argv). Cases: p_m1 backtracking (profFail,
newChoice), p_m2 det exits (exit_continue -> exit_profile), p_m3 straight recursion (`<recursive>` caller, recur not calls), p_m4
call/1 of a conjunction (i_metacall_clause node copy), p_m5 user->pm import resolved at first call (S_VIRGIN profSetHandle: the
classic row is the only one that runs S_VIRGIN), p_m6 det/1 with determinism_error=silent (exit_det_error -> exit_profile), p_m7
setup_call_cleanup (exit_watched), p_m8 with_output_to (nested query: I_EXITQUERY resumes the with_output_to node), p_after an
INACTIVE run of a first-time import (p_imp2) after the profiled rows: the data must be unchanged (targets the depart clear of prof_node).
Each line reports per PI: d(Calls, Redos, Exits, Callers, Callees) or none; callers/callees as r(Who, Calls, Redos, Exits) kept only
for `p_*`, `$c_call_prolog` and the atoms <recursive>/<spontaneous> (ticks dropped: sampling).

## Left (next agent, in order)
1. Test rows: a NEW testset in test/core_lang/test_vmiplan1_swipl.jl (do not touch `_VI_PINNED`/`_VI_CASES`): `_VP_PROGRAM` = prog.pl,
   `_VP_DRIVER` = drv.pl minus its enc part (reuse `_VI_DRIVER`), `_VP_CASES`, `_VP_PINNED` = swipl_out.txt verbatim, a live swipl
   check as the existing third testset. Kernel harness `_vp_kernel(path, cases)`: load_file!; per case open a foreign frame, one term
   ref, `putSlotValue!(ld, a + 1, _vis(g), LK.PutVarMap())`; for `none` `LK.callProlog(gd, ld, 0, a, LK.PL_Q_PASS_EXCEPTION)`; else
   mirror '$profile'/4 + activateProfiler (pl-prof.c ~549-620, 680-716): set `ld.profile.ports_control` (classic -> PROFC_CLASSIC,
   true -> PROFC_TRUE, false -> PROFC_FALSE), `LK.resetProfiler(ld)`, `ld.profile.active = LK.PROF_CPU`, `LK.updateAlerted(ld)`,
   `ld.profile.sum_ok = false` IF that field exists (check `git grep sum_ok src`; activateProfiler sets it), callProlog, then
   `active = PROF_INACTIVE` + updateAlerted (stopProfiler refuses while active). S = ok ? "true" : "false"; clear a pending
   exception (`LK.PL_clear_exception(ld)`, src/pl-fli.jl:1943) as swipl's catch/3 -> fail. Then run `vp_report(R)` in a query like
   `_vi_kernel` does and print "<g> <p> <S> " * _vi_enc(R). Guards: length == 26; some d(...) rows with Exits > 0 AND the `false`
   rows with Exits 0; at least one `none`.
2. static-analysis manifest rows (test/static_analysis_manifest.jl near 4772 `prof_node_at`): nothing new is a function except none —
   check whether `call_internal_det_foreign`/`updateAlerted` rows need no change (signatures unchanged); add nothing if so, say so.
3. Mutants (~13, VMIPLAN1.py m38..): the 12 of VMID1's list plus S_VIRGIN profSetHandle dropped. Likely EQUIVALENT in this harness
   (record, do not list as kills): I_EXITQUERY's NULL arm only (callProlog from top level has parent 0) — but m8's nested query makes the
   non-NULL arm killable; PL_open_query top profCall -> 0 shows only as the `$c_call_prolog` caller entries (kept for that reason).
   TARGETS (D-0238): test_vmiplan1_swipl.jl + all test/core_lang for the hot labels + files reading '$prof_*' (test_prof_swipl.jl/.pl).
4. DOC commit of this file + the evidence (stage all; the commit hook wants the whole tree staged).
Gate order unchanged from VMID1's handoff (fmt, check, inventory rows 195/274 by port_check, per-file x3, type discipline, pkgtest_way,
mutants/VMIPLAN1 push at the WIP SHA, gate evidence, D-0164 grep, gate push). Nothing pushed.
