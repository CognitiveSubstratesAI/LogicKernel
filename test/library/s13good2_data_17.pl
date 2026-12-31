% S13GOOD3 rows 17: home library: lazy_lists, clp/bounds, optparse, prolog_xref, prolog_source, predicate_options, main, macros.
:- s13g2_use(lazy_lists).
:- use_module(library(clp/bounds)).
:- s13g2_use(optparse).
:- s13g2_use(prolog_xref).
:- s13g2_use(prolog_source).
:- s13g2_use(predicate_options).
:- s13g2_use(main).
:- s13g2_use(lists).
:- discontiguous row/1, row/2.

mk :-
    open('s13src.pl', write, S, []),
    format(S, ":- module(s13m, [a/1]).~n:- use_module(library(lists)).~n:- dynamic d/1.~n:- op(700, xfx, ===>).~n%! a(-X) is det.~n%  Comment.~na(X) :- b(X), append([], [], _).~nb(1).~nc :- undefined_thing.~n", []),
    close(S).


row((lazy_findall(2, X, between(1, 7, X), L), lazy_list_materialize(L)), L).
row((lazy_findall(3, X, between(1, 7, X), L), lazy_list_length(L, N)), N).
row((lazy_findall(2, X-Y, member(X-Y, [a-1,b-2]), L), L = [H|_]), H).
row((lazy_findall(1, X, between(1, inf, X), L), L = [A,B,C|_]), A-B-C).
row((lazy_list(lz_next, L), lazy_list_materialize(L)), L).
lz_next(L, T) :- L = [x, y|T0], T0 = [], T = [].

row((X in 1..3, findall(X, label([X]), L)), L).
row((X in 1..9, Y in 1..9, X #= Y + 7, findall(X-Y, label([X,Y]), L)), L).
row((X in 0..5, X #> 2, X #< 5, findall(X, indomain(X), L)), L).
row((X in 0..5, X #>= 4, findall(X, label([X]), L)), L).
row((X in 0..5, X #=< 1, findall(X, label([X]), L)), L).
row((X in 0..5, X #\= 2, findall(X, label([X]), L)), L).
row((X in 0..3, Y in 0..3, X #< Y, findall(X-Y, label([X,Y]), L)), L).
row((Vs = [A,B,C], A in 1..3, B in 1..3, C in 1..3, all_different(Vs), findall(Vs, label(Vs), L)), L).
row((Vs = [A,B,C,D], A in 1..4, B in 1..4, C in 1..4, D in 1..4, all_different(Vs), A #< B, C #< D, findall(Vs, label(Vs), L), length(L, N)), N).
row((X in 0..1, Y in 0..1, B in 0..1, B #<=> (X #= Y), findall(X-Y-B, label([X,Y,B]), L)), L).
row((X in 0..1, Y in 0..1, (X #= 1) #=> (Y #= 1), findall(X-Y, label([X,Y]), L)), L).
row((X in 0..1, Y in 0..1, (X #= 1) #<= (Y #= 1), findall(X-Y, label([X,Y]), L)), L).
row((X in 0..1, Y in 0..1, X #\/ Y, findall(X-Y, label([X,Y]), L)), L).
row((X in 0..1, Y in 0..1, X #/\ Y, findall(X-Y, label([X,Y]), L)), L).
row((X in 0..1, #\ X, findall(X, label([X]), L)), L).
row((X in 0..1, Y in 0..1, X #\ Y, findall(X-Y, label([X,Y]), L)), L).
row((tuples_in([[A,B]], [[1,2],[2,3],[3,1]]), findall(A-B, label([A,B]), L)), L).
row((Vs = [A,B,C], A in 0..2, B in 0..2, C in 0..2, lex_chain([[A,B],[B,C]]), findall(Vs, label(Vs), L), length(L, N)), N).
row((A in 0..6, B in 0..6, serialized([A,B], [3,3]), findall(A-B, label([A,B]), L), length(L, N)), N).
row((Vs = [A,B], A in 1..4, B in 1..4, A * B #= 4, findall(Vs, labeling([ff], Vs), L)), L).
row((X in 1..4, findall(X, labeling([down], [X]), L)), L).

row((opt_parse([[opt(verbose), type(boolean), default(true), shortflags([v]), longflags([verbose])]], ['--no-verbose', f], O, P)), O-P).
row((opt_parse([[opt(count), type(integer), default(0), shortflags([c]), longflags([count])], [opt(o), type(atom), shortflags([o])]], ['-c', '5', '-o', out, a, b], O, P)), O-P).
row((opt_parse([[opt(x), type(float), longflags([x])]], ['--x=2.5'], O, P)), O-P).
row((opt_parse([[opt(t), type(term), longflags([t])]], ['--t', 'f(A,b)'], O, P, [])), O-P).
row((opt_parse([[opt(n), type(integer), longflags([n])]], ['--n', abc], O, P)), O-P).
row((opt_parse([[opt(a), type(atom), shortflags([a]), default(d)]], [], O, P, [])), O-P).
row((opt_parse([[opt(v), type(boolean), shortflags([v])], [opt(w), type(boolean), shortflags([w])]], ['-vw', x], O, P, [allow_empty_flag_spec(true)])), O-P).
row((opt_arguments([[opt(v), type(boolean), shortflags([v]), default(false)]], O, P)), ok-O).
row((argv_options(['-v', '--n=3', '--no-x', '--k', a, b], P, O)), P-O).
row((argv_options(['-abc', '--', '-d'], P, O)), P-O).
row((argv_options(['--n=3'], P, O, [n(integer)])), P-O).
row(argv_usage(warning)).

row((mk, xref_source('s13src.pl', [silent(true)]), findall(H, xref_defined('s13src.pl', H, _), L0), msort(L0, L)), L).
row((mk, xref_source('s13src.pl', [silent(true)]), xref_module('s13src.pl', M)), M).
row((findall(E, xref_exported('s13src.pl', E), L)), L).
row((findall(C-B, (xref_called('s13src.pl', C, B)), L0), msort(L0, L)), L).
row((findall(C-B-Cnt, (xref_called('s13src.pl', C, B, Cnt)), L0), msort(L0, L)), L).
row((xref_done('s13src.pl', T), number(T)), ok).
row((findall(M, xref_meta(foo(_), M), L)), L).
row((xref_meta(findall(_,_,_), M)), M).
row((xref_meta('s13src.pl', maplist(_,_,_), M)), M).
row((xref_built_in(atom_length(_,_))), x).
row((findall(Op, xref_op('s13src.pl', Op), L)), L).
row((xref_comment('s13src.pl', a(_), S, C)), S-C).
row((xref_comment('s13src.pl', T, C)), T-C).
row((findall(H-Mode, xref_mode('s13src.pl', H, Mode), L)), L).
row((xref_definition_line(local(N), T)), N-T).
row((xref_hook(term_expansion(_,_))), x).
row((mk, xref_source('s13src.pl', [silent(true)]), xref_clean('s13src.pl'), findall(H, xref_defined('s13src.pl', H, _), L)), L).

row((mk, prolog_open_source('s13src.pl', S), prolog_read_source_term(S, T1, E1, []), prolog_read_source_term(S, T2, E2, []), prolog_close_source(S)), T1-E1-T2-E2).
row((mk, prolog_open_source('s13src.pl', S), read_source_term_at_location(S, T, [line(3)]), prolog_close_source(S)), T).
row((path_segments_atom(P, 'a/b/c'), true), P).
row((path_segments_atom(a/b/c, A)), A).
row((path_segments_atom(library(a/b), A)), A).
row((file_name_on_path('/nowhere/x.pl', P)), P).
row((file_alias_path(library, D), atom(D)), ok).
row((mk, directory_source_files('.', Fs, []), member(F, Fs), atom_concat(_, 's13src.pl', F)), ok).
row((load_quasi_quotation_syntax(user, library(http/html_quasiquotations))), x).

row((current_predicate_options(open/4, 4, O), memberchk(alias(_), O)), ok).
row((current_option_arg(open/4, A)), A).
row((assert_predicate_options(user:s13p/2, 2, [aa(atom), bb], true), findall(O, current_predicate_options(user:s13p/2, 2, O), L)), L).
row((check_predicate_option(user:open/4, 4, alias(x))), x).
row((check_predicate_option(user:open/4, 4, alias(1))), x).
row((check_predicate_option(user:open/4, 4, nosuch(x))), x).
s13p(_, _).
