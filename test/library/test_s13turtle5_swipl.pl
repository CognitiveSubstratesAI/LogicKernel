% Small Turtle, TriG, N-Triples and N-Quads texts: the terms read, and for wrong input the error with its place.
% test_s13turtle5_swipl.out holds what swipl 10.1.12 answers (its turtle.c and ntriples.c differ from the pin only for code points above 0x10ffff); test_s13turtle5_swipl.jl compares.
% Regenerate: swipl -q -f none -F none -g "consult('test_s13turtle5_swipl.pl'), rows, halt" </dev/null

:- use_module(library(semweb/rdf_db)).
:- use_foreign_library(foreign(turtle)).
:- use_module(library(semweb/turtle)).
:- use_module(library(semweb/rdf_ntriples)).

:- dynamic note/1.
:- multifile user:message_hook/3.
user:message_hook(error(E, Pos), Kind, _) :- place(Pos, P), assertz(note(Kind-E-P)).

place(P, none) :- var(P), !.
place(stream(_, L, LP, C), at(L, LP, C)) :- !.
place(P, other(P)).

% result: the triples or the error raised, then the messages printed on the way
run(G, R, A) :-
    retractall(note(_)),
    catch((call(G) -> X = R ; X = no), error(E, Pos), (place(Pos, P), X = raised(E, P))),
    findall(N, retract(note(N)), Ns),
    term_to_atom(X/Ns, A).

rd(Text, Options, A) :-
    run(( open_string(Text, S), create_turtle_parser(P, S, Options),
          turtle_parse(P, Ts, []), turtle_error_count(P, N) ), N-Ts, A).
er(Text, A) :- rd(Text, [on_error(error)], A).
ok(Text, A) :- rd(Text, [], A).
nt(Text, A) :- run(rdf_read_ntriples(atom(Text), Ts, []), Ts, A).
nq(Text, A) :- run(rdf_read_nquads(atom(Text), Ts, []), Ts, A).

rows :- forall(clause(t(Name, A), Body), ((call(Body) -> true ; A = 'NOROW'), format("~w\t~w~n", [Name, A]))).

% strings and escapes
t(all_echars, A) :- ok('<s:a> <s:p> "\\t\\b\\n\\r\\f\\"\\\'\\\\" .', A).
t(uchars, A) :- ok('<s:a> <s:p> "\\u00e9\\U0001F600\\u4e00" .', A).
t(empty_strings, A) :- ok('<s:a> <s:p> "", \'\', """""", \'\'\'\'\'\' .', A).
t(long_quotes_inside, A) :- ok('<s:a> <s:p> """a"b""c\\"""" .', A).
t(long_quote_run, A) :- er('<s:a> <s:p> """a"""" .', A).
t(long_newlines, A) :- ok('<s:a> <s:p> """one\ntwo\r\nthree\\u0041""" .', A).
t(long_text, A) :- length(L, 1500), foldl([E,I0,I]>>(I is I0+1, E is 0'a + I0 mod 26), L, 0, _), atom_codes(S, L),
    atomic_list_concat(['<s:a> <s:p> "', S, '", """', S, '""" .'], Text), rd(Text, [], A0), atom_length(A0, N),
    atom_concat(len, N, A).
t(newline_in_short, A) :- er('<s:a> <s:p> "a\nb" .', A).
t(bad_echar, A) :- er('<s:a> <s:p> "a\\qb" .', A).
t(bad_uchar, A) :- er('<s:a> <s:p> "\\u00g0" .', A).
t(eof_long, A) :- er('<s:a>\n <s:p>\n """abc', A).
t(lang_tags, A) :- ok('<s:a> <s:p> "x"@en, "y"@en-GB, "z"@de-1996-x .', A).
t(lang_missing, A) :- er('<s:a> <s:p> "x"@1 .', A).
t(typed_prefixed, A) :- ok('@prefix x: <http://t/> . <s:a> <s:p> "5"^^x:int, \'\'\'6\'\'\'^^<u:v> .', A).
t(typed_missing, A) :- er('<s:a> <s:p> "x"^^ .', A).
t(typed_one_hat, A) :- er('<s:a> <s:p> "x"^<s:t> .', A).

% IRIs and names
t(iri_space, A) :- er('<s:a b> <s:p> 1 .', A).
t(iri_uescape_space, A) :- er('<s:a\\u0020b> <s:p> 1 .', A).
t(iri_eof, A) :- er('<s:abc', A).
t(iri_wide, A) :- ok('<http://x/\u00e9\u4e00> <s:p> <s:\\u4e00> .', A).
t(iri_dots, A) :- rd('<a/./b> <../c//d> <../../../e/..>, <x/y/..?q=/../z>, <.>, <..>, <?q>, <#> .',
    [base_uri('http://h/p/q/r#f')], A).
t(iri_no_base, A) :- ok('<a> </b> <#c> .', A).
t(name_dots, A) :- ok('@prefix p.q: <h:> . p.q:a.b p.q:c..d p.q:e.', A).
t(name_colons, A) :- ok('@prefix p: <h:> . p:a:b p:0-1 p:: .', A).
t(name_escapes, A) :- ok('@prefix p: <h:> . p:\\~a p:%4Ab p:\\,\\%c .', A).
t(name_bad_plx, A) :- er('@prefix p: <h:> . p:%4x p:b p:c .', A).
t(name_bad_escape, A) :- er('@prefix p: <h:> . p:a\\q p:b p:c .', A).
t(empty_prefix_unknown, A) :- er(':a :b :c .', A).
t(prefix_directive_dot, A) :- er('@prefix p: <h:>\np:a p:b p:c .', A).
t(prefix_directive_name, A) :- er('@prefix p <h:> .', A).
t(sparql_base_case, A) :- ok('base <http://b/x> pReFiX p: <y#> p:a <z> p:b .', A).
t(sparql_prefix_dot, A) :- er('PREFIX p: <h:> . p:a p:b p:c .', A).

% numbers and keywords
t(number_forms, A) :- ok('<s:a> <s:p> 007, 1.0E0, +.5, -1e+06, 12.e3, 1.25 .', A).
t(number_sign_only, A) :- er('<s:a> <s:p> + .', A).
t(number_bad_exp, A) :- er('<s:a> <s:p> 1e .', A).
t(boolean_prefix, A) :- ok('@prefix true: <t:> . <s:a> <s:p> true:x, true , false.', A).
t(boolean_unknown, A) :- er('<s:a> <s:p> truex .', A).

% blank nodes and collections
t(blank_label_forms, A) :- ok('_:a.b <s:p> _:0, _:a-b, _:a.b .', A).
t(blank_label_bad, A) :- er('_:-a <s:p> 1 .', A).
t(blank_numbered, A) :- ok('_:genid5 <s:p> [], _:genid2 .', A).
t(blank_empty_space, A) :- ok('[ ] <s:p> [\n# c\n] .', A).
t(blank_props_only, A) :- ok('[ <s:p> 1 ; <s:q> 2, 3 ; ] .', A).
t(blank_unclosed, A) :- er('<s:a> <s:p> [ <s:q> 1 .', A).
t(blank_as_predicate, A) :- er('<s:a> [] <s:o> .', A).
t(collection_mixed, A) :- ok('<s:a> <s:p> ( "x"@en [ <s:q> () ] <s:o> ) , (1) .', A).
t(collection_unclosed, A) :- er('<s:a> <s:p> (1 2 .', A).
t(literal_subject, A) :- er('"x" <s:p> 1 .', A).

% statements and recovery
t(no_final_dot, A) :- er('<s:a> <s:p> 1', A).
t(double_semicolon, A) :- ok('<s:a> <s:p> 1 ;; <s:q> 2 ;;; .', A).
t(missing_predicate, A) :- er('<s:a> ; <s:p> 1 .', A).
t(recover_statement, A) :- ok('<s:a> <s:p> "a\\q" .\n<s:b> <s:p> 1 .\n x:y <s:p> 2 . <s:c> <s:p> 3 .', A).
t(recover_object, A) :- ok('<s:a> <s:p> ^, 2 ; <s:q> ^ ; <s:r> 3 . <s:b> <s:p> 1 .', A).
t(place_after_lines, A) :- er('# one\n<s:a> <s:p> 1 .\n\n  <s:b> <s:p> \u00e9\u00e9 .', A).
t(comment_at_end, A) :- ok('<s:a> <s:p> 1 .# done', A).
t(empty_text, A) :- ok(' \n\t# only this\n', A).

% TriG
t(trig_blank_graph, A) :- rd('_:g { <s:a> <s:p> 1 } [] { <s:b> <s:p> 2 . }', [format(trig)], A).
t(trig_two, A) :- rd('<g:1> { <s:a> <s:p> 1 . <s:b> <s:p> 2 } GRAPH <g:2> { } { <s:c> <s:p> 3 } <s:d> <s:p> 4 .',
    [format(trig)], A).
t(trig_unclosed, A) :- rd('<g:1> { <s:a> <s:p> 1 .', [format(trig), on_error(error)], A).
t(trig_nested, A) :- rd('<g:1> { <g:2> { <s:a> <s:p> 1 } }', [format(trig), on_error(error)], A).

% N-Triples and N-Quads
t(nt_blank, A) :- nt('_:a <s:p> _:b1 .\n# c\n\n_:b1 <s:p> _:a . # d\n', A).
t(nt_escapes, A) :- nt('<s:\\u00e9> <s:p> "\\t\\b\\n\\r\\f\\"\\\'\\\\\\U0001F600" .', A).
t(nt_lang, A) :- nt('<s:a> <s:p> "x"@en-GB .\n<s:a> <s:p> "y"@EN .', A).
t(nt_no_space, A) :- nt('<s:a><s:p><s:o>.', A).
t(nt_no_dot, A) :- nt('<s:a> <s:p> <s:o>\n', A).
t(nt_literal_subject, A) :- nt('"x" <s:p> <s:o> .', A).
t(nt_blank_predicate, A) :- nt('<s:a> _:p <s:o> .', A).
t(nt_bad_escape, A) :- nt('<s:a> <s:p> <s:o> .\n<s:a> <s:p> "a\\qb" .', A).
t(nt_newline_in_string, A) :- nt('<s:a> <s:p> "a\nb" .', A).
t(nt_eof_string, A) :- nt('<s:a> <s:p> "abc', A).
t(nt_after_dot, A) :- nt('<s:a> <s:p> <s:o> . <s:b> <s:p> <s:o> .', A).
t(nt_iri_space, A) :- nt('<s:a b> <s:p> <s:o> .', A).
t(nt_empty, A) :- nt('', A).
t(nq_mixed, A) :- nq('<s:a> <s:p> "x"^^<u:t> <g:1> .\n_:a <s:p> "y"@en .\n', A).
t(nq_blank_graph, A) :- nq('<s:a> <s:p> <s:o> _:g .', A).
t(nq_literal_graph, A) :- nq('<s:a> <s:p> <s:o> "g" .', A).
