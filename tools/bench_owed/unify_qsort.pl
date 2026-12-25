% Unification: quicksort (partition by clause selection, difference lists), 40 times.
qs([], R, R).
qs([X|L], R, R0) :- part(L, X, L1, L2), qs(L2, R1, R0), qs(L1, R, [X|R1]).
part([], _, [], []).
part([X|L], Y, [X|L1], L2) :- X =< Y, !, part(L, Y, L1, L2).
part([X|L], Y, L1, [X|L2]) :- part(L, Y, L1, L2).
data(L) :- findall(X, (between(1, 200, I), X is (I * 7919) mod 1009), L).
loop(0, _, S, S) :- !.
loop(N, L, _, S) :- qs(L, R, []), sum_list(R, S0), R = [F|_], N1 is N - 1, loop(N1, L, S0-F, S).
bench(S) :- data(L), loop(40, L, none, S).
