# ORIGINAL: S13DIVPRIMS6 — what of pl-copyterm.c (18168e629eab) no Prolog goal shows in one run: a copy without a foreign frame, and
# the cells and flags of a fast heap term. The expected values are read from the C.
# allow-new-artifact: S13DIVPRIMS, white-box part of its commits
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-copyterm.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DPWT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _dpw_new()
    gd = LK.PL_global_data{_DPWT}()
    ld = LK.PL_local_data{_DPWT}(gd)
    ld.GD = gd
    return gd, ld
end

"The term `f(a, X, g(X))` in a new term reference."
function _dpw_term(ld)
    a, x, g, t = ntuple(_ -> LK.PL_new_term_ref(ld), 4)
    LK.PL_put_atom(ld, a, LK.mk_sym(_DPWT, :dpw_atom))
    @test LK.PL_cons_functor(ld, g, _dpw_functor(ld, :g, 1), x)
    @test LK.PL_cons_functor(ld, t, _dpw_functor(ld, :f, 3), a, x, g)
    return t
end
_dpw_functor(ld, name, arity) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_DPWT, name)), arity)

# pl-copyterm.c:826: `if ( !(fid = PL_open_foreign_frame()) ) return false;`; pl-wam.c opens none while atoms are collected
@testset "a copy fails when no foreign frame can be opened" begin
    _, ld = _dpw_new()
    t = _dpw_term(ld)
    copy = LK.PL_new_term_ref(ld)
    ld.atoms_gc_active = true
    @test !LK.duplicate_term(ld, t, copy)
    @test LK.term_to_fastheap(ld, t) === nothing
    args = LK.PL_new_term_refs(ld, 2)                       # `$fast_record`(T, P) fails with it
    ld.slots[args + 1] = ld.slots[t + 1]
    ctx = LK.control_t{_DPWT}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_fast_record2_va(ld, args, 2, ctx) == LK.FFALSE
    ld.atoms_gc_active = false
    @test LK.duplicate_term(ld, t, copy)
end

# pl-copyterm.c:977-1050: the cells from the copy to gTop, relative to its start; the atoms are flagged
@testset "the cells of a fast heap term are relative to its start" begin
    _, ld = _dpw_new()
    t = _dpw_term(ld)
    fht = LK.term_to_fastheap(ld, t)::LK.fastheap_term{_DPWT}
    # the variable `copy` refers to, f/3 and its arguments, g/1 and its argument
    @test (fht.term_len, fht.data_len, length(fht.data)) == (7, 7, 7)
    @test fht.flags == LK.FH_ATOMS && isempty(fht.values)
    @test LK.valPtr(fht.data[1]) == 1                       # the compound's cell: f/3 one cell on
    @test LK.valPtr(fht.data[5]) == 5                       # g/1 behind f/3's arguments
    @test all(w -> !LK.needs_relocation(w) || 0 <= LK.valPtr(w) < 7, fht.data)
    top = ld.gTop
    t2 = LK.PL_new_term_ref(ld)
    @test LK.put_fastheap(ld, fht, t2)
    @test ld.gTop == top + 7 && ld.slots[t2 + 1] == LK.makeRefG(top + 1)
    @test LK.is_variant_ptr_cells(ld, -(t + 1), -(t2 + 1))
end
