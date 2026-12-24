% Atoms: atom_codes/2 churn, 2000 distinct atoms made and taken apart (atom GC may run).
loop(0, S, S) :- !.
loop(N, S0, S) :- number_codes(N, Cs), atom_codes(A, [0'l, 0'k, 0'b|Cs]), atom_codes(A, Back), length(Back, Len), S1 is S0 + Len, N1 is N - 1, loop(N1, S1, S).
bench(S) :- loop(2000, 0, S).
