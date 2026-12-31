% The rows of test_s13gplhome_swipl.jl: t(Name, Line), one answer line per row. Programs written after the CLP(Q,R) manual, and the
% handlers of library(http/http_server_health). The GPL libraries come from a home tree built with tools/build_home.jl --upstream.
:- use_module(library(clpq)).
:- use_module(library(clpr), []).
:- use_module(library(http/http_server_health)).

line(Goal, T, L) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    copy_term(R, R2, Gs),
    numbervars(R2-Gs, 0, _),
    format(string(S), "~W ~W", [R2, [quoted(true), numbervars(true)], Gs, [quoted(true), numbervars(true)]]),
    atom_string(L, S).

% the mortgage relation of the manual: principal P, T periods, interest I, monthly payment MP, balance B
mg(P, T, I, MP, B) :- { T = 1, B + MP = P * (1 + I) }.
mg(P, T, I, MP, B) :- { T > 1, P1 = P * (1 + I) - MP, T1 = T - 1 }, mg(P1, T1, I, MP, B).
rmg(P, T, I, MP, B) :- clpr:{ T = 1, B + MP = P * (1 + I) }.
rmg(P, T, I, MP, B) :- clpr:{ T > 1, P1 = P * (1 + I) - MP, T1 = T - 1 }, rmg(P1, T1, I, MP, B).

written(Goal, S) :- with_output_to(string(S), Goal).

t(t01, L) :- line({X = 2 + 3}, X, L).
t(t02, L) :- line(({ 2*A+B =< 16, A+2*B =< 11, A+3*B =< 15, Z = 30*A+50*B }, maximize(Z)), A-B-Z, L).
t(t03, L) :- line(({ X >= 1, Y >= 2, X + Y =< 10 }, inf(X + Y, I), sup(X + Y, S)), I-S, L).
t(t04, L) :- line({ X + Y = 10, X - Y = 4 }, X-Y, L).
t(t05, L) :- line(({ X >= 2 }, entailed(X >= 1), \+ entailed(X >= 3)), ok, L).
t(t06, L) :- line({ X >= Y, Y >= 3 }, X-Y, L).
t(t07, L) :- line({ X * X = 4 }, X, L).
t(t08, L) :- line(({ A = 1/3, B = A * 3 }), A-B, L).
t(t09, L) :- line(mg(1000, 3, 1/100, MP, 0), MP, L).
t(t10, L) :- line(({ X >= 1/2, Y >= 1/3, X + Y >= 2 }, bb_inf([X, Y], X + Y, I)), I, L).
t(t11, L) :- line({ X > 1, X < 0 }, X, L).
t(t12, L) :- line(({ X =\= 0, X >= 0, X =< 0 }), X, L).
t(t13, L) :- line(({ X + Y >= 2, X >= 0 }, dump([X, Y], [x, y], C)), C, L).
t(t14, L) :- line({ X = a }, X, L).
t(t15, L) :- line({ X = abs(-3), Y = min(X, 2), Z = max(X, 2), W = pow(2, 3) }, [X, Y, Z, W], L).
t(t16, L) :- line(({ Y = X + 1 }, { X = 2 }), X-Y, L).
t(t17, L) :- line(({ X >= 0, X =< 10 }, X = 4), X, L).
t(t18, L) :- line(clpr:{ X = 0.5, Y = sin(X) + pow(X, 2) }, Y, L).
t(t19, L) :- line((clpr:{ 2*A+B =< 16, A+2*B =< 11, A+3*B =< 15, Z = 30*A+50*B }, clpr:maximize(Z)), A-B-Z, L).
t(t20, L) :- line(rmg(1000, 3, 0.01, MP, 0), MP, L).
t(t21, L) :- line(clpr:{ X + Y >= 2, Y >= X, X >= 0 }, X-Y, L).
t(t22, L) :- line(clpr:{ X * X = 4 }, X, L).
t(t23, L) :- line(clpr:{ cos(X) = 1.0, X = 0 }, X, L).
t(t24, L) :- line(http_server_health:health(up, V), V, L).
t(t25, L) :- line(written(http_server_health:server_health([method(get), search([fields=up])]), S), S, L).
t(t26, L) :- line(written(http_server_health:server_health([method(get), search([fields='up, mine'])]), S), S, L).
t(t27, L) :- line(written(http_server_health:server_health([method(options), path('/health'), request_uri('/health')]), S), S, L).
t(t28, L) :- line((http_server_health:health(cpu_time, C), number(C), http_server_health:health(threads, N), integer(N), N >= 1), ok, L).
t(t29, L) :- line(\+ http_server_health:health(open_files, _), ok, L).
t(t30, L) :- line(http_dispatch:http_link_to_id(server_health, [], HREF), HREF, L).

:- multifile http_server_health:health/2, http_server_health:hide/1.
http_server_health:health(mine, 42).
http_server_health:hide(open_files).
