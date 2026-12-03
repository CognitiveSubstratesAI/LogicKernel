% ORIGINAL: rows for fill_buffer/1, read_pending_codes/3, read_pending_chars/3 and peek_string/3 (os/pl-file.c) over every
% encoding read_pending_input handles; test_pio_swipl.jl runs them (and test_pio_lazy_swipl.pl's rows over library(pure_input)).
% Each `tN(R)` is one row; the file lk_pio is written in the encoding the row names and opened without a BOM check.
r(G, T, R) :- catch(( G -> R = yes(T) ; R = no ), error(F, _), ( norm(F, F1), R = raised(F1) )).
norm(permission_error(A, B, _), permission_error(A, B)) :- !.
norm(F, F).
put(Enc, Cs) :- open(lk_pio, write, W, [encoding(Enc)]), format(W, '~s', [Cs]), close(W).
in(Enc, Cs, S, G) :- put(Enc, Cs), open(lk_pio, read, S, [encoding(Enc), bom(false)]),
    ( catch(G, E, true) -> Ok = yes ; Ok = no ), close(S), ( nonvar(E) -> throw(E) ; Ok == yes ).
pos(S, P) :- '$stream_property'(S, position(P)).
drain(S, Ns) :- fill_buffer(S), read_pending_codes(S, Cs, []),
    ( Cs == [] -> Ns = [] ; length(Cs, N), Ns = [N|Ns1], drain(S, Ns1) ).
as(0, []) :- !.
as(N, [0'a|T]) :- N1 is N-1, as(N1, T).
ws(0, []) :- !.
ws(N, [8364|T]) :- N1 is N-1, ws(N1, T).

t1(R) :- in(utf8, `abc`, S, r(( fill_buffer(S), read_pending_codes(S, C, []), fill_buffer(S), read_pending_codes(S, D, T) ), [C,D,T], R)).
t2(R) :- in(utf8, `abc`, S, r(( fill_buffer(S), read_pending_chars(S, C, []) ), C, R)).
t3(R) :- in(utf8, `abc`, S, r(( fill_buffer(S), read_pending_codes(S, C, T), T = [0'z] ), C, R)).
t4(R) :- in(utf8, `abc`, S, r(( read_pending_codes(S, C, T) ), [C,T], R)).
t5(R) :- in(utf8, `a\nb`, S, r(( fill_buffer(S), read_pending_codes(S, C, []), pos(S, P) ), [C,P], R)).
t6(R) :- in(utf8, [97,233,8364,128512], S, r(( fill_buffer(S), read_pending_codes(S, C, []), pos(S, P) ), [C,P], R)).
t7(R) :- in(iso_latin_1, [97,233,255], S, r(( fill_buffer(S), read_pending_codes(S, C, []), pos(S, P) ), [C,P], R)).
t8(R) :- in(ascii, `ab`, S, r(( fill_buffer(S), read_pending_chars(S, C, []), pos(S, P) ), [C,P], R)).
t9(R) :- in(octet, [0,200,255], S, r(( fill_buffer(S), read_pending_codes(S, C, []), pos(S, P) ), [C,P], R)).
t10(R) :- in(utf16le, [97,8364,128512], S, r(( fill_buffer(S), read_pending_codes(S, C, []), pos(S, P) ), [C,P], R)).
t11(R) :- in(utf16be, [97,8364,128512], S, r(( fill_buffer(S), read_pending_codes(S, C, []), pos(S, P) ), [C,P], R)).
t12(R) :- in(wchar_t, [97,8364,128512], S, r(( fill_buffer(S), read_pending_codes(S, C, []), pos(S, P) ), [C,P], R)).
t13(R) :- in(utf8, `a\r\nb`, S, r(( fill_buffer(S), read_pending_codes(S, C, []), pos(S, P) ), [C,P], R)).
t14(R) :- as(100, Cs), in(utf8, Cs, S, r(( set_stream(S, buffer_size(25)), drain(S, Ns) ), Ns, R)).
t15(R) :- ws(20, Cs), in(utf8, Cs, S, r(( set_stream(S, buffer_size(25)), drain(S, Ns), pos(S, P) ), [Ns,P], R)).
t16(R) :- ws(20, Cs), in(utf16le, Cs, S, r(( set_stream(S, buffer_size(25)), drain(S, Ns) ), Ns, R)).
t17(R) :- in(utf8, `abcdef`, S, r(( peek_string(S, 3, Str), get_char(S, C) ), [Str,C], R)).
t18(R) :- in(utf8, `abcdef`, S, r(( peek_string(S, 10, Str), peek_string(S, 0, Z), get_char(S, C) ), [Str,Z,C], R)).
t19(R) :- in(utf8, [97,233,8364,128512,98], S, r(( peek_string(S, 3, A), peek_string(S, 9, B) ), [A,B], R)).
t20(R) :- as(100, Cs), in(utf8, Cs, S, r(( set_stream(S, buffer_size(25)), peek_string(S, 60, Str), string_length(Str, N), get_char(S, C) ), [N,C], R)).
t21(R) :- in(utf8, `abc`, S, r(peek_string(S, a, _), x, R)).
t22(R) :- in(utf8, `abc`, S, r(peek_string(S, -1, _), x, R)).
t23(R) :- in(utf8, ``, S, r(( peek_string(S, 5, Str), at_end_of_stream(S) ), Str, R)).
t24(R) :- put(utf8, `abc`), open(lk_pio, read, S, [buffer(false)]), r(fill_buffer(S), x, R), close(S).
t25(R) :- r(fill_buffer(lk_no_such_stream), x, R).
t26(R) :- put(utf8, `abc`), open(lk_pio, write, S), r(fill_buffer(S), x, R), close(S).
t27(R) :- in(utf8, ``, S, r(( fill_buffer(S), fill_buffer(S), read_pending_codes(S, C, T) ), [C,T], R)).
t28(R) :- in(utf8, `abc`, S, r(( fill_buffer(S), get_code(S, C1), read_pending_codes(S, Cs, []) ), [C1,Cs], R)).
t29(R) :- in(utf8, `abc`, S, r(( fill_buffer(S), \+ read_pending_codes(S, [0'x|_], []), pos(S, P), get_code(S, C) ), [P,C], R)).
t30(R) :- in(utf8, `abc`, S, r(( fill_buffer(S), read_pending_chars(S, [a,B|_], []), read_pending_chars(S, D, T) ), [B,D,T], R)).
t31(R) :- in(utf8, `abc`, S, r(( fill_buffer(S), peek_string(S, 2, P2), read_pending_codes(S, C, []) ), [P2,C], R)).
t32(R) :- put(utf8, `abc`), open(lk_pio, read, S), set_stream(S, buffer(false)), r(fill_buffer(S), x, R), close(S).
