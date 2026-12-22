% The rows of test_s13csha_swipl.jl: library(sha) (packages/clib/sha4pl.c, sha.pl). ONE program on both sides.
:- use_module(library(sha)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

long(N, A) :- length(L, N), maplist(=(0'a), L), atom_codes(A, L).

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
