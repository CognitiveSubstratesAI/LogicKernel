# TAG1 C5 handoff (wip/lane-tag1ar1c, on C4 0fbd8f0b7)

STATE: EDITED AND COMMITTED, NOTHING RUN (no Julia, no warm.sh, no daemon), NOTHING PUSHED.
Scan range for pubscan: `ec694e9b4..HEAD`. The C4 handoff's UNRUN CHECKLIST (evidence/TAG1-C4/handoff.md, items 1-6) stands unchanged
and now also covers the files below (per file on all three term types, then `tools/pkgtest_way.sh <file>`, one at a time).
The tip SHA is in the dispatcher report (this file cannot name its own commit).

ORACLE: none at af9e2e7e. ~/dev-zone/swipl-devel is a source checkout (working tree at cf6960c29, af9e2e7e is in its history, read with
`git show af9e2e7e:<file>`); tools/SWIPL_VERSION still pins 18168e629 (10.1.20); no af9e2e7e build exists locally. Constants (python3 -I):
2^55-1 = 36028797018963967, 2^55 = 36028797018963968, -2^55 = -36028797018963968, -2^55-1 = -36028797018963969.

## Applied (formula-derivable; each commit message says so)
- C5a test/compile/test_head_code_swipl.jl: `_HINTS` +4 edges (2^56 ones kept), rows lp6/lp7 and their `want` lines (h_smallint/h_mpz at the
  new edges). The prepared edit of the C4 handoff section A, with the python3 constants.
- C5b test/db/test_record_swipl.jl: r16..r19 = 2^55-1 (ok), 2^55 (type_error key), -(2^55) (ok), -(2^55)-1 (type_error key); pins t_r17 and
  t_r19 derived from getKeyEx (`isAtom || isTaggedInt`, pl-rec.c af9e2e7e:2390-2400). CORRECTION to the C4 handoff: r18 (-(2^55)) does NOT
  change (-2^55 is the lowest tagged integer); the rows that moved are r16/r17/r19. A comment above `_RC_PINNED` says t_r17/t_r19 are formula
  pins to re-pin from the oracle.
- C5c test/db/test_flag_swipl.jl fg28-fg31 (rows and the two integer pins), w_big/w_max; src/pl-flag.jl comment only. set_flag takes V_INTEGER
  only for the tagged range (pl-flag.c af9e2e7e:181, `int_range_error` for V_MPZ); the error pins are unchanged.
- C5d test/core_lang/test_read_dict_swipl.jl rd135-rd138, rd140, rd141 and pins t_rd140/t_rd141 (is_dict_key = atom or tagged int, pl-dict.c).
  rd139 (2^60-1) unchanged.
- C5e test/core_lang/test_arith_cells.jl: the three edge literals ("edge(...)", "bt_edge(...)") follow `_AC_MAXT`; test_numbervars_cells.jl:
  the overflow start is PLMAXTAGGEDINT.
- C5f test/core_lang/test_tagged_ints.jl: comments only (constants are symbolic); test/compile/test_decompile.jl: a pair 2^55-1/2^55 added.

## Needs oracle at af9e2e7e (NOT edited; file, row, formula/reason)
- test/core_lang/test_term_hash_pred_swipl.jl th15 (2^56-1), th16 (-(2^56)), vs19 (2^56-1): were tagged, are GMP words now; the pinned
  numbers/digests change; their value is swipl's term_hash/variant_sha1, not derivable. Boundary rows th/vs for 2^55-1, -2^55, 2^55, -2^55-1
  to add WITH their oracle pins; vs27 comment (line ~275) says vs19 is the last tagged one: re-read after re-pinning.
- test_term_hash_pred_swipl.jl `_TH_PINNED`, `_TH_CY_PINNED`: EVERY vh/vs/cy row with a variable: the variant digest hashes the variable cell
  word `consTagged(i, TAGEX_VAR)|MARK_MASK` (pl-termhash.jl `_HASH_word!`, 'V' arm), (i<<8)|bit 6 now, (i<<7)|bit 5 at the pin: re-pin all.
- test/core_lang/test_arith_preds_swipl.pl t19/t20/t21 (succ at the old 2^56 edge, line 27-29) and test_arith_preds_swipl.out; the answers
  (succ(2^55-1,X)) are derivable but the `.out` is the oracle's whole output: regenerate from the oracle, then move the literals.
- test/core_lang/test_arith_random_swipl.pl t130-t134, t138-t141 (seeds/states at the old edge, lines 138-149) and test_arith_random_swipl.out:
  random streams, not derivable.
- test/core_text/text_corpora_testlib.jl lines 118-120 ('$VAR'(2^56-1) ... -2^56-1): a corpus read by six core_text files (read_positions,
  read_term, roundtrip, write, canonical_readatom, write_family); left unchanged (the entries are still valid inputs, now bignum probes); adding
  the 2^55 edges changes the corpus length for every user: do it together with their oracle pins, if any file pins by index.
- test/db/test_index_swipl.jl lines 252, 263 (`2^56 + i`): no pinned value; now simply a bignum key as 2^56 already was at the pin; left alone.
  If an H_SMALLINT edge row is wanted, a new row with an oracle comparison.
- test/core_lang/test_prolog_flag_swipl.pl fk(max_tagged_integer)/fk(min_tagged_integer): live oracle values, no literal: the oracle at af9e2e7e
  decides, nothing to edit.
- Already fine or symbolic: test_fli_cla_wb.jl 318-326, test_termhash.jl, test_bootpred3_swipl.jl (equality only), test_words.jl,
  test_portable_smallint_swipl.jl, test_body_code_swipl.jl (C1/C3).

REMEMBER (D-1311 (4), D-1366 (5)): no marker file of any kind by hand; no reword of a blocked message.
