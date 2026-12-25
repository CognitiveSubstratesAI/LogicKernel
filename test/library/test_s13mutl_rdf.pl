:- use_module(library(semweb/rdf_db)).
:- use_module(library(semweb/turtle)).
:- discontiguous t/2.

% Sub property changes after a search: the leaf records and the reachability matrices the search left are alive and end at
% the write generation. One process per row; its line is the ~q of the answer.
row(Goal, Out, Line) :-
    rdf_reset_db,
    catch(( call(Goal) -> R = Out ; R = false ), error(E, _), R = error(E)),
    format(atom(Line), '~q', [R]).

has(S, P, L) :- findall(O, rdf_has(S, P, O), L0), sort(L0, L).

% the IRI Turtle text gets for a relative reference
path(Ref, IRI) :-
    format(atom(Text), '<s:a> <s:p> <~w> .', [Ref]),
    rdf_read_turtle(atom(Text), [rdf(_, _, IRI)|_], [base_uri('http://h/a/b')]).

% a leaf predicate gets its first sub property
t(m1, L) :- row((rdf_assert(a, p, b), has(a, p, A),
                 rdf_assert(p2, rdfs:subPropertyOf, p), rdf_assert(a, p2, c), has(a, p, B)), A-B, L).
% a cloud with a live matrix gets one more
t(m2, L) :- row((rdf_assert(p2, rdfs:subPropertyOf, p), rdf_assert(a, p, b), rdf_assert(a, p2, c), has(a, p, A),
                 rdf_assert(p3, rdfs:subPropertyOf, p), rdf_assert(a, p3, d), has(a, p, B)), A-B, L).
% the same between two predicates of one cloud
t(m3, L) :- row((rdf_assert(p2, rdfs:subPropertyOf, p), rdf_assert(p3, rdfs:subPropertyOf, p2),
                 rdf_assert(a, p, b), rdf_assert(a, p3, d), has(a, p, A),
                 rdf_assert(p3, rdfs:subPropertyOf, p), has(a, p, B), has(a, p2, C)), A-B-C, L).
% a sub property goes
t(m4, L) :- row((rdf_assert(p2, rdfs:subPropertyOf, p), rdf_assert(a, p, b), rdf_assert(a, p2, c), has(a, p, A),
                 rdf_retractall(p2, rdfs:subPropertyOf, p), has(a, p, B), has(a, p2, C)), A-B-C, L).
% the last sub property goes and comes back
t(m5, L) :- row((rdf_assert(p2, rdfs:subPropertyOf, p), rdf_assert(a, p2, c), has(a, p, A),
                 rdf_retractall(p2, rdfs:subPropertyOf, p), has(a, p, B),
                 rdf_assert(p2, rdfs:subPropertyOf, p), has(a, p, C)), A-B-C, L).
% a chain of sub properties, asserted from the top down and from the bottom up
t(m6, L) :- row((rdf_assert(p2, rdfs:subPropertyOf, p1), rdf_assert(p3, rdfs:subPropertyOf, p2),
                 rdf_assert(q1, rdfs:subPropertyOf, q0), rdf_assert(q0, rdfs:subPropertyOf, p3),
                 rdf_assert(a, q1, b), rdf_assert(a, p2, c), has(a, p1, A), has(a, p3, B), has(a, q0, C), has(a, q1, D)),
                A-B-C-D, L).
% the search follows a sub property, the inverse property and stops at the distance
t(m7, L) :- row((rdf_set_predicate(k, inverse_of(j)), rdf_assert(k2, rdfs:subPropertyOf, k),
                 rdf_assert(a, k, b), rdf_assert(c, j, b), rdf_assert(c, k2, d), rdf_assert(d, k, e),
                 findall(X-D, rdf_reachable(a, k, X, infinite, D), Xs), findall(X, rdf_reachable(X, k, e), Ys)), Xs-Ys, L).
t(m8, L) :- row((rdf_assert(a, k, b), rdf_assert(b, k, c), rdf_assert(c, k, d),
                 findall(X-D, rdf_reachable(a, k, X, 1, D), Xs), findall(D, rdf_reachable(a, k, d, 2, D), Ys),
                 findall(D, rdf_reachable(a, k, d, 3, D), Zs)), Xs-Ys-Zs, L).
% the branch factors count the distinct subjects and objects
t(m9, L) :- row((rdf_assert(a, k, x), rdf_assert(a, k, y), rdf_assert(a, k, z), rdf_assert(b, k, x),
                 rdf_predicate_property(k, rdf_subject_branch_factor(S)), rdf_predicate_property(k, rdf_object_branch_factor(O))),
                S-O, L).
% an index made by a search goes on with the triples asserted after it
t(m10, L) :- row((rdf_assert(a, k, x), findall(O, rdf(a, k, O), A), findall(S, rdf(S, k, x), B),
                  rdf_assert(a, k, y), rdf_assert(b, k, x), findall(O, rdf(a, k, O), C0), findall(S, rdf(S, k, x), D0),
                  msort(C0, C), msort(D0, D)), A-B-C-D, L).
% turtle.c canonicaliseResourcePath
t(m11, L) :- row(findall(I, ( member(R, ['c/./d', 'c//d', 'c/d/../e', 'c/d/..', 'c/.', './c', '../../c', 'c/d/../../../e', '/x/../y',
                                         '?q', '#f', '']), path(R, I) ), Is), Is, L).
% S13RDF6: prefixed IRIs given at run time (v/2 keeps them from goal expansion), subjects, objects and graphs that are refused
v(X, X).
t(m12, L) :- row((v(rdfs:s, S), v(rdfs:p, P), v(rdfs:o, O), rdf_assert(S, P, O), findall(X-Y-Z, rdf(X, Y, Z), Ts),
                  findall(Z, rdf(S, P, Z), Zs), findall(Z, rdf(_, P, Z), Ys)), Ts-Zs-Ys, L).
t(m13, L) :- row((v(s13nop:x, S), rdf_assert(S, p, o)), yes, L).
t(m14, L) :- row((v(1, S), rdf_assert(S, p, o)), yes, L).
t(m15, L) :- row((rdf_assert(a, p, b), v(literal(x), S), rdf(S, p, _)), yes, L).
t(m16, L) :- row((rdf_assert(a, p, b), v(f(x), S), rdf(S, p, _)), yes, L).
t(m17, L) :- row((v(1, O), rdf_assert(a, p, O)), yes, L).
t(m18, L) :- row((v(rdfs:1, S), rdf_assert(S, p, o)), yes, L).
t(m19, L) :- row((rdf_register_prefix(s13z, 'http://1/', [force(true)]), v(s13z:x, S), rdf_assert(S, p, o),
                  rdf_register_prefix(s13z, 'http://2/', [force(true)]), rdf_assert(S, p, o),
                  findall(X, rdf(X, p, o), Xs)), Xs, L).
% graphs with a line
t(m20, L) :- row((rdf_assert(a, p, b, g:12), rdf_assert(a, p, c, g), findall(O-G, rdf(a, p, O, G), Gs),
                  findall(O-N, ( rdf(a, p, O, g:N), ( var(N) -> N = none ; true ) ), Ns), findall(O, rdf(a, p, O, g), Os)), Gs-Ns-Os, L).
t(m21, L) :- row((v(g:x, G), rdf_assert(a, p, b, G)), yes, L).
t(m22, L) :- row((v(1, G), rdf_assert(a, p, b, G)), yes, L).
t(m23, L) :- row((rdf_assert(a, p, b), v("s", G), rdf(a, p, b, G)), yes, L).
% literals: each type of value, and the ways to ask for one
t(m24, L) :- row((forall(member(V, [foo, 42, 1.5, f(x, "s"), lang(en, bar), type(t, '7')]), rdf_assert(a, p, literal(V))),
                  findall(V, rdf(a, p, literal(V)), Vs0), msort(Vs0, Vs)), Vs, L).
t(m25, L) :- row((rdf_assert(a, p, literal(lang(en, foo))), rdf_assert(a, q, literal(foo)),
                  findall(x, rdf(a, p, literal(foo)), Xs), findall(G-V, rdf(a, q, literal(lang(G, V))), Ls),
                  findall(T-V, rdf(a, q, literal(type(T, V))), Ts), length(Ls, NL), length(Ts, NT),
                  findall(V, rdf(a, p, literal(prefix(f), V)), Ps)), Xs-NL-NT-Ps, L).
% the inverse of a predicate, not for literals
t(m26, L) :- row((rdf_assert(a, p, b), rdf_assert(a, p, literal(x)), rdf_set_predicate(q, inverse_of(p)),
                  findall(X, rdf_has(b, q, X), Xs), findall(X-Y, rdf_has(X, q, Y), XYs)), Xs-XYs, L).
% transactions, and one triple in two graphs
t(m27, L) :- row(rdf_transaction(rdf_transaction(rdf_db:rdf_active_transactions_(As), in), out), As, L).
t(m28, L) :- row((rdf_assert(a, p, b, g1), rdf_assert(a, p, b, g2), rdf_assert(a, p, b, g1:3), findall(x, rdf(a, p, b), Xs),
                  findall(G, rdf(a, p, b, G), Gs0), msort(Gs0, Gs)), Xs-Gs, L).
% an object asked for is not expanded
t(m29, L) :- row((v(rdfs:o, O), rdf_assert(a, p, O), rdf(a, p, O)), yes, L).
