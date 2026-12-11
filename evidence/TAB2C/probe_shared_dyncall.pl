% idg_dependency_error_dyncall: a shared incremental table calls a thread_local incremental dynamic predicate
:- table a/0 as (shared, incremental).
:- table a2/0 as (shared, incremental).
:- dynamic([tl/0], [thread_local(true), incremental(true)]).
a :- tl.
a2 :- G = tl, call(G).

run(G) :- assertz(tl),
      catch(( call(G) -> R = true ; R = false ), E, true),
      ( var(E) -> format("~q result ~q~n", [G, R]) ; format("~q error ~q~n", [G, E]) ).
:- initialization((run(a), run(a2), halt)).
