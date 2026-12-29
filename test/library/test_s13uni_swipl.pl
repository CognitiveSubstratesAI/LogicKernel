% The rows of test_s13uni_swipl.jl: library(uniname) (packages/utf8proc/uniname.pl over uniname4pl.c). One program on
% both sides; each row prints its own answer.
:- use_module(library(uniname)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(F, _), R0 = ex(F)),
    copy_term(R0, R),
    numbervars(R, 0, _),
    format(atom(Line), "~W", [R, [quoted(true), numbervars(true)]]).

t(t01, L) :- r((unicode_name(0'A, N)), N, L).
t(t02, L) :- r((unicode_name(0'z, N)), N, L).
t(t03, L) :- r((unicode_name(0xE9, N)), N, L).
t(t04, L) :- r((unicode_name(0x3B1, N)), N, L).
t(t05, L) :- r((unicode_name(0x20AC, N)), N, L).
t(t06, L) :- r((unicode_name(0x27E8, N)), N, L).
t(t07, L) :- r((unicode_name(0x1F600, N)), N, L).
t(t08, L) :- r((unicode_name(0x13000, N)), N, L).
t(t09, L) :- r((unicode_name(0x3400, N)), N, L).
t(t10, L) :- r((unicode_name(0x4E2D, N)), N, L).
t(t11, L) :- r((unicode_name(0x9FFF, N)), N, L).
t(t12, L) :- r((unicode_name(0xAC00, N)), N, L).
t(t13, L) :- r((unicode_name(0xD55C, N)), N, L).
t(t14, L) :- r((unicode_name(0xD7A3, N)), N, L).
t(t15, L) :- r((unicode_name(0xF900, N)), N, L).
t(t16, L) :- r((unicode_name(0x2F800, N)), N, L).
t(t17, L) :- r((unicode_name(0x13460, N)), N, L).
t(t18, L) :- r((unicode_name(0x17000, N)), N, L).
t(t19, L) :- r((unicode_name(0x18B00, N)), N, L).
t(t20, L) :- r((unicode_name(0x1B170, N)), N, L).
t(t21, L) :- r((unicode_name(0x323B0, N)), N, L).
t(t22, L) :- r((unicode_name(0, N)), N, L).
t(t23, L) :- r((unicode_name(10, N)), N, L).
t(t24, L) :- r((unicode_name(0x80, N)), N, L).
t(t25, L) :- r((unicode_name(0xD800, N)), N, L).
t(t26, L) :- r((unicode_name(0xE000, N)), N, L).
t(t27, L) :- r((unicode_name(0x378, N)), N, L).
t(t28, L) :- r((unicode_name(0x10FFFF, N)), N, L).
t(t29, L) :- r((unicode_name(0x110000, N)), N, L).
t(t30, L) :- r((unicode_name(-1, N)), N, L).
t(t31, L) :- r((unicode_name(1099511627776, N)), N, L).
t(t32, L) :- r((unicode_name(1180591620717411303424, N)), N, L).
t(t33, L) :- r((unicode_name(0'A, 'LATIN CAPITAL LETTER A')), x, L).
t(t34, L) :- r((unicode_name(0'A, 'LATIN CAPITAL LETTER B')), x, L).
t(t35, L) :- r((unicode_name(0'A, f(x))), x, L).
t(t36, L) :- r((unicode_name(0'A, "LATIN CAPITAL LETTER A")), x, L).
t(t37, L) :- r((unicode_name(C, 'EURO SIGN')), C, L).
t(t38, L) :- r((unicode_name(C, "EURO SIGN")), C, L).
t(t39, L) :- r((unicode_name(C, [0'E,0'U,0'R,0'O,0' ,0'S,0'I,0'G,0'N])), C, L).
t(t40, L) :- r((unicode_name(C, 'LATIN CAPITAL LETTER A')), C, L).
t(t41, L) :- r((unicode_name(C, 'CJK UNIFIED IDEOGRAPH-4E2D')), C, L).
t(t42, L) :- r((unicode_name(C, 'CJK UNIFIED IDEOGRAPH-4e2d')), C, L).
t(t43, L) :- r((unicode_name(C, 'CJK UNIFIED IDEOGRAPH-04E2D')), C, L).
t(t44, L) :- r((unicode_name(C, 'CJK UNIFIED IDEOGRAPH-0041')), C, L).
t(t45, L) :- r((unicode_name(C, 'CJK UNIFIED IDEOGRAPH- 4E2D')), C, L).
t(t46, L) :- r((unicode_name(C, 'CJK UNIFIED IDEOGRAPH-0x4E2D')), C, L).
t(t47, L) :- r((unicode_name(C, 'CJK UNIFIED IDEOGRAPH-')), C, L).
t(t48, L) :- r((unicode_name(C, 'CJK COMPATIBILITY IDEOGRAPH-F900')), C, L).
t(t49, L) :- r((unicode_name(C, 'CJK COMPATIBILITY IDEOGRAPH-2F800')), C, L).
t(t50, L) :- r((unicode_name(C, 'EGYPTIAN HIEROGLYPH A001')), C, L).
t(t51, L) :- r((unicode_name(C, 'EGYPTIAN HIEROGLYPH-13460')), C, L).
t(t52, L) :- r((unicode_name(C, 'NUSHU CHARACTER-1B170')), C, L).
t(t53, L) :- r((unicode_name(C, 'HANGUL SYLLABLE GA')), C, L).
t(t54, L) :- r((unicode_name(C, 'HANGUL SYLLABLE HAN')), C, L).
t(t55, L) :- r((unicode_name(C, 'HANGUL SYLLABLE HIH')), C, L).
t(t56, L) :- r((unicode_name(C, 'HANGUL SYLLABLE ')), C, L).
t(t57, L) :- r((unicode_name(C, 'HANGUL SYLLABLE XX')), C, L).
t(t58, L) :- r((unicode_name(C, 'euro sign')), C, L).
t(t59, L) :- r((unicode_name(C, 'NO SUCH NAME')), C, L).
t(t60, L) :- r((unicode_name(C, 'EURO SIGN ')), C, L).
t(t61, L) :- r((unicode_name(C, 'EURO')), C, L).
t(t62, L) :- r((unicode_name(C, '')), C, L).
t(t63, L) :- r((unicode_name(C, 'EURO SIGN\0\junk')), C, L).
t(t64, L) :- r((unicode_name(C, 1)), C, L).
t(t65, L) :- r((unicode_name(C, f(x))), C, L).
t(t66, L) :- r((unicode_name(C, [a|_])), C, L).
t(t67, L) :- r((unicode_name(C, [f(x)])), C, L).
t(t68, L) :- r((unicode_name(foo, 'EURO SIGN')), x, L).
t(t69, L) :- r(((unicode_name(C, N), C >= 0)), C-N, L).
t(t70, L) :- r(((unicode_name(C, N), C =:= 34)), C-N, L).
t(t71, L) :- r(((unicode_name(C, N), C >= 0x100)), C-N, L).
t(t72, L) :- r(((unicode_name(C, N), C =:= 0x3401)), C-N, L).

rows(72).

% t73: 10.1.21 (packages-utf8proc 8fca2af), upstream's test_uniname.pl; the installed swipl is 10.1.20 and answers 65.
t(t73, L) :- r((unicode_name(C, "LATIN CAPITAL LETTER A\u0000junk")), C, L).
