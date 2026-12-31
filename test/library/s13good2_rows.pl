% The program of the test_s13good2_*_swipl.jl files (ORIGINAL, no upstream counterpart): the exports of the libraries and
% of the packages that no test called with ordinary arguments (evidence/S13GOOD2/covered.tsv), called here with them.
% One program on both sides: s13good2_gen.pl wrote the .out files under swipl 11.1.0.
% A data file s13good2_data_K.pl loads its libraries, s13g2_use/1, and holds its rows, row/1 (the goal, shown per solution) and row/2 (the
% goal and the term to show).  A row's line is
% `NUMBER Name/Arity sols([...]) text`: all solutions (at most 12), each marked det or nondet after its exit, or the
% error it raised, and what it printed.
:- dynamic s13g2_dir/1, s13g2_r/3, row/1, row/2.
:- prolog_load_context(directory, D), assertz(s13g2_dir(D)).

gprepare(K, N) :-
    set_prolog_flag(debug_on_error, false), retractall(s13g2_r(_, _, _)), retractall(row(_)), retractall(row(_, _)),
    s13g2_dir(Dir), atomic_list_concat([Dir, '/s13good2_data_', K], File),
    s13g2_load(File),
    findall(G-S, s13g2_row(G, S), Rows), s13g2_assert(Rows, 1, N0), N is N0 - 1.
s13g2_load(File) :- consult(File).
s13g2_use(L) :-
    current_prolog_flag(autoload, Old), set_prolog_flag(autoload, false),
    catch(user:use_module(library(L)), E, print_message(error, E)), set_prolog_flag(autoload, Old).
% row/1 rows come first, then row/2 rows (the goal and what of it to show)
s13g2_row(G, G) :- clause(row(G), true).
s13g2_row(G, S) :- clause(row(G, S), true).
s13g2_assert([], N, N).
s13g2_assert([G-S|T], No, N) :- assertz(s13g2_r(No, G, S)), No1 is No + 1, s13g2_assert(T, No1, N).

grow_line(No, Line) :- s13g2_r(No, G, S), !, s13g2_run(No, G, S, Line).

s13g2_run(No, G, S, Line) :-
    s13g2_name(G, Name, Arity),
    ( catch(with_output_to(string(Text),
                           findall(S-D, limit(12, s13g2_call(G, D)), Sols)),
            E, true)
    -> ( nonvar(E) -> s13g2_error(E, O) ; O = sols(Sols, Text) )
    ;  O = failed ),
    ( term_attvars(O, []) -> P = O ; copy_term(O, P, _) ),
    numbervars(P, 0, _),
    format(atom(L0), "~W", [P, [quoted(true), numbervars(true), max_depth(20), portray(false)]]),
    atomic_list_concat(Parts, '\n', L0), atomic_list_concat(Parts, '\\n', L1),
    format(atom(Line), "~w ~q/~w ~w", [No, Name, Arity, L1]).
s13g2_name(_:G, N, A) :- !, s13g2_name(G, N, A).
s13g2_name((G, _), N, A) :- !, s13g2_name(G, N, A).
s13g2_name(G, N, A) :- functor(G, N, A).
s13g2_call(G, D) :- call_cleanup(user:G, Done = det), ( Done == det -> D = det ; D = nondet ).
s13g2_error(error(Formal, _), ex(Formal)) :- !.
s13g2_error(E, ex(E)).
