% The rows of test_s13h2_swipl.jl: library(http/websocket)'s foreign half (packages/http/websocket.c). ONE program
% on both sides. The files are written in the directory the test changes to.
:- websocket:use_foreign_library(foreign(websocket)).
:- dynamic websocket:ws_mask/1.
websocket:ws_mask(305419896).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), ( clean(F, F1), R = ex(F1) )),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

clean(X, Y) :- var(X), !, Y = X.
clean(X, stream) :- blob(X, stream), !.
clean(X, Y) :- compound(X), !, X =.. [N|A], clean_list(A, B), Y =.. [N|B].
clean(X, X).
clean_list([], []).
clean_list([H|T], [H1|T1]) :- clean(H, H1), clean_list(T, T1).

% bytes of a file
get_bytes(S, L) :- get_byte(S, B), ( B == -1 -> L = [] ; L = [B|T], get_bytes(S, T) ).
file_bytes(L) :- open(lk_s13h2_f, read, S, [type(binary)]), get_bytes(S, L), close(S).
put_bytes(S, L) :- forall(member_(B, L), put_byte(S, B)).
member_(X, [X|_]).
member_(X, [_|T]) :- member_(X, T).
sum([], S, S).
sum([H|T], S0, S) :- S1 is S0 + H, sum(T, S1, S).
take(0, L, [], L) :- !.
take(_, [], [], []) :- !.
take(N, [H|T], [H|A], B) :- N1 is N - 1, take(N1, T, A, B).

% the file as its length, its first 16 bytes and the sum of the rest
summary(s(Len, Head, Sum)) :-
    file_bytes(L), length(L, Len), take(16, L, Head, Tail), sum(Tail, 0, Sum).

wr(Options, Goal) :-
    open(lk_s13h2_f, write, P, [type(binary)]),
    websocket:ws_open(P, W, Options),
    call(Goal, W),
    close(W).

fill(N, C, S) :- forall(between(1, N, _), put_char(S, C)).
msg(Op, Rsv, Goal, W) :-
    websocket:ws_start_message(W, Op, Rsv), call(Goal, W), websocket:ws_send(W).

wlen(Mode, N, T) :- wr([mode(Mode)], msg(1, 0, fill(N, a))), summary(T).
wbin(Mode, L) :- wr([mode(Mode)], msg(2, 0, out_bytes([0, 127, 128, 255]))), file_bytes(L).
out_bytes(L, S) :- put_bytes(S, L).
text(A, S) :- write(S, A).
nothing(_).

% a frame: Fin, Rsv, Opcode, the mask (none or four bytes), the length form and the payload
frame(Fin, Rsv, Op, Mask, Form, Payload, Bytes) :-
    B0 is (Fin << 7) \/ (Rsv << 4) \/ Op,
    length(Payload, Len),
    ( Mask == none -> M = 0, MB = [], Data = Payload
    ; M = 128, MB = Mask, xor(Payload, 0, Mask, Data) ),
    flen(Form, Len, M, LB),
    append_([B0|LB], MB, H), append_(H, Data, Bytes).
flen(short, Len, M, [B]) :- B is M \/ Len.
flen(m16, Len, M, [B, H, L]) :- B is M \/ 126, H is Len >> 8, L is Len /\ 255.
flen(m64, Len, M, [B, 0, 0, 0, 0, A, C, D, E]) :-
    B is M \/ 127, A is (Len >> 24) /\ 255, C is (Len >> 16) /\ 255, D is (Len >> 8) /\ 255, E is Len /\ 255.
xor([], _, _, []).
xor([H|T], I, Mask, [X|R]) :-
    J is I mod 4, nth_(J, Mask, K), X is H xor K, I1 is I + 1, xor(T, I1, Mask, R).
nth_(0, [H|_], H) :- !.
nth_(N, [_|T], X) :- N1 is N - 1, nth_(N1, T, X).
append_([], L, L).
append_([H|T], L, [H|R]) :- append_(T, L, R).
concat([], []).
concat([L|Ls], R) :- concat(Ls, R0), append_(L, R0, R).

% write the frames to the file, open it as a websocket and run Goal on it
rd(Frames, Options, Goal) :-
    concat(Frames, Bytes),
    open(lk_s13h2_f, write, O, [type(binary)]), put_bytes(O, Bytes), close(O),
    open(lk_s13h2_f, read, P, [type(binary)]),
    websocket:ws_open(P, W, Options),
    call(Goal, W),
    close(W).

codes(S, Op, L) :-
    ( Op =:= 1 -> get_code(S, C) ; get_byte(S, C) ),
    ( C == -1 -> L = [] ; L = [C|T], codes(S, Op, T) ).

% one message: header, data (as its length, first eight and sum) and the status after it
one(W, m(Op, Rsv, D, St)) :-
    websocket:ws_read_header(W, Op, Rsv),
    ( Op == end_of_file -> D = none
    ; codes(W, Op, L), length(L, Len), take(8, L, Head, Tail), sum(Tail, 0, Sum), D = d(Len, Head, Sum) ),
    websocket:ws_property(W, status, St).
msgs(0, [], _) :- !.
msgs(N, [M|Ms], W) :- one(W, M), N1 is N - 1, msgs(N1, Ms, W).

reads(N, Frames, Ms) :- rd(Frames, [mode(server)], msgs(N, Ms)).

rlen(N, Mask, Form, Ms) :-
    length(P, N), all_(P, 98), frame(1, 0, 2, Mask, Form, P, F), reads(2, [F], Ms).
all_([], _).
all_([C|T], C) :- all_(T, C).

t(t01, L) :- r(wlen(server, 0, T), T, L).
t(t02, L) :- r(wlen(server, 125, T), T, L).
t(t03, L) :- r(wlen(server, 126, T), T, L).
t(t04, L) :- r(wlen(server, 65535, T), T, L).
t(t05, L) :- r(wlen(server, 65536, T), T, L).
t(t06, L) :- r(wbin(server, B), B, L).
t(t07, L) :- r(wlen(client, 0, T), T, L).
t(t08, L) :- r(wlen(client, 126, T), T, L).
t(t09, L) :- r(wlen(client, 65536, T), T, L).
t(t10, L) :- r(wbin(client, B), B, L).
% utf-8 text, rsv, ping, pong, close
t(t11, L) :- r(( wr([mode(server)], msg(1, 5, text('h\xe9\llo \x20ac\'))), file_bytes(B) ), B, L).
t(t12, L) :- r(( wr([mode(server)], msg(9, 0, text(ping))), file_bytes(B) ), B, L).
t(t13, L) :- r(( wr([mode(server)], msg(10, 0, nothing)), file_bytes(B) ), B, L).
t(t14, L) :- r(( wr([mode(server)], msg(8, 0, out_bytes([3, 232, 98, 121, 101]))), file_bytes(B) ), B, L).
% opcode 0 leaves the stream closed; rsv out of range does not stop the message
t(t15, L) :- r(( wr([mode(server)], opc0(S)), file_bytes(B) ), S-B, L).
opc0(S, W) :- msg(0, 0, text(x), W), websocket:ws_property(W, status, S).
t(t16, L) :- r(( wr([mode(server)], msg(1, 9, text(x))), file_bytes(B) ), B, L).
% fragmented output
t(t17, L) :- r(( wr([mode(server), buffer_size(4)], msg(1, 0, text(abcdefghij))), file_bytes(B) ), B, L).
t(t18, L) :- r(( wr([mode(server), buffer_size(4)], msg(2, 0, nothing)), file_bytes(B) ), B, L).
t(t19, L) :- r(( wr([mode(client), buffer_size(4)], msg(1, 0, text(abcdefghij))), file_bytes(B) ), B, L).
t(t20, L) :- r(( wr([mode(server), buffer_size(0)], msg(1, 0, text(abcdefghij))), file_bytes(B) ), B, L).
% two messages, and the status of the writer
t(t21, L) :- r(( wr([mode(server)], states(S)), file_bytes(B) ), S-B, L).
states([A, B, C, D], W) :-
    websocket:ws_property(W, status, A), websocket:ws_start_message(W, 1, 0),
    websocket:ws_property(W, status, B), write(W, one), websocket:ws_send(W),
    websocket:ws_property(W, status, C), msg(1, 0, text(two), W), websocket:ws_property(W, status, D).
% read each length form, masked and not
t(t22, L) :- r(rlen(0, none, short, M), M, L).
t(t23, L) :- r(rlen(125, [1,2,3,4], short, M), M, L).
t(t24, L) :- r(rlen(126, none, m16, M), M, L).
t(t25, L) :- r(rlen(65535, [9,8,7,6], m16, M), M, L).
t(t26, L) :- r(rlen(65536, none, m64, M), M, L).
t(t27, L) :- r(rlen(65536, [255,0,170,85], m64, M), M, L).
t(t28, L) :- r(rlen(3, [1,2,3,4], m64, M), M, L).
% text, utf-8, rsv
t(t29, L) :- r(( frame(1, 3, 1, [5,6,7,8], short, [104,195,169,226,130,172], F), reads(2, [F], M) ), M, L).
% fragmented messages, a control frame between the fragments
t(t30, L) :- r(( frame(0, 0, 1, none, short, [97,98], F1), frame(0, 0, 0, [1,1,1,1], short, [99], F2),
                 frame(1, 0, 0, none, short, [100,101], F3), reads(2, [F1, F2, F3], M) ), M, L).
t(t31, L) :- r(( frame(0, 0, 1, none, short, [97], F1), frame(1, 0, 10, [3,3,3,3], short, [112,113], F2),
                 frame(1, 0, 0, none, short, [98], F3), reads(2, [F1, F2, F3], M) ), M, L).
t(t32, L) :- r(( frame(0, 0, 1, none, short, [97], F1), frame(1, 0, 9, none, short, [], F2),
                 frame(1, 0, 0, none, short, [98], F3), reads(2, [F1, F2, F3], M) ), M, L).
% bad continuation, a continuation that never comes
t(t33, L) :- r(( frame(0, 0, 1, none, short, [97], F1), frame(1, 0, 1, none, short, [98], F2),
                 reads(1, [F1, F2], M) ), M, L).
t(t34, L) :- r(( frame(0, 0, 1, none, short, [97], F1), reads(1, [F1], M) ), M, L).
% ping, pong, close
t(t35, L) :- r(( frame(1, 0, 9, [1,2,3,4], short, [97,98], F1), frame(1, 0, 10, none, short, [99], F2),
                 reads(3, [F1, F2], M) ), M, L).
t(t36, L) :- r(( frame(1, 0, 8, [1,2,3,4], short, [3,232,98], F1), reads(1, [F1], M) ), M, L).
t(t37, L) :- r(( frame(1, 0, 8, none, short, [3,232], F1), reads(2, [F1], M) ), M, L).
% a header without its second byte, and an empty input
t(t38, L) :- r(rd([[129]], [mode(server)], hdr(H)), H, L).
hdr(O-R, W) :- websocket:ws_read_header(W, O, R).
t(t39, L) :- r(rd([], [mode(server)], hdr(H)), H, L).
% an unread message is read over by the next header
t(t40, L) :- r(( frame(1, 0, 1, none, short, [97,98,99], F1), frame(1, 0, 2, none, short, [100], F2),
                 rd([F1, F2], [mode(server)], skip(M)) ), M, L).
skip(O-M, W) :- websocket:ws_read_header(W, O, _), get_code(W, _), one(W, M).
% reading before the header
t(t41, L) :- r(( frame(1, 0, 1, none, short, [97], F1), rd([F1], [mode(server)], early(C)) ), C, L).
early(C, W) :- get_byte(W, C).
% properties
t(t42, L) :- r(wr([mode(server)], props(P)), P, L).
props([S, A, B], W) :-
    websocket:ws_property(W, subprotocol, S), websocket:ws_set(W, subprotocol, chat),
    websocket:ws_property(W, subprotocol, A), websocket:ws_property(W, status, B).
t(t43, L) :- r(wr([subprotocol(soap)], prop1(subprotocol, V)), V, L).
prop1(P, V, W) :- websocket:ws_property(W, P, V).
t(t44, L) :- r(wr([], prop1(colour, V)), V, L).
t(t45, L) :- r(wr([], prop1(7, V)), V, L).
t(t46, L) :- r(wr([], set1(colour, red)), x, L).
set1(P, V, W) :- websocket:ws_set(W, P, V).
t(t47, L) :- r(wr([], set1(subprotocol, 7)), x, L).
t(t48, L) :- r(wr([], set1(status, idle)), x, L).
t(t49, L) :- r(wr([], set1("subprotocol", a)), x, L).
% not a websocket stream
t(t50, L) :- r(on_plain(websocket:ws_property, status, V), V, L).
on_plain(M:G, A, V) :- open(lk_s13h2_f, write, P, [type(binary)]), call(M:G, P, A, V).
t(t51, L) :- r(( current_output(S), websocket:ws_send(S) ), x, L).
t(t52, L) :- r(websocket:ws_property(nostream, status, V), V, L).
t(t53, L) :- r(wr([], isws(B)), B, L).
isws(y, W) :- websocket:is_ws_stream(W).
t(t54, L) :- r(( current_output(S), websocket:is_ws_stream(S) ), x, L).
t(t55, L) :- r(websocket:is_ws_stream(f(x)), x, L).
% state errors
t(t56, L) :- r(wr([mode(server)], twice), x, L).
twice(W) :- websocket:ws_start_message(W, 1, 0), websocket:ws_start_message(W, 1, 0).
% ws_send/1 on an idle writer: a row of the kernel only (k/2), so t57 has no row here
k(k57, L) :- r(wr([mode(server)], send_idle), x, L).
send_idle(W) :- websocket:ws_send(W).
t(t58, L) :- r(rd([], [mode(server)], send_idle), x, L).
t(t59, L) :- r(wr([mode(server)], hdr(H)), H, L).
t(t60, L) :- r(rd([], [mode(server)], start(1, 0)), x, L).
start(O, R, W) :- websocket:ws_start_message(W, O, R).
t(t61, L) :- r(wr([], start(16, 0)), x, L).
t(t62, L) :- r(wr([], start(-1, 0)), x, L).
t(t63, L) :- r(wr([], start(a, 0)), x, L).
t(t64, L) :- r(wr([], start(1, b)), x, L).
t(t65, L) :- r(rd([], [], bound_op), x, L).
bound_op(W) :- websocket:ws_read_header(W, 1, _).
t(t66, L) :- r(rd([], [], bound_rsv), x, L).
bound_rsv(W) :- websocket:ws_read_header(W, _, 0).
% options of ws_open/3
t(t67, L) :- r(wr([mode(foo)], nothing), x, L).
t(t68, L) :- r(wr([mode(1)], nothing), x, L).
t(t69, L) :- r(wr([buffer_size(-1)], nothing), x, L).
t(t70, L) :- r(wr([buffer_size(a)], nothing), x, L).
t(t71, L) :- r(wr([close_parent(maybe)], nothing), x, L).
t(t72, L) :- r(wr([subprotocol(1)], nothing), x, L).
t(t73, L) :- r(( current_output(S), websocket:ws_open(S, bound, []) ), x, L).
t(t74, L) :- r(websocket:ws_open(nostream, _, []), x, L).
% close with and without close_parent
t(t75, L) :- r(parent(true, X), X, L).
t(t76, L) :- r(parent(false, X), X, L).
parent(Close, x(Open, B)) :-
    open(lk_s13h2_f, write, P, [type(binary)]),
    websocket:ws_open(P, W, [mode(server), close_parent(Close)]),
    msg(1, 0, text(a), W), close(W),
    ( catch(put_byte(P, 33), _, fail) -> Open = open, close(P) ; Open = closed ),
    file_bytes(B).
% a message that is not sent is not written
t(t77, L) :- r(( wr([mode(server)], unsent), file_bytes(B) ), B, L).
unsent(W) :- websocket:ws_start_message(W, 1, 0), write(W, lost).
% the mask predicate fails: the C library's random numbers; the payload, unmasked
t(t78, L) :- r(fallback(P), P, L).
fallback(P) :-
    retractall(websocket:ws_mask(_)),
    wr([mode(client)], msg(1, 0, text(abcde))),
    assertz(websocket:ws_mask(305419896)),
    file_bytes([129, 133, A, B, C, D|Data]), xor(Data, 0, [A, B, C, D], P).
