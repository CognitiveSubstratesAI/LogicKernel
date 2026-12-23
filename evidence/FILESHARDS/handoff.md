# FILESHARDS: the file groups, CI.yml 3 -> 6 and Evidence 2 -> 4 (audit D-1636)

Not uploaded. No Julia run, so the new testset in test/test_gate_split.jl and Blue formatting are unrun.

## shards.tsv
`predicted_table_s` is the cost table's sum under lk_file_groups (CI: all term types, pkgtest_costs.tsv;
Evidence: one term type, unit_costs.tsv). `estimated_job_s` is an ESTIMATE: CI = table x 1.27 (the one complete
group measured: job 158284979101, 4418 s for 3487 s of table), its six slow files at their measured seconds,
Julia 1 x 1.4, plus 90 s start. Evidence = table x 1.27 + 300 s start; that factor is borrowed, no Evidence
group of this list ran to its end.

## Measured, run 51243381414 (CI) and 51243381433 (Evidence) on df133a669 (test step seconds)
| job | group | files done | seconds | left | last file finished |
| 158284979101 | min 1/3 | 221 | 4418 | 0 | all ran, with test failures; job then hit 75 min |
| 158284979155 | 1 1/3 | 143 | 4441 | 78 | core_lang/test_thr_a18_swipl.jl (reference) |
| 158284978941 | min 2/3 | 46 | 4435 | 177 | core_lang/test_fli9_wb.jl |
| 158284978953 | 1 2/3 | 46 | 4441 | 177 | core_lang/test_fli9_wb.jl |
| 158284979392 | alt 1/2 | 71 | 5122 | 263 | core_lang/test_fli8_wb.jl |
| 158284979372 | alt_interned 1/2 | 71 | 5159 | 263 | core_lang/test_fli8_wb.jl |
| 158284979276 | reference 1/2 | 71 | 5162 | 263 | core_lang/test_fli8_wb.jl |

## Stands still
- core_lang/test_fli_api1_cells.jl: the next file in all five jobs of the last five rows; table cost 4 s, it held
  each job for most of its time (inferred from the order; the log lines carry no time). No split helps: that job
  still reaches the limit. With 6 groups it is in group 5, with Evidence's 4 in group 2.
- core_lang/test_debug_flag_swipl.jl (inferred): Julia min 3/3 (158284978990) and alt 2/2 (158284979083) ended
  early with exit status 4 at this point, after 36 of 224 and 46 of 334 files. The rest of those groups is unmeasured.
- test_read_term_swipl.jl: not seen. test_read_comments_swipl.jl: 1-2 s in job 158284979101.

## Slow but finishing
core_lang/test_g1c_wiring_swipl.jl 495 s (Julia min) / 647 s (Julia 1) per term type, three per CI job: the
floor of one CI group (~1950 s on Julia 1). compile/test_portable_smallint_swipl.jl is 244-368 s with 0.2 s in
pkgtest_costs.tsv.

## Margins on df133a669's list
- Evidence, 4 groups: worst estimate 65 % of 90 min free. Enough, apart from the file that stands still.
- CI, 6 groups: Julia min 42 % or more; Julia 1 has 20 % and 23 % in groups 6 and 5: SHORT of 25 % by this
  estimate. 7 groups would leave 30 % or more. Refreshing pkgtest_costs.tsv after a complete run may do the same
  at 6. The count was left at 6, as the step says.
