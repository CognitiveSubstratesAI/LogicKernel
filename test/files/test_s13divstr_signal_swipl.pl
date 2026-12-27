% ORIGINAL: the rows of test/files/test_s13divstr_signal_swipl.jl — no swipl-devel counterpart.
% A stream call that waits is ended by thread_signal/2 when the signal's goal raises, and goes on waiting when it does not (pl-stream.c
% S__wait, S__fillbuf, S__flushbuf, Sread_file: errno == EINTR). all(A): one line a row; the .out holds swipl 10.1.20's (18168e62).
o(pipe(C), S) :- open(pipe(C), read, S, [bom(false)]).
o(fifo(W), S) :- tmp_file(ff, F), atom_concat('mkfifo ', F, C), shell(C),
    format(atom(X), '(~w) > ~w &', [W, F]), shell(X), open(F, read, S, [bom(false)]).
% run G in a thread, signal it with Sig after 0.4 s; Res: how G ended, and whether that was before 2.5 s
run(G, Sig, Res-When) :- get_time(T0),
    thread_create((catch((G -> R = true ; R = false), E, R = ex(E)), get_time(T), D is T-T0, (D < 2.5 -> W = early ; W = late), thread_exit(R-W)), Id),
    sleep(0.4), thread_signal(Id, Sig), thread_join(Id, St), (St = exited(Res-When) -> true ; Res = St, When = '-').
r(pipe_throw, R) :- o(pipe('sleep 3; echo a'), S), run(get_char(S, _), throw(stop), R).
r(pipe_true, R) :- o(pipe('sleep 3; echo a'), S), run((get_char(S, C), nb_getval(h, H), H-C == 1-a), nb_setval(h, 1), R).
r(pipe_fail, R) :- o(pipe('sleep 3; echo a'), S), run(get_char(S, _), fail, R).
r(fifo_throw, R) :- o(fifo('sleep 3; echo a'), S), run(get_char(S, _), throw(stop), R).
r(fifo_true, R) :- o(fifo('sleep 3; echo a'), S), run((get_char(S, C), nb_getval(h, H), H-C == 1-a), nb_setval(h, 1), R).
r(timeout_throw, R) :- o(pipe('sleep 5; echo a'), S), set_stream(S, timeout(4)), run(get_char(S, _), throw(stop), R).
r(timeout_true, R) :- o(pipe('sleep 5; echo a'), S), set_stream(S, timeout(2.6)), run(catch(get_char(S, _), error(E, _), (E = timeout_error(A, _), nb_getval(h, H), A-H == read-1)), nb_setval(h, 1), R).
r(timeout_again, R) :- o(pipe('sleep 5; echo a'), S), set_stream(S, timeout(2.2)), run(catch(get_char(S, _), error(timeout_error(_, _), _), true), true, R).
r(write_throw, R) :- open(pipe('sleep 3'), write, S), run((repeat, format(S, "~`xt~5000|", []), fail), throw(stop), R).
r(after, R) :- o(pipe('sleep 1; echo a'), S), run((catch(get_char(S, _), stop, true), get_char(S, C), C == a), throw(stop), R).
r(peek_throw, R) :- o(pipe('sleep 3; echo a'), S), run(peek_char(S, _), throw(stop), R).
r(term_throw, R) :- o(pipe('sleep 3; echo "a."'), S), run(read(S, _), throw(stop), R).
r(props, E-R) :- o(pipe('sleep 3; echo a'), S), run(catch(get_char(S, _), stop, true), throw(stop), R), (stream_property(S, end_of_stream(E)) -> true ; E = none).
r(term_error, R) :- o(pipe('sleep 3; echo a'), S), run(get_char(S, _), throw(error(e(1), _)), R0), (R0 = ex(error(e(1), Ctx))-W, var(Ctx) -> R = bare-W ; R = R0).
all(A) :- ignore(catch(r(pipe_throw, _), _, true)), ignore(catch(r(fifo_throw, _), _, true)),
    findall(L, (clause(r(N, _), _), (catch(r(N, R), E, R = raised(E)) -> true ; R = failed), format(atom(L), "~w: ~q", [N, R])), Ls), atomic_list_concat(Ls, '\n', A).
