# STREAM-S05C handoff (edit only; nothing run, nothing pushed, no daemon)

Branch `wip/s05-stream-file`, worktree /home/shivaji1012/code/lk-lane-s05. Start tip c1bbf8136. The agent hit the 150k cap hook in the middle of item 3
(writeAtomText): items 1 and 2 are COMMITTED, item 3 is HALF DONE AND UNCOMMITTED in the worktree, items 4 and 5 are OWED.

## Done and committed
1. 6c2629645 (item 1): mutant rows re-fitted: FILE1 FI16 FI23; FILE4 FL15 FL22 FL24; SFILT1 D2 D3 E2 (E3 deleted: the merged Sfread follows pl-stream.c and has no
   size 0 guard, a comment line in SFILT1.py says so); SFILT2 A6 A8 A12 C6; STREAM2 STR2-13 STR2D-18. Sweep over ALL tools/mutants/*.py (script
   /tmp/claude-1000/s/999818198650/scratchpad/sweep.py, compares `old` counts at HEAD and in main 202366c80's mutant files): rows with count 1 on main and not now:
   S2A-Q5 (stream_file_name_propery now walks `downstream`), SEEK-seterror-no-errno, SEEK-hasseek-string, SEEK-memfile-errno, SEEK-spending-zero,
   LEFTROWS11-H4 (STACK-LANES1C imports it): all re-fitted in the same commit. The rows that were already 0 or 2-3 on main (ARGINL-D3, AV5-V3, AV6-*, BLOB-M8,
   DICT-*, ENG3-*, FW-*, G1C-P1, LB2*, LB7-*, P1-A9, Q10-*, RDDICT-O1, S1-65) are main's and left alone. S2A-T14's `equivalent=` file:line claim re-read and
   updated (pl-stream.jl:551, :550-553, :509-548, :521; pl-file.jl:4107). Other `equivalent=` rows in AV5 O1B O1B2 O1B3 S1 TB3 TOP1B WR2C ZIP1 cite src line
   numbers that were stale already on main: NOT re-read (listing: grep `equivalent=` with `pl-(stream|file|trie|write).jl:<n>`).
2. 99862d3ee (item 2): STREAM2.py: new list FILT (test_stream_filter_swipl.jl, test_stream_pending_swipl.jl, test_stream_wchar_swipl.jl,
   test/core_lang/test_stream_exception_swipl.jl) appended to TARGETS_IO and TARGETS_C; SFILT2.py TARGETS = sorted(set(TP+TW+TX+TEX)) (adds test_stream_exception_swipl.jl
   and test/foreign/test_exceptions_swipl.jl); LEFTROWS14C.py had no TARGETS (plan refused): `TARGETS = TTRIE`. `python3 -I tools/mutate_ci.py plan` is clean on FILE1 FILE4
   FILE6 LEFTROWS14C S05A SFILT1 SFILT2 STREAM2 SEEK S2A LEFTROWS11 STACK-LANES1C.

## Item 3, writeAtomText: UNCOMMITTED edits in the worktree (git status shows src/os/pl-stream.jl and src/pl-write.jl modified)
Written (read pl-write.c 1328-1388, pl-utf8.h 222-253, pl-stream.c 2591-2615 at the pin):
- src/os/pl-stream.jl: `# PORT: pl-utf8.h text_next_char`, two methods (bytes for ANSI/Latin-1/UTF-8, `Vector{Int32}` for ENC_WCHAR = get_wchar with a 4-byte wchar_t),
  before `_svf_text_chars` (its ORIGINAL comment reworded); the Svfprintf header comments reworded (no upper-case no-port marker any more, "no code yet");
  the `%As` refusal (NotPortedError) REPLACED by the C branch: `_sva_cstr`, NULL -> "(null)" in ENC_ISO_LATIN_1, precision = length in elements, `writeAtomText(s, atext, alen, enc)`,
  `an < 0 && return -1`, `printed += an`, `i += 2; continue`.
- src/pl-write.jl: `# PORT: pl-write.c writeAtomText` (after putQuoted), method over `AbstractVector{T}` with T in UInt8/Int32; local `quote_c` (quote is a Julia keyword);
  ArgumentError for a bad encoding/element-type pair; chars -> String for unquoted_text/text_has_combining; a non-code-point char quotes.
NOT DONE (the tree is inconsistent until these are done: test_stream2f_functions.jl still expects NotPortedError for `%As`):
a. test/static_analysis_manifest.jl: add after `(LK._svf_text_chars, ...)` (l.6455) `(LK.text_next_char, Tuple{Vector{UInt8}, Int64, LK.IOENC}, false)` and the Vector{Int32} one;
   after `(LK.putQuoted, ...)` (l.6872) `(LK.writeAtomText, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, LK.IOENC}, false)` and the Vector{Int32} one. (The python edit was blocked by the cap: check `git diff test/`: expected empty.)
b. test/files/test_stream2f_functions.jl l.184-185: delete the two `@test_throws LK.NotPortedError _s2f("%As"/"%UAs", "x")`; add a testset "Svfprintf: %As (writeAtomText, pl-write.c)" with the rows of
   `git show 901e9c7e1:test/core_lang/test_stream_printf_leftrows14.jl` l.178-198 (expected values are swipl 10.1.20 writeq's; adapt `_pf(fm, arg)` to `_s2f(fm, arg)`: a `%UAs` arg is a Vector{UInt8}),
   plus `%WAs` with `Int32[...]`, `%.0As`, the `len == -1` form of writeAtomText called directly (`LK.writeAtomText(s, UInt8[0x61,0x62,0x00,0x63], -1, LK.ENC_UTF8)` == 2), an ArgumentError row (`ENC_WCHAR` with bytes), a combining-mark row (`"é"` is quoted: `text_has_combining`).
   Also update the header line 1-4 of that test file and l.47's comments if they mention the refusal; STREAM2.py rows STR2F-25/26 keep their `old` (the condition line is unchanged); reword row 25's title "is refused too" to "is no %As".
c. tools/mutants/STREAM2.py: add rows (TARGETS_F) from `git show 901e9c7e1:tools/mutants/LEFTROWS14.py` A1-A7, re-fitted to the new text: A1 `atext = Vector{UInt8}(codeunits("(null)"))` -> "(nil)"; A2 `alen = arg2` -> `arg2 + 1`; A3 `printed += an` -> `an + 1`;
   writeAtomText rows in `src/pl-write.jl`: `quote_c = Int('\'')` -> `Int('"')`, the opening quote not counted, unquoted count `printed += 1` -> 2, `flags = PL_WRT_CHARESCAPES` -> `flags = 0`, the `len == -1` branch, `len = min(len, length(text))`, `VALID_CODE_POINT`, the ENC_WCHAR `enc != ENC_WCHAR`, `text_next_char`'s UTF-8 / Latin-1 arms; the file key `W = "src/pl-write.jl"` and for pl-write.jl rows the TARGETS stay TARGETS_F (the only test that calls writeAtomText). The doc line of STREAM2.py's header mentions the refusal? (grep "NotPorted" tools/mutants/STREAM2.py).
   Run oc.py (`python3 -I /tmp/claude-1000/s/999818198650/scratchpad/oc.py tools/mutants/STREAM2.py`) and `plan`.
d. Commit (git add, then git commit in separate calls) with a message naming the changed refusal; the hook may demand test evidence: leave staged and report.

## Owed: item 4 (term scan), item 5 (`end` balance)
- `~/backups/lk-tools/pubscan.sh 202366c80..HEAD s05` in the worktree plus the D-0164 word-boundary grep. Known hits: the three-line upper-case marker in the merged pl-stream.jl file header (a different place from the Svfprintf block, which the uncommitted edit above reworded), and a comment of Sset_filter that says a hook list has no entry. Old commit messages with banned words need a later tree-filter: not scanned.
- Meta.parseall once per touched src file: pl-stream.jl, pl-file.jl, pl-trie.jl, pl-write.jl. Not run.

## Counts / functions written (b)
- Functions written by hand (b): 3 in the uncommitted edit (text_next_char x2 methods, writeAtomText; the Svfprintf branch is an insertion) + 0 committed this step (items 1-2 are mutant text only). Earlier pieces: S05B 2 (Slock, StryLock), S05A 1 (S__lock).
- pubscan: not run.
- Daemon: none; lanes.conf not touched; nothing pushed.
- Token usage: ~150k at the cap hook (blocked every Bash after the manifest edit attempt).
- The brief's last line: "Stop at ~150k context. Handoff: per item what was done, findings left, pubscan counts, functions written by hand (b), brief's last line, token usage. Final message: tip SHA, per-item status, counts, functions written (b), last line of this brief."
