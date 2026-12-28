% The rows of test_s13gviz_swipl.jl: library(graphviz) and its foreign half (packages/graphviz/graphviz4pl.c), over Graphviz
% 2.42.2-9ubuntu0.1. ONE program on both sides. A row's line: yes(...) | no | ex(Formal). No row leaves anything behind in
% Graphviz's own state (a second graph in one text, an unknown shape), so the program can run again in the same process.
:- use_module(library(graphviz)).

gv(E, D, A) :-
    (   catch(graphviz_layout_dot(E, D, L, M), Ex, true)
    ->  (   var(Ex) -> A = yes(L, M) ; Ex = error(F, _), A = ex(F) )
    ;   A = no
    ).
ca(G, V, A) :-
    (   catch(G, Ex, true)
    ->  (   var(Ex) -> A = yes(V) ; Ex = error(F, _), A = ex(F) )
    ;   A = no
    ).
t(N, Line) :-
    r(N, A),
    format(atom(Line), '~q', [A]).

r(t01, A) :- gv(dot, "digraph { a -> b; }", A).
r(t02, A) :- gv("dot", 'digraph { a -> b [id=e0]; }', A).
r(t03, A) :- atom_codes('graph { a -- b [id=x, label=lab]; }', Cs), gv(dot, Cs, A).
r(t04, A) :- gv(dot, "digraph { a -> b [dir=both]; b -> c [dir=back]; c -> d [dir=none]; }", A).
r(t05, A) :- gv(dot, "digraph { subgraph cluster_0 { label=outer; a; subgraph cluster_1 { b; } } c; a -> c; }", A).
r(t06, A) :- gv(dot, "digraph { subgraph s { subgraph cluster_x { label=\"\u00e9\u4e2d\"; \"\u00e9\u20ac\"; } } \"\u4e2d\" -> \"\u00e9\u20ac\" [id=\"\u00fc\"]; }", A).
r(t07, A) :- gv(dot, "digraph { }", A).
r(t08, A) :- gv(dot, "digraph { label=title; a; }", A).
r(t09, A) :- gv(dot, "digraph { concentrate=true; a -> c; b -> c; a -> d; b -> d; a -> a; }", A).
r(t10, A) :- gv(dot, "digraph { splines=false; a -> b; }", A).
r(t11, A) :- gv(dot, "digraph { splines=none; a -> b [label=l]; }", A).
r(t12, A) :- gv(dot, "digraph { rankdir=LR; node [shape=box fixedsize=true width=1 height=0.5 label=\"\"]; a -> b; a -> c; b -> d; c -> d; }", A).
r(t13, A) :- gv(dot, "digraph { a -> b [label=<<TABLE FIXEDSIZE=\"TRUE\" WIDTH=\"30\" HEIGHT=\"12\"><TR><TD></TD></TR></TABLE>>]; }", A).
r(t14, A) :- gv(dot, "digraph { a -> ; }", A).
r(t15, A) :- gv(dot, "", A).
r(t16, A) :- gv(no_such_engine, "digraph { a -> b; }", A).
r(t17, A) :- gv('', "digraph { a; }", A).
r(t18, A) :- gv(dot, "digraph { a -> b [headport=nowhere]; }", A).
r(t19, A) :- gv(42, "digraph { a; }", A).
r(t20, A) :- gv(_, "digraph { a; }", A).
r(t21, A) :- gv(dot, 42, A).
r(t22, A) :- gv(dot, _, A).
r(t23, A) :- gv(dot, f(x), A).
r(t24, A) :- gv(foo(x), "digraph { a; }", A).
r(t25, A) :- gv(dot, [0'g, x], A).
r(t26, A) :- ca(graphviz_engine(dot), dot, A).
r(t27, A) :- ca(graphviz_engine(no_such_engine), x, A).
r(t28, A) :- ca(graphviz_engine(42), x, A).
r(t29, A) :- ca(graphviz_engine("dot"), x, A).
r(t30, A) :- ca((findall(E, graphviz_engine(E), Es), memberchk(dot, Es)), y, A).
r(t31, A) :- ca(graphviz:has_engine("dot"), x, A).
r(t32, A) :- ca(graphviz:has_engine(f(x)), x, A).
r(t33, A) :- ca(graphviz:has_engine(_), x, A).
r(t34, A) :- ca(graphviz:engines(foo), x, A).
r(t35, A) :- ca(graphviz:engines([no_such_engine|_]), x, A).
r(t36, A) :- ca(graphviz_layout_dot(dot, "digraph { a -> b; }", layout(bb(_,_,_,_), [node(a,_)|_], _, _), ""), x, A).
r(t37, A) :- ca(graphviz_layout_dot(dot, "digraph { a -> b; }", foo, _), x, A).
r(t38, A) :- ca(graphviz_layout_dot(dot, "digraph { a -> b; }", _, 'text'), x, A).
r(t39, A) :- atom_codes(X, [0'g,0'r,0'a,0'p,0'h,0'{,0'a,0'},0,0'z]), gv(dot, X, A).
r(t40, A) :- atom_codes(X, [0'd,0'o,0't,0,0'z]), gv(X, "graph{a}", A).
r(t41, A) :- gv(dot, "digraph { { rank=same; a; b } a -> b; subgraph clusterA { x -> y } subgraph notacluster { p } a -> x; y -> b [label=w]; }", A).
r(t42, A) :- gv(dot, "strict digraph { a -> b; a -> b; b -> a [id=\"a b\"]; }", A).
r(t43, A) :- ca(prolog:error_message(graphviz(dot, syntax, "m\n"), L, []), L, A).
r(t44, A) :- ca(prolog:error_message(graphviz(dot, syntax, ""), L, []), L, A).
r(t45, A) :- gv(dot, "digraph { clusterrank=none; subgraph cluster_0 { label=l; a; } b; a -> b; }", A).
r(t46, A) :- gv(dot, "digraph { a -> b [headport=p1 tailport=p2]; }", A).
r(t47, A) :- gv(dot, "digraph { subgraph cluster_e { } a; }", A).
r(t48, A) :- gv(dot, "digraph { subgraph cluster_0 { subgraph in { subgraph cluster_1 { b } } } a; }", A).
r(t49, A) :- gv(dot, "digraph { subgraph Cluster_0 { b } subgraph cluste { a } }", A).
r(t50, A) :- gv(dot, "digraph { a -> b [label=\"\"]; b -> c [xlabel=o] }", A).
r(t51, A) :- gv(dot, "digraph { labelloc=t; subgraph cluster { a } }", A).
r(t52, A) :- gv(dot, "digraph { a -> ; }", A).
r(t53, A) :- gv(dot, "digraph { a; }", A).
