% S13G1F: big integers, floats and strings that old terms, the trail, attributed variables, global variables and findall/3 hold while a
% collection runs at every safe point. Each row t_Id(R) answers an atom.

atom_of(T, A) :- format(atom(A), '~q', [T]).

row(G, T, R) :- catch(( G -> X = T ; X = no ), error(E, _), X = E), atom_of(X, R).

big(I, B) :- B is 2**70 + I.
flt(I, F) :- F is I + 0.5.
str(I, S) :- number_string(I, S0), string_concat("s", S0, S).

% garbage: the three kinds, none kept. setarg/3 is a safe point of the collector: each call may collect, also in a row that has no other one
junk(I) :- big(I, B), flt(I, F), str(I, S), T = t(B, F, S), setarg(1, T, F), T = t(_, _, _).

% an argument of an old term is bound: the list of all values grows at its end
grow(N, N, []) :- !.
grow(I, N, [v(B, F, S)|T]) :- junk(I), big(I, B), flt(I, F), str(I, S), I1 is I+1, grow(I1, N, T).

sum([], B, F, L, r(B, F, L)).
sum([v(B0, F0, S)|T], B1, F1, L1, R) :-
    B2 is B1+B0, F2 is F1+F0, string_length(S, L0), L2 is L1+L0, sum(T, B2, F2, L2, R).

t_bind(R) :- row(( X = old(_), grow(0, 60, L), X = old(L), sum(L, 0, 0.0, 0, S) ), S, R).

% setarg/3 and nb_setarg/2 into an old term, the one undone and the other not
sets(N, N, _) :- !.
sets(I, N, T) :- junk(I), big(I, B), str(I, S), flt(I, F), setarg(1, T, B), nb_setarg(2, T, S), nb_setarg(3, T, F), I1 is I+1, sets(I1, N, T).

t_setarg(R) :- row(( T = f("first", 0, 0), sets(0, 40, T) ), T, R).
t_undo(R) :- row(( T = f("first", 0, 0), str(7, S), setarg(1, T, S), ( sets(0, 40, T), fail ; junk(1) ) ), T, R).

% the value of an old attributed variable
attr_unify_hook(_, _).
attrs(N, N, _) :- !.
attrs(I, N, V) :- junk(I), str(I, S), big(I, B), put_attr(V, user, a(S, B)), junk(I), flt(I, F), put_attr(V, other, F), I1 is I+1, attrs(I1, N, V).

t_attr(R) :- row(( attrs(0, 40, V), get_attr(V, user, A), get_attr(V, other, B) ), A-B, R).
t_attr_undo(R) :- row(( str(3, S), put_attr(V, other, S), ( attrs(0, 40, V), fail ; junk(1) ), get_attr(V, other, B) ), B, R).

% global variables: the value itself, a term, the value backtracking puts back
gvars(N, N) :- !.
gvars(I, N) :- junk(I), big(I, B), nb_setval(s13g1f_a, B), str(I, S), b_setval(s13g1f_b, S), flt(I, F), nb_setval(s13g1f_c, g(F, S)), I1 is I+1, gvars(I1, N).

t_gvar(R) :-
    row(( str(0, S0), b_setval(s13g1f_b, S0), ( gvars(0, 40), b_getval(s13g1f_b, B1), nb_setval(s13g1f_d, B1), fail ; junk(1) ),
          nb_getval(s13g1f_a, A), b_getval(s13g1f_b, B), nb_getval(s13g1f_c, C), nb_getval(s13g1f_d, D) ), v(A, B, C, D), R).

% findall/3: the results are copied to the stack, nested and one after the other
t_findall(R) :-
    row(( findall(v(B, F, S), ( between(0, 30, I), junk(I), big(I, B), flt(I, F), str(I, S) ), L), junk(1), sum(L, 0, 0.0, 0, X),
          findall(Y, ( member(v(B1, _, S1), L), findall(B1-S1, junk(2), Y) ), M), junk(3), last_of(M, Z), sum(L, 0, 0.0, 0, X1) ), z(X, Z, X1), R).

last_of([X], X) :- !.
last_of([_|T], X) :- last_of(T, X).

% a choice point keeps an older value of an old cell while newer ones die
t_choice(R) :- row(findall(T, ( str(1, S), T0 = c(S, _), pick(T0, T) ), L), L, R).

pick(c(S, V), S-V) :- grow(0, 20, L), last_of(L, V).
pick(c(S, V), S-V) :- junk(5), flt(5, V).
pick(c(S, V), S-V) :- grow(0, 20, _), big(6, V).

go :-
    forall(( member(P, [bind, setarg, undo, attr, attr_undo, gvar, findall, choice]), atom_concat(t_, P, N), G =.. [N, R] ),
           ( call(G) -> format("~w ~w~n", [N, R]) ; format("~w failed~n", [N]) )).
