% evidence/WAM2/hook_probe_b_throw.pl -- WAM2C: what swipl 10.1.20 (18168e62) does in b_throw's rewrite loop (pl-vmi.c:4996-5043).
% The hook below rewrites every ball: an error(F, C) to error(F, rewritten) (same class, so PL_raise_exception takes it: pl-fli.c
% classify_exception), any other ball to w(Ball). Each row prints the ball the inner catcher sees and the list of balls the hook was
% offered (hook_seen/1). Expected: one call per throw (no w(w(..))), none for error(resource_error(R), _) with R bound
% (resourceException), one for error(resource_error(_), _) (its R is unbound: resourceException gives 0), none for a ball raised
% and caught inside the hook's own PL_Q_NODEBUG query (debugstatus.suspendTrace), with nothing printed on stderr, and none for
% unwind(_) (uncachableException; that row runs last: the unknown unwind(x) ends main).
% Run: swipl -q -g main -t halt hook_probe_b_throw.pl > hook_probe_b_throw.out 2>&1
:- dynamic mode/1, hook_seen/1.
:- multifile prolog:prolog_exception_hook/5.
:- dynamic prolog:prolog_exception_hook/5.

prolog:prolog_exception_hook(E0, E, _, _, _) :-
    mode(M),
    assertz(hook_seen(E0)),
    hook(M, E0, E).

hook(wrap, error(F, _), error(F, rewritten)) :- !.
hook(wrap, E, w(E)).
hook(inner, E, w(E)) :-                         % raises and catches a ball inside the hook query
    catch(throw(inner), inner, true).

row(Mode, Goal) :-
    retractall(mode(_)),
    retractall(hook_seen(_)),
    assertz(mode(Mode)),
    catch(Goal, B, true),
    retractall(mode(_)),
    findall(S, hook_seen(S), Seen),
    format("~w ~q: ~q seen ~q~n", [Mode, Goal, B, Seen]).

main :-
    row(wrap, throw(foo(x))),
    row(wrap, throw(error(type_error(a, b), c))),
    row(wrap, throw(error(resource_error(memory), c))),
    row(wrap, throw(error(resource_error(_), c))),
    row(inner, throw(foo(x))),
    retractall(hook_seen(_)),
    assertz(mode(wrap)),
    format("unwind: ", []),
    catch(( format("~q~n", [seen_before]), catch(throw(unwind(x)), _, (findall(S, hook_seen(S), L), format("seen ~q~n", [L]))) ), _, true).
