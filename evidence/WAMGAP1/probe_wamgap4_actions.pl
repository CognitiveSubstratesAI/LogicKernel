% Run once per answer: WG4_ACT='continue' swipl probe_wamgap4_actions.pl </dev/null (see probe_wamgap4_actions.out).
% WAMGAP4: what the run does with each answer of prolog:break_hook/7 (swipl 10.1.20). Run: swipl probe_wamgap4_actions.pl </dev/null
:- dynamic ran/1, hookcalls/1.
:- multifile prolog:break_hook/7.
prolog:break_hook(_Clause, PC, _Fr, _Ch, _Goal, _Debug, Action) :-
    assertz(hookcalls(PC)),
    nb_getval(act, A),
    (   A == fail -> fail
    ;   A == throw -> throw(hook_ball)
    ;   A == unbound -> true
    ;   Action = A
    ).
marker(N) :- assertz(ran(marker(N))).
t_cm :- t:marker(1), assertz(ran(after)).
t:marker(N) :- assertz(ran(tmarker(N))).
t_vars(X) :- var(X), assertz(ran(after_var)).

setall(Ref, PC) :-
    ( '$fetch_vm'(Ref, PC, NPC, _) ->
        catch('$break_at'(Ref, PC, true), _, true), setall(Ref, NPC)
    ; true ).
only(Gen, Name) :-   % break at the instructions called Name
    forall(clause(Gen, _, Ref), only_(Ref, 0, Name)).
only_(Ref, PC, Name) :-
    (   '$fetch_vm'(Ref, PC, NPC, I)
    ->  ( functor(I, Name, _) -> '$break_at'(Ref, PC, true) ; true ),
        only_(Ref, NPC, Name)
    ;   true ).
report(Label, Goal) :-
    retractall(ran(_)), retractall(hookcalls(_)),
    ( catch(Goal, E, (print(caught(E)), nl)) -> R = succeeded ; R = failed ),
    findall(X, ran(X), Xs), findall(P, hookcalls(P), Ps),
    current_prolog_flag(debug, Dbg),
    print(Label-R-ran(Xs)-hook_at(Ps)-debug_flag(Dbg)), nl.
:- initialization(main).
main :-
    getenv('WG4_ACT', Which),
    term_to_atom(A, Which),
    only(t_cm, i_callm),
    only(t_vars(_), i_var),
    nb_setval(act, A),
    report(act(A)-t_cm, t_cm),
    report(act(A)-t_vars, t_vars(_)),
    halt.
