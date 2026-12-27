% The programs of test_s13lv6_swipl.jl: first variables whose slot stays unbound (C_VAR, C_VAR_N, B_UNIFY_FIRSTVAR, T_TRIE_GEN2/3).
fast.
slow :- set_prolog_flag(vmi_builtin, false).

nop.
a(1).
a(2).

% C_VAR: X is first in one branch only.
cv(N, X, Y) :- ( N =:= 1 -> X0 = a ; nop ), X = X0, Y = N.
t_cv1(R) :- cv(1, R, _).
t_cv2(R) :- cv(2, X, _), ( var(X) -> R = unbound ; R = X ).
t_cv3(R) :- ( fail -> X = 1 ; nop ), ( var(X) -> X = f(Z), Z = 2, R = X ; R = no ).
t_cv4(R) :- ( fail -> X = 1 ; nop ), findall(X, a(X), R).
t_cv5(R) :- ( fail -> X = 1 ; nop ), ( X = 3, fail ; var(X), R = undone ).
t_cv6(R) :- ( fail -> X = 1 ; nop ), Y = X, ( Y == X -> Y = s, R = X ; R = differ ).
t_cv7(R) :- ( fail -> X = 1 ; nop ), T = g(X, X), X = 4, R = T.

% C_VAR_N: three variables at once.
cn(N, R) :- ( N =:= 1 -> A = 1, B = 2, C = 3 ; nop ), nop, r3(A, B, C, R).
r3(A, B, C, R) :- ( var(A), var(B), var(C), A \== B, B \== C -> A = x, C = z, B = y, R = v(A, B, C) ; R = b(A, B, C) ).
t_cn1(R) :- cn(1, R).
t_cn2(R) :- cn(2, R).
t_cn3(R) :- ( fail -> A = 1, B = 2, C = 3 ; nop ), A = B, B = C, C = 7, R = [A, B, C].

% B_UNIFY_FIRSTVAR: a first variable against a compound.
t_uf1(R) :- X = f(Y, Y), Y = 1, R = X.
t_uf2(R) :- X = [A, B|T], A = 1, B = 2, T = [], R = X.
t_uf3(R) :- ( X = f(_), fail ; nop ), ( var(X) -> R = undone ; R = X ).
t_uf4(R) :- a(N), X = p(N, _), X = p(2, q), R = X.
t_uf5(R) :- X = "str", Y = 1.5, Z = 12345678901234567890, R = [X, Y, Z].
t_uf6(R) :- X = f(g(h(Z))), garbage_collect, Z = 1, R = X.

% A collection while the slots are unbound, and the undo of a slot after it.
t_gc1(R) :- ( fail -> X = 1 ; nop ), garbage_collect, X = f(a), garbage_collect, R = X.
t_gc2(R) :- ( fail -> X = 1 ; nop ), ( X = f(a), garbage_collect, fail ; garbage_collect, var(X), R = undone ).

% The variables of a compiled trie: first and later occurrences.
tr(Ks, T) :- trie_new(T), forall(member(K, Ks), trie_insert(T, K)).
t_tr1(R) :- tr([f(_, a)], T), findall(X, (trie_gen_compiled(T, f(X, Y)), Y == a, X = 1), R).
t_tr2(R) :- tr([f(Z, Z)], T), findall(X-Y, (trie_gen_compiled(T, f(X, Y)), X = 1), R).
t_tr3(R) :- tr([f(Z, W, Z, W)], T), findall(X-Y, trie_gen_compiled(T, f(1, 2, X, Y)), R).
t_tr4(R) :- tr([f(Z, Z), f(b, c), f(d, d)], T), findall(X, trie_gen_compiled(T, f(X, d)), L), length(L, R).
t_tr5(R) :- tr([f(Z, Z)], T), ( trie_gen_compiled(T, f(1, 2)) -> R = yes ; R = no ).
t_tr6(R) :- trie_new(T), trie_insert(T, g(Z, Z), v1), findall(X-V, trie_gen_compiled(T, g(X, k), V), R).
t_tr7(R) :- tr([f(Z, g(Z, W), W)], T), findall(A, (trie_gen_compiled(T, A), garbage_collect, A = f(1, _, 2)), R).

:- table tb/2.
tb(X, X).
tb(_, 3).
t_tb(R) :- findall(X, tb(X, 3), L), length(L, R).

% The clause's first variables cleared for the message of a determinism error.
:- det(dt/1).
dt(X) :- a(X), Y = f(X), nop(Y).
nop(_).
t_dt(R) :- catch(dt(_), error(E, _), true), R = E.

% Bytes of global stack: C_VAR and C_VAR_N take none beyond the same clause without the variables.
g0(D) :- statistics(globalused, A), ( fail -> true ; nop ), statistics(globalused, B), D is B-A.
g1(D) :- statistics(globalused, A), ( fail -> X = 1 ; nop ), statistics(globalused, B), D is B-A, nop(X).
g3(D) :- statistics(globalused, A), ( fail -> X = 1, Y = 1, Z = 1 ; nop ), statistics(globalused, B), D is B-A, r3(X, Y, Z, _).
t_gu(R) :- g0(D0), g1(D1), g3(D3), V1 is D1-D0, V3 is D3-D0, R = [V1, V3].
