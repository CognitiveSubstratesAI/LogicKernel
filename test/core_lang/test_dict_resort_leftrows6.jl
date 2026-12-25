# ORIGINAL: LEFTROWS6 — white-box test of pl-dict.c resortDictsInTerm / resort_dicts_in_term and the comparators compare_dict_entry, compare_term_refs, cmp_dict_index; swipl has no query for them (loadQlfTerm calls resortDictsInTerm), so the expected values are the order and pairing a dict must have afterwards.
# test/core_lang/test_dict_resort_leftrows6.jl — on every term type: dicts laid out on the global stack with their pairs in
# DESCENDING key-word order (so `dict_ordered` is `PL_DICT_FALSE`), inside `f(D1, g(D2, 7))`; `resortDictsInTerm` orders both,
# each value stays with its key, an ordered dict and a term with no dict are left as they are; the comparators answer -1/0/1
# on the key words, `cmp_dict_index` in the standard order of terms of the keys (an integer key before an atom key).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A dict of the `keys` (atoms, in descending key-word order) with the values `vals[key]`, at its functor cell."
function _l6_dict!(ld, keys::Vector{Symbol}, vals::Dict{Symbol, Int})::Int
    kw = [LK._atom_word!(ld, lk_sym(_RT, k)) for k in keys]
    ord = sortperm(kw; rev=true)
    n = length(keys)
    p = LK._alloc_compound!(ld, LK.dict_functor(ld, n), 1 + 2n)
    ld.gstack[p + 1] = LK._atom_word!(ld, lk_sym(_RT, :tag))
    for (j, i) in enumerate(ord)
        ld.gstack[p + 2 * j] = LK.consInt(Int64(vals[keys[i]]))
        ld.gstack[p + 2 * j + 1] = kw[i]
    end
    return p
end

_l6_cw(p::Int)::UInt64 = LK.consPtr(p, LK.TAG_COMPOUND | LK.STG_GLOBAL)

"The `(key word, value)` pairs of the dict at `p`, in cell order."
_l6_pairs(ld, p::Int) = [
    (ld.gstack[p + 3 + 2 * i], LK.valInt(ld.gstack[p + 2 + 2 * i])) for
    i in 0:(LK.arityFunctor(ld.functors, ld.gstack[p]) ÷ 2 - 1)
]

@testset "LEFTROWS6 pl-dict.c rows ($(LK_TERM_IMPL))" begin
    gd = LK.PL_global_data{_RT}()
    ld = LK.PL_local_data{_RT}(gd)
    # PL_open_foreign_frame(ld) on a bare local data: as test_slot_words.jl (a new engine) and test_dict_set_swipl.jl do
    fid = LK.PL_open_foreign_frame(ld)
    keys1 = [:k_one, :k_two, :k_three, :k_four]
    vals1 = Dict(:k_one => 1, :k_two => 2, :k_three => 3, :k_four => 4)
    keys2 = [:q_a, :q_b]
    vals2 = Dict(:q_a => 10, :q_b => 20)
    d1 = _l6_dict!(ld, keys1, vals1)
    d2 = _l6_dict!(ld, keys2, vals2)

    @testset "resortDictsInTerm orders nested dicts, keeping each value with its key" begin
        @test LK.dict_ordered(ld, d1 + 2, 4, Val(true))[1] == LK.PL_DICT_FALSE
        @test LK.dict_ordered(ld, d2 + 2, 2, Val(true))[1] == LK.PL_DICT_FALSE
        f2 = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, lk_sym(_RT, :f)), 2)
        g2 = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, lk_sym(_RT, :g)), 2)
        g = LK._alloc_compound!(ld, g2, 2)
        ld.gstack[g + 1] = _l6_cw(d2)
        ld.gstack[g + 2] = LK.consInt(Int64(7))
        f = LK._alloc_compound!(ld, f2, 2)
        ld.gstack[f + 1] = _l6_cw(d1)
        ld.gstack[f + 2] = _l6_cw(g)
        t = LK.PL_new_term_ref(ld)
        ld.slots[t + 1] = _l6_cw(f)
        want1 = Set(_l6_pairs(ld, d1))
        want2 = Set(_l6_pairs(ld, d2))
        @test LK.resortDictsInTerm(ld, t) === nothing
        @test LK.dict_ordered(ld, d1 + 2, 4, Val(true))[1] == LK.PL_DICT_TRUE
        @test LK.dict_ordered(ld, d2 + 2, 2, Val(true))[1] == LK.PL_DICT_TRUE
        @test Set(_l6_pairs(ld, d1)) == want1                         # each value with its key
        @test Set(_l6_pairs(ld, d2)) == want2
        @test issorted([kv[1] for kv in _l6_pairs(ld, d1)])
        @test ld.gstack[g + 2] == LK.consInt(Int64(7))                # the other cells are left alone
        before = copy(ld.gstack[d1:(d1 + 9)])
        LK.resort_dicts_in_term(ld, -(t + 1))                         # already ordered: nothing moves
        @test ld.gstack[d1:(d1 + 9)] == before
    end

    @testset "a term with no dict, an atom, an integer" begin
        t = LK.PL_new_term_ref(ld)
        ld.slots[t + 1] = LK._atom_word!(ld, lk_sym(_RT, :just_an_atom))
        @test LK.resortDictsInTerm(ld, t) === nothing
        ld.slots[t + 1] = LK.consInt(Int64(5))
        @test LK.resortDictsInTerm(ld, t) === nothing
    end

    @testset "an odd-arity compound that is not a dict is left alone (the name test)" begin
        # h(0, 10, 9, 20, 3): laid out as a 2-pair dict whose keys 9, 3 are descending; only the functor NAME `h` keeps it as is
        h5 = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, lk_sym(_RT, :h)), 5)
        h = LK._alloc_compound!(ld, h5, 5)
        for (i, v) in enumerate((0, 10, 9, 20, 3))
            ld.gstack[h + i] = LK.consInt(Int64(v))
        end
        t = LK.PL_new_term_ref(ld)
        ld.slots[t + 1] = _l6_cw(h)
        before = ld.gstack[h:(h + 5)]
        @test LK.resortDictsInTerm(ld, t) === nothing
        @test ld.gstack[h:(h + 5)] == before
    end

    @testset "the comparators" begin
        # d1 is ordered now: pair i (cell order) has the i-th smallest key word
        ks = [kv[1] for kv in _l6_pairs(ld, d1)]
        @test LK.compare_dict_entry(ld, d1 + 2, d1 + 4) == -1
        @test LK.compare_dict_entry(ld, d1 + 4, d1 + 2) == 1
        @test LK.compare_dict_entry(ld, d1 + 2, d1 + 2) == 0
        # the reader's term stack: `av` is the (1-based) index of the first KEY's reference, pair p's key is at av + 2p
        # (pl-read.jl passes `argv + 1` to dict_order_term_refs); the values (0) sit between the keys
        t0 = LK.PL_new_term_refs(ld, 6)
        terms = [t0 + i for i in 5:-1:0]                              # the handles are not in the order of the slots
        for (t, w) in zip(terms, UInt64[0, ks[3], 0, ks[1], 0, ks[2]])
            ld.slots[t + 1] = w
        end
        @test LK.compare_term_refs(ld, terms, 2, 0, 1) == 1           # ks[3] > ks[1]
        @test LK.compare_term_refs(ld, terms, 2, 1, 2) == -1          # ks[1] < ks[2]
        @test LK.compare_term_refs(ld, terms, 2, 2, 2) == 0
        @test LK._scalar_to_cmp(UInt64(1), UInt64(2)) == -1 &&
            LK._scalar_to_cmp(UInt64(2), UInt64(2)) == 0
        @test LK._scalar_to_cmp(UInt64(3), UInt64(2)) == 1
        # cmp_dict_index: an integer key sorts before an atom key, atoms by compareAtoms
        mixed = LK._alloc_compound!(ld, LK.dict_functor(ld, 3), 7)
        ld.gstack[mixed + 1] = LK._atom_word!(ld, lk_sym(_RT, :tag))
        a1 = LK._atom_word!(ld, lk_sym(_RT, :beta))
        a2 = LK._atom_word!(ld, lk_sym(_RT, :alpha))
        for (j, (kw, v)) in enumerate([(a1, 1), (LK.consInt(Int64(3)), 2), (a2, 3)])
            ld.gstack[mixed + 2 * j] = LK.consInt(Int64(v))
            ld.gstack[mixed + 2 * j + 1] = kw
        end
        @test LK.cmp_dict_index(ld, mixed, 1, 0) < 0                  # 3 < beta
        @test LK.cmp_dict_index(ld, mixed, 0, 1) > 0
        # UNVERIFIED-UNTIL-RUN: compareAtoms orders :alpha before :beta by their text (compareStandard_cells on atom words)
        @test LK.cmp_dict_index(ld, mixed, 2, 0) < 0                  # alpha < beta
        @test LK.cmp_dict_index(ld, mixed, 0, 0) == 0
    end
    LK.PL_close_foreign_frame(ld, fid)
end
