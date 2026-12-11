% VMIPLAN1 probe: LD->slow_unify (pl-wam.c updateAlerted) is refreshed by debug/0 (pl-pro.c debugmode), NOT by set_prolog_flag(vmi_builtin, _).
% The measure: inferences of call(G) in normal mode minus in debug/0 mode (both then restored), minus the same for `true`.
% Run: swipl -q -g "consult('probe_slow_unify.pl'),run" -t halt
:- dynamic t_unify/2, t_unify2/2, t_eqvv/2, t_true/0.
t_unify(X, Y) :- X = Y.
t_unify2(X, Y) :- Z = X, Y = Z.
t_eqvv(X, Y) :- X == Y.
t_true :- true.
inf(G, D) :- statistics(inferences, I0), ( call(G) -> true ; true ), statistics(inferences, I1), D is I1 - I0.
dbg(G, R) :- inf(G, N), debug, inf(G, Dd), nodebug, R is Dd - N.
run :- dbg(true, B), format("baseline ~w~n", [B]),
       forall(member(G, [t_unify(a,a), t_unify(_,a), t_unify2(a,_), t_eqvv(a,a), t_true]), ( dbg(G, R), D is R - B, format("debug-minus-normal ~w ~q~n", [D, G]) )).
