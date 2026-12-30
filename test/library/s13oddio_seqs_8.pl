% The rows that pin the repairs the sequences found (written by hand; not by s13oddio_gen.py).
:- style_check(-singleton).
seq(9101, [new_memory_file(M), open_memory_file(M, write, W), stream_property(W, locale(L1)), close(W), open_memory_file(M, read, S), stream_property(S, locale(L2)), close(S), free_memory_file(M)]).
seq(9102, [open_string("abc", S), stream_property(S, locale(L)), close(S)]).
seq(9103, [pipe(In, Out), stream_property(In, locale(L1)), stream_property(Out, locale(L2)), close(Out), close(In)]).
seq(9104, [with_output_to(string(T), (current_output(S), stream_property(S, locale(L))))]).
seq(9105, [mk(f9105_1, [97,0,0,0,98,0,0,0]), open(f9105_1, read, S, [encoding(wchar_t)]), peek_string(S, 1, X), peek_string(S, 2, Y), read_string(S, N, Z), close(S)]).
seq(9106, [mk(f9106_1, [97,0,0,0,98,0,0,0,99]), open(f9106_1, read, S, [encoding(wchar_t)]), peek_string(S, 2, X), get_code(S, C), close(S)]).
seq(9107, [atom_to_memory_file('\xe9\\x4e2d\', M), open_memory_file(M, read, S, []), peek_string(S, 2, X), read_string(S, N, Y), close(S), free_memory_file(M)]).
