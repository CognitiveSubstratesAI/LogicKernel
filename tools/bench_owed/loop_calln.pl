% Run loop: deep call/N (closures with extra arguments, a meta-call per step).
step(K, N, A0, A) :- A is (A0 + K + N) mod 1000003.
walk(0, _, A, A) :- !.
walk(N, G, A0, A) :- call(G, N, A0, A1), N1 is N - 1, walk(N1, G, A1, A).
wrap(G, N, A0, A) :- call(G, N, A0, A).
bench(R) :- walk(20000, wrap(wrap(call(step, 3))), 0, R).
