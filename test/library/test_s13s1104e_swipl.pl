% The rows of test_s13s1104e_swipl.jl: t(Name, Line), one answer line per row. What the .pl files of packages/http, pengines,
% pldoc, sgml and clib do since swipl 11.0.4 where upstream has no test. No socket, no server.
:- use_module(library(settings)).
:- use_module(library(sgml_write)).
:- use_module(library(process)).
:- use_module(library(socket)).
:- use_module(library(http/http_wrapper)).
:- use_module(library(http/http_session)).
:- use_module(library(http/http_exception)).
:- use_module(library(http/http_open)).
:- use_module(library(pengines)).
:- use_module(library(pldoc/doc_htmlsrc)).
:- use_module(library(pldoc/doc_html)).
:- use_module(library(pldoc/doc_man)).
:- use_module(library(pldoc/doc_search)).
:- discontiguous t/2.

line(Goal, T, L) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(string(S), "~W", [R2, [quoted(true), numbervars(true)]]),
    atom_string(L, S).

:- multifile http:trusted_proxy/1.
http:trusted_proxy(ip(8,8,4,4)).

% http_peer/2 (packages-http 418f22c): the headers count when the peer is no global address or a trusted proxy
t(t01, L) :- line(http_peer([peer(ip(8,8,8,8)), x_forwarded_for('1.2.3.4')], P), P, L).
t(t02, L) :- line(http_peer([peer(ip(10,0,0,1)), x_forwarded_for('1.2.3.4, 5.6.7.8')], P), P, L).
t(t03, L) :- line(http_peer([peer(ip(8,8,4,4)), x_real_ip('1.2.3.4')], P), P, L).
t(t04, L) :- line(http_peer([peer(ip(8,8,8,8)), fastly_client_ip('1.2.3.4')], P), P, L).
t(t05, L) :- line(http_peer([x_forwarded_for('1.2.3.4,5.6.7.8 ')], P), P, L).
t(t06, L) :- line(http_peer([peer(ip(127,0,0,1))], P), P, L).
t(t07, L) :- line(http_peer([peer(ip(0x2a00,0x1450,0,0,0,0,0,1)), x_real_ip('1.2.3.4')], P), P, L).
t(t08, L) :- line(http_peer([], P), P, L).

% secure(auto) (packages-http 4727519)
attrs(Secure, Proxy, Request, Attrs) :-
    http_set_session_options([secure(Secure), proxy_enabled(Proxy)]),
    http_session:cookie_attributes(Request, Attrs).
t(t09, L) :- line(attrs(true, false, [protocol(http)], As), As, L).
t(t10, L) :- line(attrs(false, false, [protocol(https)], As), As, L).
t(t11, L) :- line(attrs(auto, false, [protocol(https)], As), As, L).
t(t12, L) :- line(attrs(auto, false, [protocol(http)], As), As, L).
t(t13, L) :- line(attrs(auto, false, [protocol(http), x_forwarded_proto(https)], As), As, L).
t(t14, L) :- line(attrs(auto, true, [protocol(http), x_forwarded_proto('HTTPS')], As), As, L).
t(t15, L) :- line(http_set_session_options([secure(maybe)]), x, L).

% renew(keep) (packages-http a455b27): the data and the settings of a session go to the new one
kept(Data-Timeout) :-
    http_session:assert_session(s1, _),
    http_session:assert_session(s2, _),
    http_session_assert(user(jan), s1),
    http_session_assert(seen(_), s1),
    http_session_assert(seen(_), s2),
    http_set_session(s1, timeout(77)),
    http_session:copy_session(s1, s2),
    findall(D, ( http_session_data(D, s2), D \= '$setting'(_) ), Data),
    http_session:get_session_option(s2, timeout(Timeout)).
t(t16, L) :- line(kept(X), X, L).

% setting http:server_error_details (packages-http 26d3ef2)
status(Details, Reply) :-
    set_setting(http:server_error_details, Details),
    map_exception_to_http_status(error(type_error(integer, secret), _), Reply0, _, _),
    (   Reply0 = server_error(error(http_internal_error(Ref), _)), atom(Ref)
    ->  Reply = hidden
    ;   Reply0 = server_error(error(F, _))
    ->  Reply = F
    ;   Reply = other(Reply0)
    ).
:- multifile user:message_hook/3.
user:message_hook(http_internal_error(_, _), error, _).
t(t17, L) :- line(status(true, R), R, L).
t(t18, L) :- line(status(false, R), R, L).

% http_open/3 with address_filter(:Filter) (packages-http c9bcd61)
any_address(_, _).
t(t19, L) :-
    line(http_open('http://localhost/', _, [unix_socket('/no/such/s13s1104e'), address_filter(any_address)]), x, L).

% session_limit and peer_limit (packages-pengines 3b360fc, 60f3bde)
client(Pengine, Peer, Status) :-
    pengines:register_client([peer(Peer)], pengine_sandbox, Pengine, Status).
limited(N, [S1, S2, S3, S4]) :-
    retractall(pengines:pengine_client(_, _, _)),
    set_setting(pengine_sandbox:peer_limit, N),
    client(p1, ip(127,0,0,1), S1),
    client(p2, ip(127,0,0,1), S2),
    client(p3, ip(10,0,0,1), S3),
    pengines:unregister_client(p1),
    client(p4, ip(127,0,0,1), S4).
t(t20, L) :- line(limited(0, Ss), Ss, L).
t(t21, L) :- line(limited(1, Ss), Ss, L).

% library(pldoc): module-qualified exports, variables in an object, old section identifiers
t(t22, L) :- line(pldoc_man:section_label('sec:tabling', S), S, L).
t(t23, L) :- line(pldoc_man:section_label(sec:tabling, S), S, L).
t(t24, L) :- line(pldoc_man:section_label(tabling, S), S, L).
t(t25, L) :- line(pldoc_man:library_section_id('/x/prolog_code.pl', S), S, L).
t(t26, L) :- line(prolog:error_message(bad_search(only_not), Ls, []), Ls, L).

% xml_write/3 (packages-sgml 92ee6a9)
xml(Dom, S) :- with_output_to(string(S), xml_write(current_output, Dom, [header(false), layout(false)])).
t(t27, L) :- line(xml(element('\u0416\u0438', ['\u00E9'=x], []), S), S, L).
t(t28, L) :- line(xml(element('a b', [], []), S), S, L).

% process_command_line/2 and ip_class/2 (packages-clib 6311d5c, 1eb5348) beyond upstream's rows
t(t29, L) :- line(process_command_line("a 'b", _), x, L).
t(t30, L) :- line(process_command_line(_, _), x, L).
t(t31, L) :- line(process_command_line(T, ['a;b', 'c*', "d"]), T, L).
t(t32, L) :- line(ip_class(ip(1,2,3), C), C, L).
