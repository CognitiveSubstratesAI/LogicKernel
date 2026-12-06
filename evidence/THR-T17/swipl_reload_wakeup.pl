% THR-T17: a thread in thread_wait/2 on wait_preds([t17_r/1]) is woken by a consult that reloads t17_r/1.
% usage: swipl -g main -t halt swipl_reload_wakeup.pl <dir>
:- initialization(main, main).

main([Dir]) :-
    directory_file_path(Dir, 't17_reload.pl', File),
    write_v1(File),
    consult(File),
    thread_self(Me),
    thread_create(( thread_wait(t17_r(2),
                                [ wait_preds([t17_r/1]),
                                  retry_every(60),
                                  timeout(30)
                                ])
                  -> thread_send_message(Me, woken)
                  ;  thread_send_message(Me, timed_out)
                  ), Id, []),
    sleep(0.5),
    write_v2(File),
    get_time(T0),
    consult(File),
    thread_get_message(Me, Msg, [timeout(20)]),
    get_time(T1),
    Dt is T1-T0,
    ( Dt < 10 -> Fast = fast ; Fast = slow ),
    thread_join(Id, _),
    findall(X, t17_r(X), Xs),
    format("msg=~w ~w xs=~w~n", [Msg, Fast, Xs]).

write_v1(File) :-
    setup_call_cleanup(open(File, write, S),
                       format(S, ":- dynamic t17_r/1.~nt17_r(1).~n", []),
                       close(S)).
write_v2(File) :-
    setup_call_cleanup(open(File, write, S),
                       format(S, ":- dynamic t17_r/1.~nt17_r(1).~nt17_r(2).~n", []),
                       close(S)).
