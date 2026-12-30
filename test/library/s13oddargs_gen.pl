% The generator of the test_s13oddargs_*_swipl data (ORIGINAL), run by swipl 11.1.0 from any scratch directory, in the
% environment `env -i HOME=<empty directory> LANG=C.UTF-8 TZ=UTC` (some rows follow the locale):
%   swipl -f none -F none -q s13oddargs_gen.pl -- preds [LEFT_OUT_FILE]   writes s13oddargs_preds.pl beside itself
%   swipl -f none -F none -q s13oddargs_gen.pl -- run K                   the lines of chunk K, to standard output
% The predicates: what module system defines itself and swipl shows (the $-named ones only where C registers them).
:- initialization(main, main).

main([preds|Files]) :- !, here(Dir), atom_concat(Dir, '/s13oddargs_preds.pl', Out), list(Preds),
    ( Files = [File] -> read_file_to_terms(File, LeftOut, []) ; LeftOut = [] ),
    setup_call_cleanup(open(Out, write, S, [encoding(utf8)]), write_preds(S, Preds, LeftOut), close(S)).
main([run, KA]) :- !, atom_number(KA, K), here(Dir), atom_concat(Dir, '/s13oddargs_rows', Rows),
    user:consult(Rows), user:prepare(K, N),
    forall(between(1, N, No), ( user:row_line(No, Line), writeln(user_output, Line), flush_output(user_output) )).
% `resume K F`: the chunk from row F on (only to find the rows that end swipl; never for an .out).
main([resume, KA, FA]) :- !, atom_number(KA, K), atom_number(FA, F), here(Dir), atom_concat(Dir, '/s13oddargs_rows', Rows),
    user:consult(Rows), user:prepare(K, N),
    forall(between(F, N, No), ( user:row_line(No, Line), writeln(user_output, Line), flush_output(user_output) )).
main([rows, KA]) :- !, atom_number(KA, K), here(Dir), atom_concat(Dir, '/s13oddargs_rows', Rows), user:consult(Rows),
    forall(user:chunk_row(K, No, Name, Arity, Keys), format("~w ~q~n", [No, left_out(Name, Arity, Keys)])).
here(Dir) :- source_file(here(_), File), !, file_directory_name(File, Dir).

list(Preds) :-
    findall(N/A, ( predicate_property(system:H, defined), \+ predicate_property(system:H, imported_from(_)),
                   functor(H, N, A),
                   ( sub_atom(N, 0, _, _, '$') -> predicate_property(system:H, foreign) ; true ) ), L0),
    sort(L0, Preds).

% chunks: 24 of them, whole predicates, about the same number of rows each (GitHub ends a test file after 600 s).
write_preds(S, Preds, LeftOut) :-
    format(S, "% Written by s13oddargs_gen.pl under swipl 11.1.0; not edited by hand.~n", []),
    format(S, "left_out(_, _, _) :- fail.~n", []),
    forall(member(left_out(N, A, K), LeftOut), format(S, "~q.~n", [left_out(N, A, K)])),
    forall(nth1(I, Preds, N/A), format(S, "~q.~n", [pred(I, N, A)])),
    here(Dir), atom_concat(Dir, '/s13oddargs_rows.pl', Rows),
    sizes(Rows, Preds, Sizes),
    % two segments: '$snapshot'/1 ends swipl 11.1.0 when the rows of many predicates ran before it in one process.
    nth1(Cut, Preds, '$snapshot'/1), !,
    split(Sizes, Cut, Before, After),
    total(Before, TB), total(After, TA), NB is round(24 * TB / (TB + TA)), NA is 24 - NB,
    segment(Before, NB, 1, S), K is NB + 1, segment(After, NA, K, S).
split([I-C|T], Cut, [I-C|B], A) :- I < Cut, !, split(T, Cut, B, A).
split(A, _, [], A).
total(Sizes, T) :- findall(C, member(_-C, Sizes), Cs), sum_list(Cs, T).
sizes(RowsFile, Preds, Sizes) :-
    helpers(RowsFile),
    findall(I-C, ( nth1(I, Preds, N/A),
                   ( user:skip(N, _) -> C = 0 ; user:offset(N, A, O), user:keys(A, O, Rows), length(Rows, C) ) ), Sizes).
% the clauses of the row program, without its directive (the file of predicates is being written)
helpers(File) :- setup_call_cleanup(open(File, read, S, [encoding(utf8)]), load_terms(S), close(S)).
load_terms(S) :- read_term(S, T, []), ( T == end_of_file -> true ; ( T = (:- _) -> true ; user:assertz(T) ), load_terms(S) ).
% N chunks numbered from K0; chunk J of them ends before the predicate whose middle lies past J/N of the segment's rows.
segment(Sizes, N, K0, S) :- Sizes = [I-_|_], total(Sizes, Total), chunks(Sizes, 1, N, K0, I, 0, Total, S).
chunks([Last-C], J, _, K0, From, _, _, S) :- !, _ = C, K is K0 + J - 1, format(S, "~q.~n", [chunk(K, From, Last)]).
chunks([I-C|T], J, N, K0, From, Sum, Total, S) :-
    Sum1 is Sum + C,
    ( J < N, I > From, Sum + C / 2 > J * Total / N
    -> K is K0 + J - 1, To is I - 1, format(S, "~q.~n", [chunk(K, From, To)]), J1 is J + 1,
       chunks([I-C|T], J1, N, K0, I, Sum, Total, S)
    ;  chunks(T, J, N, K0, From, Sum1, Total, S) ).
