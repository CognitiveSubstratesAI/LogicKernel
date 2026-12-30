% S13KEYS: where the counters of statistics/2 go up and down (pl-prims.c, pl-comp.c, pl-proc.c, pl-qlf.c, pl-trie.c, pl-thread.c, 11.1.0). Each
% row t_Id(R) answers an atom; the rows run in order in one process. q/2 answers the change of clauses, predicates and erased_clauses.
c(K, V) :- statistics(K, V).
q(G, R) :-
    c(clauses, C0), c(predicates, P0), c(erased_clauses, E0),
    ( catch(G, _, true) -> true ; true ),
    c(clauses, C1), c(predicates, P1), c(erased_clauses, E1),
    A is C1-C0, B is P1-P0, D is E1-E0, format(atom(R), "~d,~d,~d", [A, B, D]).
gc :- garbage_collect_clauses.
sgn(X, S) :- S is sign(X).

% no gc thread: the rows call the collector; what the rows autoload is loaded first.
t_setup(done) :- set_prolog_gc_thread(false), thread_create(true, Id), thread_join(Id), gc, gc, q(true, _).
% the clauses the system started with are not counted (they are not compiled); before any library is loaded
t_boot(R) :-
    findall(N, ( '$c_current_predicate'(_, system:H), '$get_predicate_attribute'(system:H, number_of_clauses, N) ), L), sum(L, 0, S),
    c(clauses, C), ( C < S -> R = less ; R = not_less ).
sum([], S, S).
sum([H|T], S0, S) :- S1 is S0+H, sum(T, S1, S).
t_nothing(R) :- q(true, R).
t_assert_new(R) :- q(assertz(ska:p(1)), R).
t_assert_more(R) :- q(assertz(ska:p(2)), R).
t_retract(R) :- q(retract(ska:p(1)), R).
t_retract_gc(R) :- q(gc, R).
t_export(R) :- q(ska:export(ska:p/1), R).
t_import(R) :- q(( skb:import(ska:p/1), skc:import(ska:p/1) ), R).
t_unlink(R) :- q(skc:abolish(p/1), R).
t_retractall(R) :- q(retractall(ska:p(_)), R).
t_retractall_gc(R) :- q(gc, R).
t_thread_local(R) :- q(thread_local(user:sk_tl/1), R).
t_localise(R) :- q(assertz(user:sk_tl(1)), R).
t_local_gc(R) :- q(( retractall(user:sk_tl(_)), gc ), R).
t_thread(R) :- q(( thread_create(assertz(user:sk_tl(3)), Id), thread_join(Id), gc, gc ), R).
t_dynamic(R) :- q(dynamic(user:sk_dyn/3), R).
t_attribute(R) :- q('$set_predicate_attribute'(user:sk_att/3, dynamic, true), R).
t_refused(R) :- q(assertz((sk_refused:-1)), R).
t_call(R) :- q(call((true, true)), R).
t_ref(R) :- q(( assertz(user:sk_ref(1), Ref), erase(Ref) ), R).
t_vm_assert(R) :- q('$vm_assert'(user:sk_dyn/3, [i_exitfact], _), R).
% the code words: up with a clause, down when it is collected; '$vm_assert'/3 counts them once (swipl-devel 49e6c7c03; 11.1.0 answers 2)
t_codes(R) :-
    c(codes, A), assertz(ska:p(3)), c(codes, B), retract(ska:p(3)), c(codes, C), gc, c(codes, D),
    X is B-A, sgn(X, U), V is C-B, W is D-A, format(atom(R), "~d,~d,~d", [U, V, W]).
t_codes_vm(R) :-
    c(codes, A), '$vm_assert'(user:sk_dyn/3, [i_exitfact], _), c(codes, B), X is B-A, format(atom(R), "~d", [X]).

go :-
    forall(( clause(rows(L), true), mem(P, L) ), ( call(P, R), format("~w ~w~n", [P, R]) )).
mem(X, [X|_]).
mem(X, [_|T]) :- mem(X, T).
rows([t_boot, t_setup, t_nothing, t_assert_new, t_assert_more, t_retract, t_retract_gc, t_export, t_import, t_unlink, t_retractall,
      t_retractall_gc, t_thread_local, t_localise, t_local_gc, t_thread, t_dynamic, t_attribute, t_refused, t_call, t_ref, t_vm_assert,
      t_codes, t_codes_vm]).
