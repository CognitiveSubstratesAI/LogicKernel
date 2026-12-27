% Streams: stream resolution (getStream) by alias and by handle, many short calls.
loop(0, _, C, C) :- !.
loop(N, S, C0, C) :- line_position(S, P), line_position(user_output, _), C1 is C0 + P + 1, put_char(S, a), nl(S), N1 is N - 1, loop(N1, S, C1, C).
bench(C) :- setup_call_cleanup(open('/dev/null', write, S), loop(2000, S, 0, C), close(S)).
