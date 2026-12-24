% Tries: insert, look up and delete 1000 atom keys.
key(I, K) :- number_codes(I, Cs), atom_codes(K, [0't|Cs]).
keys(Ks) :- findall(K, (between(1, 1000, I), key(I, K)), Ks).
ins([], _).
ins([K|Ks], T) :- trie_insert(T, k(K), K), ins(Ks, T).
del([], _, N, N).
del([K|Ks], T, N0, N) :- trie_lookup(T, k(K), K), trie_delete(T, k(K), K), N1 is N0 + 1, del(Ks, T, N1, N).
bench(N) :- keys(Ks), trie_new(T), ins(Ks, T), del(Ks, T, 0, N), trie_destroy(T).
