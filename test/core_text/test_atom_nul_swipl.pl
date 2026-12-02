% ORIGINAL: the rows of test/core_text/test_atom_nul_swipl.jl (their predicates are pl-text.c's, pl-fli.c's, pl-prims.c's and pl-write.c's).
% test/core_text/test_atom_nul_swipl.pl - NUL-ATOM-1's rows: ATOMS that hold the character 0 (code 0). Each `tN(R)` is one row;
% test_atom_nul_swipl.out holds swipl 10.1.20's answers to them, as the test's driver prints them (`ok`, then one line per row: its
% name and every solution). The atoms are written by escape (`\000\`, `\x0\`, `\u0000`) or by code, so the rows do not depend on
% the source encoding. Every row reaches an atom whose text holds the character 0: through the reader, the text conversions
% (atom_codes/atom_chars/char_code/atom_concat/sub_atom/atom_string/term_to_atom), the writers, the standard order, the clause
% database, functors and a stream alias. Without the change a row has no answer: the kernel refused such an atom.
:- dynamic nf/1, np/2.
nr(G, R) :- catch(( G -> R = true ; R = false ), error(E, _), R = error(E)).
nw(G, Cs) :- with_output_to(codes(Cs), G).
% construction: from codes, from chars, from a char code, from the three quoted source forms
t1(R) :- atom_codes(A, [97,0,98]), atom_length(A, L), atom_codes(A, Cs), R = A-L-Cs.
t2(R) :- atom_chars(A, [a, '\000\', b]), atom_length(A, L), atom_chars(A, Chs), R = A-L-Chs.
t3(R) :- char_code(A, 0), atom_length(A, L), char_code(A, C), atom_codes(A, Cs), R = A-L-C-Cs.
t4(R) :- atom_codes(A, [97,0,98]), findall(X, ( member(X, ['a\000\b', 'a\x0\b', 'a\u0000b']), X == A ), L), length(L, N), R = N.
t5(R) :- findall(L, ( member(A, ['\000\', 'a\000\b', 'a\000\\000\b', '\000\\000\']), atom_length(A, L) ), R).
% sub_atom/5 and atom_concat/3 in every mode
t6(R) :- findall(B-A-S, sub_atom('a\000\b', B, 1, A, S), R).
t7(R) :- findall(B-L-A-S, sub_atom('a\000\b', B, L, A, S), R).
t8(R) :- sub_atom('xa\000\by', B, _, A, 'a\000\b'), R = B-A.
t9(R) :- atom_concat('a\000\', b, R).
t10(R) :- findall(X-Y, atom_concat(X, Y, 'a\000\b'), R).
t11(R) :- atom_concat(X, b, 'a\000\b'), R = X.
t12(R) :- atom_string(A, "a\000\b"), atom_length(A, L), R = A-L.
t13(R) :- atom_string('a\000\b', S), string_length(S, L), string_codes(S, Cs), R = L-Cs.
t14(R) :- upcase_atom('a\000\b', U), R = U.
t15(R) :- string_to_atom(S, 'a\000\b'), string_length(S, L), R = L.
t16(R) :- atomic_list_concat(L, '\000\', 'a\000\b\000\c'), R = L.
t17(R) :- atomic_list_concat([a, 'b\000\', c], '\000\', A), atom_length(A, N), R = A-N.
% writing: the text as swipl writes it (the codes, so the 0 is visible)
t18(R) :- nw(writeq('a\000\b'), R).
t19(R) :- nw(print('a\000\b'), R).
t20(R) :- nw(write_canonical('a\000\b'), R).
t21(R) :- nw(write('a\000\b'), R).
t22(R) :- nw(writeq(f('\000\', "a\000\b", 'x y')), R).
t23(R) :- format(atom(A), '~q|~a|~w', ['a\000\b', 'a\000\b', 'a\000\b']), atom_codes(A, R).
% reading: an atom in term text
t24(R) :- term_to_atom(T, '\'a\\000\\b\''), R = T.
t25(R) :- term_to_atom(f('a\000\b', c), A), atom_codes(A, R).
t26(R) :- term_to_atom(T, 'f(\'a\\000\\b\', "x\\000\\y", 0\'a)'), R = T.
t27(R) :- atom_to_term('p(\'a\\x0\\b\', X, Y, X)', T, Bs), R = T-Bs.
t28(R) :- term_string(T, "g('a\\0\\b')"), R = T.
% the standard order: the character 0 is below every character and above the end of the text
t29(R) :- member(X-Y, ['\000\'-a, 'a\000\'-ab, 'a\000\'-'a\001\', '\000\'-'\x80\', 'a\000\'-a, 'a\000\b'-'a\000\c', '\000\'-'',
                       a-'a\000\', 'a\001\'-'a\000\', '\000\'-'\000\', 'a\000\b'-'a\000\b', '\x80\'-'\000\',
                       '\x1000\hello\000\world'-'\x1000\hello']),
    compare(O, X, Y), R = X-Y-O.
t30(R) :- sort([b, 'a\000\', 'a\001\', a, '\x80\', ab, '\000\', 'a\000\b', 'a\000\a'], R).
t31(R) :- msort([b, 'a\000\', 'a\001\', a, '\x80\', ab, '\000\', 'a\000\', 'a\000\b'], R).
t32(R) :- sort(0, @>=, ['a\000\', a, 'a\001\', '\x80\', ab, '\000\'], R).
t33(R) :- nr('a\000\' @< 'a\001\', R).
t34(R) :- keysort(['a\000\'-1, a-2, '\000\'-3, 'a\001\'-4], R).
% identity: one text, one atom
t35(R) :- atom_codes(A, [97,0,98]), atom_codes(B, [97,0,98]), atom_codes(C, [97,98]),
    ( A == B -> E1 = true ; E1 = false ), ( A == C -> E2 = true ; E2 = false ), ( A = 'a\000\b' -> E3 = true ; E3 = false ),
    R = E1-E2-E3.
t36(R) :- atom_codes(A, [0]), atom_codes(B, []), ( A == B -> R = same ; R = different ).
t37(R) :- char_code(A, 0), nr(atom_number(A, _), R).
% the clause database, functors, a stream alias, the term hash
t38(R) :- assertz(nf('a\000\b')), assertz(nf('\000\')), findall(X, nf(X), L), retract(nf('a\000\b')),
    findall(Y, nf(Y), L2), retractall(nf(_)), R = L-L2.
t39(R) :- Nm = 'p\000\q', G =.. [Nm, 1], assertz(np(Nm, 0)), assertz(G), call(G), findall(Z, np(Z, _), L),
    retractall(np(_, _)), retractall(G), R = G-L.
t40(R) :- T =.. ['a\000\b', 1, 2], functor(T, N, A), atom_length(N, L), R = T-N-A-L.
t41(R) :- functor(T, 'x\000\', 0), R = T.
t42(R) :- open_null_stream(S), set_stream(S, alias('a\000\b')), stream_property(S, alias(X)), nr(is_stream('a\000\b'), V),
    write('a\000\b', abc), close(S), R = X-V.
t43(R) :- term_hash('a\000\b', H), term_hash(f('\000\', x), H2), R = H-H2.
% U+00C0 against NUL (NUL-ATOM-1d, D-1201 (1)): the kernel stores the character 0 as the two bytes `C0 80` inside the Symbol and U+00C0 as
% `C3 80`; `C0` occurs in a kernel atom ONLY as the first byte of `C0 80`. compareAtoms' loop relies on it (a shared `C0` is never followed by
% a differing byte). These rows are that condition: the two atoms, and atoms around them, compared, sorted, unified, indexed and measured.
:- dynamic nc/1.
t44(R) :- member(X-Y, ['\000\'-'\xC0\', '\xC0\'-'\000\', 'a\000\'-'a\xC0\', 'a\xC0\'-'a\000\', '\000\'-'\xC0\\x80\', '\xC0\\x80\'-'\000\',
                       '\xC0\'-'\xC0\', '\000\'-'\000\', '\xC0\'-'\x80\', '\x80\'-'\xC0\', '\xC0\'-'\xC1\', '\000\'-'\xC1\', '\xC0\'-'',
                       '\xC0\b'-'\000\b', '\xC0\\000\'-'\000\\xC0\', '\xC0\'-a, a-'\xC0\', '\000\'-'\xBF\', '\xC0\\000\'-'\xC0\a']),
    compare(O, X, Y), R = X-Y-O.
t45(R) :- L = ['\xC0\', '\000\', a, '\xC0\\000\', '\000\', '\xC0\', '\000\\xC0\', '\x80\', '\xC1\', '\xC0\\x80\', '\xBF\', ''],
    sort(L, S), msort(L, M), sort(0, @>=, L, D), sort(0, @>, L, D2), predsort([O, A, B]>>compare(O, A, B), L, P),
    max_member(Mx, L), min_member(Mn, L), R = S-M-D-D2-P-Mx-Mn.
t46(R) :- findall(X-Y-E-I-D, ( member(X-Y, ['\000\'-'\xC0\', '\xC0\'-'\000\', '\000\'-'\000\', '\xC0\'-'\xC0\', '\000\'-'\xC0\\x80\',
                                              'a\000\'-'a\xC0\', 'a\xC0\'-'a\xC0\', '\xC0\\x80\'-'\xC0\\x80\']),
        ( X = Y -> E = u ; E = nu ), ( X == Y -> I = eq ; I = ne ), ( X \== Y -> D = d ; D = nd ) ), R).
t47(R) :- findall(X-L, ( member(X, ['\000\', '\xC0\', '\xC0\\x80\', 'a\xC0\\x80\b', '\x80\\xC0\']), atom_length(X, L) ), Ls),
    atom_codes('\xC0\', C1), atom_codes('\000\', C0), atom_codes('\xC0\\x80\', C2), atom_chars('\xC0\', Ch1),
    char_code(A1, 192), char_code(A0, 0), atom_codes(A2, [192, 128]), atom_codes(A3, [0]),
    ( A1 == '\xC0\' -> E1 = true ; E1 = false ), ( A0 == '\000\' -> E0 = true ; E0 = false ),
    ( A2 == '\000\' -> E2 = true ; E2 = false ), ( A3 == '\xC0\' -> E3 = true ; E3 = false ),
    R = Ls-C1-C0-C2-Ch1-E1-E0-E2-E3.
t48(R) :- findall(X-Y-Ops, ( member(X-Y, ['\000\'-'\xC0\', '\xC0\'-'\000\', 'a\000\'-'a\xC0\', '\000\'-'\000\', '\xC0\'-'\xC0\']),
        findall(Op, ( member(Op, [@<, @>, @=<, @>=, ==, \==]), G =.. [Op, X, Y], call(G) ), Ops) ), R).
t49(R) :- atom_concat('\xC0\', '\x80\', A), atom_length(A, L), ( A == '\000\' -> E = same ; E = different ),
    findall(S, sub_atom('\000\\xC0\\x80\', _, 1, _, S), Ss), findall(X-Y, atom_concat(X, Y, '\000\\xC0\'), Cs),
    atom_concat('\000\', '\xC0\', N0), atom_concat('\xC0\', '\000\', N1), ( N0 == N1 -> E2 = same ; E2 = different ),
    R = A-L-E-Ss-Cs-E2.
t50(R) :- assertz(nc('\000\')), assertz(nc('\xC0\')), assertz(nc('\xC0\\x80\')), assertz(nc('a\000\')), assertz(nc('a\xC0\')),
    findall(a, nc('\000\'), L0), findall(a, nc('\xC0\'), L1), findall(a, nc('\xC0\\x80\'), L2), findall(X, nc(X), All),
    retract(nc('\000\')), findall(X, nc(X), After), retractall(nc(_)), R = L0-L1-L2-All-After.
t51(R) :- findall(O, ( member(X-Y, [f('\000\', b)-f('\xC0\', a), f('\xC0\')-f('\000\'), g('\000\', '\xC0\')-g('\000\', '\000\'), '\xC0\'-f('\000\')]),
        compare(O, X, Y) ), Os), sort([f('\xC0\', 1), f('\000\', 2), f('\xC0\', 1), f('\000\', 3)], S),
    keysort(['\xC0\'-1, '\000\'-2, '\xC0\'-3, '\000\'-4], K), R = Os-S-K.
% a variable NAMED by an atom holding the character 0 (NUL-ATOM-1d, D-1201 (2), mutant AT1-V1): swipl's reader refuses a raw 0 in a variable name
% (syntax_error(illegal_character): `term_to_atom/2`, `read_term_from_atom/3` and `atom_to_term/3` all answer it), so such a name reaches the
% compiler only through `$variable_names`, the way `'$record_clause'/3` is called by the loader (boot/init.pl:1949 sets it with b_setval). The
% compiler's singleton check (pl-comp.c compileClause, atom_is_named_var in pl-read.c) reads the atom's TEXT: the name `_` + the character 0 has
% the character 0 at its second place, so it is ANONYMOUS (no branch-singleton warning, a multiton one when it occurs twice); the control `Y`
% is a named variable (the warning). swipl 10.1.20's own answers are the .out: the warnings its `compiler_warnings(Clause, Warnings)` message
% carries, caught by message_hook (the first argument is a clause reference, not printed). The hook succeeds: swipl's own text for the
% multiton warning raises domain_error(variable_name, '_ ') while it prints the name (stderr, measured), the row needs only the term.
:- dynamic ncw/1.
:- multifile user:message_hook/3.
user:message_hook(compiler_warnings(_, Ws), warning, _) :- assertz(ncw(Ws)).   % succeeds: nothing is printed
nclause(Names, Clause, Ws) :-
    retractall(ncw(_)), b_setval('$variable_names', Names),
    '$record_clause'(Clause, 'test_atom_nul_swipl.pl', 'test_atom_nul_swipl.pl':1),
    findall(W, ncw(W), Ws).
t52(R) :- Cl = (nvc(_) :- (nvb(Y) ; nvd)), nclause(['Y'=Y], Cl, R).
t53(R) :- Cl = (nv0(_) :- (nvb(Y) ; nvd)), nclause(['_\000\'=Y], Cl, R).
t54(R) :- Cl = (nvm :- nvb(Y, Y)), nclause(['_\000\'=Y], Cl, R).
t55(R) :- Cl = (nvn :- nvb(Y, Y)), nclause(['_a'=Y], Cl, R).
