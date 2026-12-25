% The rows of test_s13tex4_swipl.jl: the foreign library tex (packages/ltx2htm/tex.c) loaded through the static extension,
% then the parser through tex_tokens/2 and tex_atom_to_tokens/2, the declarations and the \prolog commands.
:- use_foreign_library(foreign(tex)).

s13tex4_declare([]).
s13tex4_declare([S|Ss]) :- tex_declare(S), s13tex4_declare(Ss).

:- s13tex4_declare([
       '\\plain', '\\none', '\\two[-]{+}', '\\txt{+}', '\\opt[+]{-}', '{box}[-]{+}', '{itemize}=list',
       '\\item[+]=item', '\\verb=verb', '\\begin=begin 2 1', '\\end{-}=end', '{verbatim}=verbatim',
       '\\pz=prolog', '\\pp{+}=prolog', '\\pm*[-]{+}=prolog', '\\lines{-} 2 1'
   ]).

:- dynamic s13tex4_called/1.

tex:prolog_function(C) :- user:assertz(s13tex4_called(C)).

s13tex4_tok(Text, L) :- tex_atom_to_tokens(Text, L).

s13tex4_file(Text, File) :-
    File = 's13tex4.tex',
    open(File, write, S), format(S, '~w', [Text]), close(S).

s13tex4_case(t01, X) :- s13tex4_tok('a b\nc\n\nd', X).
s13tex4_case(t02, X) :- s13tex4_tok('{x} [y] a&b~c', X).
s13tex4_case(t03, X) :- s13tex4_tok('\\plain x \\none', X).
s13tex4_case(t04, X) :- s13tex4_tok('\\two{a  b} c', X).
s13tex4_case(t05, X) :- s13tex4_tok('\\two[o]{a \\plain {b}} c', X).
s13tex4_case(t06, X) :- s13tex4_tok('\\txt{x \\txt{y z} w}', X).
s13tex4_case(t07, X) :- s13tex4_tok('\\txt{$a+1$ $$b$$}', X).
s13tex4_case(t08, X) :- s13tex4_tok('\\opt[p q]{r s}', X).
s13tex4_case(t09, X) :- s13tex4_tok('\\begin{box}[h]{T \\plain}in\\end{box}', X).
s13tex4_case(t10, X) :- s13tex4_tok('\\begin{itemize}\\item[z w] q\\end{itemize}', X).
s13tex4_case(t11, X) :- s13tex4_tok('\\verb|a {b|c', X).
s13tex4_case(t12, X) :- s13tex4_tok('\\begin{verbatim}a\\end{x}\n\\end{verbatim}b', X).
s13tex4_case(t13, X) :- s13tex4_tok('\\txt{a\n\nb}', X).
s13tex4_case(t14, X) :- s13tex4_tok("a b", X).
s13tex4_case(t15, X) :- s13tex4_tok('', X).
s13tex4_case(t16, X) :-
    ( s13tex4_tok('a b', [word(A)|_]) -> ( var(A) -> X = unbound ; X = A ) ; X = failed ).
s13tex4_case(t17, X) :- ( s13tex4_tok('a b', [zz|_]) -> X = yes ; X = no ).
s13tex4_case(t18, X) :-
    catch(( tex_atom_to_tokens(f(x), _) -> X = yes ; X = no ), error(E, _), X = E).
s13tex4_case(t19, X-C) :-
    retractall(s13tex4_called(_)),
    s13tex4_tok('\\pz x', X), findall(G, s13tex4_called(G), C).
s13tex4_case(t20, X-C) :-
    retractall(s13tex4_called(_)),
    s13tex4_tok('\\pp{a b} x', X), findall(G, s13tex4_called(G), C).
s13tex4_case(t21, X-C) :-
    retractall(s13tex4_called(_)),
    s13tex4_tok('\\pm[o]{a}\\pm*{b}', X), findall(G, s13tex4_called(G), C).
s13tex4_case(t22, X) :-
    s13tex4_file('one \\two{t \\plain}\n\n{z}\n', F), tex_tokens(F, X).
s13tex4_case(t23, X) :-
    ( tex_tokens('s13tex4_absent.tex', L) -> ( var(L) -> X = unbound ; X = L ) ; X = failed ).
s13tex4_case(t24, P-Q) :-
    tex_command_property(lines, P, Q).
s13tex4_case(t25, X) :-
    ( tex_command_property(s13tex4_no_such, _, _) -> X = yes ; X = no ).
s13tex4_case(t26, F-G) :-
    tex_command_function(item, F), tex_environment_function(itemize, G).
s13tex4_case(t27, X) :-
    ( tex_command_function(plain, F) -> X = F ; X = no ).
s13tex4_case(t28, X) :-
    open('s13tex4.cmd', write, S),
    format(S, '% c~n\\fromfile{+} 1 0~n{envf}=list~n', []), close(S),
    tex_read_commands('s13tex4.cmd'),
    tex_command_property(fromfile, A, B), tex_environment_function(envf, G),
    s13tex4_tok('\\fromfile{q r}', L), X = A-B-G-L.
s13tex4_case(t29, X) :-
    findall(N/A, ( member(N/A, [tex_tokens/2, tex_command_property/3, put_tex_token/1, put_html_token/1,
                               tex_debug/2, tex_tell/1, tex_told/0, tex_read_commands/1, tex_declare/1,
                               tex_environment_function/2, tex_command_function/2, tex_atom_to_tokens/2,
                               tex_emit_spaces/2, get_ps_parameters/3]),
                   functor(H, N, A), current_predicate(_, H), predicate_property(H, foreign) ), X).
s13tex4_case(t30, X) :-
    tex_emit_spaces(Old, false), tex_emit_spaces(Now, Old), X = Old-Now.
s13tex4_case(t31, X) :-
    s13tex4_tok('a \\plain b', L), tex_tell('s13tex4.out'),
    s13tex4_put(L), tex_told,
    s13tex4_read('s13tex4.out', X).

% an environment with no name: the guard of `_tex_cmd_begin` (tex_parse.jl)
s13tex4_case(t32, X) :- s13tex4_tok('\\begin{} x', [X|_]).

s13tex4_put([]).
s13tex4_put([T|Ts]) :- put_tex_token(T), s13tex4_put(Ts).

s13tex4_read(File, A) :-
    open(File, read, S), read_string(S, _, Str), close(S), atom_string(A, Str).

t(Name, Line) :-
    ( catch(once(s13tex4_case(Name, X)), E, X = raised(E))
    -> format(atom(Line), '~q', [X])
    ;  Line = failed ).
