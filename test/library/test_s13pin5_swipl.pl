% ORIGINAL: the rows of test_s13pin5_swipl.jl. row(Name, Line): Line is the text of the answer of the row Name.
:- dynamic d/1.
:- table conn/1, big/1, filt/1.
:- dynamic e/1 as monotonic.
:- table lz/1 as (monotonic,lazy).

lz(X) :- e(X).

conn(1).
conn(X) :-
    assertz(d(x), Ref), conn(Y),
    ( '$local_atom'(Ref) -> X = local(Y) ; X = shared(Y) ), Y == 1.

big(1).
big(X) :-
    T = f("abc", 100000000000000000000, 1.5, V, V, g(V)), put_attr(W, a, V), big(Y), Y == 1,
    T = f(S, N, F, A, B, g(C)), A = 7, get_attr(W, a, Z), X = r(S, N, F, B, C, Z).

filt(1).
filt(X) :- C = c(P, Q, P), filt(Y), Y < 3, C = c(Y, Y, R), Q == R, X is R+1.

t(local, L) :- abolish_all_tables, findall(X, conn(X), L0), sort(L0, L).
t(copy, L) :- abolish_all_tables, findall(X, big(X), L0), sort(L0, L).
t(twice, L) :- abolish_all_tables, findall(X, filt(X), L0), sort(L0, L).
t(node, R) :- trie_new(T), trie_insert(T, a, v, N), ( '$mono_idg_changed'(T, N) -> R = yes ; R = no ).
t(clause, R) :- trie_new(T), assertz(d(y), Ref), ( '$mono_idg_changed'(T, Ref) -> R = yes ; R = no ).
% an answer of a wrong type: the exception is reported and dropped, the call succeeds
t(wrong, L) :- trie_new(T), findall(X, ( member(X, [f(x), 1.5, "abc", foo]), '$mono_idg_changed'(T, X) ), L).
t(unbound, R) :- trie_new(T), ( '$mono_idg_changed'(T, _) -> R = yes ; R = no ).
% The falsecount of a lazy monotonic table: before a change, after one, after a second one. In lazy_wrong the first change is an answer of
% a wrong type.
t(lazy, [L, F0, F1, F2]) :- lazy_start(L, F0), assertz(e(2)), lazy_count(F1), assertz(e(3)), lazy_count(F2).
t(lazy_wrong, [L, F0, F1, F2]) :-
    lazy_start(L, F0),
    lazy_wrong, lazy_count(F1),
    assertz(e(3)), lazy_count(F2).
% not in the .out: the kernel's own row, see the .jl
t(lazy_again, [L1, F1, L2, F2]) :-
    lazy_start(_, _),
    lazy_wrong, findall(X, lz(X), L1), lazy_count(F1),
    lazy_wrong, assertz(e(3)), findall(X, lz(X), L2), lazy_count(F2).

lazy_start(L, F) :- abolish_all_tables, retractall(e(_)), assertz(e(1)), findall(X, lz(X), L), lazy_count(F).
lazy_count(F) :- current_table(user:lz(_), T), !, '$idg_falsecount'(T, F).
lazy_wrong :- once('$tabling':dyn_affected(user:e(_), T)), '$mono_idg_changed'(T, foo(x)).

row(Name, Line) :- catch(t(Name, R), error(E, _), R = E), !, format(atom(Line), '~w ~q', [Name, R]).
