% S13GOOD4 rows 19: archive (our C port of archive4pl.c): write, list, read, properties, extract.
:- s13g2_use(archive).
:- s13g2_use(lists).
:- s13g2_use(readutil).
:- discontiguous row/1, row/2.

mk :-
    wr('a.txt', "hello\n"), wr('b.bin', "0123456789"), (exists_directory(sub) -> true ; make_directory(sub)), wr('sub/c.txt', "see\n"), wr('empty', "").
wr(F, S) :- setup_call_cleanup(open(F, write, O), format(O, "~s", [S]), close(O)).

entries(Archive, Format, L) :-
    setup_call_cleanup(archive_open(Archive, A, [format(Format)]), walk(A, L), archive_close(A)).
walk(A, [N-T-S|T0]) :- archive_next_header(A, N), !, archive_header_property(A, filetype(T)),
    archive_header_property(A, size(S)), walk(A, T0).
walk(_, []).
data(Archive, L) :-
    setup_call_cleanup(archive_open(Archive, A, []), dwalk(A, L), archive_close(A)).
dwalk(A, [N-C|T]) :- archive_next_header(A, N), !,
    setup_call_cleanup(archive_open_entry(A, S), read_string(S, _, C), close(S)), dwalk(A, T).
dwalk(_, []).

mkA(Fmt, Filters, F) :-
    mk, atom_concat('o.', Fmt, F), archive_create(F, ['a.txt', 'b.bin', 'sub/c.txt', empty], [format(Fmt)|Filters]).

row((mkA(zip, [], F), entries(F, all, L)), L).
row((mkA(gnutar, [], F), entries(F, all, L)), L).
row((mkA('7zip', [], F), entries(F, all, L)), L).
row((mkA(cpio, [], F), entries(F, all, L)), L).
row((mkA(xar, [], F), entries(F, all, L)), L).
row((mkA(iso9660, [], F), entries(F, all, L)), L).
row((mkA(gnutar, [filter(gzip)], F), data(F, L)), L).
row((mkA(gnutar, [filter(bzip2)], F), data(F, L)), L).
row((mkA(gnutar, [filter(xz)], F), data(F, L)), L).
row((mkA(gnutar, [filter(compress)], F), data(F, L)), L).
row((mkA(gnutar, [filter(lzip)], F), data(F, L)), L).
row((mkA(zip, [], F), data(F, L)), L).
row((mkA(zip, [], F), archive_entries(F, L)), L).
row((mk, archive_create('d.tar', ['c.txt'], [format(gnutar), directory(sub)]), archive_entries('d.tar', L)), L).
row(archive_create('e.tar', ['nothere'], [format(gnutar)]), ok).
row((mkA(gnutar, [filter(gzip)], F), setup_call_cleanup(archive_open(F, A, []),
     (archive_next_header(A, _), findall(P, archive_property(A, P), L)), archive_close(A))), L).
row((mkA(zip, [], F), setup_call_cleanup(archive_open(F, A, [format(zip)]),
     (archive_next_header(A, 'b.bin'), findall(Fn, (archive_header_property(A, P), functor(P, Fn, _)), L)), archive_close(A))), L).
row((mkA(gnutar, [], F), make_directory(ex), archive_extract(F, ex, []), read_file_to_string('ex/sub/c.txt', S, [])), S).
row((mkA(gnutar, [], F), make_directory(ex2), archive_extract(F, ex2, [remove_prefix('sub/'), exclude(['a.txt'])]),
     directory_files(ex2, Fs0), msort(Fs0, Fs)), Fs).
row((open('s.zip', write, O, [type(binary)]), archive_open(stream(O), write, A, [format(zip)]),
     archive_next_header(A, 'x/y.txt'), archive_open_entry(A, E), write(E, abc), close(E),
     archive_close(A), close(O), data('s.zip', L)), L).
row((archive_open('w.tar', write, A, [format(gnutar)]), archive_next_header(A, lnk),
     archive_set_header_property(A, filetype(link)), archive_set_header_property(A, link_target('a.txt')),
     archive_open_entry(A, E), close(E), archive_close(A),
     setup_call_cleanup(archive_open('w.tar', B, []),
       (archive_next_header(B, N), findall(P, (archive_header_property(B, P), P \= mtime(_)), Ps)), archive_close(B))), N-Ps).
row((mkA(gnutar, [filter(gzip)], F), catch(setup_call_cleanup(archive_open(F, A, []),
     findall(N-D, (archive_data_stream(A, S, [meta_data(M)]), read_string(S, _, D), close(S), last(M, Md), N = Md.name), L),
     archive_close(A)), error(type_error(Ty, _), _), L = type_error(Ty))), L).
row((mkA(zip, [], F), archive_foldl([P, _, S0, S1]>>(S1 = [P|S0]), F, [], L)), L).
row((mk, setup_call_cleanup(archive_open('a.txt', A, [formats([raw])]),
     (archive_next_header(A, N), archive_open_entry(A, E), read_string(E, _, S), close(E)), archive_close(A))), N-S).
row((mk, archive_open('a.txt', _, [])), ok).
row(archive_open('missing.zip', _, []), ok).
row((mk, archive_open('b.bin', _, [format(zip)])), ok).
