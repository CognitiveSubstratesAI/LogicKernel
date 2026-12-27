% The rows of test_s13ex2_read.jl: every term of a file of upstream's examples, as read_term/3 reads it, printed
% without operators. ONE program on both sides.

% cql_demo.pl is written in the operators library(cql/cql) exports: they are taken from the export list of cql.pl.
declare_ops(File) :-
    (   atom_concat(Dir, 'cql_demo.pl', File)
    ->  atom_concat(Dir, 'cql.pl', Cql),
        setup_call_cleanup(
            open(Cql, read, S, [encoding(utf8)]),
            read_term(S, (:- module(_, Exports)), []),
            close(S)),
        forall(member(op(P, T, N), Exports), op(P, T, user:N))
    ;   true
    ).

parsed(File, Line) :-
    declare_ops(File),
    open(File, read, S, [encoding(utf8)]),
    (   peek_char(S, '#') -> skip(S, 0'\n) ; true ),      % a script's `#!` line, as consult skips it
    repeat,
      read_term(S, Term, [module(user)]),
      (   Term == end_of_file
      ->  !, close(S), fail
      ;   copy_term(Term, Copy),
          numbervars(Copy, 0, _),
          format(atom(Line), "~W",
                 [Copy, [quoted(true), ignore_ops(true), numbervars(true)]])
      ).
