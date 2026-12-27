% The rows of test_s13swp5_l2h.jl: packages/ltx2htm/latex2html.pl itself, loaded by path, then a few of its
% translation predicates.
:- use_module('../../packages/ltx2htm/latex2html').

s13swp5_case(t01, X) :- tex:clean_tt('a  b``c\'\'d', X).
s13swp5_case(t02, X) :- tex:translate([' ', '~', '<'], math, X).
s13swp5_case(t03, X) :- tex:translate(['`', '`', x, '\'', '\''], text, X).
s13swp5_case(t04, X) :- tex:translate([\(textbf, [{([x])}])], text, X).
s13swp5_case(t05, X) :- tex:translate([\(emph, [{([x, ' ', y])}])], text, X).
s13swp5_case(t06, X) :- tex:step_counter(s13swp5, A), tex:step_counter(s13swp5, B), X = A-B.
s13swp5_case(t07, X) :- tex:macro_expand([a, b], X).
s13swp5_case(t08, X) :- tex:translate_reference(ref, sec, x, X).

t(Name, Line) :-
    (   catch(s13swp5_case(Name, X), E, X = ex(E))
    ->  format(atom(Line), "~q", [X])
    ;   Line = no
    ).
