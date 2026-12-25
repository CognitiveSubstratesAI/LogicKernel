% The programs of test_s13lvt_swipl.jl: unbound local variables held over frames, choice points and library predicates.
% A head argument that the caller leaves void is a frame slot (B_VOID).
fast.
slow :- set_prolog_flag(vmi_builtin, false).
nop.
fresh(_, _, _).

% two arguments unified in a head (H_VAR): the engine's own unify on the two dereferenced places
same(A, A).

% a local variable against a global one, in both orders
vg1(X, R) :- T = f(G), same(X, G), G = 1, R = T-X.
vg2(X, R) :- T = f(G), same(G, X), X = 2, R = T-G.
t_vg(R) :- vg1(_, A), vg2(_, B), R = [A, B].

% the caller's variable is bound to a deeper frame's variable and that frame ends
in1(X) :- same(X, _), nop.
dp(X, Y, R) :- in1(X), fresh(1, 2, 3), var(X), var(Y), X \== Y, X = a, var(Y), Y = b, R = X-Y.
t_dp(R) :- dp(_, _, R).

% a binding of two local variables is undone: they are two variables again
uv(X, Y, R) :- ( same(X, Y), fail ; X \== Y ), X = 1, var(Y), Y = 2, R = X-Y.
t_uv(R) :- uv(_, _, R).

% setarg/3 on the cell a local variable refers to: the variable reads the new value, the undo gives it back
sa(X, R) :- T = f(X), ( setarg(1, T, a), X == a, fail ; var(X) ), setarg(1, T, b), R = X-T.
t_sa(R) :- sa(_, R).

% b_setval/2 on a term holding a local variable
bs(X, R) :- b_setval(lvk, f(X)), ( X = 1, fail ; true ), b_getval(lvk, f(Y)), Y == X, X = 7, b_getval(lvk, R).
t_bs(R) :- bs(_, R).

% findall/3 copies the frame's variables; its solutions do not bind them
fa(X, Y, R) :- findall(X-Y-X, true, [A-B-C]), A == C, A \== B, A \== X, B \== Y, var(X), findall(X, (X = 1 ; X = 2), R), var(X).
t_fa(R) :- fa(_, _, R).

% a ball holding local variables of a frame the unwinding drops
th(X) :- Y = Z, throw(b(X, X, Y, Z)).
t_th(R) :- catch(th(_), b(A, B, C, D), true), ( var(A), A == B, C == D, A \== C -> R = ok ; R = b(A, B, C, D) ).

% the record database copies local variables
rc(X, Y, R) :- recorda(lvk, f(X, Y, X), Ref), recorded(lvk, f(A, B, C), Ref), erase(Ref), A == C, A \== B, A \== X, var(X), R = ok.
t_rc(R) :- rc(_, _, R).

% globalised inside a choice point: the undo must give the slot back before the cell is used again
gz(X, R) :- ( term_variables(X, _), fail ; true ), T = f(a, b), var(X), X = 1, R = T-X.
t_gz(R) :- gz(_, R).
