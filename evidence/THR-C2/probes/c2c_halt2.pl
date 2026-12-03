:- initialization(main, main).
main :-
    thread_self(Me),
    thread_create(catch(thread_get_message(tc_q, _), E, thread_send_message(Me, caught(E))), _, [alias(tc_b)]),
    thread_create(thread_join(tc_b, _), _, [alias(tc_j)]),
    at_halt((thread_get_message(Me, M, [timeout(2)]) -> writeq(got(M)), nl ; writeq(none), nl)),
    halt(3).
