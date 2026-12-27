% The rows of test_s13divstr7_swipl.jl: r(Name, Result). all/1 answers one line per row.
dec(Bytes, Enc, R) :- catch((string_bytes(S, Bytes, Enc), string_codes(S, R)), error(R, _), true).
enc(Text, Enc, R) :- catch(string_bytes(Text, R, Enc), error(R, _), true).
r(u16le_pair, R) :- dec([0x3d, 0xd8, 0x00, 0xde], utf16le, R).
r(u16be_pair, R) :- dec([0xd8, 0x3d, 0xde, 0x00], utf16be, R).
r(u16le_a_pair, R) :- dec([0x41, 0x00, 0x3d, 0xd8, 0x00, 0xde], utf16le, R).
r(u16le_trail, R) :- dec([0x00, 0xde], utf16le, R).
r(u16le_lead, R) :- dec([0x3d, 0xd8], utf16le, R).
r(u16le_wide, R) :- dec([0x41, 0x00, 0x42, 0x01], utf16le, R).
r(u16be_wide, R) :- dec([0x00, 0x41, 0x01, 0x42], utf16be, R).
r(u16le_latin, R) :- dec([0x41, 0x00, 0xe9, 0x00], utf16le, R).
r(u16le_odd, R) :- dec([0x41, 0x00, 0xe9], utf16le, R).
r(u16le_none, R) :- dec([], utf16le, R).
r(u8_cut, R) :- dec([0xc3], utf8, R).
r(u8_bad, R) :- dec([0xe2, 0x82, 0x41], utf8, R).
r(u8_surrogate, R) :- dec([0xed, 0xa0, 0x80], utf8, R).
r(u8_high, R) :- dec([0xf4, 0x90, 0x80, 0x80], utf8, R).
r(to_u16be, R) :- enc("a\x1F600\", utf16be, R).
r(to_u16le, R) :- enc("a\xe9\\x1F600\", utf16le, R).
r(to_u16le_latin, R) :- enc("a\xe9\", utf16le, R).
r(to_ascii, R) :- enc("a\xe9\", ascii, R).
r(to_octet, R) :- enc("a\x100\", octet, R).
r(to_utf8, R) :- enc("a\xe9\\x100\", utf8, R).
r(codes_wide, L) :- atom_codes('a\xe9\\x1F600\', L).
r(chars_wide, L) :- atom_chars('a\xe9\\x1F600\', L).
r(codes_none, L) :- atom_codes('', L).
r(codes_partial, X-T) :- string_codes("abc", [X|T]).
r(chars_partial, [X, Y, T]) :- atom_chars(abc, [X, Y|T]).
r(chars_full, X) :- atom_chars(abc, [a, X, c]).
r(chars_long, L) :- L = [_, _, _, _], atom_chars(abc, L).
r(chars_short, L) :- L = [_, _], atom_chars(abc, L).
r(codes_shared, X) :- atom_codes(aba, [X, _, X]).
r(codes_unshared, X) :- atom_codes(abc, [X, _, X]).
r(chars_frozen, H-L) :- freeze(L, L = [H|_]), atom_chars(ab, L).
r(chars_refused, L) :- freeze(L, L = [b|_]), atom_chars(ab, L).
r(chars_inner, T) :- freeze(T, T = [c]), atom_chars(abc, [a, b|T]).
r(pending, L-N) :- open_string("abc", S), fill_buffer(S), read_pending_codes(S, L, T), close(S), length(L, N0), N = N0, T = [].
r(pending_chars, L) :- open_string("abc", S), fill_buffer(S), read_pending_chars(S, L, T), close(S), T = [x].
r(pending_bound, L) :- open_string("abc", S), fill_buffer(S), L = [_, _, _, 0'd|_], read_pending_codes(S, L, T), close(S), T = [_], !.
r(peek_u16_end, R) :- peek([0x41, 0x00, 0x42, 0x01], utf16le, 10, R).
r(peek_u16_pair, R) :- peek([0x41, 0x00, 0x3d, 0xd8, 0x00, 0xde], utf16le, 10, R).
r(peek_u16be_end, R) :- peek([0x00, 0x41, 0x00, 0xe9], utf16be, 10, R).
r(peek_u8, R) :- peek([0xc3, 0xa9, 0x42, 0x43], utf8, 2, R).
r(peek_octet, R) :- peek([0xc3, 0xa9, 0x42], octet, 2, R).
% o(Name, Result): a UTF-16 stream with the characters asked for; swipl has no answer, own/1 is this port's
o(own_u16, R) :- peek([0x41, 0x00, 0x42, 0x01, 0x43, 0x00], utf16le, 2, R).
o(own_u16_latin, R) :- peek([0x41, 0x00, 0x42, 0x00], utf16le, 1, R).
o(own_u16_pair, R) :- peek([0x41, 0x00, 0x3d, 0xd8, 0x00, 0xde], utf16le, 1, R).
peek(Bytes, Enc, N, R) :-
    tmp_file(d7, F), open(F, write, W, [type(binary)]), forall(member(B, Bytes), put_byte(W, B)), close(W),
    open(F, read, S, [encoding(Enc), bom(false)]),
    catch((peek_string(S, N, X), string_codes(X, R)), error(R, _), true), close(S), delete_file(F).
own(A) :- findall(N-R, (clause(o(N, _), _), once(o(N, R))), L), format(atom(A), "~q", [L]).
all(A) :- findall(L, (clause(r(N, _), _), (catch(r(N, R), E, R = raised(E)) -> true ; R = failed), format(atom(L), "~w: ~q", [N, R])), Ls), atomic_list_concat(Ls, '\n', A).
