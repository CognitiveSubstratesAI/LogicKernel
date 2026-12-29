# ORIGINAL: S13S1104B — states of the tabling code that upstream's tests of V11.0.4 (test_s13_1104b_tabling.jl) reach by chance or only
# show under a memory checker. The expected values are read from the C of the commit each testset names. NOT RUN when written (edit-only
# lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — tables and their dependency graph: src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _B4T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A complete answer trie with an IDG node: `(trie, node)`."
function _b4_table(ld)
    tr = LK.trie_create(_B4T)
    tr.flags |= LK.TRIE_COMPLETE
    n = LK.idg_new(ld, tr)
    tr.IDG = n
    return tr, n
end

# dd910ca8a, idg_edge_gen: `(mdep=state->dependencies) && mdep->magic == IDG_MDEP_MAGIC` /* not dead */; free_mdep: the dependency and the
# queue are gone
@testset "S13S1104B: a walk skips a monotonic dependency that was freed after the walk saved it (pl-tabling.c idg_edge_gen, free_mdep)" begin
    gd = LK.PL_global_data{_B4T}()
    ld = LK.PL_local_data{_B4T}(gd)
    _, child = _b4_table(ld)
    t = LK.PL_new_term_refs(ld, 3)                              # the dependency, the argument, the scratch reference
    @test LK.PL_put_atom(ld, t, lk_sym(_B4T, :dep))
    m = LK.new_mdep(ld, t, child)
    state = LK.idg_edge_state{_B4T}()
    state.monotonic = true
    state.dependencies = m
    step() = LK.idg_edge_dep_step(ld, state, t + 1, 0, 0, LK.IDG_MONO_AFFECTS, t + 2)
    @test step() == 1
    @test LK.PL_is_atom(ld, t + 1)
    LK.free_mdep(ld, m)
    @test m.magic == LK.IDG_MDEP_DEAD
    @test m.dependency === nothing && isempty(m.queue)
    @test step() == 0
    @test LK.PL_exception(ld, 0) == 0
end
