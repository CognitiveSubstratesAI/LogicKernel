% Run loop: findall/3 over a backtracking generator, repeated.
loop(0, S, S) :- !.
loop(N, S0, S) :- findall(X-Y, (between(1, 100, X), Y is X mod 7), L), length(L, Len), S1 is S0 + Len, N1 is N - 1, loop(N1, S1, S).
bench(S) :- loop(50, 0, S).
