% ORIGINAL (S13CSTACK): what swipl 11.1.0 (af9e2e7e) answers; every predicate name/1 is a row of test_s13cstack_deep_swipl.out.
% Every walk over a term that upstream makes with a loop or a stack of its own, on terms nested 200000 levels: a walk that called itself
% for each level would need more than the 8 MiB of C stack.
:- dynamic(ff/1).
:- dynamic(fl/1).
:- dynamic(fb/0).
:- dynamic(sk/1).
:- dynamic(sk2/1).

depth(200000).

nest(first, X, f(X, x)).                        % nested in the first argument
nest(last, X, f(x, X)).                         % nested in the last argument
nest(sum, X, X+1).
nest(dict, X, D) :- dict_create(D, _, [a-X]).
nest(conj, X, (X, true)).
nest(list, X, [X]).

mk(How, X, T) :- depth(N), mk(N, How, X, T).
mk(0, _, T, T) :- !.
mk(N, How, X, T) :- nest(How, X, Y), N1 is N-1, mk(N1, How, Y, T).

row(Goal, Result, Answer) :-
    catch(( call(Goal) -> A = Result ; A = failed ), error(F, _), A = F),
    term_to_atom(A, Answer).

written(How, X, Goal, S, T, N) :-
    mk(How, X, T), open_null_stream(S), call(Goal), character_count(S, N), close(S).

dp_write(A) :- row(written(first, a, write(S, T), S, T, N), N, A).
dp_writeq_last(A) :- row(written(last, a, writeq(S, T), S, T, N), N, A).
dp_writeq_sum(A) :- row(written(sum, 1, writeq(S, T), S, T, N), N, A).
dp_writeq_list(A) :- row(written(list, 1, writeq(S, T), S, T, N), N, A).
dp_canonical(A) :- row(written(first, a, write_canonical(S, T), S, T, N), N, A).
dp_read(A) :- row(( mk(first, a, T), term_to_atom(T, X), term_to_atom(U, X), U == T ), same, A).
dp_arith(A) :- row(( mk(sum, 1, T), X is T ), X, A).
dp_copy(A) :- row(( mk(first, _, T), copy_term(T, U), U =@= T, U \== T ), variant, A).
dp_copy_last(A) :- row(( mk(last, _, T), copy_term(T, U), U =@= T, U \== T ), variant, A).
dp_duplicate(A) :- row(( mk(first, _, T), duplicate_term(T, U), U =@= T ), variant, A).
dp_compare(A) :- row(( mk(first, a, T), mk(first, a, U), T == U, compare(O, T, U) ), O, A).
dp_unify(A) :- row(( mk(first, X, T), mk(first, a, U), T = U ), X, A).
dp_ground(A) :- row(( mk(first, a, T), ground(T), mk(first, _, U), \+ ground(U) ), ok, A).
dp_variables(A) :- row(( mk(first, _, T), term_variables(T, L), length(L, N) ), N, A).
dp_attvars(A) :- row(( mk(first, _, T), term_attvars(T, L) ), L, A).
dp_assert(A) :- row(( mk(first, _, T), assertz(ff(T)), ff(X), X =@= T ), variant, A).
dp_assert_last(A) :- row(( mk(last, _, T), assertz(fl(T)), clause(fl(X), true), X =@= T ), variant, A).
dp_body(A) :- row(( mk(conj, true, T), assertz((fb :- T)), fb, clause(fb, B), B = (_, _) ), ok, A).
dp_call(A) :- row(( mk(conj, true, T), call(T) ), ok, A).
dp_skipped(A) :- row(( mk(last, X, T), assertz((sk(Y) :- _ = T, Y = X)), sk(1) ), ok, A).
dp_record(A) :- row(( mk(first, _, T), recordz(dp, T), recorded(dp, U), U =@= T ), variant, A).
dp_findall(A) :- row(( mk(first, _, T), findall(T, true, [U]), U =@= T ), variant, A).
dp_hash(A) :- row(( mk(first, a, T), term_hash(T, H), integer(H), variant_sha1(T, S), atom_length(S, N) ), N, A).
dp_subsumes(A) :- row(( mk(first, _, T), mk(first, a, U), subsumes_term(T, U), \+ subsumes_term(U, T) ), ok, A).
dp_unifiable(A) :- row(( mk(first, X, T), mk(first, a, U), unifiable(T, U, L), L = [V=W], V == X ), W, A).
dp_numbervars(A) :- row(( mk(first, _, T), numbervars(T, 0, E) ), E, A).
dp_acyclic(A) :- row(( mk(first, _, T), acyclic_term(T), \+ cyclic_term(T), term_size(T, N) ), N, A).
dp_global(A) :- row(( mk(first, _, T), nb_setval(dp, T), nb_getval(dp, U), U =@= T ), variant, A).
dp_throw(A) :- row(( mk(first, a, T), catch(throw(T), B, true), B == T ), same, A).
dp_fast(A) :- row(( mk(first, _, T), fast_term_serialized(T, S), fast_term_serialized(U, S), U =@= T ), variant, A).
dp_factorize(A) :- row(( mk(first, _, T), '$factorize_term'(T, _, L) ), L, A).
dp_trie(A) :- row(( mk(first, _, T), trie_new(X), trie_insert(X, T, v), trie_gen(X, K, V), K =@= T ), V, A).
dp_sort(A) :- row(( mk(first, a, T), mk(first, a, U), sort([T, U, T], L), length(L, N) ), N, A).
dp_gc(A) :- row(( mk(first, a, T), garbage_collect, mk(first, a, U), T == U ), same, A).
dp_dict(A) :- row(( mk(dict, 1, T), copy_term(T, U), U =@= T ), variant, A).
dp_skipped_code(A) :-
    row(( assertz((sk2(Y) :- _ = f(_, g(X)), Y = X), R), code(R, 0, L) ), L, A).

code(Ref, PC, [I|T]) :- '$fetch_vm'(Ref, PC, Next, I), !, code(Ref, Next, T).
code(_, _, []).
