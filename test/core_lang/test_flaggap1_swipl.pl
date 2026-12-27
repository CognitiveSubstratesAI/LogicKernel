% ORIGINAL: rows of test/core_lang/test_flaggap1_swipl.jl (FLAGGAP1: pl-prologflag.c shared-value lock, unify_shared_prolog_flag, keep_flag, free_oneof): each
% t_<id>(R) is one question, run IN ORDER in one database (they share flags); test_flaggap1_swipl.out is the answer of swipl 10.1.20 (evidence/FLAGGAP1/).
:- create_prolog_flag(zz_sa, a, [type(atom), shared(true)]).
:- create_prolog_flag(zz_si, 5, [type(integer), shared(true)]).
:- create_prolog_flag(zz_sf, 2.5, [type(float), shared(true)]).
:- create_prolog_flag(zz_st, g(a, b), [type(term), shared(true)]).
:- create_prolog_flag(zz_k, 1, [type(integer), shared(true)]).
:- create_prolog_flag(zz_kb, true, [type(atom), shared(true)]).
:- create_prolog_flag(zz_kn, 5, [type(integer), shared(true)]).
:- create_prolog_flag(zz_of, a, [type(oneof([a, b]))]).

t_th1(R) :- current_prolog_flag(theme, R).
t_th2(R) :- '$current_prolog_flag'(theme, V, global, A, T), R = r(V, A, T).
t_th3(R) :- ( current_prolog_flag(theme, other) -> R = yes ; R = no ).
t_th4(R) :- ( current_prolog_flag(theme, default) -> R = yes ; R = no ).
t_th5(R) :- ( current_prolog_flag(zz_nosuch, _) -> R = yes ; R = no ).
t_sh1(R) :- current_prolog_flag(zz_st, R).
t_sh2(R) :- ( current_prolog_flag(zz_st, g(a, b)) -> R = yes ; R = no ).
t_sh3(R) :- ( current_prolog_flag(zz_st, h(_)) -> R = yes ; R = no ).
t_sh4(R) :- current_prolog_flag(zz_st, g(X, Y)), R = X-Y.
t_sh5(R) :- '$current_prolog_flag'(zz_st, V, global, A, T), R = r(V, A, T).
t_sh6(R) :- '$current_prolog_flag'(zz_si, V, global, A, T), R = r(V, A, T).
t_sh7(R) :- '$current_prolog_flag'(zz_sf, V, global, A, T), R = r(V, A, T).
t_sh8(R) :- '$current_prolog_flag'(zz_sa, V, global, A, T), R = r(V, A, T).
t_sh9(R) :- ( current_prolog_flag(zz_si, 6) -> R = yes ; R = no ).
t_set1(R) :- set_prolog_flag(zz_sa, b), current_prolog_flag(zz_sa, R).
t_set2(R) :- set_prolog_flag(zz_si, 9), current_prolog_flag(zz_si, R).
t_set3(R) :- set_prolog_flag(zz_sf, 3.5), current_prolog_flag(zz_sf, R).
t_set4(R) :- set_prolog_flag(zz_st, k(1, 2)), current_prolog_flag(zz_st, R).
t_set5(R) :- set_prolog_flag(zz_st, m(_)), current_prolog_flag(zz_st, V), ( V = m(X), var(X) -> R = fresh ; R = other ).
t_set6(R) :- catch(set_prolog_flag(zz_si, notanint), error(E, _), R = raised(E)).
t_set7(R) :- catch(set_prolog_flag(zz_sa, 1.5), error(E, _), R = raised(E)).
t_set8(R) :- current_prolog_flag(zz_sa, V), set_prolog_flag(zz_sa, c), current_prolog_flag(zz_sa, W), R = V-W.
t_cp1(R) :- current_prolog_flag(zz_st, A), current_prolog_flag(zz_st, B), A = m(X), B = m(Y), ( X \== Y -> R = distinct ; R = same ).
t_kp1(R) :- create_prolog_flag(zz_k, a, [keep(true), shared(true)]), current_prolog_flag(zz_k, R).
t_kp2(R) :- create_prolog_flag(zz_k, 7, [keep(true), shared(true), type(integer)]), current_prolog_flag(zz_k, R).
t_kc1(R) :- create_prolog_flag(zz_k, 7, [keep(true), shared(true), type(float)]), current_prolog_flag(zz_k, R).
t_kc2(R) :- create_prolog_flag(zz_kb, false, [keep(true), shared(true), type(boolean)]), current_prolog_flag(zz_kb, R).
t_kc3(R) :- create_prolog_flag(zz_kn, 0, [keep(true), shared(true), type(term)]), current_prolog_flag(zz_kn, R).
t_of1(R) :- catch(set_prolog_flag(zz_of, c), error(E, _), R = raised(E)).
t_of2(R) :- create_prolog_flag(zz_of, b, [type(oneof([a, b]))]), current_prolog_flag(zz_of, R).
t_of3(R) :- catch(set_prolog_flag(zz_of, c), error(E, _), R = raised(E)).
t_of4(R) :- set_prolog_flag(zz_of, a), current_prolog_flag(zz_of, R).
t_of5(R) :- create_prolog_flag(zz_of2, a, [type(oneof([a, b]))]), create_prolog_flag(zz_of3, b, [type(oneof([a, b, c]))]), catch(set_prolog_flag(zz_of2, c), error(E, _), R = raised(E)).
t_of6(R) :- set_prolog_flag(zz_of3, c), current_prolog_flag(zz_of3, R).
