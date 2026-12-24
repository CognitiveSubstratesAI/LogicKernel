% The rows of test_s13tipc_swipl.jl: library(tipc/tipc) (packages/tipc/tipc.pl over tipc.jl), the answers that need no
% open TIPC socket. For the .out the first line below is replaced by
% `:- tipc:use_foreign_library('<swipl lib>/tipc.so').`
:- use_module(library(tipc/tipc)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(F, C), R0 = ex(F, C)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% the context's predicate indicator without its module; the message is left out
norm(ex(F, C), ex(F, PI)) :- nonvar(C), C = context(P, _), !, strip(P, PI).
norm(R, R).

strip(P, PI) :- nonvar(P), P = _:PI, !.
strip(P, P).

t(t01, L) :- r((tipc:tipc_socket(S, dgram), tipc:tipc_close_socket(S)), ok, L).
t(t02, L) :- r((tipc:tipc_socket(S, rdm), tipc:tipc_close_socket(S)), ok, L).
t(t03, L) :- r((tipc:tipc_socket(S, stream), tipc:tipc_close_socket(S)), ok, L).
t(t04, L) :- r((tipc:tipc_socket(S, seqpacket), tipc:tipc_close_socket(S)), ok, L).
t(t05, L) :- r(tipc:tipc_socket(_, foo), ok, L).
t(t06, L) :- r(tipc:tipc_socket(_, _), ok, L).
t(t07, L) :- r(tipc:tipc_socket(_, 1), ok, L).
t(t08, L) :- r(tipc:tipc_socket(x, dgram), ok, L).
t(t09, L) :- r(tipc:tipc_close_socket(x), ok, L).
t(t10, L) :- r(tipc:tipc_close_socket(_), ok, L).
t(t11, L) :- r(tipc:tipc_setopt(x, nonblock), ok, L).
t(t12, L) :- r(tipc:tipc_bind(x, name(1,2,3), scope(zone)), ok, L).
t(t13, L) :- r(tipc:tipc_listen(x, 5), ok, L).
t(t14, L) :- r(tipc:tipc_accept(x, _, _), ok, L).
t(t15, L) :- r(tipc:tipc_connect(x, name(1,2,3)), ok, L).
t(t16, L) :- r(tipc:tipc_get_name(x, _), ok, L).
t(t17, L) :- r(tipc:tipc_get_peer_name(_, _), ok, L).
t(t18, L) :- r(tipc:tipc_receive(x, _, _, []), ok, L).
t(t19, L) :- r(tipc:tipc_receive(x, _, _, [as(foo)]), ok, L).
t(t20, L) :- r(tipc:tipc_receive(x, _, _, [as(1)]), ok, L).
t(t21, L) :- r(tipc:tipc_receive(x, _, _, foo), ok, L).
t(t22, L) :- r(tipc:tipc_send(x, "a", name(1,2,3), []), ok, L).
t(t23, L) :- r(tipc:tipc_send(x, f(a), name(1,2,3), []), ok, L).
t(t24, L) :- r(tipc:tipc_subscribe(x, name_seq(1,2,3), 1, 1, "a"), ok, L).
t(t25, L) :- r(tipc:tipc_receive_subscr_event(x, _), ok, L).
t(t26, L) :- r(tipc:tipc_open_socket(x, _, _), ok, L).
