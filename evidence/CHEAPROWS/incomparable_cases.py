# CHEAPROWS4: the cases of test/core_lang/test_incomparable_swipl.jl (NOT YET RUN through swipl).
# Generate prog.pl = PROGRAM + for each (id, goal):
#   t_<id>(R) :- catch((<goal>), error(ThE, ThC), zz_ic_raised(ThE, ThC, R)).
# then run the driver of test_set_theme_swipl.jl (_TH_DRIVER, fz_run(File, Names)) with `swipl -q`.
PROGRAM = r'''
zz_ic_x(X) :- X = f(X, 1).
zz_ic_y(Y) :- Y = f(f(Y, 1), 2).
zz_ic_p(P) :- P = [P|a].
zz_ic_q(Q) :- Q = [Q,Q|b].
zz_ic_g(A) :- A = g(A).
zz_ic_h(B) :- B = g(g(B)).
zz_ic_cyc(T, c) :- cyclic_term(T), !.
zz_ic_cyc(_, a).
zz_ic_err(G) :-
    setup_call_cleanup(set_prolog_flag(incomparable, error), once(G), set_prolog_flag(incomparable, arbitrary)).
zz_ic_raised(F, Ctx, raised(N, PI)) :-
    (   F = representation_error(standard_order(A, B))
    ->  zz_ic_cyc(A, CA), zz_ic_cyc(B, CB), N = standard_order(CA, CB)
    ;   N = F
    ),
    (   nonvar(Ctx), Ctx = context(PI0, _) -> PI = PI0 ; PI = none ).
'''
CASES = [
 ("ic01", "current_prolog_flag(incomparable, R)"),
 ("ic02", "zz_ic_x(X), zz_ic_y(Y), compare(O, X, Y), R = O"),
 ("ic03", "zz_ic_x(X), zz_ic_y(Y), sort([X,Y], L), length(L, R)"),
 ("ic04", "zz_ic_x(X), zz_ic_y(Y), ( X @< Y -> A = lt ; A = nlt ), ( X @> Y -> B = gt ; B = ngt ), R = A-B"),
 ("ic05", "set_prolog_flag(incomparable, error), current_prolog_flag(incomparable, R), set_prolog_flag(incomparable, arbitrary)"),
 ("ic06", "set_prolog_flag(incomparable, foo)"),
 ("ic07", "set_prolog_flag(incomparable, 1)"),
 ("ic08", "set_prolog_flag(incomparable, _)"),
 ("ic09", 'set_prolog_flag(incomparable, "error")'),
 ("ic10", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), compare(_, X, Y)))"),
 ("ic11", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), compare(_, Y, X)))"),
 ("ic12", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), compare(<, X, Y)))"),
 ("ic13", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), ( compare(=, X, Y) -> R = eq ; R = neq )))"),
 ("ic14", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), compare(foo, X, Y)))"),
 ("ic15", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), X @< Y))"),
 ("ic16", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), X @> Y))"),
 ("ic17", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), X @=< Y))"),
 ("ic18", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), X @>= Y))"),
 ("ic19", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), ( X == Y -> R = same ; R = differ )))"),
 ("ic20", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), ( X \\== Y -> R = differ ; R = same )))"),
 ("ic21", "zz_ic_err((zz_ic_p(P), zz_ic_q(Q), P @< Q))"),
 ("ic22", "zz_ic_err((zz_ic_p(P), zz_ic_q(Q), compare(_, P, Q)))"),
 ("ic23", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), msort([X,Y], _)))"),
 ("ic24", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), sort([X,Y], _)))"),
 ("ic25", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), sort(0, @>=, [X,Y], _)))"),
 ("ic26", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), sort(0, @<, [Y,X], _)))"),
 ("ic27", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), keysort([X-1,Y-2], _)))"),
 ("ic28", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), sort(1, @<, [f(X),f(Y)], _)))"),
 ("ic29", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), setof(Z, member(Z, [X,Y]), _)))"),
 ("ic30", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), sort([X,h,Y], _)))"),
 ("ic31", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), partial_compare(O, X, Y), O = incomparable(S1, S2), zz_ic_cyc(S1, C1), zz_ic_cyc(S2, C2), R = C1-C2))"),
 ("ic32", "zz_ic_err((zz_ic_g(A), zz_ic_h(B), compare(O, A, B), sort([A,B], L), length(L, N), R = O-N))"),
 ("ic33", "zz_ic_err((zz_ic_x(X), compare(O, X, X), R = O))"),
 ("ic34", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), compare(_, f(X,1), f(Y,1))))"),
 ("ic35", "zz_ic_err((zz_ic_x(X), sort([X], L), length(L, R)))"),
 ("ic36", "zz_ic_err((compare(O, f(a), f(b)), sort([c,a,b,a], L), msort([c,a,b,a], M), R = O-L-M))"),
 ("ic37", "current_prolog_flag(incomparable, R)"),
 ("ic38", "zz_ic_x(X), zz_ic_y(Y), msort([X,Y], L), length(L, R)"),
 ("ic39", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), catch(compare(_, X, Y), error(_, _), true), R = caught))"),
 ("ic40", "zz_ic_err((zz_ic_x(X), zz_ic_y(Y), catch(sort([X,Y], _), error(_, _), true), sort([b,a], L), R = L))"),
]
