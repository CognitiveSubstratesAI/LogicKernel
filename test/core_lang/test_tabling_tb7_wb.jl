# ORIGINAL: LK-only white-box rows for two units of the MONOTONIC TABLING block of src/pl-tabling.jl: `mono_scc_is_complete`
# and `'$mono_reeval_prepare'/2` (pl-tabling.c at 18168e62; each row names its C function). The state is built by hand
# (`idg_new`, `idg_set_add`, a hand-built `idg_mdep` chain with one queued answer node) on tries made with `trie_create`: no program
# is consulted and no query is run.
#   * Each row is the first target of one mutant of tools/mutants/TB7.py (wb01: TB7-scc-complete-mono; wb02: TB7-reeval-prepare-lazy;
#     wb03/wb04: TB7-scc-complete-queue, D-0950 (2c)), so that a wrong answer FAILS here at once. No row reaches an unbounded loop:
#     each testset says why. Under TB7-scc-complete-queue boot/tabling.pl's reeval loop is unbounded (memory TIMEOUT, never a kill).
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

const _T7N = LK.idg_node{_T7}
const _T7M = LK.idg_mdep{_T7, _T7N}

"""
A child `c` of a parent `p` (`p.dependent = {c}`, `p.falsecount` 1, `c.falsecount` 0) whose monotonic dependency chain on `p` is ONE
`idg_mdep` with the queue `[nid]`, `nid` a node of c's answer trie; `live` sets that node's `value` (a live answer, else a deleted one:
`value` 0). `queue=false` leaves the queue empty. Returns `(gd, ld, p, c, mdep, atrie_of_c)`. Built as the chain of
`new_mdep`/`idg_add_child_dep` has it: `c.mono.deps[p] === mdep`, `mdep.next === c` (the chain ends in the child node), magic
`IDG_MDEP_MAGIC`; `c.falsecount` is 0 so that the only way `mono_scc_is_complete_loop` can return is the queue test (pl-tabling.c:10724-10728).
"""
function _t7_queued(; queue::Bool=true, live::Bool=true)
    gd, ld = _t7_wb()
    p = _t7_node(ld)[2]
    atrie, c = _t7_node(ld)
    @test gd.tries[c.atrie] === atrie                           # `mono_scc_is_complete_loop` reads `gd.tries[dep.atrie]`
    @test LK.idg_set_add(ld, p.dependent, c, nothing, nothing) == 1
    nid = LK.insert_child(atrie, 1, LK.consTagged(1, LK.TAG_ATOM | LK.STG_STATIC))
    @test nid > 1                                               # `mono_answer_live` reads `atrie.nodes[a].value` for `a > 0`
    atrie.nodes[nid].value = live ? LK.word(1) : LK.word(0)
    q = queue ? Int[nid] : Int[]
    m = _T7M(LK.IDG_MDEP_MAGIC, false, UInt32(0), nothing, c, q, 0, nothing)
    deps = LK.name_table{_T7N, _T7M}()
    deps[p] = m
    c.mono = LK.idg_mono{_T7, _T7N}(deps, 0, nothing)
    @atomic p.falsecount = 1
    @atomic c.falsecount = 0
    @test LK.idg_mdeps(c, p) === m
    return gd, ld, p, c, m, atrie
end

# NO LOOP: the one dependency set holds one entry and the agenda starts empty; a node is pushed only if it is not yet in
# `visited`, so the walk of `mono_scc_is_complete_loop` ends whether the entry is reported or skipped.
@testset "wb01: an invalid dependency that is not monotonic is the answer of mono_scc_is_complete (pl-tabling.c:10701-10797)" begin
    gd, ld = _t7_wb()
    p = _t7_node(ld)[2]
    c = _t7_node(ld)[2]
    @test LK.idg_set_add(ld, p.dependent, c, nothing, nothing) == 1
    @atomic p.falsecount = 1
    @atomic c.falsecount = 1
    @test !c.monotonic && c.mono === nothing                    # no queued answers: the walk goes on to `falsecount`

    @test LK.mono_scc_is_complete(ld, p) === c                  # UNVERIFIED
    @test (@atomic p.falsecount) == 1 && (@atomic c.falsecount) == 1                # UNVERIFIED: an incomplete SCC keeps its counts
end

# NO LOOP: `pl_mono_reeval_prepare2_va` has none; `map_trie_node` runs only for a trie with TRIE_ISMAP, which `trie_create`
# does not set, and `tt_mono_status` only inside a transaction.
@testset "wb02: '\$mono_reeval_prepare'/2 prepares an invalid lazy monotonic table (pl-tabling.c:10556-10589)" begin
    gd, ld = _t7_wb()
    atrie, idg = _t7_node(ld)
    @atomic idg.falsecount = 1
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

# wb03 kills TB7-scc-complete-queue (`mdep_is_empty` negation dropped at pl-tabling.jl `mono_scc_is_complete_loop`). NO LOOP: the one
# dependency `c` has `falsecount` 0 and no dependents, so after the queue test the walk ends (nothing is pushed on the agenda); no
# Prolog runs, so the unbounded reeval loop of boot/tabling.pl that the mutant causes in the table files is never entered.
# EXPECTED values are read off pl-tabling.c at the pin, not run: `if ( (mdep=idg_mdeps(dep, state->idg)) && !mdep_is_empty(mdep) )
# { ... return state->idg; }` (pl-tabling.c:10724-10728): a child with a LIVE queued answer makes the walked node `state->idg`
# (here `p`, the start node), NOT `dep`, the answer of mono_scc_is_complete; the counts are kept (`invalid` is not NULL, :10773).
@testset "wb03: a dependency with a live queued answer makes mono_scc_is_complete return the walked node, the table is not complete (pl-tabling.c:10724-10728)" begin
    gd, ld, p, c, m, atrie = _t7_queued()
    @test length(m.queue) == 1 && atrie.nodes[m.queue[1]].value != 0    # the queued answer is live (`mdep_is_empty` is false)
    @test !LK.mdep_is_empty(gd, atrie, m)                               # UNVERIFIED (read off pl-tabling.c:10682-10708)
    @test (@atomic c.falsecount) == 0 && !c.monotonic && c.mono !== nothing

    @test LK.mono_scc_is_complete(ld, p) === p                          # UNVERIFIED: the walked node, not the dependency `c`
    @test LK.mono_scc_is_complete(ld, p) !== c
    @test (@atomic p.falsecount) == 1                                             # UNVERIFIED: an incomplete SCC keeps its counts
    @test LK.has_queued_answers(ld, p)                                  # UNVERIFIED: the same chain, read by `has_queued_answers` (:10808)
end

# wb04: the VACUITY side of wb03 (D-0950 (2c), CLAUDE.md "a guard can both pass and fail"): the same structure with NO live queued answer
# is complete, so wb03's `=== p` is not a constant. NO LOOP as wb03. Under the mutant these two variants answer `p` and fail too.
@testset "wb04: with an empty queue, or only a deleted answer queued, mono_scc_is_complete finds nothing and clears the counts (pl-tabling.c:10682-10708, 10773-10780)" begin
    variants = (
        ("empty queue", (queue=false, live=true)),
        ("deleted answer only", (queue=true, live=false))
    )
    for (nm, kw) in variants
        @testset "$nm" begin
            gd, ld, p, c, m, atrie = _t7_queued(; kw...)
            @test LK.mdep_is_empty(gd, atrie, m)                        # UNVERIFIED: no live answer in the queue
            @test LK.mono_scc_is_complete(ld, p) === nothing            # UNVERIFIED: complete
            @test (@atomic p.falsecount) == 0 && (@atomic c.falsecount) == 0               # UNVERIFIED: only `p` is in `visited`
            @test !LK.has_queued_answers(ld, p)                         # UNVERIFIED
        end
    end
end
