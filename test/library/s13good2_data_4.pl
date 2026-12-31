% S13GOOD2 rows 4: packages/semweb (rdf_db, rdf11, rdf11_containers).
:- s13g2_use(semweb/rdf11).
:- s13g2_use(semweb/rdf11_containers).
:- discontiguous row/1, row/2.

gr :- rdf_reset_db, rdf_register_prefix(ex, 'http://ex.org/', [force(true)]).

row(rdf_equal(X, rdfs:label), X).
row(rdf_is_iri('http://ex.org/a')).
row(rdf_is_iri(foo)).
row(rdf_is_iri("foo")).
row(rdf_is_literal("foo"^^xsd:string)).
row(rdf_is_literal("foo"@en)).
row(rdf_is_bnode('_:b1')).
row(rdf_is_name('http://ex.org/a')).
row(rdf_is_name("x"@en)).
row(rdf_is_name('_:b1')).
row(rdf_is_object('_:b1')).
row(rdf_is_object("s")).
row(rdf_is_predicate('http://ex.org/p')).
row(rdf_is_predicate('_:b1')).
row(rdf_is_subject('_:b1')).
row(rdf_is_term('_:b1')).
row(rdf_is_term(f(x))).
row(rdf_default_graph(G), G).
row((rdf_default_graph(O, g1), rdf_default_graph(N), rdf_default_graph(_, O)), O-N).
row((gr, rdf_create_bnode(B), rdf_is_bnode(B)), yes).

row(rdf_canonical_literal(1, L), L).
row(rdf_canonical_literal(1.5, L), L).
row(rdf_canonical_literal(true^^xsd:boolean, L), L).
row(rdf_canonical_literal("01"^^xsd:integer, L), L).
row(rdf_canonical_literal("a"@en, L), L).
row(rdf_canonical_literal("2024-01-02"^^xsd:date, L), L).
row(rdf_canonical_literal(date(2024, 1, 2), L), L).
row(rdf_lexical_form(1.0e10, F), F).
row(rdf_lexical_form("x"@fr, F), F).
row(rdf_lexical_form(date_time(2024, 1, 2, 3, 4, 5, 0), F), F).
row(rdf_lexical_form(false^^xsd:boolean, F), F).

row((gr, rdf_assert('http://ex.org/a', 'http://ex.org/p', "v"), rdf_assert('http://ex.org/a', 'http://ex.org/q', 'http://ex.org/b'), findall(N0, rdf_node(N0), Ns0), msort(Ns0, Ns)), Ns).
row((gr, rdf_assert('http://ex.org/a', 'http://ex.org/p', "v"@en, g1), rdf_literal(L)), L).
row((gr, rdf_assert('http://ex.org/a', 'http://ex.org/p', 1), rdf_term(T)), T).
row((gr, rdf_assert_list([a1, "b", 3], L), rdf_list(L, Xs)), Xs).
row((gr, rdf_assert_list([a1, b2], L, g2), rdf_list(L, Xs), rdf_retract_list(L), findall(S, rdf(S, _, _), Ss)), Xs-Ss).
row((gr, rdf_assert_list([], L)), L).
row((gr, rdf_assert_list([x, y, z], L), rdf_nextto(X, Y)), X-Y).
row((gr, rdf_assert_list([x, y], L), rdf_list(L)) , yes).
row((gr, rdf_assert_seq('http://ex.org/s', [a, "b", 3]), rdf_seq('http://ex.org/s', Xs)), Xs).
row((gr, rdf_assert_bag('http://ex.org/g', [a, b], g3), rdf_bag('http://ex.org/g', Xs)), Xs).
row((gr, rdf_assert_alt('http://ex.org/al', d, [a, b]), rdf_alt('http://ex.org/al', D, Os)), D-Os).
row((gr, rdf_assert_alt('http://ex.org/al', d, [a], g4), rdf_alt('http://ex.org/al', D, Os)), D-Os).
row((gr, rdf_assert_seq('http://ex.org/s', [a, b]), rdfs_member(M, 'http://ex.org/s')), M).
row((gr, rdf_assert_seq('http://ex.org/s', [a, b]), rdfs_nth0(I, 'http://ex.org/s', M)), I-M).
row((gr, rdf_assert_seq('http://ex.org/s', [a]), rdfs_container('http://ex.org/s', L)), L).
row((gr, rdf_assert_seq('http://ex.org/s', [a]), rdfs_container_membership_property(P)), P).
row((gr, rdf_assert_seq('http://ex.org/s', [a]), rdfs_container_membership_property(P, N)), P-N).

row(rdf_db:rdf_atom_md5(abc, 1, M), M).
row(rdf_db:rdf_atom_md5([a, b], 2, M), M).
row(lang_equal(en, 'EN')).
row(lang_equal('en-GB', en)).
row((rdf_db:rdf_split_url(P, L, 'http://ex.org/a/b#c')), P-L).
row((rdf_db:rdf_split_url('http://ex.org/', loc, U)), U).
row((gr, rdf_global_object(literal(type(xsd:integer, '1')), O)), O).
row((gr, rdf_current_ns(ex, U)), U).
row((gr, rdf_current_prefix(rdfs, U)), U).
row((gr, rdf_current_snapshot(S)), S).
row((gr, rdf_snapshot(S), rdf_assert(a, b, c), rdf_current_snapshot(T), S == T), yes).
row((gr, rdf_assert('http://ex.org/a', 'http://ex.org/p', 'http://ex.org/b', g5), rdf_set_graph(g5, modified(false)), rdf_graph_property(g5, modified(M))), M).
row((gr, rdf_assert('http://ex.org/a', 'http://ex.org/p', 'http://ex.org/b', 'file:///x.ttl':3), rdf_source_location('http://ex.org/a', Loc) -> true ; true), Loc).
row((gr, rdf_graph_prefixes(g6, L), rdf_assert('http://ex.org/a', rdfs:label, 'http://ex.org/b', g6), rdf_graph_prefixes(g6, L2)), L-L2).
row(rdf_db:rdf_url_namespace('http://ex.org/a#b', N), N).
row((rdf_db:rdf_save_header(current_output, [namespaces([rdf, ex])]), rdf_db:rdf_save_footer(current_output))).
row((gr, rdf_assert('http://ex.org/a', 'http://ex.org/p', literal('v<')), rdf_db:rdf_save_header(current_output, [namespaces([rdf, ex])]), rdf_db:rdf_save_subject(current_output, 'http://ex.org/a', []), rdf_db:rdf_save_footer(current_output))).
