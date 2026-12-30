% The writer of the test_s13oddio_*_swipl.out files (ORIGINAL), run by swipl 11.1.0 from any empty scratch directory:
%   swipl -f none -F none -q s13oddio_gen.pl -- K OUT </dev/null    writes the lines of chunk K to the file OUT
% in a module of its own: what it defines is not a predicate the sequences can list in `user`
% (a boot predicate it calls is qualified: a call from here would link it into `user` on the way, pl-proc.c autoImport)
:- module(s13oddio_gen, []).
:- initialization(main, main).

main([KA, Out]) :-
    source_file(main(_), File), file_directory_name(File, Dir),
    atom_concat(Dir, '/s13oddio_drive.pl', Drive), atomic_list_concat([Dir, '/s13oddio_seqs_', KA, '.pl'], Seqs),
    open(Out, write, E, [encoding(utf8)]), close(E),
    user:consult(Drive), user:consult(Seqs), user:prepare(N),
    forall(between(1, N, I), ( user:line(I, Line), append_line(Out, Line) )).
% the stream is opened for each line: a sequence may close or redirect what it did not open
append_line(Out, Line) :-
    system:setup_call_cleanup(open(Out, append, O, [encoding(utf8)]), ( write(O, Line), put_char(O, '\x1e\'), nl(O) ), close(O)).
