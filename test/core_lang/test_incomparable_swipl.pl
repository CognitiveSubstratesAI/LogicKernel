% ORIGINAL: the rows of test/core_lang/test_incomparable_swipl.jl (the consumers of the flag `incomparable`: compareStandard,
% compareStandardOrder, raiseIncomparable of pl-prims.c, nat_sort of pl-list.c; the file's shapes are the `flag_*` tests of
% swipl-devel's tests/core_lang/test_compare_cyclic.pl).
% test/core_lang/test_incomparable_swipl.pl - the rows. Each `tN(R)` is one row; test_incomparable_swipl.out holds swipl 10.1.20's
% answers (`ok`, then one line per row: its name and every solution), as the test's driver prints them. A cyclic term is never an
% answer (the encoder would not end): a row reads the culprit pair back through ==/2 against the terms it built, and an error is
% caught inside the row and answered as err(Formal, PredicateIndicator). A failure is answered as the atom `failed`.
% The flag is set around each goal by with_flag/2 and is `arbitrary` again after it, error or not.

with_flag(V, G) :- setup_call_cleanup(set_prolog_flag(incomparable, V), once(G), set_prolog_flag(incomparable, arbitrary)).

% R is true, failed, or err(Formal, PI); for a standard_order error Formal is its functor only (the pair is cyclic)
res(G, R) :-
    catch(( G -> R = true ; R = failed ), error(E, Ctx), err_answer(E, Ctx, R)).
err_answer(E, Ctx, err(F, PI)) :-
    ( E = representation_error(standard_order(_, _)) -> F = representation_error(standard_order) ; F = E ),
    ( nonvar(Ctx), Ctx = context(PI0, _) -> PI = PI0 ; PI = none ).

% the terms of tests/core_lang/test_compare_cyclic.pl: A, B have no order; copies of #1529's X = f(X,0), Y = f(Y,1), Z = f(X,Y)
noord(A, B) :- A = s(B, 0), B = s(A, 1).
copies(A, B, C) :-
    X = f(X, 0), Y = f(Y, 1), Z = f(X, Y),
    copy_term(X, A), copy_term(Y, B), copy_term(Z, C).

% compare/3 and the relations, flag error
t0(R) :- noord(A, B), res(with_flag(error, compare(_, A, B)), R).
t1(R) :- noord(A, B), res(with_flag(error, A @< B), R).
t2(R) :- noord(A, B), res(with_flag(error, A @> B), R).
t3(R) :- noord(A, B), res(with_flag(error, A @=< B), R).
t4(R) :- noord(A, B), res(with_flag(error, A @>= B), R).
t5(R) :- noord(A, B), res(with_flag(error, compare(<, A, B)), R).
t6(R) :- noord(A, B), res(with_flag(error, compare(>, B, A)), R).
% equality never raises: compare(=, ...) and ==/2, \==/2 on a pair with no order
t7(R) :- noord(A, B), res(with_flag(error, compare(=, A, B)), R).
t8(R) :- noord(A, B), res(with_flag(error, A == B), R).
t9(R) :- noord(A, B), res(with_flag(error, A \== B), R).
% the default (arbitrary): no error, the answer of test(flag_default)
t10(R) :- noord(A, B), compare(R, A, B).
t11(R) :- noord(A, B), compare(R1, A, B), compare(R2, B, A), R = r(R1, R2).
t12(R) :- noord(A, B), set_prolog_flag(incomparable, arbitrary), compare(O, A, B), R = O.
% the flag is read at each comparison: error, then arbitrary again
t13(R) :- noord(A, B), set_prolog_flag(incomparable, error), set_prolog_flag(incomparable, arbitrary), compare(O, A, B), R = O.
% an error does not change the flag: the next comparison inside the same with_flag/2 raises again
t14(R) :- noord(A, B), res(with_flag(error, ( catch(compare(_, A, B), _, true), compare(_, A, B) )), R).
% the culprit pair of the error
t15(R) :-
    noord(A, B),
    with_flag(error, catch(compare(_, A, B), error(representation_error(standard_order(C1, C2)), _), true)),
    ( C1 == A, C2 == B -> R = ab ; C1 == B, C2 == A -> R = ba ; R = other ).
t16(R) :-
    noord(A, B),
    with_flag(error, catch(A @< B, error(representation_error(standard_order(C1, C2)), _), true)),
    ( C1 == A, C2 == B -> R = ab ; C1 == B, C2 == A -> R = ba ; R = other ).
% nested: f(A,1) against f(B,0), the pair at which the descent cycles; and one the arguments decide
t17(R) :- noord(A, B), res(with_flag(error, compare(_, f(A, 1), f(B, 0))), R).
t18(R) :- noord(A, _), with_flag(error, compare(O, f(A, 1), f(A, 2))), R = O.
t19(R) :- noord(A, B), res(with_flag(error, compare(_, f(A, 1), f(B, 1))), R).
t20(R) :-
    noord(A, B),
    with_flag(error, catch(compare(_, f(A, 1), f(B, 0)), error(representation_error(standard_order(C1, C2)), _), true)),
    ( C1 == A, C2 == B -> R = ab ; C1 == B, C2 == A -> R = ba ; R = other ).
% pairs that look equal or comparable to the fast walk
t21(R) :- A = f(A), B = f(f(B)), with_flag(error, compare(O, A, B)), R = O.
t22(R) :- copies(A, _, C), with_flag(error, compare(O, A, C)), R = O.
t23(R) :- copies(_, B, C), res(with_flag(error, compare(_, C, B)), R).
t24(R) :- copies(A, B, C), res(with_flag(error, compare(_, A, B)), R0), compare(O, C, B), R = r(R0, O).
t25(R) :- copies(A, B, _), res(with_flag(error, compare(_, B, A)), R).
t26(R) :- A = f(A, a), B = f(B, b), res(with_flag(error, compare(_, A, B)), R).
t27(R) :- A = f(A, a), B = f(B, b), compare(O, A, B), R = O.
t28(R) :- A = f(A, a), B = f(B, _), res(with_flag(error, compare(_, A, B)), R).
% sort/2, msort/2, sort/4, keysort/2 of test(flag_sort), (flag_sort4), (flag_comparable), (flag_issue_1529)
t29(R) :- noord(A, B), res(with_flag(error, sort([x, A, y, B], _)), R).
t30(R) :- noord(A, B), res(with_flag(error, msort([x, A, y, B], _)), R).
t31(R) :- noord(A, B), res(with_flag(error, sort(1, @>=, [k(A), k(B)], _)), R).
t32(R) :- noord(A, B), res(with_flag(error, sort(1, @<, [k(A), k(B)], _)), R).
t33(R) :- noord(A, B), res(with_flag(error, sort(1, @=<, [k(A), k(B)], _)), R).
t34(R) :- noord(A, B), res(with_flag(error, sort(1, @>, [k(A), k(B)], _)), R).
t35(R) :- noord(A, B), res(with_flag(error, sort(0, @>=, [A, B], _)), R).
t36(R) :- noord(A, B), res(with_flag(error, keysort([A-1, B-2], _)), R).
t37(R) :- noord(A, B), res(with_flag(error, keysort([k-1, A-2, B-3], _)), R).
t38(R) :- copies(A, _, C), with_flag(error, sort([C, A], L)), L = [X, Y], ( X == A, Y == C -> R = ordered ; R = other ).
t39(R) :- copies(A, B, C), res(with_flag(error, sort([A, B, C], _)), R).
t40(R) :- copies(_, B, C), res(with_flag(error, sort([B, C], _)), R).
t41(R) :- noord(A, _), res(with_flag(error, sort([A], _)), R).
t42(R) :- noord(A, _), with_flag(error, sort([A, A], L)), length(L, N), R = N.
t43(R) :- noord(A, B), res(with_flag(error, sort([A, A, B], _)), R).
t44(R) :- noord(A, B), res(with_flag(error, sort([x, a, A, B, c], _)), R).
t45(R) :- noord(A, _), res(with_flag(error, sort(0, @>=, [A, A], _)), R).
t46(R) :- noord(A, B), res(with_flag(error, setof(X, member(X, [A, B]), _)), R).
% the sorts under the default: they end, with a list of the right length
t47(R) :- noord(A, B), sort([x, A, y, B], L), length(L, N), R = N.
t48(R) :- noord(A, B), msort([A, B, A], L), length(L, N), R = N.
t49(R) :- noord(A, B), sort(1, @>=, [k(A), k(B)], L), length(L, N), R = N.
% an error leaves the flag at arbitrary (with_flag/2 restored it) and the sort works again
t50(R) :- noord(A, B), res(with_flag(error, sort([A, B], _)), R0), current_prolog_flag(incomparable, F), sort([A, B], L), length(L, N), R = r(R0, F, N).
% acyclic terms are never refused, whatever the flag
t51(R) :- X = x, with_flag(error, ( compare(O1, f(X, a), f(X, b)), compare(O2, f(a), g(a)), compare(O3, 1, 1.0) )), R = r(O1, O2, O3).
t52(R) :- with_flag(error, sort([c, f(b), 1, "s", 2.0, a, Z, g(a, b)], L)), L = [V|T], ( V == Z -> R = r(T) ; R = r(L) ).
t53(R) :- X = g(h), Y = g(h), with_flag(error, ( compare(O, [X, X, 1], [Y, Y, 2]) )), R = O.
t54(R) :- X = g(h), L1 = [X, X, X, 1], L2 = [X, X, X, 2], with_flag(error, compare(O, L1, L2)), R = O.
t55(R) :- X = g(h), L1 = [X, X, X, 1], L2 = [X, X, X, 2], with_flag(error, sort([L2, L1], L)), L = [F|_], ( F == L1 -> R = first1 ; R = first2 ).
% partial_compare/3 is not refused by the flag: it reports incomparable(_, _)
t56(R) :- noord(A, B), with_flag(error, partial_compare(O, A, B)), O = incomparable(P, Q), ( P == A, Q == B -> R = ab ; P == B, Q == A -> R = ba ; R = other ).
t57(R) :- noord(A, B), partial_compare(O, A, B), O = incomparable(P, Q), ( P == A, Q == B -> R = ab ; P == B, Q == A -> R = ba ; R = other ).
t58(R) :- noord(A, _), with_flag(error, partial_compare(O, f(A, 1), f(A, 2))), R = O.
% the flag's own values and error
t59(R) :- with_flag(error, current_prolog_flag(incomparable, F)), R = F.
t60(R) :- current_prolog_flag(incomparable, F), R = F.
t61(R) :- res(set_prolog_flag(incomparable, foo), R).
t62(R) :- noord(A, B), set_prolog_flag(incomparable, error), res(set_prolog_flag(incomparable, foo), R0), res(compare(_, A, B), R1), set_prolog_flag(incomparable, arbitrary), R = r(R0, R1).
% a compound with a variable and a cyclic part: the variable is not an order
t63(R) :- A = f(A, _), B = f(B, _), res(with_flag(error, compare(_, A, B)), R).
t64(R) :- A = f(A, V), B = f(B, V), with_flag(error, compare(O, A, B)), R = O.
% the error reaches an enclosing catch/3, ball and all, and is rethrown from a deeper call
t65(R) :- noord(A, B), catch(with_flag(error, compare(_, A, B)), error(representation_error(W), _), true), ( nonvar(W), W = standard_order(_, _) -> R = caught ; R = other ).
t66(R) :- noord(A, B), res(with_flag(error, ( member(X, [1, 2, 3]), X > 1, compare(_, A, B) )), R).
% a dict (a compound whose tag, keys and values are the arguments): the cyclic value is compared like any argument
t67(R) :- noord(A, B), dict_create(D1, t, [k-A]), dict_create(D2, t, [k-B]), res(with_flag(error, compare(_, D1, D2)), R).
t68(R) :- noord(A, B), dict_create(D1, t, [k-A]), dict_create(D2, t, [k-B]), compare(O, D1, D2), R = O.
t69(R) :- noord(A, B), dict_create(D1, t, [k-A]), dict_create(D2, u, [k-B]), with_flag(error, compare(O, D1, D2)), R = O.
% an engine inherits the flag (pl-thread.c copy_local_data); what the engine sets stays with it
t70(R) :- noord(A, B), with_flag(error, ( engine_create(X, res(compare(_, A, B), X), E), engine_next(E, R0), engine_destroy(E) )), R = R0.
t71(R) :- noord(A, B), engine_create(X, res(compare(_, A, B), X), E), engine_next(E, R0), engine_destroy(E), R = R0.
t72(R) :- noord(A, B), engine_create(X, ( set_prolog_flag(incomparable, error), res(compare(_, A, B), X) ), E), engine_next(E, R0), engine_destroy(E), compare(O, A, B), R = r(R0, O).
t73(R) :- noord(A, B), with_flag(error, ( engine_create(X, ( set_prolog_flag(incomparable, arbitrary), res(compare(_, A, B), X) ), E), engine_next(E, R0), engine_destroy(E), res(compare(_, A, B), R1) )), R = r(R0, R1).
t74(R) :- noord(A, B), with_flag(error, ( engine_create(X, res(sort([A, B], _), X), E), engine_next(E, R0), engine_destroy(E) )), R = R0.
% the sorts' four comparison sites of nat_sort (pl-list.c): a run's first pair, a run's continuation, the merge after two runs, the
% final merge of the runs left on the stack; and the culprit pair each reports
t75(R) :- noord(A, B), res(with_flag(error, msort([A, B], _)), R).
t76(R) :- noord(A, B), res(with_flag(error, msort([a, A, B], _)), R).
t77(R) :- noord(A, B), res(with_flag(error, msort([a, A, a, B], _)), R).
t78(R) :- noord(A, B), res(with_flag(error, msort([a, b, a, A, a, B], _)), R).
culp(A, B, G, R) :-
    with_flag(error, catch(G, error(representation_error(standard_order(C1, C2)), _), true)),
    ( C1 == A, C2 == B -> R = ab ; C1 == B, C2 == A -> R = ba ; R = other ).
t79(R) :- noord(A, B), culp(A, B, msort([a, A, B], _), R).
t80(R) :- noord(A, B), culp(A, B, msort([a, A, a, B], _), R).
t81(R) :- noord(A, B), culp(A, B, msort([a, b, a, A, a, B], _), R).
t82(R) :- noord(A, B), culp(A, B, sort([A, B], _), R).
t83(R) :- noord(A, B), culp(A, B, sort(1, @>=, [k(A), k(B)], _), R).
t84(R) :- noord(A, B), culp(A, B, keysort([A-1, B-2], _), R).
t85(R) :- noord(A, B), culp(A, B, msort([A, B], _), R).
