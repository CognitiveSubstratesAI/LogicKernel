% The rows of test_s13divhttp_swipl.jl: the callbacks of the streams of packages/http in another thread or engine than
% the one that opened the stream, and the integer arguments beyond a C int. ONE program on both sides; the files are
% written in the working directory.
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
