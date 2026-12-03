% ORIGINAL: the rows of test/files/test_open_lock_swipl.jl (open/4's lock(Lock) and wait(Bool) options, pl-file.c openStream and
% pl-stream.c Sopen_file, one process).
% test/files/test_open_lock_swipl.pl - the rows of the lock option. Each `tN(R)` is one row; test_open_lock_swipl.out holds
% swipl 10.1.20's answers (`ok`, then one line per row: its name and every solution), as the test's driver prints them.
% The test runs the rows in a fresh working directory (it holds the directory `lk_lock_dir`). An error is caught inside the
% row and answered as err(Formal, Context): the context is the predicate indicator and the message (`none` when it is no
% atom); a failure is answered as the atom `failed`. No row holds a lock from a second process (the harness has one): see the
% test file's header.

ex(G, R) :- catch(( G -> R = true ; R = failed ), error(E, C), ( cmsg(C, M), R = err(E, M) )).
cmsg(context(P, M), r(P, M1)) :- !, ( atom(M) -> M1 = M ; M1 = none ).
cmsg(_, none).
f(lk_lock_f1) :- ( exists_file(lk_lock_f1) -> delete_file(lk_lock_f1) ; true ).
mkf(F) :- f(F), open(F, write, S), write(S, abc), close(S).

% every lock atom with every mode that can hold it (a read lock needs a descriptor open for reading, a write lock one open for
% writing: the other pairs are EBADF, rows t14-t17)
t0(R) :- f(F), ex(( open(F, write, S, [lock(write)]), close(S) ), R).
t1(R) :- f(F), ex(( open(F, write, S, [lock(exclusive)]), close(S) ), R).
t2(R) :- f(F), ex(( open(F, append, S, [lock(write)]), close(S) ), R).
t3(R) :- f(F), ex(( open(F, update, S, [lock(exclusive)]), close(S) ), R).
t4(R) :- mkf(F), ex(( open(F, read, S, [lock(read)]), close(S) ), R).
t5(R) :- mkf(F), ex(( open(F, read, S, [lock(shared)]), close(S) ), R).
t6(R) :- mkf(F), ex(( open(F, read, S, [lock(none)]), close(S) ), R).
t7(R) :- f(F), ex(( open(F, write, S, [lock(none)]), close(S) ), R).

% a second lock of the same process on the same file succeeds (fcntl record locks belong to the process)
t8(R) :- f(F), ex(( open(F, write, S1, [lock(write)]), open(F, append, S2, [lock(write)]), close(S2), close(S1) ), R).
t9(R) :- f(F), ex(( open(F, write, S1, [lock(exclusive)]), open(F, read, S2, [lock(read)]), close(S2), close(S1) ), R).
t10(R) :- mkf(F), ex(( open(F, read, S1, [lock(read)]), open(F, append, S2, [lock(write)]), close(S2), close(S1) ), R).
t11(R) :- f(F), ex(( open(F, write, S1, [lock(write)]), open(F, write, S2, [lock(write), wait(false)]), close(S2), close(S1) ), R).
% closing a stream of the file releases the process's locks on it: a later lock still works
t12(R) :- f(F), ex(( open(F, write, S1, [lock(write)]), open(F, append, S2, [lock(write)]), close(S1), close(S2),
                     open(F, append, S3, [lock(write)]), close(S3) ), R).
t13(R) :- f(F), ex(( open(F, write, S, [lock(write)]), write(S, hello), close(S), size_file(F, N) ), R0), R = r(R0, N).

% a lock the descriptor cannot hold: EBADF, answered as existence_error with the message of strerror
t14(R) :- mkf(F), ex(open(F, read, _, [lock(write)]), R).
t15(R) :- f(F), ex(open(F, write, _, [lock(read)]), R).
t16(R) :- f(F), ex(open(F, append, _, [lock(shared)]), R).
t17(R) :- mkf(F), ex(open(F, read, _, [lock(exclusive)]), R).

% the errors: the order of the checks and what is checked before a file is opened
t18(R) :- f(F), ex(open(F, write, _, [lock(foo)]), R0), ( exists_file(F) -> E = exists ; E = none ), R = r(R0, E).
t19(R) :- f(F), ex(open(F, write, _, [lock(1)]), R).
t20(R) :- f(F), ex(open(F, write, _, [lock(_)]), R).
t21(R) :- f(F), ex(open(F, write, _, [lock(foo), type(foo)]), R).
t22(R) :- f(F), ex(open(F, foo, _, [lock(foo)]), R).
t23(R) :- f(F), ex(open(F, write, _, [lock(foo), alias(lk_a23)]), R).
t24(R) :- f(F), ex(open(F, write, _, [wait(foo)]), R).
t25(R) :- f(F), ex(open(F, write, _, [lock(foo), wait(foo)]), R).
t26(R) :- ex(open('lk_lock_nodir/f', write, _, [lock(write)]), R).
t27(R) :- ex(open(lk_lock_dir, write, _, [lock(write)]), R).
t28(R) :- f(F), ex(open(F, write, _, [lock(write), type(foo)]), R).
t29(R) :- f(F), ex(open(F, write, _, [lock(write), encoding(foo)]), R).

% the lock beside the other options, and `wait` alone
t30(R) :- f(F), ex(( open(F, write, S, [lock(write), alias(lk_a30)]), stream_property(S, alias(A)), close(S) ), R0), R = r(R0, A).
t31(R) :- f(F), ex(( open(F, write, S, [lock(write), type(binary)]), stream_property(S, type(T)), close(S) ), R0), R = r(R0, T).
t32(R) :- f(F), ex(( open(F, write, S, [lock(write), bom(true)]), close(S), size_file(F, N) ), R0), R = r(R0, N).
t33(R) :- f(F), ex(( open(F, write, S, [lock(write), create([read])]), close(S) ), R).
t34(R) :- f(F), ex(( open(F, write, S, [wait(false)]), close(S) ), R).
t35(R) :- f(F), ex(( open(F, write, S, [wait(true), lock(write)]), close(S) ), R).
t36(R) :- f(F), ex(( open(F, write, S, [lock(write), wait(false)]), close(S) ), R).
t37(R) :- f(F), ex(( open(F, write, S, [lock(read), lock(write)]), close(S) ), R).
t38(R) :- f(F), ex(( open(F, write, S, [lock(write), lock(read)]), close(S) ), R).
t39(R) :- f(F), ex(( open(F, write, S, [wait(false), wait(true), lock(write)]), close(S) ), R).

% the file is truncated by the open before the lock is taken, and a failed lock leaves no stream behind
t40(R) :- mkf(F), ex(( open(F, write, S, [lock(write)]), close(S), size_file(F, N) ), R0), R = r(R0, N).
t41(R) :- mkf(F), ex(( open(F, append, S, [lock(write)]), write(S, def), close(S), size_file(F, N) ), R0), R = r(R0, N).
t42(R) :- mkf(F), ex(open(F, read, _, [lock(write)]), R0),
    findall(S, ( stream_property(S, file_name(X)), sub_atom(X, _, _, 0, F) ), L), length(L, N), R = r(R0, N).
t43(R) :- f(F), ex(open(F, write, _, [lock(foo)]), R0),
    findall(S, ( stream_property(S, file_name(X)), sub_atom(X, _, _, 0, F) ), L), length(L, N), R = r(R0, N).
