% Streams: write/2 of many short terms to a memory-less sink, counted by character_count/2.
put(S) :- between(1, 2000, I), write(S, f(I, abc)), nl(S), fail.
put(_).
bench(C) :- setup_call_cleanup(open('/dev/null', write, S), (put(S), character_count(S, C)), close(S)).
