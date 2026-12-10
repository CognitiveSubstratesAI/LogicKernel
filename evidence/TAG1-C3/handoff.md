# TAG1 C3 handoff (wip/lane-tag1ar1, on C2 067a5aade), forced hand-back at the 150k cap

STATE: EDITED, NOTHING RUN (no Julia, no warm.sh, no daemon), NOTHING PUSHED. Upstream = swipl-devel af9e2e7e (~/dev-zone/swipl-devel).
Merge-base with 767bdadaa is ec694e9b4 (NOT 767bdadaa): scan range is `067a5aade..HEAD`.

COMMITTED (3 commits over C2):
1. 103979199 ADDED: TAG1 C3a — is_portable_constant runs upstream's int32 test on the word consInt(i)
   - src/pl-comp.jl `is_portable_constant`: mirrors pl-comp.c af9e2e7e:267-288 (text unchanged since 10.1.20): the word `consInt(i)` =
     `i<<8|TAG_INTEGER` must satisfy `(word)(sword)(int32_t)(uint32_t)w == w` under portable_vmi => -2^23 <= i < 2^23. The old code compared i
     with PLMINTAGGEDINT32..PLMAXTAGGEDINT32 (+-2^24, the 7-bit range), a REAL behaviour change (2^23..2^24-1 and -2^24..-2^23-1 were portable,
     now are not). DIVERGES text rewritten (term not word; pointer integer sets bit 5, inside the low 8 bits; flag read from the caller's ld =
     second thread's own; no cell held, GC moves nothing).
   - test/compile/test_portable_smallint_swipl.jl: new testset "is_portable_constant: the word of the integer must survive int32" (includes
     term_under_test.jl, type `lk_term_type(Union{Int64,Float64,String,BigInt,Rational{BigInt}})`; edges pinned from python3: 2^23-1 yes, 2^23 no,
     -2^23 yes, -2^23-1 no, 2^24-1 no; flag cleared: all tagged yes). NEW COST: that file now needs the three term types (it was DefaultTerm only).
   - test/compile/test_body_code_swipl.jl: rows eb7-eb10 and ub13 moved to 2^23 boundaries; new rows ub17, ub18, eb16, eb17; the ld2 row 8388608.
     NOTE test_rules_swipl.jl e2/n3 (16777216, -16777217) still non-portable, answers unchanged (semantics, not instruction choice): untouched.
   - docs/architecture.md: the two +-2^24 lines.
2. d9003afec ADDED: TAG1 C3a mutants P1-P9 in tools/mutants/TAG1.py (49 mutants after; plan exit 0; each old counted once; none equivalent).
   TARGETS gained PS (test_portable_smallint), AW (test_attvar_wakeup) and BC, RU through `PCT`.
3. 1c6b4ba95 DOC: the stale `_tk` docstring of test_trie_swipl.jl (key & TAGEX_MASK, 0x3f; 64/65 instead of 32/33).

UNCOMMITTED IN THE WORKTREE (the cap hook blocked the commit; first thing for the next agent: `git status`, review `git diff`, commit):
- src/pl-trie.jl: rational trie keys. `indirect_tagex` returns TAGEX_INDIRECT_MPQ for NUM_RATIONAL (pl-indirect.c create_indirect af9e2e7e:321
  `consTagged(index, tagex(val))`); `unify_key` (~2104) chain gets `|| tx == TAGEX_INDIRECT_MPQ` (pl-trie.c af9e2e7e:3287-3290);
  `compile_trie_node` (~3577) chain gets it and its inner `if tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ` (T_MPZ, pl-trie.c :5033-5043,
  `case TAG_INTEGER` covers both); comments updated. The compile_trie_value site (~3485) needs nothing (else-branch is T_MPZ).
- test/core_lang/test_trie_swipl.jl (appended): `_tr_rational_rows` + testset "a rational's handle is TAGEX_INDIRECT_MPQ: interning, unify_key,
  compile_trie_node (TAG1 C3)": handle tagex/valTagged rows, a unify row (g(1r3) vs g(2r3) false, vs g(1r3) true), a compile row (`T_MPZ in codes`).
  Hand-written, unrun: slot arithmetic copied from `_tr_unify_rows` (slot i is reference t+i-1).
- NOT WRITTEN YET (the bash that would write them was blocked): mutants Q1-Q4 for TAG1.py, TARGETS = TRIES, file src/pl-trie.jl, KILL = the RT testset:
  Q1 delete line `    k == NUM_RATIONAL && return TAGEX_INDIRECT_MPQ\n`;
  Q2 unify_key chain without `|| tx == TAGEX_INDIRECT_MPQ` (old `    elseif tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ ||\n        tx == TAGEX_INDIRECT_STRING || tx == TAGEX_INDIRECT_FLOAT\n        v = extern_indirect(st.tr`);
  Q3 compile chain without it (old `            elseif tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ ||\n                tx == TAGEX_INDIRECT_STRING || tx == TAGEX_INDIRECT_FLOAT\n`);
  Q4 the inner `if tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ    # case TAG_INTEGER: both kinds are T_MPZ` loses the MPQ (a rational is then emitted as T_FLOAT).
  Count each `old` once by a python3 -I script, then `python3 -I tools/mutate_ci.py plan tools/mutants/TAG1.py` (expect 53). Update the header comment of
  TAG1.py (C3 rational keys).

LEFT FOR C4 (not done, in order of the C2 handoff / design note 4.3 hazard 3):
- The GC comment sites (pl-gc*.jl: `ttag` value-identical; isMarkedOrIndHdr, indKind) and the pointer-integer DIVERGES blocks to REPLACE (not add):
  pl-comp.jl 6 pointer-integer sites (H_PTRINT/B_PTRINT in compileArgument/decompile; upstream af9e2e7e pl-comp.c ~1099, 1743-1770, 1837, 2012),
  pl-trie.jl `extern_indirect` / the TAGEX_PTRINT key case (pl-trie.c:3321, 4752-4757, 5084-5086: T_PTRINT/T_TRY_PTRINT), pl-fli.jl PL_get_pointer,
  pl-error.jl PL_get_pointer_ex, pl-prims.jl compare_primitives and is_address/1, pl-rec.jl PL_TYPE_PTRINT, pl-vmi.jl (VMIs not declared),
  pl-tabling.jl, pl-qlf.jl, pl-termhash.jl, the pl-incl.jl header. Design note Q1(a): DEFER at the term level (kernel has no pointer-integer term);
  each such block needs one sentence on a second thread and GC (D-1303 (3)) and the exact swipl lines.
- Other pins that move with LMASK_BITS 8 and were NOT re-read: test_rules_swipl.jl boundaries (optional), test_tagged_ints.jl, test_head_code_swipl.jl
  (H_SMALLINT near 2^55), test_record_swipl.jl, test_numbervars_cells.jl, test_prolog_flag_swipl.jl (oracle values).

UNRUN CHECKLIST (all of C1..C3; expected values come from python3, a mismatch is a typo to re-derive then a finding):
1. `tools/warm.sh fmt` (lines were hand-wrapped to 92; comment lines are longer, as elsewhere) and `tools/warm.sh check`.
2. Per file on all three term types: test_words.jl, test_index_words.jl, test_trie_swipl.jl, test_portable_smallint_swipl.jl, test_body_code_swipl.jl
   (+ test_rules_swipl.jl, test_attvar_wakeup.jl, the trie gen/preds/compiled files for rationals); test/test_type_discipline.jl.
3. `tools/pkgtest_way.sh <file>` one at a time per changed test file.
4. JET/AllocCheck (is_portable_constant allocates nothing: UInt32/Int32 reinterpret; check the static manifest row `(LK.is_portable_constant, Tuple{LD, T}, true)`).
5. The TAG1 battery (tools/mutants/TAG1.py, 49 now, 53 with Q1-Q4), push `mutants/TAG1` at the WIP SHA before the gate; the oracle for test_body_code's
   live differential must be af9e2e7e (the pin move, design note Q2).
6. Scan: `bash ~/backups/lk-tools/pubscan.sh 067a5aade..HEAD tag1c3` (NOT RUN: blocked by the cap hook; the added text avoids the D-0164 terms by design).
