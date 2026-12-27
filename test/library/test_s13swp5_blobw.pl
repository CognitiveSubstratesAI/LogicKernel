% The rows of test_s13swp5_blobw.jl: one blob of each package type that has a `write` hook, written with print/1.
% The library is loaded in the clause, so one missing system library fails only its own row.
s13swp5_make(archive, A) :-
    use_module(library(archive)), archive_open('s13swp5.zip', write, A, [format(zip)]).
s13swp5_make(bdb_env, E) :-
    use_module(library(bdb)), make_directory('s13swp5.env'), bdb_init(E, [home('s13swp5.env'), create(true)]).
s13swp5_make(bdb, DB) :-
    use_module(library(bdb)), bdb_open('s13swp5.db', update, DB, []).
s13swp5_make(socket, S) :-
    use_module(library(socket)), tcp_socket(S).
s13swp5_make(alarm, A) :-
    use_module(library(time)), alarm(100, true, A, [install(false)]).
s13swp5_make(snapshot, S) :-
    use_module(library(semweb/rdf_db)), rdf_snapshot(S).
s13swp5_make(turtle, P) :-
    use_module(library(semweb/turtle)), turtle:create_turtle_parser(P, user_input, []).
s13swp5_make(hash_context, C) :-
    use_module(library(crypto)), crypto_context_new(C, []).
s13swp5_make(curve, C) :-
    use_module(library(crypto)), crypto_name_curve(prime256v1, C).
s13swp5_make(certificate, C) :-
    use_module(library(ssl)), open('s13swp5.crt', read, In), load_certificate(In, C), close(In).
s13swp5_make(ssl, C) :-
    use_module(library(ssl)), ssl_context(client, C, []).
s13swp5_make(python, O) :-
    use_module(library(janus)), py_call(builtins:object(), O).
s13swp5_make(yaml_emitter, E) :-
    use_module(library(yaml)), open('s13swp5.yml', write, To), yaml:yaml_emitter_create(E, To, []).

s13swp5_print(V, A) :- with_output_to(atom(A), print(V)).

s13swp5_row(Name, A) :- s13swp5_make(Name, V), s13swp5_print(V, A).
