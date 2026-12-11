% VMIPLAN1 probe (swipl 10.1.20, the 18168e62 pin build): the `vmi_builtin=false` branches of pl-vmi.c (B_EQ_VV, B_EQ_VC, B_NEQ_VV,
% B_NEQ_VC, C_FASTCOND, I_FAIL, I_TRUE, I_VAR .. I_CALLABLE (TYPE_TEST), A_ADD_FC, arg3_fast (B_ARG_CF/VF), and LD->slow_unify of the
% unify family). With the flag false each instruction CALLS the predicate (a frame, hence one more inference). The measure is the one of
% test/core_lang/test_arg_body_swipl.jl (ag_infd): inferences with the flag false minus with it true, per goal call(G), repeated; the `true` baseline is printed.
% Run: swipl -q -g "consult('probe_vmi_builtin.pl'),run" -t halt
:- dynamic t_eq_vv/2, t_eq_vc/1, t_neq_vv/2, t_neq_vc/1, t_var/1, t_nonvar/1, t_true/0, t_fail/0, t_int/1, t_atom/1, t_callable/1,
           t_cond/1, t_unify/2, t_cut/1, t_user/0, t_arith_err/1, t_cmp_err/1, t_eq_cyc/0, to_isadd/2, to_isadd2/2, to_cmp/2,
           to_arg/2, to_arg2/2, t_number/1, t_float/1, t_string/1, t_compound/1, t_atomic/1, t_rational/1.

t_eq_vv(X, Y) :- X == Y.
t_eq_vc(X) :- X == a.
t_neq_vv(X, Y) :- X \== Y.
t_neq_vc(X) :- X \== a.
t_var(X) :- var(X).
t_nonvar(X) :- nonvar(X).
t_int(X) :- integer(X).
t_rational(X) :- rational(X).
t_float(X) :- float(X).
t_number(X) :- number(X).
t_atomic(X) :- atomic(X).
t_atom(X) :- atom(X).
t_string(X) :- string(X).
t_compound(X) :- compound(X).
t_callable(X) :- callable(X).
t_true :- true.
t_fail :- ( fail ; true ).
t_cond(X) :- ( X == a -> true ; true ).
t_unify(X, Y) :- X = Y.
t_cut(X) :- ( X = 1, ! ; true ).
t_user :- t_true.
t_arith_err(X) :- _ is X + 1.
t_cmp_err(X) :- X < 1.
t_eq_cyc :- X = f(X), Y = f(Y), X == Y.
:- set_prolog_flag(optimise, true).   % A_ADD_FC and B_ARG_CF/VF are only emitted when optimising
to_isadd(X, Y) :- Z is X + 1, Y = Z.
to_isadd2(X, Y) :- Z is X + 2, Z > 0, Y = Z.
to_cmp(X, Y) :- X < Y.
to_arg(T, A) :- arg(1, T, X), A = X.
to_arg2(T, A) :- arg(2, T, X), arg(1, T, _), A = X.
:- set_prolog_flag(optimise, false).

inf(G, D) :- statistics(inferences, I0), ( call(G) -> true ; true ), statistics(inferences, I1), D is I1 - I0.
infd(G, R) :- inf(G, D1), set_prolog_flag(vmi_builtin, false), inf(G, D2), set_prolog_flag(vmi_builtin, true), R is D2 - D1.
out(G, R) :- catch(( call(G) -> R = true ; R = false ), E, R = ex(E)).
off(G, R) :- set_prolog_flag(vmi_builtin, false), out(G, R), set_prolog_flag(vmi_builtin, true).

cases([ t_eq_vv(a,a), t_eq_vc(a), t_neq_vv(a,b), t_neq_vc(b), t_var(_), t_nonvar(a), t_int(1), t_rational(1), t_float(1.5), t_number(1),
        t_atomic(a), t_atom(a), t_string("s"), t_compound(f(x)), t_callable(a), t_true, t_fail, t_cond(a), t_cond(b), t_unify(_,a), t_cut(1),
        t_user, to_isadd(1,_), to_isadd2(1,_), to_cmp(1,2), to_arg(f(1),_), to_arg2(f(1,2),_) ]).
results([ t_arith_err(a), t_cmp_err(a), t_eq_cyc, t_nonvar(_), t_var(a), t_neq_vv(a,a), t_eq_vc(b), to_isadd(a,_), to_arg(a,_), t_unify(a,b) ]).

run :-
    current_prolog_flag(vmi_builtin, F0), format("default ~q~n", [F0]),
    infd(true, B0), format("baseline delta of call(true): ~w~n", [B0]),
    cases(Cs), forall(member(C, Cs), ( infd(C, R), format("delta ~w ~q~n", [R, C]) )),
    results(Rs), forall(member(G, Rs), ( out(G, R1), off(G, R2), format("result ~q | ~q ~q~n", [R1, R2, G]) )),
    debug, current_prolog_flag(vmi_builtin, F1), format("after debug/0 ~q~n", [F1]),
    nodebug, current_prolog_flag(vmi_builtin, F2), format("after nodebug/0 ~q~n", [F2]).
