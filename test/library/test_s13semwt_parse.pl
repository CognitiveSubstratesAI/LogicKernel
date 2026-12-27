% ORIGINAL: no swipl-devel counterpart (S13SEMWT). Writes every term of a source file, one line each, canonically, so the
% kernel's read of an upstream file is compared with swipl's read of the same file. Operators that the file itself declares
% (op/3 directives and module export lists) are declared as they are read; `:->`, `:<-`, `@`, `?` and `::` are library(pce)'s, which
% packages/RDF/w3c_test.pl uses and which is not loaded here.

semwt_parse(File, Out) :-
    op(1200, xfx, user:(:->)),
    op(1200, xfx, user:(:<-)),
    op(100, fx, user:(@)),
    op(500, yfx, user:(?)),
    op(950, xfy, user:(::)),
    open(File, read, In),
    open(Out, write, S),
    semwt_terms(In, S),
    close(S),
    close(In).

semwt_terms(In, S) :-
    read_term(In, T, [module(user)]),
    (   T == end_of_file
    ->  true
    ;   semwt_declare(T),
        \+ \+ ( numbervars(T, 0, _),
                write_term(S, T, [quoted(true), ignore_ops(true), numbervars(true)]),
                nl(S)
              ),
        semwt_terms(In, S)
    ).

semwt_declare(T) :-
    nonvar(T),
    T = (:- D),
    nonvar(D),
    !,
    semwt_directive(D).
semwt_declare(_).

semwt_directive(op(P, Type, Name)) :-
    !,
    op(P, Type, user:Name).
semwt_directive(module(_, Exports)) :-
    !,
    forall(member(op(P, Type, Name), Exports), op(P, Type, user:Name)).
semwt_directive(_).
