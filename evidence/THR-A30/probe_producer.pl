% THR-A30 probe: the producer side of the wait-area (swipl 10.1.20). Each case in its own process:
%   for c in g01 ... ; do timeout 20 swipl -q -g "main($c)" -t halt probe_producer.pl; done   (a timeout is recorded as `NAME: TIMEOUT`)
:- discontiguous case/2.
:- dynamic thra29_p/1, thra29_q/1, thra29_s/1.
:- use_module(library(thread)).

lm(P, G) :- '$get_predicate_attribute'(P, last_modified_generation, G).
b(G, R) :- ( call(G) -> R = true ; R = false ).

main(Name) :- case(Name, G), !, call(G).
main(Name) :- format("~w: no such case~n", [Name]).

% g: the relations of last_modified_generation (numbers differ, relations do not)
case(g01, ( assertz(thra29_p(1)), lm(thra29_p(_), G1), assertz(thra29_q(1)), lm(thra29_p(_), G2), lm(thra29_q(_), Q2),
            b(G1 == G2, R0), b(G2 < Q2, R1), format("g01: p_unchanged_by_q=~w q_after_p=~w~n", [R0, R1]) )).
case(g02, ( assertz(thra29_p(1)), lm(thra29_p(_), G1), assertz(thra29_q(1)), lm(thra29_q(_), Q1),
            retractall(thra29_p(_)), lm(thra29_p(_), G3), lm(thra29_q(_), Q3),
            b(G1 < G3, R0), b(Q1 == Q3, R1), b(Q1 < G3, R2), format("g02: retract_raises_p=~w q_unchanged=~w p_after_q=~w~n", [R0, R1, R2]) )).
case(g03, ( assertz(thra29_p(1)), lm(thra29_p(_), G1), assertz(thra29_p(2)), lm(thra29_p(_), G2),
            b(G1 < G2, R0), format("g03: second_assert_raises=~w~n", [R0]) )).
case(g04, ( assertz(thra29_p(1)), lm(thra29_p(_), G1), assertz(thra29_q(1)), lm(thra29_q(_), Q1),
            transaction(assertz(thra29_p(2))), lm(thra29_p(_), G3), lm(thra29_q(_), Q3),
            b(G1 < G3, R0), b(Q1 == Q3, R1), format("g04: commit_raises_p=~w q_unchanged=~w~n", [R0, R1]) )).
case(g05, ( assertz(thra29_p(1)), lm(thra29_p(_), G1), assertz(thra29_q(1)),
            transaction(( assertz(thra29_p(2)), lm(thra29_p(_), G2), b(G1 == G2, R0), format("g05: in_transaction_unchanged=~w~n", [R0]) )) )).
case(g06, ( assertz(thra29_p(1)), assertz(thra29_q(1)), lm(thra29_q(_), Q1),
            transaction(( retract(thra29_p(1)) )), lm(thra29_p(_), G3), lm(thra29_q(_), Q3),
            b(Q1 < G3, R0), b(Q1 == Q3, R1), format("g06: commit_retract_p_after_q=~w q_unchanged=~w~n", [R0, R1]) )).

% w: a waiter on predicate channels is woken by the producer at once (retry_every(30)), timing printed as fast/slow
waiter(Opts, Goal, Id) :- thread_create(( thread_wait(Goal, Opts) -> thread_exit(woken) ; thread_exit(failed) ), Id, []).
fast(T0) :- get_time(T1), D is T1 - T0, ( D < 8 -> write(fast) ; write(slow) ).

case(w01, ( assertz(thra29_s(0)), retractall(thra29_s(_)), flag(thra29_f, _, 0),
            waiter([wait_preds([thra29_p/1]), db(false), retry_every(30), timeout(10)], flag(thra29_f, 1, 1), Id),
            thread_self(_), get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), assertz(thra29_p(1)),
            thread_join(Id, S), format("w01: ~w ~w~n", [S, ''] ), fast(T0), nl )).
case(w02, ( assertz(thra29_p(1)), flag(thra29_f, _, 0),
            waiter([wait_preds([thra29_p/1]), db(false), retry_every(30), timeout(10)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), retractall(thra29_p(_)),
            thread_join(Id, S), format("w02: ~w ", [S]), fast(T0), nl )).
case(w03, ( assertz(thra29_p(1)), flag(thra29_f, _, 0),
            waiter([wait_preds([+(thra29_p/1)]), db(false), retry_every(30), timeout(1)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), retractall(thra29_p(_)),
            thread_join(Id, S), get_time(T1), D is T1 - T0, ( D >= 0.9 -> L = deadline ; L = early ),
            format("w03: ~w ~w~n", [S, L]) )).
case(w04, ( flag(thra29_f, _, 0),
            waiter([wait_preds([-(thra29_p/1)]), db(false), retry_every(30), timeout(1)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), assertz(thra29_p(1)),
            thread_join(Id, S), get_time(T1), D is T1 - T0, ( D >= 0.9 -> L = deadline ; L = early ),
            format("w04: ~w ~w~n", [S, L]) )).
case(w05, ( flag(thra29_f, _, 0),
            waiter([wait_preds([thra29_p/1]), db(false), retry_every(30), timeout(1)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), assertz(thra29_q(1)),
            thread_join(Id, S), get_time(T1), D is T1 - T0, ( D >= 0.9 -> L = deadline ; L = early ),
            format("w05: ~w ~w~n", [S, L]) )).
case(w06, ( flag(thra29_f, _, 0),
            waiter([wait_preds([thra29_p/1]), db(false), retry_every(30), timeout(10)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), transaction(assertz(thra29_p(1))),
            thread_join(Id, S), format("w06: ~w ", [S]), fast(T0), nl )).
case(w07, ( flag(thra29_f, _, 0),
            waiter([wait_preds([thra29_p/1]), db(false), retry_every(30), timeout(1)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1),
            transaction(( assertz(thra29_p(1)), sleep(1.5) )),
            thread_join(Id, S), get_time(T1), D is T1 - T0, ( D >= 0.9 -> L = deadline ; L = early ),
            format("w07: ~w ~w~n", [S, L]) )).
case(w08, ( flag(thra29_f, _, 0),
            waiter([wait_preds([thra29_s/1]), db(false), retry_every(30), timeout(1)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), assertz(thra29_s(1)),
            thread_join(Id, S), format("w08: ~w ", [S]), fast(T0), nl )).
case(w09, ( flag(thra29_f, _, 0),
            waiter([db(true), retry_every(30), timeout(10)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), assertz(thra29_q(1)),
            thread_join(Id, S), format("w09: ~w ", [S]), fast(T0), nl )).
case(w10, ( flag(thra29_f, _, 0),
            waiter([db(true), retry_every(30), timeout(10)], flag(thra29_f, 1, 1), Id),
            get_time(T0),
            sleep(0.3), flag(thra29_f, _, 1), retractall(thra29_q(_)), assertz(thra29_q(2)),
            thread_join(Id, S), format("w10: ~w ", [S]), fast(T0), nl )).
