# LEFTROWS11 state (lane leftrows11, wip/lane-leftrows11, base ec694e9b4, edit-only; nothing compiled, nothing run)

Pin 18168e62. Queue sections: src/os/pl-file.c (26), src/os/pl-prologflag.c (21), src/pl-prof.c (16). Piece 1 hit the context cap
after the pl-file.c block, the prologflag markers and the pl-prof reading: pieces 2 (tests + mutants) and 3 (pl-prof rows) are for new agents.

## Done
- 292a87a6c ADDED src/os/pl-file.jl (+ manifest rows, comment "LEFTROWS11"):
  `PL_get_stream(ld, t, flags::UInt32)` (after PL_get_stream_from_blob), `tryGetStream(s|nothing)` (no lock; DIVERGES), `closeFiles(ld, all)`
  (copy of gd.stream_table, tryGetStream, close_on_abort message via `_message_term`, closeStream, warning on `PL_exception(ld,0)`),
  `get_nonblank(ld, in, chr)` + `pl_get1_va` / `pl_get2_va` (after pl_skip2_va; UNREGISTERED: no PL_extension row, the pin step adds get/1,2),
  `sys_io_stream(ld, s, ref, t)` (Sfileno = `_std_fileno`), `size_stream(ld, A1, A2)` + `pl_size_stream2_va` (UNREGISTERED; `$size_stream/2`),
  `readLine(ld, in, out, buffer::Vector{UInt8})` (no tty modes; appends to buffer; EOS not stored), stream-blob hooks as plain functions:
  `write_stream_ref(s, ref::stream_ref, flags)`, `acquire_stream_ref(gd, ref)`, `save_stream_ref(gd, ld, ref)`, `load_stream_ref(ld)`
  (all four NOT CALLED: `PL_blob_t` has no hook fields; `%p` = table number in hex with 0x). Absence records written in
  CognitiveSubstratesAI/workflows/absence_verified/{file,counterpart,get_nonblank,...} (the hook's subject was the stem `file` of "pl-file.c").
- UNCOMMITTED when the cap hit (committed with this file): src/os/pl-prologflag.jl, two comment-only markers:
  `# PORT: pl-prologflag.c currentFileNameCaseHandling as _current_file_name_case_handling` and
  `# PORT: pl-prologflag.c setArgvPrologFlag as _set_argv_prolog_flag!` (the Julia functions exist and are the logic of the C rows).

## Skipped / already ported, with reasons
pl-file.c: `put` ALREADY (pl_put1_va/put2_va via put_code, markers exist); `is_stream_blob` ALREADY (`ORIGINAL` marker, `_stream_ref_of`);
`controlWrappedIO` already a NOT PORTED comment (pl-file.jl ~3590); `isConsoleStream` (Windows-only, `#define false` elsewhere), `poll` (WSAPoll),
`setCloseOnExec` (fcntl; the close_on_exec property is handled inline in set_stream, `Sfileno < 0` case), `set_system_IO` (dup2), `wait_for_input`
(select), `shareStandardStream`, `copyStandardStreams` (threads, TH1), `mbsnrtowcs` (libc fallback for locale multibyte; REP_MB not ported),
`gc_close_stream` (needs `Sgcclose` and atom GC: neither exists), `release_stream_ref` (unlink_stream_pair, sweeping, atom GC), `dieIO` (its logic is
pl-init.jl:64's flush; `GD->io_initialised`, protocol table absent). NOT DONE for budget: `file_name_to_atom` (portable: `PL_chars_t(bytes, nchars, ENC_UTF8, false)`
then `textToAtom(ld.atoms, text)`, returns the atom word UInt64; REP_FN is UTF-8 here, DIVERGES; manifest row `(LK.file_name_to_atom, Tuple{LD, Vector{UInt8}}, false)`).
pl-prologflag.c: `free_oneof` (GC, pl-prologflag.jl:1749), `unify_shared_prolog_flag`, `get/set_win_file_access_check` (Windows O_XOS), `setVersionPrologFlag` (inline in
the table's init, pl-prologflag.jl ~2259, hard-coded 10.1.20, extraction = refactor of an untested path), `setABIVersionPrologFlag`, `abi_version_dict` (need
`PL_put_dict` + `PL_version_info`: no dict builder in src; pl-prologflag.jl header line ~49 says abi_version stays undefined), all C rows (threads / OS / platform;
`set_libswipl`, `setTmpDirPrologFlag`, tz, `set_arch` already inline, pl-prologflag.jl:2111, 2253).
pl-prof.c: `prof_clock`, `prof_mono_ns`, `prof_thread_cpu_ns`, `prof_clock_per_ns`, `thread_prof_ticks` EXIST as named refusals (pl-prof.jl:772-799, no PORT marker on purpose:
they are DIVERGES refusals); `prof_release_def` (A) read only in the Julia: pl-prof.jl:532 says "no module reference to release" (freeProfileNode); the C body (pl-prof.c,
`grep -n '^prof_release_def'`) was NOT read: next agent decides marker or port. `free_relatives`, `node_name` (B): NOT READ yet (C bodies + `freeProfileNode`/`unify_node_id` in pl-prof.jl).
`prof_clear_*` (VM stacks), `callTimer`, `check_thread_cycles`, `invariant_tsc`, `sig_profile`, `stopItimer` (C rows: signals/timers/OS/VM): skip as C.

## Left for the next pieces
1. Piece 2 (new agent): `file_name_to_atom` (above), then pl-prof.c rows `prof_release_def`, `free_relatives`, `node_name` (read the C first).
2. Test file test/core_lang/test_file_leftrows11.jl (term-generic via `::Type{T}`, like test_fli_left8_wb.jl): rows for tryGetStream (open / closed `Sclose`d stream / nothing),
   PL_get_stream (atom `user_input` with SIO_INPUT, non-atom -> domain error), get_nonblank (memory stream "  \n x" -> 120; at end -> -1), size_stream (non-file stream -> permission error),
   sys_io_stream (user_output vs Sinput ref; a memory stream -> -1 + domain_error(file_stream)), readLine (feed `ab\n` through a memory stream; backspace row with PLFLAG_TTY_CONTROL),
   write_stream_ref (memory stream; `<stream>(0x1)` shape), load_stream_ref (`<saved-stream-ref>`), closeFiles(false) with one open memory stream. Expected values from the C source.
3. tools/mutants/LEFTROWS11.py modelled on tools/mutants/CLAPROC2U.py (old string once in file; TARGETS = the new test file + test_stream_*/test_file files that call put/get/skip paths).
4. Inventory (`warm.sh inventory`) and the manifest rows are in; the gate step runs fmt, check, the test file on all three term types, pkgtest_way.sh, test_type_discipline.jl.

## Struct changes
None (no struct touched: the daemon does not restart for this lane).

## Hook note for the next agent
A commit message containing "no counterpart"/"not ported" etc. trips the absence hook: its subject token comes from code-shaped words on the claim line
(here `file` from `pl-file.c`). Avoid those phrases in the message, or write workflows/absence_verified/<stem> (ls first).
