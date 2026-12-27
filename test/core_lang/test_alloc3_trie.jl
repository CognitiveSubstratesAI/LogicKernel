# ORIGINAL: LK-ONLY — ALLOC3's Class A functions of pl-trie.c: block_index, release_trie_value, destroy_ukey_state, clear_trie_gen_state and gen_state_leaf. Expected values are written from swipl-devel 18168e62's pl-trie.c (each testset names its lines); none of them is a Prolog-visible answer, so every row is hand-written: the functions are the internals of a block's index, of the release of an answer trie, of the unification state and of the cleanup of a trie_gen enumeration.
# allow-new-artifact: ALLOC3, the test of the Class A functions of pl-trie.c (src/pl-trie.jl), after test/core_lang/test_trie_swipl.jl
# test/core_lang/test_alloc3_trie.jl — what ALLOC3 added, checked on the code (pin 18168e62):
#   * `block_index` (pl-trie.c:544-548): the index of a block is the vector `block_find` and `index_entry` search and fill;
#   * `release_trie_value` (pl-trie.c:2451-2461) and its caller `release_value`: a symbol-less answer trie is destroyed, one with a symbol stays;
#   * `destroy_ukey_state` (pl-trie.c:3046-3050): the variables and the argument stack of the state are discarded;
#   * `clear_trie_gen_state` (pl-trie.c:3536-3542): releases the state of an enumeration and its reference on the trie, returns true;
#   * `gen_state_leaf` (pl-trie.c:4099-4104): the child of the top choice.
# NOT HERE, with the reason: `move_buffer` (pl-trie.c:4139-4153) has no twin, the buffers are Vectors with no static part; the TRIE_LOCAL branch of
# `release_trie_value` (a thread-local symbol; no atom GC, no thread symbols here). The wiring of `destroy_ukey_state` into `unify_trie_path!` and
# `unify_trie_term` is not observable: the state is dropped afterwards.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# ---- helpers (term-building ones take `::Type{T}`) ----

"An opaque atom key, as `trie_node` keys are."
_a3_key(k::Integer)::UInt64 = LK.consTagged(k, LK.TAG_ATOM | LK.STG_STATIC)

"A trie of `T` with `n` children under the root, keys 1..n; `(trie, ids)`."
function _a3_fan(::Type{T}, n::Int) where {T}
    tr = LK.trie_create(T)
    ids = Int[LK.insert_child(tr, 1, _a3_key(k)) for k in 1:n]
    return tr, ids
end

# ---- block_index ----

function _a3_block_index_rows(::Type{T}) where {T}
    tr, ids = _a3_fan(T, 20)
    b = tr.blocks[LK.children_block_id(tr.nodes[1].children)]
    idx = LK.block_index(b)
    @test idx === b.index                                       # the vector the block keeps
    @test b.index_bits != 0 && length(idx) == 1 << b.index_bits
    @test sort(filter(!iszero, idx)) == UInt32.(1:b.count)      # every entry once, as its 1-based position
    for k in 1:20
        pos = LK.block_find(b, _a3_key(k))
        @test pos != 0 && b.entries[pos].key == _a3_key(k) && b.entries[pos].child == ids[k]
        @test pos in idx
    end
    @test LK.block_find(b, _a3_key(21)) == 0
    # a block of at most TRIE_LINEAR_MAX entries has no index: the accessor is the empty vector
    tr2, _ = _a3_fan(T, 3)
    b2 = tr2.blocks[LK.children_block_id(tr2.nodes[1].children)]
    @test b2.index_bits == 0 && isempty(LK.block_index(b2))
    return nothing
end

@testset "block_index: the index vector of a block (pl-trie.c:544-548)" begin
    _a3_block_index_rows(_A3)
end

# ---- release_trie_value ----

function _a3_release_rows(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    # no symbol: the trie is destroyed (pl-trie.c:2459, trie_destroy)
    tr, _ = _a3_fan(T, 3)
    @test tr.symbol == 0 && tr.magic == LK.TRIE_MAGIC && tr.node_count == 4
    LK.release_trie_value(gd, tr)
    @test tr.magic == LK.TRIE_CMAGIC && tr.node_count == 1
    # a symbol: the symbol owns the trie, nothing is destroyed (pl-trie.c:2457, PL_unregister_atom)
    trs, _ = _a3_fan(T, 3)
    trs.symbol = UInt64(77)
    LK.release_trie_value(gd, trs)
    @test trs.magic == LK.TRIE_MAGIC && trs.node_count == 4 && trs.symbol == UInt64(77)
    return nothing
end

@testset "release_trie_value: destroys a trie with no symbol, keeps one with a symbol (pl-trie.c:2451-2461)" begin
    _a3_release_rows(_A3)
end

function _a3_release_value_rows(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    tv, _ = _a3_fan(T, 2)
    ts, _ = _a3_fan(T, 2)
    ts.symbol = UInt64(5)
    host = LK.trie_create(T)
    reg = LK.trie_table{LK.trie{T}}()                   # the registry is the database's trie table, not a vector
    push!(reg, tv)
    push!(reg, ts)
    host.registry = reg
    # release_value's TriePtr branch (pl-trie.c:2662): the node value names a registry slot
    LK.release_value(gd, host, (UInt64(1) << 3) | LK.TRIE_PTR_TAG)
    @test tv.magic == LK.TRIE_CMAGIC && tv.node_count == 1
    LK.release_value(gd, host, (UInt64(2) << 3) | LK.TRIE_PTR_TAG)
    @test ts.magic == LK.TRIE_MAGIC && ts.node_count == 3
    return nothing
end

@testset "release_value: a trie pointer value goes to release_trie_value (pl-trie.c:2662)" begin
    _a3_release_value_rows(_A3)
end

# ---- destroy_ukey_state ----

function _a3_destroy_ukey_rows(::Type{T}) where {T}
    tr, _ = _a3_fan(T, 1)
    st = LK.ukey_state(tr, 5)
    LK.find_var!(st, 3)
    push!(st.astack, (3, true))
    @test length(st.vars) == 3 && length(st.attrs) == 3 && length(st.astack) == 1
    LK.destroy_ukey_state(st)
    @test isempty(st.vars) && isempty(st.attrs) && isempty(st.astack)
    @test st.tr === tr && st.ptr == 5 && !st.write              # the rest of the state is not touched
    LK.destroy_ukey_state(st)                                   # idempotent
    @test isempty(st.vars) && isempty(st.astack)
    return nothing
end

@testset "destroy_ukey_state: the variables and the argument stack are discarded (pl-trie.c:3046-3050)" begin
    _a3_destroy_ukey_rows(_A3)
end

# ---- clear_trie_gen_state ----

function _a3_clear_gen_rows(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    pool = ld.trie_gens
    tr, _ = _a3_fan(T, 2)
    @atomic tr.references = 2                                           # the state's and another's
    k = LK.alloc_foreign_state!(pool)
    st = pool.states[k]
    st.tr = tr
    st.nch = 1
    st.nbr = 1
    @test pool.live == 1
    rc = LK.clear_trie_gen_state(gd, pool, k)
    @test rc == LK.FTRUE                                        # `return true`
    @test st.tr === nothing && st.nch == 0 && st.nbr == 0 && pool.live == 0
    @test (@atomic tr.references) == 1 && tr.node_count == 3              # release_trie: one reference dropped, the trie kept
    # the last reference of a trie destroyed meanwhile: release_trie empties it
    tr2, _ = _a3_fan(T, 2)
    @atomic tr2.references = 1
    LK.trie_destroy(gd, tr2)
    @test tr2.node_count == 3                                   # in use: the nodes stay
    k2 = LK.alloc_foreign_state!(pool)
    pool.states[k2].tr = tr2
    @test LK.clear_trie_gen_state(gd, pool, k2) == LK.FTRUE
    @test (@atomic tr2.references) == 0 && tr2.node_count == 1 && pool.live == 0
    # a second call finds the state released: true again, nothing dropped twice
    @test LK.clear_trie_gen_state(gd, pool, k2) == LK.FTRUE
    @test (@atomic tr2.references) == 0 && pool.live == 0
    return nothing
end

@testset "clear_trie_gen_state: releases the state and its trie, returns true (pl-trie.c:3536-3542)" begin
    _a3_clear_gen_rows(_A3)
end

# ---- gen_state_leaf ----

function _a3_gen_leaf_rows(::Type{T}) where {T}
    st = LK.trie_gen_state{T}()
    for (i, nid) in enumerate((7, 9, 11))
        push!(st.choices, LK.trie_choice(_a3_key(i), nid, LK.CH_ONE, 0))
    end
    st.nch = 3
    @test LK.gen_state_leaf(st) == 11
    st.nch = 2                                                  # the top choice is choices[nch], not the last one made
    @test LK.gen_state_leaf(st) == 9
    st.nch = 1
    @test LK.gen_state_leaf(st) == 7
    return nothing
end

@testset "gen_state_leaf: the child of the top choice (pl-trie.c:4099-4104)" begin
    _a3_gen_leaf_rows(_A3)
end
