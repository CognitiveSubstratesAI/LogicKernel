% Clause database: retractall/1 with a partly bound head, over 1000 clauses.
:- dynamic item/2.
fill :- between(1, 1000, I), K is I mod 10, assertz(item(K, I)), fail.
fill.
drop(K) :- between(0, 9, K), retractall(item(K, _)), fail.
drop(_).
bench(N) :- fill, retractall(item(3, _)), findall(x, item(_, _), L), length(L, N), drop(_), \+ item(_, _).
