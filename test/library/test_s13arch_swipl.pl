% The rows of test_s13arch_swipl.jl: library(archive) (packages/archive/archive.pl over archive4pl.c). One program on
% both sides; the files are written in the working directory and removed.
:- use_module(library(archive)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(F, _), R0 = ex(F)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% the archive culprit of a permission error prints its address: left out
norm(ex(permission_error(A, B, C)), ex(permission_error(A, B, culprit))) :- blob(C, archive), !.
norm(R, R).

% a file in the working directory, removed afterwards
with_file(File, Goal) :-
    setup_call_cleanup(true, Goal, (exists_file(File) -> delete_file(File) ; true)).

add(A, Name, Text) :-
    archive_next_header(A, Name),
    archive_set_header_property(A, mtime(1000.0)),
    setup_call_cleanup(archive_open_entry(A, S), format(S, "~w", [Text]), close(S)).

% write File holding the entries Name-Text
write_arch(File, Options, Entries) :-
    setup_call_cleanup(
        archive_open(File, write, A, Options),
        forall(member(N-T, Entries), add(A, N, T)),
        archive_close(A)).

reading(File, Options, A, Goal) :-
    setup_call_cleanup(archive_open(File, read, A, Options), Goal, archive_close(A)).

zip(File, Goal) :-
    with_file(File, ( write_arch(File, [format(zip)], ['a.txt'-hello, 'b/c.txt'-world]), Goal )).

names(A, L) :-
    ( archive_next_header(A, N) -> L = [N|T], names(A, T) ; L = [] ).

entry_text(A, Text) :-
    setup_call_cleanup(archive_open_entry(A, S), read_string(S, _, Text), close(S)).

t(t01, L) :- r(zip('t01.zip', reading('t01.zip', [], A, names(A, Ns))), Ns, L).
t(t02, L) :-
    r(zip('t02.zip', reading('t02.zip', [], A,
            ( archive_next_header(A, N),
              archive_header_property(A, filetype(F)),
              archive_header_property(A, size(Z)),
              archive_header_property(A, mtime(M)),
              archive_header_property(A, permissions(P))
            ))), N-F-Z-M-P, L).
t(t03, L) :-
    r(zip('t03.zip', reading('t03.zip', [], A,
            ( archive_next_header(A, 'b/c.txt'), entry_text(A, X) ))), X, L).
t(t04, L) :-
    r(with_file('t04.tgz',
        ( setup_call_cleanup(
              archive_open('t04.tgz', write, W, [format(gnutar), filter(gzip)]),
              ( archive_next_header(W, x),
                archive_set_header_property(W, size(4)),
                setup_call_cleanup(archive_open_entry(W, S), format(S, data, []), close(S)) ),
              archive_close(W)),
          reading('t04.tgz', [], A,
                  ( archive_next_header(A, N),
                    archive_header_property(A, format(Fm)),
                    findall(F, archive_property(A, filter(F)), Fs) )) )), N-Fm-Fs, L).
t(t05, L) :-
    r(with_file('t05.tar',
        ( setup_call_cleanup(
              archive_open('t05.tar', write, W, [format(gnutar)]),
              ( archive_next_header(W, ln),
                archive_set_header_property(W, link_target(target)),
                archive_set_header_property(W, size(0)),
                archive_open_entry(W, S), close(S) ),
              archive_close(W)),
          reading('t05.tar', [], A,
                  ( archive_next_header(A, N),
                    archive_header_property(A, filetype(F)),
                    archive_header_property(A, link_target(T)) )) )), N-F-T, L).
t(t06, L) :-
    r(with_file('t06.zip',
        setup_call_cleanup(archive_open('t06.zip', write, A, [format(zip)]),
            ( archive_next_header(A, x), archive_set_header_property(A, filetype(foo)) ),
            archive_close(A))), ok, L).
t(t07, L) :- r(zip('t07.zip', reading('t07.zip', [format(nosuch)], _, true)), ok, L).
t(t08, L) :- r(zip('t08.zip', reading('t08.zip', [filter(nosuch)], _, true)), ok, L).
t(t09, L) :- r(with_file('t09.x', archive_open('t09.x', write, _, [])), ok, L0), strip(L0, L).
t(t10, L) :- r(with_file('t10.x', archive_open('t10.x', write, _, [format(all)])), ok, L).
t(t11, L) :- r(with_file('t11.x', archive_open('t11.x', write, _, [formats([zip, xar])])), ok, L).
t(t12, L) :-
    r(with_file('t12.x',
        setup_call_cleanup(open('t12.x', write, S, [type(binary)]),
            archive_open(stream(S), append, _, []), close(S))), ok, L).
t(t13, L) :-
    r(with_file('t13.zip',
        setup_call_cleanup(archive_open('t13.zip', write, A, [format(zip)]),
            archive_open_entry(A, _), archive_close(A))), ok, L).
t(t14, L) :-
    r(zip('t14.zip', reading('t14.zip', [], A,
            ( archive_next_header(A, _), archive_open_entry(A, S),
              call_cleanup(archive_next_header(A, _), close(S)) ))), ok, L).
t(t15, L) :-
    r(zip('t15.zip', reading('t15.zip', [], A,
            ( archive_next_header(A, _), archive:archive_header_prop_(A, nosuch(_)) ))), ok, L).
t(t16, L) :-
    r(zip('t16.zip', reading('t16.zip', [], A,
            ( archive_next_header(A, _), archive_set_header_property(A, size(1)) ))), ok, L).
t(t17, L) :-
    r(zip('t17.zip', ( archive_open('t17.zip', read, A, []), archive_close(A), archive_next_header(A, _) )), ok, L).
t(t18, L) :-
    r(with_file('t18.x',
        ( setup_call_cleanup(open('t18.x', write, S), write(S, 'this is no archive at all'), close(S)),
          reading('t18.x', [format(zip)], A, archive_next_header(A, _)) )), ok, L0), strip(L0, L).
t(t19, L) :- r(archive_close(foo), ok, L).

t(t20, L) :- r(with_file('t20.x', archive_open('t20.x', write, _, [format(zip), filter(all)])), ok, L).
t(t21, L) :- r(with_file('t21.x', archive_open('t21.x', write, _, [format(gnutar), filters([gzip, bzip2])])), ok, L).
t(t22, L) :- r(zip('t22.zip', parent('t22.zip', true, St)), St, L).
t(t23, L) :- r(zip('t23.zip', parent('t23.zip', false, St)), St, L).
t(t24, L) :-
    r(zip('t24.zip',
        ( archive_open('t24.zip', read, A, []), archive_next_header(A, _), archive_open_entry(A, S),
          archive_close(A), read_string(S, _, X), close(S) )), X, L).
t(t25, L) :- r(kinds('t25.tar', gnutar, [directory, fifo, character_device, block_device, file], Ks), Ks, L).
t(t26, L) :- r(kinds('t26.cpio', cpio, [socket, directory], Ks), Ks, L).
t(t27, L) :-
    r(zip('t27.zip', reading('t27.zip', [], A, archive_header_property(A, size(_)))), ok, L).
t(t28, L) :-
    r(with_file('t28.x',
        ( setup_call_cleanup(open('t28.x', write, S), write(S, 'this is no archive at all'), close(S)),
          reading('t28.x', [], A, archive_next_header(A, N)) )), N, L0), strip(L0, L).
% a link target that is an atom without text: no target, the entry is a link
t(t29, L) :-
    r(with_file('t29.tar',
        ( stream_property(In, alias(user_input)),
          setup_call_cleanup(
              archive_open('t29.tar', write, W, [format(gnutar)]),
              ( archive_next_header(W, ln),
                archive_set_header_property(W, link_target(In)),
                archive_set_header_property(W, size(0)),
                setup_call_cleanup(archive_open_entry(W, S), true, close(S)) ),
              archive_close(W)),
          reading('t29.tar', [], A,
                  ( archive_next_header(A, N),
                    archive_header_property(A, filetype(F)),
                    ( archive_header_property(A, link_target(T)) -> true ; T = none ) )) )), N-F-T, L).
% an archive prints the same before and after archive_close/1
t(t30, L) :-
    r(zip('t30.zip',
        ( archive_open('t30.zip', read, A, []),
          format(atom(X0), "~w", [A]), archive_close(A), format(atom(X1), "~w", [A]),
          ( X0 == X1 -> Same = same ; Same = different ) )), Same, L).
% t31 to t34: 10.1.21 (packages-archive eb12b2e); the installed swipl is older and does not give these answers. The values
% are from archive4pl.c and upstream's test_archive.pl (open_entry_no_header).
t(t31, L) :-
    r(zip('t31.zip', reading('t31.zip', [], A, archive_open_entry(A, _))), ok, L).
t(t32, L) :-
    r(with_file('t32.tar',
        ( setup_call_cleanup(
              archive_open('t32.tar', write, W, [format(gnutar)]),
              ( archive_next_header(W, 'a\xE9\'),
                archive_set_header_property(W, size(0)),
                archive_open_entry(W, S), close(S) ),
              archive_close(W)),
          reading('t32.tar', [], A, ( archive_next_header(A, N), atom_codes(N, Cs) )) )), Cs, L).
t(t33, L) :- r(close_fails(gnutar, M), M, L).
t(t34, L) :- r(close_fails(zip, M), M, L).

% an archive on a full device: the message of archive_close/1's error. The error of the zip archive's few bytes comes when the stream is
% released, which archive_close/1 does not report (t34). Closed in both cases.
close_fails(Format, M) :-
    open('/dev/full', write, S, [type(binary), buffer(false)]),
    archive_open(stream(S), write, A, [format(Format)]),
    catch(add(A, x, hello), error(io_error(write, _), _), true),
    catch(( archive_close(A), M = none ), error(archive_error(Code, M), _), ( integer(Code), Code =\= 0 )),
    catch(( archive_next_header(A, _), fail ), error(permission_error(access, closed_archive, _), _), true),
    catch(close(S, [force(true)]), _, true).

% open the file's stream as an archive, close the archive: is the stream still there?
parent(File, Close, St) :-
    open(File, read, S, [type(binary)]),
    archive_open(stream(S), read, A, [close_parent(Close)]),
    archive_close(A),
    ( is_stream(S) -> St = open, close(S) ; St = closed ).

% write one entry of each file type, then read the types back
kinds(File, Format, Types, Got) :-
    with_file(File,
        ( setup_call_cleanup(
              archive_open(File, write, W, [format(Format)]),
              forall(member(Ty, Types), kind(W, Ty)),
              archive_close(W)),
          reading(File, [], A, read_kinds(A, Got)) )).

kind(W, Ty) :-
    archive_next_header(W, Ty),
    archive_set_header_property(W, filetype(Ty)),
    archive_set_header_property(W, size(0)),
    archive_open_entry(W, S), close(S).

read_kinds(A, L) :-
    ( archive_next_header(A, N)
    -> archive_header_property(A, filetype(F)), L = [N-F|T], read_kinds(A, T)
    ;  L = [] ).

% an entry much larger than the stream's buffer is skipped by libarchive_skip_cb, and the third header read behind it
big(Text) :- numlist(1, 20000, Ns), atomic_list_concat(Ns, ' ', Text).
t(t35, L) :-
    r(with_file('t35.zip',
        ( big(B),
          write_arch('t35.zip', [format(zip)], [a-hello, big-B, c-world, big2-B, e-end]),
          reading('t35.zip', [], A, names(A, Ns)),
          reading('t35.zip', [], A2, ( archive_next_header(A2, c), entry_text(A2, X) )),
          reading('t35.zip', [], A3, ( archive_next_header(A3, big2), entry_text(A3, Y) )),
          ( atom_string(B, Y) -> Same = same ; Same = other ) )), Ns-X-Same, L).

% the message of an archive error and the culprit of an existence error are left out
strip(L0, L) :-
    ( sub_atom(L0, 0, _, _, 'ex(archive_error') -> L = 'ex(archive_error)'
    ; sub_atom(L0, 0, _, _, 'ex(existence_error(option,format') -> L = 'ex(existence_error(option,format))'
    ; L = L0 ).

% libarchive skips from the byte position of the stream: an iso9660 file, and entries longer than its buffer
t(t36, L) :- r(with_file('s13ar.iso',
        ( setup_call_cleanup(archive_open('s13ar.iso', write, W, [format(iso9660)]), true, archive_close(W)),
          archive_entries('s13ar.iso', Es) )), Es, L).
t(t37, L) :- r(with_file('s13ar_long.tar',
        ( length(Cs, 100000), maplist(=(0'x), Cs), atom_codes(Long, Cs),
          setup_call_cleanup(archive_open('s13ar_long.tar', write, W, [format(gnutar)]),
              ( long(W, a, Long), long(W, b, Long), long(W, c, end) ), archive_close(W)),
          archive_entries('s13ar_long.tar', Es) )), Es, L).

long(A, Name, Text) :-
    atom_length(Text, Size),
    archive_next_header(A, Name),
    archive_set_header_property(A, size(Size)),
    setup_call_cleanup(archive_open_entry(A, S), format(S, "~w", [Text]), close(S)).
