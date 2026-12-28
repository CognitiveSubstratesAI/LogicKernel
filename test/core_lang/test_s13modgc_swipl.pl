% S13MODGC: statistics(modules, N) and the collection of modules (pl-prims.c, pl-modul.c, 11.1.0). Each row t_Id(R) answers an atom; the rows
% run in order in one process.
:- use_module(library(yall)).

% The number of modules after two clause GC passes, before and after a run of meta-calls. No gc thread: a pass of its own would
% make garbage_collect_clauses/0 return at once. `other` moves the engine's hazard off the last module of the run.
u(M) :- catch(call(M:foo), error(existence_error(_, _), _), true).
other :- atom_concat(mgn_other, '_', M), u(M).
collect(N) :- garbage_collect_clauses, garbage_collect_clauses, statistics(modules, N).
grow(Name, N, G, R) :-
    collect(M0),
    forall(between(1, N, I), ( atomic_list_concat([mgn_, Name, '_', I], M), call(G, M) )),
    other, collect(M1), D is M1-M0, atom_number(R, D).

t_setup(done) :-
    set_prolog_gc_thread(false), set_prolog_flag(gc_code, module), other,
    L = ([X]>>true), call(L, X).
t_call_1(R) :- grow(a, 1, u, R).
t_call_20(R) :- grow(b, 20, u, R).
t_lambda_20(R) :- grow(c, 20, [M]>>u(M), R).
% past 1000 new modules a pass runs by the signal
t_call_2000(R) :- grow(d, 2000, u, R).
% modules with a clause stay, also where the place of a collected one is taken
t_assert_1(R) :- grow(e, 1, [M]>>assertz(M:p(1)), R).
t_assert_3(R) :- grow(f, 3, [M]>>assertz(M:p(1)), R).
t_abolish_3(R) :- grow(g, 3, [M]>>( assertz(M:p(1)), abolish_module(M) ), R).
t_again_20(R) :- grow(h, 20, u, R).
% the four that stay and mgn_other_
t_listed(R) :-
    findall(M, ( current_module(M), sub_atom(M, 0, _, _, mgn_) ), Ms),
    length(Ms, N), atom_number(R, N).

go :-
    forall(member(P, [t_setup, t_call_1, t_call_20, t_lambda_20, t_call_2000, t_assert_1, t_assert_3, t_abolish_3, t_again_20, t_listed]),
           ( call(P, R), format("~w ~w~n", [P, R]) )).
