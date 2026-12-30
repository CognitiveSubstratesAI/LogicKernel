% The rows of test_s13rows_urinul_swipl.jl: library(uri) with a base text that holds a character of code zero (audit
% D-1796 item 2). uri.c's base_ranges keeps the last base and compares it with wcscmp(), which stops at that character:
% the rows are asked in this order, in one program, on both sides. Every row has a host of its own except where it
% asks again on purpose. Answers are printed as codes.
:- use_module(library(uri)).

% b(+Before, +After, -Base): Before, the character of code zero, After
b(Before, After, Base) :-
    atom_codes(Before, B), atom_codes(After, A), append(B, [0|A], C), atom_codes(Base, C).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

res(Rel, Base, Codes) :- uri_resolve(Rel, Base, U), atom_codes(U, Codes).
norm(Rel, Base, Codes) :- uri_normalized(Rel, Base, U), atom_codes(U, Codes).
niri(Rel, Base, Codes) :- uri_normalized_iri(Rel, Base, U), atom_codes(U, Codes).
inorm(Rel, Base, Codes) :- iri_normalized(Rel, Base, U), atom_codes(U, Codes).

% a base holding the character, asked alone: in the path, in the authority, at the end
t(t01, L) :- r(( b('http://h1/a/b', 'c/d', B), res(x, B, C) ), C, L).
t(t02, L) :- r(( b('http://h2', '/c/d', B), res(x, B, C) ), C, L).
t(t03, L) :- r(( b('http://h3/a/b', '', B), res('?q', B, C) ), C, L).
% the same base again
t(t04, L) :- r(( b('http://h4/a/', 'b/c', B), res(x, B, C1), res(y, B, C2) ), C1-C2, L).
% after an earlier call with a base equal up to the character and holding it too
t(t05, L) :- r(( b('http://h5/p/q', '/one/two', B1), res(x, B1, C1), b('http://h5/p/q', '/three/four/', B2), res(x, B2, C2) ), C1-C2, L).
% the earlier base is the text before the character
t(t06, L) :- r(( res(x, 'http://h6/p/q', C1), b('http://h6/p/q', '/more/y', B), res(x, B, C2) ), C1-C2, L).
% the later base is the text before the character
t(t07, L) :- r(( b('http://h7/p/q', '/more/y', B), res(x, B, C1), res(x, 'http://h7/p/q', C2) ), C1-C2, L).
% a different text before the character
t(t08, L) :- r(( b('http://h8/p/q', '/one/', B1), res(x, B1, C1), b('http://h8/r/s', '/two/', B2), res(x, B2, C2) ), C1-C2, L).
% uri_normalized/3, iri_normalized/3, uri_normalized_iri/3 with a base
t(t09, L) :- r(( b('http://h9/a/./b', 'c/../d', B), norm(x, B, C) ), C, L).
t(t10, L) :- r(( b('http://h10/a/b', 'c/d', B), inorm(x, B, C) ), C, L).
t(t11, L) :- r(( b('http://h11/a/b', 'c/d', B), niri(x, B, C) ), C, L).
t(t12, L) :- r(( norm(x, 'http://h12/p/q', C1), b('http://h12/p/q', '/more/y', B), norm(x, B, C2) ), C1-C2, L).
% a relative text with a scheme of its own does not read the base
t(t13, L) :- r(( b('http://h13/a', 'b', B), res('g:h', B, C) ), C, L).
% the character inside the base's query, which is the one part of a base that reaches past it
t(t14, L) :- r(( b('http://h14/p?q1', 'q2', B), res('', B, C) ), C, L).
t(t15, L) :- r(( b('http://h15/p?q1', 'q2#f', B), res('#g', B, C) ), C, L).
t(t16, L) :- r(( b('http://h16/p?q', 'two', B), norm('', B, C) ), C, L).
% a second base equal up to the character: swipl's answer is the first one's
t(t17, L) :- r(( b('http://h17/p?q', 'one', B1), res('', B1, C1), b('http://h17/p?q', 'two', B2), res('', B2, C2) ), C1-C2, L).
t(t18, L) :- r(( res('', 'http://h18/p?q', C1), b('http://h18/p?q', 'two', B), res('', B, C2) ), C1-C2, L).
t(t19, L) :- r(( b('http://h19/p?q', 'one', B), res('', B, C1), res('', 'http://h19/p?q', C2) ), C1-C2, L).
t(t20, L) :- r(( b('http://h20/p?q', 'one', B1), norm('#f', B1, C1), b('http://h20/p?q', 'twelve', B2), norm('#f', B2, C2) ), C1-C2, L).
