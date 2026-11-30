# ORIGINAL: LK-only white-box rows for two units of the MONOTONIC TABLING block of src/pl-tabling.jl: `mono_scc_is_complete`
# and `'$mono_reeval_prepare'/2` (pl-tabling.c at 18168e62; each row names its C function). The state is built by hand
# (`idg_new`, `idg_set_add`) on tries made with `trie_create`: no program is consulted and no query is run.
#   * Each row is the first target of one mutant of tools/mutants/TB7.py, so that a wrong answer FAILS here at once. Neither
#     row reaches an unbounded loop: each testset says why.
#   * The expected values are read off the code, not taken from swipl.
#   * UNVERIFIED (nothing was compiled or run when these rows were written): every expected value; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — white-box rows on the IDG node fields; the one term built is the trie's blob
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T7 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh database and its local data."
_t7_wb() = (gd=LK.PL_global_data{_T7}(); (gd, LK.PL_local_data{_T7}(gd)))

"A fresh complete answer trie with its IDG node (`idg_new`, the node attached as `idg_init_variant` does)."
function _t7_node(ld)
    tr = LK.trie_create(_T7)
    tr.flags |= LK.TRIE_COMPLETE
    n = LK.idg_new(ld, tr)::LK.idg_node{_T7}
    tr.IDG = n
    return tr, n
end

# NO LOOP: the one dependency set holds one entry and the agenda starts empty; a node is pushed only if it is not yet in
# `visited`, so the walk of `mono_scc_is_complete_loop` ends whether the entry is reported or skipped.
@testset "wb01: an invalid dependency that is not monotonic is the answer of mono_scc_is_complete (pl-tabling.c:10701-10797)" begin
    gd, ld = _t7_wb()
    p = _t7_node(ld)[2]
    c = _t7_node(ld)[2]
    @test LK.idg_set_add(ld, p.dependent, c, nothing, nothing) == 1
    p.falsecount = 1
    c.falsecount = 1
    @test !c.monotonic && c.mono === nothing                    # no queued answers: the walk goes on to `falsecount`

    @test LK.mono_scc_is_complete(ld, p) === c                  # UNVERIFIED
    @test p.falsecount == 1 && c.falsecount == 1                # UNVERIFIED: an incomplete SCC keeps its counts
end

# NO LOOP: `pl_mono_reeval_prepare2_va` has none; `map_trie_node` runs only for a trie with TRIE_ISMAP, which `trie_create`
# does not set, and `tt_mono_status` only inside a transaction.
@testset "wb02: '\$mono_reeval_prepare'/2 prepares an invalid lazy monotonic table (pl-tabling.c:10556-10589)" begin
    gd, ld = _t7_wb()
    atrie, idg = _t7_node(ld)
    idg.falsecount = 1
    idg.monotonic = true
    idg.lazy = true
    @test (atrie.flags & LK.TRIE_ISMAP) == 0 && ld.transaction.generation == 0

    ctx = LK.foreign_context{_T7}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)                              # `a`: ATrie; `a + 1`: Size, unbound
    @test LK.unify_trie(gd, ld, a, atrie)
    @test LK.pl_mono_reeval_prepare2_va(ld, a, 2, ctx) == LK.FTRUE     # UNVERIFIED
    @test LK.PL_get_integer(ld, a + 1) == atrie.value_count            # UNVERIFIED: no answers, so 0
    @test idg.mono_reevaluating                                        # UNVERIFIED
    LK.PL_close_foreign_frame(ld, fid)
end
