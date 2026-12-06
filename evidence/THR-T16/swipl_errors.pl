:- dynamic t16_p/1, t16_m/1.
t(G) :- catch(call_with_time_limit(8,(G -> format("~q: true~n",[G]) ; format("~q: false~n",[G]))), E, format("~q: EXC ~q~n",[G,E])), flush_output.
:- t(thread_wait(true,[])).
:- t(thread_wait(true,[db(true)])).
:- t(thread_wait(fail,[timeout(0)])).
:- t(thread_wait(fail,[retry_every(0.05),timeout(0)])).
:- t(thread_wait(true,[timeout(-1)])).
:- assertz(t16_p(0)), retract(t16_p(0)).
:- t((thread_wait(true,[wait_preds([t16_p/1]),modified(L)]), L==[])).
:- t(thread_wait(true,[db(x)])).
:- t(thread_wait(true,[modified([a])])).
:- t(thread_wait(true,[retry_every(x)])).
:- t(thread_wait(true,[wait_preds(foo)])).
:- t(thread_wait(true,[wait_preds([lists:t16_q/1])])).
:- t(thread_wait(true,[wait_preds([t16_q/x])])).
:- thread_local t16_tl/1.
:- t(thread_wait(true,[wait_preds([t16_tl/1])])).
:- t(thread_wait(true,[wait_preds([foo(a)])])).
:- t(thread_update(true,[notify(bad)])).
:- t(thread_update(true,[])).
:- t(thread_update(true,[notify(signal)])).
:- t(thread_update(fail,[notify(signal)])).
:- t(thread_update(true,[notify(broadcast),module(foo)])).
:- t(thread_update(true,[notify(1)])).
:- t(thread_update(true,[notify(_)])).
:- t(thread_update(true,foo)).
:- t(thread_update(throw(x),[])).
:- t((thread_wait((t16_m(_)->true;assertz(t16_m(1)),fail),[wait_preds([t16_m/1]),modified(L),retry_every(0.05),timeout(60)]), L==[t16_m/1])).
