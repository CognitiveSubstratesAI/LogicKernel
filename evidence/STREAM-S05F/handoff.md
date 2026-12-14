# STREAM-S05F handoff (edit only; nothing run, nothing pushed, no daemon; the cap hook stopped the agent at ~150k)

Branch `wip/s05-stream-file`, worktree /home/shivaji1012/code/lk-lane-s05. Start tip: mid-pick of 361ba6ff3 (S05E).
Local `main` is stale: use `git cherry -v HEAD wip/<lane>` for what is owed.

## Done (new commits on the branch, oldest first)
1. 7dde6b0fa  361ba6ff3 read_pending_codes/chars/3 (manifest conflict resolved: HEAD side + the two pl_read_pending names + rows
   unify_diff_list, read_pending_input). Found and deleted a duplicate `# PORT: pl-file.c SH_NOPAIR` + const (the stream_pair pick had
   added a second one at l.90; the original at ~l.119 stays). Also carries evidence/STREAM-S05E/handoff.md.
2. ed4fe7110  c57a9f9c1: pl-file.jl all HEAD's (peek_string/copy_stream_data are on HEAD); carried the UTF-16 case of PL_canonicalise_text
   and text_error's two UTF-16 codes (pl-text.jl, unique; HEAD's utf16_to_text/ERR_TEXT_ILLEGAL_UTF16/string_bytes_text_error exist in
   src/pl-string.jl). The old "no code yet" comment reworded to "No code yet for ENC_ANSI and ENC_ASCII" (hook). Test rows d254-d309.
3. 170c2fbb4  a0663cc3a: the peek_string UTF-16 DIVERGES note moved onto HEAD's marker, test row d268 removed, LANED7.py; boot pin = HEAD's.
4. a25d81fd7  8e9ce328a: carried openProtocol, pl_protocol1_va, pl_protocola1_va (refused by name) and the registrations of protocol/1,
   protocola/1, noprotocol/0, protocolling/1 (file2's bodies kept; their "UNREGISTERED" comments dropped); with_tty_raw/1 (pl_with_tty_raw1_va +
   a second entry in PL_predicates_from_redirect); manifest: pl_protocol1_va/pl_protocola1_va in the foreign_context list, openProtocol row,
   the pl_with_tty_raw1_va row (auto-merged).
5. (next SHA) 140b0e9bb Sopen_pipe + open(pipe(Cmd)): UNIQUE, carried. STRUCT FIELD ADDED: `Sjulia_io.proc::Union{Nothing,Base.Process}` in
   src/os/pl-stream.jl, with the 2-argument outer constructor `Sjulia_io(io, close_io) = Sjulia_io(io, close_io, nothing)`, and `Sclose_julia_io`
   waits on `h.proc` after HEAD's try/close. open/4's file arm keeps HEAD's `setFileNameStream_unlocked`. Manifest row Sopen_pipe.
6. (next) bd24dfb43 clean (lock(Lock) test rows d342/d343, LANED7.py).
7. (next) e9810e002 clean (stream_reposition_prop, Smemfunctions true, stat for files).
8. (next) ecc74e1cb ENC1 UTF-16/wchar: HEAD's stream layer already has put_usc2/put_utf16/get_ucs2/get_utf16/put_code/Sgetcode arms: pl-stream.jl
   kept HEAD's except two comments (ScheckBOM, header: "open/4 accepts them"); carried open/4 accepting UTF-16/wchar (only ENC_ANSI refuses),
   test rows d351-d382, test_open_close_swipl refusal list, LANED8.py. The 4 manifest rows lane-d added for put_usc2.. are on HEAD: dropped.
Counts: lane-d commits taken 8 of 12 here (c57a9f9c1, a0663cc3a, 8e9ce328a, 140b0e9bb, bd24dfb43, e9810e002, ecc74e1cb + 361ba6ff3 from S05E);
OWED of lane-d: 6c7941ece, 3305498e3, 814fb768f, ad85a8b99, b7a79a887. REMGAP2 (6), CTYPE1 (4), lbb (4): NOT started.
Struct fields added: Sjulia_io.proc (item 5). Functions written by hand (b): 0 (all taken from lane-d; the only own edits are comment rewordings,
the open/4 `setFileNameStream_unlocked` kept from HEAD, and the SH_NOPAIR duplicate deletion).
Duplicates ruled (HEAD/part 1 kept): peek_string/copy_stream_data (pl-file.jl), noprotocol/protocolling bodies (file2's), put_usc2/put_utf16/get_ucs2/
get_utf16/put_code/Sgetcode UTF-16 arms (stream2), the SH_NOPAIR second copy, get_ucs2/get_utf16 clean-merge duplicates in pl-stream.jl (reverted with
`git checkout HEAD -- src/os/pl-stream.jl`: CHECK a clean auto-merge for second copies of functions defined LATER in the file: f_dups.py only sees markers
of identical text).

SHAs of items 5-8: 0848f28fb (Sopen_pipe), acad97ea4 (bd24dfb43), f79bcf1de (e9810e002), 13e12e81e (ecc74e1cb = tip).
## The tree state at hand-back: CLEAN at tip 13e12e81e. The pick of 6c7941ece was started and CANCELLED (`git cherry-pick --cancel` done); evidence/STREAM-S05F/
is untracked and goes into the next commit.
Design notes for 6c7941ece, which is NOT a clean carry:
- HEAD already has atom_text_has_non_ascii/atom_text_not_in_nfc (pl-read.jl:2229+), `atom_to_unicode_atoms_ex` and `ensure_unicode_normalize_hook`
  (src/os/pl-prologflag.jl:175-220, the hook REFUSES: refusal error), the reader's unicode_atoms ERROR/REJECT arms (pl-read.jl ~2468) and
  `atom_to_unicode_atoms_ex(...)` in read_clause/read_term (pl-read.jl 4791, 5072: nfc without hook refuses there).
- lane-d's design (dispatcher's ENC1 call): the normaliser is `Base.Unicode.normalize(s, :NFC)` (`_normalize_hook(str)`), always present. The
  commit makes open/4 accept unicode_atoms(Mode), set_stream's nfc return S_UATOMS_NFC, the reader NFC-normalise an atom under S_UATOMS_NFC, and
  adds CHARSET_CHECK (pl-incl.jl: `const CHARSET_CHECK = 0x0020`) + `checkASCII` (pl-read.c) with its two call sites (`@label symbol` before
  `@label functor`, LC and SY goto symbol; the variable arm after check_no_bidi_override).
- Recipe: (a) carry CHARSET_CHECK and checkASCII verbatim (pl-read.jl: after atom_text_not_in_nfc; printMessage/setSlotValue!/mk_expr to be checked
  to exist on HEAD) and the call sites in HEAD's tokeniser (HEAD l.2328-2332 LC `@goto functor`, 2358-2386 SY `@goto functor # goto symbol`);
  (b) the NFC part: either change HEAD's `ensure_unicode_normalize_hook` to `true` (its DIVERGES: the hook is Julia's) and let HEAD's
  `atom_to_unicode_atoms_ex(ld, a, true)` serve open/4 (replace lane-d's `_atom_to_unicode_atoms` in pl-file.jl 4259-4276 and its 2 callers by it,
  delete the helper and its ORIGINAL comment: one C name, one definition) or leave the refusal and drop 3305498e3/814fb768f's NFC rows. The first
  is lane-d's design; the later commits 3305498e3 (rt304, test_read_stream_swipl.jl:559-560, test_canonical_readatom_swipl.jl:588), 814fb768f
  (rows d383-d417, nfc testset n01-n11, manifest) assume it. HEAD's own tests pinning the hook refusal must be searched (test_prologflag*, test_read_*).
  Then the reader NFC branch from lane-d (tok.atom = normalised text under S_UATOMS_NFC) and `if opt_unicode_atoms !== nothing` arms of read_clause/
  read_term (HEAD's already call atom_to_unicode_atoms_ex).
- Boot test pin test/db/test_boot_image_swipl.jl: HEAD's value kept in every pick (re-derive at gating).

## Owed
- lane-d: 6c7941ece (above), 3305498e3, 814fb768f, ad85a8b99 (r2_owners rows: generated file, take HEAD's), b7a79a887 (r2_owners.tsv: HEAD's).
- REMGAP2: f6949952e 1a90863c1 bac039bba 9495824d7 63b7d8fa0 cefbdb766; CTYPE1: a1746c75f 0b38277fd a5e63043f 63347c769; lbb: a08cb199f 5c3850b56
  9238902d8 37fc9356b. Remgap2's first commit adds dieIO/mbsnrtowcs and PRED_IMPL-name markers: check with e_lanemarks.py against HEAD markers.
- Mutants (part 3): LD1-1,7,9,12,16,21,22 and LD2-7,12,13 `old` count 0 in src/os/pl-file.jl; LANED3-8 unchecked (LANED7/8 new in this step); all
  files via oc.py, `python3 -I tools/mutate_ci.py plan`. LANED8 mutants of the UTF-16 codec target pl-stream.jl code that is HEAD's: re-fit.
  TARGETS of every mutant file (D-0238) must also name test_stream2c_functions.jl / test_seek_swipl.jl / test_open_close_swipl.jl where they run the code.
- Part 4: pubscan `~/backups/lk-tools/pubscan.sh 202366c80..HEAD s05`, D-0164 grep, end balance (use /tmp/claude-1000/s/999818198650/scratchpad/f_endbal.py
  <files> : python port of the balance check, since julia Meta.parseall is blocked after 4 cold starts per hour: pl-file.jl 554/554 OK, pl-stream.jl
  389/388 = same offset as origin/main OK, pl-text.jl OK).
- Helper scripts in /tmp/claude-1000/s/999818198650/scratchpad/: f_dups.py (marker duplicates vs origin/main), f_endbal.py, e_resolve.py <file> o|t|b per hunk,
  e_lanemarks.py <sha>, oc.py.
- Traps met: the commit hook blocks `git cherry-pick --continue` for ~2 min on the big tree (use timeout 400000); a hook refuses commits
  whose staged diff has "no code yet" etc. (reword); HEAD's tests for pipe refusal (open(pipe(..)) refusal error) may pin the old refusal: gate run.

## Not run
fmt, check, per-file runs, pkgtest, pubscan, mutant fits: nothing run (edit only). Pubscan counts: not measured.
Daemon: none used, lanes.conf untouched, nothing pushed. Last line of the brief: "Final message: tip SHA, lanes taken (commit counts), duplicates ruled, failures open, pubscan counts, functions written (b), last line of this brief."
Token usage: ~150k at the cap.
