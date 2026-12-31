% S13GOOD2 rows 8: clp/clpfd exports that no test called.
:- s13g2_use(clpfd).
:- discontiguous row/1, row/2.
:- meta_predicate small_stack(0).

row((X #> 1, X #< 4, label([X])), X).
row((X #>= 2, X #=< 3, label([X])), X).
row((X in 0..3, X #\= 2, label([X])), X).
row((X + 1 #= 5), X).
row((B #<==> (X #= 1), X in 0..1, label([X, B])), X-B).
row((B #==> (X #> 0), X in 0..1, label([X, B])), X-B).
row(((X #= 1) #<== B, X in 0..1, B in 0..1, label([X, B])), X-B).
row((X in 0..1, Y in 0..1, X #\/ Y, label([X, Y])), X-Y).
row((X in 0..1, Y in 0..1, X #/\ Y, label([X, Y])), X-Y).
row((X in 0..1, Y in 0..1, X #\ Y, label([X, Y])), X-Y).
row((X in 0..1, #\ (X #= 0), label([X])), X).
row((Vs = [A,B,C], Vs ins 1..3, all_different(Vs), A #< B, label(Vs)), Vs).
row((Vs = [A,B,C], Vs ins 1..3, all_distinct(Vs), label(Vs)), Vs).
row((Vs = [A,B,C], Vs ins 1..2, all_distinct(Vs)), Vs).
row((Vs = [A,B], A in 1..2, B in 1..2, all_distinct(Vs), A #= 1), Vs).
row((Vs = [A,B,C], Vs ins 0..1, automaton(Vs, [source(a), sink(c)], [arc(a,0,a), arc(a,1,b), arc(b,0,a), arc(b,1,c), arc(c,0,c), arc(c,1,c)]), label(Vs)), Vs).
row((Vs = [A,B,C], Vs ins 1..3, circuit(Vs), label(Vs)), Vs).
row((Ts = [task(S1,2,E1,1,a), task(S2,2,E2,1,b)], [S1,S2] ins 0..2, [E1,E2] ins 0..4, cumulative(Ts), label([S1,S2])), S1-E1-S2-E2).
row((Ts = [task(S1,2,_,1,_), task(S2,2,_,1,_)], [S1,S2] ins 0..1, cumulative(Ts, [limit(2)]), label([S1,S2])), S1-S2).
row((disjoint2([f(X,2,0,1), f(Y,2,0,1)]), [X,Y] ins 0..2, label([X,Y])), X-Y).
row((X in 1..5 \/ 8, fd_dom(X, D)), D).
row((X in 2..7, fd_inf(X, I), fd_sup(X, S), fd_size(X, N)), I-S-N).
row((X in inf..3, fd_inf(X, I), fd_size(X, N)), I-N).
row((X #> Y, Z #= X + 1, fd_degree(X, N)), N).
row((X in 0..1, fd_var(X)), yes).
row((X in 1..3 \/ 5, fd_set(X, S)), S).
row((empty_fdset(S), fdset_add_element(S, 3, S2)), S-S2).
row((list_to_fdset([3,1,2,7], S), fdset_to_list(S, L)), S-L).
% fdset_to_range(S, 1..3) with S unbound recurses to the stack limit: a smaller one for this row, on both sides
row(small_stack(( fdset_to_range(S, 1..3) -> true ; list_to_fdset([1,2,3], S), fdset_to_range(S, R) )), R).
small_stack(G) :- current_prolog_flag(stack_limit, Old),
    setup_call_cleanup(set_prolog_flag(stack_limit, 67 108 864), G, set_prolog_flag(stack_limit, Old)).
row((list_to_fdset([1,2], A), list_to_fdset([2,5], B), fdset_union(A, B, U), fdset_intersection(A, B, I), fdset_subtract(A, B, D)), U-I-D).
row((list_to_fdset([1,2,9], A), fdset_del_element(A, 2, B), fdset_complement(B, C)), B-C).
row((list_to_fdset([1,2,9], A), fdset_member(X, A)), X).
row((list_to_fdset([1,2,9], A), fdset_size(A, N), fdset_min(A, Mn), fdset_max(A, Mx)), N-Mn-Mx).
row((list_to_fdset([4], A), is_fdset(A), fdset_singleton(A, E)), E).
row((list_to_fdset([1,2], A), list_to_fdset([2], B), fdset_subset(B, A)), yes).
row((list_to_fdset([1,2], A), list_to_fdset([3], B), fdset_disjoint(A, B)), yes).
row((list_to_fdset([1,2], A), list_to_fdset([2], B), fdset_intersect(A, B)), yes).
row((list_to_fdset([1], A), list_to_fdset([1], B), fdset_eq(A, B)), yes).
row((fdset_interval(S, 2, 5), fdset_parts(S, Mn, Mx, R)), S-Mn-Mx-R).
row((X in 1..9, X in_set [[1|3]]), X).
row((fdset_union([[1|2],[5|6],[3|4]], S)), S).
row((empty_interval(2, 1)), yes).
row((empty_interval(sup, inf)), yes).
row((X in 0..3, tuples_in([[X,Y]], [[1,2],[2,3]]), label([X,Y])), X-Y).
row((X in 0..3, Y in 0..3, lex_chain([[X],[Y]]), label([X,Y])), X-Y).
row((Vs = [A,B], Vs ins 0..2, global_cardinality(Vs, [0-1, 1-_, 2-_]), label(Vs)), Vs).
row((Vs = [A,B], Vs ins 0..2, sum(Vs, #=, 2), label(Vs)), Vs).
row((Vs = [A,B,C], Vs ins 0..3, serialized(Vs, [1,2,1]), label(Vs)), Vs).
row((X in 0..5, labeling([down], [X])), X).
row((X in 0..3, Y in 0..3, X + Y #= 3, labeling([ff, bisect, min(Y)], [X,Y])), X-Y).
row((X in 0..3, X #> 0, indomain(X)), X).
row((X in 0..3, element(X, [a,b,c], V) -> true ; X in 0..3, element(I, [5,6,7], 6)), I).
row((chain([A,B,C], #<), [A,B,C] ins 1..3), A-B-C).
row((X #= 2 * Y, Y in 1..2, copy_term([X,Y], C, Gs)), C-Gs).
row((X #= abs(Y), Y in -2..2, X #> 1, label([X,Y])), X-Y).
row((X #= max(Y, 2), Y in 0..3, label([Y])), X-Y).
row((X #= Y // 2, Y in 0..5, X #= 2, label([Y])), Y).
row((X #= Y mod 3, Y in 0..5, X #= 1, label([Y])), Y).
row((X #= msb(8)), X).
row((X #= truncate(7)), X).
row((X #= Y ^ 2, Y in -3..3, X #= 4, label([Y])), Y).
row((zcompare(O, 1, 2)), O).
row((transpose([[1,2],[3,4]], T)), T).
row((puzzle = puzzle, scalar_product([1,2], [X,Y], #=<, 3), [X,Y] ins 0..2, label([X,Y])), X-Y).
