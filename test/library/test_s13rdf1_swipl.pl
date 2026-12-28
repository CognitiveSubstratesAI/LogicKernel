% The rows of test_s13rdf1_swipl.jl: the foreign library ntriples (packages/semweb/ntriples.c) and
% library(semweb/rdf_ntriples). ONE program on both sides; the files are written in the working directory.
% The library loads the foreign library itself: loaded here first, its predicates would be user's and the exports undefined.
:- use_module(library(semweb/rdf_ntriples)).
:- use_module(library(lists)).
:- use_module(library(yall)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

norm(ex(error(syntax_error(M), stream(_, L, P, C))), ex(syntax(M, L, P, C))) :- !.
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

put_text(Text) :-
    open(lk_s13rdf1_in, write, S, [encoding(utf8)]), format(S, "~s", [Text]), close(S).

with_in(Text, S, Goal) :-
    put_text(Text),
    setup_call_cleanup(open(lk_s13rdf1_in, read, S, [encoding(utf8)]), Goal, close(S)).

nt(Text, T) :- with_in(Text, S, read_ntriple(S, T)).
nq(Text, T) :- with_in(Text, S, read_nquad(S, T)).
tu(Text, T) :- with_in(Text, S, read_ntuple(S, T)).

all(Text, L) :- with_in(Text, S, read_all(S, L)).
read_all(S, L) :-
    catch(read_ntuple(S, T), error(syntax_error(M), stream(_, Ln, _, _)), T = err(M, Ln)),
    ( T == end_of_file -> L = [] ; L = [T|Ts], read_all(S, Ts) ).

t(t01, L) :- r(nt("<a:s> <a:p> <a:o> .\n", T), T, L).
t(t02, L) :- r(nt("_:s <a:p> _:o1 .\n", T), T, L).
t(t03, L) :- r(nt("<a:s> <a:p> \"hello world\" .\n", T), T, L).
t(t04, L) :- r(nt("<a:s> <a:p> \"hi\"@en-GB .\n", T), T, L).
t(t05, L) :- r(nt("<a:s> <a:p> \"1\"^^<a:int> .\n", T), T, L).
t(t06, L) :- r(nt("<a:s> <a:p> \"a\\tb\\n\\r\\b\\f\\\"\\'\\\\c\\u00e9\\U0001F600\" .\n", T), T, L).
t(t07, L) :- r(nt("", T), T, L).
t(t08, L) :- r(nt("# one\n\n# two\r\n   \n<a:s> <a:p> <a:o> . # tail\n", T), T, L).
t(t09, L) :- r(all("<a:s> <a:p> <a:o> .\r\n<a:t> <a:p> <a:o> .", T), T, L).
t(t10, L) :- r(nt("_:a.b..c <a:p> _:d.\n", T), T, L).
t(t11, L) :- r(nq("<a:s> <a:p> <a:o> <a:g> .\n", T), T, L).
t(t12, L) :- r(tu("<a:s> <a:p> <a:o> .\n", T), T, L).
t(t13, L) :- r(tu("<a:s> <a:p> \"x\" <a:g> .\n", T), T, L).
t(t14, L) :- r(nt("x <a:p> <a:o> .\n", T), T, L).
t(t15, L) :- r(nt("<a:s> _:p <a:o> .\n", T), T, L).
t(t16, L) :- r(nt("<a:s> <a:p> x .\n", T), T, L).
t(t17, L) :- r(nq("<a:s> <a:p> <a:o> \"g\" .\n", T), T, L).
t(t18, L) :- r(nt("<a:s> <a:p> <a:o> ;\n", T), T, L).
t(t19, L) :- r(nt("<a:s> <a:p> <a:o> . x\n", T), T, L).
t(t20, L) :- r(nt("<a:s\n> <a:p> <a:o> .\n", T), T, L).
t(t21, L) :- r(nt("<a:s", T), T, L).
t(t22, L) :- r(nt("<a{s> <a:p> <a:o> .\n", T), T, L).
t(t23, L) :- r(nt("<a\\ns> <a:p> <a:o> .\n", T), T, L).
t(t24, L) :- r(nt("<a s> <a:p> <a:o> .\n", T), T, L).
t(t25, L) :- r(nt("_x <a:p> <a:o> .\n", T), T, L).
t(t26, L) :- r(nt("_:- <a:p> <a:o> .\n", T), T, L).
t(t27, L) :- r(nt("<a:s> <a:p> \"v\"@1 .\n", T), T, L).
t(t28, L) :- r(nt("<a:s> <a:p> \"v\"@en- .\n", T), T, L).
t(t29, L) :- r(nt("<a:s> <a:p> \"v\"^^x .\n", T), T, L).
t(t30, L) :- r(nt("<a:s> <a:p> \"v\"^x .\n", T), T, L).
t(t31, L) :- r(nt("<a:s> <a:p> \"v\n\" .\n", T), T, L).
t(t32, L) :- r(nt("<a:s> <a:p> \"v", T), T, L).
t(t33, L) :- r(nt("<a:s> <a:p> \"\\q\" .\n", T), T, L).
t(t34, L) :- r(nt("<a:s> <a:p> \"\\u00g0\" .\n", T), T, L).
t(t35, L) :- r(all("<a:s> <a:p> x .\n<a:t> <a:p> <a:o> .\n", T), T, L).
t(t36, L) :- r(nt("<a:\\u00e9\\U0001F600> <a:p> <a:o> .\n", T), T, L).
t(t37, L) :- r(nt("<a:s> <a:p> <a:o> .\n", triple(z, _, _)), z, L).
t(t38, L) :- r(all("\n\n<a:s> <a:p> <a:o> !\n", T), T, L).
t(t39, L) :- r(nt("_:é-·1 <a:p> \"x\" .\n", T), T, L).
t(t40, L) :- r(nt("<a:s> <a:p> \"v\" @en-GB-x1 .\n", T), T, L).
t(t41, L) :- r(nt("<a:s> <a:p> \"v\" ^^ <a:t> .\n", T), T, L).
t(t42, L) :- r(nq("<a:s> <a:p> <a:o> .\n", T), T, L).
% library(semweb/rdf_ntriples). Its option `graph` is read by rdf_db:graph/2, of rdf_db.pl, which this program does not load: a stub.
:- multifile rdf_db:graph/2.
rdf_db:graph(Options, Graph) :- ignore(memberchk(graph(Graph), Options)).
doc(Text) :- put_text(Text).
t(t43, L) :-
    r(( doc("<a:s> <a:p> <a:o> .\n<a:s> <a:p> \"l\"@en .\n"), rdf_read_ntriples(lk_s13rdf1_in, T, []) ), T, L).
t(t44, L) :-
    r(( doc("<a:s> <a:p> <a:o> <a:g> .\n"), rdf_read_nquads(lk_s13rdf1_in, T, []) ), T, L).
t(t45, L) :-
    r(( doc("_:x <a:p> _:y .\n_:y <a:p> _:x .\n"),
        rdf_read_ntriples(lk_s13rdf1_in, T0, [anon_prefix(node(_))]),
        T0 = [rdf(node(A), _, node(B)), rdf(node(C), _, node(D))],
        A == D, B == C, A \== B -> T = shared ; T = differ ), T, L).
% 10.1.21 (packages-semweb b8907ab): a code above 0x10ffff, also one that overflows C's int. Expected values from ntriples.c.
t(t46, L) :- r(nt("<a:s> <a:p> \"\\U00110000\" .\n", T), T, L).
t(t47, L) :- r(nt("<a:s> <a:p> \"\\UFFFFFFFF\" .\n", T), T, L).
