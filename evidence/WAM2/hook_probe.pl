% evidence/WAM2/hook_probe.pl -- what swipl 10.1.20 (18168e62) does with prolog:prolog_exception_hook/5 (pl-wam.c exception_hook).
% Run: swipl -q -g main -t halt hook_probe.pl 2>/dev/null > hook_probe.out
% Each row sets a mode, throws foo(x) inside catch/3 and prints the ball the catcher sees.
:- dynamic mode/1.
:- multifile prolog:prolog_exception_hook/5.
:- dynamic prolog:prolog_exception_hook/5.

prolog:prolog_exception_hook(E0, E, F, C, D) :-
    mode(M),
    hook(M, E0, E, F, C, D).

hook(rewrite, foo(x), rewritten(foo(x)), _, _, _).          % the hook rewrites the ball
hook(fail, bar, _, _, _, _).                                % no clause for foo(x): the hook fails
hook(unbound, foo(x), _, _, _, _).                          % succeeds, leaves Ex unbound
hook(throw, foo(x), _, _, _, _) :- throw(other).            % raises another ball
hook(same, E, E, _, _, _).                                  % returns the ball itself
hook(args, foo(x), seen(Fk, Ck, D), F, C, D) :-            % the shapes of Frame and CatcherFrame, Debug
    kind(F, Fk), kind(C, Ck).

kind(X, K) :- ( integer(X) -> K = int ; atom(X) -> K = X ; K = other ).

row(Mode) :-
    retractall(mode(_)),
    assertz(mode(Mode)),
    catch(throw(foo(x)), Ball, true),
    retractall(mode(_)),
    format("~w: ~q~n", [Mode, Ball]).

main :-
    forall(member(M, [rewrite, fail, unbound, throw, same, args]), row(M)),
    % no clauses at all: the hook is not entered
    retractall(prolog:prolog_exception_hook(_,_,_,_,_)),
    catch(throw(foo(x)), B, true),
    format("noclauses: ~q~n", [B]).
