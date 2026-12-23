# STREAM-S05G handoff (edit only; nothing run, nothing pushed, no daemon; the cap hook stopped the agent at ~150k)

Branch `wip/s05-stream-file`, worktree /home/shivaji1012/code/lk-lane-s05. Start tip 13e12e81e. Local `main` is stale: use origin/main 202366c80.
`git cherry HEAD wip/<lane>` shows "+" for every pick that was edited (lane-d 17, lbb 2): that is expected, not owed work.

## Items 1 and 2: DONE (picks)
1. 1cffb49c8 S05F handoff committed alone (reworded: the commit hook refuses the status phrases it matches).
2. lane-d 6c7941ece -> fb8a7c248 (DECISION taken, see below), 3305498e3 -> 53f8a64a5, 814fb768f -> b1cf99829 (+ e8cb416bf: two manifest rows were
   duplicates of rows on HEAD, removed), ad85a8b99 and b7a79a887: SKIPPED as empty after taking origin/main's docs/r2_owners.tsv (generated file).
   OWED AT THE GATE: regenerate docs/r2_owners.tsv; rows to drop (stale otherwise, R2-OWNER-STALE): the open/4 unicode_atoms(Mode) refusal row,
   `_atom_to_unicode_atoms` set_stream nfc row, the `ensure_unicode_normalize_hook` row (that function now answers true), the read_clause
   unicode_atoms(nfc) row, the read_term unicode_atoms row, pred:get/1,2 and put/1,2 rows, the open(pipe(Command)) row; the read_clause
   row `process_comment(true) or unicode_atoms option` is renamed `process_comment(true) option` in lane-d's version (the code now has only that refusal);
   the openStream encoding / put_code / Scanrepresent / Sgetcode rows are reworded to ENC_ANSI-only (see ad85a8b99's diff). `julia tools/port_check.jl --write-inventory` and `warm.sh fmt` at the gate.
3. REMGAP2 (6 of 6): ff57e13b3 (dieIO, mbsnrtowcs, renamed markers $stream_property etc.), e9b8a2f0e, then test_remgap2.jl, REMGAP2.py, handoff, wording: all clean picks.
4. CTYPE1 (4 of 4): fda4ee93f (mkctype macro, initUnicodeAtoms), 2b41db2fc (iswctype, initEncoding, initCharTypes, modify_case_latin_1_to_wide; the old DIVERGES
   comment of the Latin-1 case was replaced by lane's), test file, CTYPE1.py. initUnicodeAtoms' comment says "the local data has no unicode_atoms field": check at the gate.
5. lbb (4 of 4): ba0d07c79 (LB7C -c/--config), c8349c2e0, 5b0d83243 (IRI hook: `_iri_hook_refused` removed, call_iri_hook/iri_hook_va/iri_hook added; HEAD's W12 tmp_file
   rows kept, lane's `_tmp_file_refused` manifest row and tmp_file refusal rows dropped because HEAD ports tmp_file/2; test_lb2b's IRI refusal rows removed, the testset renamed),
   30447c98c (tools/r2_status.jl; r2_owners.tsv from origin/main).
6. c66609cde: wording of two handoffs for the D-0164 scan, struct_fields_added.txt.

## DECISION applied to 6c7941ece (CHANGES A MAIN REFUSAL INTO A WORKING PATH: the audit must see it)
`ensure_unicode_normalize_hook` (src/os/pl-prologflag.jl) was a refusal (NotPortedError, mandatory request); it now ALWAYS answers true, the normaliser being Julia's
`Base.Unicode.normalize(s, :NFC)` (`_normalize_hook`, src/pl-read.jl, named DIVERGES: swipl loads library(unicode); swipl 10.1.20 here answers
`existence_error(source_sink, library(unicode))` for unicode_atoms(nfc), the library being absent). HEAD's `atom_to_unicode_atoms_ex(ld, a, true)` serves open/4 and set_stream
(lane-d's duplicate `_atom_to_unicode_atoms` deleted); read_clause/read_term already called it. HEAD's `atom_text_not_in_nfc` now runs the exact test through the hook
(body from lane-d, in HEAD's place; lane-d's second copy and its copy of atom_text_has_non_ascii dropped). get_token: `@label symbol` before `@label functor`
(LC and SY goto symbol, the variable arm calls checkASCII under CHARSET_CHECK = 0x0020, pl-incl.jl) and the S_UATOMS_NFC arm normalises the atom text.
Test rows that pinned the old refusal: test_open_close_swipl.jl (`[unicode_atoms(nfc)]` dropped from the refusal list), test_canonical_readatom_swipl.jl (nfc dropped from the refusal list, header),
test_read_positions_swipl.jl (read_clause nfc: `:notported` pin became `:solved`, answer `a`, a known-difference row with swipl's answer in a comment: the `ans[2] == _rps("a")` comparison is UNVERIFIED: gate decides),
test_s2a_swipl.jl header. No other hit for the old refusal in test/ (grep of nfc / unicode_normalize).

## Item 3 (mutants): ONLY MEASURED, NOT FIXED
`python3 oc.py` (old count != 1) over all mutant files: CTYPE1.py, REMGAP2.py, LBB.py, LB7C.py, LANED3.py, LANED4.py: ALL rows fit (count 1). Rows with count 0, to re-fit
against HEAD's bodies or delete (68; helper /tmp/claude-1000/s/999818198650/scratchpad/g_fit.py lists whitespace-normalised hits and missing lines):
- LANED1.py: LD1-1 7 9 12 16 21 22 ; LANED2.py: LD2-7 12 13 (the brief's list; every `old` is lane-d's own body in src/os/pl-file.jl, HEAD's differs: e.g. LD1-1 `isBlankW(c) || return PL_unify_integer(ld, chr, c)`,
  LD1-9 `s = getOutputStream(ld, stream, S_BINARY) # getBinaryOutputStream`, LD2-7 `if Scurin(ld) === Suser_input(ld)`)
- LANED5.py: LD5-3 4 5 6 7 8 9 10 11 12 13 14 19 (pl-stream.jl), 23 24 25 29 30 39 (pl-file.jl)
- LANED6.py: LD6-5 17 (pl-stream.jl), 6 7 8 9 10 11 12 14 (pl-file.jl)
- LANED7.py: LD7-3 5 6 9 15 16 (pl-file.jl), 29 (pl-stream.jl)
- LANED8.py: LD8-1 2 4 6 7 8 15 (pl-stream.jl: the UTF-16 codec is HEAD's, re-fit to HEAD's put_usc2/put_utf16/get_ucs2/get_utf16), 16 17 (pl-file.jl)
- LANED9.py (this step's pick): LD9-3 5 6 7 8 13 14 (pl-read.jl: the `get_token` rows: the tokeniser now reads `if rd.unicode_atoms == S_UATOMS_ERROR       # switch ...` with deeper indent;
  atom_text_has_non_ascii body is `for i in s:(s + len - 1)\n        b[i] >= 0x80 && return true` on HEAD (the rows' `start + i` form is lane-d's); read_term/read_clause rows end `rd.unicode_atoms = mode`), 17-21 (pl-file.jl)
For each file after the re-fit: unique ids, new != old, each `old` exactly once (oc.py), <=256 rows, `python3 -I tools/mutate_ci.py plan <file>`; TARGETS must name
test_stream2c_functions.jl, test_seek_swipl.jl, test_open_close_swipl.jl wherever the mutated code runs (D-0238), and for LANED9 the added test_read_positions_swipl.jl.
Not checked: unique ids / new != old / <=256 / plan for any file (nothing run).

## Item 4
pubscan (`bash ~/backups/lk-tools/pubscan.sh 202366c80..HEAD s05`, run at c66609cde minus the wording commit): commits=99, private-id-lines=0, term-scan-lines=16, wording-lines=4.
The term-scan lines are in evidence handoffs (the scan's own name in procedure text, "CANCELLED"): of the three in new commits (1cffb49c8 S05F handoff, e9b8a2f0e REMGAP2 handoff, ece00a0ee CTYPE1 handoff) two are reworded in c66609cde
and the REMGAP2 one was already reworded by lane's own wording commit. Old commits with a hit that need a later tree-filter: 72eb82297, 9c3b411d6, f9e243f05 (wording), 0e3b83061, 32fc831a6, 46251629e, 7ba17d152, b945f54a0, d01cd4286 (message + FILE5 handoff),
f936f2ec4 (src/os/pl-stream.jl, 1 line) = 10 commits (S05D listed 9; d01cd4286's message is new to the list or counted before: re-run pubscan at the gate). Re-run after c66609cde not done.

## Counts
Lanes taken in this step: lane-d 3 picks + 1 fix (2 skipped as generated-file-only), REMGAP2 6, CTYPE1 4, lbb 4 (all clean but 5b0d83243, ba0d07c79 and 30447c98c noted above): 17 commits + 1 fix + 2 doc.
Duplicates ruled (HEAD kept): atom_text_has_non_ascii, atom_text_not_in_nfc (body replaced in place), `_atom_to_unicode_atoms` (deleted for HEAD's atom_to_unicode_atoms_ex), manifest rows of atom_text_*, rt304 pin row (second copy), docs/r2_owners.tsv (origin/main's), `_tmp_file_refused` manifest row and refusal rows (HEAD ports tmp_file), `_iri_hook_refused` (removed by lbb).
Markers: added `# PORT: pl-read.c checkASCII`, `# PORT: pl-incl.h CHARSET_CHECK`, mkctype, initUnicodeAtoms, iswctype, modify_case_latin_1_to_wide, initEncoding, initCharTypes, dieIO, mbsnrtowcs, call_iri_hook, iri_hook_va, iri_hook (f_dups.py: no duplicated marker after each pick).
Struct fields added: none this step (evidence/STREAM-S05G/struct_fields_added.txt lists the three of S05E/S05F). Boot pin: HEAD's value kept (registers more predicates at the gate: re-derive).
Functions written by hand (b): 0 (the NFC hook `ensure_unicode_normalize_hook` body is 1 line `return true`; `atom_text_not_in_nfc` body is lane-d's moved into HEAD's definition).
Not run: fmt, check, per-file runs, pkgtest, mutants (edit only). f_endbal.py balances OK (pl-ctype.jl "diff 2" is the script's `quote` inside `esc(...)` blind spot: the macro is balanced by eye).
Daemon: none used; lanes.conf untouched; nothing pushed.
Last line of the brief: "Final message: tip SHA, lanes taken (commit counts), duplicates ruled, failures open, pubscan counts, functions written (b), last line of this brief."
Token usage: ~150k at the cap.
