% ORIGINAL: the autoload indexes of the home tree beside swipl's (S13INDEX) — no swipl-devel counterpart.
% The Prolog half of test/library/test_s13index_swipl.jl; test_s13index_swipl.out is what swipl 11.1.0 (af9e2e7e) prints for
%   swipl -f none -g main -t halt test_s13index_swipl.pl

% The INDEX.pl files below library/ of a home tree.
index_rel('INDEX.pl').
index_rel('clp/INDEX.pl').
index_rel('dcg/INDEX.pl').
index_rel('unicode/INDEX.pl').
index_rel('lynx/INDEX.pl').
index_rel(Rel) :-
    package_dir(D),
    atomic_list_concat(['ext/', D, '/INDEX.pl'], Rel).

package_dir(archive).
package_dir(clib).
package_dir('cql/cql').
package_dir('http/http').
package_dir(json).
package_dir('json/http').
package_dir(mqi).
package_dir(nlp).
package_dir(paxos).
package_dir('PDT').
package_dir(pengines).
package_dir(pldoc).
package_dir(plunit).
package_dir(protobufs).
package_dir('protobufs/protobufs/gen_pb/google/protobuf').
package_dir('protobufs/protobufs/gen_pb/google/protobuf/compiler').
package_dir('RDF').
package_dir(redis).
package_dir('semweb/semweb').
package_dir(sgml).
package_dir(ssl).
package_dir('ssl/http').
package_dir(stomp).
package_dir(sweep).
package_dir(swipy).
package_dir(table).
package_dir('tipc/tipc').
package_dir(yaml).
package_dir(zlib).

% index_line(+Path, -Line): `Name/Arity Module File` of each entry of the index at Path.
index_line(Path, Line) :-
    setup_call_cleanup(
        open(Path, read, S),
        index_lines(S, Lines),
        close(S)),
    member(Line, Lines).

index_lines(S, Lines) :-
    read_term(S, Term, []),
    (   Term == end_of_file
    ->  Lines = []
    ;   Term = index(Head, Module, File)
    ->  functor(Head, Name, Arity),
        format(atom(Line), "~q ~q ~q", [Name/Arity, Module, File]),
        Lines = [Line|Rest],
        index_lines(S, Rest)
    ;   index_lines(S, Lines)
    ).

% What the autoloader does with the indexes: the file it would load, and two calls that load a package.
t(t01, L) :- in_library(pengine_property, 2, L).
t(t02, L) :- in_library(stomp_connect, 1, L).
t(t03, L) :- in_library(stomp_connect, 5, L).
t(t04, L) :- in_library(stomp_connection, 5, L).
t(t05, L) :- in_library(archive_open, 3, L).
t(t06, L) :- in_library(cgi_get_form, 1, L).
t(t07, L) :- in_library(json_read, 2, L).
t(t08, L) :- in_library(paxos_get, 1, L).
t(t09, L) :- in_library(load_rdf, 2, L).
t(t10, L) :- in_library(protobuf_message, 2, L).
t(t11, L) :- in_library(xml_write_canonical, 3, L).
t(t12, L) :- in_library(crypto_n_random_bytes, 2, L).
t(t13, L) :- in_library(yaml_read, 2, L).
t(t14, L) :- in_library(zopen, 3, L).
t(t15, L) :- in_library(bind, 4, L).
t(t16, L) :- in_library(dde_request, 3, L).
t(t17, L) :- result(pengine_property(no_such_pengine, alias(_)), L).
t(t18, L) :- result(stomp_connection_property(no_such_connection, _), L).
t(t19, L) :- result(bind(_, _, _, _), L).
t(t20, L) :- result(dde_request(_, _, _), L).

% the file of the library that has Name/Arity, its path from library/ on; `none` when no index has it
in_library(Name, Arity, Line) :-
    (   '$in_library'(Name, Arity, Path),
        atomic_list_concat(Parts, '/library/', Path),
        last(Parts, Tail)
    ->  format(atom(Line), "~q", [Tail])
    ;   Line = none
    ).

result(Goal, Line) :-
    (   catch(user:Goal, error(E, _), true)
    ->  (   var(E) -> Line = yes ; format(atom(Line), "~q", [E]) )
    ;   Line = no
    ).

main :-
    current_prolog_flag(home, Home),
    forall(( index_rel(Rel),
             atomic_list_concat([Home, '/library/', Rel], Path),
             index_line(Path, Line)
           ),
           format("~w\t~w~n", [Rel, Line])),
    forall(t(Name, Line), format("~w ~w~n", [Name, Line])).
