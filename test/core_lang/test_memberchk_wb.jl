# ORIGINAL: white-box rows of `'$memberchk'/3` (pl-list.c:109-152) on an unbooted database — no swipl-devel counterpart.
# test/core_lang/test_memberchk_wb.jl — the built-in is called directly, before any boot file runs: `memberchk/2` of
# boot/init.pl is built on it, so a wrong `Tail` is read here first. The expected answers are swipl 10.1.20's (the rows'
# goals, asked there); the program rows with the same goals are test_bootpred3_swipl.jl's bp3m.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the built-in rides the term layer through the FLI (unify, get, lists)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "overflow_ctx_common.jl"))
const _MW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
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

"A new term reference holding `n` atoms `a` and then the atom `last`, a proper list."
function _mw_long(ld, n::Int, last::String)
    l = _mw_list(ld, [last])
    a = _mw_atom(ld, "a")
    ok = true
    for _ in 1:n
        ok &= LK.PL_cons_list(ld, l, a, l)
    end
    @test ok
    return l
end

@testset "'\$memberchk'/3 handles the pending signals at every 10000th cell" begin
    # (pl-list.c:122: `if ( ++done % 10000 == 0 ) { if ( PL_handle_signals() < 0 ) return false; ... }`)
    # nothing pending: the walk goes on past the 10000th cell (swipl: numlist(1,10001,L), memberchk(10001,L) is true)
    ld = _mw_engine()
    rc, t = _mw_call(ld, "b", _mw_long(ld, 10000, "b"), LK.PL_new_term_refs(ld, 1))
    @test rc == LK.FTRUE
    @test LK.PL_get_nil(ld, t)

    # SIG_GC pending: served inside the walk, which then goes on (its handler collects: the walk's terms are in references)
    ld = _mw_engine()
    l = _mw_long(ld, 10000, "b")
    c0 = Int(ld.gc.stats.totals.collections)
    @test LK.raiseSignal(ld, LK.SIG_GC)
    rc, t = _mw_call(ld, "b", l, LK.PL_new_term_refs(ld, 1))
    @test rc == LK.FTRUE
    @test LK.PL_get_nil(ld, t)
    @test !LK.pendingGcSignal(ld, LK.SIG_GC)
    @test Int(ld.gc.stats.totals.collections) == c0 + 1
    @test LK.lengthList(ld, l, false) == 10001

    # a match at the 9999th cell: the signal is still pending
    ld = _mw_engine()
    l = _mw_long(ld, 9998, "b")
    @test LK.raiseSignal(ld, LK.SIG_GC)
    rc, _ = _mw_call(ld, "b", l, LK.PL_new_term_refs(ld, 1))
    @test rc == LK.FTRUE
    @test LK.pendingGcSignal(ld, LK.SIG_GC)

    # an exception a handler raises (`handleSignals` -1; SIG_PLABORT) ends the walk before the match behind it
    ld = _mw_engine()
    l = _mw_long(ld, 10000, "b")
    a = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_unify(ld, a, _mw_atom(ld, "b")) && LK.PL_unify(ld, a + 1, l)
    @test LK.raiseSignal(ld, LK.SIG_PLABORT)
    ctx = LK.foreign_context{_MW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_memberchk3_va(ld, a, 3, ctx) == LK.FFALSE
    @test ld.exception_term != 0
    @test LK.PL_is_variable(ld, a + 2)
end

@testset "'\$length'/2: a length no stack holds is the global stack's overflow" begin
    # swipl 10.1.20, `catch('\$length'(_, N), error(E, _), true)`: E = resource_error(stack) for each of these
    for n in (
        1000000000,
        3074457345618258602,
        3074457345618258603,
        4611686018427387904,
        typemax(Int64)
    )
        ld = _mw_engine()
        a = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_unify_integer(ld, a + 1, n)
        ctx = LK.foreign_context{_MW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        @test LK.pl_dlength2_va(ld, a, 2, ctx) == LK.FFALSE
        @test ld.exception_term != 0
        @test ld.exception_term != 0 &&
            ovf_ball(_MW, lk_answer(ld, ld.exception_term)) !== nothing
        @test LK.PL_is_variable(ld, a)
    end
end

# The rows below are the C text's (pl-prims.c at the pin): no Prolog goal shows at which cell a signal is handled.
_mw_ctx() = LK.foreign_context{_MW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_mw_pending(ld) = LK.pendingGcSignal(ld, LK.SIG_GC)

@testset "'\$seek_list'/4 handles the pending signals where the count left is a multiple of 1024" begin
    # (pl-prims.c:3022: `if ( size%1024 == 0 && PL_handle_signals() < 0 ) return false;`)
    for (count, len, served, rest) in (
        (3, 10, true, 7), (2000, 3000, true, 1000), (1000, 5, false, 0), (1030, 6, true, 0)
    )
        ld = _mw_engine()
        a = LK.PL_new_term_refs(ld, 4)
        @test LK.PL_unify_integer(ld, a, count) &&
            LK.PL_unify(ld, a + 1, _mw_long(ld, len - 1, "b"))
        @test LK.raiseSignal(ld, LK.SIG_GC)
        @test LK.pl_seek_list4_va(ld, a, 4, _mw_ctx()) == LK.FTRUE
        @test _mw_pending(ld) == !served
        @test LK.lengthList(ld, a + 3, false) == rest
        @test LK.PL_get_integer(ld, a + 2) == max(count - len, 0)
    end
    # an exception a handler raises (`handleSignals` -1; SIG_PLABORT) ends it
    ld = _mw_engine()
    a = LK.PL_new_term_refs(ld, 4)
    @test LK.PL_unify_integer(ld, a, 3) && LK.PL_unify(ld, a + 1, _mw_long(ld, 9, "b"))
    @test LK.raiseSignal(ld, LK.SIG_PLABORT)
    @test LK.pl_seek_list4_va(ld, a, 4, _mw_ctx()) == LK.FFALSE
    @test ld.exception_term != 0 && LK.PL_is_variable(ld, a + 3)
    # an exception that is pending already: since 10.1.21 (f135e5790) handleSignals answers 0 and leaves the signals, so the walk goes on
    ld = _mw_engine()
    a = LK.PL_new_term_refs(ld, 4)
    @test LK.PL_unify_integer(ld, a, 3) && LK.PL_unify(ld, a + 1, _mw_long(ld, 9, "b"))
    @test !LK.PL_error(ld, "", 0, "", LK.ERR_TYPE, _mwa("list"), a + 1)
    @test LK.raiseSignal(ld, LK.SIG_GC)
    @test LK.pl_seek_list4_va(ld, a, 4, _mw_ctx()) == LK.FTRUE
    @test _mw_pending(ld) && LK.lengthList(ld, a + 3, false) == 7
end

"The list of the unbound variable `v`, `n` atoms and the variables `v`, `w`, `v` as a term reference: `n + 4` compounds."
function _mw_vars(ld, n::Int)
    v = LK.PL_new_term_refs(ld, 2)
    l = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_unify_nil(ld, l)
    @test LK.PL_cons_list(ld, l, v, l) && LK.PL_cons_list(ld, l, v + 1, l) &&
        LK.PL_cons_list(ld, l, v, l)
    a = _mw_atom(ld, "a")
    @test all(LK.PL_cons_list(ld, l, a, l) for _ in 1:n) && LK.PL_cons_list(ld, l, v, l)
    return l
end

@testset "term_variables handles the signals pending at its 32768th compound and walks again" begin
    for flags in (0, LK.TV_SINGLETON, LK.TV_SHARED)
        want = flags == 0 ? 2 : 1                           # v and w; w once; v more than once
        for (n, served) in ((40000, true), (100, false))    # `(++progress % 32768) == 0 && is_signalled()`
            ld = _mw_engine()
            l = _mw_vars(ld, n)
            @test LK.raiseSignal(ld, LK.SIG_GC)
            out = LK.PL_new_term_refs(ld, 1)
            @test LK.term_variables(ld, l, out, 0, flags)
            @test LK.lengthList(ld, out, false) == want
            if flags == 0                                   # the references of the walk that stopped are gone
                h = LK.PL_new_term_refs(ld, 3)
                @test LK.PL_get_list(ld, out, h, h + 2) &&
                    LK.PL_get_list(ld, h + 2, h + 1, h + 2)
                @test !LK.PL_same_term(ld, h, h + 1)
            end
            @test _mw_pending(ld) == !served
            @test isempty(ld.cycle_vstack)                  # no mark is left
        end
        # a critical region: `is_signalled() && !LD->critical` is false, the walk goes on
        ld = _mw_engine()
        l = _mw_vars(ld, 40000)
        @test LK.raiseSignal(ld, LK.SIG_GC)
        out = LK.PL_new_term_refs(ld, 1)
        LK.startCritical(ld)
        @test LK.term_variables(ld, l, out, 0, flags)
        @test LK.lengthList(ld, out, false) == want && _mw_pending(ld)
        # an exception the handler raises: no answer
        ld = _mw_engine()
        l = _mw_vars(ld, 40000)
        out = LK.PL_new_term_refs(ld, 1)
        @test LK.raiseSignal(ld, LK.SIG_PLABORT)
        @test !LK.term_variables(ld, l, out, 0, flags)
        @test ld.exception_term != 0
        @test LK.PL_is_variable(ld, out) && isempty(ld.cycle_vstack)
        # called with an exception pending: the signals stay (f135e5790) and the C's assert(!is_signalled()) (pl-prims.c:3806) sees them
        ld = _mw_engine()
        l = _mw_vars(ld, 40000)
        out = LK.PL_new_term_refs(ld, 1)
        @test !LK.PL_error(ld, "", 0, "", LK.ERR_TYPE, _mwa("list"), out)
        @test LK.raiseSignal(ld, LK.SIG_GC)
        @test_throws AssertionError LK.term_variables(ld, l, out, 0, flags)
    end
end

@testset "numberVars handles the signals pending at the 32768th compound of a singletons walk only" begin
    for (n, singletons, served) in ((40000, 1, true), (100, 1, false), (40000, 0, false))
        ld = _mw_engine()
        l = _mw_vars(ld, n)
        opts = LK.nv_options{_MW}(_mwa("\$VAR"), 0, LK.AV_SKIP, singletons, false)
        @test LK.raiseSignal(ld, LK.SIG_GC)
        @test LK.numberVars(ld, l, opts, 0) == (singletons == 1 ? 1 : 2)    # v is numbered, w is '_'; else both are
        @test _mw_pending(ld) == !served
    end
    # an exception the handler raises; one that is pending at the call (pl-prims.c:3532, as term_variables above)
    opts() = LK.nv_options{_MW}(_mwa("\$VAR"), 0, LK.AV_SKIP, 1, false)    # numberVars writes into it
    ld = _mw_engine()
    l = _mw_vars(ld, 40000)
    @test LK.raiseSignal(ld, LK.SIG_PLABORT)
    @test LK.numberVars(ld, l, opts(), 0) == LK.NV_ERROR
    @test ld.exception_term != 0
    ld = _mw_engine()
    l = _mw_vars(ld, 40000)
    @test !LK.PL_error(ld, "", 0, "", LK.ERR_TYPE, _mwa("list"), l)
    @test LK.raiseSignal(ld, LK.SIG_GC)
    @test_throws AssertionError LK.numberVars(ld, l, opts(), 0)
end
