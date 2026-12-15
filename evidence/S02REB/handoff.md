# S02-REB: the S02 stack replayed on main 0e318890

Git work only: no Julia, no test, no push ran. Branch `wip/s02-r1`, worktree `~/code/lk-lane-s02r`.

## Result

- Base: main `0e318890501e92ca25cba583e5e49105b3e34a8d` (the S01/RECB landing, 38 commits past `202366c80`).
- Source: `wip/s02-thread` d83190917 (188 commits past `202366c80`) + `wip/place2` 1f1b91d6f (one commit on d83190917).
- Tip of `wip/s02-r1` (before this handoff commit): `8c1b3eb49b69f0bcec6a9dbcc9e752e8fb3085a6` = the PLACE2 commit replayed.
  The handoff commit is one commit above it.
- Method: `git rebase --onto 0e318890 202366c80 wip/s02-r1-try` (throwaway copy of `wip/place2`), then `wip/s02-r1`
  fast-forwarded to it, the try branch deleted. `wip/s02-thread`, `wip/place2`, `main` were not touched.
- 189 commits replayed (188 + PLACE2). Authors and committers are unchanged (Shivaji Gadde). No commit was added except
  the one that carries this file.
- SHA map: `evidence/S02REB/sha_map.tsv` (old SHA TAB new SHA, line n = n-th commit, oldest first).
  `git range-diff` of old vs new: 187 are `=` (same patch), 2 are `!` (the two conflicts below).

## Dropped commits

None. `git cherry 0e318890 wip/s02-thread` gives 188 `+` and 0 `-`: no S02 commit has a patch-id equal to a commit of main.

## Conflicts (2 commits, 2 files) and resolutions

1. Commit 40a0066c6 -> 876a30c6e (`port_check findings of the S02 stack ... regenerated inventory`), `docs/port_inventory.md`,
   three hunks, all GENERATED counts (`tools/warm.sh inventory` writes them). I could not regenerate (no Julia), so the values
   are composed by hand as base + main's delta + S02's delta:
   - `src/SWI-Prolog.jl` row: base 165; main 166 (+1), S02 167 (+2) -> 168.
   - `pl-read.c` row: S02's `185 | 208 | 88` (main did not change it).
   - `pl-rec.c` row: main's `73 | 75 | 58` (RECB; S02 did not change it).
   - total row: base 3798/5689/2346; main 3839/5689/2385; S02 4039/5690/2543 -> `4080 | 5690 | 2582`.
   These are PROVISIONAL: the gate regenerates the inventory (`tools/warm.sh inventory`) and takes the printed numbers.
2. Commit c2965fcb9 -> c56c672a1 (`eleven per-file failures of the thread stack ... boot pin 103`),
   `test/db/test_boot_image_swipl.jl`, one hunk, `_BI_KERNEL_MISSING_FOREIGN`: main's RECB pin is 129 (132 - 3, measured),
   S02's is 103 (132 - 29, measured). Both stacks register their own foreign rows, so the combined pin is
   132 - 3 - 29 = **100**, DERIVED not measured (a dated comment line in the file says so). The first warm run of this file
   on all three term types decides (D-0083): if it prints another number, the pin follows the run.
   (If a predicate is registered by both stacks the count differs: that is the one place to look.)

Every other overlapping file merged without a conflict: `docs/architecture.md`, `src/pl-incl.jl`, `src/SWI-Prolog.jl`,
`test/pkgtest_costs.tsv`, `test/static_analysis_manifest.jl`, `test/unit_costs.tsv`.

## Verification (no Julia)

- `git grep -c "<<<<<<<" wip/s02-r1 -- src test`: empty (exit 1).
- `# PORT:` marker lines in `src` (git grep -h, counted): 202366c80 6001; main 0e318890 6071; wip/s02-thread 6319;
  wip/place2 6320; **wip/s02-r1 6390** = 6071 + (6320 - 6001) exactly. No drop.
- File-by-file, `git diff 202366c80 wip/place2` against `git diff 0e318890 wip/s02-r1` (205 files touched by either side):
  - 172 files: blob identical to `wip/place2`'s.
  - 25 files: touched only by main, blob identical to main's.
  - 8 files touched by both: `docs/architecture.md`, `src/pl-incl.jl`, `src/SWI-Prolog.jl`, `test/pkgtest_costs.tsv`,
    `test/static_analysis_manifest.jl`, `test/unit_costs.tsv` have the same added/removed lines (multiset compare) in both diffs;
    `docs/port_inventory.md` and `test/db/test_boot_image_swipl.jl` differ exactly by the composed numbers above.
- No duplicated row among the `(LK.name, ...)` rows of `test/static_analysis_manifest.jl` on the new tip.

## What the gate must run

1. `tools/warm.sh fmt`, `tools/warm.sh check` (includes the Pkg.test-way run, D-0222).
2. `tools/warm.sh inventory` (regenerate `docs/port_inventory.md` and `docs/architecture.md`; replaces the composed numbers).
3. Per file on all three term types: `test/db/test_boot_image_swipl.jl` FIRST (pin 100 is derived), then the S02 test files
   (thread, mutex, engine: see `evidence/THREAD10/tools/files.txt`, `evidence/S02-ENG/`), then RECB's `test/db/test_recb.jl`,
   `test/db/test_rec_helpers.jl`; `test/test_type_discipline.jl`.
4. `tools/pkgtest_way.sh <file>` one at a time for each changed test file the check leaves out.
5. The mutant lists of both stacks (`tools/mutants/RECB.py`, `REC2.py`, the S02 ones): rows are anchored on source lines;
   `src/pl-incl.jl` and `src/SWI-Prolog.jl` are the only source files both stacks edited, but a row of either that anchors in them
   could have shifted.

## Risks

- Pin 100 and the inventory numbers are derived, not measured (above).
- The S02 stack was last run against the old base (`evidence/THREAD10/handoff.md` lists thra24, thra26, thra29, a3, a9, a11, a19,
  b1, rest1, t14, mutex4 still failing, three files timed out); this rebase does not change that, and nothing here was run.
- Local `main` in this clone is stale (3a4072dfe); the base used is the SHA from the brief, 0e318890.
