# PORT-Q6 handoff (src/os/pl-stream.c class A, 25 functions)

Branch wip/port-q6 off origin/main 6ef672048. Edit-only: nothing was run. The code is committed (8228405aa); the TEST FILE IS NOT WRITTEN YET (the agent hit the context cap): the next piece writes it.

## Ported (all 25 of the queue's class A)
In src/os/pl-stream.jl (new block "PORT-Q6" after `Sfputs`, and after `Sclose_julia_io` / `Sclose_memfile`):
Sputw, Sgetw, Sset_timeout, Ssetttysize, Sgetttysize, Sgcclose, S__lock, Sclosehook (+ `close_hooks` vector), get_mode,
Swrite_buffer, Sopen_buffer, Sclose_buffer (new function set `Sbufferfunctions`, an IOFUNCTIONS member; `S_write` and
`S_close_wrapped` dispatch it), Sseek_file, Sread_tty, Swrite_tty, Sclose_tty, Sclose_pipe, Scontrol_pipe, Sseek_memfile,
Scontrol_memfile. Constants added: TMPBUFSIZE, SIO_LINESIZE, Slinesize, SIO_CLOSE_TRYLOCK/FORCE/GC, SIO_GETSIZE,
SIO_GETFILENO, SIO_SETENCODING, SIO_FLUSHOUTPUT, SIO_GETREPOSITION.
IOSTREAM got the fields `locks`, `timeout` (-1 from `IOSTREAM()`), `tty_size::Int32`, `upstream`, `downstream` (a changed struct:
the warm daemon restarts by itself).
In src/os/pl-file.jl (after `Scurout`, they need the engine `ld`): Sinput/Soutput/Serror (helpers = the `user_*` slots), S__getiob
(tuple of the three), Sname, Sgets, Sputs (byte vector or String), Sreset.
Manifest rows: test/static_analysis_manifest.jl (stream block after `Sseek_memfile64`; `_manifest_index` block after `Scurout`).
docs/architecture.md pl-stream row extended.

## Already ported under another name
Sseek_memfile64 / Sseek_file64 (as Sseek_julia_io) / Sclose_file, Sread_file, Swrite_file (as *_julia_io) existed; none of the 25
had a counterpart. `S__iob0` is pl-file.jl `_std_io`. run_close_hooks is class D, left for its own step: `S__close` does not run `close_hooks`.

## Test file written (PORT-Q6b, edit-only, NOT RUN)
test/files/test_stream_class_a_swipl.jl: header `TERM TYPES PER CHUNK: ALL — src/os/pl-stream.jl, src/os/pl-file.jl`, 14 testsets over all 25
functions, expected values hand-written from pl-stream.c (said in the file's header comment). First run decides (see risks).
EXISTING STREAM TESTS NEED A RE-RUN: IOSTREAM gained five fields and `S_write` / `S_close_wrapped` gained the buffer function set, so
test/files/test_stream_swipl.jl, test_blockio.jl, test_seek_swipl.jl, test_open_close_swipl.jl, test_byteio_swipl.jl,
test_process_streams_swipl.jl and every file that builds an IOSTREAM must be run (all three term types where they are generic) before the gate push.

## Was not done before PORT-Q6b (kept for the record)
- test/files/test_stream_class_a_swipl.jl (the `# TERM TYPES PER CHUNK:` header, e.g. `ALL — src/os/pl-stream.jl, src/os/pl-file.jl`
  or REFERENCE as test/files/test_stream_swipl.jl; read test/term_scope.jl for what ALL asks). Engine for the ld functions: as the Q5
  test, `include(term_under_test.jl)`, `include(core_lang/rules_common.jl)`, `db = _rdb(Tuple{_R,Union{Nothing,_R}}[]); ld = db.ld`,
  then put memory/buffer streams into `ld.IO_streams[LK.SNO_USER_INPUT + 1]` etc. before Sgets/Sputs/Sreset/Sname.
  Rows to write (expected values are C-only, swipl cannot be asked: hand-written from pl-stream.c lines 1525-1550 (Sputw/Sgetw), 520
  (Sset_timeout), 2197-2217 (tty size), 324-340 (S__lock), 3614 (get_mode), 4487-4520 (buffer), 3481-3515 (tty), 4019-4045 (pipe),
  4225-4300 (memfile), 2394-2430 (Sgets/Sputs), 4648 (Sreset)): Sputw then Sgetw round trip on an Sopenmem pair (4 bytes, value
  returned, -1 at EOF); Sset_timeout 0 and -1 on a closed stream; Ssetttysize(640,480) then Sgetttysize == (640,480); S__lock on an
  NBUF output stream gives bufsize 256, locks 1, references 1, and -1 on an erased stream; get_mode("755") == 0o777 (the loop reads the
  first byte three times), get_mode("8") === nothing, get_mode("") === nothing; Sopen_buffer(IOSTREAM(), zeros(UInt8,8), 8): 7 Sputc
  succeed, the 8th is -1, Sclose_buffer stores a 0 byte and advances bufp; Sread_tty/Swrite_tty/Sclose_tty on an IOBuffer-backed
  Sjulia_io (closed IO: 0, size, 0); Sseek_file on an IOBuffer handle; Sseek_memfile / Scontrol_memfile (GETSIZE writes `here`,
  GETREPOSITION 1, SETENCODING (-1, EPERM), other (-1, EINVAL)); Scontrol_pipe FLUSHOUTPUT/SETENCODING 0, other -1, GETFILENO on an
  IOBuffer -1; Sclosehook returns 0 and `close_hooks[1]` is the newest (empty! the vector after the row); Sgets strips the newline;
  Sputs writes the bytes; Sreset sets bufp = buffer.
- Commit the test file as `TEST:` and update this handoff.

## First-run risks
- `Base._fd(io).fd` (Scontrol_pipe) is Julia-internal: if JET rejects the Union, split per type.
- `reinterpret(NTuple{4,UInt8}, w)` (Sputw) and `Base.setindex` on a tuple (Sgetw): check JET shows no dispatch.
- `Sclosehook(hook::Function)` manifest row uses `typeof(identity)`; `close_hooks` is `Vector{Function}`.
- `S__lock` leaves `locks`/`references` raised: the kernel's `Sunlock` does not count `locks` down (documented DIVERGES).
- EPERM is defined in src/pl-error.jl; EINVAL in pl-stream.jl; load order is irrelevant (call time) but check.
- docs/port_inventory.md generated rows need `julia --project=. tools/port_check.jl --write-inventory` (not hand-edited).
- The test_manifest_entries / static-analysis gate: any method without a manifest row fails; Sputs(String) calls Sputs(CodeUnits).

## First-run command order
tools/warm.sh fmt; tools/warm.sh check; tools/warm.sh file test/files/test_stream_class_a_swipl.jl on the three term types
(LOGICKERNEL_TERM=reference|alt|alt_interned); test/test_type_discipline.jl; also the existing test/files/test_stream_swipl.jl,
test_blockio.jl, test_seek_swipl.jl, test_open_close_swipl.jl (the struct and S_write/S_close changed); JET via
test/test_static_analysis.jl; port_check --write-inventory; tools/pkgtest_way.sh test/files/test_stream_class_a_swipl.jl.
