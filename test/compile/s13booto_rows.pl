% The rows of test_s13booto_swipl.jl: what a program sees of boot predicates compiled with -O (swipl's build,
% src/CMakeLists.txt:359) and of the flag `optimise` after the boot.
s13booto_line(N, Line) :-
    s13booto_goal(N, G, Shown),
    (   catch(G, E, true)
    ->  ( var(E) -> R = true(Shown) ; R = raised(E) )
    ;   R = false
    ),
    numbervars(R, 0, _),
    format(string(Line), "~d ~q", [N, R]).

s13booto_goal(1, system:gc_file_search_cache(a), []).
s13booto_goal(2, system:'$pi_head'(foo//a, _), []).
s13booto_goal(3, system:'$canonical_pi'(foo//a, _), []).
s13booto_goal(4, '$autoload':canonical_pi(foo//a, _), []).
s13booto_goal(5, '$messages':human_stack_size(a, _), []).
s13booto_goal(6, '$dwim':sim_arity(a/b, _), []).
s13booto_goal(7, '$tabling':sum(a, b, _), []).
s13booto_goal(8, current_prolog_flag(optimise, V), V).
s13booto_goal(9, s13booto_vm(system:gc_file_search_cache(_), Is), Is).
s13booto_goal(10, ( assertz((s13booto_later(X) :- X > 1)), s13booto_vm(user:s13booto_later(_), Is) ), Is).
s13booto_goal(11, s13booto_vm(user:s13booto_file(_), Is), Is).

s13booto_file(X) :- X > 1.

% Whether the first clause's code evaluates arithmetic in the virtual machine (`A_ENTER`).
s13booto_vm(M:Head, Arith) :-
    nth_clause(M:Head, 1, Ref),
    (   s13booto_instr(Ref, 0, a_enter) -> Arith = a_enter ; Arith = none ).

s13booto_instr(Ref, PC, Name) :-
    '$fetch_vm'(Ref, PC, Next, I),
    (   functor(I, Name, _) -> true ; s13booto_instr(Ref, Next, Name) ).
