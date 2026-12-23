# STREAM-S05E handoff (edit only; nothing run, nothing pushed, no daemon)

Branch `wip/s05-stream-file`, worktree /home/shivaji1012/code/lk-lane-s05. Start tip 9c3b411d6. The agent hit the context cap in the MIDDLE of a
cherry-pick (lane-d commit 361ba6ff3): the working tree holds a half-resolved pick, see "STATE AT HAND-BACK".

IMPORTANT: local `main` in the main repo is stale (3a4072dfe). Use `HEAD..wip/<lane>` (or origin/main 202366c80) for a lane's own commits,
never `main..wip/<lane>` (1000+ commits).

## Lane file2 (1 commit): DONE
33625c4e7 picked clean as 750184718 (noprotocol, protocolling, $cgc_params, setDynamicDefinition_unlocked!, FILE2.py, test_file2_class_a.jl).

## Lane lane-d (22 commits, HEAD..wip/lane-d): picks 1-10 of 22 done or in progress
Rule applied: almost every C name lane-d wrote is already on part 1 (file1/stream2 carry get/put/peek/byte families, see/tell, open_null_stream, the
seek layer, seek/4, set_stream_position, fill_buffer, peek_string, copy_stream_data ...). Kept part 1's body (HEAD side) for all of them,
carried only what is unique, kept lane-d's test rows and mutant files (mutants NOT re-fitted yet, see below).
Done (new SHAs in `git log --oneline 750184718..HEAD`):
1. 4ecc83f69 -> unique: pl_flush_output0_va, pl_skip1_va (+ registrations flush_output/0, skip/1, get0/1,2) and manifest rows for the two; test_lane_d_swipl.jl (d001-d069).
2. 8726eefc8 LANED1.py clean.
3. 66a5c2ddf see/tell...: src entirely part 1's; carried test rows d070-d097 and LANED2.py. (the stream_context_flags field is already on HEAD: do NOT add it again.)
4. e8ac11af9 open_null_stream: src entirely part 1's; carried test rows d098-d108 and LANED3.py.
5. 0896a6283 stream_pair/3: UNIQUE, carried (pl_stream_pair3_va, get_stream_handle pair arms, pl_close pair arms, SH_NOPAIR, getStreamWithPosition NOPAIR, registration, manifest row). docs/r2_owners.tsv and boot test: HEAD's. LANED4.py carried.
6. 9835fbb55 seek layer in pl-stream.jl: SKIPPED (whole commit duplicates stream2: Sunit_size, S_has_seek, Sseek_julia_io, S_seek64, Sseek64(_errno), Stell64, ESPIPE).
7. 3f0f24d7b seek/4 etc.: src part 1's; carried test rows and LANED5.py.
8. 2cf827b5a fill_buffer/$size_stream: carried Ssize seek-to-end branch (pl-stream.jl) and the registration of `$size_stream` (pl_size_stream2_va and size_stream MOVED above the PL_predicates_from_file table in pl-file.jl, because a const tuple needs the function defined before it); LANED6.py carried.
9. aba68a9c0 test quote fix: clean.
10. 361ba6ff3 read_pending: IN PROGRESS (see below).

STATE AT HAND-BACK (cherry-pick of 361ba6ff3 in progress, `git status` shows it):
- src/os/pl-file.jl: DONE (hunks resolved to HEAD; carried MAX_PENDING, unify_diff_list, read_pending_input, pl_read_pending_codes3_va, pl_read_pending_chars3_va before the `BeginPredDefs` marker, plus the two registrations after stream_pair). NOT checked: that no `# PORT:` marker is duplicated and that `end` balances.
- src/os/pl-stream.jl and test/db/test_boot_image_swipl.jl: reset to HEAD (`git checkout HEAD --`), correct: Sread_pending and SIO_RP_* are on HEAD (stream2/filter).
- test/static_analysis_manifest.jl: STILL HAS conflict markers (one hunk near l.4300). Resolution: take the HEAD side, then add to the `pl_copy_stream_data2_va, pl_stream_pair3_va` row `, LK.pl_read_pending_codes3_va, LK.pl_read_pending_chars3_va` and add rows
  `(LK.unify_diff_list, Tuple{LK.PL_local_data{T}, Int, Int, Vector{Int}, Bool}, false),` and `(LK.read_pending_input, Tuple{LK.PL_local_data{T}, Int, Int, Int, Bool}, false),` after that list. Check Sread_pending/re_buffer/skip_cr/get_ucs2 rows exist once (count `LK\.<name>\b`).
  (A helper exists: /tmp/claude-1000/s/999818198650/scratchpad/e_resolve.py <file> o|t|b, picks a side for every hunk of a file.)
- tools/mutants/LANED6.py + test_lane_d_swipl.jl rows are staged from the pick. Then `git add -A src test tools` and `GIT_EDITOR=true git cherry-pick --continue`.

## Lane lane-d: still to pick (in order): c57a9f9c1 (peek_string/copy_stream_data/UTF-16 case: names already on HEAD; check), a0663cc3a, 8e9ce328a
(UNIQUE: openProtocol, protocol/1, protocola/1, with_tty_raw/1; noprotocol/protocolling exist from file2 -> keep file2's), 140b0e9bb (UNIQUE: Sopen_pipe + open(pipe(..)); test rows),
bd24dfb43, e9810e002 (stream_reposition_prop), ecc74e1cb (ENC1: put_usc2/put_utf16/get_ucs2/get_utf16 on HEAD: keep HEAD's, carry only unique), 6c7941ece (unique: CHARSET_CHECK, checkASCII; atom_text_* on HEAD),
3305498e3, 814fb768f, ad85a8b99, b7a79a887 (r2_owners.tsv: generated, take HEAD's). List: /tmp/claude-1000/s/999818198650/scratchpad/laned_commits.txt (may be gone: `git rev-list --reverse --topo-order HEAD..wip/lane-d` at the start tip gives it; HEAD now contains the picked ones).
Method that worked: for each commit list its added markers (script /tmp/claude-1000/s/999818198650/scratchpad/e_lanemarks.py <sha>, flags HAVE if the marker exists at HEAD), take HEAD's side for HAVE names, carry the unique ones by hand, keep test/mutant files.
TRAP: do not run e_lanemarks while a pick is conflicted (reads HEAD via git show: safe now). Another trap: after an auto-merge check `git diff HEAD -- src | grep '^+'` for duplicates (registrations, struct fields: pl-global.jl/pl-setup.jl got a duplicate stream_context_flags once; reverted).

## Mutant files owed (lane-d): oc.py (/tmp/claude-1000/s/999818198650/scratchpad/oc.py <files>) after picks 1-3 reports `old` count 0 in src/os/pl-file.jl for LD1-1,7,9,12,16,21,22, LD2-7,12,13 (their `old` text is lane-d's own body, part 1's differs): re-fit each to part 1's body or delete; LANED3..LANED6 not checked yet. Also unique ids, new != old, <=256, TARGETS (D-0238: test_lane_d_swipl.jl plus the other files that run pl-file.jl code), `python3 -I tools/mutate_ci.py plan <file>`.

## NOT started: lanes REMGAP2 (6 commits, HEAD..wip/remgap2: f6949952e 1a90863c1 bac039bba 9495824d7 63b7d8fa0 cefbdb766), CTYPE1 (4: a1746c75f 0b38277fd a5e63043f 63347c769), lbb (4: a08cb199f 5c3850b56 9238902d8 37fc9356b).
remgap2's first commit adds dieIO/mbsnrtowcs and PRED_IMPL-name markers for stream properties: check against part 1 markers with e_lanemarks.py.

## Counts so far
Duplicates ruled (all in favour of part 1/HEAD): see/tell family (11 names), open_null_stream (5), seek layer (4), seek/4+3 (4), get/put/peek/byte families (23), fill_buffer, size_stream (HEAD's body, registered), noprotocol/protocolling (file2's kept over lane-d's), SIO_RP_*/Sread_pending/re_buffer/skip_cr/get_ucs2.
Markers added vs 9c3b411d6 (new names): file2 4 ($cgc_params etc., see its commit), lane-d unique: flush_output0, skip1, stream_pair (+ SH_NOPAIR was on HEAD), MAX_PENDING, read_pending_input, read_pending_codes, read_pending_chars (7); unify_diff_list has an ORIGINAL comment, no marker.
Functions written by hand (b): 0 new (the Ssize seek branch and the move of size_stream are 8 lines taken from lane-d's own code; all else is cherry-picked or taken from lane-d).
Struct fields added: none (evidence/STREAM-S05E/struct_fields_added.txt: not needed).
Boot test missing-foreign count (_BI_KERNEL_MISSING_FOREIGN): HEAD's value kept; registering flush_output/0, skip/1, get0/1,2, stream_pair/3, read_pending_codes/chars, $size_stream changes it: the gate run must re-derive it (lane-d's own deltas were DERIVED, not run).
Failures open: the half-resolved pick; mutant re-fits; pubscan NOT run; fmt/check/tests not run (edit only).
Daemon: none used. lanes.conf untouched. Nothing pushed.
Last line of the brief: "Stop at ~150k context; one step per agent: if a lane is unfinished, commit what is consistent and list in the handoff exactly what is owed. Final message: tip SHA, lanes taken (commit counts), duplicates ruled, markers added vs names expected, failures open, pubscan counts, functions written (b), last line of this brief."
Token usage: ~151k at hand-back (cap hook fired mid-pick, so this handoff could not be committed from inside the pick).
