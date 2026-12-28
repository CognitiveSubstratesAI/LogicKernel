% ORIGINAL: the rows of test_s13ptr2_swipl.jl: which handles are pointer integers. t(Name, Answer) binds the answer.
:- use_module(library(sgml)).
:- use_module(library(quasi_quotations)).

:- quasi_quotation_syntax(keep).
keep(Content, _, _, Content).

:- table tp/1.
tp(S) :- '$tbl_scc'(S0), knd(S0, S).

work :- forall(between(1, 1000, X), atom_length(X, _)).

knd(X, K) :- integer(X), !, ( is_address(X) -> K = ptr ; K = plain ).
knd(X, other(X)).

% the kind of the argument, and what the reader of the handle answers for the plain integer of its value
t(quasi, K-E) :-
    term_to_atom(T, '{|keep||ab|}'), T = '$quasi_quotation'(H, S, L), knd(H, K0), knd(S, K1), knd(L, K2), K = [K0, K1, K2],
    P is H+0, catch('$qq_open'('$quasi_quotation'(P, S, L), _), error(E0, _), true), same(E0, P, E).
t(trie_node, K-E) :-
    trie_new(T), trie_insert(T, f(a), 1, H), knd(H, K),
    P is H+0, catch(trie_term(P, _), error(E0, _), true), same(E0, P, E).
t(trie_node_read, X) :- trie_new(T), trie_insert(T, f(a), 1, H), trie_term(H, X).
t(fast_record, K-X-E) :-
    '$fast_record'(f(x), H), knd(H, K), '$fast_recorded'(H, X),
    P is H+0, catch('$fast_recorded'(P, _), error(E0, _), true), same(E0, P, E).
t(component, K) :- abolish_all_tables, tp(K).
t(profile_node, K-E) :-
    '$profile'(work, exact_walltime, false, 200), '$prof_sibling_of'(N, -), !, N = '$profile_node'(H), knd(H, K),
    ( '$prof_node'(N, _, _, _, _, _, _, _) -> true ),
    P is H+0, catch('$prof_node'('$profile_node'(P), _, _, _, _, _, _, _), error(E0, _), true), reset_profiler,
    ( E0 = type_error(profile_node, _) -> E = type_error ; E = E0 ).
t(sgml_parser, K-E) :-
    new_sgml_parser(X, []), X = sgml_parser(H), knd(H, K), get_sgml_parser(X, dialect(_)),
    P is H+0, catch(get_sgml_parser(sgml_parser(P), dialect(_)), error(E0, _), true), free_sgml_parser(X),
    ( E0 = type_error(sgml_parser, _) -> E = type_error ; E = E0 ).
t(dtd, K-E) :-
    new_dtd(a, X), X = dtd(H, _), knd(H, K), dtd_property(X, elements(_)),
    P is H+0, catch(dtd_property(dtd(P, a), elements(_)), error(E0, _), true),
    ( E0 = type_error(dtd, _) -> E = type_error ; E = E0 ).

same(type_error(address, X), P, type_error) :- X == P, !.
same(E, _, E).

row(N, Line) :- catch(( t(N, A) -> true ; A = no ), error(E, _), A = ex(E)), format(atom(Line), "~w ~q", [N, A]).
