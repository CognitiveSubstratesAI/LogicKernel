% THR-C2c oracle probes (swipl 10.1.20): the expected values of rows tc13..tc19 of test/thread/test_thread_create.jl
:- initialization(main, main).
main :-
    % p6: the at_exit option sees the thread's status
    thread_self(Me),
    thread_create(thread_exit(foo), T1, [at_exit((thread_self(S0), thread_property(S0, status(St)), thread_send_message(Me, st(St))))]),
    thread_join(T1, J1), thread_get_message(Me, st(X1)), writeq(p6(J1, X1)), nl,
    % p2: later hooks first
    thread_create((thread_at_exit(thread_send_message(Me, h(b))), thread_at_exit(thread_send_message(Me, h(c)))), T2,
                  [at_exit(thread_send_message(Me, h(a)))]),
    thread_join(T2, J2), thread_get_message(Me, h(H1)), thread_get_message(Me, h(H2)), thread_get_message(Me, h(H3)),
    writeq(p2(J2, H1, H2, H3)), nl,
    % p1 / p7
    forall(member(G, [thread_exit(foo), throw(bar), fail, true]),
           ( thread_create(G, T, []), thread_join(T, S), writeq(p7(G, S)), nl )),
    % m1
    mutex_create(M), thread_create(mutex_lock(M), T3), thread_join(T3, S3),
    mutex_property(M, status(MS)), ( mutex_trylock(M) -> TL = true ; TL = false ),
    ( MS = locked(_, N) -> writeq(m1(S3, locked(N), TL)) ; writeq(m1(S3, MS, TL)) ), nl,
    true.
