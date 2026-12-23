# FILE8 hand-off (2026-12-11, edit-only, nothing run in Julia, nothing pushed)

Lane ~/code/lk-lane-file1, branch wip/file1, on top of 5f2297daf (FILE7).

Done:
- mutchk: `tools/mutants/FILE6.py` 42 mutants, bad 0, union==TARGETS True (log: ~/backups/lk-reports/file6_mutchk.log). No `old` string needed a fix.
- Cost rows `core_lang/test_file6_swipl.jl<TAB>3.0` added to test/pkgtest_costs.tsv (after test_file4) and test/unit_costs.tsv (core_lang block, before test_findall).
  3.0 is a GUESS; replace it with the measured cost after the first CI run.
- unit_costs.tsv carries no test_file4 row (only pkgtest_costs.tsv does): not changed here.

Left: the gate order of FILE7's handoff, item 5 (fmt, check, per-file x3 term types, pkgtest_way one file at a time, push mutants/FILE6 then gate/file6 at the same SHA).
