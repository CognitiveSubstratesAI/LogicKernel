# ORIGINAL: S13LVTR's gate: a new term reference (pl-fli.c PL_new_term_refs, new_term_ref; pl-fli.h PL_put_variable) is an unbound
# slot, no global cell, and pl-prims.c's term_variables_to_termv takes such a slot as its root. No swipl-devel counterpart as a file.
# White box: slots and global cells are nothing swipl can be asked for.
# UNVERIFIED on the kernel: gate decides.
# TERM TYPES PER CHUNK: REFERENCE - words and stacks; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine with a foreign frame open."
function _lt_engine()
    ld = LK.PL_local_data{_LT}(LK.PL_global_data{_LT}())
    LK.PL_open_foreign_frame(ld)
    return ld
end

@testset "new term references are unbound slots, no global cell" begin
    ld = _lt_engine()
    top = ld.gTop
    t = LK.PL_new_term_refs(ld, 3)
    @test all(iszero, ld.slots[(t + 1):(t + 3)]) && ld.gTop == top
    LK.PL_put_atom(ld, t, lk_sym(_LT, :old))
    LK.PL_reset_term_refs(ld, t)
    u = LK.PL_new_term_ref(ld)                      # the slot that held the atom
    @test u == t && ld.slots[u + 1] == 0 && ld.gTop == top
    LK.PL_put_atom(ld, u, lk_sym(_LT, :old))
    LK.PL_reset_term_refs(ld, u)
    v = LK.PL_new_term_refs(ld, 1)
    @test v == u && ld.slots[v + 1] == 0 && ld.gTop == top
    LK.PL_put_atom(ld, v, lk_sym(_LT, :old))
    @test LK.PL_put_variable(ld, v)
    @test ld.slots[v + 1] == 0 && ld.gTop == top && LK.PL_is_variable(ld, v)
end

@testset "binding a term reference is trailed and undone" begin
    ld = _lt_engine()
    t = LK.PL_new_term_refs(ld, 2)
    fid = LK.PL_open_foreign_frame(ld)
    n, top = length(ld.trail), ld.gTop
    @test LK.PL_unify_atom(ld, t, lk_sym(_LT, :a))
    @test length(ld.trail) == n + 1 && ld.gTop == top
    LK.PL_rewind_foreign_frame(ld, fid)
    @test ld.slots[t + 1] == 0 && length(ld.trail) == n
    @test LK.PL_unify(ld, t, t + 1)                 # two local variables: one new cell, both trailed
    @test ld.gTop == top + 1 && length(ld.trail) == n + 2
    @test ld.slots[t + 1] == ld.slots[t + 2] == LK.makeRefG(top + 1)
    LK.PL_discard_foreign_frame(ld, fid)
    @test ld.slots[t + 1] == 0 && ld.slots[t + 2] == 0
end

@testset "the engine's permanent references keep their global cells" begin
    ld = _lt_engine()
    at(t) = LK.unRef(ld.slots[t + 1])
    @test at(ld.exception_bin) == ld.exception_cells
    @test at(ld.exception_printed) == ld.exception_cells + 1
    @test at(ld.exception_pending) == ld.exception_cells + 3
    @test at(ld.attvar_tail) == at(ld.attvar_head) + 1
    @test LK.isRef(ld.slots[ld.tabling.idg_current + 1])
    @test [at(ld.tmp_h + i) for i in 0:(LK.TMP_PTR_SIZE - 1)] ==
        collect(ld.tmp_cells:(ld.tmp_cells + LK.TMP_PTR_SIZE - 1))
end

@testset "term_variables_to_termv: an unbound slot is the one variable, no global cell" begin
    ld = _lt_engine()
    t = LK.PL_new_term_ref(ld)
    top = ld.gTop
    n, v0 = LK.term_variables_to_termv_cells(ld, t, typemax(Int), 0)
    @test n == 1 && ld.slots[v0 + 1] == LK.makeRefLok(t + 1)
    @test LK.term_variables_to_termv_cells(ld, v0, typemax(Int), 0)[1] == 1     # through the reference too
    @test LK.term_variables_to_termv_cells(ld, t, typemax(Int), LK.TV_ATTVAR)[1] == 0
    size = ld.fliframes[ld.fli_context].size
    @test LK.term_variables_to_termv_cells(ld, t, 0, 0)[1] == 1                 # more than maxcount
    n, v1 = LK.term_variables_to_termv_first_cells(ld, t, typemax(Int), LK.TV_SHARED)
    @test n == 0 && ld.fliframes[ld.fli_context].size == size
    n, v1 = LK.term_variables_to_termv_first_cells(ld, t, typemax(Int), LK.TV_SINGLETON)
    @test n == 1 && ld.slots[v1 + 1] == LK.makeRefLok(t + 1)
    @test ld.gTop == top && ld.slots[t + 1] == 0 && isempty(ld.cycle_vstack)
end

@testset "term_variables: the list holds the slot's variable" begin
    ld = _lt_engine()
    t = LK.PL_new_term_refs(ld, 3)
    top = ld.gTop
    @test LK.term_variables(ld, t, t + 1, 0, 0)
    # pl-fli.c PL_copy_term_ref globalises the unbound `vars` (globalizeTermRef: one cell), PL_unify_list makes the list cell (three);
    # the head is bound to the slot's variable without a cell.
    @test ld.gTop == top + 4
    @test LK.PL_get_arg(ld, 1, t + 1, t + 2)
    @test LK.PL_is_variable(ld, t) && LK.PL_same_term(ld, t, t + 2)
end

@testset "subsumes: one unbound slot against itself" begin
    ld = _lt_engine()
    t = LK.PL_new_term_ref(ld)
    @test LK.subsumes_cells(ld, t, t)
    @test ld.slots[t + 1] == 0
end
