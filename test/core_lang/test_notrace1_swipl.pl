% ORIGINAL: the rows of test/core_lang/test_notrace1_swipl.jl (its predicates are pl-pro.c's '$notrace'/1 and pl-trace.c's
% notrace/0 and tracing/0; trace/0 is not a row: swipl would enter its tracer).
% test/core_lang/test_notrace1_swipl.pl - PORT-E1's rows. Each `tN(R)` is one row; test_notrace1_swipl.out holds swipl 10.1.20's
% answers (`ok`, then one line per row: its name and every solution), as the test's driver prints them. An error is caught
% inside the row and answered as err(Formal); a failure is answered as the atom `failed`.

err(G, R) :- catch(( G -> R = true ; R = failed ), error(E, _), R = err(E)).

% '$notrace'/1: the goal runs once, its bindings stay
t0(R) :- '$notrace'(true), R = ok.
t1(R) :- err('$notrace'(fail), R).
t2(R) :- '$notrace'(X = 1), R = X.
t3(R) :- '$notrace'(member(X, [a, b])), R = X.
t4(R) :- findall(X, '$notrace'(member(X, [a, b])), L), R = L.
t5(R) :- '$notrace'(( X = f(Y), Y = 2 )), R = X.
t6(R) :- err('$notrace'(atom_length(_, _)), R).
t7(R) :- err('$notrace'(_), R).
t8(R) :- err('$notrace'(1), R).
t9(R) :- catch('$notrace'(throw(foo)), E, R = caught(E)).
t10(R) :- catch('$notrace'(throw(foo(_))), foo(X), R = caught(X)).
t11(R) :- '$notrace'(catch(throw(bar), E, R = inner(E))).
t12(R) :- err('$notrace'(atom_length(abc, foo)), R).
t13(R) :- '$notrace'(\+ fail), R = ok.
t14(R) :- err('$notrace'(\+ true), R).
t15(R) :- '$notrace'(( X = 1 ; X = 2 )), R = X.
t16(R) :- '$notrace'(( member(X, [1, 2, 3]), X > 1 )), R = X.

% the module of the goal is the caller's
t17(R) :- '$notrace'(context_module(M)), R = M.
t18(R) :- lists:'$notrace'(context_module(M)), R = M.
t19(R) :- '$notrace'(lists:context_module(M)), R = M.
t20(R) :- '$notrace'(user:true), R = ok.
t21(R) :- err('$notrace'(nomodule_x:undefined_pred_x), R).

% '$notrace'/1 and the tracing status
t22(R) :- ( tracing -> R = tracing ; R = not_tracing ).
t23(R) :- '$notrace'(( tracing -> X = tracing ; X = not_tracing )), R = X.
t24(R) :- '$notrace'(notrace), ( tracing -> R = tracing ; R = not_tracing ).
t25(R) :- '$notrace'(current_prolog_flag(debug, D)), R = D.
t26(R) :- '$notrace'('$notrace'(F, S)), '$restore_trace'(F, S), R = ok.
t27(R) :- '$notrace'(( '$notrace'(F, S), '$restore_trace'(F, S) )), R = ok.
t28(R) :- '$notrace'(true), '$notrace'(true), '$notrace'(true), R = three.
t29(R) :- '$notrace'('$notrace'(true)), R = nested.
t30(R) :- '$notrace'('$notrace'(X = 1)), R = X.
t31(R) :- err('$notrace'('$notrace'(fail)), R).
t32(R) :- catch('$notrace'('$notrace'(throw(deep))), E, R = caught(E)).

% notrace/0 and tracing/0
t33(R) :- notrace, R = ok.
t34(R) :- notrace, ( tracing -> R = tracing ; R = not_tracing ).
t35(R) :- notrace, notrace, ( tracing -> R = tracing ; R = not_tracing ).
t36(R) :- err(tracing, R).
t37(R) :- err(notrace, R).
t38(R) :- notrace, current_prolog_flag(debug, D), R = D.
t39(R) :- '$notrace'(notrace), '$notrace'(tracing) -> R = tracing ; R = not_tracing.
t40(R) :- findall(X, ( notrace, member(X, [a, b]) ), L), R = L.
t41(R) :- set_prolog_flag(debug, false), notrace, current_prolog_flag(debug, D), R = D.

% the goal's run through notrace/1 (boot/init.pl) and '$notrace'/1 side by side
t42(R) :- notrace(X = 1), R = X.
t43(R) :- err(notrace(fail), R).
t44(R) :- catch(notrace(throw(baz)), E, R = caught(E)).
t45(R) :- '$notrace'(notrace(X = 1)), R = X.
t46(R) :- notrace('$notrace'(X = 1)), R = X.
