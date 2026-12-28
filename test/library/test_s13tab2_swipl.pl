% The rows of test_s13tab2_swipl.jl: the foreign library table (packages/table/table.c). ONE program for swipl and the
% kernel; the expected lines of t/2 are test_s13tab2_swipl.out, made by swipl 11.1.0 with the foreign library built
% from packages/table at 7f46221b8b58 (swipl-ld -shared table.c order.c error.c; a config.h that defines HAVE_MMAP,
% HAVE_STRERROR and the HAVE_*_H of its includes), one `NAME ANSWER` line per row:
%   swipl -f none -F none -q -p foreign=DIR -g "consult(test_s13tab2_swipl)" -g 'forall(t(N,A),(write(N),write(' '),write(A),nl))' -t halt
% d/2 rows are the known differences: swipl reads or frees memory there; v/2 is the build date; kernel only.
:- use_foreign_library(foreign(table)).
:- set_prolog_flag(debug_on_error, false).

r(G, T, A) :-
    catch((findall(T, G, L) -> R = L ; R = failed), error(E, _), R = raised(E)),
    format(atom(A), "~q", [R]).

% the files are written in the working directory
data(F, Text) :- setup_call_cleanup(open(F, write, S), write(S, Text), close(S)).

tab(H, Options) :-
    data('s13t_names.tbl', 'alice:30:1.5:ff\nbob:42:2.0:1a\ncarol:7:-3.25:0\n'),
    new_table('s13t_names.tbl',
              [name(atom, [sorted]), age(integer), score(float), code(hexadecimal)],
              [field_separator(0':)|Options], H).
tab(H) :- tab(H, []).

one(Text, Columns, Options, H) :-
    data('s13t_one.tbl', Text),
    new_table('s13t_one.tbl', Columns, Options, H).

% write over the start of the file of one/4, in place
patch(Text) :- setup_call_cleanup(open('s13t_one.tbl', update, S), write(S, Text), close(S)).

% the error messages said while G runs
:- dynamic said/1.
:- multifile user:message_hook/3.
:- dynamic user:message_hook/3.
user:message_hook(M, error, _) :- assertz(said(M)), fail.
said(G, L) :- retractall(said(_)), call(G), findall(M, said(M), L).

% read_table_record/4, read_table_record_data/4, read_table_fields/4
t(t01, A) :- r((tab(H), read_table_record(H, 0, N, R)), N-R, A).
t(t02, A) :- r((tab(H), read_table_record(H, 20, N, R)), N-R, A).
t(t03, A) :- r((tab(H), read_table_record(H, 1000, N, R)), N-R, A).
t(t04, A) :- r((tab(H), read_table_record_data(H, 16, N, D)), N-D, A).
t(t05, A) :- r((tab(H), read_table_fields(H, 16, N, [name(Name), code(C)])), N-Name-C, A).
t(t06, A) :- r((tab(H), read_table_fields(H, 0, N, [nosuch(_)])), N, A).
% get_table_attribute/3
t(t07, A) :- r((tab(H), get_table_attribute(H, field_count, V)), V, A).
t(t08, A) :- r((tab(H), get_table_attribute(H, field(1), V)), V, A).
t(t09, A) :- r((tab(H), get_table_attribute(H, field(2), V)), V, A).
t(t10, A) :- r((tab(H), get_table_attribute(H, field(9), V)), V, A).
t(t11, A) :- r((tab(H), get_table_attribute(H, key_field, V)), V, A).
t(t12, A) :- r((tab(H), get_table_attribute(H, field_separator, F),
                get_table_attribute(H, record_separator, R)), F-R, A).
t(t13, A) :- r((tab(H), get_table_attribute(H, size, S), get_table_attribute(H, file, F)), S-F, A).
t(t14, A) :- r((tab(H), get_table_attribute(H, window, W)), W, A).
t(t15, A) :- r((tab(H), get_table_attribute(H, nosuch, V)), V, A).
t(t16, A) :- r(get_table_attribute(foo, size, V), V, A).
% table_window/3, table_previous_record/3, table_start_of_record/4
t(t17, A) :- r((tab(H), open_table(H), table_window(H, 16, 14), get_table_attribute(H, window, W),
                read_table_record_data(H, 0, N, D)), W-N-D, A).
t(t18, A) :- r((tab(H), table_previous_record(H, 30, P)), P, A).
t(t19, A) :- r((tab(H), table_previous_record(H, 0, P)), P, A).
t(t20, A) :- r((tab(H), table_start_of_record(H, 0, 100, S)), S, A).
t(t21, A) :- r((tab(H), table_start_of_record(H, -1, 100, S)), S, A).
t(t22, A) :- r((tab(H), table_start_of_record(H, 0, abc, S)), S, A).
% in_table/3
t(t23, A) :- r((tab(H), in_table(H, [name(bob), age(Age)], P)), P-Age, A).
t(t24, A) :- r((tab(H), in_table(H, [name(dave)], P)), P, A).
t(t25, A) :- r((tab(H), in_table(H, [age(7), name(Name)], P)), P-Name, A).
t(t26, A) :- r((tab(H), in_table(H, [name(ca, prefix), score(S)], P)), P-S, A).
t(t27, A) :- r((tab(H), in_table(H, [name(o, substring), name(N)], P)), P-N, A).
t(t28, A) :- r((tab(H), in_table(H, [name(N), code(C)], P)), P-N-C, A).
t(t29, A) :- r((tab(H), in_table(H, [nosuch(_)], P)), P, A).
% close_table/1: the next read opens the file again
t(t30, A) :- r((tab(H), open_table(H), close_table(H), read_table_record_data(H, 0, N, D)), N-D, A).
% new_table/4 errors
t(t31, A) :- r(new_table(f, [a(nosuchtype)], [], H), H, A).
t(t32, A) :- r(new_table(f, [a(atom)], [nosuch(1)], H), H, A).
t(t33, A) :- r(new_table(f, [a(atom)], [encoding(nosuch)], H), H, A).
t(t34, A) :- r((new_table('s13t_missing', [a(atom)], [], H), open_table(H)), y, A).
% options of the table and of the fields
t(t35, A) :- r((one('a\\:b\\tc:d\n', [x(atom), y(atom)], [field_separator(0':), escape(0'\\, [0': = 0':])], H),
                read_table_fields(H, 0, _, [x(X), y(Y)])), X-Y, A).
t(t36, A) :- r((one('AbC De\n', [x(atom, [downcase, map_space_to_underscore])], [field_separator(0';)], H),
                read_table_record(H, 0, _, R)), R, A).
t(t37, A) :- r((one('abcdef\n', [x(atom, [width(2)]), y(string, [width(3)]), z(code_list)], [], H),
                read_table_record(H, 0, _, R)), R, A).
t(t38, A) :- r((one('k v w\n', [x(atom, [arg(2)]), y(atom, [skip]), z(atom, [arg(1)])], [functor(r(_,_))], H),
                read_table_record(H, 0, _, R)), R, A).
t(t39, A) :- r((one('zz 3\n', [x(integer, [syntax]), y(integer)], [], H),
                read_table_record(H, 0, _, R)), R, A).
t(t40, A) :- r((one('zz 3\n', [x(integer), y(integer)], [], H), read_table_record(H, 0, _, R)), R, A).
t(t41, A) :- r((one('aaa 1\nBbb 2\nccc 3\n', [k(atom, [sorted(case_insensitive)]), v(integer)], [], H),
                in_table(H, [k(bbb), v(V)], P)), P-V, A).

% the file is mapped: a change of it is seen, its new size only after close_table/1
t(t42, A) :- r((one('abc 1\n', [k(atom), v(integer)], [], H), open_table(H), patch('xyz 2\n'),
                read_table_record(H, 0, _, R)), R, A).
t(t43, A) :- r((one('abc\n', [k(atom)], [], H), open_table(H), patch('abc\ndef\nghi\n'),
                get_table_attribute(H, size, S1), findall(K, in_table(H, [k(K)], _), L1), close_table(H),
                get_table_attribute(H, size, S2), findall(K, in_table(H, [k(K)], _), L2)), S1-L1-S2-L2, A).
% a directory opens but does not map
t(t44, A) :- r((new_table('.', [k(atom)], [], H), said(\+ open_table(H), L), close_table(H), \+ open_table(H)), L, A).
t(t45, A) :- r((new_table('s13t_missing', [k(atom)], [], H), said(\+ open_table(H), L)), L, A).
% an empty file is not mapped, and close_table/1 leaves its table open
t(t46, A) :- r((one('', [k(atom)], [], H), get_table_attribute(H, window, W), close_table(H), patch('abc\n'),
                get_table_attribute(H, size, S), findall(K, in_table(H, [k(K)], _), L)), W-S-L, A).
% a number column without a digit is 0 for in_table/3 (the error it raises is dropped, the call succeeds)
t(t47, A) :- r((one(':\n', [k(atom), v(integer)], [field_separator(0':)], H),
                findall(K-V, in_table(H, [k(K), v(V)], _), L1), findall(K, in_table(H, [k(K), v(0)], _), L2)), L1-L2, A).

% the version and the build date
v(v01, A) :- r(table_version(V, D), V-D, A).

% kernel only: an integer that names no table, a freed one, a field with a value twice, and a number at the end of a
% file of whole pages
d(d01, A) :- r(open_table(999999), y, A).
d(d02, A) :- r((tab(H), free_table(H), catch(open_table(H), error(existence_error(table, G), _), true), G == H), y, A).
d(d03, A) :- r((tab(H), in_table(H, [name(bob), name(bob)], P)), P, A).
d(d04, A) :- r((length(L, 65533), maplist(=(0'a), L), atom_codes(X, L), atom_concat(X, '1.5', Y),
                one(Y, [k(string, [width(65533)]), v(float, [width(3)])], [], H),
                read_table_fields(H, 0, N, [v(V)])), N-V, A).
