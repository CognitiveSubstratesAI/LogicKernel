% S13GOOD4 rows 21: stomp framing, mqi framing and a whole mqi session, local pengines.
:- s13g2_use(stomp).
:- s13g2_use(mqi).
:- s13g2_use(pengines).
:- s13g2_use(socket).
:- s13g2_use(readutil).
:- s13g2_use(lists).
:- discontiguous row/1, row/2.

mk.
tofile(G) :- setup_call_cleanup(open('f.bin', write, S, [encoding(utf8)]), call(G, S), close(S)).
fromfile(G) :- setup_call_cleanup(open('f.bin', read, S, [encoding(utf8)]), call(G, S), close(S)).
hdr(D, T) :- tofile([S]>>(stomp:send_header(S, D))), read_file_to_string('f.bin', T, [encoding(utf8)]).
rd(D, H) :- hdr(D, _), fromfile({H}/[S]>>(stomp:read_header(S, H, 1000))).
cmd(Text, C) :- tofile([S]>>format(S, "~s", [Text])), fromfile({C}/[S]>>(stomp:read_command(S, C, 100, _))).

row(hdr(h{a:"x", 'b:c':"d\ne\\f", n:42}, T), T).
row(rd(h{a:"x", 'b:c':"d\ne\\f", n:42}, H), H).
row(rd(h{}, H), H).
row(cmd("MESSAGE\n", C), C).
row(cmd("\n", C), C).
row(cmd("", C), C).
row(cmd("Receipt\r\n", C), C).
row(stomp:has_body(send), ok).
row(stomp:has_body(connected), ok).
row(stomp:escape_value("a:b\r\n\\", V), V).
row(stomp:unescape_header_value("a\\cb\\r\\n\\\\", V), V).

mmsg(M, T, Back) :- tofile([S]>>(mqi:write_message(S, M))), read_file_to_string('f.bin', T, [encoding(utf8)]),
    fromfile({Back}/[S]>>(mqi:read_message(S, Back))).
row(mmsg("abc.\n", T, B), T-B).
row(mmsg("h€llo.\n", T, B), T-B).
row(mmsg("", T, B), T-B).

% the server thread may not be listening when mqi_start/1 returns
connect(P, N, S) :- catch(tcp_connect(ip(127,0,0,1):P, S, []), E, (N > 0 -> sleep(0.05), N1 is N-1, connect(P, N1, S) ; throw(E))).
ask(S, Msg, Reply) :- mqi:write_message(S, Msg), mqi:read_message(S, Reply).
session(Msgs, Replies) :-
    mqi_start([port(P), password(pw), server_thread(T)]),
    setup_call_cleanup(
        ( connect(P, 100, S), set_stream(S, encoding(utf8)) ),
        ( ask(S, "pw.\n", _), maplist(ask(S), Msgs, Replies) ),
        ( catch(ask(S, "close.\n", _), _, true), close(S), catch(mqi_stop(T), _, true) )).

row(session(["run(member(X, [1,2]), -1).\n", "run(atom_length(hello, N), -1).\n", "run(fail, -1).\n",
     "run(throw(oops), -1).\n", "run_async(member(X, [a,b]), -1, false).\n", "async_result(-1).\n",
     "async_result(-1).\n", "async_result(-1).\n", "run_async(member(X, [a,b]), -1, true).\n", "async_result(-1).\n",
     "async_result(-1).\n", "cancel_async.\n", "nonsense.\n", "run(X = \"s\\u20AC\", -1).\n"], R), R).

:- dynamic seen/1.
pe(Options, Answers) :-
    retractall(seen(_)), pengine_create(Options), pengine_event_loop(on, []), findall(E, seen(E), Answers).
on(success(Id, L, More)) :- assertz(seen(success(L, More))), ( More == true -> pengine_next(Id, []) ; true ).
on(failure(_)) :- assertz(seen(failure)).
on(error(_, error(F, _))) :- assertz(seen(error(F))).
on(output(_, O)) :- assertz(seen(output(O))).

row(pe([ask(member(X, [a,b,c]))], A), A).
row(pe([ask(member(X, [a,b,c])), template(t(X)), chunk(2)], A), A).
row(pe([ask(fail)], A), A).
row(pe([ask(atom_length(f(x), _))], A), A).
row(pe([ask(p(X)), src_text("p(1). p(2).")], A), A).
row(pe([ask((pengine_output(hi), X = 1))], A), A).
