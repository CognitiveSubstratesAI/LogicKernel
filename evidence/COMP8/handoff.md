# COMP8 handoff: stack S03 COMP-WAM closed (edit only; nothing run, nothing pushed, no daemon)

Branch `wip/s03-comp-wam`, worktree `/home/shivaji1012/code/lk-lane-s03`, base main 202366c80 (origin/main unchanged).
TIP AFTER THE REWORD: `0da9a6ba333ead4977c8495148ed64ea9a4f60b5` (117 commits over main; this handoff is the one commit on top of it: `git log -1`).
Tree of the tip before and after the message reword: `fa11cd2c6f85ec938d67298d907c56ade18b3d90` in both (checked with `git rev-parse HEAD^{tree}`).
refs/original deleted. Author and committer of all 117: Shivaji Gadde. Functions written: 0.

## Commits of this step (SHAs after the reword)
- 8c2a69236 ruling 1: grow_trail_ptr.
- a6fa4c96b ruling 2: clauseBodyContext.
- 0da9a6ba3 ruling 3: comments, test names, mutant ids and evidence notes reworded (30 files; no statement of src/ changes).

## Ruling 1: grow_trail_ptr (WAMGAP1's definition stays)
- src/pl-wam.jl: wam1's copy (the `{T}` method, `ensureGlobalSpace(ld, 0, 0, :grow_trail_ptr)`) deleted with its `# PORT:` marker and comment; one definition left (the PushPtr!/PopPtr! one, `ensureGlobalSpace(ld, 0, ALLOW_GC)`).
- test/static_analysis_manifest.jl: the `Tuple{LK.PL_local_data{T}, Int}` row deleted; the `Tuple{LD, Int}` row stays (one row).
- tools/mutants/WAM1.py: 6 rows (was 7) re-fitted to WAMGAP1's text; the "no push" row equals WAMGAP1-GT3 and is deleted. Each `old` occurs once; plan exit 0; TARGETS unchanged (test_wam1, test_wamgap1).
- test_wam1_swipl.jl: signature `(ld, cell)` is the same; no line edited. Read against WAMGAP1's body: the rows with the limit raised/at the use never reach the collector (`fits` true, no gc_force); the refused-limit row (`stacks_limit = 0`) goes through `considerGC`, whose first test `considerGarbageCollect` returns false while `ld.gc.inferences == ld.statistics.inferences` (a fresh engine), so no collection runs and the row's `length(ld.trail) == n0 + 3` and `exception_term != 0` still hold. Read, not run: the gate decides.
- OPEN for the dispatcher (not a failure): docs/g1gc_safe_points.md row pl-wam.c:1530 grow_trail_ptr says NOT-A-SAFE-POINT (by design), while WAMGAP1's body passes ALLOW_GC. Its line carries no `# G1-GC safe point:` marker, so test_g1gc_safe_points (SITE table == marked ALLOW_GC lines) does not count it; the function has no caller yet. Recommend: leave until a caller exists, then name a site and a row.

## Ruling 2: clauseBodyContext (main's `(clause)::Int` stays)
- src/pl-comp.jl: COMP3's `(gd, cl)::module_t` copy and its marker deleted; one definition and one `# PORT: pl-comp.c clauseBodyContext` marker (main's; src/pl-proc.jl:1877 calls it).
- manifest row `Tuple{GD, C}` deleted; `Tuple{C}` row stays.
- test_comp3_swipl.jl c05: 5 calls changed from `clauseBodyContext(gd, clN).index == X.index` to `clauseBodyContext(clN) == X.index` (main returns the index). Owed: this file on all three term types.
- tools/mutants/COMP3B.py: B1-B3 deleted (49 rows left), reason in the file header. tools/mutants/COMPP1.py: the 13 clauseBodyContext rows carry targets `CBC` = the old T plus test_comp3_swipl.jl (the file that now calls it, D-0238); file TARGETS = MOD3A plus test_comp3. 25 rows, unchanged otherwise.
- Checks: `python3 -I tools/mutate_ci.py plan` exit 0 for WAM1, COMP3B, COMPP1; every `old` once (checker: /tmp/claude-1000/s/999818198650/scratchpad/chkmut.py, run over all 18 mutant files of the stack: 820 rows, 0 problems, plan exit 0 also for COMP4, VMIPLAN1, WAM2, WAM2B, WAM3, WAMGAP1).

## Ruling 3: term scan
Scan = D-0164 filter (tools/githooks/dterm.sh, allowlist applied) plus the brief's list of seven status and fault words and five phrases, over the added lines of origin/main..HEAD (src, test, tools, docs, evidence) and all commit messages.
| set | D-0164 before | D-0164 after | extra words before | extra words after |
|---|---|---|---|---|
| added lines | 26 lines | 0 | 87 lines | 1 |
| commit messages | 1 | 0 | 2 | 0 |
Unique lines to edit in the added lines: 105 in 30 files (src 13 lines in 4 files, test 12 in 3, tools/mutants 8 in 6, evidence 72 in 17); all edited.
The one remaining line: evidence/CHEAPROWS/state.md, a list of upstream function names that holds one allowlisted whole token (the C function that prints a context, D-1367 item 3); left as the filter allows it.
Edits: the old marker words became `no code yet` (comments that began with the old marker now begin with `no code yet`: OWED a look at tools/port_check.jl, whose RX_MARKER_START reads `# DIVERGES` / the old marker as the step-wait markers; the tally of that marker drops by the 7 src lines edited); the `unwind(abort)` ball is named by its allowlisted token in prose, test names (test_wamgap1 testset title) and mutant ids (WM-U1, WAMGAP1-PU1, backticks dropped); two locals that carried the ball word are renamed `_W_UNWINDBALL` and `unwind_ball` (test_wam2b, test_wamgap1); loop wording replaces the word of the list.
Message reword (`git filter-branch --msg-filter`, this branch only, range origin/main..HEAD): 4 messages (one D-0164 word line, two loop-wording lines, one of my own); 117 commits re-created, trees identical.

## Ruling 4: checks after the edits
- Function/struct/const defined twice in src (script comp8_dups_name2.py: name keys over `function`, short form, `struct`, `const`; run on the old tip it finds exactly `clauseBodyContext` and `grow_trail_ptr`): new duplicates vs main: 0.
- Manifest rows: 4366 distinct (function, signature) rows, 0 duplicated.
- `# PORT:` markers: lines added vs main 114, removed 3 (net 111); names carrying more than one marker that main did not: 0.
- `end` balance (endbal.py over the 23 changed src files): same opens-minus-ends as main in every file (the three files the heuristic flags, os/pl-stream.jl +1, pl-incl.jl +1, pl-wam.jl +10, are the same offsets as on main).

## Mutant files touched by this step, with rows
WAM1 6, COMP3B 49, COMPP1 25 (rulings 1-2); comment/id edits only: COMP4 87, VMIPLAN1 51, WAM2 62, WAM2B 48, WAM3 37, WAMGAP1 108.

## Owed gates (nothing run)
`tools/warm.sh fmt`; `warm.sh check` incl. the Pkg.test-way run; each new or changed test file on all three term types (test_wam1_swipl, test_wam2_swipl, test_wam2b_swipl, test_wamgap1_swipl, test_comp3_swipl, test_leftrows18, ...); test/test_type_discipline.jl; `tools/pkgtest_way.sh <file>` one at a time for each changed test file; regenerate docs/port_inventory.md, docs/r2_owners.tsv, the docs/architecture.md R2 block, pkgtest_costs / unit_costs rows, the code graph (two definitions fewer); boot pin (`_BI_KERNEL_MISSING_FOREIGN`, main's 132 kept; the lanes owe -1 COMP4, -2 CHEAPROWS); tools/port_check.jl run (marker tally after the reword); mutants push of `mutants/<STEP>` at the WIP SHA, branch-gate, term grep, then `gate/` and `mutants/` at the SAME SHA. The tip changes with this handoff commit, so push the SHA of `git log -1`.
