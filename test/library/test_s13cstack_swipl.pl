% ORIGINAL (S13CSTACK): what swipl 11.1.0 (af9e2e7e) answers; every predicate name/1 is a row of test_s13cstack_swipl.out.
% resource_error(c_stack): a recursion through callProlog (sig_atomic/1) that needs more C stack than there is, in the first thread, a
% second time, and in a thread; the option c_stack(Bytes) of thread_create/3.
% The depths leave room for frames of another size than swipl's: it goes on to about 2000 levels in 8 MiB.

p(0) :- !.
p(N) :- N1 is N-1, sig_atomic(p(N1)).

deep(N, R) :- catch(( p(N), R = ok ), error(E, _), R = E).

row(Goal, Result, Answer) :-
    catch(( call(Goal) -> A = Result ; A = failed ), error(F, _), A = F),
    term_to_atom(A, Answer).

in_thread(Goal, Result, Options, R) :-
    thread_create(( call(Goal), thread_exit(Result) ), T, Options),
    thread_join(T, S),
    ( S = exited(R0) -> R = R0 ; R = S ).

cs_short(A) :- row(deep(200, R), R, A).
cs_deep(A) :- row(deep(1000000, R), R, A).
cs_again(A) :- row(( deep(1000000, R1), deep(1000000, R2), deep(200, R3) ), [R1, R2, R3], A).
cs_thread(A) :- row(in_thread(deep(1000000, R), R, [], X), X, A).
cs_thread_short(A) :- row(in_thread(deep(200, R), R, [], X), X, A).
cs_small(A) :- row(in_thread(deep(1000, R), R, [c_stack(100000)], X), X, A).
cs_large(A) :- row(in_thread(deep(10000, R), R, [c_stack(500000000)], X), X, A).
% (no room for the query's frame on the local stack: PL_open_query answers 0 in callProlog)
cs_no_query(A) :- row(in_thread(deep(20000, R), R, [stack_limit(1000000), c_stack(500000000)], X), X, A).
cs_no_query_again(A) :-
    row(in_thread(( deep(20000, R1), deep(100, R2) ), [R1, R2], [stack_limit(1000000), c_stack(500000000)], X), X, A).
cs_size(A) :- row(in_thread(statistics(c_stack, R), R, [c_stack(100000)], X), X, A).
cs_size_min(A) :- row(in_thread(statistics(c_stack, R), R, [c_stack(1)], X), X, A).
cs_size_page(A) :- row(in_thread(statistics(c_stack, R), R, [c_stack(65537)], X), X, A).
cs_no_room(A) :- row(thread_create(true, _, [c_stack(1125899906842624)]), created, A).
cs_no_room_max(A) :- row(thread_create(true, _, [c_stack(9223372036854775808)]), created, A).
cs_no_room_text(A) :-
    catch(thread_create(true, _, [c_stack(1125899906842624)]), error(_, context(_, M)), true),
    term_to_atom(M, A).
