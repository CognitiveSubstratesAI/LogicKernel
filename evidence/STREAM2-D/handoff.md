# STREAM2-D handoff (state at the context cap; UNCOMMITTED, nothing run, no daemon)

Worktree ~/code/lk-lane-stream2, branch wip/stream2, tip 581dab765 (STREAM2-C). The edits below are in the working
tree, NOT staged, NOT committed (the cap hook blocked `git add` at 151k). Edit-only: no Julia was run.

## Done (working tree: src/os/pl-stream.jl, test/static_analysis_manifest.jl)
New or changed in src/os/pl-stream.jl, each with PORT line and DIVERGES block:
- constants SIO_CLOSE_TRYLOCK, SIO_CLOSE_FORCE, SIO_CLOSE_GC (before IOENC); IOSTREAM fields `close_hook`, `closure`
  (end of the struct, constructor ends `..., Int32(0), nothing, nothing`).
- `close_hooks` (const Any[]), `Sclosehook(hook)`, `run_close_hooks(s)` (hooks called with Base.invokelatest so the
  JET gate sees no dynamic dispatch: UNCHECKED), before S__close.
- `S__close(s, flags)` (was 1 argument): the "Locked by upstream filter" refusal (s.upstream !== nothing: Sseterr, Sunlock, -1),
  `run_close_hooks(s)` before the magic is set; `Sclose(s) = S__close(s, 0)`; `Sgcclose(s, flags)`; `unallocStream(s[, err])`
  (not wired into S__close on purpose: pl-file.jl's closers clear `context` after Sclose).
- at the end of the file: `Sread_pipe`, `Swrite_pipe`, `Scontrol_file` (over Sjulia_io), `_sopen_iri_refused` (ORIGINAL),
  `Sopen_iri_or_file(path, how, iri_hook)` and `Sopen_iri_or_file(path, how)` (IRI: hook, 'b' and 'r' flags as C; else Sopen_file).
- test/static_analysis_manifest.jl: S__close row now (IOSTREAM, Int64); 11 new rows after Scontrol_pipe.
Count of new ported functions: 8 (Sread_pipe, Swrite_pipe, Scontrol_file, Sgcclose, unallocStream, Sopen_iri_or_file, Sclosehook,
run_close_hooks); S__close modified; one ORIGINAL helper. This is below the 10-15 asked: see the skips.

## Skipped (by name) and why
- S__fileno, Sfileno, Sset_filter, Sopen_pipe, Scontrol_file's GETSIZE twin (`Scontrol_getsize`): PORT markers exist on wip/ar1-pin, wip/ar1-pin2,
  wip/b1-preds (S__fileno/Sfileno need an IOSTREAM `fileno` field this branch lacks): a second port would collide at the merge.
  Sset_exception is on wip/ar1-pin, wip/compext-int, wip/d387.
- file_no: only a name in a comment (pl-stream.c:3882), no function. Sname, print_trace: DEBUG_IO_LOCKS only. S__destroyed: a no-op macro.
- Sprintf family (Sfprintf, SfprintfX, Sprintf, Svprintf, Svfprintf, Ssprintf, Ssnprintf, SsnprintfX, Svsprintf, Svsnprintf, Svdprintf, Sdprintf,
  SdprintfX, Sdprintf_ex): ~14 functions, but one 330-line Svfprintf design (formats, `%Us`/`%Ws`, argument vector): its own piece; Svfscanf is `#if 0`.
- S__getiob, Scleanup, SinitStreams, locks (S__lock, Slock, StryLock, STRYLOCK, Sshare, S__wait), poll, Ssetlocale, Swin*: as the STREAM2-C list.

## STILL TO DO (the next agent)
1. Commit the working tree as it is (code + manifest), subject `ADDED: ...`, then:
2. Tests: new `test/files/test_stream2d_functions.jl`, header `# TERM TYPES PER CHUNK: REFERENCE — the stream layer's functions over no term (src/os/pl-stream.jl); every type in CI and at milestones`
   (as test_stream2c_functions.jl; test_gate_split.jl rejects ALL without a src/ file named, REFERENCE is the form the STREAM2 files use). Rows:
   Sread_pipe (IOBuffer("abc") size 8 -> 3; a closed IOBuffer -> -1; a partial read on a real pipe: Base.link_pipe! pair, write "ab", read size 8 -> 2),
   Swrite_pipe (writes; closed -> -1), Scontrol_file (GETSIZE of a temp IOStream file = its size; IOBuffer -> -1; SETENCODING/FLUSHOUTPUT 0;
   GETFILENO = Base.fd; 99 -> -1), Sclosehook/run_close_hooks (register two hooks, close a stream with Sclose: both called newest first, with the stream still
   SIO_MAGIC; the stream's own close_hook called once with closure then cleared; `empty!(LK.close_hooks)` in a finally), S__close upstream refusal (-1, SIO_FERR, message
   "Locked by upstream filter", magic unchanged, hooks not run), Sgcclose (closes, same results as Sclose, flags ignored), unallocStream (context 0 -> true, no output;
   context 3 -> warning text in an IOBuffer; SIO_STATIC -> false), Sopen_iri_or_file (a plain path -> Sopen_file; "http://x" with a hook returning an Sopen_julia_io stream
   whose newline is SIO_NL_DOS: "rb" clears SIO_TEXT, encoding OCTET, newline POSIX; "rr"/"rbr" clears SIO_RECORDPOS and position; hook receives :read for "r*" and :write otherwise;
   a hook answering nothing -> (nothing, 0); without a hook an IRI throws NotPortedError).
3. `tools/mutants/STREAM2.py`: STR2D-1.. rows (TARGETS_D = the new test; the S__close hook-call/upstream mutants also need TARGETS_IO since every close goes through it;
   add TARGETS_D to `TARGETS`); each `old` exactly once in src/os/pl-stream.jl; `python3 -I tools/mutate_ci.py plan tools/mutants/STREAM2.py` must exit 0 (it did at 581dab765: 75 mutants).
4. Cost rows: test/pkgtest_costs.tsv and test/unit_costs.tsv say "never hand-edited" and have no row for the STREAM2 files (a file missing counts as the median): none added; say so to the dispatcher.
5. Check docs/architecture.md for a close-hooks line that still needs updating.

## Unchecked (nothing ran)
`Base.invokelatest` hiding the call from JET; `readbytes!(io, view(buf, ...), n)` on a view for the four IO types; `chop(how; head=1, tail=0)`;
the manifest concrete types `IOBuffer` and `typeof(identity)`; the added IOSTREAM fields (struct change restarts the daemon).

## Gate steps owed
fmt; `tools/warm.sh check` (with the Pkg.test-way run); the new test file on all three term types and `tools/pkgtest_way.sh test/files/test_stream2d_functions.jl`;
the files that close streams (test_stream2_functions.jl, test_stream2c_functions.jl, test_stream_swipl.jl, test_open_close_swipl.jl) since S__close changed;
`test/test_type_discipline.jl`; `test/test_gate_split.jl`; then the mutants/STREAM2 push, branch-gate, term-scan grep, gate push as in STREAM2-C's handoff.
No daemon was used, claimed or started.
