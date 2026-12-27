% b_setval/2 and b_getval/2: backtrackable global variable, updated under choice points.
up(0) :- !.
up(N) :- b_getval(lkb_counter, V0), V is V0 + 1, b_setval(lkb_counter, V), N1 is N - 1, up(N1).
round(V) :- b_setval(lkb_counter, 0), up(1000), b_getval(lkb_counter, V).
bench(S) :- findall(V, (between(1, 10, _), round(V)), L), sum_list(L, S).
