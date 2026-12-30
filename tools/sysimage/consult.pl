% The small file the `consult` case of tools/sysimage/cases.tsv loads: facts, a rule, recursion, findall/3, format/2.
parent(tom, bob).
parent(bob, ann).
parent(bob, pat).
parent(pat, jim).

ancestor(X, Y) :- parent(X, Y).
ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z).

len([], 0).
len([_|T], N) :- len(T, M), N is M + 1.

answer :-
    findall(Y, ancestor(tom, Y), L),
    len(L, N),
    atom_length(tom, K),
    format("~w ~w ~a~n", [L, N, tom]),
    N > K.
