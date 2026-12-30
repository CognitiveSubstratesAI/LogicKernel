% ORIGINAL: rows of test_s13divmisc2_swipl.jl (S13DIVMISC2).
% pl-event.c call_event_list walks the list's links while the listeners change it.
:- dynamic ev_p/1, ev_log/1.
ev_a(Act, _) :- assertz(ev_log(a(Act))).
ev_b(Act, _) :- assertz(ev_log(b(Act))).
ev_c(Act, _) :- assertz(ev_log(c(Act))).
ev_add(Act, _) :- assertz(ev_log(add(Act))), prolog_listen(ev_p/1, ev_b, [as(last), name(x)]).
ev_addfirst(Act, _) :- assertz(ev_log(addfirst(Act))), prolog_listen(ev_p/1, ev_c, [name(y)]).
ev_del(Act, _) :- assertz(ev_log(del(Act))), prolog_unlisten(ev_p/1, ev_b).
ev_delself(Act, _) :- assertz(ev_log(delself(Act))), prolog_unlisten(ev_p/1, ev_delself).
ev_run(Ls, R) :-
    retractall(ev_log(_)), retractall(ev_p(_)),
    forall(member(L, Ls), prolog_listen(ev_p/1, L, [as(last)])),
    retractall(ev_log(_)),
    assertz(ev_p(1)),
    forall(member(L, [ev_a, ev_b, ev_c, ev_add, ev_addfirst, ev_del, ev_delself]),
           prolog_unlisten(ev_p/1, L)),
    findall(E, ev_log(E), R).
t0(R) :- ev_run([ev_add], R).
t1(R) :- ev_run([ev_del, ev_b, ev_c], R).
t2(R) :- ev_run([ev_delself, ev_b], R).
t3(R) :- ev_run([ev_a, ev_addfirst, ev_b], R).

% pl-wrap.c '$wrapped_implementation': a predicate of arity 0 is the closure itself, no compound, for the head name() too.
w_q.
t4(R) :- wrap_predicate(w_q, w0, W, W),
    '$wrapped_implementation'(w_q(), w0, I), ( compound(I) -> R = compound ; R = plain ),
    unwrap_predicate(w_q/0, w0).
