% S13GOOD3 rows 15: library(semweb/rdf_edit), undoable changes over the RDF store; files stay in the run's own directory.
:- use_module(library(semweb/rdf_db)).
:- use_module(library(semweb/rdf_edit)).
:- use_module(library(semweb/turtle)).
:- s13g2_use(lists).
:- discontiguous row/1, row/2.

clean :- rdfe_reset.
all(L) :- findall(S-P-O, rdf_db:rdf(S,P,O), L0), sort(L0, L).
t(G, L) :- clean, rdfe_transaction(G), all(L).
ta(S, P, O) :- rdfe_transaction(rdfe_assert(S, P, O)).
tax(S, P, O, G) :- rdfe_transaction(rdfe_assert(S, P, O, G)).
tx(G) :- clean, rdfe_transaction(G, t1).

row(t(rdfe_assert(a, p, b), L), L).
row(t(rdfe_assert(a, p, b, g1), L), L).
row(t((rdfe_assert(a, p, b), rdfe_assert(a, p, c)), L), L).
row(t((rdfe_assert(a, p, b), rdfe_retractall(a, p, _)), L), L).
row(t((rdfe_assert(a, p, b, g), rdfe_retractall(a, _, _, g)), L), L).
row(t((rdfe_assert(a, p, b, g), rdfe_retractall(a, _, _, other)), L), L).
row(t((rdfe_assert(a, p, b), rdfe_update(a, p, b, object(c))), L), L).
row(t((rdfe_assert(a, p, b), rdfe_update(a, p, b, predicate(q))), L), L).
row(t((rdfe_assert(a, p, b), rdfe_update(a, p, b, subject(z))), L), L).
row(t((rdfe_assert(a, p, b, g), rdfe_update(a, p, b, g, source(h))), L), L).
row(t((rdfe_assert(a, p, b), rdfe_delete(a)), L), L).
row(t((rdfe_assert(a, p, b), rdfe_assert(c, q, a), rdfe_delete(a)), L), L).
row(t((rdfe_assert(a, p, literal("x")), rdfe_update(a, p, literal("x"), object(literal(lang(en, hi))))), L), L).
row((tx(rdfe_assert(a, p, b)), all(L0), rdfe_undo, all(L1), rdfe_redo, all(L2)), L0-L1-L2).
row((tx((rdfe_assert(a, p, b), rdfe_assert(c, q, d))), rdfe_undo, all(L)), L).
row((tx(rdfe_assert(a, p, b)), rdfe_transaction(rdfe_retractall(a, p, b), t2), all(A), rdfe_undo, all(B), rdfe_undo, all(C)), A-B-C).
row((tx((rdfe_assert(a, p, b), rdfe_update(a, p, b, object(c)))), rdfe_undo, all(L)), L).
row((clean, rdfe_can_undo(T)), T).
row((clean, rdfe_can_redo(T)), T).
row((tx(rdfe_assert(a, p, b)), rdfe_can_undo(T)), ok).
row((tx(rdfe_assert(a, p, b)), rdfe_undo, rdfe_can_redo(T)), ok).
row((clean, rdfe_undo), x).
row((clean, rdfe_redo), x).
row((clean, catch(rdfe_transaction((rdfe_assert(a, p, b), throw(oops))), oops, true), all(L)), L).
row((clean, \+ rdfe_transaction((rdfe_assert(a, p, b), fail)), all(L)), L).
row((clean, rdfe_transaction(rdfe_transaction(rdfe_assert(a, p, b), inner), outer), all(A), rdfe_undo, all(B)), A-B).
row((clean, rdfe_transaction(rdfe_assert(a, p, b), mine), rdfe_can_undo(T), rdfe_transaction_name(T, N)), N).
row((clean, rdfe_transaction((rdfe_set_transaction_name(renamed), rdfe_assert(a, p, b))), rdfe_can_undo(T), rdfe_transaction_name(T, N)), N).
row((clean, rdfe_transaction((rdfe_assert(a, p, b), rdfe_assert(a, q, c)), m), rdfe_can_undo(T), findall(M, rdfe_transaction_member(T, M), Ms0), msort(Ms0, Ms)), Ms).
row((clean, rdfe_transaction((rdfe_assert(a, p, b), rdfe_set_watermark(w1))), rdfe_can_undo(T), findall(M, rdfe_transaction_member(T, M), Ms0), msort(Ms0, Ms)), Ms).
row((clean, rdfe_is_modified(F)), F).
row((clean, tax(a, p, b, 'file:///tmp/s13g.rdf'), findall(F, rdfe_is_modified(F), L)), L).
row((clean, rdfe_clear_modified('file:///tmp/s13g.rdf'), findall(F, rdfe_is_modified(F), L)), L).
row((clean, rdfe_register_ns(s13x, 'http://x.example/')), x).
row((clean, rdfe_assert(a, p, b)), x).
row((clean, rdfe_transaction(rdfe_register_ns(s13, 'http://s13.example/')), rdf_db:ns(s13, U)), U).
row((clean, rdfe_transaction((rdfe_register_ns(s13b, 'http://s13b.example/'), rdfe_register_ns(s13b, 'http://s13b.example/'))), findall(U, rdf_db:ns(s13b, U), Us)), Us).
row((clean, rdfe_transaction((rdfe_register_ns(s13c, 'http://c.example/'), rdfe_unregister_ns(s13c, 'http://c.example/'))), findall(U, rdf_db:ns(s13c, U), Us)), Us).
row((clean, rdfe_transaction(rdfe_register_ns(s13d, 'http://d.example/')), rdfe_undo, findall(U, rdf_db:ns(s13d, U), A), rdfe_redo, findall(U, rdf_db:ns(s13d, U), B)), A-B).
row((clean, rdfe_set_file_property('s13.rdf', access(ro)), rdfe_get_file_property('s13.rdf', access(A))), A).
row((clean, rdfe_set_file_property('s13.rdf', access(rw)), rdfe_get_file_property('s13.rdf', access(A))), A).
row((clean, rdfe_set_file_property('s13d.rdf', default(all)), rdfe_get_file_property(_, default(T))), T).
row((clean, ta(a, p, b), rdfe_reset, all(L)), L).
row((clean, rdfe_open_journal('j1.rdfj', write), ta(a, p, b), rdfe_current_journal(J), rdfe_close_journal, exists_file(J), file_base_name(J, B)), B).
row((clean, rdfe_open_journal('j2.rdfj', write), rdfe_transaction(ta(a, p, b), n), ta(c, q, d), rdfe_close_journal, rdfe_reset, rdfe_replay_journal('j2.rdfj'), all(L)), L).
row((clean, rdfe_open_journal('j3.rdfj', write), ta(a, p, b), rdfe_transaction(rdfe_retractall(a, p, b)), ta(e, f, g), rdfe_close_journal, rdfe_reset, rdfe_open_journal('j3.rdfj', read), all(L)), L).
row((clean, rdfe_open_journal('j4.rdfj', append), ta(a, p, b), rdfe_close_journal, rdfe_open_journal('j4.rdfj', append), ta(c, p, d), rdfe_close_journal, rdfe_reset, rdfe_replay_journal('j4.rdfj'), all(L)), L).
row((clean, \+ rdfe_current_journal(_)), ok).
row((clean, tax(a, p, b, 'file:///x'), rdfe_snapshot_file(S)), ok).
row((clean, rdfe_load('s13load.ttl')), x).
row((mk, clean, rdfe_transaction(rdfe_load('s13load.ttl')), all(L)), L).
row((mk, clean, rdfe_transaction(rdfe_load('s13load.ttl', [silent(true)])), all(L), rdfe_undo, all(M)), L-M).

mk :- open('s13load.ttl', write, S), format(S, "<http://x/a> <http://x/p> <http://x/b> .~n", []), close(S).
