# FILE1: os/pl-file.c uncoded functions (lane ~/code/lk-lane-file1, branch wip/file1 on origin/main dae96ac03)

Edit-only, nothing pushed, NOTHING COMMITTED YET (the first agent hit the context cap with the C1 piece in the working tree).
Scope per D-1382: the uncoded functions of pl-file.c, nothing beyond; cut what a wip/* ref carries.

## Measured set (2026-12-10; lk_progress.py's own extractor over origin/main and wip/d387)
- pl-file.c: 221 C names. origin/main: 143 carry a counted marker, 78 do not.
- CUT, held by wip/d387 (38): Sclose_null, Sread_null, Sseek_null, Swrite_null, append, byte_count, call_iri_hook, character_count,
  copy_stream_data, do_tell, fill_buffer, findStreamFromFile, get_nonblank, get_ucs2, iri_hook, iri_hook_va, noprotocol, openProtocol,
  open_null_stream, peek_string, protocol, protocola, protocolling, re_buffer, read_pending_chars/codes/input, see, seeing, seen,
  set_input, set_output, skip_cr, stream_pair, tell, telling, told, with_tty_raw.
- CUT, DONE in evidence/QUEUETABLES/done.tsv on wip/lane-queuetables (11): $alias_stream, $input_context, $stream_properties,
  $stream_property, $streams_properties, get_byte, get_char, get_code, open, peek_byte, peek_char, peek_code.
- CUT, carried by wip/lane-leftrows23 and wip/stack-lanes2r (10 + $size_stream): PL_get_stream, tryGetStream, closeFiles,
  file_name_to_atom, readLine, sys_io_stream, acquire/load/save/write_stream_ref, $size_stream, and get/1,2 (also on d387).
- LEFT, 17 names with no counted marker on any ref: PL_get_stream_handle, controlWrappedIO, copyStandardStreams, dieIO,
  gc_close_stream, get, isConsoleStream, is_stream_blob, mbsnrtowcs, newline_domain_error, poll, put, release_stream_ref,
  setCloseOnExec, set_system_IO, shareStandardStream, wait_for_input.

## UNCOMMITTED in the working tree (C1; read the diff, then commit: `PORTED: pl-file.c PL_get_stream_handle, setCloseOnExec, isConsoleStream, markers for is_stream_blob, newline_domain_error, put`)
- src/os/pl-file.jl:
  - `# ORIGINAL (BP2)` of newline_domain_error and `# ORIGINAL` of is_stream_blob became `# PORT:` markers (is_stream_blob with a
    DIVERGES (representation) line); the markers `put2 as pl_put2_va` / `put1 as pl_put1_va` renamed to `put as ...` (the
    PRED_IMPL names the predicate, the precedent is the commit "28 PRED_IMPL port markers name the predicate").
  - new `isConsoleStream(::IOSTREAM) = false` (the non-Windows macro), before reportStreamError.
  - new `setCloseOnExec(ld, s, stream, val)` = the permission_error(close_on_exec, stream, S) branch for every stream (DIVERGES: no
    descriptor, no fcntl; _std_fileno knows only the standard streams); set_stream's close_on_exec branch now calls it.
  - new `PL_get_stream_handle(ld, t)` = term_stream_handle(SH_ERRORS|SH_ALIAS|SH_NOPAIR), before `_put_functor`.
- test/files/test_file1_rest.jl (new, 5 testsets, three term types by the `lk_term_type` header, written but NOT RUN). Checks owed
  before a commit: `PL_put_float`, `PL_put_atom(ld,t,a)` and `PL_unify_stream(ld,t,s)` exist with those signatures; `LK.SIO_INPUT` is
  a UInt32 where `atom_to_newline_mode` wants `flags::UInt32` (else wrap with UInt32(...)); the file needs no registry row except
  test/pkgtest_costs.tsv (cost unknown: leave it to the gate). Mutant list and manifest rows: not written.
- Oracle: no swipl row; `setCloseOnExec` pins the kernel's answer (swipl SUCCEEDS on a file stream and on user_output: a
  known difference, the row says so). The other rows are read off the pin's C (plfile_pin.c lines in the test comments).

## NEXT pieces (a new agent each; read the C at `git show 18168e62:src/os/pl-file.c`, line numbers in the test are of the pin)
- C2: shareStandardStream (C 351) and copyStandardStreams (C 371): LD.IO_streams is `ld.IO_streams[i+1]`, SNO_* exist (pl-file.jl:77-90);
  no SNO_MAX or PL_THREAD_CUR_STREAMS constant yet; no mutex field on IOSTREAM, so `Sshare(s) == 0` is "owner" (DIVERGES, needs the
  second-thread and GC sentence); `Sacquire` is src/os/pl-stream.jl:1163.
- C2: release_stream_ref (C 788) and gc_close_stream (C 758): the stream blob type (`stream_blob`, pl-file.jl) has no release hook; the
  C body needs `Sunreference`, `Sgcclose` and the PLFLAG_AGC_CLOSE_STREAMS flag; check they exist (git grep) before porting.
- C3: wait_for_input/3 (C 2752-2940): the HAVE_POLL branch with `ccall(:poll, ...)` on integer fds and the three standard streams
  (`_std_fileno`); a stream with no descriptor raises domain_error(waitable_stream, S) as upstream's INVALID_SOCKET branch; Spending is
  pl-stream.jl:1534.
- NOT PORTABLE here, report as EXCLUDED/blocked: poll (C 2726: `__WINDOWS__` WSAPoll shim), mbsnrtowcs (C 3010: `#ifndef
  HAVE_MBSNRTOWCS`, glibc has it), controlWrappedIO (existing "NOT PORTED" note at pl-file.jl ~3590: the function sets have no
  `control`), set_system_IO (needs sys_io_stream from wip/lane-leftrows23 and dup2) and dieIO (needs closeFiles from
  leftrows23 and noprotocol from d387): blocked on those refs landing, not on this lane.
- Then: mutant list tools/mutants/FILE1.py, manifest rows, fmt/check/per-file runs (gate lane), pubscan.
- `get` (get/1,2): code on d387 and leftrows23 (markers get1/get2, name `get` left to the queue tables); put: markers renamed here.

## Reading hints for the next agent (cost 100k tokens to find these)
- Names are counted by lk_progress.py's `ported_in`; its helper script of this agent: scratchpad ana.py (gone with the session).
- The lane worktree is ~/code/lk-lane-file1; pin copy of the C: `git -C ~/dev-zone/swipl-devel show 18168e62:src/os/pl-file.c`
  (the checkout's own line numbers are the target's, not the pin's).

## FILE2 agent (2026-12-10) — state at hand-back (context cap)
- C1 COMMITTED c1a14636e (PL_get_stream_handle, setCloseOnExec, isConsoleStream, markers is_stream_blob/newline_domain_error/put). Callee signatures VERIFIED by reading
  (PL_put_float(ld,t,Float64), PL_put_atom(ld,t,a::T), PL_unify_stream(ld,t,s), SIO_INPUT is UInt32 as atom_to_newline_mode's flags): test file needed no fix.
- C2 COMMITTED 96ba3a53c: shareStandardStream, copyStandardStreams (pl-file.jl ~806-870, SNO_MAX; PL_THREAD_* in SWI-Prolog.jl), gc_close_stream, release_stream_ref
  (NOT CALLED, take stream_ref; helper _stream_ref_text ORIGINAL), pl-stream.c Sshare (=0) and Sgcclose (=S__close), SIO_CLOSE_TRYLOCK/FORCE. Manifest rows for all FILE1
  functions (test/static_analysis_manifest.jl, block "FILE1 (pl-file.c)" and Sshare/Sgcclose after Srelease). Tests UNRUN in test/files/test_file1_rest.jl.
- C3 UNCOMMITTED, in the working tree (src/os/pl-file.jl only): wait_for_input/3 = `fdentry`, `_PollFd`, `_POLLIN/_POLLERR/_POLLHUP`, `pl_wait_for_input3_va` (before the
  "$stream_property" section) + `PL_extension("wait_for_input", 3, ...)` after "seek". TODO before committing: (a) rename local `time` -> `tm` in the float-timeout branch
  (shadows Base.time); (b) manifest row `(LK.pl_wait_for_input3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false)` next to the pl_seek4_va row (test/static_analysis_manifest.jl:3102)
  plus `(LK.fdentry...)` is a struct, none needed; (c) check whether any test/doc lists the registered foreigns (set_end_of_stream grep was not run) ; (d) tests: [] with timeout 0 -> [];
  `wait_for_input([user_input], R, 0)` (stdin: no data -> []), integer fd list element, partial list -> instantiation_error, `foo` -> type_error(list, foo), file stream -> domain_error(waitable_stream, S)
  (known difference: swipl accepts), bad timeout atom -> type_error(float, X), timeout 3000000 -> representation_error(timeout) on i*1000 > INT_MAX, 1.0e9 float -> domain_error(timeout, T).
  Then ONE commit alone (`ADDED: pl-file.c wait_for_input ...`).
- STILL TO DO after C3: tools/mutants/FILE1.py (copy the format of a neighbour, e.g. tools/mutants/DTERM2.py; TARGETS must list test/files/test_file1_rest.jl AND the files that exercise
  set_stream (close_on_exec), newline modes, put/1,2 and the stream blob code), then `bash ~/backups/lk-tools/pubscan.sh origin/main..HEAD file1` must read 0/0/0 (NOT RUN yet).
- BLOCKED / EXCLUDED (reasons): poll (`__WINDOWS__` WSAPoll shim, C 2717-2730: no Linux body); mbsnrtowcs (`#ifndef HAVE_MBSNRTOWCS`, glibc has it); controlWrappedIO (function sets have no `control`,
  see the NOT PORTED note near pl-file.jl ~3590); set_system_IO (needs sys_io_stream from wip/lane-leftrows23 and dup2) and dieIO (needs closeFiles from leftrows23 and noprotocol from d387): blocked on those refs.
- DIVERGES sentences (D-1303 (3)): in the code comments: shareStandardStream/copyStandardStreams (second thread: owner's streams shared as they are, a foreign caller gets ldold's user streams; GC: references only),
  Sshare/Sgcclose, setCloseOnExec, PL_get_stream_handle, wait_for_input (second thread: pollfd array is local; GC: nothing outlives the call).
- Nothing was run (no Julia, no daemon). Nothing pushed.

## FILE3 agent (2026-12-10)
- C3 committed (wait_for_input/3; `time` renamed `tm`; manifest row pl_wait_for_input3_va after pl_seek4_va; three testsets in test_file1_rest.jl on real pipes,
  UNRUN). Registered-foreign list check: test/db/test_boot_image_swipl.jl counts foreign rows of the boot .out still missing; wait_for_input/3 IS a row (.out line 2146,
  flags 01100000), so `_BI_KERNEL_MISSING_FOREIGN` 148 -> 147 in this commit (DERIVED, not measured; C1/C2 registered no predicate). No other doc/test lists the registered foreigns.
- Not tested on purpose: [user_input] (readiness depends on the runner's stdin), `infinite` with an empty list (poll would block forever), the EINTR/poll-error path.
- tools/mutants/FILE1.py written: 37 mutants (FI1-FI37), every `old` counted to occur exactly once (python check over the file list), TARGETS = test_file1_rest.jl plus
  test_s2a_swipl, test_process_streams_swipl, test_open_close_swipl, test_stream_swipl, test_seek_swipl (set_stream/close_on_exec/newline modes/stream-blob checks; put/1,2 is a
  marker rename only, no mutant). Known gap: `wait_for_input(infinite)` cannot be mutated to timeout 0 and be killed (an empty list or empty pipes would block forever), so no mutant for it.
  FI33 (non-positive float timeout waits forever) hangs on an empty pipe: the battery's timeout is expected to count it killed.
- pubscan (bash ~/backups/lk-tools/pubscan.sh origin/main..wip/file1 file1, origin/main dae96ac03, 4 commits before this one): the scan: 4 commits, 0 hits in each of its three counts.
- Commits on wip/file1: c1a14636e (C1), 96ba3a53c (C2), fa09ead47 (C3 wait_for_input/3), baaf9ee07 (tools/mutants/FILE1.py), plus this state commit.
- UNRUN (all of it): fmt, check, per-file runs on three term types, test_type_discipline, pkgtest_way, the mutant battery, the boot-image count (147 derived).
  Newly counted by port_check (C -> Julia): PL_get_stream_handle (pl-file.jl:2783), setCloseOnExec (3336), isConsoleStream (575), is_stream_blob (1859), newline_domain_error (1136),
  put (marker rename), shareStandardStream (876), copyStandardStreams (900), gc_close_stream (715), release_stream_ref (741), wait_for_input (pl_wait_for_input3_va, ~2618) + fdentry;
  pl-stream.c Sshare (pl-stream.jl:1181), Sgcclose (1195). EXCLUDED/blocked: poll, mbsnrtowcs, controlWrappedIO, set_system_IO, dieIO (reasons above).
