% ORIGINAL: no swipl-devel counterpart (S13SEMWT). Runs packages/semweb/test_rdfa.pl, unchanged, over four tests of our
% own in place of the W3C suite it downloads: one that must hold, one that must not, one the file lists as blocked
% (xhtml5 #0198, xmlliteral) and one that fails. semwt_setup/2 makes the files in Tmp and loads the driver.

:- dynamic semwt_url/2.

semwt_setup(Lib, Tmp) :-
    asserta(user:file_search_path(library, Lib)),
    asserta(user:file_search_path(rdfql, Lib)),
    directory_file_path(Tmp, 'doc.xhtml', Doc),
    semwt_write(Doc, "<html xmlns=\"http://www.w3.org/1999/xhtml\" prefix=\"dc: http://purl.org/dc/terms/\">~n\c
                      <head><title>t</title></head>~n\c
                      <body><p about=\"http://example.org/book\" property=\"dc:title\">Kernel</p></body></html>~n", []),
    assertz(semwt_url('http://example.org/doc.xhtml', Doc)),
    Title = "rdf('http://example.org/book', 'http://purl.org/dc/terms/title', literal('Kernel'))",
    Other = "rdf('http://example.org/book', 'http://purl.org/dc/terms/title', literal('Other'))",
    semwt_query(Tmp, 'q1', Title),
    semwt_query(Tmp, 'q2', Other),
    directory_file_path(Tmp, 'manifest.ttl', Manifest),
    assertz(semwt_url('http://rdfa.info/test-suite/rdfa1.1/xhtml5/manifest', Manifest)),
    setup_call_cleanup(
        open(Manifest, write, S),
        ( format(S, "@prefix mf: <http://www.w3.org/2001/sw/DataAccess/tests/test-manifest#> .~n", []),
          format(S, "@prefix qt: <http://www.w3.org/2001/sw/DataAccess/tests/test-query#> .~n", []),
          format(S, "@prefix xsd: <http://www.w3.org/2001/XMLSchema#> .~n", []),
          semwt_case(S, '0001', q1, true),
          semwt_case(S, '0002', q2, false),
          semwt_case(S, '0198', q2, true),
          semwt_case(S, '0004', q2, true)
        ),
        close(S)).

semwt_write(File, Format, Args) :-
    setup_call_cleanup(open(File, write, S), format(S, Format, Args), close(S)).

semwt_query(Tmp, Name, Text) :-
    atom_concat(Name, '.q', Base),
    directory_file_path(Tmp, Base, File),
    semwt_write(File, "~s", [Text]),
    atom_concat('http://example.org/', Base, URL),
    assertz(semwt_url(URL, File)).

semwt_case(S, Num, Query, Result) :-
    format(S, "<http://rdfa.info/test-suite/test-cases/rdfa1.1/xhtml5/manifest#~w> a mf:QueryEvaluationTest ;~n", [Num]),
    format(S, "  mf:action [ qt:data <http://example.org/doc.xhtml> ; qt:query <http://example.org/~w.q> ] ;~n", [Query]),
    format(S, "  mf:result \"~w\"^^xsd:boolean .~n", [Result]).

semwt_results(Out) :-
    test_rdfa:load_manifest(xhtml5),
    test_rdfa:test,
    findall(F-R, ( test_rdfa:test_result(T, R), uri_components(T, C), uri_data(fragment, C, F) ), L0),
    msort(L0, L),
    setup_call_cleanup(open(Out, write, S), format(S, "~q~n", [L]), close(S)).
