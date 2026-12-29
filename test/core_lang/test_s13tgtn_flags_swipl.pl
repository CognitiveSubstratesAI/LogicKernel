% S13TGTN: the Prolog flags, the signal and the statistics key that 10.1.21 and 11.1.0 add (pl-prologflag.c initPrologFlags,
% pl-setup.c signames, pl-prims.c). Each row t_Id(R) answers an atom.

atom_of(T, A) :- format(atom(A), '~q', [T]).

row(G, T, R) :- catch(( G -> X = T ; X = no ), error(E, _), X = E), atom_of(X, R).

% the default of gc_generational: asked before any row sets the flag
t_f00(R) :- row(current_prolog_flag(gc_generational, V), V, R).
% access and type of the two flags
t_f01(R) :- row('$current_prolog_flag'(gc_generational, _, _, A, T), A-T, R).
t_f02(R) :- row('$current_prolog_flag'(gc_code, V, _, A, T), V-A-T, R).
% setting gc_generational: a boolean in each spelling
t_g01(R) :- row(( set_prolog_flag(gc_generational, false), current_prolog_flag(gc_generational, V) ), V, R).
t_g02(R) :- row(( set_prolog_flag(gc_generational, on), current_prolog_flag(gc_generational, V) ), V, R).
t_g03(R) :- row(set_prolog_flag(gc_generational, foo), set, R).
t_g04(R) :- row(set_prolog_flag(gc_generational, 1), set, R).
% gc_code: its values, and what is none
t_c01(R) :-
    row(findall(V-W, ( member(V, [false, clause, true, procedure, module, functor]), catch(( set_prolog_flag(gc_code, V), current_prolog_flag(gc_code, W) ), error(W, _), true) ), L), L, R).
t_c02(R) :- row(set_prolog_flag(gc_code, foo), set, R).
t_c03(R) :- row(set_prolog_flag(gc_code, 1), set, R).
t_c04(R) :- row(( set_prolog_flag(gc_code, clause), current_prolog_flag(gc_code, V) ), V, R).
% statistics/2: a collection on request is a major one, which does not count
t_s01(R) :-
    row(( set_prolog_flag(gc_generational, true), statistics(minor_collections, A), garbage_collect, statistics(minor_collections, B) ), A-B, R0),
    ( term_to_atom(N-N, R0), integer(N) -> R = same ; R = R0 ).
% with the flag set, collections of a program that keeps its data are minor ones
t_s02(R) :-
    row(( set_prolog_flag(gc_generational, true), statistics(minor_collections, A), keep(300000, L), statistics(minor_collections, B),
          sum(L, 0, S), ( B > A -> C = more ; C = same ) ), S-C, R).
% the signals up to 32, the first virtual one included
t_n01(R) :- row(findall(N-I, ( current_signal(N, I, _), I >= 32 ), L), L, R).
t_n02(R) :- row(( between(33, 45, I), '$on_signal'(I, N, user:H, user:H), N == 'prolog:trace_gc' ), I, R).

keep(0, []) :- !.
keep(N, [f(N)|T]) :- N1 is N-1, keep(N1, T).

sum([], S, S).
sum([f(N)|T], S0, S) :- S1 is S0+N, sum(T, S1, S).

go :-
    forall(( member(P, [f00, f01, f02, g01, g02, g03, g04, c01, c02, c03, c04, s01, s02, n01, n02]), atom_concat(t_, P, N), G =.. [N, R] ),
           ( call(G) -> format("~w ~w~n", [N, R]) ; format("~w failed~n", [N]) )).
