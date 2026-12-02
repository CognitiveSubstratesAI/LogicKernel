% ORIGINAL: the rows of test/db/test_break_pc_swipl.jl (its predicate is pl-comp.c's '$break_pc'/3).
% test/db/test_break_pc_swipl.pl - BREAKPC's rows. Each `tN(R)` is one row; test_break_pc_swipl.out holds swipl 10.1.20's answers
% (`ok`, then one line per row: its name and every solution), as the test's driver prints them. A row lists every
% (StartPC, EndPC) answer of the predicate's first clause; an error is caught inside the row and answered as err(Formal).

err(G, R) :- catch(( G -> R = true ; R = failed ), error(E, _), R = err(E)).

:- dynamic dy1/1, dy2/1.
dy1(a).
dy2(X) :- X = f(Y), g(Y), !, h(X).
s0(a).
s1(X) :- X == a.
s2(X, Y) :- ( X > 1 -> Y = a ; Y = b ).
s3(X) :- \+ X = a, var(X).
s4(X) :- X = 1, Z is X + 1, Z > 0.
s5(X) :- ( X = a ; X = b ), true.
s6(X) :- ( X = a -> true ; X = b -> fail ; true ).
s7(X) :- g(X), h(X).
s8(X, Y) :- Y is X * 2 + 1.
s9(X) :- \+ \+ X = a.
s10(X) :- catch(g(X), _, true).
s11 :- true.
s11 :- fail.
g(_).
h(_).

bp(P, L) :- nth_clause(P, 1, Ref), findall(S-E, '$break_pc'(Ref, S, E), L).
bp2(P, L) :- nth_clause(P, 2, Ref), findall(S-E, '$break_pc'(Ref, S, E), L).

t0(R) :- bp(dy1(_), R).
t1(R) :- bp(dy2(_), R).
t2(R) :- bp(s0(_), R).
t3(R) :- bp(s1(_), R).
t4(R) :- bp(s2(_, _), R).
t5(R) :- bp(s3(_), R).
t6(R) :- bp(s4(_), R).
t7(R) :- bp(s5(_), R).
t8(R) :- bp(s6(_), R).
t9(R) :- bp(s7(_), R).
t10(R) :- bp(s8(_, _), R).
t11(R) :- bp(s9(_), R).
t12(R) :- bp(s10(_), R).
t13(R) :- bp(s11, R).
t14(R) :- bp2(s11, R).
% the answers one by one, in order (the redo path), and a start bound by the caller
t15(R) :- nth_clause(s1(_), 1, Ref), '$break_pc'(Ref, S, E), R = S-E.
t16(R) :- nth_clause(s7(_), 1, Ref), '$break_pc'(Ref, 1, E), R = E.
t17(R) :- nth_clause(s7(_), 1, Ref), '$break_pc'(Ref, S, 1), R = S.
t18(R) :- nth_clause(s7(_), 1, Ref), ( '$break_pc'(Ref, 5, _) -> R = yes ; R = no ).
t19(R) :- nth_clause(s7(_), 1, Ref), findall(S, ( '$break_pc'(Ref, S, _), S > 1 ), R).
% first answer then cut: the cut path
t20(R) :- nth_clause(s7(_), 1, Ref), once('$break_pc'(Ref, S, E)), R = S-E.
% errors and failures
t21(R) :- err('$break_pc'(_, _, _), R).
t22(R) :- err('$break_pc'(foo, _, _), R).
t23(R) :- err('$break_pc'(1, _, _), R).
t24(R) :- assertz(er(1), Ref), erase(Ref), err('$break_pc'(Ref, _, _), R).
t25(R) :- clause(s7(_), _, Ref), err('$break_pc'(Ref, a, _), R).
t26(R) :- nth_clause(s7(_), 1, Ref), err('$break_pc'(Ref, _, a), R).
t27(R) :- assertz(fa(1), Ref), findall(S-E, '$break_pc'(Ref, S, E), R).
t28(R) :- assertz((db(X) :- X = 1, g(X)), Ref), findall(S-E, '$break_pc'(Ref, S, E), R).
t29(R) :- assertz((db2(X) :- X = f(_), X = f(a)), Ref), findall(S-E, '$break_pc'(Ref, S, E), R).
