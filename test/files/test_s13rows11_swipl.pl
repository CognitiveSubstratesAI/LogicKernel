% ORIGINAL: the rows of test/files/test_s13rows11_swipl.jl — no swipl-devel counterpart.
% The open of a FIFO waits for its other end (pl-stream.c Sopen_file) and a signal ends the wait (EINTR); one that comes
% after the first bytes of a large write(2) does not: the call gives a short count and S__flushbuf writes on, to the end of the reader. all(A): one line a row; the .out holds swipl 11.1.0's (af9e2e7e).
ff(F) :- tmp_file(ff, F), atom_concat('mkfifo ', F, C), shell(C).
bg(Fmt, F) :- format(atom(X), Fmt, [F]), shell(X).
% run G in a thread, signal it with Sig after 0.4 s; Res: how G ended, and whether that was before 2.5 s
run(G, Sig, Res-When) :- get_time(T0),
    thread_create((catch((G -> R = true ; R = false), E, R = ex(E)), get_time(T), D is T-T0, (D < 2.5 -> W = early ; W = late), thread_exit(R-W)), Id),
    sleep(0.4), thread_signal(Id, Sig), thread_join(Id, St), (St = exited(Res-When) -> true ; Res = St, When = '-').
% the open that a signal interrupts: the error without the file's name
io(F, M, O) :- catch(open(F, M, _, O), error(E, context(P, T)), (functor(E, N, _), arg(1, E, A), throw(e(N, A, P, T)))).
r(read_true, R) :- ff(F), run(io(F, read, [bom(false)]), true, R).
r(write_true, R) :- ff(F), run(io(F, write, []), true, R).
r(append_true, R) :- ff(F), run(io(F, append, []), true, R).
r(update_true, R) :- ff(F), run(io(F, update, []), true, R).
r(silent_writer, W-C) :- ff(F), bg('(exec 3> ~w; sleep 3; echo a >&3) &', F), get_time(T0), open(F, read, S, [bom(false)]),
    get_time(T), (T-T0 < 2 -> W = early ; W = late), get_char(S, C), close(S).
r(late_writer, C) :- ff(F), bg('(sleep 1; echo a > ~w) &', F), open(F, read, S, [bom(false)]), get_char(S, C), close(S).
r(came_and_left, C) :- ff(F), bg('(sleep 1; : > ~w) &', F), open(F, read, S, [bom(false)]), get_char(S, C), close(S).
r(late_reader, X) :- ff(F), atom_concat(F, '.out', O), format(atom(X0), '(sleep 1; cat ~w > ~w; mv ~w ~w.done) &', [F, O, O, O]), shell(X0),
    open(F, write, S), write(S, hello), close(S), atom_concat(O, '.done', D), done(D, 100),
    open(D, read, I), read_string(I, _, X), close(I), delete_file(D).
r(big_fifo, R) :- ff(F), bg('sleep 3 < ~w &', F), open(F, write, S), set_stream(S, buffer_size(300000)),
    run(format(S, "~`xt~300001|", []), throw(stop), R).
r(big_pipe, R) :- open(pipe('sleep 3'), write, S), set_stream(S, buffer_size(300000)), run(format(S, "~`xt~300001|", []), throw(stop), R).
r(big_all, N) :- open(pipe('(wc -c; echo .) > big_n; mv big_n big_done'), write, S), set_stream(S, buffer_size(300000)), format(S, "~`xt~300001|", []), close(S),
    done(big_done, 100), open(big_done, read, I), read_term(I, N, [syntax_errors(quiet)]), close(I).
done(F, _) :- exists_file(F), !.
done(F, N) :- N > 0, sleep(0.1), N1 is N-1, done(F, N1).
all(A) :- findall(L, (clause(r(N, _), _), (catch(r(N, R), E, R = raised(E)) -> true ; R = failed), format(atom(L), "~w: ~q", [N, R])), Ls),
    atomic_list_concat(Ls, '\n', A).
