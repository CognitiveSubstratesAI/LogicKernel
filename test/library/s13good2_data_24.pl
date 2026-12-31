% S13GOOD5 rows 24: the rest of library(backcomp).
:- s13g2_use(backcomp).
:- s13g2_use(lists).
:- s13g2_use(readutil).
:- discontiguous row/1, row/2.

wr(F, S) :- setup_call_cleanup(open(F, write, O, [encoding(utf8)]), format(O, "~s", [S]), close(O)).
rd(F, G) :- setup_call_cleanup(open(F, read, In, [encoding(utf8)]), call(G, In), close(In)).

row(('$arch'(A, B), atom(A), atom(B), R = ok), R).
row(('$version'(V), integer(V), R = ok), R).
row(('$home'(H), atom(H), R = ok), R).
row(('$argv'(A), is_list(A), R = ok), R).
row(('$set_prompt'('x> '), '$set_prompt'('| '), R = ok), R).
row((call('$sig_atomic'(writeln(a))), R = ok), R).
row(('$module'(O, s13bm), '$module'(N, O), R = O-N), R).
row(('$declare_module'(s13dm, user, user), current_module(s13dm), R = ok), R).
row((current_module(lists, F), atom(F), R = ok), R).
row((current_module(user, F), R = F), R).
row(concat(abc, def, X), X).
row(concat(1, "x", X), X).
row(concat(X, Y, ab), X-Y).
row(('C'([a,b], X, T)), X-T).
row(call_cleanup(member(X, [1,2]), C, writeln(C)), X-C).
row(call_cleanup(fail, C, writeln(C)), C).
row((setup_and_call_cleanup(writeln(s), member(X, [1]), writeln(c))), X).
row((setup_and_call_cleanup(writeln(s), throw(e), C, writeln(C))), C).
row(convert_time(0, S), S).
row(convert_time(86461.5, Y, Mo, D, H, Mi, S, Ms), [Y,Mo,D,H,Mi,S,Ms]).
row((displayq(f('A b', "c", 1+2, [x], {y})), nl)).
row((export_list(lists, L), length(L, N), N > 10, R = ok), R).
row((feature(bounded, V)), V).
row((set_feature(double_quotes, codes), feature(double_quotes, V), set_feature(double_quotes, string)), V).
row(free_variables(f(X, Y^g(Y, Z), Z), V), V).
row(free_variables(X^f(X, W), V), W-V).
row(hash_term(f(a, "b", 1.5), H), H).
row(hash_term(f(a, X), H), H).
row((assertz(s13h(a)), hash(s13h/1)), ok).
row((assertz(s13i(a, b)), index(s13i(1, 1))), ok).
row((assertz(s13l(a)), lock_predicate(s13l, 1), unlock_predicate(s13l, 1), R = ok), R).
row((merge([1,3,3,5], [2,3,6], L)), L).
row(merge_set([1,3,5], [2,3,6], L), L).
row(merge_set([], [b], L), L).
row(proper_list([a,b]), ok).
row(proper_list([a|_]), ok).
row(sumlist([1,2.5,3], S), S).
row((open_string("foo(A, B, A). bar.", In), read_clause(In, C), close(In)), C).
row((wr(f, "p(X, Y) :- q(Y, X).\n"), rd(f, [I]>>read_variables(I, T, V))), T-V).
row((wr(g, "x(Y)."), rd(g, [I]>>read_clause(I, C))), C).
row((wr(h, "abc\n"), rd(h, [I]>>(set_stream(I, buffer(full)), peek_char(I, _), read_pending_input(I, C, T)))), C-T).
row((sformat(S, "~w-~a", [1, b])), S).
row(sformat(S, "plain"), S).
row(string_length(S, 3), ok).
row(substring("hello world", 7, 5, Sub), Sub).
row(substring(abc, 1, 2, Sub), Sub).
row(sublist([X]>>(X > 1), [1,2,3], L), L).
row(write_ln(f(abc, 'Y')), ok).
row((current_thread(main, S)), S).
row((thread_create(thread_at_exit(writeln(bye)), T, []), thread_join(T, St)), St).
row((mutex_create(M, [alias(s13mx)]), mutex_lock(M), current_mutex(s13mx, O, C), mutex_unlock(M)), O-C).
row((message_queue_create(Q), thread_send_message(Q, a), thread_send_message(Q, b), message_queue_size(Q, N), message_queue_destroy(Q)), N).
row((trie_new(T), trie_insert_new(T, a-1, H), atom(H) -> R = atom ; trie_new(T2), trie_insert_new(T2, k, H2), R = ok), R).
row((eval_license), ok).
row((at_initialization(writeln(init))), ok).
