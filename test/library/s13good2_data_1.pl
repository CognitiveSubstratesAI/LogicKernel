% S13GOOD2 rows 1: packages/clib (filesex, memfile, sha, uri, process).
:- discontiguous row/1, row/2.
:- s13g2_use(filesex).
:- s13g2_use(memfile).
:- s13g2_use(sha).
:- s13g2_use(uri).
:- s13g2_use(process).
:- s13g2_use(readutil).


gfile(F) :- F = 'f.txt', setup_call_cleanup(open(F, write, S), format(S, "abc\ndef\n", []), close(S)).
gtree :- ( exists_directory('t') -> true ; make_directory_path('t/a/b'),
           forall(member(F, ['t/x.pl', 't/a/y.txt', 't/a/b/z.pl', 't/.h.pl']),
                  setup_call_cleanup(open(F, write, S), true, close(S))) ).

row((gtree, findall(M, directory_member(t, M, []), L0), msort(L0, L)), L).
row((gtree, findall(M, directory_member(t, M, [recursive(true)]), L0), msort(L0, L)), L).
row((gtree, findall(M, directory_member(t, M, [recursive(true), extensions([pl])]), L0), msort(L0, L)), L).
row((gtree, findall(M, directory_member(t, M, [recursive(true), file_type(directory)]), L0), msort(L0, L)), L).
row((gtree, findall(M, directory_member(t, M, [recursive(true), matches('z*')]), L0), msort(L0, L)), L).
row((gtree, findall(M, directory_member(t, M, [recursive(true), exclude_file('*.pl'), exclude_directory(b)]), L0), msort(L0, L)), L).
row((gtree, findall(M, directory_member(t, M, [hidden(true)]), L0), msort(L0, L)), L).
row((ensure_directory('n/m/k'), exists_directory('n/m/k')), yes).
row((ensure_directory('n/m/k'), ensure_directory('n/m')), yes).

row((new_memory_file(H), open_memory_file(H, write, S), format(S, "h~w~nw", [i]), close(S), memory_file_to_string(H, Str, utf8)), Str).
row((new_memory_file(H), open_memory_file(H, write, S, [encoding(utf8)]), put_char(S, '\u00e9'), close(S), memory_file_to_string(H, Str, octet), string_codes(Str, Cs)), Cs).
row((new_memory_file(H), memory_file_to_string(H, Str, utf8)), Str).

row((gfile(F), file_sha1(F, D)), D).
row((gfile(F), file_sha1(F, D), hex_bytes(D, Bs)), Bs).

row(uri_data(scheme, D, V), D-V).
row((uri_components('http://u@h.org:81/p/q?x=1#f', C), uri_data(scheme, C, V)), V).
row((uri_components('http://u@h.org:81/p/q?x=1#f', C), uri_data(authority, C, V)), V).
row((uri_components('http://u@h.org:81/p/q?x=1#f', C), uri_data(path, C, V)), V).
row((uri_components('http://u@h.org:81/p/q?x=1#f', C), uri_data(search, C, V)), V).
row((uri_components('http://u@h.org:81/p/q?x=1#f', C), uri_data(fragment, C, V)), V).
row((uri_data(path, D, '/a'), uri_data(scheme, D, https), uri_data(authority, D, 'h'), uri_components(U, D)), U).
row((uri_components('http://h/p', C), uri_data(path, C, '/n', C2), uri_components(U, C2)), U).
row((uri_components('http://h/p', C), uri_data(search, C, 'a=b', C2), uri_components(U, C2)), U).

row((process_create(path(true), [], [process(P)]), process_wait(P, St), integer(P)), St).
row((process_create(path(sleep), ['0'], [process(P)]), process_id(P, Id), process_wait(P, St), Id == P), St).
row((process_create(path(echo), [hi], [stdout(pipe(O)), process(P)]), read_string(O, _, Str), close(O), process_wait(P, St)), Str-St).
