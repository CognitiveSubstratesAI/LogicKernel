% ORIGINAL (S13THIN17): what swipl 11.1.0 (af9e2e7e) answers; every predicate name/1 is a row of test_s13thin17_swipl.out.
% Differences a DIVERGES note stated and nothing forced: the compound nb_setval/2 keeps shared, and sizes from 2^63 to 2^64-1.

row(Goal, Result, Answer) :-
    catch(( call(Goal) -> A = Result ; A = failed ), error(F, _), A = F),
    term_to_atom(A, Answer).

shared(A, B, R) :- ( same_term(A, B) -> R = shared ; R = copied ).

big(9223372036854775808).
max(18446744073709551615).

% nb_setval/2 keeps the old value shared when the variable holds the compound itself (nb_linkval/2)
gv_link_list(A) :- X = [a,_], nb_linkval(s17a, X), nb_setval(s17a, [b|X]), nb_getval(s17a, [_|T]), row(shared(X, T, R), R, A).
gv_link_args(A) :-
    X = f(_), nb_linkval(s17b, X), nb_setval(s17b, g(X,h(X))), nb_getval(s17b, g(P,h(Q))),
    row(( shared(X, P, R1), shared(P, Q, R2) ), R1-R2, A).
gv_link_self(A) :- X = f(_), nb_linkval(s17c, X), nb_setval(s17c, X), nb_getval(s17c, P), row(shared(X, P, R), R, A).
gv_copied(A)    :- nb_setval(s17d, [a,_]), nb_getval(s17d, L), nb_setval(s17d, [b|L]), nb_getval(s17d, [_|T]), row(shared(L, T, R), R, A).
gv_b(A)         :- X = f(_), b_setval(s17e, X), nb_setval(s17e, g(X)), nb_getval(s17e, g(P)), row(shared(X, P, R), R, A).
gv_fresh(A)     :- nb_linkval(s17f, f(a)), X = g(Y), nb_setval(s17f, X), Y = 1, nb_getval(s17f, g(V)),
    ( var(V) -> A = copied ; A = shared ).

% a size_t: every value up to 2^64-1 is one
sz_setarg(A)    :- big(N), row(setarg(N, f(a), b), true, A).
sz_nb_setarg(A) :- max(N), row(nb_setarg(N, f(a), b), true, A).
sz_code(A)      :- big(N), row(string_code(N, "abc", C), C, A).
sz_code_max(A)  :- max(N), row(string_code(N, "abc", C), C, A).
sz_read(A)      :- big(N), open_string("abcd", S), row(read_string(S, N, R), R, A).
sz_peek(A)      :- max(N), open_string("abcd", S), row(peek_string(S, N, R), R, A).
sz_frame(A)     :- big(N), prolog_current_frame(F), row(prolog_frame_attribute(F, argument(N), _), true, A).
sz_queue(A)     :-
    big(N), row(( message_queue_create(Q, [max_size(N)]), thread_send_message(Q, x), message_queue_property(Q, max_size(M)) ), M, A).
sz_queue_max(A) :-
    max(N), row(( message_queue_create(Q, [max_size(N)]), thread_send_message(Q, x), message_queue_property(Q, max_size(M)) ), M, A).
sz_queue_set(A) :-
    max(N),
    row(( message_queue_create(Q, [max_size(1)]), message_queue_set(Q, max_size(N)), thread_send_message(Q, x), thread_send_message(Q, x),
          message_queue_property(Q, max_size(M)) ), M, A).
sz_thread(A)    :- big(N), row(( thread_create(true, T, [stack_limit(N)]), thread_join(T, S) ), S, A).
sz_thread_grows(A) :- big(N), row(( thread_create(numlist(1,100000,_), T, [stack_limit(N)]), thread_join(T, S) ), S, A).
sz_thread_q(A)  :- max(N), row(( thread_create(true, T, [queue_max_size(N)]), thread_join(T, S) ), S, A).
sz_module(A)    :- big(N), row(( set_module(s17m:program_space(N)), assertz(s17m:a(1)), module_property(s17m, program_space(M)) ), M, A).
sz_module_x(A)  :- max(N), row(( set_module(s17n:program_space(N)), assertz(s17n:a(1)), module_property(s17n, program_space(M)) ), M, A).
sz_minfree(A)   :-
    big(N), row(( '$set_prolog_stack'(global, min_free, O, N), '$set_prolog_stack'(global, min_free, M, O) ), M, A).
sz_spare(A)     :-
    big(N), row(( '$set_prolog_stack'(global, spare, O, N), '$set_prolog_stack'(global, spare, M, O) ), M, A).
sz_flag(A)      :-
    big(N), row(( set_prolog_flag(max_answers_for_subgoal, N), current_prolog_flag(max_answers_for_subgoal, M) ), M, A0),
    set_prolog_flag(max_answers_for_subgoal, infinite), A = A0.
sz_flag_max(A)  :-
    max(N), row(( set_prolog_flag(max_answers_for_subgoal, N), current_prolog_flag(max_answers_for_subgoal, M) ), M, A).
sz_table(A)     :-
    big(N), assertz(s17p(1)),
    row(( '$set_predicate_attribute'(user:s17p(_), max_answers, N), '$get_predicate_attribute'(user:s17p(_), max_answers, M) ), M, A).
sz_past(A)      :- max(N), M is N+1, row(string_code(M, "abc", C), C, A).
