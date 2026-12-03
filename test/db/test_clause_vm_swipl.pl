% ORIGINAL: the rows of test/db/test_clause_vm_swipl.jl (its predicates are pl-comp.c's '$fetch_vm'/4, '$vmi_property'/2 and '$clause_term_position'/3).
% test/db/test_clause_vm_swipl.pl - CLAUSEVM's rows. Each `tN(R)` is one row; test_clause_vm_swipl.out holds swipl's answers
% (`ok`, then one line per row: its name and every solution), as the test's driver prints them. A row lists the VM instructions of one
% clause (PC-Instruction, following NextPC), the properties of one instruction, or the term positions of every instruction boundary of
% one clause; an error is caught inside the row and answered as err(Formal). NO row runs '$clause_term_position'/3 on a clause with
% setup_call_cleanup/3 or a catch/3 that is not its last goal (the walk of upstream's I_EXIT* arm does not advance there).

err(G, R) :- catch(( G -> R = true ; R = failed ), error(E, _), R = err(E)).

:- dynamic dy1/1, dy2/1.
dy1(a).
dy2(X) :- X = f(Y), g(Y), !, h(X).
s0(a).
s2(X, Y) :- ( X > 1 -> Y = a ; Y = b ).
s3(X) :- \+ X = a, var(X).
s5(X) :- ( X = a ; X = b ), true.
s7(X) :- g(X), h(X).
s9(X) :- \+ \+ X = a.
s11 :- true.
s11 :- fail.
s12("str").
s14(100000000000000000000).
s15(f(a, "x", 1.5)).
s17(X) :- ( X = 1 *-> true ; fail ).
s18(X) :- ( X = 1 -> true ).
s19(X) :- lists:append(X, [], _).
s22(X, Y) :- ( ( X = 1 -> Y = a ; Y = b ) -> true ; fail ).
s23(X, Y) :- ( X = 1 -> ( Y = a ; Y = b ), \+ Y = c, ( Y = d -> true ; true ), ( Y = e -> true ) ).
:- set_prolog_flag(optimise, true).
s20(X, Y) :- Y is X * 2 + 1.
s21(7).
:- set_prolog_flag(optimise, false).
g(_).
h(_).

% every PC-Instruction of a clause, from PC on; bounds/3 is every boundary, the end of the code included
vml(Ref, PC, L) :- ( '$fetch_vm'(Ref, PC, N, I) -> L = [PC-I|T], vml(Ref, N, T) ; L = [] ).
vm(P, L) :- nth_clause(P, 1, Ref), vml(Ref, 0, L).
vm2(P, L) :- nth_clause(P, 2, Ref), vml(Ref, 0, L).
bounds(Ref, PC, [PC|T]) :- ( '$fetch_vm'(Ref, PC, N, _) -> bounds(Ref, N, T) ; T = [] ).
last1([X], X).
last1([_|T], X) :- last1(T, X).
mem(X, [X|_]).
mem(X, [_|T]) :- mem(X, T).

% the supervisor of a predicate, from PC on
vmp(PI, L) :- vmpl(PI, 0, L).
vmpl(PI, PC, L) :- ( '$fetch_vm'(PI, PC, N, I) -> L = [PC-I|T], vmpl(PI, N, T) ; L = [] ).

% the properties of one instruction
vpb(I, R) :- catch(( '$vmi_property'(I, break(B)) -> R = B ; R = failed ), error(E, _), R = err(E)).
vpa(I, R) :- catch(( '$vmi_property'(I, argv(L)) -> R = L ; R = failed ), error(E, _), R = err(E)).
vpi(I, R) :- vpb(I, B), vpa(I, A), R = B-A.

% '$clause_term_position'/3: one PC, and every boundary of a clause
ctp1(Ref, B, R) :- catch(( '$clause_term_position'(Ref, B, L) -> R = L ; R = failed ), error(E, _), R = err(E)).
ctpl([], _, []).
ctpl([B|Bs], Ref, [B-R|T]) :- ctp1(Ref, B, R), ctpl(Bs, Ref, T).
ctpall(P, L) :- nth_clause(P, 1, Ref), bounds(Ref, 0, Bs), ctpl(Bs, Ref, L).

% '$fetch_vm'/4: errors, failures and bound arguments (s7: i_enter, a call, a call, i_exit)
t0(R) :- nth_clause(s7(_), 1, Ref), err('$fetch_vm'(Ref, -1, _, _), R).
t1(R) :- nth_clause(s7(_), 1, Ref), bounds(Ref, 0, Bs), last1(Bs, Len), Len1 is Len + 1, err('$fetch_vm'(Ref, Len1, _, _), R).
t2(R) :- nth_clause(s7(_), 1, Ref), err('$fetch_vm'(Ref, a, _, _), R).
t3(R) :- nth_clause(s7(_), 1, Ref), bounds(Ref, 0, Bs), last1(Bs, Len), err('$fetch_vm'(Ref, Len, _, _), R).
t4(R) :- assertz(er(1), Ref), erase(Ref), err('$fetch_vm'(Ref, 0, _, _), R).
t5(R) :- err('$fetch_vm'(1, 0, _, _), R).
t6(R) :- nth_clause(s7(_), 1, Ref), ( '$fetch_vm'(Ref, 0, N, i_enter) -> R = yes(N) ; R = no ).
t7(R) :- nth_clause(s7(_), 1, Ref), ( '$fetch_vm'(Ref, 0, 99, _) -> R = yes ; R = no ).
t8(R) :- nth_clause(s7(_), 1, Ref), vml(Ref, 0, L), mem(_-i_call(P), L), R = P.

% '$vmi_property'/2
t9(R) :- vpi(i_enter, R).
t10(R) :- vpi(i_exit, R).
t11(R) :- vpi(i_call, R).
t12(R) :- vpi(b_unify_var, R).
t13(R) :- vpi(i_atom, R).
t14(R) :- vpi(i_cut, R).
t15(R) :- vpi(h_atom, R).
t16(R) :- err('$vmi_property'(nosuch_vmi, break(_)), R).
t17(R) :- err('$vmi_property'(i_call, foo(_)), R).

% the instructions of one clause each
t18(R) :- vm(s0(_), R).
t19(R) :- vm(s2(_, _), R).
t20(R) :- vm(s7(_), R).
t21(R) :- vm(s11, R).
t22(R) :- vm(dy2(_), R).
t23(R) :- vm(s12(_), R).
t24(R) :- vm(s14(_), R).
t25(R) :- vm(s15(_), R).
t26(R) :- vm(s17(_), R).
t27(R) :- vm(s18(_), R).
t28(R) :- vm(s19(_), R).
t29(R) :- vm(s20(_, _), R).
t30(R) :- vm(s21(_), R).
t31(R) :- vmp(dy1/1, R).

% '$clause_term_position'/3
t32(R) :- ctpall(s0(_), R).
t33(R) :- ctpall(s2(_, _), R).
t34(R) :- ctpall(s3(_), R).
t35(R) :- ctpall(s7(_), R).
t36(R) :- ctpall(s17(_), R).
t37(R) :- ctpall(s18(_), R).
t38(R) :- nth_clause(s7(_), 1, Ref), ctp1(Ref, 1000, R).
t39(R) :- ctp1(_, 0, R).
t40(R) :- ctpall(s22(_, _), R).
t41(R) :- ctpall(s23(_, _), R).
t42(R) :- ctpall(s5(_), R).
t43(R) :- ctpall(s9(_), R).
t44(R) :- ctpall(dy2(_), R).
