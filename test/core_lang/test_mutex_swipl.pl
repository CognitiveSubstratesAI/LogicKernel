% ORIGINAL: the rows of test/core_lang/test_mutex_swipl.jl (THR-M1; the predicates are pl-mutex.c's: mutex_create/1,2, mutex_destroy/1,
% mutex_lock/1, mutex_trylock/1, mutex_unlock/1, mutex_unlock_all/0, mutex_property/2, with_mutex/2).
% test/core_lang/test_mutex_swipl.pl - the rows. Each `t_<id>(R)` is one row, run in order in ONE database (a row names its own
% mutexes: the table persists across rows); test_mutex_swipl.out holds swipl 10.1.20's answers (`ok`, then one line per row: its name
% and every solution), as the test's driver prints them. An error is caught inside the row and answered as raised(Formal); an
% anonymous mutex is never printed (blob/2, `X == M`). t_m01-t_m56: the main thread's behaviour (create, lock, unlock, trylock, destroy,
% the status, the type/instantiation/domain errors, the enumeration, unlock_all, the error contexts). t_w01-t_w16: with_mutex/2
% (the mutex examined, created, locked around the goal and released after failure and exception; its destroy while it is held).

m_lock_n(0, _) :- !.
m_lock_n(N, M) :- mutex_lock(M), N1 is N-1, m_lock_n(N1, M).

t_m01(R) :- catch((mutex_create(mx01), mutex_property(mx01, alias(R))), error(SsuE, _), R = raised(SsuE)).
t_m02(R) :- catch((mutex_create(M), blob(M, R)), error(SsuE, _), R = raised(SsuE)).
t_m03(R) :- catch((mutex_create(M), \+ mutex_property(M, alias(_)), R = no_alias), error(SsuE, _), R = raised(SsuE)).
t_m04(R) :- catch((mutex_create(mx04), mutex_property(mx04, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m05(R) :- catch((mutex_create(f(x))), error(SsuE, _), R = raised(SsuE)).
t_m06(R) :- catch((mutex_create(mx06), mutex_create(mx06)), error(SsuE, _), R = raised(SsuE)).
t_m07(R) :- catch((mutex_create(M, [alias(mx07)]), R = M), error(SsuE, _), R = raised(SsuE)).
t_m08(R) :- catch((mutex_create(mx08, [alias(mx08b)])), error(SsuE, _), R = raised(SsuE)).
t_m09(R) :- catch((mutex_create(_, [alias(1)])), error(SsuE, _), R = raised(SsuE)).
t_m10(R) :- catch((mutex_create(M, []), blob(M, R)), error(SsuE, _), R = raised(SsuE)).
t_m11(R) :- catch((mutex_create(mx11), mutex_lock(mx11), mutex_lock(mx11), mutex_property(mx11, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m12(R) :- catch((mutex_create(mx12), mutex_lock(mx12), mutex_lock(mx12), mutex_unlock(mx12), mutex_property(mx12, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m13(R) :- catch((mutex_create(mx13), mutex_lock(mx13), mutex_unlock(mx13), mutex_property(mx13, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m14(R) :- catch((mutex_create(mx14), mutex_unlock(mx14)), error(SsuE, _), R = raised(SsuE)).
t_m15(R) :- catch((mutex_unlock(mx15)), error(SsuE, _), R = raised(SsuE)).
t_m16(R) :- catch((mutex_destroy(mx16)), error(SsuE, _), R = raised(SsuE)).
t_m17(R) :- catch((mutex_lock(mx17), mutex_property(mx17, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m18(R) :- catch((mutex_trylock(mx18), mutex_trylock(mx18), mutex_property(mx18, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m19(R) :- catch((mutex_create(mx19), mutex_destroy(mx19), mutex_property(mx19, status(_))), error(SsuE, _), R = raised(SsuE)).
t_m20(R) :- catch((mutex_create(mx20), mutex_lock(mx20), mutex_destroy(mx20), mutex_property(mx20, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m21(R) :- catch((mutex_create(mx21), mutex_lock(mx21), mutex_destroy(mx21), mutex_unlock(mx21), catch(mutex_property(mx21, status(_)), error(E, _), R = E)), error(SsuE, _), R = raised(SsuE)).
t_m22(R) :- catch((mutex_lock(_)), error(SsuE, _), R = raised(SsuE)).
t_m23(R) :- catch((mutex_lock(f(x))), error(SsuE, _), R = raised(SsuE)).
t_m24(R) :- catch((mutex_lock(1)), error(SsuE, _), R = raised(SsuE)).
t_m25(R) :- catch((mutex_lock([])), error(SsuE, _), R = raised(SsuE)).
t_m26(R) :- catch((mutex_create(mx26), mutex_property(mx26, foo(x))), error(SsuE, _), R = raised(SsuE)).
t_m27(R) :- catch((mutex_create(mx27), mutex_property(mx27, 3)), error(SsuE, _), R = raised(SsuE)).
t_m28(R) :- catch((mutex_property(_, foo(1))), error(SsuE, _), R = raised(SsuE)).
t_m29(R) :- catch((mutex_create(mx29), findall(P, mutex_property(mx29, P), R)), error(SsuE, _), R = raised(SsuE)).
t_m30(R) :- catch((mutex_create(M), findall(P, mutex_property(M, P), R)), error(SsuE, _), R = raised(SsuE)).
t_m31(R) :- catch((mutex_create(mx31), mutex_lock(mx31), findall(P, mutex_property(mx31, P), R)), error(SsuE, _), R = raised(SsuE)).
t_m32(R) :- catch((mutex_create(mxe_b), mutex_create(mxe_a), mutex_create(mxe_c), mutex_lock(mxe_b), findall(A-S, (mutex_property(M, alias(A)), sub_atom(A, 0, _, _, mxe_), mutex_property(M, status(S))), L0), msort(L0, R)), error(SsuE, _), R = raised(SsuE)).
t_m33(R) :- catch((mutex_create(mx33), mutex_lock(mx33), mutex_lock(mx33), mutex_unlock_all, mutex_property(mx33, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m34(R) :- catch((mutex_create(mx34), mutex_lock(mx34), mutex_unlock_all, mutex_unlock(mx34)), error(SsuE, _), R = raised(SsuE)).
t_m35(R) :- catch((mutex_create(mx35), mutex_destroy(mx35), mutex_create(mx35), mutex_property(mx35, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m36(R) :- catch((mutex_create(M), mutex_destroy(M), catch(mutex_lock(M), error(existence_error(mutex, X), _), true), ( X == M -> R = same ; R = other )), error(SsuE, _), R = raised(SsuE)).
t_m37(R) :- catch((mutex_create(M), mutex_lock(M), mutex_property(M, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m38(R) :- catch((mutex_create(M), m_lock_n(7, M), findall(x, (mutex_property(X, status(locked(main, 7))), X == M), R)), error(SsuE, _), R = raised(SsuE)).
t_m39(R) :- catch((mutex_trylock(f(x))), error(SsuE, _), R = raised(SsuE)).
t_m40(R) :- catch((mutex_create(M), mutex_lock(M), mutex_destroy(M), mutex_unlock(M), catch(mutex_unlock(M), error(existence_error(mutex, X), _), true), ( X == M -> R = gone ; R = other )), error(SsuE, _), R = raised(SsuE)).
t_m41(R) :- catch((mutex_create(mx41), mutex_lock(mx41), mutex_destroy(mx41), mutex_lock(mx41), mutex_unlock(mx41), mutex_property(mx41, status(R))), error(SsuE, _), R = raised(SsuE)).
t_m42(R) :- catch((mutex_create(_, foo)), error(SsuE, _), R = raised(SsuE)).
t_m43(R) :- catch((mutex_create(M, [alias(mx43), unknown(1)]), R = M), error(SsuE, _), R = raised(SsuE)).
t_m44(R) :- catch((mutex_create(_, [alias(_)])), error(SsuE, _), R = raised(SsuE)).
t_m45(R) :- catch((mutex_create(mx45), mutex_property(mx45, alias(other))), error(SsuE, _), R = raised(SsuE)).
t_m46(R) :- catch((mutex_create(M), mutex_property(M, status(locked(_, _)))), error(SsuE, _), R = raised(SsuE)).
t_m47(R) :- catch((mutex_create(mx47), mutex_lock(mx47), mutex_property(mx47, status(locked(B, C))), R = B-C), error(SsuE, _), R = raised(SsuE)).
t_m48(R) :- catch((mutex_create(mx48), mutex_lock(mx48), mutex_property(mx48, status(locked(other, 1)))), error(SsuE, _), R = raised(SsuE)).
t_m49(R) :- catch((mutex_create([]), R = created), error(SsuE, _), R = raised(SsuE)).
t_m50(R) :- catch((mutex_create(1)), error(SsuE, _), R = raised(SsuE)).
t_m51(R) :- catch((mutex_trylock(mx51), mutex_unlock(mx51), mutex_unlock(mx51)), error(SsuE, _), R = raised(SsuE)).
t_m52(R) :- catch((mutex_create(mx52), catch(mutex_unlock(mx52), error(_, context(P, Msg)), true), R = P-Msg), error(SsuE, _), R = raised(SsuE)).
t_m53(R) :- catch((catch(mutex_create(f(x)), error(_, context(P, _)), true), R = P), error(SsuE, _), R = raised(SsuE)).
t_m54(R) :- catch((catch(mutex_lock(f(x)), error(_, context(P, _)), true), R = P), error(SsuE, _), R = raised(SsuE)).
t_m55(R) :- catch((catch(mutex_create(mx55, [alias(mx55b)]), error(_, context(P, Msg)), true), R = P-Msg), error(SsuE, _), R = raised(SsuE)).
t_m56(R) :- catch((mutex_create(mx56), mutex_lock(mx56), mutex_lock(mx56), mutex_unlock_all, mutex_unlock(mx56)), error(SsuE, _), R = raised(SsuE)).
t_w01(R) :- catch((with_mutex(_, R = z)), error(SsuE, _), R = raised(SsuE)).
t_w02(R) :- catch((with_mutex(1.5, R = z)), error(SsuE, _), R = raised(SsuE)).
t_w03(R) :- catch((with_mutex(f(x), R = z)), error(SsuE, _), R = raised(SsuE)).
t_w04(R) :- catch((with_mutex(mw04, true), mutex_property(mw04, status(R))), error(SsuE, _), R = raised(SsuE)).
t_w05(R) :- catch((with_mutex(mw05, mutex_property(mw05, status(R)))), error(SsuE, _), R = raised(SsuE)).
t_w06(R) :- catch((catch(with_mutex(mw06, throw(oops)), E, R = caught(E))), error(SsuE, _), R = raised(SsuE)).
t_w07(R) :- catch((catch(with_mutex(mw07, throw(oops)), _, true), mutex_property(mw07, status(R))), error(SsuE, _), R = raised(SsuE)).
t_w08(R) :- catch((with_mutex(mw08, with_mutex(mw08, mutex_property(mw08, status(R))))), error(SsuE, _), R = raised(SsuE)).
t_w09(R) :- catch((with_mutex(mw09, fail), mutex_property(mw09, status(R))), error(SsuE, _), R = raised(SsuE)).
t_w10(R) :- catch((mutex_create(mw10), mutex_lock(mw10), with_mutex(mw10, mutex_property(mw10, status(R)))), error(SsuE, _), R = raised(SsuE)).
t_w11(R) :- catch((mutex_create(mw11), mutex_lock(mw11), with_mutex(mw11, true), mutex_property(mw11, status(R))), error(SsuE, _), R = raised(SsuE)).
t_w12(R) :- catch((mutex_create(M), with_mutex(M, mutex_property(M, status(R)))), error(SsuE, _), R = raised(SsuE)).
t_w13(R) :- catch((mutex_create(mw13), mutex_destroy(mw13), with_mutex(mw13, mutex_property(mw13, status(R)))), error(SsuE, _), R = raised(SsuE)).
t_w14(R) :- catch((with_mutex(mw14, mutex_destroy(mw14)), catch(mutex_property(mw14, status(_)), error(E, _), R = E)), error(SsuE, _), R = raised(SsuE)).
t_w15(R) :- catch((with_mutex(mw15, true), mutex_destroy(mw15), catch(mutex_property(mw15, status(_)), error(E, _), R = E)), error(SsuE, _), R = raised(SsuE)).
t_w16(R) :- catch((with_mutex(mw16, mutex_unlock(mw16)), mutex_property(mw16, status(R))), error(SsuE, _), R = raised(SsuE)).
