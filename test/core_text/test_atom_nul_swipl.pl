% ORIGINAL: the rows of test/core_text/test_atom_nul_swipl.jl: an atom whose text holds the character 0 (NUL-ATOM-1;
% swipl's atoms carry a length).
% test/core_text/test_atom_nul_swipl.pl - each `tN(R)` is one row; test_atom_nul_swipl.out holds swipl 10.1.20's answers
% to them, as the test's driver prints them (`ok`, then one line per row: its name and every solution). The character 0 is
% written `\000\` or as the code 0; the answers give every atom and string as its code list.
:- dynamic t_k/2.
% static clauses, told apart by their first argument only
t_s('a\000\b', 1).
t_s('a\000\c', 2).
t_s(a, 3).
t_s(ab, 4).
t_s('a\000\', 5).
t_s('\000\', 6).
t_s('', 7).
% making and taking apart
t0(R) :- atom_codes(A, [0'a, 0, 0'b]), atom_length(A, N), atom_codes(A, Cs), R = A-N-Cs.
t1(R) :- X = 'a\000\b', atom_length(X, N), atom_codes(A, [0'a, 0, 0'b]), ( X == A -> Y = same ; Y = other ), R = X-N-Y.
t2(R) :- atom_concat('a\000\', 'b\000\c', X), atom_length(X, N), R = X-N.
t3(R) :- atom_concat(P, S, 'a\000\b'), R = P-S.
t4(R) :- atom_concat(X, '\000\b', 'a\000\b'), atom_concat('a\000\', Y, 'a\000\b'), R = X-Y.
t5(R) :- sub_atom('a\000\b\000\c', B, L, A, '\000\'), R = B-L-A.
t6(R) :- sub_atom('a\000\b', 1, 2, _, S), R = S.
t7(R) :- char_code(C, 0), atom_length(C, N), char_code(C, K), R = C-N-K.
t8(R) :- atom_chars('a\000\b', Cs), atom_chars(X, Cs), atom_length(X, N), R = Cs-X-N.
t9(R) :- atom_string(A, "a\000\b"), atom_string('x\000\', S), atom_length(A, N), R = A-S-N.
t10(R) :- atom_length('', A), atom_length('\000\', B), atom_length('\000\\000\', C), R = A-B-C.
t11(R) :- upcase_atom('a\000\b', U), R = U.
% written and read back
t12(R) :- member(X, ['a\000\b', '\000\', 'A\000\', f('a\000\b', '\000\'), '\000\'(x)]),
    format(atom(W), "~q", [X]), atom_codes(W, Cs), term_to_atom(Y, W), ( Y == X -> Z = same ; Z = other ), R = Cs-Z.
t13(R) :- member(X, ['a\000\b', '\000\']), term_to_atom(X, W), atom_codes(W, Cs), term_string(X, S),
    term_string(Y, S), ( Y == X -> Z = same ; Z = other ), R = Cs-S-Z.
t14(R) :- X = 'a\000\b', format(atom(A), "~w|~q|~a", [X, X, X]), atom_codes(A, Cs), R = Cs.
% the standard order
t15(R) :- member(Y, [a, ab, 'a\000\', 'a\000\a', 'a\000\b', 'a\000\c', '', '\000\']), compare(O, 'a\000\b', Y), R = Y-O.
t16(R) :- ( 'a\000\b' == a -> A = eq ; A = ne ), ( 'a\000\b' == ab -> B = eq ; B = ne ),
    ( a @< 'a\000\b' -> C = lt ; C = ge ), ( 'a\000\b' @< ab -> D = lt ; D = ge ), R = A-B-C-D.
t17(R) :- msort([ab, 'a\000\b', b, a, 'a\000\', '\000\', '', 'a\000\\000\'], L), R = L.
% term_hash/2: equal atoms, equal hashes, and swipl's values
t18(R) :- atom_codes(A, [0'a, 0, 0'b]), term_hash('a\000\b', H1), term_hash(A, H2), term_hash(f(A), H3), R = H1-H2-H3.
t19(R) :- member(Cs, [[0], [0'a, 0], [0'a, 0, 0'b], [0xe9, 0], [0x65e5, 0]]), atom_codes(A, Cs), term_hash(A, H), R = H.
% clause selection on the first argument: asserted and static clauses
t20(R) :- retractall(t_k(_, _)),
    forall(member(K-V, ['a\000\b'-1, 'a\000\c'-2, a-3, ab-4, 'a\000\'-5, '\000\'-6, ''-7]), assertz(t_k(K, V))),
    member(Cs, [[0'a, 0, 0'b], [0'a, 0, 0'c], [0'a], [0'a, 0'b], [0'a, 0], [0], [], [0'a, 0, 0'd]]),
    atom_codes(X, Cs), findall(W, t_k(X, W), L), R = Cs-L.
t21(R) :- member(Cs, [[0'a, 0, 0'b], [0'a, 0, 0'c], [0'a], [0'a, 0'b], [0'a, 0], [0], [], [0'a, 0, 0'd]]),
    atom_codes(X, Cs), findall(W, t_s(X, W), L), R = Cs-L.
