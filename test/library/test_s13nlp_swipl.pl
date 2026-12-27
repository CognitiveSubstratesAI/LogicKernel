% The rows of test_s13nlp_swipl.jl: the foreign libraries of packages/nlp. ONE program on both sides.
:- use_module(library(isub)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% errors: the formal term only
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

% isub.c through '$isub'/5 (isub:'$isub'(T1, T2, Similarity, Options, SubstringThreshold))
t(t01, L) :- r(isub:'$isub'(abc, abc, S, 0, 2), S, L).
t(t02, L) :- r(isub:'$isub'(abc, xyz, S, 0, 2), S, L).
t(t03, L) :- r(isub:'$isub'('', '', S, 0, 2), S, L).
t(t04, L) :- r(isub:'$isub'(abc, '', S, 0, 2), S, L).
t(t05, L) :- r(isub:'$isub'('E56.Language', languange, S, 2, 2), S, L).
t(t06, L) :- r(isub:'$isub'('E56.Language', languange, S, 3, 2), S, L).
t(t07, L) :- r(isub:'$isub'('E56.Language', languange, S, 0, 0), S, L).
t(t08, L) :- r(isub:'$isub'('A b_c.D', abcd, S, 2, 0), S, L).
t(t09, L) :- r(isub:'$isub'("store", [115, 116, 111, 114, 101, 115], S, 1, 2), S, L).
t(t10, L) :- r(isub:'$isub'(12345, 12845, S, 0, 0), S, L).
t(t11, L) :- r(isub:'$isub'('\x391\\x392\\x393\', '\x3b1\\x3b2\\x3b3\', S, 2, 0), S, L).
t(t12, L) :- r(isub:'$isub'('abc\0\def', abc, S, 0, 2), S, L).
t(t13, L) :- r(isub:'$isub'(aaaaaaaaaa, aaaa, S, 0, 2), S, L).
t(t14, L) :- r(isub:'$isub'(singapore, singapour, S, 0, 2), S, L).
% errors, in the order pl-isub.c reads the arguments: text1, text2, threshold, options
t(t15, L) :- r(isub:'$isub'(_, abc, S, 0, 2), S, L).
t(t16, L) :- r(isub:'$isub'(abc, f(x), S, 0, 2), S, L).
t(t17, L) :- r(isub:'$isub'(abc, abc, S, x, y), S, L).
t(t18, L) :- r(isub:'$isub'(abc, abc, S, x, 2), S, L).
t(t19, L) :- r(isub:'$isub'(abc, abc, S, 0, 1099511627776), S, L).
t(t20, L) :- r(isub:'$isub'(abc, abc, foo, 0, 2), x, L).
% isub/4, both forms (the goal is an argument of r/3: not expanded)
t(t21, L) :- r(isub(abc, abd, S, []), S, L).
t(t22, L) :- r(isub('Abc', abc, S, [normalize(true), zero_to_one(true)]), S, L).
t(t23, L) :- r(isub(abcde, abxde, S, [substring_threshold(0)]), S, L).
t(t24, L) :- r(isub('A.b', ab, true, S), S, L).
t(t25, L) :- r(isub('A.b', ab, false, S), S, L).
