# ORIGINAL: white-box rows of `'$memberchk'/3` (pl-list.c:109-152) on an unbooted database — no swipl-devel counterpart.
# test/core_lang/test_memberchk_wb.jl — the built-in is called directly, before any boot file runs: `memberchk/2` of
# boot/init.pl is built on it, so a wrong `Tail` is read here first. The expected answers are swipl 10.1.20's (the rows'
# goals, asked there); the program rows with the same goals are test_bootpred3_swipl.jl's bp3m.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the built-in rides the term layer through the FLI (unify, get, lists)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
# the default payload: the rows need atoms and lists only, and the reference type is then the precompiled DefaultTerm
const _MW = lk_term_type(Union{Int64, Float64, String})
_mwa(x::String) = lk_sym(_MW, Symbol(x))

"A fresh engine without a boot, with an open foreign frame."
function _mw_engine()
    ld = LK.PL_local_data{_MW}(LK.setupProlog(_MW))
    LK.PL_open_foreign_frame(ld)
    return ld
end

"A new term reference holding the atom `x`."
function _mw_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_unify_atom(ld, t, _mwa(x))
    return t
end

"A new term reference holding the list of the atoms `xs` before `tail` (`[]` when `tail` is nothing)."
function _mw_list(ld, xs::Vector{String}, tail=nothing)
    l = LK.PL_new_term_refs(ld, 1)
    if tail === nothing
        @test LK.PL_unify_nil(ld, l)
    else
        @test LK.PL_unify(ld, l, tail)
    end
    for x in reverse(xs)
        @test LK.PL_cons_list(ld, l, _mw_atom(ld, x), l)
    end
    return l
end

"`'\$memberchk'(elem, list, t3)`, called as the foreign function."
function _mw_call(ld, elem::String, list, t3)
    a = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_unify(ld, a, _mw_atom(ld, elem))
    @test LK.PL_unify(ld, a + 1, list)
    @test LK.PL_unify(ld, a + 2, t3)
    ctx = LK.foreign_context{_MW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    return LK.pl_memberchk3_va(ld, a, 3, ctx), a + 2
end

@testset "'\$memberchk'/3 without a boot" begin
    # swipl: yes, T = []
    ld = _mw_engine()
    rc, t = _mw_call(ld, "b", _mw_list(ld, ["a", "b", "c"]), LK.PL_new_term_refs(ld, 1))
    @test rc == LK.FTRUE
    @test LK.PL_get_nil(ld, t)

    # swipl: no (a found element, the third argument bound to another atom)
    ld = _mw_engine()
    rc, _ = _mw_call(ld, "b", _mw_list(ld, ["a", "b", "c"]), _mw_atom(ld, "x"))
    @test rc == LK.FFALSE

    # swipl: yes (the third argument bound to [])
    ld = _mw_engine()
    nil = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_unify_nil(ld, nil)
    rc, t = _mw_call(ld, "b", _mw_list(ld, ["a", "b", "c"]), nil)
    @test rc == LK.FTRUE
    @test LK.PL_get_nil(ld, t)

    # swipl: yes, the third argument is the open tail: binding it binds the list's tail
    ld = _mw_engine()
    open_tail = LK.PL_new_term_refs(ld, 1)
    rc, t = _mw_call(ld, "c", _mw_list(ld, ["a"], open_tail), LK.PL_new_term_refs(ld, 1))
    @test rc == LK.FTRUE
    @test LK.PL_is_variable(ld, t)
    @test LK.PL_unify_nil(ld, t)
    @test LK.PL_get_nil(ld, open_tail)

    # swipl: yes, an unbound list is its own open tail
    ld = _mw_engine()
    whole = LK.PL_new_term_refs(ld, 1)
    rc, t = _mw_call(ld, "a", whole, LK.PL_new_term_refs(ld, 1))
    @test rc == LK.FTRUE
    @test LK.PL_is_variable(ld, t)
    @test LK.PL_unify_nil(ld, t)
    @test LK.PL_get_nil(ld, whole)
end
