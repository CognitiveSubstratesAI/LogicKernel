% ORIGINAL: the rows of test/files/test_protocol_swipl.jl (pl-file.c protocol/1, protocola/1, noprotocol/0, protocolling/1; the
% `tee` of the standard streams). The copied text is written to user_error. Each `tN(R)` is one row.

tmp(P) :- tmp_file(proto, P).
codes(S, Cs) :- get_code(S, C), ( C == -1 -> Cs = [] ; Cs = [C|T], codes(S, T) ).
rd(P, Cs) :- open(P, read, S), codes(S, Cs), close(S).
done(Ps) :- noprotocol, forall(member(P, Ps), catch(delete_file(P), _, true)).

% what is written while protocolling is in the file
t0(R) :- tmp(P), protocol(P), write(user_error, hello), nl(user_error), noprotocol, rd(P, R), done([P]).
% protocolling/1 gives the file while on, and fails after
t1(R) :- tmp(P), protocol(P), ( protocolling(F), F == P -> A = on ; A = other ), noprotocol,
    ( protocolling(_) -> B = still ; B = off ), R = r(A, B), done([P]).
% protocola/1 appends
t2(R) :- tmp(P), protocol(P), write(user_error, a), noprotocol, protocola(P), write(user_error, b), noprotocol, rd(P, R), done([P]).
% protocol/1 truncates
t3(R) :- tmp(P), protocol(P), write(user_error, abc), noprotocol, protocol(P), write(user_error, d), noprotocol, rd(P, R), done([P]).
% a second protocol/1 closes the first
t4(R) :- tmp(P), tmp(Q), protocol(P), write(user_error, x), protocol(Q), write(user_error, y), noprotocol,
    rd(P, A), rd(Q, B), R = r(A, B), done([P, Q]).
% a write to another stream is not copied
t5(R) :- tmp(P), tmp(F), protocol(P), open(F, write, S), write(S, other), close(S), noprotocol, rd(P, R), done([P, F]).
% after noprotocol nothing is copied
t6(R) :- tmp(P), protocol(P), write(user_error, in), noprotocol, write(user_error, out), rd(P, R), done([P]).
% an unbound file: the error, and no protocol
t7(R) :- catch(protocol(_), error(E, _), true), ( protocolling(_) -> B = on ; B = off ), R = r(E, B), noprotocol.
% the previous protocol is closed before the new file is opened
t8(R) :- tmp(P), protocol(P), catch(protocol('/nonexistent_dir_lk/x'), error(E, _), true), E = existence_error(K, _),
    ( protocolling(_) -> B = on ; B = off ), R = r(K, B), done([P]).
% format/2, put_code/2 and print/2 go through the same copy
t9(R) :- tmp(P), protocol(P), format(user_error, "~d-~a", [12, z]), put_code(user_error, 945), print(user_error, f('A')),
    nl(user_error), noprotocol, open(P, read, S, [encoding(utf8)]), codes(S, R), close(S), done([P]).
