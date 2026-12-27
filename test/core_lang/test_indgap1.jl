# ORIGINAL: INDGAP1 — white-box test of pl-dict.c fix_firstvars / resortDictsInCodes / resortDictsInClause (src/pl-dict.jl) and of pl-indirect.c create_indirect / reserve_indirect / gsize_indirect (src/pl-trie.jl, `_value_cells` in src/pl-prims.jl). swipl has no query for the dict walk (pl-qlf.c calls resortDictsInClause on a clause read from a .qlf file), so its expected values are the order and pairing the code must have afterwards, built by hand from the C text at the pin 18168e62 (pl-dict.c:1191-1297 for the walk, the instruction layouts of pl-vmi.c); the cell counts of `gsize_indirect` are swipl 10.1.20's own `$term_size/3` answers (evidence/INDGAP1/probe_gsize.pl and .out, run 2026-12-13).
# test/core_lang/test_indgap1.jl — on every term type:
#   * a dict in head code `[H_FUNCTOR, dict/N, tag, (value, key)...]` with its pairs in DESCENDING key-word order is laid out ascending, each value
#     staying with its key; an ordered dict is left as it is; integer keys, mixed integer and atom keys, `H_VOID_N 2` after the functor (the tag and the
#     first value void, opened to two `H_VOID`), a dict inside a value, the `H_RFUNCTOR`, `B_FUNCTOR`, `B_RFUNCTOR` openers and `B_ATOM`/`B_SMALLINT` keys;
#     a key that is no atom or small integer, an opaque literal key, a dict/1, a dict/2 and another name of odd arity end the walk or are not touched;
#   * `fix_firstvars` swaps the opcode of the later `*FIRSTVAR` with the earlier `*VAR` of the same operand (H_VAR, B_VAR, B_ARGVAR), only inside its range
#     and only for the same operand; a reorder that moves the first occurrence of a variable leaves the first occurrence first;
#   * `resortDictsInClause` on a compiled clause head;
#   * `reserve_indirect` / `create_indirect` / `gsize_indirect` of an indirect table.
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _IG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_ig_ld(::Type{T}) where {T} = LK.PL_local_data{T}(LK.PL_global_data{T}())
const _IG_GD = LK.PL_global_data{_IG}()              # the break-point table `fetchop` reads (empty)

"The atom key `name`: `(its word, the H_ATOM/B_ATOM key code)`; `op` is `LK.H_ATOM` or `LK.B_ATOM`."
function _ig_akey(ld::LK.PL_local_data{T}, name::Symbol, op=LK.H_ATOM) where {T}
    w = LK._atom_word!(ld, lk_sym(T, name))
    return (w, UInt64[op, LK.atom_operand(UInt64(1), w)])
end

"The small-integer key `n`: `(its word, the H_SMALLINT/B_SMALLINT key code)`."
_ig_ikey(n::Int, op=LK.H_SMALLINT) =
    (LK.consInt(Int64(n)), UInt64[op, LK.consInt(Int64(n))])

"One key-value pair: the value `n` (`H_SMALLINT`) with the key `k` (from `_ig_akey` / `_ig_ikey`): `(key word, the code cells)`."
_ig_pair(n::Int, k, vop=LK.H_SMALLINT) =
    (k[1], vcat(UInt64[vop, LK.consInt(Int64(n))], k[2]))

"The opener of a dict of `n` pairs: the instruction `op` and the packed operand of `dict/(2n+1)`."
function _ig_open(ld::LK.PL_local_data{T}, op, n::Int) where {T}
    return UInt64[op, LK.functor_operand(UInt64(1), 2n + 1, LK.dict_functor(ld, n))]
end

"The code of a dict: the opener `op`, the tag cells `tag`, the pairs in the given order, `close` (`H_POP`, or nothing after an `H_RFUNCTOR`)."
function _ig_dict(ld, op, tag::Vector{UInt64}, pairs, close::Vector{UInt64})
    return vcat(_ig_open(ld, op, length(pairs)), tag, [p[2] for p in pairs]..., close)
end

"`resortDictsInCodes` over all of `codes`; the answer."
function _ig_run(ld::LK.PL_local_data{T}, codes::Vector{UInt64}) where {T}
    lits = T[lk_sym(T, :dict)]
    return LK.resortDictsInCodes(
        ld, LK.Code{T}(codes, lits, 1), LK.Code{T}(codes, lits, length(codes) + 1)
    )
end

"`fix_firstvars` over `codes[a:(b - 1)]`."
function _ig_fix(::Type{T}, codes::Vector{UInt64}, a::Int, b::Int) where {T}
    lits = T[lk_sym(T, :dict)]
    return LK.fix_firstvars(
        _IG_GD, LK.Code{T}(codes, lits, a), LK.Code{T}(codes, lits, b)
    )
end

"The pairs `ps` in ascending key-word order (a stable sort by the key word)."
_ig_sorted(ps) = sort(ps; by=first)

const _IG_VOID = UInt64[LK.H_VOID]
const _IG_POP = UInt64[LK.H_POP]

@testset "pl-dict.c resortDictsInCodes: pairs in descending key-word order are laid out ascending" begin
    T = _IG
    ld = _ig_ld(T)
    ka = _ig_akey(ld, :ig_ka)
    kb = _ig_akey(ld, :ig_kb)
    kc = _ig_akey(ld, :ig_kc)
    @test ka[1] < kb[1] < kc[1]                        # interned in this order: the words ascend
    desc = [_ig_pair(1, kc), _ig_pair(2, kb), _ig_pair(3, ka)]
    asc = [_ig_pair(3, ka), _ig_pair(2, kb), _ig_pair(1, kc)]
    @test _ig_sorted(desc) == asc                      # the expected order is a real permutation
    @test desc != asc
    pre = UInt64[LK.H_VOID, LK.H_VOID]
    post = UInt64[LK.H_VOID]
    codes = vcat(pre, _ig_dict(ld, LK.H_FUNCTOR, _IG_VOID, desc, _IG_POP), post)
    want = vcat(pre, _ig_dict(ld, LK.H_FUNCTOR, _IG_VOID, asc, _IG_POP), post)
    @test length(want) == length(codes)
    @test _ig_run(ld, codes) === true
    @test codes == want                                 # each value stayed with its key; the cells around it are as they were
    @test _ig_run(ld, codes) === true                   # already ordered: nothing moves
    @test codes == want

    # a dict with ONE pair (arity 3) and the pairs of a longer dict whose order is already ascending
    one = vcat(_ig_open(ld, LK.H_FUNCTOR, 1), _IG_VOID, _ig_pair(7, ka)[2], _IG_POP)
    ref = copy(one)
    @test _ig_run(ld, one) === true && one == ref
    # the middle pair out of place only: (1,ka) (3,kc) (2,kb)  ->  (1,ka) (2,kb) (3,kc)
    mid = vcat(
        _ig_open(ld, LK.H_FUNCTOR, 3), _IG_VOID,
        _ig_pair(1, ka)[2], _ig_pair(3, kc)[2], _ig_pair(2, kb)[2], _IG_POP
    )
    @test _ig_run(ld, mid) === true
    @test mid == vcat(
        _ig_open(ld, LK.H_FUNCTOR, 3), _IG_VOID,
        _ig_pair(1, ka)[2], _ig_pair(2, kb)[2], _ig_pair(3, kc)[2], _IG_POP
    )
end

@testset "pl-dict.c resortDictsInCodes: small-integer keys, and integer keys among atom keys" begin
    T = _IG
    ld = _ig_ld(T)
    @test LK.consInt(Int64(2)) < LK.consInt(Int64(5)) < LK.consInt(Int64(9))
    desc = [_ig_pair(1, _ig_ikey(9)), _ig_pair(2, _ig_ikey(5)), _ig_pair(3, _ig_ikey(2))]
    codes = _ig_dict(ld, LK.H_FUNCTOR, _IG_VOID, desc, _IG_POP)
    @test _ig_run(ld, codes) === true
    @test codes == _ig_dict(ld, LK.H_FUNCTOR, _IG_VOID, reverse(desc), _IG_POP)
    # integer and atom keys together: the order is the order of the key WORDS
    ka = _ig_akey(ld, :ig_mk)
    mixed = [_ig_pair(1, ka), _ig_pair(2, _ig_ikey(3)), _ig_pair(3, _ig_ikey(1))]
    want = _ig_sorted(mixed)
    @test [p[1] for p in want] == sort([ka[1], LK.consInt(Int64(3)), LK.consInt(Int64(1))])
    @test want != mixed                                 # a real permutation either way the atom word sorts
    codes = _ig_dict(ld, LK.H_FUNCTOR, _IG_VOID, mixed, _IG_POP)
    @test _ig_run(ld, codes) === true
    @test codes == _ig_dict(ld, LK.H_FUNCTOR, _IG_VOID, want, _IG_POP)
end

@testset "pl-dict.c resortDictsInCodes: H_VOID_N 2 after the functor opens to two H_VOID" begin
    T = _IG
    ld = _ig_ld(T)
    ka = _ig_akey(ld, :ig_va)
    kb = _ig_akey(ld, :ig_vb)
    @test ka[1] < kb[1]
    # `_{_ : kb, 9 : ka}`: the tag and the first value are void, `H_VOID_N 2`; the second pair is `(9, ka)` (value H_SMALLINT)
    codes = vcat(
        _ig_open(ld, LK.H_FUNCTOR, 2), UInt64[LK.H_VOID_N, UInt64(2)], kb[2],
        _ig_pair(9, ka)[2], _IG_POP
    )
    @test _ig_run(ld, codes) === true
    # after the walk: H_VOID_N 2 is H_VOID H_VOID, the tag and the first value (pl-dict.c:1221-1225); the tag stays in place and the
    # second void moves with its pair `(void, kb)` after `(9, ka)`: two voids, as many code cells as before
    @test codes == vcat(
        _ig_open(ld, LK.H_FUNCTOR, 2), _IG_VOID,
        _ig_pair(9, ka)[2], _IG_VOID, kb[2], _IG_POP
    )
end

@testset "pl-dict.c resortDictsInCodes: a dict inside a value is ordered too" begin
    T = _IG
    ld = _ig_ld(T)
    ks = [_ig_akey(ld, n) for n in (:ig_na, :ig_nb, :ig_nc, :ig_nd)]
    @test issorted([k[1] for k in ks])
    inner_desc = _ig_dict(
        ld, LK.H_FUNCTOR, _IG_VOID, [_ig_pair(1, ks[4]), _ig_pair(2, ks[3])], _IG_POP
    )
    inner_asc = _ig_dict(
        ld, LK.H_FUNCTOR, _IG_VOID, [_ig_pair(2, ks[3]), _ig_pair(1, ks[4])], _IG_POP
    )
    # the outer pair order (value = the inner dict, key kb) (7, ka) is descending; the inner one is too
    outer(inner) = vcat(
        _ig_open(ld, LK.H_FUNCTOR, 2), _IG_VOID, inner, ks[2][2], _ig_pair(7, ks[1])[2],
        _IG_POP
    )
    outer_asc(inner) = vcat(
        _ig_open(ld, LK.H_FUNCTOR, 2), _IG_VOID, _ig_pair(7, ks[1])[2], inner, ks[2][2],
        _IG_POP
    )
    codes = outer(inner_desc)
    @test _ig_run(ld, codes) === true
    @test codes == outer_asc(inner_asc)
end

@testset "pl-dict.c resortDictsInCodes: H_RFUNCTOR, B_FUNCTOR, B_RFUNCTOR and B_ATOM/B_SMALLINT keys" begin
    T = _IG
    ld = _ig_ld(T)
    ka = _ig_akey(ld, :ig_ra)
    kb = _ig_akey(ld, :ig_rb)
    # H_RFUNCTOR (no H_POP): the instruction after the last key is skipped by the walk
    d = [_ig_pair(1, kb), _ig_pair(2, ka)]
    codes = vcat(_ig_dict(ld, LK.H_RFUNCTOR, _IG_VOID, d, UInt64[]), _IG_VOID)
    @test _ig_run(ld, codes) === true
    @test codes ==
        vcat(_ig_dict(ld, LK.H_RFUNCTOR, _IG_VOID, reverse(d), UInt64[]), _IG_VOID)
    # B_FUNCTOR with B_ATOM keys, all body code: `skipArgs` steps over a body's instructions, and the C reads the key's
    # opcode `H_ATOM || B_ATOM`
    bka = _ig_akey(ld, :ig_ra, LK.B_ATOM)
    bkb = _ig_akey(ld, :ig_rb, LK.B_ATOM)
    bvoid, bpop = UInt64[LK.B_VOID], UInt64[LK.B_POP]
    bd = [_ig_pair(1, bkb, LK.B_SMALLINT), _ig_pair(2, bka, LK.B_SMALLINT)]
    codes = _ig_dict(ld, LK.B_FUNCTOR, bvoid, bd, bpop)
    @test _ig_run(ld, codes) === true
    @test codes == _ig_dict(ld, LK.B_FUNCTOR, bvoid, reverse(bd), bpop)
    # every body instruction pl-comp.c skipArgs lists, as a value: one operand, none, a compound closed by B_POP, a last-argument chain
    a_op = _ig_akey(ld, :ig_rv, LK.B_ATOM)[2]
    for val in (
        a_op, UInt64[LK.B_SMALLINTW, 3], UInt64[LK.B_NIL], UInt64[LK.B_FLOAT, 1],
        UInt64[LK.B_STRING, 1], UInt64[LK.B_MPZ, 1], UInt64[LK.B_MPQ, 1],
        UInt64[LK.B_ARGVAR, LK.VAROFFSET(3)], UInt64[LK.B_VAR0], UInt64[LK.B_VAR1],
        UInt64[LK.B_VAR2], UInt64[LK.B_VAR, LK.VAROFFSET(4)], bvoid,
        vcat(UInt64[LK.B_LIST], a_op, UInt64[LK.B_NIL, LK.B_POP]),
        vcat(UInt64[LK.B_LIST], a_op, UInt64[LK.B_RLIST], a_op, UInt64[LK.B_NIL, LK.B_POP])
    )
        vd = [(bkb[1], vcat(val, bkb[2])), (bka[1], vcat(a_op, bka[2]))]
        codes = _ig_dict(ld, LK.B_FUNCTOR, bvoid, vd, bpop)
        @test _ig_run(ld, codes) === true
        @test codes ==
            _ig_dict(ld, LK.B_FUNCTOR, bvoid, bka[1] < bkb[1] ? reverse(vd) : vd, bpop)
    end
    # B_RFUNCTOR with B_SMALLINT keys
    bi = [_ig_pair(1, _ig_ikey(8, LK.B_SMALLINT)), _ig_pair(2, _ig_ikey(4, LK.B_SMALLINT))]
    codes = vcat(_ig_dict(ld, LK.B_RFUNCTOR, _IG_VOID, bi, UInt64[]), _IG_VOID)
    @test _ig_run(ld, codes) === true
    @test codes ==
        vcat(_ig_dict(ld, LK.B_RFUNCTOR, _IG_VOID, reverse(bi), UInt64[]), _IG_VOID)
end

@testset "pl-dict.c resortDictsInCodes: what is not a dict, or has a key that is none, is left" begin
    T = _IG
    ld = _ig_ld(T)
    ka = _ig_akey(ld, :ig_xa)
    kb = _ig_akey(ld, :ig_xb)
    # a key that is a variable (H_VAR): the walk answers true at once, nothing is moved even though the first pair is out of order
    bad = vcat(
        _ig_open(ld, LK.H_FUNCTOR, 2), _IG_VOID, _ig_pair(1, kb)[2],
        UInt64[LK.H_SMALLINT, LK.consInt(Int64(2)), LK.H_VAR, UInt64(5)], _IG_POP
    )
    ref = copy(bad)
    @test _ig_run(ld, bad) === true
    @test bad == ref
    # an opaque literal (atom operand with no atom word) as a key: not a dict
    opq = UInt64[LK.H_ATOM, LK.atom_operand(UInt64(1), UInt64(0))]
    codes = vcat(
        _ig_open(ld, LK.H_FUNCTOR, 2), _IG_VOID, _ig_pair(1, kb)[2],
        UInt64[LK.H_SMALLINT, LK.consInt(Int64(2))], opq, _IG_POP
    )
    ref = copy(codes)
    @test _ig_run(ld, codes) === true
    @test codes == ref
    # dict/1 (no pairs), dict/2 (even arity), and another name of odd arity are not dicts to the walk: the `H_VOID_N 2` after the
    # opener, which a dict's walk opens to two `H_VOID`, stays as it is
    for (name, ar) in ((LK.ATOM_dict, 1), (LK.ATOM_dict, 2), (ka[1], 3))
        f = LK.lookupFunctorDef(ld.functors, name, ar)
        cells = vcat(UInt64[LK.H_VOID_N, UInt64(2)], ar > 1 ? ka[2] : UInt64[])
        codes = vcat(
            UInt64[LK.H_FUNCTOR, LK.functor_operand(UInt64(1), ar, f)], cells, _IG_POP
        )
        ref = copy(codes)
        @test _ig_run(ld, codes) === true
        @test codes == ref
    end
    # code with no functor at all
    plain = UInt64[LK.H_VOID, LK.H_SMALLINT, LK.consInt(Int64(4)), LK.H_VOID]
    ref = copy(plain)
    @test _ig_run(ld, plain) === true && plain == ref
end

@testset "pl-dict.c resortDictsInCodes: one pair with H_VOID_N 2, a bad H_VOID_N operand, equal keys, cmp_kv_pos" begin
    T = _IG
    ld = _ig_ld(T)
    ka = _ig_akey(ld, :ig_ea)
    kb = _ig_akey(ld, :ig_eb)
    @test ka[1] < kb[1]
    # `_{ _ : ka }`: one pair, no reorder, but the walk still opens the `H_VOID_N 2` (the tag and the value) to two `H_VOID`
    one = vcat(
        _ig_open(ld, LK.H_FUNCTOR, 1), UInt64[LK.H_VOID_N, UInt64(2)], ka[2], _IG_POP
    )
    @test _ig_run(ld, one) === true
    @test one ==
        vcat(_ig_open(ld, LK.H_FUNCTOR, 1), UInt64[LK.H_VOID, LK.H_VOID], ka[2], _IG_POP)
    # an `H_VOID_N` after the opener that is not for two cells: upstream's `assert(PC[1] == 2)`
    three = vcat(
        _ig_open(ld, LK.H_FUNCTOR, 1), UInt64[LK.H_VOID_N, UInt64(3)], ka[2], _IG_POP
    )
    @test_throws AssertionError _ig_run(ld, three)
    # equal keys keep their order (Julia's `sort!` is stable; the C `qsort` leaves the order of equal keys open)
    eq = [_ig_pair(1, kb), _ig_pair(2, ka), _ig_pair(3, kb), _ig_pair(4, ka)]
    codes = _ig_dict(ld, LK.H_FUNCTOR, _IG_VOID, eq, _IG_POP)
    @test _ig_run(ld, codes) === true
    @test codes == _ig_dict(
        ld, LK.H_FUNCTOR, _IG_VOID, [eq[2], eq[4], eq[1], eq[3]], _IG_POP
    )
    # the comparator, on its own: -1, 0, 1 on the key words
    k(w) = LK.kv_code(UInt64(w), 0, 4)
    @test LK.cmp_kv_pos(k(1), k(2)) == -1
    @test LK.cmp_kv_pos(k(2), k(2)) == 0
    @test LK.cmp_kv_pos(k(3), k(2)) == 1
    @test LK.cmp_kv_pos(k(typemax(UInt64)), k(0)) == 1                  # an unsigned compare
end

@testset "pl-dict.c fix_firstvars: the first occurrence of a variable is the *FIRSTVAR one" begin
    T = _IG
    fv = LK.H_FIRSTVAR
    # H_VAR 5 .. H_FIRSTVAR 5  ->  H_FIRSTVAR 5 .. H_VAR 5
    c = UInt64[LK.H_VAR, 5, LK.H_FIRSTVAR, 5]
    @test _ig_fix(T, c, 1, 5) === nothing
    @test c == UInt64[LK.H_FIRSTVAR, 5, LK.H_VAR, 5]
    # body variables
    c = UInt64[LK.B_VAR, 7, LK.B_FIRSTVAR, 7]
    _ig_fix(T, c, 1, 5)
    @test c == UInt64[LK.B_FIRSTVAR, 7, LK.B_VAR, 7]
    c = UInt64[LK.B_ARGVAR, 3, LK.B_ARGFIRSTVAR, 3]
    _ig_fix(T, c, 1, 5)
    @test c == UInt64[LK.B_ARGFIRSTVAR, 3, LK.B_ARGVAR, 3]
    # two variables crossed: the swap is per operand
    c = UInt64[LK.H_VAR, 1, LK.H_VAR, 2, LK.H_FIRSTVAR, 2, LK.H_FIRSTVAR, 1]
    _ig_fix(T, c, 1, 9)
    @test c == UInt64[LK.H_FIRSTVAR, 1, LK.H_FIRSTVAR, 2, LK.H_VAR, 2, LK.H_VAR, 1]
    # a different operand, the same kind of opcode, or the other family: nothing moves
    for c0 in (
        UInt64[LK.H_VAR, 5, LK.H_FIRSTVAR, 6],          # other operand
        UInt64[LK.H_VAR, 5, LK.H_VAR, 5],               # no *FIRSTVAR
        UInt64[LK.H_VAR, 5, LK.B_FIRSTVAR, 5],          # a body first variable is not the head one
        UInt64[LK.B_VAR, 5, LK.B_ARGFIRSTVAR, 5],       # B_ARGFIRSTVAR is for B_ARGVAR
        UInt64[LK.B_ARGVAR, 5, LK.B_FIRSTVAR, 5],       # and B_FIRSTVAR for B_VAR
        UInt64[LK.H_FIRSTVAR, 5, LK.H_VAR, 5],          # already first
        UInt64[LK.B_VAR0, LK.B_VAR1, LK.B_FIRSTVAR, LK.VAROFFSET(5)]    # B_VAR0/1 name slots 0/1, not 5
    )
        c = copy(c0)
        _ig_fix(T, c, 1, length(c) + 1)
        @test c == c0
    end
    # the range ends before the later *FIRSTVAR, and starts after the earlier *VAR
    c = UInt64[LK.H_VAR, 5, LK.H_FIRSTVAR, 5]
    _ig_fix(T, c, 1, 3)
    @test c == UInt64[LK.H_VAR, 5, LK.H_FIRSTVAR, 5]
    _ig_fix(T, c, 3, 5)
    @test c == UInt64[LK.H_VAR, 5, LK.H_FIRSTVAR, 5]
    # code before the range is not touched, a *FIRSTVAR of the same operand INSIDE the range is
    c = UInt64[LK.H_VAR, 5, LK.H_VAR, 5, LK.H_FIRSTVAR, 5]
    _ig_fix(T, c, 3, 7)
    @test c == UInt64[LK.H_VAR, 5, LK.H_FIRSTVAR, 5, LK.H_VAR, 5]
end

@testset "pl-dict.c resortDictsInCodes: a reorder that moves the first occurrence of a variable" begin
    T = _IG
    ld = _ig_ld(T)
    ka = _ig_akey(ld, :ig_fa)
    kb = _ig_akey(ld, :ig_fb)
    @test ka[1] < kb[1]
    # `_{ X : kb, X : ka }` in head code: the first occurrence (H_FIRSTVAR 11) is in the pair that sorts second
    first_pair = vcat(UInt64[LK.H_FIRSTVAR, UInt64(11)], kb[2])
    second_pair = vcat(UInt64[LK.H_VAR, UInt64(11)], ka[2])
    codes = vcat(_ig_open(ld, LK.H_FUNCTOR, 2), _IG_VOID, first_pair, second_pair, _IG_POP)
    @test _ig_run(ld, codes) === true
    # sorted: the pair of `ka` first, and the first occurrence is the FIRSTVAR again
    @test codes == vcat(
        _ig_open(ld, LK.H_FUNCTOR, 2), _IG_VOID,
        UInt64[LK.H_FIRSTVAR, UInt64(11)], ka[2], UInt64[LK.H_VAR, UInt64(11)], kb[2],
        _IG_POP
    )
end

"The position of the first `H_FUNCTOR` or `H_RFUNCTOR` in the code of `cl`, else `nothing`."
function _ig_find_functor(cl::LK.Clause{T}) where {T}
    PC = LK.Code(cl, 1)
    while PC.pc <= length(cl.codes)
        op = LK.decode(PC)
        (op == LK.H_FUNCTOR || op == LK.H_RFUNCTOR) && return PC
        PC = LK.stepPC(PC)
    end
    return nothing
end

@testset "pl-dict.c resortDictsInClause: the dict of a compiled clause head" begin
    T = _IG
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    user = LK.MODULE_user(gd)
    names = [:ig_ck1, :ig_ck2, :ig_ck3]                  # interned in this order: ascending key words
    kws = [LK._atom_word!(ld, lk_sym(T, n)) for n in names]
    @test issorted(kws)
    pairs_expr = T[]
    for i in (3, 2, 1)
        push!(pairs_expr, lk_gnd(T, Int64(i)), lk_sym(T, names[i]))
    end
    dexpr = mk_expr(
        T, T[LK.mk_reserved_symbol(T, :dict), lk_sym(T, :ig_ctag), pairs_expr...]
    )
    head = mk_expr(T, T[lk_sym(T, :ig_cp), dexpr])
    proc = LK.lookupProcedure(child(head, 1), nchildren(head) - 1, user)
    cl = LK.compileClause(gd, ld, head, nothing, proc, user)
    @test cl isa LK.Clause
    PC = _ig_find_functor(cl)
    @test PC !== nothing
    f = LK.functor_operand_word(cl.codes[PC.pc + 1])
    @test LK.nameFunctor(ld.functors, f) == LK.ATOM_dict &&
        LK.arityFunctor(ld.functors, f) == 7
    # the tag is an atom (H_ATOM op: 2 cells); each pair is H_SMALLINT v, H_ATOM k: 4 cells
    ps = PC.pc + 4
    blocks(c) = [c[(ps + 4 * i):(ps + 4 * i + 3)] for i in 0:2]
    @test cl.codes[PC.pc + 2] == LK.H_ATOM
    @test all(b -> b[1] == LK.H_SMALLINT && b[3] == LK.H_ATOM, blocks(cl.codes))
    key_of(b) = LK.atom_operand_word(b[4])
    @test sort([key_of(b) for b in blocks(cl.codes)]) == kws
    # put the pairs in descending key-word order, whatever order the compiler left them in
    bl = sort(blocks(cl.codes); by=key_of, rev=true)
    for (i, b) in enumerate(bl)
        cl.codes[(ps + 4 * (i - 1)):(ps + 4 * (i - 1) + 3)] = b
    end
    @test issorted([key_of(b) for b in blocks(cl.codes)]; rev=true)
    after = LK.resortDictsInClause(ld, cl)
    @test after === true
    @test [key_of(b) for b in blocks(cl.codes)] == kws
    # each value stayed with its key: the key named `names[i]` carries the value i
    @test [LK.valInt(b[2]) for b in blocks(cl.codes)] == [1, 2, 3]
    # a clause with no dict is not changed
    head2 = mk_expr(T, T[lk_sym(T, :ig_cq), lk_sym(T, :ig_a), lk_gnd(T, Int64(4))])
    proc2 = LK.lookupProcedure(child(head2, 1), nchildren(head2) - 1, user)
    cl2 = LK.compileClause(gd, ld, head2, nothing, proc2, user)
    ref = copy(cl2.codes)
    @test LK.resortDictsInClause(ld, cl2) === true
    @test cl2.codes == ref
end

@testset "pl-indirect.c reserve_indirect and create_indirect: the next slot, its handle" begin
    T = _IG
    tab = LK.new_indirect_table(T)
    v1 = lk_gnd(T, 1.0)
    v2 = lk_gnd(T, "s")
    v3 = lk_gnd(T, BigInt(2)^80)
    h1 = LK.reserve_indirect(tab, v1)
    h2 = LK.reserve_indirect(tab, v2)
    h3 = LK.reserve_indirect(tab, v3)
    @test LK.valTagged(h1) == 1 && LK.valTagged(h2) == 2 && LK.valTagged(h3) == 3
    @test h1 == LK.consTagged(1, LK.TAGEX_INDIRECT_FLOAT)
    @test h2 == LK.consTagged(2, LK.TAGEX_INDIRECT_STRING)
    @test h3 == LK.consTagged(3, LK.TAGEX_INDIRECT_INT)
    @test length(tab.values) == 3
    for (h, v) in ((h1, v1), (h2, v2), (h3, v3))
        @test lk_eq(LK.extern_indirect(tab, h), v)
    end
    # reserving does not index the value: a search does not find it (pl-indirect.c: `intern_indirect` makes a slot and hashes it)
    @test LK.intern_indirect(tab, v1, false) == 0
    @test length(tab.values) == 3
    # create_indirect: the slot must be the next one
    v4 = lk_gnd(T, "four")
    @test_throws AssertionError LK.create_indirect(tab, 9, v4)
    @test_throws AssertionError LK.create_indirect(tab, 3, v4)
    @test length(tab.values) == 3
    h4 = LK.create_indirect(tab, 4, v4)
    @test h4 == LK.consTagged(4, LK.TAGEX_INDIRECT_STRING)
    @test length(tab.values) == 4 && lk_eq(LK.extern_indirect(tab, h4), v4)
    # intern_indirect goes through reserve_indirect: a new value takes the next slot, the same value finds it again
    v5 = lk_gnd(T, 2.5)
    h5 = LK.intern_indirect(tab, v5, true)
    @test h5 == LK.consTagged(5, LK.TAGEX_INDIRECT_FLOAT)
    @test LK.intern_indirect(tab, v5, true) == h5
    @test LK.intern_indirect(tab, v5, false) == h5
    @test length(tab.values) == 5
end

@testset "pl-indirect.c gsize_indirect: the cells of the value, wsizeofInd plus the two guards" begin
    T = _IG
    tab = LK.new_indirect_table(T)
    # swipl 10.1.20 `$term_size(X, 1000, S)`, evidence/INDGAP1/probe_gsize.out, probe_gsize2.out and probe_gsize3.out
    rows = Tuple{Any, Int}[
        (1.0, 3), (-2.5e300, 3),
        ("", 3), ("a", 3), ("abc", 3), ("abcdefgh", 4), ("abcdefghi", 4), ("αβγ", 5),
        (BigInt(2)^80, 5), (-(BigInt(2)^80), 5), (BigInt(2)^128, 6),
        (BigInt(2)^64, 5), (BigInt(2)^65, 5),
        # probe_gsize2.out: rationals (4 + the limbs of both parts), strings at the 8-bit and wide edges, a longer string
        (big(1) // big(3), 6), (big(-1) // big(3), 6),
        (big(10)^22 // big(3), 7), (big(1) // big(10)^22, 7),
        ((big(2)^64 + 1) // (big(2)^64 + 3), 8),
        ("abcdefg", 4), ("abcdefghijklmnop", 5), ("abcdefghijklmnopq", 5),
        ("é", 3), ("éééééééé", 4), ("a€", 4), ("a€bcd", 6),
        # probe_gsize3.out: integers at the 64-bit limb edges (a limb count is ceil(bits / 64))
        (BigInt(2)^63 - 1, 4), (BigInt(2)^63, 4), (-(BigInt(2)^63), 4),
        (-(BigInt(2)^63) - 1, 4),
        (BigInt(2)^64 - 1, 4), (-(BigInt(2)^64 - 1), 4),
        (BigInt(2)^128 - 1, 5), (BigInt(2)^128 + 1, 6)
    ]
    hs = [LK.reserve_indirect(tab, lk_gnd(T, x)) for (x, _) in rows]
    for ((x, n), h) in zip(rows, hs)
        @test LK.gsize_indirect(tab, h) == n
    end
    # the size is the value's, not the slot's: the same value in another slot has the same size
    h2 = LK.reserve_indirect(tab, lk_gnd(T, "abcdefgh"))
    @test LK.gsize_indirect(tab, h2) == 4
end
