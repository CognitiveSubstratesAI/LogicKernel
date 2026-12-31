:- dynamic(fact/1).
% The programs of test_s13lv5_swipl.jl: every void argument below is an unbound frame slot (B_VOID, L_VOID).
fast.
slow :- set_prolog_flag(vmi_builtin, false).

e(X, Y) :- X = Y, X == Y, Y = 1, X == 1.
u(X) :- var(X), ( X = 1, fail ; X = 2 ), X == 2.
c(X) :- catch((X = 1, throw(b)), b, true), var(X).
f(X) :- functor(X, a, 2), X = a(_, _).
o(X, Y) :- compare(O, X, Y), O \== (=).
n(X) :- \+ \+ X = 1, var(X).
gv(X) :- b_setval(v, X), b_getval(v, Y), X == Y.
m(X, L) :- findall(X, true, L).

t_e(ok) :- e(_, _).
t_u(ok) :- u(_).
t_c(ok) :- c(_).
t_f(ok) :- f(_).
t_o(ok) :- o(_, _).
t_n(ok) :- n(_).
t_gv(ok) :- gv(_).
t_m(R) :- m(_, L), L = [Z], ( var(Z) -> R = ok ; R = Z ).
t_all(ok) :- e(_, _), u(_), c(_), f(_), o(_, _), n(_), gv(_), m(_, L), L = [Z], var(Z).

% foreign predicates called with voids directly
t_unify(ok) :- call_unify(_, _).
call_unify(X, Y) :- =(X, Y), X == Y.
t_same(ok) :- _ = _.
t_cmp(R) :- compare(O, _, _), ( O == (=) -> R = equal ; R = differ ).
t_functor(ok) :- functor(_, a, 2).
t_ct(R) :- copy_term(_, f(X, Y), V, T), ( var(V), T = f(A, B), A == X, B == Y -> R = shared ; R = copied ).
t_ct2(R) :- copy_term(_, Y), ( var(Y) -> R = ok ; R = Y ).
t_tv(R) :- term_variables(_, L), L = [V], ( var(V) -> R = one ; R = V ).
t_ground(R) :- ( ground(_) -> R = yes ; R = no ).
t_variant(R) :- ( _ =@= _ -> R = yes ; R = no ).
t_unifiable(R) :- unifiable(_, _, L), length(L, R).
t_canc(R) :- ( ?=(_, _) -> R = yes ; R = no ).
t_assert(R) :- assertz(fact(_)), fact(X), ( var(X) -> R = ok ; R = X ).

t_freeze(ok) :- freeze(_, true).
fz(X, R) :- freeze(X, R = woken), X = 1.
t_fz(R) :- fz(_, R).

% a void live in the continuation
sh(X, R) :- shift(b), X = 1, R = X.
t_shift(R) :- reset(sh(_, R), b, C), call(C).
t_shift2(R) :- reset(sh(_, R0), b, C), copy_term(C-R0, C2-R2), call(C2), call(C), R = R0-R2.

:- meta_predicate mq(0, -), mq2(0, -).
mq(X, O) :- ( X = M:G, var(G) -> O = M ; O = no ).
mq2(X, O) :- mq(X, O).
t_mq(R) :- mq(_, R).
t_mq2(R) :- mq2(_, R).

oc(X, R) :- X = f(Y), Y = 1, R = X.
oc2(X, Y, R) :- X = Y, ( X = g(Y) -> R = cyclic ; R = refused ).
t_oc(R) :- with_oc(true, oc(_, R)).
t_oc2(R) :- with_oc(true, oc2(_, _, R)).
t_oc3(R) :- catch(with_oc(error, oc2(_, _, _)), error(E, _), true), functor(E, R, _).
with_oc(V, G) :-
    set_prolog_flag(occurs_check, V),
    catch(G, E, ( set_prolog_flag(occurs_check, false), throw(E) )),
    set_prolog_flag(occurs_check, false).

% the last call passes the void on (L_VOID), a long deterministic recursion
lv(0, _) :- !.
lv(N, _) :- N1 is N - 1, lv(N1, _).
t_lv(ok) :- lv(1000, _).
last(X, R) :- fast, lb(_, X, R).
lb(A, B, R) :- A = B, B = 1, R = A.
t_last(R) :- last(_, R).
lw(N, R) :- N > 0, !, N1 is N - 1, lw2(_, N1, R).
lw(_, done).
lw2(X, N, R) :- X = N, X == N, lw(X, R).
t_lw(R) :- lw(50, R).

% the collector with a void argument live in the frame
gc1(X, R) :- garbage_collect, X = f(Y), garbage_collect, Y = 1, R = X.
t_gc(R) :- gc1(_, R).
gc2(X, Y, R) :- X = Y, garbage_collect, X = 1, garbage_collect, R = Y.
t_gc2(R) :- gc2(_, _, R).
gc3(X, R) :- ( X = 1, garbage_collect, fail ; garbage_collect, var(X), X = 2 ), R = X.
t_gc3(R) :- gc3(_, R).

% bytes of the global stack a void argument costs, against a call without one: none in a frame slot, two cells for f(_)
b(_).
b(_, _).
b(_, _, _).
use(_).
d1(D) :- statistics(globalused, A), b(X), statistics(globalused, B), use(X), D is B-A.
d2(D) :- statistics(globalused, A), b(_, X), statistics(globalused, B), use(X), D is B-A.
d3(D) :- statistics(globalused, A), b(_, _, X), statistics(globalused, B), use(X), D is B-A.
df(D) :- statistics(globalused, A), b(f(_), X), statistics(globalused, B), use(X), D is B-A.
t_gu(R) :- d1(D1), d2(D2), d3(D3), df(D4), V2 is D2-D1, V3 is D3-D1, VF is D4-D1, R = [V2, V3, VF].

% L_VAR copies a slot that is itself the unbound variable: p2(Y, Y) as a last call loses the sharing when the
% caller passed a void argument (t_kd, t_kdh), and keeps it for a named variable (t_kdn) or under a choice point (t_kdc).
p(X, Y) :- foo(X), p2(Y, Y).
foo(_).
p2(A, B) :- A = 1, kd(B).
kd(B) :- ( var(B) -> nb_setval(kd, unbound) ; nb_setval(kd, B) ).
t_kd(R) :- p(_, _), nb_getval(kd, R).
two(_).
two(_).
pc(X, Y) :- two(X), p2(Y, Y).
r(_, Y) :- p2(Y, Y).
t_kdc(R) :- pc(_, _), nb_getval(kd, R).
t_kdh(R) :- r(a, _), nb_getval(kd, R).
t_kdn(R) :- p(_, Y), use(Y), nb_getval(kd, R).
