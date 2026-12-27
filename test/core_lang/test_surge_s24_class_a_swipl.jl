# ORIGINAL: SURGE-S24's gate — the rows of pl-trie.c that were still queued (src/pl-trie.jl: the three PRED_IMPLs of the
# `#if O_NESTED_TRIES` block: trie_insert_insert/3, trie_lookup_gen/3, trie_lookup_delete/3); upstream has no such test.
# test/core_lang/test_surge_s24_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's interface and the
# shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. swipl cannot be asked about any row: `O_NESTED_TRIES` is defined nowhere at the pin (10.1.20, 18168e62), so swipl has
# no trie_insert_insert/3, trie_lookup_gen/3 or trie_lookup_delete/3 (test/core_lang/test_trie_gen_swipl.jl says so as well). Every value is hand-written from pl-trie.c at the pin, each comment names
# the lines it follows (:4361-4398 insert_insert, :4400-4423 lookup_gen, :4425-4452 lookup_delete). The three
# functions are not registered (the predicate table stays upstream's at the pin), so the rows call them directly, as test_trie_gen_swipl.jl
# calls pl_trie_gen2_va.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"An engine with a fresh trie in term reference `t` and the values of `vs` in `t + 1`, `t + 2`, ...; `(db, tr, t)`."
function _s24_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    gd, ld = db.gd, db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs) + 1)
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i + 1, v, pvm)                  # the value i is the term reference t + i
    end
    tr = LK.trie_create(_R)
    @test LK.unify_trie(gd, ld, t, tr)
    return db, tr, t
end

"The formal of the pending exception as `(name of its functor, name of its first argument)`, cleared; `nothing` without one."
function _s24_formal(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    formal = child(ball, 2)
    LK.PL_clear_exception(ld)
    return (lk_name(child(formal, 1)), lk_name(child(formal, 2)))
end

"A first-call context."
_s24_ctx() = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"`trie_insert_insert(T, Index, Value)` for the ground terms `ix` and `v`, in a fresh pair of references on the engine of `t`."
function _s24_insert_insert(db, t::Int, ix::_R, v::_R)
    ld = db.ld
    a = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_term(ld, a, t)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 2, ix, pvm)
    LK.putSlotValue!(ld, a + 3, v, pvm)
    return LK.pl_trie_insert_insert3_va(ld, a, 3, _s24_ctx())
end

"The answers of `trie_lookup_gen(T, Index, Value)`, in the order given, the answer of the last call included; each redo has fresh references."
function _s24_lookup_gen(db, t::Int, ix::_R, v::_R)::Vector{String}
    ld = db.ld
    a = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_term(ld, a, t)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 2, ix, pvm)
    LK.putSlotValue!(ld, a + 3, v, pvm)
    ctx = _s24_ctx()
    out = String[]
    rc = LK.pl_trie_lookup_gen3_va(ld, a, 3, ctx)
    n = 0
    while (n += 1) <= 20
        rc == LK.FFALSE && break
        push!(out, _rsrc(lk_answer(ld, a + 2)))
        rc == LK.FTRUE && break
        b = LK.PL_new_term_refs(ld, 3)                          # the redo's references: the engine undid the answer
        LK.PL_put_term(ld, b, t)
        LK.PL_put_variable(ld, b + 2)
        ctx.control = LK.FRG_REDO
        ctx.context = rc
        a = b
        rc = LK.pl_trie_lookup_gen3_va(ld, b, 3, ctx)
    end
    return out
end

"`trie_lookup_delete(T, Index, Value)` for the ground terms `ix` and `v`."
function _s24_lookup_delete(db, t::Int, ix::_R, v::_R)
    ld = db.ld
    a = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_term(ld, a, t)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 2, ix, pvm)
    LK.putSlotValue!(ld, a + 3, v, pvm)
    return LK.pl_trie_lookup_delete3_va(ld, a, 3, _s24_ctx())
end

"The node `(rc, id)` of the ground term `k` below node `from` of `tr` (0: the root), nothing added."
function _s24_find(db, tr, from::Int, k::_R)
    ld = db.ld
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, k, LK.PutVarMap())
    return LK.trie_lookup(ld, tr, from, -(r + 1), false, nothing)
end

"The ancestors of node `nid` of `tr`, nearest first."
function _s24_ancestors(tr, nid::Int)::Vector{Int}
    out = Int[]
    while tr.nodes[nid].parent != 0
        nid = tr.nodes[nid].parent
        push!(out, nid)
    end
    return out
end

@testset "O_NESTED_TRIES: the three predicates are not registered, as at the pin" begin
    names = String[e.predicate_name for e in LK.PL_predicates_from_trie]
    @test !("trie_insert_insert" in names)
    @test !("trie_lookup_gen" in names)
    @test !("trie_lookup_delete" in names)
    @test "trie_gen" in names && "trie_delete" in names           # the table is the one TR1/TR2 registered
end

@testset "trie_insert_insert/3: the index node gets TN_PRIMARY, the value node TN_SECONDARY, both the value `trienode`" begin
    # pl-trie.c:4375-4390: trie_lookup(trie, NULL, &root, kp, true, &vars) then trie_lookup(trie, root, &node, vp, true, &vars);
    # set(root, TN_PRIMARY); root->value = ATOM_trienode; set(node, TN_SECONDARY); node->value = ATOM_trienode
    ix = _rf("f", _rv(1), _rs("a"))                              # a variable in the index: numbered while the lookup runs
    db, tr, t = _s24_engine(_R[ix, _rf("g", _rg(Int64(1)))])
    gd, ld = db.gd, db.ld
    @test LK.pl_trie_insert_insert3_va(ld, t, 3, _s24_ctx()) == LK.FTRUE
    @test ld.exception_term == 0

    rc1, n1 = _s24_find(db, tr, 0, ix)
    @test rc1 == 1 && n1 > 1
    @test (tr.nodes[n1].flags & LK.TN_PRIMARY) != 0 &&
        (tr.nodes[n1].flags & LK.TN_SECONDARY) == 0
    @test tr.nodes[n1].value == LK.ATOM_trienode
    rc2, n2 = _s24_find(db, tr, n1, _rf("g", _rg(Int64(1))))
    @test rc2 == 1 && n2 != n1
    @test (tr.nodes[n2].flags & LK.TN_SECONDARY) != 0 &&
        (tr.nodes[n2].flags & LK.TN_PRIMARY) == 0
    @test tr.nodes[n2].value == LK.ATOM_trienode
    @test n1 in _s24_ancestors(tr, n2)                           # the value is below the index node
    # the value was added below the index node, not at the root
    rc3, _ = _s24_find(db, tr, 0, _rf("g", _rg(Int64(1))))
    @test rc3 == 0
    # upstream sets the flags without counting a value: value_count stays 0 (pl-trie.c:4384-4388 has no value_count update)
    @test tr.value_count == 0

    # a second value under the same index: the index node is the one found, a new value node under it
    @test _s24_insert_insert(db, t, ix, _rf("g", _rg(Int64(2)))) == LK.FTRUE
    rc4, n1b = _s24_find(db, tr, 0, ix)
    @test rc4 == 1 && n1b == n1
    rc5, n3 = _s24_find(db, tr, n1, _rf("g", _rg(Int64(2))))
    @test rc5 == 1 && n3 != n2 && (tr.nodes[n3].flags & LK.TN_SECONDARY) != 0
    # the same pair again: nothing new
    nc = tr.node_count
    @test _s24_insert_insert(db, t, ix, _rf("g", _rg(Int64(2)))) == LK.FTRUE
    @test tr.node_count == nc

    # a non-trie: get_trie_nodes raises type_error(trie, foo) and the predicate fails (pl-trie.c:4367)
    db2 = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld2 = db2.ld
    LK.PL_open_foreign_frame(ld2)
    a = LK.PL_new_term_refs(ld2, 3)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld2, a + 1, _rs("foo"), pvm)
    LK.putSlotValue!(ld2, a + 2, _rs("a"), pvm)
    LK.putSlotValue!(ld2, a + 3, _rs("b"), pvm)
    @test LK.pl_trie_insert_insert3_va(ld2, a, 3, _s24_ctx()) == LK.FFALSE
    @test _s24_formal(ld2) == (:type_error, :trie)
end

@testset "trie_lookup_gen/3: the keys below the index node that unify with Value" begin
    # pl-trie.c:4412-4421: trie_lookup(trie, NULL, &root, kp, false, NULL) then trie_gen_raw(trie, root, A3, 0, 0, NULL, NULL, PL__ctx)
    db, tr, t = _s24_engine(_R[_rf("idx", _rg(Int64(1))), _rf("v", _rg(Int64(1)))])
    ld = db.ld
    @test LK.pl_trie_insert_insert3_va(ld, t, 3, _s24_ctx()) == LK.FTRUE
    @test _s24_insert_insert(db, t, _rf("idx", _rg(Int64(1))), _rf("v", _rg(Int64(2)))) ==
        LK.FTRUE
    @test _s24_insert_insert(db, t, _rf("idx", _rg(Int64(2))), _rf("v", _rg(Int64(3)))) ==
        LK.FTRUE
    # (the order of the answers follows the order of the children, insertion order for a block this small; the rows compare sorted
    # so that they do not depend on it)
    free = _rv(77)
    @test sort(_s24_lookup_gen(db, t, _rf("idx", _rg(Int64(1))), _rf("v", free))) ==
        ["v(1)", "v(2)"]
    @test _s24_lookup_gen(db, t, _rf("idx", _rg(Int64(2))), _rf("v", free)) == ["v(3)"]
    # a bound Value: the one key that unifies; one that does not unify: none
    @test _s24_lookup_gen(db, t, _rf("idx", _rg(Int64(1))), _rf("v", _rg(Int64(2)))) ==
        ["v(2)"]
    @test _s24_lookup_gen(db, t, _rf("idx", _rg(Int64(2))), _rf("v", _rg(Int64(2)))) ==
        String[]
    # an index that is not in the trie: trie_lookup says 0, trie_error(0) is false: the call fails with no error (pl-trie.c:4420-4421)
    @test _s24_lookup_gen(db, t, _rf("idx", _rg(Int64(3))), _rf("v", free)) == String[]
    @test ld.exception_term == 0
    # the lookup does not add: the index 3 is still not there
    @test _s24_find(db, tr, 0, _rf("idx", _rg(Int64(3))))[1] == 0
    # a non-trie: type_error(trie, foo), the call fails
    a = LK.PL_new_term_refs(ld, 3)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, _rs("foo"), pvm)
    LK.putSlotValue!(ld, a + 2, _rs("a"), pvm)
    LK.putSlotValue!(ld, a + 3, _rv(5), pvm)
    @test LK.pl_trie_lookup_gen3_va(ld, a, 3, _s24_ctx()) == LK.FFALSE
    @test _s24_formal(ld) == (:type_error, :trie)
    # a first call that is cut after its first answer releases the state: no choice point is left behind
    b = LK.PL_new_term_refs(ld, 3)
    LK.PL_put_term(ld, b, t)
    LK.putSlotValue!(ld, b + 2, _rf("idx", _rg(Int64(1))), pvm)
    LK.putSlotValue!(ld, b + 3, _rf("v", _rv(8)), pvm)
    ctx = _s24_ctx()
    rc = LK.pl_trie_lookup_gen3_va(ld, b, 3, ctx)
    @test rc != LK.FTRUE && rc != LK.FFALSE                       # two answers: a retry word
    @test (@atomic tr.references) == 1                                       # trie_gen_raw acquired the trie
    ctx.control = LK.FRG_CUTTED
    ctx.context = rc
    @test LK.pl_trie_lookup_gen3_va(ld, b, 3, ctx) == LK.FTRUE
    @test (@atomic tr.references) == 0 && ld.trie_gens.live == 0
end

@testset "trie_lookup_delete/3: the value node below the index node goes, the others stay" begin
    # pl-trie.c:4439-4448: two lookups with add false, then trie_delete(trie, node, true)
    i1 = _rf("idx", _rg(Int64(1)))
    db, tr, t = _s24_engine(_R[i1, _rf("v", _rg(Int64(1)))])
    ld = db.ld
    @test LK.pl_trie_insert_insert3_va(ld, t, 3, _s24_ctx()) == LK.FTRUE
    @test _s24_insert_insert(db, t, i1, _rf("v", _rg(Int64(2)))) == LK.FTRUE
    rc, n1 = _s24_find(db, tr, 0, i1)
    @test rc == 1
    @test _s24_find(db, tr, n1, _rf("v", _rg(Int64(1))))[1] == 1
    @test _s24_lookup_delete(db, t, i1, _rf("v", _rg(Int64(1)))) == LK.FTRUE
    @test ld.exception_term == 0
    @test _s24_find(db, tr, n1, _rf("v", _rg(Int64(1))))[1] == 0       # trie_delete pruned the node
    @test _s24_find(db, tr, n1, _rf("v", _rg(Int64(2))))[1] == 1       # the sibling stays
    @test _s24_find(db, tr, 0, i1)[1] == 1                             # and so does the index node
    # a value that is not there, an index that is not there: no deletion, no error (trie_error of a plain false is false)
    @test _s24_lookup_delete(db, t, i1, _rf("v", _rg(Int64(9)))) == LK.FFALSE
    @test _s24_lookup_delete(db, t, _rf("idx", _rg(Int64(5))), _rf("v", _rg(Int64(2)))) ==
        LK.FFALSE
    @test ld.exception_term == 0
    @test _s24_find(db, tr, n1, _rf("v", _rg(Int64(2))))[1] == 1
    # the last value goes too
    @test _s24_lookup_delete(db, t, i1, _rf("v", _rg(Int64(2)))) == LK.FTRUE
    @test _s24_find(db, tr, n1, _rf("v", _rg(Int64(2))))[1] == 0
    # trie_delete counts a primary node only: the value_count the inserts never raised is untouched
    @test tr.value_count == 0
end
