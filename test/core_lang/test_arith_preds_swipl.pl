% ORIGINAL: the rows of test/core_lang/test_arith_preds_swipl.jl — no swipl-devel counterpart.
% test/core_lang/test_arith_preds_swipl.pl — the rows of succ/2 (pl-arith.c), SUCC2: the succ rows of the AR1 line's file of this
% name. Each `tN(R)` is one row; test_arith_preds_swipl.out holds the pin's (swipl 10.1.20, 18168e62) answers: R is the answer
% term, or false, or error(Formal, Context).
ans(T, G, R) :- catch(( G -> R = T ; R = false ), error(E, C), R = error(E, C)).
% --- succ/2
t0(R) :- ans(X, succ(3,X), R).
t1(R) :- ans(X, succ(X,4), R).
t2(R) :- ans(X, succ(0,X), R).
t3(R) :- ans(X, succ(X,0), R).
t4(R) :- ans(X, succ(X,1), R).
t5(R) :- ans(X, succ(2,3), R).
t6(R) :- ans(X, succ(2,4), R).
t7(R) :- ans(X, succ(-1,X), R).
t8(R) :- ans(X, succ(X,-1), R).
t9(R) :- ans(X, succ(a,X), R).
t10(R) :- ans(X, succ(X,a), R).
t11(R) :- ans(X, succ(X,Y), R).
t12(R) :- ans(X, succ(1.0,X), R).
t13(R) :- ans(X, succ(X,1.5), R).
t14(R) :- ans(X, succ(1r3,X), R).
t15(R) :- ans(X, succ(9223372036854775807,X), R).
t16(R) :- ans(X, succ(X,9223372036854775808), R).
t17(R) :- ans(X, succ(36028537109176450000000,X), R).
t18(R) :- ans(X, succ(X,36028537109176450000000), R).
t19(R) :- ans(X, succ(72057594037927935,X), R).
t20(R) :- ans(X, succ(72057594037927936,X), R).
t21(R) :- ans(X, succ(X,72057594037927937), R).
t22(R) :- ans(X, succ(f(x),X), R).
t23(R) :- ans(X, succ(X,f(x)), R).
t24(R) :- ans(X, succ(-100000000000000000000,X), R).
t25(R) :- ans(X, succ(X,-100000000000000000000), R).
t26(R) :- ans(X, succ(100000000000000000000,100000000000000000001), R).
t27(R) :- ans(X, succ(100000000000000000000,5), R).
