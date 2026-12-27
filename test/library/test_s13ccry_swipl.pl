% The rows of test_s13ccry_swipl.jl: library(crypt) (packages/clib/crypt.c, md5passwd.c; the two crypt cases of
% test_crypt.pl are t01 and t02) and library(hash_stream) (packages/clib/hash_stream.c). ONE program on both sides.
:- use_module(library(crypt)).
:- use_module(library(hash_stream)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% hash_stream's helpers (the written file is in the directory the test changes to)
rd(S, Cs) :- get_code(S, C), ( C == -1 -> Cs = [] ; Cs = [C|T], rd(S, T) ).

read_hash(Text, Alg, Codes, Hash) :-
    open_string(Text, In0),
    open_hash_stream(In0, In, [algorithm(Alg)]),
    rd(In, Codes),
    stream_hash(In, Hash),
    close(In).

write_hash(Goal, Options, Hash) :-
    open(lk_s13ccry_out, write, File),
    open_hash_stream(File, Out, Options),
    call(Goal, Out),
    stream_hash(Out, Hash),
    close(Out).

hello(S) :- write(S, hello).
nothing(_).
long(S) :- forall(between(1, 3000, I), format(S, "~d,", [I])).

% test_crypt.pl: default, md5
t(t01, L) :- r(( P = "My password",
                 ( catch(crypt(P, E), _, fail) -> ground(E), crypt(P, E) ; true ) ), ok, L).
t(t02, L) :- r(( P = "My password", phrase("$1$", E, _), crypt(P, E), ground(E), crypt(P, E) ), ok, L).
% the $1$ form
t(t03, L) :- r(( atom_codes('$1$abcdefgh', S), append(S, T, E), length(S, _), T = [], crypt(secret, E) ), x, L).
t(t04, L) :- r(( E = ['$','1','$',a,b,c,d,e,f,g,h|_], crypt(secret, E), atom_chars(A, E) ), A, L).
t(t05, L) :- r(( atom_codes('$1$abcdefgh', S), append(S, _, E), crypt(secret, E), atom_codes(A, E) ), A, L).
t(t06, L) :- r(( atom_codes('$1$abcdefgh', S), append(S, _, E), crypt('', E), atom_codes(A, E) ), A, L).
t(t07, L) :- r(( atom_codes('$1$abcdefgh', S), append(S, _, E),
                 crypt('a password that is longer than sixteen bytes', E), atom_codes(A, E) ), A, L).
t(t08, L) :- r(( atom_codes('$1$abcdefgh', S), append(S, _, E), crypt(secret, E),
                 atom_codes(A, E), crypt("secret", A) ), ok, L).
t(t09, L) :- r(( atom_codes('$1$abcdefgh', S), append(S, _, E), crypt(secret, E),
                 atom_codes(A, E), crypt(other, A) ), x, L).
t(t10, L) :- r(crypt(secret, '$1$nodollar'), x, L).
% the system's crypt(3)
t(t11, L) :- r(( E = [a,b|_], crypt(secret, E), atom_chars(A, E) ), A, L).
t(t12, L) :- r(( atom_codes(ab, S), append(S, _, E), crypt(secret, E), atom_codes(A, E) ), A, L).
t(t13, L) :- r(( E = [a,b|_], crypt(secret, E), atom_chars(A, E), crypt(secret, A) ), ok, L).
t(t14, L) :- r(( E = [a,b|_], crypt(secret, E), atom_chars(A, E), crypt(other, A) ), x, L).
t(t15, L) :- r(( crypt(secret, E), length(E, N) ), N, L).
t(t16, L) :- r(crypt(secret, abc), x, L).
% errors
t(t17, L) :- r(crypt(_, _), x, L).
t(t18, L) :- r(crypt(f(a), _), x, L).
t(t19, L) :- r(crypt(secret, [abc|_]), x, L).
t(t20, L) :- r(crypt(secret, [256|_]), x, L).
t(t21, L) :- r(crypt(secret, [_,b]), x, L).
% hash_stream: what is read and written
t(t22, L) :- r(( read_hash("hello", md5, Cs, H), atom_codes(A, Cs) ), A-H, L).
t(t23, L) :- r(read_hash("", md5, _, H), H, L).
t(t24, L) :- r(write_hash(hello, [algorithm(md5)], H), H, L).
t(t25, L) :- r(write_hash(nothing, [algorithm(md5)], H), H, L).
t(t26, L) :- r(write_hash(long, [algorithm(md5)], H), H, L).
t(t27, L) :- r(( open_null_stream(N), open_hash_stream(N, O, [algorithm(md5), close_parent(false)]),
                 write(O, hello), close(O), is_stream(N), close(N) ), ok, L).
t(t28, L) :- r(( open_null_stream(N), open_hash_stream(N, O, [algorithm(md5)]),
                 close(O), \+ is_stream(N) ), ok, L).
t(t29, L) :- r(( open_null_stream(N), open_hash_stream(N, _, [algorithm(crc)]) ), x, L).
t(t30, L) :- r(( open_null_stream(N), open_hash_stream(N, _, [algorithm(1)]) ), x, L).
t(t31, L) :- r(( open_null_stream(N),
                 catch(stream_hash(N, _), error(domain_error(D, _), _), true) ), D, L).
t(t32, L) :- r(open_hash_stream(_, _, []), x, L).
% the SHA algorithms
t(t33, L) :- r(write_hash(hello, [], H), H, L).
t(t34, L) :- r(write_hash(hello, [algorithm(sha1)], H), H, L).
t(t35, L) :- r(write_hash(hello, [algorithm(sha224)], H), H, L).
t(t36, L) :- r(write_hash(hello, [algorithm(sha256)], H), H, L).
t(t37, L) :- r(write_hash(hello, [algorithm(sha384)], H), H, L).
t(t38, L) :- r(write_hash(hello, [algorithm(sha512)], H), H, L).
t(t39, L) :- r(read_hash("hello", sha256, _, H), H, L).
