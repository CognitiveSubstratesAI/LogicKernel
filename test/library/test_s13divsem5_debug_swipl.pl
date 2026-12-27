% ORIGINAL: the debug messages of the literal maps of packages/semweb/atom_map.c (S13DIVSEM5): every row writes to
% the error stream. Run by test_s13divsem5_debug_swipl.jl, and by swipl 10.1.12 for the .err file:
%   /usr/local/bin/swipl -q -f none -F none -g main -t halt test_s13divsem5_debug_swipl.pl </dev/null 2>FILE

:- use_module(library(semweb/rdf_db)).

:- dynamic map/1.

main :-
    forall(clause(t(Name), _), row(Name)).

row(Name) :-
    format(user_error, '== ~w~n', [Name]),
    (   catch(t(Name), E, true)
    ->  (   var(E)
        ->  R = true
        ;   R = E
        )
    ;   R = false
    ),
    rdf_debug(0),
    format(user_error, '-- ~q~n', [R]).

new(M) :- rdf_db:rdf_new_literal_map(M).
ins(M, From, To) :- rdf_db:rdf_insert_literal_map(M, From, To).
del(M, From) :- rdf_db:rdf_delete_literal_map(M, From).
del(M, From, To) :- rdf_db:rdf_delete_literal_map(M, From, To).

% level 2: a node is released
t(del_atom) :-
    new(M), ins(M, key, v1),
    rdf_debug(2),
    del(M, key).
t(del_int) :-
    new(M), ins(M, -42, 7),
    rdf_debug(2),
    del(M, -42).
t(del_last_value) :-
    new(M), ins(M, k, v1), ins(M, k, v2),
    rdf_debug(2),
    del(M, k, v1),
    del(M, k, v2).
t(del_none) :-
    new(M),
    rdf_debug(2),
    del(M, key).
t(destroy) :-
    new(M), ins(M, 3, a), ins(M, 1, a), ins(M, b, a), ins(M, a, a),
    rdf_debug(2),
    rdf_db:rdf_destroy_literal_map(M).
t(reset) :-
    new(M), ins(M, 3, a), ins(M, b, a),
    rdf_debug(2),
    rdf_db:rdf_reset_literal_map(M).
% level 9: an atom becomes a datum and a datum an atom
t(words_insert) :-
    new(M),
    rdf_debug(9),
    ins(M, key, val).
t(words_insert_int) :-
    new(M),
    rdf_debug(9),
    ins(M, 1, 2).
t(words_same_value) :-
    new(M), ins(M, key, val),
    rdf_debug(9),
    ins(M, key, val).
t(words_new_value) :-
    new(M), ins(M, key, val),
    rdf_debug(9),
    ins(M, key, val2).
t(words_find) :-
    new(M), ins(M, key, val),
    rdf_debug(9),
    rdf_db:rdf_find_literal_map(M, [key], L),
    format(user_error, '~q~n', [L]).
t(words_delete) :-
    new(M), ins(M, key, val),
    rdf_debug(9),
    del(M, key).
t(words_delete_value) :-
    new(M), ins(M, key, val),
    rdf_debug(9),
    del(M, key, val).
t(words_destroy) :-
    new(M), ins(M, key, val),
    rdf_debug(9),
    rdf_db:rdf_destroy_literal_map(M).

% for the second test set only: two nodes are deleted while a reader is on the map
two_nodes :-
    new(M), ins(M, a, 1), ins(M, b, 1),
    assertz(map(M)).
delete_two :-
    map(M),
    rdf_debug(2),
    del(M, a),
    del(M, b).
