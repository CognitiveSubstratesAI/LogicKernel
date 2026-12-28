% S13THIN: coverage data is shared by the threads a collecting thread makes (pl-thread.c copy_local_data, pl-coverage.c share_coverage_data).
% Then: a warning switches the tracer on under the flag debug_on_error (pl-init.c vwarning).
% Every row is a predicate of one argument; go/0 prints the lines of test_s13thin_swipl.out.
:- dynamic user:exception/3, user:message_hook/3.
:- multifile user:exception/3, user:message_hook/3.
user:exception(undefined_predicate, s13_nowhere/0, retry).      % it defines nothing: warning("... failed to define ...")
user:message_hook(message_lines(_), error, _).

p(X) :- q(X).
q(1).

run(G, S) :- thread_create(G, Id, []), thread_join(Id, S).

count(H, E-X) :- nth_clause(H, 1, R), ( '$cov_data'(clause(R), E0, X0) -> E = E0, X = X0 ; E = none, X = none ).

% the rows run in this order: each sees the collection of the ones before it
active(A) :- '$cov_start'(_), run('$cov_active'(1), S), ( S == true -> A = one ; A = none ).
two_threads(A) :- run(p(_), true), p(_), '$cov_stop'(1), count(p(_), P), count(q(_), Q), term_to_atom(P/Q, A).
stopped(A) :- run(p(_), true), count(p(_), P), term_to_atom(P, A).
child_reads(A) :- run(( count(p(_), P), P == 2-1 ), S), ( S == true -> A = same ; A = other ).
child_resets(A) :- run(( '$cov_reset', count(q(_), Q), Q == none-none ), S), count(q(_), Q1), term_to_atom(S/Q1, A).
not_active(A) :- run('$cov_active'(_), S), ( S == false -> A = no ; A = yes ).
reset(A) :- '$cov_reset', count(q(_), Q), term_to_atom(Q, A).
% a thread that ends gives up its own use of the data only: what was collected before it stays
kept(A) :- '$cov_start'(_), p(_), run(true, true), '$cov_stop'(1), count(p(_), P), '$cov_reset', term_to_atom(P, A).

warned(F, A) :-
    set_prolog_flag(debug_on_error, F), '$visible'(OV, 0), '$leash'(OL, 0),
    catch(s13_nowhere, error(E, _), true),
    ( tracing -> T = tracing ; T = not_tracing ),
    notrace, set_prolog_flag(debug, false), '$visible'(_, OV), '$leash'(_, OL),
    set_prolog_flag(debug_on_error, false), term_to_atom(T-E, A).
warned_on(A) :- warned(true, A).
warned_off(A) :- warned(false, A).

go :- forall(member(N, [active, two_threads, stopped, child_reads, child_resets, not_active, reset, kept, warned_on, warned_off]),
             ( G =.. [N, A], ( catch(G, _, A = exception) -> true ; A = failed ), format("~w ~w~n", [N, A]) )).
