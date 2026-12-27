# ORIGINAL: the unit test of the pl-privitf.c list building (src/pl-string.jl): `allocList`, `unifyList`, `unifyDiffList`.
# Expected values are the C text's own (src/pl-privitf.c and pl-privitf.h at the pin 18168e62; the functions are not reachable
# from Prolog but through pl-file.c's stream-property lists): the block is `1+maxcells*3` cells, `unifyList` closes the list with
# `[]` and leaves the top of the stack just past the last cell, a failed unification gives the whole block back, and
# `unifyDiffList` leaves the end of the list an unbound variable that `Tail` is bound to.
# test/core_lang/test_privitf.jl — NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the list cells are read back through the term interface; src/pl-string.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PV = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine and `n` term references, each holding a fresh variable: `(ld, t)`."
function _pv_engine(::Type{T}, n::Int) where {T}
    ld = LK.PL_local_data{T}(LK.PL_global_data{T}())
    return ld, LK.PL_new_term_refs(ld, n)
end

"Add the small integer `n` to the list `ctx` holds (pl-privitf.h `addSmallIntList`)."
function _pv_add_int!(ld::LK.PL_local_data{T}, ctx::LK.list_ctx, n::Int) where {T}
    g = ctx.gstore
    ld.gstack[g] = LK.consPtr(g + 1, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    ld.gstack[g + 1] = ld.functor_dot2
    ld.gstack[g + 2] = LK.consInt(Int64(n))
    ctx.gstore += 3
    return nothing
end

_pv_cons(::Type{T}, h::T, t::T) where {T} = mk_expr(T, T[lk_sym(T, Symbol("[|]")), h, t])
_pv_list(::Type{T}, ns::Int...) where {T} =
    foldr((n, t) -> _pv_cons(T, lk_gnd(T, Int64(n)), t), ns; init=LK.mk_nil(T))

@testset "pl-privitf.c allocList" begin
    ld, t = _pv_engine(_PV, 1)
    top = ld.gTop
    ctx = LK.list_ctx(0, 0)
    @test LK.allocList(ld, 3, ctx)
    @test ctx.lp == top + 1                 # the block starts at the old top
    @test ctx.gstore == ctx.lp              # nothing is in the list yet
    @test ld.gTop == top + 10               # 1 + 3*3 cells
    ctx2 = LK.list_ctx(0, 0)
    @test LK.allocList(ld, 0, ctx2)         # the empty list still takes the head cell
    @test ctx2.lp == top + 11
    @test ld.gTop == top + 11
end

@testset "pl-privitf.c unifyList" begin
    ld, t = _pv_engine(_PV, 2)
    top = ld.gTop
    ctx = LK.list_ctx(0, 0)
    @test LK.allocList(ld, 5, ctx)          # room for five, two used: the list is shorter
    _pv_add_int!(ld, ctx, 1)
    _pv_add_int!(ld, ctx, 2)
    @test LK.unifyList(ld, t, ctx)
    @test ld.gTop == ctx.gstore             # the unused cells are given back
    @test ld.gTop == top + 7                # head cell and two cells of three: 1 + 2*3
    @test ld.gstack[ctx.gstore] == ld.atom_nil_w     # the list is closed with []
    @test lk_eq(lk_answer(ld, t), _pv_list(_PV, 1, 2))

    # the empty list: the head cell is `[]`
    ctx = LK.list_ctx(0, 0)
    @test LK.allocList(ld, 2, ctx)
    @test LK.unifyList(ld, t + 1, ctx)
    @test lk_eq(lk_answer(ld, t + 1), LK.mk_nil(_PV))
    @test ld.gTop == ctx.lp
end

@testset "pl-privitf.c unifyList fails" begin
    ld, t = _pv_engine(_PV, 1)
    LK.putSlotValue!(ld, t + 1, lk_sym(_PV, :a))      # t is the atom a: it does not unify with a list
    top = ld.gTop
    ctx = LK.list_ctx(0, 0)
    @test LK.allocList(ld, 2, ctx)
    _pv_add_int!(ld, ctx, 7)
    @test !LK.unifyList(ld, t, ctx)
    @test ld.gTop == top                    # gTop = ctx->lp: the whole block is given back
end

@testset "pl-privitf.c unifyDiffList" begin
    ld, t = _pv_engine(_PV, 2)
    top = ld.gTop
    ctx = LK.list_ctx(0, 0)
    @test LK.allocList(ld, 4, ctx)
    _pv_add_int!(ld, ctx, 1)
    _pv_add_int!(ld, ctx, 2)
    @test LK.unifyDiffList(ld, t, t + 1, ctx)
    @test ld.gTop == ctx.gstore             # the end of the list is the last cell kept
    # setVar: the open end of the list is a variable, the one Tail stands for. A term reference's variable is a global cell here, older
    # than the list (PL_new_term_refs, DIVERGES), so the unification binds the end to it, where C binds the local reference to the end
    k, _, v = LK._deref_loc(ld, ctx.gstore)
    @test k == LK.DU_CELL && (k, v) == LK._deref_loc(ld, -(t + 2))[[1, 3]]
    # Tail is that variable: closing it with [] makes Head the list [1,2]
    @test LK.PL_unify_nil(ld, t + 1)
    @test lk_eq(lk_answer(ld, t), _pv_list(_PV, 1, 2))

    # a Head that does not match gives the whole block back
    ld, t = _pv_engine(_PV, 2)
    LK.putSlotValue!(ld, t + 1, lk_sym(_PV, :a))
    top = ld.gTop
    ctx = LK.list_ctx(0, 0)
    @test LK.allocList(ld, 1, ctx)
    _pv_add_int!(ld, ctx, 3)
    @test !LK.unifyDiffList(ld, t, t + 1, ctx)
    @test ld.gTop == top
end
