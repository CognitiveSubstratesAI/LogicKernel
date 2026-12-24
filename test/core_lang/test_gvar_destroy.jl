# ORIGINAL: the unit test of the pl-gvar.c ports of LEFT-ROWS7 (src/pl-gvar.jl): destroyGlobalVars, free_nb_linkval_name,
# free_nb_linkval_value, free_nb_linkval_symbol are not callable from Prolog, so the expected values are the C text's own
# (read at the pin 18168e62, src/pl-gvar.c:60-95): the table gone, grefs and the frozen bar 0; a value on the global stack
# no longer counted. nb_delete/1's visible behaviour is pinned by test_gvar_swipl.jl (swipl's answers).
# test/core_lang/test_gvar_destroy.jl — destroyGlobalVars!, free_nb_linkval_{name,value,symbol}!. NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_gdnew() = (gd=LK.PL_global_data{_GD}(); (gd, LK.PL_local_data{_GD}(gd)))
_gdrefs(ld, w) = Int(LK.ATOM_REF_COUNT(@atomic LK.atomValue(ld.atoms, w).references))

@testset "pl-gvar.c: free_nb_linkval_value! counts down a value on the global stack only" begin
    gd, ld = _gdnew()
    onglobal = LK.makeRefG(3)                                       # a word of the global stack
    atomw = LK._atom_word!(ld, LK.mk_sym(_GD, :gvd_atom))           # an atom word: C: PL_unregister_atom
    @test LK._gvar_on_global(onglobal) && !LK._gvar_on_global(atomw)
    ld.gvar_grefs = 2
    n = _gdrefs(ld, atomw)
    LK.PL_register_atom(ld.atoms, atomw)                            # the reference the variable holds (gvar_setval)
    @test _gdrefs(ld, atomw) == n + 1
    @test LK.free_nb_linkval_value!(ld, atomw) === nothing
    @test _gdrefs(ld, atomw) == n && ld.gvar_grefs == 2
    @test LK.free_nb_linkval_value!(ld, onglobal) === nothing       # else if ( isGlobalPtr(value) ) LD->gvar.grefs--
    @test ld.gvar_grefs == 1
end

@testset "pl-gvar.c: free_nb_linkval_symbol! frees the value then the name" begin
    gd, ld = _gdnew()
    name = LK._atom_word!(ld, LK.mk_sym(_GD, :gvd_name))
    ld.gvar_grefs = 1
    n = _gdrefs(ld, name)
    for _ in 1:3                                                    # one per release below (new_gvar!'s)
        LK.PL_register_atom(ld.atoms, name)
    end
    @test LK.free_nb_linkval_symbol!(ld, name, LK.makeRefG(5)) === nothing
    @test _gdrefs(ld, name) == n + 2
    @test ld.gvar_grefs == 0
    @test LK.free_nb_linkval_name!(ld, name) === nothing
    @test _gdrefs(ld, name) == n + 1
    @test LK.free_nb_linkval_symbol!(ld, name, LK._gvar_no_value(ld)) === nothing   # an atom value: no grefs
    @test _gdrefs(ld, name) == n && ld.gvar_grefs == 0
end

@testset "pl-gvar.c: destroyGlobalVars! empties the table, grefs and the frozen bar" begin
    gd, ld = _gdnew()
    n1 = LK._atom_word!(ld, LK.mk_sym(_GD, :gvd_a))
    n2 = LK._atom_word!(ld, LK.mk_sym(_GD, :gvd_b))
    c1, c2 = _gdrefs(ld, n1), _gdrefs(ld, n2)
    LK.new_gvar!(ld, n1, LK._gvar_no_value(ld))
    LK.new_gvar!(ld, n2, LK.makeRefG(7))
    @test _gdrefs(ld, n1) == c1 + 1 && _gdrefs(ld, n2) == c2 + 1
    ld.gvar_grefs = 1
    ld.frozen_bar = 4
    @test LK.lookup_gvar(ld, n1) != 0 && !isempty(ld.gvar_nb_vars)
    @test LK.destroyGlobalVars!(ld) === nothing
    @test isempty(ld.gvar_nb_vars)                                  # LD->gvar.nb_vars = NULL (empty stands for it)
    @test LK.lookup_gvar(ld, n1) == 0 && LK.lookup_gvar(ld, n2) == 0
    @test ld.gvar_grefs == 0
    @test ld.frozen_bar == 0
    @test _gdrefs(ld, n1) == c1 && _gdrefs(ld, n2) == c2           # free_nb_linkval_symbol per entry
    @test LK.destroyGlobalVars!(ld) === nothing                     # idempotent on an empty table
    @test ld.gvar_grefs == 0 && ld.frozen_bar == 0
    # a variable made again works as on a fresh engine
    LK.new_gvar!(ld, n1, LK._gvar_no_value(ld))
    @test LK.lookup_gvar(ld, n1) == LK._gvar_no_value(ld)
end

# nb_delete/1 releases a value on the global stack through free_nb_linkval_value! (pl-gvar.c nb_delete): nb_linkval of a compound
# counts it (grefs 1), nb_delete counts it down; a second nb_delete finds ATOM_no_value and counts nothing. NOT RUN when written.
@testset "pl-gvar.c: nb_delete/1 counts a global-stack value down through free_nb_linkval_value!" begin
    gd, ld = _gdnew()
    ctx = LK.foreign_context{_GD}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    t = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, t + 1, LK.mk_sym(_GD, :gvd_k))
    LK.putSlotValue!(
        ld, t + 2, LK.mk_expr(_GD, _GD[LK.mk_sym(_GD, :f), LK.mk_sym(_GD, :a)])
    )
    @test LK.pl_nb_linkval2_va(ld, t, 2, ctx) == LK.FTRUE
    @test ld.gvar_grefs == 1
    @test LK.pl_nb_delete1_va(ld, t, 1, ctx) == LK.FTRUE
    @test ld.gvar_grefs == 0
    @test LK.pl_nb_delete1_va(ld, t, 1, ctx) == LK.FTRUE            # the value is no_value now: nothing more to count down
    @test ld.gvar_grefs == 0
end

# ATOM_no_value is the reserved symbol (pl-ressymbol.c), never the text atom of that name: `b_setval(v, X)` on a new variable releases the
# old value, which for a counted atom would take a reference nobody has. NOT RUN when written.
@testset "pl-gvar.c: ATOM_no_value is the built-in reserved symbol, not the text atom no_value" begin
    gd, ld = _gdnew()
    ctx = LK.foreign_context{_GD}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    text = LK._atom_word!(ld, LK.mk_sym(_GD, :no_value))
    @test LK._gvar_no_value(ld) == LK.builtin_atom("no_value")
    @test LK._gvar_no_value(ld) != text
    @test LK.indexAtom(LK._gvar_no_value(ld)) < ld.atoms.builtin <= LK.indexAtom(text)
    c = _gdrefs(ld, text)
    t = LK.PL_new_term_refs(ld, 2)
    for (i, set) in enumerate((LK.pl_b_setval2_va, LK.pl_nb_setval2_va))
        LK.putSlotValue!(ld, t + 1, LK.mk_sym(_GD, Symbol("gvd_new", i)))
        LK.putSlotValue!(ld, t + 2, LK.mk_sym(_GD, :gvd_v))
        @test set(ld, t, 2, ctx) == LK.FTRUE
    end
    @test _gdrefs(ld, text) == c                                    # no reference of the text atom was taken or given back
end
