% The rows of test_s13incl_swipl.jl: the predicates of the foreign library inclpr (packages/inclpr/inclpr.c), with
% operands whose results are exact in every rounding mode. ONE program on both sides.
:- use_foreign_library(foreign(inclpr)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    % swipl's inclpr leaves its last rounding mode set, and a float is then printed in that mode: ia_split/4 ends to
    % nearest
    ia_split(i(0.0,1.0), 0.5, _, _),
    copy_term(R0, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

class_interval(n, i(-8.0,-4.0)).
class_interval(z, i(-2.0,16.0)).
class_interval(p, i(2.0,4.0)).

% the nine class pairs of a binary predicate
pairs(Name, Rs) :-
    findall(K1-K2-R,
            ( class_interval(K1, I1), class_interval(K2, I2), G =.. [Name, I1, I2, R], call(G) ),
            Rs).

t(t01, Line) :- r(ia_sum(i(1.0,2.0), i(3.0,4.0), R), R, Line).
t(t02, Line) :- r(ia_difference(i(1.0,2.0), i(3.0,8.0), R), R, Line).
t(t03, Line) :- r(ia_sum_2(1, 2, 3.0, 4.0, L, U), L-U, Line).
t(t04, Line) :- r(ia_difference_2(1.0, 2.0, 3.0, 8.0, L, U), L-U, Line).
t(t05, Line) :- r(pairs(ia_product, Rs), Rs, Line).
t(t06, Line) :- r(pairs(ia_quotient, Rs), Rs, Line).
t(t07, Line) :- r(ia_product_2(-5.0, 7.0, -2.0, 16.0, L, U), L-U, Line).
t(t08, Line) :- r(ia_quotient_2(8.0, 16.0, 2.0, 4.0, L, U), L-U, Line).
t(t09, Line) :- r(ia_additive_inverse(i(-1.0,2.0), R), R, Line).
t(t10, Line) :- r(ia_additive_inverse_2(0.0, 2.0, L, U), L-U, Line).
t(t11, Line) :- r(findall(N-R, (member(N, [0.0,2.0,3.0]), class_interval(_, I), ia_power(I, i(N,N), R)), Rs), Rs, Line).
t(t12, Line) :- r(ia_power(i(2.0,3.0), i(1.0,2.0), R), R, Line).
t(t13, Line) :- r(ia_power(i(2.0,3.0), i(-1.0,-1.0), R), R, Line).
t(t14, Line) :- r(ia_power(i(2.0,3.0), i(0.5,0.5), R), R, Line).
t(t15, Line) :- r(ia_power_2(-2.0, 3.0, 2, L, U), L-U, Line).
t(t16, Line) :- r(ia_power_2(2.0, 3.0, 1.5, L, U), L-U, Line).
t(t17, Line) :- r(ia_root(i(0.5,2.0), i(0.0,0.0), R), R, Line).
t(t18, Line) :- r(ia_root(i(2.0,3.0), i(0.0,0.0), R), R, Line).
t(t19, Line) :- r(ia_root(i(-16.0,-4.0), i(2.0,2.0), R), R, Line).
t(t20, Line) :- r(ia_root(i(-4.0,16.0), i(2.0,2.0), R), R, Line).
t(t21, Line) :- r(ia_root(i(4.0,16.0), i(2.0,2.0), R), R, Line).
t(t22, Line) :- r(ia_root(i(-8.0,-2.0), i(1.0,1.0), R), R, Line).
t(t23, Line) :- r(ia_root(i(-8.0,2.0), i(1.0,1.0), R), R, Line).
t(t24, Line) :- r(ia_root(i(2.0,8.0), i(1.0,1.0), R), R, Line).
t(t25, Line) :- r(ia_root(i(2.0,8.0), i(1.0,2.0), R), R, Line).
t(t26, Line) :- r(ia_root_2(16.0, 81.0, 4, L, U), L-U, Line).
t(t27, Line) :- r(ia_root_2(16.0, 81.0, 0.5, L, U), L-U, Line).
t(t28, Line) :- r(ia_root_2(-4.0, -1.0, 2, L, U), L-U, Line).
t(t29, Line) :- r(ia_slope_power_2(3.0, 5.0, 3.0, 3.0, 3, L, U), L-U, Line).
t(t30, Line) :- r(ia_slope_power_2(3.0, 5.0, 1.0, 1.0, 2, L, U), L-U, Line).
t(t31, Line) :- r(ia_slope_power_2(3.0, 5.0, 1.0, 1.0, 4, L, U), L-U, Line).
t(t32, Line) :- r(ia_slope_power_2(-5.0, -3.0, -1.0, -1.0, 4, L, U), L-U, Line).
t(t33, Line) :- r(ia_slope_power_2(3.0, 5.0, 1.0, 1.0, 3, L, U), L-U, Line).
t(t34, Line) :- r(ia_slope_power_2(-2.0, 3.0, 1.0, 1.0, 3, L, U), L-U, Line).
t(t35, Line) :- r(ia_slope_power_2(-5.0, -3.0, -1.0, -1.0, 3, L, U), L-U, Line).
t(t36, Line) :- r(ia_slope_power_2(3.0, 5.0, 1.0, 1.0, 0, L, U), L-U, Line).
t(t37, Line) :- r(ia_slope_power_2(3.0, 5.0, 1.0, 1.0, 2.5, L, U), L-U, Line).
t(t38, Line) :- r(ia_intersection(i(1.0,4.0), i(2.0,8.0), R), R, Line).
t(t39, Line) :- r(ia_intersection(i(1.0,2.0), i(4.0,8.0), R), R, Line).
t(t40, Line) :- r(ia_intersection(i(0.0,0.0), i(0.0,0.0), R), R, Line).
t(t41, Line) :- r(ia_intersection(i(-0.0,0.0), i(-1.0,1.0), R), R, Line).
t(t42, Line) :- r(ia_intersection_2(1.0, 4.0, 2.0, 8.0, L, U), L-U, Line).
t(t43, Line) :- r(ia_union(i(1.0,2.0), i(4.0,8.0), R), R, Line).
t(t44, Line) :- r(ia_union_2(-0.0, 0.0, 0.0, -0.0, L, U), L-U, Line).
t(t45, Line) :- r(ia_split(i(0.0,8.0), 0.25, A, B), A-B, Line).
t(t46, Line) :- r(ia_split(i(0.0,8.0), 1.0, A, B), A-B, Line).
t(t47, Line) :- r((X is inf, ia_split(i(0.0,X), 0.5, A, B)), A-B, Line).
t(t48, Line) :- r(ia_split_excluding_zero(i(-2.0,4.0), A, B), A-B, Line).
t(t49, Line) :- r(ia_split_excluding_zero(i(1.0,4.0), A, B), A-B, Line).
t(t50, Line) :- r(ia_exclude_zero_bound(i(0.0,4.0), R), R, Line).
t(t51, Line) :- r(ia_exclude_zero_bound(i(-4.0,0.0), R), R, Line).
t(t52, Line) :- r(ia_exclude_zero_bound(i(-4.0,4.0), R), R, Line).
t(t53, Line) :- r(ia_center(i(2.0,6.0), R), R, Line).
t(t54, Line) :- r((X is inf, ia_center(i(0.0,X), R)), R, Line).
t(t55, Line) :- r(findall(K-R, (class_interval(K, I), ia_negative_part(I, R)), Rs), Rs, Line).
t(t56, Line) :- r(findall(K-R, (class_interval(K, I), ia_positive_part(I, R)), Rs), Rs, Line).
t(t57, Line) :- r(findall(C, (member(I, [i(-2.0,-0.0), i(0.0,2.0), i(-0.0,0.0), i(-2.0,2.0)]), ia_class(I, C)), Rs), Rs, Line).
t(t58, Line) :- r(findall(I-D, (member(I, [i(1.0,2.0), i(0.0,2.0), i(-0.0,0.0), i(-2.0,-0.0)]), member(D, [0.0, 1.5, -1.0]), ia_contains(I, D)), Rs), Rs, Line).
t(t59, Line) :- r(ia_quadratic_inverse(i(1.0,1.0), i(-0.0,0.0), i(1.0,1.0), R), R, Line).
t(t60, Line) :- r(ia_quadratic_inverse(i(1.0,1.0), i(0.0,0.0), i(-4.0,-4.0), R), R, Line).
t(t61, Line) :- r(ia_quadratic_inverse(i(1.0,1.0), i(-0.0,0.0), i(-0.0,0.0), R), R, Line).
t(t62, Line) :- r(ia_sum(a, i(1.0,2.0), R), R, Line).
t(t63, Line) :- r(ia_sum(i(1.0), i(1.0,2.0), R), R, Line).
t(t64, Line) :- r(ia_sum(i(a,1.0), i(1.0,2.0), R), R, Line).
t(t65, Line) :- r(ia_sum(_, i(1.0,2.0), R), R, Line).
t(t66, Line) :- r(ia_sum(f(1,2,3), i(1.0,2.0), R), R, Line).
t(t67, Line) :- r(ia_sum(i(1.0,2.0), i(1.0,2.0), i(2.0,4.0)), yes, Line).
t(t68, Line) :- r(ia_sum(i(1.0,2.0), i(1.0,2.0), i(0.0,4.0)), yes, Line).
