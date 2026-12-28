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

% a socket stream has a seek function that fails (sockcommon.c tcp_seek_null)
t(t69, L) :- r(( pair(_, In, _, _, _), catch(seek(In, 0, bof, _), error(permission_error(A, B, _), _), true), catch(set_stream_position(In, '$stream_position'(0,1,0,0)), error(F, _), true), functor(F, N, _) ), A-B-N, L).

% a socket stream of this thread, read and written by another one: the error is raised there
in_thread(Goal, X, R) :-
    message_queue_create(Q),
    thread_create(( catch(( Goal, Y = got(X) ), error(E, _), Y = E), thread_send_message(Q, r(Y)) ), Id, []),
    thread_get_message(Q, r(R)), thread_join(Id, _), message_queue_destroy(Q).
t(t70, L) :- r(( tcp_socket(S), tcp_open_socket(S, In, Out), in_thread(get_byte(In, B), B, R), arg(1, R, A), close(In, [force(true)]), close(Out, [force(true)]) ), A, L).
t(t71, L) :- r(( tcp_socket(S), tcp_open_socket(S, In, Out), in_thread(( put_byte(Out, 65), flush_output(Out) ), x, R), arg(1, R, A), close(In, [force(true)]), catch(close(Out, [force(true)]), _, true) ), A, L).

% tcp_debug/1 (O_DEBUG): what is no integer fails
t(t72, L) :- r(( socket:tcp_debug(0), ( socket:tcp_debug(foo) -> A = yes ; A = no ) ), A, L).

% nonblockio.c, socket.c of 10.1.21: port ranges, a socket that would be connected to itself, the peers and senders of
% IPv6, an address for a socket that has none, the error of a stream
t(t73, L) :- r(( tcp_socket(S), tcp_bind(S, '127.0.0.1':70000) ), x, L).
t(t74, L) :- r(( tcp_socket(S), tcp_connect(S, ip(127,0,0,1):(-1)) ), x, L).
t(t75, L) :- r(( tcp_socket(S), tcp_bind(S, 65536) ), x, L).
t(t76, L) :- r(( udp_socket(S), udp_send(S, x, ip(127,0,0,1):65535, []), tcp_close_socket(S) ), ok, L).
t(t77, L) :- r(( tcp_socket(S), tcp_bind(S, '127.0.0.1':P), tcp_connect(S, '127.0.0.1':P) ), x, L).
t(t78, L) :- r(( socket_create(S, [domain(inet6)]), tcp_bind(S, '::1':P), tcp_connect(S, '::1':P) ), x, L).
t(t79, L) :- r(( socket_create(S, [domain(inet6), type(dgram)]), tcp_bind(S, '::1':P), udp_send(S, hi, '::1':P, []),
                 udp_receive(S, D, A:Q, []), ( P == Q -> E = same ; E = P-Q ), tcp_close_socket(S) ), D-A-E, L).
t(t80, L) :- r(( unix_domain_socket(S), udp_send(S, x, ip(127,0,0,1):9, []) ), x, L).
t(t81, L) :- r(( host_address(H, ip(127,0,0,1), []), H == localhost ), H, L).
t(t82, L) :- r(( tcp_socket(M), tcp_bind(M, '127.0.0.1':P), tcp_listen(M, 5), tcp_setopt(M, nonblock), tcp_socket(C),
                 tcp_connect(C, '127.0.0.1':P), tcp_accept(M, S, _), tcp_open_socket(S, SI, SO), tcp_open_socket(C, CI, CO),
                 put_char(CO, a), flush_output(CO), get_char(SI, X), put_char(SO, b), flush_output(SO), get_char(CI, Y),
                 close(CO), close(CI), get_char(SI, Z), close(SI), close(SO), tcp_close_socket(M) ), X-Y-Z, L).
t(t83, L) :- r(( pair(_, In, Out, SIn, SOut), tcp_getopt(SIn, file_no(F)), integer(F), close(SIn), close(SOut), close(In),
                 catch(( between(1, 200, _), put_char(Out, a), flush_output(Out), fail ), error(E, _), true),
                 E = io_error(write, W), W == Out, catch(close(Out), _, true) ), io_error, L).
t(t84, L) :- r(( tcp_socket(S), tcp_open_socket(S, In, _), catch(get_byte(In, _), error(E, C), true), E = io_error(read, R), R == In,
                 C = context(_, M) ), M, L).
