# S05-GATE2 handoff

Branch wip/s05-stream-file. Tip before this handoff: e28040b1c. Daemon: the lane's own (unit logickernel-warm-ef09574f), never restarted by me
(`check` restarted it once itself: struct change); rss 2.4 GB at the end. Nothing pushed. Logs: ~/backups/lk-reports/s05gate2_*.

## 1. Blue format (done)
`warm.sh fmt` takes only files differing from HEAD, so the 26 files of s05fix3_check.log were formatted through a snippet naming them
(`tools/warm.sh send`, `format(path)` per file; settings untouched). 1ececad53 "FIXED: Blue format of the S05 stream layer base files":
26 files, +1230/-381, layout only (wrapping/joins, `n::Int = 1` to `n::Int=1`; spot checks pl-stream.jl, test_lane_d_swipl.jl (case table
tuples wrapped one per three lines: the 1121-line diff), test_stream_pending_swipl.jl). `git diff -w --stat` is NOT tiny (1168/319): the
formatter joins and splits lines, not only blanks.
e28040b1c "FIXED: writeAtomText condition written as a local": the formatter turned pl-write.jl:783 into `if if T === Int32 ... end` and then
could not re-format its own output (warning "Failed to format file ./src/pl-write.jl" in the check log). Now `fits = if ... end; if !fits`
(the negated old test); format(overwrite=false) answers true.

## 2. `warm.sh check` (s05gate2_check.log, run on 1ececad53, before e28040b1c): FAIL, 869 s
PASS: source greps, term scopes (362 files, 32 ALL / 330 REFERENCE, 30 triggers), meta test files (3), inert guard, Blue-clean
(JuliaFormatter 2.14.0). The Pkg.test-way run was over budget (estimate 3435 s) and left 30 files to the branch-gate; I ran the five in stage 4.
FAIL at `port_check`, none caused by the reformat (marker comments untouched), all S05 base content; the manifest stage was NOT reached:
- MARKER-MALFORMED src/os/pl-stream.jl:2281 (the Sopen_pipe PORT line lists several names; wants `# PORT: <file> <name> [as <julia-name>]`)
- DIVERGES-ORPHAN test/files/test_stream2f_functions.jl:303 (a DIVERGES comment with no PORT marker above)
- MARKER-FILE-UNKNOWN: src/os/pl-file.jl:153,156,159 (`SWI-Stream.h`), src/os/pl-files.jl:65,68,71,74 (`pl-file.h`), src/os/pl-stream.jl:2982 (`pl-utf8.h`)
  not in the file's UPSTREAM list
- INVENTORY-DRIFT / COVERAGE-DRIFT docs/port_inventory.md, CODE-GRAPH-DRIFT / R2-STATUS-DRIFT docs/architecture.md: `warm.sh inventory` regenerates
- R2-OWNER-STALE docs/r2_owners.tsv, 9 keys: pred:get/1, pred:get/2, and refusal rows of pl-file.jl (_atom_to_unicode_atoms, get_stream_handle,
  openStream x2, pl_close), pl-files.jl `_iri_hook_refused`, pl-prologflag.jl ensure_unicode_normalize_hook
Not re-run after e28040b1c (it would stop at the same port_check lines).

## 3. Per-file runs (`warm.sh file`, three term types where generic), no SKIP/Warning line in any log: GREEN
test_stream2_functions 378/378 (126 x3); test_stream2d_functions 459/459 (153 x3); test_stream_class_a_swipl 555/555 (185 x3, 19m13s: the
cold engine boot per type); test_stream_filter_swipl 246/246 (one run); test_stream_pending_swipl 67/67 (one run). Logs s05gate2_file_*.log.

## 4. `tools/pkgtest_way.sh`, one at a time: all five GREEN ("passed the way Pkg.test runs it", oom_kill 0)
test_stream2_functions (peak 383 MiB), test_stream2d_functions (377), test_stream_filter_swipl (378), test_stream_class_a_swipl (419),
test_type_discipline (2191 MiB). Logs s05gate2_pkgtest_*.log, rc in s05gate2_pkgtest_rc.txt.

## 5. `warm.sh static --summary` (s05gate2_static.log, .warm/summary_static.log): ERROR in 80 s, no JET/Aqua/AllocCheck verdict reached
test/static_analysis_manifest.jl:4374 has the row `(LK._atom_to_unicode_atoms, Tuple{PL_local_data{T}, T}, false)`; the S05 branch removed that function from
src/os/pl-file.jl (origin/main has it at pl-file.jl:3220; HEAD calls `atom_to_unicode_atoms_ex(ld, a, ensure_hook)` of src/os/pl-prologflag.jl:192), so the
manifest's `_index_entry_points` raises UndefVarError at load (:4102, :6138). Same cause as the R2-OWNER-STALE key above. Not caused by the reformat.
The run-close-hook / Sclosehook / Sfilter_control rows were therefore not analysed.

## What the dispatcher does next
Green and reusable as evidence: per-file x3, pkgtest_way of the five files. Open before `lk_gate_evidence.sh` can pass `check` and static: one S05 step
(edit, then check, then static) that (a) replaces or drops the manifest row `LK._atom_to_unicode_atoms` (the live function is
`atom_to_unicode_atoms_ex(::PL_local_data{T}, ::T, ::Bool)`, pl-prologflag.jl:192), (b) fixes the PORT marker lines and UPSTREAM lists listed in stage 2,
(c) `warm.sh inventory`, (d) prunes the 9 stale r2_owners keys, then the manifest stage of check (not yet seen) and `warm.sh static --summary`.
The lane daemon is idle since the static run ended (about 08:00 UTC).
