% S13GOOD2 rows 3: packages/ssl crypto.
:- s13g2_use(crypto).
:- discontiguous row/1, row/2.

row(crypto_is_prime(7, [])).
row(crypto_is_prime(8, [])).
row(crypto_is_prime(618970019642690137449562111, [iterations(20)])).
row((crypto_generate_prime(64, P, []), crypto_is_prime(P, []), P > 2 ** 62), yes).
row((crypto_generate_prime(32, P, [safe(true)]), crypto_is_prime(P, []), Q is (P - 1) // 2, crypto_is_prime(Q, [])), yes).
row(crypto_modular_inverse(3, 11, I), I).
row(crypto_modular_inverse(2, 4, I), I).
row(crypto_modular_inverse(123456789012345678901, 170141183460469231731687303715884105727, I), I).

row((crypto_context_new(C0, []), crypto_data_context(abc, C0, C), crypto_context_hash(C, H)), H).
row((crypto_context_new(C0, [algorithm(sha512)]), crypto_data_context("abc", C0, C), crypto_context_hash(C, H)), H).
row((crypto_context_new(C0, [algorithm(md5), encoding(octet)]), crypto_data_context([255, 0, 97], C0, C), crypto_context_hash(C, H)), H).
row((crypto_context_new(C0, [hmac([1, 2, 3])]), crypto_data_context(abc, C0, C1), crypto_data_context(def, C1, C), crypto_context_hash(C, H), crypto_context_hash(C0, H0)), H-H0).
row((crypto_context_new(C0, [algorithm(sha1), encoding(utf8)]), crypto_data_context('\u00e9', C0, C), crypto_context_hash(C, H)), H).

row((open(f, write, S), write(S, abc), close(S), crypto_file_hash(f, H, [])), H).
row((open(f, write, S), write(S, abc), close(S), crypto_file_hash(f, H, [algorithm(sha224)])), H).
row((open(f, write, S, [type(binary)]), put_byte(S, 200), close(S), crypto_file_hash(f, H, [encoding(octet), algorithm(md5)])), H).

row((open_string("hello", In), crypto_open_hash_stream(In, HS, []), read_string(HS, _, T), crypto_stream_hash(HS, H), close(HS)), T-H).
row((open_string("hello", In), crypto_open_hash_stream(In, HS, [algorithm(sha384)]), read_string(HS, _, _), crypto_stream_hash(HS, H), close(HS)), H).

row(crypto_data_hkdf("secret", 16, K, []), K).
row(crypto_data_hkdf("secret", 42, K, [algorithm(sha512), salt([1, 2, 3]), info("ctx")]), K).
row(crypto_data_hkdf([11, 11, 11], 8, K, [encoding(octet)]), K).

row((crypto_name_curve(prime256v1, C), crypto_curve_order(C, N)), N).
row((crypto_name_curve(secp256k1, C), crypto_curve_generator(C, P)), P).
row((crypto_name_curve(prime256v1, C), crypto_curve_generator(C, G), crypto_curve_scalar_mult(C, 2, G, R)), R).
row((crypto_name_curve(secp256k1, C), crypto_curve_generator(C, G), crypto_curve_order(C, N), K is N - 1, crypto_curve_scalar_mult(C, K, G, R)), R).

row(hex_bytes(H, [0, 255, 16]), H).
row(hex_bytes('0aFf', B), B).
row(crypto_n_random_bytes(0, B), B).
row((crypto_n_random_bytes(8, B), length(B, L)), L).
row(crypto_password_hash("pw", '$pbkdf2-sha512$t=131072$AAAAAAAAAAAAAAAAAAAAAA$g/9xeUMN4qmDCjqH9zaPxB7TvmAn3lEQmwxfEKfTmfvaO0vbeZEQfN4VmU2nB3LWz3NXpyT6vsgn7bGHIFqGwQ')).
row((crypto_password_hash("pw", H, [cost(4), salt([1,2,3,4,5,6,7,8])]), atom(H)), H).
row((crypto_password_hash("pw", H, [cost(4), algorithm(bcrypt), salt([1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16])]), crypto_password_hash("pw", H)), H).
row((crypto_password_hash("pw", H, [cost(4)]), crypto_password_hash("other", H))).
