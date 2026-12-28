% The rows of test_s13ssl1_swipl.jl: the foreign library crypto4pl (packages/ssl/crypto4pl.c). ONE program on both
% sides; random bytes are only counted.
:- use_foreign_library(foreign(crypto4pl)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(E, _), R0 = ex(E)),
    copy_term(R0, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

rnd(N, Len-InRange) :-
    crypto_n_random_bytes(N, L), length(L, Len),
    ( forall(member(B, L), (integer(B), B >= 0, B =< 255)) -> InRange = true ; InRange = false ).

% S13SSL2: hash contexts
h(Options, Datas, Codes) :-
    '_crypto_context_new'(C, Options), upd(Datas, C), '_crypto_hash_context_hash'(C, Codes).
upd([], _).
upd([D|Ds], C) :- '_crypto_update_hash_context'(D, C), upd(Ds, C).
fork(Options, H0-H1) :-
    '_crypto_context_new'(C, Options), upd(["ab"], C), '_crypto_hash_context_copy'(C, D), upd(["c"], D),
    '_crypto_hash_context_hash'(C, H0), '_crypto_hash_context_hash'(D, H1).

oh(Parent, Stream, Options) :-
    '_crypto_context_new'(C, Options), '_crypto_open_hash_stream'(Parent, Stream, C).
sh(Stream, H) :-
    '_crypto_stream_hash_context'(Stream, C), '_crypto_hash_context_copy'(C, D), '_crypto_hash_context_hash'(D, H).
wr(Options, Text, H) :-
    open_null_stream(N), oh(N, O, Options), write(O, Text), flush_output(O), sh(O, H), close(O).
rdh(Options, Text, S-H) :-
    open_string(Text, P), oh(P, I, Options), read_string(I, _, S), sh(I, H), close(I).
closed(Options, Parent) :-
    open_null_stream(N), oh(N, O, Options), write(O, x), close(O),
    ( is_stream(N) -> Parent = open, close(N) ; Parent = closed ).

hkdf(Data, Salt, Info, Alg, Enc, N, B) :- '_crypto_data_hkdf'(Data, Salt, Info, Alg, Enc, N, B).

t(t01, L) :- r(rnd(0, X), X, L).
t(t02, L) :- r(rnd(1, X), X, L).
t(t03, L) :- r(rnd(300, X), X, L).
t(t04, L) :- r(crypto_n_random_bytes(-1, _), t, L).
t(t05, L) :- r(crypto_n_random_bytes(a, _), t, L).
t(t06, L) :- r(crypto_n_random_bytes(_, _), t, L).
t(t07, L) :- r(crypto_n_random_bytes(2, [_]), t, L).
t(t08, L) :- r('_crypto_password_hash_pbkdf2'("pw", [1,2,3,4], 1000, H), H, L).
t(t09, L) :- r('_crypto_password_hash_pbkdf2'('p\x100\', [255], 1, H), H, L).
t(t10, L) :- r('_crypto_password_hash_pbkdf2'([112,119], [1,2,3,4], 1000, H), H, L).
t(t11, L) :- r('_crypto_password_hash_pbkdf2'(f(x), [1], 1, _), t, L).
t(t12, L) :- r('_crypto_password_hash_pbkdf2'(a, foo, 1, _), t, L).
t(t13, L) :- r('_crypto_password_hash_pbkdf2'(a, "s", 1, _), t, L).
t(t14, L) :- r('_crypto_password_hash_pbkdf2'(a, [256], 1, _), t, L).
t(t15, L) :- r('_crypto_password_hash_pbkdf2'(a, [1], b, _), t, L).

t(t16, L) :- r(h([], ["abc"], H), H, L).
t(t17, L) :- r(h([algorithm(md5)], [abc], H), H, L).
t(t18, L) :- r(h([algorithm(sha1)], ["a", [98,99]], H), H, L).
t(t19, L) :- r(h([algorithm(sha512)], [abc], H), H, L).
t(t20, L) :- r(h([algorithm(sha224)], [abc], H), H, L).
t(t21, L) :- r(h([algorithm(sha384)], [abc], H), H, L).
t(t22, L) :- r(h([algorithm(sha3_256)], [abc], H), H, L).
t(t23, L) :- r(h([algorithm(blake2s256)], [abc], H), H, L).
t(t24, L) :- r(h([hmac("key")], ["abc"], H), H, L).
t(t25, L) :- r(h([hmac(""), algorithm(sha1)], [abc], H), H, L).
t(t26, L) :- r(fork([], H), H, L).
t(t27, L) :- r(fork([hmac(key)], H), H, L).
t(t28, L) :- r(h([], ['\x100\'], H), H, L).
t(t29, L) :- r(h([encoding(octet)], ['\xff\'], H), H, L).
t(t30, L) :- r(h([encoding(text)], [abc], H), H, L).
t(t31, L) :- r(h([encoding(octet)], ['\x100\'], _), t, L).
t(t32, L) :- r('_crypto_context_new'(_, [encoding(1)]), t, L).
t(t33, L) :- r('_crypto_context_new'(_, [encoding(foo)]), t, L).
t(t34, L) :- r('_crypto_context_new'(_, [algorithm(foo)]), t, L).
t(t35, L) :- r('_crypto_context_new'(_, [algorithm(1)]), t, L).
t(t36, L) :- r('_crypto_context_new'(a, []), t, L).
t(t37, L) :- r('_crypto_context_new'(_, [hmac(f(x))]), t, L).
t(t38, L) :- r('_crypto_context_new'(_, foo), t, L).
t(t39, L) :- r('_crypto_context_new'(_, [close_parent(x)]), t, L).
t(t40, L) :- r('_crypto_update_hash_context'(a, b), t, L).
t(t41, L) :- r('_crypto_hash_context_hash'(_, _), t, L).
t(t42, L) :- r('_crypto_hash_context_copy'(x, _), t, L).
t(t43, L) :- r(h([], [f(x)], _), t, L).

% S13SSL2: hash streams
t(t44, L) :- r(wr([], abc, H), H, L).
t(t45, L) :- r(wr([algorithm(md5)], hello, H), H, L).
t(t46, L) :- r(wr([hmac(key)], abc, H), H, L).
t(t47, L) :- r(wr([], '', H), H, L).
t(t48, L) :- r(rdh([], "abc", X), X, L).
t(t49, L) :- r(rdh([algorithm(sha1)], "hello world", X), X, L).
t(t50, L) :- r(closed([], P), P, L).
t(t51, L) :- r(closed([close_parent(true)], P), P, L).
t(t52, L) :- r(closed([close_parent(false)], P), P, L).
t(t53, L) :- r((open_null_stream(N), '_crypto_open_hash_stream'(N, _, x)), t, L).
t(t54, L) :- r(('_crypto_context_new'(C, []), '_crypto_open_hash_stream'(no_such_stream, _, C)), t, L).
t(t55, L) :- r((open_null_stream(N), '_crypto_context_new'(C, []), '_crypto_open_hash_stream'(N, a, C)), t, L).

% S13SSL2: HKDF
t(t56, L) :- r(hkdf("key", [1,2], "info", sha256, utf8, 32, B), B, L).
t(t57, L) :- r(hkdf(abc, [], '', md5, utf8, 5, B), B, L).
t(t58, L) :- r(hkdf('\xff\', [], '', sha1, octet, 4, B), B, L).
t(t59, L) :- r(hkdf('\x100\', [], '', sha1, octet, 4, B), B, L).
t(t60, L) :- r(hkdf('\x100\', [], '\xff\', sha1, utf8, 4, B), B, L).
t(t61, L) :- r(hkdf(k, [], '\x100\', sha1, utf8, 4, B), B, L).
t(t62, L) :- r(hkdf(k, x, '', sha1, utf8, 4, B), B, L).
t(t63, L) :- r(hkdf(k, [], '', 1, utf8, 4, B), B, L).
t(t64, L) :- r(hkdf(k, [], '', sha1, foo, 4, B), B, L).
t(t65, L) :- r(hkdf(k, [], '', sha1, 1, 4, B), B, L).
t(t66, L) :- r(hkdf(f(x), [], '', sha1, utf8, 4, B), B, L).
t(t67, L) :- r(hkdf(k, [], f(x), sha1, utf8, 4, B), B, L).
t(t68, L) :- r(hkdf(k, [], '', sha1, utf8, -1, B), B, L).
t(t69, L) :- r(hkdf(k, [], '', sha1, utf8, 0, B), B, L).
t(t70, L) :- r(hkdf(k, [], '', sha1, utf8, 9000, B), B, L).
t(t71, L) :- r(hkdf('', [], '', sha256, utf8, 4, B), B, L).
t(t72, L) :- r(hkdf(k, "ab", '', sha1, utf8, 4, B), B, L).
t(t73, L) :- r(hkdf(k, [], '', sha1, utf8, a, B), B, L).

% the kernel's own answers: a stream that is no hash stream, and a context read after its stream was closed
d(d01, L) :- r((open_null_stream(N),
                catch('_crypto_stream_hash_context'(N, _), error(type_error(D, _), _), true)), D, L).
d(d02, L) :- r((open_null_stream(N), oh(N, O, []), write(O, abc), '_crypto_stream_hash_context'(O, C),
                close(O), '_crypto_hash_context_hash'(C, H)), H, L).
d(d03, L) :- r(hkdf(k, [], '', foo, utf8, 4, B), B, L).
% 10.1.21: the rows below are the answers of its C (packages-ssl f855d2b), compiled and run in swipl 10.1.20
hs(G, S, C) :- open_null_stream(N), '_crypto_context_new'(C, [algorithm(sha256), close_parent(true), encoding(octet)]), '_crypto_open_hash_stream'(N, S, C), call(G).
t(t74, L) :- r((hs(true, S, C), '_crypto_stream_hash_context'(S, D), (C == D -> E = same ; E = other), close(S)), E, L).
t(t75, L) :- r((open_null_stream(N), catch('_crypto_stream_hash_context'(N, _), error(type_error(E, _), _), true)), E, L).
t(t76, L) :- r((hs(true, S, C), write(S, abc), close(S), '_crypto_hash_context_hash'(C, H), H = [A,B|_]), A-B, L).
t(t77, L) :- r((open_null_stream(N), '_crypto_context_new'(C, [algorithm(sha256), close_parent(true), encoding(octet)]), '_crypto_open_hash_stream'(N, foo, C)), t, L).
t(t78, L) :- r((open_null_stream(N), '_crypto_context_new'(C, [algorithm(sha256), close_parent(true), encoding(octet)]),
    catch('_crypto_open_hash_stream'(N, foo, C), _, true), write(N, abc), '_crypto_open_hash_stream'(N, S, C), write(S, abc), close(S), '_crypto_hash_context_hash'(C, H), H = [A,B|_],
    (is_stream(N) -> E = open ; E = closed)), A-B-E, L).
