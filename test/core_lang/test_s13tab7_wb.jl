# ORIGINAL: S13TAB7 — functions of pl-tabling.c and pl-trie.c that differed from the pin 18168e629eab. The answers of the first two testsets are
# swipl's (10.1.20, each goal run with `swipl -q`); the others look at state swipl does not show, their expected values are read from the C text.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — tries, worklists and the delay list: src/pl-trie.jl, src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T7B = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _T7BN = LK.idg_node{_T7B}
const _T7BM = LK.idg_mdep{_T7B, _T7BN}

"A kernel with the program `text` loaded: `(gd, ld, load status)`."
function _t7b_load(text::String)
    f = joinpath(mktempdir(), "s13tab7.pl")
    write(f, text)
    gd = LK.PL_global_data{_T7B}()
    ld = LK.PL_local_data{_T7B}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    return gd, ld, st
end

"Whether the goal `name/0` of module user succeeds (an exception counts as no)."
function _t7b_holds(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_T7B, Symbol(name))), 0, LK.MODULE_user(gd))
    @assert proc !== nothing "$name/0 is not there"
    return LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, 0)
end

# swipl: `'$tbl_set_delay_list'([foo]), '$tbl_add_global_delays'([bar], X)` answers X = [foo,bar]; with X bound to [foo,bar], to [_|_] or to
# [foo|_] it fails; with an empty side it unifies (the three rows ad5 to ad7 are true)
const _T7B_ADD = raw"""
ad(L, A, B) :- '$tbl_set_delay_list'(L), ( '$tbl_add_global_delays'(A, B) -> R = yes ; R = no ), '$tbl_set_delay_list'([]), R == yes.
ad1 :- ad([foo], [bar], X), X == [foo,bar].
ad2 :- ad([foo], [bar], [foo,bar]).
ad3 :- ad([foo], [bar], [_|_]).
ad4 :- ad([foo,b2], [bar], [foo|_]).
ad5 :- ad([], [a], [a]).
ad6 :- ad([foo], [], [foo]).
ad7 :- ad([foo], [], X), X == [foo].
"""

@testset "S13TAB7: \$tbl_add_global_delays/2 binds an unbound list only (pl-tabling.c tbl_add_global_delays)" begin
    gd, ld, st = _t7b_load(_T7B_ADD)
    @test st === :ok
    @test [_t7b_holds(gd, ld, "ad$i") for i in 1:7] ==
        [true, false, false, false, true, true, true]
end

# swipl: 200000 with this limit; resource_error(stack) with the flag `gc` false (the list made by bld/2 is garbage at trie_term/2)
const _T7B_GC = raw"""
bld(0, []) :- !.
bld(N, [N|T]) :- N1 is N-1, bld(N1, T).
mkt(N, H) :- bld(N, L), trie_new(T), trie_insert(T, k(L), v, H).
s1 :- mkt(200000, H), set_prolog_flag(stack_limit, 11000000), trie_term(H, k(K)), length(K, R), R == 200000.
"""

@testset "S13TAB7: the term of a trie node is made after a collection when the stack is full (pl-trie.c unify_trie_term)" begin
    gd, ld, st = _t7b_load(_T7B_GC)
    @test st === :ok
    @test _t7b_holds(gd, ld, "s1")
end

"Fill the global stack: no cell is left of its modelled size."
_t7b_fill!(ld) = LK.allocGlobalCells!(ld, max(LK._globalMax(ld) - ld.gTop, 1))

@testset "S13TAB7: a full global stack is reported by unify_trie_ret and made larger by get_answer_table (pl-tabling.c)" begin
    gd, ld, st = _t7b_load(":- dynamic d/1.\nd(1).\n")
    @test st === :ok
    def =
        LK.isCurrentProcedure(sym_key(lk_sym(_T7B, :d)), 1, LK.MODULE_user(gd)).definition
    g1 = LK.allocGlobalCells!(ld, 1)
    r = LK.PL_new_term_ref(ld)
    fr(name, n) =
        LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, lk_sym(_T7B, name)), n)
    a = LK.PL_new_term_ref(ld)
    q = LK.PL_new_term_refs(ld, 2)
    t = LK.PL_new_term_refs(ld, 2)                              # the variant and its ret/N
    @test LK.PL_put_atom(ld, q, lk_sym(_T7B, :user))
    @test LK.PL_cons_functor_v(ld, q + 1, fr(:d, 1), a)
    @test LK.PL_cons_functor_v(ld, t, fr(:(:), 2), q)
    ld.gc.inferences = ld.statistics.inferences                 # nothing ran since the last collection: the stack is made larger
    _t7b_fill!(ld)
    @test !LK.hasGlobalSpace(ld, 2)
    @test LK.unify_trie_ret(ld, r, [g1]) == LK.GLOBAL_OVERFLOW
    @test LK.PL_is_variable(ld, r)
    tr = LK.get_answer_table(ld, def, t, t + 1, Int(LK.AT_CREATE))
    @test tr !== nothing && tr.variant != 0
    @test LK.PL_is_functor(ld, t + 1, lk_sym(_T7B, :ret), 1)
    @test ld.exception_term == 0
end

"An opaque child key for the number `k`."
_t7b_key(k::Integer)::UInt64 = LK.consTagged(k, LK.TAG_ATOM | LK.STG_STATIC)
"A leaf `k` below the root of `tr` with the value `v`; its node id."
function _t7b_leaf!(tr, k::Integer, v::UInt64)::Int
    n = LK.insert_child(tr, 1, _t7b_key(k))
    tr.nodes[n].value = v
    v != 0 && (tr.value_count += 1)
    return n
end
"A complete answer trie with an IDG node: `(trie, node)`."
function _t7b_table(ld; lazy::Bool)
    tr = LK.trie_create(_T7B)
    tr.flags |= LK.TRIE_COMPLETE
    n = LK.idg_new(ld, tr)::_T7BN
    tr.IDG = n
    n.lazy = lazy
    return tr, n
end

@testset "S13TAB7: pruning the answers of a lazy monotonic table prunes the queues of its dependents (pl-tabling.c update_subsuming_answers)" begin
    for lazy in (true, false)
        gd, ld, st = _t7b_load(":- dynamic d/1.\nd(1).\n")
        @test st === :ok
        ct, cn = _t7b_table(ld; lazy)
        pt, pn = _t7b_table(ld; lazy=true)
        ct.predicate =
            LK.isCurrentProcedure(sym_key(lk_sym(_T7B, :d)), 1, LK.MODULE_user(gd)).definition
        LK.idg_add_child(ld, pn, cn, 0, 0)
        live = _t7b_leaf!(ct, 1, UInt64(9))
        dead = [_t7b_leaf!(ct, k, UInt64(0)) for k in 2:12]
        q = [live, dead[1]]
        m = _T7BM(LK.IDG_MDEP_MAGIC, true, UInt32(0), nothing, cn, q, 0, nothing)
        deps = LK.name_table{_T7BN, _T7BM}()
        deps[pn] = m
        cn.mono = LK.idg_mono{_T7B, _T7BN}(deps, 0, nothing)
        skel = LK.PL_new_term_ref(ld)
        margs = LK.PL_new_term_ref(ld)
        @test LK.update_subsuming_answers(ld, nothing, ct, 1, skel, margs, 0) == 0   # no secondary node: nothing is aggregated
        @test m.queue == (lazy ? [live] : [live, dead[1]])
    end
end
