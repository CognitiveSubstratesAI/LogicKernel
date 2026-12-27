% Clause database: assertz/retract churn on a predicate that stays small.
:- dynamic cell/1.
churn(0) :- !.
churn(N) :- retract(cell(V0)), !, V is V0 + 1, assertz(cell(V)), N1 is N - 1, churn(N1).
bench(V) :- retractall(cell(_)), assertz(cell(0)), churn(2000), cell(V).
