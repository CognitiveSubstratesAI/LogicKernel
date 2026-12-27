% Run loop: 100 naive reverses of a list of 30 (bench/programs/nreverse.pl's predicates).
app([], L, L).
app([H|T], L, [H|R]) :- app(T, L, R).
nrev([], []).
nrev([H|T], R) :- nrev(T, RT), app(RT, [H], R).
loop(0, _, R, R) :- !.
loop(N, L, _, R) :- nrev(L, R0), N1 is N - 1, loop(N1, L, R0, R).
bench(S-H) :- numlist(1, 30, L), loop(100, L, [], R), sum_list(R, S), R = [H|_].
