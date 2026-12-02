# PORT-E2 handoff (stream_pair/3), wip/port-e1, nothing run, nothing pushed

Commits on top of 6d4d2d98: 46858f71 (code), 4775740d (test trio), 7ae24ab3 (tools/mutants/PAIR.py + rows t63-t65).

## Ported (src/os/pl-file.jl unless noted; pin 18168e62)
- SH_NOPAIR = 0x20; get_stream_handle pair branch (pl-file.c:830-880); pl_close pair branch (4702-4745);
  pl_stream_pair3_va (1231-1290) registered in PL_predicates_from_file; SH_NOPAIR at getStreamWithPosition, seek/4, set_stream/2's
  alias lookup and `$put_token`/2 (src/pl-write.jl); header comments updated; manifest row for pl_stream_pair3_va.
- docs/r2_owners.tsv: the two S2b refusal lines (`a stream pair`, `closing a stream pair`) removed (else R2-OWNER-STALE).
- DERIVED, UNMEASURED constants: test/test_r2_status.jl floor 113 -> 111; test/db/test_boot_image_swipl.jl _BI_KERNEL_MISSING_FOREIGN
  144 -> 139 (PORT-E1's four registrations -4, which the previous step had not counted, and stream_pair/3 -1; each is a system foreign
  row of the .out: lines 1347, 1909, 2109, 2110, 2047). The first run prints the PIN line; that number replaces the constant.

## Next agent (needs Julia)
1. `tools/warm.sh fmt` (long lines in the printMessage call of get_stream_handle and the get_stream_handle call in pl_stream_pair3_va
   were written unformatted), `check`, test_stream_pair_swipl.jl on all three term types, test_notrace1_swipl.jl, test_type_discipline.jl,
   and test_open_close_swipl / test_s2a_swipl / test_io / test_read_positions_swipl (the other pl_close/get_stream_handle users).
2. Unrun risks: row t24 (`stream_pair([], _, _)`: swipl answers existence_error(stream, []); the kernel's PL_get_atom on nil may answer
   differently), t52 (set_stream on a pair with the flag true answers true in swipl), '$put_token'/2 rows t61/t62, stderr warnings of
   t47-t49 (flag false) go through printMessage.
3. tools/mutants/PAIR.py: 22 rows, PAIR-21 marked equivalent (reason in the file); every `old` counted once.
