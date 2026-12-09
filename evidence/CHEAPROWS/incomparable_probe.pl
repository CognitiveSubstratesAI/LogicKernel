% swipl 10.1.20 answers for the `incomparable` flag (CHEAPROWS4). Run: swipl -q -f none -g main -t halt incomparable_probe.pl
pr(X) :- \+ \+ ( numbervars(X, 0, _), write_term(X, [quoted(true), numbervars(true), max_depth(0)]), nl ).
cyc(T, c) :- cyclic_term(T), !.
cyc(_, a).
t(Name, G) :-
    catch(( call(G) -> R = yes ; R = no ), E, R = ex(E)),
    (   R = ex(error(F, C))
    ->  (   F = representation_error(standard_order(A, B))
        ->  cyc(A, Af), cyc(B, Bf), pr(Name-representation_error(standard_order(Af, Bf))-C)
        ;   pr(Name-F-C)
        )
    ;   R = ex(Other) -> pr(Name-ex(Other))
    ;   pr(Name-R)
    ).
main :-
    X = f(X, 1), Y = f(f(Y, 1), 2),
    P = [P|a], Q = [Q,Q|b],
    A = g(A), B = g(g(B)),
    set_prolog_flag(incomparable, arbitrary),
    t(arb_compare, (compare(O1,X,Y), pr(O1))),
    t(arb_lt, X @< Y), t(arb_gt, X @> Y), t(arb_sort, (sort([X,Y],L1), length(L1,N1), pr(N1))),
    t(arb_partial, (partial_compare(O2,X,Y), O2 = incomparable(_, _))),
    set_prolog_flag(incomparable, error),
    t(compare_var, compare(_,X,Y)),
    t(compare_var_r, compare(_,Y,X)),
    t(compare_lt, compare(<,X,Y)), t(compare_gt, compare(>,X,Y)), t(compare_eq, compare(=,X,Y)),
    t(compare_dom, compare(foo,X,Y)),
    t(lt, X @< Y), t(gt, X @> Y), t(le, X @=< Y), t(ge, X @>= Y), t(eqeq, X == Y), t(neq, X \== Y),
    t(lt_P, P @< Q), t(gt_P, P @> Q),
    t(msort, msort([X,Y],_)), t(sort2, sort([X,Y],_)), t(sort4, sort(0,@>=,[X,Y],_)), t(sort4b, sort(0,@<,[Y,X],_)),
    t(predsort, predsort([O,L,R]>>compare(O,L,R),[X,Y],_)),
    t(keysort, keysort([X-1,Y-2],_)), t(sort_key, sort(1,@<,[f(X),f(Y)],_)),
    t(partial, (partial_compare(O3,X,Y), O3 = incomparable(S1,S2), cyc(S1,C1), cyc(S2,C2), pr(C1-C2))),
    t(partial_given, partial_compare(incomparable(_,_),X,Y)),
    t(deeper, compare(_,f(X,1),f(Y,1))),
    t(deeper_first_decides, compare(_,f(X,1),f(Y,2))),
    t(self, (compare(O4,X,X), pr(O4))),
    t(sort1, sort([X],_)),
    t(list_to_set, list_to_set([X,Y],_)),
    t(setof, setof(Z, member(Z,[X,Y]), _)),
    t(three, sort([X,h,Y],_)),
    t(thr_inherit, ( thread_create((current_prolog_flag(incomparable,F0), pr(thread(F0))), Id), thread_join(Id,_) )),
    t(set_again, set_prolog_flag(incomparable, error)),
    t(cur, (current_prolog_flag(incomparable,F1), pr(F1))),
    t(catch_ctx, ( catch(compare(_,X,Y), error(_, Ctx), true), pr(ctx(Ctx)) )),
    t(set_dom, set_prolog_flag(incomparable, foo)),
    t(set_int, set_prolog_flag(incomparable, 1)),
    t(set_var, set_prolog_flag(incomparable, _)),
    t(set_str, set_prolog_flag(incomparable, "error")),
    set_prolog_flag(incomparable, arbitrary).
