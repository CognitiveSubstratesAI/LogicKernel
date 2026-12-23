# MARK2 handoff (lane clone ~/code/lk-lane-wam1, branch wip/wam1 over f94693d45). Edit-only: no Julia run, nothing pushed.

Done: 12 names marked (table.md), 3 refused (table.md), initPrologLocalData left to SETUP1. Dedup over all `wip/*` refs in one pass.
The checker needs a definition after each marker, so the work is not comment-only: nine one-line `fis*` functions, `mergeSeq`/`mergeStep`
(called by `initVMIMerge`) and `setContextModule__!` (called by `setContextModule!`) were extracted from code that already did the work.
Manifest rows added in test/static_analysis_manifest.jl (`true`, reference type): 9 fis* after `_type_test`, `setContextModule__!`
before `setContextModule!`, `mergeSeq`/`mergeStep` before `initVMIMerge`.

Risk spots for the first Julia run (read, not run):
1. `_type_test` now makes nine calls where it had inline branches: the `true` (allocation-free) row for it and for each `fis*` assumes inlining.
2. `mergeSeq(c2, op, ac, av)` row types `Tuple{UInt64, UInt64, Int, UInt64}`: `code` is UInt64 as in the existing `initVMIMerge` row.
3. `@inline function setContextModule__!` with a docstring above it: the def finder reads `@inline function` (macrocall branch).
No test file and no mutants: behaviour is unchanged (same expressions); the existing tests of the compiler's type tests, the merge table
(test_gc_vmi_state, test_analyse_variables_swipl) and the context module cover the code.

## GATE ORDER (the gate agent, Julia)
1. `tools/warm.sh fmt`; 2. `tools/warm.sh check` (includes the Pkg.test-way run); 3. `julia --project tools/port_check.jl --write-inventory`
(the marker count and docs/port_inventory.md rows change by 12 names); 4. per-file runs on all three term types of the test files that reach
the code (`git grep -l 'initVMIMerge\|type_tests\|setContextModule' -- test`); 5. test/test_type_discipline.jl; 6. pubscan
`bash ~/backups/lk-tools/pubscan.sh f94693d45..HEAD mark2` (0/0/0 here), then the push.
