% ORIGINAL: LK-ONLY - the program of test_s13brk7_swipl.jl: break-points that the run loop stops at (pl-vmi.c D_BREAK), with the answers
% of prolog:break_hook/7. Each case t_<id>(R) answers res(Offset, Solutions, Hooks). test_s13brk7_swipl.out is swipl's output.
:- dynamic act/1, seen/1.
:- multifile prolog:break_hook/7.
:- dynamic prolog:break_hook/7.
prolog:break_hook(_C,PC,_F,_Ch,G,D,A) :- user:act(A0), !, user:do(A0,PC,G,D,A).
do(a(X),PC,G,D,X) :- assertz(user:seen(PC-G-D)).
do(throw(E),_,_,_,_) :- throw(E).
do(fail,PC,G,D,_) :- assertz(user:seen(PC-G-D)), fail.
q(1). q(2). q(3).
w(_).
yes.
no :- fail.
p1(X) :- q(X), yes.
p2(X) :- q(X), w(X), q(X).
p3(X,R) :- ( X == a -> R = yes ; R = no ).
p8(X) :- q(X).
p9(X,R) :- ( fail -> R = a ; q(X), R = b ).
:- set_prolog_flag(optimise,true).
p4(X,Y) :- X > 2.0, Y is X+1.                  % 2.0: 10.1.21 compiles `X > 2` to one instruction
:- dynamic p5/2.
p5(X,Y) :- Y = f(X), w(Y).
p6(G) :- call(G), yes.
p7(X) :- ( var(X) -> yes ; no ), yes.
layout(C,PC,Name,Off) :-
    '$fetch_vm'(C,PC,N,I),
    ( ( I = Instr ; I = break(Instr) ), functor(Instr,Name,_), Off = PC -> true ; layout(C,N,Name,Off) ).
t(H,Name,Act,Goal,res(O,L,Ss)) :-
    retractall(act(_)), retractall(seen(_)), asserta(act(Act)),
    clause(H,_,C), once(layout(C,0,Name,O)),
    '$break_at'(C,O,true),
    ( catch(findall(Goal,Goal,L0),E,true) -> ( var(E) -> L = L0 ; L = ex(E) ) ; L = failed ),
    retractall(act(_)), findall(S,seen(S),Ss),
    '$break_at'(C,O,false).
% the instruction as '$fetch_vm'/4 shows it with a break-point and after it is cleared
shown(H,Name,I0-I1) :-
    clause(H,_,C), once(layout(C,0,Name,O)),
    '$break_at'(C,O,true), '$fetch_vm'(C,O,_,I0),
    '$break_at'(C,O,false), '$fetch_vm'(C,O,_,I1).
t_enter_continue(R) :- t(p1(_),i_enter,a(continue),p1(_),R).
t_enter_call(R) :- t(p1(_),i_enter,a(call(q(2))),p1(_),R).
t_enter_callfail(R) :- t(p1(_),i_enter,a(call(fail)),p1(_),R).
t_call_continue(R) :- t(p1(_),i_call,a(continue),p1(_),R).
t_call_call(R) :- t(p1(_),i_call,a(call(yes)),p1(_),R).
t_call_callno(R) :- t(p2(_),i_call,a(call(no)),p2(_),R).
t_call_throw(R) :- t(p1(_),i_call,throw(oops),p1(_),R).
t_call_hookfail(R) :- t(p1(_),i_call,fail,p1(_),R).
t_depart_continue(R) :- t(p8(_),i_depart,a(continue),p8(_),R).
t_exit_continue(R) :- t(p1(_),i_exit,a(continue),p1(_),R).
t_beqvc_continue(R) :- t(p3(_,_),b_eq_vc,a(continue),p3(b,_),R).
t_beqvc_callfail(R) :- t(p3(_,_),b_eq_vc,a(call(fail)),p3(a,_),R).
t_beqvc_calltrue(R) :- t(p3(_,_),b_eq_vc,a(call(true)),p3(b,_),R).
t_ivar_continue(R) :- t(p7(_),i_var,a(continue),p7(_),R).
t_ivar_callfail(R) :- t(p7(_),i_var,a(call(fail)),p7(_),R).
t_ifail_continue(R) :- t(p9(_,_),i_fail,a(continue),p9(_,_),R).
t_ifail_calltrue(R) :- t(p9(_,_),i_fail,a(call(true)),p9(_,_),R).
t_icall1_continue(R) :- t(p6(_),i_call1,a(continue),p6(q(_)),R).
t_icall1_call(R) :- t(p6(_),i_call1,a(call(yes)),p6(q(_)),R).
t_agt_continue(R) :- t(p4(_,_),a_gt,a(continue),p4(3,_),R).
t_agt_calltrue(R) :- t(p4(_,_),a_gt,a(call(true)),p4(1,_),R).
t_agt_callfail(R) :- t(p4(_,_),a_gt,a(call(fail)),p4(3,_),R).
t_unifyvar_continue(R) :-
    set_prolog_flag(vmi_builtin,false),
    t(p5(_,_),b_unify_var,a(continue),p5(1,_),R),
    set_prolog_flag(vmi_builtin,true).
t_shown(R) :- shown(p1(_),i_call,R).
