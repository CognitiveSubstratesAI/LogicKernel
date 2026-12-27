% ORIGINAL: stands in for ClioPatria's rdfql(sparql) in test_s13semwt_rdfa (S13SEMWT). A "query" is one Prolog term
% rdf(S,P,O) and the reply is the atom true or false: whether the RDF database holds it.
:- module(sparql, [sparql_query/3]).

sparql_query(Codes, Reply, _Options) :-
    term_string(rdf(S, P, O), Codes),
    (   rdf_db:rdf(S, P, O)
    ->  Reply = true
    ;   Reply = false
    ).
