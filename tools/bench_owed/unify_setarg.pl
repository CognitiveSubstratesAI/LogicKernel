% setarg/3: destructive updates of a term under a choice point.
up(0, _) :- !.
up(N, C) :- arg(1, C, V0), V is V0 + 1, setarg(1, C, V), N1 is N - 1, up(N1, C).
bench(S) :- C = c(0), findall(V, (between(1, 10, _), up(1000, C), arg(1, C, V)), L), sum_list(L, S).
