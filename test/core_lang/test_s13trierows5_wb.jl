# ORIGINAL: S13TRIEROWS5 — white-box rows for sites that hand `ld` to the atom releases (pl-atom.c `unregister_atom`:
# with an LD the atom whose count reaches 0 is recorded in `LD->atoms.unregistering`): the resource-error exit of
# pl-trie.c's `trie_gen_raw`, and the restraints, the pruning, the shared-table install, the monotonic index, the
# simplification agenda, the forced truth value and the compiled clause of pl-tabling.c. swipl shows no such field, so
# the expected values are read from the C text at the pin 18168e629eab. The functions are called directly and the state
# is set by hand: no program reaches these states one at a time.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of tables and tries: src/pl-tabling.jl, src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database, its local data (with `ld.GD` set, as `PL_open_query` does) and an open foreign frame."
function _t5_new()
    gd = LK.PL_global_data{_T5}()
    ld = LK.PL_local_data{_T5}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The references of the atom of the word `w`, without the flags of the word."
_t5_refs(ld, w) =
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)

"The word of a new atom named `name`, registered once (by the test)."
function _t5_atom(ld, name::String)
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld.atoms, w)                    # the word of an engine's cache holds no reference
    @test LK.indexAtom(w) >= ld.atoms.builtin
    @test _t5_refs(ld, w) == 1
    return w
end

# ---- trie_gen: the resource error ---------------------------------------------------------------------------------------------

# The first key of the only path is a functor of 2^24 arguments, which does not fit the 2^20 positions of the stack limit; `magic`
# is set by hand (a program cannot start the enumeration of a destroyed trie), so the exit's release empties the trie.
@testset "trie_gen: a resource error releases the trie with ld (S13TRIEAG-57)" begin
    gd, ld = _t5_new()
    tr = LK.trie_create(_T5)
    big = LK.lookupFunctorDef(
        ld.functors, LK._atom_word!(ld, LK.mk_sym(_T5, :t5_big)), 1 << 24
    )
    top = LK.insert_child(tr, 1, big, ld)
    w = _t5_atom(ld, "t5_under_big")
    nid = LK.insert_child(tr, top, w, ld)
    LK.PL_unregister_atom(ld.atoms, w)
    tr.nodes[nid].value = LK.ATOM_trienode
    tr.nodes[nid].flags |= LK.TN_PRIMARY
    tr.value_count += 1
    tr.magic = LK.TRIE_CMAGIC
    key = LK.PL_new_term_ref(ld)
    ld.stacks_limit = 1 << 20
    @atomic ld.atoms_unregistering = LK.word(0)
    rc = LK.trie_gen_raw(
        ld, tr, 1, key, LK.term_t(0), LK.term_t(0), 0,
        LK.foreign_context{_T5}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    )
    @test rc == LK.FFALSE
    @test LK.PL_exception(ld, 0) != 0
    @test (@atomic tr.references) == 0
    @test _t5_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# ---- pl-tabling.c -------------------------------------------------------------------------------------------------------------

"A new atom whose only reference is for whoever is given it (the test keeps none)."
function _t5_loose(ld, name::String)
    w = _t5_atom(ld, name)
    LK.PL_unregister_atom(ld.atoms, w)
    return w
end

"An atom word that is never counted."
const _T5_STATIC = LK.consTagged(1, LK.TAG_ATOM | LK.STG_STATIC)

"A trie the database knows."
function _t5_trie(gd)
    tr = LK.trie_create(_T5)
    LK.trie_serial!(gd, tr)
    return tr
end

"A term reference holding the term `ret(A1, ..)` of the term references `av .. av+n-1`."
function _t5_ret(ld, av, n::Int)
    t = LK.PL_new_term_ref(ld)
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_T5, :ret)), n)
    @test LK.PL_cons_functor_v(ld, t, f, av)
    return t
end

"A new term reference holding `[]`."
function _t5_nil(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, t)
    return t
end

"An answer trie and its executing worklist (not added to the component's global worklist)."
function _t5_worklist(gd, ld)
    atrie = _t5_trie(gd)
    wl = LK.new_worklist(ld, atrie)
    wl.predicate = gd.procedures_trie_gen_compiled2.definition::LK.Definition{_T5}
    wl.executing = true
    return atrie, wl
end

# swipl at max_table_answer_size 1 with the action `fail`: `p(a, f(g(h(i(1)))))` is abstracted to `p(a, f(g(_)))` and gives no answer;
# a table that has the answer `p(a, f(g(_)))` when it comes loses that one. `trie_delete` does nothing for a node without a value
# (pl-trie.c:2674), so the node the lookup made stays in the trie and holds its atom; only the second call deletes.
@testset "tbl_add_answer_found: the answer size restraint deletes the abstracted answer with ld" begin
    gd, ld = _t5_new()
    atrie, wl = _t5_worklist(gd, ld)
    r = ld.tabling.restraint
    r.max_table_answer_size = 1
    r.max_table_answer_size_action = LK.mk_sym(_T5, :fail)
    w = _t5_atom(ld, "t5_oversize")
    av = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_atom(ld, av, LK._atom_value(ld, w))
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, t, 1)
    for name in (:i, :h, :g, :f)                    # t = name(t), ending with f(g(h(i(1))))
        f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_T5, name)), 1)
        u = LK.PL_new_term_ref(ld)
        @test LK.PL_cons_functor_v(ld, u, f, t)
        t = u
    end
    @test LK.PL_put_term(ld, av + 1, t)
    answer = _t5_ret(ld, av, 2)
    LK.PL_unregister_atom(ld.atoms, w)
    delays = _t5_nil(ld)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.tbl_add_answer(ld, wl, answer, delays) == 0
    @test atrie.value_count == 0
    @test _t5_refs(ld, w) == 1
    @test (@atomic ld.atoms_unregistering) == 0
    rc, nid = LK.trie_lookup_abstract(
        ld, atrie, 0, -(answer + 1), true, LK.size_abstract(2, 1), nothing
    )
    @test rc == LK.TRIE_ABSTRACTED
    @test LK.set_trie_value_word(gd, atrie, nid, LK.ATOM_trienode, ld)
    @test atrie.value_count == 1
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.tbl_add_answer(ld, wl, answer, delays) == 0
    @test atrie.value_count == 0
    @test _t5_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

# The limit is 0 answers, so the first answer trips it. `:bounded_rationality` calls the tabled `answer_count_restraint/0`, whose own
# answer trips the limit too: that inner answer is an argument of the `'$tbl_reset'/6` frame, no term reference. The restraint then finds no
# `reset/3`. `:error` raises the tripwire. Both errors are swipl's, `max_answers_for_subgoal` being 0. The new node has no value, so
# `trie_delete` leaves it (pl-trie.c:2674) and its atom with it.
const _T5_ACTIONS = (
    (:bounded_rationality, ("existence_error", 2), ("reset", 0)),
    (:error, ("resource_error", 1), ("tripwire", 2))
)

"The names and arities of the formal of the pending error and of its first argument."
function _t5_formal(ld)
    formal, a = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 1, LK.PL_exception(ld, 0), formal)
    @test LK._PL_get_arg(ld, 1, formal, a)
    return map((formal, a)) do t
        name, arity = LK.PL_get_name_arity(ld, t)
        (sym_text(name), arity)
    end
end

@testset "tbl_add_answer_found: the answer count restraint refuses the answer ($action)" for (
        action, formal, what
    ) in
                                                                                             _T5_ACTIONS

    gd, ld = _t5_new()
    atrie, wl = _t5_worklist(gd, ld)
    r = ld.tabling.restraint
    r.max_answers_for_subgoal = 0
    r.max_answers_for_subgoal_action = LK.mk_sym(_T5, action)
    w = _t5_atom(ld, "t5_too_many")
    av = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, av, LK._atom_value(ld, w))
    answer = _t5_ret(ld, av, 1)
    LK.PL_unregister_atom(ld.atoms, w)
    delays = _t5_nil(ld)
    @test LK.tbl_add_answer(ld, wl, answer, delays) == 0
    @test _t5_formal(ld) == (formal, what)
    @test atrie.value_count == 0
    @test _t5_refs(ld, w) == 1
end

# More than 10 leaves without a value below the moded root: the walk counts them as garbage and, with no worklist (monotonic
# tabling), prunes them.
@testset "update_subsuming_answers prunes the garbage nodes with ld" begin
    gd, ld = _t5_new()
    atrie = _t5_trie(gd)
    atrie.predicate = gd.procedures_trie_gen_compiled2.definition::LK.Definition{_T5}
    ws = map(1:11) do i
        w = _t5_atom(ld, "t5_garbage_$i")
        LK.insert_child(atrie, 1, w, ld)
        LK.PL_unregister_atom(ld.atoms, w)
        w
    end
    skel = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, skel, 1)
    margs = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, margs, 2)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.update_subsuming_answers(ld, nothing, atrie, 1, skel, margs, LK.term_t(0)) == 0
    @test all(w -> _t5_refs(ld, w) == 0, ws)
    @test (@atomic ld.atoms_unregistering) in ws
end

# The variant node has a value already: another thread installed its table first.
@testset "install_shared_table releases the losing table's symbol with ld" begin
    gd, ld = _t5_new()
    variants = _t5_trie(gd)
    nid = LK.insert_child(variants, 1, _T5_STATIC, ld)
    first_table = _t5_trie(gd)
    variants.nodes[nid].value = LK.triePtrValue(first_table)
    atrie = LK.trie_create(_T5)
    atrie.registry = gd.tries
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.install_shared_table(gd, variants, nid, atrie, ld) === first_table
    @test _t5_refs(ld, atrie.symbol) == 0
    @test (@atomic ld.atoms_unregistering) == atrie.symbol
end

# The pool of the IDG has no room: `idg_ensure_mono` fails after the index trie was made.
@testset "mono_index_build releases the index trie with ld when the IDG pool is full" begin
    gd, ld = _t5_new()
    answers = _t5_trie(gd)
    src = LK.idg_new(ld, answers)::LK.idg_node{_T5}
    ld.tabling.node_pool = LK.new_alloc_pool("table_space", 0)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test !LK.mono_index_build(ld, src)
    symbol = gd.tries[end].symbol
    @test src.mono === nothing
    @test _t5_refs(ld, symbol) == 0
    @test (@atomic ld.atoms_unregistering) == symbol
end

# The trie has a compiled clause already (an atom the test keeps), so only its nodes are discarded.
@testset "complete_answer_clause discards the nodes of a discardable table with ld" begin
    gd, ld = _t5_new()
    atrie = _t5_trie(gd)
    w = _t5_atom(ld, "t5_completed_key")
    LK.insert_child(atrie, 1, w, ld)
    LK.PL_unregister_atom(ld.atoms, w)
    cl = _t5_atom(ld, "t5_completed_clause")
    atrie.clause = cl
    atrie.flags |= LK.TRIE_COMPLETE | LK.TRIE_DISCARDABLE   # the clause of a table that is not complete is not asked for (pl-tabling.c:12292)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.complete_answer_clause(ld, atrie) == cl
    @test _t5_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

"""
An answer table with one answer keyed by a new atom, its worklist, and the answer conditional on `on` (a `delay`).
"""
function _t5_conditional(gd, ld, name::String, on)
    tr = _t5_trie(gd)
    w = _t5_atom(ld, name)
    nid = LK.insert_child(tr, 1, w, ld)
    LK.set_trie_value_word(gd, tr, nid, LK.MONO_INDEX_VALUE, ld)
    LK.PL_unregister_atom(ld.atoms, w)
    wl = LK.new_worklist(ld, tr)
    tr.worklist = wl
    wl.undefined = 1
    di = LK.delay_info(tr.serial, UInt32(0), [LK.delay_set(0, 1, UInt32(1))], [on])
    LK.set_node_delayinfo(gd, tr, nid, di)
    return tr, nid, w, wl
end

"A component whose only created worklist is `wl`."
function _t5_component(wl)
    scc = LK.tbl_component{_T5}()
    scc.created_worklists = LK.worklist_set{typeof(wl)}([wl])
    return scc
end

# `b` is conditional on `tnot(a)` and `a` has no answers, so `b` becomes unconditional; that makes `c`, conditional on
# `tnot(b)`, false.
@testset "simplify_component: a negative literal without answers runs the agenda with ld" begin
    gd, ld = _t5_new()
    a = _t5_trie(gd)
    wla = LK.new_worklist(ld, a)
    a.worklist = wla
    wla.negative = true
    wla.neg_delayed = true
    b, bnid, bw, wlb = _t5_conditional(gd, ld, "t5_neg_true", LK.delay(a.serial, 0))
    c, cnid, cw, _ = _t5_conditional(gd, ld, "t5_neg_false", LK.delay(b.serial, 0))
    push!(wla.delays, LK.delay(b.serial, bnid))
    push!(wlb.delays, LK.delay(c.serial, cnid))
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.simplify_component(ld, _t5_component(wla))
    @test _t5_refs(ld, bw) == 1
    # 11.0.4: remove_conditional_answer calls trie_delete(.., false) (pl-tabling.c:2140): the node is not pruned, its atom stays
    @test _t5_refs(ld, cw) == 1
    @test (@atomic ld.atoms_unregistering) == 0
end

# `a`'s answer is positive undefined in the list, but it has no value: it is false, and so is `b`'s, conditional on it.
@testset "simplify_component: a positive answer that is no longer conditional runs the agenda with ld" begin
    gd, ld = _t5_new()
    a = _t5_trie(gd)
    an = LK.insert_child(a, 1, _T5_STATIC, ld)
    wla = LK.new_worklist(ld, a)
    a.worklist = wla
    b, bnid, bw, _ = _t5_conditional(gd, ld, "t5_pos_false", LK.delay(a.serial, an))
    push!(wla.pos_undefined, LK.answer_ref(a.serial, an))
    push!(wla.delays, LK.delay(b.serial, bnid))
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.simplify_component(ld, _t5_component(wla))
    @test isempty(wla.pos_undefined)
    # 11.0.4: remove_conditional_answer calls trie_delete(.., false) (pl-tabling.c:2140): the node is not pruned, its atom stays
    @test _t5_refs(ld, bw) == 1
    @test (@atomic ld.atoms_unregistering) == 0
end

# An unconditional answer forced false: its value is removed, the node stays.
@testset "\$tbl_force_truth_value/3 deletes an unconditional answer with ld" begin
    gd, ld = _t5_new()
    tr = _t5_trie(gd)
    nid = LK.insert_child(tr, 1, _T5_STATIC, ld)
    v = _t5_atom(ld, "t5_forced_value")
    LK.set_trie_value_word(gd, tr, nid, v, ld)
    LK.PL_unregister_atom(ld.atoms, v)
    proc = LK.PL_predicate(ld, "\$tbl_force_truth_value", 3, "system")
    h = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_put_pointer(ld, h, LK.answer_ref(tr.serial, nid))
    @test LK.PL_put_atom(ld, h + 1, LK.mk_sym(_T5, Symbol("false")))
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    @test _t5_refs(ld, v) == 0
    @test (@atomic ld.atoms_unregistering) == v
end
