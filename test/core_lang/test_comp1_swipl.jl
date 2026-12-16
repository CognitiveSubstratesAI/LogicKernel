# ORIGINAL: LK-ONLY — COMP1 of pl-comp.c: freeVarDefs and make_atom_reachable. The expected values are written by hand from the C source (pin 18168e62)
# allow-new-artifact: COMP1, the test of the two pl-comp.c names the real-gap list named (evidence/COMP1/handoff.md)
# test/core_lang/test_comp1_swipl.jl — what COMP1 added, checked on the code (pin 18168e62):
#   * `freeVarDefs` (pl-comp.c:631-647): the table of variable records is emptied, the size and `filledVars` zeroed, so
#     a later analysis builds fresh records; an empty table stays empty (the `if ( ld->comp.vardefs )` of c:632);
#   * `make_atom_reachable` with `mkatom_reach_t` (pl-comp.c:2310-2325): a built-in atom is skipped and answers true
#     (`!isBuiltInAtom(a)` false, c:2320); any other atom is stored at `here`, which advances by one cell, while
#     `here < max` (c:2322-2324); at `here == max` the answer is false and nothing is stored (c:2326).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))

# a database and an engine with an open foreign frame
function _db()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

@testset "COMP1 c01: freeVarDefs" begin
    gd, ld = _db()
    user = LK.MODULE_user(gd)
    x, y = _v(), _v()
    head = _c(:comp1_p, x, y)
    body = _c(:comp1_q, x, y)
    proc = LK.lookupProcedure(_sym(:comp1_p), 2, user)
    ci = LK.compileInfo{_P}(gd, 2, user, proc)
    @test isempty(ci.vardefs)                                 # a new compilation has no records
    @test LK.freeVarDefs(ci) === nothing                      # nothing to free: the `if` of c:632 is not taken
    @test isempty(ci.vardefs)
    LK.analyse_variables!(gd, ci, head, body)
    kx, ky = LK.var_key(x), LK.var_key(y)
    @test length(ci.vardefs) == 2                             # x and y occur twice each: no voids, one record each
    @test haskey(ci.vardefs, kx) && haskey(ci.vardefs, ky)
    @test ci.vardefs[kx].times == 2 && ci.vardefs[ky].times == 2
    old = ci.vardefs[kx]
    @test LK.freeVarDefs(ci) === nothing
    @test isempty(ci.vardefs)                                 # vardefs = NULL, nvardefs = 0 (c:636-637)
    @test LK.freeVarDefs(ci) === nothing                      # freeing twice is fine
    @test isempty(ci.vardefs)
    # a second analysis builds fresh records: counted from 1 again, not on top of the freed ones
    LK.analyse_variables!(gd, ci, head, body)
    @test length(ci.vardefs) == 2
    @test ci.vardefs[kx] !== old
    @test ci.vardefs[kx].times == 2 && ci.vardefs[ky].times == 2
end

@testset "COMP1 c02: make_atom_reachable" begin
    gd, ld = _db()
    nb = ld.atoms.builtin
    bi = LK.builtin_atom("dict")                              # a built-in atom: its index is below `builtin`
    a1 = LK.lookupAtom(ld.atoms, Vector{UInt8}("comp1_atom_a"))
    a2 = LK.lookupAtom(ld.atoms, Vector{UInt8}("comp1_atom_b"))
    @test LK.indexAtom(bi) < nb                               # guards of the guard: the three atoms are of the two kinds
    @test LK.indexAtom(a1) >= nb && LK.indexAtom(a2) >= nb && a1 != a2
    p = ld.lTop
    @test ld.lMax - p > 8
    sentinel = UInt64(0x00000000000d1ce5)
    for i in 1:6
        ld.slots[p + i] = sentinel
    end
    ctx = LK.mkatom_reach_t(p, p + 3)
    # a built-in atom is not stored, here stays, the answer is true (c:2320, c:2328)
    @test LK.make_atom_reachable(ld, bi, ctx) === true
    @test ctx.here == p && ctx.max == p + 3
    @test ld.slots[p + 1] == sentinel
    # another atom is stored at `here` (`*r->here++`, c:2323) and `here` advances by one cell
    @test LK.make_atom_reachable(ld, a1, ctx) === true
    @test ctx.here == p + 1
    @test ld.slots[p + 1] == a1 && ld.slots[p + 2] == sentinel
    @test LK.make_atom_reachable(ld, bi, ctx) === true        # a built-in atom between two others leaves no gap
    @test ctx.here == p + 1
    @test LK.make_atom_reachable(ld, a2, ctx) === true
    @test ctx.here == p + 2 && ld.slots[p + 2] == a2
    @test ld.slots[p + 1] == a1                               # the first cell is as it was left
    @test LK.make_atom_reachable(ld, a1, ctx) === true        # the same atom again is pushed again: no duplicate test
    @test ctx.here == p + 3 && ld.slots[p + 3] == a1
    # `here == max`: the stack has no room, the answer is false, nothing is stored (c:2326)
    @test LK.make_atom_reachable(ld, a2, ctx) === false
    @test ctx.here == p + 3 && ld.slots[p + 4] == sentinel
    @test LK.make_atom_reachable(ld, bi, ctx) === true        # a built-in atom needs no room
    @test ctx.here == p + 3
    # no room at all
    ctx0 = LK.mkatom_reach_t(p + 4, p + 4)
    @test LK.make_atom_reachable(ld, a1, ctx0) === false
    @test ctx0.here == p + 4 && ld.slots[p + 5] == sentinel
    # the edge of the built-in range: index `builtin` is the first atom to store, `builtin - 1` the last built-in one
    first_user = UInt64(nb) << LK.LMASK_BITS
    last_builtin = UInt64(nb - 1) << LK.LMASK_BITS
    @test LK.indexAtom(first_user) == nb && LK.indexAtom(last_builtin) == nb - 1
    ctx1 = LK.mkatom_reach_t(p + 4, p + 6)
    @test LK.make_atom_reachable(ld, last_builtin, ctx1) === true
    @test ctx1.here == p + 4 && ld.slots[p + 5] == sentinel
    @test LK.make_atom_reachable(ld, first_user, ctx1) === true
    @test ctx1.here == p + 5 && ld.slots[p + 5] == first_user
end
