% ORIGINAL: the rows of test/core_lang/test_upta_swipl.jl (repairs found by upstream's test files).
% test/core_lang/test_upta_swipl.pl - each `tN(R)` is one row; test_upta_swipl.out holds swipl 10.1.20's answers to them,
% as the test's driver prints them (`ok`, then one line per row: its name and every solution).
% t0-t6: sort/4 on dict keys (pl-list.c extract_key); a dict is read through dict_pairs/3, never printed.

up_dps([], []).
up_dps([D|Ds], [T-P|Ps]) :- dict_pairs(D, T, P), up_dps(Ds, Ps).

up_ex(G, F) :- catch(( G, F = no_error ), error(F0, _), up_exf(F0, F)).
up_exf(existence_error(key, K, D), existence_error(key, K, T, P)) :- !, dict_pairs(D, T, P).
up_exf(F, F).

t0(R) :- sort(a, @<, [t{a:2}, t{a:1}, t{a:2}], L), up_dps(L, R).
t1(R) :- sort(a, @>=, [t{a:1, b:x}, u{a:2}, v{a:1}], L), up_dps(L, R).
t2(R) :- up_ex(sort(a, @<, [t{a:1}, t{b:2}], _), R).
t3(R) :- up_ex(sort(a, @<, [a(1), a(2)], _), R).
t4(R) :- sort(2, @<, [t{1:x, 2:b}, u{2:a}], L), up_dps(L, R).
t5(R) :- sort([a, 1], @<, [t{a:f(2)}, u{a:f(1)}], L), up_dps(L, R).
t6(R) :- up_ex(sort(3, @<, [t{1:x}], _), R).
% t7-t8: a dict written with ~q reads back (tests/files/test_file_names.pl make_file writes `#{...}`); one pair a dict,
% the order of several pairs being the implementation's.
t7(R) :- format(atom(A), '~q', [#{name:'A b'}]), term_to_atom(D, A), dict_pairs(D, T, P), R = A-T-P.
t8(R) :- format(atom(A), '~q', [t{a:u{b:[1]}}]), term_to_atom(D, A), dict_pairs(D, T, [K-V]), dict_pairs(V, U, P), R = A-T-K-U-P.
% t9: a `text` stream writes a non-ASCII character of the environment's locale (tests/files/test_glob.pl can_represent/1,
% which guards three of its tests).
t9(R) :- catch(setup_call_cleanup(open_null_stream(S), ( set_stream(S, encoding(text)), put_code(S, 0x440) ), close(S)), error(E, _), true),
    ( var(E) -> R = written ; R = E ).
