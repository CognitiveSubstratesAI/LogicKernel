% S13GOOD5 rows 22: crypto (symmetric ciphers, ed25519, curve25519, RSA and ECDSA with keys the rows make in their folder) and
% ssl over a loopback socket with a certificate that the rows make there too.
:- s13g2_use(crypto).
:- s13g2_use(process).
:- s13g2_use(readutil).
:- s13g2_use(lists).
:- s13g2_use(socket).
:- s13g2_use(ssl).
:- discontiguous row/1, row/2.

openssl(Args) :- process_create(path(openssl), Args, [stdout(null), stderr(null)]).
mk :- openssl([req, '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', 'k.pem', '-out', 'c.pem', '-days', '2', '-subj', '/CN=localhost']),
      openssl([ecparam, '-name', prime256v1, '-genkey', '-noout', '-out', 'ec.pem']),
      openssl([ec, '-in', 'ec.pem', '-pubout', '-out', 'ecpub.pem']).

key(F, K) :- setup_call_cleanup(open(F, read, S, [type(binary)]), load_private_key(S, '', K), close(S)).
pub(F, K) :- setup_call_cleanup(open(F, read, S, [type(binary)]), load_public_key(S, K), close(S)).
cert(F, C) :- setup_call_cleanup(open(F, read, S, [type(binary)]), load_certificate(S, C), close(S)).

zeros(N, L) :- length(L, N), maplist(=(7), L).

enc(Alg, KeyLen, IVLen, Plain, Hex, Back) :-
    zeros(KeyLen, K), zeros(IVLen, IV),
    crypto_data_encrypt(Plain, Alg, K, IV, C, []), string_codes(C, Cs), hex_bytes(Hex, Cs),
    crypto_data_decrypt(C, Alg, K, IV, Back, []).

row(enc('aes-128-cbc', 16, 16, "the quick brown fox", H, B), H-B).
row(enc('aes-256-ctr', 32, 16, "abc", H, B), H-B).
row(enc('chacha20', 32, 16, "", H, B), H-B).
row((zeros(32, K), zeros(12, IV), crypto_data_encrypt("hello world", 'chacha20-poly1305', K, IV, C, [tag(T)]), length(T, N),
     crypto_data_decrypt(C, 'chacha20-poly1305', K, IV, P, [tag(T)])), N-P).
row((zeros(32, K), zeros(12, IV), crypto_data_encrypt("hello world", 'aes-256-gcm', K, IV, C, [tag(T)]),
     crypto_data_decrypt(C, 'aes-256-gcm', K, IV, P, [tag(T)]), string_length(C, N)), N-P).
row((zeros(32, K), zeros(12, IV), crypto_data_encrypt("secret", 'aes-256-gcm', K, IV, C, [tag([H|T])]), H2 is H xor 1,
     crypto_data_decrypt(C, 'aes-256-gcm', K, IV, P, [tag([H2|T])])), P).
row((zeros(16, K), crypto_data_encrypt("x", 'no-such-cipher', K, K, C, [])), C).

row((zeros(32, S), ed25519_seed_keypair(S, P), ed25519_keypair_public_key(P, Pub), string_length(Pub, N)), N-Pub).
row((zeros(32, S), ed25519_seed_keypair(S, P), ed25519_sign(P, "msg", Sig, [])), Sig).
row((zeros(32, S), ed25519_seed_keypair(S, P), ed25519_keypair_public_key(P, Pub), ed25519_sign(P, "msg", Sig, []),
     ed25519_verify(Pub, "msg", Sig, [])), v).
row((zeros(32, S), ed25519_seed_keypair(S, P), ed25519_keypair_public_key(P, Pub), ed25519_sign(P, "msg", Sig, []),
     ed25519_verify(Pub, "msh", Sig, [])), v).
row((ed25519_new_keypair(P), ed25519_keypair_public_key(P, Pub), ed25519_sign(P, "m", Sig, []), ed25519_verify(Pub, "m", Sig, []),
     string_length(Sig, N)), N).

row((curve25519_generator(G), string_codes(G, Cs), hex_bytes(H, Cs)), H).
row((curve25519_generator(G), curve25519_scalar_mult(5, G, R), string_codes(R, Cs), hex_bytes(H, Cs)), H).
row((curve25519_generator(G), curve25519_scalar_mult(3, G, A), curve25519_scalar_mult(5, A, X),
     curve25519_scalar_mult(5, G, B), curve25519_scalar_mult(3, B, Y), (X == Y -> R = same ; R = differ)), R).

row((mk, key('k.pem', K), crypto_data_hash("m", H, []), rsa_sign(K, H, Sig, [type(sha256)]), cert('c.pem', C), certificate_field(C, public_key(Pub)),
     rsa_verify(Pub, H, Sig, [type(sha256)]), string_length(Sig, N)), N).
row((mk, key('k.pem', K), crypto_data_hash("m", H, []), rsa_sign(K, H, Sig, [type(sha256)]), cert('c.pem', C), certificate_field(C, public_key(Pub)),
     crypto_data_hash("n", H2, []), rsa_verify(Pub, H2, Sig, [type(sha256)])), v).
row((mk, key('ec.pem', K), ecdsa_sign(K, "abcdef01", Sig, []), pub('ecpub.pem', Pub), ecdsa_verify(Pub, "abcdef01", Sig, [])), v).
row((mk, cert('c.pem', C), certificate_field(C, subject(S)), certificate_field(C, version(I))), S-I).
row((mk, tls(Got)), Got).

% A server thread and a client over a loopback socket, the client checking the certificate against itself.
tls(Got) :-
    ssl_context(server, SC, [certificate_file('c.pem'), key_file('k.pem')]),
    tcp_socket(Sock), tcp_setopt(Sock, reuseaddr), tcp_bind(Sock, localhost:P), tcp_listen(Sock, 2),
    thread_create(serve(SC, Sock), T, []),
    ssl_context(client, CC, [host(localhost), cacerts([file('c.pem')])]),
    tcp_connect(localhost:P, Pair, []),
    stream_pair(Pair, R, W),
    ssl_negotiate(CC, R, W, SR, SW),
    format(SW, "hello~n", []), flush_output(SW),
    read_line_to_string(SR, Got),
    close(SW), close(SR), thread_join(T, _), tcp_close_socket(Sock).
serve(SC, Sock) :-
    tcp_accept(Sock, C, _), tcp_open_socket(C, Pair), stream_pair(Pair, R, W),
    ssl_negotiate(SC, R, W, SR, SW),
    read_line_to_string(SR, L), string_upper(L, U), format(SW, "~s~n", [U]), flush_output(SW),
    close(SW), close(SR).
