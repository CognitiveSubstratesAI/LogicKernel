% ORIGINAL: the rows of test_nullstream_swipl.jl: open_null_stream/1 (pl-file.c).
t1(R) :- open_null_stream(S), write(S, ab), nl(S), write(S, cde), line_count(S, L), line_position(S, P), close(S), R = L-P.
t2(R) :- open_null_stream(S), '$stream_property'(S, encoding(E)), close(S), R = E.
t3(R) :- open_null_stream(S), '$stream_property'(S, mode(M)), close(S), R = M.
t4(R) :- open_null_stream(S), '$stream_property'(S, buffer(B)), close(S), R = B.
t5(R) :- open_null_stream(S), catch(get_char(S, _), error(permission_error(A, B, _), _), true), close(S), R = A-B.
t6(R) :- catch(open_null_stream(foo), error(E, _), true), R = E.
t7(R) :- open_null_stream(S), seek(S, 10, bof, P), close(S), R = P.
t8(R) :- open_null_stream(S), ( catch(seek(S, 0, current, _), error(_, _), fail) -> R = sought ; R = refused ), close(S).
t9(R) :- open_null_stream(S), ( blob(S, stream) -> R = stream ; R = other ), close(S).
