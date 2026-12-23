# S13AA handoff: the ZIP1 mutant rows and tests after S13Y's zip_open_stream/3 (edit-only, nothing run)

Branch wip/s13aa on wip/s13y (c2e8cb3d5). No Julia, no warm.sh, no daemon, no push. Python and git only.

## Done
- tools/mutants/ZIP1.py: every row's `old` occurs exactly once in the file it names (python count over all 256 rows: 0 bad; `python3 -I -m py_compile` ok).
  Before: 9 rows with 0 occurrences (S1, S4-S11). After:
  - S1, S4, S5: `old` rewritten to the new body (S1: `A3 = PL__t0 + 2\n    LD = PL_local_data{T}`; S4: `stream === nothing && return FFALSE\n    z = zipper{LD}`;
    S5: `if (stream.flags & SIO_OUTPUT) != 0`), each 0 -> 1. KILL notes name kw0-kw2.
  - S6-S11 REMOVED (they mutated the refusal texts of zip_open_stream that S13Y deleted; no code is left to mutate).
  - S3 and S2 were already 1. U-zip_clone, U-zip_close_, U-zip_lock, U-zip_unlock, U-zipper_goto, U-zip_file_info_, U-open_current: `old` 1 -> 1, the
    false `equivalent=` reason ("get_zipper answers nothing for every term") REMOVED and replaced by KILL kz0..kz6 (new rows below); ids say "differs".
  - NEW ZIP1-S14..S23 (10 rows, each old 1): close_parent default, `if close_parent` negated, the flag value, path `<stream>`, input_type, input, append
    `Cint(2)` (zipOpen3 answers nothing for ADDINZIP: src/minizip/zip.jl:324), writer kept, the writer's return flipped, get_zipper's `z === nothing || return z`.
  - ZIP1.py has exactly 256 rows (the MATRIX_MAX of tools/mutate_ci.py: 256 passes, 257 creates no leg). No slack: further rows go to ZIP1D.py.
- tools/mutants/ZIP1D.py NEW (6 rows, each old 1; TARGETS test_zip1_swipl.jl): zipper_of_word (type test, lower bound, upper bound +1, index 1) and the
  3-argument unify_zipper (serial +1, no push). Needs its own `mutants/ZIP1D` branch / STEP name.
- Tests that kill them (test/core_lang/test_zip1_swipl.pl/.jl): rows kz0-kz6 (a real zipper from `current_output(S), zip_open_stream(S, Z, [])` into each of the
  seven predicates; the testset compares culprit and WHOLE text); a testset reading gd.zippers after kw0-kw2 (path, input_type, input, writer/reader, flags,
  serial); get_zipper on a blob numbered 3 with two zippers (type_error path, never an index error). Commit b4e416177.
- docs/r2_owners.tsv: the two stale rows `refusal:src/pl-zip.jl::pl_zip_open_stream3_va::...` removed (the generator reports R2-OWNER-STALE for them).
- docs/architecture.md: the generated R2 block edited BY HAND to what the generator must print (tools/r2_status.jl is Julia; `port_check.jl --write-inventory`
  needs the daemon): ZIP1 row 13 -> 11 (first 8 labels recomputed: sorted by key, the two open_stream rows gone, "+3"), refusal sites 80 -> 78, total
  refused 88 -> 86, mermaid line [0, 78, 8, 0]. The ZIP1 prose section (line ~7628) rewritten for S13Y.

## NOT killed by any row, on purpose
The reader branch of zip_open_stream/3 (`unzOpen2_64` on an input stream: `z.reader = r`, its return) and the error exit (`PL_release_stream`, warning
`zip_open/4 failed`) have no row: the output path never reaches the error exit (zipOpen3 with append 0 never answers nothing), and the pin's answer for an input
stream is "an upstream fault" (S13Y handoff), so no expected value exists. A row needs a daemon probe of the kernel on an input stream first (a text file opened
for read: expected `unzOpen2_64` answers nothing, release, warning, failure) and swipl's answer, then mutants S24.. in ZIP1D.py.

## NEEDS THE DAEMON (in this order; nothing below was run)
1. `tools/warm.sh fmt` and `check` (S13Y's code never compiled: see its handoff, item 1, for the likely trouble spots; the new test code also never ran:
   `LK._query_gd(ld)`, `LK.IOSTREAM`, `LK.zipper[]` as the 5-argument registry, `gd.zippers[1]` fields).
2. `tools/warm.sh file test/core_lang/test_zip1_swipl.jl` on all three term types; then test_zip1.jl, test_zipb_blob.jl, test_zip2_ioapi.jl, test_minizip*.jl;
   test/test_type_discipline.jl; `tools/pkgtest_way.sh test/core_lang/test_zip1_swipl.jl` (one at a time).
3. Regenerate the R2 block (`port_check.jl --write-inventory`) and compare with the hand edit above; docs/port_inventory.md if it lists `zippers` as ORIGINAL.
4. The batteries: ZIP1 (256 rows) and ZIP1D (6) at the same SHA as the gate (push `mutants/ZIP1` and `mutants/ZIP1D`).
5. Then S13Y's next pieces (zip_close_/2, zip_lock/unlock, entry writer, library(qsave)); test_firstboot_swipl.jl:165 stays red until they land.
