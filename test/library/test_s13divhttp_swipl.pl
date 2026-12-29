% The rows of test_s13divhttp_swipl.jl: the callbacks of the streams of packages/http in another thread or engine than
% the one that opened the stream, and the integer arguments beyond a C int. ONE program on both sides; the files are
% written in the working directory.
:- use_module(library(socket)).
:- use_foreign_library(foreign(http_stream)).
:- websocket:use_foreign_library(foreign(websocket)).
:- discontiguous t/2.
:- dynamic ev/2.
:- thread_local websocket:ws_mask/1.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

norm(ex(error(io_error(Op, _), _)), R) :- !, R = io(Op).
norm(ex(error(permission_error(A, B, S), _)), ex(permission_error(A, B, stream))) :- blob(S, stream), !.
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

out(lk_s13divhttp_out).
in(lk_s13divhttp_in).
bytes(L) :- out(F), open(F, read, S, [type(binary)]), get_bytes(S, L), close(S).
get_bytes(S, L) :- get_byte(S, B), ( B == -1 -> L = [] ; L = [B|T], get_bytes(S, T) ).
text(A) :- bytes(L), atom_codes(A, L).
open_out(S) :- out(F), open(F, write, S, [type(binary)]).
open_in(Text, S) :- in(F), open(F, write, O), write(O, Text), close(O), open(F, read, S).

% who runs: a global variable of the engine
iam(Name) :- nb_setval(s13divhttp_who, Name).
who(Name) :- nb_getval(s13divhttp_who, Name).
events(L) :- findall(E-W, retract(ev(E, W)), L).

% Goal in a thread that calls itself Name: how it ended
in_thread(Name, Goal, R) :-
    thread_create(( iam(Name), call(Goal) ), Id),
    thread_join(Id, R0),
    ( R0 = exception(E) -> norm(ex(E), R) ; R = R0 ).

hook(Event, S) :-
    who(W), assertz(ev(Event, W)),
    ( Event == send_header -> cgi_property(S, client(C)), write(C, 'H\r\n') ; true ).
chunk_hook(header, S) :- !, who(W), assertz(ev(header, W)), cgi_set(S, transfer_encoding(chunked)).
chunk_hook(Event, S) :- hook(Event, S).
boom_hook(header, _) :- !.
boom_hook(Event, _) :- who(W), assertz(ev(Event, W)), throw(error(boom(Event), _)).

reply(S) :- write(S, 'A: b\n\nbody').
reply_close(S) :- reply(S), close(S).

% a CGI stream is written and closed by another thread than the one that opened it
t(t01, L) :-
    r(( iam(main), open_out(O), cgi_open(O, S, hook, []), in_thread(worker, reply_close(S), R),
        close(O), events(E), text(A) ), R-E-A, L).
% opened by a thread that ended, written and closed by the main thread
t(t02, L) :-
    r(( iam(main), open_out(O), thread_self(Me),
        in_thread(worker, (cgi_open(O, S, hook, []), thread_send_message(Me, cgi(S))), R),
        thread_get_message(cgi(S1)), reply_close(S1), close(O), events(E), text(A) ), R-E-A, L).
% written by one thread, closed by another
t(t03, L) :-
    r(( iam(main), open_out(O), cgi_open(O, S, hook, []), in_thread(one, (reply(S), flush_output(S)), R1),
        in_thread(two, close(S), R2), close(O), events(E), text(A) ), [R1, R2]-E-A, L).
% in an engine
t(t04, L) :-
    r(( iam(main), open_out(O), cgi_open(O, S, hook, []),
        engine_create(W, (iam(engine), reply_close(S), who(W)), En), engine_next(En, W1), engine_destroy(En),
        close(O), events(E), text(A) ), W1-E-A, L).
% the chunked encoding, selected by the hook, in another thread
t(t05, L) :-
    r(( iam(main), open_out(O), cgi_open(O, S, chunk_hook, []), in_thread(worker, reply_close(S), R),
        close(O), events(E), text(A) ), R-E-A, L).
% the error of a hook is the error of the thread that closes the stream
t(t06, L) :-
    r(( iam(main), open_out(O), cgi_open(O, S, boom_hook, []), in_thread(worker, reply_close(S), R),
        close(O), events(E), text(A) ), R-E-A, L).
% the extensions of a chunk are a term of the thread that flushes
ext(C) :- write(C, hello), http_chunked_flush(C, [a=1, b-two]).
t(t07, L) :-
    r(( iam(main), open_out(O), http_chunked_open(O, C, []), in_thread(worker, ext(C), R1),
        in_thread(other, close(C), R2), close(O), text(A) ), [R1, R2]-A, L).
t(t08, L) :-
    r(( open_out(O), http_chunked_open(O, C, []), in_thread(worker, http_chunked_flush(C, []), R1),
        in_thread(worker, (write(C, hello), http_chunked_flush(C, [a=f(x)])), R2),
        catch(close(C), _, true), catch(close(O), _, true) ), [R1, R2], L).
% the hook of a range stream
seen(_, Left) :- who(W), assertz(ev(Left, W)).
range_boom(_, _) :- throw(error(boom, _)).
t(t09, L) :-
    r(( iam(main), open_in(abcdefgh, I), stream_range_open(I, S, [size(5), onclose(seen)]),
        in_thread(worker, (get_char(S, C), close(S)), R), get_char(I, D), close(I), events(E) ), R-C-D-E, L).
t(t10, L) :-
    r(( iam(main), open_in(abcdefgh, I), stream_range_open(I, S, [size(5), onclose(range_boom)]),
        in_thread(worker, close(S), R), catch(close(I), _, true) ), R, L).
% the mask of a websocket client is asked for in the thread that sends
mask(M) :- retractall(websocket:ws_mask(_)), assertz(websocket:ws_mask(M)).
msg(W, A) :- websocket:ws_start_message(W, 1, 0), write(W, A), websocket:ws_send(W).
t(t11, L) :-
    r(( mask(16843009), open_out(O), websocket:ws_open(O, W, [mode(client)]),
        in_thread(worker, (mask(33686018), msg(W, ab)), R1), msg(W, ab),
        in_thread(worker, close(W), R2), bytes(B), retractall(websocket:ws_mask(_)) ), [R1, R2]-B, L).
t(t12, L) :-
    r(( mask(16843009), open_out(O), websocket:ws_open(O, W, [mode(client), buffer_size(2)]),
        in_thread(worker, (mask(33686018), msg(W, abc)), R1), close(W), bytes(B),
        retractall(websocket:ws_mask(_)) ), R1-B, L).
% a multipart stream read by another thread
t(t13, L) :-
    r(( open_in('--XX\r\nab\r\n--XX--', I), multipart_open(I, M, [boundary('XX')]), thread_self(Me),
        in_thread(worker, (read_string(M, _, S), thread_send_message(Me, s(S)), close(M)), R),
        thread_get_message(s(S1)), close(I) ), R-S1, L).

% integers beyond a C int
wr(Options, Goal) :-
    open_out(O), websocket:ws_open(O, W, Options),
    call_cleanup(call(Goal, W), catch(close(W), _, true)).
start(Op, Rsv, W) :- websocket:ws_start_message(W, Op, Rsv).
nothing(_).
t(t14, L) :- r(wr([buffer_size(3000000000)], nothing), x, L).
t(t15, L) :- r(wr([mode(server)], start(3000000000, 0)), x, L).
t(t16, L) :- r(wr([mode(server)], start(1, 3000000000)), x, L).
t(t17, L) :- r(http_stream_debug(3000000000), x, L).
t(t18, L) :- r(http_stream_debug(a), x, L).

% cgi_set/2: a transfer encoding that is no atom, a second value of request and header, connection
set_twice(P, V) :-
    open_out(O), cgi_open(O, S, hook, [request([method(get), a(1)])]), P1 =.. [P, f(1, x)], P2 =.. [P, g(_)],
    Q =.. [P, V], cgi_set(S, P1), cgi_set(S, P2), cgi_property(S, Q), catch(close(S), _, true), close(O), events(_).
t(t19, L) :- r(( iam(main), set_twice(request, V) ), V, L).
t(t20, L) :- r(( iam(main), set_twice(header, V) ), V, L).
t(t21, L) :-
    r(( iam(main), open_out(O), cgi_open(O, S, hook, []),
        catch(cgi_set(S, transfer_encoding(1)), error(E, _), true), reply_close(S), close(O), events(_), text(A) ),
      E-A, L).

% upstream 10.1.21 (packages-http 30b2b157e). The message of an I/O error is part of these rows.
rm(Goal, T, Line) :- r(catch(Goal, error(io_error(Op, _), context(_, Msg)), T = io(Op, Msg)), T, Line).

lines(Text, Max, Ls) :- open_in(Text, I), call_cleanup(read_lines(I, Max, Ls), close(I)).
read_lines(I, Max, Ls) :-
    http_read_line(I, L0, Max),
    ( L0 == end_of_file -> Ls = [eof] ; atom_codes(A, L0), Ls = [A|T], read_lines(I, Max, T) ).
long(N, C, A) :- length(L, N), maplist(=(C), L), atom_chars(A, L).
t(t22, L) :- r(lines('ab\r\ncd\n\r\n\n\re\rf\r\n\r', 10, Ls), Ls, L).
t(t23, L) :- r(lines('', 10, Ls), Ls, L).
t(t24, L) :- r(lines('abc\r\nabcd\n', 3, Ls), Ls, L).
t(t25, L) :- r(lines('abc\r\nabcde\n', 3, Ls), Ls, L).
t(t26, L) :- r(lines(x, -1, Ls), Ls, L).
t(t27, L) :- r(lines(x, a, Ls), Ls, L).
t(t28, L) :- r(( long(700, a, A), lines(A, 700, [B|T]), A == B ), T, L).
t(t29, L) :- r(( open_in(abc, I), call_cleanup(http_read_line(I, [0'x|_], 10), close(I)) ), x, L).
t(t30, L) :- r(( open_out(O), call_cleanup(http_read_line(O, _, 10), close(O)) ), x, L).

chunks(Text, R) :-
    open_in(Text, I), http_chunked_open(I, S, []),
    call_cleanup(read_string(S, _, R), ( catch(close(S), _, true), catch(close(I), _, true) )).
t(t31, L) :- rm(chunks('3\r\nabc\r\n0A;x=y\r\n0123456789\r\n0\r\nT: v\r\nU: w\r\n\r\nrest', R), R, L).
t(t32, L) :- rm(chunks('3 \t;x\r\nabc\r\n00 \r\n\r\n', R), R, L).
t(t33, L) :- rm(chunks('3x\r\nabc\r\n0\r\n\r\n', R), R, L).
t(t34, L) :- rm(chunks(' 3\r\nabc\r\n0\r\n\r\n', R), R, L).
t(t35, L) :- rm(chunks('0x3\r\nabc\r\n0\r\n\r\n', R), R, L).
t(t36, L) :- rm(chunks('-1\r\nabc\r\n0\r\n\r\n', R), R, L).
t(t37, L) :- rm(chunks('0000000000000003\r\nabc\r\n0\r\n\r\n', R), R, L).
t(t38, L) :- rm(chunks('000000000000003\r\nabc\r\n0\r\n\r\n', R), R, L).
t(t39, L) :- rm(chunks('3\nabc\r\n0\r\n\r\n', R), R, L).
t(t40, L) :- rm(chunks('3\rabc\r\n0\r\n\r\n', R), R, L).
t(t41, L) :- rm(chunks('3\r\nabcd\r\n0\r\n\r\n', R), R, L).
t(t42, L) :- rm(chunks('3\r\nab', R), R, L).
t(t43, L) :- rm(chunks('3\r\nabc\r\n', R), R, L).
t(t44, L) :- rm(chunks('0\r\nT: v\r\n', R), R, L).
t(t45, L) :- rm(( long(1022, x, A), atomic_list_concat(['1;', A, '\r\na\r\n0\r\n\r\n'], T), chunks(T, R) ), R, L).
t(t46, L) :- rm(( long(1021, x, A), atomic_list_concat(['1;', A, '\r\na\r\n0\r\n\r\n'], T), chunks(T, R) ), R, L).
trailers(N, T) :- length(Ls, N), maplist(=('a:b\r\n'), Ls), atomic_list_concat(Ls, A), atomic_list_concat(['0\r\n', A, '\r\n'], T).
t(t47, L) :- rm(( trailers(100, T), chunks(T, R) ), R, L).
t(t48, L) :- rm(( trailers(101, T), chunks(T, R) ), R, L).
t(t49, L) :-
    r(( open_out(O), http_chunked_open(O, C, [max_chunk_size(4)]), http_chunked_add_trailer(C, k1, v1),
        http_chunked_add_trailer(C, k2, v2), http_chunked_add_trailer(C, k3, v3), write(C, abcdef), close(C),
        close(O), text(A) ), A, L).

range(Text, Size, R) :-
    open_in(Text, I), stream_range_open(I, S, [size(Size), onclose(seen)]),
    call_cleanup(read_string(S, _, R), ( catch(close(S), _, true), catch(close(I), _, true) )).
t(t50, L) :- rm(( iam(main), range(abcdef, 4, R), events(E) ), R-E, L).
t(t51, L) :- rm(( iam(main), range(abc, 4, R) ), R, L).
t(t52, L) :- events(E), r(true, E, L).
t(t53, L) :- r(( iam(main), range(abcdef, 3000000000000, R) ), R, L).
t(t54, L) :- events(E), r(true, E, L).
t(t55, L) :- rm(range(abcdef, 10000000000000000000000, R), R, L).
t(t56, L) :- r(( open_in(abc, I), catch(stream_range_open(I, x, [size(2), onclose(seen)]), error(E, _), true),
                 get_char(I, C), close(I), events(Ev) ), E-C-Ev, L).
t(t57, L) :- r(( open_out(O), call_cleanup(stream_range_open(O, _, [onclose(seen)]), close(O)) ), x, L).

t(t58, L) :- r(( iam(main), open_out(O), catch(cgi_open(O, x, hook, [request([method(get)])]), error(E, _), true),
                 write(O, abc), close(O), events(Ev), text(A) ), E-Ev-A, L).
t(t59, L) :- r(( open_in(abc, I), catch(cgi_open(I, _, hook, [request([method(get)])]), error(E, _), true),
                 E = permission_error(A, B, _), get_char(I, C), close(I) ), A-B-C, L).
t(t60, L) :-
    r(( iam(main), open_out(O), cgi_open(O, S, chunk_hook, []), reply(S), flush_output(S), write(S, more),
        flush_output(S), cgi_property(S, content_length(N)), close(S), close(O), events(E), text(A) ), N-E-A, L).

parts(Text, Options, R) :-
    open_in(Text, I), multipart_open(I, M, Options),
    call_cleanup(all_parts(M, R), ( catch(close(M), _, true), catch(close(I), _, true) )).
all_parts(M, [S|T]) :- read_string(M, _, S), ( multipart_open_next(M) -> all_parts(M, T) ; T = [] ).
t(t61, L) :- rm(parts('--XX\r\nab\r\n--XX\r\ncd\r\n--XX--', [], R), R, L).
t(t62, L) :- rm(parts('--XX\r\nab\r\n--XX\r\ncd\r\n--XX--', [boundary('')], R), R, L).
t(t63, L) :- r(( long(201, 'X', B), catch(parts(x, [boundary(B)], _), error(domain_error(D, V), _), true), V == B ), D, L).
t(t64, L) :- r(( long(200, 'X', B), atomic_list_concat(['--', B, '\r\nab\r\n--', B, '--'], T),
                 parts(T, [boundary(B)], R) ), R, L).
t(t65, L) :- r(( open_in(abc, I), catch(multipart_open(I, x, [boundary('XX'), close_parent(true)]), error(E, _), true),
                 get_char(I, C), close(I) ), E-C, L).
t(t66, L) :- rm(parts('--XX\r\nab\r\n--XXcd', [boundary('XX')], R), R, L).

small(Text, B, Size, L) :-
    open_in(Text, I), multipart_open(I, M, [boundary(B)]), set_stream(M, buffer_size(Size)),
    call_cleanup(read_string(M, _, L), ( catch(close(M), _, true), catch(close(I), _, true) )).
t(t89, L) :- rm(small('--XX\r\n\r\r--XX--', 'XX', 1, R), R, L).
t(t90, L) :- rm(small('--XX\r\na\r\n--Xb\r\n--XX--', 'XX', 2, R), R, L).
t(t91, L) :- rm(small('--XX\r\nabcdefg\rh\r\n--XX--', 'XX', 3, R), R, L).

ws_in(Bytes, Options, S) :-
    in(F), open(F, write, O, [type(binary)]), maplist(put_byte(O), Bytes), close(O),
    open(F, read, I, [type(binary)]), websocket:ws_open(I, S, Options).
msgs(S, L) :-
    websocket:ws_read_header(S, Op, Rsv),
    ( Op == end_of_file -> L = [eof] ; read_string(S, _, T), L = [m(Op, Rsv, T)|L1], msgs(S, L1) ).
ws(Bytes, Options, R) :- ws_in(Bytes, Options, S), call_cleanup(msgs(S, R), catch(close(S), _, true)).
ws_header(Bytes, R) :-
    ws_in(Bytes, [], S), call_cleanup(websocket:ws_read_header(S, O, V), catch(close(S), _, true)), R = O-V.
t(t67, L) :- rm(ws([129, 2, 97, 98, 137, 1, 99, 129, 0], [], R), R, L).
t(t68, L) :- rm(ws([131, 0], [], R), R, L).
t(t69, L) :- rm(ws([139, 0], [], R), R, L).
t(t70, L) :- rm(ws_header([129], R), R, L).
t(t71, L) :- rm(ws_header([129, 126, 1], R), R, L).
t(t72, L) :- rm(ws_header([129, 127, 0, 0, 0], R), R, L).
t(t73, L) :- rm(ws_header([129, 127, 128, 0, 0, 0, 0, 0, 0, 1, 97], R), R, L).
t(t74, L) :- rm(ws_header([9, 0], R), R, L).
t(t75, L) :- rm(ws_header([137, 126, 0, 126], R), R, L).
t(t76, L) :- rm(ws_header([129, 129, 1, 1, 1], R), R, L).
t(t77, L) :- rm(ws([129, 3, 97, 98], [], R), R, L).
t(t78, L) :- rm(ws([1, 2, 97, 98, 137, 2, 120, 121, 128, 1, 99], [], R), R, L).
t(t79, L) :- rm(ws([1, 2, 97, 98, 128, 2, 99, 100], [max_message_size(4)], R), R, L).
t(t80, L) :- rm(ws([1, 2, 97, 98, 128, 2, 99, 100], [max_message_size(3)], R), R, L).
t(t81, L) :- rm(ws([129, 4, 97, 98, 99, 100], [max_message_size(3)], R), R, L).
t(t82, L) :- rm(ws([129, 1, 97], [max_message_size(infinite)], R), R, L).
t(t83, L) :- rm(ws([129, 1, 97], [max_message_size(none)], R), R, L).
t(t84, L) :- rm(ws([129, 1, 97], [max_message_size(0)], R), R, L).
t(t85, L) :- rm(ws([129, 1, 97], [max_message_size("4")], R), R, L).
t(t86, L) :- rm(ws_header([129, 127, 0, 0, 0, 0, 1, 0, 0, 1, 97], R), R, L).
t(t87, L) :- r(wr([mode(server)], start(1, 8)), x, L).
twice(W) :- websocket:ws_start_message(W, 1, 0), websocket:ws_start_message(W, 1, 0).
t(t88, L) :- r(wr([mode(server)], twice), x, L).

% The kernel only (test_s13divhttp_swipl.jl, not rows): what the library prints with the debug level 1. swipl prints the
% same lines on the descriptor 2, not on `user_error`.
debug_lines(Goal, A) :-
    stream_property(Old, alias(user_error)),
    open(lk_s13divhttp_err, write, Err, [buffer(full)]),
    http_stream_debug(1),
    set_stream(Err, alias(user_error)),
    call_cleanup(call(Goal), ( set_stream(Old, alias(user_error)), http_stream_debug(0), close(Err) )),
    open(lk_s13divhttp_err, read, In), read_string(In, _, S), close(In), atom_string(A, S).
d(d1, L) :-
    iam(main), open_out(O), cgi_open(O, S, hook, []), debug_lines(reply_close(S), L), close(O), events(_).
d(d2, L) :-
    open_in('--XX\r\nab\r\n--XX\r\nc\r\n--XX--', I), multipart_open(I, M, [boundary('XX')]),
    debug_lines(( read_string(M, _, _), multipart_open_next(M), read_string(M, _, _), close(M) ), L), close(I).
d(d3, L) :- open_out(O), http_chunked_open(O, C, []), debug_lines(close(C), L), close(O).
d(d4, L) :-
    open_in('--XX\r\n\r\r--XX--', I), multipart_open(I, M, [boundary('XX')]), set_stream(M, buffer_size(1)),
    debug_lines(( get_char(M, _), get_char(M, _) ), L), catch(close(M), _, true), close(I).
% a timeout set on the websocket stream is the parent stream's while it reads: the frame comes after two seconds
tcp_pair(In, COut) :-
    tcp_socket(M), tcp_bind(M, '127.0.0.1':P), tcp_listen(M, 5), tcp_socket(C), tcp_connect(C, '127.0.0.1':P),
    tcp_accept(M, S, _), tcp_open_socket(C, _, COut), tcp_open_socket(S, In, _), tcp_close_socket(M),
    set_stream(In, timeout(30)), set_stream(COut, type(binary)).
late(COut) :- sleep(2), maplist(put_byte(COut), [129, 130, 0, 0, 0, 0, 97, 98]), flush_output(COut).
t(t92, L) :-
    r(( tcp_pair(In, COut), websocket:ws_open(In, W, [mode(server)]), set_stream(W, timeout(0.2)),
        thread_create(late(COut), Id, []),
        catch((websocket:ws_read_header(W, Op, _), X = read(Op)), error(timeout_error(Do, _), _), X = timeout(Do)),
        thread_join(Id, _), catch(close(W, [force(true)]), _, true), catch(close(COut, [force(true)]), _, true) ), X, L).
