# TAG1 C1 handoff (wip/lane-tag1ar1, base ae51de954), forced hand-back at the 150k cap

STATE: EDITED, NOT COMMITTED (the cap hook blocked `git commit`), NOTHING RUN, NOTHING PUSHED. `git diff` in ~/code/lk-lane-tag1ar1 holds three files:

1. src/pl-incl.jl (C1 proper): LMASK_BITS 8; MARK_MASK 1<<6, FIRST_MASK 2<<6; VARIANT_BIT (1<<5), TAGEX_MASK, tagex over TAGEX_MASK; KIND_MPQ, indKind, INDHDR_BIT, isMarkedOrIndHdr, nonFunctorKey, hasTag, CELL_VAL_SHIFT; INDIRECT_BM gains the two KIND_MPQ rows; isTaggedIntW ignores the variant bit (0bf03c7f), isPtrInt, consPtrInt, TAGEX_PTRINT; TAGEX_COUNT 64, TAGEX_INDIRECT_MPQ; MK_ATOM `n << LMASK_BITS` (was a literal 7); MP_RAT_MASK, mpq_size_stack, mpq_stack_size removed, mpz_size_stack/mpz_stack_size = the signed limb count. PLMINTAGGEDINT32 stays 1<<24 (docstring only). O_BIG_ADDRESS (Android): no code here (src/pl-error.jl and src/pl-prims.jl name it in a comment only).
2. test/core_lang/test_words.jl: rows for all of it (tag x storage x variant loop, hasTag, indKind, INDIRECT_BM count 8, pointer-integer testset, MK_ATOM/MK_FUNCTOR at bit 8, isMarkedOrIndHdr, nonFunctorKey, size words, 56-bit range 2^55-1, `!isdefined` rows for the removed names). Hand-checked against the C text, not run.
3. test/static_analysis_manifest.jl: rows added (hasTag, indKind, isPtrInt, consPtrInt, isMarkedOrIndHdr, nonFunctorKey), the two mpq rows removed.

LEFT for the next agent (one piece):
- `git add` the three files + this note, commit (category prefix + <=10 lines + trailer).
- tools/mutants/TAG1.py NOT written. Reference (read only): `git show wip/tag1-sq:tools/mutants/TAG1.py`, mutants TAG1-L1..L20 are the C1 ones (its H1/H2/P1/G1 are C2/C3, leave out). Fresh file, ids and KILL lines re-counted against THIS test_words.jl; every `old` must occur once in src/pl-incl.jl (python3 -I count); TARGETS = the union of the layout files (test_words, test_tagged_ints, test_arith_cells, test_numbervars_cells, test_gc_trail, test_gc_sweep, test_gc_compact, test_htable, test_trie_swipl, test_body_code_swipl, test_head_code_swipl, test_record_swipl, test_rules_swipl, test_read_dict_swipl; all exist); API-only mutants (indKind, isPtrInt, ...) target test_words.jl only. Then `python3 -I tools/mutate_ci.py plan tools/mutants/TAG1.py`.
- Unchecked: line widths vs Blue margin (`tools/warm.sh fmt` needed, no Julia here); old text of docs/architecture.md line 797 still names mpq_size_stack (generated doc).

C2/C3 sites that break with LMASK_BITS 8 (not touched): see the hand-back report.
