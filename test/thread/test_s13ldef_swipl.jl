# ORIGINAL: LK-ONLY — a thread that ends leaves the clauses of its thread-local predicates to the clause collector (S13LDEF; pl-wam.c
# `destroyLocalDefinition`, pl-proc.c `destroyDefinition`, `removeClausesPredicate`, `delayedDestroyDefinition`; swipl-devel 18168e629eab).
# test/thread/test_s13ldef_swipl.jl
# The shape of tests/thread/thr_local_1.pl in a loop, beside two threads that collect clauses; then two rows that pin ours.
# The 10.1.20 line's rows of the counts and of the thread that ends under the collector are not here: since 9ad989e1 the owner collects its own
# erased clauses (`localClauseGC`), so another thread's collector meets an instance only after `destroyDefinition` registered it.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-proc.jl, src/pl-wam.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _LDEF_PROGRAM = """
:- module(ldm, []).
:- thread_local f/1, l/1.
:- dynamic tk/1, sink/1.
row(X) :- sink(S), format(S, "~w~n", [X]).
clean :- assertz(tk(1)), garbage_collect_clauses.
tw(N) :- forall(between(0,N,X), assertz(f(X))), findall(X, retract(f(X)), L), numlist(0, N, L), forall(between(1,20,X), assertz(l(X))).
gw(N) :- forall(between(1,N,_), garbage_collect_clauses).
loop(Rounds, N) :-
    clean, clean, statistics(erased_clauses, E0), statistics(erased_clause_space, ES0),
    forall(between(1,Rounds,_), (
        findall(T, (member(G, [gw(40),tw(N),tw(N),gw(40),tw(N),tw(N)]), thread_create(G, T)), Ts),
        forall(member(T, Ts), (thread_join(T, S), (S == true -> true ; row(S)))))),
    clean, clean, statistics(erased_clauses, E), statistics(erased_clause_space, ES),
    DE is E - E0, DS is ES - ES0, row(loop(DE, DS)).
ev(A, _) :- row(ev(A)).
lis :-
    prolog_listen(l/1, ev), forall(between(1,2,I), (thread_create(assertz(l(I)), T), thread_join(T, S), row(S), clean, clean)),
    assertz(l(3)), row(end).
lref :-
    atom_concat(ldef_listener_, 17, A), '\$atom_references'(A, R0), prolog_listen(l/1, ev, [name(A)]), '\$atom_references'(A, R1),
    thread_create(assertz(l(1)), T), thread_join(T, _), clean, clean, '\$atom_references'(A, R2), D1 is R1-R0, D2 is R2-R0, row([D1,D2]).
pr(C, P) :- ( clause_property(C, P) -> row(P) ; row(no) ).
prop :-
    thread_self(M), thread_create((assertz(f(1), R), thread_send_message(M, r(R))), T), thread_join(T, _), thread_get_message(r(R)),
    pr(R, erased), pr(R, fact), pr(R, module(_)), pr(R, predicate(_)).
"""

# swipl's line: what the rounds leave behind (11.1.0 keeps 5 erased clauses of its own before the first round)
const _LDEF_ROWS = (
    ("loop(4,300)", 1, ["loop(0,0)"]),
)

"The lines `goal` writes in swipl."
function _ldef_swipl(goal::String)::Vector{String}
    return mktempdir() do d
        write(joinpath(d, "ldm.pl"), _LDEF_PROGRAM)
        g = "set_prolog_gc_thread(false), consult('$(joinpath(d, "ldm.pl"))'), assertz(ldm:sink(user_output)), ldm:($goal), halt"
        return split(
            read(pipeline(`swipl -q -f none -F none -g $g`; stdin=devnull), String), '\n';
            keepempty=false
        )
    end
end

"The lines `goal` writes here, on a new database whose collector runs in the calling thread."
function _ldef_lines(goal::String)::Vector{String}
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    try
        return mktempdir() do d
            write(joinpath(d, "ldm.pl"), _LDEF_PROGRAM)
            out = joinpath(d, "out")
            text = "set_prolog_gc_thread(false), consult('$(joinpath(d, "ldm.pl"))'), open('$out', write, S), assertz(ldm:sink(S)), ldm:($goal), close(S)"
            t = LK.PL_new_term_ref(ld)
            LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
                error("the goal is not read")
            ok = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, t, LK.PL_Q_PASS_EXCEPTION)
            lines = readlines(out)
            ok || push!(lines, "the goal failed or raised")
            return lines
        end
    finally
        LK.TLD_set_LD(nothing)
    end
end

@testset "S13LDEF: threads with thread-local clauses end beside two that collect" begin
    for (goal, from, expected) in _LDEF_ROWS
        _R_SWIPL && @test _ldef_swipl(goal)[from:end] == expected
        @test _ldef_lines(goal)[from:end] == expected
    end
end

# swipl gives no line to compare with in the next two rows: they pin ours.
@testset "S13LDEF: the listeners of the predicate outlive the thread's definition" begin
    @test _ldef_lines("lis") ==
        ["ev(assertz)", "true", "ev(assertz)", "true", "ev(assertz)", "end"]
    # the reference to the listener's name: made by prolog_listen/3, still there after the thread's end and two clause collections
    @test _ldef_lines("lref") == ["ev(assertz)", "[1,1]"]
end

@testset "S13LDEF: a clause of an ended thread has no module and no predicate" begin
    @test _ldef_lines("prop") == ["erased", "fact", "no", "no"]
end
