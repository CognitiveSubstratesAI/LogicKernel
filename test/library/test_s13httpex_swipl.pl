% The reader of test_s13httpex_swipl.jl: t(File, Line) gives, per term of File in order, one line. The same program runs
% on both sides. A syntax error gives a line `syntax_error(...)` and ends the file. Operators declared by an `:- op/3`
% directive are applied in module s13httpex before the next term is read; no library is loaded.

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
    catch(read_term(S, T, [module(s13httpex), variable_names(Vs), quasi_quotations(Q)]),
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
    (   nonvar(T), T = (:- D), nonvar(D), D = op(P, Type, Name)
    ->  op(P, Type, s13httpex:Name)
    ;   true
    ).

% the written form ignores the operators, so it shows the structure that was read
line(T0, Vs0, Line) :-
    copy_term(T0-Vs0, T-Vs),
    names(Vs),
    numbervars(T, 0, _),
    format(atom(Line), "~W", [T, [quoted(true), ignore_ops(true), numbervars(true)]]).

names([]).
names([Name = '$VAR'(Name)|Vs]) :- names(Vs).
