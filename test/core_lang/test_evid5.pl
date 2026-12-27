% ORIGINAL: the rows of test/core_lang/test_evid5.jl — not an upstream file.
% test/core_lang/test_evid5.pl — EVID5's rows (audit D-1443 (c)): pl-stream.c S__wait, the timeout wait of a stream, seen through set_stream/2's
% timeout(Seconds), stream_property/2's timeout(Time), and a read or a flush on a stream that has one. Each `tN(R)` is one row; test_evid5.out
% holds the pin's (swipl 10.1.20, 18168e62) answers: R is the answer term, or false, or error(Formal) with the stream argument dropped
% (a stream blob has no stable text).
%   t0-t2   the rows both sides answer alike: the default timeout is `infinite`, `timeout(infinite)` is accepted, `timeout(foo)` is a type error
%   t3      pl-stream.c:667-671 (S__fillbuf: `s->timeout >= 0 && !s->downstream`, then S__wait): a file stream with timeout(0.5) reads at once
%   t4      pl-stream.c:568-570 (S__flushbuf, the same guard): a file stream opened for writing, timeout(0.5), a write and a flush
%   t5      pl-stream.c:461-480, 510 (S__wait: `fd == INVALID_SOCKET` sets "not a socket"): a string stream has no descriptor, a read with a timeout
%           answers io_error(read, S)
%   t6      pl-file.c:2368-2382 (`tmo < 0` becomes 0): timeout(-3) reads back as 0.0
%   t7      pl-stream.c:667 with the timeout infinite: S__wait is not called, a string stream reads
% THE KERNEL DIFFERS (known, pinned in test_evid5.jl): rows t3-t6 are `permission_error(timeout, stream)` there, because S__wait
% is still without code (checked at cdef44bd6), so the `timeout` arm of set_stream (src/os/pl-file.jl) refuses a finite time.
% A kernel that gains S__wait flips those four pins to swipl's lines.
% UNTESTED on the kernel: written without a compile, the gate decides
ans(T, G, R) :- catch(( G -> R = T ; R = false ), error(E, _), ( norm(E, E1), R = error(E1) )).
norm(permission_error(A, B, _), permission_error(A, B)) :- !.
norm(io_error(A, _), io_error(A)) :- !.
norm(E, E).

% a file of two clauses, written by the row
mk(F) :- tmp_file(evid5, F), open(F, write, W), write(W, 'foo(1).\nfoo(2).\n'), close(W).

t0(R) :- ans(T, ( mk(F), open(F, read, S), stream_property(S, timeout(T)), close(S), delete_file(F) ), R).
t1(R) :- ans(T, ( mk(F), open(F, read, S), set_stream(S, timeout(infinite)), stream_property(S, timeout(T)), close(S), delete_file(F) ), R).
t2(R) :- ans(x, ( mk(F), open(F, read, S), call_cleanup(set_stream(S, timeout(foo)), ( close(S), delete_file(F) )) ), R).
t3(R) :- ans(T-X, ( mk(F), open(F, read, S),
        call_cleanup(( set_stream(S, timeout(0.5)), stream_property(S, timeout(T)), read(S, X) ), ( close(S), delete_file(F) )) ), R).
t4(R) :- ans(T-ok, ( tmp_file(evid5w, F), open(F, write, S),
        call_cleanup(( set_stream(S, timeout(0.5)), stream_property(S, timeout(T)), write(S, 'a.\n'), flush_output(S) ),
                     ( close(S), delete_file(F) )) ), R).
t5(R) :- ans(T-X, ( open_string("abc.", S),
        call_cleanup(( set_stream(S, timeout(1.5)), stream_property(S, timeout(T)), read(S, X) ), close(S)) ), R).
t6(R) :- ans(T, ( mk(F), open(F, read, S),
        call_cleanup(( set_stream(S, timeout(-3)), stream_property(S, timeout(T)) ), ( close(S), delete_file(F) )) ), R).
t7(R) :- ans(T-X, ( open_string("abc.", S), set_stream(S, timeout(infinite)), stream_property(S, timeout(T)), read(S, X), close(S) ), R).
