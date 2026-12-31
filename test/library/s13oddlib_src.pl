% ORIGINAL: the second expected lines of test_s13oddlib_K_swipl: swipl 11.1.0's answers when its libraries are compiled from
% source, as the kernel compiles them in a home without .qlf files. The rows are loaded and run in the order of the kernel's
% test (consult, lprepare/2, lrow_line/2): the generator's `run K` loads library(main) first, and library loads then happen
% in another order. Written to standard output: the lines of the named modules that differ from test_s13oddlib_K_swipl.out.
%   TZ=UTC swipl -D source=true -f none -F none -q -g "srcrows(8, [prolog_debug])" -t halt s13oddlib_src.pl
% (from an empty scratch directory, the file by its path). A row whose answer follows the order of the streams differs from
% run to run (rdf_save/1,2 with an unbound file); the test accepts the first line as well.
:- multifile user:srcrows_left/1.

srcrows(K, Modules) :-
    source_file(srcrows(_, _), File), !,
    file_directory_name(File, Dir),
    atom_concat(Dir, '/s13oddlib_rows', Rows),
    user:consult(Rows),
    user:lprepare(K, N),
    findall(Line, ( between(1, N, I), user:lrow_line(I, Line) ), Lines),
    format(atom(Out), '~w/test_s13oddlib_~w_swipl.out', [Dir, K]),
    setup_call_cleanup(open(Out, read, S, [encoding(utf8)]), read_string(S, _, Text), close(S)),
    split_string(Text, "\n", "", Want),
    set_stream(user_output, encoding(utf8)),
    differing(Lines, Want, Modules).

differing([], _, _).
differing([Line|Lines], [W|Want], Modules) :-
    format(string(L), '~w', [Line]),
    (   L \== W,
        of_module(L, Modules)
    ->  writeln(L)
    ;   true
    ),
    differing(Lines, Want, Modules).

of_module(Line, Modules) :-
    split_string(Line, " ", "", [_, PI|_]),
    split_string(PI, ":", "", [M0|_]),
    atom_string(M, M0),
    memberchk(M, Modules).
