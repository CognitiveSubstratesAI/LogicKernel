% The rows of test_s13zlib_swipl.jl: library(zlib) end to end through use_foreign_library(foreign(zlib4pl))
% (packages/zlib/zlib4pl.c), over the package's own tests/*.gz. ONE program on both sides; t(Name, Dir, Line)
% takes the directory of the .gz files.
% a foreign library is installed once, in the module that loads it first (library(shlib)): the library loads it alone
:- use_module(library(zlib)).
:- discontiguous t/3.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    format(atom(Line), "~q", [R]).

gz(Dir, Name, Options, N-Codes) :-
    atomic_list_concat([Dir, '/', Name], Path),
    setup_call_cleanup(
        gzopen(Path, read, In, Options),
        read_string(In, N, S),
        close(In)),
    string_codes(S, All),
    head20(All, Codes).
head20(L, H) :- length(P, 20), append(P, _, L), !, atom_codes(H, P).
head20(L, H) :- atom_codes(H, L).

t(t01, _, L) :- r(use_foreign_library(foreign(zlib4pl)), loaded, L).
t(t02, D, L) :- r(gz(D, 'ascii-file.gz', [type(text), encoding(ascii)], X), X, L).
t(t03, D, L) :- r(gz(D, 'utf8-file.gz', [type(text), encoding(utf8)], X), X, L).
t(t04, D, L) :- r(gz(D, 'binary-file.gz', [type(binary)], X), X, L).
t(t05, D, L) :- r(gz(D, 'empty-file.gz', [], X), X, L).
t(t06, D, L) :- r(gz(D, 'multipart-file.gz', [], X), X, L).
t(t07, D, L) :- r(gz(D, 'high-compression.gz', [], X), X, L).
t(t08, D, L) :-
    catch(gz(D, 'no-such-file.gz', [], _), error(existence_error(K, _), _), true),
    format(atom(L), "~q", [K]).
% S13CLIBC3: the input pointer of zread is zlib's own: reading a byte of the parent in between changes neither the data nor, after the
% next read, the parent's position (sync_stream); truncated input; the parent's position after a complete read
raw(Dir, Name, Options, G, In, Z) :-
    atomic_list_concat([Dir, '/', Name], Path),
    open(Path, read, In, [type(binary)]),
    zopen(In, Z, [close_parent(false)|Options]),
    set_stream(Z, buffer_size(8)),
    set_stream(Z, encoding(octet)),
    call_cleanup(G, ( close(Z, [force(true)]), close(In) )).
bytes(0, _, []) :- !.
bytes(N, Z, [B|T]) :- get_byte(Z, B), N1 is N-1, bytes(N1, Z, T).
between_reads(In, Z, B0-B-C0-C1-N-Tail-C2) :-
    bytes(9, Z, B0), byte_count(In, C0), get_byte(In, B), byte_count(In, C1),
    read_string(Z, N, S), string_codes(S, All), head20(All, Tail), byte_count(In, C2).
truncated(D, Keep, X) :-
    atomic_list_concat([D, '/ascii-file.gz'], Path),
    setup_call_cleanup(open(Path, read, R, [type(binary)]), read_string(R, _, S), close(R)),
    sub_string(S, 0, Keep, _, Cut),
    tmp_file(zt, F),
    setup_call_cleanup(open(F, write, W, [type(binary)]), write(W, Cut), close(W)),
    open(F, read, In, [type(binary)]),
    zopen(In, Z, [close_parent(false)]),
    catch(( read_string(Z, _, T), A = read(T) ), error(E, _), A = E),
    ( A = io_error(Op, _) -> A1 = io_error(Op) ; A1 = A ),
    byte_count(In, C), catch(close(Z), error(_, _), true),
    close(In), delete_file(F), X = A1-C.

t(t09, D, L) :- r(raw(D, 'high-compression.gz', [], between_reads(In, Z, X), In, Z), X, L).
t(t10, D, L) :- r(raw(D, 'multipart-file.gz', [], between_reads(In, Z, X), In, Z), X, L).
t(t11, D, L) :- r(truncated(D, 12, X), X, L).
t(t12, D, L) :- r(truncated(D, 40, X), X, L).
t(t13, D, L) :- r(raw(D, 'ascii-file.gz', [multi_part(false)], ( read_string(Z, N, _), byte_count(In, C) ), In, Z), N-C, L).
