/*  The part the stress programs share: a row's threads, started together, and their answers.

    ORIGINAL: LK-ONLY (S13STRESS), included by test_s13stress_swipl.pl and test/library/test_s13stresspkg_swipl.pl.
    s13_scale/1 makes a longer run with the same answers.
*/

:- use_module(library(lists)).
:- use_module(library(apply)).

:- dynamic s13_scale/1.
s13_scale(1).

s13_workers(4).

% s13_set_scale(+Scale, -Ok)
s13_set_scale(S, ok) :- retractall(s13_scale(_)), assertz(s13_scale(S)).

% steps(+Base, -Steps): the number of steps of a row at the present scale
steps(Base, Steps) :- s13_scale(S), Steps is Base*S.

s13_main :-
    forall(row(Name, _), ( t(Name, Line), writeln(Line) )).

% t(+Name, -Line): the row's answer as one atom `Name Answer`
t(Name, Line) :-
    row(Name, Goal),
    catch(( call(Goal, A) -> true ; A = failed ), E, A = raised(E)),
    format(atom(Line), '~w ~q', [Name, A]).

% hammer(+N, :Goal, -Results): call(Goal, I, R) in a thread for each I of 1..N, all let go together. A result is R, `failed`,
% error(Formal), or `timeout` for a thread that has not ended in time: two minutes after the one before it, longer in a longer run.
hammer(N, Goal, Results) :-
    message_queue_create(Q),
    numlist(1, N, Is),
    maplist(start(Q, Goal), Is, Ids),
    maplist(ready(Q), Is),
    forall(member(Id, Ids), thread_send_message(Id, s13_go)),
    collect(N, Q, Done),
    maplist(result_of(Done), Is, Results),
    (   memberchk(timeout, Results)
    ->  true
    ;   maplist(join, Ids),
        message_queue_destroy(Q)
    ).

start(Q, Goal, I, Id) :- thread_create(worker(Q, Goal, I), Id, []).

ready(Q, _) :- thread_get_message(Q, ready).

join(Id) :- thread_join(Id, _).

worker(Q, Goal, I) :-
    thread_send_message(Q, ready),
    thread_get_message(s13_go),
    catch(( call(Goal, I, R) -> true ; R = failed ), E, caught(E, R)),
    thread_send_message(Q, done(I, R)).

caught(error(F, _), R) :- !, R = error(F).
caught(E, thrown(E)).

collect(0, _, []) :- !.
collect(N, Q, [I-R|T]) :-
    s13_scale(S), Time is 120*S,
    thread_get_message(Q, done(I, R), [timeout(Time)]),
    !,
    N1 is N-1,
    collect(N1, Q, T).
collect(_, _, []).

result_of(Done, I, R) :- ( memberchk(I-R0, Done) -> R = R0 ; R = timeout ).

% hammer(+Goal, -Results): with the row's usual number of threads
hammer(Goal, Results) :- s13_workers(N), hammer(N, Goal, Results).

% beside(:Collect, +Times, :Goal, -Results): as hammer/2, and one more thread that calls Collect
beside(Collect, Times, Goal, Results) :-
    s13_workers(N),
    N1 is N+1,
    hammer(N1, beside_(N, Collect, Times, Goal), Results0),
    append(Results, [Last], Results0),
    ( Last == collected -> true ; throw(collector(Last)) ).

beside_(N, _, _, Goal, I, R) :- I =< N, !, call(Goal, I, R).
beside_(_, Collect, Times, _, _, collected) :- forall(between(1, Times, _), Collect).

% misses(+Low, +High, :Goal, -N): for how many X of Low..High call(Goal, X) does not hold
misses(L, H, Goal, N) :-
    findall(X, ( between(L, H, X), \+ call(Goal, X) ), Xs),
    length(Xs, N).

count(Templ, Goal, N) :- findall(Templ, Goal, L), length(L, N).

same([H|T]) :- forall(member(X, T), X == H).

yes(Goal, R) :- ( call(Goal) -> R = yes ; R = no ).

:- meta_predicate hammer(+, 2, -), hammer(2, -), beside(0, +, 2, -), misses(+, +, 1, -), count(?, 0, -), yes(0, -).
