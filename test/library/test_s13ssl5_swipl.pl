% The rows of test_s13ssl5_swipl.jl: modular inverse, primes, elliptic curves, crypto_set_debug and ECDSA of
% crypto4pl.c. ONE program on both sides; only deterministic answers are written.
:- use_foreign_library(foreign(crypto4pl)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(E, _), R0 = ex(E)),
    copy_term(R0, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

hex(H, Bytes) :- atom_codes(H, Cs), hex_pairs(Cs, Bytes).
hex_pairs([], []).
hex_pairs([A,B|T], [N|Ns]) :- code_type(A, xdigit(X)), code_type(B, xdigit(Y)), N is X*16+Y, hex_pairs(T, Ns).

p256(C) :- crypto_name_curve(prime256v1, C).
gen(C, X, Y) :- '_crypto_curve_generator'(C, X, Y).
mult(C, S, X, Y, A, B) :-
    '_crypto_curve_scalar_mult'(C, serialized(S), serialized(X), serialized(Y), A, B).

% the key of the private number priv/1 on prime256v1
priv('C9AFA9D845BA75166B5C215767B1D6934E50C3DB36E89B127B8A622B120F6721').
key(ec(D, Public, prime256v1)) :-
    priv(D), p256(C), gen(C, GX, GY), mult(C, D, GX, GY, X, Y),
    string_concat("04", X, P0), string_concat(P0, Y, P1), atom_string(A, P1), hex(A, Public).

data('sample data').
sign(Sig) :- key(K), data(D), '_crypto_ecdsa_sign'(K, D, octet, Sig).
verify(Data, Sig) :- key(K), atom_string(A, Sig), hex(A, B), '_crypto_ecdsa_verify'(K, Data, octet, B).

t(t01, L) :- r('_crypto_modular_inverse'(serialized('3'), serialized('B'), H), H, L).
t(t02, L) :- r('_crypto_modular_inverse'(serialized('10001'), serialized('FFFFFFFFFFFFFFFFFFFFFFC5'), H), H, L).
t(t03, L) :- r('_crypto_modular_inverse'(serialized('2'), serialized('4'), H), H, L).
t(t04, L) :- r('_crypto_modular_inverse'(serialized(f(a)), serialized('4'), H), H, L).
t(t05, L) :- r('_crypto_is_prime'(serialized('7FFFFFFF'), -1), t, L).
t(t06, L) :- r('_crypto_is_prime'(serialized('7FFFFFFE'), 5), t, L).
t(t07, L) :- r('_crypto_is_prime'(serialized('1'), -1), t, L).
t(t08, L) :- r('_crypto_is_prime'(serialized('B'), x), t, L).
t(t09, L) :- r(('_crypto_generate_prime'(64, H, false, []), '_crypto_is_prime'(serialized(H), -1),
                string_length(H, N)), N, L).
t(t10, L) :- r('_crypto_generate_prime'(1, H, false, []), H, L).
t(t11, L) :- r('_crypto_generate_prime'(64, H, maybe, []), H, L).
t(t12, L) :- r('_crypto_generate_prime'(many, H, false, []), H, L).
t(t13, L) :- r((p256(C), '_crypto_curve_order'(C, H)), H, L).
t(t14, L) :- r((crypto_name_curve(secp256k1, C), '_crypto_curve_order'(C, H)), H, L).
t(t15, L) :- r((p256(C), gen(C, X, Y)), X-Y, L).
t(t16, L) :- r((p256(C), gen(C, X, Y), mult(C, '2', X, Y, A, B)), A-B, L).
t(t17, L) :- r((p256(C), gen(C, X, Y), mult(C, '1', X, Y, A, B)), A-B, L).
t(t18, L) :- r((p256(C), mult(C, '2', '1', '1', A, B)), A-B, L).
t(t19, L) :- r(crypto_name_curve(no_such_curve, C), C, L).
t(t20, L) :- r(crypto_name_curve(f(x), C), C, L).
t(t21, L) :- r('_crypto_curve_order'(foo, H), H, L).
t(t22, L) :- r('_crypto_curve_generator'(_, X, Y), X-Y, L).
t(t23, L) :- r((p256(C), format(atom(A), "~w", [C]), sub_atom(A, 0, 28, _, P)), P, L).
t(t24, L) :- r((p256(C1), p256(C2), compare(O, C1, C2), O \== (=)), t, L).
t(t25, L) :- r(crypto_set_debug(0), t, L).
t(t26, L) :- r(crypto_set_debug(high), t, L).
t(t27, L) :- r((sign(S), data(D), verify(D, S)), t, L).
t(t28, L) :- r((sign(S), verify('other data', S)), t, L).
t(t29, L) :- r((key(ec(_, P, _)), length(P, N)), N, L).

% NOT part of the program run by swipl: the kernel's own answers, pinned in test_s13ssl5_swipl.jl. A key and an IV
% shorter than the cipher's length, and a curve given to a bound argument.
u(u01, L) :- r(('_crypto_data_encrypt'("some secret text", 'aes-256-cbc', abc, x, -1, _, C, []), string_codes(C, Cs)), Cs, L).
u(u02, L) :- r(('_crypto_data_encrypt'("some secret text", 'aes-256-cbc', abc, x, -1, _, C, []),
                '_crypto_data_decrypt'(C, 'aes-256-cbc', abc, x, [], P, [])), P, L).
u(u03, L) :- r(crypto_name_curve(prime256v1, foo), t, L).
