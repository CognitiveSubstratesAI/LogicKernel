# S13L handoff (wip/s13k, base 544f83a42; DIAGNOSIS ONLY, no src edit made: the context cap came before the first edit)

CI data: Evidence run 50734643381, jobs 156556103857 (reference files 2/2), 156556104058 (alt_interned). Read with
`cd ~/code/CognitiveSubstratesAI && bash workflows/ci_job_log.sh <job> '<ERE>'` (the file prints "  ours ... / swipl ..." lines).

## Item 1: test/core_lang/test_vmiplan1_swipl.jl:574 (13 rows)
The 13 rows (from the job log): t_inf_su01..su08, t_inf_so01, t_inf_so02, t_inf_sv01, t_inf_sd01, t_inf_sd02.
Cause: `notrace/0`, `trace/0`, `tracing/0` are not registered. su01-su08, sd01, sd02 answer
`raised(existence_error(procedure, edinburgh:notrace/0))`: library(edinburgh) (pin library/edinburgh.pl:118-119)
`debug :- set_prolog_flag(debug,true).  nodebug :- notrace, set_prolog_flag(debug,false).` and the test's `vi_dinf` runs `debug, ..., nodebug`.
The pin registers them in pl-ext.c:140-142 (`FRG("trace",0,pl_trace,NOTRACE)`, `FRG("notrace",0,pl_notrace,NOTRACE)`, `FRG("tracing",0,pl_tracing,NOTRACE)`).
The kernel has the workers (src/pl-trace.jl:998-1015 pl_trace/pl_notrace/pl_tracing, all `f(ld)::foreign_t`) but the `foreigns` table
of src/pl-ext.jl:44-80 has no entries for them (pl-trace.jl:844 documents `$spy`/`$nospy` as UNREGISTERED for the boot-image pin step; trace/0 family was never added).
so01, so02, sv01 are a knock-on, NOT separate causes (read, not run): the first failed `nodebug` leaves debug mode ON (debugmode sets
`debugstatus_debugging`, `updateAlerted`), and the cases run in order in one database, so every later row (so*, sv*, sd*) runs in debug mode.
The unify/occurs_check logic reads equal to the pin (src/pl-wam.jl:219-236 updateAlerted = pl-wam.c:207-250; setOccursCheck pl-prologflag.jl:995 = pl-prologflag.c:735-745).
FIX (not made): in src/pl-ext.jl `foreigns`, after the `PL_extension("\$fail", 0, pl_fail, PL_FA_NOTRACE),` line (pl-ext.c:139) add
  PL_extension("trace", 0, pl_trace, PL_FA_NOTRACE),
  PL_extension("notrace", 0, pl_notrace, PL_FA_NOTRACE),
  PL_extension("tracing", 0, pl_tracing, PL_FA_NOTRACE),
(comment `# pl-ext.c:140-142`; update the DIVERGES header list of that table). `pl_garbage_collect_atoms0(ld)` is the same signature shape.
Consequences to handle in the same commit:
  * test/db/test_boot_image_swipl.jl `_BI_KERNEL_MISSING_FOREIGN`: the oracle rows `system trace/0`, `notrace/0`, `tracing/0` are foreign (test_boot_image_swipl_rows.out lines 1909, 2109, 2110, flags 01100000 = foreign+locked, which NOTRACE gives), so the missing count falls by 3. CI measured `PIN (_BI_KERNEL_MISSING_FOREIGN): 52` at this stack (file says 90, so that file is red anyway, another step); after the fix it reads 49. The dispatcher decides who sets the pin.
  * check `tools/warm.sh check` rows: pl_trace/pl_notrace/pl_tracing are already in test/static_analysis_manifest.jl:2752-2754; no new function.
  * docs/architecture.md / docs/port_inventory.md rows if the inventory generator reports a diff.
Confirm: test_vmiplan1_swipl.jl, test_thr_a9_swipl.jl, test_boot_image_swipl.jl, test_wam2b_swipl.jl on all three term types, then check.
Risk: debug/0 -> debugmode -> updateAlerted still lacks ALERT_DEBUG (pl-wam.jl:216-218 says "no code yet"); the su*/sd* pinned values (1,2,1,0,2,2,2,3 and 1,0) may then differ for a second reason: run and read the "ours/swipl" lines.

## Item 2: test/core_lang/test_lane_d_swipl.jl:1654 (5 rows): diagnosis only, not decided
Job log lines (ours vs swipl, case ids): d187 `i0` vs `i4`; d189 `i3` vs `i0`; d321 `a(ok)` vs `raised(permission_error(reposition,stream,<stream>))`;
d341 `raised(existence_error(stream,<stream>))` vs `raised(permission_error(reposition,stream,<stream>))`; d387 `a(ok)` vs `raised(syntax_error(non_nfc_atom))`.
Not read further. Next agent: open the five cases `("d187"..)`, `("d189"..)`, `("d321"..)`, `("d341"..)`, `("d387"..)` in the cases list of that file, match each to its C function
(d321/d341: reposition check, seek on a non-repositionable stream, pl-file.c / pl-stream.c; d387: NFC check of an atom, pl-read.c or pl-text.c `non_nfc_atom`; d187/d189: the i-number of the answer = a count or an enum).
d387 note: the pin build has no library(unicode) (evidence/S2/lane_d_handoff8.md finding), so check whether the pin's answer needs the kernel's `unicode_atoms` flag path.
The same log shows the file's earlier rows pass (448 passed); line 1654 is the loop `@test k == p`.

## Item 3: test/core_lang/test_break_pc_swipl.jl:111 (rows p01, p02, p03, p05): not read
CI shows only "Test Failed ... :111" (no ours/swipl lines matched). Next agent: `bash workflows/ci_job_log.sh 156556103857 'break_pc'` with a wider ERE, then read the test lines 95-115 and the kernel `$break_pc/3` (src/pl-comp.jl or pl-trace.jl).

## Item 4 (not touched): test_file2_class_a.jl, see evidence/S13K/handoff.md.

## Other reds seen in the same run (not mine, listed for the dispatcher)
test_firstboot_swipl.jl:154 (PLSOPATH key), test_zero_exports.jl:431 (allocs), test_clause_vm_swipl.jl:190 (5), test_stream2f_functions.jl:215, test_gate_split.jl:165,
test_r2_status.jl:324/621, test_smallgap5.jl:133, test_boot_image_swipl.jl:396 (pin 52).

## State
No src or test edit, no commit but this handoff. No daemon used. Nothing pushed.
