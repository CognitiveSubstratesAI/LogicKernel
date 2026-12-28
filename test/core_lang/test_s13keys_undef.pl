% S13UPROWS8: how often a call of an undefined, imported predicate asks the exception hook (pl-proc.c trapUndefined), 11.1.0. The exporter does not
% define the predicate and the hook answers `retry` without defining it, so each trap asks twice and prints "exception handler failed to define" once.
% The first call runs S_VIRGIN; the later ones run S_UNDEF, which does not trap. I_LCALL (pl-vmi.c) traps before it looks at the supervisor, and
% depart_alerted traps again while a signal is pending or the debugger is on. Each row t_Id(R) answers the counts of its calls.
% The message goes through pl-init.c warning(), which starts the tracer when debug_on_error is on.
:- set_prolog_flag(debug_on_error, false).
:- dynamic s13_u/1.
:- multifile user:exception/3.
:- dynamic user:exception/3.
user:exception(undefined_predicate, s13_ua:_/1, retry) :- retract(s13_u(K)), K1 is K+1, assertz(s13_u(K1)).
:- s13_ua:export((p1/1, p2/1, p3/1, p4/1, p5/1)), s13_ub:import(s13_ua:p1/1), s13_ub:import(s13_ua:p2/1), s13_ub:import(s13_ua:p3/1), s13_ub:import(s13_ua:p4/1),
   s13_ub:import(s13_ua:p5/1).
:- '$set_source_module'(_, s13_ub).
c1 :- p1(x), true.
c2 :- p2(x).
c3 :- p3(x), true.
c4 :- p4(x), true.
c5 :- p5(x), true.
:- '$set_source_module'(_, user).
n(G, K) :- retractall(s13_u(_)), assertz(s13_u(0)), catch(s13_ub:G, error(E, _), true), s13_u(K0), ( nonvar(E), E = existence_error(procedure, _) -> K = K0 ; K = other(K0, E) ).
% a call with a signal of this thread pending: sig_atomic/1 does not run it
s(G, K) :- thread_self(M), sig_atomic(( thread_signal(M, true), n(G, K) )).
t_call(R) :- n(c1, A), n(c1, B), n(c1, C), format(atom(R), "~w", [[A, B, C]]).
t_last_call(R) :- n(c2, A), n(c2, B), n(c2, C), format(atom(R), "~w", [[A, B, C]]).
t_signal(R) :- n(c3, A), s(c3, B), n(c3, C), s(c3, D), format(atom(R), "~w", [[A, B, C, D]]).
t_collect(R) :- n(c4, A), garbage_collect_clauses, n(c4, B), garbage_collect_atoms, garbage_collect, n(c4, C), format(atom(R), "~w", [[A, B, C]]).
t_message(R) :- n(c5, A), phrase('$messages':translate_message(error(existence_error(procedure, s13_ua:p5/1), _)), _), n(c5, B), format(atom(R), "~w", [[A, B]]).

go :- rows(L), forall(member(G, L), ( call(G, R) -> format("~w ~w~n", [G, R]) ; format("~w failed~n", [G]) )).
rows([t_call, t_last_call, t_signal, t_collect, t_message]).
