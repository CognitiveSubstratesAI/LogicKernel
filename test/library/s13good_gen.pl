% The generator of the test_s13good_*_swipl data (ORIGINAL), run by swipl 11.1.0 from any scratch directory:
%   swipl -f none -F none -q s13good_gen.pl -- K      the lines of group K, to standard output
:- initialization(main, main).
main([KA]) :-
    atom_number(KA, K), source_file(main(_), File), !, file_directory_name(File, Dir),
    atom_concat(Dir, '/s13good_rows', Rows), user:consult(Rows), user:prepare(K, N),
    forall(between(1, N, No), ( user:row_line(No, Line), writeln(user_output, Line), flush_output(user_output) )).
