% idg_dependency_error: a shared incremental table depends on a private incremental one
:- table a/0 as (shared, incremental).
:- table b/0 as incremental.
a :- b.
b.

t1 :- catch(( a -> R = true ; R = false ), E, true),
      ( var(E) -> format("t1 result ~q~n", [R]) ; print_message(silent, E), format("t1 error ~q~n", [E]) ).
% the reverse: a private table depends on a shared one (no error expected)
:- table c/0 as incremental.
:- table d/0 as (shared, incremental).
c :- d.
d.
t2 :- catch(( c -> R = true ; R = false ), E, true),
      ( var(E) -> format("t2 result ~q~n", [R]) ; format("t2 error ~q~n", [E]) ).
:- initialization((t1, t2, halt)).
