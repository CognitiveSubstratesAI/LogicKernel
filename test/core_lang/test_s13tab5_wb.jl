# ORIGINAL: S13TAB5 — the messages pl-tabling.c writes with `Sdprintf` (pin 18168e629eab) reach the error stream, word for word:
# :3914 free_worklist, :8090 idg_free_affected, :8110 idg_free_dependent, :10444 '$tbl_monotonic_add_answer'/2 and :12670
# untable_from_clause. The row of :10444 is swipl's own output (10.1.20, the same program: `Monotonic propagation to non-monotonic
# table??`, and the call fails); the others need a broken structure that no program can make, so the words are read from the C text.
# No row: :7013 put_delay_set (the call variant of a delay always has its table) and :9097 idg_changed_loop (two threads that
# re-evaluate one shared table).
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — worklists, IDG nodes and a consulted program: src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database and an engine whose error stream writes to the returned buffer."
function _t5_world()
    gd = LK.PL_global_data{_T5}()
    ld = LK.PL_local_data{_T5}(gd)
    ld.GD = gd
    errors = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, errors)
    return gd, ld, errors
end

"A fresh complete answer trie with its IDG node."
function _t5_node(ld)
    tr = LK.trie_create(_T5)
    tr.flags |= LK.TRIE_COMPLETE
    n = LK.idg_new(ld, tr)::LK.idg_node{_T5}
    tr.IDG = n
    return tr, n
end

@testset "S13TAB5: a worklist whose trie points at another one (pl-tabling.c free_worklist)" begin
    gd, ld, errors = _t5_world()
    tr, _ = _t5_node(ld)
    wl = LK.new_worklist(ld, tr)
    @test tr.worklist === wl
    wl2 = LK.new_worklist(ld, tr)
    @test tr.worklist === wl2
    LK.free_worklist(ld, wl)
    @test String(take!(errors)) == "Oops, worklist trie doesn't point back at me!\n"
    @test tr.worklist === wl2                            # not its own: left alone
    LK.free_worklist(ld, wl2)
    @test String(take!(errors)) == ""
    @test tr.worklist === nothing
end

@testset "S13TAB5: an IDG edge without its other half (pl-tabling.c idg_free_affected, idg_free_dependent)" begin
    gd, ld, errors = _t5_world()
    _, p = _t5_node(ld)
    _, c = _t5_node(ld)
    LK.idg_free_affected(p, (ld, c))
    @test String(take!(errors)) == "OOPS: idg_free_affected() failed to delete backlink\n"
    LK.idg_free_dependent(c, (ld, p))
    @test String(take!(errors)) == "OOPS: idg_free_dependent() failed to delete backlink\n"
    @test ld.tabling.dyn_orphan_events == 0
    # with both halves there nothing is written
    @test LK.idg_add_child(ld, p, c, 0, 0)
    LK.idg_free_affected(p, (ld, c))
    LK.idg_free_dependent(c, (ld, p))
    @test String(take!(errors)) == ""
end

const _T5_PROGRAM = raw"""
:- table t5p/1 as incremental.
:- dynamic t5d/1 as incremental.
:- dynamic t5r/1.
t5d(1).
t5p(X) :- t5d(X).
t5a :- t5p(_), !, current_table(user:t5p(_), T), '$tbl_monotonic_add_answer'(T, ret(2)).
t5a(R) :- t5a, !, R = yes.
t5a(no).
:- t5a(R), assertz(t5r(R)).
"""

@testset "S13TAB5: a monotonic answer for a table that is not monotonic; a clause that names no tabled predicate (pl-tabling.c)" begin
    gd, ld, errors = _t5_world()
    f = joinpath(mktempdir(), "s13tab5.pl")
    write(f, _T5_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    @test String(take!(errors)) == "Monotonic propagation to non-monotonic table??\n"
    clause(name, n) =
        LK.lookupProcedure(
            lk_sym(_T5, name), n, LK.MODULE_user(gd)
        ).definition.impl_clauses.first_clause
    r = clause(:t5r, 1)
    @test r !== nothing && r.next === nothing            # the directive ran to its end, once
    # `t5d(1)` starts with the integer, not with H_FUNCTOR
    @test LK.untable_from_clause(gd, ld, clause(:t5d, 1).clause) === nothing
    @test String(take!(errors)) ==
        "WARNING: untable_from_clause(): unexpected clause\n"
end

# swipl 10.1.20: '$tbl_propagate_start' answers 0, 1, 2 in turn, and after '$tbl_propagate_end'(5) it answers 5
const _T5_COUNT = raw"""
:- dynamic t5n/1.
:- '$tbl_propagate_start'(A), '$tbl_propagate_start'(B), '$tbl_propagate_start'(C),
   '$tbl_propagate_end'(5), '$tbl_propagate_start'(D), '$tbl_propagate_end'(0),
   ( [A,B,C,D] == [0,1,2,5] -> assertz(t5n(yes)) ; true ).
"""

@testset "S13TAB5: the propagation state is a count (pl-tabling.c \$tbl_propagate_start/1, \$tbl_propagate_end/1)" begin
    gd, ld, errors = _t5_world()
    f = joinpath(mktempdir(), "s13tab5_count.pl")
    write(f, _T5_COUNT)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    def = LK.lookupProcedure(lk_sym(_T5, :t5n), 1, LK.MODULE_user(gd)).definition
    @test def.impl_clauses.first_clause !== nothing
    @test ld.tabling.in_assert_propagation == 0
end

@testset "S13TAB5: the variant of a shared table in the dependency graph (pl-tabling.c sdg_unify_table)" begin
    gd, ld, _ = _t5_world()
    f = joinpath(mktempdir(), "s13tab5_sdg.pl")
    write(
        f,
        ":- table t5s/1 as shared.\n:- table t5l/1.\nt5s(1).\nt5l(1).\n:- t5s(_), t5l(_).\n"
    )
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    defs = [
        n => LK.lookupProcedure(lk_sym(_T5, n), 1, LK.MODULE_user(gd)).definition for
        n in (:t5s, :t5l)
    ]
    seen = Symbol[]
    for i in 1:length(gd.tries)
        tr = LK.trie_entry(gd.tries, i)
        (tr === nothing || tr.variant == 0) && continue
        for (name, def) in defs
            tr.predicate === def || continue
            @test ((tr.flags & LK.TRIE_ISSHARED) != 0) == (name === :t5s)
            wl = LK.new_worklist(ld, tr)
            wl.component = LK.new_component(ld)
            t, v = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
            @test LK.sdg_unify_table(ld, t, wl)
            @test LK._PL_get_arg(ld, 2, t, v)
            na = LK.PL_get_name_arity(ld, v)::Tuple
            if string(lk_name(na[1])) == ":"             # Module:Goal
                @test LK._PL_get_arg(ld, 2, v, v)
                na = LK.PL_get_name_arity(ld, v)::Tuple
            end
            @test (Symbol(lk_name(na[1])), na[2]) == (name, 1)
            push!(seen, name)
        end
    end
    @test sort(seen) == [:t5l, :t5s]
end
