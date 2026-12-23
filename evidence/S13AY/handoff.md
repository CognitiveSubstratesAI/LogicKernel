# S13AY: kc7, the close hook of pl-file.c in every Sclose (audit D-1612 option A)

Branch wip/s13ay from wip/s13ax (61f863e24). Edit-only: NOTHING was compiled or run (no Julia, no warm.sh, no push).

## What was done (3 commits)
1. `src/os/pl-stream.jl`: `IOSTREAM` gets the LAST field `ld::Union{Nothing, AbstractLocalData}` (the zero-argument constructor is the only
   positional `new(...)`: one extra `nothing`; no other call site in src, test, tools, packages). DIVERGES comment in the struct header: upstream's
   `freeStream` reaches LD through GLOBAL_LD, which the kernel does not bind in an ordinary query (S13AV finding 3).
2. `src/os/pl-file.jl`:
   - `getStreamContext(ld::PL_local_data, s)` (new method): records the engine in `s.ld` when it is none, then calls the `gd` method.
     Callers that hold an engine use it: `initIO` (three std streams), `PL_unify_stream`, `unify_stream_ref`, `pl_stream_pair3_va`, `openStream`
     (before `aliasStream`), the `alias(...)` option of set_stream/2 (before `aliasStream`); `src/pl-read.jl` `_stream_or_alias_term`.
     The `gd` method stays (tests, `aliasStream`, `setStreamContextFlag`): a stream registered by it alone keeps `ld === nothing`.
   - `_freeStream_hook(s)`: `ld === nothing || Base.invokelatest(freeStream, ld, s)` (invokelatest: the term type is known only from the field,
     as `run_close_hooks`: no JET dispatch report, no new JET_DISPATCH_ALLOWED row). A stream with `ld === nothing` runs nothing (the C with a NULL target).
   - `initIO` registers it once per process: `any(h -> h === _freeStream_hook, close_hooks) || Sclosehook(_freeStream_hook)` (C: initIO line 570 runs once).
   - `freeStream` clears `s.ld = nothing` (the C clears `s->context`; the kernel's `context` index is left as it was). The kernel closers keep their
     explicit `freeStream` call: the second run finds nothing to forget. Comments of `S__close`, `freeStream` edited.
   - Order: the hook runs in `run_close_hooks`, after `S_close`, before `magic = SIO_CMAGIC` (C: pl-stream.c 2336), the stream's own `close_hook` first.
3. Type discipline: `ABSTRACT_FIELD_ALLOWED` row "IOSTREAM.ld" (type and cycle, DIVERGES text) in test/static_analysis_gates.jl; test/test_type_discipline.jl
   count 10 -> 11 and the sorted key list; manifest rows in test/static_analysis_manifest.jl: `(LK.getStreamContext, Tuple{LD, IOSTREAM}, false)` next
   to the `GD` one (T-parametric list) and `(LK._freeStream_hook, Tuple{IOSTREAM}, false)` in the PLAIN list beside `run_close_hooks` (no LD/GD/T type).
4. Tests: test/core_lang/test_zip1_swipl.pl/.jl: kc7 now `closed` (KNOWN DIFFERENCE comment gone); new row kc10 `r(open, closed)` (is_stream/1 on the parent
   before and after zip_close_/2 with close_parent(true); swipl 10.1.20 queried: `r(open,closed)`); a Julia testset "the close hook (initIO) runs freeStream in
   a raw Sclose, once per process" (one hook after two engines; `getStreamContext(ld, s)` records the first engine; Sclose empties the table entry and clears
   `ld`; a stream registered by the database alone keeps its entry; an unregistered stream untouched). test/files/test_stream2d_functions.jl empties
   `close_hooks` at its start (its counts are of its own hooks, initIO now registers one) and puts the process's hooks back at its end.
   evidence/S13AL/handoff.md line 61 (the open item) is closed.
5. tools/mutants/S13AY.py: 8 rows (each `old` counted once), TARGETS six files; S13AY-8 recorded EQUIVALENT.

## One behaviour to watch in the battery
The hook now runs INSIDE `S__close`, before `s.references == 0 || (s.erased = true)`: a stream that held an alias reference has it released by
`unaliasStream` first, so `erased` stays false where it was true (the C does the same: freeStream is a hook of S__close). The `erased` readers
(pl-file.jl 413, 991, 1298, 1851) look the stream up in the table first, whose entry is already nil. If a row of test_file*/test_open_close* shows
`erased` after a close with an alias, that is this.

## Run list for the dispatcher
fmt (Blue: the arrays in test_type_discipline.jl were wrapped by hand); `tools/warm.sh check` (includes the static-analysis manifest coverage: the two
new rows; the Pkg.test-way run); per-file on all three term types: test/core_lang/test_zip1_swipl.jl, test/files/test_stream2d_functions.jl,
test/test_type_discipline.jl; then, because the hook touches every close: test/files/test_open_close_swipl.jl, test/core_lang/test_file_leftrows11.jl,
test/files/test_stream_class_a_swipl.jl (it saves and restores `close_hooks`, untouched), test_zip1.jl, test_zipb_blob.jl; the Pkg.test-way run of
test_zip1_swipl.jl and test_stream2d_functions.jl (`tools/pkgtest_way.sh <file>`, one at a time). Mutants: S13AY.py at the WIP SHA.

## Not done / open
- `aliasStream` and `setStreamContextFlag` (gd-only) can register a first context with `ld === nothing`; the two `aliasStream` callers with an engine register
  it first; see/tell (`setStreamContextFlag`) streams come from `openStream`. A later `unify_stream_ref` fills `ld` when it is none. Left as is (smallest diff).
- `dieIO` leaves `ld` set on the three std streams it drops (context set to 0): the hook then runs `freeStream` on a database whose tables are emptied; its
  `context == 0` guards make that a no-op apart from the standard-stream loop, which skips streams of a dead engine. Left as is.
- Nothing else of the direct-Sclose callers (pl-read, pl-qlf, pl-string, pl-text) was touched: they now leave the stream unregistered when it was registered by an engine.
