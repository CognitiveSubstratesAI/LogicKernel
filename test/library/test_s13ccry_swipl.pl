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
% hash_stream.c and crypt.c of 10.1.21: a digest is taken again and in the middle; the output argument is bound; the
% whole hash is the setting of crypt(3); the salts
t(t40, L) :- r(write_hash(twice, [algorithm(md5)], H), H, L).
t(t41, L) :- r(write_hash(middle, [algorithm(sha1)], H), H, L).
t(t42, L) :- r(write_hash(middle, [algorithm(sha256)], H), H, L).
t(t43, L) :- r(write_hash(middle, [algorithm(sha512)], H), H, L).
t(t44, L) :- r(( open_null_stream(N), catch(open_hash_stream(N, x, []), error(E, _), true),
                 write(N, hello), is_stream(N), close(N) ), E, L).
t(t45, L) :- r(( open_null_stream(N), catch(open_hash_stream(N, N, []), error(E, _), true), E = uninstantiation_error(S),
                 S == N, close(N) ), ok, L).
t(t46, L) :- r(( open_string("hello", In), open_hash_stream(In, H, [algorithm(md5)]), get_char(H, _),
                 stream_hash(H, D1), rd(H, _), stream_hash(H, D2), D1 == D2, close(H) ), D1, L).
t(t47, L) :- r(( E = [a,b|_], crypt(secret, E), atom_chars(A, E), sub_atom(A, 0, 12, _, P), crypt(secret, P) ), x, L).
t(t48, L) :- r(crypt(secret, a), x, L).
t(t49, L) :- r(crypt(secret, ''), x, L).
t(t50, L) :- r(( atom_codes('$5$abcdefgh$', S), append(S, _, E), crypt(secret, E), atom_codes(A, E), crypt(secret, A),
                 \+ crypt(other, A) ), A, L).
t(t51, L) :- r(( E = ['$','6','$',a,b,c|_], crypt(secret, E), atom_chars(A, E), crypt(secret, A) ), A, L).
t(t52, L) :- r(( crypt(secret, E), E = [X,Y|_], salt(X), salt(Y) ), ok, L).
t(t53, L) :- r(( findall(S, ( between(1, 40, _), crypt(secret, E), E = [X,Y|_], S = X-Y ), Ss), sort(Ss, Us),
                 length(Us, N), N > 30 ), ok, L).
t(t54, L) :- r(( atom_codes('$1$', S), append(S, _, E), crypt(secret, E), length(E, N), atom_codes(A, E),
                 sub_atom(A, 11, 1, _, D) ), N-D, L).
t(t55, L) :- r(( open_null_stream(N), open_hash_stream(N, O, [algorithm(md5)]), write(O, a), flush_output(O),
                 write(O, b), stream_hash(O, H), close(O) ), H, L).
% a salt character is an atom whose second byte is NUL (crypt.c: t[1] == '\0')
t(t56, L) :- r(( atom_codes(Z, [0]), ( catch(crypt(secret, [Z]), F, true) -> X = F ; X = failed ) ), X, L).
t(t57, L) :- r(( atom_codes(Z, [0,0,121]), ( catch(crypt(secret, [Z]), F, true) -> X = F ; X = failed ) ), X, L).
t(t58, L) :- r(( atom_codes(Z, [0,121]), catch(crypt(secret, [Z]), error(type_error(T, C), _), true), atom_codes(C, Cs) ), T-Cs, L).
twice(S) :- write(S, hel), stream_hash(S, H1), stream_hash(S, H2), H1 == H2, write(S, lo).
middle(S) :- write(S, hel), stream_hash(S, _), write(S, lo).
salt(X) :- ( X == 0'. ; X == 0'/ ; code_type(X, alnum) ), !.
