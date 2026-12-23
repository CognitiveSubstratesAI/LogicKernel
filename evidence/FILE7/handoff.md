# FILE7 hand-off (2026-12-11, edit-only, nothing run, nothing pushed; ended at the 150k cap)

Lane ~/code/lk-lane-file1, branch wip/file1, on top of 3a9bf41b0 (FILE6 DOC). Worktree files written (committed with this DOC if `git log` shows it):
- test/core_lang/test_file6_swipl.pl: 79 rows t0..t90 (tell/append/told/telling t0-t19, see/seen/seeing t20-t34, fill_buffer/peek_string t40-t63,
  copy_stream_data t70-t90) + white-box set-up rows w1..w9 (not enumerated by the .jl: it takes only `^t\d+`).
- test/core_lang/test_file6_swipl.out: swipl 10.1.20's answers (3 byte-identical runs, fresh dirs, driver of test_file4_swipl.jl); 80 lines.
  Counts pinned in the .jl: raised 26, permission_error 5, existence_error 6, domain_error 1, instantiation_error 7, type_error 7.
- test/core_lang/test_file6_swipl.jl: differential + 5 white-box testsets (IO flag bits; see/seen flags and freeStream; tell/told; setStreamContextFlag OR + name;
  buffer positions after fill_buffer/peek_string; doubling to 8192 = swipl's buffer_size; FEOF cleared).
- tools/mutants/FILE6.py: 42 mutants FM1-FM42, written, NOT YET CHECKED: run `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/FILE6.py`
  (expect bad 0, union==TARGETS; fix any `old` count != 1: candidates FM5/FM6 share one old string (fine, counted per mutant), FM30 context, FM25 context).
- src/os/pl-file.jl: BUG FIX found while writing the tests: `const IO_TELL = 0x001` / `IO_SEE = 0x002` were UInt16 and findStreamFromFile/
  setStreamContextFlag take `::Int` (MethodError in pl_see/do_tell); now `Int(0x001)`, `Int(0x002)`.

## Left (a new agent)
1. mutchk (above). 2. Cost rows 3.0 (guess, say so in the commit message): test/pkgtest_costs.tsv (after core_lang/test_file4_swipl.jl 7.9, sorted)
   `core_lang/test_file6_swipl.jl<TAB>3.0`, and test/unit_costs.tsv (core_lang block, alphabetical) the same row.
3. `bash ~/backups/lk-tools/pubscan.sh 4f32ee1ac..HEAD file7` expecting 0/0/0 (no D-0164 words in any staged text).
4. Commit TEST: (test .pl/.out/.jl + tools/mutants/FILE6.py + the IO_TELL/IO_SEE Int fix + cost rows) and DOC: (this file); trailer Co-Authored-By: Claude Sonnet 5.5.
5. Gate order (gate lane): fmt (a few code lines over 92 columns in the .jl: `_f6_names`, `_f6_okline`), check, per-file runs of test_file6_swipl.jl x3 term types,
   test_boot_image_swipl.jl (derived 129), test_gd_template.jl, test_open_close_swipl.jl, test_type_discipline.jl, pkgtest_way.sh for each changed test file one at a time,
   push mutants/FILE6 at the WIP SHA, branch-gate, the D-0164 term scan (pubscan), then gate/file6 + mutants/FILE6 at the same SHA.

## Facts for the report (kept out of public text)
- swipl at the pin fails an internal assertion (pl-file.c:863, get_stream_handle) on: `see(F)`, close the stream `current_input` gives, then `see(F)` again; that row shape
  (old t32) is left out of the .pl. Dispatcher: private register item, public text names nothing.
- Oracle details worth knowing: `open(F, read, S, [alias(A)])` binds S to the alias atom, so `seeing(T)`/`telling(T)` compare `no` with S for alias streams (t9, t27).
- Daemon: none used; lanes.conf untouched.
