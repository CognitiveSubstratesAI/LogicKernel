% The rows of test_s13ssl4_swipl.jl: bcrypt, keys, Ed25519, X25519, RSA and ciphers of crypto4pl.c. ONE program on
% both sides; only deterministic answers are written.
:- use_foreign_library(foreign(crypto4pl)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(E, _), R0 = ex(E)),
    copy_term(R0, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

seed([0x9d,0x61,0xb1,0x9d,0xef,0xfd,0x5a,0x60,0xba,0x84,0x4a,0xf4,0x92,0xec,0x2c,0xc4,
      0x44,0x49,0xc5,0x69,0x7b,0x32,0x69,0x19,0x70,0x3b,0xac,0x03,0x1c,0xae,0x7f,0x60]).
nine([9|Z]) :- length(Z, 31), maplist(=(0), Z).
zeros(Z) :- length(Z, 32), maplist(=(0), Z).
k16('0123456789abcdef').
k32('0123456789abcdef0123456789abcdef').
k12('0123456789ab').
priv(private_key(rsa('9C7660918F9A1B3468E61E505AC249869D323A7A635DE26F2A451A8953C28BB4AAFF1F3F7FF1556645993756933A6C33F43409B7DFF67ECCB141258033F499B37C7ED614188277F5ED64DE0A156FFEA85443F74A0CDE4A9B8F764ADCAE8C90EC18A49C0AA55762DD4B55B73208A21D62CDE38717E35EAEA29F3F71BB4448E011','010001','0526E8BB224D62C3F10852CB3691DB35F18B2BDDC7D3D996EB7F67064A99C75BE59D8CFBDC4CA8113C0D7583064A10320DC280E76B1A84C65CB7D6724843AFA3EA2FB1EC43EE33A0F63C06B360E95CE8B58769C171077C1D23F046C597E0F7FC406A45EEDA54297019B4E06ADDDB34D084CE3ECAF0875D8E1ED786ACC979B781','CE8E31748B692B27006352C2F2E58CE11B6C9472D567F50ECE0DD37FCC7363386D53A688DFB38FF2EE32083E582180D5001DF308BF098D7CD91B1E5D712F66A9','C1EA762029654643AC1E24244DDEEDDADCC570800CE2267FB33DE9BC6BA3FD64DA3B1710550F543074BFC89B29052891685F5E4C6F44FC6F0A0A0C27001E5729','31ACAEA61994EC44CFEA1310413C055A69AEFE3073B4319222E9DE5060C9EB35B9CD2142CF91AE6FBCEB19626CED79BF3FECF3F2C986B19931D93CBF3A262D29','38CAEC51BB0DF82835AE963333C348B242DA687A784B7BAF06D5E930CFEDB576E61B4C43F2458D08AC08C73DFA2392A0138B6AD8C3F5D660C6F5EE5D35C1AD11','A53447B33D7BCA3BD8B3CFCDAB7A4041001480C9B78767140E931FAD8548F8A387D52A8B630C39C2D873E59DE616B551CC5726CC4EF0B1B376FAE7672905FAD4'))).
pub(public_key(rsa('9C7660918F9A1B3468E61E505AC249869D323A7A635DE26F2A451A8953C28BB4AAFF1F3F7FF1556645993756933A6C33F43409B7DFF67ECCB141258033F499B37C7ED614188277F5ED64DE0A156FFEA85443F74A0CDE4A9B8F764ADCAE8C90EC18A49C0AA55762DD4B55B73208A21D62CDE38717E35EAEA29F3F71BB4448E011','010001','-','-','-','-','-','-'))).
hex(H, Bytes) :- atom_codes(H, Cs), hex_pairs(Cs, Bytes).
hex_pairs([], []).
hex_pairs([A,B|T], [N|Ns]) :- code_type(A, xdigit(X)), code_type(B, xdigit(Y)), N is X*16+Y, hex_pairs(T, Ns).

t(t01, L) :- r(('_crypto_password_hash_bcrypt'(secret, '$2a$04$abcdefghijklmnopqrstuu', H)), H, L).
t(t02, L) :- r(('_crypto_password_hash_bcrypt'("", '$2b$05$CCCCCCCCCCCCCCCCCCCCC.', H)), H, L).
t(t03, L) :- r(('_crypto_password_hash_bcrypt'([255,163,97], '$2x$04$abcdefghijklmnopqrstuu', H)), H, L).
t(t04, L) :- r(('_crypto_password_hash_bcrypt'('\xff\\xa3\34', '$2y$04$abcdefghijklmnopqrstuu', H)), H, L).
t(t05, L) :- r(('_crypto_password_hash_bcrypt'(secret, '$2a$03$abcdefghijklmnopqrstuu', H)), H, L).
t(t06, L) :- r(('_crypto_password_hash_bcrypt'(secret, bad, H)), H, L).
t(t07, L) :- r((seed(S), '_crypto_ed25519_seed_public_key'(S, P)), P, L).
t(t08, L) :- r((seed(S), '_crypto_ed25519_sign'(S, abc, utf8, G)), G, L).
t(t09, L) :- r((seed(S), '_crypto_ed25519_seed_public_key'(S, P), '_crypto_ed25519_sign'(S, abc, utf8, G), '_crypto_ed25519_verify'(P, abc, utf8, G)), ok, L).
t(t10, L) :- r((seed(S), '_crypto_ed25519_seed_public_key'(S, P), '_crypto_ed25519_sign'(S, abc, utf8, G), '_crypto_ed25519_verify'(P, abd, utf8, G)), ok, L).
t(t11, L) :- r(('_crypto_ed25519_seed_public_key'([1,2,3], P)), P, L).
t(t12, L) :- r((seed(S), nine(B), '_crypto_curve25519_scalar_mult'(S, B, R)), R, L).
t(t13, L) :- r((seed(S), zeros(B), '_crypto_curve25519_scalar_mult'(S, B, R)), R, L).
t(t14, L) :- r((k16(K), '_crypto_data_encrypt'(hello, 'aes-128-cbc', K, K, -1, T, C, []), string_codes(C, Cs)), T-Cs, L).
t(t15, L) :- r((k16(K), '_crypto_data_encrypt'(hello, 'aes-128-cbc', K, K, -1, _, C, []), '_crypto_data_decrypt'(C, 'aes-128-cbc', K, K, [], P, [])), P, L).
t(t16, L) :- r((k32(K), k12(I), '_crypto_data_encrypt'(hello, 'chacha20-poly1305', K, I, 16, T, C, []), string_codes(C, Cs)), T-Cs, L).
t(t17, L) :- r((k32(K), k12(I), '_crypto_data_encrypt'(hello, 'aes-256-gcm', K, I, 16, T, C, []), '_crypto_data_decrypt'(C, 'aes-256-gcm', K, I, T, P, [])), P, L).
t(t18, L) :- r((k32(K), k12(I), '_crypto_data_encrypt'(hello, 'aes-256-gcm', K, I, 16, _, C, []), zeros(Z), '_crypto_data_decrypt'(C, 'aes-256-gcm', K, I, Z, P, [])), P, L).
t(t19, L) :- r((k16(K), '_crypto_data_encrypt'(hello, nocipher, K, K, -1, T, C, [])), ok, L).
t(t20, L) :- r((k16(K), '_crypto_data_encrypt'(hello, 'aes-128-cbc', K, K, 257, T, C, [])), ok, L).
t(t21, L) :- r((priv(K), rsa_sign(K, sha256, utf8, '0123456789abcdef0123456789abcdef', G)), G, L).
t(t22, L) :- r((priv(K), pub(U), rsa_sign(K, sha1, utf8, '0123456789abcdefghij', G), hex(G, B), rsa_verify(U, sha1, utf8, '0123456789abcdefghij', B)), ok, L).
t(t23, L) :- r((priv(K), rsa_sign(K, md9, utf8, abc, G)), G, L).
t(t24, L) :- r((pub(U), rsa_sign(U, sha1, utf8, abc, G)), G, L).
t(t25, L) :- r((priv(K), pub(U), rsa_public_encrypt(U, hello, C, []), rsa_private_decrypt(K, C, P, [])), P, L).
t(t26, L) :- r((priv(K), pub(U), rsa_private_encrypt(K, hello, C, []), rsa_public_decrypt(U, C, P, [])), P, L).
t(t27, L) :- r((pub(U), rsa_public_encrypt(U, hello, C, [padding(sslv23)])), ok, L).
