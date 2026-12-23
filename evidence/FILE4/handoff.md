# FILE4 hand-off (2026-12-11, edit-only, nothing run, nothing pushed)

Lane ~/code/lk-lane-file1, branch wip/file1. Commits on top of ecd07d491:
- fd37a3291 UPSTREAM: pl-file.c Swrite_null, Sread_null, Sseek_null, Sclose_null, open_null_stream, byte_count, character_count, set_input, set_output
- b9a1fcb66 UPSTREAM: pl-file.c get_nonblank, get/1, get/2, re_buffer, skip_cr, get_ucs2
(plus the DOC commit of this file.)

## What was ported (14 C names; PORT markers, DIVERGES comments, manifest rows in test/static_analysis_manifest.jl)
- src/os/pl-stream.jl: new enum member `Snullfunctions`; dispatch in S_read_wrapped, S_write, S_close_wrapped, S_seek64 (tuple result: EINVAL on a failed null seek), S_has_seek.
- src/os/pl-file.jl: NULL-STREAM block before `do_close` (Swrite_null, Sread_null, Sseek_null, Sclose_null, pl_open_null_stream1_va: no initStreamLocale, not in main); pl_set_input1_va/pl_set_output1_va before is_stream_blob;
  pl_byte_count2_va/pl_character_count2_va after pl_line_position2_va (both call releaseStream); get_nonblank, pl_get1_va, pl_get2_va, re_buffer, skip_cr, get_ucs2 before Sgetcode_intr; 7 PL_extension rows
  (byte_count/2, character_count/2, set_input/1, set_output/1, open_null_stream/1, get/2, get/1) in PL_predicates_from_file.
- test/db/test_boot_image_swipl.jl: `_BI_KERNEL_MISSING_FOREIGN` 147 -> 140, DERIVED (7 foreign rows of `system` in the .out: lines 1702, 1721, 1819, 1820, 1922, 2014, 2017); a warm run decides.
- test/core_lang/test_q10_swipl.jl (row t_cb11) and test/core_lang/test_write_cells.jl (at27: four `@test_broken` became `@test`): these pinned open_null_stream/1 as MISSING; registering it makes
  the @test_broken an unexpected pass. If the gate shows t_cb11 or at27 failing for another reason (current_blob enumerating a null stream, the attvar hook writing to the null stream), that is a finding, not a test fix.

## Duplicate note for the dispatcher
All 14 names are also coded on wip/d387 (and get_nonblank on wip/lane-leftrows23, wip/stack-lanes2r): this piece is an independent re-port on main's stream layer (d387's own Snullfunctions
uses the same enum-member design). Landing both will conflict in pl-stream.jl (enum, dispatch) and pl-file.jl; take one. The other uncounted names of pl-file.c on this tree are all either held by
d387 / leftrows23 / lane-queuetables (see state.md) or EXCLUDED: poll, mbsnrtowcs, controlWrappedIO, set_system_IO, dieIO.

## Left for the next piece (new agent)
1. test/core_lang/test_file4_swipl.jl (three term types via the `lk_term_type` header as in test/files/test_file1_rest.jl; read its first 90 lines for the harness). Hand-derived rows:
   open_null_stream(S), write(S, abc), byte_count(S, B) -> B=3; character_count -> 3; line_count after write(S,'a\nb') -> 2; seek(S, 5, bof, N) -> N=5, seek(S,0,current,_) -> permission/system error (Sseek_null -1);
   set_stream_position on a null stream; set_output(S), write(x), current_output(O), O==S; set_input on a non-input stream -> permission_error(input, stream, S); get/1,2 on a string stream "  \n x" -> 120, EOF -> -1;
   skip_cr: unit test with LK.IOSTREAM: SIO_TEXT + SIO_NL_DETECT -> true and newline becomes SIO_NL_DOS; SIO_NL_POSIX -> false; binary stream -> false; get_ucs2(UInt8[0x12,0x34],1,true)=0x1234, false=0x3412;
   re_buffer: stream with buffer/bufp/limitp set by hand (copy the Snew + S__setbuf recipe of test_stream_swipl.jl) with unread bytes, then bufp==buffer and limitp==bufp+len and the bytes equal.
   Oracle: swipl answers for the predicate rows (open_null_stream/seek rows can be run against swipl; the kernel row must equal it).
2. tools/mutants/FILE4.py (format of tools/mutants/FILE1.py), each `old` exactly once, checked with `python3 -I`; TARGETS must list test_file4_swipl.jl, test_q10_swipl.jl, test_write_cells.jl, test_stream_swipl.jl,
   test_seek_swipl.jl, test_boot_image_swipl.jl (null-stream dispatch, get/1,2, set_input/set_output, byte/character count).
3. Gates (gate lane): fmt, check, per-file on three term types, test_type_discipline, pkgtest_way.sh for the changed test files, pubscan `bash ~/backups/lk-tools/pubscan.sh origin/main..HEAD file1`, the D-0164 term grep.
   Nothing was run here (no Julia).
4. Open candidates after these (still on d387, not coded on main): see, seen, seeing, tell, told, telling, append, do_tell, findStreamFromFile, protocol family, copy_stream_data, fill_buffer, read_pending_*, peek_string, stream_pair, with_tty_raw, iri_hook family.
