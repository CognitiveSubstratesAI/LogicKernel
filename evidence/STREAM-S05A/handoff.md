# STREAM-S05A handoff: stack S05 STREAM-FILE, part 1 (edit only; no Julia run, nothing pushed, no daemon)

Branch `wip/s05-stream-file`, worktree `/home/shivaji1012/code/lk-lane-s05`, base main 202366c80 (origin/main unchanged). Tip before this handoff: `44723a883f6d8e512d849319c93c39736ed9ca6e` (51 commits); this handoff is the one commit on top: `git log -1`.
The agent ran out of context before the checks: the work below is the PICKS and their merges; the checks (items under "Left for the next piece") are NOT done.

## Lanes taken (own commits over the merge-base with main, cherry-picked in the order of the brief)
- stream2 (14 of 14): 14 clean picks (merge-base 6852d28f6).
- stream-filter (12 of 12): conflicts in src/os/pl-stream.jl (header comment, SIO_* consts: union plus SIO_CLOSE_*/SCONTROL_NONE, IOFUNCTIONS enum union, IOSTREAM fields union, S_write/S_close_wrapped/S_read dispatch union, S__seterror merged: `(s, errnum)` kept with the filter's SIO_LASTERROR branch, Snew(impl,...)/Sset_filter inserted before S__close), test/static_analysis_body.jl and manifest (JET allowlist: S_seek64 row kept beside the filter rows), tools/mutants/SFILT2.py.
  Commit "ENC_WCHAR in put_code Sgetcode" (bb4c7786b): src part DROPPED, stream2-C already ports UTF-16 and ENC_WCHAR in put_code/Sgetcode (more complete); its manifest row get_wchar and mutant rows SFILT2-W1..W11 deleted (STREAM2.py STR2C-8..15 carry them); its test file test_stream_wchar_swipl.jl kept.
- port-q6 (3 of 3): commit 1 (25 class A functions) is a duplicate of STREAM2 for 22 of 25 names: kept STREAM2's bodies; carried only what is unique: S__lock (+ field `locks`) in pl-stream.jl and Sinput/Soutput/Serror/S__getiob/Sname (ld-based, pl-file.jl); q6's ld-based Sgets/Sputs/Sreset/Slinesize const dropped. docs/architecture.md: main's. The test commit test_stream_class_a_swipl.jl is picked as is: it calls q6's signatures (Sgets/Sputs/Sreset with ld, Slinesize const) and must be re-fitted to STREAM2's (OPEN).
- lane-leftrows14 (4 of 8 taken): taken write_trie_ref and the three DOC commits (pl-tabling, pl-gc, pl-prologflag file notes). SKIPPED (4): a31e80c05 + 901e9c7e1 (formatted output Svfprintf family, Sopen_buffer, Sopen_iri_or_file: the same C names as STREAM2-F/D, which have tests and mutants), e75bd281b and afedcbd8e (state file of the skipped work; evidence/LEFTROWS14/state.md is not on the branch, read it on wip/lane-leftrows14).
  UNIQUE to the skipped commits, NOT carried: Slock/StryLock (no-mutex divergence), writeAtomText (pl-write.jl, %As); the next agent ports them from a31e80c05/901e9c7e1 with manifest rows, test (test/core_lang/test_stream_printf_leftrows14.jl on that branch) and mutants, or reports them.
- file1 (18 of 18): get_nonblank/get1/get2 on main in a fixed form: file1's copies dropped in the merge (kept re_buffer, skip_cr, pl-file.c get_ucs2 = another C function than pl-stream.c get_ucs2); SWI-Prolog.jl PL_THREAD_* on main: file1's copies dropped; file1's Sgcclose + SIO_CLOSE_TRYLOCK/FORCE consts dropped (STREAM2's stay, one manifest row); isConsoleStream, write_stream_ref etc. kept both sides. test/db/test_boot_image_swipl.jl: main's (taken at every conflict).

## C names with a marker now
`# PORT:` markers added vs main 202366c80: 132; distinct new names: 122 (python3 -I script /tmp/claude-1000/s/999818198650/scratchpad/dups.py, may be gone: it compares `# PORT: <file> <name>` counts of src/**/*.jl at HEAD and at main). Per-lane counts NOT computed.

## Duplicates STILL OPEN (marker counted twice and new vs main): the next piece must rule each
1. pl-stream.c Sfread, Sfwrite, Sread_pending, Spending: stream2 (src/os/pl-stream.jl ~l.1856-1960) AND stream-filter (~l.941-1060) both define them (Sfwrite signatures differ: (data,size,elms,s) vs (data,from,size,elms,s)). Keep one body with its manifest row; re-fit test_stream_filter/pending files and mutants (SFILT1/SFILT2 rows, STREAM2 rows) to it.
2. pl-trie.c write_trie_ref: main has one; lane-leftrows14's commit c19cc4ad2 adds a second (src/pl-trie.jl): compare, keep the better, delete the other with its manifest row and mutants.
3. SWI-Stream.h SIO_RP_BLOCK, SIO_RP_NOPOS (const twice): stream-filter and stream2 (or main).
4. pl-stream.c Snew (filter overload with `impl`), Sset_exception (pl-stream.jl core + pl-file.jl LD wrapper both marked `pl-stream.c Sset_exception`): overloads of one C name: drop one marker (a marker is followed by the definition of that name) or rule.
5. SWI-Stream.h Scontrol_function (twice), `pl-stream.c the` (StreamException comment marker, not a name), `pl-file.c put` (a truncated marker in a file1 commit): fix the marker text.
Not duplicated: pl-file.c get_ucs2 vs pl-stream.c get_ucs2 (two files).

## Struct fields: evidence/STREAM-S05A/struct_fields_added.txt (IOSTREAM +10 fields, IOFUNCTIONS +3 members, PL_global_data +1).

## Mutant files: NOT checked (the unique-ids / new!=old / old-once script and `plan` are owed). Known to need a re-fit:
tools/mutants/FILE1.py/FILE4.py/FILE6.py rows that quoted file1's Sgcclose or get_nonblank; SFILT1/SFILT2 rows on the Sfread/Sfwrite/Sread_pending/Spending bodies once item 1 is ruled; SFILT2-C6 (constructor line) re-fitted by hand to `-1, nothing, nothing, Int32(0), nothing, nothing, nothing, -1, nothing, 0` is NOT done (the `old` text there is the filter lane's old constructor line): re-fit; STREAM2.py rows whose old text sits in the IOSTREAM constructor now see the new fields. TARGETS (D-0238): STREAM2 TARGETS_IO/TARGETS_C must add the filter lane's test files (test_stream_filter_swipl.jl, test_stream_pending_swipl.jl, test_stream_wchar_swipl.jl, test_stream_exception_swipl.jl), which run the IOSTREAM constructor, S_write, S_close_wrapped, put_code and Sgetcode.

## Left for the next piece (all of it check work, nothing run)
end balance of changed src files vs main; functions defined twice (my script counts only `# PORT:` markers; do the same for `function NAME(` signatures and consts: e.g. SIO_* consts, S_control, Sread_pending); manifest rows twice (the manifest got rows from three lanes; e.g. get_nonblank/pl_get1_va/pl_get2_va rows added by file1 while main has its own); mutant checks above; the term scan of added lines and commit messages (known hit: pl-stream.jl the merged pl-stream.jl header (the old no-port marker in upper case, 3 lines) and the `Sset_filter` comment (the old absence phrase); the scan is not run on the rest); pubscan: NOT run.
Then the five other lanes (file2, lane-d, REMGAP2, CTYPE1, lbb).

## Owed gates
fmt; check incl. Pkg.test-way; changed test files on all three term types; test_type_discipline; regenerate docs/port_inventory.md, docs/r2_owners.tsv, the architecture R2 block, cost rows, code graph; boot pin (main's kept); the manual re-fit of test_stream_class_a_swipl.jl. Functions written by hand (b): 1 (S__lock was ported from port-q6 by hand into the merge; `S__seterror` and the `S_*` dispatch merges are merges of both sides); the rest is cherry-picked.
