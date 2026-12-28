# ORIGINAL: the unit test of the small changes of pl-vmi.c in swipl-devel V10.1.21: I_CUT's short path, the marks discarded with a choice
# point, S_TRIE_GEN's refusal of a clause that is no trie clause. The first two change no answer (swipl 10.1.20 gives the answers of vm01);
# vm02 is read from the C of 10.1.21.
# test/core_lang/test_sync10121_vmi.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the clauses run in the virtual machine: src/pl-vmi.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _VL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _vl_new(text::String)
    gd = LK.PL_global_data{_VL}()
    ld = LK.PL_local_data{_VL}(gd)
    f = joinpath(mktempdir(), "vmi.pl")
    write(f, text)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("load failed")
    return gd, ld
end

"The outcome of `name/0`: `:yes`, `:no` or `:exception` (`:true` is the Boolean, no symbol)."
function _vl_run(gd, ld, name::Symbol)::Symbol
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_VL, name)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, LK.PL_new_term_refs(ld, 1))
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return if rc == LK.PL_S_EXCEPTION
        :exception
    elseif rc == LK.PL_S_FALSE
        :no
    else
        :yes
    end
end

@testset "vm01 a cut with the clause's own choice point only, and with a goal's choice point above it" begin
    gd, ld = _vl_new(
        """
n(1). n(2). n(3).
own(X, R) :- X > 0, !, R = pos.
own(_, neg).
goal(X) :- n(X), !.
goal(9).
two(X, Y) :- n(X), n(Y), Y > X, !.
two(8, 8).
bind(f(X), Y) :- X = 1, !, Y = X.
bind(_, none).
ok1 :- findall(R, own(1, R), [pos]), findall(R, own(-1, R), [neg]).
ok2 :- findall(X, goal(X), [1]).
ok3 :- findall(X-Y, two(X, Y), [1-2]).
ok4 :- findall(X-Y, ( n(X), bind(f(_), Y) ), [1-1, 2-1, 3-1]), findall(Y, bind(f(2), Y), [none]).
ok5 :- findall(X-Z, ( n(X), own(X, R), ( R = pos, Z = X ; Z = z ) ), L), L = [1-1, 1-z, 2-2, 2-z, 3-3, 3-z].
"""
    )
    for name in (:ok1, :ok2, :ok3, :ok4, :ok5)
        @test (name, _vl_run(gd, ld, name)) == (name, :yes)
    end
end

@testset "vm02 trie_gen_compiled/2 on the reference of a clause that is no trie clause is a type error" begin
    gd, ld = _vl_new(
        """
p(1).
bad :- nth_clause(p(_), 1, Ref), trie_gen_compiled(Ref, _).
formal :- nth_clause(p(_), 1, Ref), catch(trie_gen_compiled(Ref, _), error(E, _), true), E == type_error(trie_or_clause, Ref).
good :- trie_new(T), trie_insert(T, a), findall(X, trie_gen_compiled(T, X), [a]).
"""
    )
    @test _vl_run(gd, ld, :bad) === :exception
    @test _vl_run(gd, ld, :formal) === :yes
    @test _vl_run(gd, ld, :good) === :yes
end

# S13R1110L: the choice point above the cutting frame is not its own but a goal's, the only one there; the cut must still end the
# goal (pl-vmi.c I_CUT: `BFR->frame == FR`): the access reference `clause/2` or `retract/1` holds on the predicate is given back.
@testset "vm01b a cut ends the only choice point of a goal: its reference on the predicate is given back" begin
    gd, ld = _vl_new("""
    :- dynamic d/1.
    d(1). d(2). d(3).
    cl :- clause(d(_), true), !.
    re :- retract(d(_)), !.
    """)
    for name in (:cl, :re)
        before = @atomic ld.predicate_references.top
        @test _vl_run(gd, ld, name) === :yes
        @test (@atomic ld.predicate_references.top) == before
    end
end
