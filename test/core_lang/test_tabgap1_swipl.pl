% ORIGINAL: the rows of test/core_lang/test_tabgap1_swipl.jl — no swipl-devel counterpart.
% test/core_lang/test_tabgap1_swipl.pl — TABGAP1's rows for the code reached through tabling programs: the per-predicate IDG summary
% `'$idg_predicate_edges'/3` (pl-tabling.c pair_map_init, pair_map_find, pair_map_get, pair_map_free), `abolish_all_tables/0`
% (clear_variant_table, free_node_array) and the monotonic dependency teardown (free_mdep, dep_free_queue). Each `tN(R)` is one row,
% R the answer; every row starts with abolish_all_tables and puts the dynamic predicates back. The answers are the pin's swipl
% (10.1.20, 18168e62).
% UNTESTED on the kernel: written without a compile, the gate decides
:- table p/1 as incremental.
:- table q/1 as incremental.
:- table s/1 as incremental.
:- dynamic([d/1], [incremental(true)]).
d(1).
d(2).
p(X) :- d(X).
q(X) :- d(X).
s(X) :- p(X).

:- table mm/1 as monotonic.
:- dynamic mb/1 as monotonic.
mb(1).
mm(X) :- mb(X).

edges(N-E) :-
    thread_self(Me),
    '$idg_predicate_edges'(Me, N0, E0),
    msort(N0, N),
    msort(E0, E).
sols(G, L) :- findall(G, G, L0), msort(L0, L).

% an empty IDG: both maps are made and freed with nothing in them
t0(R) :- abolish_all_tables, edges(R).
% two tables over one dynamic predicate: two edges d -> p, d -> q
t1(R) :- abolish_all_tables, sols(p(_), _), sols(q(_), _), edges(R).
% a table over a table: p -> s, and d -> p
t2(R) :- abolish_all_tables, sols(s(_), _), edges(R).
% a change of d/1 invalidates p: the node counts the invalid table
t3(R) :- abolish_all_tables, sols(p(_), _), assertz(d(3)), edges(R0), retractall(d(3)), R = R0.
% the tables are all gone: the summary is empty again, a new evaluation gives the same answers
t4(R) :- abolish_all_tables, sols(p(A), L1), edges(R1), abolish_all_tables, edges(R2), sols(p(B), L2), R = [L1-R1, R2, L2], A = B.
% a monotonic table, a new fact, all tables abolished (the dependencies are freed), the same table again
t5(R) :- abolish_all_tables, sols(mm(_), A), assertz(mb(2)), sols(mm(_), B), abolish_all_tables, retractall(mb(2)), sols(mm(_), C), R = [A, B, C].
