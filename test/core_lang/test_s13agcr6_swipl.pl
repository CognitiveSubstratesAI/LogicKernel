% S13AGCR6: the references the flags, the operators, the locales and the event hooks hold on an atom.
% Each check(Id) makes its atoms at run time and compares the changes of '$atom_references'/2 with swipl 10.1.20's.
r6_atom(Cs, A) :- atom_codes(A, Cs).
r6_refs(Atoms, Ns) :- r6_refs_(Atoms, Ns).
r6_refs_([], []).
r6_refs_([A|As], [N|Ns]) :- '$atom_references'(A, N), r6_refs_(As, Ns).
r6_delta([], [], []).
r6_delta([B|Bs], [N|Ns], [D|Ds]) :- D is N - B, r6_delta(Bs, Ns, Ds).
r6_now(Atoms, Base, Ds) :- r6_refs(Atoms, Ns), r6_delta(Base, Ns, Ds).
r6_is(Id, Got, Want) :- ( Got == Want -> true ; write(Id-Got), nl, fail ).

% flag/3 keys and values: the flag is made, redefined, then given an integer
check(flag_key) :-
    r6_atom("r6_k1", K), r6_atom("r6_v1", V), r6_atom("r6_w1", W), r6_refs([K,V,W], B),
    set_flag(K, V), r6_now([K,V,W], B, D1),
    set_flag(K, W), r6_now([K,V,W], B, D2),
    set_flag(K, W), r6_now([K,V,W], B, D3),
    set_flag(K, 1), r6_now([K,V,W], B, D4),
    r6_is(flag_key, [D1,D2,D3,D4], [[1,1,0],[1,0,1],[1,0,1],[1,0,0]]).

% a Prolog flag with an atom value: made, changed, read
check(prolog_flag) :-
    r6_atom("r6_k2", K), r6_atom("r6_v2", V), r6_atom("r6_w2", W), r6_refs([K,V,W], B),
    create_prolog_flag(K, V, []), r6_now([K,V,W], B, D1),
    set_prolog_flag(K, W), r6_now([K,V,W], B, D2),
    current_prolog_flag(K, _), r6_now([K,V,W], B, D3),
    r6_is(prolog_flag, [D1,D2,D3], [[1,1,0],[1,0,1],[1,0,1]]).

% push and pop of an existing flag
check(push_pop) :-
    r6_atom("r6_k3", K), r6_atom("r6_v3", V), r6_atom("r6_w3", W),
    create_prolog_flag(K, V, []), r6_refs([K,V,W], B),
    push_prolog_flag(K, W), r6_now([K,V,W], B, D1),
    pop_prolog_flag(K), r6_now([K,V,W], B, D2),
    r6_is(push_pop, [D1,D2], [[1,1,1],[1,1,0]]).

% push and pop of a flag that does not exist
check(push_absent) :-
    r6_atom("r6_k4", K), r6_atom("r6_v4", V), r6_refs([K,V], B),
    push_prolog_flag(K, V), r6_now([K,V], B, D1),
    pop_prolog_flag(K), r6_now([K,V], B, D2),
    r6_is(push_absent, [D1,D2], [[1,1],[0,0]]).

% an operator holds its name
check(operator) :-
    r6_atom("r6_op5", N), r6_refs([N], B),
    op(700, xfx, N), r6_now([N], B, D1),
    op(600, xfx, N), r6_now([N], B, D2),
    r6_is(operator, [D1,D2], [[1],[1]]).

% a locale alias
check(locale) :-
    r6_atom("r6_l6", A), r6_refs([A], B),
    locale_create(L, "C", [alias(A)]), r6_now([A], B, D1),
    locale_destroy(L), r6_now([A], B, D2),
    r6_is(locale, [D1,D2], [[1],[0]]).

% the name of a listener
check(listen) :-
    r6_atom("r6_n7", N), r6_refs([N], B),
    r6_now([N], B, D0),
    prolog_listen(erase, r6_hook, [name(N)]), r6_now([N], B, D1),
    prolog_unlisten(erase, r6_hook), r6_now([N], B, D2),
    r6_is(listen, [D0,D1,D2], [[0],[1],[0]]).
r6_hook(_, _).
