# ORIGINAL: TAIL5's rows for pl-rsort.c `nested_cmp` (swipl-devel 18168e629eab, the pin, src/pl-rsort.c:68-85): the comparison `qsort` is given in
# the build that has neither `qsort_r` nor `qsort_s`, `return (*sort_r_compar)(a, b, sort_r_ctx)`, and the `sort_r` of that build, which sets the
# two statics (`sort_r_ctx = arg; sort_r_compar = compar`) and calls `qsort(base, nel, width, nested_cmp)` under `L_SORTR`. The kernel's
# `sort_r!` (src/pl-rsort.jl) follows the GNU `qsort_r` build; `nested_cmp` is ported as `LK.nested_cmp(compar, ctx, a, b)` (GAP-W1: the two
# statics are its first two arguments) and `sort_r!` calls it. The expected values are hand-written (a file-local static of C that
# swipl 10.1.20 cannot be asked about from Prolog); the locked path is rebuilt here in test-local state (a record made inside each testset, no
# module-level mutable state) and the two orders are compared.
# test/core_lang/test_tail5b.jl — pure Julia, no term type:
#   * the locked path (`nested_cmp` over the two statics) and `sort_r!` give the same order on the same input, on an order given by the context
#     (a rank table), with ties (the order of ties is the same: both go through Julia's `sort!`), on empty, one-element, sorted and reversed input;
#   * the context is the argument: one comparison with two contexts gives the two orders; the sign convention (negative: `a` first);
#   * a comparison that calls `sort_r!` itself (the nested case a global context cannot serve without the lock): the closure path is right;
#   * `sort_r!` sorts in place and returns `nothing` (`void`).
# Mutation-tested by tools/mutants/TAIL5B.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# The C's two file statics (pl-rsort.c:68-69), as a record made by the caller, and the C's functions over them.
mutable struct _T5bStatics
    ctx::Any                                                        # static void *sort_r_ctx
    compar::Any                                                     # static int (*sort_r_compar)(a1, a2, aarg)
end
_t5b_nested_cmp(g::_T5bStatics, a, b) = LK.nested_cmp(g.compar, g.ctx, a, b)        # pl-rsort.c:71-74: (*sort_r_compar)(a, b, sort_r_ctx)
function _t5b_sort_r_locked!(g::_T5bStatics, base, compar, arg)      # pl-rsort.c:77-85 without PL_LOCK: statics, then qsort(nested_cmp)
    g.ctx = arg
    g.compar = compar
    sort!(base; lt=(a, b) -> _t5b_nested_cmp(g, a, b) < 0)
    return nothing
end

# both paths on a copy of `v`: `(by_locked, by_closure)`
function _t5b_both(v, compar, arg)
    g = _T5bStatics(nothing, nothing)
    v1 = copy(v)
    v2 = copy(v)
    _t5b_sort_r_locked!(g, v1, compar, arg)
    LK.sort_r!(v2, compar, arg)
    return v1, v2
end

@testset "nested_cmp (pl-rsort.c:71-74): the locked path and sort_r! order by the context the same way" begin
    # UNVERIFIED on the kernel: gate decides
    rank = Dict(:c => 1, :a => 2, :d => 3, :b => 4)                 # an order no alphabetical sort gives
    cmp_rank = (x, y, r) -> r[x] - r[y]
    v = [:a, :b, :c, :d]
    l, c = _t5b_both(v, cmp_rank, rank)
    @test l == [:c, :a, :d, :b]                                     # hand-written: ranks 1, 2, 3, 4
    @test c == l
    # the C's statics end holding the last sort's context (set before qsort, not cleared after): the record is what the call set
    g = _T5bStatics(nothing, nothing)
    _t5b_sort_r_locked!(g, copy(v), cmp_rank, rank)
    @test g.ctx === rank && g.compar === cmp_rank
    # integers: the context is the modulus; 6 and 3 (mod 3 = 0), 4 and 1 (1), 2 (2): ties keep their input order in both paths
    ints = [6, 4, 3, 1, 2]
    l, c = _t5b_both(ints, (x, y, m) -> (x % m) - (y % m), 3)
    @test c == l
    @test map(x -> x % 3, c) == [0, 0, 1, 1, 2]                      # the keys are in order
    @test c == [6, 3, 4, 1, 2]                                       # ties (6,3), (4,1) in input order: Julia's sort! is stable
    # empty, one element, sorted, reversed
    for (input, want) in
        ((Int[], Int[]), ([7], [7]), ([1, 2, 3], [1, 2, 3]), ([3, 2, 1], [1, 2, 3]))
        l, c = _t5b_both(input, (x, y, z) -> x - y, nothing)
        @test l == want && c == want
    end
end

@testset "nested_cmp (pl-rsort.c:71-74): the stored comparison gets (a, b, ctx), in that order, and its answer is passed on as it is" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK.nested_cmp((a, b, c) -> 100a + 10b + c, 7, 1, 2) == 127     # a = 1, b = 2, ctx = 7 (hand-written)
    @test LK.nested_cmp((a, b, c) -> 100a + 10b + c, 7, 2, 1) == 217
    @test LK.nested_cmp((a, b, c) -> c * (a - b), -1, 3, 5) == 2          # the sign comes through unchanged
    @test LK.nested_cmp((a, b, c) -> c * (a - b), 10, 5, 3) == 20
    @test LK.nested_cmp((a, b, c) -> c, :ctx, 1, 1) === :ctx             # the context is the third argument, whatever its type
end

@testset "sort_r (pl-rsort.c): the context is the argument; the sign of the result decides" begin
    # UNVERIFIED on the kernel: gate decides
    cmp = (x, y, dir) -> dir * (x - y)
    v = [3, 1, 2]
    up_l, up_c = _t5b_both(v, cmp, 1)
    dn_l, dn_c = _t5b_both(v, cmp, -1)
    @test up_c == [1, 2, 3] && up_l == up_c
    @test dn_c == [3, 2, 1] && dn_l == dn_c
    # only the SIGN of the result counts, not its size: -1000/+1000 order as -1/+1 do
    big = (x, y, _) -> x < y ? -1000 : (x > y ? 1000 : 0)
    w = [2, 3, 1]
    @test LK.sort_r!(w, big, nothing) === nothing
    @test w == [1, 2, 3]
    small = (x, y, _) -> x < y ? -1 : (x > y ? 1 : 0)
    w = [2, 3, 1]
    LK.sort_r!(w, small, nothing)
    @test w == [1, 2, 3]
    # a positive result for (x, y) puts x AFTER y: the reversed comparison gives the reversed order
    w = [2, 3, 1]
    LK.sort_r!(w, (x, y, _) -> small(y, x, nothing), nothing)
    @test w == [3, 2, 1]
    # ties of distinguishable elements (key, id): sorted by key, ties in input order, on both paths
    recs = [(2, 1), (1, 2), (2, 3), (1, 4), (2, 5)]
    l, c = _t5b_both(recs, (x, y, _) -> x[1] - y[1], nothing)
    @test c == [(1, 2), (1, 4), (2, 1), (2, 3), (2, 5)]
    @test l == c
    # in place: the argument vector is the sorted one, the same object
    z = [5, 4, 3]
    r = LK.sort_r!(z, (x, y, _) -> x - y, nothing)
    @test r === nothing && z == [3, 4, 5]
end

@testset "sort_r: a comparison that sorts again (the nested case) gives the right order on the closure path" begin
    # UNVERIFIED on the kernel: gate decides
    # outer: sort the vectors in `groups` by the minimum of each, where the minimum is found by an inner sort_r! with its own context
    inner_min = (g, dir) -> (t=copy(g); LK.sort_r!(t, (x, y, d) -> d * (x - y), dir); t[1])
    groups = [[9, 7, 8], [3, 6], [5, 4, 10]]
    outer = (x, y, dir) -> inner_min(x, 1) - inner_min(y, 1)
    v = copy(groups)
    LK.sort_r!(v, outer, nothing)
    @test v == [[3, 6], [5, 4, 10], [9, 7, 8]]                       # minima 3, 4, 7
    # the same with the inner context the other way (maximum first): the outer one is not disturbed by the inner call
    outer_max = (x, y, _) -> inner_min(y, -1) - inner_min(x, -1)
    v = copy(groups)
    LK.sort_r!(v, outer_max, nothing)
    @test v == [[5, 4, 10], [9, 7, 8], [3, 6]]                       # maxima 10, 9, 6, largest first
end
