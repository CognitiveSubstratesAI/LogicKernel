% The rows of test_s13pkgload_swipl.jl: each foreign or Prolog library of packages/ is loaded once with use_module and
% one exported predicate of it is called. One program on both sides; files are written in the working directory.
% library(http/websocket): websocket.pl is not vendored, so its row loads the foreign half. No snowball in packages/.
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(F, _), R0 = ex(F)),
    copy_term(R0, R),
    numbervars(R, 0, _),
    format(atom(Line), "~W", [R, [quoted(true), numbervars(true)]]).

t(t01, L) :- r((use_module(library(json)), atom_json_term('[1,2]', T, [])), T, L).
t(t02, L) :- r((use_module(library(zlib)), gz(X)), X, L).
t(t03, L) :- r((use_module(library(isub)), isub(abc, abd, D, [])), D, L).
t(t04, L) :- r((use_module(library(porter_stem)), porter_stem(walking, S)), S, L).
t(t05, L) :- r((use_module(library(double_metaphone)), double_metaphone(smith, M)), M, L).
t(t06, L) :- r((use_module(library(protobufs)), protobuf_message(protobuf([unsigned(1, 5)]), C)), C, L).
t(t07, L) :- r((use_module(library(table)), compare_strings(exact, abc, abd, C)), C, L).
t(t08, L) :- r((use_module(library(archive)), archive_entries_of('lk_s13pkg.zip', Es)), Es, L).
t(t09, L) :- r((use_module(library(pcre)), re_match("a+b", "xaaab")), matched, L).
t(t10, L) :- r((use_module(library(redis)), redis_server(lk_s13pkg, localhost:6379, [])), declared, L).
t(t11, L) :- r((use_module(library(inclpr)), standard_domain(D)), D, L).
t(t12, L) :- r((use_module(library(http/http_stream)), chunked(B)), B, L).
t(t13, L) :- r((websocket:use_foreign_library(foreign(websocket)), ws(B)), B, L).

% write a gzip file and read it back
gz(Text) :-
    setup_call_cleanup(gzopen('lk_s13pkg.gz', write, W), write(W, hello), close(W)),
    setup_call_cleanup(gzopen('lk_s13pkg.gz', read, S), read_string(S, _, Text), close(S)).

% write a zip with one entry and read the entry names back
archive_entries_of(File, Names) :-
    setup_call_cleanup(
        archive_open(File, write, W, [format(zip)]),
        ( archive_next_header(W, 'a.txt'),
          setup_call_cleanup(archive_open_entry(W, E), write(E, hi), close(E)) ),
        archive_close(W)),
    setup_call_cleanup(archive_open(File, read, A, []), names(A, Names), archive_close(A)).
names(A, L) :-
    ( archive_next_header(A, N) -> L = [N|T], names(A, T) ; L = [] ).

% the bytes of one chunked message
chunked(Bytes) :-
    open(lk_s13pkg_chunked, write, P, [type(binary)]),
    http_chunked_open(P, C, []),
    write(C, hello),
    close(C),
    close(P),
    file_bytes(lk_s13pkg_chunked, Bytes).

% the bytes of one websocket frame holding the text "hi", unmasked (server side)
ws(Bytes) :-
    open(lk_s13pkg_ws, write, P, [type(binary)]),
    websocket:ws_open(P, W, [mode(server), close_parent(false)]),
    websocket:ws_start_message(W, 1, 0),
    write(W, hi),
    websocket:ws_send(W),
    close(W),
    close(P),
    file_bytes(lk_s13pkg_ws, Bytes).

file_bytes(File, Bytes) :-
    setup_call_cleanup(open(File, read, S, [type(binary)]), read_bytes(S, Bytes), close(S)).
read_bytes(S, L) :- get_byte(S, B), ( B == -1 -> L = [] ; L = [B|T], read_bytes(S, T) ).
