% ORIGINAL: S13RDSPEED - reads that share an engine's kept read data: a read inside a read (a quasi quotation's syntax rule), a
% read after a large term, a read after a syntax error. Each check(Id) holds in swipl.

:- use_module(library(quasi_quotations)).
:- use_module(library(lists)).

s13rd(_Content, _Vars, _Dict, g(T1, T2)) :-
    term_to_atom(T1, 'h(A, B, A)'),
    read_term_from_atom('k(C, "s", d)', T2, []).
:- quasi_quotation_syntax(s13rd).

names(Bindings, Names) :- findall(N, member(N=_, Bindings), Names).

check(nested_read) :-
    term_to_atom(Text, 'f(X, Y, {|s13rd||x|}, Z, X)'),
    Text = f(_, _, g(h(A, B, A2), k(_, S, d)), _, _),
    A == A2, A \== B, string(S),
    S1 = "f(X, Y, {|s13rd||x|}, Z, X).",
    setup_call_cleanup(
        open_string(S1, In),
        read_term(In, T, [variable_names(Bs), singletons(Ss)]),
        close(In)),
    T = f(X, Y, g(_, _), Z, X1), X == X1, X \== Y, Y \== Z,
    names(Bs, ['X', 'Y', 'Z']), names(Ss, ['Y', 'Z']).
check(after_large) :-
    numlist(1, 3000, L), format(atom(A), "p(Big, ~w, Big)", [L]),
    term_to_atom(p(B1, L2, B2), A), B1 == B2, L2 == L,
    term_to_atom(q(U, V, U1), 'q(U, V, U)'), U == U1, U \== V.
check(after_error) :-
    catch(term_to_atom(_, 'f(X, Y, )'), error(syntax_error(_), _), true),
    term_to_atom(T, 'f(Y, X, Y)'), T = f(P, Q, P1), P == P1, P \== Q,
    % read/2 raises whenever its read data holds an error, without a look at the read's result (pl-read.c pl_read2)
    catch(term_to_atom(_, 'f(X, Y, )'), error(syntax_error(_), _), true),
    setup_call_cleanup(open_string("g(Z, Z). ", In), read(In, T2), close(In)), T2 = g(Z1, Z2), Z1 == Z2, var(Z1).
