% The rows of test_s13chash_swipl.jl: library(md5) (packages/clib/md54pl.c, md5.c). ONE program on both sides.
:- use_module(library(md5)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

long(N, A) :- length(L, N), maplist(=(0'a), L), atom_codes(A, L).

t(t01, L) :- r(md5_hash('', H, []), H, L).
t(t02, L) :- r(md5_hash(abc, H, []), H, L).
t(t03, L) :- r(md5_hash("message digest", H, []), H, L).
t(t04, L) :- r(md5_hash([0'a, 0'b, 0'c], H, []), H, L).
t(t05, L) :- r(md5_hash([a, b, c], H, []), H, L).
t(t06, L) :- r(( long(55, A), md5_hash(A, H, []) ), H, L).
t(t07, L) :- r(( long(56, A), md5_hash(A, H, []) ), H, L).
t(t08, L) :- r(( long(63, A), md5_hash(A, H, []) ), H, L).
t(t09, L) :- r(( long(64, A), md5_hash(A, H, []) ), H, L).
t(t10, L) :- r(( long(65, A), md5_hash(A, H, []) ), H, L).
t(t11, L) :- r(( long(200, A), md5_hash(A, H, []) ), H, L).
t(t12, L) :- r(( atom_codes(A, [233, 8364]), md5_hash(A, H, []) ), H, L).
t(t13, L) :- r(( atom_codes(A, [233, 0'x]), md5_hash(A, H, [encoding(octet)]) ), H, L).
t(t14, L) :- r(( atom_codes(A, [233, 0'x]), md5_hash(A, H, [encoding(utf8)]) ), H, L).
t(t15, L) :- r(( atom_codes(A, [8364]), md5_hash(A, H, [encoding(octet)]) ), H, L).
t(t16, L) :- r(md5_hash(abc, H, [encoding(latin1)]), H, L).
t(t17, L) :- r(md5_hash(abc, H, [encoding(1)]), H, L).
t(t18, L) :- r(md5_hash(abc, H, [encoding(_)]), H, L).
t(t19, L) :- r(md5_hash(f(x), H, []), H, L).
t(t20, L) :- r(md5_hash(_, H, []), H, L).
t(t21, L) :- r(md5_hash(42, H, []), H, L).
t(t22, L) :- r(md5_hash(abc, '900150983cd24fb0d6963f7d28e17f72', []), ok, L).
t(t23, L) :- r(md5_hash(abc, wrong, []), x, L).
t(t24, L) :- r(md5_hash(abc, H, notalist), H, L).
