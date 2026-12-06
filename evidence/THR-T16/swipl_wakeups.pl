:- dynamic w/1, go/1.
waiter(Tag, Opts, Goal) :- main_q(Q),
   ( thread_wait(Goal, Opts) -> thread_send_message(Q, ok(Tag)) ; thread_send_message(Q, to(Tag)) ).
main_q(main).
count(N0, N, T) :- ( thread_get_message(main, M, [timeout(T)]) -> format("  msg ~q~n",[M]), N1 is N0+1, count(N1, N, T) ; N = N0 ).
run(Mode) :-
   retractall(go(_)), retractall(w(_)),
   thread_create(waiter(a,[retry_every(30),timeout(8)],go(_)), A, []),
   thread_create(waiter(b,[retry_every(30),timeout(8)],go(_)), B, []),
   sleep(1),
   thread_update(assertz(go(1)), [notify(Mode)]),
   count(0, N, 2),
   format("~w: ~w woke within 2s~n", [Mode, N]),
   thread_join(A,_), thread_join(B,_),
   ( thread_get_message(main, M, [timeout(0)]) -> format("  late ~q~n",[M]) ; true ),
   ( thread_get_message(main, M2, [timeout(0)]) -> format("  late ~q~n",[M2]) ; true ).
assertwake :- 
   retractall(w(_)), assertz(w(0)), retractall(w(_)),
   get_time(T0),
   thread_create(waiter(c,[wait_preds([w/1]),retry_every(30),timeout(20)],w(_)), C, []),
   sleep(1), assertz(w(1)),
   thread_get_message(main, M, [timeout(10)]), get_time(T1), D is T1-T0,
   ( D < 5 -> R = fast ; R = slow ), format("assert wake: ~q ~w~n",[M,R]), thread_join(C,_).
retractwake(Flags) :-
   retractall(w(_)), assertz(w(5)),
   thread_create(waiter(d,[wait_preds([Flags]),retry_every(30),timeout(4)],\+ w(_)), C, []),
   sleep(1), retract(w(5)),
   ( thread_get_message(main, M, [timeout(2)]) -> R = M ; R = none_within_2s ),
   format("retract with ~q: ~q~n",[Flags,R]), thread_join(C,_), ( thread_get_message(main,_,[timeout(0)]) -> true ; true ).
:- run(broadcast), run(signal), assertwake, retractwake(w/1), retractwake(+(w/1)), retractwake(-(w/1)).
