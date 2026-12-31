% The rows of test_s13iothr_swipl.jl (S13IOTHR): who ends first, a wait of 0.2 s in one thread or thread 1, which stands for 1 s.
% ONE program on both sides. Each line is `ROW MODE RELATION MS`; the relation is compared, the milliseconds are only for the table.
% MODE prolog: thread 1 runs Prolog for the second. MODE c: it is inside one C call: c_stand/2 of test_s13iothr_swipl.c for swipl; for the
% kernel the driver itself calls usleep(3) between c_begin/0 and c_end/1.
:- use_module(library(time)).
:- use_module(library(unix)).
:- use_module(library(process)).
:- dynamic noted/1, begun/2, todo/1, quiet/0.

% another thread waits
wait_row(join).                 % thread_join/2 of a thread that ends
wait_row(pwait).                % process_wait/2
wait_row(alarm).                % alarm/4 in the waiting thread
wait_row(shell).                % shell/1: the child is collected by waitpid (S13SHELL)
wait_row(pipe).                 % reading a pipe stream to its end and closing it
wait_row(pipewrite).            % writing more than the pipe holds, then the wait of its close
wait_row(limit).                % call_with_time_limit/2
wait_row(sleep).                % sleep/1
wait_row(msg).                  % thread_get_message/3 with a timeout
% a signal comes during a wait of 5 s and ends it (S13IOWAIT): an alarm, or thread_signal/2 of a third thread
wait_row(msgalarm).             % thread_get_message/3 with a timeout, under call_with_time_limit/2
wait_row(msgsignal).            % the same, thread_signal/2
wait_row(pwaitalarm).           % process_wait/2, under call_with_time_limit/2
wait_row(pwaitsignal).          % the same, thread_signal/2
% something comes for thread 1 itself
main_row(malarm).               % its own alarm
main_row(int).                  % SIGINT with a handler

row(R) :- wait_row(R).
row(R) :- main_row(R).

spin_to(End) :- get_time(T), ( T >= End -> true ; spin_to(End) ).
spin(S) :- get_time(T), End is T+S, spin_to(End).
spin_noted(End) :- ( noted(_) -> true ; get_time(T), T >= End -> true ; spin_noted(End) ).
note :- get_time(T), assertz(noted(T)).
note(_Sig) :- note.
self_kill(Sig) :- current_prolog_flag(pid, Pid), kill(Pid, Sig).

prepare(join, B) :- !, thread_create(spin(0.2), B).
prepare(pwait, P) :- !, process_create('/bin/sleep', ['0.2'], [process(P)]).
prepare(pwaitalarm, P) :- !, process_create('/bin/sleep', ['5'], [process(P)]).
prepare(pwaitsignal, P) :- !, process_create('/bin/sleep', ['5'], [process(P)]).
prepare(_, -).

wait_for(join, B) :- thread_join(B, _).
wait_for(pwait, P) :- process_wait(P, _).
wait_for(alarm, _) :-
    alarm(0.2, assertz(worker_noted), Id, [remove(false)]),
    get_time(T), End is T+3, spin_worker(End), remove_alarm(Id), retractall(worker_noted).
wait_for(limit, _) :- catch(call_with_time_limit(0.2, spin(3)), time_limit_exceeded, true).
wait_for(sleep, _) :- sleep(0.2).
wait_for(shell, _) :- shell('sleep 0.2').
wait_for(pipe, _) :- open(pipe('sleep 0.2; echo x'), read, S), read_string(S, _, _), close(S).
wait_for(pipewrite, _) :-
    open(pipe('sleep 0.2; cat >/dev/null'), write, W), format(W, "~*c", [200000, 0'a]), close(W).
wait_for(msg, _) :- thread_self(Me), \+ thread_get_message(Me, never, [timeout(0.2)]).
wait_for(int, _) :- spin(0.2), self_kill(int).
wait_for(msgalarm, _) :- thread_self(Me), by_alarm(thread_get_message(Me, never, [timeout(5)])).
wait_for(msgsignal, _) :- thread_self(Me), by_signal(thread_get_message(Me, never, [timeout(5)])).
wait_for(pwaitalarm, P) :- by_alarm(process_wait(P, _)), reap(P).
wait_for(pwaitsignal, P) :- by_signal(process_wait(P, _)), reap(P).

% succeed only when the signal ended the wait of Goal
by_alarm(Goal) :-
    catch((call_with_time_limit(0.2, ignore(Goal)), How = returned), time_limit_exceeded, How = ended), How == ended.
by_signal(Goal) :-
    thread_self(Me), thread_create((sleep(0.2), thread_signal(Me, throw(stop))), Id, []),
    catch((ignore(Goal), How = returned), stop, How = ended), thread_join(Id, _), How == ended.
reap(P) :- process_kill(P, kill), process_wait(P, _).

:- dynamic worker_noted/0.
spin_worker(End) :- ( worker_noted -> true ; get_time(T), T >= End -> true ; spin_worker(End) ).

worker(R, Main) :-
    prepare(R, X),
    get_time(T0),
    thread_send_message(Main, ready(R, T0)),
    ( catch(wait_for(R, X), E, true) -> true ; E = failed ),
    get_time(T),
    ( var(E) -> A = T ; A = ex(E) ),
    thread_send_message(Main, done(R, A)).

begin(malarm) :- !,
    retractall(noted(_)), get_time(T0), alarm(0.2, note, _, [remove(true)]), assertz(begun(malarm, T0)).
begin(R) :-
    retractall(noted(_)),
    ( R == int -> on_signal(int, _, note) ; true ),
    thread_self(Me),
    thread_create(worker(R, Me), _, [detached(true)]),
    thread_get_message(Me, ready(R, T0), [timeout(30)]),
    assertz(begun(R, T0)).

finish(R, Mode, T1) :-
    thread_self(Me),
    ( R == malarm -> A0 = none ; thread_get_message(Me, done(R, A0), [timeout(30)]) -> true ; A0 = ex(no_answer) ),
    ( main_row(R) -> get_time(N), End is N+2, spin_noted(End), ( noted(A) -> true ; A = ex(never) ) ; A = A0 ),
    ( R == int -> on_signal(int, _, debug) ; true ),
    retract(begun(R, T0)),
    ( A = ex(E) -> say(R, Mode, E, -1)
    ; A < T1 -> Ms is round((A-T0)*1000), say(R, Mode, before, Ms)
    ; Ms is round((A-T0)*1000), say(R, Mode, after, Ms) ).

say(_, _, _, _) :- quiet, !.
say(R, Mode, Rel, Ms) :- format("~w ~w ~q ~w~n", [R, Mode, Rel, Ms]), flush_output.

p_row(R) :- begin(R), spin(1), get_time(T1), finish(R, prolog, T1).
p_safe(R) :- ( catch(p_row(R), E, (say(R, prolog, E, -1))) -> true ; say(R, prolog, failed, -1) ).

% the first round compiles and loads what the rows need, and prints nothing
warm :- assertz(quiet), forall(row(R), p_safe(R)), catch(order, _, true), retractall(quiet), forall(row(R), assertz(todo(R))).
p_all :- forall(row(R), p_safe(R)), more(order), more(msleep), more(intwait).
more(G) :- ( catch(G, E, say(G, prolog, E, -1)) -> true ; say(G, prolog, failed, -1) ).

c_begin :- retract(todo(R)), !, begin(R).
c_end(T1) :- begun(R, _), !, finish(R, c, T1).

% a signal to the own process has arrived when kill/2 returns: its handler runs at the next call, before the clauses of noted/1 are looked at
% (without the call between them swipl answers 0 of 50: the handler then runs at the call of noted/1, which has its generation already)
order :-
    on_signal(usr1, Old, note),
    findall(x, ( between(1, 50, _), retractall(noted(_)), self_kill(usr1), atom_length(abc, _), noted(_), spin(0.005) ), L),
    spin(0.1), on_signal(usr1, _, Old), length(L, N),
    ( N =:= 50 -> say(order, prolog, all, N) ; say(order, prolog, some, N) ).
% twenty short sleeps of thread 1 itself
msleep :-
    get_time(T0), forall(between(1, 20, _), sleep(0.01)), get_time(T), Ms is round((T-T0)*1000),
    ( Ms < 1000 -> say(msleep, prolog, intime, Ms) ; say(msleep, prolog, late, Ms) ).
% SIGINT with a handler while thread 1 waits for a message
intwait :-
    begin(int), thread_self(Me), \+ thread_get_message(Me, never, [timeout(2)]), get_time(T1),
    finish(int, wait, T1).

% SIGINT with the default handler while thread 1 waits (a process of its own; the driver sends the signal)
intdef :- format("ready~n"), flush_output, thread_self(Me), ( thread_get_message(Me, never, [timeout(4)]) -> true ; true ), format("waited~n"), flush_output.

% swipl's driver
c_all :- c_begin, !, c_stand(1000000, T1), c_end(T1), c_all.
c_all.
