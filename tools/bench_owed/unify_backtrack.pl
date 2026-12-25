% Binding: bind many variables under a choice point, fail, undo the trail, try again.
bind([], _).
bind([V|Vs], K) :- V = k(K), bind(Vs, K).
try(Vs) :- member(K, [a,b,c,d,e,f,g,h]), bind(Vs, K), fail.
try(Vs) :- bind(Vs, last).
loop(0, _, S, S) :- !.
loop(N, L, S0, S) :- length(Vs, L), try(Vs), Vs = [k(X)|_], X == last, !, S1 is S0 + 1, N1 is N - 1, loop(N1, L, S1, S).
bench(S) :- loop(100, 200, 0, S).
