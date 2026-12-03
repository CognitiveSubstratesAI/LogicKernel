% ORIGINAL: the rows of test/core_lang/test_metacut_swipl.jl (its predicate is pl-pro.c's pl_metacut, `!/0` as a predicate).
% test/core_lang/test_metacut_swipl.pl - METACUT's rows. Each `tN(R)` is one row; test_metacut_swipl.out holds swipl 10.1.20's answers
% (`ok`, then one line per row: its name and every solution), as the test's driver prints them. The properties are listed in a
% fixed order; a failure is answered as the atom `failed`. t4, t5, t7, t10, t12 call `!` through call/1 (no effect outside it); t6, t8, t11 put it in
% a conjunction the findall calls, where it cuts that conjunction (swipl answers [1], [1], []).

props(M, L) :-
    findall(P, ( member(P, [iso, defined, visible, built_in, foreign, system, interpreted, dynamic, transparent, meta_predicate(_)]),
                 predicate_property(M:!, P) ), L).

t0(R) :- ( predicate_property(!, iso) -> R = yes ; R = no ).
t1(R) :- props(prolog_statistics, R).
t2(R) :- props(user, R).
t3(R) :- props(system, R).
t4(R) :- ( call(!) -> R = true ; R = failed ).
t5(R) :- findall(X, ( member(X, [1,2,3]), call(!) ), R).
t6(R) :- G = !, findall(X, ( member(X, [1,2,3]), G ), R).
t7(R) :- ( call((!, fail ; true)) -> R = true ; R = failed ).
t8(R) :- findall(X, ( member(X, [1,2,3]), '!' ), R).
t9(R) :- ( predicate_property(system:!, number_of_clauses(N)) -> R = N ; R = none ).
t10(R) :- catch(( M = prolog_statistics, call(M:!) -> R = true ; R = failed ), error(E, _), R = err(E)).
t11(R) :- findall(X, ( member(X, [1,2,3]), (!, X > 1 ; true) ), R).
t12(R) :- ( catch(\+ !, _, fail) -> R = yes ; R = no ).
