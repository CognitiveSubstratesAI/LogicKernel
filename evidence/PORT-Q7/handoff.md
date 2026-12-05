# PORT-Q7 handoff (src/os/pl-file.c class A)

Branch wip/port-q7 off origin/main 6ef672048. Edit-only: nothing was run (no Julia). Code commit 27cc6f2fb.
NOTE: that commit's message came out as ONE long subject line (the heredoc had no blank line after the subject);
the next agent should `git commit --amend` it to subject + blank + body + the Co-Authored-By line (branch is unpushed).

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

## NOT done: the test file (owed)
Write test/files/test_file_class_a_swipl.jl (header `TERM TYPES PER CHUNK: ALL` style as test/foreign/test_fli_class_a_swipl.jl in lk-portq5;
engine from `_rdb(...)` in test/core_lang/rules_common.jl, db.ld has initIO'd streams). Plan, expected values already taken from swipl 10.1.20:
- put/1,2 through `_rcall(db, goal)` with the current output a `Sopenmem(bufp, sizep, "w")` stream (encoding ENC_UTF8), alias via
  `LK.aliasStream(gd, s, sym)`: put(97) -> "a"; put(233) -> bytes C3 A9; put(foo) -> exception type_error(character,foo);
  put(-1) -> type_error(character_code,-1); put(_) -> instantiation_error; put(nostream,97) -> existence_error(stream,nostream);
  put(1,97) -> domain_error(stream_or_alias,1); put(user_input,97) -> permission_error(write,stream,user_input);
  put(alias, 98) writes "b".
- PL_get_stream_handle: `user_output` -> Suser_output(ld); `foo` -> nothing + existence_error(stream,foo); integer 1 -> domain_error(stream_or_alias,1);
  a blob from PL_unify_stream(ld, t, s) -> s. PL_get_stream_from_blob(ld, a, SIO_INPUT) on an output-only blob -> nothing +
  permission_error(read,stream,<blob>) (swipl: get_char on a null stream); with SIO_NOERROR -> nothing and no exception.
- symbol_not_a_stream -> false + domain_error(stream_or_alias, foo); newline_domain_error(ld, detect, "detect only allowed for input streams") ->
  false + domain_error(newline, detect) (swipl: open(F,write,S,[newline(detect)])).
- setFileNameStream_unlocked/fileNameStream round trip; `''` and `nothing` forget; getExistingStreamContext: nothing for a fresh Sopenmem,
  the number after getStreamContext, non-nothing for the standard streams.
- referenceStandardStreams/unreferenceStandardStreams: `.references` delta per distinct stream = number of SNO_* indices holding it.
- PL_acquire_stream: s, then nothing after Sclose (magic SIO_CMAGIC); PL_current_input/output === Scurin/Scurout, nothing when unset or closed;
  _PL_stream(ld, 1) === Suser_output(ld), _PL_stream(ld, SNO_PROTOCOL) === nothing; PL_release_stream_noerror true.
Mutant rows: none written yet.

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
