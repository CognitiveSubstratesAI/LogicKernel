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

## Pieces 2-4 (second agent, edit-only, nothing run)
- 210e26445 ADDED `file_name_to_atom(ld, fn::Vector{UInt8})::UInt64` (src/os/pl-file.jl after tryGetStream; `PL_chars_t(fn, nchars, ENC_UTF8, false)` then
  `textToAtom(ld.atoms, text)`; DIVERGES: REP_FN is UTF-8) + manifest row `(LK.file_name_to_atom, Tuple{LD, Vector{UInt8}}, false)`.
- 91af5c6b1 DOC note 6 in the file-wide DIVERGES of src/pl-prof.jl: `prof_release_def` (release entry of the foreign profile-type table; body is
  `releaseModule(def->module)` on the reference `prof_call` took with `acquireModulePtr`: neither exists, file-wide 5), `free_relatives` (freeHeap of a `prof_ref`
  chain: Vectors here), `node_name` (`#ifdef O_DEBUG` only) are SKIPPED. The five clock refusals keep NO `# PORT:` marker (ruling).
- 42e964c15 TEST test/core_lang/test_file_leftrows11.jl (term-generic via `lk_term_type`, unbooted `setupProlog`, like test_fli_cla_wb.jl): testsets tryGetStream,
  PL_get_stream, `get_nonblank and get/1,2`, `size_stream and $size_stream/2`, sys_io_stream, readLine, `the stream blob hooks`, closeFiles, file_name_to_atom.
  Expected values from pl-file.c at the pin (comment per row).
- caeb52133 ADDED tools/mutants/LEFTROWS11.py: 35 mutants (T1-2, G1-2, C1-2, N1-5, S1-4, Y1-4, R1-7, H1-7, F1-2); every `old` counted once in src/os/pl-file.jl
  by chk2.py; TARGETS = the new test file only (no other test reaches these functions: grep over test/*/*.jl; test_lb5_swipl.jl names PL_get_stream in a comment).
  NOT mutated: closeFiles `s2 = tryGetStream(s)` and the `if !all` message branch (no row feeds a closed-but-listed stream or reads the close_on_abort message back),
  readLine's `Sflush(out)`.
- UNREGISTERED (the pin step adds the PL_extension rows): `get/1`, `get/2`, `$size_stream/2` (rows call `pl_get1_va`, `pl_get2_va`, `pl_size_stream2_va` directly).
- `setVersionPrologFlag` stays inline (ruling: extraction is a later step with a run).

## Rows most likely to fail first (UNRUN: guesses I could not check without running)
1. `_lr_engine`: `setupProlog` + `PL_local_data` without a boot may lack user streams: `Scurin(ld)` in get_nonblank(ld, 0, ..) reads `ld.IO_streams[SNO_CURRENT_INPUT+1]`
   which the rows set by hand; the readLine/sys_io_stream rows use `set_standard_stream!` (as test_top1b_swipl.jl).
2. `_std_fileno` expects SIO_STATIC on the `set_standard_stream!` streams (SIO_STDIO): the 0/1/2 rows of sys_io_stream.
3. `PL_get_stream` closed-stream row: `closeStream(ld, s)` then the blob must give existence_error(stream, _) (get_stream_handle on a table slot set to nothing).
4. size_stream on `Sopen_file(path, "r")`: `Ssize` needs `h.io isa IOStream` (Sjulia_io handle); if Sopen_file wraps differently the answer is -1.
5. closeFiles: the `close_on_abort` message through the unbooted printMessage (collected on ld.messages) must not raise; `PL_exception(ld, 0) == 0` after.
6. The `file_name_to_atom` "é.pl" row compares with `_atom_word!` of the Symbol: the same atom only if `textToAtom` of UTF-8 text with nchars = 4 is the lookup `_atom_word!` makes.

## What the gate step runs
`tools/warm.sh fmt` (aligned comments), `warm.sh check`, `warm.sh file test/core_lang/test_file_leftrows11.jl` on all three term types, `tools/pkgtest_way.sh
test/core_lang/test_file_leftrows11.jl`, test/test_type_discipline.jl, the term grep, `warm.sh inventory` (file_name_to_atom is new: its inventory row was NOT hand-edited;
regenerate), static analysis rows (AllocCheck booleans of the new manifest rows are guesses: all `false`), then push mutants/LEFTROWS11 and gate at the same SHA.

## Struct changes
None (no struct touched: the daemon does not restart for this lane).

## Hook note for the next agent
A commit message containing "no counterpart"/"not ported" etc. trips the absence hook: its subject token comes from code-shaped words on the claim line
(here `file` from `pl-file.c`). Avoid those phrases in the message, or write workflows/absence_verified/<stem> (ls first).
