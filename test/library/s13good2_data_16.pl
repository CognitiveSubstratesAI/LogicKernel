% S13GOOD3 rows 16: the HTTP server side of the package, asked through library(http/http_open) against an own server.
:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_open)).
:- use_module(library(http/http_client)).
:- use_module(library(http/http_parameters)).
:- use_module(library(http/http_header)).
:- use_module(library(http/http_session)).
:- use_module(library(http/http_cors)).
:- use_module(library(http/http_files)).
:- use_module(library(http/http_server_files)).
:- use_module(library(http/http_authenticate)).
:- use_module(library(http/http_wrapper)).
:- use_module(library(http/http_cookie)).
:- s13g2_use(socket).
:- s13g2_use(readutil).
:- s13g2_use(lists).
:- s13g2_use(option).
:- s13g2_use(sgml).
:- discontiguous row/1, row/2.

:- dynamic port/1, dir/1.

:- http_handler(root(hello), hello, []).
:- http_handler(root(params), params, []).
:- http_handler(root(form), form, [method(post)]).
:- http_handler(root(echo), echo, [methods([post,put,patch])]).
:- http_handler(root(del), del, [method(delete)]).
:- http_handler(root(moved), moved, []).
:- http_handler(root(seeother), seeother, []).
:- http_handler(root(boom), boom, []).
:- http_handler(root(failing), failing, []).
:- http_handler(root(forbidden), forbidden, []).
:- http_handler(root(req), req, []).
:- http_handler(root(chunked), chunked, [chunked]).
:- http_handler(root(headers), headers, []).
:- http_handler(root(secret), secret, []).
:- http_handler(root(sess), sess, []).
:- http_handler(root(cors), cors, [methods([get,options])]).
:- http_handler(root(pre), pre, [prefix]).
:- http_handler(root(files), files, [prefix]).
:- http_handler(root(dir), serve_files_in_directory(web), [prefix]).
:- http_handler(root(status), status, []).
:- multifile user:file_search_path/2.
:- dynamic user:file_search_path/2.

hello(_) :- format("Content-type: text/plain~n~nhello").
params(R) :-
    http_parameters(R, [n(N, [integer, default(1)]), s(S, [optional(true)]), l(L, [list(atom)])]),
    ( var(S) -> S = none ; true ),
    format("Content-type: text/plain~n~n~q", [N-S-L]).
form(R) :- http_read_data(R, D, []), format("Content-type: text/plain~n~n~q", [D]).
echo(R) :-
    memberchk(method(M), R), http_read_data(R, D, [to(atom)]), format("Content-type: text/plain~n~n~w ~w", [M, D]).
del(_) :- format("Content-type: text/plain~n~ngone").
moved(R) :- http_redirect(moved, location_by_id(hello), R).
seeother(R) :- http_redirect(see_other, root(hello), R).
boom(_) :- throw(boom).
failing(_) :- fail.
forbidden(R) :- memberchk(path(P), R), throw(http_reply(forbidden(P))).
req(R) :-
    memberchk(method(M), R), memberchk(path(P), R),
    ( memberchk(search(Q), R) -> true ; Q = [] ),
    ( memberchk(x_s13(X), R) -> true ; X = none ),
    format("Content-type: text/plain~n~n~q", [M-P-Q-X]).
chunked(_) :- format("Content-type: text/plain~n~n"), forall(between(1, 200, I), format("~w,", [I])).
headers(_) :- format("X-S13: one~nContent-type: text/plain; charset=UTF-8~n~nh\u00e9").
secret(R) :-
    ( memberchk(authorization(A), R), http_authorization_data(A, basic(U, Pw)), atom_codes(P, Pw), U == u, P == pw
    -> format("Content-type: text/plain~n~nin")
    ;  throw(http_reply(authorise(basic(s13)))) ).
sess(R) :-
    http_parameters(R, [op(Op, [default(count)])]),
    ( Op == count -> ( retract_s(C0) -> true ; C0 = 0 ), C is C0+1, http_session_assert(c(C))
    ; Op == add -> http_session_asserta(d(x)), C = added
    ; Op == data -> findall(D, http_session_data(D), C)
    ; Op == id -> ( http_session_id(I), atom(I) -> C = atom ; C = no )
    ; Op == in -> ( http_in_session(_) -> C = yes ; C = no )
    ; Op == clear -> http_session_retractall(_), C = cleared
    ; Op == cookie -> http_session_cookie(Ck), atom_length(Ck, N), N > 0, C = cookie
    ; Op == opt -> findall(O, (http_session_option(O), functor(O, F, _), F == timeout), C)
    ; C = unknown ),
    format("Content-type: text/plain~n~n~q", [C]).
retract_s(C) :- http_session_retract(c(C)).
cors(R) :-
    ( memberchk(method(options), R) -> cors_enable(R, [methods([get,post])]), format("Content-type: text/plain~n~n")
    ; cors_enable, format("Content-type: text/plain~n~nc") ).
pre(R) :- ( memberchk(path_info(I), R) -> true ; I = none ), format("Content-type: text/plain~n~n~w", [I]).
files(R) :- dir(D), http_reply_from_files(D, [], R).
status(R) :-
    http_parameters(R, [c(C, [])]),
    ( C == ok -> throw(http_reply(bytes('text/plain', "raw")))
    ; C == nf -> throw(http_reply(not_found(x)))
    ; C == nm -> throw(http_reply(not_modified))
    ; C == created -> throw(http_reply(created('/x')))
    ; C == nc -> throw(http_reply(no_content))
    ; C == bad -> throw(http_reply(bad_request(oops)))
    ; C == unavail -> throw(http_reply(resource_error(oops)))
    ; C == method -> throw(http_reply(method_not_allowed(get, '/status')))
    ; C == conflict -> throw(http_reply(conflict("c")))
    ; C == html -> reply_html_page(title(t), p(hi))
    ; C == json -> format("Content-type: application/json~n~n{\"a\":1}")
    ; C == status -> format("Status: 201~nContent-type: text/plain~n~nmade") ).

setup :-
    tmp_file(s13web, D), make_directory(D), atomic_list_concat([D, '/a.txt'], F),
    setup_call_cleanup(open(F, write, S), write(S, 'file a'), close(S)),
    atomic_list_concat([D, '/b.html'], F2),
    setup_call_cleanup(open(F2, write, S2), write(S2, '<p>b</p>'), close(S2)),
    assertz(dir(D)), assertz(user:file_search_path(web, D)),
    http_server(http_dispatch, [port(localhost:P), workers(3), silent(true)]), assertz(port(P)).
:- initialization(setup, now).

url(Path, U) :- port(P), format(atom(U), "http://localhost:~w~w", [P, Path]).
g(Path, Body) :- g(Path, Body, []).
g(Path, Body, Opts) :- url(Path, U), catch(setup_call_cleanup(http_open(U, S, Opts), read_string(S, _, Body), close(S)), error(E, _), short(E, Body)).
short(E, F-K) :- E =.. [F, K|_].
st(Path, R) :- st(Path, R, []).
st(Path, C-B, Opts) :- g(Path, B0, [status_code(C)|Opts]), ( C == 200 -> B = B0 ; integer(C) -> B = x ; B = B0 ).
hd(Path, H, V) :- url(Path, U), F =.. [H, V], setup_call_cleanup(http_open(U, S, [header(H, V), status_code(_)]), read_string(S, _, _), close(S)).

row(g('/hello', B), B).
row(g('/hello', B, [method(head)]), B).
row((g('/hello', _, [header(content_type, T), size(Z)])), T-Z).
row(g('/params', B), B).
row(g('/params?n=5&s=a%20b&l=x&l=y', B), B).
row(st('/params?n=abc', R), R).
row(g('/form', B, [post(form([a=1, b='x y&z']))]), B).
row(g('/form', B, [post(form_data([a=1, b='two words']))]), B).
row(st('/form', R), R).
row(g('/echo', B, [post(string('text/plain', "abc"))]), B).
row(g('/echo', B, [post(codes([0'x, 0'y]))]), B).
row(g('/echo', B, [post(atom(hi))]), B).
row(g('/echo', B, [post(atom('text/plain', 'h\u00e9'))]), B).
row(g('/echo', B, [method(put), post(string(q))]), B).
row(g('/echo', B, [method(patch), post(string(r))]), B).
row((url('/echo', U), http_put(U, string('text/plain', "p"), B, [])), B).
row((url('/echo', U), http_patch(U, string('text/plain', "p"), B, [])), B).
row((url('/del', U), http_delete(U, B, [])), B).
row((url('/hello', U), http_get(U, B, [])), B).
row((url('/echo', U), http_post(U, form([k=v]), B, [])), B).
row(g('/moved', B), B).
row(g('/seeother', B), B).
row(st('/moved', R), R).
row((url('/moved', U), catch(http_open(U, S, [redirect(false), status_code(C)]), E, true), ( nonvar(S) -> close(S) ; true )), C).
row(st('/boom', R), R).
row(st('/failing', R), R).
row(st('/forbidden', R), R).
row(st('/nothing', R), R).
row(g('/nothing', B), B).
row(g('/req', B), B).
row(g('/req?a=1&b=%2F', B), B).
row(g('/req', B, [request_header('X-S13'='v w')]), B).
row(g('/req', B, [method(options)]), B).
row((g('/chunked', B), string_length(B, N)), N).
row((url('/chunked', U), http_open(U, S, [header(transfer_encoding, T)]), close(S)), T).
row(g('/headers', B), B).
row(g('/headers', _, [header(x_s13, V)]), V).
row(st('/secret', R), R).
row(g('/secret', B, [authorization(basic(u, pw))]), B).
row(st('/secret', R, [authorization(basic(u, no))]), R).
row(g('/secret', B, [authorization(basic(x, y))]), B).
row(g('/pre', B), B).
row(g('/pre/a/b', B), B).
row(g('/files/a.txt', B), B).
row(st('/files/missing', R), R).
row(st('/files/../a.txt', R), R).
row(g('/files/b.html', _, [header(content_type, T)]), T).
row(g('/dir/a.txt', B), B).
row(st('/dir/none', R), R).
row(g('/cors', B, [header(access_control_allow_origin, H)]), H-B).
row(g('/cors', _, [method(options), header(access_control_allow_methods, M)]), M).
row(st('/status?c=ok', R), R).
row(st('/status?c=nf', R), R).
row(st('/status?c=nm', R), R).
row(st('/status?c=created', R), R).
row(st('/status?c=nc', R), R).
row(st('/status?c=bad', R), R).
row(st('/status?c=unavail', R), R).
row(st('/status?c=method', R), R).
row(st('/status?c=conflict', R), R).
row(g('/status?c=status', B, [status_code(C)]), C-B).
row((g('/status?c=json', B)), B).
row(g('/status?c=html', _, [header(content_type, T)]), T).
row(st('/status', R), R).

row((http_current_handler(P, user:hello), true), P).
row((http_current_handler(P, user:echo, O), memberchk(methods(M), O)), P-M).
row((http_delete_handler(path('/nothing'))), x).
row(se(count, B), B).
row(se(id, B), B).
row(se(in, B), B).
row(se(add, B), B).
row(se(opt, B), B).
row(se2([count, count, count], L), L).
row(se2([add, data, clear, data], L), L).
row(se2([count, cookie, count], L), L).
row((http_set_session_options([timeout(600)]), findall(T, http_session_option(timeout(T)), Ts)), Ts).

se(Op, B) :- se2([Op], [B]).
se2(Ops, Bs) :- http_cookie_jar(Ops, Bs).
http_cookie_jar(Ops, Bs) :- cookie_remove_all, maplist_(Ops, Bs).
maplist_([], []).
maplist_([Op|Ops], [B|Bs]) :- atomic_list_concat(['/sess?op=', Op], P), g(P, B, [client(x)]), maplist_(Ops, Bs).
cookie_remove_all :- cookie_remove_all_clients.
