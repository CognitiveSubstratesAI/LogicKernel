% S13GOOD2 rows 6: lists, ordsets, apply, ugraphs, heaps, oset, occurs, terms.
:- s13g2_use(lists).
:- s13g2_use(apply).
:- s13g2_use(ordsets).
:- s13g2_use(ugraphs).
:- s13g2_use(heaps).
:- s13g2_use(oset).
:- s13g2_use(occurs).
:- s13g2_use(terms).
:- discontiguous row/1, row/2.

row(flatten([1,[2,[3,[]]],V,[[4]]], F), F).
row(flatten(a, F), F).
row(flatten([], F), F).
row(intersection([a,b,c,d], [d,b,x], I), I).
row(intersection([X,Y], [a], I), X-Y-I).
row(is_set([a,b,c])).
row(is_set([a,b,a])).
row(is_set([X,Y])).
row(max_member(M, [3,1,b,f(x),2]), M).
row(max_member(@=<, M, [3,1,2]), M).
row(min_member(M, [3,1,b,2.0,2]), M).
row(min_member(@>=, M, [3,1,2]), M).
row(max_member(M, []), M).
row(nextto(X, Y, [1,2,3]), X-Y).
row(nth0(I, [a,b,c], E), I-E).
row(nth0(1, L, E, [a,b]), L-E).
row(nth0(I, L, z, [a,b]), I-L).
row(nth0(I, [a,b,c], b, R), I-R).
row(proper_length([a,b], N), N).
row(proper_length([a|_], N), N).
row(select(b, [a,b,c,b], c2, L), L).
row(select(X, [a,b], Y, [a,z]), X-Y).

row(list_to_ord_set([c,a,b,a], S), S).
row(ord_add_element([a,c], b, S), S).
row(ord_add_element([a,c], c, S), S).
row(ord_del_element([a,b,c], b, S), S).
row(ord_del_element([a,c], b, S), S).
row(ord_disjoint([a,c], [b,d])).
row(ord_disjoint([a,c], [c])).
row(ord_empty([])).
row(ord_empty(S), S).
row(ord_intersect([a,b], [b,c])).
row(ord_intersect([a], [b])).
row(ord_intersect([a,b,c], [b,c,d], I), I).
row(ord_intersection([[a,b,c],[b,c],[c,b0]], I), I).
row(ord_memberchk(b, [a,b,c])).
row(ord_memberchk(z, [a,b,c])).
row(ord_selectchk(b, L, [a,c]), L).
row(ord_seteq([a,b], [a,b])).
row(ord_symdiff([a,b,c], [b,d], D), D).
row(ord_union([[c],[a],[b,a0]], U), U).
row(ord_union([a,c], [b,c], U), U).

row(foldl([A,B,C,D0,D]>>(D is D0+A+B+C), [1,2], [3,4], [5,6], 0, R), R).
row(maplist([A,B,C,D]>>(D = A-B-C), [1,2], [a,b], [x,y], R), R).
row(maplist([A,B,C,D]>>(D = A-B-C), X, Y, Z, [1-a-x]), X-Y-Z).
row(partition([X,D]>>(compare(D, X, 3)), [1,5,3,2,7], L, E, G), L-E-G).
row(scanl([X,A0,A]>>(A is A0+X), [1,2,3], 0, R), R).
row(scanl([X,Y,A0,A]>>(A is A0+X*Y), [1,2], [3,4], 0, R), R).
row(scanl([X,Y,Z,A0,A]>>(A is A0+X+Y+Z), [1,2], [3,4], [5,6], 0, R), R).

row(vertices_edges_to_ugraph([1,2,3,4], [1-3,2-4,4-1], G), G).
row(vertices([1-[2],2-[]], V), V).
row(edges([1-[2,3],2-[],3-[1]], E), E).
row(add_vertices([1-[2],2-[]], [9,0,1], G), G).
row(del_vertices([1-[2],2-[1,3],3-[]], [2], G), G).
row(add_edges([1-[2],2-[]], [2-3,1-3], G), G).
row(del_edges([1-[2,3],2-[3],3-[]], [1-3,9-9], G), G).
row(transpose_ugraph([1-[2,3],2-[3],3-[]], G), G).
row(neighbors(2, [1-[2],2-[3,4],3-[],4-[]], N), N).
row(neighbours(9, [1-[]], N), N).
row(connect_ugraph([1-[2],2-[],3-[]], S, G), S-G).
row(complement([1-[2],2-[],3-[]], G), G).
row(compose([1-[2],2-[3]], [2-[4],3-[1],4-[]], G), G).
row(top_sort([1-[2],2-[3],3-[]], S), S).
row(top_sort([1-[2],2-[1]], S), S).
row(reachable(1, [1-[2],2-[3],3-[],4-[1]], R), R).
row(transitive_closure([1-[2],2-[3],3-[]], C), C).
row(ugraph_union([1-[2]], [2-[3],1-[4]], U), U).

row((empty_heap(H0), add_to_heap(H0, 3, c, H1), add_to_heap(H1, 1, a, H2), add_to_heap(H2, 2, b, H), heap_size(H, N), heap_to_list(H, L)), N-L).
row((list_to_heap([5-e,2-b,9-i], H), get_from_heap(H, K, V, R), heap_to_list(R, L)), K-V-L).
row((singleton_heap(H, 4, d), is_heap(H), heap_size(H, N)), N).
row((list_to_heap([5-e,2-b,9-i], H), min_of_heap(H, K, V)), K-V).
row((list_to_heap([5-e,2-b,9-i], H), min_of_heap(H, K, V, K2, V2)), K-V-K2-V2).
row((list_to_heap([1-a,3-c], A), list_to_heap([2-b], B), merge_heaps(A, B, C), heap_to_list(C, L)), L).
row((list_to_heap([1-a,3-c,2-b], H), delete_from_heap(H, P, c, R), heap_to_list(R, L)), P-L).
row(is_heap(foo)).

row(oset_is([1,2])).
row(oset_union([1,3], [2,3], S), S).
row(oset_int([1,3], [2,3], S), S).
row(oset_diff([1,3], [2,3], S), S).
row(oset_dunion([[1],[3,2],[1]], S), S).
row(oset_dint([[1,2,3],[2,3],[3]], S), S).
row(oset_addel([1,3], 2, S), S).
row(oset_delel([1,3], 3, S), S).
row(oset_power([1,2,3], S), S).

row(contains_term(a, f(g(a)))).
row(contains_term(f(X), g(f(Y)))).
row(free_of_term(a, f(g(b)))).
row(free_of_var(X, f(Y, X))).
row(occurrences_of_term(a, f(a, g(a, b), a), N), N).
row(occurrences_of_var(X, f(X, g(Y, X)), N), N).
row(sub_var(X, f(a, g(X)))).
row(sub_term(S, f(a, g(b))), S).
row(sub_term_shared_variables(f(A,B,C), g(B, h(C), D), Vs), Vs).

row(foldsubterms([T,S0,S]>>(T = a, S is S0+1), f(a, g(a, b)), 0, R), R).
row(foldsubterms([T0,T,S0,S]>>(T0 = a, T = z, S is S0+1), f(a, g(a, b)), T2, 0, R), T2-R).
row(mapargs([X,Y]>>(Y is X*2), f(1,2,3), T), T).
row(same_functor(f(a), f(b))).
row(same_functor(T, f(a,b), N, A), T-N-A).
row(same_functor(T, x, N), T-N).
row(subsumes_chk(f(X), f(a))).
row(term_subsumer(f(a, b, a), f(c, d, c), G), G).
row(term_subsumer(f(X, a), f(b, Y), G), G).
