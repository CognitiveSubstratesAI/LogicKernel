# UPSTREAM: swipl-devel tests/core_lang/test_bips.pl @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (C): Ulrich Neumerkel
#
# The units of swipl-devel's test_bips.pl that exercise what LogicKernel has ported so far —
# `ground/1` (our `is_ground`) and `compare/3` / `==/2` (our `compareStandard`, src/pl-prims.jl) —
# under upstream's own unit names, each case as upstream states it.
#
# `iso_8_4_2_3_a/b` — compare/3 rejecting a non-atom / non-order first argument — call the BUILT-IN
# `compare/3` (V5a2, through the foreign call path) and check the error's formal, as plunit's
# `error(F)` does.
#
# NOT PORTED from this file, and why:
#   iso_8_11_8            stream positions at end of file — streams are not part of the kernel.
#   bips_occurs_check_error, arg, length, is_most_general_term — builtins not ported yet.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BT = lk_term_type(Union{Int64, Float64, String})
_ba(x::Symbol) = lk_sym(_BT, x)
_bg(x) = lk_gnd(_BT, x)
"The atom whose text is `s`, which may hold the character 0 (NUL-ATOM-1)."
_bn(s) = _ba(LogicKernel._sym_of_text(s))
_bc(xs::_BT...) = mk_expr(_BT, _BT[xs...])
_bv(k) = mk_var(_BT, UInt64(k))
# Prolog's order atom from our -1/0/1, so each case reads like upstream's `Order == (<)`.
_border(a, b) = (:<, :(=), :>)[compareStandard(a, b) + 2]
# The built-in `compare/3` (V5a2) called as a query on `o, x, y`: its exception's formal, or nothing.
function _bcompare_formal(o::_BT, x::_BT, y::_BT)
    LK = LogicKernel
    gd = LK.PL_global_data{_BT}()
    ld = LK.PL_local_data{_BT}(gd)
    p = LK.isCurrentProcedure(sym_key(_ba(:compare)), 3, LK.MODULE_system(gd))
    a = LK.PL_new_term_refs(ld, 3)
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    LK.putSlotValue!(ld, a + 1, o, pvm)
    LK.putSlotValue!(ld, a + 2, x, pvm)
    LK.putSlotValue!(ld, a + 3, y, pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, p, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    f = if rc == LK.PL_S_EXCEPTION
        child(lk_answer(ld, LK.PL_exception(ld, qid)), 2)
    else
        nothing
    end
    LK.PL_close_query(ld, qid)
    return f
end

@testset "bips" begin
    # PORT: test_bips.pl iso_8_3_10_4
    @testset "iso_8_3_10_4" begin
        @test is_ground(_bg(3))                                    # ground(3).
        @test !is_ground(_bc(_ba(:a), _bg(1), _bv(1)))             # ground(a(1,_)) fails.
    end

    # PORT: test_bips.pl iso_8_3_10
    @testset "iso_8_3_10" begin
        for _ in 0:20                                              # forall(between(0,20,_), …)
            @test is_ground(_bc(_ba(:-), _bg(1), _bg(2)))          # X=1, Y=2, ground(X-Y)
        end
        @test is_ground(_bc(_ba(:-), _bg(1), _bg(1)))              # ground(1-1)
    end

    # PORT: test_bips.pl iso_8_4_2_4
    @testset "iso_8_4_2_4" begin
        @test _border(_bg(3), _bg(5)) === :<                       # compare(Order, 3, 5)
        @test _border(_ba(:d), _ba(:d)) === :(=)                   # compare(Order, d, d)
        # upstream comments out `compare(Order, 3, 3.0)` as a "current disagreement" (ISO says >,
        # SWI's non-ISO mode puts the float first); the live differential pins SWI's behaviour.
    end

    # PORT: test_bips.pl iso_8_4_2_3_a
    @testset "iso_8_4_2_3_a" begin                  # error(type_error(atom, 1+1))
        x = _bc(_ba(:+), _bg(1), _bg(1))
        f = _bcompare_formal(x, _ba(:b), _ba(:c))   # compare(1+1, b, c)
        @test f !== nothing &&
            compareStandard(f, _bc(_ba(:type_error), _ba(:atom), x)) == 0
    end
    # PORT: test_bips.pl iso_8_4_2_3_b
    @testset "iso_8_4_2_3_b" begin                  # error(domain_error(order, a))
        f = _bcompare_formal(_ba(:a), _ba(:b), _ba(:c))     # compare(a, b, c)
        @test f !== nothing &&
            compareStandard(f, _bc(_ba(:domain_error), _ba(:order), _ba(:a))) == 0
    end

    # Compare must order by Unicode CODE POINT, not by UTF-16 code unit (upstream's comment): a
    # non-BMP code point is stored as a surrogate pair on 16-bit wchar_t platforms and would sort
    # below BMP code points U+DC00..U+FFFF. Julia compares UTF-8, which preserves code-point order.
    # PORT: test_bips.pl non_bmp_vs_bmp_unified
    @testset "non_bmp_vs_bmp_unified" begin
        @test _border(_ba(Symbol("\U0001D11E")), _ba(Symbol("豈"))) === :>     # U+1D11E > U+8C48
    end

    # PORT: test_bips.pl non_bmp_vs_bmp_compat
    @testset "non_bmp_vs_bmp_compat" begin
        @test _border(_ba(Symbol("\U0001D11E")), _ba(Symbol("豈"))) === :>     # U+1D11E > U+F900
    end

    # PORT: test_bips.pl non_bmp_vs_bmp_halfwidth
    @testset "non_bmp_vs_bmp_halfwidth" begin
        @test _border(_ba(Symbol("\U0001D11E")), _ba(Symbol("ﾀ"))) === :>     # U+1D11E > U+FF80
    end

    # PORT: test_bips.pl zero_codes
    # DIVERGES (representation, NUL-ATOM-1): the atom's Symbol carries the character 0 as `C0 80`
    # (`_sym_of_text`), the order is the TEXT's (compareAtoms reads the pair as the character 0).
    @testset "zero_codes" begin
        @test _border(_bn("ကhello\0world"), _bn("ကhello")) === :>
        # the character 0 is below every other character and above the end of the text; the raw
        # bytes `C0 80` would sort between ASCII and U+0080
        z, a, e, c1, u80 = ("\0", "a", "", "\x01", "\u80")
        @test _border(_bn(z), _bn(a)) === :<
        @test _border(_bn(z), _bn(c1)) === :<
        @test _border(_bn(z), _bn(u80)) === :<
        @test _border(_bn(z), _bn(e)) === :>
        @test _border(_bn("a\0"), _bn(a)) === :>
        @test _border(_bn("a\0"), _bn("a\0")) === :(=)
        @test _border(_bn("a\0b"), _bn("a\0c")) === :<
        @test _border(_bn("a\0b"), _bn("ab")) === :<
    end
end

@testset "eq" begin
    # PORT: test_bips.pl eq_ff
    @testset "eq_ff" begin
        v = _bv(1)
        @test compareStandard(v, v, true) == 0                     # a :- A == A.
    end
end
