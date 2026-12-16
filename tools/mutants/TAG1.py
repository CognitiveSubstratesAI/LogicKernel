# ORIGINAL: TAG1's mutant list — no swipl-devel counterpart.
# tools/mutants/TAG1.py — the mutation battery of TAG1 C1, the 8-bit cell mask of swipl-devel af9e2e7e (bb4ccf71, 0bf03c7f) in src/pl-incl.jl:
# LMASK_BITS 8, MARK_MASK/FIRST_MASK at bits 6/7, `VARIANT_BIT` at bit 5, `TAGEX_MASK`/`tagex`, `KIND_MPQ`/`indKind`/`hasTag`, `INDHDR_BIT`/
# `isMarkedOrIndHdr`, `nonFunctorKey`, `CELL_VAL_SHIFT`, the INDIRECT_BM rational rows, `isTaggedIntW` on a pointer integer, `isPtrInt`/`consPtrInt`,
# `TAGEX_COUNT`/`TAGEX_INDIRECT_MPQ`/`TAGEX_PTRINT`, `MK_ATOM`, the size words `mpz_size_stack`/`mpz_stack_size` (no rational bit). C2 (TAG1-H1..H8: `hashIndex` of
# src/pl-index.jl, `child_hash` of src/pl-trie.jl, `clean_index_key` of src/pl-inline.jl) is below the C1 rows; C3a (is_portable_constant) is below the
# C2 rows; C3b (the rational trie key: indirect_tagex, unify_key, compile_trie_node of src/pl-trie.jl; Q1-Q4, TARGETS = the seven trie files) is the last
# block; the GC comment sites carry no code, so no mutant.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as THASH1.py): `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Each id names its KILL, the testset of test/core_lang/test_words.jl (TW) that must fail (by reading, NOT yet run; no Julia ran for this list):
#   S1 "the tags and storage bits are pl-data.h's"                     S5 "consInt/valInt at the tagged range's edges"
#   S2 "every tag × storage × variant triple: ..."                     S6 "pointer integers: consPtrInt, isPtrInt, isTaggedIntW (0bf03c7f)"
#   S3 "MK_ATOM and the functor word start their value at LMASK_BITS"   S7 "the indirect headers and pl-gmp.h's size words"
#   S4 "consPtr/valPtr: positions 1, 2^27 and the last, on both stacks" S8 "isMarkedOrIndHdr and nonFunctorKey (pl-data.h)"
# TARGETS (audit D-0238): every test file that runs the mutated code. The layout mutants (LMASK_BITS, the mask positions, MK_ATOM, TAGEX_MASK,
#   isTaggedIntW, the INDIRECT_BM rows) change what every word of the kernel means or what its type tests answer, so L lists the files that pin a
#   word, a range, a mask bit or a slot. The API of pl-incl.jl that NO other src file calls (`indKind`, `hasTag`, `isPtrInt`, `consPtrInt`,
#   `isMarkedOrIndHdr`, `INDHDR_BIT`, `nonFunctorKey`, `KIND_MPQ`, `TAGEX_COUNT`, `TAGEX_PTRINT`, `TAGEX_INDIRECT_MPQ`,
#   `mpz_size_stack`, `mpz_stack_size`: a name count over src/**/*.jl by python3 -I finds them only in src/pl-incl.jl) has TW as its only target.
#   `CELL_VAL_SHIFT` is read by `hashIndex` and `child_hash` since C2, so its mutant L8 lists the index and trie files too. The `TARGETS` variable
#   is the union (mutate_ci.py plan reads it).
# C2 (the hash sites): HW = the testset "hashIndex hashes the key without its 8 cell mask bits; clean_index_key is nonFunctorKey" of
#   test/core_lang/test_index_words.jl; CH = the testset "child_hash hashes the key without its 8 cell mask bits" at the end of
#   test/core_lang/test_trie_swipl.jl (its slots pinned from a python3 derivation, not from the code), and the wrap rows (keys 21 and 55) of
#   `_tr_children_rows`. TARGETS of the C2 rows: every file that reaches the mutated function (D-0238): the four index files for `hashIndex`
#   and `clean_index_key` (the index is built in every file that asserts a large predicate, but these four are the ones that read buckets),
#   the seven trie files for `child_hash`.
# VERDICTS: the CI mutation battery runs one fresh process per mutant and its verdicts are authoritative. The layout mutants change a `const`: a
#   warm daemon needs the struct-change restart, the CI battery runs one process per mutant.
# NOT MUTATED, with the reason: the doc strings; `PLMINTAGGEDINT32` (its value moves with no C1 line, and term_hash/2 values pin it elsewhere).
# Every `old` was counted EXACTLY once in its file by a python3 -I script at 1b111d381 (the C1 commit); `new` != `old`; no duplicate id. RE-FIT any
#   `old` that `tools/warm.sh fmt` rewraps.
TW = "test/core_lang/test_words.jl"
IW = "test/core_lang/test_index_words.jl"
IS = "test/db/test_index_swipl.jl"
IA = "test/db/test_index_argv.jl"
IC = "test/db/test_index_context.jl"
TI = "test/core_lang/test_tagged_ints.jl"
AC = "test/core_lang/test_arith_cells.jl"
NV = "test/core_lang/test_numbervars_cells.jl"
GT = "test/core_lang/test_gc_trail.jl"
GS = "test/core_lang/test_gc_sweep.jl"
GC = "test/core_lang/test_gc_compact.jl"
HT = "test/core_lang/test_htable.jl"
TT = "test/core_lang/test_trie_swipl.jl"
TP = "test/core_lang/test_trie_preds_swipl.jl"
TG = "test/core_lang/test_trie_gen_swipl.jl"
TC = "test/core_lang/test_trie_compiled_swipl.jl"
TA = "test/core_lang/test_trie_attvar_swipl.jl"
TH = "test/core_lang/test_tabling_triech_swipl.jl"
TI2 = "test/core_lang/test_trie_property_idg_swipl.jl"
BC = "test/compile/test_body_code_swipl.jl"
HC = "test/compile/test_head_code_swipl.jl"
RC = "test/db/test_record_swipl.jl"
RU = "test/core_lang/test_rules_swipl.jl"
RD = "test/core_lang/test_read_dict_swipl.jl"
L = [TW, TI, AC, NV, GT, GS, GC, HT, TT, BC, HC, RC, RU, RD]           # the layout mutants
IDX = [IW, IS, IA, IC]                                                 # the files that reach hashIndex / clean_index_key
TRIES = [TT, TP, TG, TC, TA, TH, TI2]                                  # the files that reach child_hash
PS = "test/compile/test_portable_smallint_swipl.jl"
AW = "test/core_lang/test_attvar_wakeup.jl"
PCT = [PS, BC, RU, AW]                                                 # the files that compile a constant into ==, \==, =
FT = "test/core_lang/test_functor_table.jl"
HTT = [HT, FT]                                                         # the files that reach pointerHashValue (C8)
COV = "test/core_lang/test_coverage_swipl.jl"
KT = [HT, COV]                                                         # the files that reach os/pl-table.jl: the table file, the coverage table (C9)
THT = "test/core_lang/test_termhash.jl"                                # the file that runs MurmurHashWide (C9b)
TARGETS = sorted(set(L + IDX + TRIES + PCT + HTT + KT + [THT]))
INC = "src/pl-incl.jl"


def m(id, old, new, targets, eq=None, file=INC):
    d = dict(id=id, file=file, old=old, new=new, targets=targets)
    if eq:
        d["equivalent"] = eq
    return d


MUTANTS = [
    m("TAG1-L1 LMASK_BITS 7 (KILL S1 `LMASK_BITS == 8`, S5 PLMAXTAGGEDINT == 2^55 - 1 and consInt's shift, S3 MK_ATOM/MK_FUNCTOR at bit 8)",
      "const LMASK_BITS = 8\n", "const LMASK_BITS = 7\n", L),
    m("TAG1-L2 MARK_MASK at bit 7, the FIRST_MASK's (KILL S1 `MARK_MASK == 0x40`, `MARK|FIRST|TAGEX == 0xff`)",
      "const MARK_MASK = UInt64(0x1) << 6\n", "const MARK_MASK = UInt64(0x1) << 7\n", L),
    m("TAG1-L3 FIRST_MASK at bit 6, the MARK_MASK's (KILL S1 `FIRST_MASK == 0x80`, the 8-bit count)",
      "const FIRST_MASK = UInt64(0x2) << 6\n", "const FIRST_MASK = UInt64(0x1) << 6\n", L),
    m("TAG1-L4 VARIANT_BIT at bit 6, the MARK_MASK's (KILL S1 `VARIANT_BIT == 0x20`, `TAGEX_MASK == 0x3f`; S2 tagex(w) == t|s|v)",
      "const VARIANT_BIT = UInt64(0x1) << 5\n", "const VARIANT_BIT = UInt64(0x1) << 6\n", L),
    m("TAG1-L5 TAGEX_MASK without the variant bit (KILL S1 `TAGEX_MASK == 0x3f`; S2 `tagex(w) == t|s|v`; S6 `tagex(pw) == TAGEX_PTRINT`)",
      "const TAGEX_MASK = TAG_MASK | STG_MASK | VARIANT_BIT\n", "const TAGEX_MASK = TAG_MASK | STG_MASK\n", L),
    m("TAG1-L6 KIND_MPQ is the integer tag (KILL S1 `KIND_MPQ == 0x23`; S2 `count_ones(INDIRECT_BM) == 8`: two rows coincide)",
      "const KIND_MPQ = TAG_INTEGER | VARIANT_BIT\n", "const KIND_MPQ = TAG_INTEGER\n", [TW]),
    m("TAG1-L7 TAGEX_COUNT 32 (KILL S1 `TAGEX_COUNT == 64`; S2 `tagex(w) < TAGEX_COUNT` for a variant-bit word)",
      "const TAGEX_COUNT = 64", "const TAGEX_COUNT = 32", [TW]),
    m("TAG1-L8 CELL_VAL_SHIFT one below LMASK_BITS (KILL S1 `CELL_VAL_SHIFT == LMASK_BITS`; S5 `consInt(5) == 5 << CELL_VAL_SHIFT | TAG_INTEGER`; HW the pinned buckets; CH the pinned slots)",
      "const CELL_VAL_SHIFT = LMASK_BITS\n", "const CELL_VAL_SHIFT = LMASK_BITS - 1\n", [TW] + IDX + TRIES),
    m("TAG1-L9 INDIRECT_BM loses both rational rows (KILL S2 `isIndirect` of a variant-bit integer on both storages, `count_ones(INDIRECT_BM) == 8`)",
      "    EXBIT(STG_GLOBAL | KIND_MPQ) | EXBIT(STG_LOCAL | KIND_MPQ) |\n", "", L),
    m("TAG1-L10 INDIRECT_BM's local rational row is the local float's (KILL S2 `isIndirect(KIND_MPQ|STG_LOCAL)`, `count_ones == 8`)",
      "EXBIT(STG_LOCAL | KIND_MPQ)", "EXBIT(STG_LOCAL | TAG_FLOAT)", L),
    m("TAG1-L11 isTaggedIntW is the extended-tag test: a pointer integer is none (KILL S6 `isTaggedIntW(pw)`, S2 the variant loop's isTaggedIntW row; upstream's isTaggedInt tests tag and storage only)",
      "(w & (TAG_MASK | STG_MASK)) == (TAG_INTEGER | STG_INLINE)", "tagex(w) == (TAG_INTEGER | STG_INLINE)", L),
    m("TAG1-L12 isTaggedIntW ignores the storage (KILL S2 isTaggedIntW(w) == (t == TAG_INTEGER && s == STG_STATIC) for the indirect storages)",
      "(w & (TAG_MASK | STG_MASK)) == (TAG_INTEGER | STG_INLINE)", "(w & TAG_MASK) == TAG_INTEGER", L),
    m("TAG1-L13 isPtrInt is true of a plain tagged integer (KILL S6 `!isPtrInt(iw)`, S2 isPtrInt(w) == ... && v == VARIANT_BIT)",
      "isPtrInt(w::word)::Bool = tagex(w) == TAGEX_PTRINT", "isPtrInt(w::word)::Bool = isTaggedIntW(w)", [TW]),
    m("TAG1-L14 consPtrInt does not set the variant bit (KILL S6 `isPtrInt(pw)`, `pw == (iw | VARIANT_BIT)`)",
      "consInt(i) | VARIANT_BIT", "consInt(i)", [TW]),
    m("TAG1-L15 hasTag compares the extended tag (KILL S2 `hasTag(w, x) == (x == t)` for any word with a storage or variant bit)",
      "hasTag(w::word, t::word)::Bool = tag(w) == t", "hasTag(w::word, t::word)::Bool = tagex(w) == t", [TW]),
    m("TAG1-L16 indKind is the tag (KILL S2 `indKind(w) == (t | v)`, S7 `indKind(h) == t` for KIND_MPQ)",
      "indKind(w::word)::word = tagex(w) & ~STG_MASK", "indKind(w::word)::word = tag(w)", [TW]),
    m("TAG1-L17 indKind keeps the storage (KILL S2 `indKind(w) == (t | v)` for s != STG_STATIC; S7 `indKind(h) == t` on a STG_LOCAL header)",
      "indKind(w::word)::word = tagex(w) & ~STG_MASK", "indKind(w::word)::word = tagex(w)", [TW]),
    m("TAG1-L18 mpz_stack_size loses the sign (KILL S7 `mpz_stack_size(z) == sz` for sz < 0)",
      "reinterpret(Int32, w % UInt32)", "abs(reinterpret(Int32, w % UInt32))", [TW]),
    m("TAG1-L19 mpz_stack_size shifts the rational bit out again (KILL S7 `mpz_stack_size(z) == sz`, for sz == 1 and every other)",
      "reinterpret(Int32, w % UInt32)", "reinterpret(Int32, w % UInt32) >> 1", [TW]),
    m("TAG1-L20 mpz_size_stack loses the sign (KILL S7 `z == reinterpret(UInt64, Int64(sz))` for sz < 0, `mpz_size_stack(-3) == typemax(UInt64) - 2`)",
      "reinterpret(word, Int64(sz))", "word(abs(Int64(sz)))", [TW]),
    m("TAG1-L21 mpz_size_stack keeps the shifted layout (KILL S7 `z == reinterpret(UInt64, Int64(sz))`, `mpz_size_stack(3) == 3`)",
      "reinterpret(word, Int64(sz))", "reinterpret(word, Int64(sz)) << 1", [TW]),
    m("TAG1-L22 isMarkedOrIndHdr ignores the FIRST bit (KILL S8 `isMarkedOrIndHdr(plain | FIRST_MASK)`)",
      "(MARK_MASK | FIRST_MASK | INDHDR_BIT)", "(MARK_MASK | INDHDR_BIT)", [TW]),
    m("TAG1-L23 isMarkedOrIndHdr ignores the MARK bit (KILL S8 `isMarkedOrIndHdr(plain | MARK_MASK)`)",
      "(MARK_MASK | FIRST_MASK | INDHDR_BIT)", "(FIRST_MASK | INDHDR_BIT)", [TW]),
    m("TAG1-L24 isMarkedOrIndHdr ignores the indirect guard (KILL S8 `isMarkedOrIndHdr(mkIndHdr(2, t))` for the four kinds, `makeRefLok(3)`)",
      "(MARK_MASK | FIRST_MASK | INDHDR_BIT)", "(MARK_MASK | FIRST_MASK)", [TW]),
    m("TAG1-L25 isMarkedOrIndHdr is true of the variant bit too (KILL S8 `!isMarkedOrIndHdr(consPtrInt(9))`, `!isMarkedOrIndHdr(consPtr(3, KIND_MPQ|STG_GLOBAL))`)",
      "(MARK_MASK | FIRST_MASK | INDHDR_BIT)", "(MARK_MASK | FIRST_MASK | INDHDR_BIT | VARIANT_BIT)", [TW]),
    m("TAG1-L26 INDHDR_BIT is STG_GLOBAL (KILL S1 `INDHDR_BIT == STG_LOCAL`; S8 the header's STG_LOCAL is no stop, the global reference makeRefG(3) is one)",
      "const INDHDR_BIT = STG_LOCAL", "const INDHDR_BIT = STG_GLOBAL", [TW]),
    m("TAG1-L27 nonFunctorKey is the identity (KILL S8 `!isFunctor(nonFunctorKey(fw))`)",
      "k & ~consTagged(0, STG_GLOBAL)", "k", [TW]),
    m("TAG1-L28 nonFunctorKey clears the local storage bit, not the global one (KILL S8 `!isFunctor(nonFunctorKey(fw))`, `== fw & ~STG_GLOBAL`)",
      "k & ~consTagged(0, STG_GLOBAL)", "k & ~consTagged(0, STG_LOCAL)", [TW]),
    m("TAG1-L29 MK_ATOM shifts by the old 7 (KILL S3 `MK_ATOM(5) == (5 << 8) | TAG_ATOM`, `indexAtom` of it; every kernel atom decodes wrong)",
      "MK_ATOM(n::UInt64)::word = (n << LMASK_BITS) | TAG_ATOM | STG_STATIC", "MK_ATOM(n::UInt64)::word = (n << 7) | TAG_ATOM | STG_STATIC", L),
    m("TAG1-L30 TAGEX_INDIRECT_MPQ is the integer indirect's (KILL S1 `TAGEX_INDIRECT_MPQ == 0x2b`, `!= TAGEX_INDIRECT_INT`; S2's row `tagex(consPtr(9, KIND_MPQ|STG_GLOBAL)) == TAGEX_INDIRECT_MPQ`)",
      "const TAGEX_INDIRECT_MPQ = KIND_MPQ | STG_GLOBAL", "const TAGEX_INDIRECT_MPQ = TAG_INTEGER | STG_GLOBAL", [TW]),
    m("TAG1-L31 TAGEX_PTRINT without the variant bit (KILL S1 `TAGEX_PTRINT == 0x23`; S6 `tagex(pw) == TAGEX_PTRINT`, `isPtrInt(pw)`)",
      "const TAGEX_PTRINT = TAG_INTEGER | STG_INLINE | VARIANT_BIT", "const TAGEX_PTRINT = TAG_INTEGER | STG_INLINE", [TW]),
    # ---- C2: the hash sites (HW, CH) ----
    m("TAG1-H1 hashIndex without the shift of the mask bits (KILL HW `[hi(n, atomw, 16) ...] == [9, 3, 13, 9, 10]`, and `hi(77, tx, 64) == 37` for every tx)",
      "    key >>= CELL_VAL_SHIFT                                  # consecutive values step by 1\n", "", IDX, file="src/pl-index.jl"),
    m("TAG1-H2 hashIndex shifts by 7 (the old mask width; KILL HW the pinned buckets, `hi(77, tx, 64) == 37` for a tx with the variant or MARK bit)",
      "    key >>= CELL_VAL_SHIFT                                  # consecutive values step by 1\n",
      "    key >>= (CELL_VAL_SHIFT - 1)                            # consecutive values step by 1\n", IDX, file="src/pl-index.jl"),
    m("TAG1-H3 hashIndex folds before it shifts (EQUIVALENT: `(k ^ k >> s) >> 8 == k >> 8 ^ k >> (s + 8) == v ^ v >> s` for `v = k >> 8`, a logical right shift commutes with xor, so both orders give the same key)",
      "    key >>= CELL_VAL_SHIFT                                  # consecutive values step by 1\n    key ⊻= (key >> shift)\n",
      "    key ⊻= (key >> shift)\n    key >>= CELL_VAL_SHIFT\n", IDX, eq="a logical right shift commutes with xor: (k ^ k>>s)>>8 == (k>>8) ^ ((k>>8)>>s) for every k (pl-index.jl hashIndex)", file="src/pl-index.jl"),
    m("TAG1-H9 hashIndex without the fold `key ^= key >> shift` (KILL HW `hashIndex(0xc0de123456789a05, 1024) == 755`: 364 under the mutant; the 0x7fff... row 824, 433)",
      "    key ⊻= (key >> shift)\n", "", IDX, file="src/pl-index.jl"),
    m("TAG1-H4 hashIndex clears the mask bits instead of shifting them out (KILL HW `[hi(n, atomw, 64) ...] == [39, 15, 54, 37, 40]`: the product of the value times 2^8 is another bucket)",
      "    key >>= CELL_VAL_SHIFT                                  # consecutive values step by 1\n",
      "    key &= ~UInt64(0xff)                                    # consecutive values step by 1\n", IDX, file="src/pl-index.jl"),
    m("TAG1-H5 child_hash without the shift (KILL CH `[child_hash(_tk(k), 6) ...] == [39, 11, 37, 40]`, `child_hash(consTagged(77, tx), 6) == 37` for every tx; the wrap rows' keys 21 and 55 are no longer at slot 31)",
      "UInt64(key >> CELL_VAL_SHIFT)", "UInt64(key)", TRIES, file="src/pl-trie.jl"),
    m("TAG1-H6 child_hash shifts by 7 (KILL CH the pinned slots: the value doubles into the low bit of the product)",
      "UInt64(key >> CELL_VAL_SHIFT)", "UInt64(key >> (CELL_VAL_SHIFT - 1))", TRIES, file="src/pl-trie.jl"),
    m("TAG1-H7 clean_index_key is the identity (KILL HW `clean_index_key(fw) == consTagged(5, TAG_COMPOUND)`, `clean_index_key(consTagged(0, STG_GLOBAL)) == 1`)",
      "    key = nonFunctorKey(key)\n", "    key = key\n", IDX, file="src/pl-inline.jl"),
    m("TAG1-H8 clean_index_key keeps a zero key (KILL HW `clean_index_key(UInt64(0)) == 1`, `clean_index_key(consTagged(0, STG_GLOBAL)) == 1`)",
      "    if key == 0\n        key = word(1)\n    end\n    return key\n", "    return key\n", IDX, file="src/pl-inline.jl"),
    # ---- C3a: is_portable_constant (PC = the testset "is_portable_constant: the word of the integer must survive int32 (pl-comp.c)" of
    #      test/compile/test_portable_smallint_swipl.jl; BR = the rows ub13, ub17, ub18, eb7-eb10, eb16, eb17 of test_body_code_swipl.jl) ----
    m("TAG1-P1 the word is built with 7 mask bits (the 10.1.20 range +-2^24; KILL PC `(2^23, false)`, `(2^24 - 1, false)`, `(-2^23 - 1, false)`; BR eb8, eb10, eb16, eb17, ub13, ub18)",
      "            cw = consInt(int64_value(w))                    # the word upstream holds\n",
      "            cw = (reinterpret(word, int64_value(w)) << 7) | TAG_INTEGER\n", PCT, file="src/pl-comp.jl"),
    m("TAG1-P2 the bound is PLMINTAGGEDINT32 .. PLMAXTAGGEDINT32 as before TAG1 (KILL PC `(2^23, false)`, `(-2^23 - 1, false)`, `!is_portable_constant(g(PLMAXTAGGEDINT32))`; BR eb8, eb16)",
      "            i32 = reinterpret(Int32, c)                     # (int32_t)c\n            return reinterpret(word, Int64(i32)) == cw      # (word)(sword)i32 == w\n",
      "            return PLMINTAGGEDINT32 <= int64_value(w) <= PLMAXTAGGEDINT32\n", PCT, file="src/pl-comp.jl"),
    m("TAG1-P3 portable_vmi is never consulted: every tagged integer is portable (KILL PC `(2^23, false)` with the flag set; BR eb8, eb10, eb16, ub13, ub18)",
      "        if truePrologFlag(ld, PLFLAG_PORTABLE_VMI)\n            cw =", "        if false\n            cw =", PCT, file="src/pl-comp.jl"),
    m("TAG1-P4 the int32 test runs without the flag (KILL PC the flag-cleared loop `is_portable_constant(g(2^23))`, `g(2^24)`, `g(2^55 - 1)`)",
      "        if truePrologFlag(ld, PLFLAG_PORTABLE_VMI)\n            cw =", "        if true\n            cw =", PCT, file="src/pl-comp.jl"),
    m("TAG1-P5 the low 32 bits are read unsigned: a negative word is never portable (KILL PC `(-1, true)`, `(-2^23, true)`; BR eb9)",
      "            i32 = reinterpret(Int32, c)                     # (int32_t)c\n", "            i32 = c                                         # (int32_t)c\n", PCT, file="src/pl-comp.jl"),
    m("TAG1-P6 the low 32 bits lose bit 31 (KILL PC `(-1, true)`, `(-2^23, true)`; BR eb9)",
      "            c = UInt32(cw & 0xffffffff)                     # uint32_t c = (uint32_t)w\n", "            c = UInt32(cw & 0x7fffffff)                     # uint32_t c = (uint32_t)w\n", PCT, file="src/pl-comp.jl"),
    m("TAG1-P7 the test is inverted (KILL PC `(0, true)`, `(2^23, false)`; BR eb7)",
      "            return reinterpret(word, Int64(i32)) == cw      # (word)(sword)i32 == w\n", "            return reinterpret(word, Int64(i32)) != cw      # (word)(sword)i32 == w\n", PCT, file="src/pl-comp.jl"),
    m("TAG1-P8 an atom is not a portable constant (KILL PC `is_portable_constant(ld, lk_sym(_PCB, :a))`, `mk_nil`; BR eb4, eb5, eb6, ub12)",
      "    isAtom(w) && return true\n    if isTaggedInt(w)\n", "    if isTaggedInt(w)\n", PCT, file="src/pl-comp.jl"),
    m("TAG1-P9 anything else is a portable constant (KILL PC `!is_portable_constant(ld, g(1.5))`, `g(\"s\")`, the compound and `big(2)^70`; BR eb11-eb14)",
      "        return true\n    end\n    return false\nend\n\n# PORT: pl-comp.c PC\n", "        return true\n    end\n    return true\nend\n\n# PORT: pl-comp.c PC\n", PCT, file="src/pl-comp.jl"),
    # ---- C3b: the rational trie key (RT = the testset "a rational's handle is TAGEX_INDIRECT_MPQ: interning, unify_key, compile_trie_node (TAG1 C3)" of test/core_lang/test_trie_swipl.jl) ----
    m("TAG1-Q1 indirect_tagex answers TAGEX_INDIRECT_INT for a rational (KILL RT `tagex(handle of 1r3) == TAGEX_INDIRECT_MPQ`, the valTagged row; the unify and compile rows then see an integer's handle)",
      '    k == NUM_RATIONAL && return TAGEX_INDIRECT_MPQ\n',
      '', TRIES, file="src/pl-trie.jl"),
    m('TAG1-Q2 unify_key does not extern a rational key (KILL RT the unify row: g(1r3) against g(1r3) is no longer true, the key falls to the else arm)',
      '    elseif tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ ||\n        tx == TAGEX_INDIRECT_STRING || tx == TAGEX_INDIRECT_FLOAT\n        v = extern_indirect(st.tr',
      '    elseif tx == TAGEX_INDIRECT_INT ||\n        tx == TAGEX_INDIRECT_STRING || tx == TAGEX_INDIRECT_FLOAT\n        v = extern_indirect(st.tr', TRIES, file="src/pl-trie.jl"),
    m('TAG1-Q3 compile_trie_node does not extern a rational key (KILL RT the compile row: `T_MPZ in codes` fails, the key falls to the else arm)',
      '            elseif tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ ||\n                tx == TAGEX_INDIRECT_STRING || tx == TAGEX_INDIRECT_FLOAT\n',
      '            elseif tx == TAGEX_INDIRECT_INT ||\n                tx == TAGEX_INDIRECT_STRING || tx == TAGEX_INDIRECT_FLOAT\n', TRIES, file="src/pl-trie.jl"),
    m('TAG1-Q4 compile_trie_node emits a rational as T_FLOAT: the inner case TAG_INTEGER loses the MPQ (KILL RT the compile row: `T_MPZ in codes` for 1r3)',
      '                if tx == TAGEX_INDIRECT_INT || tx == TAGEX_INDIRECT_MPQ    # case TAG_INTEGER: both kinds are T_MPZ',
      '                if tx == TAGEX_INDIRECT_INT    # case TAG_INTEGER: both kinds are T_MPZ', TRIES, file="src/pl-trie.jl"),
    # ---- C8: pointerHashValue's literal shift (HTS = the testset "pl-table.h: pointerHashValue shifts by the literal PTR_HASH_SHIFT 7, not by LMASK_BITS (TAG1 C8)"
    # of test/core_lang/test_htable.jl; its rows are python3 derivations from os/pl-table.h at 18168e629eab). TARGETS (D-0238): the table file and the functor table,
    # whose buckets `pointerHashValue` also picks (src/pl-funct.jl). ----
    m("TAG1-H10 PTR_HASH_SHIFT 8, the LMASK_BITS of the cell (KILL HTS `PTR_HASH_SHIFT == 7`, the ten bucket rows of both sizes, the enumeration order 4096, 4660, 300, 1000)",
      "const PTR_HASH_SHIFT = 7\n", "const PTR_HASH_SHIFT = 8\n", HTT, file="src/pl-funct.jl"),
    # ---- C9: `struct kvs` gains `copied` (os/pl-table.h af9e2e7e), htable_resize marks the old map copied and htable_advance_kvs moves ht.kvs forward
    # (HK = the testset "pl-table.c: a resize marks the old map copied; htable_advance_kvs moves ht.kvs to the first map not copied (TAG1 C9, af9e2e7e)" of
    # test/core_lang/test_htable.jl; KT = the table file and the coverage test, whose table is a `Table`). The SIZEOF_KVS 48 constant is TBP-K2
    # (tools/mutants/TBP.py) and the `sizeofTable` formula PLTABLE-14. ----
    m("TAG1-K1 htable_resize does not mark the old map copied (KILL HK `old.copied`, `ht.kvs === old.next`; the table's map never advances)",
      "        kvs.copied = true\n        htable_advance_kvs(ht)\n", "        htable_advance_kvs(ht)\n", KT, file="src/os/pl-table.jl"),
    m("TAG1-K2 htable_resize marks the NEW map copied (KILL HK `old.copied`, `!ht.kvs.copied`)",
      "        kvs.copied = true\n", "        new_kvs.copied = true\n", KT, file="src/os/pl-table.jl"),
    m("TAG1-K3 htable_advance_kvs never advances (KILL HK `ht.kvs !== old` after the resize and the hand-built chain rows `ht2.kvs === k2`)",
      "        kvs.copied || return nothing                # while ( (kvs=ht->kvs)->copied )\n", "        return nothing\n", KT, file="src/os/pl-table.jl"),
    m("TAG1-K4 htable_advance_kvs advances over a map not copied (KILL HK `ht2.kvs === k1` while k1 is not copied)",
      "        kvs.copied || return nothing                # while ( (kvs=ht->kvs)->copied )\n", "        kvs.next === nothing && return nothing\n", KT, file="src/os/pl-table.jl"),
    m("TAG1-K5 htable_advance_kvs steps once (KILL HK the `j1`..`j3` row: both copied, one call must reach j3)",
      "        ht.kvs = kvs.next::KVS                      # COMPARE_AND_SWAP_PTR(&ht->kvs, kvs, kvs->next)\n    end\n",
      "        ht.kvs = kvs.next::KVS\n        return nothing\n    end\n", KT, file="src/os/pl-table.jl"),
    m("TAG1-K6 a fresh map starts copied (KILL HK `!ht.kvs.copied` on a new table)",
      "        len, false, false, 0, nothing, nothing,", "        len, false, true, 0, nothing, nothing,", KT, file="src/os/pl-table.jl"),
    # ---- C9b: MurmurHashWide (src/pl-hash.jl, pl-hash.c af9e2e7e; THT = the testset "MurmurHashWide: the code points as little-endian 32-bit blocks (pl-hash.c, af9e2e7e)" of
    # test/core_lang/test_termhash.jl, whose rows are python3's copy of the C text). TARGETS (D-0238): that file is the only one that calls the function (the kernel's own
    # hash sites use MurmurHashAligned2 today). The `W4`/`W6` anchors carry context: `h ⊻= h >> 13` and `k ⊻= k >> r` also occur in MurmurHashAligned2. ----
    m("TAG1-W1 MurmurHashWide leaves the length out of the seed, h = seed (KILL THT every pinned row, the equality with MurmurHashAligned2 of the bytes, the [0] / [0,0] row)",
      "    h = seed ⊻ ((length(cps) * 4) % UInt32)", "    h = seed", [THT], file="src/pl-hash.jl"),
    m("TAG1-W2 MurmurHashWide puts the code-point count, not the byte length n*4, into the seed (KILL THT the pinned rows, the equality with MurmurHashAligned2)",
      "    h = seed ⊻ ((length(cps) * 4) % UInt32)", "    h = seed ⊻ (length(cps) % UInt32)", [THT], file="src/pl-hash.jl"),
    m("TAG1-W3 MurmurHashWide keeps only the low 16 bits of a code point (KILL THT the rows 0x1f600 and 0x10ffff, the Int[0x1f600] row)",
      "        k = c % UInt32 ", "        k = (c % UInt16) % UInt32 ", [THT], file="src/pl-hash.jl"),
    m("TAG1-W4 MurmurHashWide's final mix shifts by 12, not 13 (KILL THT every pinned row)",
      "        h ⊻= k\n    end\n    h ⊻= h >> 13\n", "        h ⊻= k\n    end\n    h ⊻= h >> 12\n", [THT], file="src/pl-hash.jl"),
    m("TAG1-W5 MurmurHashWide takes the code points last first (KILL THT every pinned row of two or more code points, the equality with MurmurHashAligned2 for n >= 2)",
      "    for c in cps\n", "    for c in Iterators.reverse(cps)\n", [THT], file="src/pl-hash.jl"),
    m("TAG1-W6 MurmurHashWide's MIX omits the second k *= m (KILL THT every pinned row with a code point)",
      "        k ⊻= k >> r\n        k *= m\n        h *= m\n        h ⊻= k\n    end\n    h ⊻= h >> 13\n",
      "        k ⊻= k >> r\n        h *= m\n        h ⊻= k\n    end\n    h ⊻= h >> 13\n", [THT], file="src/pl-hash.jl"),
]
