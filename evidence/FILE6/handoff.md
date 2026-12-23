# FILE6 hand-off (2026-12-11, edit-only, nothing run, nothing pushed; piece 1 of 2: the code)

Lane ~/code/lk-lane-file1, branch wip/file1. On top of 4f32ee1ac (FILE5 DOC):
- 826ed6cd7 UPSTREAM: pl-file.c see, seen, seeing, tell, told, telling, append, do_tell, findStreamFromFile
- 6642d6fbb UPSTREAM: pl-file.c fill_buffer, peek_string, copy_stream_data (+ copy_stream_data3/2 registrations)
- then a small fmt-wrap commit of three over-92 lines of peek_string (uncommitted at the time of writing this file if `git status` shows pl-file.jl modified: commit it).

## What was ported (12 C names + 2 PRED_IMPL impl names; PORT markers, DIVERGES comments, manifest rows)
- src/pl-global.jl + src/pl-setup.jl: new field `stream_context_flags::Dict{Int,Int}` (after `stream_table`; the positional constructor in pl-setup.jl gets
  `Dict{Int, Int}()` after `Union{Nothing, IOSTREAM}[]`): upstream's `stream_context.flags`. NOT in GD_COPY_POLICY (deep copy, as `stream_alias_names`).
  freeStream (pl-file.jl) deletes the entry with the alias names.
- src/os/pl-file.jl, before `pl_see`: consts IO_TELL=0x001, IO_SEE=0x002, `setStreamContextFlag(gd, s, flag)` (ORIGINAL), `findStreamFromFile(gd, name, flags)`
  (walks `gd.stream_table`, `fileNameStream`, flags). `pl_see` now calls findStreamFromFile(IO_SEE) and sets the flag. After `pl_seen`: pl_see1_va, pl_seen0_va,
  pl_seeing1_va, do_tell, pl_tell1_va, pl_append1_va, pl_telling1_va, pl_told0_va. Before `get_nonblank`: pl_fill_buffer1_va, pl_peek_string3_va,
  copy_stream_data, pl_copy_stream_data3_va, pl_copy_stream_data2_va. Registered in PL_predicates_from_file (PL_FA_VARARGS): see/1 seen/0 seeing/1 tell/1 append/1
  telling/1 told/0 (before byte_count/2) and fill_buffer/1 peek_string/3 copy_stream_data/3,2 (after get/1).
- test/static_analysis_manifest.jl: rows after `pl_seen` and after `get_nonblank` (comment "FILE6").
- test/db/test_boot_image_swipl.jl: `_BI_KERNEL_MISSING_FOREIGN` 140 -> 133 -> 129, DERIVED (the .out rows: append/1 1665, see/1 2006, seeing/1 2007, seen/0 2009,
  tell/1 2067, telling/1 2068, told/0 2108; copy_stream_data/2,3 1739-1740, fill_buffer/1 1803, peek_string/3 1933); a warm run decides.
- Static re-read done on the new code: callee signatures (getInputStream/getOutputStream(ld,t,S_DONTCARE), _PL_permission_error(ld,:op,:type,term_t),
  PL_chars_t(text,length,enc,canonical), PL_unify_text_range(ld,term,text,off,len,type), PL_unify_text(ld,term,tail,text,type), PL_get_size_ex, PL_get_int64_ex,
  PL_handle_signals(ld), Ssetbuffer(s,nothing,n), S__fillbuf, Sferror) read at their definitions. Not re-read: the where-binding scan of the one-liners (none added).

## Left uncoded in pl-file.c (not done in this piece; reasons)
- read_pending_input + read_pending_codes/chars (C 3066-3350): big (ENC_OCTET/LATIN1/ASCII, ANSI, UTF8, UTF16, WCHAR arms, mbstate); the Julia tree has no
  `allocList`/`addSmallIntList`/`addCharList` list context: a next piece, build the list with PL_unify_list per code. `Sread_pending` exists (pl-stream.jl:1533).
- stream_pair/3 (C 1266): needs a pair blob constructor (`stream_ref{read,write}` exists; closing a pair is a NotPortedError at pl-file.jl ~1518); protocol family
  (protocol, protocola, protocolling, noprotocol, openProtocol: need `Sprotocol`/SNO_PROTOCOL tee, pl-stream.c); with_tty_raw; iri_hook family (call_iri_hook, iri_hook,
  iri_hook_va: the `$iri`:iri_hook/4 call, NotPortedError sites at pl-files.jl:376-492); file_name_to_atom, tryGetStream, PL_get_stream, closeFiles, readLine are carried
  by wip/stacka, wip/lane-leftrows23, wip/stack-lanes2r. EXCLUDED/blocked as before: poll, mbsnrtowcs, controlWrappedIO, set_system_IO (needs sys_io_stream), dieIO.
- Duplicate note: every name of this piece is also on wip/d387 (same design: `stream_context_flags`, `setStreamContextFlag`, marker names `see as pl_see1_va`). Landing
  both conflicts in pl-file.jl and pl-global.jl/pl-setup.jl: take one.

## Left for the next piece (new agent) — nothing of it was written
1. test/core_lang/test_file6_swipl.jl (+ .pl/.out through the test_seek_swipl / test_file4_swipl driver for the predicate rows; swipl 10.1.20 answers; three term types via
   the `lk_term_type` header as test_file4_swipl.jl). Rows: `tell(F), write(a), told` then file content `a`; `append(F)` appends; `telling(S)` after tell == current_output;
   `telling(user)` at start; `see(F), read(X), seeing(S), seen`; `see(user)`, `seeing(user)`; `seen` with no see closes user_input? (check swipl first: it is `closeStream` of the
   current input, skip if it differs and pin the kernel answer with the swipl answer in a comment); tell(F) twice (second finds the stream by file name and IO_TELL: no second
   open, the stream is the same: `telling(S1)`, `tell(F)`, `telling(S2)`, S1==S2); `told` restoring the earlier output; fill_buffer on a string-less file stream then
   `peek_string(S, 3, Str)` = first 3 characters, `peek_string(S, 1000000, Str)` = whole file, then `read_term`/`get_char` still returns the first char (peek does not consume);
   `copy_stream_data(In, Out)` copies a file, `copy_stream_data(In, Out, 2)` copies two characters; `fill_buffer` on `user_error` (unbuffered: SIO_NBUF) ->
   permission_error(fill_buffer, stream, user_error) (swipl: check). White-box: findStreamFromFile(gd, name, IO_SEE) is `nothing` for a stream without the flag, the stream
   after setStreamContextFlag(gd, s, IO_SEE); freeStream removes the flag (`s.context` index leaves `gd.stream_context_flags`).
2. tools/mutants/FILE6.py (~30 mutants, format of tools/mutants/FILE4.py; each `old` once, python3 -I count check; TARGETS must list test_file6_swipl.jl, test_boot_image_swipl.jl,
   test_open_close_swipl.jl, test_stream_swipl.jl, test_process_streams_swipl.jl (compileFile's pl_see/pl_seen via src/pl-qlf.jl), test_gd_template.jl, and the FILE4 files for
   Scurin/Scurout). Mutants with a hang risk to avoid: the copy_stream_data length loop (`n > 0` -> `true`), peek_string's `s.bufp -= 1` removal (infinite loop).
3. test/pkgtest_costs.tsv and test/unit_costs.tsv: rows for core_lang/test_file6_swipl.jl, guess 3.0 (flag it in the commit message).
4. Gates (gate lane): fmt (three over-92 lines of peek_string were wrapped by hand: fmt may reflow them), check, per-file runs on three term types for test_file6_swipl.jl,
   test_boot_image_swipl.jl (the 129 count), test_gd_template.jl (a new PL_global_data field: the template copy), test_open_close_swipl.jl, test_type_discipline.jl,
   pkgtest_way.sh for the changed test files, pubscan again. Things the first run may show: the boot-image count (derived 129), `tell/1` of an existing stream blob
   (get_stream_handle with SH_UNLOCKED only), told/seen on user streams.

## Checks run here
- `bash ~/backups/lk-tools/pubscan.sh 4f32ee1ac..HEAD file6` -> 2 commits, all three counts 0 (before the DOC/wrap commit; the DOC commit's own scan is in the next line).
- The D-0164 term grep over the added lines of the diff: no hit.
- Daemon: none used (no Julia run); lanes.conf untouched.
