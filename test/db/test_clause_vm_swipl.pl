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
% (a compound in the last head argument has no h_pop since 10.1.21: this one is not the last)
s15(f(a, "x", 1.5), b).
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
t25(R) :- vm(s15(_, _), R).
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

% the operands that are no plain integer, atom or name (S13DIVCOMP3): a compiled trie's words, the instructions '$vm_assert'/3 can be given and
% no clause has, and the clauses, closures and C functions of the supervisors. A pointer is answered as ptr, a closure as closure.
:- dynamic va1/0.
sv1(a).
sv2([]).
sv2([_|T]) :- sv2(T).
sv3(1).
:- table sv4/1.
sv4(1).
sup(P, G, R) :- ( catch(G, _, true) -> true ; true ), vmp(P, L), plain(L, R).
plain([], []).
plain([PC-I|T], [PC-J|U]) :- ( compound(I) -> I =.. [N|As], plainargs(As, Bs), J =.. [N|Bs] ; J = I ), plain(T, U).
plainargs([], []).
plainargs([A|As], [B|Bs]) :- plainarg(A, B), plainargs(As, Bs).
plainarg(clause(P), clause(ptr)) :- integer(P), !.
plainarg(_+_, ptr) :- !.
plainarg(P, ptr) :- integer(P), P > 0, !.
plainarg(A, T) :- blob(A, T), T \== text, !.
plainarg(A, A).
tcl(Ref) :- trie_new(T), trie_insert(T, f(a, 7, x, g(_)), v), '$trie_compile'(T, Ref).
vas(Ref) :- '$vm_assert'(va1/0, [i_enter, t_try_smallint(4, 7), t_smallint(-5), t_try_functor(3, f/2), t_functor(g/1),
    t_try_atom(2, ab), t_atom(cd), t_atom(12), l_smallint(0, 9), i_exitfact], Ref).
xrs(Ref, L) :- findall(X, '$xr_member'(Ref, X), L).
xrq(_, [], []).
xrq(Ref, [G|Gs], [A|As]) :- ( '$xr_member'(Ref, G) -> A = yes ; A = no ), xrq(Ref, Gs, As).
t45(R) :- tcl(Ref), vml(Ref, 0, R).
t46(R) :- tcl(Ref), xrs(Ref, R).
t47(R) :- tcl(Ref), xrq(Ref, [f(_, _, _, _), g(_), f(_), a, x, v, zz, 7], R).
t48(R) :- vas(Ref), vml(Ref, 0, R).
t49(R) :- vas(Ref), xrs(Ref, R).
t50(R) :- vas(Ref), xrq(Ref, [f(_, _), g(_), f(_), ab, cd, 12, 7, 9, zz], R).
t51(R) :- sup(sv1/1, sv1(_), R).
t52(R) :- sup(sv2/1, sv2([a]), R).
t53(R) :- wrap_predicate(sv3(_), wn, W, W), sup(sv3/1, sv3(_), R).
t54(R) :- sup(sv4/1, sv4(_), R).
t55(R) :- sup(system:atom_length/2, atom_length(a, _), R).

% instructions the compiler never writes on a 64-bit machine, and code that ends where an argument is expected: the operand, the term
% clause/2 makes of it, and a call with the first or the second argument bound (its index key is read from the i_exit)
:- dynamic va2/0, va3/0, va4/0, va5/0, va6/2.
vac(PI, Is, L-B) :- '$vm_assert'(PI, Is, Ref), vml(Ref, 0, L), clause(_, B, Ref).
t56(R) :- vac(va2/0, [i_enter, b_smallintw(-7), i_call(foo/1), i_exit], R).
t57(R) :- vac(va3/0, [i_enter, b_smallint(1), b_throw, i_exit], R).
t58(R) :- vac(va4/0, [i_enter, a_enter, a_integerw(5), a_integer(6), a_lt, i_exit], R).
t59(R) :- vac(va5/0, [i_enter, b_functor(f/2), b_smallintw(3), b_rfunctor(g/1), b_atom(a), b_pop, i_call(foo/1), i_exit], R).
t60(R) :- mem(_, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]), '$vm_assert'(va6/2, [i_exit], _), fail ; findall(1, va6(a, _), L1), findall(2, va6(_, b), L2), R = L1-L2.
t61(R) :- tcl(Ref), ( clause(H, B, Ref) -> R = H-B ; R = none ).
:- dynamic va7/0, va8/0.
t62(R) :- vac(va7/0, [i_enter, i_catch, i_exitcatch], R).
t63(R) :- vac(va8/0, [i_enter, i_reset, i_exitreset], R).

% a clause with an attributed variable: one that occurs once is no singleton for the compiler of =, ==, var/1 and arithmetic, but is
% written as a void where it is an argument. A row answers, for each clause, its instructions and clause/3's term, or the error.
at(V) :- put_attr(V, zz, 1).
ac(C, R) :- catch(( assertz(C, Ref), vml(Ref, 0, L), clause(H, B, Ref), R = L-(H :- B) ), error(E, Cx), ( ctx(Cx, M), R = err(E, M) )).
ctx(context(_, M), M1) :- nonvar(M), !, M1 = M.
ctx(_, none).
acs([], []).
acs([C|Cs], [R|Rs]) :- ac(C, R), acs(Cs, Rs).
opt(G) :- set_prolog_flag(optimise, true), call(G), set_prolog_flag(optimise, false).
t64(R) :- at(A), at(B), at(C), at(D), at(E), at(F), at(G), at(H),
    acs([(av1 :- X = A, g(X)), (av2 :- B = a, true), (av3 :- a = C, true), (av4 :- D = E, true), (av5 :- _ = F, true), (av6 :- G = G, true),
         (av7(Y) :- Y = H, true)], R).
t65(R) :- at(A), at(B), at(C), at(D), at(E), at(F),
    acs([?=>(aw1(X1), X1 = A), ?=>(aw2(X2), (X2 = B, g(B))), ?=>(aw3(X3), (X3 = C, X3 = b)), ?=>(aw4(X4), (D = X4, true)),
         ?=>(aw5(X5, Z5), (X5 = E, Z5 = E)), ?=>(aw6(X6, F), (X6 = F, true)), ?=>(aw7(X7), (X7 = _, true))], R).
t66(R) :- at(A), at(B), at(C), at(D), at(E), at(F),
    opt(acs([(ax1 :- var(A), true), (ax2 :- nonvar(B), true), (ax3 :- atomic(C), true), (ax4(X) :- X == D, true), (ax5(X) :- X \== E, true),
             (ax6(X) :- F is X+1, true), (ax7 :- var(_), true), (ax8(X) :- X == _, true)], R)).
t67(R) :- at(A), at(B), at(C), at(D), at(E),
    opt(acs([(ay1(X) :- X is A+1, true), (ay2(X) :- X is roundtoward(1, B), true), (ay3(X) :- X is _+1, true),
             (ay4(X) :- X is roundtoward(1, _), true), (ay5(X) :- X is C+1, g(C)), (ay6(X) :- g(D), X is D+1),
             (ay7(X) :- X =:= E, true), (ay8(X) :- X is [a, b], true), (ay9(X) :- X is roundtoward(1, foo), true)], R)).

% an erased clause still has term positions; every break-point is met when each is cleared as it is enumerated
t68(R) :- assertz((er1(X) :- g(X), h(X)), Ref), erase(Ref),
    findall(P-A, ( mem(P, [0, 1, 4, 8]), ( catch('$clause_term_position'(Ref, P, L), _, fail) -> A = L ; A = no ) ), R).
cb1(X) :- g(X), h(X), g(X).
setb([], _).
setb([P|Ps], Ref) :- '$break_at'(Ref, P, true), setb(Ps, Ref).
t69(R) :- nth_clause(cb1(_), 1, Ref), findall(P, '$break_pc'(Ref, P, _), Ps), setb(Ps, Ref),
    findall(P, '$current_break'(Ref, P), L0), msort(L0, L1),
    findall(P, ( '$current_break'(C, P), '$break_at'(C, P, false) ), L2), msort(L2, L3), findall(P, '$current_break'(_, P), L4), R = b(L1, L3, L4).

% (a comparison of a variable with a small integer has the integer first: 10.1.21 compiles the other order to one instruction)
% a condition that is only tests and compiled arithmetic is a fast one (c_fastcond, c_fastcut); fc4's `is` is not in that list
:- set_prolog_flag(optimise, true).
fc1(X, Y) :- ( 1 < X -> Y = a ; Y = b ).
fc2(X, Y) :- ( X+1 =:= Y*2 -> true ; Y = b ).
fc3(X) :- ( integer(X), 0 =< X -> true ; fail ).
fc4(X) :- ( Y is X+1, 2 < Y -> true ; fail ).
fc5(X, Y) :- ( 3 > X, 2 >= X, 1 =\= X -> Y = a ; X < pi -> Y = b ; Y = c ).
fc6(A, B, C, D, R) :- ( D > max(C, abs(B)) -> R = A ; R = D ).
fc7(X, M, R) :- ( roundtoward(X/3, M) >= 1, roundtoward(X, to_positive) < 9 -> R = t ; R = e ).
fc8(X, R) :- ( powm(X, 2, 7) =:= 4 -> R = t ; R = e ).
:- set_prolog_flag(optimise, false).
vms([], []).
vms([P|Ps], [L-B|T]) :- nth_clause(P, 1, Ref), vml(Ref, 0, L), clause(P, B, Ref), vms(Ps, T).
fcr(G, V, R) :- catch(( G -> R = V ; R = failed ), error(E, _), R = err(E)).
t70(R) :- vms([fc1(_, _), fc2(_, _), fc3(_), fc4(_), fc5(_, _), fc6(_, _, _, _, _), fc7(_, _, _), fc8(_, _)], R).
t71(R) :- findall(X-[A1, A2, A3, A4, A5, A8], ( mem(X, [0, 1, 2, 3, 5, a, _]), fcr(fc1(X, Y1), Y1, A1), fcr(fc2(X, 1), 1, A2),
        fcr(fc3(X), 1, A3), fcr(fc4(X), 1, A4), fcr(fc5(X, Y5), Y5, A5), fcr(fc8(X, Y8), Y8, A8) ), L1),
    findall(A, ( mem(D, [1, 4, z]), fcr(fc6(x, -2, 3, D, Y), Y, A) ), L2),
    findall(A, ( mem(X-M, [3-to_nearest, 2-to_positive, 9-to_zero]), fcr(fc7(X, M, Y), Y, A) ), L3), R = f(L1, L2, L3).
