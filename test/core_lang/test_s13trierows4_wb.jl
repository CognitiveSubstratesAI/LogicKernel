# ORIGINAL: S13TRIEROWS4 — white-box rows for more sites that hand `ld` to the trie atom releases (pl-atom.c `unregister_atom`: with
# an LD the atom whose count reaches 0 is recorded in `LD->atoms.unregistering`): pl-tabling.c `mono_index_build`,
# `free_mdep_chain`, the simplification agenda, `$tbl_force_truth_value/3`, the transaction's table trail, and `trie_gen_compiled/2`
# (pl-wam.jl). swipl shows no such field, so the expected values are read from the C text at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — atom releases of tables and tries: src/pl-tabling.jl, src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _s4_new(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    return gd, LK.PL_local_data{T}(gd)
end

"The references of the atom of the word `w`, without the mark."
function _s4_refs(ld, w)
    p = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    return (@atomic p.references) & ~LK.ATOM_MARKED_REFERENCE
end

"The word of a new atom named `name`, registered once."
function _s4_atom(ld::LK.PL_local_data{T}, name::String) where {T}
    a = LK.PL_new_atom(ld, Vector{UInt8}(codeunits(name)))
    w = LK._atom_word!(ld, a)
    @test LK.indexAtom(w) >= ld.atoms.builtin
    return w
end

"A trie in `gd.tries` with a valued child of the root keyed by a new atom; the node holds the only reference of the atom."
function _s4_node(gd, ld::LK.PL_local_data{T}, name::String) where {T}
    tr = LK.trie_create(T)
    LK.trie_serial!(gd, tr)
    w = _s4_atom(ld, name)
    nid = LK.insert_child(tr, 1, w, ld)
    LK.set_trie_value_word(gd, tr, nid, LK.MONO_INDEX_VALUE, ld)
    LK.PL_unregister_atom(ld.atoms, w)
    @test _s4_refs(ld, w) == 1
    return tr, nid, w
end

"A term reference holding the integer 1: a dependency that is no compound."
function _s4_dep(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, t, 1)
    return t
end

@testset "mono_index_build releases the index trie with ld when a dependency cannot be indexed" begin
    gd, ld = _s4_new(_TT)
    answers = LK.trie_create(_TT)
    LK.trie_serial!(gd, answers)
    panswers = LK.trie_create(_TT)
    LK.trie_serial!(gd, panswers)
    src = LK.idg_new(ld, answers)::LK.idg_node{_TT}
    parent = LK.idg_new(ld, panswers)::LK.idg_node{_TT}
    LK.PL_open_foreign_frame(ld)
    mdep = LK.new_mdep(ld, _s4_dep(ld), src)
    deps = IdDict{LK.idg_node{_TT}, LK.IdgMdep{_TT}}(parent => mdep)
    src.mono = LK.idg_mono{_TT, LK.idg_node{_TT}}(deps, 0, nothing)
    @atomic ld.atoms_unregistering = LK.word(0)
    @test !LK.mono_index_build(ld, src)                 # mono_index_key: the dependency has no argument 1
    symbol = gd.tries[end].symbol
    @test src.mono.index == 0
    @test _s4_refs(ld, symbol) == 0
    @test (@atomic ld.atoms_unregistering) == symbol
end

@testset "free_mdep_chain deletes the index node with ld" begin
    gd, ld = _s4_new(_TT)
    answers = LK.trie_create(_TT)
    LK.trie_serial!(gd, answers)
    src = LK.idg_new(ld, answers)::LK.idg_node{_TT}
    index, nid, w = _s4_node(gd, ld, "s4_index_key")
    LK.PL_open_foreign_frame(ld)
    mdep = LK.new_mdep(ld, _s4_dep(ld), src)
    mdep.index_node = nid
    src.mono = LK.idg_mono{_TT, LK.idg_node{_TT}}(
        nothing, index.serial, Dict{Int, LK.IdgMdep{_TT}}(nid => mdep)
    )
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.free_mdep_chain(ld, src, mdep)
    @test isempty(src.mono.index_deps)
    @test _s4_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

"""
An answer table with one answer keyed by a new atom, its worklist, and the answer conditional on `on` (a `delay`).
"""
function _s4_answer(gd, ld, name::String, on)
    tr, nid, w = _s4_node(gd, ld, name)
    wl = LK.new_worklist(ld, tr)
    tr.worklist = wl
    wl.undefined = 1
    @test wl.table == tr.serial
    o = on === nothing ? LK.delay(0, 0) : on
    di = LK.delay_info(tr.serial, UInt32(0), [LK.delay_set(0, 1, UInt32(1))], [o])
    LK.set_node_delayinfo(gd, tr, nid, di)
    return tr, nid, w, wl
end

@testset "simplify_answer: the agenda removes a conditional answer with ld" begin
    gd, ld = _s4_new(_TT)
    a = LK.trie_create(_TT)
    LK.trie_serial!(gd, a)
    wla = LK.new_worklist(ld, a)
    a.worklist = wla
    b, nid, w, _ = _s4_answer(gd, ld, "s4_simplified", LK.delay(a.serial, 2))
    push!(wla.delays, LK.delay(b.serial, nid))
    @atomic ld.atoms_unregistering = LK.word(0)
    @test LK.simplify_answer(ld, wla, 2, false)         # answer 2 of `a` is false
    @test isempty(wla.delays)
    @test _s4_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

"Call `'\$tbl_force_truth_value'(AnswerNode, false, Count)`; `(succeeded, Count)`."
function _s4_force(gd, ld, node::Int)
    proc = LK.PL_predicate(ld, "\$tbl_force_truth_value", 3, "system")
    LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_put_integer(ld, h, node)
    @test LK.PL_put_atom(ld, h + 1, LK.mk_sym(_TT, Symbol("false")))
    @atomic ld.atoms_unregistering = LK.word(0)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    return rc, LK.PL_get_integer(ld, h + 2)
end

@testset "\$tbl_force_truth_value/3 removes the answer with ld" begin
    gd, ld = _s4_new(_TT)
    b, nid, w, _ = _s4_answer(gd, ld, "s4_forced", nothing)
    rc, count = _s4_force(gd, ld, LK.answer_ref(b.serial, nid))
    @test rc
    @test count == 1
    @test _s4_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "\$tbl_force_truth_value/3 propagates the removal with ld" begin
    gd, ld = _s4_new(_TT)
    b, nid, w, wlb = _s4_answer(gd, ld, "s4_forced_first", nothing)
    c, cnid, cw, _ = _s4_answer(gd, ld, "s4_forced_next", LK.delay(b.serial, nid))
    push!(wlb.delays, LK.delay(c.serial, cnid))
    rc, count = _s4_force(gd, ld, LK.answer_ref(b.serial, nid))
    @test rc
    @test count == 2
    @test _s4_refs(ld, w) == 0
    @test _s4_refs(ld, cw) == 0
    @test (@atomic ld.atoms_unregistering) == cw                  # the propagated answer goes last
end

@testset "transaction commit and rollback free the table trail with ld" begin
    for (name, op) in (
        ("s4_commit", LK.transaction_commit_tables),
        ("s4_rollback", LK.transaction_rollback_tables)
    )
        gd, ld = _s4_new(_TT)
        w = _s4_atom(ld, name)
        LK.tt_trail(ld).tables[w] = 0                   # names no trie: rollback skips it
        @atomic ld.atoms_unregistering = LK.word(0)
        @test op(ld)
        @test ld.transaction.table_trail === nothing
        @test _s4_refs(ld, w) == 0
        @test (@atomic ld.atoms_unregistering) == w
    end
end

const _S4_MERGED = Ref{LK.word}(0)

# an enclosing transaction with a trail that holds nothing
function _s4_trail_make(
    ld::LK.PL_local_data{T}, t0::LK.term_t, ac::Int, ctx::LK.control_t{T}
)::LK.foreign_t where {T}
    LK.tt_trail(ld)
    return LK.FTRUE
end

# the nested transaction's trail: one symbol whose only reference is the trail's
function _s4_trail_add(
    ld::LK.PL_local_data{T}, t0::LK.term_t, ac::Int, ctx::LK.control_t{T}
)::LK.foreign_t where {T}
    w = _s4_atom(ld, "s4_merged")
    _S4_MERGED[] = w
    LK.tt_trail(ld).tables[w] = 0
    @atomic ld.atoms_unregistering = LK.word(0)
    return LK.FTRUE
end

const _S4_PROGRAM = raw"""
c_tx(x) :- transaction((s4_trail_make, transaction(s4_trail_add))).
c_ins(T) :- trie_insert(T, x).
c_gen(T) :- trie_gen_compiled(T, _), !.
"""

function _s4_program()
    gd, ld = _s4_new(_TT)
    ext = (
        LK.PL_extension("s4_trail_make", 0, _s4_trail_make, LK.PL_FA_VARARGS),
        LK.PL_extension("s4_trail_add", 0, _s4_trail_add, LK.PL_FA_VARARGS)
    )
    LK.PL_register_extensions(gd, ld, ext, 900)
    f = joinpath(mktempdir(), "s4_rows.pl")
    write(f, _S4_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

"Run `name` of user with the atom of the word `w`."
function _s4_call(gd, ld, name::String, w::LK.word)
    proc = LK.PL_predicate(ld, name, 1, "user")
    LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, h, LK._atom_value(ld, w))
    return LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
end

@testset "a nested transaction's commit merges the table trails with ld" begin
    gd, ld = _s4_program()
    proc = LK.PL_predicate(ld, "c_tx", 1, "user")
    LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_refs(ld, 1)                      # unbound: the clause head binds it
    @test LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    w = _S4_MERGED[]
    @test _s4_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end

@testset "trie_gen_compiled/2 discards the nodes of a discardable trie with ld" begin
    gd, ld = _s4_program()
    tr = LK.trie_create(_TT)
    LK.trie_serial!(gd, tr)
    symbol = LK.trie_symbol(gd, tr)
    @test _s4_call(gd, ld, "c_ins", symbol)
    @test _s4_call(gd, ld, "c_gen", symbol)             # compiles the trie
    @test tr.clause != 0
    w = _s4_atom(ld, "s4_discarded_key")                # a node the compiled clause does not mention
    LK.insert_child(tr, 1, w, ld)
    LK.PL_unregister_atom(ld.atoms, w)
    @test _s4_refs(ld, w) == 1
    tr.flags |= LK.TRIE_DISCARDABLE
    @atomic ld.atoms_unregistering = LK.word(0)
    @test _s4_call(gd, ld, "c_gen", symbol)
    @test (tr.flags & LK.TRIE_DISCARDED) != 0
    @test _s4_refs(ld, w) == 0
    @test (@atomic ld.atoms_unregistering) == w
end
