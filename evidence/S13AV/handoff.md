# S13AV: kc7, the close hook of pl-file.c in the raw Sclose (finding, nothing ported)

Branch wip/s13av from wip/s13au (c3d28dd6b). No source file touched: the faithful fix needs a design decision (below).

## The C chain (swipl-devel at ~/dev-zone/swipl-devel)
- pl-zip.c close_zipper: `Sclose(z->input)` when ZIP_CLOSE_STREAM_ON_CLOSE.
- pl-stream.c 2277 `S__close`: ... 2336 `run_close_hooks(s)` ("deletes Prolog registration") ... then `unallocStream` when unreferenced.
- pl-stream.c 4617 `run_close_hooks`, 4630 `Sclosehook`.
- pl-file.c 570 (initIO): `Sclosehook(freeStream)`; pl-file.c 433-500 `freeStream`: `unaliasStream(s, NULL_ATOM)`, delete the entry of `streamContext`
  (and `ctx->filename`), reassociate a standard stream that was `s`. It finds its tables through `GET_LD` / `GD` (process globals / the thread's `LD`).
- pl-file.c 1710 `closeStream`: Sclose(s), the hook has run inside it. So every direct `Sclose` caller leaves the stream unregistered; `is_stream/1` fails.

## The Julia chain
- src/pl-zip.jl 561-596 `close_zipper` -> `Sclose(inp)` (line 582) -> src/os/pl-stream.jl 1486 `S__close` -> 1503 `run_close_hooks(s)` -> `close_hooks` (src/os/pl-stream.jl 1408) is EMPTY:
  `Sclosehook` (1414) is ported but nothing registers `freeStream` (src/os/pl-file.jl 1227). The kernel's closers (`closeStream` pl-file.jl 1791, `do_close`,
  `openStream`'s refusals, pl-file.jl 1706-1738, 5433, 5451) call `freeStream(ld, s)` right after `Sclose` (the DIVERGES of pl-file.jl 1221-1226 and 1788-1789).
- Direct `Sclose` callers that never reach those closers (so leave `s.context != 0` registered): src/pl-zip.jl 286, 582; src/minizip/ioapi.jl 142 (`zio_close`);
  src/pl-read.jl 5052, 5075, 5341, 5372, 5394; src/pl-qlf.jl 697, 2087, 3528, 4681; src/pl-string.jl 1152; src/os/pl-text.jl 103 (most of these hold
  streams that were never registered, so only a stream with `context != 0` shows the difference: the kc7 case, an `open_null_stream` handle).

## Why it is a design decision (still without code)
`freeStream(ld, s)` needs the engine `ld` (for `ld.IO_streams`) and the database `gd = ld.GD` (for `stream_table`, `stream_alias_names`, `stream_context_flags`,
`stream_filenames`). A hook has only `s`, and:
1. `IOSTREAM` (src/os/pl-stream.jl 376-415) holds no link to its database or engine: `context::Int` is an index into SOME database's `stream_table`
   (src/pl-global.jl 235). Only a wrapped stream holds an `ld_table` number (`wrappedIO.ld`, pl-file.jl 5167-5175).
2. `close_hooks` is one process-wide vector, `Sclosehook(hook)` takes a one-argument function. Registering `freeStream` bound to one `ld` would run it
   for streams of ANOTHER database too (a process may hold several, src/pl-thread.jl `GET_LD` comment): the `context` index of the other database
   would delete the wrong entry of this one.
3. The task slot `GLOBAL_LD()` (src/pl-thread.jl 577-586) is written only at attach/`PL_set_engine`; `PL_next_solution` does NOT bind it (pl-thread.jl 569),
   so a hook that read it would see `nothing` inside an ordinary query.

## Options (recommendation first)
A. (recommended) A struct field on `IOSTREAM`: `ld::Union{Nothing, AbstractLocalData}` (the supertype is already defined in pl-stream.jl 316), set where
   `context` is assigned (`getStreamContext`, pl-file.jl 641 and the registration sites), cleared by `freeStream`. Register ONE hook at database creation
   (`initIO` twin): `s -> (s.ld !== nothing && freeStream(s.ld, s))`. The kernel's closers keep their explicit `freeStream` call (idempotent: `context == 0`
   the second time) or lose it in a later piece. A struct edit: restarts the warm daemon, touches the type-discipline and the static-analysis manifest.
B. Bind `GLOBAL_LD` at `PL_open_query`/`PL_next_solution` (engine-wide, hot path: refused by the decision R2 (c) comment of pl-thread.jl 566-569).
C. Pass `ld` into `close_zipper` and call `freeStream` after `Sclose` (the existing closers' pattern). Fixes kc7 only, adds a divergence in the zip
   code; the other direct callers stay. Not C's structure (the hook lives in `Sclose`), so not taken without the dispatcher's word.

## After the decision (A or C): rows to edit
- test/core_lang/test_zip1_swipl.pl 211-216: the KNOWN DIFFERENCE comment goes; kc7 answers `closed` (swipl 10.1.20: `is_stream/1` fails on the closed stream).
- test/core_lang/test_zip1_swipl.jl 474: `_row("kc7", _a("closed"))`.
- The checklist item "Open item: put the pl-file.c close hook ... " of evidence/S13AL/handoff.md 61 is removed.
- Mutant file tools/mutants/<NAME>.py (format of ZIP1I.py): the hook registration deleted; the hook body not clearing the entry; TARGETS: test_zip1_swipl.jl,
  test_zip1.jl, test_zipb_blob.jl, and every file that closes a registered stream (test_file* of core_lang).

## Run state
NOT RUN: nothing (no Julia, no warm.sh, no push). No new helper names.
