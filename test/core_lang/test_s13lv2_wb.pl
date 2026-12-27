% The clauses of test_s13lv2_wb.jl: each is called with void arguments, so each instruction below reads an unbound frame slot.
nop.
one(1).
fast.
slow :- set_prolog_flag(vmi_builtin, false).

b_var(X, O) :- one(X), O = X.
u_vc(X, O) :- nop, X = a, O = X.
u_vv(X, Y, O) :- nop, X = Y, X = 1, O = Y.
u_vv2(X, Y, O) :- nop, Y = X, X = 1, O = Y.
u_fv(X, O) :- nop, Y = X, nop, Y = 1, O = X.
u_var(X, O) :- nop, X = f(Z), Z = 1, O = X.
eq_vv(X, Y, O) :- nop, ( X == Y -> O = same ; X = Y, X == Y -> O = later ; O = no ).
neq_vv(X, Y, O) :- nop, ( X \== Y -> O = differ ; O = no ).
eq_vc(X, O) :- nop, ( X == a -> O = yes ; X = a, X == a -> O = later ; O = no ).
neq_vc(X, O) :- nop, ( X \== a -> O = differ ; O = no ).
a_cf(X, O) :- nop, arg(1, X, A), O = A.
a_vf(I, O) :- T = f(a, b), nop, arg(I, T, A), O = I-A.
a_vf2(X, O) :- one(I), arg(I, X, A), O = A.
p_var(X, O) :- nop, ( var(X) -> O = yes ; O = no ).
p_nonvar(X, O) :- nop, ( nonvar(X) -> O = yes ; O = no ).
und(X, O) :- nop, ( X = 1, fail ; X = 2 ), O = X.
und2(X, O) :- nop, ( one(X), fail ; var(X), X = 3 ), O = X.

:- meta_predicate mq(0, -).
mq(X, O) :- nop, X = _:G, G = 1, O = X.

h_f(f(X, Y), O) :- X = Y, X = 1, O = Y.
h_l([x, Y], O) :- Y = 1, O = Y.
h_ff([X|Y], O) :- X = Y, X = 1, O = Y.
h_c(a, O) :- nop, O = yes.
h_i(5, O) :- nop, O = yes.
h_alt([], O) :- O = nil.
h_alt([_|_], O) :- O = list.
h_same(X, X, O) :- X = 1, O = X.

l_var(X, Y, O) :- one(X), l2(Y, Y, O).
l2(A, B, O) :- A = 1, O = B.
