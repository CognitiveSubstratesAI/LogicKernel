% S13KEYS2: the keys of the property predicates and the option tables of pl-thread.c and pl-mutex.c (11.1.0): thread_property/2, set_thread/2,
% message_queue_property/2, mutex_property/2, thread_create/3, engine_create/4, thread_get_message/3, thread_wait/2, thread_update/2. Each row
% t_Id(R) answers the list of the results of its goals: yes(Goal), no, or the formal part of the error; a thread, a queue or another blob is its type.
:- dynamic d/1.
a([], []).
a([G|T], [A|TA]) :- r(G, A), a(T, TA).
r(G, A) :- catch(( G -> A0 = G ; A0 = no ), E, ( E = error(F, _) -> A0 = F ; A0 = E )), s(A0, A).
s(X, '_') :- var(X), !.
s(X, T) :- blob(X, T), T \== text, T \== reserved_symbol, !.
s(X, Y) :- compound(X), !, X =.. [F|As], ss(As, Bs), Y =.. [F|Bs].
s(X, X).
ss([], []).
ss([H|T], [A|B]) :- s(H, A), ss(T, B).
t(Gs, R) :- a(Gs, As), format(atom(R), "~q", [As]).
keys(G, P, R) :- findall(K, ( call(G), functor(P, K, _) ), Ks), format(atom(R), "~q", [Ks]).
th(G, Os, Gs, R) :- catch(( thread_create(G, Id, Os), thread_join(Id, _), A = [created] ), E, ( E = error(F, _), s(F, F1), A = [F1] )), t(Gs, R0), format(atom(R), "~q ~w", [A, R0]).

t_thread_keys(R) :- keys(thread_property(main, P), P, R).
t_thread_values(R) :- t([thread_property(main, id(_)), thread_property(main, alias(_)), thread_property(main, status(_)), thread_property(main, detached(_)), thread_property(main, debug(_)),
    thread_property(main, engine(_)), thread_property(main, thread(_)), thread_property(main, class(_))], R).
t_thread_bad(R) :- t([thread_property(main, nokey(_)), thread_property(main, 1), thread_property(main, id), thread_property(main, alias(_, _)), thread_property(nothread, _),
    thread_property(1.0, _), thread_property(main, detached(maybe)), thread_property(main, detached(off)), thread_property(main, status(1)), thread_property(main, id(a)),
    thread_property(_, nokey(_)), thread_property(main, "s")], R).
t_thread_size(R) :- ( thread_property(main, size(S)), integer(S), S > 0 -> R = positive ; R = no ).
t_thread_tid(R) :- ( thread_property(main, system_thread_id(S)), integer(S), S > 0 -> R = positive ; R = no ).
t_thread_done(R) :-
    thread_create(fail, A), thread_create(throw(x), B), thread_create(true, C), thread_create(thread_exit(bye), D), thread_self(Me),
    thread_create(( thread_get_message(go), thread_send_message(Me, ready), thread_get_message(end) ), E, [alias(s13_e), debug(false), class(console)]),
    thread_send_message(E, go), thread_get_message(ready), forall(member(X, [A, B, C, D]), w(X)),
    t([thread_property(A, status(_)), thread_property(B, status(_)), thread_property(C, status(_)), thread_property(D, status(_)), thread_property(C, size(_)),
       thread_property(C, debug_mode(_)), thread_property(C, system_thread_id(_)), thread_property(C, alias(_)), thread_property(C, class(_)), thread_property(C, debug(_)),
       thread_property(E, status(_)), thread_property(E, alias(_)), thread_property(E, class(_)), thread_property(E, debug(_)), thread_property(E, debug_mode(_))], R),
    thread_send_message(E, end), forall(member(X, [A, B, C, D, E]), thread_join(X, _)).
w(X) :- thread_property(X, status(S)), S \== running, !.
w(X) :- thread_statistics_yield, w(X).
thread_statistics_yield :- thread_self(M), thread_get_message(M, never_sent, [timeout(0.01)]), !.
thread_statistics_yield.
t_set_thread(R) :- t([set_thread(main, nokey(1)), set_thread(main, 1), set_thread(main, alias), set_thread(main, alias(x)), set_thread(main, alias(1)), set_thread(main, debug(maybe)),
    set_thread(main, debug(on)), set_thread(main, debug_mode(maybe)), set_thread(main, class(nocls)), set_thread(main, class(1)), set_thread(main, class(_)), set_thread(self, debug(true)),
    set_thread(nothread, debug(true)), set_thread(main, detached(true))], R).
t_set_class(R) :- t([set_thread(main, class(console)), thread_property(main, class(_)), set_thread(main, class(system)), thread_property(main, class(_)), set_thread(main, class(background)),
    thread_property(main, class(_))], R).

t_queue_keys(R) :- message_queue_create(Q, [alias(s13_q), max_size(3)]), keys(message_queue_property(Q, P), P, R), message_queue_destroy(Q).
t_queue_values(R) :- message_queue_create(Q, [alias(s13_q), max_size(3)]), thread_send_message(Q, a), t([message_queue_property(Q, alias(_)), message_queue_property(Q, size(_)),
    message_queue_property(Q, max_size(_)), message_queue_property(Q, waiting(_)), message_queue_property(_, alias(s13_q))], R), message_queue_destroy(Q).
t_queue_anonymous(R) :- message_queue_create(Q), t([message_queue_property(Q, alias(_)), message_queue_property(Q, size(_)), message_queue_property(Q, max_size(_))], R), message_queue_destroy(Q).
t_queue_bad(R) :- message_queue_create(Q), t([message_queue_property(Q, nokey(_)), message_queue_property(Q, 1), message_queue_property(Q, size), message_queue_property(noqueue, size(_)),
    message_queue_property(_, nokey(_)), message_queue_property(Q, size(a)), message_queue_set(Q, max_size(2)), message_queue_property(Q, max_size(_)), message_queue_set(Q, size(2)),
    message_queue_set(Q, max_size(a)), message_queue_set(Q, 1), message_queue_set(Q, max_size(-1))], R), message_queue_destroy(Q).
t_queue_options(R) :- t([message_queue_create(_, [alias(1)]), message_queue_create(_, [alias(_)]), message_queue_create(_, [max_size(a)]), message_queue_create(_, [max_size(-1)]),
    message_queue_create(_, [alias]), message_queue_create(_, [1]), message_queue_create(_, a), message_queue_create(_, [f(a, b)]), message_queue_create(x, [alias(y)]),
    message_queue_create(x, [])], R).

t_mutex_keys(R) :- mutex_create(M, [alias(s13_m)]), keys(mutex_property(M, P), P, R), mutex_destroy(M).
t_mutex_values(R) :- mutex_create(M, [alias(s13_m)]), mutex_lock(M), mutex_lock(M), t([mutex_property(M, alias(_)), mutex_property(M, status(_)), mutex_unlock(M), mutex_unlock(M),
    mutex_property(M, status(_)), mutex_property(_, alias(s13_m))], R), mutex_destroy(M).
t_mutex_bad(R) :- mutex_create(M), t([mutex_property(M, nokey(_)), mutex_property(M, 1), mutex_property(M, alias(_)), mutex_property(nomutex, _), mutex_property(1, _), mutex_property(_, nokey(_)),
    mutex_create(_, [alias(1)]), mutex_create(_, [alias]), mutex_create(x, [alias(y)]), mutex_create(_, a)], R), mutex_destroy(M).

t_create_bad(R) :- t([thread_create(true, _, [alias(1)]), thread_create(true, _, [debug(maybe)]), thread_create(true, _, [detached(maybe)]), thread_create(true, _, [stack_limit(a)]),
    thread_create(true, _, [stack_limit(-1)]), thread_create(true, _, [c_stack(a)]), thread_create(true, _, [at_exit(1)]), thread_create(true, _, [inherit_from(nothread)]),
    thread_create(true, _, [queue_max_size(a)]), thread_create(true, _, [class(1)]), thread_create(true, x, []), thread_create(true, x, [alias(y)]), thread_create(1, _, []),
    thread_create(true, _, [alias(main)]), thread_create(true, _, a), thread_create(true, _, [f(a, b)]), thread_create(true, _, [alias])], R).
t_create_class(R) :- thread_self(Me), thread_create(( thread_self(S), thread_property(S, class(C)), thread_property(S, detached(D)), thread_property(S, debug(B)), thread_send_message(Me, k(C, D, B)) ), Id, []),
    thread_join(Id, _), thread_get_message(k(A1, A2, A3)), format(atom(R), "~q", [k(A1, A2, A3)]).
t_create_class_free(R) :- th(true, [class(anything)], [], R).
t_create_queue(R) :- thread_self(Me), thread_create(( thread_self(S), ( message_queue_property(S, max_size(N)) -> true ; N = none ), thread_send_message(Me, k(N)) ), Id, [queue_max_size(7)]),
    thread_join(Id, _), thread_get_message(k(N)), format(atom(R), "~q", [N]).
t_create_limit(R) :- thread_self(Me), thread_create(( statistics(stack_limit, N), thread_send_message(Me, k(N)) ), Id, [stack_limit(33554432)]), thread_join(Id, _), thread_get_message(k(N)),
    format(atom(R), "~q", [N]).
t_create_id(R) :- t([thread_create(true, s13_t, [alias(s13_t)]), thread_join(s13_t, _)], R).

t_engine_bad(R) :- t(['$engine_create'(_, a-true, [alias(1)]), '$engine_create'(_, a-true, [stack_limit(a)]), '$engine_create'(_, a-true, [alias]), '$engine_create'(_, a-true, a),
    '$engine_create'(x, a-true, []), '$engine_create'(_, a-true, [inherit_from(nothread)])], R).
t_engine_limit(R) :- engine_create(N, statistics(stack_limit, N), E, [stack_limit(33554432)]), engine_next(E, N1), engine_destroy(E), format(atom(R), "~q", [N1]).
t_engine_limit_inf(R) :- X is inf, t([engine_create(a, true, _, [stack_limit(X)]), '$engine_create'(_, a-true, [stack_limit(-1)])], R0),
    engine_create(a, true, E, [stack_limit(inf)]), engine_create(a, true, F, [stack_limit(infinite)]), t([engine_next(E, _), engine_next(F, _)], R1), engine_destroy(E), engine_destroy(F),
    atom_concat(R0, R1, R).
t_engine_props(R) :- engine_create(a, true, E, [alias(s13_eng)]), t([thread_property(E, status(_)), thread_property(E, engine(_)), thread_property(E, alias(_)), thread_property(E, class(_)),
    thread_property(E, thread(_)), thread_property(E, detached(_)), thread_property(E, system_thread_id(_)), thread_property(E, debug(_)), is_engine(s13_eng)], R), engine_destroy(E).
t_engine_self(R) :- engine_create(T-S-D, ( engine_self(E), thread_property(E, thread(T)), thread_property(E, status(S)), thread_property(E, engine(D)) ), E1), engine_next(E1, X), engine_destroy(E1),
    format(atom(R), "~q", [X]).

t_timeout(R) :- message_queue_create(Q), t([thread_get_message(Q, a, [timeout(0)]), thread_get_message(Q, a, [timeout(-1)]), thread_get_message(Q, a, [timeout(0.01)]), thread_get_message(Q, a, [deadline(0)]),
    thread_get_message(Q, a, [timeout(a)]), thread_get_message(Q, a, [timeout(infinite)]), thread_get_message(Q, a, [deadline(a)]), thread_get_message(Q, a, [signals(maybe), timeout(0)]),
    thread_get_message(Q, a, [signals(-1), timeout(0)]), thread_get_message(Q, a, [signals(0.1), timeout(0)]), thread_get_message(Q, a, [signals(false), timeout(0)]),
    thread_get_message(Q, a, [timeout]), thread_get_message(Q, a, a), thread_get_message(Q, a, [timeout(5), deadline(0)]), thread_send_message(Q, a),
    thread_get_message(Q, a, [timeout(-1)])], R), message_queue_destroy(Q).
t_wait(R) :- t([thread_wait(fail, [timeout(0)]), thread_wait(true, [timeout(0)]), thread_wait(true, [db(maybe)]), thread_wait(true, [modified(a)]), thread_wait(true, [retry_every(a)]),
    thread_wait(true, [module(1)]), thread_wait(true, [wait_preds([+(d/1)])]), thread_wait(fail, [timeout(-1)]), thread_wait(true, [timeout(-1)]), thread_wait(true, a)], R).
t_update(R) :- t([thread_update(true, []), thread_update(fail, []), thread_update(true, [notify(none)]), thread_update(true, [notify(1)]), thread_update(true, [notify(signal)]), thread_update(true, [module(1)]),
    thread_update(true, a)], R).

go :- rows(L), forall(member(G, L), ( call(G, R) -> format("~w ~w~n", [G, R]) ; format("~w failed~n", [G]) )).
% the class of the main thread is set by the toplevel (boot/toplevel.pl): the first row sets it.
rows([t_set_class, t_thread_keys, t_thread_values, t_thread_bad, t_thread_size, t_thread_tid, t_thread_done, t_set_thread, t_queue_keys, t_queue_values, 
      t_queue_anonymous, t_queue_bad, t_queue_options, t_mutex_keys, t_mutex_values, t_mutex_bad, t_create_bad, t_create_class, t_create_class_free, 
      t_create_queue, t_create_limit, t_create_id, t_engine_bad, t_engine_limit, t_engine_limit_inf, t_engine_props, t_engine_self, t_timeout, t_wait, 
      t_update]).
