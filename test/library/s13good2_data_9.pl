% S13GOOD2 rows 9: aggregate, pure_input, lazy_lists, prolog_code, quintus, backcomp, random, clpb.
:- s13g2_use(aggregate).
:- s13g2_use(pio).
:- s13g2_use(lazy_lists).
:- s13g2_use(prolog_code).
:- s13g2_use(quintus).
:- s13g2_use(backcomp).
:- s13g2_use(random).
:- s13g2_use(clpb).
:- s13g2_use(readutil).
:- discontiguous row/1, row/2.

gfile(F) :- F = 'g.txt', setup_call_cleanup(open(F, write, S), format(S, "ab\ncd\n", []), close(S)).
gline([L|Ls]) --> greads(Cs), { atom_codes(L, Cs) }, !, gline(Ls).
gline([]) --> [].
greads([]) --> "\n", !.
greads([C|Cs]) --> [C], greads(Cs).

row(aggregate_all(count, K, member(K-_, [a-1,b-2,a-1]), N), N).
row(aggregate_all(set(V), K, member(K-V, [b-1,a-2,b-1]), L), L).
row(aggregate_all(sum(V), K, member(K-V, [a-1,b-2,a-1]), S), S).
row(aggregate_all(max(V), K, member(K-V, [a-1,b-3]), S), S).
row(aggregate(count, K, member(K-_, [a-1,b-2,a-1]), N), N).

row((gfile(F), phrase_from_file(gline(Ls), F)), Ls).
row((gfile(F), phrase_from_file(gline(Ls), F, [buffer_size(2)])), Ls).
row((open_string("x\ny\n", S), phrase_from_stream(gline(Ls), S)), Ls).
row((open_string("xyz", S), stream_to_lazy_list(S, L), L = [A,B|_]), A-B).

row(lazy_findall(2, X-Y, member(X-Y, [a-1,b-2,c-3]), L), L).

row(mkconj(true, a, C), C).
row(mkconj(a, b, C), C).
row(mkdisj(fail, a, C), C).
row(mkdisj(a, (b;c), C), C).
row(comma_list((a,b,c), L), L).
row(semicolon_list(C, [a,b]), C).
row(is_control_goal((a,b))).
row(is_control_goal((a->b))).
row(is_control_goal(foo(a))).
row(is_predicate_indicator(foo/1)).
row(is_predicate_indicator(m:foo//2)).
row(is_predicate_indicator(foo)).
row(head_name_arity(f(a,b), N, A), N-A).
row(head_name_arity(H, g, 2), H).
row(most_general_goal(f(a,b), G), G).
row(most_general_goal(m:f(a), G), G).
row(extend_goal(foo(a), [b,c], G), G).
row(extend_goal(m:bar, [x], G), G).
row(body_term_calls((a, (b -> c ; d), \+ e, findall(X, f(X), _)), G), G).
row(predicate_label(lists:append/3, L), L).
row(predicate_sort_key(m:foo/2, K), K).

row(acos(1.0, X), X).
row(asin(0.0, X), X).
row(atan2(1.0, 1.0, X), X).
row(atom_char(C, 0'a), C).
row(ceiling(1.2, X), X).
row(cos(0.0, X), X).
row(log10(100.0, X), X).
row(pow(2, 3, X), X).
row(sqrt(16.0, X), X).
row(tan(0.0, X), X).
row(sign(-3, X), X).
row(floor(-1.5, X), X).
row(abs(-2, X), X).
row(genarg(N, f(a,b,c), A), N-A).
row(midstring('abcdef', Sub, Rest, 2, 3), Sub-Rest).
row((on_exception(E, throw(oops), true)), E).

row(concat_atom([a,b,c], R), R).
row(concat_atom([a,b,c], '-', R), R).
row(concat_atom(L, '/', 'x/y/z'), L).
row(checklist(integer, [1,2])).
row((displayq(f('A', [1,2], -(1), a+b)))).
row(string_to_atom("x y", A), A).
row(string_to_list(S, "ab"), S).
row('$apropos_match'(abc, xxabcx)).
row('$strip_module'(a:b:c, M, T), M-T).

row(maybe(1, 1)).
row(maybe(0, 5)).
row((random_perm2(a, b, X, Y), msort([X,Y], L)), L).
row((random_select(E, [a], R)), E-R).
row(random_select(a, L, []), L).
row((randseq(3, 3, L), msort(L, S)), S).
row(randset(3, 3, L), L).

row(sat(P =\= Q), P-Q).
row((sat(X+Y), labeling([X,Y])), X-Y).
row(taut(X + ~X, T), T).
row(taut(X * ~X, T), T).
row((taut(X * Y, T) -> true ; T = none), T).
row(sat_count(+[1,A,B], N), N).
row((weighted_maximum([1,-2,3], [A,B,C], M)), A-B-C-M).
row((sat(card([2],[A,B,C])), labeling([A,B,C])), A-B-C).
