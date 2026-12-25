% The rows of test_s13rdf11_wb.jl: packages/semweb/atom_map.c (rdf_*_literal_map), one row per predicate and error.
:- use_foreign_library(foreign(atom_map)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    format(atom(Line), "~W", [R, [quoted(true)]]).

norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

% a map with a -> {1,2}, b -> {1}
ab(M) :-
    rdf_new_literal_map(M),
    rdf_insert_literal_map(M, a, 1),
    rdf_insert_literal_map(M, a, 2),
    rdf_insert_literal_map(M, b, 1).

% keys -3, 5, apple, apricot, banana, 'Apple'
words(M) :-
    rdf_new_literal_map(M),
    rdf_insert_literal_map(M, banana, 1),
    rdf_insert_literal_map(M, 5, 1),
    rdf_insert_literal_map(M, apricot, 1),
    rdf_insert_literal_map(M, -3, 1),
    rdf_insert_literal_map(M, apple, 1).

find(M, Keys, S) :- rdf_find_literal_map(M, Keys, L), msort(L, S).
size(M, K-V) :- rdf_statistics_literal_map(M, size(K, V)).
keys(M, Spec, K) :- rdf_keys_in_literal_map(M, Spec, K).

t(t01, L) :- r((ab(M), find(M, [a], S)), S, L).
t(t02, L) :- r((ab(M), find(M, [a,b], S)), S, L).
t(t03, L) :- r((ab(M), find(M, [a,not(b)], S)), S, L).
t(t04, L) :- r((ab(M), find(M, [zz], S)), S, L).
t(t05, L) :- r((ab(M), rdf_find_literal_map(M, [not(a)], S)), S, L).
t(t06, L) :- r((ab(M), rdf_find_literal_map(M, foo, S)), S, L).
t(t07, L) :- r((words(M), keys(M, all, K)), K, L).
t(t08, L) :- r((ab(M), keys(M, key(a), K)), K, L).
t(t09, L) :- r((ab(M), keys(M, key(zz), K)), K, L).
t(t10, L) :- r((words(M), keys(M, prefix(ap), K)), K, L).
t(t11, L) :- r((words(M), rdf_insert_literal_map(M, 'Apple', 1), keys(M, case(apple), K), msort(K, S)), S, L).
t(t12, L) :- r((words(M), keys(M, ge(0), K)), K, L).
t(t13, L) :- r((words(M), keys(M, le(0), K)), K, L).
t(t14, L) :- r((words(M), keys(M, between(-3, 5), K)), K, L).
t(t15, L) :- r((ab(M), size(M, S)), S, L).
t(t16, L) :- r((ab(M), rdf_insert_literal_map(M, a, 1), size(M, S)), S, L).
t(t17, L) :- r((ab(M), rdf_delete_literal_map(M, a, 1), find(M, [a], F), size(M, S)), F/S, L).
t(t18, L) :- r((ab(M), rdf_delete_literal_map(M, a, 1), rdf_delete_literal_map(M, a, 2), size(M, S)), S, L).
t(t19, L) :- r((ab(M), rdf_delete_literal_map(M, a), size(M, S), find(M, [a], F)), S/F, L).
t(t20, L) :- r((ab(M), rdf_reset_literal_map(M), size(M, S), keys(M, all, K)), S/K, L).
t(t21, L) :- r((rdf_new_literal_map(M), rdf_insert_literal_map(M, a, 1, K1),
                 rdf_insert_literal_map(M, a, 2, K2), rdf_insert_literal_map(M, b, 1, K3),
                 ( var(K2) -> V2 = var ; V2 = K2 )), [K1,V2,K3], L).
t(t22, L) :- r((ab(M), rdf_destroy_literal_map(M),
                 catch(size(M, _), error(type_error(atom_map, _), _), true)), gone, L).
t(t23, L) :- r(size(foo, _), x, L).
t(t24, L) :- r((ab(M), rdf_insert_literal_map(M, f(x), 1)), x, L).
t(t25, L) :- r((ab(M), rdf_insert_literal_map(M, a, 4611686018427387904)), x, L).
t(t26, L) :- r((ab(M), rdf_statistics_literal_map(M, foo)), x, L).
t(t27, L) :- r((ab(M), keys(M, foo(1,2), _)), x, L).
t(t28, L) :- r((rdf_new_literal_map(M),
                 forall(between(1, 100, I), rdf_insert_literal_map(M, k, I)),
                 find(M, [k], All), length(All, N1),
                 forall(between(1, 100, I), (I mod 4 =:= 0 -> true ; rdf_delete_literal_map(M, k, I))),
                 find(M, [k], Left), length(Left, N2), sum_list(Left, Sum)), [N1,N2,Sum], L).
t(t29, L) :- r((rdf_new_literal_map(M), keys(M, between(1, 2), K)), K, L).
t(t30, L) :- r((ab(M), keys(M, 1, _)), x, L).
