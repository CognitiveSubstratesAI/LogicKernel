% The rows of test_s13cmemf_swipl.jl: library(memory_file) (packages/clib/memfile.c). ONE program on both sides.
% No row prints a blob (it prints as an address): a blob in an error term is written as its type name.
:- use_module(library(memfile)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), ( hide(F-C, F2-C2), R = ex(F2, C2) )),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

hide(X, Y) :- nonvar(X), blob(X, Type), ( Type == memory_file ; Type == stream ), !, Y = Type.
hide(X, Y) :- compound(X), !, X =.. [N|As], hide_list(As, Bs), Y =.. [N|Bs].
hide(X, X).
hide_list([], []).
hide_list([A|As], [B|Bs]) :- hide(A, B), hide_list(As, Bs).

% (an offset at the start of a line: the C's loop ends before it)
at(H, O, R) :- ( memory_file_line_position(H, L, P, O) -> R = L:P ; R = none ).
% a new memory file holding Text
w(H, Text) :- new_memory_file(H), add(H, write, Text).
add(H, Mode, Text) :- open_memory_file(H, Mode, S), write(S, Text), close(S).
% an atom of character codes (the program holds ASCII only)
cs(A) :- atom_codes(A, [104, 233, 108, 8364, 111]).       % latin, two-byte and three-byte characters
wide(A) :- atom_codes(A, [97, 955, 10, 98]).

% a UTF-8 file with bytes that are no UTF-8
bad(H) :- new_memory_file(H), open_memory_file(H, write, S), set_stream(S, type(binary)),
    put_bytes([97, 128, 129, 98, 226, 130, 99], S), close(S).
put_bytes([], _).
put_bytes([B|Bs], S) :- put_byte(S, B), put_bytes(Bs, S).

% creation, writing, reading back
t(t01, L) :- r(( new_memory_file(H), size_memory_file(H, N), memory_file_to_atom(H, A) ), N-A, L).
t(t02, L) :- r(( w(H, 'hello world'), size_memory_file(H, N), memory_file_to_atom(H, A) ), N-A, L).
t(t03, L) :- r(( w(H, abc), memory_file_to_codes(H, C), memory_file_to_string(H, S) ), C-S, L).
t(t04, L) :- r(( cs(X), w(H, X), size_memory_file(H, N), memory_file_to_codes(H, C) ), N-C, L).
t(t05, L) :- r(( cs(X), w(H, X), size_memory_file(H, N, octet) ), N, L).
t(t06, L) :- r(( w(H, first), add(H, write, two), memory_file_to_atom(H, A) ), A, L).
t(t07, L) :- r(( w(H, abc), add(H, append, def), memory_file_to_atom(H, A) ), A, L).
t(t08, L) :- r(( w(H, abcdef), add(H, update, 'XY'), memory_file_to_atom(H, A) ), A, L).
t(t09, L) :- r(( w(H, abcdef), add(H, insert, 'XY'), memory_file_to_atom(H, A) ), A, L).
t(t10, L) :- r(( w(H, ab), add(H, update, 'WXYZ'), memory_file_to_atom(H, A), size_memory_file(H, N) ), N-A, L).

% insert_memory_file/3, delete_memory_file/3
t(t11, L) :- r(( w(H, abcdef), insert_memory_file(H, 4, 'XY'), memory_file_to_atom(H, A1),
                    insert_memory_file(H, 1, "Q"), memory_file_to_atom(H, A2) ), A1-A2, L).
t(t12, L) :- r(( w(H, abcdef), insert_memory_file(H, 7, x) ), x, L).
t(t13, L) :- r(( cs(X), w(H, X), insert_memory_file(H, 4, y), insert_memory_file(H, 0, X),
                    insert_memory_file(H, 4, z), memory_file_to_codes(H, C) ), C, L).
t(t14, L) :- r(( w(H, abcdef), delete_memory_file(H, 1, 2), memory_file_to_atom(H, A), size_memory_file(H, N) ), N-A, L).
t(t15, L) :- r(( w(H, abcdef), delete_memory_file(H, 4, 100), memory_file_to_atom(H, A) ), A, L).
t(t16, L) :- r(( w(H, abc), delete_memory_file(H, 9, 1) ), x, L).

% atom_to_memory_file/2: read only
t(t17, L) :- r(( atom_to_memory_file('a b c', H), size_memory_file(H, N), memory_file_to_atom(H, A) ), N-A, L).
t(t18, L) :- r(( wide(X), atom_to_memory_file(X, H), size_memory_file(H, N), memory_file_to_codes(H, C) ), N-C, L).
t(t19, L) :- r(( atom_to_memory_file(abc, H), open_memory_file(H, write, _) ), x, L).
t(t20, L) :- r(( atom_to_memory_file(abc, H), insert_memory_file(H, 0, x) ), x, L).

% reading through a stream
t(t21, L) :- r(( atom_to_memory_file('foo(X, "s"). bar.', H), open_memory_file(H, read, S),
                    read(S, T1), read(S, T2), read(S, T3), close(S) ), [T1, T2, T3], L).

% an open file
t(t22, L) :- r(( w(H, abc), open_memory_file(H, read, _), open_memory_file(H, read, _) ), x, L).
t(t23, L) :- r(( new_memory_file(H), open_memory_file(H, write, _), memory_file_to_atom(H, _) ), x, L).
t(t24, L) :- r(( new_memory_file(H), open_memory_file(H, write, _), size_memory_file(H, _) ), x, L).

% freed files
t(t25, L) :- r(( w(H, 'abc.'), open_memory_file(H, read, S, [free_on_close(true)]), read_term(S, T, []),
                 close(S), memory_file_to_atom(H, A) ), T-A, L).
t(t26, L) :- r(( new_memory_file(H), free_memory_file(H), free_memory_file(H) ), x, L).

% argument errors
t(t27, L) :- r(size_memory_file(abc, _), x, L).
t(t28, L) :- r(size_memory_file(_, _), x, L).
t(t29, L) :- r(( new_memory_file(H), open_memory_file(H, sideways, _) ), x, L).
t(t30, L) :- r(( new_memory_file(H), open_memory_file(H, 1, _) ), x, L).
t(t31, L) :- r(( w(H, abc), open_memory_file(H, append, _, [encoding(octet)]) ), x, L).
t(t32, L) :- r(( new_memory_file(H), open_memory_file(H, write, _, [encoding(no_such)]) ), x, L).
t(t33, L) :- r(( new_memory_file(H), open_memory_file(H, write, S, [encoding(octet)]), put_byte(S, 200),
                    put_byte(S, 65), close(S), size_memory_file(H, N), memory_file_to_codes(H, C) ), N-C, L).

% memory_file_substring/5
t(t34, L) :- r(( w(H, abcdefgh), memory_file_substring(H, 2, 3, A, S) ), A-S, L).
t(t35, L) :- r(( w(H, abcdefgh), memory_file_substring(H, 2, N, 1, S) ), N-S, L).
t(t36, L) :- r(( w(H, abcdefgh), memory_file_substring(H, B, 3, 1, S) ), B-S, L).
t(t37, L) :- r(( w(H, abc), memory_file_substring(H, 1, _, _, _) ), x, L).

% memory_file_line_position/4; the one-byte encodings of an atom's file answer otherwise than UTF-8
t(t38, L) :- r(( w(H, 'ab\ncde\nf'), memory_file_line_position(H, 2, 1, O1), memory_file_line_position(H, 3, 0, O2),
                    atom_to_memory_file('ab\ncde\nf', A), memory_file_line_position(A, 2, 1, O3) ), [O1, O2, O3], L).
t(t39, L) :- r(( w(H, 'ab\ncde\nf'), at(H, 4, R1), at(H, 6, R2), at(H, 7, R3), at(H, 8, R4),
                 atom_to_memory_file('ab\ncde\nf', A), at(A, 4, R5), at(A, 6, R6) ), [R1, R2, R3, R4, R5, R6], L).
t(t40, L) :- r(( w(H, abc), memory_file_line_position(H, 0, 0, _) ), x, L).
t(t41, L) :- r(( w(H, 'ab\ncd'), \+ memory_file_line_position(H, 3, 0, _), \+ memory_file_line_position(H, 1, 3, _),
                    \+ memory_file_line_position(H, _, _, 40) ), none, L).

% utf8_position_memory_file/3
t(t42, L) :- r(( cs(X), w(H, X), utf8_position_memory_file(H, P0, Z0), open_memory_file(H, read, S),
                    get_char(S, _), get_char(S, _), utf8_position_memory_file(H, P1, Z1) ), [P0-Z0, P1-Z1], L).
t(t43, L) :- r(( new_memory_file(H), open_memory_file(H, write, S, [encoding(octet)]), close(S),
                    utf8_position_memory_file(H, _, _) ), x, L).

% seeking: an offset from the end is negative, a positive one is refused
t(t44, L) :- r(( w(H, abcdefgh), open_memory_file(H, read, S), seek(S, 2, eof, P), get_char(S, C),
                    seek(S, 1, bof, _), get_char(S, D), close(S),
                    open_memory_file(H, update, U), seek(U, 3, eof, _), write(U, 'Z'), close(U),
                    memory_file_to_atom(H, A) ), [P, C, D, A], L).

% set_stream_position/2 wants the seek function a memory file has (S13FSEEK)
t(t45, L) :- r(( w(H, abcdef), open_memory_file(H, read, S), get_char(S, A), stream_property(S, position(P0)), get_char(S, B), set_stream_position(S, P0), get_char(S, C), close(S) ), [A,B,C], L).
t(t46, L) :- r(( w(H, abc), open_memory_file(H, read, S), catch(seek(S, 100, bof, _), error(F, _), true), close(S) ), F, L).

% memfile.c of 10.1.21: the bytes of an invalid UTF-8 text are characters as the reader decodes them
t(t47, L) :- r(( bad(H), size_memory_file(H, O, octet), memory_file_to_codes(H, C, octet) ), O-C, L).
t(t48, L) :- r(( bad(H), insert_memory_file(H, 2, 'X'), memory_file_to_codes(H, C, octet) ), C, L).
t(t49, L) :- r(( bad(H), delete_memory_file(H, 5, 1), memory_file_to_codes(H, C, octet) ), C, L).
t(t50, L) :- r(( bad(H), memory_file_substring(H, 2, 2, _, S), string_codes(S, C) ), C, L).
% a part behind the gap
t(t51, L) :- r(( w(H, abcdefghij), delete_memory_file(H, 0, 1), memory_file_substring(H, 5, 2, A, S) ), A-S, L).
t(t52, L) :- r(( w(H, abcdefghij), insert_memory_file(H, 3, 'XY'), memory_file_substring(H, 6, 3, A, S1),
                 memory_file_substring(H, 1, 6, B, S2), memory_file_substring(H, 0, 5, C, S3) ), [A-S1,B-S2,C-S3], L).
t(t53, L) :- r(( w(H, 'ab\ncd\nef\ngh'), insert_memory_file(H, 4, 'X\nY'), at(H, 6, R1), at(H, 9, R2), at(H, 14, R3),
                 memory_file_line_position(H, 5, 1, O) ), [R1, R2, R3, O], L).
t(t54, L) :- r(( w(H, 'ab\n'), at(H, 3, R1), at(H, 4, R2), memory_file_line_position(H, 2, 0, O) ), [R1, R2, O], L).
% the lines of the one-byte and the wide encodings
t(t55, L) :- r(( atom_to_memory_file('ab\ncde\nf\n', A), findall(O-R, ( between(0, 10, O), at(A, O, R) ), Rs) ), Rs, L).
t(t56, L) :- r(( wide(X), atom_to_memory_file(X, A), findall(O-R, ( between(0, 5, O), at(A, O, R) ), Rs),
                 memory_file_line_position(A, 2, 0, P) ), Rs-P, L).
% an atom that is no text
t(t57, L) :- r(( open_null_stream(S), atom_to_memory_file(S, _) ), x, L).
t(t58, L) :- r(( atom_to_memory_file([], H), memory_file_to_atom(H, A), size_memory_file(H, N) ), A-N, L).
t(t59, L) :- r(( w(H, a), atom_to_memory_file(H, _) ), x, L).
% seeking back from the end
t(t60, L) :- r(( w(H, abcdefgh), open_memory_file(H, read, S), seek(S, -2, eof, P), get_char(S, C),
                 seek(S, 0, eof, Q), get_char(S, D), close(S) ), [P, C, Q, D], L).
t(t61, L) :- r(( w(H, abcdefgh), open_memory_file(H, update, U), seek(U, -3, eof, P), write(U, 'Z'), close(U),
                 memory_file_to_atom(H, A) ), P-A, L).
% a file that is freed while it is open
t(t62, L) :- r(( w(H, abc), open_memory_file(H, read, S), free_memory_file(H), \+ is_stream(S),
                 catch(size_memory_file(H, _), error(E, _), true), hide(E, E2) ), E2, L).

% the sizes swipl 10.1.20 answers after free_on_close without reading data: nothing to count, or a cached size
freed_nothing(N, M) :- w(H, ''), open_memory_file(H, read, S, [free_on_close(true)]), close(S),
    size_memory_file(H, N, utf8), w(G, abc), delete_memory_file(G, 0, 3), open_memory_file(G, read, R, [free_on_close(true)]),
    close(R), size_memory_file(G, M, utf8).
freed_cached(N, M) :- w(H, 'h\u00E9llo'), size_memory_file(H, N), open_memory_file(H, read, S, [free_on_close(true)]),
    close(S), size_memory_file(H, M, utf8).
text_size(N) :- w(H, abc), size_memory_file(H, N, text).

% not a row: the kernel refuses it by name (see the .jl file)
freed_size(N) :- w(H, abc), open_memory_file(H, read, S, [free_on_close(true)]), close(S), size_memory_file(H, N).
% a one-byte memory file with a line end after the gap: the characters before the gap are counted
t(t63, L) :- r(( new_memory_file(H), open_memory_file(H, write, S, [encoding(octet)]), write(S, 'abc\ndef\n'), close(S),
                 insert_memory_file(H, 1, 'X'), memory_file_line_position(H, 2, 0, O) ), O, L).
