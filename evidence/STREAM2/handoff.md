# STREAM2 handoff (forced hand-back at 152k context)

Worktree ~/code/lk-lane-stream2, branch wip/stream2, base 6852d28f65f2f4cd2a2890f22004389d76a6f6ae. NOT pushed. Nothing run (no daemon, no warm.sh).

## Commits on wip/stream2 (5 over base)
527476a7f, 9f4a8aa5e, 3fe393011, 287623c40, c16654828 (HEAD).

## Ported (23 of 28)
Sfree, Sseek_memfile, Scontrol_memfile, Swrite_buffer, Sopen_buffer, Sclose_buffer, Sset_timeout, Ssetttysize,
Sgetttysize, put_usc2, get_ucs2, Sputw, Sgetw, Sgets, Sputs, Sreset, get_mode, Sseek_file, Sread_tty, Swrite_tty,
Sclose_tty, Sclose_pipe, Scontrol_pipe. Manifest rows are in test/static_analysis_manifest.jl in each commit.

## Left out (5), with reasons
S__getiob (no process-global S__iob; std streams are per-engine in pl-file.jl), Sname (DEBUG_IO_LOCKS only),
S__lock (no `locks` field), Sset_exception (no pending-exception/record support in this layer),
Ssetlocale (no PL_locale).

## STREAM3 (edit-only review, no Julia run)
- test/files/test_stream2_functions.jl committed: put_usc2 takes `Int(0x1234)`, the testset variable is `ins`.
  Every expectation re-read against pl-stream.c at 18168e629eab and against the Julia code it calls (S__flushbufc,
  Sopen_string, Sfgets, Sseek_julia_io): no further disagreement found.
- EPERM moved from src/pl-error.jl into src/os/pl-stream.jl (next to ENOENT/EINVAL): resolves at definition time.
- Scontrol_pipe: `Base.fd` has a method only for IOStream in Julia 1.13.4 (base/iostream.jl:74; base/stream.jl has
  `_fd` for LibuvStream); a TTY/PipeEndpoint is asked through `Base._fd`. (A MethodError would have shown in the
  gate; unrun.)
- IOSTREAM additions: one constructor, `IOSTREAM()` (26 fields counted against the 26 `new` arguments); no test builds
  the struct otherwise and none reads fieldnames: nothing to change.
- Manifest rows: all 23 functions have rows (counted per name).
- tools/mutants/STREAM2.py: 53 mutants (STR2-1..53), each `old` counted once in src/os/pl-stream.jl; TARGETS_OWN for the
  functions with no other caller; TARGETS_IO (the 12 test files that name IOSTREAM, plus test_stream2) for Swrite_buffer via
  S_write, S_close_wrapped's buffer line, the IOSTREAM constructor default and EPERM; TARGETS_TMO for Sset_timeout (read by
  set_stream timeout(T) in pl-file.jl). Equivalent by reading, left out: Sseek_memfile's else branch and Sseek_file's
  `rc > typemax(Clong)` (Clong is Int64). Two rows were added to the test for STR2-12 (Sclose of a buffer stream) and
  STR2-17 (a closed downstream stream). Trim the list if 53 is too many for a battery slot.

## Gate steps left (a later Julia step)
fmt; `tools/warm.sh check` (includes the Pkg.test-way run); `tools/pkgtest_way.sh test/files/test_stream2_functions.jl`;
the new/changed test files on all three term types plus every existing test touching IOSTREAM / S_write /
S_close_wrapped; `test/test_type_discipline.jl`; push `mutants/STREAM2` at the WIP SHA; branch-gate; the term-scan
grep; push `gate/stream2` and `mutants/STREAM2` at the SAME SHA.
Unverified: the whole step is unrun (every test value is derived by reading).

## Daemon
None used, none claimed, none started or stopped.
