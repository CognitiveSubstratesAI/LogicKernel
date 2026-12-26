# ORIGINAL: S13AGM6 — white-box test of the atom GC's port-only holders, on every term type:
#   * sdg_init (pl-tabling.c): a static that holds an atom keeps the reference of its PL_new_atom;
#   * the parser's term stack (pl-read.c): its entries are term references, which markAtomsOnLocalStack reaches.
#   * pushVolatileAtom at its upstream call sites: the instructions, the copies, a trie's keys, a table's clause.
# A reference count and a mark bit are no answer of swipl, so the expected values are read from the C code at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom GC's port-only holders: src/pl-tabling.jl, src/pl-read.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_m6_ld() = LK.PL_local_data{_M6}(LK.PL_global_data{_M6}())
"The word of the atom `name`, no reference taken."
_m6_word(ld, name::String) = LK._atom_word!(ld, LK.mk_sym(_M6, Symbol(name)))
_m6_ap(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
_m6_refs(ld, w) = Int(LK.ATOM_REF_COUNT(@atomic _m6_ap(ld, w).references))

"Whether `markAtomsOnStacks` marks the atom of the word `w`; the volatile atom is taken away first."
function _m6_marked(ld, w)::Bool
    @atomic ld.atoms_unregistering = LK.word(0)
    LK.unmarkAtoms(ld.atoms)
    @test LK.markAtomsOnStacks(ld) === nothing
    return LK.ATOM_IS_MARKED(@atomic _m6_ap(ld, w).references)
end

"A read data on a string stream over `text`."
function _m6_rd(ld, text::String)
    bytes = Vector{UInt8}(codeunits(text))
    s = LK.Sopen_string(bytes, length(bytes), "r")
    s.encoding = LK.ENC_UTF8
    return LK.init_read_data(LK._query_gd(ld), ld, s)
end

"Push the word `w` on the term stack of `rd`, as `complex_term` and `simple_term` do."
function _m6_push!(rd, w)::Int
    h = LK.alloc_term(rd)
    LK._setHandle_w!(h, w, rd)
    return h
end

@testset "sdg_init: each PL_new_atom keeps its reference (pl-tabling.c:9583-9598)" begin
    ld = _m6_ld()
    names = [LK.SDG_ATOM_NAMES..., "scc", "table", "edge"]
    words = [_m6_word(ld, n) for n in names]
    before = [_m6_refs(ld, w) for w in words]
    st = LK.sdg_statics()
    LK.sdg_init(ld, st)
    @test st.atoms == words[1:6]
    counted = 0
    for (i, w) in enumerate(words)
        if LK.indexAtom(w) < ld.atoms.builtin
            @test _m6_refs(ld, w) == before[i]                  # a built-in atom is not counted
        else
            # the static's own reference; the name of a new functor has the functor's too (lookupFunctorDef: PL_register_atom)
            @test _m6_refs(ld, w) == before[i] + (i <= 6 ? 1 : 2)
            counted += 1
        end
    end
    @test counted > 0
    after = [_m6_refs(ld, w) for w in words]
    LK.sdg_init(ld, st)                                         # filled: nothing is counted again
    @test [_m6_refs(ld, w) for w in words] == after
end

@testset "the parser's term stack is marked (pl-read.c alloc_term: PL_new_term_ref)" begin
    ld = _m6_ld()
    w = _m6_word(ld, "m6_read_atom")
    @test LK.indexAtom(w) >= ld.atoms.builtin
    @test !_m6_marked(ld, w)
    rd = _m6_rd(ld, "x.")
    @test !_m6_marked(ld, w)
    _m6_push!(rd, w)
    @test _m6_marked(ld, w)
    v = _m6_word(ld, "m6_read_atom_2")
    _m6_push!(rd, v)                                            # the last entry too
    @test _m6_marked(ld, v) && _m6_marked(ld, w)
    @test [ld.slots[t + 1] for t in rd.term_stack.terms] == [w, v]      # the entries are term references: cells of the local stack
end

@testset "the parser's term stack: a read within a read, a read left without free_read_data" begin
    ld = _m6_ld()
    outer, inner, next = [_m6_word(ld, "m6_$(n)") for n in ("outer", "inner", "next")]
    rd1 = _m6_rd(ld, "x.")
    _m6_push!(rd1, outer)
    fid = LK.PL_open_foreign_frame(ld)
    rd2 = _m6_rd(ld, "y.")
    _m6_push!(rd2, inner)
    @test _m6_marked(ld, outer) && _m6_marked(ld, inner)        # both reads run
    LK.PL_discard_foreign_frame(ld, fid)                        # the inner read ends by an error: nobody frees its read data
    fid = LK.PL_open_foreign_frame(ld)
    rd3 = _m6_rd(ld, "z.")                                      # its term references are the ended read's
    _m6_push!(rd3, next)
    @test _m6_marked(ld, outer) && _m6_marked(ld, next)
    @test !_m6_marked(ld, inner)
    LK.PL_discard_foreign_frame(ld, fid)
end

# pushVolatileAtom: with `gc_active` set and no collection running, the only marks are those of the atoms an engine puts on its stacks.
# Each goal runs once before (a table is made, a value is stored), so the atom's name is not looked up while the marks are read.
const _M6_PROGRAM = raw"""
:- table m6_tab/1.
:- table m6_sh/1 as shared.
m6_tab(m6_a_tab1).
m6_tab(m6_a_tab2).
m6_sh(m6_a_sh1).
m6_sh(m6_a_sh2).
m6_h(m6_a_head).
m6_q(_).
m6_none :- m6_q(_), true.
m6_head :- m6_h(_), true.
m6_body :- m6_q(m6_a_body), true.
m6_last(_) :- m6_q(m6_a_last).
m6_lco :- m6_last(_), true.
m6_table :- m6_tab(_), true.
m6_shared :- m6_sh(_), true.
m6_set :-
    nb_setval(m6_k_term, f(m6_a_copy, _)),
    nb_setval(m6_k_atom, m6_a_atom),
    '$fast_record'(f(m6_a_fast, _), R), nb_setval(m6_k_fast, R),
    trie_new(T), trie_insert(T, f(m6_a_trie)), nb_setval(m6_k_trie, T).
m6_copy :- nb_getval(m6_k_term, X), copy_term(X, _), true.
m6_copya :- nb_getval(m6_k_atom, X), copy_term_nat(X, _), true.
m6_fast :- nb_getval(m6_k_fast, R), '$fast_recorded'(R, _), true.
m6_trie :- nb_getval(m6_k_trie, T), trie_gen(T, _), true.
"""

"Whether the goal `name`/0 is true in `user`."
function _m6_call(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_M6, Symbol(name))), 0, LK.MODULE_user(gd)
    )
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_ref(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

const _M6_ATOMS = [
    "m6_a_$(n)" for n in (
        "head", "body", "last", "tab1", "tab2", "sh1", "sh2", "copy", "atom", "fast", "trie"
    )
]

@testset "pushVolatileAtom: an atom put on the stacks is marked while a collection runs" begin
    gd = LK.PL_global_data{_M6}()
    ld = LK.PL_local_data{_M6}(gd)
    f = joinpath(realpath(mktempdir()), "agm6.pl")
    write(f, _M6_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    words = [_m6_word(ld, n) for n in _M6_ATOMS]
    @test _m6_call(gd, ld, "m6_set")

    # (the goal, the atoms of which at least one is marked: a table's answers have no order)
    rows = [
        ("m6_none", String[]),
        ("m6_head", ["m6_a_head"]),                             # H_ATOM
        ("m6_body", ["m6_a_body"]),                             # B_ATOM
        ("m6_lco", ["m6_a_last"]),                              # L_ATOM
        ("m6_table", ["m6_a_tab1", "m6_a_tab2"]),               # T_ATOM
        ("m6_shared", ["m6_a_sh1", "m6_a_sh2"]),                # T_ATOM
        ("m6_copy", ["m6_a_copy"]),                             # copy_term
        ("m6_copya", ["m6_a_atom"]),                            # do_copy_term (copy_term/2 only unifies an atomic term, pl-copyterm.c:1095)
        ("m6_fast", ["m6_a_fast"]),                             # put_fastheap
        ("m6_trie", ["m6_a_trie"])                              # unify_key
    ]
    for (goal, expected) in rows
        @test (goal, _m6_call(gd, ld, goal)) == (goal, true)
        LK.unmarkAtoms(ld.atoms)
        @atomic ld.atoms.gc_active = true
        ok = try
            _m6_call(gd, ld, goal)
        finally
            @atomic ld.atoms.gc_active = false
        end
        @test (goal, ok) == (goal, true)
        marked = [
            n for (n, w) in zip(_M6_ATOMS, words) if
            LK.ATOM_IS_MARKED(@atomic _m6_ap(ld, w).references)
        ]
        @test (goal, issubset(marked, expected)) == (goal, true)
        @test (goal, isempty(marked)) == (goal, isempty(expected))
    end
    LK.unmarkAtoms(ld.atoms)

    # the clause of a complete shared table (pl-tabling.c:12059, :12305)
    vt = gd.tries[gd.tabling_variant_table]
    shared = [LK.value_trie(gd, node.value) for node in vt.nodes if node.value != 0]
    @test length(shared) == 1
    for t in shared
        @test (t.flags & LK.TRIE_ISSHARED) != 0 && (t.flags & LK.TRIE_COMPLETE) != 0
        @test t.clause != 0
        @atomic ld.atoms_unregistering = LK.word(0)
        @test LK.complete_answer_clause(ld, t) == t.clause
        @test (@atomic ld.atoms_unregistering) == t.clause
        @atomic ld.atoms_unregistering = LK.word(0)
        clref = Ref(LK.word(0))
        @test LK.claim_answer_table(ld, t, 0, clref)
        @test clref[] == t.clause
        @test (@atomic ld.atoms_unregistering) == t.clause
    end
end
