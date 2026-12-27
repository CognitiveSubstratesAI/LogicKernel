# ORIGINAL: LK-ONLY — a thread that ends leaves the clauses of its thread-local predicates to the clause collector (S13LDEF; pl-wam.c
# `destroyLocalDefinition`, pl-proc.c `destroyDefinition`, `removeClausesPredicate`, `delayedDestroyDefinition`; swipl-devel 18168e629eab).
# test/thread/test_s13ldef_swipl.jl
# Rows 1 and 2 are swipl 10.1.20's lines of the same program (run there when a swipl is found, else the recorded text). Row 2 is the fault made
# certain: the collector stands between two clauses of the thread's definition, in a listener of the event `erase`, while the thread ends.
# Row 3 is the shape of tests/thread/thr_local_1.pl in a loop. Rows 4 and 5 have no line of swipl's: each says why.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-proc.jl, src/pl-wam.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _LDEF_PROGRAM = """
:- module(ldm, []).
:- thread_local f/1, g/2, h/1, l/1.
:- dynamic tk/1, seen/1, sink/1.
row(X) :- sink(S), format(S, "~w~n", [X]).
st([C,E,ES,S]) :- statistics(codes, C), statistics(erased_clauses, E), statistics(erased_clause_space, ES), module_property(ldm, size(S)).
df([], [], []).
df([A|As], [B|Bs], [D|Ds]) :- D is B-A, df(As, Bs, Ds).
clean :- assertz(tk(1)), garbage_collect_clauses.
as(N) :- forall(between(1,N,I), assertz(f(I))), forall(between(1,3,I), assertz((g(I,Y) :- Y=I))).
wk(M, N, R) :- as(N), forall(between(1,R,I), retract(f(I))), thread_send_message(M, up), thread_get_message(go).
run(N, R) :-
    thread_self(M), clean, clean, st(S0), thread_create(wk(M,N,R), T), thread_get_message(up), st(S1),
    thread_send_message(T, go), thread_join(T, _), st(S2), garbage_collect_clauses, st(S3), clean, st(S4),
    df(S0, S1, D1), df(S0, S2, D2), df(S0, S3, D3), df(S0, S4, D4), row(N/R-[D1,D2,D3,D4]).
er(T, _) :- seen(T), !.
er(T, _) :- assertz(seen(T)), thread_send_message(T, go), thread_join(T, S), row(S).
hw(M) :-
    forall(between(1,6,I), assertz(h(I))), forall(between(1,3,I), retract(h(I))), thread_send_message(M, up), thread_get_message(go).
er2([_,E,ES,_], [E,ES]).
hold :-
    thread_self(M), clean, clean, st(S0), thread_create(hw(M), T), thread_get_message(up), assertz(tk(1)), prolog_listen(erase, er(T)),
    garbage_collect_clauses, prolog_unlisten(erase, er(T)), st(S1), clean, st(S2), df(S0, S1, D1), df(S0, S2, D2),
    er2(D1, E1), er2(D2, E2), row([E1,E2]).
tw(N) :- forall(between(0,N,X), assertz(f(X))), findall(X, retract(f(X)), L), numlist(0, N, L), forall(between(1,20,X), assertz(l(X))).
gw(N) :- forall(between(1,N,_), garbage_collect_clauses).
loop(Rounds, N) :-
    forall(between(1,Rounds,_), (
        findall(T, (member(G, [gw(40),tw(N),tw(N),gw(40),tw(N),tw(N)]), thread_create(G, T)), Ts),
        forall(member(T, Ts), (thread_join(T, S), (S == true -> true ; row(S)))))),
    clean, clean, statistics(erased_clauses, E), statistics(erased_clause_space, ES), row(loop(E, ES)).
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

# swipl 10.1.20's lines; the first run of a program is not compared: it creates the predicates' own data
const _LDEF_ROWS = (
    (
        "run(5,0), run(5,0), run(5,2), run(0,0), run(100,100), run(100,30)", 2,
        [
            "5/0-[[36,0,0,0],[36,8,992,0],[15,5,560,0],[3,0,0,112]]",
            "5/2-[[36,2,224,0],[36,8,992,0],[9,3,336,0],[3,0,0,112]]",
            "0/0-[[21,0,0,0],[21,3,432,0],[21,3,432,0],[3,0,0,112]]",
            "100/100-[[321,100,11200,0],[321,103,11632,0],[0,0,0,0],[3,0,0,112]]",
            "100/30-[[321,30,3360,0],[321,103,11632,0],[210,70,7840,0],[3,0,0,112]]"
        ]
    ),
    ("hold, hold", 1, ["true", "[[3,336],[0,0]]", "true", "[[3,336],[0,0]]"]),
    ("loop(4,300)", 1, ["loop(0,0)"])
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

@testset "S13LDEF: the counts at a thread's end and after clause GC; the thread ends under the collector; a loop" begin
    for (goal, from, expected) in _LDEF_ROWS
        _R_SWIPL && @test _ldef_swipl(goal)[from:end] == expected
        @test _ldef_lines(goal)[from:end] == expected
    end
end

# No line of swipl's: it ends with a signal in both rows.
@testset "S13LDEF: the listeners of the predicate outlive the thread's definition" begin
    @test _ldef_lines("lis") ==
        ["ev(assertz)", "true", "ev(assertz)", "true", "ev(assertz)", "end"]
    # the reference to the listener's name: made by prolog_listen/3, still there after the thread's end and two clause collections
    @test _ldef_lines("lref") == ["ev(assertz)", "[1,1]"]
end

@testset "S13LDEF: a clause of an ended thread has no module and no predicate" begin
    @test _ldef_lines("prop") == ["erased", "fact", "no", "no"]
end
