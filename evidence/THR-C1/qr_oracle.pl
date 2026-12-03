drain(Q, L) :- ( thread_peek_message(Q, X) -> thread_get_message(Q, X), L = [X|T], drain(Q, T) ; L = [] ).
after(S, G, Id) :- thread_create((sleep(S), G), Id, []).
waited(T0, W) :- get_time(T1), D is T1 - T0, ( D >= 0.25 -> W = waited ; W = early ).
t_qr01(R) :- message_queue_create(Q), get_time(T0), after(0.3, thread_send_message(Q, x), Id), thread_get_message(Q, x), waited(T0, W), thread_join(Id, S), R = r(W, S).
t_qr02(R) :- message_queue_create(Q), thread_send_message(Q, a), get_time(T0), after(0.3, thread_send_message(Q, b), Id), thread_get_message(Q, b), waited(T0, W), thread_join(Id, S), drain(Q, L), R = r(W, S, L).
t_qr03(R) :- message_queue_create(Q), get_time(T0), after(0.3, thread_send_message(Q, x), Id), thread_get_message(Q, x, []), waited(T0, W), thread_join(Id, S), R = r(W, S).
t_qr04(R) :- message_queue_create(Q), get_time(T0), after(0.3, thread_send_message(Q, x), Id), thread_get_message(Q, x, [signals(true)]), waited(T0, W), thread_join(Id, S), R = r(W, S).
t_qr05(R) :- thread_self(Me), get_time(T0), after(0.3, thread_send_message(Me, qr05_nothing), Id), thread_get_message(qr05_nothing), waited(T0, W), thread_join(Id, S), R = r(W, S).
t_qr06(R) :- message_queue_create(Q, [max_size(1)]), thread_send_message(Q, a), get_time(T0), after(0.3, thread_get_message(Q, a), Id), thread_send_message(Q, b), waited(T0, W), thread_join(Id, S), drain(Q, L), R = r(W, S, L).
t_qr07(R) :- message_queue_create(Q, [max_size(1)]), thread_send_message(Q, a), get_time(T0), after(0.3, thread_get_message(Q, a), Id), thread_send_message(Q, b, []), waited(T0, W), thread_join(Id, S), drain(Q, L), R = r(W, S, L).
t_qr08(R) :- get_time(T0), after(0.3, thread_send_message(main, qr08_nothing), Id), thread_get_message(main, qr08_nothing), waited(T0, W), thread_join(Id, S), R = r(W, S).
t_qr09(R) :- message_queue_create(Q), thread_send_message(Q, a), message_queue_set(Q, max_size(1)), get_time(T0), after(0.3, thread_get_message(Q, a), Id), thread_send_message(Q, b), waited(T0, W), thread_join(Id, S), drain(Q, L), R = r(W, S, L).
t_qr10(R) :- engine_create(x, true, E), get_time(T0), after(0.3, thread_send_message(E, x), Id), thread_get_message(E, x), waited(T0, W), thread_join(Id, S), engine_destroy(E), R = r(W, S).
t_qr11(R) :- message_queue_create(Q), get_time(T0), after(0.3, thread_send_message(Q, x), Id), thread_get_message(Q, x, [signals(0.5)]), waited(T0, W), thread_join(Id, S), R = r(W, S).
t_qr12(R) :- message_queue_create(Q, [max_size(1)]), thread_send_message(Q, a), get_time(T0), after(0.3, thread_get_message(Q, a), Id), thread_send_message(Q, b, [signals(false)]), waited(T0, W), thread_join(Id, S), drain(Q, L), R = r(W, S, L).
t_qw01(R) :- message_queue_create(Q), thread_create(thread_get_message(Q, _), Id, []), sleep(0.3), message_queue_property(Q, waiting(N)), thread_send_message(Q, go), thread_join(Id, S), ( message_queue_property(Q, waiting(N1)) -> true ; N1 = none ), R = r(N, S, N1).
t_qw02(R) :- message_queue_create(Q, [max_size(1)]), thread_send_message(Q, a), get_time(T0), ( thread_send_message(Q, b, [timeout(0.1)]) -> X = sent ; X = timedout ), get_time(T1), D is T1 - T0, ( D >= 0.1 -> W = waited ; W = early ), drain(Q, L), R = r(X, W, L).
t_qw03(R) :- message_queue_create(Q), get_time(T0), ( thread_get_message(Q, x, [timeout(0.1)]) -> X = got ; X = timedout ), get_time(T1), D is T1 - T0, ( D >= 0.1 -> W = waited ; W = early ), R = r(X, W).
t_qw04(R) :- message_queue_create(Q), thread_create(thread_get_message(Q, _), Id, []), sleep(0.3), message_queue_destroy(Q), thread_join(Id, S), ( S = exception(error(existence_error(message_queue, Q1), context(system:thread_get_message/2, _))), Q1 == Q -> R = destroyed ; R = S ).
run :- forall(member(N, [qr01,qr02,qr03,qr04,qr05,qr06,qr07,qr08,qr09,qr10,qr11,qr12,qw01,qw02,qw03,qw04]), ( atom_concat(t_, N, P), G =.. [P, R], ( catch(G, E, (R = ex(E))) -> true ; R = failed ), print(N-R), nl )).
:- initialization((run, halt)).
