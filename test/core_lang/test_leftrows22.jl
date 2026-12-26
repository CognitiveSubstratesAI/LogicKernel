# ORIGINAL: white-box rows of the pl-util.c functions LEFTROWS22 ported (procedureName, functorName, keyName, sourceFileName, generationName,
# setInteger) — no swipl-devel counterpart: swipl cannot be asked for a C call (debugging helpers that return a `char *`), so the rows call
# the Julia function directly.
# test/core_lang/test_leftrows22.jl — the expected values are written from src/pl-util.c at the pin 18168e62 (a comment per row names the
# line's logic), never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS22.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the atoms and the functors ride the term layer: src/pl-proc.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L22 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_l22s(x) = lk_sym(_L22, Symbol(x))

"A fresh engine without a boot: `(gd, ld)`."
function _l22_engine()
    gd = LK.setupProlog(_L22)
    ld = LK.PL_local_data{_L22}(gd)
    return gd, ld
end

"The functor word of `name/arity` on `ld`."
_l22_functor(ld, name::AbstractString, arity::Int) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _l22s(name)), arity)

@testset "generationName (pl-util.c:235): the two limits, a transaction generation, a plain number" begin
    @test LK.generationName(LK.GEN_MAX) == "GEN_MAX"                  # if ( gen == GEN_MAX ) return "GEN_MAX"
    @test LK.generationName(LK.GEN_INFINITE) == "GEN_INFINITE"
    @test LK.generationName(LK.gen_t(0)) == "0"                       # Ssprintf("%" PRIi64, gen)
    @test LK.generationName(LK.gen_t(42)) == "42"
    base = LK.GEN_TRANSACTION_BASE
    size = LK.GEN_TRANSACTION_SIZE
    # gen > BASE: tid = (gen-BASE)/SIZE, g2 = (gen-BASE)%SIZE, "%d@%PRIi64"
    @test LK.generationName(base + LK.gen_t(1)) == "0@1"
    @test LK.generationName(base + LK.gen_t(2) * size + LK.gen_t(7)) == "2@7"
    @test LK.generationName(base + LK.gen_t(5) * size) == "5@0"
    # gen == BASE is NOT > BASE: the (int64_t) cast of 0x8000000000000000
    @test LK.generationName(base) == "-9223372036854775808"
    @test LK.generationName(base - LK.gen_t(2)) == string(typemax(Int64) - 1)   # GEN_MAX - 1: below GEN_MAX, a plain number
end

@testset "functorName (pl-util.c:162): name/arity, the name summarised to 50, not-a-functor" begin
    gd, ld = _l22_engine()
    f = _l22_functor(ld, "lr22_foo", 3)
    @test LK.functorName(ld, f) == "lr22_foo/3"                       # strcpy(atom_summary(name, 50)); '/'; "%zd" arity
    @test LK.functorName(ld, _l22_functor(ld, "lr22_bar", 0)) == "lr22_bar/0"
    # a name of 60 characters: text_summary keeps the first maxlen-5 = 45, "...", the last 3 (the loop at i == maxlen-6)
    long = join(string.((0:59) .% 10))
    @test length(long) == 60
    @test LK.functorName(ld, _l22_functor(ld, long, 2)) ==
        string(long[1:45], "...", long[(end - 2):end], "/2")
    # a name of 49 characters is shorter than maxlen and ASCII: itself
    mid = "m"^49
    @test LK.functorName(ld, _l22_functor(ld, mid, 1)) == string(mid, "/1")
    # !isFunctor(f): an atom word, a tagged integer, 0
    @test LK.functorName(ld, LK._atom_word!(ld, _l22s("lr22_foo"))) == "<not-a-functor>"
    @test LK.functorName(ld, LK.consInt(7)) == "<not-a-functor>"
    @test LK.functorName(ld, UInt64(0)) == "<not-a-functor>"
end

@testset "keyName (pl-util.c:181): functor, nil, tagged integer, atom, a non-inline number" begin
    gd, ld = _l22_engine()
    f = _l22_functor(ld, "lr22_key", 2)
    @test LK.keyName(ld, f) == "lr22_key/2"                           # isFunctor(key): functorName(word2functor(key))
    @test LK.keyName(ld, UInt64(0)) == "<nil>"                        # !key: strcpy(tmp, "<nil>")
    @test LK.keyName(ld, LK.consInt(42)) == "42"                      # TAG_INTEGER: V_INTEGER, "%" PRIi64
    @test LK.keyName(ld, LK.consInt(-7)) == "-7"
    @test LK.keyName(ld, LK.consInt(0)) == "0"                        # a tagged 0 is not the nil key: its word is nonzero
    a = LK._atom_word!(ld, _l22s("lr22_atomkey"))
    @test LK.keyName(ld, a) == "lr22_atomkey"                         # TAG_ATOM: atom_summary(word2atom(key), 30)
    # a 40-character atom summarised to 30: the first 30 - 5 = 25, "...", the last 3
    long = join(string.((0:39) .% 10))
    la = LK._atom_word!(ld, _l22s(long))
    @test LK.keyName(ld, la) == string(long[1:25], "...", long[(end - 2):end])
    # an atom of 20 characters is under 30 and ASCII: itself
    @test LK.keyName(ld, LK._atom_word!(ld, _l22s("a"^20))) == "a"^20
    # every other word is answered as its bits and nothing is raised: an indirect value is keyed by a hash
    hex(w) = "<0x" * string(w; base=16) * ">"
    @test LK.keyName(ld, LK.TAG_FLOAT) == hex(LK.TAG_FLOAT)
    @test LK.keyName(ld, LK.TAG_STRING) == hex(LK.TAG_STRING)
    @test LK.keyName(ld, LK.TAG_ATOM) == hex(LK.TAG_ATOM)             # an atom's tag, index 0
    nosym = (UInt64(1_000_000) << LK.LMASK_BITS) | LK.TAG_ATOM
    @test LK.keyName(ld, nosym) == hex(nosym)                         # an atom's tag, no symbol at the index
end

@testset "sourceFileName and procedureName (pl-util.c:226, :54): the name summarised to 50, [module:]name/arity" begin
    gd, ld = _l22_engine()
    sf = LK.lookupSourceFile(gd, _l22s("/tmp/lr22/file.pl"), true)
    @test LK.sourceFileName(sf) == "/tmp/lr22/file.pl"                # atom_summary(sf->name, 50)
    longname = "/" * join(string.((0:69) .% 10))
    sf2 = LK.lookupSourceFile(gd, _l22s(longname), true)
    @test LK.sourceFileName(sf2) == string(longname[1:45], "...", longname[(end - 2):end])

    user = LK.MODULE_user(gd)
    p = LK.lookupProcedure(_l22s("lr22_pred"), 2, user)
    @test LK.procedureName(gd, p) == "lr22_pred/2"                    # predicateName: module user: no prefix
    m = LK.lookupModule(gd, _l22s("lr22_mod"))
    q = LK.lookupProcedure(_l22s("lr22_pred"), 3, m)
    @test LK.procedureName(gd, q) == "lr22_mod:lr22_pred/3"           # another module: "module:" prefix
end

@testset "setInteger (pl-util.c:314): unify the old value, then set the flag from the new integer" begin
    gd, ld = _l22_engine()
    flag = Ref(5)
    old = LK.PL_new_term_ref(ld)
    new = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, new, 9)
    @test LK.setInteger(ld, flag, old, new) == LK.FTRUE
    @test flag[] == 9                                                 # PL_get_integer_ex(new, flag)
    @test LK.PL_get_integer(ld, old) == 5                             # PL_unify_integer(old, *flag) before the assignment
    # old is bound to a different integer: the unification fails, the flag is untouched
    flag2 = Ref(1)
    old2 = LK.PL_new_term_ref(ld)
    new2 = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, old2, 2)
    @test LK.PL_put_integer(ld, new2, 3)
    @test LK.setInteger(ld, flag2, old2, new2) == LK.FFALSE
    @test flag2[] == 1
    # new is not an integer: PL_get_integer_ex raises, the flag stays, the old value was unified
    flag3 = Ref(11)
    old3 = LK.PL_new_term_ref(ld)
    new3 = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, new3, _l22s("lr22_notint"))
    @test LK.setInteger(ld, flag3, old3, new3) == LK.FFALSE
    @test flag3[] == 11
    @test LK.PL_get_integer(ld, old3) == 11
end
