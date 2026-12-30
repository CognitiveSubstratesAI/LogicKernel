% ORIGINAL: rows of test_s13divsup_swipl.jl (S13DIVSUP).
% pl-gvar.c nb_current/2: the value is unified before the name, so their wake-ups run in that order.
:- dynamic woke/1.
s13_hook:attr_unify_hook(N, V) :- ( N == V -> assertz(woke(N)) ; true ).
t0(R) :- nb_setval(s13_key, s13_val), retractall(woke(_)),
    put_attr(K, s13_hook, s13_key), put_attr(V, s13_hook, s13_val),
    nb_current(K, V), K == s13_key, !,
    findall(W, woke(W), R).
