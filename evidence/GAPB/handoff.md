# GAPB handoff (branch wip/gap-b, base main 0e318890, pin 18168e629eab)

Step: `S__wait`, `track_atom`, `static_assert`.

## In the commit
- src/os/pl-stream.jl: `S__wait(ld, s, fd, timeout, poll=S__poll)` (pl-stream.c:460-515, the HAVE_POLL form), `S__poll` (the one `ccall(:poll)`), `EPLEXCEPTION`,
  `INVALID_SOCKET`, `POLLIN`, `POLLOUT`, `struct pollfd`. DIVERGES: the stream has no `timeout` field and no descriptor, so `Swinsock(s)` and `s->timeout`
  are the arguments `fd` and `timeout`; errno is `s.io_errno`; the pending exception is not copied into the stream. Nothing calls it yet.
- src/pl-atom.jl: a marker block for each of `track_atom` (debug-build-only: O_DEBUG_ATOMGC, pl-atom.c:1060-1132, :2939-2941) and `static_assert`
  (the compile-time macro, pl-atom.c:233-235, pl-incl.h:124), each with the pin file:line.
- test/test_gapb.jl (real pipes and a fake `poll`), 3 rows in test/static_analysis_manifest.jl, cost rows, tools/mutants/GAPB.py (25 rows).

## To read in the first CI run
- `ccall(:poll, ..., Ref{pollfd}, ...)` must resolve in the process.
- Pipe poll semantics assumed: write end never POLLIN and always POLLOUT; read end never POLLOUT.
- The manifest rows for `S__wait` (`Tuple{LD, IOSTREAM, Int, Int}`) and with `typeof(LK.S__poll)` under JET.
- One line has no mutant: the `PL_handle_signals(ld) < 0` arm (no test can raise a signal-handler exception there).
