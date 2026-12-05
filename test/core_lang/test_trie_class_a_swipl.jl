# ORIGINAL: PORT-Q3's white-box rows for the class-A functions of pl-trie.c that got their own name: block_index, release_trie_value (through release_value), gen_state_leaf, clear_trie_gen_state, destroy_ukey_state (src/pl-trie.jl, pin 18168e62)
# allow-new-artifact: PORT-Q3, the test file of the class-A ports of pl-trie.c, after test/core_lang/test_trie_swipl.jl (the helpers are that file's, copied short)
# test/core_lang/test_trie_class_a_swipl.jl — white-box rows, each naming the function it checks. These functions are internal to pl-trie.c: no
# predicate of swipl 10.1.20 shows them on its own, so no row is compared with a swipl run here; the observable behaviour they sit under
# (trie_gen/2,3 with its cut, the unification of a path with a term, the destroy of an answer trie) is test_trie_gen_swipl.jl's and
# test_trie_swipl.jl's, which must stay green with them. Every expected value is derived from the upstream code (each row says which).
# TERM TYPES: ALL (no `_RDB`): the rows are built on the term layer, every type in CI and at milestones.
# Kill rows are @test INSIDE a @testset (a failing top-level @test gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt})

"An opaque child key for the number `k`: an atom-tagged word (never a variable, attributed-variable or reserved key), as test_trie_swipl.jl's `_tk`."
_tk(k::Integer)::UInt64 = LK.consTagged(k, LK.TAG_ATOM | LK.STG_STATIC)

"A trie of `T` with `n` children under the root, keys 1..n (opaque); `(trie, ids)`."
function _ca_fan(::Type{T}, n::Int) where {T}
    tr = LK.trie_create(T)
    ids = Int[LK.insert_child(tr, 1, _tk(k)) for k in 1:n]
    return tr, ids
end

# ---- block_index: the index of a children block (pl-trie.c: `&b->entries[b->capacity]`, here the vector `b.index`) ----

function _ca_block_index_rows(::Type{T}) where {T}
    # 3 children: a block of capacity 4 without an index (capacity <= TRIE_LINEAR_MAX: linear search), so nothing to index
    tr, ids = _ca_fan(T, 3)
    b = tr.blocks[LK.children_block_id(tr.nodes[1].children)]
    @test b.index_bits == 0 && isempty(LK.block_index(b)) && LK.block_index(b) === b.index

    # 12 children: capacity 16, an index of 1 << index_bits slots; every live entry is in it once, by its 1-based position
    tr, ids = _ca_fan(T, 12)
    b = tr.blocks[LK.children_block_id(tr.nodes[1].children)]
    idx = LK.block_index(b)
    @test b.index_bits > 0 && idx === b.index && length(idx) == 1 << b.index_bits
    @test sort(filter(!iszero, Int.(idx))) == collect(1:b.count)
    # block_find reads the entries through the index (a wrong slot or position finds another key or none)
    @test all(k -> LK.block_find(b, _tk(k)) != 0 && b.entries[LK.block_find(b, _tk(k))].key == _tk(k), 1:12)
    @test LK.block_find(b, _tk(99)) == 0
    # index_entry writes the position into the first free slot from the key's hash, probing on: entering the last entry again fills one more slot
    n0 = count(!iszero, idx)
    LK.index_entry(b, 1)
    @test count(!iszero, LK.block_index(b)) == n0 + 1
    return nothing
end
@testset "block_index: the vector of the index, empty without one" begin
    _ca_block_index_rows(_TT)
end

# ---- release_trie_value, through release_value: a variant table node names an answer trie (pl-trie.c) ----

function _ca_release_rows(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    vt = LK.trie_create(T)                                  # the variant table whose node holds the value
    vt.registry = gd.tries

    # a trie with no symbol: nothing else can refer to it, it is destroyed (trie_destroy)
    a1 = LK.trie_create(T)
    a1.registry = gd.tries
    LK.trie_serial!(gd, a1)
    w1 = LK.triePtrValue(a1)
    @test LK.isTriePtrValue(w1) && a1.symbol == 0 && a1.magic == LK.TRIE_MAGIC
    LK.release_value(gd, vt, w1)
    @test a1.magic == LK.TRIE_CMAGIC

    # the function itself, on a trie that has nodes: they go with it
    a2, _ = _ca_fan(T, 3)
    @test a2.node_count == 4
    LK.release_trie_value(gd, a2)
    @test a2.magic == LK.TRIE_CMAGIC && a2.node_count == 1

    # a trie with a symbol: Prolog may still hold it, so it stays (upstream unregisters the symbol's atom reference; atom-GC destroys it later)
    gd2 = LK.PL_global_data{T}()
    a3, _ = _ca_fan(T, 2)
    a3.registry = gd2.tries
    w = LK.trie_symbol(gd2, a3)
    @test a3.symbol == w && w != 0
    LK.release_trie_value(gd2, a3)
    @test a3.magic == LK.TRIE_MAGIC && a3.node_count == 3 && LK.symbol_trie(gd2, w) === a3
    # the same through release_value with a pointer value
    a4, _ = _ca_fan(T, 2)
    a4.registry = gd2.tries
    LK.trie_symbol(gd2, a4)
    LK.trie_serial!(gd2, a4)
    vt2 = LK.trie_create(T)
    vt2.registry = gd2.tries
    LK.release_value(gd2, vt2, LK.triePtrValue(a4))
    @test a4.magic == LK.TRIE_MAGIC && a4.node_count == 3
    return nothing
end
@testset "release_trie_value: a symbol-less answer trie is destroyed, one with a symbol stays" begin
    _ca_release_rows(_TT)
end

# ---- gen_state_leaf and clear_trie_gen_state: the state of trie_gen/2,3 (pl-trie.c) ----

function _ca_gen_state_rows(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    pool = ld.trie_gens
    @test pool.live == 0
    k = LK.alloc_foreign_state!(pool)
    st = pool.states[k]
    @test pool.live == 1

    # gen_state_leaf: the child of the choice on top of the path (top[-1])
    push!(st.choices, LK.trie_choice())
    push!(st.choices, LK.trie_choice())
    st.choices[1].child = 7
    st.choices[2].child = 9
    st.nch = 2
    @test LK.gen_state_leaf(st) == 9
    st.nch = 1
    @test LK.gen_state_leaf(st) == 7

    # clear_trie_gen_state: succeeds, releases the state and the trie reference it held (the cut of the enumeration)
    tr, _ = _ca_fan(T, 2)
    LK.acquire_trie(tr)
    st.tr = tr
    @test tr.references == 1
    @test LK.clear_trie_gen_state(gd, pool, k) == LK.FTRUE
    @test st.tr === nothing && st.nch == 0 && tr.references == 0 && pool.live == 0
    # it ran once: a second cut of the same state finds no trie and changes nothing (the state is not freed twice)
    @test LK.clear_trie_gen_state(gd, pool, k) == LK.FTRUE
    @test pool.live == 0 && tr.references == 0
    # a destroyed trie with the last reference gone is cleaned up by the release: clear_trie_gen_state runs trie_clean
    tr2, _ = _ca_fan(T, 2)
    k2 = LK.alloc_foreign_state!(pool)
    LK.acquire_trie(tr2)
    pool.states[k2].tr = tr2
    LK.trie_destroy(gd, tr2)
    @test tr2.magic == LK.TRIE_CMAGIC && tr2.node_count == 3          # kept: still referenced
    @test LK.clear_trie_gen_state(gd, pool, k2) == LK.FTRUE
    @test tr2.node_count == 1 && pool.live == 0
    return nothing
end
@testset "gen_state_leaf, clear_trie_gen_state: the top of the path, the cut of the enumeration" begin
    _ca_gen_state_rows(_TT)
end

# ---- destroy_ukey_state: the state that unifies a term with a sequence of keys (pl-trie.c) ----

function _ca_ukey_rows(::Type{T}) where {T}
    tr = LK.trie_create(T)
    st = LK.ukey_state(tr, 5)
    LK.find_var!(st, 3)
    push!(st.astack, (4, false))
    @test length(st.vars) == 3 && length(st.attrs) == 3 && length(st.astack) == 1
    @test LK.destroy_ukey_state!(st) === nothing
    @test isempty(st.vars) && isempty(st.attrs) && isempty(st.astack)
    # the state is usable again for a new term (reinit): find_var! grows from empty
    @test LK.find_var!(st, 2) == 2 && length(st.vars) == 2 && all(iszero, st.vars)
    return nothing
end
@testset "destroy_ukey_state: the variables and the argument stack are released" begin
    _ca_ukey_rows(_TT)
end
