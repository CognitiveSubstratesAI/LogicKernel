% The rows of test_s13h1_swipl.jl: the foreign library http_stream (packages/http/http_stream.c with http_chunked.c and
% stream_range.c): the chunked transfer encoding and range limited streams. ONE program on both sides; the files are
% written in the working directory.
:- use_foreign_library(foreign(http_stream)).
:- discontiguous t/2.
:- dynamic left/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% errors: the formal term only; of an I/O error the operation (its message is the C library's `errno` text), and a
% stream culprit by its blob type
norm(ex(error(io_error(Op, _), _)), R) :- !, R = io(Op).
norm(ex(error(domain_error(D, S), _)), ex(domain_error(D, stream))) :- blob(S, stream), !.
norm(ex(error(permission_error(A, B, S), _)), ex(permission_error(A, B, stream))) :- blob(S, stream), !.
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

file(lk_s13h1_in).
put_bytes(Text) :-
    file(F), open(F, write, S, [type(binary)]), format(S, "~s", [Text]), close(S).

% the decoded text of the chunked bytes Text
dechunk(Text, Data) :-
    put_bytes(Text),
    file(F), open(F, read, In),
    http_chunked_open(In, C, []),
    call_cleanup(read_string(C, _, Data), (close(C), close(In))).

% the bytes a chunked output stream writes for Goal
enchunk(Goal, Options, Bytes) :-
    Out = lk_s13h1_out,
    open(Out, write, S, [type(binary)]),
    http_chunked_open(S, C, Options),
    call(Goal, C),
    close(C),
    close(S),
    open(Out, read, In, [type(binary)]),
    call_cleanup(read_string(In, _, Bytes), close(In)).

two_flushes(C) :- write(C, hello), flush_output(C), write(C, world).
many(N, C) :- forall(between(1, N, _), put_char(C, a)).
with_ext(C) :- write(C, hello), http_chunked_flush(C, [a=1, b-two]).
with_trailer(C) :- write(C, hi), http_chunked_add_trailer(C, 'X-Key', value).
two_trailers(C) :-
    http_chunked_add_trailer(C, 'X-A', one), http_chunked_add_trailer(C, 'X-B', two).

t(t01, L) :- r(dechunk("3\r\nabc\r\n4\r\ndefg\r\n0\r\n\r\n", D), D, L).
t(t02, L) :- r(dechunk("3;x=1\r\nabc\r\n0\r\n\r\n", D), D, L).
t(t03, L) :- r(dechunk("A\r\n0123456789\r\n0\r\nX-A: 1\r\nX-B: 2\r\n\r\n", D), D, L).
t(t04, L) :- r(dechunk("-1\r\nabc\r\n", D), D, L).
t(t05, L) :- r(dechunk("zz\r\n", D), D, L).
t(t06, L) :- r(dechunk("5\r\nab", D), D, L).
t(t07, L) :- r(dechunk("3\r\nabcXX0\r\n\r\n", D), D, L).
t(t08, L) :- r(dechunk("", D), D, L).
t(t09, L) :- r(dechunk("0\r\nX-A: 1\r\n", D), D, L).
t(t10, L) :- r(enchunk(two_flushes, [], B), B, L).
t(t11, L) :-
    r(( enchunk(many(5000), [max_chunk_size(1000)], B), string_length(B, N),
        sub_string(B, 0, 8, _, H) ), N-H, L).
t(t12, L) :- r(enchunk(with_ext, [], B), B, L).
t(t13, L) :- r(enchunk(with_trailer, [], B), B, L).
t(t14, L) :- r(enchunk(two_trailers, [], B), B, L).
t(t15, L) :-
    r(( put_bytes("x"), file(F), open(F, read, In), http_chunked_open(In, C, []),
        ( http_is_chunked(C) -> A = true ; A = false ),
        ( http_is_chunked(In) -> B = true ; B = false ),
        close(C), close(In) ), A-B, L).
t(t16, L) :-
    r(( put_bytes("x"), file(F), open(F, read, In),
        call_cleanup(http_chunked_open(In, _, [max_chunk_size(0)]), close(In)) ), true, L).
t(t17, L) :-
    r(( put_bytes("x"), file(F), open(F, read, In),
        call_cleanup(http_chunked_open(In, _, [max_chunk_size(a)]), close(In)) ), true, L).
t(t18, L) :- r(http_chunked_open(no_such_stream, _, []), true, L).
t(t19, L) :-
    r(( put_bytes("x"), file(F), open(F, read, In),
        call_cleanup(http_chunked_add_trailer(In, k, v), close(In)) ), true, L).
t(t20, L) :-
    r(( put_bytes("0\r\n\r\n"), file(F), open(F, read, In),
        http_chunked_open(In, C, [close_parent(true)]), close(C),
        ( is_stream(In) -> A = open ; A = closed ) ), A, L).

% the two reads: through the range, then what is left of the parent
range(Options, A, B) :-
    put_bytes("abcdefgh"),
    file(F), open(F, read, In),
    stream_range_open(In, R, Options),
    read_string(R, _, A),
    close(R),
    read_string(In, _, B),
    close(In).

seen(S, Left) :- assertz(left(S, Left)).
boom(_, _) :- throw(boom).
nope(_, _) :- fail.

t(t21, L) :- r(range([size(3)], A, B), A-B, L).
t(t22, L) :- r(range([size(20)], A, B), A-B, L).
t(t23, L) :- r(range([size(0)], A, B), A-B, L).
t(t24, L) :- r(range([size(-1)], A, B), A-B, L).
t(t25, L) :- r(range([size(a)], A, B), A-B, L).
t(t26, L) :-
    r(( put_bytes("abcdefgh"), file(F), open(F, read, In),
        stream_range_open(In, R, [size(5), onclose(seen)]),
        get_char(R, C1), get_char(R, C2), close(R), close(In),
        retract(left(S, N)), ( S == In -> Same = same ; Same = other ) ), [C1, C2, N, Same], L).
t(t27, L) :- r(range([size(2), onclose(boom)], A, B), A-B, L).
t(t28, L) :- r(range([size(2), onclose(nope)], A, B), A-B, L).
t(t29, L) :-
    r(( put_bytes("x"), file(F), open(F, read, In), stream_range_open(In, x, [size(1)]) ),
      true, L).
t(t30, L) :- r(http_stream_debug(0), true, L).

% the error of an onclose hook stays with the parent stream
after_close(Hook, A, B) :-
    put_bytes("abcdefgh"),
    file(F), open(F, read, In),
    stream_range_open(In, R, [size(2), onclose(Hook)]),
    read_string(R, _, _),
    catch(close(R), E1, true),
    norm(ex(E1), A),
    catch((read_string(In, _, S), B0 = yes(S)), E2, B0 = ex(E2)),
    norm(B0, B),
    catch(close(In), _, true).

t(t31, L) :- r(after_close(boom, A, B), A-B, L).
t(t32, L) :- r(after_close(nope, A, B), A-B, L).

% the size is a C `int`; no size option is size 0
t(t33, L) :- r(range([], A, B), A-B, L).
t(t34, L) :- r(range([size(3000000000)], A, B), A-B, L).
t(t35, L) :- r(range(foo, A, B), A-B, L).
t(t36, L) :- r(range([size(2), foo(bar)], A, B), A-B, L).

% the parent reads octets while the range is open and gets its encoding back; the range stream may switch
encodings(Codes-E0-E) :-
    put_bytes([0xc3, 0xa9, 0xc3, 0xa9, 0'x]),
    file(F), open(F, read, In, [encoding(utf8)]),
    stream_range_open(In, R, [size(4)]),
    stream_property(In, encoding(E0)),
    set_stream(R, encoding(utf8)),
    read_string(R, _, S), string_codes(S, Codes),
    close(R),
    stream_property(In, encoding(E)),
    close(In).

% a control request the range does not answer goes to the parent
file_number(Same) :-
    put_bytes("abc"), file(F), open(F, read, In),
    stream_property(In, file_no(N)),
    stream_range_open(In, R, [size(1)]),
    ( stream_property(R, file_no(M)), M == N -> Same = same ; Same = other ),
    close(R), close(In).

t(t37, L) :- r(encodings(A), A, L).
t(t38, L) :- r(file_number(A), A, L).
t(t39, L) :-
    r(( file(F), open(F, write, Out), stream_range_open(Out, _, [size(1)]) ), true, L).

% chunk sizes as strtol reads them; an empty size line is the last chunk
t(t40, L) :- r(dechunk(" 0x3\r\nabc\r\n0\r\n\r\n", D), D, L).
t(t41, L) :- r(dechunk("10000000000000000\r\nabc\r\n", D), D, L).
t(t42, L) :- r(dechunk("3\r\nabc\r\n\r\n\r\n", D), D, L).
t(t43, L) :- r(dechunk("3\r\nabc\r\n0\r\nX: 1\r\n\r\n", D), D, L).

% the extensions of a chunk: what is refused
ext(E, C) :- write(C, hello), http_chunked_flush(C, E).

% the bytes written, or the error, of an extension list E
flushed(E, R) :-
    open(lk_s13h1_out, write, S, [type(binary)]),
    http_chunked_open(S, C, []),
    catch((ext(E, C), R0 = ok), Ex, norm(ex(Ex), R0)),
    catch(close(C), _, true), catch(close(S), _, true),
    R = R0.

t(t44, L) :- r(flushed(foo, R), R, L).
t(t45, L) :- r(flushed([a], R), R, L).
t(t46, L) :- r(flushed([a=f(x)], R), R, L).
t(t47, L) :- r(flushed([a=1|b], R), R, L).
t(t48, L) :- r(enchunk(utf_trailer, [], B), B, L).
utf_trailer(C) :- http_chunked_add_trailer(C, 'K\u00e9', 'v\u00e9').

t(t49, L) :- r(http_is_chunked(no_such_stream), true, L).
t(t50, L) :-
    r(( put_bytes("x"), file(F), open(F, read, In), http_chunked_open(In, C, []),
        ( http_chunked_add_trailer(C, f(k), v) -> A = added ; A = refused ),
        close(C), close(In) ), A, L).
t(t51, L) :-
    r(( put_bytes("0\r\n\r\nrest"), file(F), open(F, read, In),
        http_chunked_open(In, C, []), read_string(C, _, D), close(C),
        read_string(In, _, Rest), close(In) ), D-Rest, L).
t(t52, L) :-
    r(( put_bytes("x"), file(F), open(F, read, In),
        call_cleanup(http_chunked_open(In, _, [close_parent(maybe)]), close(In)) ), true, L).
t(t53, L) :-
    r(( put_bytes("abc"), file(F), open(F, read, In), stream_property(In, file_no(N)),
        http_chunked_open(In, C, []),
        ( stream_property(C, file_no(M)), M == N -> Same = same ; Same = other ),
        close(C), close(In) ), Same, L).
% a failed unification takes the filter off again, after the trailer of an output stream
t(t54, L) :-
    r(( open(lk_s13h1_out, write, S, [type(binary)]),
        catch(http_chunked_open(S, x, []), error(Ex, _), true),
        write(S, after), close(S),
        open(lk_s13h1_out, read, In, [type(binary)]), read_string(In, _, B), close(In) ),
      Ex-B, L).
t(t55, L) :-
    r(( put_bytes("x"), file(F), open(F, read, In),
        call_cleanup(http_chunked_open(In, _, [max_chunk_size(3000000000)]), close(In)) ), true, L).
