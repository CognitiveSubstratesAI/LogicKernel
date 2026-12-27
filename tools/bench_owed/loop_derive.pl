% Run loop: symbolic differentiation (first-argument indexing, head unification).
d(U+V, X, DU+DV) :- !, d(U, X, DU), d(V, X, DV).
d(U-V, X, DU-DV) :- !, d(U, X, DU), d(V, X, DV).
d(U*V, X, DU*V+U*DV) :- !, d(U, X, DU), d(V, X, DV).
d(U/V, X, (DU*V-U*DV)/(V^2)) :- !, d(U, X, DU), d(V, X, DV).
d(log(U), X, DU/U) :- !, d(U, X, DU).
d(X, X, 1) :- !.
d(_, _, 0).
nest(0, E, _, E) :- !.
nest(N, E0, Op, E) :- N1 is N - 1, E1 =.. [Op, E0, x], nest(N1, E1, Op, E).
size(T, 1) :- atomic(T), !.
size(T, S) :- T =.. [_|As], sizes(As, 1, S).
sizes([], S, S).
sizes([A|As], S0, S) :- size(A, SA), S1 is S0 + SA, sizes(As, S1, S).
one(Op, S) :- nest(9, x, Op, E), d(E, x, D), size(D, S).
loop(0, S, S) :- !.
loop(N, _, S) :- one(*, A), one(/, B), one(+, C), S0 = f(A,B,C), N1 is N - 1, loop(N1, S0, S).
bench(S) :- loop(20, none, S).
