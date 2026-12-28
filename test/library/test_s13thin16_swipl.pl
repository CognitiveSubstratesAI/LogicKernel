% The rows of test_s13thin16_swipl.jl: the standard order of two blobs of different types is the order in which their
% types were registered, and memfile.c, turtle.c and yaml4pl.c register theirs when the library is loaded. ONE program
% on both sides. The blobs are made in the reverse order, and the snapshot (snapshot.c registers no type) before
% all of them.
:- use_module(library(memfile)).
:- use_module(library(semweb/turtle)).
:- use_module(library(yaml)).
:- use_module(library(semweb/rdf_db)).

:- dynamic made/2.

make :- made(_, _), !.
make :-
    rdf_snapshot(S),
    open_null_stream(N),
    yaml:yaml_emitter_create(Y, N, []),
    open_string("", I),
    turtle:create_turtle_parser(P, I, []),
    new_memory_file(M),
    forall(member(K-B, [snapshot-S, yaml-Y, turtle-P, memfile-M]), assertz(made(K, B))).

order(K1, K2, L) :-
    make, made(K1, A), made(K2, B),
    compare(O, A, B), blob(A, TA), blob(B, TB),
    format(atom(L), "~q ~q ~q", [TA, O, TB]).

t(t01, L) :- order(memfile, turtle, L).
t(t02, L) :- order(memfile, yaml, L).
t(t03, L) :- order(turtle, yaml, L).
t(t04, L) :- order(memfile, snapshot, L).
t(t05, L) :- order(turtle, snapshot, L).
t(t06, L) :- order(yaml, snapshot, L).
t(t07, L) :- order(snapshot, yaml, L).
