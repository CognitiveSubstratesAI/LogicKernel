% ORIGINAL: the rows of test/files/test_s13divstr_alias_swipl.jl — no swipl-devel counterpart.
% The aliases a stream is known by (pl-file.c aliasStream, unaliasStream), the source location after a close (freeStream) and a standard
% stream that another thread closed (get_stream_handle). all(A): one line a row; the .out holds swipl 10.1.20's (18168e62).
al(S, L) :- findall(A, stream_property(S, alias(A)), L).
has(S, As, L) :- findall(A, (member(A, As), stream_property(S, alias(A))), L).
two(S, T) :- open_null_stream(S), open_null_stream(T), set_stream(S, alias(a1)), set_stream(S, alias(b1)).
er(G, R) :- catch((G -> R = true ; R = false), error(F, _), R = F).
mk(F) :- tmp_file(sl, F), open(F, write, O), format(O, "a.~nb.~nc.~n", []), close(O).
sl(R) :- ( source_location(F, L) -> file_base_name(F, B0), (sub_atom(B0, _, _, _, sl) -> B = file ; B = other), R = B:L ; R = none ).
thr(Alias, R) :- mk(F), open(F, write, S), stream_property(Old, alias(Alias)), set_stream(S, alias(Alias)),
    thread_create((thread_get_message(go), er(flush_output(Alias), R0), thread_exit(R0)), Id),
    close(S), set_stream(Old, alias(Alias)), thread_send_message(Id, go), thread_join(Id, exited(R)).
r(first, L) :- two(S, T), al(S, L), close(S), close(T).
r(both, L) :- two(S, T), has(S, [a1, b1], L), close(S), close(T).
r(last_taken, L) :- two(S, T), set_stream(T, alias(b1)), has(S, [a1, b1], L), close(S), close(T).
r(last_taken_add, L-M) :- two(S, T), set_stream(T, alias(b1)), set_stream(S, alias(c1)), al(S, L), has(S, [a1, b1, c1], M), close(S), close(T).
r(first_taken_add, L-M) :- two(S, T), set_stream(T, alias(a1)), set_stream(S, alias(c1)), al(S, L), has(S, [a1, b1, c1], M), close(S), close(T).
r(last_again, L-M) :- two(S, T), set_stream(S, alias(b1)), al(S, L), has(S, [a1, b1], M), close(S), close(T).
r(first_again, L-M) :- two(S, T), set_stream(S, alias(a1)), al(S, L), has(S, [a1, b1], M), close(S), close(T).
r(forgotten_use, R) :- two(S, T), set_stream(T, alias(b1)), set_stream(S, alias(c1)), er(put_char(a1, x), R), close(S), close(T).
r(forgotten_closed, R-Q) :- two(S, T), set_stream(T, alias(b1)), set_stream(S, alias(c1)), close(S), er(put_char(a1, x), R), er(put_char(c1, x), Q), close(T).
r(forgotten_reused, R) :- two(S, T), set_stream(T, alias(b1)), set_stream(S, alias(c1)), close(S), set_stream(T, alias(a1)), er(put_char(a1, x), R), close(T).
r(source, [R1, R2]) :- mk(F), open(F, read, S), read(S, _), read(S, _), sl(R1), close(S), sl(R2).
r(source_other, [R1, R2, R3]) :- mk(F), mk(G), open(F, read, S), open(G, read, T), read(S, _), read(T, _), read(T, _), sl(R1), close(S), sl(R2), close(T), sl(R3).
r(thread_output, R) :- thr(user_output, R).
r(thread_error, R) :- thr(user_error, R).
all(A) :- findall(L, (clause(r(N, _), _), (catch(r(N, R), E, R = raised(E)) -> true ; R = failed), format(atom(L), "~w: ~q", [N, R])), Ls), atomic_list_concat(Ls, '\n', A).
