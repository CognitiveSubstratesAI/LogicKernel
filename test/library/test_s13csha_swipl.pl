% The rows of test_s13csha_swipl.jl: library(sha) (packages/clib/sha4pl.c, sha.pl). ONE program on both sides.
:- use_module(library(sha)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

long(N, A) :- length(L, N), maplist(=(0'a), L), atom_codes(A, L).

% the context string is the struct of sha4pl.c: its bytes at the offsets From-Length (S13DIVCLIB2)
part(C, Ranges, Parts) :- findall(P, ( member(F-N, Ranges), sub_string(C, F, N, _, S), string_codes(S, P) ), Parts).
after(N, Opts, C) :- sha_new_ctx(C0, Opts), long(N, A), sha_hash_ctx(C0, A, C, _).
poke(C0, I, B, C) :- string_codes(C0, L0), length(Pre, I), append(Pre, [_|Post], L0), append(Pre, [B|Post], L), string_codes(C, L).

t(t01, L) :- r(sha_hash('', H, [algorithm(sha1)]), H, L).
t(t02, L) :- r(sha_hash(abc, H, [algorithm(sha1)]), H, L).
t(t03, L) :- r(( long(200, A), sha_hash(A, H, [algorithm(sha1)]) ), H, L).
t(t04, L) :- r(( sha_new_ctx(C0, [algorithm(sha1)]), long(70, A), long(130, B), sha_hash_ctx(C0, A, C1, H1), sha_hash_ctx(C1, B, _, H2) ), H1-H2, L).
t(t05, L) :- r(sha_hash('', H, [algorithm(sha224)]), H, L).
t(t06, L) :- r(sha_hash(abc, H, [algorithm(sha224)]), H, L).
t(t07, L) :- r(( long(200, A), sha_hash(A, H, [algorithm(sha224)]) ), H, L).
t(t08, L) :- r(( sha_new_ctx(C0, [algorithm(sha224)]), long(70, A), long(130, B), sha_hash_ctx(C0, A, C1, H1), sha_hash_ctx(C1, B, _, H2) ), H1-H2, L).
t(t09, L) :- r(sha_hash('', H, [algorithm(sha256)]), H, L).
t(t10, L) :- r(sha_hash(abc, H, [algorithm(sha256)]), H, L).
t(t11, L) :- r(( long(200, A), sha_hash(A, H, [algorithm(sha256)]) ), H, L).
t(t12, L) :- r(( sha_new_ctx(C0, [algorithm(sha256)]), long(70, A), long(130, B), sha_hash_ctx(C0, A, C1, H1), sha_hash_ctx(C1, B, _, H2) ), H1-H2, L).
t(t13, L) :- r(sha_hash('', H, [algorithm(sha384)]), H, L).
t(t14, L) :- r(sha_hash(abc, H, [algorithm(sha384)]), H, L).
t(t15, L) :- r(( long(200, A), sha_hash(A, H, [algorithm(sha384)]) ), H, L).
t(t16, L) :- r(( sha_new_ctx(C0, [algorithm(sha384)]), long(70, A), long(130, B), sha_hash_ctx(C0, A, C1, H1), sha_hash_ctx(C1, B, _, H2) ), H1-H2, L).
t(t17, L) :- r(sha_hash('', H, [algorithm(sha512)]), H, L).
t(t18, L) :- r(sha_hash(abc, H, [algorithm(sha512)]), H, L).
t(t19, L) :- r(( long(200, A), sha_hash(A, H, [algorithm(sha512)]) ), H, L).
t(t20, L) :- r(( sha_new_ctx(C0, [algorithm(sha512)]), long(70, A), long(130, B), sha_hash_ctx(C0, A, C1, H1), sha_hash_ctx(C1, B, _, H2) ), H1-H2, L).
t(t21, L) :- r(( long(55, A), sha_hash(A, H1, []), sha_hash(A, H5, [algorithm(sha512)]) ), H1-H5, L).
t(t22, L) :- r(( long(56, A), sha_hash(A, H1, []), sha_hash(A, H5, [algorithm(sha512)]) ), H1-H5, L).
t(t23, L) :- r(( long(63, A), sha_hash(A, H1, []), sha_hash(A, H5, [algorithm(sha512)]) ), H1-H5, L).
t(t24, L) :- r(( long(64, A), sha_hash(A, H1, []), sha_hash(A, H5, [algorithm(sha512)]) ), H1-H5, L).
t(t25, L) :- r(( long(111, A), sha_hash(A, H1, []), sha_hash(A, H5, [algorithm(sha512)]) ), H1-H5, L).
t(t26, L) :- r(( long(112, A), sha_hash(A, H1, []), sha_hash(A, H5, [algorithm(sha512)]) ), H1-H5, L).
t(t27, L) :- r(( long(128, A), sha_hash(A, H1, []), sha_hash(A, H5, [algorithm(sha512)]) ), H1-H5, L).
t(t28, L) :- r(sha_hash(abc, H, []), H, L).
t(t29, L) :- r(( atom_codes(A, [233, 8364]), sha_hash(A, H, []) ), H, L).
t(t30, L) :- r(( atom_codes(A, [233, 0'x]), sha_hash(A, H, [encoding(octet)]) ), H, L).
t(t31, L) :- r(sha_hash("abc", H, [encoding(latin1)]), H, L).
t(t32, L) :- r(sha_hash(abc, H, [algorithm(md5)]), H, L).
t(t33, L) :- r(sha_hash(abc, H, [algorithm(1)]), H, L).
t(t34, L) :- r(sha_hash(f(x), H, []), H, L).
t(t35, L) :- r(hmac_sha('', '', H, [algorithm(sha1)]), H, L).
t(t36, L) :- r(hmac_sha(key, 'The quick brown fox', H, [algorithm(sha1)]), H, L).
t(t37, L) :- r(( long(64, K), hmac_sha(K, abc, H, [algorithm(sha1)]) ), H, L).
t(t38, L) :- r(( long(200, K), long(300, D), hmac_sha(K, D, H, [algorithm(sha1)]) ), H, L).
t(t39, L) :- r(hmac_sha('', '', H, [algorithm(sha256)]), H, L).
t(t40, L) :- r(hmac_sha(key, 'The quick brown fox', H, [algorithm(sha256)]), H, L).
t(t41, L) :- r(( long(64, K), hmac_sha(K, abc, H, [algorithm(sha256)]) ), H, L).
t(t42, L) :- r(( long(200, K), long(300, D), hmac_sha(K, D, H, [algorithm(sha256)]) ), H, L).
t(t43, L) :- r(hmac_sha(key, abc, H, [algorithm(sha512)]), H, L).
t(t44, L) :- r(sha_hash_ctx(bad, abc, _, H), H, L).
t(t45, L) :- r(sha_hash_ctx("bad", abc, _, H), H, L).
t(t46, L) :- r(( sha_new_ctx(C, [encoding(octet)]), sha_hash_ctx(C, abc, _, H0), sha_hash_ctx(C, abc, _, H) ), H0-H, L).
t(t47, L) :- r(( sha_hash(abc, D, []), crypto_hash:hash_atom(D, H) ), H, L).
% the bytes of a context
t(t48, L) :- r(findall(N, ( member(A, [sha1, sha224, sha256, sha384, sha512]), sha_new_ctx(C, [algorithm(A)]), string_length(C, N) ), Ns), Ns, L).
t(t49, L) :- r(( sha_new_ctx(C, []), part(C, [0-4, 8-60], P) ), P, L).
t(t50, L) :- r(( sha_new_ctx(C, [algorithm(sha384), encoding(octet)]), part(C, [0-4, 8-16, 32-88, 248-4], P) ), P, L).
t(t51, L) :- r(( after(70, [], C), part(C, [0-4, 8-124], P) ), P, L).
t(t52, L) :- r(( after(70, [algorithm(sha224)], C), part(C, [0-4, 8-16, 32-112, 248-4], P) ), P, L).
t(t53, L) :- r(( after(150, [algorithm(sha256)], C), part(C, [0-4, 8-16, 32-112, 248-4], P) ), P, L).
t(t54, L) :- r(( after(200, [algorithm(sha384)], C), part(C, [0-4, 8-16, 32-220], P) ), P, L).
t(t55, L) :- r(( after(300, [algorithm(sha512)], C), part(C, [0-4, 8-16, 32-220], P) ), P, L).
% a context changed by hand
t(t56, L) :- r(( sha_new_ctx(C0, []), poke(C0, 1, 0, C), sha_hash_ctx(C, abc, _, H) ), H, L0), sub_atom(L0, 0, 26, _, L).
t(t57, L) :- e(( sha_new_ctx(C0, []), poke(C0, 16, 5, C), sha_hash_ctx(C, abc, _, H) ), H, L).
t(t58, L) :- e(( sha_new_ctx(C0, [algorithm(sha512)]), poke(C0, 16, 28, C), sha_hash_ctx(C, abc, _, H) ), H, L).
t(t59, L) :- r(( sha_new_ctx(C0, []), poke(C0, 40, 64, C), sha_hash_ctx(C, abc, C2, _), part(C2, [40-8], P) ), P, L).
t(t60, L) :- r(( sha_new_ctx(C0, []), poke(C0, 5, 77, C1), poke(C1, 200, 78, C), sha_hash_ctx(C, abc, C2, _), part(C2, [5-1, 200-1], P) ), P, L).
% sha4pl.c of 10.1.21: every byte of a context is written, and a context that is not consistent is none
t(t61, L) :- r(( sha_new_ctx(C, [algorithm(sha1)]), part(C, [0-256], P) ), P, L).
t(t62, L) :- r(( sha_new_ctx(C, [algorithm(sha224)]), part(C, [0-256], P) ), P, L).
t(t63, L) :- r(( sha_new_ctx(C, [algorithm(sha256), encoding(octet)]), part(C, [0-256], P) ), P, L).
t(t64, L) :- r(( sha_new_ctx(C, [algorithm(sha384)]), part(C, [0-256], P) ), P, L).
t(t65, L) :- r(( sha_new_ctx(C, [encoding(utf8), algorithm(sha512)]), part(C, [0-256], P) ), P, L).
t(t66, L) :- r(( sha_new_ctx(C0, [algorithm(sha256)]), sha_hash_ctx(C0, abc, C, _), part(C, [0-256], P) ), P, L).
t(t67, L) :- e(( sha_new_ctx(C0, []), poke(C0, 8, 5, C), sha_hash_ctx(C, abc, _, H) ), H, L).
t(t68, L) :- e(( sha_new_ctx(C0, []), poke(C0, 8, 1, C), sha_hash_ctx(C, abc, _, H) ), H, L).
t(t69, L) :- e(( sha_new_ctx(C0, []), poke(C0, 35, 128, C), sha_hash_ctx(C, abc, _, H) ), H, L).
t(t70, L) :- e(( sha_new_ctx(C0, [algorithm(sha256)]), poke(C0, 248, 64, C), sha_hash_ctx(C, abc, _, H) ), H, L).
t(t71, L) :- e(( sha_new_ctx(C0, [algorithm(sha512)]), poke(C0, 16, 65, C), sha_hash_ctx(C, abc, _, H) ), H, L).
t(t72, L) :- r(( sha_new_ctx(C0, []), poke(C0, 248, 64, C), sha_hash_ctx(C, abc, _, H) ), H, L).
% the formal only: a context prints as a string of 256 characters
e(Goal, T, L) :- catch(( call(Goal) -> L0 = yes(T) ; L0 = no ), error(E, _), ( functor(E, N, A), arg(1, E, D), L0 = ex(N/A, D) )),
    format(atom(L), "~q", [L0]).
