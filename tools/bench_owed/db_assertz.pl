% Clause database: assertz 2000 clauses, then drop them.
:- dynamic fact/2.
add(I) :- between(1, 2000, I), assertz(fact(I, x)), fail.
add(_).
bench(N) :- retractall(fact(_, _)), add(_), findall(x, fact(_, _), L), length(L, N), retractall(fact(_, _)).
