% The generator of the test_s13oddargs_*_swipl data (ORIGINAL), run by swipl 11.1.0 from any scratch directory:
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

% chunks: whole predicates, at most 3000 rows each
write_preds(S, Preds, LeftOut) :-
    format(S, "% Written by s13oddargs_gen.pl under swipl 11.1.0; not edited by hand.~n", []),
    format(S, "left_out(_, _, _) :- fail.~n", []),
    forall(member(left_out(N, A, K), LeftOut), format(S, "~q.~n", [left_out(N, A, K)])),
    forall(nth1(I, Preds, N/A), format(S, "~q.~n", [pred(I, N, A)])),
    here(Dir), atom_concat(Dir, '/s13oddargs_rows.pl', Rows),
    sizes(Rows, Preds, Sizes),
    chunks(Sizes, 1, 1, 0, S).
sizes(RowsFile, Preds, Sizes) :-
    helpers(RowsFile),
    findall(I-C, ( nth1(I, Preds, N/A),
                   ( user:skip(N, _) -> C = 0 ; user:offset(N, A, O), user:keys(A, O, Rows), length(Rows, C) ) ), Sizes).
% the clauses of the row program, without its directive (the file of predicates is being written)
helpers(File) :- setup_call_cleanup(open(File, read, S, [encoding(utf8)]), load_terms(S), close(S)).
load_terms(S) :- read_term(S, T, []), ( T == end_of_file -> true ; ( T = (:- _) -> true ; user:assertz(T) ), load_terms(S) ).
chunks([], K, From, _, S) :- !, last_index(Last), format(S, "~q.~n", [chunk(K, From, Last)]).
chunks([I-C|T], K, From, Sum, S) :-
    ( Sum + C > 3000, Sum > 0
    -> To is I - 1, format(S, "~q.~n", [chunk(K, From, To)]), K1 is K + 1, chunks(T, K1, I, C, S)
    ;  Sum1 is Sum + C, nb_setval(s13oddargs_last, I), chunks(T, K, From, Sum1, S) ).
last_index(I) :- nb_getval(s13oddargs_last, I).
