% The rows of test_s13csock2_swipl.jl: library(socket)'s foreign predicates (packages/clib/socket.c,
% sockcommon.c). ONE program on both sides. Every connection is over the loopback (or AF_UNIX), on a port the
% system picks.
:- use_module(library(socket)).

% r/3: the answer, or the whole error term
r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    line(R, Line).

% k/3: as r/3, for an error whose culprit is printed with an address: the kind of the error only
k(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), kind(F, R)),
    line(R, Line).

kind(F, ex(Name, Type)) :-
    functor(F, Name, _),
    arg(1, F, Type).

line(R, Line) :-
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% a connected pair: the accepted peer, the client's streams and the server's
pair(Peer, In, Out, SIn, SOut) :-
    tcp_socket(M),
    tcp_bind(M, '127.0.0.1':P),
    tcp_listen(M, 5),
    tcp_socket(C),
    tcp_connect(C, '127.0.0.1':P),
    tcp_accept(M, S, Peer),
    tcp_open_socket(C, In, Out),
    tcp_open_socket(S, SIn, SOut),
    tcp_close_socket(M).

% a datagram socket bound on the loopback, and its own address
udp(S, ip(127,0,0,1):P) :- udp_socket(S), tcp_bind(S, ip(127,0,0,1):P).

echo(Data, SOpts, ROpts, D) :-
    udp(S, To), udp_send(S, Data, To, SOpts), udp_receive(S, D, From, ROpts),
    From == To, tcp_close_socket(S).

% creation
t(t01, L) :- r(( tcp_socket(S), format(atom(A), '~w', [S]), sub_atom(A, 0, _, _, '<socket>(0x'), tcp_close_socket(S) ), ok, L).
t(t02, L) :- r(( socket_create(S, []), tcp_close_socket(S) ), ok, L).
t(t03, L) :- r(( socket_create(S, [domain(inet), type(stream)]), tcp_close_socket(S) ), ok, L).
t(t04, L) :- r(socket_create(_, [domain(foo)]), x, L).
t(t05, L) :- r(socket_create(_, [type(foo)]), x, L).
t(t06, L) :- r(tcp_socket(a), x, L).
% what is no socket
t(t07, L) :- r(tcp_listen(foo, 5), x, L).
t(t08, L) :- k(( tcp_socket(S), tcp_close_socket(S), tcp_listen(S, 5) ), x, L).
t(t09, L) :- k(tcp_listen(user_output, 5), x, L).
t(t10, L) :- r(( tcp_socket(S), tcp_listen(S, a) ), x, L).
% options
t(t11, L) :- r(( tcp_socket(S), tcp_setopt(S, reuseaddr), tcp_setopt(S, nodelay), tcp_setopt(S, nodelay(false)), tcp_setopt(S, sndbuf(4096)) ), ok, L).
t(t12, L) :- r(( tcp_socket(S), tcp_setopt(S, foo) ), x, L).
t(t13, L) :- r(( tcp_socket(S), tcp_setopt(S, nodelay(abc)) ), x, L).
t(t14, L) :- r(( tcp_socket(S), tcp_setopt(S, sndbuf(x)) ), x, L).
t(t15, L) :- r(( tcp_socket(S), tcp_getopt(S, file_no(F)), integer(F), F > 2 ), ok, L).
t(t16, L) :- r(( tcp_socket(S), tcp_getopt(S, foo(_)) ), x, L).
% addresses
t(t17, L) :- r(( tcp_socket(S), tcp_bind(S, ip(foo):_) ), x, L).
t(t18, L) :- r(( tcp_socket(S), tcp_bind(S, ip(1,2,3):_) ), x, L).
t(t19, L) :- r(( tcp_socket(S), tcp_bind(S, ip(127,0,0,1):a(b)) ), x, L).
t(t20, L) :- r(( tcp_socket(S), tcp_connect(S, f(x):1) ), x, L).
t(t21, L) :- r(( tcp_socket(S), tcp_connect(S, '127.0.0.1':no_such_lk_service) ), x, L).
t(t22, L) :- r(( tcp_socket(S), tcp_bind(S, '127.0.0.1':P), integer(P), P > 0 ), ok, L).
t(t23, L) :- r(( tcp_socket(M), tcp_bind(M, '127.0.0.1':P), tcp_listen(M, 5), tcp_socket(S), tcp_bind(S, '127.0.0.1':P) ), x, L).
t(t24, L) :- r(( tcp_socket(M), tcp_bind(M, '127.0.0.1':P), tcp_socket(C), tcp_connect(C, '127.0.0.1':P) ), x, L).
t(t25, L) :- r(( tcp_socket(S), tcp_bind(S, ip(1,2,3,4):_) ), x, L).
% round trip over the loopback
t(t26, L) :- r(( pair(P1, In, Out, SIn, SOut), format(Out, 'hello(world).~n', []), flush_output(Out), read_term(SIn, T1, []), format(SOut, 'f("s", 42).~n', []), flush_output(SOut), read_term(In, T2, []), close(In), close(Out), close(SIn), close(SOut) ), P1-T1-T2, L).
t(t27, L) :- r(( pair(_, In, Out, SIn, SOut), format(Out, 'last.', []), close(Out), read_term(SIn, T1, []), read_term(SIn, T2, []), close(In), close(SIn), close(SOut) ), T1-T2, L).
t(t28, L) :- r(( tcp_socket(M), tcp_bind(M, '127.0.0.1':P), tcp_listen(M, 5), tcp_socket(C), tcp_connect(C, localhost:P), tcp_accept(M, S, Peer), tcp_close_socket(S), tcp_close_socket(C), tcp_close_socket(M) ), Peer, L).
t(t29, L) :- r(( tcp_socket(S), tcp_bind(S, ip(loopback):_) ), x, L).
t(t30, L) :- r(( tcp_socket(M), tcp_bind(M, '127.0.0.1':_), tcp_listen(M, 5), tcp_open_socket(M, R, W), var(W), close(R) ), ok, L).
t(t31, L) :- r(( tcp_socket(S), tcp_open_socket(S, In, _), tcp_getopt(In, file_no(F)), integer(F) ), ok, L).
t(t32, L) :- k(( tcp_socket(S), tcp_open_socket(S, In, Out), close(In), close(Out), tcp_listen(S, 5) ), x, L).
% datagrams
t(t33, L) :- r(echo("hi", [], [], D), D, L).
t(t34, L) :- r(echo(f(a,'B',"c"), [as(term)], [as(term)], D), D, L).
t(t35, L) :- r(echo('\u00e9', [encoding(utf8)], [as(codes)], D), D, L).
t(t36, L) :- r(echo('\u00e9', [], [as(codes)], D), D, L).
t(t37, L) :- r(echo(hello, [], [max_message_size(2), as(atom)], D), D, L).
t(t38, L) :- r(echo(hello, [], [max_message_size(70000)], D), D, L).
t(t39, L) :- r(echo(hello, [], [as(foo)], D), D, L).
t(t40, L) :- r(echo(hello, [encoding(foo)], [], D), D, L).
t(t41, L) :- r(echo(f(x), [], [], D), D, L).
t(t42, L) :- r(echo(1, [as(atom)], [], D), D, L).
% AF_UNIX
t(t43, L) :- r(( tmp_file(lksk, Path), unix_domain_socket(M), tcp_bind(M, Path), tcp_listen(M, 5), unix_domain_socket(C), tcp_connect(C, Path), tcp_accept(M, S, Peer), tcp_open_socket(C, In, Out), tcp_open_socket(S, SIn, SOut), format(Out, 'u(1).~n', []), flush_output(Out), read_term(SIn, T1, []), close(In), close(Out), close(SIn), close(SOut), tcp_close_socket(M), delete_file(Path) ), Peer-T1, L).
t(t44, L) :- r(( unix_domain_socket(S), atom_codes(A, "/tmp/0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345"), tcp_bind(S, A) ), x, L).
t(t45, L) :- r(( socket_create(S, [domain(local), type(dgram)]), tcp_close_socket(S) ), ok, L).
% IPv6
t(t46, L) :- r(( socket_create(M, [domain(inet6)]), tcp_bind(M, '::1':P), tcp_listen(M, 5), socket_create(C, [domain(inet6)]), tcp_connect(C, ip(0,0,0,0,0,0,0,1):P), tcp_accept(M, S, Peer), tcp_open_socket(C, In, Out), tcp_open_socket(S, SIn, SOut), format(Out, 'v6.~n', []), flush_output(Out), read_term(SIn, T1, []), close(In), close(Out), close(SIn), close(SOut), tcp_close_socket(M) ), Peer-T1, L).
t(t47, L) :- r(( socket_create(S, [domain(inet6)]), tcp_bind(S, ip(1,2):_) ), x, L).
t(t48, L) :- r(( socket_create(S, [domain(inet6)]), tcp_bind(S, ip(70000,0,0,0,0,0,0,1):_) ), x, L).
% options
t(t49, L) :- r(( udp_socket(S), tcp_setopt(S, broadcast), tcp_close_socket(S) ), ok, L).
t(t50, L) :- r(( udp(S, To), tcp_setopt(S, nonblock), udp_send(S, x, To, []), udp_receive(S, D, _, []), tcp_close_socket(S) ), D, L).
t(t51, L) :- r(( tcp_socket(S), tcp_setopt(S, dispatch(false)), tcp_setopt(S, dispatch(true)), tcp_close_socket(S) ), ok, L).
t(t52, L) :- r(( tcp_socket(S), tcp_setopt(S, dispatch(x)) ), x, L).
t(t53, L) :- r(( udp_socket(S), tcp_setopt(S, bindtodevice(lk_nodev0)) ), x, L).
t(t54, L) :- r(( udp_socket(S), tcp_setopt(S, bindtodevice(f(x))) ), x, L).
t(t55, L) :- r(( udp_socket(S), tcp_setopt(S, ip_add_membership(ip(224,1,1,1), ip(127,0,0,1))), tcp_setopt(S, ip_drop_membership(ip(224,1,1,1), ip(127,0,0,1))), tcp_close_socket(S) ), ok, L).
t(t56, L) :- r(( udp_socket(S), tcp_setopt(S, ip_add_membership(foo)) ), x, L).
t(t57, L) :- r(( udp_socket(S), tcp_setopt(S, ip_add_membership) ), x, L).
t(t58, L) :- k(( socket_create(S, [domain(inet6), type(dgram)]), tcp_setopt(S, ip_add_membership(ip(224,1,1,1))) ), x, L).
% host names
t(t59, L) :- r(( host_address('127.0.0.1', D, [type(stream), domain(inet)]), get_dict(address, D, A), get_dict(domain, D, F), get_dict(type, D, Ty) ), A-F-Ty, L).
t(t60, L) :- r(( host_address('127.0.0.1', D, [type(stream), canonname(true)]), get_dict(host, D, H) ), H, L).
t(t61, L) :- r(( host_address('::1', D, [type(dgram), domain(inet6)]), get_dict(address, D, A) ), A, L).
t(t62, L) :- r(findall(Ty, ( host_address('127.0.0.1', D, []), get_dict(type, D, Ty) ), Tys), Tys, L).
t(t63, L) :- r(host_address('::1', _, [domain(inet)]), x, L).
t(t64, L) :- r(host_address(x, _, [type(1)]), x, L).
t(t65, L) :- r(( gethostname(H), atom(H), gethostname(H) ), ok, L).

% the library files over library(socket), each loads
t(t66, L) :- r(( use_module(library(prolog_server)), current_predicate(prolog_server:prolog_server/2) ), ok, L).
t(t67, L) :- r(( use_module(library(udp_broadcast)), current_predicate(udp_broadcast:udp_broadcast_initialize/2) ), ok, L).
t(t68, L) :- r(( use_module(library(streampool)), current_predicate(stream_pool:add_stream_to_pool/2) ), ok, L).
