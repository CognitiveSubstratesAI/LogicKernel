# PORT-Q7 handoff (src/os/pl-file.c class A)

Branch wip/port-q7 off origin/main 6ef672048. Edit-only: nothing was run (no Julia). Code commit 87f18d43c (was 27cc6f2fb before its message was rewritten).
The code commit's message was rewritten in PORT-Q7b (subject + body + trailer); the branch is unpushed.

## Ported (src/os/pl-file.jl; SIO_TRYLOCK in src/os/pl-stream.jl)
setFileNameStream_unlocked (setFileNameStream now calls it; no getStreamContext call, the name table needs none),
symbol_not_a_stream, getExistingStreamContext (returns the table number or `nothing`), referenceStandardStreams,
unreferenceStandardStreams (all 6 SNO_* indices, Sacquire/Srelease), PL_acquire_stream (= getStream),
PL_release_stream_noerror(ld, s), PL_get_stream_handle(ld, t) (term_stream_handle with SH_ERRORS|SH_ALIAS|SH_NOPAIR),
PL_get_stream_from_blob(ld, a, flags) (SIO_* -> SH_* as upstream; returns stream or nothing), PL_current_input(ld),
PL_current_output(ld), _PL_stream(ld, which), _PL_streams(ld) (the IO_streams vector), pl_put1_va/pl_put2_va (put/1,2 =
put_code; registered in PL_predicates_from_file, flags PL_FA_VARARGS only), newline_domain_error (marker ORIGINAL -> PORT).
New constants: SH_NOPAIR 0x20, SH_TRYLOCK 0x40 (pl-file.jl), SIO_TRYLOCK = SIO_CLOSING (pl-stream.jl).
Manifest rows: test/static_analysis_manifest.jl after `LK.releaseStream`. docs/architecture.md pl-file.jl row extended.
test/db/test_boot_image_swipl.jl: _BI_KERNEL_MISSING_FOREIGN 187 -> 185 (put/1,2 are two foreign rows [112,117,116] in the .out; DERIVED, unmeasured;
a parallel step that also registers rows will conflict on this constant).

## Already ported under another name (no code written)
$push_input_context (push_input_context / pl_push_input_context1_va), $pop_input_context (pop_input_context),
$set_source_location (set_source_location / pl_set_source_location2_va), get_byte/1,2 (get_byte2, pl_get_byte*_va), get_char/1,2
(get_char2), get_code/1,2 (get_code2), peek_byte/char/code 1,2 (peek, pl_peek_*_va), open/3,4 (openStream, pl_open3/4_va).

## Test file and mutants (PORT-Q7b, edit-only, nothing run)
test/files/test_file_class_a_swipl.jl is written (header `TERM TYPES PER CHUNK: ALL`, engine `_rdb` from rules_common.jl): put/1,2 rows through `_rcall`
with the current output a UTF-8 `Sopenmem` stream (values and errors from swipl 10.1.20, in the file header), PL_get_stream_handle, PL_get_stream_from_blob
(flags, SIO_NOERROR, alias atoms for the formals; a stream blob checks only "an exception is pending"), symbol_not_a_stream, newline_domain_error,
setFileNameStream_unlocked / setFileNameStream, getExistingStreamContext, _PL_stream(s), PL_current_input/output, PL_acquire_stream,
PL_release_stream_noerror, reference/unreferenceStandardStreams, the SH_NOPAIR / SH_TRYLOCK / SIO_TRYLOCK constants.
tools/mutants/PORTQ7.py: 13 mutants (A-M), `old` counted exactly once in src/os/pl-file.jl by a python3 script, TARGETS listed in its header, with the
reasons for what is NOT mutated (setFileNameStream_unlocked: every consulting test reaches it; the NOPAIR line; the clear-exception branch).

## The boot-image count is DERIVED, not measured
test/db/test_boot_image_swipl.jl `_BI_KERNEL_MISSING_FOREIGN` 187 -> 185 comes from reading the .out (put/1,2 are two foreign rows), not from a run: the first Julia
run measures it and may correct it. Any parallel step that registers or removes foreign rows touches the same constant and will conflict on that line.

## Possible first-run failures of the new test file
- `_q7_row` expects the put/1,2 answer line to be `put(97)` etc. (the goal as `_rcanonical` writes it) and an error as `exception(<formal>)`.
- Foreign-frame use: each direct-API testset opens one foreign frame (`PL_open_foreign_frame`) and never discards it (as test_fli_class_a_swipl.jl).
- A test file that writes the standard streams' `references`: the deltas assume `IO_streams` holds the user streams in the current slots (the testset sets them).

## First-run risks
- JuliaFormatter (margin 92) may reflow the new one-line forms; run tools/warm.sh fmt first.
- The commit hook / pubscan: the added text contains no absence phrases; re-scan before any push.
- setFileNameStream no longer a single function body: callers pass T or nothing as before.
- docs/port_inventory.md generated rows need `julia --project=. tools/port_check.jl --write-inventory` (not hand-edited).
- put/1,2 now foreign in `system`: a library or boot file defining put/1,2 would raise a permission error; boot-image count derived.
- PL_release_stream_noerror's clear-exception branch has no test (releaseStream failure is hard to provoke).

## First-run command order
tools/warm.sh fmt; tools/warm.sh check; the new test on the three term types (LOGICKERNEL_TERM=reference|alt|alt_interned);
test/db/test_boot_image_swipl.jl (the count); test/type discipline; static analysis manifest; port_check --write-inventory;
tools/pkgtest_way.sh for each changed test file.
