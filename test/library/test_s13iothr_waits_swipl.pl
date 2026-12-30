% The rows of test_s13iothr_waits_swipl.jl (S13IOTHR): a Prolog thread waits 0.3 s, one kind of wait a row, while thread 1 stays 3 s
% inside one C call. ONE program on both sides; each line is `ROW RELATION MS`, `intime` under 1500 ms. For swipl the C call is c_stand/2
% of test_s13iothr_swipl.c; for the kernel the driver calls usleep(3) itself between c_begin/0 and c_end/1.
:- use_module(library(time)).
:- use_module(library(process)).
:- use_module(library(unix)).
:- dynamic todo/1, begun/2, noted/1, quiet/0.

row(msg).                       % thread_get_message/3 with a timeout
row(join).                      % thread_join/2
row(pread).                     % read from a pipe
row(pwrite).                    % write to a pipe that is full until its reader starts
row(pclose).                    % close/1 of open(pipe(_), _, _): the end of the process
row(shell).                     % shell/1
row(pwait).                     % process_wait/2
row(sleep).                     % sleep/1
row(limit).                     % call_with_time_limit/2

w(msg) :- thread_self(Me), \+ thread_get_message(Me, never, [timeout(0.3)]).
w(join) :- thread_create(sleep(0.3), B, []), thread_join(B, _).
w(pread) :- open(pipe('sleep 0.3; echo x'), read, S), call_cleanup(read_string(S, _, Str), close(S)), Str \== "".
w(pwrite) :-
    process_create('/bin/sh', ['-c', 'sleep 0.3; cat >/dev/null'], [stdin(pipe(S))]),
    forall(between(1, 3000, _), format(S, "0123456789012345678901234567890123456789012345678901234567890123456789~n", [])),
    close(S).
w(pclose) :- open(pipe('sleep 0.3'), read, S), close(S).
w(shell) :- shell('sleep 0.3').
w(pwait) :- process_create('/bin/sleep', ['0.3'], [process(P)]), process_wait(P, _).
w(sleep) :- sleep(0.3).
w(limit) :- catch(call_with_time_limit(0.3, sleep(3)), time_limit_exceeded, true).

worker(R, Main) :-
    get_time(T0),
    thread_send_message(Main, ready(R, T0)),
    ( catch(w(R), E, true) -> ( var(E) -> get_time(A) ; A = ex(E) ) ; A = failed ),
    thread_send_message(Main, done(R, A)).

% a round over all rows; a quiet one compiles and loads what the rows need
p_round(Q) :- retractall(quiet), ( Q == quiet -> assertz(quiet) ; true ), retractall(todo(_)), forall(row(R), assertz(todo(R))).

c_begin :-
    retract(todo(R)), !,
    thread_self(Me),
    thread_create(worker(R, Me), _, [detached(true)]),
    thread_get_message(Me, ready(R, T0), [timeout(30)]),
    assertz(begun(R, T0)).
c_end(_) :-
    retract(begun(R, T0)),
    thread_self(Me),
    ( thread_get_message(Me, done(R, A), [timeout(30)]) -> true ; A = ex(no_answer) ),
    ( A = ex(E) -> say(R, E, -1)
    ; A == failed -> say(R, failed, -1)
    ; Ms is round((A-T0)*1000), ( Ms < 1500 -> say(R, intime, Ms) ; say(R, late, Ms) ) ).

say(_, _, _) :- quiet, !.
say(R, Rel, Ms) :- format("~w ~q ~w~n", [R, Rel, Ms]), flush_output.

% a signal to the own process has arrived when kill/2 returns: the handler has run before the next goal but one, fifty times
note(_) :- assertz(noted(t)).
order :-
    current_prolog_flag(pid, Pid),
    on_signal(usr1, Old, note),
    findall(x, ( between(1, 50, _), retractall(noted(_)), kill(Pid, usr1), atom_length(abc, _), noted(_) ), L),
    on_signal(usr1, _, Old),
    length(L, N),
    format("order ~w~n", [N]), flush_output.

% swipl's driver
main_swipl :- p_round(quiet), c_loop(1000), p_round(loud), c_loop(3000000), order.
c_loop(Us) :- c_begin, !, c_stand(Us, T), c_end(T), c_loop(Us).
c_loop(_).
