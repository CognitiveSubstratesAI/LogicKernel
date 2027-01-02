% ORIGINAL: rows of packages/semweb's Turtle reader and writers and of the N-Triples reader (S13TTL4). Each row
% t(Name, Atom) is run here and in swipl 10.1.20 with upstream's turtle.c, ntriples.c and rdf_db built by swipl-ld;
% test_s13ttl_swipl.out holds swipl's answers.
% The last four rows (S13DIVSEM2) were answered by swipl 10.1.12 and its own packages/semweb.
:- use_module(library(semweb/rdf_db)).
:- use_module(library(semweb/turtle)).
% turtle.c's predicates are those of the module turtle: a foreign library is installed once, in the module that loads it first
:- add_import_module(user, turtle, end).
:- use_module(library(semweb/rdf_ntriples)).
:- use_module(library(yall)).

% read `Text` with a parser of `Options`; A-B is the triples and the error count, or the formal error
rd(Text, Options, A) :-
    catch(( open_string(Text, S), create_turtle_parser(P, S, Options),
            turtle_parse(P, Ts, []), turtle_error_count(P, N), R = N-Ts ),
          error(E, _), R = raised(E)),
    !, term_to_atom(R, A).
rd(_, _, no).

nt(Text, A) :-
    catch(rdf_read_ntriples(atom(Text), Ts, []), error(E, _), Ts = raised(E)), !, term_to_atom(Ts, A).
nt(_, no).

nq(Text, A) :-
    catch(rdf_read_nquads(atom(Text), Ts, []), error(E, _), Ts = raised(E)), !, term_to_atom(Ts, A).
nq(_, no).

w(G, A) :- with_output_to(codes(C), (current_output(O), call(G, O))), atom_codes(A, C).

t(prefixed, A) :- rd('@prefix p: <http://x/> . p:a p:b p:c .', [], A).
t(sparql_prefix, A) :- rd('PREFIX : <http://x/> :a :b :c .', [], A).
t(prefix_redefined, A) :- rd('@prefix p: <http://x/> . p:a p:b p:c . @prefix p: <http://y/> . p:a p:b p:c .', [], A).
t(prefix_unknown, A) :- rd('p:a p:b p:c .', [on_error(error)], A).
t(base_directive, A) :- rd('@base <http://y/d/> . <a> <#b> <../c> .', [], A).
t(base_option, A) :- rd('<a> <> </c> .', [base_uri('http://x/p/q')], A).
t(base_relative, A) :- rd('BASE <http://y/d/> BASE <e/> <a> <b> <//h/p> .', [], A).
t(a_keyword, A) :- rd('<s:a> a <s:b> .', [], A).
t(object_list, A) :- rd('<s:a> <s:p> 1, 2 ; <s:q> 3 ; .', [], A).
t(collection, A) :- rd('<s:a> <s:p> (1 (2) ()) .', [], A).
t(collection_subject, A) :- rd('(<s:a>) <s:p> <s:o> .', [], A).
t(blank_anon, A) :- rd('[] <s:p> [] .', [], A).
t(blank_props, A) :- rd('[ <s:p> [ <s:q> 1 ] ] <s:r> 2 .', [], A).
t(blank_labels, A) :- rd('_:x <s:p> _:y . _:y <s:p> _:x .', [], A).
t(blank_prefix, A) :- rd('_:x <s:p> [] .', [anon_prefix('__b')], A).
t(integers, A) :- rd('<s:a> <s:p> 0, -5, +7 .', [], A).
t(decimals, A) :- rd('<s:a> <s:p> 1.5, -.5, +0.0 .', [], A).
t(doubles, A) :- rd('<s:a> <s:p> 1e3, -1.5E-2, .5e+1 .', [], A).
t(integer_dot, A) :- rd('<s:a> <s:p> 1.', [], A).
t(booleans, A) :- rd('<s:a> <s:p> true, false .', [], A).
t(long_double_quoted, A) :- rd('<s:a> <s:p> """a\n"b"" c""" .', [], A).
t(long_single_quoted, A) :- rd('<s:a> <s:p> \'\'\'a\'b\n\'\'\' .', [], A).
t(escapes, A) :- rd('<s:a> <s:p> "\\t\\n\\"\\\\\\u0041\\U0001F600" .', [], A).
t(lang_tag, A) :- rd('<s:a> <s:p> "x"@en-GB .', [], A).
t(typed, A) :- rd('<s:a> <s:p> "x"^^<t:t> .', [], A).
t(local_escapes, A) :- rd('@prefix p: <http://x/> . p:a\\/b p:c%41d p:e.f .', [], A).
t(iri_escape, A) :- rd('<s:\\u0041> <s:p> <s:o> .', [], A).
t(comments, A) :- rd('# one\n<s:a> # two\n <s:p> <s:o> . # three', [], A).
t(trig_graph, A) :- rd('<g:g> { <s:a> <s:p> <s:o> . <s:a> <s:p> 1 } <s:x> <s:p> <s:o> .', [format(trig)], A).
t(trig_keyword, A) :- rd('@prefix g: <g:> . GRAPH g:h { <s:a> <s:p> <s:o> }', [format(trig)], A).
t(trig_default, A) :- rd('{ <s:a> <s:p> <s:o> . }', [format(trig)], A).
t(trig_auto, A) :- rd('<g:g> = { <s:a> <s:p> <s:o> . } .', [], A).
t(turtle_refuses_graph, A) :- rd('<g:g> { <s:a> <s:p> <s:o> }', [format(turtle), on_error(error)], A).
t(error_no_object, A) :- rd('<s:a> <s:p> .', [on_error(error)], A).
t(error_eof_string, A) :- rd('<s:a> <s:p> "abc', [on_error(error)], A).
t(error_bad_directive, A) :- rd('@nothing <s:a> .', [on_error(error)], A).
t(error_recovery, A) :- rd('<s:a> <s:p> . <s:b> <s:p> <s:o> .', [], A).
t(count_option, A) :-
    open_string('<s:a> <s:p> 1, 2 .', S), create_turtle_parser(P, S, []),
    turtle_parse(P, Ts, [count(N)]), term_to_atom(N-Ts, A).
t(library_read, A) :- rdf_read_turtle(atom('@prefix p: <http://x/> . p:a p:b [] .'), Ts, []), term_to_atom(Ts, A).
t(nt_plain, A) :- nt('<s:a> <s:p> <s:o> .\n_:b <s:p> "x"@en .\n', A).
t(nt_typed, A) :- nt('# c\n<s:a> <s:p> "1"^^<t:t> . \n', A).
t(nt_escape, A) :- nt('<s:a> <s:p> "\\u0041\\n" .\n', A).
t(nt_error, A) :- nt('<s:a> <s:p> .\n', A).
t(nq_graph, A) :- nq('<s:a> <s:p> <s:o> <g:g> .\n<s:a> <s:p> <s:o> .\n', A).
t(write_uri, A) :- w([O]>>turtle_write_uri(O, 'http://x/a b<>"{}|^`\\'), A).
t(write_uri_wide, A) :- atom_codes(X, [0's, 0':, 0x3b1, 0x1F600]), w({X}/[O]>>turtle_write_uri(O, X), A).
t(write_quoted_cr, A) :- w({L}/[O]>>turtle_write_quoted_string(O, 'a\rb', L), B), term_to_atom(L-B, A).
t(write_quoted_quotes, A) :- w([O]>>turtle_write_quoted_string(O, '""x""', true), A).
t(write_quoted_wide, A) :- atom_codes(X, [0x3b1, 127]), w({X}/[O]>>turtle_write_quoted_string(O, X, false), A).
t(write_pn_local, A) :- w([O]>>turtle_write_pn_local(O, 'a~!$&\'()*+,;=?#@%z'), A).
t(save_turtle, A) :-
    rdf_assert('http://x/a', 'http://x/b', literal('v')),
    rdf_assert('http://x/a', 'http://x/b', literal(lang(en, 'w\nz'))),
    with_output_to(codes(C), (current_output(O), rdf_save_turtle(stream(O), [silent(true)]))),
    atom_codes(Text, C), term_to_atom(Text, A).
t(prefix_no_space, A) :- rd('@prefix: <http://x/> . :a :b :c .', [on_error(error)], A).
t(base_colon, A) :- rd('@base: <http://x/> . <a> <b> <c> .', [on_error(error)], A).
t(pn_local_dots, A) :-
    findall(X, ( member(X, ['a.b', 'a.b.', '.', 'a b', '', '%41b', '%4']), turtle_pn_local(X) ), Xs), term_to_atom(Xs, A).
t(iri_prefix, A) :-
    findall(X-P, ( member(X, ['', abc, /, 'http://a/%41', 'http://a#b c', 'http://a#b']), iri_turtle_prefix(X, P) ), Ps),
    term_to_atom(Ps, A).
% 10.1.21 (packages-semweb b8907ab): a code above 0x10ffff. Expected value from turtle.c.
t(uchar_too_large, A) :- rd('<s:a> <s:p> "\\U00110000" .', [on_error(error)], A).
% SYNC: 11.1.3 ad017be: the empty prefix is among the prefixes. Expected value from swipl 11.1.3 (11.1.0: [a-'http://a/']).
t(empty_prefix, A) :-
    open_string('@prefix : <http://e/x#> . @prefix a: <http://a/> . :s a:p :o .', S),
    create_turtle_parser(P, S, []), turtle_parse(P, _, []), turtle_prefixes(P, Ps), term_to_atom(Ps, A).
