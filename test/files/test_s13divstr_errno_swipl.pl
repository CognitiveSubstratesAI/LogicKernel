% ORIGINAL: the rows of test/files/test_s13divstr_errno_swipl.jl — no swipl-devel counterpart.
% The errno of a failed read, write or close of a stream, as reportStreamError (pl-file.c) puts it in the message of the
% error (pl-stream.c S__seterror: s->io_errno). all(A): one line a row; the .out holds swipl 10.1.20's (18168e62).
t(L, G) :-
    (   catch(G, E, true)
    ->  (   var(E) -> R = ok
        ;   E = error(F, context(P, M)), F =.. [N, A|_], R = raised(N, A, P, M)
        )
    ;   R = failed
    ),
    writeq(L-R), nl.

loop(N, N, _) :- !.
loop(I, N, S) :- put_char(S, a), J is I+1, loop(J, N, S).

row(full_flush) :- open('/dev/full', write, S), put_char(S, a), t(flush, flush_output(S)), t(close, close(S)).
row(full_close) :- open('/dev/full', write, S), put_char(S, a), t(close, close(S)).
row(full_nbuf) :-
    open('/dev/full', write, S, [buffer(false)]),
    t(put, put_char(S, a)), t(put2, put_char(S, a)), t(format, format(S, "abc", [])), t(close, close(S)).
row(full_line) :- open('/dev/full', write, S, [buffer(line)]), t(nl, nl(S)), t(close, close(S)).
row(full_loop) :- open('/dev/full', write, S), t(loop, loop(0, 10000, S)), t(close, close(S)).
row(full_seek) :- open('/dev/full', write, S), put_char(S, a), t(seek, seek(S, 0, bof, _)), t(close, close(S)).
row(full_tell) :- t(tell, (tell('/dev/full'), write(abc), told)).
row(full_binary) :- open('/dev/full', write, S, [type(binary)]), put_byte(S, 1), t(flush, flush_output(S)), t(close, close(S)).
row(dir_text) :-
    open('/tmp', read, S),
    t(read, read(S, _)), t(get, get_char(S, _)), t(peek, peek_char(S, _)), t(close, close(S)).
row(dir_binary) :-
    open('/tmp', read, S, [buffer(false), type(binary)]), t(get, get_byte(S, _)), t(close, close(S)).
row(pipe_gone) :-
    open(pipe('exec true'), write, S), sleep(0.5), put_char(S, a), t(flush, flush_output(S)), t(close, close(S)).
row(append_two) :-
    open(lk_divstr_app, append, A), open(lk_divstr_app, append, B),
    write(A, one), flush_output(A), write(B, two), flush_output(B), write(A, 'three.\n'), close(A), close(B),
    open(lk_divstr_app, read, S), read_term(S, T, []), close(S), writeq(T), nl.
row(truncate) :-
    open(lk_divstr_tr, write, A), write(A, 'abcdef.\n'), seek(A, 3, bof, _), t(trunc, set_end_of_stream(A)),
    write(A, '.\n'), close(A),
    open(lk_divstr_tr, read, S), read_term(S, T, []), close(S), writeq(T), nl.

all(A) :-
    with_output_to(atom(A), forall(clause(row(N), _), ( writeq(N), nl, ( row(N) -> true ; writeln(rowfailed) ) ))).
