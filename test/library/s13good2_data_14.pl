% S13GOOD3 rows 14: library(redis) against a small server of the protocol written here, on an own port.
:- s13g2_use(socket).
:- s13g2_use(redis).
:- s13g2_use(lists).
:- s13g2_use(readutil).
:- discontiguous row/1, row/2.

:- dynamic kv/2, port/1, conn/1.

start :-
    tcp_socket(S), tcp_setopt(S, reuseaddr), tcp_bind(S, localhost:P), tcp_listen(S, 5),
    assertz(port(P)), thread_create(accept(S), _, [detached(true)]).
accept(S) :-
    repeat, tcp_accept(S, C, _), tcp_open_socket(C, Pair), thread_create(serve(Pair), _, [detached(true)]), fail.
serve(Pair) :-
    stream_pair(Pair, In, Out), set_stream(In, encoding(octet)), set_stream(Out, encoding(octet)),
    catch(loop(In, Out), _, true), catch(close(Pair), _, true).
loop(In, Out) :-
    read_line_to_string(In, L), L \== end_of_file, string_concat("*", N0, L), number_string(N, N0),
    args(N, In, [C|Args]), string_upper(C, U), atom_string(Cmd, U),
    ( reply(Cmd, Args, R) -> true ; R = err("ERR unknown command") ),
    send(R, Out), flush_output(Out), loop(In, Out).
args(0, _, []) :- !.
args(N, In, [S|T]) :-
    read_line_to_string(In, L), string_concat("$", Len0, L), number_string(Len, Len0),
    read_string(In, Len, S), read_line_to_string(In, _), M is N-1, args(M, In, T).
send(ok, O) :- format(O, "+OK\r\n", []).
send(status(S), O) :- format(O, "+~s\r\n", [S]).
send(int(I), O) :- format(O, ":~d\r\n", [I]).
send(nil, O) :- format(O, "$-1\r\n", []).
send(bulk(S), O) :- string_length(S, N), format(O, "$~d\r\n~s\r\n", [N, S]).
send(array(L), O) :- length(L, N), format(O, "*~d\r\n", [N]), forall(member(X, L), send(X, O)).
send(err(E), O) :- format(O, "-~s\r\n", [E]).

bulks(L, array(B)) :- findall(bulk(X), member(X, L), B).
get_(K, T, V) :- ( kv(K, V0) -> V = V0 ; V = T ).
put_(K, V) :- retractall(kv(K, _)), assertz(kv(K, V)).

reply('PING', [], status("PONG")).
reply('PING', [X], bulk(X)).
reply('ECHO', [X], bulk(X)).
reply('SELECT', [_], ok).
reply('AUTH', _, ok).
reply('FLUSHALL', _, ok) :- retractall(kv(_, _)).
reply('SET', [K,V|_], ok) :- put_(K, str(V)).
reply('GET', [K], R) :- ( kv(K, str(V)) -> R = bulk(V) ; kv(K, _) -> R = err("WRONGTYPE wrong kind of value") ; R = nil ).
reply('DEL', Ks, int(N)) :- findall(K, (member(K, Ks), retract(kv(K, _))), L), length(L, N).
reply('EXISTS', [K], int(N)) :- ( kv(K, _) -> N = 1 ; N = 0 ).
reply('INCR', [K], R) :- reply('INCRBY', [K, "1"], R).
reply('INCRBY', [K, D0], R) :-
    get_(K, str("0"), str(S)), number_string(D, D0),
    ( number_string(V0, S), integer(V0) -> V is V0+D, number_string(V, S1), put_(K, str(S1)), R = int(V)
    ; R = err("ERR value is not an integer or out of range") ).
reply('TYPE', [K], status(T)) :- ( kv(K, V) -> functor(V, F, _), type_name(F, T) ; T = "none" ).
type_name(str, "string"). type_name(list, "list"). type_name(hash, "hash"). type_name(set, "set").
reply('RPUSH', [K|Vs], int(N)) :- get_(K, list([]), list(L0)), append(L0, Vs, L), put_(K, list(L)), length(L, N).
reply('LPUSH', [K|Vs], int(N)) :- get_(K, list([]), list(L0)), reverse(Vs, R), append(R, L0, L), put_(K, list(L)), length(L, N).
reply('LLEN', [K], int(N)) :- get_(K, list([]), list(L)), length(L, N).
reply('LRANGE', [K, A0, B0], R) :-
    get_(K, list([]), list(L)), number_string(A, A0), number_string(B, B0), length(L, N),
    idx(A, N, I), idx(B, N, J),
    findall(X, (nth0(P, L, X), P >= I, P =< J), Xs), bulks(Xs, R).
idx(I, N, J) :- ( I < 0 -> J is N+I ; J = I ).
reply('HSET', [K|FVs], int(N)) :- get_(K, hash([]), hash(H0)), hset(FVs, H0, H, 0, N), put_(K, hash(H)).
hset([], H, H, N, N).
hset([F,V|T], H0, H, N0, N) :-
    ( select(F-_, H0, F-V, H1) -> N1 = N0 ; append(H0, [F-V], H1), N1 is N0+1 ), hset(T, H1, H, N1, N).
reply('HGET', [K, F], R) :- get_(K, hash([]), hash(H)), ( memberchk(F-V, H) -> R = bulk(V) ; R = nil ).
reply('HGETALL', [K], R) :-
    get_(K, hash([]), hash(H)), findall(X, (member(F-V, H), (X = F ; X = V)), Xs), bulks(Xs, R).
reply('SADD', [K|Vs], int(N)) :-
    get_(K, set([]), set(S0)), sort(Vs, V1), ord_union(S0, V1, S), length(S0, N0), length(S, N1), N is N1-N0, put_(K, set(S)).
reply('SMEMBERS', [K], R) :- get_(K, set([]), set(S)), bulks(S, R).
reply('SCARD', [K], int(N)) :- get_(K, set([]), set(S)), length(S, N).
reply('SSCAN', [K, C0|_], array([bulk(Next), R])) :-
    get_(K, set([]), set(S)), page(S, C0, Next, P), bulks(P, R).
reply('SCAN', [C0|_], array([bulk(Next), R])) :-
    findall(K, kv(K, _), K0), sort(K0, Ks), page(Ks, C0, Next, P), bulks(P, R).
page(L, C0, Next, P) :-
    number_string(C, C0), findall(X, (nth0(I, L, X), I >= C, I < C+2), P), length(L, N),
    ( C+2 >= N -> Next = "0" ; C2 is C+2, number_string(C2, Next) ).

:- initialization(start, now).

c(C) :- conn(C0), !, C = C0.
c(C) :- port(P), redis_connect(C, localhost, P), assertz(conn(C)).
q(G) :- c(C), call(G, C).
r(Q, R) :- c(C), redis(C, Q, R).

row(r(ping, R), R).
row(r(ping(hello), R), R).
row(r(echo("a b"), R), R).
row(r(flushall, R), R).
row(r(set(k1, "v1"), R), R).
row(r(get(k1), R), R).
row(r(get(nokey), R), R).
row(r(exists(k1), R), R).
row(r(del(k1), R), R).
row(r(del(k1), R), R).
row(r(set(k2, 42), R), R).
row(r(get(k2), R), R).
row(r(incr(k2), R), R).
row(r(incrby(k2, 10), R), R).
row((r(set(s, abc), _), r(incr(s), R)), R).
row(r(set(t, f(X, "s", 1.5) as prolog), R), R).
row(r(get(t), R), R).
row(r(set(u, 'hello w\u00e9rld'), R), R).
row(r(get(u), R), R).
row(r(type(k2), R), R).
row(r(type(nokey), R), R).
row(r(rpush(l, a, b, c), R), R).
row(r(lpush(l, z), R), R).
row(r(llen(l), R), R).
row(r(lrange(l, 0, -1), R), R).
row(r(lrange(l, 1, 2), R), R).
row(r(get(l), R), R).
row((c(C), redis_get_list(C, l, L)), L).
row((c(C), redis_get_list(C, l, 2, L)), L).
row((c(C), redis_get_list(C, nolist, L)), L).
row((c(C), redis_set_list(C, l2, [x,y,z]), redis_get_list(C, l2, L)), L).
row((c(C), redis_set_hash(C, h, _{a:1, b:two}), redis_get_hash(C, h, H), dict_pairs(H, Tag, Ps)), Tag-Ps).
row(r(hset(h2, f1, v1, f2, v2), R), R).
row(r(hget(h2, f1), R), R).
row(r(hget(h2, nope), R), R).
row(r(hgetall(h2), R), R).
row((r(hgetall(h2) , R0), redis_array_dict(R0, T, D), dict_pairs(D, T, P)), T-P).
row((redis_array_dict(A, t, _{x:1, y:2}), true), A).
row((redis_array_dict(["k", "v"], T, D), dict_pairs(D, T, P)), T-P).
row(r(sadd(set, c, a, b, a), R), R).
row(r(scard(set), R), R).
row(r(smembers(set), R), R).
row((c(C), redis_sscan(C, set, L, [])), L).
row((c(C), redis_sscan(C, set, L, [count(5), match("*")])), L).
row((r(flushall, _), r(set(a, 1), _), r(set(b, 2), _), r(set(c, 3), _), c(C), redis_scan(C, L, [])), L).
row(r(nosuchcommand(x), R), R).
row(catch(r(get(s), _), error(E, _), true), E).
row((c(C), redis(C, set(z, 1))), ok).
row((c(C), redis(C, [set(p1, 1), set(p2, 2), get(p1), get(p2)], L)), L).
row((c(C), redis(C, set(z, 2), status(S))), S).
row((c(C), redis(C, set(z, 2), "OK")), ok).
row((c(C), redis(C, incr(z), 3)), ok).
row((c(C), redis_disconnect(C), retractall(conn(_)), c(D), redis(D, ping, R)), R).
row((c(C), redis_disconnect(C, [force(true)]), retractall(conn(_))), ok).
row((c(C), redis_property(C, version(V))), V).
