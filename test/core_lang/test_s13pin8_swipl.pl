% The rows of test_s13pin8_swipl.jl: t<N>(R), one answer each; the values are swipl 11.1.0's (af9e2e7e).
uv(X, Y) :- X = Y.

% the body unification of two variables of the clause, under each value of occurs_check
t1(R) :- ( uv(X, f(X)), cyclic_term(X) -> R = cyclic ; R = no ).
t2(R) :- ( uv(a, b) -> R = yes ; R = no ).
t3(R) :- freeze(X, R = woken(X)), uv(X, 1).
t4(R) :- set_prolog_flag(occurs_check, true), ( uv(X, f(X)) -> R = yes ; R = no ), set_prolog_flag(occurs_check, false).
t5(R) :- set_prolog_flag(occurs_check, error),
    catch(( uv(X, f(X)) -> R = yes ; R = no ), error(E, _), ( functor(E, N, _), R = N )),
    set_prolog_flag(occurs_check, false).
t6(R) :- uv(f(A, b), f(a, B)), R = r(A, B).
t7(R) :- ( uv(f(A, b), f(a, c)) -> R = yes ; R = A ), ( var(A) -> R = unbound ; true ).
