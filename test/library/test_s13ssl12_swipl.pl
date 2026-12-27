% ORIGINAL: the program of test_s13ssl12_wb.jl: library(ssl) through its registered predicates, and TLS between a
% client and a server over a loopback socket pair. Run by swipl 10.1.20 with its ssl4pl.so for the .out:
%   swipl -q -f none -F none -p foreign=$B -p library=$P -g main -t halt test_s13ssl12_swipl.pl DIR
% where B = build/packages/ssl and P = packages/ssl of swipl-devel. DIR holds the files test_s13ssl12_wb.jl makes
% with openssl: ca.crt, other.crt (an unrelated CA), leaf.crt, leaf.key, leaf.pub, ca.crl. No row depends on the key
% material itself.
:- use_module(library(socket)).
:- use_module(library(ssl)).

r(Goal, Out, L) :-
    (   catch(Goal, error(F, _), true)
    ->  ( var(F) -> R = Out ; R = ex(F) )
    ;   R = failed
    ),
    format(atom(L), '~q', [R]).

path(D, F, P) :- atomic_list_concat([D, F], /, P).
with(D, F, S, Goal) :-
    path(D, F, P),
    setup_call_cleanup(open(P, read, S, [type(binary)]), Goal, close(S)).
cert(D, F, C) :- with(D, F, S, load_certificate(S, C)).

% the two ends of one loopback TCP connection
pair(SIn-SOut, CIn-COut) :-
    tcp_socket(M),
    tcp_bind(M, '127.0.0.1':P),
    tcp_listen(M, 5),
    tcp_socket(C),
    tcp_connect(C, '127.0.0.1':P),
    tcp_accept(M, S, _),
    tcp_open_socket(C, CIn, COut),
    tcp_open_socket(S, SIn, SOut),
    set_stream(CIn, timeout(20)),
    set_stream(SIn, timeout(20)),
    tcp_close_socket(M).

quiet_close(S) :- catch(close(S, [force(true)]), _, true).

server_context(D, Ctx) :-
    path(D, 'leaf.crt', Crt),
    path(D, 'leaf.key', Key),
    ssl_context(server, Ctx, [certificate_file(Crt), key_file(Key)]).
client_context(D, CA, Host, Ctx) :-
    path(D, CA, File),
    ssl_context(client, Ctx, [host(Host), cacerts([file(File)])]).

% the server answers pong(Term) to the term it reads, then reads up to the client's close_notify
serve(D, In-Out, Main) :-
    catch(( server_context(D, Ctx),
            ssl_negotiate(Ctx, In, Out, SI, SO),
            read_term(SI, T, []),
            format(SO, '~q.~n', [pong(T)]),
            flush_output(SO),
            read_term(SI, End, []),
            R = got(T, End),
            quiet_close(SO),
            quiet_close(SI)
          ),
          error(F, _),
          R = ex(F)),
    quiet_close(Out),
    quiet_close(In),
    thread_send_message(Main, server(R)).

% Body runs on the client's TLS streams; the client's TCP streams stay open until the server has answered, so the
% server can see end of file only through close_notify
session(D, CA, Host, Body, Client-Server) :-
    pair(S, In-Out),
    thread_self(Me),
    thread_create(serve(D, S, Me), Id, []),
    catch(( client_context(D, CA, Host, Ctx),
            ssl_negotiate(Ctx, In, Out, SI, SO),
            call(Body, Ctx, SI, SO, Client0),
            close(SO),
            close(SI),
            Client = Client0
          ),
          error(F, _),
          ( Client = ex(F), quiet_close(Out), quiet_close(In) )),
    thread_get_message(server(Server)),
    thread_join(Id, _),
    quiet_close(Out),
    quiet_close(In).

ping(_, SI, SO, Answer) :-
    format(SO, 'ping.~n', []),
    flush_output(SO),
    read_term(SI, Answer, []).

props(Ctx, SI, SO, Answer-props(CP, CN, Chain, Keys)) :-
    ssl_property(Ctx, close_parent(CP)),
    ssl_peer_certificate(SI, Cert),
    certificate_field(Cert, subject(Subject)),
    ( Subject = ['CN'=CN|_] -> true ; CN = none ),
    ssl_peer_certificate_chain(SI, Certs),
    length(Certs, Chain),
    ssl_session(SI, Session),
    findall(Key, ( member(P, Session), functor(P, Key, _) ), Keys),
    ping(Ctx, SI, SO, Answer).

t(t01, D, L) :- r(( cert(D, 'leaf.crt', C), certificate_field(C, subject(S)) ), S, L).
t(t02, D, L) :- r(( cert(D, 'leaf.crt', C), cert(D, 'ca.crt', CA), verify_certificate_issuer(C, CA) ), yes, L).
t(t03, D, L) :- r(( cert(D, 'leaf.crt', C), cert(D, 'ca.crt', CA), same_certificate(C, CA) ), yes, L).
t(t04, D, L) :-
    r(( cert(D, 'leaf.crt', C), with_output_to(string(W), ( current_output(O), write_certificate(O, C, []) )),
        sub_string(W, 0, _, _, "-----BEGIN") ), yes, L).
t(t05, D, L) :- r(( with(D, 'leaf.key', S, load_private_key(S, '', K)), functor(K, N, _) ), N, L).
t(t06, D, L) :- r(( with(D, 'leaf.pub', S, load_public_key(S, K)), functor(K, N, _) ), N, L).
t(t07, D, L) :- r(( with(D, 'ca.crl', S, load_crl(S, C)), C = [issuer_name(I)|_] ), I, L).
t(t08, _, L) :- r(( system_root_certificates(Cs), is_list(Cs) ), yes, L).
t(t09, D, L) :- r(( server_context(D, C), ssl_property(C, close_parent(R)) ), R, L).
t(t10, D, L) :- r(( server_context(D, C), ssl:ssl_copy_context(C, C2), ssl_property(C2, close_parent(R)) ), R, L).
t(t11, D, L) :- r(( server_context(D, C), ssl_set_options(C, C2, [close_parent(true)]), ssl_property(C2, close_parent(R)) ), R, L).
t(t12, D, L) :- r(( path(D, 'leaf.crt', Crt), path(D, 'other.key', Key),
                    ssl_context(server, _, [certificate_file(Crt), key_file(Key)]) ), yes, L).
t(t13, D, L) :- r(session(D, 'ca.crt', localhost, ping, R), R, L).
t(t14, D, L) :- r(session(D, 'ca.crt', localhost, props, R), R, L).
t(t15, D, L) :- r(session(D, 'other.crt', localhost, ping, R), R, L).
t(t16, D, L) :- r(session(D, 'ca.crt', 'wrong.example', ping, R), R, L).
t(t17, _, L) :- r(( ssl_secure_ciphers(C), atom(C) ), yes, L).
t(t18, _, L) :- r(ssl:ssl_debug(0), yes, L).

main :-
    current_prolog_flag(argv, [D]),
    forall(( between(1, 18, I), format(atom(N), 't~|~`0t~d~2+', [I]) ),
           (   ( t(N, D, L) -> format("~w ~w~n", [N, L]) ; format("~w NOROW~n", [N]) ),
               flush_output
           )).
