% Clause database: first call of an indexed predicate (the index is built again after each rebuild).
:- dynamic key/2.
fill :- between(1, 1000, I), assertz(key(I, I)), fail.
fill.
look(S) :- key(500, A), key(1000, B), key(1, C), S is A + B + C.
bench(S) :- retractall(key(_, _)), fill, look(S), retractall(key(_, _)).
