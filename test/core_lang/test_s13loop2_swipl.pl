% S13LOOP2: the continuation, supervisor and compiled-trie arms of the run loop that are functions of their own (pl-vmi.c I_RESET,
% I_EXITRESET, I_CALLCONT, shift_common, S_VIRGIN, S_WRAP, S_TABLED, S_TRIE_GEN, trie_gen_single). Loaded by test_s13loop2_swipl.jl
% and by swipl: run(File) writes one line `Id: Answers` per row. A row uses variables of its frame after the call, so a register
% that does not come back from such a function shows in the answer.

:- dynamic(d0/1).

run(File) :-
    open(File, write, S),
    (   row(Id, T, G),
        catch(findall(T, G, L), E, (ball(E, B), L = raised(B))),
        \+ \+ ( numbervars(L, 0, _), format(S, '~w: ~q~n', [Id, L]) ),
        fail
    ;   true
    ),
    close(S).

ball(error(F, _), R) :- !, R = F.
ball(B, B).

% I_RESET, I_EXITRESET
row(rs01, x, reset(_, _, _)).
row(rs02, X-C-B, (X = a, reset(true, B, C))).
row(rs03, X-Y-C, (X = a, reset(alt(Y), _, C))).
row(rs04, x, reset(true, _, bound)).
row(rs05, x, reset(fail, _, _)).
row(rs06, x, reset(throw(oops), _, _)).
% shift_common, I_CALLCONT
row(sh01, B-R, (reset(two(5, R), B, C), call(C))).
row(sh02, A-B-R, (reset(two(5, R), A, C), reset(C, B, D), call(D))).
row(sh03, L, effects(two(1, _), L)).
row(sh04, x, shift(none)).
row(sh05, R, (reset(outer(R), ball(o), C), call(C))).
row(sh06, R1-R2, (reset(copied(R), b(V), C), copy_term(C-V-R, C1-V1-R1), copy_term(C-V-R, C2-V2-R2),
                  V1 = one, V2 = two, call(C1), call(C2))).
row(cc01, X, call_continuation([call(X = 1)])).
row(cc02, X, call_continuation([call(alt(X))])).
% S_VIRGIN
row(vi01, X, first_call(X)).
row(vi02, X, first_call(X)).
row(vi03, x, d0(_)).
row(vi04, x, no_such_predicate_s13loop2(_)).
% S_WRAP
row(wr01, X-L, (wrap_w, w(X, L))).
row(wr02, X-L, (w(X, L), X > 1)).
% S_TABLED, trie_gen_single
row(tb01, L, (findall(Y, path(a, Y), L0), sort(L0, L))).
row(tb02, L, (findall(Y, path(a, Y), L0), sort(L0, L))).
row(tb03, x, path(zz, _)).
row(tb04, x, path(zz, _)).
row(tb05, X-Y, (X = k, one(Y))).
row(tb06, X-Y, (X = k, one(Y))).
row(tb07, x, one(other)).
row(tb08, y, one(f(_))).
% S_TRIE_GEN (its type error is row t18 of test_evid3.pl)
row(tg01, L, (trie_new(T), ins(T, [f(1), f(2), g(x)]), findall(K, trie_gen_compiled(T, K), L0), sort(L0, L))).
row(tg02, V-X, (X = q, trie_new(T), trie_insert(T, k, v), trie_gen_compiled(T, k, V))).
row(tg03, x, (trie_new(T), trie_gen_compiled(T, _))).
row(tg06, x, trie_gen_compiled(fail, _)).
row(tg07, N, (trie_new(T), ins(T, [a]), aggr(T, N0), ins(T, [b]), aggr(T, N1), N = N0+N1)).

alt(1).
alt(2).

two(X, R) :- shift(first(X)), Y is X+1, shift(second(Y)), R = done(X, Y).

outer(R) :- reset(shift(ball(o)), ball(i), _), R = inner_gone.

copied(X) :- shift_for_copy(b(V)), X = got(V).

effects(G, L) :-
    reset(G, B, C),
    (   C == 0
    ->  L = []
    ;   L = [B|T],
        effects(C, T)
    ).

first_call(X) :- X = 1.
first_call(X) :- X = 2.

w(1, inner).
w(2, inner).
w(3, inner).

wrap_w :-
    '$wrap_predicate'(user:w(X, L), s13loop2, _, Wrapped, (Wrapped, X \== 3, L == inner)).

edge(a, b).
edge(b, c).
edge(c, a).

:- table path/2.
path(X, Y) :- path(X, Z), edge(Z, Y).
path(X, Y) :- edge(X, Y).

:- table one/1.
one(f(z)).

ins(_, []).
ins(T, [K|Ks]) :- trie_insert(T, K), ins(T, Ks).

aggr(T, N) :- findall(K, trie_gen_compiled(T, K), L), length(L, N).
