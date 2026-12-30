% The rows of test_s13dmeta_swipl.jl: the foreign library double_metaphone. ONE program on both sides.
:- use_module(library(double_metaphone)).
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

% the two codes of each word
dm([], []).
dm([W|Ws], [P-S|Cs]) :- double_metaphone(W, P, S), dm(Ws, Cs).

% one row per letter or rule of double_metaphone.c
t(t01, L) :- r(dm([smith, 'Schmidt', '', xavier, a, ubbe], X), X, L).
t(t02, L) :- r(dm(['GNOME', knight, pneumonia, wrack, psalm, lamb, bubble], X), X, L).
t(t03, L) :- r(dm([caesar, chianti, michael, chorus, chemistry, chore, character], X), X, L).
t(t04, L) :- r(dm([wachtler, orchestra, architect, 'McHugh', 'Van Chagy', cheese, ache], X), X, L).
t(t05, L) :- r(dm([czerny, wicz, focaccia, bellocchio, bacchus, accident, succeed, mccaffrey], X), X, L).
t(t06, L) :- r(dm([bacher, macher, acha, 'mac gregor', 'McClellan', ciao, cello, cycle, lock, cat], X), X, L).
t(t07, L) :- r(dm([edge, edgar, midterm, daddy, dog, fluff, fan], X), X, L).
t(t08, L) :- r(dm([laugh, hugh, ghislane, ghost, bough, broughton, though, aghast, weight, afghan], X), X, L).
t(t09, L) :- r(dm([agnes, signed, cagney, tagliaro, signature, sign, egg, biaggi], X), X, L).
t(t10, L) :- r(dm([gerald, gym, danger, ranger, energy, ogy, gin, getz, soggier, gier], X), X, L).
t(t11, L) :- r(dm([hal, ahoy, hh, 'Jose', 'San Jacinto', 'Jose Canseco', jankelowicz, bajador, raj, hajj], X), X, L).
t(t12, L) :- r(dm([kit, trekker, cabrillo, gallegos, hallo, balls, mull, thumb, dumber, summer], X), X, L).
t(t13, L) :- r(dm([inn, nun, photo, campbell, raspberry, pop, quack, aqqa], X), X, L).
t(t14, L) :- r(dm([rogier, hochmeier, err, island, carlysle, sugar, sheik, sholz, sio, siam], X), X, L).
t(t15, L) :- r(dm([snider, sz, school, schermerhorn, schenker, schloss, schwa, science, scan, resnais, artois, pass], X), X, L).
t(t16, L) :- r(dm([nation, catia, match, thomas, thames, think, 'van th', matthew, attach, letter], X), X, L).
t(t17, L) :- r(dm([vivid, savvy, wrong, wasserman, whisky, 'Uomo', arnow, filipowicz, 'Horowitz', kowalski, two], X), X, L).
t(t18, L) :- r(dm([breaux, box, exxon, zhao, pizza, zza, mazur, tz, czar, rizzo], X), X, L).
% bytes outside ASCII: 199 (C cedilla) and 209 (N tilde) have rules; their lower case forms are not upcased
t(t19, L) :- r(dm(['\xC7\a\xD1\o', '\xE7\a\xF1\o', 'm\xFC\ller'], X), X, L).
% the four codes stop at length 4
t(t20, L) :- r(dm([supercalifragilistic, bababax], X), X, L).
% text types of the first argument
t(t21, L) :- r(dm(["Peter", [p,e,t], [0'a, 0'b]], X), X, L).
t(t22, L) :- r(double_metaphone(smith, P), P, L).
% errors
t(t23, L) :- r(double_metaphone(_, P, S), P-S, L).
t(t24, L) :- r(double_metaphone(12, P, S), P-S, L).
t(t25, L) :- r(double_metaphone(1.5, P), P, L).
t(t26, L) :- r(double_metaphone(f(x), P), P, L).
t(t27, L) :- r(double_metaphone('ab\x100\', P, S), P-S, L).
% output arguments already bound: the primary first
t(t28, L) :- r(double_metaphone(smith, xxx, S), S, L).
t(t29, L) :- r(double_metaphone(smith, 'SM0', S), S, L).
t(t30, L) :- r(double_metaphone(smith, P, zz), P, L).
t(t31, L) :- r(double_metaphone(smith, "SM0", S), S, L).
% 10.1.21: a text with a 0 code is refused
t(t32, L) :- r(double_metaphone('ab\0\CD', P, S), P-S, L).
t(t33, L) :- r(double_metaphone('x\0\', P), P, L).
% S13DIVPKG3: every letter group the C tests for, at the start of a word, after a vowel, inside a word and after "van "
cores(['a', 'ach', 'aggi', 'ai', 'alle', 'am', 'archit', 'as', 'au', 'b', 'bacher', 'c', 'caesar', 
    'cc', 'ce', 'cg', 'ch', 'chae', 'chia', 'chore', 'ci', 'cia', 'cie', 'cio', 'ck', 'cq', 'cy', 
    'cz', 'd', 'danger', 'dd', 'dg', 'dt', 'e', 'eau', 'eb', 'ed', 'ei', 'el', 'em', 'en', 'ep', 
    'er', 'es', 'et', 'ewski', 'ewsky', 'ey', 'f', 'fx', 'g', 'gn', 'h', 'harac', 'haris', 'heim', 
    'hem', 'hia', 'hoek', 'holm', 'holz', 'hor', 'hu', 'hym', 'i', 'iau', 'ib', 'ie', 'il', 'illa', 
    'illo', 'in', 'isl', 'j', 'jose', 'k', 'kl', 'kn', 'ks', 'l', 'li', 'm', 'ma', 'macher', 
    'manger', 'mc', 'me', 'n', 'o', 'oggi', 'ogy', 'oi', 'om', 'oo', 'orches', 'orchid', 'os', 'ou', 
    'owski', 'owsky', 'p', 'pn', 'ps', 'q', 'r', 'ranger', 'rgy', 's', 'sc', 'sch', 'sh', 'sia', 
    'sian', 'sio', 'sk', 'sugar', 't', 'tch', 'th', 'tia', 'tion', 'tk', 'ts', 'tth', 'u', 'uccee', 
    'ucces', 'umb', 'uy', 'v', 'w', 'wh', 'wicz', 'witz', 'wr', 'x', 'y', 'ysl', 'z', 'za', 'zi', 
    'zo']).
words(Prefix, Suffix, Codes) :-
    cores(Cs),
    findall(P-S, ( member(C, Cs), atomic_list_concat([Prefix, C, Suffix], W), double_metaphone(W, P, S) ), Codes).

t(t34, L) :- r(words('', '', S), S, L).
t(t35, L) :- r(words('', e, S), S, L).
t(t36, L) :- r(words('', a, S), S, L).
t(t37, L) :- r(words('', isz, S), S, L).
t(t38, L) :- r(words(a, '', S), S, L).
t(t39, L) :- r(words(a, e, S), S, L).
t(t40, L) :- r(words(a, a, S), S, L).
t(t41, L) :- r(words(a, isz, S), S, L).
t(t42, L) :- r(words(ma, '', S), S, L).
t(t43, L) :- r(words(ma, e, S), S, L).
t(t44, L) :- r(words(ma, a, S), S, L).
t(t45, L) :- r(words(ma, isz, S), S, L).
t(t46, L) :- r(words('van ', '', S), S, L).
t(t47, L) :- r(words('van ', e, S), S, L).
t(t48, L) :- r(words('van ', a, S), S, L).
t(t49, L) :- r(words('van ', isz, S), S, L).
