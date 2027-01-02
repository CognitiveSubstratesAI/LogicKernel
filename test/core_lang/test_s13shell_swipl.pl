% UPSTREAM: none. Rows of S13SHELL: shell/1,2 and pipe streams; test_s13shell_swipl.out is swipl 11.1.0's output of them:
%   printf 'from_stdin\n' | swipl -q -f none -F none -g t -t halt test_s13shell_swipl.pl 2>/dev/null | cat
% (Linux: /proc/self.)
p(N, T) :- format("~w ~q~n", [N, T]), flush_output.
try(N, G) :- ( catch(G, error(E, _), (p(N, E))) -> true ; p(N, failed) ).
st(N, C) :- try(N, (shell(C, S), p(N, S))).

t :-
    st(exit0, 'exit 0'), st(exit3, 'exit 3'), st(exit200, 'exit 200'), st(notfound, '/nonexistent_x 2>/dev/null'),
    try(shell1_true, (shell(true), p(shell1_true, yes))),
    try(shell1_false, (shell(false), p(shell1_false, yes))),
    st(sigint, 'kill -INT $$'), st(sigkill, 'kill -KILL $$'), st(sigterm, 'kill -TERM $$'), st(sigpipe, 'kill -PIPE $$; exit 7'),
    write(before_), shell('echo child'), write(after), nl, flush_output,
    st(env, 'echo $PROLOGCHILD $0'),
    setenv('S13SHELL_V', 'a b'), st(setenv, 'echo "$S13SHELL_V"'),
    st(parent_int, 'kill -INT $PPID; echo survived'),
    st(signals, 'grep -E "^Sig(Ign|Blk)" /proc/self/status'),
    % the shell's own mask, by builtins: a command the shell starts may have its mask cleared by the shell
    st(mask, 'while read a b; do case $a in SigBlk:) echo $a $b;; esac; done </proc/self/status'),
    st(fds, 'ls /proc/self/fd | tr "\\n" " "; echo'),
    rd(psignals, 'grep -E "^Sig(Ign|Blk)" /proc/self/status'),
    rd(pmask, 'while read a b; do case $a in SigBlk:) echo $a $b;; esac; done </proc/self/status'),
    rd(penv, 'echo "[$PROLOGCHILD]" $0 "$S13SHELL_V"'),
    rd(pstdin, 'cat'),
    open('/dev/null', read, F), open(pipe('sleep 0.1'), write, W0),
    rd(fds_open, 'ls /proc/self/fd | tr "\\n" " "'), st(fds_open_shell, 'ls /proc/self/fd | tr "\\n" " "; echo'),
    close(W0), close(F),
    open(pipe('head -c 1000000 /dev/zero | tr "\\0" a'), read, B), read_string(B, Len, _), close(B), p(big_read, Len),
    open(pipe('wc -c'), write, C), format(C, "~*c", [1000000, 0'a]), close(C), p(big_write, closed),
    open(pipe('sleep 0.3; echo late'), write, L), write(before_close), nl, flush_output, close(L), p(late, closed),
    try(early_end, early_end),
    try(close_exit3, (open(pipe('exit 3'), read, P1), close(P1), p(close_exit3, closed))),
    try(close_killed, (open(pipe('kill -KILL $$'), read, P2), close(P2), p(close_killed, closed))),
    try(close_write_fail, (open(pipe('exit 3'), write, P3), close(P3), p(close_write_fail, closed))),
    try(reader_first, reader_first),
    try(props, props),
    try(threads, threads).

rd(N, C) :- try(N, (open(pipe(C), read, S), read_string(S, _, T), close(S), p(N, T))).

early_end :-
    open(pipe('head -c 1 >/dev/null'), write, W),
    catch((between(1, 100, _), format(W, "~*c", [100000, 0'a]), flush_output(W), fail ; p(early_end, no_error)),
          error(io_error(A, _), context(_, M)), p(early_end, A-M)),
    catch(close(W), error(io_error(A2, _), _), p(early_end_close, A2)).

reader_first :-
    open(pipe('yes "t." 2>/dev/null'), read, S), read_term(S, T, []), close(S), p(reader_first, T).

props :-
    open(pipe(cat), write, W),
    ( stream_property(W, file_no(N)), integer(N) -> p(props_fd, integer) ; p(props_fd, none) ),
    ( stream_property(W, reposition(R)) -> true ; R = none ), p(props_reposition, R),
    ( stream_property(W, mode(M)) -> true ; M = none ), p(props_mode, M),
    close(W).

% two pipes at once, each in a thread of its own
one(K, Main) :-
    format(atom(C), 'sleep 0.2; echo "t(~w)."', [K]),
    open(pipe(C), read, S), read_term(S, T, []), close(S),
    open(pipe('cat >/dev/null'), write, W), format(W, "~*c", [200000, 0'a]), close(W),
    shell('exit 5', X),
    thread_send_message(Main, got(K, T, X)).
threads :-
    thread_self(Me),
    thread_create(one(1, Me), A, []), thread_create(one(2, Me), B, []),
    thread_get_message(Me, got(1, T1, X1), [timeout(30)]), thread_get_message(Me, got(2, T2, X2), [timeout(30)]),
    thread_join(A, SA), thread_join(B, SB),
    p(threads, [T1, X1, SA, T2, X2, SB]).
