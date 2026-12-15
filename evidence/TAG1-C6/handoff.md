# TAG1 C6 handoff (wip/lane-tag1ar1d, redo of wip/lane-tag1ar1c)

STATE: EDITED AND COMMITTED, NOTHING RUN (no Julia, no warm.sh, no daemon), NOTHING PUSHED. This branch replaces wip/lane-tag1ar1c, whose
history holds commit 5a25cca24; that commit is never pushed. It is the C5 tip 1e714a10b plus four commits (list at the end). Scan range for
pubscan: `ec694e9b4..HEAD` (ec694e9b4 = merge-base with origin/main). The C4 handoff's UNRUN CHECKLIST (items 1-6) stands and also covers
test/compile/test_body_code_swipl.jl (per file, all three term types, then `tools/pkgtest_way.sh`). Constants from python3 -I:
2^55-1 = 36028797018963967, 2^55 = 36028797018963968, -2^55 = -36028797018963968, -2^55-1 = -36028797018963969.

## ORACLE CHECK
No af9e2e7e oracle was queryable. `tools/SWIPL_VERSION` pins 18168e62 (10.1.20), `~/.local/bin/swipl` is 10.1.20,
`~/dev-zone/swipl-devel/build-local` is 10.1.13 (max_tagged_integer 72057594037927935, 7 mask bits), `~/dev-zone/swipl-devel/build` holds no
libswipl. No pin in this step comes from an oracle; every value is arithmetic from the range or from the C text (pl-comp.c af9e2e7e:4770,
isInlineInt).

## DONE
1. 1d250f915 (C6a) test/compile/test_body_code_swipl.jl, a C5 miss: the C5 handoff listed the file as fine, but its `_BC_ARITH_O` rows ic1-ic4
   sat on the 2^56 edge. `compileArithArgument` emits A_INTEGER only for `isInlineInt` (pl-comp.c af9e2e7e:4770-4777, else A_MPZ/A_MPQ) and
   `_gnd_code` takes that from the tagged range, so 2^56-1 and -2^56 are a_mpz now. ic1-ic4 and their `_BC_ARITH_DECOMPILED` pins move to
   2^55-1 / 2^55 / -2^55 / -2^55-1; ic5, ic6 (Int64 2^56-1, -2^56, a_mpz) are new; both tables grew by two rows (the `length ==` test still
   holds). Same commit, comments and doc rows: src/pl-gmp.jl (tagged range +-2^55), src/pl-arith.jl (`max_tagged_integer` at af9e2e7e),
   docs/architecture.md rows 797 (the size-word list loses `mpq_size_stack`; a rational is marked by `KIND_MPQ`), 3162, 3230, 3330, 7694.
   Line 3204 stays: it records the 10.1.16 probe, dated.
2. 7c3abc5c8 tools/mutants/RDDICT.py: the RDDICT-D3 id text named the rows at the 2^56 edge; now 2^55, -2^55-1, 2^60-1 (old/new unchanged;
   `tools/mutate_ci.py plan` exits 0, count 53; TAG1.py plan exits 0, count 53).
3. 4de30175a comment text (3 files, 9 insertions, 9 deletions): src/pl-comp.jl at three H_PTRINT/B_PTRINT sites (decompile_head! ~5039,
   decompileBodyIter ~5330, argKey ~6133) and the `_gnd_code` docstring (~1547); src/pl-qlf.jl:20; test/compile/test_head_code_swipl.jl:253.
   Each site now states what was read, in these terms.
   - `git grep -n -w H_PTRINT -- src test` lists comments only; src/pl-vmi.jl:50-53 states that H_PTRINT, B_PTRINT, T_PTRINT and T_TRY_PTRINT are
     not declared in the opcode table; `_gnd_code` (pl-comp.jl ~1551) returns B_/H_SMALLINT, B_/H_MPZ, MPQ, FLOAT, STRING and ATOM codes for a
     ground value. So decompile_head!, decompileBodyIter and argKey meet only the SMALLINT and MPZ codes for an integer.
   - `git grep -n -w qlfSaveXR -- src` returns the one comment at src/pl-qlf.jl:19-20; qlfSaveXR belongs to the write side of the state file, and the
     comment at pl-qlf.jl:19-20 is the only mention.
   - test_head_code_swipl.jl:253: no af9e2e7e build was queried for that row (see ORACLE CHECK).
   - `_gnd_code` docstring: the 10.1.16 probe (7 mask bits: 2^56-1 and -2^56 are h_smallint) is kept dated; af9e2e7e has 8 mask bits, so the
     edge there is 2^55-1 / -2^55, derived from the range and still to be probed.
4. 83a5ca2bf evidence/TAG1-C1/handoff.md and evidence/TAG1-C4/handoff.md: the lines on O_BIG_ADDRESS and qlfSaveXR reworded (what the code
   holds: no code for O_BIG_ADDRESS, two comments name it in src/pl-error.jl and src/pl-prims.jl; qlfSaveXR on the write side).

## ORACLE-PROBE LIST (dispatcher; each needs swipl af9e2e7e; values NOT derivable, nothing edited)
Run each query on the oracle, pin the answers, and where noted move the literals. All in test/:
1. core_lang/test_term_hash_pred_swipl.jl rows th15 (2^56-1), th16 (-(2^56)), vs19 (2^56-1): `X is 2^56-1, term_hash(X, R)` / `variant_sha1`;
   th16 `X is -(2^56)`. They are GMP words now. New rows to add WITH the pins: th and vs for 2^55-1, -(2^55), 2^55, -(2^55)-1. After
   re-pinning re-read the vs27 comment (~276: "vs19 is the last tagged one").
2. same file, `_TH_PINNED` and `_TH_CY_PINNED`: EVERY vh/vs/cy row with a variable. The digest hashes the variable cell word, `(i<<8)|bit 6`
   now, `(i<<7)|bit 5` at the pin (pl-termhash.jl `_HASH_word!`, 'V' arm). Query each row's goal with `variant_sha1/2` / `variant_hash/2` and
   `term_hash/2` on the oracle and replace the pinned digest.
3. core_lang/test_arith_preds_swipl.pl t19, t20, t21 (lines 27-29; `succ(72057594037927935,X)`, `succ(72057594037927936,X)`,
   `succ(X,72057594037927937)`): the answers at the new edge are plain arithmetic (2^55 = 36028797018963968 etc.), but the `.out` is the
   oracle's whole output (header of test_arith_preds_swipl.jl), so regenerate `test_arith_preds_swipl.out` from the oracle, then move the
   literals to succ(36028797018963967,X), succ(36028797018963968,X), succ(X,36028797018963969). The present rows still pass (the answers do
   not depend on the edge).
4. core_lang/test_arith_random_swipl.pl t130-t134 (seeds, lines 138-142) and t138-t141 (states, lines 146-149) and
   test_arith_random_swipl.out (lines ~137-143): random streams of the oracle; move the literals to the 2^55 edge only together with the new `.out`.
5. core_text/text_corpora_testlib.jl lines 118-120 (`'$VAR'(72057594037927935)` .. `-72057594037927937`): still valid corpus inputs (bignum
   probes now). Adding the 2^55 edge entries changes the corpus length for the six core_text files that read it; add them together with an
   oracle run of those six files' differentials.
6. db/test_index_swipl.jl 252, 263 (`2^56 + i`): no pin; an H_SMALLINT edge row (2^55-1 as a clause key) needs an oracle comparison.
7. core_lang/test_prolog_flag_swipl.pl `fk(max_tagged_integer)` / `fk(min_tagged_integer)`: no literal; the oracle decides; expected
   36028797018963967 and -36028797018963968 at af9e2e7e (a check, not an edit).
8. test_body_code_swipl.jl ic1-ic6 (C6a) and every row C5 moved are formula pins: re-run them against the af9e2e7e oracle when one exists; at the
   pinned oracle (7 mask bits) they differ by design.

## UNCHECKED
- All of C1..C6 (nothing was run). Expected values come from python3 and the C text; a mismatch is a typo to re-derive, then a finding.
- `_BC_ARITH_O` ic5/ic6 use `_bg(2^56 - 1)` as an Int64 term: that this reaches the MPZ branch of `_gnd_code` (`integer_is_int64` true, range
  test false) is read from the code, not run.
- test_write_cells.jl 105-106 prints f(2^56): value-agnostic, unchanged.

## GATE STEPS OWED (unchanged from C4/C5)
pubscan `ec694e9b4..HEAD`, D-0164 grep over diff and messages; `tools/warm.sh fmt`, `check`; per file on all three term types: test_words,
test_index_words, test_trie_swipl, test_portable_smallint_swipl, test_body_code_swipl, test_head_code_swipl, test_record_swipl, test_flag_swipl,
test_read_dict_swipl, test_arith_cells, test_numbervars_cells, test_decompile, test_tagged_ints (and the trie files, test_rules_swipl,
test_attvar_wakeup); `test/test_type_discipline.jl`; `tools/pkgtest_way.sh <file>` one at a time per changed test file; push `mutants/TAG1` at
the WIP SHA, branch-gate, then `gate/tag1` and `mutants/TAG1` at the same SHA. The oracle for the live differentials must be af9e2e7e (pin
move, design Q2).

DAEMON: none used (edit-only). lanes.conf untouched. No marker file and no escape comment of any kind was written.
