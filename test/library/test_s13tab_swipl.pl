% The rows of test_s13tab_swipl.jl: the foreign library table (packages/table/order.c, error.c). ONE program for swipl
% and the kernel; its expected lines are test_s13tab_swipl.out, made by swipl 10.1.20 with the foreign library built
% from packages/table at 7f46221b8b58 (swipl-ld -shared), one `NAME ANSWER` line per row:
%   swipl -f none -F none -q -p foreign=DIR -g "consult(test_s13tab_swipl)" -g 'forall(t(N,A),(write(N),write(' '),write(A),nl))' -t halt
:- use_foreign_library(foreign(table)).
:- set_prolog_flag(debug_on_error, false).

r(G, T, A) :-
    catch((findall(T, G, L) -> R = L ; R = failed), error(E, _), R = raised(E)),
    format(atom(A), "~q", [R]).

% compare_strings/4
t(t01, A) :- r(compare_strings(exact, abc, abc, R), R, A).
t(t02, A) :- r(compare_strings(exact, abc, abd, R), R, A).
t(t03, A) :- r(compare_strings(exact, abd, abc, R), R, A).
t(t04, A) :- r(compare_strings(exact, abc, ab, R), R, A).
t(t05, A) :- r(compare_strings(exact, ab, abc, R), R, A).
t(t06, A) :- r(compare_strings(case_insensitive, "ABC", "abc", R), R, A).
t(t07, A) :- r(compare_strings(exact, "ABC", "abc", R), R, A).
t(t08, A) :- r(compare_strings(iso_latin_1, [201, 116, 233], 'Ete', R), R, A).
t(t09, A) :- r(compare_strings(iso_latin_1_case_insensitive, [201, 116, 233], ete, R), R, A).
t(t10, A) :- r(compare_strings(nosuch, a, a, R), R, A).
t(t11, A) :- r(compare_strings(exact, f(a), a, R), R, A).
t(t12, A) :- r(compare_strings(exact, a, _, R), R, A).
% prefix_string/3,4 and sub_string/3
t(t13, A) :- r(prefix_string(exact, ab, abc), y, A).
t(t14, A) :- r(prefix_string(exact, abc, ab), y, A).
t(t15, A) :- r(prefix_string(case_insensitive, 'AB', abc), y, A).
t(t16, A) :- r(prefix_string(exact, ab, R, abcd), R, A).
t(t17, A) :- r(prefix_string(exact, abcd, R, abcd), R, A).
t(t18, A) :- r(prefix_string(exact, x, R, abcd), R, A).
t(t19, A) :- r(prefix_string(nosuch, a, a), y, A).
t(t20, A) :- r(sub_string(exact, bc, abcd), y, A).
t(t21, A) :- r(sub_string(exact, ce, abcd), y, A).
t(t22, A) :- r(sub_string(case_insensitive, 'CD', abcd), y, A).
t(t23, A) :- r(sub_string(exact, '', abc), y, A).
t(t24, A) :- r(sub_string(nosuch, a, a), y, A).
% new_order_table/2 and order_table_mapping/3
t(t25, A) :- r((new_order_table(o1, [break(" "), ignore("-"), tag("(")]),
                member(C, [32, 45, 40, 97, 0]), order_table_mapping(o1, C, M)), C-M, A).
t(t26, A) :- r(order_table_mapping(case_insensitive, 65, M), M, A).
t(t27, A) :- r(order_table_mapping(exact, F, 66), F, A).
t(t28, A) :- r(order_table_mapping(case_insensitive, F, 97), F, A).
t(t29, A) :- r((new_order_table(o2, [break(" ")]), order_table_mapping(o2, F, break)), F, A).
t(t30, A) :- r(order_table_mapping(exact, 256, M), M, A).
t(t31, A) :- r((new_order_table(o3, [eq(0'a, 0'z)]), order_table_mapping(o3, 97, M)), M, A).
t(t32, A) :- r((new_order_table(o4, [copy(case_insensitive)]), order_table_mapping(o4, 90, M)), M, A).
t(t33, A) :- r(new_order_table(_, []), y, A).
t(t34, A) :- r(new_order_table(o5, [bogus]), y, A).
t(t35, A) :- r(new_order_table(o6, [copy(nosuch)]), y, A).
t(t36, A) :- r(new_order_table(o7, [other("a")]), y, A).
t(t37, A) :- r(new_order_table(o8, [break(abc)]), y, A).
t(t38, A) :- r(new_order_table(o9, [eq(300, 1)]), y, A).
t(t39, A) :- r(new_order_table(o10, notalist), y, A).
t(t40, A) :- r((new_order_table(o11, [ignore("-")]), compare_strings(o11, "a-b", "ab-", R)), R, A).
t(t41, A) :- r((new_order_table(o12, [break(" ")]), compare_strings(o12, "a   b", "a b c", R)), R, A).
t(t42, A) :- r((new_order_table(o13, [iso_latin_1]), new_order_table(o13, []), order_table_mapping(o13, 201, M)),
               M, A).
t(t43, A) :- r(order_table_mapping(nosuch, 1, M), M, A).
