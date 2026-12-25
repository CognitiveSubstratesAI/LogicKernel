% The rows of test_s13divstr13_swipl.jl: set_stream/2, wait_for_input/3, read_pending_codes/3 and their neighbours (os/pl-file.c).
% all(-Text): one line `Name-Answer` per row, the answers swipl's. ours(-Text): the same for the rows only the kernel answers.
bytes(Bs) :- open('ds13.bin', write, S, [type(binary)]), forall(member(B, Bs), put_byte(S, B)), close(S).
in(Bs, Opts, S) :- bytes(Bs), open('ds13.bin', read, S, Opts).
full(Bs, Opts, S) :- in(Bs, Opts, S), fill_buffer(S).
pos(S, B/C/L) :- byte_count(S, B), character_count(S, C), line_count(S, L).

% an IRI scheme whose handler fails
ds13_iri(_, _, _) :- fail.
:- register_iri_scheme(dsx, ds13_iri, []).

% read_pending_input
row(pend_empty,    (in([0'a, 0'b], [], S), read_pending_codes(S, X, []), get_char(S, C), read_pending_codes(S, Y, []), close(S)), X/C/Y).
row(pend_tail,     (full([0'a, 0'b], [], S), read_pending_chars(S, X, T), close(S)), X-T).
row(pend_utf8,     (full([0'a, 0xc3], [encoding(utf8)], S), read_pending_codes(S, X, []), pos(S, P), close(S)), X-P).
row(pend_utf16,    (full([0x3d, 0xd8, 0, 0xde, 0'a, 0, 0x3d, 0xd8], [encoding(utf16le), bom(false)], S), read_pending_codes(S, X, []), pos(S, P), close(S)), X-P).
row(pend_utf16be,  (full([0xd8, 0x3d, 0xde, 0, 0, 0'a], [encoding(utf16be), bom(false)], S), read_pending_codes(S, X, []), pos(S, P), close(S)), X-P).
row(pend_wchar,    (full([0'a, 0, 0, 0, 0, 0xf6, 1, 0, 0'b], [encoding(wchar_t), bom(false)], S), read_pending_codes(S, X, []), pos(S, P), close(S)), X-P).
row(pend_octet,    (full([0'a, 0xe9], [type(binary)], S), read_pending_codes(S, X, []), close(S)), X).
row(pend_cr,       (full([0'a, 13, 10, 0'b, 13], [newline(detect)], S), read_pending_codes(S, X, []), stream_property(S, newline(N)), pos(S, P), close(S)), X/N/P).
row(pend_undone,   (full([0'a, 0'b], [], S), \+ read_pending_codes(S, [0'x|_], []), pos(S, P), get_char(S, C), close(S)), P/C).

% wait_for_input
row(wait_no_list,  wait_for_input(foo, _, 0), ok).
row(wait_partial,  wait_for_input([a|_], _, 0), ok).
row(wait_no_str,   wait_for_input([ds13_none], _, 0), ok).
row(wait_timeout,  wait_for_input([], _, foo), ok).
row(wait_int,      wait_for_input([], _, 3000000), ok).
row(wait_big,      wait_for_input([], _, 100000000000000), ok).
row(wait_float,    wait_for_input([], _, 3000000.0), ok).
row(wait_zero,     wait_for_input([], X, 0), X).
row(wait_neg,      wait_for_input([], X, -1.0), X).
row(wait_bound,    wait_for_input([], x, 0), ok).
row(wait_file,     (in([0'a], [], S), wait_for_input([S], L, 0), (L == [S] -> R = same ; R = other), close(S)), R).
row(wait_buffer,   (full([0'a], [], S), wait_for_input([S], L, foo), (L == [S] -> R = same ; R = other), close(S)), R).
row(wait_no_fd,    (open_string("ab", S), wait_for_input([S], _, 0)), ok).

% set_end_of_stream
row(eos_file,      (bytes([0'a, 0'b, 0'c]), open('ds13.bin', update, S), put_char(S, z), flush_output(S), set_end_of_stream(S), close(S), size_file('ds13.bin', N)), N).
row(eos_null,      (open_null_stream(S), set_end_of_stream(S)), ok).

% peek_string, peek, fill_buffer, put_byte
row(peek_pair,     (in([0x3d, 0xd8, 0, 0xde, 0'a, 0], [encoding(utf16le), bom(false)], S), peek_string(S, 100, X)), X).
row(peek_utf16,    (in([0'a, 0, 0'b, 0], [encoding(utf16le), bom(false)], S), peek_string(S, 100, X), close(S)), X).
row(peek_grow,     (in([0'a, 0'b, 0'c, 0'd], [], S), set_stream(S, buffer_size(2)), peek_string(S, 3, X), get_char(S, C), close(S)), X/C).
row(peek_byte,     (in([0'a, 10], [type(binary)], S), get_byte(S, _), peek_byte(S, B), pos(S, P), close(S)), B/P).
row(peek_nbuf,     (in([0'a], [buffer(false)], S), peek_char(S, _)), ok).
row(fill_nbuf,     (in([0'a], [buffer(false)], S), fill_buffer(S)), ok).
row(put_byte_256,  (open_null_stream(S), put_byte(S, 256)), ok).

% set_stream
row(set_no_attr,   (open_null_stream(S), set_stream(S, foo(1))), ok).
row(set_no_term,   (open_null_stream(S), set_stream(S, foo)), ok).
row(set_two,       (open_null_stream(S), set_stream(S, alias(a, b))), ok).
row(set_unbound,   set_stream(_, tty(true)), ok).
row(set_bufsize,   (open_null_stream(S), set_stream(S, buffer_size(0))), ok).
row(set_type,      (open_null_stream(S), set_stream(S, type(foo))), ok).
row(set_enc,       (open_null_stream(S), set_stream(S, encoding(foo))), ok).
row(set_enc_unk,   (open_null_stream(S), set_stream(S, encoding(unknown))), ok).
row(set_newline,   (open_null_stream(S), set_stream(S, newline(foo))), ok).
row(set_detect,    (open_null_stream(S), set_stream(S, newline(detect))), ok).
row(set_reperr,    (open_null_stream(S), set_stream(S, representation_errors(foo))), ok).
row(set_werr,      (open_null_stream(S), set_stream(S, write_errors(foo))), ok).
row(set_linepos,   (open_null_stream(S), set_stream(S, record_position(false)), set_stream(S, line_position(3))), ok).
row(set_position,  (open_null_stream(S), put_char(S, a), set_stream(S, record_position(true)), pos(S, P), set_stream(S, line_position(3)), line_position(S, L)), P/L).
row(set_timeout,   (in([0'a], [], S), set_stream(S, timeout(1.5)), stream_property(S, timeout(A)), set_stream(S, timeout(-1)), stream_property(S, timeout(B)), set_stream(S, timeout(infinite)), stream_property(S, timeout(C)), close(S)), A/B/C).
row(set_bom,       (in([0'a], [bom(false)], S), set_stream(S, encoding(bom))), ok).
row(set_bom_yes,   (in([0xef, 0xbb, 0xbf, 0'a], [bom(false), encoding(octet)], S), set_stream(S, encoding(bom)), stream_property(S, encoding(E)), get_char(S, C), close(S)), E/C).
row(set_pair,      (open_null_stream(S), open('/dev/null', read, R), stream_pair(P, R, S), set_stream(P, alias(ds13p))), ok).
row(set_pair_enc,  (open_null_stream(S), open('/dev/null', read, R), stream_pair(P, R, S), set_stream(P, encoding(utf16le)), stream_property(R, encoding(A)), stream_property(S, encoding(B))), A/B).
row(set_closed,    (open_null_stream(S), close(S), set_stream(S, tty(true))), ok).

% the marked lines of get_stream_handle, freeStream, closeStream and set_stream's locale(L)
row(closed_blob,   (open_null_stream(S), close(S), put_char(S, a)), ok).
row(closed_alias,  (open('/dev/null', read, S, [alias(ds13a)]), close(S), get_char(ds13a, _)), ok).
row(alias_again,   (open('/dev/null', read, S, [alias(ds13b)]), close(S), open('/dev/null', read, R, [alias(ds13b)]), get_char(ds13b, C), close(R)), C).
row(close_full,    (open('/dev/full', write, S, [alias(ds13f)]), put_char(S, a), catch(close(S), error(E, _), true), E =.. [F, A|_], (is_stream(S) -> I = open ; I = closed), (is_stream(ds13f) -> J = open ; J = closed)), F/A/I/J).
row(locale_same,   (locale_create(X, 'C', [thousands_sep('.'), decimal_point(','), grouping([repeat(3)])]), open_null_stream(S), set_stream(S, locale(X)), stream_property(S, locale(L)), (L == X -> R = same ; R = other)), R).
row(locale_used,   (locale_create(X, 'C', [thousands_sep('.'), decimal_point(','), grouping([repeat(3)])]), with_output_to(atom(A), (current_output(S), set_stream(S, locale(X)), format('~:d', [1234567])))), A).
row(locale_none,   (open_null_stream(S), set_stream(S, locale(ds13_none))), ok).

row(iri_fails,     open('dsx://a', read, _), ok).

% swipl has no answer here (an assertion of a debug build, the errno of an earlier call, the order of a hash table)
own(peek_pair_len, (in([0x3d, 0xd8, 0, 0xde, 0'a, 0], [encoding(utf16le), bom(false)], S), peek_string(S, 1, X)), X).
own(peek_len,      (in([0'a, 0, 0'b, 0], [encoding(utf16le), bom(false)], S), peek_string(S, 1, X), close(S)), X).
own(iri_no_errno,  catch(open('dsx://a', read, _), error(_, context(_, M)), true), M).
own(order,         (open_null_stream(A), open_null_stream(B), open_null_stream(C), '$streams_properties'(mode(_), L), findall(S, (member(S-_, L), (S == A ; S == B ; S == C)), Ss), (Ss == [A, B, C] -> R = opened ; R = other)), R).
own(order_all,     (open_null_stream(A), open_null_stream(B), '$streams_properties'(_, L), findall(S, (member(S-_, L), (S == A ; S == B)), Ss), (Ss == [A, B] -> R = opened ; R = other)), R).
own(closed_prop,   (open_null_stream(S), close(S), '$stream_property'(S, mode(_))), ok).

run(G, V, R) :-
    catch((call(G) -> R = yes(V) ; R = no), E, true),
    (   nonvar(E)
    ->  (   E = error(F, _) -> true ; F = E ),
        R = ex(F)
    ;   true
    ).

% a stream, a float or an unbound culprit prints as its kind: no address, no float format, no variable name
text(ex(F), ex(G)) :- compound(F), F =.. [N|As], !, texts(As, Bs), G =.. [N|Bs].
text(R, R).

texts([], []).
texts([A|As], [B|Bs]) :-
    (   var(A) -> B = unbound
    ;   blob(A, stream) -> B = handle
    ;   float(A) -> B = float
    ;   B = A
    ),
    texts(As, Bs).

all(Text) :- findall(N-T, (row(N, G, V), run(G, V, R), text(R, T)), L), lines(L, Text).
ours(Text) :- findall(N-T, (own(N, G, V), run(G, V, R), text(R, T)), L), lines(L, Text).

lines(L, Text) :- with_output_to(atom(Text), forall(member(X, L), (print_row(X), nl))).

print_row(X) :-
    \+ \+ ( numbervars(X, 0, _), write_term(X, [quoted(true), numbervars(true)]) ).
