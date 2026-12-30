# ORIGINAL: S13TRIEAG2 — white-box test for calls of pl-trie.c that leave `ld` out: PL_unregister_atom (pl-atom.c unregister_atom: GET_LD,
# HAS_LD) notes an atom whose last reference goes in `LD->atoms.unregistering` only when the engine is passed. swipl shows no such field, so
# the expected values are read from the C code, on every term type. Each testset holds the one atom (or two) whose release the call causes.
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of a trie: src/pl-trie.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and its engine."
function _a2_env()
    gd = LK.PL_global_data{_TT}()
    ld = LK.PL_local_data{_TT}(gd)
    ld.GD = gd
    return gd, ld
end

"The reference count of the atom of the word `w`."
_a2_refs(gd, w) = Int(
    LK.ATOM_REF_COUNT((@atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references))
)

"A new atom named `name` and its word, left without a reference: what holds it in a test is what releases it to 0."
function _a2_atom(gd, ld, name::String)
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld.atoms, w)
    while _a2_refs(gd, w) > 0
        LK.PL_unregister_atom(gd.atoms, w)
    end
    return a, w
end

_a2_reset!(ld) = (@atomic ld.atoms_unregistering = LK.word(0))
_a2_noted(ld) = @atomic ld.atoms_unregistering

"Child of node `p` with key `w`; with `value` the node is an answer."
function _a2_node(gd, ld, tr, p::Int, w; value::Bool=false)
    n = LK.insert_child(tr, p, w, ld)
    value && LK.set_trie_value_word(gd, tr, n, LK.ATOM_trienode, ld)
    return n
end

"A trie with one answer per word of `ws`, each a child of the root."
function _a2_trie(gd, ld, ws)
    tr = LK.trie_create(_TT)
    ns = [_a2_node(gd, ld, tr, 1, w; value=true) for w in ws]
    return tr, ns
end

"`n` new atoms without a reference."
_a2_atoms(gd, ld, tag, n) = [last(_a2_atom(gd, ld, "a2_$(tag)_$i")) for i in 1:n]

# pl-trie.c prune_trie: destroy_node() of a node that ends no answer
@testset "S13TRIEAG-32 prune_trie releases a pruned key for the thread's LD" begin
    gd, ld = _a2_env()
    w = only(_a2_atoms(gd, ld, "r32", 1))
    tr = LK.trie_create(_TT)
    _a2_node(gd, ld, tr, 1, w)
    @test _a2_refs(gd, w) == 1
    _a2_reset!(ld)
    LK.prune_trie(gd, tr, 1, nothing, ld)
    @test _a2_refs(gd, w) == 0
    @test _a2_noted(ld) == w
end

# pl-trie.c insert_child: add_child() fails (the pool holds the node but not the block of two children), destroy_node(trie, child)
@testset "S13TRIEAG-33 insert_child releases the key of a refused node for the thread's LD" begin
    gd, ld = _a2_env()
    w1, w2 = _a2_atoms(gd, ld, "r33", 2)
    tr = LK.trie_create(_TT)
    _a2_node(gd, ld, tr, 1, w1)
    tr.alloc_pool = LK.new_alloc_pool("table_space", LK.SIZEOF_TRIE_NODE)
    _a2_reset!(ld)
    @test LK.insert_child(tr, 1, w2, ld) == 0
    @test _a2_refs(gd, w2) == 0
    @test _a2_noted(ld) == w2
end

# pl-trie.c prune_error: prune_node() of the error node takes its parent, which ends no answer, with it
@testset "S13TRIEAG-34 prune_error releases the pruned key for the thread's LD" begin
    gd, ld = _a2_env()
    w = only(_a2_atoms(gd, ld, "r34", 1))
    tr = LK.trie_create(_TT)
    n = _a2_node(gd, ld, tr, 1, w)
    _a2_reset!(ld)
    LK.prune_error(gd, tr, n, ld)
    @test _a2_refs(gd, w) == 0
    @test _a2_noted(ld) == w
end

# pl-trie.c set_trie_value: the value replaced is released
@testset "S13TRIEAG-38 set_trie_value releases the old value for the thread's LD" begin
    gd, ld = _a2_env()
    w = only(_a2_atoms(gd, ld, "r38", 1))
    tr = LK.trie_create(_TT)
    n = _a2_node(gd, ld, tr, 1, LK.ATOM_nil)
    LK.set_trie_value_word(gd, tr, n, w, ld)
    @test _a2_refs(gd, w) == 1
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, t)
    _a2_reset!(ld)
    @test LK.set_trie_value(gd, ld, tr, n, t) == true
    @test _a2_refs(gd, w) == 0
    @test _a2_noted(ld) == w
end

# pl-trie.c release_value: PL_unregister_atom() of an atom value (trie_delete without pruning)
@testset "S13TRIEAG-4 release_value releases an atom value for the thread's LD" begin
    gd, ld = _a2_env()
    w = only(_a2_atoms(gd, ld, "r4", 1))
    tr = LK.trie_create(_TT)
    n = _a2_node(gd, ld, tr, 1, LK.ATOM_nil)
    LK.set_trie_value_word(gd, tr, n, w, ld)
    _a2_reset!(ld)
    LK.trie_delete(gd, tr, n, false, ld)
    @test _a2_refs(gd, w) == 0
    @test _a2_noted(ld) == w
end

# pl-trie.c release_value: release_trie_value(), PL_unregister_atom() of the answer trie's symbol
@testset "S13TRIEAG-5 release_value releases an answer trie's symbol for the thread's LD" begin
    gd, ld = _a2_env()
    w = only(_a2_atoms(gd, ld, "r5", 1))
    tr = LK.trie_create(_TT)
    answers = LK.trie_create(_TT)
    push!(tr.registry, answers)
    answers.serial = length(tr.registry)
    LK.PL_register_atom(ld.atoms, w)
    answers.symbol = w
    n = _a2_node(gd, ld, tr, 1, LK.ATOM_nil)
    LK.set_trie_value_word(gd, tr, n, LK.triePtrValue(answers), ld)
    _a2_reset!(ld)
    LK.trie_delete(gd, tr, n, false, ld)
    @test _a2_refs(gd, w) == 0
    @test _a2_noted(ld) == w
end

"`trie_new/1` in a new term reference block of `n`; the first reference names the trie."
function _a2_new(gd, ld, n::Int)
    t0 = LK.PL_new_term_refs(ld, n)
    ctx = LK.foreign_context{_TT}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_trie_new1_va(ld, t0, 1, ctx) == LK.FTRUE
    tr = LK.get_trie(gd, ld, t0)
    @test tr !== nothing
    return t0, tr, ctx
end

"The node of the key term `key` below `start`, added when missing."
function _a2_lookup(ld, tr, start, key)
    rc, n = LK.trie_lookup(ld, tr, start, -(key + 1), true, nothing)
    @test rc == 1
    return n
end

# pl-trie.c trie_destroy/1: trie_empty()
@testset "S13TRIEAG-48 trie_destroy/1 releases the keys for the thread's LD" begin
    gd, ld = _a2_env()
    w = only(_a2_atoms(gd, ld, "r48", 1))
    t0, tr, ctx = _a2_new(gd, ld, 1)
    _a2_node(gd, ld, tr, 1, w; value=true)
    _a2_reset!(ld)
    @test LK.pl_trie_destroy1_va(ld, t0, 1, ctx) == LK.FTRUE
    @test _a2_refs(gd, w) == 0
    @test _a2_noted(ld) == w
end

# pl-trie.c trie_delete/3: trie_delete() prunes the node of the key
@testset "S13TRIEAG-49 trie_delete/3 releases the key for the thread's LD" begin
    gd, ld = _a2_env()
    a, w = _a2_atom(gd, ld, "a2_r49")
    t0, tr, ctx = _a2_new(gd, ld, 3)
    @test LK.PL_put_atom(ld, t0 + 1, a)
    n = _a2_lookup(ld, tr, 0, t0 + 1)
    LK.set_trie_value_word(gd, tr, n, LK.ATOM_trienode, ld)
    while _a2_refs(gd, w) > 1                   # the node's reference alone
        LK.PL_unregister_atom(gd.atoms, w)
    end
    @test _a2_refs(gd, w) == 1
    _a2_reset!(ld)
    @test LK.pl_trie_delete3_va(ld, t0, 3, ctx) == LK.FTRUE
    @test _a2_refs(gd, w) == 0
    @test _a2_noted(ld) == w
end

# pl-trie.c trie_lookup_delete/3: the same below the node of the index
@testset "S13TRIEAG-61 trie_lookup_delete/3 releases the key for the thread's LD" begin
    gd, ld = _a2_env()
    a, w = _a2_atom(gd, ld, "a2_r61")
    t0, tr, ctx = _a2_new(gd, ld, 3)
    @test LK.PL_put_nil(ld, t0 + 1)
    @test LK.PL_put_atom(ld, t0 + 2, a)
    root = _a2_lookup(ld, tr, 0, t0 + 1)
    n = _a2_lookup(ld, tr, root, t0 + 2)
    LK.set_trie_value_word(gd, tr, n, LK.ATOM_trienode, ld)
    while _a2_refs(gd, w) > 1
        LK.PL_unregister_atom(gd.atoms, w)
    end
    @test _a2_refs(gd, w) == 1
    _a2_reset!(ld)
    @test LK.pl_trie_lookup_delete3_va(ld, t0, 3, ctx) == LK.FTRUE
    @test _a2_refs(gd, w) == 0
    @test _a2_noted(ld) == w
end

# pl-trie.c clear_trie_state(): release_trie() of the last reference of a destroyed trie empties it
@testset "S13TRIEAG-$row the enumeration state releases a destroyed trie for the thread's LD" for (
    row, op
) in (
    (50, (gd, ld, k) -> LK.clear_trie_state!(gd, ld.trie_gens, k, ld)),
    (51, (gd, ld, k) -> LK.clear_trie_gen_state(gd, ld.trie_gens, k, ld))
)
    gd, ld = _a2_env()
    ws = _a2_atoms(gd, ld, "r$row", 1)
    tr, _ = _a2_trie(gd, ld, ws)
    k = LK.alloc_foreign_state!(ld.trie_gens)
    ld.trie_gens.states[k].tr = tr
    LK.acquire_trie(tr)
    tr.magic = LK.TRIE_CMAGIC
    _a2_reset!(ld)
    op(gd, ld, k)
    @test _a2_refs(gd, ws[1]) == 0
    @test _a2_noted(ld) == ws[1]
end

# ---- pl-trie.c trie_gen_raw: each way out releases the trie ----

"The context of a redo or of a cut of the enumeration whose first call answered `r`."
_a2_ctx(control, r) = LK.foreign_context{_TT}(control, UInt(r), nothing)

"A call of trie_gen_raw over `tr`: the key is a new variable; `value` is 0 or a term reference."
function _a2_gen(ld, tr, ctx; value::Int=0, root::Int=1)
    key = LK.PL_new_term_ref(ld)
    return LK.trie_gen_raw(ld, tr, root, key, value, 0, 0, ctx)
end

_a2_first() = LK.foreign_context{_TT}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"The releasing call of `f` empties the trie: every atom of `ws` goes to 0 and the one noted is one of them."
function _a2_released(f, gd, ld, ws)
    _a2_reset!(ld)
    r = f()
    @test all(w -> _a2_refs(gd, w) == 0, ws)
    @test _a2_noted(ld) in ws
    return r
end

"A trie of `n` answers, destroyed (`trie_destroy` marks it; the enumeration's reference keeps it), or about to be."
function _a2_setup(tag, n)
    gd, ld = _a2_env()
    ws = _a2_atoms(gd, ld, tag, n)
    tr, ns = _a2_trie(gd, ld, ws)
    return gd, ld, ws, tr, ns
end

"Run the first call of an enumeration of two answers; then destroy the trie. The answer of the call and the state."
function _a2_open(ld, tr)
    r = _a2_gen(ld, tr, _a2_first())
    @test r != LK.FTRUE && r != LK.FFALSE
    tr.magic = LK.TRIE_CMAGIC
    return r, ld.trie_gens.states[Int(r >> LK.FRG_REDO_BITS)]
end

@testset "S13TRIEAG-52 a first call that finds no answer releases the trie" begin
    gd, ld = _a2_env()
    ws = _a2_atoms(gd, ld, "r52", 1)
    tr = LK.trie_create(_TT)
    _a2_node(gd, ld, tr, 1, ws[1])              # a node that ends no answer
    tr.magic = LK.TRIE_CMAGIC
    @test _a2_released(() -> _a2_gen(ld, tr, _a2_first()), gd, ld, ws) == LK.FFALSE
end

@testset "S13TRIEAG-53 a first call that raises releases the trie" begin
    gd, ld, ws, tr, _ = _a2_setup("r53", 1)
    tr.magic = LK.TRIE_CMAGIC
    _a2_released(gd, ld, ws) do
        @test_throws Exception _a2_gen(ld, tr, _a2_first(); root=1_000_000)
    end
end

@testset "S13TRIEAG-54 a redo with no next choice releases the trie" begin
    gd, ld, ws, tr, _ = _a2_setup("r54", 2)
    r, st = _a2_open(ld, tr)
    st.resume = true
    st.nch = 0
    ctx = _a2_ctx(LK.FRG_REDO, r)
    @test _a2_released(() -> _a2_gen(ld, tr, ctx), gd, ld, ws) == LK.FFALSE
end

@testset "S13TRIEAG-55 a redo that raises before the answers releases the trie" begin
    gd, ld, ws, tr, _ = _a2_setup("r55", 2)
    r, st = _a2_open(ld, tr)
    st.resume = true
    st.nch = 1_000_000                          # no such choice
    _a2_released(gd, ld, ws) do
        @test_throws Exception _a2_gen(ld, tr, _a2_ctx(LK.FRG_REDO, r))
    end
end

@testset "S13TRIEAG-56 a cut releases the trie" begin
    gd, ld, ws, tr, _ = _a2_setup("r56", 2)
    r, _ = _a2_open(ld, tr)
    ctx = _a2_ctx(LK.FRG_CUTTED, r)
    @test _a2_released(() -> _a2_gen(ld, tr, ctx), gd, ld, ws) == LK.FTRUE
end

# the key f(A1..A100000) does not fit the global stack and the limit refuses a larger one: the resource error, FALSE
@testset "S13TRIEAG-57 an answer that does not fit releases the trie" begin
    gd, ld = _a2_env()
    ws = _a2_atoms(gd, ld, "r57", 1)
    name, _ = _a2_atom(gd, ld, "a2_r57_f")
    tr = LK.trie_create(_TT)
    n = _a2_node(gd, ld, tr, 1, LK.PL_new_functor(ld, name, 100_000))
    _a2_node(gd, ld, tr, n, ws[1]; value=true)
    tr.magic = LK.TRIE_CMAGIC
    ld.stacks_limit = 1_000
    @test _a2_released(() -> _a2_gen(ld, tr, _a2_first()), gd, ld, ws) == LK.FFALSE
end

@testset "S13TRIEAG-58 the last answer releases the trie" begin
    gd, ld, ws, tr, _ = _a2_setup("r58", 1)
    tr.magic = LK.TRIE_CMAGIC
    @test _a2_released(() -> _a2_gen(ld, tr, _a2_first()), gd, ld, ws) == LK.FTRUE
end

@testset "S13TRIEAG-59 a redo that raises among the answers releases the trie" begin
    gd, ld, ws, tr, _ = _a2_setup("r59", 2)
    r, st = _a2_open(ld, tr)
    st.resume = false
    st.choices[st.nch].child = 1_000_000        # no such node
    _a2_released(gd, ld, ws) do
        @test_throws Exception _a2_gen(ld, tr, _a2_ctx(LK.FRG_REDO, r))
    end
end

@testset "S13TRIEAG-60 an enumeration whose answers all fail releases the trie" begin
    gd, ld, ws, tr, _ = _a2_setup("r60", 1)
    tr.magic = LK.TRIE_CMAGIC
    value = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, value)                    # the answer's value is the atom trienode
    f = () -> _a2_gen(ld, tr, _a2_first(); value=value)
    @test _a2_released(f, gd, ld, ws) == LK.FFALSE
end
