% ORIGINAL: the rows of test/db/test_evid1.jl — not an upstream file.
% test/db/test_evid1.pl — EVID1's rows: the observable behaviour of the C names the kernel replaces by Julia's garbage collector,
% by `GMP`-arm bigints, by the boot-time binding of the extension tables and by the profiler's refusal to collect. Each `tN(R)` is one
% row; test_evid1.out holds the pin's (swipl 10.1.20, 18168e62) answers: R is the answer term, or false, or error(Formal, Context).
%   t0-t7   pl-proc.c acquire_clause, release_clause, freeClauseRef, lingerClauseRef, gcClauseRefs (and the count `release_clause` lowers)
%   t10-t17 pl-bf.c my_bf_realloc, my_bf_free, initBF, bf_not_implemented (the bigint/rational arithmetic the GMP arm and libbf both give)
%   t20-t24 pl-ext.c dupStr, dupExtensions, rememberExtensions, cleanupExtensions (the tables bound as system foreign predicates)
%   t30-t34 pl-prof.c prof_clear_environments, prof_clear_choicepoints, prof_clear_stacks, prof_release_def, free_relatives (reset_profiler)
% UNTESTED on the kernel: written without a compile, the gate decides
:- dynamic d/1, e/1, q/1.
ans(T, G, R) :- catch(( G -> R = T ; R = false ), error(E, C), R = error(E, C)).
rset :- retractall(d(_)), retractall(e(_)), retractall(q(_)), garbage_collect_clauses.
t0(R) :- rset, ans(Y, ( assertz(( e(X) :- retractall(e(_)), garbage_collect_clauses, X = kept )), e(Y) ), R).
t1(R) :- rset, ans(L-L2, ( assertz(d(1)), assertz(d(2)), assertz(d(3)),
        findall(X, ( d(X), ( X == 1 -> retract(d(3)), assertz(e(9)), garbage_collect_clauses ; true ) ), L),
        findall(Y, d(Y), L2) ), R).
t2(R) :- rset, ans(L, ( assertz(q(1)), assertz(q(2)), assertz(q(3)),
        findall(X, ( retract(q(X)), ( X == 1 -> retract(q(3)), assertz(e(8)), garbage_collect_clauses ; true ) ), L) ), R).
t3(R) :- rset, ans(A-B-C, ( assertz(d(1), Ref), erase(Ref), garbage_collect_clauses,
        ( clause(_, _, Ref) -> A = yes ; A = no ),
        ( instance(Ref, _) -> B = yes ; B = no ),
        ( erase(Ref) -> C = yes ; C = no ) ), R).
t4(R) :- rset, ans(D1-D2, ( statistics(erased_clauses, N0), assertz(d(1)), assertz(d(2)), retract(d(1)), retract(d(2)),
        statistics(erased_clauses, N1), garbage_collect_clauses, statistics(erased_clauses, N2),
        D1 is N1-N0, D2 is N2-N0 ), R).
t5(R) :- rset, ans(A-B, ( statistics(erased_clause_space, S0), assertz(d(1)), retract(d(1)),
        statistics(erased_clause_space, S1), garbage_collect_clauses, statistics(erased_clause_space, S2),
        ( S1 > S0 -> A = grown ; A = same ), ( S2 =:= S0 -> B = back ; B = left ) ), R).
t6(R) :- rset, ans(L-L2, ( assertz(d(1)), assertz(d(2)),
        findall(X, ( d(X), retractall(d(_)), garbage_collect_clauses ), L),
        findall(Y, d(Y), L2) ), R).
t7(R) :- rset, ans(A-B, ( assertz(d(1), Ref), ( clause(d(X), true, Ref) -> A = X ; A = none ),
        retract(d(1)), garbage_collect_clauses, ( clause(_, _, Ref) -> B = yes ; B = no ) ), R).
t10(R) :- ans(X, X is 2**200+1, R).
t11(R) :- ans(X, X is -(2**100) mod 97, R).
t12(R) :- ans(X, X is 7 rdiv 3 + 1 rdiv 6, R).
t13(R) :- ans(B, current_prolog_flag(bounded, B), R).
t14(R) :- ans(X, X is gcd(2**100, 6**50), R).
t15(R) :- ans(X, X is 3**100 // 7**20, R).
t16(R) :- ans(X, X is msb(2**100), R).
t17(R) :- ans(X, X is (2**70) * (2**70) - (2**140), R).
t20(R) :- ans(L, findall(P, ( member(P, [defined, foreign, system]), '$get_predicate_attribute'(system:atom_length(_,_), P, 1) ), L), R).
t21(R) :- ans(L, findall(P, ( member(P, [defined, foreign, system]), '$get_predicate_attribute'(system:garbage_collect_clauses, P, 1) ), L), R).
t22(R) :- ans(L, findall(P, ( member(P, [defined, foreign, system]), '$get_predicate_attribute'(system:reset_profiler, P, 1) ), L), R).
t23(R) :- ans(L, findall(P, ( member(P, [defined, foreign, system, dynamic]), '$get_predicate_attribute'(user:d(_), P, 1) ), L), R).
t24(R) :- ans(L, findall(P, ( member(P, [defined, foreign, system]), '$get_predicate_attribute'(system:erase(_), P, 1) ), L), R).
t30(R) :- ans(L, ( reset_profiler, prof_statistics(A, B, C, D, E, F, G, H), L = [A, B, C, D, E, F, G, H] ), R).
t31(R) :- ans(O, profiler(O, false), R).
t32(R) :- ans(O1-O2, ( profiler(O1, false), reset_profiler, profiler(O2, false) ), R).
t33(R) :- ans(L, ( reset_profiler, reset_profiler, prof_statistics(A, B, C, _, E, _, _, H), L = [A, B, C, E, H] ), R).
t34(R) :- ans(O, profiler(O, bogus), R).

% '$prof_statistics' and '$prof_procedure_data' have 9 arguments since 11.1.0 (the last: the global stack), 8 in 10.1.20
prof_statistics(A, B, C, D, E, F, G, H) :-
    catch('$prof_statistics'(A, B, C, D, E, F, G, H, _), error(existence_error(_, _), _), '$prof_statistics'(A, B, C, D, E, F, G, H)).
