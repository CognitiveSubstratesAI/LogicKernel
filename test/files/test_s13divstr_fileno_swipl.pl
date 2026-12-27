% ORIGINAL: the rows of test/files/test_s13divstr_fileno_swipl.jl — no swipl-devel counterpart.
% The file number of a stream and what hangs on it (pl-file.c stream_file_no_prop, stream_nlink_prop,
% stream_close_on_exec_prop, setCloseOnExec, stream_reposition_prop, wait_for_input/3; pl-stream.c Scontrol_file,
% Scontrol_memfile, Ssetenc). all(A): one line a row; the .out holds swipl 10.1.20's (18168e62).
t(L, G, A) :-
    (   catch(G, E, true)
    ->  (   var(E) -> R = A ; E = error(F, _), F =.. [N|As], arg1(As, A1), R = raised(N, A1) )
    ;   R = failed
    ),
    writeq(L-R), nl.

arg1([A|_], A).
big(N, R) :- ( N >= 3 -> R = big ; R = N ).
p(S, P) :- stream_property(S, P).

props(L, S) :-
    t(L/file_no, (p(S, file_no(N)), big(N, B)), B), t(L/nlink, p(S, nlink(K)), K),
    t(L/close_on_exec, p(S, close_on_exec(C)), C), t(L/reposition, p(S, reposition(P)), P), t(L/tty, p(S, tty(T)), T).

row(file) :- open(lk_divstr_f, write, S), props(out, S), write(S, abc), close(S), open(lk_divstr_f, read, I), props(in, I), close(I).
row(string) :- open_string("abc", S), props(string, S), close(S).
row(null) :- open_null_stream(S), props(null, S), close(S).
row(pipe) :- open(pipe('exec cat >/dev/null'), write, S), t(file_no, (p(S, file_no(N)), big(N, B)), B),
    t(reposition, p(S, reposition(P)), P), close(S).
row(set_cloexec) :-
    open(lk_divstr_f, read, S), t(off, (set_stream(S, close_on_exec(false)), p(S, close_on_exec(A))), A),
    t(on, (set_stream(S, close_on_exec(true)), p(S, close_on_exec(B))), B), close(S),
    open_string("abc", M), t(string, set_stream(M, close_on_exec(true)), yes), close(M).
row(set_encoding) :-
    open_string("abc", M), t(string, set_stream(M, encoding(octet)), yes),
    t(same, (p(M, encoding(E)), set_stream(M, encoding(E))), yes), close(M),
    t(output, with_output_to(string(_), (current_output(O), set_stream(O, encoding(octet)))), yes),
    open_null_stream(N), t(null, set_stream(N, encoding(octet)), yes), close(N),
    open(lk_divstr_f, write, F), t(file, (set_stream(F, encoding(utf16be)), p(F, encoding(G))), G), close(F).
row(wait) :-
    open(lk_divstr_f, read, S), t(file, (wait_for_input([S], L, 0), L == [S]), yes), close(S),
    open(pipe('echo x; exec sleep 1'), read, P, [bom(false)]),
    t(pipe_ready, (wait_for_input([P], L1, infinite), L1 == [P]), yes), t(get, get_char(P, C), C), close(P),
    open_string("abc", M), t(string, wait_for_input([M], _, 0), yes), close(M).

all(A) :-
    with_output_to(atom(A), forall(clause(row(N), _), ( writeq(N), nl, ( row(N) -> true ; writeln(rowfailed) ) ))).
