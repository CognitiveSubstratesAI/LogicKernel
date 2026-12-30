% The rows of test_s13porter_swipl.jl: packages/nlp porter_stem.c. ONE program on both sides.
:- use_module(library(porter_stem)).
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

s([], []).
s([W|Ws], [S|Ss]) :- porter_stem(W, S), s(Ws, Ss).

% porter_stem/2: step1ab, step1c
t(t01, L) :- r(s([caresses, ponies, ties, caress, cats, feed, agreed, disabled], S), S, L).
t(t02, L) :- r(s([matting, mating, meeting, milling, messing, meetings, hopping, falling, hissing, filing, sized, conflated, troubled], S), S, L).
t(t03, L) :- r(s([happy, sky, ied, sses, ss, a, is, was, ''], S), S, L).
% step2
t(t04, L) :- r(s([relational, conditional, valenci, hesitanci, digitizer, conformabli, radicalli, differentli, vileli, analogousli], S), S, L).
t(t05, L) :- r(s([vietnamization, predication, operator, feudalism, decisiveness, hopefulness, callousness, formaliti, sensitiviti, sensibiliti, archaeology], S), S, L).
% step3, step4, step5
t(t06, L) :- r(s([triplicate, formative, formalize, electriciti, electrical, hopeful, goodness], S), S, L).
t(t07, L) :- r(s([revival, allowance, inference, airliner, gyroscopic, adjustable, defensible, irritant, replacement, adjustment, dependent], S), S, L).
t(t08, L) :- r(s([adoption, homologou, communism, activate, angulariti, homologous, effective, bowdlerize, onion, lion], S), S, L).
t(t09, L) :- r(s([probate, rate, cease, controll, roll, generalizations, oscillators], S), S, L).
% case, accents (the first length-of-the-input characters are stemmed), non-atoms
% t10, t11: 10.1.21 (packages-nlp 3554226) stems the unaccented text in full; the installed swipl is 10.1.20 and answers
% 'Ecole' in t10 and abc in t11.
t(t10, L) :- r(s(['RUNNING', 'Caf\xE9\s', '\xC9\COLES', 'stra\xDF\es', 'na\xEF\vely', 'd\xD8\ing'], S), S, L).
t(t11, L) :-
    r(( s(['\xE6\\xE6\\xE6\ing', '\xDF\\xDF\ies', 'abc\0\def'], [A,B,C]), atom_codes(C, Cs) ), [A,B,Cs], L).
t(t12, L) :- r(s([12345, -7, 1.5, "Jumping", [0'r, 0'a, 0'n]], S), S, L).
t(t13, L) :- r(porter_stem(running, run), x, L).
t(t14, L) :- r(porter_stem(_, _), x, L).
t(t15, L) :- r(porter_stem(f(x), S), S, L).
t(t16, L) :- r(porter_stem('\x3b1\', S), S, L).
% unaccent_atom/2
t(t17, L) :- r(unaccent_atom('\xC0\\xC6\\xC7\\xD0\\xD1\\xDD\\xDF\\xE6\\xFF\', S), S, L).
t(t18, L) :- r(unaccent_atom('\xD7\\xD8\\xDE\\xF7\\xF8\\xFE\\xBF\', S), S, L).
t(t19, L) :- r(unaccent_atom("plain", S), S, L).
t(t20, L) :- r(unaccent_atom('', S), S, L).
t(t21, L) :- r(unaccent_atom(42, S), S, L).
t(t22, L) :- r(unaccent_atom(_, S), S, L).
t(t23, L) :- r(unaccent_atom('\x3b1\', S), S, L).
% tokenize_atom/2
t(t24, L) :- r(tokenize_atom('Hello, World! x1 1abc -a a-1', S), S, L).
t(t25, L) :- r(tokenize_atom('42 -3 3.14 1.5e3 2E-2 7e+3 007 - 1', S), S, L).
t(t26, L) :- r(tokenize_atom('5. .5 1e 1e+ 3ex -', S), S, L).
t(t27, L) :- r(tokenize_atom('  ', S), S, L).
t(t28, L) :- r(tokenize_atom('a 1.0e999 b', S), S, L).
t(t29, L) :- r(tokenize_atom('\x3b1\\x3b2\ 12, -2.5 \x3b3\-9', S), S, L).
t(t30, L) :- r(tokenize_atom("Caf\xE9\ na\xEF\ve", S), S, L).
t(t31, L) :- r(tokenize_atom(_, S), S, L).
t(t32, L) :- r(tokenize_atom(f(x), S), S, L).
t(t33, L) :- r(tokenize_atom('a b', [a|T]), T, L).
t(t34, L) :- r(tokenize_atom('a b', [z|_]), x, L).
% atom_to_stem_list/2
t(t35, L) :- r(atom_to_stem_list('The cats are running, 2 ponies (3.5)!', S), S, L).
t(t36, L) :- r(atom_to_stem_list('\xC9\l\xE9\phants STRA\xDF\E \xE6\ing', S), S, L).
t(t37, L) :- r(atom_to_stem_list('', S), S, L).
t(t38, L) :- r(atom_to_stem_list(_, S), S, L).
t(t39, L) :- r(atom_to_stem_list('\x3b1\', S), S, L).
t(t40, L) :- r(atom_to_stem_list(f(x), S), S, L).

% t41 to t47: 10.1.21 (packages-nlp 3554226), upstream's test_nlp.pl; the installed swipl is 10.1.20 and has other answers
% for t41 to t43 and is slow on t47.
t(t41, L) :- r(porter_stem('\xDF\\xDF\\xDF\ations', S), S, L).
t(t42, L) :- r(porter_stem('\xC6\bles', S), S, L).
t(t43, L) :- r(porter_stem('\xC9\COLES', S), S, L).
t(t44, L) :- r(atom_to_stem_list('\xC6\bles', S), S, L).
t(t45, L) :- r(unaccent_atom('\xC6\bles', S), S, L).
t(t46, L) :-
    r(( format(atom(A), '~*c', [1500, 0xC6]), unaccent_atom(A, U), atom_length(U, N),
        sub_atom(U, 2998, 2, _, End) ), N-End, L).
t(t47, L) :-
    r(( format(atom(A), 'a~*cing', [200000, 0'y]), porter_stem(A, S), atom_length(S, N),
        sub_atom(S, 199998, 3, _, End) ), N-End, L).
% a word that is longer than the buffer only without its accents
t(t48, L) :-
    r(( format(atom(A), '~*cing', [600, 0xC6]), porter_stem(A, S), atom_length(S, N),
        sub_atom(S, 1197, 3, _, End) ), N-End, L).
% y after a consonant is a vowel (every version)
t(t49, L) :- r(s([flying, crying, typing], S), S, L).
% S13DIVPKG3: every suffix of steps 1 to 5 after stems of measure 0, 1 and 2 (with a vowel, a double consonant, a
% consonant-vowel-consonant end)
stems(Bases, Suffixes, Out) :-
    findall(W, ( member(B, Bases), member(S, Suffixes), atom_concat(B, S, W) ), Ws),
    s(Ws, Out).

bases(['', tr, rel, agre, hopp, fil, siz, gener, abil, controll, roll, adopt, homolog, depend, cav]).

t(t50, L) :- bases(B), r(stems(B, [s, sses, ies, eed, ed, ing, y, at, bl, iz, ated, bled, ized], O), O, L).
t(t51, L) :- bases(B), r(stems(B, [ational, tional, enci, anci, izer, abli, bli, alli, entli, eli, ousli, ization, ation,
    ator, alism, iveness, fulness, ousness, aliti, iviti, biliti, logi], O), O, L).
t(t52, L) :- bases(B), r(stems(B, [icate, ative, alize, iciti, ical, ful, ness], O), O, L).
t(t53, L) :- bases(B), r(stems(B, [al, ance, ence, er, ic, able, ible, ant, ement, ment, ent, ion, sion, tion, ou, ism, ate,
    iti, ous, ive, ize, e, ll], O), O, L).
% numbers that do not read, the end of the input in a number, spaces beyond ASCII
t(t54, L) :- r(tokenize_atom('1e1000 -1.5e999 1e400abc 100000000000000000000000000000 1_000 0x1F 2E+3', S), S, L).
t(t55, L) :- r(atom_to_stem_list('1e1000 -1.5e999 1e400abc 100000000000000000000000000000 1_000 0x1F 2E+3', S), S, L).
t(t56, L) :- r(tokenize_atom('\x100\1e1000 -7', S), S, L).
t(t57, L) :- r(tokenize_atom('a\x2003\b\xA0\c\x3000\d', S), S, L).
t(t58, L) :- r(porter_stem('\x100\', S), S, L).
t(t59, L) :- r(unaccent_atom('\x100\', S), S, L).
t(t60, L) :- r(atom_to_stem_list('\x100\ a', S), S, L).
