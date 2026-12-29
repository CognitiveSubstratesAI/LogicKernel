# ORIGINAL: tests of the reference term type Term{G}; no swipl-devel counterpart.
# test/core_lang/test_default_term.jl — what the DEFAULT term type promises beyond the interface: its
# constructors, DefaultTerm, `==`/`hash` following identity, printing, and that comparing deep terms
# does not recurse (the ported `do_compare` walks an explicit agenda).
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "child_run.jl"))

const _TT = DefaultTerm
_s(x) = sym_term(_TT, x)
_g(x) = gnd_term(_TT, x)
_e(xs::_TT...) = mk_expr(_TT, _TT[xs...])

@testset "default term type" begin
    # User, 2026-10-05: a leaf's children are ONE empty vector per term type (`_no_children`), not an
    # empty vector per leaf; nothing may push to it, or every leaf would grow children.
    # test/runtests.jl also checks it is still empty after EVERY unit.
    @testset "every leaf shares the one empty child vector, and it stays empty" begin
        e = LogicKernel._no_children(_TT)
        leaves = (
            mk_var(_TT, UInt64(1)), var_term(_TT, UInt64(2)), _s(:a), _g(1), _g(1.5),
            _g("s"),
            LogicKernel.mk_reserved_symbol(_TT, Symbol("[]"))
        )
        @test all(l -> getfield(l, :children) === e, leaves)
        @test LogicKernel._no_children(Term{Float64}) !== e          # its own per term type
        # a workload over those leaves: built into compounds, compared, hashed, put on the cells,
        # unified there and read back (f3-3: until then unified on terms, `pl_unify!`)
        t = _e(_s(:f), leaves...)
        @test compareStandard(t, _e(_s(:f), leaves...)) == 0 && hash(t) == hash(t)
        ld = LogicKernel.PL_local_data{_TT}(LogicKernel.PL_global_data{_TT}())
        r = LogicKernel.PL_new_term_refs(ld, 2)
        LogicKernel.putSlotValue!(ld, r + 1, leaves[1])
        LogicKernel.putSlotValue!(ld, r + 2, _e(_s(:g), leaves[2], _g(3)))
        @test LogicKernel.do_unify_cells(ld, -(r + 1), -(r + 2)) == LogicKernel.BOOLEX_TRUE
        @test nchildren(
            LogicKernel.export_cells(ld, LogicKernel.cell_export{_TT}(), -(r + 1))
        ) == 3
        @test isempty(e) && all(l -> nchildren(l) == 0, leaves)
    end

    @testset "constructors cache what the interface reads" begin
        v = mk_var(_TT, UInt64(3))
        @test !is_ground(_e(_s(:f), v)) && is_ground(_e(_s(:f), _g(1)))
        @test is_ground(_e()) && !is_ground(_e(_e(_e(v))))
        @test gnd_key(_g(1)) == gnd_value_key(1) && gnd_key(_g("x")) == gnd_value_key("x")
        @test sym_key(_s(:foo)) == sym_key(_s(Symbol("foo")))       # the same interned symbol
    end

    @testset "sym_hash is the same in another process — the index's keys are reproducible" begin
        names = ["a", "foo", "a b", "α", "p1", "[|]", ""]
        here = [sym_hash(_s(Symbol(n))) for n in names]
        @test allunique(here)                       # on this sample (collisions are allowed)
        code =
            "using LogicKernel; for n in $(repr(names)) " *
            "println(sym_hash(sym_term(DefaultTerm, Symbol(n)))) end"
        cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(pkgdir(LogicKernel)) -e $code`
        there = parse.(
            UInt64, split(strip(lk_read_child("sym_hash in another process", cmd)), '\n')
        )
        @test length(there) == length(names)        # the other process answered for every name
        @test there == here
    end

    # SWI-Prolog 10.1.16, measured 2026-10-03: `1 = 1.0` fails, `0.0 = -0.0` fails, two NaNs from
    # `is nan` unify, and big integers unify by value.
    @testset "gnd_equal and gnd_value_key follow SWI's identity" begin
        @test !gnd_equal(_g(1), _g(1.0))                            # 1 = 1.0 fails
        @test !gnd_equal(_g(0.0), _g(-0.0))                         # floats by bit pattern
        @test gnd_equal(_g(NaN), _g(NaN))                           # an identical NaN unifies
        @test gnd_equal(_g(2), _g(2)) && gnd_equal(_g("a"), _g("a"))
        @test !gnd_equal(_g("a"), _g("b")) && !gnd_equal(_g(1), _g("1"))
        BT = Term{Union{Int64, BigInt}}
        @test gnd_equal(gnd_term(BT, 5), gnd_term(BT, big(5)))     # one integer type
        @test compareStandard(gnd_term(BT, 5), gnd_term(BT, big(5))) == 0
        @test gnd_value_key(5) == gnd_value_key(big(5))
        @test gnd_value_key(typemin(Int64)) == gnd_value_key(big(typemin(Int64)))
        @test gnd_value_key(typemax(Int64)) == gnd_value_key(big(typemax(Int64)))
        # the sign is part of the key, also where the low 64 bits agree: swipl 11.1.0 leaves no choice point (S13FIXD2)
        @test gnd_value_key(typemin(Int64)) != gnd_value_key(big(2)^63)
        @test gnd_value_key(-1) != gnd_value_key(big(2)^64 - 1)
        @test gnd_value_key(5) != gnd_value_key(5 - big(2)^64)
        # hashed as the float it is exactly, whose bits are those of this Int64
        @test gnd_value_key(-big(2)^64) != gnd_value_key(-4327959241903046656)
        @test gnd_value_key(big(2)^64 + 5) != gnd_value_key(5 - big(2)^65)
        @test gnd_value_key(1) != gnd_value_key(1.0)                # unify apart, key apart
        @test gnd_value_key(0.0) != gnd_value_key(-0.0)
        @test gnd_value_key(true) != gnd_value_key(1)
        @test gnd_value_key('a') !== nothing && gnd_value_key(:s) !== nothing
        @test gnd_value_key([1]) === nothing && gnd_value_key((1, 2)) === nothing
        @test gnd_value_key(1 + 0im) === nothing
    end

    @testset "== and hash follow identity in the standard order" begin
        ts = (_s(:a), _s(:a), _g(1), _g(1.0), _g(0.0), _g(-0.0), _g("a"),
            mk_var(_TT, UInt64(1)),
            mk_var(_TT, UInt64(1)), _e(_s(:f), _g(1)), _e(_s(:f), _g(1)),
            _e(_s(:f), _g(1.0)))
        ok = true
        for a in ts, b in ts
            ok &= (a == b) == (compareStandard(a, b) == 0)
            (a == b) && (ok &= hash(a) == hash(b))
        end
        @test ok
        @test length(Set(ts)) == 9          # :a 1 1.0 0.0 -0.0 "a" _G1 (f 1) (f 1.0) — twins collapse
    end

    # T1: four number types in one payload. Every pair goes through `_compare_number_with`; the order is swipl's
    # (10.1.20, `msort/2`, probed 2026-12-25): by value, and the float first on a tie.
    @testset "the standard order over DefaultTerm's number types, every pair" begin
        ascending = (
            -big(2)^70, -1, 0.0, 0, big(1) // 3, 0.5, 1.0, 1, 2, big(7) // 3, 2.5,
            big(5) // 2,
            big(2)^70, 1.0e30, "a"
        )
        ts = _TT[_g(x) for x in ascending]
        push!(ts, _s(:a))
        for i in eachindex(ts), j in eachindex(ts)
            want = sign(i - j)
            @test (i, j, atomic_compare(ts[i], ts[j])) == (i, j, want)
            @test (i, j, gnd_equal(ts[i], ts[j])) == (i, j, i == j)
        end
        @test issorted(sort(reverse(ts); lt=(a, b) -> compareStandard(a, b) < 0);
            lt=(a, b) -> compareStandard(a, b) < 0)
    end

    # `==` has one integer type, so `hash` has: 5 may stand in a term as an Int64 or as a BigInt
    @testset "an integer hashes alike as an Int64 and as a BigInt" begin
        for n in (0, 5, -5, typemax(Int64), typemin(Int64))
            a, b = _g(n), _g(big(n))
            @test gnd_value(a) isa Int64 && gnd_value(b) isa BigInt
            @test a == b && hash(a) == hash(b)
            @test hash(_e(_s(:f), a)) == hash(_e(_s(:f), b))
        end
        @test length(Set([_g(5), _g(big(5)), _g(5.0), _g(big(5) // 2), _g(2.5)])) == 4
        @test hash(_g(1)) != hash(_g(1.0))                          # apart, as `==`
        @test _g(big(2)^70) == _g(big(2)^70) && hash(_g(big(2)^70)) == hash(_g(big(2)^70))
        @test _g(big(1) // 3) == _g(big(1) // 3) &&
            hash(_g(big(1) // 3)) == hash(_g(big(1) // 3))
    end

    # the reference type's canonical rationals (src/default_term.jl `_canonical_gnd`): the integer is
    # stored in a type the payload G holds — the numerator's own, else Int64 when it fits, else
    # BigInt — and a payload with no integer type REFUSES a denominator-1 rational
    @testset "a denominator-1 rational is stored in an integer type the payload holds" begin
        G1 = Union{Int64, Rational{BigInt}}                     # no BigInt: the Int64 branch
        t = gnd_term(Term{G1}, Rational{BigInt}(5, 1))
        @test gnd_value(t) === Int64(5) && number_kind(t) === NUM_INTEGER
        @test_throws ArgumentError gnd_term(Term{G1}, Rational{BigInt}(big(2)^70, 1))  # no room
        @test_throws ArgumentError gnd_term(Term{Rational{Int64}}, 2 // 1)  # no integer type at all
        @test gnd_value(gnd_term(Term{Rational{Int64}}, 1 // 2)) === 1 // 2     # a true rational
        G2 = Union{BigInt, Rational{BigInt}}                    # the numerator's own type
        @test gnd_value(gnd_term(Term{G2}, Rational{BigInt}(big(2)^70, 1))) == big(2)^70
        @test gnd_value(gnd_term(Term{G2}, Rational{BigInt}(big(2)^70, 1))) isa BigInt
        # the BigInt BRANCH: a numerator type G lacks (Int128), beyond Int64, BigInt in G
        G3 = Union{BigInt, Rational{Int128}}
        t3 = gnd_term(Term{G3}, Rational{Int128}(Int128(2)^70, 1))
        @test gnd_value(t3) isa BigInt && gnd_value(t3) == big(2)^70
        @test compareStandard(t3, gnd_term(Term{G3}, big(2)^70)) == 0
    end

    @testset "printing" begin
        @test repr(_e(_s(:f), _g(1), _g("s"), mk_var(_TT, UInt64(7)), _e())) ==
            "(f 1 \"s\" _G7 ())"
        # each payload type prints as Julia prints the value
        @test repr(_e(_g(big(2)^70), _g(big(1) // 3), _g(1.5))) ==
            "(1180591620717411303424 1//3 1.5)"
    end

    @testset "comparing deep terms does not recurse" begin
        deep(leaf) = (
            t=leaf;
            for _ in 1:200_000
                t = _e(_s(:f), t)
            end;
            t
        )
        a, b = deep(_g(1)), deep(_g(2))
        @test compareStandard(a, b) == -1                # decided 200 000 levels down, no stack overflow
        @test compareStandard(a, deep(_g(1))) == 0
    end

    # The kernel's two-term entry points used to refuse two term types by their diagonal signature
    # `(t1::T, t2::T)`; that signature also refused every abstract hierarchy, so it is gone, and the
    # refusal is now explicit (`term_type`).
    @testset "two term types cannot be compared" begin
        other = Term{Float64}
        @test term_type(_s(:a)) === _TT && term_type(sym_term(other, :a)) === other
        @test_throws ArgumentError compareStandard(_s(:a), sym_term(other, :a))
        @test_throws ArgumentError compareStandard(_s(:a), sym_term(other, :a), true)
        @test_throws ArgumentError LogicKernel.is_variant_ptr(_s(:a), sym_term(other, :a))
        @test compareStandard(_s(:a), _s(:a)) == 0      # one term type: compared as before
    end
end
