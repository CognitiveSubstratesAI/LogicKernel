% S13GOOD3 rows 13: inclpr, constraints over intervals and the interval operations.
:- s13g2_use(lists).
:- use_module(library(inclpr)).
:- use_module(library('inclpr/inclpr_interval_arithmetic')).
:- discontiguous row/1, row/2.

dom(X, D) :- ( get_domain(X, D) -> true ; D = none ).

row(interval(i(1,2))).
row(interval(foo(1,2))).
row(ia_eval(i(1,2)+i(3,4), R), R).
row(ia_eval(i(1,2)-i(3,4), R), R).
row(ia_eval(i(1,2)*i(-3,4), R), R).
row(ia_eval(i(1,2)/i(2,4), R), R).
row(ia_eval(i(1,2)**2, R), R).
row(ia_eval(i(-2,3)**2, R), R).
row(ia_eval(i(-2,3)**3, R), R).
row(ia_eval(sqrt(i(4,9)), R), R).
row(ia_eval(exp(i(0,1)), R), R).
row(ia_eval(log(i(1,2)), R), R).
row(ia_eval(sin(i(0,1)), R), R).
row(ia_eval(cos(i(0,4)), R), R).
row(ia_eval(tan(i(0,1)), R), R).
row(ia_eval(2*i(1,2)+1, R), R).
row(ia_eval(-(i(1,2)), R), R).
row(ia_eval_g(i(1,2)+i(3,4), R), R).
row(ia_binary_operator(+, i(1,2), i(3,4), R), R).
row(ia_binary_operator(*, i(1,2), 3, R), R).
row(ia_binary_operator(-, 5, i(1,2), R), R).
row(ia_unary_operator(sqrt, i(1,4), R), R).
row(ia_unary_operator(sin, i(-1,1), R), R).
row(interval_additive_inverse(i(1,2), R), R).
row(interval_center(i(1,3), C), C).
row(interval_center(i(-5,2), C), C).
row(interval_contains(i(1,3), 2)).
row(interval_contains(i(1,3), 4)).
row(interval_plus(i(1,2), i(10,20), R), R).
row(interval_minus(i(1,2), i(10,20), R), R).
row(interval_mult(i(-1,2), i(-3,4), R), R).
row(interval_div(i(1,2), i(-1,1), R), R).
row(interval_div(i(1,2), i(4,8), R), R).
row(interval_power(i(-2,1), 2, R), R).
row(interval_intersection(i(1,5), i(3,8), R), R).
row(interval_intersection(i(1,2), i(3,4), R), R).
row(interval_union(i(1,5), i(3,8), R), R).
row(interval_exclude_zero_bound(i(0,3), R), R).
row(interval_split_excluding_zero(i(-2,2), A, B), A-B).
row(interval_negative_part(i(-2,2), R), R).
row(interval_positive_part(i(-2,2), R), R).
row(subdivide(left, i(0,8), O), O).
row(subdivide(right, i(0,8), O), O).
row(eq_subdivide(i(0,8), A, B), A-B).
row(uneq_subdivide(i(0,8), 0.25, A, B), A-B).
row(minimal_interval(i(1,1.0000000000000002), x, E), E).
row(accepted_solution_domain(i(1,1.0001))).
row(accepted_solution_domain(i(1,2))).

row(({X = 1}, dom(X, D)), X-D).
row(({X >= 1, X =< 5}, dom(X, D)), D).
row(({X >= 1, X =< 5, Y = X + 1}, dom(Y, D)), D).
row(({X >= 0, X =< 10, Y >= 0, Y =< 10, X + Y = 4, X - Y = 2}, dom(X, D), dom(Y, E)), D-E).
row(({X^2 = 4, X >= 0}, dom(X, D)), D).
row(({X >= -3, X =< 3, X^2 = Y}, dom(Y, D)), D).
row(({X > 5, X < 3}, dom(X, D)), D).
row(({X = 2, Y = X * 3}, dom(Y, D)), D).
row(({X >= 1, X =< 2, Y = exp(X)}, dom(Y, D)), D).
row(({X >= 1, X =< 4, Y = sqrt(X)}, dom(Y, D)), D).
row(({X >= 0, X =< 1, Y = sin(X)}, dom(Y, D)), D).
row(({X >= 1, X =< 2}, X = 1.5, dom(X, D)), D).
row(({X >= 1, X =< 2}, X = 3), X).
row(({X >= 1, X =< 5}, {X >= 3}, dom(X, D)), D).
row(({X >= 1, X =< 5}, {Z >= 2, Z =< 9}, X = Z, dom(X, D)), D).
row((standard_domain(S), true), S).
row((change_standard_domain(i(-5.0,5.0)), {X = Y + 0}, dom(Y, D), change_standard_domain(i(-1.0e+16,1.0e+16))), D).
row((incremental(I), true), I).
row((change_incremental(false), incremental(A), change_incremental(true), incremental(B)), A-B).
row(({X >= -5, X =< 5, X^2 = 9}, solve, dom(X, D)), D).
row(({X >= 0, X =< 5, X^2 = 9}, solve, dom(X, D)), D).
row(({X >= 0, X =< 10, X*X - 2*X = 0}, solve, dom(X, D)), D).
