% The rows of test_s13ccgi_swipl.jl: library(cgi)'s cgi_get_form/1 (packages/clib/cgi.c, form.c). ONE program on
% both sides. Each row sets the CGI variables it needs with setenv/2 and unsets them after. No row reads the standard
% input (the POST rows with a body are post/1, run with the input redirected).
:- use_module(library(cgi)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    line(R, Line).
e(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    line(R, Line).
line(R, Line) :-
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

set_var(N = V) :- setenv(N, V).
unset_var(N = _) :- unsetenv(N).
env(Vars, Goal) :-
    setup_call_cleanup(maplist_(set_var, Vars), Goal, maplist_(unset_var, Vars)).
maplist_(_, []).
maplist_(P, [X|Xs]) :- call(P, X), maplist_(P, Xs).

q(Query, Form) :-
    env(['REQUEST_METHOD' = 'GET', 'QUERY_STRING' = Query], cgi_get_form(Form)).
mp(Query, Form) :-
    env(['CONTENT_TYPE' = 'multipart/form-data; boundary=XX'], q(Query, Form)).

post(Line) :- r(cgi_get_form(F), F, Line).
bad(Query, Line) :- e(q(Query, F), F, Line).

t(t01, L) :- r(q('', F), F, L).
t(t02, L) :- r(q('a=1&b=hello+world', F), F, L).
t(t03, L) :- r(q('a=%41%7a&b=', F), F, L).
t(t04, L) :- r(q('a=-2.5&g=007&i=-0&c=1.', F), F, L).
t(t05, L) :- r(q('b=+5&c=%2B1&h=+', F), F, L).
t(t06, L) :- r(q('d=1e5&o=1.5e3&n=1e+5', F), F, L).
t(t07, L) :- r(q('a=1.5.2&b=12abc&j=12a&k=-', F), F, L).
t(t08, L) :- r(q('a=100000000000000000000&b=%2D0', F), F, L).
t(t09, L) :- r(q('a=- 1&b=1 &c=0x1A&d=1.0Inf', F), F, L).
t(t10, L) :- r(q('x%41=1&a&b=2', F), F, L).
t(t11, L) :- r(q('=5', F), F, L).
t(t12, L) :- r(q('a=1&&b=2', F), F, L).
t(t13, L) :- r(q('a=x=y', F), F, L).
t(t14, L) :- r(q('a', F), F, L).
t(t15, L) :- r(q('a=%41', F), F, L).
t(t16, L) :- e(q('e=-.5', F), F, L).
t(t17, L) :- e(q('f=.5', F), F, L).
t(t18, L) :- r(( q('a=%C3%A9&\xE9\=1', [a(V), P]), P =.. [N, X], atom_codes(V, C1), atom_codes(N, C2) ), C1-C2-X, L).
t(t19, L) :- r(q('a=1', [a(1)]), ok, L).
t(t20, L) :- r(q('a=1', [b(1)]), ok, L).
t(t21, L) :- r(cgi_get_form(F), F, L).
t(t22, L) :- r(env(['REQUEST_METHOD'='GET'], cgi_get_form(F)), F, L).
t(t23, L) :- r(env(['REQUEST_METHOD'='POST'], cgi_get_form(F)), F, L).
t(t24, L) :- r(env(['REQUEST_METHOD'='POST', 'CONTENT_LENGTH'='-1'], cgi_get_form(F)), F, L).
t(t25, L) :- r(env(['REQUEST_METHOD'='POST', 'CONTENT_LENGTH'='0'], cgi_get_form(F)), F, L).
t(t26, L) :- r(env(['REQUEST_METHOD'='POST', 'CONTENT_LENGTH'=abc], cgi_get_form(F)), F, L).
t(t27, L) :- r(mp('--XX\r\nContent-Disposition: form-data; name=\"a\"\r\n\r\n12\r\n--XX\r\nContent-Disposition: form-data; name=bb; filename=\"f.txt\"\r\nContent-Type: text/plain\r\n\r\nline1\r\nline2\r\n--XX--\r\n', F), F, L).
t(t28, L) :- r(mp('--XX\nContent-Disposition: form-data; name=\"a\"\n\nv\n--XX--\n', F), F, L).
t(t29, L) :- r(mp('--XX\r\nContent-Disposition: form-data; name=\"a\"\r\n\r\n\r\n--XX\r\nContent-Disposition: form-data; name=\"n m\"; x=1\r\n\r\n-3\r\n--XX--', F), F, L).
t(t30, L) :- r(mp('junk\r\n--XX\r\nContent-Disposition: form-data; name=a-b\r\n\r\nq\r\n--XX\r\n', F), F, L).
t(t31, L) :- r(mp('--XX\r\nContent-Disposition: form-data; name=\"a\"\r\n\r\nunterminated', F), F, L).
t(t32, L) :- r(mp('--XX\r\nContent-Disposition: form-data\r\n\r\n12\r\n--XX--\r\n', F), F, L).
t(t33, L) :- r(mp(nothing, F), F, L).
% form.c of 10.1.21: an escape that is not one, the name of a header field, the line end before a boundary
t(t34, L) :- r(q('a=%zz', F), F, L).
t(t35, L) :- r(q('a=%4', F), F, L).
t(t36, L) :- r(q('a=1&b=%&c=2', F), F, L).
t(t37, L) :- r(q('a=%4g', F), F, L).
t(t38, L) :- r(mp('--XX\r\nContent-Disposition: form-data; filename=\"f.txt\"; name=\"a\"\r\n\r\nv\r\n--XX--\r\n', F), F, L).
t(t39, L) :- r(mp('--XX\r\nContent-Disposition: form-data; filename=\"f.txt\"\r\n\r\nv\r\n--XX--\r\n', F), F, L).
t(t40, L) :- r(mp('--XX\r\nX-name=q; name=a\r\n\r\nv\r\n--XX--\r\n', F), F, L).
t(t41, L) :- r(mp('XX\r\nContent-Disposition: form-data; name=a\r\n\r\nv--XX--\r\n', F), F, L).
t(t42, L) :- r(mp('--XX\r\nContent-Disposition: form-data; name=a\r\n\r\nv\r--XX--\r\n', F), F, L).
t(t43, L) :- r(mp('--XX\r\nContent-Disposition: form-data; name=a\r\n\r\n--XX--\r\n', F), F, L).
t(t44, L) :- r(mp('--XX\r\nContent-Disposition: form-data; name=a\r\n\r\nv\n\r\n--XX--\r\n', F), F, L).
t(t45, L) :- r(mp('--XX\r\nContent-Disposition: form-data; name=a\r\n\r\nv\n--XX--\r\n', F), F, L).
t(t46, L) :- r(mp('--XX\r\nContent-Disposition: form-data; name=a\r\n\r\nvXX\r\n', F), F, L).
t(t47, L) :- r(mp('--XX\r\nname=a\r\n\r\nv\r\n--XX\r\nname=b\r\n\r\n%\r\n--XX--', F), F, L).
% SYNC: packages-clib 1cdbe1c: a parameter without `=` has the empty value, an empty one is skipped (read from form.c;
% swipl 11.1.0 and 11.1.3 answer t48 [a('Az'),b('')], t49 ['flag&key'(val)], t50 ['&&a'(1)])
t(t48, L) :- r(q('a=%41%7a&b=&c', F), F, L).
t(t49, L) :- r(q('flag&key=val', F), F, L).
t(t50, L) :- r(q('&&a=1&&b', F), F, L).
