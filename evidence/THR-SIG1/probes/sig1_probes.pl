% THR-SIG1 oracle probes (swipl 10.1.20); run: swipl -q sig1_probes.pl
p(Name, G) :- ( catch(G, E, (format("~w: caught ~q~n", [Name, E]))) -> true ; format("~w: failed~n", [Name]) ).

% s1: a signal to a thread blocked in thread_get_message runs its goal; the wait resumes
s1 :- message_queue_create(Q),
      thread_self(Me),
      thread_create((thread_get_message(Q, M), thread_send_message(Me, got(M))), T, []),
      sleep(0.2),
      thread_signal(T, thread_send_message(Me, sig_ran)),
      thread_get_message(Me, A), thread_send_message(Q, hello),
      thread_get_message(Me, B), thread_join(T, S),
      format("s1: ~q ~q ~q~n", [A, B, S]).
% s2: a busy thread sees the signal (VM poll)
loop :- loop.
s2 :- thread_create(loop, T, []), sleep(0.2),
      thread_signal(T, throw(stop)), thread_join(T, S), format("s2: ~q~n", [S]).
% s3: ordering of queued signals on a blocked thread
s3 :- message_queue_create(Q), thread_self(Me),
      thread_create(thread_get_message(Q, _), T, []), sleep(0.2),
      thread_signal(T, thread_send_message(Me, a)),
      thread_signal(T, thread_send_message(Me, b)),
      thread_signal(T, thread_send_message(Me, c)),
      thread_get_message(Me, X1), thread_get_message(Me, X2), thread_get_message(Me, X3),
      thread_send_message(Q, done), thread_join(T, S),
      format("s3: ~q ~q ~q ~q~n", [X1, X2, X3, S]).
% s4: a signal whose goal throws unwinds the wait; the thread's catch sees it
s4 :- message_queue_create(Q), thread_self(Me),
      thread_create(catch(thread_get_message(Q, _), E, thread_send_message(Me, caught(E))), T, []),
      sleep(0.2), thread_signal(T, throw(boom)),
      thread_get_message(Me, R), thread_join(T, S), format("s4: ~q ~q~n", [R, S]).
% s5: a signal to a finished (not joined) thread
s5 :- thread_create(true, T, []), sleep(0.2),
      p(s5, thread_signal(T, true)), thread_join(T, S), format("s5 status: ~q~n", [S]).
% s6: unknown thread (alias, number), a joined thread id
s6 :- p(s6a, thread_signal(nosuchthread, true)),
      p(s6b, thread_signal(99999, true)),
      thread_create(true, T, []), thread_join(T, _), p(s6c, thread_signal(T, true)).
% s7: type errors / instantiation
s7 :- p(s7a, thread_signal(_, true)), p(s7b, thread_signal(f(x), true)),
      thread_create(thread_get_message(_), T, []),
      p(s7c, thread_signal(T, 0)), p(s7d, thread_signal(T, 99)),
      p(s7e, thread_signal(T, _)), p(s7f, thread_signal(T, 42)),
      thread_signal(T, thread_exit(bye)), thread_join(T, S), format("s7 status: ~q~n", [S]).
% s8: a signal goal that fails: the wait resumes
s8 :- message_queue_create(Q), thread_self(Me),
      thread_create((thread_get_message(Q, M), thread_send_message(Me, got(M))), T, []),
      sleep(0.2), thread_signal(T, fail),
      thread_send_message(Q, x), thread_get_message(Me, R), thread_join(T, S),
      format("s8: ~q ~q~n", [R, S]).
% s9: signal to self: runs at the next poll
s9 :- thread_self(Me), thread_signal(Me, assertz(s9_ran)), (s9_ran -> format("s9: ran~n") ; format("s9: not ran~n")).
:- dynamic s9_ran/0.
% s10: module qualification: sig_pending on a blocked thread (sig_block) and goal module
s10 :- thread_self(Me),
      thread_create((sig_block(foo(_)), thread_send_message(Me, ready),
                     thread_get_message(go), sig_pending(L), thread_send_message(Me, pending(L)),
                     sig_remove(foo(_), R), thread_send_message(Me, removed(R)),
                     sig_pending(L2), thread_send_message(Me, pending2(L2))), T, []),
      thread_get_message(Me, ready),
      thread_signal(T, foo(1)), thread_signal(T, bar:foo(2)),
      thread_send_message(T, go),
      thread_get_message(Me, P1), thread_get_message(Me, P2), thread_get_message(Me, P3),
      thread_join(T, S), format("s10: ~q ~q ~q ~q~n", [P1, P2, P3, S]).
foo(X) :- format("foo(~q) ran~n", [X]).
run :- forall(member(G, [s1,s2,s3,s4,s5,s6,s7,s8,s9,s10]), (catch(G, E, format("~w: top ~q~n", [G, E])) -> true ; format("~w: FAILED~n", [G]))).
:- initialization((run, halt)).
