% ORIGINAL: the program of test_s13ssl12_wb.jl: library(ssl) through its registered predicates, and TLS between a
% client and a server over a loopback socket pair. Run by swipl 10.1.20 with its ssl4pl.so for the .out:
%   swipl -q -f none -F none -p foreign=$B -p library=$P -g main -t halt test_s13ssl12_swipl.pl DIR
% where B = build/packages/ssl and P = packages/ssl of swipl-devel. DIR holds the files test_s13ssl12_wb.jl makes
% with openssl: ca.crt, other.crt (an unrelated CA), leaf.crt, leaf.key, leaf.pub, ca.crl; and, of leaf.key too, ip.crt
% (made for 127.0.0.1) and odd.crt (a SAN with a zero byte, a CRL distribution point relative to the issuer). No row
% depends on the key material itself. Rows t19 and up: the ssl4pl.c of 10.1.21 (packages-ssl f855d2b) compiled and run in
% swipl 10.1.20, which gives t01-t18 as before.
:- use_module(library(socket)).
:- use_module(library(ssl)).
:- discontiguous t/3.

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

% one connection: the server gets the certificate Crt and the options SOpts, the client COpts; Body as in session/5
serve2(D, Crt, SOpts, In-Out, Main) :-
    catch(( path(D, Crt, CF), path(D, 'leaf.key', KF),
            ssl_context(server, Ctx, [certificate_file(CF), key_file(KF)|SOpts]),
            ssl_negotiate(Ctx, In, Out, SI, SO),
            read_term(SI, T, []),
            format(SO, '~q.~n', [pong(T)]),
            flush_output(SO),
            read_term(SI, End, []),
            R = got(T, End),
            quiet_close(SO),
            quiet_close(SI)
          ),
          Ball,                                  % any ball: a hook's ball left pending must end the row, not hang it
          ( Ball = error(F, _) -> R = ex(F) ; R = ball(Ball) )),
    quiet_close(Out),
    quiet_close(In),
    thread_send_message(Main, server(R)).
session2(D, Crt, SOpts, COpts, Body, Client-Server) :-
    path(D, 'ca.crt', File),
    ssl_context(client, Ctx, [cacerts([file(File)])|COpts]),
    session3(D, Crt, SOpts, Ctx, Body, Client-Server).
session3(D, Crt, SOpts, Ctx, Body, Client-Server) :-
    pair(S, In-Out),
    thread_self(Me),
    thread_create(serve2(D, Crt, SOpts, S, Me), Id, []),
    catch(( ssl_negotiate(Ctx, In, Out, SI, SO),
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

serial(_, SI, SO, serial(N)) :-
    ssl_peer_certificate(SI, Cert),
    certificate_field(Cert, serial(N)),
    ping(_, SI, SO, _).
protocol(_, SI, SO, protocols(Ps)) :-
    ssl_session(SI, Session),
    findall(P, member(alpn_protocol(P), Session), Ps),
    ping(_, SI, SO, _).

% the hooks; what they see is kept as seen/1
:- dynamic seen/1.
:- dynamic user:message_hook/3.
:- multifile user:message_hook/3.
user:message_hook(Term, error, _) :- Term = hook_ball(_), assertz(seen(printed(Term))).
seen(L) :- findall(X, retract(seen(X)), L).
accept(_, _, _, _, Error) :- assertz(seen(Error)).
sni_none(_, Host, _) :- assertz(seen(Host)), fail.
sni_throw(_, _, _) :- throw(hook_ball(sni)).
sni_other(D, Crt, _, Host, Ctx) :-
    assertz(seen(Host)), path(D, Crt, CF), path(D, 'leaf.key', KF),
    ssl_context(server, Ctx, [certificate_file(CF), key_file(KF)]).
sni_alpn(D, Crt, Hook, _, Host, Ctx) :-
    assertz(seen(Host)), path(D, Crt, CF), path(D, 'leaf.key', KF),
    ssl_context(server, Ctx, [certificate_file(CF), key_file(KF), alpn_protocol_hook(Hook)]).
seen_list(Ps) :- ( ground(Ps) -> assertz(seen(Ps)) ; assertz(seen(partial)) ).
alpn_pick(P, Ctx, Ps, Ctx, P) :- seen_list(Ps).
% the text of the client's error depends on the version of libssl: its code only
code(ex(ssl_error(C, _, _, _))-S, C-S).
alpn_throw(_, _, _, _) :- throw(hook_ball(alpn)).
alpn_other(D, Crt, P, _, Ps, Ctx, P) :- seen_list(Ps), sni_other(D, Crt, _, other, Ctx).

% an IP address is checked as such, and is not sent as the server's name
t(t19, D, L) :- r(( session2(D, 'ip.crt', [sni_hook(sni_none)], [host('127.0.0.1')], ping, R), seen(H) ), R-H, L).
t(t20, D, L) :- r(( session2(D, 'leaf.crt', [sni_hook(sni_none)], [host(localhost)], ping, R), seen(H) ), R-H, L).
t(t21, D, L) :- r(session2(D, 'leaf.crt', [], [host('127.0.0.1')], ping, C-_), C, L).
% a client without host(Host)
t(t22, D, L) :- r(session2(D, 'leaf.crt', [], [], ping, C-_), C, L).
t(t23, D, L) :- r(( session2(D, 'leaf.crt', [], [cert_verify_hook(accept)], ping, R), seen(E) ), R-E, L).
t(t24, D, L) :- r(( session2(D, 'leaf.crt', [], [host(localhost), cert_verify_hook(accept)], ping, R), seen(E) ), R-E, L).
t(t25, D, L) :- r(session2(D, 'leaf.crt', [], [peer_cert(false)], ping, R), R, L).
% the hooks that select a configuration
t(t26, D, L) :- r(( session2(D, 'leaf.crt', [sni_hook(sni_throw)], [host(localhost)], ping, R), seen(E) ), R-E, L).
t(t27, D, L) :- r(( session2(D, 'ip.crt', [sni_hook(sni_other(D, 'leaf.crt'))], [host(localhost)], serial, R), seen(E) ), R-E, L).
t(t28, D, L) :-
    r(( session2(D, 'leaf.crt', [alpn_protocol_hook(alpn_pick(bc))], [host(localhost), alpn_protocols([a, bc, d])], protocol, R),
        seen(E) ), R-E, L).
t(t29, D, L) :-
    r(( session2(D, 'leaf.crt', [alpn_protocol_hook(alpn_throw)], [host(localhost), alpn_protocols([a])], protocol, R),
        code(R, R1), seen(E) ), R1-E, L).
t(t30, D, L) :-
    r(( session2(D, 'ip.crt', [alpn_protocol_hook(alpn_other(D, 'leaf.crt', a))], [host(localhost), alpn_protocols([a])],
                 serial, R), seen(E) ), R-E, L).
t(t31, D, L) :-
    r(( session2(D, 'ip.crt', [sni_hook(sni_other(D, 'leaf.crt')), alpn_protocol_hook(alpn_pick(b))],
                 [host(localhost), alpn_protocols([a, b])], serial, R), seen(E) ), R-E, L).
t(t32, D, L) :-
    r(session2(D, 'leaf.crt', [alpn_protocols([x, bc])], [host(localhost), alpn_protocols([a, bc])], protocol, R), R, L).
% a copied context keeps the protocols
t(t33, D, L) :-
    r(( path(D, 'ca.crt', File),
        ssl_context(client, C, [cacerts([file(File)]), host(localhost), alpn_protocols([a, bc])]),
        ssl:ssl_copy_context(C, C2),
        session3(D, 'leaf.crt', [alpn_protocols([bc])], C2, protocol, R) ), R, L).
% two connections of one context have each their own certificate
t(t34, D, L) :-
    r(( path(D, 'ca.crt', File),
        ssl_context(client, C, [cacerts([file(File)]), host(localhost), cert_verify_hook(accept)]),
        session3(D, 'leaf.crt', [], C, serial, R1), session3(D, 'ip.crt', [], C, serial, R2), seen(_) ), R1/R2, L).
% option values
t(t35, _, L) :- r(ssl_context(client, _, [alpn_protocols([''])]), yes, L).
t(t36, _, L) :- length(Cs, 256), maplist(=(0'a), Cs), atom_codes(A, Cs),
    r(ssl_context(client, _, [alpn_protocols([A])]), yes, L0), ( L0 == yes -> L = L0 ; atom_length(L0, N), atom_number(L, N) ).
t(t37, _, L) :- length(Cs, 255), maplist(=(0'a), Cs), atom_codes(A, Cs), r(ssl_context(client, _, [alpn_protocols([a, A])]), yes, L).
t(t38, D, L) :- r(( path(D, 'leaf.crt', F), ssl_context(client, _, [crl([F])]) ), yes, L).
t(t39, D, L) :- r(( path(D, 'ca.crl', F), ssl_context(client, C, [crl([F])]), ssl:ssl_copy_context(C, _) ), yes, L).
t(t40, D, L) :- r(( path(D, 'ca.crl', F), ssl_context(client, _, [crl([F|x])]) ), yes, L).
t(t41, _, L) :- r(ssl_context(client, _, [crl([no_such_file])]), yes, L).
% a chain that does not verify fails, and nothing is printed
t(t42, D, L) :- r(( cert(D, 'leaf.crt', C), cert(D, 'ca.crt', CA), verify_certificate(C, [], [CA]) ), yes, L).
t(t43, D, L) :- r(( cert(D, 'leaf.crt', C), cert(D, 'other.crt', CA), verify_certificate(C, [], [CA]) ), yes, L).
% the data streams must be unbound
t(t44, D, L) :-
    r(( pair(S, In-Out), thread_self(Me), thread_create(serve2(D, 'leaf.crt', [], S, Me), Id, []),
        path(D, 'ca.crt', File), ssl_context(client, C, [cacerts([file(File)]), host(localhost)]),
        catch(ssl:ssl_negotiate(C, In, Out, x, _), error(F, _), true),
        thread_get_message(server(R)), thread_join(Id, _), quiet_close(Out), quiet_close(In) ), F-R, L).
% the whole text of a name, and full names of distribution points only
t(t45, D, L) :- r(( cert(D, 'odd.crt', C), certificate_field(C, sans([A])), certificate_field(C, crls(P)),
                    atom_codes(A, S) ), S/P, L).
t(t46, D, L) :-
    r(( session2(D, 'ip.crt', [sni_hook(sni_alpn(D, 'ip.crt', alpn_other(D, 'leaf.crt', b)))],
                 [host(localhost), alpn_protocols([a, b])], serial, R), seen(E) ), R-E, L).
% the protocol the hook gives is not one of the client's; the hook gives none
t(t47, D, L) :-
    r(( session2(D, 'leaf.crt', [alpn_protocol_hook(alpn_pick(z))], [host(localhost), alpn_protocols([a])], ping, R),
        code(R, R1), seen(E) ), R1-E, L).

% the server asks for the client's certificate; a server has no host to check it against
t(t48, D, L) :-
    r(( path(D, 'ca.crt', CA), path(D, 'leaf.crt', C), path(D, 'leaf.key', K),
        session2(D, 'leaf.crt', [peer_cert(true), cacerts([file(CA)])],
                 [host(localhost), certificate_file(C), key_file(K)], serial, R) ), R, L).
% a bound input stream argument: the input wire stream is not left locked, so another thread can read it
t(t49, D, L) :-
    r(( pair(S, In-Out), thread_self(Me), thread_create(serve2(D, 'leaf.crt', [], S, Me), Id, []),
        path(D, 'ca.crt', File), ssl_context(client, C, [cacerts([file(File)]), host(localhost)]),
        catch(ssl:ssl_negotiate(C, In, Out, foo, _), error(F, _), true),
        thread_get_message(server(_)), thread_join(Id, _),
        thread_create(( catch(peek_byte(In, _), _, true), thread_send_message(Me, read) ), _, [detached(true)]),
        ( thread_get_message(Me, read, [timeout(10)]) -> W = returned ; W = blocked ),
        quiet_close(Out), quiet_close(In) ), F-W, L).

main :-
    current_prolog_flag(argv, [D]),
    forall(( between(1, 49, I), format(atom(N), 't~|~`0t~d~2+', [I]) ),
           (   ( t(N, D, L) -> format("~w ~w~n", [N, L]) ; format("~w NOROW~n", [N]) ),
               flush_output
           )).
