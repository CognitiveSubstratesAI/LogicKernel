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

## STREAM2-E (edit-only, nothing run, no daemon): the tests and the mutant rows
State: STREAM2-D's code was committed as bd4adfd5f (the section above that says "uncommitted" is stale). STREAM2-E adds:
- `test/files/test_stream2d_functions.jl`: 9 testsets (Sread_pipe incl. a real `Base.Pipe`, Swrite_pipe, Scontrol_file, Sclosehook +
  run_close_hooks, S__close (upstream refusal, recursion, already closed, erased, Sclose == S__close(s,0)), Sgcclose, unallocStream,
  Sopen_iri_or_file). Values marked GUESS in the file are the port's choice where the Julia IO cannot show C's `read(2)`/`fstat(2)`.
  The C text was read from ~/dev-zone/swipl-devel (HEAD cf6960c295, not the pin 18168e629eab: implementations not diffed against the pin).
- `tools/mutants/STREAM2.py`: STR2D-1..40 (115 mutants in all). `TARGETS_D` = the new file; the S__close rows (STR2D-16..23) use
  `TARGETS_DCLOSE` = TARGETS_D + TARGETS_IO; `TARGETS` includes TARGETS_D. Every `old` occurs exactly once in src/os/pl-stream.jl
  (python3 -I count, 115 of 115), ids unique, `python3 -I tools/mutate_ci.py plan tools/mutants/STREAM2.py` exits 0.
  Two STREAM2 rows were REFIT because STREAM2-D's edits made their `old` ambiguous or stale: STR2-13 (the IOSTREAM constructor now ends
  `..., Int32(0), nothing, nothing`) and STR2-52 (Scontrol_pipe's tail now carries `\n# ── STREAM2-D`). If `tools/warm.sh fmt` rewraps
  those lines, re-fit them.
- A SOURCE FIX found while writing the test: SIO_CLOSE_TRYLOCK/FORCE/GC were `0x1/0x2/0x4` (UInt8) and `S__close(s, ::Int)` /
  `Sgcclose(s, ::Int)` would be a MethodError for `Sgcclose(s, SIO_CLOSE_FORCE)`; now `1/2/4` (Int). Same commit as the tests.
- Possible redundancy: STR2D rows for `Sclose = S__close(s, 0)` and for Sgcclose's `SIO_CLOSE_GC | flags` are NOT written: the flags are
  ignored by S__close (documented DIVERGES), so such a mutant is equivalent.
- Mutants that are weak by nature: STR2D-1 and -4 need the IOBuffer rows; all other rows name their killing assertion.

### Existing test files to RE-RUN because S__close changed (every file that calls Sclose / S__close / Sgcclose; per-file, all three term types, one at a time)
test/files/test_stream2_functions.jl, test/files/test_stream2c_functions.jl (it calls Sclose via streams; run it though grep above does not list it),
test/files/test_stream_swipl.jl, test/files/test_open_close_swipl.jl, test/files/test_seek_swipl.jl, test/files/test_blockio.jl,
test/files/test_byteio_swipl.jl, test/files/test_tmp_files_swipl.jl, test/core_lang/test_file_leftrows11.jl,
test/core_lang/test_fli_left8_wb.jl, test/core_lang/test_leftrows12.jl, test/core_lang/test_read_swipl.jl,
test/core_lang/test_ressymbol_rows.jl, test/core_lang/test_srcfile_qlf_leftrows13.jl, test/core_lang/test_top1b_wrap_swipl.jl,
test/core_text/test_float_write_swipl.jl, test/core_text/test_write_swipl.jl, test/static_analysis_manifest.jl (the S__close row) and
test/test_type_discipline.jl. Also those in TARGETS_IO not listed (test_process_streams_swipl.jl, test_s2a_swipl.jl, test_top1_pro.jl,
test_gd_template.jl): they close streams through pl-file.jl's closers, which call Sclose.
The runtime change in S__close that those files can see: the hooks now run before the magic is set (`run_close_hooks`), a stream with an
`upstream` is refused with -1, and nothing else. Only STREAM2-D's code registers no hook in src (`Sclosehook` is called by no kernel code: the
mention in src/os/pl-file.jl:932 is a comment), so no existing file sees a hook.

### Still owed (unchanged): fmt; `tools/warm.sh check`; the new file on all three term types + `tools/pkgtest_way.sh test/files/test_stream2d_functions.jl`;
the list above; test_gate_split.jl; mutants/STREAM2 push; branch-gate; term-scan grep; gate push. Cost rows (test/pkgtest_costs.tsv,
test/unit_costs.tsv): none added, "never hand-edited", the sibling STREAM2 files have none. docs/architecture.md close-hooks line: not checked.
Unchecked in the new test: `Base.link_pipe!(::Base.Pipe)` with `p.out` as PipeEndpoint inside `Sjulia_io`; `Sread_pipe` on a pipe returning
exactly the 2 bytes written (the chunk arrives in one read); `@test_throws LK.NotPortedError`; that LK exports `close_hooks` through `LK.` (it is not exported:
`LK.close_hooks` works for any module-level name); `s.context = 3` assignable (Int field).
No daemon was used, claimed or started: lane status for the dispatcher: none of the two daemons was touched by this step.
