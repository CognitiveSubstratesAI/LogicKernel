% ORIGINAL: the workloads of tools/res_table.jl: time and memory of this kernel beside swipl, one goal per workload.
% Both systems consult this file. tools/res_table.jl calls res_goal/2 here itself; swipl runs res_main/0 (args: Name Size).

:- module(res_table, [res_workload/3, res_goal/2, res_setup/2, res_collect/0, res_main/0]).
:- use_module(library(apply)).
:- use_module(library(lists)).
:- use_module(library(assoc)).
:- use_module(library(rbtrees)).

:- dynamic res_f/2, res_c/1, res_t/1.
:- table res_p/2.

% res_workload(Name, SmallSize, BigSize)
res_workload(findall,       100000, 1000000).
res_workload(assert_retract, 10000, 100000).
res_workload(dyn_update,     10000, 100000).
res_workload(atoms,         100000, 1000000).
res_workload(strings_bigint, 10000, 100000).
res_workload(recorded,       10000, 100000).
res_workload(gvar,           10000, 100000).
res_workload(tabling,        10000, 100000).
res_workload(threads,          200, 1000).
res_workload(engines,          100, 1000).
res_workload(queues,         10000, 100000).
res_workload(modules,         1000, 10000).
res_workload(streams,         1000, 10000).
res_workload(exceptions,     10000, 100000).
res_workload(findall_nested, 10000, 100000).
res_workload(sort,          100000, 1000000).
res_workload(copy_term,      10000, 100000).
res_workload(copy_attvar,    10000, 100000).
res_workload(assoc,          10000, 100000).
res_workload(rbtrees,        10000, 100000).
res_workload(read_term,      10000, 100000).
res_workload(consult,        10000, 100000).
res_workload(output_codes, 1000000, 10000000).
res_workload(format_codes, 1000000, 10000000).

res_setup(Name, N) :-
	(   memberchk(Name, [read_term, consult])
	->  res_file(N, File),
	    setup_call_cleanup(open(File, write, S), res_clauses(S, N), close(S))
	;   true
	).

res_file(N, File) :-
	format(atom(File), '/tmp/lk_res_table_~w.pl', [N]).

res_clauses(S, N) :-
	forall(between(1, N, I),
	       format(S, "res_cl(~d, a~d, \"s\", [~d,x|_]).~n", [I, I, I])).

res_goal(findall, N) :-
	findall(X, between(1, N, X), L), length(L, N).
res_goal(assert_retract, N) :-
	forall(between(1, N, I), assertz(res_f(I, I))),
	retractall(res_f(_, _)).
res_goal(dyn_update, N) :-
	retractall(res_c(_)), assertz(res_c(0)),
	forall(between(1, N, _),
	       ( retract(res_c(V)), V1 is V+1, assertz(res_c(V1)) )),
	res_c(N), retractall(res_c(_)).
res_goal(atoms, N) :-
	(   between(1, N, I), atom_concat(res_a_, I, _), fail ; true ).
res_goal(strings_bigint, N) :-
	(   between(1, N, I),
	    X is (1<<1000) + I, number_string(X, S), string_concat(S, S, _),
	    fail
	;   true ).
res_goal(recorded, N) :-
	forall(between(1, N, I), recordz(res_key, r(I, "s", f(I)))),
	forall(recorded(res_key, _, Ref), erase(Ref)).
res_goal(gvar, N) :-
	forall(between(1, N, I),
	       ( nb_setval(res_nb, f(I, "abc", [I,I,I])), nb_getval(res_nb, _),
		 b_setval(res_b, g(I)), b_getval(res_b, _) )),
	nb_delete(res_nb).
res_goal(tabling, N) :-
	findall(X, res_p(N, X), L), length(L, N),
	abolish_all_tables.
res_goal(threads, N) :-
	res_threads(N).
res_goal(engines, N) :-
	forall(between(1, N, I),
	       ( engine_create(X, between(I, inf, X), E),
		 engine_next(E, I), engine_destroy(E) )).
res_goal(queues, N) :-
	message_queue_create(Q),
	forall(between(1, N, I), thread_send_message(Q, m(I, "s"))),
	forall(between(1, N, I), thread_get_message(Q, m(I, _))),
	message_queue_destroy(Q).
res_goal(modules, N) :-
	forall(between(1, N, I),
	       in_temporary_module(M, true,
				   ( assertz(M:p(I)), M:p(I) ))).
res_goal(streams, N) :-
	forall(between(1, N, _),
	       ( open('/dev/null', write, S), write(S, x), close(S) )).
res_goal(exceptions, N) :-
	forall(between(1, N, I),
	       catch(throw(res_e(I)), res_e(_), true)).
res_goal(findall_nested, N) :-
	findall(L, ( between(1, N, _), findall(J, between(1, 10, J), L) ), Ls),
	length(Ls, N).
res_goal(sort, N) :-
	findall(K, ( between(1, N, I), K is (I*7919+13) mod 1000003 ), L),
	msort(L, L1), sort(0, @>=, L1, _), predsort_free(L1).
res_goal(copy_term, N) :-
	findall(f(_, I, "s"), between(1, N, I), L),
	forall(between(1, 5, _), copy_term(L, _)).
res_goal(copy_attvar, N) :-
	length(L, N), maplist([V]>>put_attr(V, res_table, x), L),
	forall(between(1, 3, _), copy_term(L, _)).
res_goal(assoc, N) :-
	findall(K-K, between(1, N, K), Ps),
	list_to_assoc(Ps, A0),
	res_assoc(1, N, A0, _).
res_goal(rbtrees, N) :-
	rb_new(T0), res_rb(1, N, T0, _).
res_goal(read_term, N) :-
	res_file(N, File),
	setup_call_cleanup(open(File, read, S), res_read(S, 0, N), close(S)).
res_goal(consult, N) :-
	res_file(N, File),
	atom_concat(res_tmp_, N, M),
	forall(between(1, 3, _), consult(M:File)).
res_goal(output_codes, N) :-
	M is N // 10,
	with_output_to(codes(C),
		       forall(between(1, M, _), write('xxxxxxxxx\n'))),
	length(C, N).
res_goal(format_codes, N) :-
	format(codes(C), "~*c", [N, 0'x]),
	length(C, N).

predsort_free(_).

res_p(N, X) :- between(1, N, X).

res_threads(N) :-
	N > 0, !,
	K is min(50, N),
	findall(Id, ( between(1, K, I),
		      thread_create(( length(L, 100), maplist(=(I), L) ), Id, []) ),
		Ids),
	maplist([Id]>>thread_join(Id, true), Ids),
	N1 is N-K,
	res_threads(N1).
res_threads(_).

res_assoc(I, N, A, A) :- I > N, !.
res_assoc(I, N, A0, A) :-
	put_assoc(I, A0, v, A1), I1 is I+1, res_assoc(I1, N, A1, A).

res_rb(I, N, T, T) :- I > N, !.
res_rb(I, N, T0, T) :-
	rb_insert(T0, I, v, T1), I1 is I+1, res_rb(I1, N, T1, T).

res_read(S, C, N) :-
	read_term(S, T, []),
	(   T == end_of_file -> C = N ; C1 is C+1, res_read(S, C1, N) ).

res_collect :-
	garbage_collect, garbage_collect_atoms, garbage_collect_clauses.

% ---- the driver for swipl: one process per workload and size ----

res_status(Key, KB) :-
	setup_call_cleanup(open('/proc/self/status', read, S),
			   res_status_(S, Key, KB), close(S)).

res_status_(S, Key, KB) :-
	read_line_to_string(S, Line),
	Line \== end_of_file,
	(   split_string(Line, ":", " \t", [Key, V])
	->  split_string(V, " ", "", [D|_]), number_string(KB, D)
	;   res_status_(S, Key, KB) ).

res_main :-
	current_prolog_flag(argv, [NameA, NA|_]),
	atom_number(NA, N), Name = NameA,
	Small is max(10, N // 100),
	res_setup(Name, Small), res_goal(Name, Small), res_setup(Name, N),
	res_collect,
	forall(between(1, 3, R),
	       ( statistics(walltime, [T0|_]),
		 res_goal(Name, N),
		 statistics(walltime, [T1|_]),
		 res_status("VmRSS", Rss0),
		 res_collect,
		 res_status("VmRSS", Rss), res_status("VmHWM", Hwm),
		 T is T1-T0,
		 format("swipl\t~w\t~d\t~d\t~d\t~d\t~d\t~d~n",
			[Name, N, R, T, Rss0, Rss, Hwm]) )).
