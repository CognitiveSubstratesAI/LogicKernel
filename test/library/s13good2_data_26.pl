% S13GOOD5 rows 26: paxos in one process, http_openid without a provider, pengines over HTTP on a port of the machine.
:- s13g2_use(paxos).
:- s13g2_use('http/http_openid').
:- s13g2_use('http/thread_httpd').
:- s13g2_use('http/http_dispatch').
:- s13g2_use('http/html_write').
:- s13g2_use(pengines).
:- s13g2_use(lists).
:- discontiguous row/1, row/2.

px :- ( nb_current(s13px, on) -> true ; paxos_initialize([]), nb_setval(s13px, on) ).

% the server of the rows, started while the file loads: a server started inside a row would inherit the row's output stream
:- dynamic srv_url/1.
srv(URL) :- srv_url(URL).
:- http_server(http_dispatch, [port(localhost:P)]), format(atom(URL), 'http://localhost:~w', [P]), retractall(srv_url(_)), assertz(srv_url(URL)).

req([host('example.org'), port(8080), path('/a/b'), request_uri('/a/b?x=1'), protocol(http), search([x='1'])]).
page(URL, H) :- openid_login_form(URL, [], H, []).

rpc(Goal, Opts, L) :- srv(URL), findall(Goal, pengine_rpc(URL, Goal, Opts), L).

row((px, paxos_set(k(a)))).
row((px, paxos_get(k(V))), V).
row((px, paxos_property(quorum(Q))), Q).

row((req(R), openid_current_url(R, U)), U).
row((req(R), openid_current_host(R, H, P)), H-P).
row((openid_logged_in(U)), U).
row((phrase(openid_login_form('/ret', []), T), print_html(T)), ok).
row((openid_server(Login, OpenID, Server)), Login-OpenID-Server).

row(rpc(member(X, [a,b,c]), [], L), L).
row(rpc(between(1, 5, X), [chunk(2)], L), L).
row(rpc(X = 1, [src_text("y(2).")], L), L).
row(rpc(y(X), [src_list([y(1), y(2)])], L), L).
row(rpc(atom_length(hello, N), [], L), L).
row(rpc(fail, [], L), L).
row(rpc(throw(oops), [], L), L).
row(catch(rpc(no_such_predicate_of_the_rows(X), [], L), error(existence_error(K, _:PI), _), R = K-PI), R).   % the pengine's module is random
row(rpc(shell(ls), [], L), L).
row(rpc(writeln(out), [], L), L).
row((srv(URL), pengine_create([server(URL), id(Id), ask(member(X, [p,q]))]), pengine_event_loop(ev, []), findall(E, seen(E), Es)), Es).
:- dynamic seen/1.
ev(Event) :- functor(Event, N, A), assertz(seen(N/A)), ( Event = success(Id, _, More), More == true -> pengine_next(Id, []) ; true ).
