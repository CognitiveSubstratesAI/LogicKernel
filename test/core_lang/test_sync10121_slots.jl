# ORIGINAL: the unit test of the shared frame slots of swipl-devel V10.1.21 (pl-comp.c: the branch tree of analyseVariables2, assign_shared_slots,
# an_slot_sets, balanceSlots, decompileBodyIter with renew_shared_vars). The slots and the sets are read from the C of 10.1.21: the swipl on PATH
# is 10.1.20, which shares none.
# test/core_lang/test_sync10121_slots.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the compiler walks the term layer: src/pl-comp.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _sl_new()
    gd = LK.PL_global_data{_SL}()
    ld = LK.PL_local_data{_SL}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_sl_a(name::Symbol) = LK.mk_sym(_SL, name)
_sl_c(name::Symbol, args::_SL...) = LK.mk_expr(_SL, _SL[_sl_a(name), args...])
_sl_v() = LK.mk_var(_SL, LK.fresh_var_keys!(1))
_sl_and(a, b) = _sl_c(Symbol(","), a, b)
_sl_or(a, b) = _sl_c(Symbol(";"), a, b)
# a variable used twice: no void
_sl_use(x) = _sl_and(_sl_c(:q, x), _sl_c(:r, x))

"The analysis of `sl_p(Args) :- body`: `(ci, frame size)`."
function _sl_analyse(gd, body::_SL, args::_SL...)
    user = LK.MODULE_user(gd)
    proc = LK.lookupProcedure(_sl_a(:sl_p), length(args), user)
    ci = LK.compileInfo{_SL}(gd, length(args), user, proc)
    head = isempty(args) ? _sl_a(:sl_p) : _sl_c(:sl_p, args...)
    return ci, LK.analyse_variables!(gd, ci, head, body)
end
_sl_offsets(ci, vs...) = [ci.vardefs[LK.var_key(v)].offset for v in vs]
_sl_shared(ci) = (ci.flags & LK.CL_SHARED_SLOTS) != 0
function _sl_sets(ci, disj)
    r = LK.an_find_slot_sets(ci, disj)
    r === nothing && return nothing
    return map(s -> s.slots[(s.off + 1):(s.off + s.size)], r)
end

@testset "sl01 the variables of the two alternatives share a slot above the others" begin
    gd, _ = _sl_new()
    a, x, y = _sl_v(), _sl_v(), _sl_v()
    for name in (Symbol(";"), Symbol("|"))
        body = _sl_c(
            name,
            _sl_and(_sl_c(:q, a, x), _sl_c(:r, x)),
            _sl_and(_sl_c(:q, a, y), _sl_c(:r, y))
        )
        ci, nv = _sl_analyse(gd, body, a)
        @test _sl_offsets(ci, a, x, y) == [0, 1, 1] && nv == 2
        @test _sl_shared(ci) && ci.shared_base == 1
        @test _sl_sets(ci, body) == ([0, 1], [0, 1])
    end
end

@testset "sl02 a variable met in both alternatives, or after them, has its own slot" begin
    gd, _ = _sl_new()
    x, y = _sl_v(), _sl_v()
    ci, nv = _sl_analyse(gd, _sl_or(_sl_use(x), _sl_c(:q, x)))
    @test _sl_offsets(ci, x) == [0] && nv == 1 && !_sl_shared(ci)
    x = _sl_v()
    ci, nv = _sl_analyse(gd, _sl_and(_sl_or(_sl_use(x), _sl_use(y)), _sl_c(:s, x)))
    @test _sl_offsets(ci, x, y) == [0, 1] && nv == 2
    @test _sl_shared(ci) && ci.shared_base == 1                     # y alone
end

@testset "sl03 two disjunctions of one node use disjoint slots, a nested one lies above its node's own" begin
    gd, _ = _sl_new()
    x, y, z, w = _sl_v(), _sl_v(), _sl_v(), _sl_v()
    ci, nv = _sl_analyse(
        gd, _sl_and(_sl_or(_sl_use(x), _sl_use(y)), _sl_or(_sl_use(z), _sl_use(w)))
    )
    @test _sl_offsets(ci, x, y, z, w) == [0, 0, 1, 1] && nv == 2
    inner = _sl_or(_sl_use(y), _sl_use(z))
    body = _sl_or(_sl_and(_sl_use(x), inner), _sl_use(w))
    ci, nv = _sl_analyse(gd, body)
    @test _sl_offsets(ci, x, y, z, w) == [0, 1, 1, 0] && nv == 2
    @test _sl_sets(ci, body) == ([0, 1], [0])                       # the set of A holds those of the nested alternatives
    @test _sl_sets(ci, inner) == ([1], [1])
    ci2, nv = _sl_analyse(gd, _sl_or(_sl_use(w), _sl_and(_sl_use(x), inner)))
    @test _sl_offsets(ci2, w, x, y, z) == [0, 0, 1, 1] && nv == 2    # the size is that of the larger alternative
    @test _sl_sets(ci, _sl_c(:q, x)) === nothing                    # no disjunction the analysis saw
end

@testset "sl04 a clause without a disjunction, and a void, share nothing" begin
    gd, _ = _sl_new()
    x, y, v = _sl_v(), _sl_v(), _sl_v()
    ci, nv = _sl_analyse(gd, _sl_and(_sl_use(x), _sl_use(y)))
    @test _sl_offsets(ci, x, y) == [0, 1] && nv == 2 && !_sl_shared(ci) &&
        ci.shared_base == 0
    body = _sl_or(_sl_c(:q, v), _sl_a(Symbol("true")))
    ci, nv = _sl_analyse(gd, body)
    @test nv == 0 && !_sl_shared(ci) && _sl_sets(ci, body) == (Int[], Int[])
end

@testset "sl05 balanceSlots: C_VAR for what the other alternative sets and nothing set before" begin
    gd, _ = _sl_new()
    ci, _ = _sl_analyse(gd, _sl_a(Symbol("true")))
    set(v...) = LK.slot_set(collect(Int, v), 0, length(v))
    entry = falses(6)
    entry[3] = true                                                 # slot 2 is initialised before the disjunction
    LK.balanceSlots!(entry, set(0, 4), set(0, 1, 2, 4, 5), ci)      # slots 1 and 5
    @test ci.codes == LK.code[LK.C_VAR, LK.VAROFFSET(1), LK.C_VAR, LK.VAROFFSET(5)]
    empty!(ci.codes)
    LK.balanceSlots!(entry, set(0, 1), set(0), ci)
    @test isempty(ci.codes)
    LK.setSlots!(entry, set(0, 5))
    @test entry == Bool[1, 0, 1, 0, 0, 1]
end

@testset "sl06 the decompiler gives the second alternative new variables, and keeps the others" begin
    gd, ld = _sl_new()
    user = LK.MODULE_user(gd)
    for ite in (false, true)
        a, x, y = _sl_v(), _sl_v(), _sl_v()
        left = _sl_and(_sl_c(:q, a, x), _sl_c(:r, x))
        ite && (left = _sl_c(Symbol("->"), _sl_c(:q, a, x), _sl_c(:r, x)))
        body = _sl_or(left, _sl_and(_sl_c(:q, a, y), _sl_c(:r, y)))
        proc = LK.lookupProcedure(_sl_a(:sl_d), 1, user)
        cl = LK.compileClause(gd, ld, _sl_c(:sl_d, a), body, proc, user)
        @test (cl.flags & LK.CL_SHARED_SLOTS) != 0 && cl.shared_base == 1 &&
            cl.prolog_vars == 2
        t = LK.PL_new_term_refs(ld, 2)
        LK.putSlotValue!(ld, t + 1, _sl_c(:sl_d, _sl_v()))
        LK.putSlotValue!(ld, t + 2, _sl_v())
        @test LK.decompile!(ld, cl, t, t + 1)
        h, b = lk_answers(ld, t, t + 1)
        l, r = LK.child(b, 2), LK.child(b, 3)
        va = LK.var_key(LK.child(h, 2))
        q1, r1, q2, r2 = LK.child(l, 2), LK.child(l, 3), LK.child(r, 2), LK.child(r, 3)
        @test LK.var_key(LK.child(q1, 2)) == va == LK.var_key(LK.child(q2, 2))
        vx, vy = LK.var_key(LK.child(q1, 3)), LK.var_key(LK.child(q2, 3))
        @test vx == LK.var_key(LK.child(r1, 2)) && vy == LK.var_key(LK.child(r2, 2))
        @test vx != vy && va != vx && va != vy                      # one slot, two variables
    end
end
