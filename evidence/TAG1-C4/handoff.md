# TAG1 C4 handoff (wip/lane-tag1ar1c, on C3 4e7f668a9; REDO of the C4b commit per D-1366 item 5), forced hand-back at the 150k cap

STATE: EDITED AND COMMITTED, NOTHING RUN (no Julia, no warm.sh, no daemon), NOTHING PUSHED.
Scan range for pubscan: `ec694e9b4..HEAD` (the redo scan is recorded in the dispatcher report; run it again before any push).

COMMITS (2 over C3):
1. e6a3f90d5 ADDED: TAG1 C4a mutants Q1-Q4 (the rational trie key). tools/mutants/TAG1.py: Q1 (indirect_tagex answers INT), Q2 (unify_key
   chain without MPQ), Q3 (compile chain without MPQ), Q4 (inner T_MPZ test without MPQ); every `old` occurs exactly once in src/pl-trie.jl
   (python3 -I assert before the write); TARGETS = TRIES (the seven trie files); each id carries a (KILL RT ...) clause naming the testset
   "a rational's handle is TAGEX_INDIRECT_MPQ: interning, unify_key, compile_trie_node (TAG1 C3)" of test_trie_swipl.jl.
   `python3 -I tools/mutate_ci.py plan tools/mutants/TAG1.py` exits 0, count=53. Header comment names the C3b block.
2. (redo, new commit; the old 76701c0d0 on wip/lane-tag1ar1 stays unpushed) DOC: TAG1 C4b pointer-integer DIVERGES blocks and the GC comment sites (comments only, 14 src files, git diff: +80/-6 lines).
   pl-comp.jl six sites (_gnd_code, decompile_head!, decompileBodyNoShift!, skipArgs, argKey, arg1Key; upstream af9e2e7e pl-comp.c lines
   3706, 6252-6270, 6355, 6453, 6963, 7463); pl-trie.jl (unify_key TAG_INTEGER/TAGEX_PTRINT arm, compile_trie_node T_PTRINT/T_TRY_PTRINT,
   add_int vs add_smallint!); pl-error.jl PL_get_pointer_ex (REPLACES the pin's "any int64 is a pointer" text: af9e2e7e's PL_get_pointer takes
   a pointer integer only, pl-fli.c:2554-2580); pl-fli.jl PL_cvt_i_address; pl-prims.jl (compare tie arm pl-prims.c:1962-1970, is_address/1
   :944-953); pl-rec.jl (PL_TYPE_PTRINT 21); pl-vmi.jl (H_PTRINT, B_PTRINT, T_PTRINT, T_TRY_PTRINT not declared); pl-tabling.jl
   (tbl_get_pointer, delay_to_data); pl-termhash.jl (header item 1b; ALSO states the variant digest of a variable now follows the 8-bit
   layout, see below); pl-qlf.jl (header: qlfSaveXR belongs to the write side, which has no code here); pl-incl.jl (header block before LMASK_BITS); GC: pl-gctrail.jl
   ttag (value-identical), pl-gcsweep.jl (stale "bits 5-6" -> 6-7; update_relocation_chain: tag(val) vs indKind(val), the same for every
   chained cell because value-table words are never chained), pl-gccompact.jl (isMarkedOrIndHdr vs the two bits). Each block names the
   upstream lines, the deferral (docs/tag1_design.md Q1(a)) and one sentence on a second thread and GC (D-1303 (3)).
   No site needed a behaviour change.

REDO (D-1366 item 5): branch wip/lane-tag1ar1c was created from e6a3f90d5; the C4b comment diff was re-applied (git cherry-pick -n of
the old commit's diff) as a NEW commit whose message makes no absence claim from the start; the hook passed it on the first attempt. No marker
file of any kind was created. wip/lane-tag1ar1 and wip/lane-tag1ar1b were left untouched and are not the base.

NOT DONE (item 3 of the brief, partly): the other pins that move with the 8 mask bits. Hit by the cap before ANY test edit; no test file changed
in C4. The list below is what the grep of test/ found, with what each row needs. Constants derived by python3: 2^55-1 = 36028797018963967,
2^55 = 36028797018963968, -2^55 = -36028797018963968, -2^55-1 = -36028797018963969 (tagged range is now +-2^55; PLMINTAGGEDINT32 unchanged).
A. test/compile/test_head_code_swipl.jl (derivable, NOT yet edited; edit prepared): `_HINTS` (line ~58: add 2^55-1, 2^55, -2^55, -2^55-1, keep the
   2^56 ones), rows lp6/lp7 (lines ~257-262: the pair 2^56-1, 2^56 becomes 2^55-1, 2^55; -2^56, -2^56-1 becomes -2^55, -2^55-1) and their `want`
   lines (~272-273: `h_smallint(i:36028797018963967)`, `h_mpz(i:36028797018963968)`; `h_smallint(i:-36028797018963968)`,
   `h_mpz(i:-36028797018963969)`). The docstring of `_HINTS` says +-2^56.
B. Oracle pins that need af9e2e7e's answers (CANNOT derive: the value of a pin is swipl's, the pin move of design Q2):
   - test/core_lang/test_term_hash_pred_swipl.jl: rows th15 (2^56-1), th16 (-2^56), vs19 (2^56-1) were TAGGED at the pin and are GMP words now
     (their pinned numbers/digests change); th17/th18/vs20/vs27 were already GMP. Add boundary rows for 2^55-1, -2^55, 2^55, -2^55-1 (th and vs).
     EVERY vh/vs/cy row with a variable: the variant digest hashes the cell word `consTagged(i, TAGEX_VAR)|MARK_MASK` (pl-termhash.jl `_HASH_word!`
     'V' arm), which is `(i<<8)|MARK(bit 6)` now, `(i<<7)|MARK(bit 5)` at the pin, so each such pin (`_TH_PINNED`, `_TH_CY_PINNED`) changes. Re-pin from
     swipl af9e2e7e, not from the kernel. Also test_termhash.jl (digests equal across processes: symbolic, fine), test_bootpred3_swipl.jl bp3v* (equality
     only: fine).
   - test/db/test_record_swipl.jl r16-r19 (+ pinned line `t_r17` ~386): 2^55 and -2^55 now are NOT tagged keys; r16 (`2^55`, recordz ok) and r18
     (`-(2^55)`, type_error(key, ...)) change; the comment at line 134 already says "swipl's tagged range ends at 2^55" (it was written for another
     range reading, re-read it). New pin shape: copy r17's `t_r17 ...type_error(key,i<N>)` with N = 36028797018963968.
   - test/db/test_flag_swipl.jl fg28-fg31 (+ pinned lines ~141-143, the w_big/w_max program ~242-243): V_INTEGER holds every Int64 in the kernel; at
     af9e2e7e the oracle's `set_flag` of 2^56-1 may differ; line 274 `fl.i == LK.PLMAXTAGGEDINT` is symbolic.
   - test/core_lang/test_read_dict_swipl.jl rd135-rd141 (+ pinned ~448-449): dict keys 2^56-1 and -2^56 were small ints, are not now.
   - test/core_lang/test_arith_cells.jl lines ~31-32 (symbolic constants, comment says 72057594037927935) and ~196-202 ("edge(72057594037927936,...)"
     literal strings: check what they pin), test_arith_preds_swipl.pl t19/t20, test_arith_random_swipl.pl t130-t149 (oracle outputs `.out`).
   - test/core_lang/test_prolog_flag_swipl.pl fk(max_tagged_integer)/fk(min_tagged_integer): live oracle values, no kernel literal.
   - test/core_lang/test_numbervars_cells.jl ~100 (`_ki(72057594037927935)` "the second overflows"), test_index_swipl.jl ~252-263 (`2^56 + i`: now
     all bignums, still an index of bignum keys; the row text may say "tagged"), test/core_text/text_corpora_testlib.jl ~118 ('$VAR'(2^56-1)).
   - test/core_lang/test_tagged_ints.jl lines 2, 25-26 (comments: -2^56..2^56-1; constants are symbolic), test_decompile.jl 77-132 (2^56 rows:
     check whether `_dg(2^56 - 1)` was meant as the edge), test_fli_cla_wb.jl 318-326 (symbolic).
   - test_words.jl, test_portable_smallint, test_body_code: done in C1/C3.

UNRUN CHECKLIST (all of C1..C4; expected values come from python3 or the oracle, a mismatch is a typo to re-derive, then a finding):
1. `bash ~/backups/lk-tools/pubscan.sh ec694e9b4..HEAD <tag>` (must be all 0; run it again before any push; the scan is the D-0164 term scan).
2. `tools/warm.sh fmt` (comment lines are longer than 92, as elsewhere) and `tools/warm.sh check`; TAG1.py `old` texts must be re-fit if fmt rewraps
   src/pl-trie.jl (Q2/Q3 span two lines).
3. Per file on all three term types: test_words.jl, test_index_words.jl, test_trie_swipl.jl, test_portable_smallint_swipl.jl, test_body_code_swipl.jl,
   (+ test_rules_swipl.jl, test_attvar_wakeup.jl, the trie gen/preds/compiled files); test/test_type_discipline.jl.
4. `tools/pkgtest_way.sh <file>` one at a time per changed test file.
5. JET/AllocCheck on changed src (C4 changed comments only; C3 changed is_portable_constant and the trie key arms).
6. The TAG1 battery: tools/mutants/TAG1.py, 53 mutants; push `mutants/TAG1` at the WIP SHA before the gate; the oracle for every live differential
   must be af9e2e7e (pin move, design Q2): without it test_term_hash_pred, test_record, test_flag, test_read_dict, test_head_code, test_body_code
   disagree with the pins of 10.1.20 by design.

DAEMON: none used by this step (edit-only). lanes.conf untouched.
