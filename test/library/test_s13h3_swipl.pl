% The rows of test_s13h3_swipl.jl: the foreign library http_stream (packages/http/multipart.c and cgi_stream.c): the
% multipart/form-data stream and the CGI stream. ONE program on both sides; the files are written in the working
% directory. The rows t28 and after use the chunked transfer encoding of the CGI stream.
:- use_foreign_library(foreign(http_stream)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% errors: the formal term only; of an I/O error the operation, and a stream culprit by its blob type
norm(ex(error(io_error(Op, _), _)), R) :- !, R = io(Op).
norm(ex(error(permission_error(A, B, S), _)), ex(permission_error(A, B, stream))) :- blob(S, stream), !.
norm(ex(error(type_error(Ty, S), _)), ex(type_error(Ty, stream))) :- blob(S, stream), !.
norm(ex(error(domain_error(D, S), _)), ex(domain_error(D, stream))) :- blob(S, stream), !.
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

in_file(lk_s13h3_in).
out_file(lk_s13h3_out).

put_bytes(Text) :-
    in_file(F), open(F, write, S, [type(binary)]), format(S, "~s", [Text]), close(S).

% run Goal on the multipart stream over the bytes Text
multi(Text, Options, Goal) :-
    put_bytes(Text),
    in_file(F), open(F, read, In),
    call_cleanup(multi_(In, Options, Goal), close(In)).
multi_(In, Options, Goal) :-
    multipart_open(In, M, Options),
    call_cleanup(call(Goal, M), close(M)).

parts([P|Ps], M) :-
    read_string(M, _, P),
    ( multipart_open_next(M) -> parts(Ps, M) ; Ps = [] ).

xx(Text, Parts) :- multi(Text, [boundary('XX')], parts(Parts)).

one_read(S, M) :- read_string(M, _, S).
next_now(ok, M) :- multipart_open_next(M).
next_after_read(C, M) :- get_char(M, C), multipart_open_next(M).
small(Ps, M) :- set_stream(M, buffer_size(4)), parts(Ps, M).

not_multipart(X) :-
    put_bytes("x"), in_file(F), open(F, read, In),
    call_cleanup((multipart_open_next(In) -> X = yes ; X = no), close(In)).

parent_state(Close, State) :-
    put_bytes("--XX\r\nab\r\n--XX--"), in_file(F), open(F, read, In),
    multipart_open(In, M, [boundary('XX'), close_parent(Close)]),
    read_string(M, _, _),
    close(M),
    ( is_stream(In) -> State = open, close(In) ; State = closed ).

t(t01, L) :- r(xx("--XX\r\nfirst\r\n--XX\r\nsecond\r\n--XX--\r\n", P), P, L).
t(t02, L) :- r(xx("preamble\r\nmore\r\n--XX\r\nbody\r\n--XX--", P), P, L).
t(t03, L) :- r(xx("--XX\r\na\rb\r\n-c\r\n--XY\r\nd\r\n\r\n--XX--", P), P, L).
t(t04, L) :- r(xx("--XX\r\nunfinished", P), P, L).
t(t05, L) :- r(xx("--XXzz", P), P, L).
t(t06, L) :- r(multi("--XX\r\nab\r\n--XX--", [boundary("XX")], next_now(C)), C, L).
t(t07, L) :- r(not_multipart(X), X, L).
t(t08, L) :- r(multi("--XX\r\nabcdefgh\r\n-\r\n--Xijk\r\n--XX\r\nz\r\n--XX--", [boundary('XX')], small(P)), P, L).
t(t09, L) :- r(parent_state(true, S), S, L).
t(t10, L) :- r(parent_state(false, S), S, L).
t(t11, L) :- r(multi("abc", [], one_read(S)), S, L).
t(t12, L) :- r(multi("x", [boundary(f(x))], one_read(S)), S, L).
t(t13, L) :- r(multi("x", [close_parent(maybe)], one_read(S)), S, L).
t(t14, L) :- r(multi("--XX\r\n\r\n--XX--", [boundary('XX')], parts(P)), P, L).

% The kernel only (test_s13h3_swipl.jl, not a row): without boundary/1 the parser refuses a CR in the part data.
no_boundary(L) :- r(multi("\r\nab\r\ncd", [], one_read(S)), S, L).

% the bytes a CGI stream sends for Goal, run with the options Options
cgi(Goal, Hook, Options, Bytes) :-
    out_file(F),
    open(F, write, S, [type(binary)]),
    cgi_open(S, C, Hook, Options),
    call(Goal, C),
    close(C),
    close(S),
    open(F, read, In, [type(binary)]),
    call_cleanup(read_string(In, _, Bytes), close(In)).

hook(header, C) :-
    cgi_property(C, header_codes(H)),
    atom_codes(A, H),
    cgi_set(C, header(got(A))).
hook(send_header, C) :-
    cgi_property(C, header(got(H))),
    cgi_property(C, content_length(Len)),
    cgi_property(C, client(Out)),
    format(Out, "len=~w hdr=~q|", [Len, H]).
hook(close, _).

event_hook(header, C) :- cgi_set(C, transfer_encoding(event_stream)).
event_hook(send_header, C) :- cgi_property(C, client(Out)), format(Out, "H|", []).
event_hook(close, _).

fail_hook(Event, _) :- Event \== header.

reply(C) :- format(C, "Content-type: text/plain\n\nhello", []).
reply_crlf(C) :- format(C, "A: b\r\n\r\nx", []), flush_output(C), format(C, "yz", []).
events(C) :- format(C, "A: b\n\ndata: 1\n\n", []), flush_output(C), format(C, "data: 2\n\n", []).

props(P, C) :-
    format(C, "A: b\n\n12345", []),
    cgi_property(C, request(Req)),
    cgi_property(C, state(St)),
    cgi_property(C, transfer_encoding(TE)),
    cgi_property(C, content_length(Len)),
    cgi_property(C, header_codes(H)),
    atom_codes(HA, H),
    P = [Req, St, TE, Len, HA].

cgi_props(P) :- cgi(props(P), user:hook, [request([method(get), path(x)])], _).

is_cgi(X) :- cgi(check_reply, user:hook, [], _), X = yes.
check_reply(C) :- is_cgi_stream(C), reply(C).

not_cgi(X) :-
    out_file(F), open(F, write, S),
    call_cleanup((is_cgi_stream(S) -> X = yes ; X = no), close(S)).

bad_set(C) :- cgi_set(C, nothing_known(1)).
bad_property(C) :- cgi_property(C, nothing_known(_)).
discarded(C) :- cgi_discard(C), format(C, "A: b\n\n", []), flush_output(C).

% the chunked transfer encoding of the CGI stream
chunk_hook(header, C) :- cgi_set(C, transfer_encoding(chunked)).
chunk_hook(send_header, C) :- cgi_property(C, client(Out)), format(Out, "H|", []).
chunk_hook(close, _).

two_chunks(C) :-
    format(C, "A: b\n\nhello", []), flush_output(C), format(C, "world", []), flush_output(C).
chunk_ext(C) :-
    format(C, "A: b\n\n", []), flush_output(C), format(C, "abc", []), http_chunked_flush(C, [x=y]).
chunk_trailer(C) :-
    format(C, "A: b\n\nabc", []), flush_output(C), http_chunked_add_trailer(C, 'X-T', v).
chunk_asks(C) :-
    format(C, "A: b\n\n", []), flush_output(C),
    ( http_is_chunked(C) -> A = yes ; A = no ),
    cgi_property(C, transfer_encoding(TE)), cgi_property(C, content_length(Len)),
    format(C, "~w ~w ~w", [A, TE, Len]).
plain_asks(C) :-
    format(C, "A: b\n\n", []),
    ( http_is_chunked(C) -> A = yes ; A = no ),
    ( http_chunked_flush(C, []) -> F = yes ; F = no ),
    format(C, "~w ~w", [A, F]).

t(t15, L) :- r(cgi(reply, user:hook, [], B), B, L).
t(t16, L) :- r(cgi(reply_crlf, user:hook, [], B), B, L).
t(t17, L) :- r(cgi(reply, user:hook, [request([method(head)])], B), B, L).
t(t18, L) :- r(cgi(events, user:event_hook, [], B), B, L).
t(t19, L) :- r(cgi_props(P), P, L).
t(t20, L) :- r(is_cgi(X), X, L).
t(t21, L) :- r(not_cgi(X), X, L).
t(t22, L) :- r(cgi(bad_set, user:hook, [], B), B, L).
t(t23, L) :- r(cgi(bad_property, user:hook, [], B), B, L).
t(t24, L) :- r(cgi(discarded, user:hook, [], B), B, L).
t(t25, L) :- r(cgi(reply, user:fail_hook, [], B), B, L).
t(t26, L) :- r(cgi(reply, 42, [], B), B, L).
t(t27, L) :- r(multi("--XX\r\nab\r\n--XX--", [boundary('XX')], next_after_read(C)), C, L).
t(t28, L) :- r(cgi(reply, user:chunk_hook, [], B), B, L).
t(t29, L) :- r(cgi(two_chunks, user:chunk_hook, [], B), B, L).
t(t30, L) :- r(cgi(chunk_ext, user:chunk_hook, [], B), B, L).
t(t31, L) :- r(cgi(chunk_trailer, user:chunk_hook, [], B), B, L).
t(t32, L) :- r(cgi(chunk_asks, user:chunk_hook, [], B), B, L).
t(t33, L) :- r(cgi(plain_asks, user:hook, [], B), B, L).

% S13HTTPM: branches of multipart.c not reached above.
bound_new(X) :-
    put_bytes("x"), in_file(F), open(F, read, In),
    call_cleanup((multipart_open(In, x, []) -> X = yes ; X = no), close(In)).
next_twice(P, M) :- read_string(M, _, P), multipart_open_next(M), multipart_open_next(M).
next_at_end(A, M) :- read_string(M, _, _), ( multipart_open_next(M) -> A = yes ; A = no ).
small_parent(Size, Text, P) :-
    put_bytes(Text), in_file(F), open(F, read, In), set_stream(In, buffer_size(Size)),
    call_cleanup(multi_(In, [boundary('XX')], parts(P)), close(In)).
recode(L, M) :- set_stream(M, encoding(utf8)), read_string(M, _, S), string_codes(S, L).
parent_encoding(Enc, E-Ty) :-
    put_bytes("--XX\r\nab\r\n--XX--"), in_file(F), open(F, read, In, [encoding(Enc)]),
    multipart_open(In, M, [boundary('XX')]),
    read_string(M, _, _),
    close(M),
    stream_property(In, encoding(E)), stream_property(In, type(Ty)), close(In).

t(t34, L) :- r(multi("--XX\r\nab\r\n--XX--", [boundary([0'X,0'X])], parts(P)), P, L).
t(t35, L) :- r(multi("x", [boundary(12)], one_read(S)), S, L).
t(t36, L) :- r(multi("x", [boundary('\x3b1\')], one_read(S)), S, L).
t(t37, L) :- r(multi("x", foo, one_read(S)), S, L).
t(t38, L) :- r(bound_new(X), X, L).
t(t39, L) :- r(xx("--XX\rz", P), P, L).
t(t40, L) :- r(xx("--XX\r\nab\r\n--XX-x", P), P, L).
t(t41, L) :- r(xx("--XX\r\nab\r\n--XXq", P), P, L).
t(t42, L) :- r(xx("--XX\r\nab\r\n--XX\rz\r\n", P), P, L).
t(t43, L) :- r(multi("--XX\r\nab\r\n--XX\r\ncd\r\n--XX--", [boundary('XX')], next_twice(P)), P, L).
t(t44, L) :- r(multi("--XX\r\nab\r\n--XX--", [boundary('XX')], next_at_end(A)), A, L).
t(t45, L) :- r(xx("--X--XX\r\nab\r\n--XX--", P), P, L).
t(t46, L) :- r(xx("--XX\r\na\r\r\n--XX--", P), P, L).
t(t47, L) :- r(small_parent(3, "--XX\r\nabcdefgh\r\n-\r\n--Xijk\r\n--XX\r\nz\r\n--XX--", P), P, L).
t(t48, L) :- r(small_parent(7, "--XX\r\nabcdefgh\r\n-\r\n--Xijk\r\n--XX\r\nz\r\n--XX--", P), P, L).
t(t49, L) :- r(xx("", P), P, L).
t(t50, L) :- r(multi("--XX\r\n\xc3\\xa9\\r\n--XX--", [boundary('XX')], recode(C)), C, L).
t(t51, L) :- r(parent_encoding(utf8, S), S, L).
t(t52, L) :- r(parent_encoding(octet, S), S, L).
t(t53, L) :- r(multi("--XX\r\nab\r\n--XXq", [boundary('XX')], one_read(S)), S, L).
t(t54, L) :- r(xx("--XX\r\nab\r\n--XX\rzcd\r\n--XX--", P), P, L).

% S13HTTPM: the CGI branch of get_chunked_metadata (http_chunked.c).
event_asks(C) :-
    format(C, "A: b\n\n", []), flush_output(C),
    ( http_is_chunked(C) -> A = yes ; A = no ),
    ( http_chunked_add_trailer(C, k, v) -> T = yes ; T = no ),
    format(C, "data: ~w ~w\n\n", [A, T]).
early_asks(C) :-
    ( http_is_chunked(C) -> A = yes ; A = no ),
    format(C, "A: b\n\n~w", [A]).
plain_trailer(C) :-
    format(C, "A: b\n\n", []),
    ( http_chunked_add_trailer(C, k, v) -> T = yes ; T = no ),
    format(C, "~w", [T]).

t(t55, L) :- r(cgi(event_asks, user:event_hook, [], B), B, L).
t(t56, L) :- r(cgi(early_asks, user:chunk_hook, [], B), B, L).
t(t57, L) :- r(cgi(plain_trailer, user:hook, [], B), B, L).

% S13H3B: arguments that are refused, the properties a new stream has, connection/1, a long reply, the state after discard
err(Goal, F) :- catch(Goal, error(E, _), true), E =.. [N, A|_], F = N/A.
start_props(C) :-
    cgi_property(C, request(R)), cgi_property(C, header(H)), cgi_property(C, connection(K)), cgi_property(C, id(I)),
    cgi_property(C, state(S)), (integer(I) -> T = int ; T = I),
    format(C, "A: b\n\n~q", [R-H-K-T-S]).
keep(C) :- cgi_set(C, connection('Keep-Alive')), cgi_property(C, connection(K)), format(C, "A: b\n\n~q", [K]).
set_bad(P, C) :- err(cgi_set(C, P), F), format(C, "A: b\n\n~q", [F]).
prop_bad(P, C) :- err(cgi_property(C, P), F), format(C, "A: b\n\n~q", [F]).
long(C) :- format(C, "A: b\n\n", []), forall(between(1, 3000, I), format(C, "~d,", [I])).
long_size(N-L) :- cgi(long, user:hook, [], B), string_length(B, N), sub_string(B, _, 6, 0, L).
gone(C) :- cgi_discard(C), cgi_property(C, state(S)), throw(state(S)).
twice(I) :- cgi(id_of, user:hook, [], A), cgi(id_of, user:hook, [], B), split(A, X), split(B, Y), I is Y-X.
id_of(C) :- cgi_property(C, id(I)), format(C, "A: b\n\n|~d", [I]).
split(S, N) :- split_string(S, "|", "", L), last_(L, T), number_string(N, T).
last_([X], X) :- !.
last_([_|T], X) :- last_(T, X).

t(t58, L) :- r(( open_null_stream(S), err(cgi_property(S, state(_)), F), close(S) ), F, L).
t(t59, L) :- r(( open_null_stream(S), err(cgi_discard(S), F), close(S) ), F, L).
t(t60, L) :- r(( open_string("x", S), err(cgi_open(S, _, user:hook, []), F), close(S) ), F, L).
t(t61, L) :- r(( open_null_stream(S), err(cgi_open(S, _, user:hook, [nonsense(1)]), F), close(S) ), F, L).
t(t62, L) :- r(cgi(start_props, user:hook, [], B), B, L).
t(t63, L) :- r(cgi(keep, user:hook, [], B), B, L).
t(t64, L) :- r(cgi(set_bad(connection(f(x))), user:hook, [], B), B, L).
t(t65, L) :- r(cgi(prop_bad(state), user:hook, [], B), B, L).
t(t66, L) :- r(long_size(N), N, L).
t(t67, L) :- r(catch(cgi(gone, user:hook, [], _), state(S), true), S, L).
t(t68, L) :- r(twice(I), I, L).
t(t69, L) :- r(( cgi_statistics_(R0, A), cgi(reply, user:hook, [], _), cgi_statistics_(R1, B), N is B-A, M is R1-R0 ), M-N, L).
