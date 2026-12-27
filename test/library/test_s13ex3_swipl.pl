% The reader of test_s13ex3_swipl.jl: t(File, Line) gives, per term of File in order, one line. The same program runs
% on both sides. A syntax error gives a line `syntax_error(...)` and ends the file. Operators declared by an `:- op/3`
% directive are applied in module s13ex3 before the next term is read; no library is loaded: for
% `:- use_module(library(chr))` the operators that packages/chr/chr_swi.pl:38-52 exports are applied the same way.

t(File, Line) :-
    setup_call_cleanup(
        open(File, read, S, [encoding(utf8)]),
        ( shebang(S), terms(S, Lines) ),
        close(S)),
    member(Line, Lines).

shebang(S) :-
    (   peek_string(S, 2, "#!")
    ->  skip(S, 0'\n)
    ;   true
    ).

terms(S, [Line|Lines]) :-
    catch(read_term(S, T, [module(s13ex3), variable_names(Vs), quasi_quotations(Q)]),
          error(E, _), true),
    (   nonvar(E)
    ->  line(E, [], Line), Lines = []
    ;   T == end_of_file
    ->  line(T, [], Line), Lines = []
    ;   quoted(T, Q, Read),
        line(Read, Vs, Line),
        operators(T),
        terms(S, Lines)
    ).

% the quasi quotations of a term are not expanded (no library is loaded): they are written after it
quoted(T, Q, Read) :-
    (   Q == []
    ->  Read = T
    ;   Read = quoted(T, Q)
    ).

operators(T) :-
    (   nonvar(T), T = (:- D), nonvar(D)
    ->  directive(D)
    ;   true
    ).

directive(op(P, Type, Name)) :- !,
    op(P, Type, s13ex3:Name).
directive(use_module(library(chr))) :- !,
    forall(chr_op(P, Type, Name), op(P, Type, s13ex3:Name)).
directive(_).

chr_op(1180, xfx, ==>).
chr_op(1180, xfx, <=>).
chr_op(1150, fx, constraints).
chr_op(1150, fx, chr_constraint).
chr_op(1150, fx, chr_preprocessor).
chr_op(1150, fx, handler).
chr_op(1150, fx, rules).
chr_op(1100, xfx, \).
chr_op(1200, xfx, @).
chr_op(1190, xfx, pragma).
chr_op(500, yfx, #).
chr_op(1150, fx, chr_type).
chr_op(1150, fx, chr_declaration).
chr_op(1130, xfx, --->).
chr_op(1150, fx, (?)).

% the written form ignores the operators, so it shows the structure that was read
line(T0, Vs0, Line) :-
    copy_term(T0-Vs0, T-Vs),
    names(Vs),
    numbervars(T, 0, _),
    format(atom(Line), "~W", [T, [quoted(true), ignore_ops(true), numbervars(true)]]).

names([]).
names([Name = '$VAR'(Name)|Vs]) :- names(Vs).
