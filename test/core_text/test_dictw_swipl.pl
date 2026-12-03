% ORIGINAL: the rows of test/core_text/test_dictw_swipl.jl (the dict writer of pl-write.c: writeDictStart, writeDictKey and the
% WF_DICT_* levels of writeTerm).
% test/core_text/test_dictw_swipl.pl - DICTW's rows. Each `tN(R)` is one row; test_dictw_swipl.out holds swipl 10.1.20's answers
% (`ok`, then one line per row: its name and every solution), as the test's driver prints them. A row answers an ATOM or a
% term of atoms: the text a writer produced through with_output_to/2 or format/3, so no dict reaches the driver's own `enc`.
% A dict with a variable tag is written under numbervars/3 (`A{...}`), so no variable name `_123` is in an answer.

:- multifile user:portray/1.
:- dynamic user:portray/1.
% print/1 consults portray/1 for every subterm: a dict of x:1 and the integer 7 are shown by it
user:portray(D) :- is_dict(D), get_dict(x, D, 1), write('<x1>').
user:portray(7) :- write(seven).

out(G, R) :- with_output_to(atom(R), G).
nv(T) :- numbervars(T, 0, _).

% the four writers on one dict (pairs in key order, the tag `#`, the atom value quoted where the writer quotes)
t0(R) :- D = #{name:'a/b', created:1.5}, out(writeq(D), R).
t1(R) :- D = #{name:'a/b', created:1.5}, out(print(D), R).
t2(R) :- D = #{name:'a/b', created:1.5}, out(write(D), R).
t3(R) :- D = #{name:'a/b', created:1.5}, out(write_canonical(D), R).
t4(R) :- D = #{name:'a/b', created:1.5}, format(atom(R), '~q.~n', [D]).
t5(R) :- D = #{name:'a/b', created:1.5}, format(atom(R), '~w ~p ~a', [D, D, abc]).
% a variable tag, written under numbervars; and anonymous empty dicts
t6(R) :- E = _{b:1, a:"str"}, nv(E), out(writeq(E), R).
t7(R) :- E = _{}, nv(E), out(writeq(E), R).
t8(R) :- out(writeq(t{}), R).
t9(R) :- out(writeq(#{}), R).
t10(R) :- out(writeq(#{a: #{b: #{}}}), R).
% values of every shape: variables shared, a brace term, a comma term, an improper list, quoted keys
t11(R) :- T = tag{x:f(Y,Y), 'A b':'A b', y:{x}, z:(a,b), w:[1,2|_]}, nv(T), out(writeq(T), R).
t12(R) :- out(writeq(#{a:(b:-c), b:(:- x), c:(-), d:(a,b), e: -(1), f:1+2, g:(a=b), h:(\+a)}), R).
t13(R) :- out(writeq(#{'A':1, 'b c':2, s:"s", 'é':3, '[]':atom_nil}), R).
t14(R) :- out(writeq(#{1:a, 2:b, 10:c}), R).
t15(R) :- out(writeq(#{a:"x\ny", b:'it''s', c:0'a, d:1r3, e:2.5, f: -1, g:123456789012345678901234567890, h:'a\tb'}), R).
% a dict in other terms: argument, prefix and infix operand, list element, comma term
t16(R) :-
    findall(X, ( member(T, [f(#{a:1}), - #{a:1}, 1 - #{a:1}, #{a:1} - 1, [#{a:1}, #{b:2}], (#{a:1}, #{b:2}),
                            (#{a:1} :- #{b:2}), \+ #{a:1}, 1 + 2 * #{a:3}, f(#{a: #{b:1}}, #{})]),
                 out(writeq(T), X) ), R).
% the order of the pairs: numbers before atoms, integers by value, atoms by name
t17(R) :- dict_create(D, t, [z-1, 10-a, 2-b, a-c, 'B'-d, 3-e, aa-f]), out(writeq(D), R).
% the tag is an atom that needs quotes, an operator, the empty list, the curly atom
t18(R) :-
    findall(X, ( member(Tag, ['A b', -, dynamic, '[]', {}, '$x', 'hello world', é]),
                 dict_create(D, Tag, [a-1]), out(writeq(D), X) ), R).
% write_term options: spacing, ignore_ops, quoted off, portray, max_depth, dotlists, brace_terms, no_lists
t19(R) :-
    D = #{created:1.5, name:'a/b', l:[1,2,3], o:(a+b)},
    findall(X, ( member(O, [[quoted(true)], [], [quoted(true), spacing(next_argument)],
                            [quoted(true), ignore_ops(true)], [quoted(true), dotlists(true)],
                            [quoted(true), no_lists(true)], [quoted(true), brace_terms(true)],
                            [quoted(true), max_depth(2)], [quoted(true), max_depth(3)],
                            [quoted(true), max_depth(1)], [quoted(true), portray(true)]]),
                 out(write_term(D, O), X) ), R).
t20(R) :- D = #{a:f(g(h(i(j)))), b:2, c:[1,2,3,4,5,6,7,8]}, findall(X, ( member(N, [1,2,3,4,5,8]), out(write_term(D, [quoted(true), max_depth(N)]), X) ), R).
% portray/1 sees the dict as a whole and each of its values
t21(R) :- out(print(f(#{x:1}, #{y:2})), R).
t22(R) :- out(print(#{a:7, b:8}), R).
t23(R) :- out(print([#{x:1}, 7, #{x:2}]), R).
% a write/read round trip: the text read back is the same dict
t24(R) :- D = #{name:'a/b', created:1.5, tag:"s", n:[1,2]}, term_to_atom(D, A), term_to_atom(D2, A), ( D2 == D -> S = same ; S = differ ), R = r(A, S).
t25(R) :- D = tag{b: #{c:1}, a:2}, with_output_to(string(S), writeq(D)), term_string(D2, S), ( D2 == D -> V = same ; V = differ ), R = r(S, V).
% a term that is NOT a dict stays a compound: dict/1 of a user atom, dict/3, and `dict` as a key
t26(R) :- out(writeq(dict(a)), R).
t27(R) :- out(writeq(dict(a, 1, b)), R).
t28(R) :- out(writeq(#{dict:dict(a), a:dict}), R).
% the same dict twice in one term, and as a list's tail
t29(R) :- D = #{a:1}, out(writeq(f(D, D, [D|D])), R).
% keys that are operators or negative integers: the key is written as an atom or an integer, never as an operator's argument
t30(R) :- out(writeq(#{dynamic:1, is:2, '-':3, mod:4, -1:neg, 0:z}), R).

% the NODICT testset's dicts (not rows: the harness takes the `tN(R)` clauses only): one pair each, so the layout has no order
nd(#{a:1}).
nd2(f(#{a:1}, #{b:2})).
nd3(t{}).
