# ORIGINAL: TAG1's mutant list — no swipl-devel counterpart.
# tools/mutants/TAG1.py — the mutation battery of TAG1 C1, the 8-bit cell mask of swipl-devel af9e2e7e (bb4ccf71, 0bf03c7f) in src/pl-incl.jl:
# LMASK_BITS 8, MARK_MASK/FIRST_MASK at bits 6/7, `VARIANT_BIT` at bit 5, `TAGEX_MASK`/`tagex`, `KIND_MPQ`/`indKind`/`hasTag`, `INDHDR_BIT`/
# `isMarkedOrIndHdr`, `nonFunctorKey`, `CELL_VAL_SHIFT`, the INDIRECT_BM rational rows, `isTaggedIntW` on a pointer integer, `isPtrInt`/`consPtrInt`,
# `TAGEX_COUNT`/`TAGEX_INDIRECT_MPQ`/`TAGEX_PTRINT`, `MK_ATOM`, the size words `mpz_size_stack`/`mpz_stack_size` (no rational bit). C2 (hashIndex,
# child_hash) and C3 (is_portable_constant, the GC comment sites) get their own rows with their own steps; none is here.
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
#   `isMarkedOrIndHdr`, `INDHDR_BIT`, `nonFunctorKey`, `CELL_VAL_SHIFT`, `KIND_MPQ`, `TAGEX_COUNT`, `TAGEX_PTRINT`, `TAGEX_INDIRECT_MPQ`,
#   `mpz_size_stack`, `mpz_stack_size`: a name count over src/**/*.jl by python3 -I finds them only in src/pl-incl.jl) has TW as its only target.
#   The `TARGETS` variable is the union (mutate_ci.py plan reads it).
# VERDICTS: the CI mutation battery runs one fresh process per mutant and its verdicts are authoritative. The layout mutants change a `const`: a
#   warm daemon needs the struct-change restart, the CI battery runs one process per mutant.
# NOT MUTATED, with the reason: the doc strings; `PLMINTAGGEDINT32` (its value moves with no C1 line, and term_hash/2 values pin it elsewhere).
# Every `old` was counted EXACTLY once in its file by a python3 -I script at 1b111d381 (the C1 commit); `new` != `old`; no duplicate id. RE-FIT any
#   `old` that `tools/warm.sh fmt` rewraps.
TW = "test/core_lang/test_words.jl"
TI = "test/core_lang/test_tagged_ints.jl"
AC = "test/core_lang/test_arith_cells.jl"
NV = "test/core_lang/test_numbervars_cells.jl"
GT = "test/core_lang/test_gc_trail.jl"
GS = "test/core_lang/test_gc_sweep.jl"
GC = "test/core_lang/test_gc_compact.jl"
HT = "test/core_lang/test_htable.jl"
TT = "test/core_lang/test_trie_swipl.jl"
BC = "test/compile/test_body_code_swipl.jl"
HC = "test/compile/test_head_code_swipl.jl"
RC = "test/db/test_record_swipl.jl"
RU = "test/core_lang/test_rules_swipl.jl"
RD = "test/core_lang/test_read_dict_swipl.jl"
L = [TW, TI, AC, NV, GT, GS, GC, HT, TT, BC, HC, RC, RU, RD]           # the layout mutants
TARGETS = L
INC = "src/pl-incl.jl"


def m(id, old, new, targets, eq=None):
    d = dict(id=id, file=INC, old=old, new=new, targets=targets)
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
    m("TAG1-L8 CELL_VAL_SHIFT one below LMASK_BITS (KILL S1 `CELL_VAL_SHIFT == LMASK_BITS`; S5 `consInt(5) == 5 << CELL_VAL_SHIFT | TAG_INTEGER`)",
      "const CELL_VAL_SHIFT = LMASK_BITS\n", "const CELL_VAL_SHIFT = LMASK_BITS - 1\n", [TW]),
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
]
