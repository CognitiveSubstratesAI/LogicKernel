# STREAM-S05D handoff (edit only; nothing run but Meta.parseall, nothing pushed, no daemon)

Branch `wip/s05-stream-file`, worktree /home/shivaji1012/code/lk-lane-s05. Start tip 99862d3ee. Commits: c1492c561 (items 1-5), 8456fc1c7 and
f9a4de36d (item 6 rewordings), this handoff.

1. Review of the S05C edits against the C at the pin (pl-stream.c Svfprintf `%As` 2586-2615, pl-write.c writeAtomText 1328-1388, pl-utf8.h
   text_next_char 222-253, unquoted_text, text_has_combining): no deviation found. Noted, kept as the DIVERGES lines say: precision counted in
   elements (C: bytes, times sizeof(wchar_t) for ENC_WCHAR); `len` cut to the vector; a bad encoding/element-type pair is an ArgumentError (C would
   loop); the text goes through a String for unquoted_text/text_has_combining; a non-code-point char quotes.
2. Manifest: test/static_analysis_manifest.jl +4 rows (text_next_char Vector{UInt8}/Vector{Int32}, writeAtomText Vector{UInt8}/Vector{Int32}); the python
   edit asserted each anchor once; `git diff 99862d3ee -- test/static_analysis_manifest.jl` shows them.
3. test/files/test_stream2f_functions.jl: the two NotPortedError rows for `%As`/`%UAs` deleted; new testsets "Svfprintf: %As (writeAtomText, pl-write.c)"
   (~35 rows) and "text_next_char (pl-utf8.h)". Expected values: swipl 10.1.20 IS available (`swipl` at ~/.local/bin, the pin's version): every
   writeq value was ASKED (ab, 'a b', '', 'Ab', 'a\'b', 'a\nb', 'a\x1\b', 'a.b', '(null)', 'a ', é, e+U+0301, U+0301 alone, 中a, éé, ab<NUL>c, +, ++).
   Counts and the precision/width/encoding rows are the C's rules read from pl-stream.c (a Prolog query does not show them). Header comment says so.
   NOT RUN: the file was never executed (edit-only): a wrong row is possible; first things to check on the gate run: the `%.*As` row, the NUL row
   (6 chars, text `'ab\0c'`), `%-10As|`.
4. tools/mutants/STREAM2.py: STR2F-112..130 (19 rows, TARGETS_F; 112-120 in src/os/pl-stream.jl, 121-130 in src/pl-write.jl, new constant `W`), STR2F-25
   title reworded ("is no %As"), STR2F-53 re-fitted (`txt = ` prefix: the new `%As` branch has the same "(null)" line). 245 rows (<=256). `plan` clean;
   oc.py (old once in its file) clean for STREAM2.py and no other mutant list changed its count against HEAD. Rows NOT written because no test kills
   them: `an < 0 && return -1`, `VALID_CODE_POINT` guard, the NULL branch's `enc = ENC_ISO_LATIN_1` (equivalent: "(null)" is ASCII).
   Rows 117/118/120 and the loop shape: a mutant that makes text_next_char not advance would loop; none of the rows does that.
5. Committed c1492c561 (the handoff of S05C was staged with it, its line about known hits reworded because the status-phrase hook matched it).
6. Scans. pubscan 202366c80..HEAD s05: commits=62 private-id-lines=0 term-scan-lines=9 wording-lines=3 (before the last two rewordings the
   same, as it reads ADDED lines of every commit). Tree state after 8456fc1c7 and f9a4de36d: the diff vs main has 0 term-scan hits
   (reworded: "memory damage" in the Svsprintf note; the header marker became "No code yet"; the Sset_filter note now says "has no code here") and 0
   wording hits (test_stream2d header "implementations" matched `dies`; test_stream_filter_swipl "has a zero divisor" note). Still in the TREE and left alone:
   8 comment lines of the status-phrase kind remain in the TREE (S05A/B's port notes; find them with the status-phrase regex of the commit hook over
   `git diff 202366c80 -- src`): the brief named only two; a commit that adds or removes them trips that hook, so a reword is its own commit if wanted.
   Old commits needing a later tree-filter (count only): 9 distinct commits (8 term-scan incl. 1 message d01cd4286, plus f9e243f05 wording; 72eb82297 has
   both): 0e3b83061 32fc831a6 46251629e 72eb82297 7ba17d152 b945f54a0 d01cd4286 f936f2ec4 f9e243f05.
7. `end` balance (Meta.parseall, count of :error/:incomplete nodes; the files are src/os/pl-stream.jl and src/os/pl-file.jl: src/pl-stream.jl and
   src/pl-file.jl do not exist): pl-stream.jl 0, pl-file.jl 0, pl-trie.jl 0, pl-write.jl 0. (julia ran once per file under `allow-cold-start`.)

## Left / for the gate agent
- Per-file runs of test_stream2f_functions.jl on three term types, test_type_discipline.jl, `check`, pkgtest_way for the changed test files:
  not run. The 8 remaining status-phrase comment lines (above). fmt: not run (the new test rows may need Blue's wrapping).
- Functions written by hand (b): this step 0 new (3 reviewed: text_next_char x2 methods, writeAtomText; written in S05C). Earlier: S05B 2, S05A 1.
- Daemon: none used, lanes.conf untouched, nothing pushed.
- The brief's last line: "Stop at ~150k context. Handoff: per item what was done, findings left, pubscan counts, functions written by hand (b), brief's last line, token usage. Final message: tip SHA, per-item status, counts, functions written (b), last line of this brief."
- Token usage: ~110k at the handoff.
