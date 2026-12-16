# ORIGINAL: pl-data.h's word layout (L1b stage C1: src/pl-incl.jl, src/pl-inline.jl) against its C definitions at the pin; upstream has no unit test of its macros (they are compiled into every test it runs).
# test/core_lang/test_words.jl — white-box, each expected value from the macro's C text at swipl-devel af9e2e7e
# (bb4ccf71 and 0bf03c7f: the 8-bit cell mask; TAG1 C1). swipl cannot be asked for a macro's value, so these are
# hand-written; the comment on each case quotes the definition it follows:
#   * every tag × storage × variant-bit triple: `tag`, `storage`, `tagex`, `indKind`, `hasTag` and each type test on a word —
#     `isVar` (the word 0 only), `isAtomW` against `isFunctor` (one tag, two storages),
#     `isTaggedIntW`, `isIndirect` (an integer, float or string on the global or local stack),
#     `isRef`, `isAttVar`, `needsRef`, `isConst` (the six tests whose names the kernel's term-level
#     tests hold are `isAtomW` … `isTaggedIntW`, and the term-level ones have no word method);
#   * the variant bit: `KIND_MPQ`, the rational rows of `INDIRECT_BM`, pointer integers (`consPtrInt`, `isPtrInt`,
#     `isTaggedIntW` true of both), `isMarkedOrIndHdr`, `nonFunctorKey`, `CELL_VAL_SHIFT`;
#   * `consPtr`/`valPtr` round trips at positions 1, 2^27 and the last a word can hold, on both
#     stacks, and `makeRefG`/`makeRefLok`/`unRef`;
#   * `consInt`/`valInt` at the tagged range's edges: the largest and smallest tagged integer round
#     trip (56 bits: max_tagged_integer is 2^55-1), one past each does NOT (put_int64's test: such an integer is an MPZ indirect);
#   * the indirect headers: `mkIndHdr`/`wsizeofInd`, `mkBlobHdr`/`padHdr` for every pad 0-7 (0
#     reads as 8), and pl-gmp.h's size words (the signed limb count; no rational bit since bb4ccf71).
using Test, LogicKernel
const LK = LogicKernel

const _WD_TAGS = (
    LK.TAG_VAR, LK.TAG_ATTVAR, LK.TAG_FLOAT, LK.TAG_INTEGER, LK.TAG_STRING, LK.TAG_ATOM,
    LK.TAG_COMPOUND, LK.TAG_REFERENCE
)
const _WD_STGS = (LK.STG_STATIC, LK.STG_GLOBAL, LK.STG_LOCAL, LK.STG_RESERVED)

@testset "the tags and storage bits are pl-data.h's" begin
    # #define TAG_VAR 0 … TAG_REFERENCE 7; STG_STATIC (0x0<<3) … STG_RESERVED (0x3<<3)
    @test _WD_TAGS == UInt64.(Tuple(0:7))
    @test _WD_STGS == UInt64.((0, 8, 16, 24))
    @test LK.STG_INLINE == LK.STG_STATIC && LK.MARK_MASK == 0x40 && LK.FIRST_MASK == 0x80
    @test LK.TAG_MASK == 0x7 && LK.STG_MASK == 0x18 && LK.LMASK_BITS == 8
    # #define VARIANT_BIT (0x1<<5); TAGEX_MASK (TAG_MASK|STG_MASK|VARIANT_BIT); TAGEX_COUNT 64;
    # KIND_MPQ (TAG_INTEGER|VARIANT_BIT); CELL_VAL_SHIFT LMASK_BITS; INDHDR_BIT STG_LOCAL
    @test LK.VARIANT_BIT == 0x20 && LK.TAGEX_MASK == 0x3f && LK.TAGEX_COUNT == 64
    @test LK.KIND_MPQ == 0x23 && LK.CELL_VAL_SHIFT == LK.LMASK_BITS &&
        LK.INDHDR_BIT == LK.STG_LOCAL
    # the low byte is exactly the kind and the two GC bits: no overlap, no gap
    @test LK.TAGEX_MASK | LK.MARK_MASK | LK.FIRST_MASK == 0xff
    @test count_ones(LK.TAGEX_MASK) + count_ones(LK.MARK_MASK) +
          count_ones(LK.FIRST_MASK) == 8
    # TAGEX_INDIRECT_MPQ (KIND_MPQ|STG_GLOBAL), TAGEX_PTRINT (TAG_INTEGER|STG_INLINE|VARIANT_BIT)
    @test LK.TAGEX_INDIRECT_MPQ == 0x2b && LK.TAGEX_PTRINT == 0x23
    @test LK.TAGEX_INDIRECT_INT == 0x0b && LK.TAGEX_INDIRECT_MPQ != LK.TAGEX_INDIRECT_INT
    # every tagex value is below TAGEX_COUNT
    @test all(
        <(LK.TAGEX_COUNT),
        (LK.TAGEX_VAR, LK.TAGEX_INDIRECT_MPQ, LK.TAGEX_PTRINT,
            LK.TAGEX_INDIRECT_FLOAT, LK.TAGEX_INDIRECT_STRING, LK.TAGEX_TRIE_ATTVAR_END)
    )
end

@testset "every tag × storage × variant triple: tag, storage, tagex, indKind and the tests on a word" begin
    for t in _WD_TAGS, s in _WD_STGS, v in (UInt64(0), LK.VARIANT_BIT)
        w = (UInt64(12345) << LK.LMASK_BITS) | s | t | v
        @test LK.tag(w) == t && LK.storage(w) == s && LK.tagex(w) == (t | s | v)
        @test LK.tagex(w) < LK.TAGEX_COUNT
        # indKind(w): ((word)tagex(w) & ~(word)STG_MASK): the tag and the variant bit
        @test LK.indKind(w) == (t | v)
        # hasTag(w, t): tag(w) == t, whatever the storage and the variant bit
        @test all(x -> LK.hasTag(w, x) == (x == t), _WD_TAGS)
        # isAtom: tagex == TAG_ATOM|STG_STATIC; isFunctor: tagex == TAG_ATOM|STG_GLOBAL (the variant bit makes neither)
        @test LK.isAtomW(w) == (t == LK.TAG_ATOM && s == LK.STG_STATIC && v == 0)
        @test LK.isFunctor(w) == (t == LK.TAG_ATOM && s == LK.STG_GLOBAL && v == 0)
        @test !(LK.isAtomW(w) && LK.isFunctor(w))
        # isTaggedInt: (w & (TAG_MASK|STG_MASK)) == (TAG_INTEGER|STG_INLINE): the variant bit is ignored (a pointer integer is one)
        @test LK.isTaggedIntW(w) == (t == LK.TAG_INTEGER && s == LK.STG_STATIC)
        # isPtrInt: tagex == TAGEX_PTRINT
        @test LK.isPtrInt(w) ==
            (t == LK.TAG_INTEGER && s == LK.STG_STATIC && v == LK.VARIANT_BIT)
        # INDIRECT_BM: INTEGER (also with the variant bit: KIND_MPQ), FLOAT, STRING with STG_GLOBAL or STG_LOCAL
        @test LK.isIndirect(w) ==
            (
            s in (LK.STG_GLOBAL, LK.STG_LOCAL) &&
            (t == LK.TAG_INTEGER || (v == 0 && t in (LK.TAG_FLOAT, LK.TAG_STRING)))
        )
        @test LK.isRef(w) == (t == LK.TAG_REFERENCE)
        @test LK.isAttVar(w) == (t == LK.TAG_ATTVAR)
        @test LK.needsRef(w) == (t <= LK.TAG_ATTVAR)              # tag(w) <= TAG_ATTVAR
        @test LK.isTermW(w) == (t == LK.TAG_COMPOUND)
        @test LK.isFloatW(w) == (t == LK.TAG_FLOAT) &&
            LK.isStringW(w) == (t == LK.TAG_STRING)
        @test LK.isRationalW(w) == (t == LK.TAG_INTEGER)
        @test LK.isConst(w) == (LK.isAtomW(w) || LK.isTaggedIntW(w))
        @test !LK.isVar(w)                                         # nonzero: never a variable
    end
    # #define isVar(w) ((w) == (word)0): the word 0 only; a TAG_VAR word with bits above is not
    @test LK.isVar(UInt64(0)) && !LK.isVar(UInt64(1) << LK.LMASK_BITS)
    @test LK.needsRef(UInt64(0))
    # the count: INDIRECT_BM holds INTEGER, KIND_MPQ, FLOAT and STRING on two storages each
    @test count_ones(LK.INDIRECT_BM) == 8
    # a rational's indirect and an integer's differ only in the variant bit, on both storages
    for s in (LK.STG_GLOBAL, LK.STG_LOCAL)
        @test LK.isIndirect(LK.KIND_MPQ | s) && LK.isIndirect(LK.TAG_INTEGER | s)
        @test LK.indKind(LK.KIND_MPQ | s) == LK.KIND_MPQ &&
            LK.indKind(LK.TAG_INTEGER | s) == LK.TAG_INTEGER
    end
    # consIndirect(p, kind) = consPtr(p, kind|STG_GLOBAL): the kind survives
    @test LK.tagex(LK.consPtr(9, LK.KIND_MPQ | LK.STG_GLOBAL)) == LK.TAGEX_INDIRECT_MPQ
end

@testset "MK_ATOM and the functor word start their value at LMASK_BITS" begin
    # MK_ATOM(n) = (n << LMASK_BITS) | TAG_ATOM | STG_STATIC; MK_FUNCTOR(n, a) = ((n << F_ARITY_BITS | a) << LMASK_BITS) | TAG_ATOM | STG_GLOBAL
    @test LK.MK_ATOM(UInt64(5)) == (UInt64(5) << 8) | LK.TAG_ATOM &&
        LK.indexAtom(LK.MK_ATOM(UInt64(5))) == 5
    fw = LK.MK_FUNCTOR(UInt64(7), UInt64(2))
    @test fw == (((UInt64(7) << 5) | 2) << 8) | LK.TAG_ATOM | LK.STG_GLOBAL
    @test LK.indexFunctor(fw) == 7 && LK._arityFunc_(fw) == 2 && LK.isFunctor(fw)
    # the 32-bit range is fixed (term_hash/2 values depend on it), whatever LMASK_BITS is
    @test LK.PLMINTAGGEDINT32 == -2^24 && LK.PLMAXTAGGEDINT32 == 2^24 - 1
end

@testset "consPtr/valPtr: positions 1, 2^27 and the last, on both stacks" begin
    last = Int(typemax(UInt64) >> LK.LMASK_BITS)                   # 2^56 - 1
    for p in (1, 2^27, last),
        ts in (LK.TAG_REFERENCE | LK.STG_GLOBAL, LK.TAG_REFERENCE | LK.STG_LOCAL,
            LK.TAG_FLOAT | LK.STG_GLOBAL, LK.TAG_STRING | LK.STG_LOCAL)

        w = LK.consPtr(p, ts)
        @test LK.valPtr(w) == p && LK.tagex(w) == ts
    end
    @test LK.makeRefG(5) == (UInt64(5) << 8) | LK.TAG_REFERENCE | LK.STG_GLOBAL
    @test LK.makeRefLok(5) == (UInt64(5) << 8) | LK.TAG_REFERENCE | LK.STG_LOCAL
    @test LK.unRef(LK.makeRefG(2^27)) == 2^27 && LK.isRef(LK.makeRefLok(1))
end

@testset "consInt/valInt at the tagged range's edges" begin
    for n in (0, 1, -1, 42, -42, LK.PLMAXTAGGEDINT, LK.PLMINTAGGEDINT)
        w = LK.consInt(n)
        @test LK.valInt(w) == n && LK.isTaggedIntW(w)               # put_int64: valInt(r) == l
    end
    # one past each edge does not survive the shift: put_int64 makes it an MPZ indirect instead
    @test LK.valInt(LK.consInt(LK.PLMAXTAGGEDINT + 1)) != LK.PLMAXTAGGEDINT + 1
    @test LK.valInt(LK.consInt(LK.PLMINTAGGEDINT - 1)) != LK.PLMINTAGGEDINT - 1
    # 56 bits: max_tagged_integer is 2^55-1 (bb4ccf71)
    @test LK.PLMAXTAGGEDINT == 2^55 - 1 && LK.PLMINTAGGEDINT == -2^55
    @test LK.consUInt(UInt64(7)) == (UInt64(7) << 8) | LK.TAG_INTEGER
    @test LK.valUInt(LK.consUInt(UInt64(2)^55)) == UInt64(2)^55
    # the value of a small integer starts at CELL_VAL_SHIFT; the low byte of a plain one is the tag alone
    @test LK.consInt(5) == (UInt64(5) << LK.CELL_VAL_SHIFT) | LK.TAG_INTEGER &&
        LK.consInt(-1) & 0xff == LK.TAG_INTEGER
end

@testset "pointer integers: consPtrInt, isPtrInt, isTaggedIntW (0bf03c7f)" begin
    # #define isPtrInt(w) (tagex(w) == TAGEX_PTRINT); #define consPtrInt(i) (consInt(i)|VARIANT_BIT)
    # isTaggedInt(w) ignores the variant bit: a pointer integer is a tagged integer, but never identical to the plain one
    for n in (0, 1, 77, -5, LK.PLMAXTAGGEDINT, LK.PLMINTAGGEDINT)
        pw, iw = LK.consPtrInt(n), LK.consInt(n)
        @test LK.isPtrInt(pw) && !LK.isPtrInt(iw)
        @test LK.isTaggedIntW(pw) && LK.isTaggedIntW(iw)
        @test pw == (iw | LK.VARIANT_BIT) && pw != iw
        @test LK.valInt(pw) == n && LK.tagex(pw) == LK.TAGEX_PTRINT
        @test LK.isRationalW(pw) && !LK.isIndirect(pw) && LK.isConst(pw)
    end
    @test !LK.isPtrInt(UInt64(0)) && !LK.isPtrInt(LK.MK_ATOM(UInt64(3)))
end

@testset "the indirect headers and pl-gmp.h's size words" begin
    # mkIndHdr(size, tag) = size << (LMASK_BITS+PADBITS) | tag | STG_LOCAL
    for n in (1, 2, 1000, 2^40),
        t in (LK.TAG_FLOAT, LK.TAG_INTEGER, LK.TAG_STRING, LK.KIND_MPQ)

        h = LK.mkIndHdr(n, t)
        @test LK.wsizeofInd(h) == n && LK.indKind(h) == t && LK.storage(h) == LK.STG_LOCAL
        @test LK.tag(h) == (t & LK.TAG_MASK)            # a rational's header keeps TAG_INTEGER as its tag and the variant bit beside it
    end
    # padHdr: the pad bits, 0 meaning sizeof(word)
    for pad in 0:7
        h = LK.mkBlobHdr(3, pad, LK.TAG_STRING)
        @test LK.padHdr(h) == (pad == 0 ? 8 : pad) && LK.wsizeofInd(h) == 3
    end
    # mpz_size_stack(sz) = (word)(sword)sz; mpz_stack_size(w) = (int)(sword)w: the signed limb count, no rational bit
    for sz in Int32.((0, 1, 2, 17, -1, -17, typemax(Int32), typemin(Int32)))
        z = LK.mpz_size_stack(sz)
        @test z == reinterpret(UInt64, Int64(sz)) && LK.mpz_stack_size(z) == sz
    end
    @test LK.mpz_size_stack(Int32(3)) == 3 &&
        LK.mpz_size_stack(Int32(-3)) == typemax(UInt64) - 2
    # bb4ccf71 removed MP_RAT_MASK, mpq_size_stack and mpq_stack_size: the cell kind tells MPZ from MPQ
    @test !isdefined(LK, :MP_RAT_MASK) && !isdefined(LK, :mpq_size_stack) &&
        !isdefined(LK, :mpq_stack_size)
end

@testset "isMarkedOrIndHdr and nonFunctorKey (pl-data.h)" begin
    # #define isMarkedOrIndHdr(w) ((w) & (MARK_MASK|FIRST_MASK|INDHDR_BIT)): a GC bit set, or the guard of an indirect
    plain = LK.makeRefG(3)
    @test !LK.isMarkedOrIndHdr(UInt64(0)) && !LK.isMarkedOrIndHdr(plain)
    @test !LK.isMarkedOrIndHdr(LK.MK_ATOM(UInt64(4))) && !LK.isMarkedOrIndHdr(LK.consInt(9))
    @test !LK.isMarkedOrIndHdr(LK.consPtrInt(9))              # the variant bit alone is no stop
    @test !LK.isMarkedOrIndHdr(LK.consPtr(3, LK.KIND_MPQ | LK.STG_GLOBAL))
    @test LK.isMarkedOrIndHdr(plain | LK.MARK_MASK) &&
        LK.isMarkedOrIndHdr(plain | LK.FIRST_MASK)
    @test LK.isMarkedOrIndHdr(plain | LK.MARK_MASK | LK.FIRST_MASK)
    # the guard of an indirect is `kind|STG_LOCAL`
    for t in (LK.TAG_FLOAT, LK.TAG_INTEGER, LK.TAG_STRING, LK.KIND_MPQ)
        @test LK.isMarkedOrIndHdr(LK.mkIndHdr(2, t))
    end
    @test LK.isMarkedOrIndHdr(LK.makeRefLok(3))               # isLocalPtr: the same storage bit
    # #define nonFunctorKey(k) ((k) & ~consTagged(0, STG_GLOBAL)): never a functor_t, the value untouched
    fw = LK.MK_FUNCTOR(UInt64(5), UInt64(2))
    @test LK.isFunctor(fw) && !LK.isFunctor(LK.nonFunctorKey(fw))
    @test LK.nonFunctorKey(fw) == fw & ~LK.STG_GLOBAL &&
        LK.nonFunctorKey(fw) >> LK.LMASK_BITS == fw >> LK.LMASK_BITS
    ik = LK.consTagged(3, LK.TAGEX_INDIRECT_INT)
    @test !LK.isFunctor(LK.nonFunctorKey(ik)) &&
        LK.tagex(LK.nonFunctorKey(ik)) == LK.TAG_INTEGER
    am = LK.MK_ATOM(UInt64(11))
    @test LK.nonFunctorKey(am) == am && LK.nonFunctorKey(UInt64(0)) == 0
end

@testset "the term-level type tests have no method on a word (JET, CI on 7fa3df4)" begin
    # a method on `word` of a term-level test let JET's whole-package analysis follow a word into
    # term-only code (19 reports); the word tests are the `W` functions until the term tests go (L1f)
    for f in (LK.isAtom, LK.isRational, LK.isFloat, LK.isString, LK.isTerm, LK.isTaggedInt)
        @test which(f, (UInt64,)).sig == Tuple{typeof(f), Any}         # only the untyped term method
    end
    @test hasmethod(LK.isAtomW, Tuple{UInt64}) && hasmethod(LK.isTaggedIntW, Tuple{UInt64})
end
