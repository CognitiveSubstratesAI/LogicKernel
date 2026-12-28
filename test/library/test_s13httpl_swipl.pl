% The rows of test_s13httpl_swipl.jl: t(Name, Line), one answer line per row. The socket-free libraries of packages/http
% (html_write, http_path, http_header, http_parameters) and packages/json's http_json, of the pin.
:- use_module(library(http/html_write)).
:- use_module(library(http/http_path)).
:- use_module(library(http/http_header)).
:- use_module(library(http/http_parameters)).
:- use_module(library(http/http_json)).

line(Goal, T, L) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(string(S), "~W", [R2, [quoted(true), numbervars(true)]]),
    atom_string(L, S).

written(Goal, L) :-
    line(with_output_to(string(S), Goal), S, L).

html_text(Spec) :- phrase(html(Spec), Tokens), print_html(Tokens).

header(Text, T) :- setup_call_cleanup(open_string(Text, In), http_read_header(In, T), close(In)).
reply_header(Text, T) :- setup_call_cleanup(open_string(Text, In), http_read_reply_header(In, T), close(In)).

params(Search, Decl) :- http_parameters([method(get), search(Search)], Decl).

json_request(Text, Type, T, Options) :-
    string_length(Text, Len),
    setup_call_cleanup(
        open_string(Text, In),
        http_read_json([method(post), content_type(Type), content_length(Len), input(In)], T, Options),
        close(In)).

t(t01, L) :- written(html_text(p(class(x), 'a<b & "c"')), L).
t(t02, L) :- written(html_text(ul(id(u), [li(one), li(2), li(3.5)])), L).
t(t03, L) :- written(html_text([br([]), img([src('a b.png'), alt('<"\'>')])]), L).
t(t04, L) :- written(html_text(div([class([a, b]), 'data-x'(y)], "text")), L).
t(t05, L) :- written(html_text([\['<raw>'], &(nbsp), &(169)]), L).
t(t06, L) :- written(html_text('~w and ~q'-[x, 'Y']), L).
t(t07, L) :- written(html_text(p(_)), L).
t(t08, L) :- written(html_text(a(href(encode('x y&z')), go)), L).
t(t09, L) :- written(html_text(html([head(title('T')), body(p(b))])), L).
t(t10, L) :- line(phrase(html(em(hi)), Tokens), Tokens, L).

t(t11, L) :- line(http_absolute_location('/a/b', P, []), P, L).
t(t12, L) :- line(http_absolute_location(root('x/y'), P, []), P, L).
t(t13, L) :- line(http_absolute_location(root(.), P, []), P, L).
t(t14, L) :- line(http_absolute_location(c, P, [relative_to('/a/b')]), P, L).
t(t15, L) :- line(http_absolute_location(no_such_alias_s13(x), P, []), P, L).
t(t16, L) :- line(( assertz(http:location(s13dir, root(s13), [])), http_absolute_location(s13dir('f.js'), P, []) ), P, L).

t(t17, L) :- line(http_parse_header_value(content_type, 'text/html; charset=UTF-8', V), V, L).
% 10.1.21; the installed swipl is 10.1.20 and answers ex(syntax_error(illegal_number)) (packages/http 2787f91)
t(t18, L) :- line(http_parse_header_value(content_length, ' 42 ', V), V, L).
t(t19, L) :- line(http_parse_header_value(cache_control, 'max-age=10, public', V), V, L).
t(t20, L) :- line(http_parse_header_value(cookie, 'a=1; b="two"', V), V, L).
t(t21, L) :- line(http_parse_header_value(accept, 'text/html, application/xml;q=0.9, */*;q=0.8', V), V, L).
t(t22, L) :- line(header("Host: example.org:8080\r\nContent-Type: text/plain\r\nX-Some-Thing: v w\r\n\r\n", H), H, L).
t(t23, L) :- line(( reply_header("HTTP/1.1 404 Not Found\r\nContent-Length: 3\r\n\r\nabc", H0), selectchk(input(_), H0, H) ), H, L).
t(t24, L) :- line(http_timestamp(0, S), S, L).

t(t25, L) :- line(params([a='1', b=foo], [a(A, [integer]), b(B, [atom])]), A-B, L).
t(t26, L) :- line(params([], [a(A, [default(7), integer])]), A, L).
t(t27, L) :- line(params([], [a(A, [optional(true)])]), A, L).
t(t28, L) :- line(params([t=x, t=y], [t(Ts, [list(atom)])]), Ts, L).
t(t29, L) :- line(params([], [a(A, [])]), A, L).
t(t30, L) :- line(params([a=x], [a(A, [integer])]), A, L).
t(t31, L) :- line(params([c=blue], [c(C, [oneof([red, green])])]), C, L).
t(t32, L) :- line(params([n='9'], [n(N, [between(1, 5)])]), N, L).
t(t33, L) :- line(params([f=on, s='s t'], [f(F, [boolean]), s(S, [string])]), F-S, L).

t(t34, L) :- written(reply_json(json([a=1, b=[x, @(true), @(null)]])), L).
t(t35, L) :- written(reply_json_dict(_{k: "v", n: 2.5}), L).
t(t36, L) :- written(reply_json(json([a=1]), [status(201), width(0)]), L).
t(t37, L) :- line(json_request("{\"a\": [1, \"two\"]}", 'application/json', T, []), T, L).
t(t38, L) :- line(json_request("{\"a\": null}", 'application/json; charset=UTF-8', T, [json_object(dict)]), T, L).
t(t39, L) :- line(json_request("x", 'text/plain', T, []), T, L).
t(t40, L) :- line(is_json_content_type('application/json; charset=utf-8'), x, L).
