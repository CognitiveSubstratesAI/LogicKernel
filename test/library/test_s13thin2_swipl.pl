% ORIGINAL (S13THIN2): rows for logic that lacked under a marker; every answer is compared with swipl 11.1.0.
% test_s13thin2_swipl.out: ~/.local/swipl-pin2-af9e2e7e/bin/swipl -q -f none -F none -g go,halt test_s13thin2_swipl.pl
:- use_module(library(socket)).

setopt(O, A) :-
    udp_socket(S),
    catch(( tcp_setopt(S, O) -> R = yes ; R = no ), error(E, _), R = E),
    tcp_close_socket(S), term_to_atom(R, A).
sock_functor(A) :- setopt(ip_add_membership(foo(1)), A).
sock_symbolic(A) :- setopt(ip_add_membership(ip(nope)), A).
sock_uchar(A) :- setopt(ip_add_membership(ip(224,0,0,300)), A).
sock_second(A) :- setopt(ip_add_membership(ip(224,0,0,1), foo), A).
sock_ifindex(A) :- setopt(ip_add_membership(ip(224,0,0,1), ip(any), x), A).
sock_dispatch(A) :- setopt(dispatch(3), A).
sock_device(A) :- setopt(bindtodevice(1), A).

row(N) :- member(N, [sock_functor, sock_symbolic, sock_uchar, sock_second, sock_ifindex, sock_dispatch, sock_device]).

go :- forall(row(N), ( G =.. [N, A], ( catch(G, _, A = exception) -> true ; A = failed ), format("~w ~w~n", [N, A]) )).
