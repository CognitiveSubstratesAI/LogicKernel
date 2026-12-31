% S13GOOD5 rows 23: prolog_colour, prolog_codewalk and check over a small module that the rows write and load.
:- s13g2_use(prolog_colour).
:- s13g2_use(prolog_codewalk).
:- s13g2_use(check).
:- s13g2_use(lists).
:- s13g2_use(apply).
:- discontiguous row/1, row/2.
:- dynamic col/1, msg/1, s13_hit/1.

mk :-
    setup_call_cleanup(open('s13m.pl', write, S, [encoding(utf8)]), src(S), close(S)),
    user:consult('s13m.pl').
src(S) :-
    format(S, ":- module(s13m, [p/1, q/2]).~n:- dynamic d/1.~n:- discontiguous v/1.~n", []),
    format(S, "p(X) :- r(X, nowhere), s13m:p(X), lists:nothing_here(X).~nq(A, B) :- A = B, fail.~nf :- format(\"~~w ~~w\", [a]).~n", []),
    format(S, "s(\"text\") :- q(1, 2).~nt(R) :- R is 1r3 + 1.~nu :- assertz(d(1)), d(_).~n", []).

collect(G, L) :- retractall(col(_)), call(G, [C, F, N]>>assertz(col(C-F-N))), findall(X, col(X), L0), maplist(clean, L0, L).
clean(X, Y) :- copy_term(X, Z), nopath(Z, Y), numbervars(Y, 0, _).
% the path of a library in the term is that of the system
nopath(X, Y) :- compound(X), X = autoload(P), atom(P), !, Y = autoload(lib).
nopath(X, Y) :- compound(X), !, mapargs(nopath, X, Y).
nopath(X, X).
mapargs(G, X, Y) :- compound_name_arguments(X, N, A), maplist(G, A, B), compound_name_arguments(Y, N, B).
colstr(Text, L) :- setup_call_cleanup(open_string(Text, In), collect([Cl]>>prolog_colourise_stream(In, user, Cl), L), close(In)).
colterm(Text, L) :- setup_call_cleanup(open_string(Text, In), collect([Cl]>>prolog_colourise_term(In, user, Cl, []), L), close(In)).
colquery(Text, L) :- collect([Cl]>>prolog_colourise_query(Text, module(user), Cl), L).

% the messages that a call of the check library raises, without the clause references
messages(G, L) :- retractall(msg(_)),
    asserta((user:message_hook(M, K, _) :- K \== silent, K \== debug(_), assertz(msg(K-M))), Ref),
    call_cleanup(G, erase(Ref)), findall(X, (msg(K-M), short(K-M, X)), L0), msort(L0, L).
short(K-check(T), K-check(N, A)) :- !, ( compound(T) -> compound_name_arity(T, N, A) ; N = T, A = 0 ).
short(K-M, K-N/A) :- ( compound(M) -> compound_name_arity(M, N, A) ; N = M, A = 0 ).

hits(Opts, L) :- retractall(s13_hit(_)),
    prolog_walk_code([module(s13m), source(false), undefined(trace), on_trace(on)|Opts]),
    findall(H, s13_hit(H), L0), msort(L0, L).
on(G, _Caller, _Where) :- assertz(s13_hit(G)).

row(colstr("a(X) :- b(X, 'c d', \"e\", 1.5, 0'x, `f`), \\+ X = [a|_], !.\n", L), L).
row(colstr(":- module(m, [foo/2]).\n:- use_module(library(lists), [member/2]).\nfoo(X, Y) :- member(X, Y).\n", L), L).
row(colstr("h(S) :- format(\"~w ~a~n\", [S, x]), atom_length(S, N), N > 0.\n", L), L).
row(colstr("g --> \"ab\", !, { x }, g2(Y), [Y].\n", L), L).
row(colstr("% comment\n/* block */ x(Y) :- Y == {a, b}.\n", L), L).
row(colstr("d(D) :- D = point{x: 1, y: D.x}.\n", L), L).
row(colterm("p(A) :- q(A, B, B), r.\n", L), L).
row(colterm("syntax error here ( .\n", L), L).
row(colquery("member(X, [a,b]), atom(X).", L), L).
row((prolog_colour:syntax_colour(C, A), memberchk(C, [goal(built_in,_), head(exported,_), var, comment(line), string, error])), C-A).
row((phrase(prolog_colour:syntax_message(goal(built_in, atom_length(x,y))), L)), L).
row((phrase(prolog_colour:syntax_message(head(exported, foo(x))), L)), L).
row((phrase(prolog_colour:syntax_message(no_such_class), L)), L).

row((mk, hits([], L)), L).
row((mk, hits([evaluate(false)], L)), L).
row((mk, findall(H, (prolog_program_clause(R, [module(s13m)]), clause(Hd, _, R), strip_module(Hd, _, P), functor(P, N, A), H = N/A), L0), msort(L0, L)), L).
row((mk, messages(list_undefined([module_class([user])]), L)), L).
row((mk, messages(list_trivial_fails([module(s13m)]), L)), L).
row((mk, messages(list_format_errors([module(s13m)]), L)), L).
row((mk, messages(list_strings([module(s13m)]), L)), L).
row((mk, messages(list_rationals([module(s13m)]), L)), L).
row((mk, messages(list_cross_module_calls([module(s13m)]), L)), L).
row((mk, messages(list_void_declarations, L)), L).
row((mk, messages(list_redefined, L)), L).
row((mk, messages(list_autoload, L)), L).
