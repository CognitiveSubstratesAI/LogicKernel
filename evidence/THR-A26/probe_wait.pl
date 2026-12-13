% THR-A26 probe: thread_wait/2 and thread_update/2 (swipl 10.1.20). Run each case with its own process (a case that waits must not hide the rest):
%   for c in w01 ... ; do timeout 20 swipl -q -g "main($c)" -t halt probe_wait.pl; done   (a timeout is recorded as `NAME: TIMEOUT`)
:- discontiguous case/2.
:- dynamic thra26_p/1, thra26_q/2, thra26_flag/0.
:- use_module(library(thread)).

t(Name, Goal) :-
    (   catch(Goal, E, (print_message(silent, E), format("~w: exception ~q~n", [Name, E]), fail))
    ->  format("~w: true~n", [Name])
    ;   format("~w: false~n", [Name])
    ).
tv(Name, Goal, V) :-
    (   catch(Goal, E, (format("~w: exception ~q~n", [Name, E]), fail))
    ->  format("~w: true ~q~n", [Name, V])
    ;   format("~w: false~n", [Name])
    ).

main(Name) :- case(Name, G), !, call(G).
main(Name) :- format("~w: no such case~n", [Name]).

case(w01, t(w01, thread_wait(true, []))).
case(w02, t(w02, thread_wait(fail, [timeout(0)]))).
case(w03, t(w03, thread_wait(fail, [timeout(0.1), retry_every(0.05)]))).
case(w04, tv(w04, thread_wait(true, [modified(M4)]), M4)).
case(w05, tv(w05, thread_wait(true, [wait_preds([thra26_p/1, +(thra26_q/2), -(thra26_r/0)]), modified(M5)]), M5)).
case(w06, t(w06, thread_wait(true, [modified(foo)]))).
case(w07, t(w07, thread_wait(true, [wait_preds(foo)]))).
case(w08, t(w08, thread_wait(true, [wait_preds([lists:append/3])]))).
case(w09, t(w09, thread_wait(fail, [timeout(0), module(thra26m)]))).
case(w10, t(w10, thread_wait(true, [db(true)]))).
case(w11, t(w11, thread_wait(true, [db(foo)]))).
case(w12, t(w12, thread_wait(true, [retry_every(a)]))).
case(w13, t(w13, thread_wait(true, [module(1)]))).
case(w14, t(w14, thread_wait(true, [wait_preds([1])]))).
case(w15, t(w15, thread_wait(true, [wait_preds([foo/a])]))).
case(w16, t(w16, thread_wait(nosuch_thra26, [timeout(0)]))).
case(w17, t(w17, thread_wait(throw(oops), [timeout(0)]))).
case(w18, t(w18, thread_wait(_, [timeout(0)]))).
case(w19, t(w19, thread_wait(true, foo))).
case(w20, t(w20, thread_wait(true, _))).
case(w21, t(w21, thread_wait(true, [timeout(-1)]))).
case(w22, t(w22, thread_wait(fail, [timeout(0)|_]))).
case(w23, t(w23, thread_wait(true, [bad_option]))).
case(w24, t(w24, thread_wait(true, [wait_preds([thra26_p])]))).
case(w25, t(w25, thread_wait(true, [wait_preds([+(thra26_p/1), -(thra26_p/1)])]))).
case(w26, t(w26, thread_wait(true, [wait_preds([-(-(thra26_p/1))])]))).
    % in a transaction and recursive
case(w27, t(w27, transaction(thread_wait(true, [])))).
case(w28, t(w28, thread_wait(thread_wait(true, []), []))).
    % thread_update
case(u01, t(u01, thread_update(true, []))).
case(u02, t(u02, thread_update(fail, []))).
case(u03, t(u03, thread_update(true, [notify(signal)]))).
case(u04, t(u04, thread_update(true, [notify(broadcast)]))).
case(u05, t(u05, thread_update(true, [notify(foo)]))).
case(u06, t(u06, thread_update(true, [module(thra26m)]))).
case(u07, t(u07, thread_update(true, [notify(1)]))).
case(u08, t(u08, thread_update(true, foo))).
case(u09, t(u09, thread_update(true, _))).
case(u10, t(u10, thread_update(throw(oops), []))).
case(u11, t(u11, thread_update(_, []))).
case(u12, t(u12, thread_update(thread_wait(true, []), []))).
case(u13, t(u13, thread_wait(thread_update(true, []), []))).
case(u14, t(u14, thread_update(thread_update(true, []), []))).
case(u15, t(u15, thread_update(true, [module(1)]))).
    % waiting for a flag set by a second thread
case(e01, t(e01, e2e(broadcast))).
case(e02, t(e02, e2e(signal))).
case(e03, t(e03, e2e_timeout)).
case(e04, tv(e04, e2e_modified(M), M)).

e2e(Notify) :-
    retractall(thra26_flag),
    thread_create((thread_wait(thra26_flag, [timeout(10), retry_every(30)])), Id, []),
    sleep(0.2),
    thread_update(assertz(thra26_flag), [notify(Notify)]),
    thread_join(Id, Status),
    Status == true.

e2e_timeout :-
    retractall(thra26_flag),
    thread_create(thread_wait(thra26_flag, [timeout(0.3), retry_every(30)]), Id, []),
    thread_join(Id, Status),
    Status == false.

e2e_modified(M) :-
    retractall(thra26_p(_)),
    thread_create(thread_wait(thra26_flag, [wait_preds([thra26_p/1, thra26_q/2]), modified(M0), timeout(5), retry_every(30)]), _, [alias(thra26_w)]),
    sleep(0.2),
    thread_update(assertz(thra26_p(1)), []),
    thread_join(thra26_w, _),
    M = M0.

% a goal that raises a message queue error (the Julia test uses it: the kernel's exception text of an undefined procedure is a different matter)
case(g01, t(g01, thread_wait(thread_peek_message(thra26_nosuchq, x), [timeout(0)]))).
case(g02, t(g02, thread_update(thread_peek_message(thra26_nosuchq, x), []))).
% a goal that becomes true when the queue gets a message, waited for by a second thread, woken by retry_every only
case(g03, t(g03, e2e_queue)).
e2e_queue :-
    message_queue_create(thra26_q),
    thread_create(thread_wait(thread_peek_message(thra26_q, go), [timeout(10), retry_every(0.05)]), Id, []),
    sleep(0.2),
    thread_send_message(thra26_q, go),
    thread_join(Id, Status),
    Status == true.

:- thread_local thra26_tl/1.
case(w29, t(w29, thread_wait(true, [wait_preds([thra26_tl/1])]))).
case(w30, t(w30, thread_wait(true, [wait_preds([])]))).
case(w31, t(w31, thread_wait(true, [wait_preds([thra26_p/1|_])]))).
case(w32, t(w32, thread_wait(true, [wait_preds([+(thra26_p/1)])]))).
% the predicates that changed, from a second thread
case(e05, tv(e05, e2e_mod2(M), M)).
% db(true) makes the module channel: thread_update/2 signals the module at its start (the predicate channels alone are only woken by a writer's wakeupThreads)
e2e_mod2(M) :-
    retractall(thra26_p(_)),
    thread_self(Me),
    thread_create(( thread_wait(thra26_p(_), [db(true), wait_preds([thra26_p/1, thra26_q/2]), modified(M0), timeout(5), retry_every(30)]),
                    thread_send_message(Me, got(M0)) ), Id, []),
    sleep(0.2),
    thread_update(assertz(thra26_p(1)), []),
    thread_join(Id, _),
    thread_get_message(got(M)).
