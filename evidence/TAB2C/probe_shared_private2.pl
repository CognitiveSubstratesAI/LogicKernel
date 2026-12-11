% the pins of test_tab2c_swipl.jl: shared ti_p/1 over the private ti_r/1
:- table ti_p/1 as (shared, incremental).
:- table ti_r/1 as incremental.
ti_p(X) :- ti_r(X).
ti_r(1).
t :- catch(ti_p(_), error(E, _), true),
     ( nonvar(E) -> T = error(E, _), numbervars(T, 0, _, [singletons(true)]), write_term(T, [quoted(true), numbervars(true)]), nl ; write(none), nl ).
:- initialization((t, halt)).
