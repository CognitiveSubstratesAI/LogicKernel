% ORIGINAL: S13RDSP2 - reads that reuse the frames and operator records of the read before: terms nested deeper than an engine keeps,
% operators at every level, a syntax error deep inside. Each check(Id) holds in swipl.

check(deep) :-
    deep(100, T0), term_to_atom(T0, A),
    term_to_atom(T1, A), T1 =@= T0,
    term_to_atom(T2, 'f([a|B], {c}, (d, e), B)'), T2 = f([a|V], {c}, (d, e), V1), V == V1.
check(operators) :-
    term_to_atom(T, '- - - a + (b , [x | t], {c}) * d = e : f : g - h - i'),
    T = '='('+'(-(-(-(a))), '*'((b, [x|t], {c}), d)), ':'(e, ':'(f, '-'('-'(g, h), i)))),
    term_to_atom(U, '(:- a, b ; c -> d)'),
    U = (:-((a, b ; c -> d))).
check(after_deep_error) :-
    deep(60, T0), term_to_atom(T0, A), atom_concat(A, ' )', Bad),
    catch(term_to_atom(_, Bad), error(syntax_error(_), _), true),
    atom_concat('g(- ', A, Open),
    catch(term_to_atom(_, Open), error(syntax_error(_), _), true),
    term_to_atom(T1, A), T1 =@= T0.
check(operator_errors) :-
    catch(term_to_atom(_, 'f(a b)'), error(syntax_error(E1), _), true), E1 == operator_expected,
    catch(term_to_atom(_, 'f(= =, a + + + )'), error(syntax_error(_), _), true),
    term_to_atom(T, 'f(- 1, -(1), - (-(1)), [- | -])'),
    T = f(-(1), -(1), -(-(1)), [-|-]).
check(variables) :-
    numlist(1, 20, Is), findall(N, (member(I, Is), atom_concat('Variable_name_', I, N)), Ns),
    atomic_list_concat(Ns, ', ', Args),
    format(atom(A), 'f(~w, B, Variable_name_17, _C, _, B)', [Args]),
    read_names(A, T, Vs, Ss), T =.. [f|L], length(L, 25),
    findall(N, member(N=_, Vs), VNs), append(Ns, ['B', '_C'], VNs),
    length(Ss, 20),
    read_names('g(A, Bb, A, C)', g(X, Y, X1, Z), Vs2, Ss2), X == X1, X \== Y, Y \== Z,
    findall(N, member(N=_, Vs2), ['A', 'Bb', 'C']), findall(N, member(N=_, Ss2), ['Bb', 'C']).
check(texts) :-
    term_to_atom(T, 'f(!, ;, [], {}, \'\', \'a b\', "", "xy", `ab`, "a longer string than before", "z", (a, b), \'|\')'),
    T = f(A, B, C, D, E, F, G, H, I, J, K, (a, b), L),
    A == !, B == ;, C == [], D == {}, atom_length(E, 0), F == 'a b', string_length(G, 0), H == "xy", I == [97, 98],
    J == "a longer string than before", K == "z", L == '|'.

read_names(A, T, Vs, Ss) :-
    setup_call_cleanup(
        ( atom_concat(A, ' .', A1), open_string(A1, S) ),
        read_term(S, T, [variable_names(Vs), singletons(Ss)]),
        close(S)).

deep(0, a) :- !.
deep(N, f(x + [N], - (y), (N, {T}))) :-
    M is N - 1, deep(M, T).
