% S13GOOD4 rows 18: protobufs, js_write, http_digest, websocket frames over files.
:- s13g2_use(protobufs).
:- s13g2_use(http/html_write).
:- s13g2_use(http/js_write).
:- s13g2_use(http/http_digest).
:- s13g2_use(http/websocket).
:- s13g2_use(lists).
:- s13g2_use(readutil).
:- discontiguous row/1, row/2.

mk.

pb(Fields, C) :- protobuf_message(protobuf(Fields), C).
pbrt(Fields, Tpl, Tpl) :- pb(Fields, C), protobuf_message(protobuf(Tpl), C).

row(pb([unsigned(1, 150)], C), C).
row(pb([integer(1, -1)], C), C).
row(pb([integer(3, 300)], C), C).
row(pb([integer64(1, -2)], C), C).
row(pb([unsigned64(2, 4294967297)], C), C).
row(pb([integer32(4, 7)], C), C).
row(pb([unsigned32(5, 7)], C), C).
row(pb([signed32(1, -3)], C), C).
row(pb([signed64(1, -3000000000)], C), C).
row(pb([boolean(1, true), boolean(2, false)], C), C).
row(pb([double(1, 1.5)], C), C).
row(pb([float(2, -0.25)], C), C).
row(pb([string(2, "testing")], C), C).
row(pb([atom(2, 'héllo')], C), C).
row(pb([codes(3, [1,2,255])], C), C).
row(pb([utf8_codes(3, `ab€`)], C), C).
row(pb([bytes(3, [0,127,128])], C), C).
row(pb([enum(1, color(green))], C), C).
row(pb([embedded(3, protobuf([unsigned(1, 150)]))], C), C).
row(pb([repeated(4, unsigned([3,270,86942]))], C), C).
row(pb([packed(4, unsigned([3,270,86942]))], C), C).
row(pb([group(1, protobuf([unsigned(2, 1)]))], C), C).
row(pbrt([unsigned(1, 150), string(2, "x")], [unsigned(1, _), string(2, _)], T), T).
row(pbrt([signed32(1, -3), double(2, 2.5)], [signed32(1, _), double(2, _)], T), T).
row(pbrt([repeated(1, atom([a,b,c]))], [repeated(1, atom(_))], T), T).
row(pbrt([embedded(3, protobuf([integer(1, -5)]))], [embedded(3, protobuf([integer(1, _)]))], T), T).
row(protobuf_message(protobuf([unsigned(1, V)]), [8,150,1]), V).

html(Goal, S) :- phrase(Goal, T), !, with_output_to(string(S), print_html(T)).

row(html(js_expression("a\"b</script>"), S), S).
row(html(js_expression('abc\n\t'), S), S).
row(html(js_expression(42), S), S).
row(html(js_expression(-1.5), S), S).
row(html(js_expression([1,"a",@(true),@(false),@(null)]), S), S).
row(html(js_expression({a:1, b:"x", 'c d':[]}), S), S).
row(html(js_expression(json([a=1, b=[x]])), S), S).
row(html(js_expression(f(1, 'two')), S), S).
row(html(js_expression(symbol(window)), S), S).
row(html(js_expression(#(x)), S), S).
row(html(js_expression(a+b*2), S), S).
row(html(js_expression(-(a)), S), S).
row(html(js_call(alert("hi", 3)), S), S).
row(html(js_call('$.foo'([1,2])), S), S).
row(html(js_new('Date', [2020, 1, 1]), S), S).
row(html(js_args([1, "b"]), S), S).

row(http_digest_password_hash(bob, 'the realm', secret, H), H).
row(http_digest_password_hash('ué', r, 'p:q', H), H).
row(http_parse_digest_challenge("Digest realm=\"r\", nonce=\"abc\", qop=\"auth\", opaque=\"o1\", stale=false, algorithm=MD5", F), F).
row(http_parse_digest_challenge("Basic realm=\"r\"", F), F).
row((phrase(http_digest_challenge(realm1, [domain("/a"), stale(true)]), C), string_codes(S, C),
     sub_string(S, 0, 12, _, Pre)), Pre).
row((http_digest_response([nonce(n1), realm(r1), opaque(op)], u, p, Rep, [path('/x'), method(post), nc(3)]),
     split_string(Rep, ",", " ", Ps), include(det_part, Ps, D)), D).
det_part(P) :- \+ sub_string(P, 0, _, _, "cnonce"), \+ sub_string(P, 0, _, _, "response").

ws_bytes(Mode, Msgs, Bytes) :-
    open('ws.bin', write, O, [type(binary)]), ws_open(O, WS, [mode(Mode), close_parent(true), buffer_size(64)]),
    maplist(ws_send(WS), Msgs), close(WS),
    open('ws.bin', read, I, [type(binary)]), read_stream_to_codes(I, Bytes), close(I).
ws_back(Send, Recv, Msgs, Out) :-
    ws_bytes(Send, Msgs, _), open('ws.bin', read, I, [type(binary)]), ws_open(I, WS, [mode(Recv), close_parent(true)]),
    length(Msgs, N), findall(M, (between(0, N, _), catch(ws_receive(WS, M0, [format(string)]), E, true), strip(E, M0, M)), Out),
    catch(close(WS), _, true).
strip(E, M, R) :- ( nonvar(E) -> E = error(F, _), functor(F, Fn, _), R = err(Fn) ; R = M.put(_{}) -> true ; R = M ).

row(ws_bytes(server, [text("hi")], B), B).
row(ws_bytes(server, [binary([0,1,255])], B), B).
row(ws_bytes(server, [ping("p"), pong("q")], B), B).
row(ws_bytes(server, [string("€")], B), B).
row(ws_bytes(server, [prolog(f(A, A, 'B c'))], B), B).
row((length(Cs, 200), maplist(=(0'a), Cs), string_codes(S, Cs), ws_bytes(server, [text(S)], B), length(B, N),
     length(P, 8), append(P, _, B)), N-P).
row((ws_back(client, server, [text("abc"), binary([9,8]), ping("z")], O)), O).
row((ws_back(server, client, [text("abc"), close(1000, "bye")], O)), O).
row((ws_back(server, client, [text("")], O)), O).
row((ws_back(client, server, [prolog(g("s", 1.5, [a]))], O)), O).
row((open('ws.bin', write, O, [type(binary)]), ws_open(O, WS, [mode(server), close_parent(true)]),
     ( ws_property(WS, P), writeq(P), nl, fail ; true ), close(WS)), done).
