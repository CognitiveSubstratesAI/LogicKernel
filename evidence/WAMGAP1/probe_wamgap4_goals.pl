% WAMGAP4: what prolog:break_hook/7 receives as Goal, per opcode family (swipl 10.1.20, optimise=true).
% Run: swipl probe_wamgap4_goals.pl  (stdout -> probe_wamgap4_goals.out). The hook records and answers `continue`.
:- set_prolog_flag(optimise, true).
:- dynamic seen/4.
:- multifile prolog:break_hook/7.
prolog:break_hook(_Clause, PC, _Fr, _Ch, Goal, Debug, continue) :-
    ( current_prolog_flag(optimise, _) -> true ; true ),
    assertz(seen(PC, Goal, Debug, x)).
bar(_).
bar2(_, _).
t_call(X)      :- bar(X).
t_depart(X)    :- bar(X).
t_call0       :- true, bar0.
bar0.
t_callm(X)     :- lists:append([], [], X).
t_call1(X)     :- call(X).
t_calln(X)     :- call(X, 1).
t_fail         :- fail.
t_cut(X)       :- !, bar(X).
t_var(X)       :- var(X).
t_nonvar(X)    :- nonvar(X).
t_integer(X)   :- integer(X).
t_float(X)     :- float(X).
t_number(X)    :- number(X).
t_atomic(X)    :- atomic(X).
t_atom(X)      :- atom(X).
t_string(X)    :- string(X).
t_compound(X)  :- compound(X).
t_callable(X)  :- callable(X).
t_lt(X, Y)     :- X < Y.
t_le(X, Y)     :- X =< Y.
t_gt(X, Y)     :- X > Y.
t_ge(X, Y)     :- X >= Y.
t_eq(X, Y)     :- X =:= Y.
t_ne(X, Y)     :- X =\= Y.
t_is(X, Y)     :- Y is X + 1.
t_is_nv(X, Y)  :- Y = 0, Y is X + 1.
t_add_fc(X)    :- Y is X + 3, bar(Y).
t_unify_var(X) :- X = f(_).
t_unify_vv(X, Y) :- X = Y.
t_unify_vc(X)  :- X = a.
t_unify_fv(X)  :- Y = X, bar(Y).
t_eq_vv(X, Y)  :- X == Y.
t_neq_vv(X, Y) :- X \== Y.
t_eq_vc(X)     :- X == a.
t_neq_vc(X)    :- X \== a.
t_arg(X)       :- arg(1, f(a), X).
t_last(X)      :- bar(X), bar(X).
t_exit(X)      :- X = f(a).
t_ue(X)        :- bar(X), X = f(_), bar(X).
t_arg2(T, F)   :- arg(1, T, F), bar(F).
t_move(X)      :- Y = X, bar(Y), Z = Y, bar(Z).

setall(Ref, PC) :-
    ( '$fetch_vm'(Ref, PC, NPC, _) ->
        catch('$break_at'(Ref, PC, true), _, true), setall(Ref, NPC)
    ; true ).
run(Goal) :-
    functor(Goal, N, A), functor(Gen, N, A),
    forall(clause(Gen, _, Ref), setall(Ref, 0)),
    retractall(seen(_,_,_,_)),
    ( catch(Goal, _, true) -> true ; true ),
    forall(retract(seen(PC, G, D, _)),
           ( copy_term(G, G1), numbervars(G1, 0, _), print(N/A-PC-G1-D), nl )).
:- initialization(main).
main :-
    forall(member(G, [t_call(1), t_callm(_), t_call1(true), t_calln(true), t_fail, t_cut(1),
        t_var(_), t_nonvar(1), t_integer(1), t_float(1.0), t_number(1), t_atomic(a), t_atom(a),
        t_string("s"), t_compound(f(a)), t_callable(a),
        t_lt(1,2), t_le(1,2), t_gt(2,1), t_ge(2,1), t_eq(1,1), t_ne(1,2),
        t_is(1,_), t_is_nv(1,_), t_add_fc(1), t_unify_var(_), t_unify_vv(_,_), t_unify_vc(_), t_unify_fv(1),
        t_eq_vv(a,a), t_neq_vv(a,b), t_eq_vc(a), t_neq_vc(b), t_arg(_), t_last(1), t_exit(_), t_ue(_), t_arg2(f(a),_), t_move(1)]),
        run(G)),
    halt.
