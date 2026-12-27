# ORIGINAL: S13TAB9 — the ball kept over the discard of choice points (pl-wam.c dbg_discardChoicesAfter), and pl-tabling.c from C line 8853 to
# its end, where src differed from the pin 18168e629eab. The rows are true in swipl (10.1.20, each goal run with `swipl -q`) unless a testset says otherwise.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — balls and answers of every kind: src/pl-wam.jl, src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T9B = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A kernel with the program `text` loaded: `(gd, ld, load status)`."
function _t9b_load(text::String)
    f = joinpath(mktempdir(), "s13tab9.pl")
    write(f, text)
    gd = LK.PL_global_data{_T9B}()
    ld = LK.PL_local_data{_T9B}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    return gd, ld, st
end

"Whether the goal `name/0` of module user succeeds (an exception counts as no)."
function _t9b_holds(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_T9B, Symbol(name))), 0, LK.MODULE_user(gd))
    @assert proc !== nothing "$name/0 is not there"
    return LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, 0)
end

# The cleanup handler of a discarded frame raises and catches its own ball, which writes the exception bin.
const _T9B_BALL = raw"""
mem(X, [X|_]).
mem(X, [_|T]) :- mem(X, T).
ball(B, E) :- catch((setup_call_cleanup(true, mem(_, [1,2]), catch(throw(x), _, true)), throw(B)), E, true).
b1 :- ball(1.5, E), E == 1.5.
b2 :- atom_string(abc, S), ball(S, E), E == S.
b3 :- B is 7**40, ball(B, E), E == B.
b4 :- ball(f(1.5, _), E), E = f(X, _), X == 1.5.
"""

@testset "S13TAB9: a pending ball outlives a handler that raises and catches its own (pl-wam.c dbg_discardChoicesAfter)" begin
    gd, ld, st = _t9b_load(_T9B_BALL)
    @test st === :ok
    @test [_t9b_holds(gd, ld, "b$i") for i in 1:4] == [true, true, true, true]
end

# The same with a handler whose own ball is a STORED value (a string, a float, a big integer): its unwinding writes the side value of the
# exception bin, which the pending ball's word names. o4: two handlers; o5: the handler calls catch/3 around a goal that leaves a choice point.
const _T9B_OWN = raw"""
mem(X, [X|_]).
mem(X, [_|T]) :- mem(X, T).
own(O) :- catch(throw(O), _, true).
own2(O) :- catch((mem(_, [1,2]), throw(O)), _, true).
ball(B, O, E) :- catch((setup_call_cleanup(true, mem(_, [1,2]), own(O)), throw(B)), E, true).
o1 :- atom_string(own, O), ball(1.5, O, E), E == 1.5.
o2 :- atom_string(abc, S), ball(S, 2.5, E), E == S.
o3 :- B is 7**40, O is 3**50, ball(B, O, E), E == B.
o4 :- atom_string(own, O), catch((setup_call_cleanup(true, mem(_, [1,2]), own(O)), setup_call_cleanup(true, mem(_, [1,2]), own(2.5)), throw(1.5)), E, true),
      E == 1.5.
o5 :- atom_string(own, O), catch((setup_call_cleanup(true, mem(_, [1,2]), own2(O)), throw(1.5)), E, true), E == 1.5.
"""

@testset "S13TAB9: a pending ball outlives a handler whose own ball is a stored value (pl-wam.c dbg_discardChoicesAfter)" begin
    gd, ld, st = _t9b_load(_T9B_OWN)
    @test st === :ok
    @test [_t9b_holds(gd, ld, "o$i") for i in 1:5] == [true, true, true, true, true]
end

# A table that is up to date (count 0) and hears that a table it uses did not change: the count goes below zero, which an `unsigned` wraps.
const _T9B_COUNT = raw"""
:- dynamic d/1 as incremental.
:- table (p/1, q/1) as incremental.
d(1).
p(X) :- d(X), X > 0.
q(X) :- p(X).
tr(G, T) :- '$tbl_variant_table'(VT), trie_gen(VT, user:G, T), !.
c1 :- forall(q(_), true), assertz(d(-1)), tr(q(_), Q), '$idg_falsecount'(Q, 1), '$idg_set_falsecount'(Q, 0).
c2 :- tr(q(_), Q), forall(p(_), true), '$idg_falsecount'(Q, F), F =:= 4294967295.
c3 :- findall(X, q(X), L), L == [1], tr(q(_), Q), '$idg_falsecount'(Q, 0).
c4 :- assertz(d(-2)), tr(q(_), Q), '$idg_falsecount'(Q, 1).
"""

@testset "S13TAB9: the falsecount is unsigned and may go below zero (pl-tabling.c idg_changed_loop, note (***))" begin
    gd, ld, st = _t9b_load(_T9B_COUNT)
    @test st === :ok
    @test [_t9b_holds(gd, ld, "c$i") for i in 1:4] == [true, true, true, true]
end

# The next testset looks at state swipl does not show: the expected values are read from the C text.
"The table properties of the tabled predicate `name/0`, and its definition."
function _t9b_def(gd, name::String)
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_T9B, Symbol(name))), 0, LK.MODULE_user(gd))
    def = proc.definition
    return def.tabling::LK.table_props, def
end

@testset "S13TAB9: the fast path of S_TABLED without stack space and without a frame (pl-tabling.c tbl_complete_answer_clause)" begin
    gd, ld, st = _t9b_load(":- table (t0/0, t1/0).\nt0.\nt1.\n")
    @test st === :ok
    # no room on the trail: `if ( hasStackSpace(arity+1, arity) )` is false, so the predicate gets no start node id
    tp, def = _t9b_def(gd, "t0")
    @test tp.start_id == 0
    spare = ld.trail_spare
    ld.trail_spare = ld.trail_size + LK.STACK_NALLOC_SLACK - 1 - length(ld.trail)
    @test !LK.hasStackSpace(ld, 1, 0)
    try
        LK.tbl_complete_answer_clause(ld, def, 0)
    finally
        ld.trail_spare = spare
    end
    @test tp.start_id == 0
    @test LK.hasStackSpace(ld, 1, 0)
    @test LK.tbl_complete_answer_clause(ld, def, 0) == LK.word(0)
    @test tp.start_id != 0

    # `if ( !(fid = PL_open_foreign_frame()) ) return ATOM_error;`: no frame is given out while the atom collector runs
    _, def1 = _t9b_def(gd, "t1")
    variants = LK.variant_table_create(ld, false)
    active = ld.atoms_gc_active
    ld.atoms_gc_active = true
    r = try
        LK.complete_answer_clause_term(ld, def1, 0, variants)
    finally
        ld.atoms_gc_active = active
    end
    @test r == LK._atom_word!(ld, lk_sym(_T9B, :error))
    @test LK.complete_answer_clause_term(ld, def1, 0, variants) == LK.word(0)
end
