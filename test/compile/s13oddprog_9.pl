% ORIGINAL: generated programs of test_s13oddprog_9_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, true).
p2640_q(f(X),"ab") :- nonvar(X).
p2640_q(c,1r3).
p2640_q(_,f(a)).
p2640_q(1.0,f(a)).
p2640(C,1r3) :- B = [g(f,f(a))|C], (A is \((A ^ 3)) -> 0 < B ; !).
p2640(C,C) :- once((compare(C, C, g(B,A)))).
sodp_prog(2640, random, [X,Y], p2640(X,Y), [p2640_q/2,p2640/2]).

:- set_prolog_flag(optimise, true).
p2641_e(a,b,5).
p2641_e(a,c,5).
p2641_e(c,a,1).
:- table p2641_t/1, p2641_u/1.
p2641_t(X) :- p2641_e(X,Y,_), tnot(p2641_t(Y)).
p2641_u(a) :- tnot(p2641_u(b)).
p2641_u(b) :- tnot(p2641_u(a)).
p2641_u(c) :- fail.
p2641(X,T) :- member(X,[a,b,c,d]), call_delays(p2641_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2641, tabled, [X,T], p2641(X,T), [p2641_e/3,p2641/2]).

:- set_prolog_flag(optimise, true).
p2642_q(1r3,[x]).
p2642_q("ab","ab").
p2642_q([X|_],1).
p2642_q(123456789012345678901234567890,[x]) :- true.
p2642(A,B) :- (p2642_q(A,B) ; compare(A, B, 1.0)).
p2642(B,B) :- (throw(ball(_)) *-> p2642_q(B,B) ; ((C \== g(b,f(A)) ; !, A = h(1,1.0,[_,_,C|A])), (p2642_q(A,B), B = c))).
p2642(C,C) :- (((true, B is (sqrt(e) div -5)), (! ; !, p2642_q(a,_))), ((float(A) ; !, ground(C)), (!, p2642_q(f(a),B)))).
sodp_prog(2642, random, [X,Y], p2642(X,Y), [p2642_q/2,p2642/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2643_d/1.
p2643_d(0).
p2643_w(0) :- !.
p2643_w(N) :- ( p2643_d(_), retractall(p2643_d(_)), fail ; true ), M is N - 1, p2643_w(M).
p2643(L,M) :- p2643_w(2), findall(Y, p2643_d(Y), L), M = x.
sodp_prog(2643, luv, [L,M], p2643(L,M), [p2643/2]).

:- set_prolog_flag(optimise, false).
p2644_q(g(X,X),[x]).
p2644_q(_,1).
p2644_q(1,[x]).
p2644(C,A) :- p2644_q(C,B).
p2644(f(A),C) :- \+ (!).
p2644([[B,1.0]|A],2) :- (var(C) *-> p2644_q(1,A) ; compare(B, B, h(B,17,a))).
sodp_prog(2644, random, [X,Y], p2644(X,Y), [p2644_q/2,p2644/2]).

:- set_prolog_flag(optimise, false).
p2645_q([x],"ab").
p2645_q(X,1.0) :- var(X).
p2645_q(X,123456789012345678901234567890) :- var(X).
p2645(g([1.0],h(-1,B,17)),[f(B),A|A]) :- (p2645_q(C,C) ; (! ; compare(B, B, f(A)))).
sodp_prog(2645, random, [X,Y], p2645(X,Y), [p2645_q/2,p2645/2]).

:- set_prolog_flag(optimise, true).
p2646_q(_,Y).
p2646_q(f(a),a).
p2646(A,C) :- B = [f,[g(C,C)]|C], (call((p2646_q(_,_))) ; !, (p2646_q(f(a),A) ; C \= f(A))).
p2646(A,C) :- B = f, (throw(oops), (B =:= -5, A = [C,f])).
sodp_prog(2646, random, [X,Y], p2646(X,Y), [p2646_q/2,p2646/2]).

:- set_prolog_flag(optimise, true).
p2647_q(b,[]).
p2647_q(X,[]) :- var(X).
p2647_q(g(a,b),g(a,b)).
p2647_q(f(b),1.0) :- !.
p2647(f(f('A b')),A) :- A = h(A,B,C), ignore(((p2647_q(_,B) ; p2647_q(a,C)))).
p2647(B,a) :- (var(B), p2647_q(A,C)).
p2647(A,A) :- (fail, compare(B, C, a)).
sodp_prog(2647, random, [X,Y], p2647(X,Y), [p2647_q/2,p2647/2]).

:- set_prolog_flag(optimise, true).
p2648(0,A,B,R) :- msb(sign(-5)) =< 7, R is min(integer(A),((pi rem [1]) ^ 0)).
p2648(1,A,B,R) :- C = 2.5, D is C + 1, R is (msb(1) ** -1), R2 = D.
p2648(2,A,B,R) :- 1 =:= B, R is 7.
p2648(3,A,B,R) :- catch(R is ((-5 ^ -1) >> sign((0 mod 1))), error(E,C), R = caught(E,C)).
sodp_prog(2648, arith, [N,R], p2648(N,1,0.0,R), [p2648/4]).

:- set_prolog_flag(optimise, false).
p2649_q(b,f(b)).
p2649_q(2,[x]).
p2649(C,C) :- C = -7r5, ((min(A,random_float_x) =:= min(2.5,B), C == f([])) ; (C = 0, A = 1r3)).
p2649(A,B) :- (B > (1 * A), A = f(g(B,A))).
sodp_prog(2649, random, [X,Y], p2649(X,Y), [p2649_q/2,p2649/2]).

:- set_prolog_flag(optimise, true).
p2650_e(b,a,3).
p2650_e(b,b,3).
p2650_e(c,b,3).
p2650_e(c,c,1).
:- table p2650_t(+,+,max).
p2650_t(X,Y,D) :- p2650_e(X,Y,D).
p2650(L) :- findall(X-Y-D, p2650_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2650, tabled, [L], p2650(L), [p2650_e/3,p2650/1]).

:- set_prolog_flag(optimise, true).
p2651_q([X|_],b).
p2651_q(g(X,X),[x]).
p2651_q(b,c).
p2651_q(c,b).
p2651_q(X,1.0) :- var(X).
p2651(h(a,b,c),[a,b|T],0).
p2651(f(X),f(a),1) :- !.
p2651(f(b),[],2).
sodp_prog(2651, index, [K,V,I,Z], p2651(K,f(Z),I), [p2651_q/2,p2651/3]).

:- set_prolog_flag(optimise, true).
p2652_q("ab",[x]).
p2652_q(X,f(a)) :- var(X).
p2652_q(_,Y).
p2652(g(X,b),b,0) :- !.
p2652(a,"ab",1) :- !.
sodp_prog(2652, index, [K,V,I,Z], p2652(b,f(a),I), [p2652_q/2,p2652/3]).

:- set_prolog_flag(optimise, true).
p2653_q(1r3,1).
p2653_q(1r3,[x]).
p2653_q([x],"ab").
p2653_q(g(X,X),f(b)).
p2653(f(h(C,-1,1.0)),A) :- C = [123456789012345678901234567890,B,[f('A b'),[]]|C], throw(ball(C)).
sodp_prog(2653, random, [X,Y], p2653(X,Y), [p2653_q/2,p2653/2]).

:- set_prolog_flag(optimise, false).
p2654_q(X,_) :- var(X).
p2654_q(X,123456789012345678901234567890) :- nonvar(X).
p2654(g(B,A),A) :- p2654_q(C,_).
p2654(B,123456789012345678901234567890) :- throw(oops).
p2654(B,[B,f(C),A]) :- \+ ((p2654_q(B,B) ; (float(A), true))).
sodp_prog(2654, random, [X,Y], p2654(X,Y), [p2654_q/2,p2654/2]).

:- set_prolog_flag(optimise, false).
p2655_q("ab",2).
p2655_q(123456789012345678901234567890,f(f(c))).
p2655_q(123456789012345678901234567890,2).
p2655([],h("",B,A)) :- (call(;, p2655_q(B,_), true), (A == [], string(A))).
p2655(C,f(g(1.5,_))) :- \+ (B is A).
sodp_prog(2655, random, [X,Y], p2655(X,Y), [p2655_q/2,p2655/2]).

:- set_prolog_flag(optimise, false).
p2656_q(f(f(c)),g(a,b)) :- !.
p2656_q(f(a),2).
p2656_q([],1.0) :- !.
p2656_q(a,f(f(c))).
p2656(f(a),f(X),0) :- true.
p2656(h(_,_,d),X,1) :- p2656_q(a,_).
p2656(f(b),g(a,X),2) :- p2656_q(a,_).
p2656(X,g(a,X),3).
p2656(1,g(X,b),4) :- true.
sodp_prog(2656, index, [K,V,I,Z], p2656(g(a,Z),V,I), [p2656_q/2,p2656/3]).

:- set_prolog_flag(optimise, false).
p2657_e(a,a,2).
p2657_e(a,b,4).
p2657_e(d,a,2).
:- table p2657_t/2 as subsumptive.
p2657_t(X,Y) :- p2657_e(X,Y,_).
p2657_t(X,Y) :- p2657_e(X,Z,_), p2657_t(Z,Y).
p2657(L,M) :- findall(x, p2657_t(_,_), L), findall(Y, p2657_t(Y,Y), M0), sort(M0, M).
sodp_prog(2657, tabled, [L,M], p2657(L,M), [p2657_e/3,p2657/2]).

:- set_prolog_flag(optimise, false).
p2658_q(_,2) :- true.
p2658_q(f(X),"ab") :- !.
p2658_q(X,123456789012345678901234567890) :- nonvar(X).
p2658_t(A,B) :- throw(f(A,B,_)).
p2658_t(A,B) :- p2658_q(A,B), call(A).
p2658(X,Y,E,C,L,Z) :- catch(catch(p2658_t(X,Y), ball(E), throw(again(x))), again(Z), true).
sodp_prog(2658, exc, [X,Y,E,C,L,Z], p2658(X,Y,E,C,L,Z), [p2658_q/2,p2658/6,p2658_t/2]).

:- set_prolog_flag(optimise, false).
p2659_q(_,f(b)).
p2659_q(1.0,f(b)) :- true.
p2659_q([X|_],g(a,b)).
p2659_q(c,123456789012345678901234567890) :- fail.
p2659(g(g(B,B),g(-7r5,-9223372036854775808)),A) :- A = g(h(h(a,c,B),f(A),0),f(B)), (p2659_q(A,A), A is A).
sodp_prog(2659, random, [X,Y], p2659(X,Y), [p2659_q/2,p2659/2]).

:- set_prolog_flag(optimise, true).
p2660_e(a,b,1).
p2660_e(c,c,3).
p2660_e(c,d,3).
p2660_e(d,b,4).
:- table p2660_t/2.
p2660_t(X,X) :- p2660_e(X,_,_).
p2660_t(X,Y) :- p2660_t(X,Z), p2660_e(Z,Y,_).
p2660(L) :- findall(X-Y, (p2660_t(X,Y)), L0), sort(L0, L).
p2660_c(X,Y) :- p2660_t(a,Y).
sodp_prog(2660, tabled, [L,M], (p2660(L), findall(X-Y, p2660_c(X,Y), M0), sort(M0,M)), [p2660_e/3,p2660/1]).

:- set_prolog_flag(optimise, false).
p2661_e(a,b,2).
p2661_e(a,d,4).
p2661_e(b,a,2).
p2661_e(b,b,4).
p2661_e(b,c,4).
p2661_e(d,d,2).
:- table p2661_t/1, p2661_u/1.
p2661_t(X) :- p2661_e(X,Y,_), tnot(p2661_t(Y)).
p2661_u(X) :- member(X,[a,b]), tnot(p2661_u(X)).
p2661(X,T) :- member(X,[a,b,c,d]), call_delays(p2661_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2661, tabled, [X,T], p2661(X,T), [p2661_e/3,p2661/2]).

:- set_prolog_flag(optimise, false).
p2662_e(a,a,1).
p2662_e(b,a,4).
:- table p2662_t/2.
p2662_t(X,Y) :- p2662_e(X,Y,_).
p2662_t(X,Y) :- p2662_e(X,Z,_), p2662_t(Z,Y).
p2662(L) :- findall(X-Y, (p2662_t(X,Y)), L0), sort(L0, L).
p2662_c(X,Y) :- p2662_t(X,X).
sodp_prog(2662, tabled, [L,M], (p2662(L), findall(X-Y, p2662_c(X,Y), M0), sort(M0,M)), [p2662_e/3,p2662/1]).

:- set_prolog_flag(optimise, false).
p2663_q(_,2).
p2663_q("ab",1r3).
p2663([1.5,f(c),A],C) :- (\+ (p2663_q(_,_)), catch((C \=@= "ab"), _, (A is ((2 ** 3) ** 10)))).
sodp_prog(2663, random, [X,Y], p2663(X,Y), [p2663_q/2,p2663/2]).

:- set_prolog_flag(optimise, true).
p2664_q(c,f(a)).
p2664_q(1r3,1r3).
p2664_q(X,"ab") :- var(X).
p2664_q(X,"ab") :- var(X).
p2664(a,1r3,0).
p2664(h(a,b,c),f(X),1) :- p2664_q(a,_).
p2664(h(_,_,d),b,2).
p2664(f(b),123456789012345678901234567890,3).
p2664(a,h(a,b,c),4) :- true.
sodp_prog(2664, index, [K,V,I,Z], p2664(f(Z),1.0,I), [p2664_q/2,p2664/3]).

:- set_prolog_flag(optimise, false).
p2665_q(c,f(a)).
p2665_q([x],2) :- fail.
p2665_q(f(X),f(b)).
p2665_q([],1).
p2665(B,B) :- (\+ (throw(A)), p2665_q(B,_)).
p2665(17,B) :- (p2665_q(1,A) *-> B \== g([],[C,"",1|C]) ; p2665_q(C,C)).
sodp_prog(2665, random, [X,Y], p2665(X,Y), [p2665_q/2,p2665/2]).

:- set_prolog_flag(optimise, true).
p2666_q(c,[x]) :- !.
p2666_q(2,g(a,b)).
p2666([],f([-9223372036854775808])) :- (p2666_q(1,_) *-> true ; p2666_q(A,C)).
sodp_prog(2666, random, [X,Y], p2666(X,Y), [p2666_q/2,p2666/2]).

:- set_prolog_flag(optimise, true).
p2667_q(123456789012345678901234567890,f(b)).
p2667_q(123456789012345678901234567890,1).
p2667([A,f(C),f(B)],C) :- catch((p2667_q(1,_)), error(E,_), (!)).
p2667(C,g(h(A,B,2),C)) :- B = [h([B,B,A|A],f(f),g(A,"ab"))], (p2667_q(A,_), (p2667_q(B,C), !)).
sodp_prog(2667, random, [X,Y], p2667(X,Y), [p2667_q/2,p2667/2]).

:- set_prolog_flag(optimise, true).
p2668_q(123456789012345678901234567890,[x]).
p2668_q(f(b),2).
p2668(A,B) :- A = -9223372036854775808, ((p2668_q(f(a),C), p2668_q(_,C)) -> (p2668_q(C,B) ; !, C = B) ; (p2668_q(a,_), p2668_q(B,A))).
p2668(B,B) :- B = g(f(g([],2)),g(f(1r3),[C,B|C])), (B is (7 << 0), A \= B).
sodp_prog(2668, random, [X,Y], p2668(X,Y), [p2668_q/2,p2668/2]).

:- set_prolog_flag(optimise, false).
p2669_q([X|_],b).
p2669_q(f(b),"ab") :- true.
p2669_q(f(b),g(a,b)) :- true.
p2669_q(2,123456789012345678901234567890).
p2669(g(a,X),_,0).
p2669(X,g(a,X),1).
p2669(f(f(X)),[a,b|T],2) :- p2669_q(a,_).
p2669(f(a),X,3).
p2669(f(f(X)),[a,b|T],4).
sodp_prog(2669, index, [K,V,I,Z], p2669(1,V,I), [p2669_q/2,p2669/3]).

:- set_prolog_flag(optimise, false).
p2670_q(X,2) :- nonvar(X).
p2670_q(g(X,X),1.0) :- true.
p2670_q([x],[]) :- true.
p2670(A,[_,f([]),f(123456789012345678901234567890)]) :- ((findall(C, (true), L) -> (A = f(f(-1)) -> ! ; A @< A) ; findall(C, (B @> 1r3), A)) ; (p2670_q(B,_), ((-5 /\ 3) < (random_float_x mod 1r3) -> true ; p2670_q(C,B)))).
p2670(C,C) :- catch(((p2670_q(B,B) -> p2670_q(_,B))), E, ((C = c -> p2670_q(a,_)))).
p2670(C,B) :- A = f(b), ((catch((B =:= 2), ball(E), (A @< f(-0.0))) -> call((compare(A, B, g(-0.0,A))))) ; (p2670_q(C,B) *-> (p2670_q(A,C) -> B = g(B,g(A,-0.0)) ; p2670_q(C,C)) ; (true, C @> f([-0.0|C])))).
sodp_prog(2670, random, [X,Y], p2670(X,Y), [p2670_q/2,p2670/2]).

:- set_prolog_flag(optimise, true).
p2671(X,Y,C) :- !, X = 123456789012345678901234567890, X = f(-0.0).
p2671(X,Y,f(-7r5)) :- X = f(f(1.0)), A = f(f(A)), A = B.
sodp_prog(2671, head, [f(U),g(U,W),Z,U,W], p2671(f(U),g(U,W),Z), [p2671/3]).

:- set_prolog_flag(optimise, true).
p2672_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2672_w(_) :- shift(end).
p2672_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p2672_h(K, O) ; Out = [B|O], p2672_h(K, O) ).
p2672(O,Os,E,B) :- p2672_h(p2672_w([1,2,3]), O).
sodp_prog(2672, shift, [O,Os,E,B], p2672(O,Os,E,B), [p2672/4,p2672_w/1,p2672_h/2]).

:- set_prolog_flag(optimise, false).
p2673_q(1.0,1).
p2673_q(1r3,[x]).
p2673_q(1,f(f(c))) :- fail.
p2673(A,[f(0),f(C)]) :- C = [C,h(-0.0,[],h(C,B,-0.0))], (call((p2673_q(B,B))), p2673_q(B,B)).
sodp_prog(2673, random, [X,Y], p2673(X,Y), [p2673_q/2,p2673/2]).

:- set_prolog_flag(optimise, true).
p2674_q(1r3,Y).
p2674_q(f(X),"ab") :- nonvar(X).
p2674_q(f(X),Y).
p2674(f(f([])),B) :- (A is (0 * max(A,B)), p2674_q(A,C)).
p2674(A,[h(C,1r3,b)|B]) :- B = h(h(h(1.5,1r3,B),-7r5,C),A,g([_,0],f(1.5))), (((G1 = (p2674_q(B,A), !), call(G1)), (C == g(A,1.0) -> p2674_q(A,B) ; is_list(B))) ; !, ((true -> p2674_q(A,B) ; p2674_q(f(a),C)), (p2674_q(A,_) ; !, rational(A)))).
sodp_prog(2674, random, [X,Y], p2674(X,Y), [p2674_q/2,p2674/2]).

:- set_prolog_flag(optimise, true).
p2675_q([],[]).
p2675_q(X,a) :- var(X).
p2675(A,A) :- catch(((p2675_q(1,B), true)), error(E,_), ((fail ; !))).
p2675(-9223372036854775808,[f,g(C,A),f(0)]) :- findall(B, ((forall(p2675_q(C,B), (true)) *-> (A = -1 -> p2675_q(A,A)) ; \+ (B =@= B))), A).
p2675(A,A) :- ((p2675_q(B,B) -> (C \== 1r3 -> A is (0 ** 10))) ; !, call(;, p2675_q(B,_), true)).
sodp_prog(2675, random, [X,Y], p2675(X,Y), [p2675_q/2,p2675/2]).

:- set_prolog_flag(optimise, true).
p2676_q(f(X),[x]) :- nonvar(X).
p2676_q(g(a,b),b).
p2676_q(f(b),[x]).
p2676_q(a,1) :- fail.
p2676(C,C) :- (p2676_q(A,B), p2676_q(C,C)).
sodp_prog(2676, random, [X,Y], p2676(X,Y), [p2676_q/2,p2676/2]).

:- set_prolog_flag(optimise, true).
p2677_e(a,a,4).
p2677_e(a,b,2).
p2677_e(b,a,3).
:- table p2677_t/2 as subsumptive.
p2677_t(X,Y) :- p2677_e(X,Y,_).
p2677_t(X,Y) :- p2677_e(X,Z,_), p2677_t(Z,Y).
p2677(L,M) :- findall(x, p2677_t(_,b), L), findall(Y, p2677_t(a,Y), M0), sort(M0, M).
sodp_prog(2677, tabled, [L,M], p2677(L,M), [p2677_e/3,p2677/2]).

:- set_prolog_flag(optimise, false).
p2678_q(b,123456789012345678901234567890).
p2678_q(g(X,X),Y).
p2678(A,C) :- throw(oops).
p2678(B,A) :- (once(((number(A) ; B = f([A|B])))) ; ((B = h(f(C),f(1),[A,"",A|A]) ; true) -> catch((B is ((7 // C) // 7)), _, (p2678_q(_,C))) ; (A = f(g(A,c)) ; A is A))).
sodp_prog(2678, random, [X,Y], p2678(X,Y), [p2678_q/2,p2678/2]).

:- set_prolog_flag(optimise, true).
p2679_q(f(b),f(b)).
p2679_q([x],1).
p2679_q("ab",2).
p2679_t(A,B) :- atom_codes(A, B).
p2679_t(A,B) :- true, A is B + a.
p2679(X,Y,E,C,L,Z) :- catch(p2679_t(X,Y), nomatch, true).
sodp_prog(2679, exc, [X,Y,E,C,L,Z], p2679(X,Y,E,C,L,Z), [p2679_q/2,p2679/6,p2679_t/2]).

:- set_prolog_flag(optimise, false).
p2680(X,Y,C) :- X = [h(B,123456789012345678901234567890,A),f(C),f|B].
p2680(X,Y,C) :- B is (B ^ 10), A = [], A = f(f(B)).
sodp_prog(2680, head, [[U|W],Y,Z,U,W], p2680([U|W],Y,Z), [p2680/3]).

:- set_prolog_flag(optimise, false).
p2681(0,A,B,R) :- R is (7 + A).
p2681(1,A,B,R) :- catch(R is integer(1), error(E,C), R = caught(E,C)).
p2681(2,A,B,R) :- C = A, D is C + 1, R is (-(100000000000000000000) ^ -1), R2 = D.
p2681(3,A,B,R) :- A =< 2, R is min(((1 // a) div (A + 0)),A).
sodp_prog(2681, arith, [N,R], p2681(N,3,0,R), [p2681/4]).

:- set_prolog_flag(optimise, true).
p2682_e(a,a,2).
p2682_e(b,a,5).
p2682_e(b,d,2).
p2682_e(d,a,1).
p2682_e(d,c,5).
:- table p2682_t/2 as subsumptive.
p2682_t(X,Y) :- p2682_e(X,Y,_).
p2682_t(X,Y) :- p2682_e(X,Z,_), p2682_t(Z,Y).
p2682(L,M) :- findall(x, p2682_t(a,_), L), findall(Y, p2682_t(b,Y), M0), sort(M0, M).
sodp_prog(2682, tabled, [L,M], p2682(L,M), [p2682_e/3,p2682/2]).

:- set_prolog_flag(optimise, true).
p2683_q(1,_).
p2683_q("ab",1r3).
p2683_q(1.0,1).
p2683_q(X,f(a)) :- var(X).
p2683(B,[h(C,[],1.0)|C]) :- findall(B, (((B is ((C * 0) - (A ** 10)) ; -(7) > B) ; !, (p2683_q(a,C) ; compare(C, C, A)))), L).
p2683(f(C),h(A,C,g(C,B))) :- (p2683_q(A,_) ; p2683_q(C,C)).
sodp_prog(2683, random, [X,Y], p2683(X,Y), [p2683_q/2,p2683/2]).

:- set_prolog_flag(optimise, true).
p2684_q(X,f(a)) :- var(X).
p2684_q(f(a),[]).
p2684_q(g(X,X),b) :- var(X).
p2684(A,[A,-9223372036854775808|B]) :- B = C, \+ ((true -> p2684_q(C,_) ; B is B)).
p2684(h(_,g(C,A),h(B,2,A)),_) :- B = f(c), (integer(C), C \== 2).
sodp_prog(2684, random, [X,Y], p2684(X,Y), [p2684_q/2,p2684/2]).

:- set_prolog_flag(optimise, true).
p2685_q(f(a),f(a)).
p2685_q(g(a,b),c).
p2685_q(1,c).
p2685(C,f(-7r5)) :- catch((p2685_q(C,A)), error(E,_), (p2685_q(C,B))).
p2685(A,f(h(1.5,B,1.0))) :- catch((p2685_q(B,A)), E, (((A + 3) >= "a" *-> (2 * 2) =\= (C ** 0) ; compare(A, A, b)))).
p2685(B,g(f(-1),C)) :- (((C >= (2.5 >> a) -> ! ; B = 0), p2685_q(C,C)) -> (findall(C, (B = []), B), catch((7 > 7), _, (!))) ; ((! ; A = c) -> catch((B = f(a)), error(E,_), (p2685_q(_,A))) ; p2685_q(C,B))).
sodp_prog(2685, random, [X,Y], p2685(X,Y), [p2685_q/2,p2685/2]).

:- set_prolog_flag(optimise, false).
p2686_q(b,[x]).
p2686_q(X,1.0) :- var(X).
p2686(f([-0.0,'A b',A]),f(B)) :- C = [], (p2686_q(A,C) *-> ground(A) ; A = f(h(C,-7r5,C))).
p2686(B,A) :- throw(B).
p2686(f(h(1.5,C,B)),C) :- ((p2686_q(A,A) ; !, throw(ball(_))), (call((fail ; !, p2686_q(A,C))), (p2686_q(C,C) -> fail ; 100 > (A div A)))).
sodp_prog(2686, random, [X,Y], p2686(X,Y), [p2686_q/2,p2686/2]).

:- set_prolog_flag(optimise, false).
p2687_q("ab",[x]).
p2687_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), !, fail), fail.
p2687_i(last,_,_,_,_).
p2687(X,S,C,Ex,Z,L,B) :- catch((p2687_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(2687, cleanup, [X,S,C,Ex,Z,L,B], p2687(X,S,C,Ex,Z,L,B), [p2687_q/2,p2687/7,p2687_i/5]).

:- set_prolog_flag(optimise, true).
p2688(0,A,B,R) :- C = float(100), D is C + 1, R is A, R2 = D.
p2688(1,A,B,R) :- C = a, D is C + 1, R is cot(A), R2 = D.
p2688(2,A,B,R) :- catch(R is min(((7 ** 2) ^ 0),2.5), error(E,C), R = caught(E,C)).
p2688(3,A,B,R) :- ( R is 2.5 -> true ; R = no ).
sodp_prog(2688, arith, [N,R], p2688(N,_,0,R), [p2688/4]).

:- set_prolog_flag(optimise, true).
p2689_e(a,d,3).
p2689_e(c,a,1).
p2689_e(c,c,3).
p2689_e(c,d,2).
:- table p2689_t(+,+,+).
p2689_t(X,Y,D) :- p2689_e(X,Y,D).
p2689(L) :- findall(X-Y-D, p2689_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2689, tabled, [L], p2689(L), [p2689_e/3,p2689/1]).

:- set_prolog_flag(optimise, false).
p2690_e(a,a,2).
p2690_e(a,b,5).
p2690_e(b,c,1).
p2690_e(c,a,3).
p2690_e(c,b,3).
:- table p2690_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p2690_t(X,Y,D) :- p2690_e(X,Y,D).
p2690_t(X,Y,D) :- p2690_t(X,Z,D1), p2690_e(Z,Y,D2), D is D1+D2.
p2690(L) :- findall(X-Y-D, p2690_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2690, tabled, [L], p2690(L), [p2690_e/3,p2690/1]).

:- set_prolog_flag(optimise, false).
p2691(0,A,B,R) :- R is 100.
p2691(1,A,B,R) :- B > ((random_float_x * B) /\ (nan mod A)), R is A.
p2691(2,A,B,R) :- ((a mod 7) ^ 3) > (A >> 100), R is a.
p2691(3,A,B,R) :- succ_x((1 - 0)) =< min(max(2.5,2.5),float(A)), R is float((truncate(3) - 1)).
sodp_prog(2691, arith, [N,R], p2691(N,-7,2,R), [p2691/4]).

:- set_prolog_flag(optimise, false).
p2692_q(f(b),c).
p2692_q(a,2).
p2692_q(123456789012345678901234567890,c).
p2692(A,h([_,0],f(B),g(_,A))) :- ((true -> ! ; true), catch((p2692_q(B,A)), error(E,_), (p2692_q(_,_)))).
sodp_prog(2692, random, [X,Y], p2692(X,Y), [p2692_q/2,p2692/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2693_d/1.
p2693_d(0).
p2693_d(1).
p2693_d(2).
p2693_d(3).
p2693(L,M) :- findall(R-X, (clause(p2693_d(X), true, R0), assertz(p2693_d(9)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2693_d(Y), M).
sodp_prog(2693, luv, [L,M], p2693(L,M), [p2693/2]).

:- set_prolog_flag(optimise, false).
p2694_q(a,123456789012345678901234567890) :- true.
p2694_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, throw(ball(x)), !), throw(after).
p2694_i(last,_,_,_,_).
p2694(X,S,C,Ex,Z,L,B) :- catch((p2694_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2694, cleanup, [X,S,C,Ex,Z,L,B], p2694(X,S,C,Ex,Z,L,B), [p2694_q/2,p2694/7,p2694_i/5]).

:- set_prolog_flag(optimise, false).
p2695(X,Y,A) :- A = f(h(A,-0.0,C)), Y = f(B).
p2695(X,Y,B) :- Y = g(_,[C,C]), Y = [f(b),[_,a]], X = [[B|A]|C].
p2695(X,Y,C) :- X = f(h(f,A,[])), compare(B, B, g(-9223372036854775808,f)), A = h(g(1,1.0),g(_,-0.0),[A,A]).
sodp_prog(2695, head, [[U|W],g(U,W),Z,U,W], p2695([U|W],g(U,W),Z), [p2695/3]).

:- set_prolog_flag(optimise, false).
p2696_e(a,a,4).
p2696_e(a,b,2).
p2696_e(b,b,3).
p2696_e(c,a,1).
p2696_e(c,c,3).
:- table p2696_t/2.
p2696_t(X,X) :- p2696_e(X,_,_).
p2696_t(X,Y) :- p2696_t(X,Z), p2696_e(Z,Y,_).
p2696(L) :- findall(X-Y, (p2696_t(X,Y)), L0), sort(L0, L).
p2696_c(X,Y) :- p2696_t(a,a).
sodp_prog(2696, tabled, [L,M], (p2696(L), findall(X-Y, p2696_c(X,Y), M0), sort(M0,M)), [p2696_e/3,p2696/1]).

:- set_prolog_flag(optimise, true).
p2697_q([],f(b)).
p2697_q(b,a).
p2697_q(b,Y).
p2697([C|C],f(A)) :- p2697_q(B,_).
p2697(B,B) :- call((!)).
p2697(B,B) :- p2697_q(A,B).
sodp_prog(2697, random, [X,Y], p2697(X,Y), [p2697_q/2,p2697/2]).

:- set_prolog_flag(optimise, true).
p2698_q(_,f(b)).
p2698_q("ab",Y).
p2698(f("ab"),B) :- A = g(-1,'A b'), ((var(C) ; !), (p2698_q(a,A) -> compare(A, B, 1r3) ; C is integer(cot("a")))).
p2698(g(b,A),A) :- p2698_q(C,A).
sodp_prog(2698, random, [X,Y], p2698(X,Y), [p2698_q/2,p2698/2]).

:- set_prolog_flag(optimise, true).
p2699_q([X|_],[x]) :- var(X).
p2699_q(1.0,g(a,b)).
p2699_q(X,1) :- nonvar(X).
p2699_t(A,B) :- msort(A, B).
p2699_t(A,B) :- A = 1, A = f(B), throw(A).
p2699(X,Y,E,C,L,Z) :- catch(p2699_t(X,Y), E, true).
sodp_prog(2699, exc, [X,Y,E,C,L,Z], p2699(X,Y,E,C,L,Z), [p2699_q/2,p2699/6,p2699_t/2]).

:- set_prolog_flag(optimise, true).
p2700_e(b,a,3).
p2700_e(b,b,2).
:- table p2700_t/2.
p2700_t(X,Y) :- p2700_e(X,Y,_).
p2700_t(X,Y) :- p2700_t(X,Z), p2700_e(Z,Y,_).
p2700(L) :- findall(X-Y, (p2700_t(X,Y)), L0), sort(L0, L).
p2700_c(X,Y) :- p2700_t(a,a).
sodp_prog(2700, tabled, [L,M], (p2700(L), findall(X-Y, p2700_c(X,Y), M0), sort(M0,M)), [p2700_e/3,p2700/1]).

:- set_prolog_flag(optimise, true).
p2701_q(1.0,f(f(c))) :- !.
p2701_q([X|_],b).
p2701(C,a) :- C = f([f('A b')|B]), (1 < (100000000000000000000 << -1) *-> p2701_q(B,A) ; A \= [h(1.0,_,B),g(C,C),[A]]).
p2701(h(_,1.5,g(B,1.0)),A) :- C = g('A b',C), (p2701_q(C,C), p2701_q(A,B)).
p2701(C,g(B,g(A,0))) :- call((catch((compare(B, C, f(C))), _, (compare(B, C, B))))).
sodp_prog(2701, random, [X,Y], p2701(X,Y), [p2701_q/2,p2701/2]).

:- set_prolog_flag(optimise, true).
p2702(X,Y,f(17)) :- X = [g([],-1),f(A)], X = 123456789012345678901234567890, X = -7r5.
p2702(X,Y,B) :- Y = f(A), A = f(B), A = "".
sodp_prog(2702, head, [f(U),Y,Z,U,W], p2702(f(U),Y,Z), [p2702/3]).

:- set_prolog_flag(optimise, false).
p2703_q([X|_],f(b)).
p2703_q([X|_],1r3).
p2703_q(g(X,X),f(b)).
p2703(f(g(-0.0,-7r5)),f(f(A))) :- catch((catch((B = [h(B,C,B),b,f(C)]), ball(E), (!))), error(E,_), (findall(C, (p2703_q(C,A)), L))).
p2703(f(c),A) :- catch((((p2703_q(_,C), callable(B)) ; (!, (C << 3) =:= (C // A)))), _, (\+ ((true ; B = C)))).
sodp_prog(2703, random, [X,Y], p2703(X,Y), [p2703_q/2,p2703/2]).

:- set_prolog_flag(optimise, false).
p2704_q(g(a,b),b).
p2704_q([],_).
p2704_q(f(b),g(a,b)).
p2704_q(1r3,a).
p2704(A,-0.0) :- (((! -> A is 0) *-> (p2704_q(B,_) ; fail) ; (B is (min(2,1) /\ 1), compound(B))), p2704_q(A,B)).
sodp_prog(2704, random, [X,Y], p2704(X,Y), [p2704_q/2,p2704/2]).

:- set_prolog_flag(optimise, false).
p2705_e(a,a,1).
p2705_e(a,c,5).
p2705_e(b,b,3).
p2705_e(b,c,4).
p2705_e(c,c,5).
:- table p2705_t(+,+,+).
p2705_t(X,Y,D) :- p2705_e(X,Y,D).
p2705(L) :- findall(X-Y-D, p2705_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2705, tabled, [L], p2705(L), [p2705_e/3,p2705/1]).

:- set_prolog_flag(optimise, false).
p2706_e(b,b,4).
p2706_e(c,a,5).
p2706_e(c,c,5).
:- table p2706_t/2.
p2706_t(X,Y) :- p2706_e(X,Y,_).
p2706_t(X,Y) :- p2706_t(X,Z), p2706_e(Z,Y,_).
p2706(L) :- findall(X-Y, (p2706_t(X,Y)), L0), sort(L0, L).
p2706_c(X,Y) :- p2706_t(X,X).
sodp_prog(2706, tabled, [L,M], (p2706(L), findall(X-Y, p2706_c(X,Y), M0), sort(M0,M)), [p2706_e/3,p2706/1]).

:- set_prolog_flag(optimise, true).
p2707_q(f(b),g(a,b)).
p2707_q(g(a,b),[x]).
p2707_q(c,g(a,b)).
p2707_q([],1).
p2707(A,[C,[f,B,123456789012345678901234567890]]) :- throw(C).
p2707(g(-7r5,0),C) :- (A \== [g(B,C),g(C,A),h(A,2,a)|B], true).
p2707(B,2) :- p2707_q(B,B).
sodp_prog(2707, random, [X,Y], p2707(X,Y), [p2707_q/2,p2707/2]).

:- set_prolog_flag(optimise, true).
p2708_e(b,c,1).
p2708_e(c,a,2).
p2708_e(c,b,4).
:- table p2708_t(+,+,-).
p2708_t(X,Y,D) :- p2708_e(X,Y,D).
p2708_t(X,Y,D) :- p2708_t(X,Z,D1), p2708_e(Z,Y,D2), D is D1+D2.
p2708(L) :- findall(X-Y-D, p2708_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2708, tabled, [L], p2708(L), [p2708_e/3,p2708/1]).

:- set_prolog_flag(optimise, true).
p2709_q(X,123456789012345678901234567890) :- nonvar(X).
p2709_q(f(f(c)),"ab").
p2709_q(1.0,Y) :- fail.
p2709(B,B) :- C = 0, (!, C = f("ab")).
p2709(C,A) :- A = _, catch(((fail, !)), _, (catch((A = [1.5,C|B]), ball(E), (C = 0)))).
sodp_prog(2709, random, [X,Y], p2709(X,Y), [p2709_q/2,p2709/2]).

:- set_prolog_flag(optimise, false).
p2710_q(a,123456789012345678901234567890).
p2710_q(_,[]).
p2710(1.0,K,R), (X == a ; X == b) => (R = 1 ; R = 2).
p2710([],K,R), X == a => true.
sodp_prog(2710, ssu, [f(a),K,R,Z,W], p2710(f(a),K,R), [p2710_q/2,p2710/3]).

:- set_prolog_flag(optimise, false).
p2711_q(f(X),a).
p2711_q(f(f(c)),g(a,b)) :- fail.
p2711(C,C) :- (fail, compare(B, A, B)).
p2711(g([],f(B)),A) :- ((!, true), (p2711_q(C,B), !)).
sodp_prog(2711, random, [X,Y], p2711(X,Y), [p2711_q/2,p2711/2]).

:- set_prolog_flag(optimise, true).
p2712_q(_,2).
p2712_q([],_).
p2712_q(b,2) :- fail.
p2712(-7r5,C) :- (throw(oops), (findall(C, (p2712_q(C,_)), C), (compare(A, B, g(B,C)) -> p2712_q(C,C) ; true))).
sodp_prog(2712, random, [X,Y], p2712(X,Y), [p2712_q/2,p2712/2]).

:- set_prolog_flag(optimise, true).
p2713_q(X,1.0) :- nonvar(X).
p2713_q(1.0,f(f(c))) :- fail.
p2713(B,[C,f(B)|A]) :- (((p2713_q(C,_) -> C == 1.0 ; 100 >= max(max_tagged_integer,0)), p2713_q(B,A)) ; ((p2713_q(C,C) ; !, !), p2713_q(B,_))).
p2713(C,A) :- B = f(A), (findall(C, (!), A), (p2713_q(C,B), A = _)).
sodp_prog(2713, random, [X,Y], p2713(X,Y), [p2713_q/2,p2713/2]).

:- set_prolog_flag(optimise, false).
p2714_q(1,1r3) :- fail.
p2714_q(f(a),123456789012345678901234567890) :- !.
p2714(B,A) :- A = f(g(1r3,-0.0)), call((p2714_q(1,A))).
p2714(A,A) :- catch((3 =\= C), error(E,_), (C = f("ab"))).
p2714(A,[g(2,C)]) :- p2714_q(A,_).
sodp_prog(2714, random, [X,Y], p2714(X,Y), [p2714_q/2,p2714/2]).

:- set_prolog_flag(optimise, true).
p2715_q(f(X),[x]).
p2715_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p2715_q(a,X), fail, fail), X > 1.
p2715_i(last,_,_,_,_).
p2715(X,S,C,Ex,Z,L,B) :- catch((p2715_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(2715, cleanup, [X,S,C,Ex,Z,L,B], p2715(X,S,C,Ex,Z,L,B), [p2715_q/2,p2715/7,p2715_i/5]).

:- set_prolog_flag(optimise, true).
p2716(X,Y,B) :- C = g(h([],f,-9223372036854775808),g(-1,B)), Y = f(g(1,C)).
p2716(X,Y,"ab") :- (100 * B) >= [1], Y = f([1.5|C]).
p2716(X,Y,B) :- X = -0.0, X = -0.0, C = "", A = [h(B,C,c),B].
sodp_prog(2716, head, [[U|W],g(U,W),Z,U,W], p2716([U|W],g(U,W),Z), [p2716/3]).

:- set_prolog_flag(optimise, true).
p2717_q(f(a),c).
p2717_q(c,2) :- fail.
p2717(h(f(A),h("ab",B,'A b'),h(B,C,-1)),A) :- p2717_q(B,B).
sodp_prog(2717, random, [X,Y], p2717(X,Y), [p2717_q/2,p2717/2]).

:- set_prolog_flag(optimise, true).
p2718_q(X,f(f(c))) :- var(X).
p2718_q(g(X,X),f(f(c))).
p2718_q(f(X),a).
p2718([],f(-9223372036854775808)) :- catch((p2718_q(f(a),C)), E, (!)).
p2718(C,A) :- B = f(f(g(1.0,_))), forall(p2718_q(A,C), ((compare(A, A, g(B,A)), !))).
sodp_prog(2718, random, [X,Y], p2718(X,Y), [p2718_q/2,p2718/2]).

:- set_prolog_flag(optimise, true).
p2719_e(a,a,1).
p2719_e(b,a,3).
p2719_e(b,b,2).
:- table p2719_t/2 as subsumptive.
p2719_t(X,Y) :- p2719_e(X,Y,_).
p2719_t(X,Y) :- p2719_e(X,Z,_), p2719_t(Z,Y).
p2719(L,M) :- findall(x, p2719_t(_,_), L), findall(Y, p2719_t(Y,Y), M0), sort(M0, M).
sodp_prog(2719, tabled, [L,M], p2719(L,M), [p2719_e/3,p2719/2]).

:- set_prolog_flag(optimise, true).
p2720_q(f(a),f(b)) :- !.
p2720_q([x],1r3).
p2720_q(123456789012345678901234567890,f(b)) :- true.
p2720(B,g("",B)) :- (catch(((! ; compare(B, C, f(1r3)))), _, ((A = 1.0 ; p2720_q(1,A)))) ; ((B \== h(h(c,B,0),h(B,B,1.0),g(c,A)), !) ; !, \+ (A = C))).
p2720(C,B) :- B = B, ((compare(A, A, A) *-> true ; p2720_q(_,C)), (true, p2720_q(_,_))).
sodp_prog(2720, random, [X,Y], p2720(X,Y), [p2720_q/2,p2720/2]).

:- set_prolog_flag(optimise, false).
p2721_q(123456789012345678901234567890,1).
p2721_q(X,1) :- nonvar(X).
p2721(_,Z,R), (X == a ; X == b) => (R = 1 ; R = 2).
p2721([H|T],_,R), (X == a ; X == b) => R = yes.
p2721(_,a,R), X > 0 => throw(ball(X)).
p2721(g(X,X),Z,R), X = Y => !, R = c.
sodp_prog(2721, ssu, [f(Z),K,R,Z,W], p2721(f(Z),K,R), [p2721_q/2,p2721/3]).

:- set_prolog_flag(optimise, false).
p2722_q("ab","ab").
p2722_q(1.0,2) :- fail.
p2722_q(_,Y).
p2722_q(b,a).
p2722(C,f(_)) :- p2722_q(C,B).
p2722(A,B) :- A = C, (compare(B, A, 1.5) ; !, !).
sodp_prog(2722, random, [X,Y], p2722(X,Y), [p2722_q/2,p2722/2]).

:- set_prolog_flag(optimise, false).
p2723_e(a,c,5).
p2723_e(b,c,1).
:- table p2723_t/1, p2723_u/1.
p2723_t(X) :- p2723_e(X,Y,_), tnot(p2723_t(Y)).
p2723_u(a) :- tnot(p2723_u(b)).
p2723_u(b) :- tnot(p2723_u(a)).
p2723_u(c) :- fail.
p2723(X,T) :- member(X,[a,b,c,d]), call_delays(p2723_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2723, tabled, [X,T], p2723(X,T), [p2723_e/3,p2723/2]).

:- set_prolog_flag(optimise, false).
p2724_q(X,f(a)) :- var(X).
p2724_q([x],123456789012345678901234567890).
p2724_q(X,f(b)) :- var(X).
p2724("",C) :- B = g(B,f([B,B])), (C \=@= f([A,A,""]), p2724_q(a,C)).
p2724(1.5,A) :- call((((p2724_q(B,B), A = f([1.5])), (fail -> p2724_q(1,C))))).
sodp_prog(2724, random, [X,Y], p2724(X,Y), [p2724_q/2,p2724/2]).

:- set_prolog_flag(optimise, false).
p2725_q([x],f(a)).
p2725_q([X|_],Y) :- true.
p2725([f(a),g(0,C),[17,[]]|A],[h("","",1)]) :- (C = C *-> B = f(f(-0.0)) ; C = h([A|C],17,f(C))).
sodp_prog(2725, random, [X,Y], p2725(X,Y), [p2725_q/2,p2725/2]).

:- set_prolog_flag(optimise, true).
p2726_q(g(X,X),1).
p2726_q(f(b),Y).
p2726_q(2,1).
p2726(b,h(f(A),[C,C,1],A)) :- \+ (p2726_q(A,_)).
sodp_prog(2726, random, [X,Y], p2726(X,Y), [p2726_q/2,p2726/2]).

:- set_prolog_flag(optimise, true).
p2727_q([X|_],1r3).
p2727_q([x],123456789012345678901234567890) :- true.
p2727([B,-0.0],g([17,C,a|B],A)) :- ((p2727_q(C,B), callable(B)) -> (p2727_q(a,C) ; !, B is (100 rem ("a" ** 10))) ; call((fail ; !, p2727_q(A,B)))).
p2727(C,B) :- B = a, (ground(C) *-> p2727_q(1,_) ; A @=< f(B)).
p2727(A,B) :- (A = g(B,C) ; !, true).
sodp_prog(2727, random, [X,Y], p2727(X,Y), [p2727_q/2,p2727/2]).

:- set_prolog_flag(optimise, true).
p2728_q(_,1) :- true.
p2728_q(a,a).
p2728(_,K,R), atom(X) => R = f(X,Y).
p2728(1.0,_,R), nonvar(X) => !, R = c.
p2728(f(X),Z,R), X == a => (R = 1 ; R = 2).
p2728(1.0,K,R), p2728_q(X,_) => R = f(X,Y).
sodp_prog(2728, ssu, [a,K,R,Z,W], p2728(a,K,R), [p2728_q/2,p2728/3]).

:- set_prolog_flag(optimise, true).
:- set_prolog_flag(double_quotes, atom).
p2729("ab", X) :- X = "cd".
p2729(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(2729, flags, [A,B], p2729(A,B), [p2729/2]).

:- set_prolog_flag(optimise, true).
p2730(A,B,C) :- catch((b_setval(p2730_k2, g(f(17),123456789012345678901234567890)), nb_delete(p2730_k), b_getval(p2730_k, C)), error(E,_), C = e(E)).
p2730(x,y,z).
sodp_prog(2730, global, [A,B,C], p2730(A,B,C), [p2730/3]).

:- set_prolog_flag(optimise, true).
p2731_e(a,a,2).
p2731_e(a,b,2).
p2731_e(b,a,3).
p2731_e(b,b,4).
:- table p2731_t/2 as subsumptive.
p2731_t(X,Y) :- p2731_e(X,Y,_).
p2731_t(X,Y) :- p2731_e(X,Z,_), p2731_t(Z,Y).
p2731(L,M) :- findall(x, p2731_t(a,_), L), findall(Y, p2731_t(b,Y), M0), sort(M0, M).
sodp_prog(2731, tabled, [L,M], p2731(L,M), [p2731_e/3,p2731/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2732_d/1.
p2732_d(0).
p2732_d(1).
p2732(L,M) :- findall(R-X, (clause(p2732_d(X), true, R0), true, (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2732_d(Y), M).
sodp_prog(2732, luv, [L,M], p2732(L,M), [p2732/2]).

:- set_prolog_flag(optimise, false).
p2733_q(X,c) :- var(X).
p2733_q(_,Y) :- !.
p2733(B,B) :- C = g(C,f([-1,1r3,B|A])), (throw(ball(_)) -> (true, !) ; call((fail ; !, p2733_q(A,A)))).
p2733(1.0,B) :- (catch((call((compare(C, C, C)))), error(E,_), ((! ; p2733_q(B,A)))) -> \+ (call((fail)))).
p2733(A,B) :- B = h(f,[f(A)|C],2), findall(A, (((B = 0, p2733_q(B,_)), (!, !))), A).
sodp_prog(2733, random, [X,Y], p2733(X,Y), [p2733_q/2,p2733/2]).

:- set_prolog_flag(optimise, true).
p2734_q(123456789012345678901234567890,b).
p2734_q(_,1).
p2734_q(1r3,1r3) :- true.
p2734_q("ab",g(a,b)).
p2734(g(C,B),C) :- (((!, atomic(B)) ; !, throw(C)) -> call(',', p2734_q(C,_), !) ; catch((\+ (B = f(f(123456789012345678901234567890)))), ball(E), (call((C is ((B /\ A) * inf)))))).
p2734(g(B,f),"ab") :- B = f(B), (true -> p2734_q(_,C)).
sodp_prog(2734, random, [X,Y], p2734(X,Y), [p2734_q/2,p2734/2]).

:- set_prolog_flag(optimise, true).
p2735_q(2,[x]).
p2735_q(f(f(c)),1.0) :- true.
?=>((p2735(g(X,Y),a,R), integer(X)), (R = f(X,Y))).
?=>((p2735(_,a,R), (X == a ; X == b)), (!, R = c)).
p2735(g(X,X),Z,R), nonvar(X) => R = X.
p2735([H|T],K,R), p2735_q(X,_) => fail.
sodp_prog(2735, qssu, [[1,2],K,R,Z,W], p2735([1,2],K,R), [p2735_q/2,p2735/3]).

:- set_prolog_flag(optimise, true).
p2736_q(123456789012345678901234567890,1.0).
p2736_q(123456789012345678901234567890,f(a)).
p2736(B,A) :- C = B, (findall(C, (p2736_q(C,A)), A) -> (A =@= f(g(B,2)) ; B = []) ; (p2736_q(A,_) ; !, C is truncate(3))).
p2736(A,h(f(-9223372036854775808),f(B),C)) :- B = [], ((p2736_q(C,B), B \== B), throw(ball(A))).
p2736('A b',[f(A),[B,B,2]]) :- ((C = [] -> p2736_q(_,C)), \+ (p2736_q(B,C))).
sodp_prog(2736, random, [X,Y], p2736(X,Y), [p2736_q/2,p2736/2]).

:- set_prolog_flag(optimise, false).
p2737(0,A,B,R) :- R is ((3 // 7) // (B mod ("a" ** 3))).
p2737(1,A,B,R) :- inf =:= min((1r3 xor B),msb(A)), R is -5.
p2737(2,A,B,R) :- 2 =:= (sign(2) - 0), R is (7 - float(float(3))).
p2737(3,A,B,R) :- R is (A div min((A / B),gcd(1,7))), R == R, T is R.
sodp_prog(2737, arith, [N,R], p2737(N,a,0,R), [p2737/4]).

:- set_prolog_flag(optimise, true).
p2738(X,Y,C) :- X = C, A = [], C = g("",A), A = [C,h(0,C,B)], !.
p2738(X,Y,A) :- !, A = 17.
p2738(X,Y,C) :- A = 0, Y = f(B), Y = h(f(A),f("ab"),C), compare(B, C, C).
sodp_prog(2738, head, [[U|W],g(U,W),Z,U,W], p2738([U|W],g(U,W),Z), [p2738/3]).

:- set_prolog_flag(optimise, false).
p2739_q(g(a,b),g(a,b)) :- fail.
p2739_q(f(f(c)),1r3) :- !.
?=>((p2739(a,a,R), X == a), (throw(ball(X)))).
p2739(g(X,X),Z,R), (X == a ; X == b) => p2739_q(X,R).
p2739(_,a,R), atom(X) => R = H-T.
p2739(f(X),K,R), nonvar(X) => throw(ball(X)).
sodp_prog(2739, qssu, ["ab",K,R,Z,W], p2739("ab",K,R), [p2739_q/2,p2739/3]).

:- set_prolog_flag(optimise, false).
p2740_q(123456789012345678901234567890,c).
p2740_q([X|_],123456789012345678901234567890).
p2740(_,K,R), X = Y => (R = 1 ; R = 2).
p2740([H|T],a,R), atom(X) => R = yes.
sodp_prog(2740, ssu, [7,K,R,Z,W], p2740(7,K,R), [p2740_q/2,p2740/3]).

:- set_prolog_flag(optimise, false).
p2741_q(2,[x]).
p2741_q(g(X,X),123456789012345678901234567890) :- var(X).
p2741_q(f(a),c).
p2741(C,A) :- call((findall(C, ((gcd(A,[1]) >= B *-> A is ((7 xor 100) // C) ; B = [1r3,g(C,1r3)])), B))).
p2741(g(g(B,A),A),C) :- (findall(B, (p2741_q(f(a),C)), A) -> (C = f(-0.0) -> ! ; A = -9223372036854775808) ; (A @=< f(f(b)) *-> p2741_q(a,B) ; B is C)).
p2741(h(f(B),[1.5,_],[A|B]),B) :- B = [b,-9223372036854775808,h([B],17,f(C))], ((true, C = f), (p2741_q(a,C) ; compare(A, B, "ab"))).
sodp_prog(2741, random, [X,Y], p2741(X,Y), [p2741_q/2,p2741/2]).

:- set_prolog_flag(optimise, true).
p2742_q(X,123456789012345678901234567890) :- nonvar(X).
p2742_q(a,"ab").
p2742_q(1,1r3).
p2742_q(f(a),1).
p2742([h(B,B,-0.0)],[]) :- A = [g(-9223372036854775808,C),[C,f(1)]], ((! -> !), (p2742_q(B,C), C \== g('A b',g(17,A)))).
sodp_prog(2742, random, [X,Y], p2742(X,Y), [p2742_q/2,p2742/2]).

:- set_prolog_flag(optimise, true).
p2743_q("ab",f(f(c))).
p2743_q(1r3,Y) :- !.
p2743_q(f(X),f(a)) :- true.
p2743("ab",[a,b|T],0) :- true.
p2743(h(a,b,c),[a,b|T],1) :- p2743_q(a,_).
p2743(123456789012345678901234567890,123456789012345678901234567890,2).
p2743(h(a,b,c),[a],3).
sodp_prog(2743, index, [K,V,I,Z], p2743(f(Z),V,I), [p2743_q/2,p2743/3]).

:- set_prolog_flag(optimise, true).
p2744_q(X,c) :- var(X).
p2744_q(c,f(a)).
p2744([H|T],a,R), X > 0 => R = X.
p2744(b,K,R), nonvar(X) => fail.
p2744(f(X),K,R) => throw(ball(X)).
sodp_prog(2744, ssu, [[],K,R,Z,W], p2744([],K,R), [p2744_q/2,p2744/3]).

:- set_prolog_flag(optimise, true).
p2745_q(1r3,g(a,b)) :- fail.
p2745_q([],b).
p2745_q(a,"ab") :- fail.
p2745_q(g(a,b),1r3).
p2745(g(f,B),B) :- (fail -> A = h(h(B,_,B),[B],h(B,_,"")) ; fail).
p2745(f(B),B) :- (abs(C) =\= "a" -> fail ; C = f(g(A,1.5))).
sodp_prog(2745, random, [X,Y], p2745(X,Y), [p2745_q/2,p2745/2]).

:- set_prolog_flag(optimise, true).
p2746_q([X|_],1.0).
p2746_q(123456789012345678901234567890,1r3).
p2746_q(1r3,f(a)) :- true.
p2746_t(A,B) :- undefined_p2746_x.
p2746_t(A,B) :- true, p2746_q(A,B).
p2746(X,Y,E,C,L,Z) :- catch(p2746_t(X,Y), E, true).
sodp_prog(2746, exc, [X,Y,E,C,L,Z], p2746(X,Y,E,C,L,Z), [p2746_q/2,p2746/6,p2746_t/2]).

:- set_prolog_flag(optimise, true).
p2747(0,A,B,R) :- C = (7 >> A), D is C + 1, R is msb(abs((7 // A))), R2 = D.
p2747(1,A,B,R) :- ((2 / 100) mod (100 ** 0)) < 7, R is (2 / gcd(max(-5,7),2)).
sodp_prog(2747, arith, [N,R], p2747(N,2.5,-1,R), [p2747/4]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, atom).
p2748("ab", X) :- X = "cd".
p2748(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(2748, flags, [A,B], p2748(A,B), [p2748/2]).

:- set_prolog_flag(optimise, false).
p2749_q(f(X),f(b)) :- var(X).
p2749_q(_,[x]).
p2749_q(f(X),a).
p2749_q(f(f(c)),"ab").
p2749(h(_,_,d),123456789012345678901234567890,0).
p2749(1r3,f(f(X)),1).
sodp_prog(2749, index, [K,V,I,Z], p2749(h(Z,b,d),1r3,I), [p2749_q/2,p2749/3]).

:- set_prolog_flag(optimise, true).
p2750_q([X|_],Y).
p2750_q(123456789012345678901234567890,Y).
p2750(B,h(g(1.5,-1),B,g(A,C))) :- ignore((compare(C, B, A))).
p2750(C,B) :- A = [g(g(a,-1),B),[-7r5],f(C)], findall(A, ((B = [g([],B),[A,A|A],A], true)), C).
p2750(1,[b]) :- ((\+ (atom(C)) -> (p2750_q(_,_), C = f("")) ; (C is (7 /\ (9223372036854775807 /\ 0)) -> p2750_q(_,B))), p2750_q(B,_)).
sodp_prog(2750, random, [X,Y], p2750(X,Y), [p2750_q/2,p2750/2]).

:- set_prolog_flag(optimise, false).
p2751_q(_,a) :- fail.
p2751_q(1r3,Y).
p2751_q(123456789012345678901234567890,[]) :- true.
p2751(B,g(f([]),C)) :- (((A \=@= g(a,C) *-> p2751_q(C,C) ; B is -5) -> (B is \((100 rem A)), p2751_q(1,A)) ; (p2751_q(_,A), p2751_q(a,C))) -> (findall(C, (p2751_q(f(a),C)), C) -> call(',', p2751_q(B,_), !) ; catch((p2751_q(A,C)), E, (p2751_q(a,_))))).
p2751(A,2) :- C = 'A b', call(',', p2751_q(B,_), !).
p2751(f([C,C,A]),f(f(C))) :- throw(oops).
sodp_prog(2751, random, [X,Y], p2751(X,Y), [p2751_q/2,p2751/2]).

:- set_prolog_flag(optimise, false).
p2752_e(a,a,3).
p2752_e(a,b,1).
p2752_e(b,b,5).
:- table p2752_t/1, p2752_u/1.
p2752_t(X) :- p2752_e(X,Y,_), tnot(p2752_t(Y)).
p2752_u(a) :- tnot(p2752_u(b)).
p2752_u(b) :- tnot(p2752_u(a)).
p2752_u(c) :- undefined.
p2752(X,T) :- member(X,[a,b,c,d]), call_delays(p2752_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2752, tabled, [X,T], p2752(X,T), [p2752_e/3,p2752/2]).

:- set_prolog_flag(optimise, false).
p2753(X,Y,f(C)) :- Y = f(f(B)).
p2753(X,Y,C) :- A = f(f(B)), compare(C, B, g(C,A)), Y = g(g(B,C),f(C)).
sodp_prog(2753, head, [f(-0.0),g(U,W),Z,U,W], p2753(f(-0.0),g(U,W),Z), [p2753/3]).

:- set_prolog_flag(optimise, true).
p2754_q(g(X,X),[]).
p2754_q(f(a),[x]).
p2754(a,f) :- catch(((findall(B, (B = g(f(a),h(2,B,-9223372036854775808))), L) ; p2754_q(A,_))), ball(E), (((3 > 1.5 ; p2754_q(C,B)), (true ; true)))).
sodp_prog(2754, random, [X,Y], p2754(X,Y), [p2754_q/2,p2754/2]).

:- set_prolog_flag(optimise, true).
p2755(X,Y,B) :- (A ** 0) =:= max(100,-5), A = [h(B,B,1r3)], X = g(1r3,h(1.5,A,-9223372036854775808)).
p2755(X,Y,B) :- !, A = b, A is float((A / A)).
p2755(X,Y,C) :- A = [[-7r5,-1],f('A b')], X = f(B), X = C.
sodp_prog(2755, head, [[U|W],g(U,W),Z,U,W], p2755([U|W],g(U,W),Z), [p2755/3]).

:- set_prolog_flag(optimise, true).
p2756(0,A,B,R) :- R is (((B ^ 10) ** 0) div abs(100)).
p2756(1,A,B,R) :- R is A.
sodp_prog(2756, arith, [N,R], p2756(N,2.5,0.0,R), [p2756/4]).

:- set_prolog_flag(optimise, true).
p2757_q(b,"ab") :- !.
p2757_q(a,g(a,b)).
p2757_q(g(X,X),[x]).
p2757_q(X,2) :- var(X).
p2757(f(h(123456789012345678901234567890,B,B)),1) :- (B = g(B,B) ; p2757_q(C,C)).
sodp_prog(2757, random, [X,Y], p2757(X,Y), [p2757_q/2,p2757/2]).

:- set_prolog_flag(optimise, true).
p2758_q("ab",1.0).
p2758_q(f(a),[x]).
p2758_q(2,c).
p2758_t(A,B) :- functor(A, B, 3).
p2758_t(A,B) :- B = x, A = f(B), throw(A).
p2758(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2758_t(X,Y), L), E, true).
sodp_prog(2758, exc, [X,Y,E,C,L,Z], p2758(X,Y,E,C,L,Z), [p2758_q/2,p2758/6,p2758_t/2]).

:- set_prolog_flag(optimise, true).
p2759_q(_,123456789012345678901234567890) :- !.
p2759_q(f(a),"ab").
p2759(C,g(B,f(A))) :- C = g(g(-7r5,1.0),B), (p2759_q(A,C), C @=< f(h(1.0,C,B))).
p2759(A,B) :- (fail -> B = f(1r3) ; C = g([A,C],g(C,1))).
p2759(B,[f(B),h(a,0,_),h(A,B,A)]) :- (A = g(g(B,A),2), B is ((100 << 0) << 2)).
sodp_prog(2759, random, [X,Y], p2759(X,Y), [p2759_q/2,p2759/2]).

:- set_prolog_flag(optimise, true).
p2760(X,Y,f(f(f(B)))) :- B is sign(A), Y = g(f(-0.0),[A,A]), Y = g(C,1r3).
p2760(X,Y,-0.0) :- X = B, X = f(g(b,1r3)), X = f(17).
p2760(X,Y,A) :- C = f(h(B,B,1.0)), A = 17.
sodp_prog(2760, head, [[U|W],g(U,W),Z,U,W], p2760([U|W],g(U,W),Z), [p2760/3]).

:- set_prolog_flag(optimise, true).
p2761_q(a,1.0).
p2761_q(c,f(f(c))).
p2761([[]],[h(B,123456789012345678901234567890,B),f(1)]) :- (A = a ; !, p2761_q(1,A)).
p2761(A,A) :- C = B, throw(oops).
sodp_prog(2761, random, [X,Y], p2761(X,Y), [p2761_q/2,p2761/2]).

:- set_prolog_flag(optimise, false).
p2762_q(c,1r3).
p2762_q(b,"ab").
p2762_q([],2).
p2762(B,f(f)) :- p2762_q(B,_).
sodp_prog(2762, random, [X,Y], p2762(X,Y), [p2762_q/2,p2762/2]).

:- set_prolog_flag(optimise, false).
p2763(A,B,C) :- catch((A = -0.0, b_getval(p2763_k2, B), C = ""), error(E,_), C = e(E)).
p2763(x,y,z).
sodp_prog(2763, global, [A,B,C], p2763(A,B,C), [p2763/3]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, atom).
p2764("ab", X) :- X = "cd".
p2764(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(2764, flags, [A,B], p2764(A,B), [p2764/2]).

:- set_prolog_flag(optimise, false).
p2765_q("ab",c).
p2765_q(1.0,[]).
p2765(C,B) :- C = g(1r3,f(f(C))), p2765_q(B,B).
p2765(B,B) :- B = [g(f(B),b),""], p2765_q(C,B).
p2765(C,[a]) :- (((A = B -> C \=@= A ; true), call((C is max((3 ^ 10),2.5)))), ((p2765_q(a,_), true) -> ((1 * 100) < float(pi) *-> B = f(["ab"]) ; B = 0) ; call((p2765_q(A,_), !)))).
sodp_prog(2765, random, [X,Y], p2765(X,Y), [p2765_q/2,p2765/2]).

:- set_prolog_flag(optimise, true).
p2766_q(g(X,X),b).
p2766_q(1,f(b)) :- fail.
p2766_q(g(X,X),[x]).
p2766_q(f(X),c).
p2766(c,[A,B]) :- C = C, findall(A, ((p2766_q(B,A) -> C is 2.5 ; (-5 rem C) < (2 ** -1))), B).
p2766(123456789012345678901234567890,"ab") :- ((B is 2.5 ; p2766_q(1,_)), (B = 1, ground(A))).
p2766(A,[0|B]) :- (! -> number(A) ; p2766_q(a,_)).
sodp_prog(2766, random, [X,Y], p2766(X,Y), [p2766_q/2,p2766/2]).

:- set_prolog_flag(optimise, false).
p2767_q([X|_],c).
p2767_q(1r3,a).
p2767_q(_,[x]).
p2767_q(c,_).
p2767(123456789012345678901234567890,B) :- (B = f(C) ; nonvar(B)).
sodp_prog(2767, random, [X,Y], p2767(X,Y), [p2767_q/2,p2767/2]).

:- set_prolog_flag(optimise, false).
p2768_q([],1r3) :- fail.
p2768_q([x],1r3).
p2768_q(c,b).
p2768_q(1r3,g(a,b)).
p2768(h(a,b,c),123456789012345678901234567890,0).
p2768(b,b,1).
sodp_prog(2768, index, [K,V,I,Z], p2768(h(Z,b,d),V,I), [p2768_q/2,p2768/3]).

:- set_prolog_flag(optimise, true).
p2769_q("ab",1.0).
p2769_q(X,1.0) :- nonvar(X).
p2769_q(f(b),a).
p2769_q(1r3,g(a,b)).
p2769(C,f(1.0)) :- (p2769_q(f(a),B) ; A = g(123456789012345678901234567890,A)).
p2769(C,C) :- B = h(g(f(C),b),-9223372036854775808,[[],[],A]), (float(C), p2769_q(B,C)).
sodp_prog(2769, random, [X,Y], p2769(X,Y), [p2769_q/2,p2769/2]).

:- set_prolog_flag(optimise, false).
p2770_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2770_w(_) :- true.
p2770_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p2770_h(K, O) ; Out = [B|O], p2770_h(K, O) ).
p2770(O,Os,E,B) :- (p2770_h(p2770_w([1,2,3]), O), !).
sodp_prog(2770, shift, [O,Os,E,B], p2770(O,Os,E,B), [p2770/4,p2770_w/1,p2770_h/2]).

:- set_prolog_flag(optimise, false).
p2771(X,Y,C) :- Y = g(1r3,[A,A,C]), A = B.
p2771(X,Y,A) :- !, X = f([1,2]).
sodp_prog(2771, head, [f(U),2,Z,U,W], p2771(f(U),2,Z), [p2771/3]).

:- set_prolog_flag(optimise, false).
p2772_q(g(X,X),[]).
p2772_q(X,c) :- var(X).
p2772("ab",_,R), X == a => true.
p2772(b,_,R) => R = f(X,Y).
p2772(1.0,Z,R), X == a => R = X.
p2772(1,Z,R), X > 0 => !, R = c.
sodp_prog(2772, ssu, [[],K,R,Z,W], p2772([],K,R), [p2772_q/2,p2772/3]).

:- set_prolog_flag(optimise, true).
p2773_q([x],_) :- fail.
p2773_q(g(X,X),f(a)).
p2773_q(f(a),123456789012345678901234567890).
p2773_q(123456789012345678901234567890,a) :- fail.
p2773(g(X,b),h(a,b,c),0).
p2773(h(_,_,d),g(X,b),1) :- true.
p2773(f(f(X)),1,2) :- p2773_q(a,_).
sodp_prog(2773, index, [K,V,I,Z], p2773(K,1r3,I), [p2773_q/2,p2773/3]).

:- set_prolog_flag(optimise, false).
p2774(0,A,B,R) :- R is B, R == R, T is R.
p2774(1,A,B,R) :- 100000000000000000000 =< (cot(A) mod (3 mod 0)), R is (min(cot(A),min(2,-5)) // ((2.5 mod [1]) + float(A))).
p2774(2,A,B,R) :- R is 2.5.
p2774(3,A,B,R) :- ((A rem A) ^ 2) > succ_x(7), R is sqrt(truncate(\(7))).
sodp_prog(2774, arith, [N,R], p2774(N,-7,5,R), [p2774/4]).

:- set_prolog_flag(optimise, false).
p2775_e(b,b,4).
p2775_e(c,a,2).
:- table p2775_t/2 as subsumptive.
p2775_t(X,Y) :- p2775_e(X,Y,_).
p2775_t(X,Y) :- p2775_e(X,Z,_), p2775_t(Z,Y).
p2775(L,M) :- findall(x, p2775_t(_,_), L), findall(Y, p2775_t(a,b), M0), sort(M0, M).
sodp_prog(2775, tabled, [L,M], p2775(L,M), [p2775_e/3,p2775/2]).

:- set_prolog_flag(optimise, false).
p2776_q(X,g(a,b)) :- var(X).
p2776_q(X,"ab") :- var(X).
p2776_q(c,Y).
p2776_q(1,[]).
p2776(C,f(A)) :- (call(((0 ^ 1) =:= -(A))), (p2776_q(a,A) *-> p2776_q(_,C) ; fail)).
p2776(B,f(A)) :- ((p2776_q(1,B) -> fail) -> (B = [g(b,c)|B], p2776_q(a,B))).
p2776(B,B) :- (throw(B), throw(ball(C))).
sodp_prog(2776, random, [X,Y], p2776(X,Y), [p2776_q/2,p2776/2]).

:- set_prolog_flag(optimise, true).
p2777_q(f(b),f(b)).
p2777_q(X,g(a,b)) :- var(X).
p2777_q([],Y).
p2777(A,C) :- B = [1.5,h(C,f(2),B)], (p2777_q(_,B) ; B = 0).
p2777(-9223372036854775808,A) :- C = C, (! -> p2777_q(1,_) ; p2777_q(a,C)).
p2777(C,C) :- throw(oops).
sodp_prog(2777, random, [X,Y], p2777(X,Y), [p2777_q/2,p2777/2]).

:- set_prolog_flag(optimise, true).
p2778_q(f(a),c).
p2778_q(f(X),g(a,b)).
p2778_q([x],"ab").
p2778(c,A) :- call(((\+ (B \== B) ; \+ (true)))).
p2778(C,h(A,C,C)) :- A = h(B,B,_), \+ (!).
sodp_prog(2778, random, [X,Y], p2778(X,Y), [p2778_q/2,p2778/2]).

:- set_prolog_flag(optimise, false).
p2779_t(X,Y) :- X = f(X).
p2779(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p2779_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(2779, flags, [R,E], p2779(R,E), [p2779/2,p2779_t/2]).

:- set_prolog_flag(optimise, false).
p2780_q(f(a),123456789012345678901234567890) :- true.
p2780_q(X,1) :- nonvar(X).
p2780_q(g(X,X),1.0) :- true.
p2780_q(a,[]).
p2780(g(g(B,B),[b]),A) :- (p2780_q(f(a),C) ; 1 < (random_float_x << 0)).
sodp_prog(2780, random, [X,Y], p2780(X,Y), [p2780_q/2,p2780/2]).

:- set_prolog_flag(optimise, true).
p2781_q(g(X,X),123456789012345678901234567890).
p2781_q(g(X,X),Y) :- fail.
p2781_q(2,b) :- true.
p2781_t(A,B) :- throw(ball(A)).
p2781_t(A,B) :- B = x, throw(_).
p2781(X,Y,E,C,L,Z) :- catch(p2781_t(X,Y), error(E, context(C,_)), true).
sodp_prog(2781, exc, [X,Y,E,C,L,Z], p2781(X,Y,E,C,L,Z), [p2781_q/2,p2781/6,p2781_t/2]).

:- set_prolog_flag(optimise, true).
p2782_q(g(a,b),[x]) :- true.
p2782_q(1r3,b).
p2782("ab",A) :- B = 123456789012345678901234567890, p2782_q(B,_).
p2782(f(f(B)),-9223372036854775808) :- p2782_q(C,C).
sodp_prog(2782, random, [X,Y], p2782(X,Y), [p2782_q/2,p2782/2]).

:- set_prolog_flag(optimise, true).
p2783_q(f(X),1.0) :- !.
p2783_q(g(X,X),f(a)) :- !.
p2783(B,1r3) :- (((compare(B, C, [-9223372036854775808|C]), atom(C)), (p2783_q(f(a),C) ; true)) -> p2783_q(A,A) ; (p2783_q(C,B), (p2783_q(f(a),A) -> p2783_q(_,A) ; p2783_q(1,B)))).
sodp_prog(2783, random, [X,Y], p2783(X,Y), [p2783_q/2,p2783/2]).

:- set_prolog_flag(optimise, false).
p2784_q(f(b),1r3).
p2784_q(_,1) :- !.
p2784(g(X,Y),_,R), ! => R = H-T.
p2784(f(a),_,R), X \== Y => R = yes.
sodp_prog(2784, ssu, [b,K,R,Z,W], p2784(b,K,R), [p2784_q/2,p2784/3]).

:- set_prolog_flag(optimise, true).
p2785_q(g(a,b),1r3).
p2785_q(f(f(c)),[x]).
p2785_q(2,f(f(c))) :- true.
p2785_t(A,B) :- call(A).
p2785_t(A,B) :- A = 1, A is B + a.
p2785(X,Y,E,C,L,Z) :- catch(p2785_t(X,Y), E, true).
sodp_prog(2785, exc, [X,Y,E,C,L,Z], p2785(X,Y,E,C,L,Z), [p2785_q/2,p2785/6,p2785_t/2]).

:- set_prolog_flag(optimise, false).
p2786_q([],c).
p2786_q(1.0,f(b)).
p2786(f([]),f(C)) :- B = [B,f(b)], p2786_q(A,B).
p2786(C,g(A,B)) :- (call((catch((B = g(1,f(A))), E, (p2786_q(B,_))))), call(;, p2786_q(A,_), true)).
p2786([[0],[c|B]],A) :- ((call(;, p2786_q(A,_), true) ; (p2786_q(A,B), p2786_q(f(a),_))) ; (findall(C, (float(A)), L) -> (p2786_q(C,B) -> compare(B, C, B)))).
sodp_prog(2786, random, [X,Y], p2786(X,Y), [p2786_q/2,p2786/2]).

:- set_prolog_flag(optimise, false).
p2787_q([x],c).
p2787_q(2,g(a,b)).
p2787_q(2,1).
p2787_q([],f(a)).
p2787(B,_) :- A = [h(2,f(1.0),g(123456789012345678901234567890,1)),C,[1.0,-7r5]], (p2787_q(f(a),B) -> fail).
sodp_prog(2787, random, [X,Y], p2787(X,Y), [p2787_q/2,p2787/2]).

:- set_prolog_flag(optimise, true).
p2788_q(X,f(b)) :- nonvar(X).
p2788_q(g(X,X),Y).
?=>((p2788(g(X,X),a,R), integer(X)), (R = H-T)).
p2788("ab",Z,R), (X == a ; X == b) => R = X.
p2788([H|T],a,R), ! => R = f(X,Y).
sodp_prog(2788, qssu, [g(Z,W),K,R,Z,W], p2788(g(Z,W),K,R), [p2788_q/2,p2788/3]).

:- set_prolog_flag(optimise, false).
p2789_q(1.0,_).
p2789_q(b,c).
p2789_q([X|_],a) :- !.
p2789_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, p2789_q(_,X), fail), X > 1.
p2789_i(last,_,_,_,_).
p2789(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2789_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2789, cleanup, [X,S,C,Ex,Z,L,B], p2789(X,S,C,Ex,Z,L,B), [p2789_q/2,p2789/7,p2789_i/5]).

:- set_prolog_flag(optimise, true).
p2790_q([X|_],g(a,b)) :- nonvar(X).
p2790_q(b,f(b)).
p2790_q(1,[]).
p2790_t(A,B) :- throw(ball(A)).
p2790_t(A,B) :- true, A is B + a.
p2790(X,Y,E,C,L,Z) :- catch(\+ p2790_t(X,Y), E, true).
sodp_prog(2790, exc, [X,Y,E,C,L,Z], p2790(X,Y,E,C,L,Z), [p2790_q/2,p2790/6,p2790_t/2]).

:- set_prolog_flag(optimise, false).
p2791_q(g(X,X),a) :- nonvar(X).
p2791_q(b,a).
p2791_q(X,f(f(c))) :- nonvar(X).
p2791_q(X,"ab") :- nonvar(X).
p2791_q(g(X,X),1r3) :- true.
p2791_q(2,f(f(c))).
p2791(h(_,_,d),X,0) :- true.
p2791([a,b|T],f(X),1) :- !.
p2791(f(a),b,2).
sodp_prog(2791, index, [K,V,I,Z], p2791("ab",1,I), [p2791_q/2,p2791/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p2792_d/1.
p2792_d(0).
p2792_d(1).
p2792(L,M) :- findall(X, (p2792_d(X), ignore(retract(p2792_d(3))), retract(p2792_d(X))), L), findall(Y, p2792_d(Y), M).
sodp_prog(2792, luv, [L,M], p2792(L,M), [p2792/2]).

:- set_prolog_flag(optimise, false).
p2793_q([x],a).
p2793_q([],1.0).
p2793(-0.0,B) :- p2793_q(C,C).
sodp_prog(2793, random, [X,Y], p2793(X,Y), [p2793_q/2,p2793/2]).

:- set_prolog_flag(optimise, false).
p2794_q([X|_],[x]).
p2794_q("ab",c).
p2794_q(f(X),f(a)).
p2794(h(f(B),-7r5,f(b)),a) :- A = f(g(A,f(C))), ((B = B ; !, p2794_q(C,A)), (A = f(f(A)) ; !, compare(A, A, A))).
p2794([],f(1.0)) :- throw(ball(C)).
p2794(B,C) :- ((p2794_q(1,A), !), (p2794_q(_,_), var(A))).
sodp_prog(2794, random, [X,Y], p2794(X,Y), [p2794_q/2,p2794/2]).

:- set_prolog_flag(optimise, true).
p2795(0,A,B,R) :- catch(R is -(B), error(E,C), R = caught(E,C)).
p2795(1,A,B,R) :- ((B >> 7) * cot(1r3)) < 2, R is -((A << 10)).
p2795(2,A,B,R) :- R is ((B rem (A >> 1)) xor inf).
sodp_prog(2795, arith, [N,R], p2795(N,1,-1,R), [p2795/4]).

:- set_prolog_flag(optimise, true).
p2796_q(2,f(a)).
p2796_q(a,123456789012345678901234567890) :- fail.
p2796(C,A) :- B = f(h(c,B,[B,123456789012345678901234567890,1r3])), (p2796_q(B,B), (compare(A, B, c) ; A \== _)).
p2796(g(0,f(1r3)),g(h(-9223372036854775808,A,B),2)) :- (\+ ((p2796_q(_,_) ; !, fail)) -> findall(C, ((number(B) -> true ; A = g([-0.0,0,C],'A b'))), A) ; ((true, C is 1) -> findall(B, (p2796_q(A,_)), C) ; (2.5 < (2.5 << 1) -> fail ; p2796_q(A,C)))).
p2796(A,f('A b')) :- \+ (((p2796_q(_,B) *-> A = h(f(C),g(C,"ab"),f(B)) ; C =@= 1.0) ; (compare(B, B, [A,A,C]) -> -(B) =\= B ; p2796_q(f(a),B)))).
sodp_prog(2796, random, [X,Y], p2796(X,Y), [p2796_q/2,p2796/2]).

:- set_prolog_flag(optimise, true).
p2797_q(f(b),123456789012345678901234567890).
p2797_q([X|_],123456789012345678901234567890) :- !.
p2797_q(f(b),"ab").
p2797(123456789012345678901234567890,f(f('A b'))) :- (((succ_x(A) >= -(3), p2797_q(1,C)), (true, integer(A))), throw(A)).
p2797([1.5,C],g([A,A,-7r5],a)) :- C = C, (call((compare(B, C, f("")))) ; (p2797_q(C,A), p2797_q(B,_))).
p2797(A,-0.0) :- ((true, (-5 * 100) =\= (A rem 2.5)), catch((true), E, (C = [1,f(C)]))).
sodp_prog(2797, random, [X,Y], p2797(X,Y), [p2797_q/2,p2797/2]).

:- set_prolog_flag(optimise, true).
p2798_q(1r3,Y).
p2798_q([X|_],"ab").
p2798_q([],f(f(c))).
p2798_t(A,B) :- call((A, B)).
p2798_t(A,B) :- p2798_q(A,B), throw(f(A,B,_)).
p2798(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2798_t(X,Y), L), E, true).
sodp_prog(2798, exc, [X,Y,E,C,L,Z], p2798(X,Y,E,C,L,Z), [p2798_q/2,p2798/6,p2798_t/2]).

:- set_prolog_flag(optimise, true).
p2799_q(1r3,c).
p2799_q(_,[]).
p2799_q([X|_],123456789012345678901234567890) :- true.
p2799_q(b,1).
p2799(b,f(a),0).
p2799(g(X,b),123456789012345678901234567890,1).
p2799("ab",[a],2) :- p2799_q(a,_).
p2799(X,[a,b|T],3) :- p2799_q(a,_).
sodp_prog(2799, index, [K,V,I,Z], p2799(K,V,I), [p2799_q/2,p2799/3]).

:- set_prolog_flag(optimise, true).
p2800_q(c,b).
p2800_q(123456789012345678901234567890,[x]).
p2800(g(X,X),K,R), X == a => R = H-T.
p2800(f(a),Z,R) => R = f(X,Y).
p2800([H|T],a,R), ! => true.
sodp_prog(2800, ssu, [Z,K,R,Z,W], p2800(Z,K,R), [p2800_q/2,p2800/3]).

:- set_prolog_flag(optimise, false).
p2801_e(a,a,1).
p2801_e(a,b,1).
p2801_e(b,a,2).
:- table p2801_t/2 as subsumptive.
p2801_t(X,Y) :- p2801_e(X,Y,_).
p2801_t(X,Y) :- p2801_e(X,Z,_), p2801_t(Z,Y).
p2801(L,M) :- findall(x, p2801_t(a,_), L), findall(Y, p2801_t(Y,Y), M0), sort(M0, M).
sodp_prog(2801, tabled, [L,M], p2801(L,M), [p2801_e/3,p2801/2]).

:- set_prolog_flag(optimise, true).
p2802_q(f(X),[]).
p2802_q(X,f(f(c))) :- nonvar(X).
p2802_q(g(X,X),[]).
p2802_q(f(a),Y).
p2802(B,A) :- \+ ((throw(C), (fail, (3 ^ 2) < (A << 10)))).
sodp_prog(2802, random, [X,Y], p2802(X,Y), [p2802_q/2,p2802/2]).

:- set_prolog_flag(optimise, true).
p2803(0,A,B,R) :- random_float_x > (gcd(-5,e) ** 10), R is B.
p2803(1,A,B,R) :- R is A.
sodp_prog(2803, arith, [N,R], p2803(N,a,5,R), [p2803/4]).

:- set_prolog_flag(optimise, true).
p2804_q(_,123456789012345678901234567890) :- true.
p2804_q(_,a).
p2804('A b',g(A,B)) :- B = g(A,g(C,g(C,C))), findall(C, (p2804_q(a,A)), B).
sodp_prog(2804, random, [X,Y], p2804(X,Y), [p2804_q/2,p2804/2]).

:- set_prolog_flag(optimise, false).
p2805_q(f(b),123456789012345678901234567890).
p2805_q(1.0,c).
p2805_q(X,[x]) :- nonvar(X).
p2805_q(1.0,1r3).
p2805_q(f(b),[x]) :- true.
p2805_q(a,1r3).
p2805([a],123456789012345678901234567890,0) :- p2805_q(a,_).
p2805(123456789012345678901234567890,[a,b|T],1).
sodp_prog(2805, index, [K,V,I,Z], p2805(c,b,I), [p2805_q/2,p2805/3]).

:- set_prolog_flag(optimise, false).
p2806_q("ab",1).
p2806_q(c,c).
p2806_q("ab","ab").
p2806(B,f) :- catch((C = f(C)), ball(E), (p2806_q(1,A))).
sodp_prog(2806, random, [X,Y], p2806(X,Y), [p2806_q/2,p2806/2]).

:- set_prolog_flag(optimise, true).
p2807_q([x],1).
p2807_q(a,c) :- fail.
p2807_q(_,2).
p2807_q(b,2).
p2807(B,A) :- (p2807_q(A,C), C is ((7 ^ 1) ^ 0)).
p2807(C,C) :- C = B, (((var(C) -> true ; p2807_q(A,B)), (p2807_q(f(a),B), A = [2,f(C),g(B,C)])) ; !, ((!, C = [h(B,[],_)|C]) -> (p2807_q(B,A), p2807_q(_,B)) ; findall(A, (compare(C, C, b)), L))).
p2807(A,B) :- A = g("",A), (p2807_q(C,A), ((p2807_q(B,A) ; !, compare(B, C, f(C))), (p2807_q(A,C) -> compare(A, A, 0)))).
sodp_prog(2807, random, [X,Y], p2807(X,Y), [p2807_q/2,p2807/2]).

:- set_prolog_flag(optimise, false).
p2808(0,A,B,R) :- ( R is 3 -> true ; R = no ).
p2808(1,A,B,R) :- sqrt(7) =< ((B rem -5) * B), R is [1].
p2808(2,A,B,R) :- msb((-5 // B)) > 2.5, R is A.
p2808(3,A,B,R) :- C = ("a" - 9223372036854775807), D is C + 1, R is (min(abs(e),(2.5 ^ 1)) // 100), R2 = D.
sodp_prog(2808, arith, [N,R], p2808(N,a,0,R), [p2808/4]).

:- set_prolog_flag(optimise, true).
p2809_q(X,[x]) :- nonvar(X).
p2809_q(a,"ab").
p2809_q(1r3,1).
p2809(B,C) :- (throw(ball(_)) -> ((abs(1) =\= sqrt(2.5) -> p2809_q(C,_)), (p2809_q(C,A), (2 // A) =\= 1))).
sodp_prog(2809, random, [X,Y], p2809(X,Y), [p2809_q/2,p2809/2]).

:- set_prolog_flag(optimise, true).
p2810_q(1,1).
p2810_q(c,Y).
p2810(C,B) :- A = h(1r3,f([A,C]),0), (p2810_q(_,A), true).
p2810(f([17]),A) :- \+ (catch((p2810_q(B,A)), E, ((B = B *-> p2810_q(1,C) ; A = g(A,f(B)))))).
sodp_prog(2810, random, [X,Y], p2810(X,Y), [p2810_q/2,p2810/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2811_d/1.
p2811_d(0).
p2811_d(1).
p2811(X,M) :- p2811_d(X), true, findall(Y, p2811_d(Y), M).
sodp_prog(2811, luv, [L,M], p2811(L,M), [p2811/2]).

:- set_prolog_flag(optimise, false).
p2812_q("ab",1r3).
p2812_q(f(X),a) :- var(X).
p2812("ab",_,R), integer(X) => R = H-T.
p2812([],Z,R) => R = yes.
sodp_prog(2812, ssu, ["ab",K,R,Z,W], p2812("ab",K,R), [p2812_q/2,p2812/3]).

:- set_prolog_flag(optimise, true).
p2813_q([X|_],a) :- var(X).
p2813_q(b,[]).
p2813(f(a),a,R) => !, R = c.
p2813(1.0,Z,R), atom(X) => (R = 1 ; R = 2).
p2813("ab",K,R), atom(X) => p2813_q(X,R).
p2813([],Z,R), integer(X) => fail.
sodp_prog(2813, ssu, [7,K,R,Z,W], p2813(7,K,R), [p2813_q/2,p2813/3]).

:- set_prolog_flag(optimise, true).
p2814_q([X|_],a).
p2814_q(a,123456789012345678901234567890).
p2814_q(b,f(a)).
p2814(B,-9223372036854775808) :- ((A = B, B \== [[],g(A,B)|B]), (C = _, C is 2.5)).
p2814(C,B) :- B = 123456789012345678901234567890, \+ ((A = C -> A = -7r5)).
p2814(C,f(g('A b',17))) :- (((atomic(B), p2814_q(A,A)), p2814_q(C,B)) -> \+ ((B = f(g('A b',a)), C = [f(1.5)])) ; p2814_q(C,_)).
sodp_prog(2814, random, [X,Y], p2814(X,Y), [p2814_q/2,p2814/2]).

:- set_prolog_flag(optimise, true).
p2815(0,A,B,R) :- R is a.
p2815(1,A,B,R) :- R is (((A ** 0) * 0) rem (1 - 2)).
sodp_prog(2815, arith, [N,R], p2815(N,2.5,-1,R), [p2815/4]).

:- set_prolog_flag(optimise, true).
p2816_q([x],[x]) :- !.
p2816_q(a,123456789012345678901234567890).
p2816_q(g(X,X),[x]).
p2816_q(f(a),_).
p2816(B,[]) :- ((C = A, p2816_q(a,C)), (p2816_q(f(a),_), !)).
sodp_prog(2816, random, [X,Y], p2816(X,Y), [p2816_q/2,p2816/2]).

:- set_prolog_flag(optimise, false).
p2817_q("ab",Y).
p2817_q(1,1r3).
p2817(C,C) :- B = "ab", call((throw(ball(_)))).
sodp_prog(2817, random, [X,Y], p2817(X,Y), [p2817_q/2,p2817/2]).

:- set_prolog_flag(optimise, false).
p2818_q(123456789012345678901234567890,Y) :- fail.
p2818_q(1.0,[]).
?=>((p2818(a,a,R), !), (R = X)).
p2818(f(a),a,R), X = Y => fail.
sodp_prog(2818, qssu, [[],K,R,Z,W], p2818([],K,R), [p2818_q/2,p2818/3]).

:- set_prolog_flag(optimise, false).
p2819_q(c,[]).
p2819_q(g(a,b),1.0).
p2819(g([A,B],[]),A) :- (!, p2819_q(1,B)).
sodp_prog(2819, random, [X,Y], p2819(X,Y), [p2819_q/2,p2819/2]).

:- set_prolog_flag(optimise, true).
p2820_q(X,1.0) :- nonvar(X).
p2820_q([x],[]).
p2820(B,g(B,B)) :- catch(((p2820_q(C,_) ; p2820_q(_,_))), _, ((p2820_q(C,_) -> ! ; p2820_q(1,A)))).
p2820(f,C) :- (p2820_q(B,A) *-> (p2820_q(A,B), call((nonvar(C)))) ; (throw(oops) -> (!, B = f(B)) ; findall(C, (p2820_q(B,_)), B))).
sodp_prog(2820, random, [X,Y], p2820(X,Y), [p2820_q/2,p2820/2]).

:- set_prolog_flag(optimise, true).
p2821(0,A,B,R) :- catch(R is (9223372036854775807 ^ 3), error(E,C), R = caught(E,C)).
p2821(1,A,B,R) :- R is (((3 >> B) xor 0) << 1).
sodp_prog(2821, arith, [N,R], p2821(N,a,0,R), [p2821/4]).

:- set_prolog_flag(optimise, true).
p2822_q(123456789012345678901234567890,c) :- !.
p2822_q(f(X),f(f(c))).
p2822(C,C) :- (G1 = (p2822_q(C,B), !), call(G1)).
p2822(C,C) :- (p2822_q(B,C) ; (p2822_q(A,C), is_list(C))).
sodp_prog(2822, random, [X,Y], p2822(X,Y), [p2822_q/2,p2822/2]).

:- set_prolog_flag(optimise, false).
p2823_q([x],f(f(c))).
p2823_q([],b).
p2823_q([],"ab").
p2823_q(X,c) :- nonvar(X).
p2823(B,A) :- throw(ball(B)).
sodp_prog(2823, random, [X,Y], p2823(X,Y), [p2823_q/2,p2823/2]).

:- set_prolog_flag(optimise, false).
p2824_t(X,Y) :- X = f(Y), Y = g(X).
p2824(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p2824_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(2824, flags, [R,E], p2824(R,E), [p2824/2,p2824_t/2]).

:- set_prolog_flag(optimise, true).
p2825(0,A,B,R) :- R is 3.
p2825(1,A,B,R) :- -5 > ((A ^ -1) * 0), R is max(1,-5).
sodp_prog(2825, arith, [N,R], p2825(N,1,5,R), [p2825/4]).

:- set_prolog_flag(optimise, true).
p2826_q(1,g(a,b)).
p2826_q([X|_],"ab") :- fail.
p2826(1.0,K,R), ! => true.
?=>(p2826(g(X,X),K,R), (p2826_q(X,R))).
?=>((p2826(_,Z,R), (X == a ; X == b)), (true)).
sodp_prog(2826, qssu, [f(a),K,R,Z,W], p2826(f(a),K,R), [p2826_q/2,p2826/3]).

:- set_prolog_flag(optimise, true).
p2827_q(c,f(f(c))) :- true.
p2827_q(a,f(b)).
p2827([],Z,R), X == a => R = X.
p2827([],K,R) => throw(ball(X)).
p2827("ab",a,R), p2827_q(X,_) => (R = 1 ; R = 2).
sodp_prog(2827, ssu, [[],K,R,Z,W], p2827([],K,R), [p2827_q/2,p2827/3]).

:- set_prolog_flag(optimise, false).
p2828_q(2,c).
p2828_q(f(X),f(f(c))).
p2828_q(f(X),1.0).
p2828(f,C) :- \+ (throw(oops)).
p2828(h(_,f(f),C),1.5) :- A = A, call((B is (min(1,7) xor succ_x(e)))).
sodp_prog(2828, random, [X,Y], p2828(X,Y), [p2828_q/2,p2828/2]).

:- set_prolog_flag(optimise, false).
p2829_q([X|_],f(b)).
p2829_q(_,[]).
p2829_q(f(X),1).
p2829(C,C) :- (((p2829_q(f(a),A), C is 100) -> (A = g(C,f(B)) *-> p2829_q(1,_) ; p2829_q(1,A)) ; (integer(A) ; !, compare(C, A, h(C,C,A)))) *-> p2829_q(C,B) ; ((A = A, !) ; findall(C, (p2829_q(C,B)), L))).
sodp_prog(2829, random, [X,Y], p2829(X,Y), [p2829_q/2,p2829/2]).

:- set_prolog_flag(optimise, false).
p2830(0,A,B,R) :- R is (gcd((2 rem 3),-5) / (0 /\ (B << 10))), R == R, T is R.
p2830(1,A,B,R) :- A < (min(1,0) xor 100), R is 7.
p2830(2,A,B,R) :- R is succ_x(A).
sodp_prog(2830, arith, [N,R], p2830(N,1,0,R), [p2830/4]).

:- set_prolog_flag(optimise, false).
p2831_q(f(a),f(a)) :- fail.
p2831_q(f(X),c).
p2831(1r3,B) :- p2831_q(A,C).
sodp_prog(2831, random, [X,Y], p2831(X,Y), [p2831_q/2,p2831/2]).

:- set_prolog_flag(optimise, true).
p2832_q([x],f(f(c))).
p2832_q(X,"ab") :- var(X).
p2832_q(2,[]).
p2832_q([],Y) :- true.
p2832(C,1) :- (p2832_q(1,B) ; B \=@= B).
p2832(B,A) :- B = A, p2832_q(A,A).
sodp_prog(2832, random, [X,Y], p2832(X,Y), [p2832_q/2,p2832/2]).

:- set_prolog_flag(optimise, false).
p2833_q([x],f(f(c))).
p2833_q(X,[x]) :- nonvar(X).
p2833_q(2,1).
p2833_q(1.0,2).
p2833(C,_) :- (C == g([],h('A b',B,1)), B is -((2 rem 2.5))).
sodp_prog(2833, random, [X,Y], p2833(X,Y), [p2833_q/2,p2833/2]).

:- set_prolog_flag(optimise, true).
p2834_q(X,Y) :- nonvar(X).
p2834_q(f(X),2) :- true.
p2834_q(2,2) :- fail.
p2834_q(a,f(b)) :- fail.
p2834(C,g(g(A,f),f(C))) :- ((B == 1.5 -> !), (! -> A is gcd((2.5 << 10),A))).
p2834(C,A) :- (true ; !, A =< (random_float_x xor 3)).
p2834(f(C),B) :- A = g(A,h(g(A,C),f(a),['A b',1.0,B])), (! ; !, A = B).
sodp_prog(2834, random, [X,Y], p2834(X,Y), [p2834_q/2,p2834/2]).

:- set_prolog_flag(optimise, true).
p2835_q(f(f(c)),f(b)).
p2835_q([X|_],f(f(c))) :- var(X).
p2835_q([x],_).
p2835_q(f(b),b).
p2835_q(c,Y).
p2835(f(f(X)),1r3,0) :- !.
p2835(X,"ab",1).
p2835(1r3,1,2).
p2835(a,123456789012345678901234567890,3) :- !.
p2835([a,b|T],h(_,_,d),4) :- !.
sodp_prog(2835, index, [K,V,I,Z], p2835(g(a,Z),V,I), [p2835_q/2,p2835/3]).

:- set_prolog_flag(optimise, true).
p2836_e(a,a,2).
p2836_e(a,b,3).
p2836_e(a,c,1).
p2836_e(b,b,1).
:- table p2836_t/1, p2836_u/1.
p2836_t(X) :- p2836_e(X,Y,_), tnot(p2836_t(Y)).
p2836_u(a) :- tnot(p2836_u(b)).
p2836_u(b) :- tnot(p2836_u(a)).
p2836_u(c) :- undefined.
p2836(X,T) :- member(X,[a,b,c,d]), call_delays(p2836_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2836, tabled, [X,T], p2836(X,T), [p2836_e/3,p2836/2]).

:- set_prolog_flag(optimise, true).
p2837_q(f(X),c).
p2837_q([x],1).
p2837_q("ab",1r3).
p2837(C,_) :- throw(oops).
p2837(f([f]),C) :- A = [g(C,f(-7r5)),f(-0.0)|B], p2837_q(C,C).
sodp_prog(2837, random, [X,Y], p2837(X,Y), [p2837_q/2,p2837/2]).

:- set_prolog_flag(optimise, false).
p2838_q(X,f(f(c))) :- nonvar(X).
p2838_q(f(X),1).
p2838_q(g(X,X),1) :- var(X).
p2838_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, external_exception(Ex), fail), X == 1.
p2838_i(last,_,_,_,_).
p2838(X,S,C,Ex,Z,L,B) :- catch((p2838_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2838, cleanup, [X,S,C,Ex,Z,L,B], p2838(X,S,C,Ex,Z,L,B), [p2838_q/2,p2838/7,p2838_i/5]).

:- set_prolog_flag(optimise, true).
p2839_q(X,[]) :- var(X).
p2839_q(g(a,b),"ab") :- fail.
p2839_q(123456789012345678901234567890,f(b)).
p2839(B,h(h(B,a,-1),g(-7r5,B),[C])) :- B = 'A b', (pi >= gcd(9223372036854775807,3) *-> B = f(g(_,[])) ; B = 1.5).
p2839(B,B) :- B = h([],A,h(C,C,h(1,_,B))), call((true)).
p2839(B,h(f(A),A,h(B,-1,C))) :- (\+ (p2839_q(C,_)) *-> ((B = [] -> p2839_q(f(a),B)) -> (p2839_q(a,_) ; 3 < B) ; (true -> A is 2 ; p2839_q(f(a),B))) ; throw(oops)).
sodp_prog(2839, random, [X,Y], p2839(X,Y), [p2839_q/2,p2839/2]).

:- set_prolog_flag(optimise, false).
p2840_q([],123456789012345678901234567890).
p2840_q(f(a),123456789012345678901234567890) :- true.
p2840(1.0,K,R) => (R = 1 ; R = 2).
p2840(g(X,Y),Z,R), X == a => R = yes.
p2840([H|T],Z,R), X = Y => p2840_q(X,R).
sodp_prog(2840, ssu, [[1,2],K,R,Z,W], p2840([1,2],K,R), [p2840_q/2,p2840/3]).

:- set_prolog_flag(optimise, false).
p2841_q(f(a),f(b)).
p2841_q([X|_],"ab").
p2841(B,B) :- (findall(C, (p2841_q(f(a),C)), L) -> (string(A) -> string(C) ; !)).
sodp_prog(2841, random, [X,Y], p2841(X,Y), [p2841_q/2,p2841/2]).

:- set_prolog_flag(optimise, true).
p2842(0,A,B,R) :- max((B * 7),(2 /\ -5)) > B, R is B.
p2842(1,A,B,R) :- R is A.
p2842(2,A,B,R) :- R is (0 << 2).
p2842(3,A,B,R) :- C = (3 mod 1), D is C + 1, R is ((B xor (B ^ 3)) ** -1), R2 = D.
sodp_prog(2842, arith, [N,R], p2842(N,1r3,0.0,R), [p2842/4]).

:- set_prolog_flag(optimise, false).
p2843_q([x],"ab") :- !.
p2843_q(f(a),c).
p2843_q(123456789012345678901234567890,1).
p2843_q(1r3,g(a,b)).
p2843(-7r5,0) :- ((A is -5, p2843_q(C,_)), p2843_q(A,_)).
p2843(f("ab"),B) :- B = g([C],B), (\+ (p2843_q(1,A)), findall(B, (var(C)), B)).
sodp_prog(2843, random, [X,Y], p2843(X,Y), [p2843_q/2,p2843/2]).

:- set_prolog_flag(optimise, false).
p2844_q("ab",_).
p2844_q(f(X),2).
p2844_q([X|_],"ab").
p2844(f(h(C,1r3,A)),C) :- C = h(h(A,C,A),f(C),g(B,f(1.0))), throw(C).
p2844(A,A) :- (((A = C ; !) ; (true, compare(A, A, 2))) -> findall(C, (p2844_q(C,_)), B)).
sodp_prog(2844, random, [X,Y], p2844(X,Y), [p2844_q/2,p2844/2]).

:- set_prolog_flag(optimise, false).
p2845_q(1,"ab").
p2845_q(f(b),[]).
p2845_q(1.0,g(a,b)).
p2845_q(2,g(a,b)).
p2845(g(X,b),a,0).
p2845(a,g(a,X),1) :- !.
p2845(1,[H|T],2).
p2845(h(_,_,d),h(_,_,d),3).
sodp_prog(2845, index, [K,V,I,Z], p2845(1,V,I), [p2845_q/2,p2845/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p2846_d/1.
p2846_d(0).
p2846_d(1).
p2846_d(2).
p2846_w(0) :- !.
p2846_w(N) :- ( p2846_d(_), assertz(p2846_d(9)), fail ; true ), M is N - 1, p2846_w(M).
p2846(L,M) :- p2846_w(2), findall(Y, p2846_d(Y), L), M = x.
sodp_prog(2846, luv, [L,M], p2846(L,M), [p2846/2]).

:- set_prolog_flag(optimise, true).
p2847_q(a,f(a)).
p2847_q(f(f(c)),"ab").
?=>((p2847([H|T],a,R), p2847_q(X,_)), (!, R = c)).
p2847(b,Z,R), X == a => R = yes.
?=>((p2847(_,K,R), X > 0), (!, R = c)).
sodp_prog(2847, qssu, [f(a),K,R,Z,W], p2847(f(a),K,R), [p2847_q/2,p2847/3]).

:- set_prolog_flag(optimise, true).
p2848_q(1,g(a,b)).
p2848_q(_,f(a)).
p2848_q(a,_).
p2848(A,B) :- ((compare(A, A, [-9223372036854775808,a,C]), true) ; (A \= a, A = [2,[A],A|B])).
p2848(A,A) :- (catch(((p2848_q(B,B), C =@= h(-7r5,17,A))), error(E,_), ((true ; A = [[A,B,C|C],17]))) ; !, call((\+ (C = B)))).
sodp_prog(2848, random, [X,Y], p2848(X,Y), [p2848_q/2,p2848/2]).

:- set_prolog_flag(optimise, false).
p2849_q([x],f(b)).
p2849_q("ab",1).
p2849(1r3,C) :- catch(((p2849_q(f(a),C) -> fail ; C is [1])), _, ((A is 2 ; !, p2849_q(A,A)))).
p2849(C,h(-7r5,2,h(A,1r3,A))) :- catch((B = [B,f]), error(E,_), (rational(C))).
sodp_prog(2849, random, [X,Y], p2849(X,Y), [p2849_q/2,p2849/2]).

:- set_prolog_flag(optimise, false).
p2850_q(c,a).
p2850_q(f(f(c)),c).
p2850_q(f(a),[x]).
p2850_q(1.0,[x]).
p2850(123456789012345678901234567890,_,0).
p2850([H|T],g(X,b),1).
p2850(1r3,h(_,_,d),2).
p2850(f(f(X)),_,3) :- true.
sodp_prog(2850, index, [K,V,I,Z], p2850(f(Z),[],I), [p2850_q/2,p2850/3]).

:- set_prolog_flag(optimise, true).
p2851_q(X,_) :- var(X).
p2851_q(2,f(a)).
p2851_q(_,2).
p2851(f(A),f(g(C,2))) :- (compare(C, C, g(C,C)) -> p2851_q(f(a),C) ; p2851_q(f(a),_)).
p2851(B,h("ab",[b,C,"ab"],C)) :- throw(A).
p2851(0,[f(2),f(C),f(B)|C]) :- throw(ball(_)).
sodp_prog(2851, random, [X,Y], p2851(X,Y), [p2851_q/2,p2851/2]).

:- set_prolog_flag(optimise, false).
p2852_q(2,f(f(c))).
p2852_q(g(X,X),[x]) :- true.
p2852_q(b,g(a,b)).
p2852_q(X,b) :- nonvar(X).
p2852(B,A) :- (A is -((C >> A)) ; p2852_q(A,_)).
p2852(f(-7r5),A) :- findall(A, ((!, callable(B))), A).
p2852(A,17) :- ((C is (C rem gcd(B,100000000000000000000)) ; compare(A, A, a)) ; p2852_q(B,C)).
sodp_prog(2852, random, [X,Y], p2852(X,Y), [p2852_q/2,p2852/2]).

:- set_prolog_flag(optimise, true).
p2853(X,Y,-9223372036854775808) :- !, Y = 17, compare(A, A, [C,A,C]), Y = 1r3.
p2853(X,Y,C) :- A = a, Y = [C,h(C,-7r5,"")], 0 =:= (0 mod "a").
sodp_prog(2853, head, [[U|W],f([_,-9223372036854775808,a]),Z,U,W], p2853([U|W],f([_,-9223372036854775808,a]),Z), [p2853/3]).

:- set_prolog_flag(optimise, false).
p2854_q(123456789012345678901234567890,g(a,b)).
p2854_q(_,1.0).
p2854_q(1,f(b)).
p2854_q(1r3,"ab") :- fail.
p2854(_,C) :- call((((compare(A, C, A), A = f(g(f,B))), (p2854_q(a,_), C \= 0)))).
p2854(C,C) :- (p2854_q(B,B) ; !, B = f(f(a))).
sodp_prog(2854, random, [X,Y], p2854(X,Y), [p2854_q/2,p2854/2]).

:- set_prolog_flag(optimise, true).
p2855(0,A,B,R) :- abs(0) =:= (7 div 1), R is 1.
p2855(1,A,B,R) :- R is 0.
p2855(2,A,B,R) :- random_float_x < ((1.5 xor A) ** 10), R is abs((e * -(7))).
p2855(3,A,B,R) :- C = (B xor B), D is C + 1, R is (A rem ((1r3 /\ A) /\ a)), R2 = D.
sodp_prog(2855, arith, [N,R], p2855(N,-7,0,R), [p2855/4]).

:- set_prolog_flag(optimise, false).
p2856(X,Y,A) :- Y = -1, A = "", !, compare(A, C, c).
p2856(X,Y,C) :- A = [[b|A]], B = A.
p2856(X,Y,B) :- Y = f(f(17)), compare(A, A, g(A,C)), A = f(C).
sodp_prog(2856, head, [[U|W],b,Z,U,W], p2856([U|W],b,Z), [p2856/3]).

:- set_prolog_flag(optimise, false).
p2857_q(g(a,b),[]).
p2857_q([],c) :- fail.
p2857_q([x],"ab") :- true.
p2857_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p2857_q(_,X), C, fail), X == 1.
p2857_i(last,_,_,_,_).
p2857(X,S,C,Ex,Z,L,B) :- catch(once(p2857_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2857, cleanup, [X,S,C,Ex,Z,L,B], p2857(X,S,C,Ex,Z,L,B), [p2857_q/2,p2857/7,p2857_i/5]).

:- set_prolog_flag(optimise, true).
p2858_q(g(a,b),f(f(c))).
p2858_q(a,2).
p2858_q([],f(f(c))).
p2858_q(g(X,X),1).
p2858(C,A) :- ((p2858_q(f(a),C) -> true ; compare(A, B, f(-0.0))), (B is (A xor (100000000000000000000 xor 2.5)) ; !, p2858_q(1,B))).
p2858(C,C) :- (\+ (\+ (!)), p2858_q(C,B)).
sodp_prog(2858, random, [X,Y], p2858(X,Y), [p2858_q/2,p2858/2]).

:- set_prolog_flag(optimise, false).
p2859_q(1r3,g(a,b)).
p2859_q(c,_).
p2859_q(f(X),_).
p2859_q("ab",2).
p2859([[C,_,B],g(B,C),[17|A]],C) :- (ground(A), p2859_q(1,C)).
p2859(B,B) :- (! -> true ; compare(C, A, C)).
p2859(A,C) :- (((p2859_q(1,A) ; is_list(C)), \+ (!)) -> ((B =@= f(f(A)) -> C \=@= -0.0) -> call((C = f(A))) ; findall(A, (true), A)) ; ((p2859_q(C,_) *-> p2859_q(1,A) ; C = ['A b',h(1r3,B,B),B]), (true -> true ; p2859_q(f(a),C)))).
sodp_prog(2859, random, [X,Y], p2859(X,Y), [p2859_q/2,p2859/2]).

:- set_prolog_flag(optimise, true).
p2860_q(_,f(f(c))).
p2860_q(b,b).
p2860_q(c,f(b)).
p2860_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, !, fail), true, !.
p2860_i(last,_,_,_,_).
p2860(X,S,C,Ex,Z,L,B) :- catch((p2860_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(2860, cleanup, [X,S,C,Ex,Z,L,B], p2860(X,S,C,Ex,Z,L,B), [p2860_q/2,p2860/7,p2860_i/5]).

:- set_prolog_flag(optimise, false).
p2861_q(a,g(a,b)).
p2861_q(f(b),[]).
p2861_q([X|_],1r3).
p2861(B,f(g(C,1.0))) :- ((p2861_q(_,_) -> C \== 0), p2861_q(C,C)).
sodp_prog(2861, random, [X,Y], p2861(X,Y), [p2861_q/2,p2861/2]).

:- set_prolog_flag(optimise, false).
p2862_q(1.0,[x]) :- fail.
p2862_q(g(X,X),1) :- !.
p2862_q(123456789012345678901234567890,Y).
p2862(2,C) :- A = g(h(A,f(0),"ab"),A), (p2862_q(B,A), A == f(C)).
p2862(h(2,A,h(2,C,B)),g([f],[A,"",B|A])) :- once(((call((p2862_q(A,_), !)) ; (A = -9223372036854775808 ; p2862_q(C,A))))).
p2862(C,C) :- B = f([17,f('A b')]), findall(B, (throw(C)), A).
sodp_prog(2862, random, [X,Y], p2862(X,Y), [p2862_q/2,p2862/2]).

:- set_prolog_flag(optimise, false).
p2863_e(a,b,2).
p2863_e(c,c,4).
p2863_e(d,d,5).
:- table p2863_t(+,+,max).
p2863_t(X,Y,D) :- p2863_e(X,Y,D).
p2863(L) :- findall(X-Y-D, p2863_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2863, tabled, [L], p2863(L), [p2863_e/3,p2863/1]).

:- set_prolog_flag(optimise, false).
p2864_e(a,a,5).
p2864_e(a,b,1).
:- table p2864_t/2 as subsumptive.
p2864_t(X,Y) :- p2864_e(X,Y,_).
p2864_t(X,Y) :- p2864_e(X,Z,_), p2864_t(Z,Y).
p2864(L,M) :- findall(x, p2864_t(a,_), L), findall(Y, p2864_t(a,Y), M0), sort(M0, M).
sodp_prog(2864, tabled, [L,M], p2864(L,M), [p2864_e/3,p2864/2]).

:- set_prolog_flag(optimise, true).
p2865_q(b,g(a,b)).
p2865_q(g(X,X),1).
p2865_q(f(f(c)),1).
p2865(C,g(f(A),h(1,2,C))) :- call(p2865_q, A, B).
p2865(C,C) :- B = -0.0, catch((p2865_q(a,C)), ball(E), (p2865_q(1,C))).
sodp_prog(2865, random, [X,Y], p2865(X,Y), [p2865_q/2,p2865/2]).

:- set_prolog_flag(optimise, false).
p2866_e(a,d,4).
p2866_e(b,d,4).
:- table p2866_t/1, p2866_u/1.
p2866_t(X) :- p2866_e(X,Y,_), tnot(p2866_t(Y)).
p2866_u(a) :- tnot(p2866_u(b)).
p2866_u(b) :- tnot(p2866_u(a)).
p2866_u(c) :- fail.
p2866(X,T) :- member(X,[a,b,c,d]), call_delays(p2866_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2866, tabled, [X,T], p2866(X,T), [p2866_e/3,p2866/2]).

:- set_prolog_flag(optimise, true).
p2867_q(1r3,c) :- fail.
p2867_q(g(a,b),1).
p2867(B,f) :- (p2867_q(A,C), ((C is cot((A mod A)) *-> p2867_q(B,A) ; number(A)), (p2867_q(_,A) -> ! ; B = f(h(B,C,"ab"))))).
sodp_prog(2867, random, [X,Y], p2867(X,Y), [p2867_q/2,p2867/2]).

:- set_prolog_flag(optimise, false).
p2868(0,A,B,R) :- R is 1.
p2868(1,A,B,R) :- R is 9223372036854775807.
p2868(2,A,B,R) :- ((7 << 3) * max(3,1)) =< ((-5 xor B) xor "a"), R is 2.
sodp_prog(2868, arith, [N,R], p2868(N,2.5,0,R), [p2868/4]).

:- set_prolog_flag(optimise, true).
p2869_q(a,2).
p2869_q(f(a),b).
p2869_q([X|_],2) :- !.
p2869_q(1r3,Y).
p2869(2,C) :- p2869_q(A,A).
sodp_prog(2869, random, [X,Y], p2869(X,Y), [p2869_q/2,p2869/2]).

:- set_prolog_flag(optimise, false).
p2870_q(g(a,b),1r3) :- !.
p2870_q(X,[]) :- var(X).
p2870_q(1r3,[]).
p2870_q(b,1).
p2870_q([],1).
p2870(a,g(a,X),0) :- !.
p2870([a,b|T],[],1).
p2870("ab",a,2).
sodp_prog(2870, index, [K,V,I,Z], p2870(b,1.0,I), [p2870_q/2,p2870/3]).

:- set_prolog_flag(optimise, false).
p2871_q([X|_],g(a,b)).
p2871_q(123456789012345678901234567890,[]).
p2871_q([X|_],a) :- true.
p2871(C,B) :- (((p2871_q(C,_) -> p2871_q(C,C) ; B = C) ; throw(oops)), call((p2871_q(A,A)))).
sodp_prog(2871, random, [X,Y], p2871(X,Y), [p2871_q/2,p2871/2]).

:- set_prolog_flag(optimise, true).
p2872_q(f(f(c)),1r3).
p2872_q(f(b),f(a)).
p2872_q(f(X),Y).
p2872_q(b,f(f(c))) :- fail.
p2872_q(X,[x]) :- nonvar(X).
p2872_q(f(a),123456789012345678901234567890).
p2872(a,f(f(X)),0) :- p2872_q(a,_).
p2872(1,1,1).
sodp_prog(2872, index, [K,V,I,Z], p2872(K,[a,b,c],I), [p2872_q/2,p2872/3]).

:- set_prolog_flag(optimise, false).
p2873_q([],f(f(c))).
p2873_q([],f(f(c))) :- fail.
p2873_q(f(X),b).
p2873_q(a,a) :- true.
p2873("ab",1) :- (true ; !, p2873_q(f(a),B)).
p2873(C,C) :- ((p2873_q(f(a),B) -> p2873_q(_,_) ; compare(B, B, B)), (! ; !)).
p2873(B,g(-7r5,g(1.5,B))) :- C = A, ((findall(A, (A = g(g(1.5,C),_)), L), (p2873_q(_,A) -> !)), ((fail, compare(A, A, "ab")), (A = B, true))).
sodp_prog(2873, random, [X,Y], p2873(X,Y), [p2873_q/2,p2873/2]).

:- set_prolog_flag(optimise, true).
p2874(X,Y,h(g(f(B),f("")),0,[f(C)|C])) :- A is ((1 ** -1) << 1), X = f(-1), Y = h(a,f(b),f(B)), A = B.
p2874(X,Y,C) :- A = C, B \=@= [[-0.0,C],[A,_,C]|A], A = B.
sodp_prog(2874, head, [X,g(U,W),Z,U,W], p2874(X,g(U,W),Z), [p2874/3]).

:- set_prolog_flag(optimise, false).
p2875_q(123456789012345678901234567890,f(b)).
p2875_q("ab",f(a)).
p2875_q(a,Y).
p2875_q(f(f(c)),f(a)).
p2875([f(_),f(a)|B],B) :- ((p2875_q(B,B) ; !, (! -> ! ; A \== B)), ((B is 1.5 *-> ! ; is_list(C)), p2875_q(A,B))).
p2875(f(f(B)),0) :- C = f([g(1r3,-7r5),f(1r3),g("",_)]), p2875_q(C,A).
sodp_prog(2875, random, [X,Y], p2875(X,Y), [p2875_q/2,p2875/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2876_d/1.
p2876_d(0).
p2876_d(1).
p2876_d(2).
p2876_d(3).
p2876_w(0) :- !.
p2876_w(N) :- ( p2876_d(_), true, fail ; true ), M is N - 1, p2876_w(M).
p2876(L,M) :- p2876_w(2), findall(Y, p2876_d(Y), L), M = x.
sodp_prog(2876, luv, [L,M], p2876(L,M), [p2876/2]).

:- set_prolog_flag(optimise, true).
p2877_q(g(a,b),b).
p2877_q(g(a,b),[]).
p2877_q(2,"ab").
p2877(f(0),A) :- ((compare(A, A, f("")), A = g(A,A)) ; (fail ; compare(B, A, h(B,B,B)))).
p2877(2,C) :- (((C = -7r5 -> atomic(C) ; p2877_q(_,B)), (cot(-5) > max(B,2), compare(A, B, 'A b'))) -> ((p2877_q(1,_) ; !) ; (C is ((7 rem 0) // (1 << 1)) ; B @=< f(A)))).
sodp_prog(2877, random, [X,Y], p2877(X,Y), [p2877_q/2,p2877/2]).

:- set_prolog_flag(optimise, true).
p2878_q([],f(a)).
p2878_q(g(a,b),2).
p2878_q(f(f(c)),1) :- fail.
p2878(h(B,h(A,C,C),"ab"),A) :- C = A, catch(((rational(A), p2878_q(A,C))), E, ((A =@= B, p2878_q(1,_)))).
sodp_prog(2878, random, [X,Y], p2878(X,Y), [p2878_q/2,p2878/2]).

:- set_prolog_flag(optimise, true).
p2879(X,Y,A) :- B is (sign([1]) /\ sqrt(7)), A = f(h(A,a,C)), A = h(g(C,1),A,h(C,C,B)).
p2879(X,Y,C) :- !, X = [f(A)], A = f([A,-9223372036854775808]), Y = h(f(B),a,[B,B,a]), Y = "".
p2879(X,Y,h([g(C,C)],[],h(g(A,B),1.0,f(1r3)))) :- B = C, X = h(f(_),c,f(1r3)), A = g([B],f(a)), !, A = g(B,f(A)).
sodp_prog(2879, head, [123456789012345678901234567890,Y,Z,U,W], p2879(123456789012345678901234567890,Y,Z), [p2879/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p2880_d/1.
p2880_d(0).
p2880_d(1).
p2880_d(2).
p2880(L,M) :- findall(R-X, (clause(p2880_d(X), true, R0), ignore(retract(p2880_d(3))), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2880_d(Y), M).
sodp_prog(2880, luv, [L,M], p2880(L,M), [p2880/2]).

:- set_prolog_flag(optimise, true).
p2881_q(g(X,X),[x]).
p2881_q(1.0,g(a,b)).
p2881(a,_,R), (X == a ; X == b) => R = f(X,Y).
p2881(f(a),a,R), X \== Y => R = X.
p2881([H|T],_,R), X = Y => R = X.
sodp_prog(2881, ssu, [1,K,R,Z,W], p2881(1,K,R), [p2881_q/2,p2881/3]).

:- set_prolog_flag(optimise, true).
p2882_q([],"ab").
p2882_q(X,1) :- var(X).
p2882_q(b,f(a)).
p2882(123456789012345678901234567890,1r3,0).
p2882(h(a,b,c),X,1) :- !.
sodp_prog(2882, index, [K,V,I,Z], p2882(K,[],I), [p2882_q/2,p2882/3]).

:- set_prolog_flag(optimise, true).
p2883_q("ab","ab").
p2883_q(f(X),f(f(c))).
p2883_q(g(a,b),g(a,b)).
p2883(C,B) :- p2883_q(C,B).
p2883(C,A) :- (true, B = f([C])).
p2883(A,f(A)) :- call(->, p2883_q(B,_), true).
sodp_prog(2883, random, [X,Y], p2883(X,Y), [p2883_q/2,p2883/2]).

:- set_prolog_flag(optimise, true).
p2884_e(a,b,2).
p2884_e(c,a,5).
:- table p2884_t/1, p2884_u/1.
p2884_t(X) :- p2884_e(X,Y,_), tnot(p2884_t(Y)).
p2884_u(a) :- tnot(p2884_u(b)).
p2884_u(b) :- tnot(p2884_u(a)).
p2884_u(c) :- fail.
p2884(X,T) :- member(X,[a,b,c,d]), call_delays(p2884_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2884, tabled, [X,T], p2884(X,T), [p2884_e/3,p2884/2]).

:- set_prolog_flag(optimise, false).
p2885(0,A,B,R) :- ((7 + 1) xor B) < 1r3, R is max(((B // 100) xor (-5 ** 2)),A).
p2885(1,A,B,R) :- R is 3.
sodp_prog(2885, arith, [N,R], p2885(N,a,2,R), [p2885/4]).

:- set_prolog_flag(optimise, true).
p2886_q(1.0,[]).
p2886_q(f(f(c)),b).
p2886_q(g(X,X),123456789012345678901234567890).
p2886(f(b),h(a,b,c),0) :- p2886_q(a,_).
p2886([a],_,1).
p2886("ab",123456789012345678901234567890,2).
sodp_prog(2886, index, [K,V,I,Z], p2886(b,V,I), [p2886_q/2,p2886/3]).

:- set_prolog_flag(optimise, true).
p2887_e(b,b,4).
p2887_e(c,d,1).
p2887_e(d,a,4).
:- table p2887_t/1, p2887_u/1.
p2887_t(X) :- p2887_e(X,Y,_), tnot(p2887_t(Y)).
p2887_u(X) :- member(X,[a,b]), tnot(p2887_u(X)).
p2887(X,T) :- member(X,[a,b,c,d]), call_delays(p2887_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2887, tabled, [X,T], p2887(X,T), [p2887_e/3,p2887/2]).

:- set_prolog_flag(optimise, false).
p2888_q([x],Y) :- true.
p2888_q(2,[x]).
p2888_q([X|_],1.0).
p2888_q(f(f(c)),[x]).
p2888(B,[f(_),f(C)|C]) :- C = h(f(-1),h(B,B,g(1,"ab")),A), p2888_q(A,_).
p2888(C,f([1.5,C,C|A])) :- (((!, p2888_q(1,B)) ; !, throw(ball(_))) ; (call((fail ; !, p2888_q(C,A))), catch((A = f([])), ball(E), (p2888_q(a,C))))).
p2888(B,C) :- p2888_q(A,C).
sodp_prog(2888, random, [X,Y], p2888(X,Y), [p2888_q/2,p2888/2]).

:- set_prolog_flag(optimise, true).
p2889_q(f(f(c)),_).
p2889_q(g(X,X),_) :- var(X).
p2889(C,B) :- (((compare(A, C, [""]), p2889_q(1,C)) ; !, (A = f(g(-7r5,-1)) ; B is 3)), catch(((A = C, p2889_q(_,A))), ball(E), ((p2889_q(B,A), compare(B, A, h(1.5,C,b)))))).
sodp_prog(2889, random, [X,Y], p2889(X,Y), [p2889_q/2,p2889/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2890_d/1.
p2890_d(0).
p2890_w(0) :- !.
p2890_w(N) :- ( p2890_d(_), retractall(p2890_d(_)), fail ; true ), M is N - 1, p2890_w(M).
p2890(L,M) :- p2890_w(2), findall(Y, p2890_d(Y), L), M = x.
sodp_prog(2890, luv, [L,M], p2890(L,M), [p2890/2]).

:- set_prolog_flag(optimise, true).
p2891(X,Y,C) :- Y = h(h(A,-0.0,b),g(1r3,A),g(A,A)), !, X = f(h(A,B,C)), string(A), Y = -0.0.
p2891(X,Y,B) :- A = g(A,C), X = [f(1.5)|C], Y = f(2).
p2891(X,Y,C) :- !, X = 1.0, A = f(123456789012345678901234567890).
sodp_prog(2891, head, [f(U),Y,Z,U,W], p2891(f(U),Y,Z), [p2891/3]).

:- set_prolog_flag(optimise, true).
p2892_q(2,2).
p2892_q(a,_) :- !.
p2892(C,1r3) :- C = g(f(1.0),h(f(1r3),h(-7r5,[],-1),g(B,B))), (p2892_q(C,C), call(((true *-> true ; is_list(A))))).
p2892(A,[C,[-1|A],g(-9223372036854775808,b)]) :- (throw(oops) ; (p2892_q(B,C) -> !)).
sodp_prog(2892, random, [X,Y], p2892(X,Y), [p2892_q/2,p2892/2]).

:- set_prolog_flag(optimise, true).
p2893(0,A,B,R) :- (2.5 << 2) =:= (3 mod 1), R is 1.
p2893(1,A,B,R) :- truncate(-(2)) =:= 7, R is B.
sodp_prog(2893, arith, [N,R], p2893(N,100000000000000000000,5,R), [p2893/4]).

:- set_prolog_flag(optimise, false).
p2894_q(f(a),Y).
p2894_q([X|_],f(a)).
p2894(f(a),a,R), atom(X) => R = yes.
p2894(g(X,X),_,R), nonvar(X) => true.
p2894(a,a,R) => R = X.
sodp_prog(2894, ssu, [f(a),K,R,Z,W], p2894(f(a),K,R), [p2894_q/2,p2894/3]).

:- set_prolog_flag(optimise, true).
p2895_q(X,1) :- nonvar(X).
p2895_q(g(a,b),a).
p2895_q(g(X,X),a) :- nonvar(X).
p2895(B,C) :- A = h(h(h(-1,'A b',[]),A,[C,A|B]),f(1),C), call((integer(1) =\= -(0))).
sodp_prog(2895, random, [X,Y], p2895(X,Y), [p2895_q/2,p2895/2]).

:- set_prolog_flag(optimise, true).
p2896_e(a,c,2).
p2896_e(a,d,5).
p2896_e(b,a,4).
p2896_e(b,c,3).
p2896_e(b,d,4).
:- table p2896_t/2 as subsumptive.
p2896_t(X,Y) :- p2896_e(X,Y,_).
p2896_t(X,Y) :- p2896_e(X,Z,_), p2896_t(Z,Y).
p2896(L,M) :- findall(x, p2896_t(_,_), L), findall(Y, p2896_t(a,b), M0), sort(M0, M).
sodp_prog(2896, tabled, [L,M], p2896(L,M), [p2896_e/3,p2896/2]).

:- set_prolog_flag(optimise, true).
p2897_q([X|_],g(a,b)).
p2897_q(_,Y).
p2897(B,-7r5) :- throw(oops).
p2897(C,B) :- p2897_q(B,C).
p2897(A,f(f(B))) :- ((C is ((C ^ 10) * msb(inf)), A is ((inf ^ 10) rem \(7))), (atomic(A) ; fail)).
sodp_prog(2897, random, [X,Y], p2897(X,Y), [p2897_q/2,p2897/2]).

:- set_prolog_flag(optimise, false).
p2898_q(f(X),f(f(c))).
p2898_q(_,f(f(c))).
p2898_q(_,_).
p2898_t(A,B) :- call((A, B)).
p2898_t(A,B) :- p2898_q(A,B), call((A, B)).
p2898(X,Y,E,C,L,Z) :- catch((p2898_t(X,Y), fail ; X = after), nomatch, true).
sodp_prog(2898, exc, [X,Y,E,C,L,Z], p2898(X,Y,E,C,L,Z), [p2898_q/2,p2898/6,p2898_t/2]).

:- set_prolog_flag(optimise, true).
p2899_q(1.0,a) :- !.
p2899_q(f(X),_).
p2899(C,h(1.5,g(A,B),-9223372036854775808)) :- (p2899_q(A,_) ; !, findall(B, ((string(B) ; !, B = b)), L)).
p2899(C,C) :- p2899_q(A,_).
sodp_prog(2899, random, [X,Y], p2899(X,Y), [p2899_q/2,p2899/2]).

:- set_prolog_flag(optimise, true).
p2900_q([x],f(a)) :- fail.
p2900_q(X,c) :- var(X).
p2900_q(b,a).
p2900_q(1r3,1).
p2900(C,c) :- ((C @> g(h(A,_,f),g(A,-7r5)), true) ; !, (2 =\= -5, (2 / 2) < C)).
p2900(0,C) :- B = -0.0, (p2900_q(C,B), integer(B) =< A).
sodp_prog(2900, random, [X,Y], p2900(X,Y), [p2900_q/2,p2900/2]).

:- set_prolog_flag(optimise, true).
p2901_q(1r3,f(f(c))).
p2901_q(2,a).
p2901_q(1r3,b).
p2901(1,[a],0).
p2901(b,b,1).
sodp_prog(2901, index, [K,V,I,Z], p2901(1,V,I), [p2901_q/2,p2901/3]).

:- set_prolog_flag(optimise, true).
p2902_q(_,123456789012345678901234567890).
p2902_q("ab",1.0) :- true.
p2902_q(1.0,Y) :- true.
p2902_q(_,Y).
p2902(1.0,[a],0) :- !.
p2902("ab","ab",1).
p2902(f(b),f(b),2).
p2902([],h(_,_,d),3) :- !.
sodp_prog(2902, index, [K,V,I,Z], p2902(K,f(a),I), [p2902_q/2,p2902/3]).

:- set_prolog_flag(optimise, true).
p2903_q(g(X,X),Y).
p2903_q(f(b),[]).
p2903(A,f(B)) :- ((-5 * B) =< 2.5 ; C = f([f])).
p2903(C,B) :- C = a, (throw(A), (\+ (p2903_q(a,C)) ; catch((B is \(max(A,2.5))), ball(E), (p2903_q(B,A))))).
sodp_prog(2903, random, [X,Y], p2903(X,Y), [p2903_q/2,p2903/2]).

:- set_prolog_flag(optimise, false).
p2904_q([X|_],[x]) :- true.
p2904_q(g(a,b),"ab") :- !.
p2904_q(f(b),f(f(c))).
p2904_q(f(b),123456789012345678901234567890).
p2904(123456789012345678901234567890,C) :- ((\+ (p2904_q(f(a),C)) ; call((var(A)))), (\+ (true), (compare(C, C, f(b)), true))).
p2904(f(h(-1,C,B)),_) :- call((p2904_q(C,_), !)).
sodp_prog(2904, random, [X,Y], p2904(X,Y), [p2904_q/2,p2904/2]).

:- set_prolog_flag(optimise, true).
p2905(0,A,B,R) :- (100000000000000000000 xor (9223372036854775807 /\ 1)) =< (inf / max(3,B)), R is A.
p2905(1,A,B,R) :- a < A, R is ((A * gcd(B,1)) / (max(100,0) * A)).
sodp_prog(2905, arith, [N,R], p2905(N,100000000000000000000,0,R), [p2905/4]).

:- set_prolog_flag(optimise, false).
p2906_q(g(a,b),f(a)).
p2906_q(1.0,1.0).
p2906([h(C,C,A)],C) :- B = f(g(1.0,1r3)), (((true ; !), throw(oops)), throw(oops)).
sodp_prog(2906, random, [X,Y], p2906(X,Y), [p2906_q/2,p2906/2]).

:- set_prolog_flag(optimise, false).
p2907_q(f(X),"ab").
p2907_q(1.0,1).
p2907_q([x],a).
p2907_q(X,[x]) :- nonvar(X).
p2907([h(B,C,1.5),""],c) :- (((-5 =\= (A ** 2) -> B is ((100 /\ C) + gcd(0,-5)) ; B = g(g(A,B),_)) ; !, \+ (p2907_q(a,B))) ; (findall(A, (B = f(-1)), L) -> (A \== f(B), p2907_q(A,A)) ; (A = 2 ; p2907_q(A,B)))).
p2907(C,f(B)) :- catch(((! -> p2907_q(f(a),A))), _, ((p2907_q(C,_), true))).
p2907(B,B) :- call((p2907_q(C,B))).
sodp_prog(2907, random, [X,Y], p2907(X,Y), [p2907_q/2,p2907/2]).

:- set_prolog_flag(optimise, true).
p2908_q(X,g(a,b)) :- nonvar(X).
p2908_q(c,f(f(c))).
p2908_q(X,f(f(c))) :- var(X).
p2908_q([X|_],Y).
p2908([a,b|T],a,0).
p2908([],[a,b|T],1).
p2908(h(a,b,c),b,2).
sodp_prog(2908, index, [K,V,I,Z], p2908(1.0,V,I), [p2908_q/2,p2908/3]).

:- set_prolog_flag(optimise, true).
p2909(X,Y,C) :- Y = A.
p2909(X,Y,B) :- X = [], Y = -7r5.
sodp_prog(2909, head, [_,Y,Z,U,W], p2909(_,Y,Z), [p2909/3]).

:- set_prolog_flag(optimise, true).
p2910_q(_,1).
p2910_q("ab","ab") :- fail.
p2910_q([x],_).
p2910_q([x],g(a,b)).
p2910_q([],g(a,b)).
p2910(1.0,a,0) :- true.
p2910(f(X),f(b),1).
p2910([a,b|T],1r3,2) :- p2910_q(a,_).
p2910(1.0,[H|T],3).
sodp_prog(2910, index, [K,V,I,Z], p2910(K,V,I), [p2910_q/2,p2910/3]).

:- set_prolog_flag(optimise, true).
p2911_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2911_w(_) :- shift(end).
p2911_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p2911_h(K, O) ; Out = [B|O], p2911_h(K, O) ).
p2911(O,Os,E,B) :- (p2911_h(p2911_w([1,2,3,4]), O), !).
sodp_prog(2911, shift, [O,Os,E,B], p2911(O,Os,E,B), [p2911/4,p2911_w/1,p2911_h/2]).

:- set_prolog_flag(optimise, true).
p2912(0,A,B,R) :- ( R is min(("a" // 2.5),max(2.5,sign(A))) -> true ; R = no ).
p2912(1,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
p2912(2,A,B,R) :- R is ((abs(-5) xor truncate(2.5)) ** 3).
sodp_prog(2912, arith, [N,R], p2912(N,3,0,R), [p2912/4]).

:- set_prolog_flag(optimise, false).
p2913_q(f(a),_).
p2913_q(2,2).
p2913_q(f(f(c)),1).
p2913(C,C) :- (true -> succ_x(100) >= B ; p2913_q(A,A)).
p2913(f(h(A,"ab","ab")),C) :- catch((B = C), _, (compare(A, B, C))).
p2913(B,f(g(A,C))) :- (p2913_q(A,B), fail).
sodp_prog(2913, random, [X,Y], p2913(X,Y), [p2913_q/2,p2913/2]).

:- set_prolog_flag(optimise, true).
p2914_q(X,"ab") :- nonvar(X).
p2914_q(X,f(f(c))) :- var(X).
p2914(h(-0.0,1.5,f(b)),f(f(B))) :- A = f(17), findall(A, ((throw(B) -> \+ (var(A)) ; catch((B = C), E, (A = g(C,[f]))))), A).
p2914(g("",[B,-0.0,123456789012345678901234567890]),B) :- ((B \== g("ab",C) ; C \== [B,g(c,A),-7r5|A]) -> p2914_q(A,_)).
p2914(f(f(C)),B) :- B = f(B), call((once((!)))).
sodp_prog(2914, random, [X,Y], p2914(X,Y), [p2914_q/2,p2914/2]).

:- set_prolog_flag(optimise, true).
p2915_e(a,a,5).
p2915_e(b,a,4).
p2915_e(b,b,2).
:- table p2915_t/1, p2915_u/1.
p2915_t(X) :- p2915_e(X,Y,_), tnot(p2915_t(Y)).
p2915_u(X) :- member(X,[a,b]), tnot(p2915_u(X)).
p2915(X,T) :- member(X,[a,b,c,d]), call_delays(p2915_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2915, tabled, [X,T], p2915(X,T), [p2915_e/3,p2915/2]).

:- set_prolog_flag(optimise, false).
p2916_q(b,f(f(c))).
p2916_q(c,_).
p2916_q(2,Y).
p2916_q([X|_],[x]).
p2916(C,C) :- B = h(g(A,B),[C,h(_,A,C)|A],h(A,f(C),[0,B])), (!, fail).
sodp_prog(2916, random, [X,Y], p2916(X,Y), [p2916_q/2,p2916/2]).

:- set_prolog_flag(optimise, true).
p2917_q([],g(a,b)).
p2917_q([X|_],_).
p2917(f(B),[[B,A],C]) :- C = 'A b', \+ ((string(B), p2917_q(C,B))).
p2917(1,B) :- catch((\+ (compare(B, C, C))), error(E,_), ((fail, fail))).
sodp_prog(2917, random, [X,Y], p2917(X,Y), [p2917_q/2,p2917/2]).

:- set_prolog_flag(optimise, true).
p2918_q(X,1.0) :- var(X).
p2918_q(1,[x]).
p2918_q(X,123456789012345678901234567890) :- var(X).
p2918(C,0) :- C = g(f(['A b',C,A]),C), p2918_q(A,A).
p2918(B,B) :- catch((((p2918_q(f(a),C) ; A \== [h(A,-0.0,A)|B]) -> (p2918_q(B,_) *-> true ; p2918_q(_,B)) ; (p2918_q(1,_), p2918_q(_,A)))), _, (((! -> B is min(random_float_x,1)), findall(A, (p2918_q(_,B)), B)))).
sodp_prog(2918, random, [X,Y], p2918(X,Y), [p2918_q/2,p2918/2]).

:- set_prolog_flag(optimise, true).
p2919_q([x],[x]) :- fail.
p2919_q(_,c).
p2919_q(f(X),f(a)) :- !.
p2919_t(A,B) :- must_be(integer, A).
p2919_t(A,B) :- p2919_q(A,B), number_codes(A, "3x").
p2919(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2919_t(X,Y), L), E, true).
sodp_prog(2919, exc, [X,Y,E,C,L,Z], p2919(X,Y,E,C,L,Z), [p2919_q/2,p2919/6,p2919_t/2]).

:- set_prolog_flag(optimise, true).
p2920(0,A,B,R) :- C = max(0,2.5), D is C + 1, R is B, R2 = D.
p2920(1,A,B,R) :- max(min(A,100),B) =< cot(3), R is succ_x(0).
sodp_prog(2920, arith, [N,R], p2920(N,2.5,2,R), [p2920/4]).

:- set_prolog_flag(optimise, false).
p2921_q(g(a,b),[x]) :- !.
p2921_q([x],1) :- fail.
?=>(p2921(X,K,R), (!, R = c)).
p2921(g(X,X),a,R), X > 0 => !, R = c.
sodp_prog(2921, qssu, [1.0,K,R,Z,W], p2921(1.0,K,R), [p2921_q/2,p2921/3]).

:- set_prolog_flag(optimise, false).
p2922(0,A,B,R) :- "a" =< (2.5 << 2), R is A.
p2922(1,A,B,R) :- R is (((100000000000000000000 rem 0) xor (A / 2)) << 3).
p2922(2,A,B,R) :- ((2 /\ 1) << 10) > msb(3), R is [1].
sodp_prog(2922, arith, [N,R], p2922(N,_,-1,R), [p2922/4]).

:- set_prolog_flag(optimise, false).
p2923_q(123456789012345678901234567890,1.0).
p2923_q(f(X),"ab") :- fail.
p2923_q(X,_) :- nonvar(X).
p2923([f("ab"),[],C|C],A) :- B = h(_,B,g(g(A,0),0)), (p2923_q(a,C), B is (sqrt(7) div 0)).
sodp_prog(2923, random, [X,Y], p2923(X,Y), [p2923_q/2,p2923/2]).

:- set_prolog_flag(optimise, true).
p2924_q(f(a),f(a)) :- true.
p2924_q([x],"ab").
p2924_q(g(a,b),1.0).
p2924_t(A,B) :- succ(A, 0).
p2924_t(A,B) :- p2924_q(A,B), must_be(integer, A).
p2924(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2924_t(X,Y), L), E, true).
sodp_prog(2924, exc, [X,Y,E,C,L,Z], p2924(X,Y,E,C,L,Z), [p2924_q/2,p2924/6,p2924_t/2]).

:- set_prolog_flag(optimise, true).
p2925_e(a,d,4).
p2925_e(b,b,4).
p2925_e(d,c,3).
:- table p2925_t/2 as subsumptive.
p2925_t(X,Y) :- p2925_e(X,Y,_).
p2925_t(X,Y) :- p2925_e(X,Z,_), p2925_t(Z,Y).
p2925(L,M) :- findall(x, p2925_t(_,_), L), findall(Y, p2925_t(b,Y), M0), sort(M0, M).
sodp_prog(2925, tabled, [L,M], p2925(L,M), [p2925_e/3,p2925/2]).

:- set_prolog_flag(optimise, false).
p2926_q([X|_],a).
p2926_q(2,f(b)).
p2926(B,g(17,h(-7r5,f,A))) :- ((throw(ball(_)) *-> (atomic(C), true) ; (p2926_q(f(a),C), fail)), ((A is "a" -> compare(B, B, f(-9223372036854775808)) ; compare(B, C, g(b,C))) *-> (C = g([f],B), cot(1.5) =< (2 xor 3)) ; findall(A, (!), C))).
sodp_prog(2926, random, [X,Y], p2926(X,Y), [p2926_q/2,p2926/2]).

:- set_prolog_flag(optimise, true).
p2927(0,A,B,R) :- 2 =< ((B div 0) /\ (pi xor 100)), R is (min((B << 2),(-5 ** -1)) div (3 ^ 2)).
p2927(1,A,B,R) :- C = 1.5, D is C + 1, R is 7, R2 = D.
p2927(2,A,B,R) :- (7 ** 0) =< A, R is ((gcd(100,2) + B) xor 7).
sodp_prog(2927, arith, [N,R], p2927(N,100000000000000000000,0.0,R), [p2927/4]).

:- set_prolog_flag(optimise, false).
p2928_e(a,b,2).
p2928_e(b,a,2).
p2928_e(b,b,3).
:- table p2928_t/1, p2928_u/1.
p2928_t(X) :- p2928_e(X,Y,_), tnot(p2928_t(Y)).
p2928_u(X) :- member(X,[a,b]), tnot(p2928_u(X)).
p2928(X,T) :- member(X,[a,b,c,d]), call_delays(p2928_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2928, tabled, [X,T], p2928(X,T), [p2928_e/3,p2928/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2929_d/1.
p2929_d(0).
p2929(L,M) :- findall(X, (p2929_d(X), retract(p2929_d(1)), asserta(p2929_d(8))), L), findall(Y, p2929_d(Y), M).
sodp_prog(2929, luv, [L,M], p2929(L,M), [p2929/2]).

:- set_prolog_flag(optimise, true).
p2930_q(b,[x]).
p2930_q([x],_).
p2930(f(A),-1) :- p2930_q(A,A).
p2930(f(c),A) :- catch((!), E, (is_list(C))).
p2930(A,1) :- \+ (abs(7) =< 7).
sodp_prog(2930, random, [X,Y], p2930(X,Y), [p2930_q/2,p2930/2]).

:- set_prolog_flag(optimise, true).
p2931_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2931_w(_) :- true.
p2931_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p2931_h(K, O) ; Out = [B|O], p2931_h(K, O) ).
p2931(O,Os,E,B) :- catch(p2931_h(p2931_w([2,1]), O), E, true).
sodp_prog(2931, shift, [O,Os,E,B], p2931(O,Os,E,B), [p2931/4,p2931_w/1,p2931_h/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2932_d/1.
p2932_d(0).
p2932(X,M) :- p2932_d(X), retract(p2932_d(0)), findall(Y, p2932_d(Y), M).
sodp_prog(2932, luv, [L,M], p2932(L,M), [p2932/2]).

:- set_prolog_flag(optimise, false).
p2933(0,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
p2933(1,A,B,R) :- C = 1.5, D is C + 1, R is B, R2 = D.
p2933(2,A,B,R) :- B =< (msb(2.5) * A), R is B.
p2933(3,A,B,R) :- catch(R is succ_x((100 xor (B ** -1))), error(E,C), R = caught(E,C)).
sodp_prog(2933, arith, [N,R], p2933(N,2.5,2,R), [p2933/4]).

:- set_prolog_flag(optimise, true).
p2934_q(g(X,X),f(a)).
p2934_q(c,"ab").
p2934_q(c,_).
p2934(f([C,-0.0|A]),B) :- ((p2934_q(_,_) ; !, compare(C, A, ["",a|A])) *-> (p2934_q(_,_) -> p2934_q(C,C)) ; findall(A, (A is max(C,3)), C)).
p2934(A,C) :- (B = 1, B = 1r3).
p2934(C,B) :- C = [], ((! -> A is (integer(nan) << -1)) -> catch((C = C), _, (B = f(C)))).
sodp_prog(2934, random, [X,Y], p2934(X,Y), [p2934_q/2,p2934/2]).

:- set_prolog_flag(optimise, false).
p2935_q(b,[x]).
p2935_q(a,a) :- fail.
p2935(A,A) :- B = h(A,g(g(B,A),h(B,C,[])),f(f(1))), (A = f(f(C)) *-> p2935_q(A,_) ; p2935_q(1,_)).
p2935(A,A) :- (((true ; !, B is C) ; (!, C is 100)), ((! *-> p2935_q(_,B) ; B = B) -> (A = [], p2935_q(f(a),A)) ; (C @> A -> p2935_q(f(a),_) ; p2935_q(A,_)))).
p2935(A,h(g(1.5,A),f(1r3),A)) :- (p2935_q(A,C) -> p2935_q(A,_)).
sodp_prog(2935, random, [X,Y], p2935(X,Y), [p2935_q/2,p2935/2]).

:- set_prolog_flag(optimise, false).
p2936_q(f(b),Y) :- fail.
p2936_q(1,_) :- !.
p2936_q(1r3,"ab").
p2936_q([X|_],[]).
p2936(f(B),A) :- C = f([B,f(A)|B]), (\+ (p2936_q(1,A)), (p2936_q(1,B), C = g(h(A,C,B),f(B)))).
p2936(A,A) :- (throw(ball(C)) -> \+ (p2936_q(_,_)) ; (p2936_q(B,B), ground(A))).
p2936(B,A) :- (number(C), string(B)).
sodp_prog(2936, random, [X,Y], p2936(X,Y), [p2936_q/2,p2936/2]).

:- set_prolog_flag(optimise, false).
p2937_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2937_w(_) :- shift(end).
p2937_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p2937_h(K, O) ; Out = [B|O], p2937_h(K, O) ).
p2937(O,Os,E,B) :- (p2937_h(p2937_w([]), O), !).
sodp_prog(2937, shift, [O,Os,E,B], p2937(O,Os,E,B), [p2937/4,p2937_w/1,p2937_h/2]).

:- set_prolog_flag(optimise, false).
p2938_q("ab",b).
p2938_q(_,_).
p2938(f(h(2,C,_)),h(-7r5,f(C),f(C))) :- A = f([[A,123456789012345678901234567890,A|C],-7r5]), ((throw(oops) -> findall(A, (A = h(A,A,B)), C) ; (true, B is (-5 xor C))), p2938_q(B,B)).
sodp_prog(2938, random, [X,Y], p2938(X,Y), [p2938_q/2,p2938/2]).

:- set_prolog_flag(optimise, true).
p2939_q(1r3,f(f(c))).
p2939_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), C, !), fail.
p2939_i(last,_,_,_,_).
p2939(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2939_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2939, cleanup, [X,S,C,Ex,Z,L,B], p2939(X,S,C,Ex,Z,L,B), [p2939_q/2,p2939/7,p2939_i/5]).

:- set_prolog_flag(optimise, false).
p2940(X,Y,B) :- !, X = b, A = f([-0.0]), Y = h(-9223372036854775808,f,g(B,B)).
p2940(X,Y,A) :- A = C, (0 div 3) =:= (C << 0), Y = B, Y = f(123456789012345678901234567890).
p2940(X,Y,C) :- X = 1.5, X = 17, compound(B), !.
sodp_prog(2940, head, [1.0,Y,Z,U,W], p2940(1.0,Y,Z), [p2940/3]).

:- set_prolog_flag(optimise, false).
p2941_q([],2).
p2941_q("ab",Y) :- fail.
p2941_q([],123456789012345678901234567890).
p2941_q(b,"ab").
p2941_q(1r3,"ab").
p2941(f(a),1.0,0).
p2941(1r3,b,1) :- true.
sodp_prog(2941, index, [K,V,I,Z], p2941(1.0,V,I), [p2941_q/2,p2941/3]).

:- set_prolog_flag(optimise, true).
p2942_q(123456789012345678901234567890,_).
p2942_q(1,123456789012345678901234567890).
?=>((p2942(_,_,R), X = Y), (fail)).
p2942(X,Z,R), X \== Y => p2942_q(X,R).
sodp_prog(2942, qssu, [[],K,R,Z,W], p2942([],K,R), [p2942_q/2,p2942/3]).

:- set_prolog_flag(optimise, false).
p2943_q([X|_],f(a)).
p2943_q(g(X,X),g(a,b)).
p2943_q(1r3,1).
p2943_q(c,1) :- !.
p2943(f(a),b,0).
p2943(X,"ab",1).
p2943(a,a,2) :- true.
sodp_prog(2943, index, [K,V,I,Z], p2943(K,h(Z,b,d),I), [p2943_q/2,p2943/3]).

:- set_prolog_flag(optimise, false).
p2944_q(b,c).
p2944_q(123456789012345678901234567890,a).
p2944_q([X|_],2).
p2944_t(A,B) :- atom_length(A, B).
p2944_t(A,B) :- B = x, assertz(atom_length(x,y)).
p2944(X,Y,E,C,L,Z) :- catch((p2944_t(X,Y), fail ; X = after), f(E,_,_), true).
sodp_prog(2944, exc, [X,Y,E,C,L,Z], p2944(X,Y,E,C,L,Z), [p2944_q/2,p2944/6,p2944_t/2]).

:- set_prolog_flag(optimise, true).
p2945(0,A,B,R) :- R is 2.
p2945(1,A,B,R) :- R is ((-5 + (-5 // 9223372036854775807)) rem 3).
sodp_prog(2945, arith, [N,R], p2945(N,1r3,-1,R), [p2945/4]).

:- set_prolog_flag(optimise, false).
p2946_q("ab",c).
p2946_q(1.0,f(b)).
p2946_q(1.0,[x]).
p2946_t(A,B) :- p2946_q(A,B).
p2946_t(A,B) :- p2946_q(A,B), undefined_p2946_x.
p2946(X,Y,E,C,L,Z) :- catch(catch(p2946_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(2946, exc, [X,Y,E,C,L,Z], p2946(X,Y,E,C,L,Z), [p2946_q/2,p2946/6,p2946_t/2]).

:- set_prolog_flag(optimise, true).
p2947_q(1,"ab").
p2947_q(a,a).
p2947(B,[B,g(B,A),[-1,[]]]) :- B = g(f('A b'),1.5), p2947_q(B,A).
p2947(f([-7r5,c,_]),f(-1)) :- (p2947_q(C,A) -> p2947_q(f(a),B)).
sodp_prog(2947, random, [X,Y], p2947(X,Y), [p2947_q/2,p2947/2]).

:- set_prolog_flag(optimise, true).
p2948_q(1r3,[x]).
p2948_q("ab",f(f(c))).
p2948(C,A) :- \+ (((true -> p2948_q(a,B)), call((B @< g(h(A,A,C),C))))).
p2948(h(B,"",g(C,C)),A) :- (string(C), p2948_q(_,A)).
p2948("",A) :- (integer(A), p2948_q(a,C)).
sodp_prog(2948, random, [X,Y], p2948(X,Y), [p2948_q/2,p2948/2]).

:- set_prolog_flag(optimise, true).
p2949_q([X|_],[x]) :- var(X).
p2949_q([X|_],f(a)).
p2949_q(f(f(c)),g(a,b)).
p2949_q(f(a),f(a)) :- true.
p2949_q([X|_],c).
p2949_q(X,g(a,b)) :- var(X).
p2949("ab",h(a,b,c),0) :- p2949_q(a,_).
p2949(1.0,"ab",1).
p2949(a,b,2).
p2949(a,g(X,b),3) :- !.
sodp_prog(2949, index, [K,V,I,Z], p2949(K,V,I), [p2949_q/2,p2949/3]).

:- set_prolog_flag(optimise, true).
p2950_q(a,"ab") :- !.
p2950_q(_,a).
p2950_q("ab",f(b)).
p2950_t(A,B) :- undefined_p2950_x.
p2950_t(A,B) :- B = x, assertz(atom_length(x,y)).
p2950(X,Y,E,C,L,Z) :- catch(catch(p2950_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(2950, exc, [X,Y,E,C,L,Z], p2950(X,Y,E,C,L,Z), [p2950_q/2,p2950/6,p2950_t/2]).

:- set_prolog_flag(optimise, true).
p2951_q(f(X),g(a,b)) :- var(X).
p2951_q(1,Y).
p2951_q(f(X),2).
p2951(A,B) :- p2951_q(C,B).
p2951(C,A) :- A = C, (C is (2 - (A * B)), p2951_q(a,A)).
sodp_prog(2951, random, [X,Y], p2951(X,Y), [p2951_q/2,p2951/2]).

:- set_prolog_flag(optimise, false).
p2952_q([X|_],b).
p2952_q(1r3,1).
p2952_q(a,c).
p2952_q(1r3,[]).
p2952(C,f("")) :- C = C, (((p2952_q(f(a),_) ; p2952_q(a,_)), (compare(A, C, [B|B]), compare(B, C, f(b)))) ; !, (once((A = ["",g(C,A),g(C,C)])) ; catch((p2952_q(a,C)), E, (fail)))).
p2952(-0.0,C) :- (findall(A, (integer(C)), A) -> p2952_q(A,C) ; findall(A, (B \== [-9223372036854775808]), C)).
sodp_prog(2952, random, [X,Y], p2952(X,Y), [p2952_q/2,p2952/2]).

:- set_prolog_flag(optimise, true).
p2953_q(X,123456789012345678901234567890) :- var(X).
p2953_q(f(X),f(a)).
p2953(A,C) :- (p2953_q(B,B) -> compare(C, A, [17,C,B|B]) ; p2953_q(C,A)).
p2953(A,"ab") :- p2953_q(C,A).
p2953(C,B) :- (p2953_q(A,A), p2953_q(B,A)).
sodp_prog(2953, random, [X,Y], p2953(X,Y), [p2953_q/2,p2953/2]).

:- set_prolog_flag(optimise, true).
p2954_q(1,c).
p2954_q(f(X),c) :- !.
p2954_q(g(X,X),_).
p2954_q(f(a),Y).
p2954(1r3,a,0) :- true.
p2954(a,g(a,X),1) :- true.
p2954(g(a,X),f(X),2).
p2954(1.0,f(a),3).
sodp_prog(2954, index, [K,V,I,Z], p2954(K,b,I), [p2954_q/2,p2954/3]).

:- set_prolog_flag(optimise, false).
p2955_q(a,b).
p2955_q([x],f(a)).
p2955(B,A) :- (call((compare(C, B, -1))), (C =< C ; A @=< h(f,1r3,C))).
sodp_prog(2955, random, [X,Y], p2955(X,Y), [p2955_q/2,p2955/2]).

:- set_prolog_flag(optimise, true).
p2956_q(123456789012345678901234567890,b).
p2956_q(1.0,[]).
p2956(-9223372036854775808,B) :- B = B, (p2956_q(A,B), findall(A, (C is (-5 * 3)), B)).
sodp_prog(2956, random, [X,Y], p2956(X,Y), [p2956_q/2,p2956/2]).

:- set_prolog_flag(optimise, true).
p2957_e(a,a,3).
p2957_e(a,b,2).
p2957_e(b,b,3).
:- table p2957_t/2 as subsumptive.
p2957_t(X,Y) :- p2957_e(X,Y,_).
p2957_t(X,Y) :- p2957_e(X,Z,_), p2957_t(Z,Y).
p2957(L,M) :- findall(x, p2957_t(_,b), L), findall(Y, p2957_t(a,Y), M0), sort(M0, M).
sodp_prog(2957, tabled, [L,M], p2957(L,M), [p2957_e/3,p2957/2]).

:- set_prolog_flag(optimise, false).
p2958_q(g(X,X),2).
p2958_q([],[x]).
p2958_q(f(X),"ab").
p2958_q(123456789012345678901234567890,2) :- fail.
p2958(A,f(2)) :- ((p2958_q(1,B) ; !), p2958_q(C,A)).
p2958([f(A),f(A)],[h(a,A,C)]) :- throw(oops).
p2958(B,A) :- throw(oops).
sodp_prog(2958, random, [X,Y], p2958(X,Y), [p2958_q/2,p2958/2]).

:- set_prolog_flag(optimise, false).
p2959_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2959_w(_) :- true.
p2959_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p2959_h(K, O) ; Out = [B|O], p2959_h(K, O) ).
p2959(O,Os,E,B) :- findall(x, p2959_h(p2959_w([2,1]), O), Os).
sodp_prog(2959, shift, [O,Os,E,B], p2959(O,Os,E,B), [p2959/4,p2959_w/1,p2959_h/2]).

:- set_prolog_flag(optimise, true).
p2960_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2960_w(_) :- shift(end).
p2960_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p2960_h(K, O) ; Out = [B|O], p2960_h(K, O) ).
p2960(O,Os,E,B) :- findall(x, p2960_h(p2960_w([1,2,3]), O), Os).
sodp_prog(2960, shift, [O,Os,E,B], p2960(O,Os,E,B), [p2960/4,p2960_w/1,p2960_h/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2961_d/1.
p2961_d(0).
p2961_d(1).
p2961_d(2).
p2961(L,M) :- findall(R-X, (clause(p2961_d(X), true, R0), retract(p2961_d(X)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2961_d(Y), M).
sodp_prog(2961, luv, [L,M], p2961(L,M), [p2961/2]).

:- set_prolog_flag(optimise, true).
p2962_q("ab",f(a)) :- fail.
p2962_q(1,"ab").
p2962_q(1r3,_) :- fail.
p2962(C,C) :- A = 1r3, ((catch((B = f(f(B))), _, (p2962_q(B,_))), catch((p2962_q(A,_)), error(E,_), (p2962_q(B,B)))) *-> ((p2962_q(A,C) -> fail ; compare(B, A, "ab")), (p2962_q(1,A) -> C = B)) ; catch(((compare(C, A, C) ; B = C)), error(E,_), ((C =@= B ; !, p2962_q(C,B))))).
p2962(A,B) :- \+ (catch(((fail *-> C \== g(g(B,C),f(C)) ; A = A)), E, ((C = A *-> p2962_q(_,_) ; ground(C))))).
p2962(A,[f(B),B,C]) :- findall(B, (call((p2962_q(B,_)))), A).
sodp_prog(2962, random, [X,Y], p2962(X,Y), [p2962_q/2,p2962/2]).

:- set_prolog_flag(optimise, true).
p2963(A,B,C) :- catch((b_getval(p2963_k2, A), nb_setval(p2963_k, 1.0), b_getval(p2963_k, C)), error(E,_), C = e(E)).
p2963(x,y,z).
sodp_prog(2963, global, [A,B,C], p2963(A,B,C), [p2963/3]).

:- set_prolog_flag(optimise, true).
p2964_q(f(X),_) :- fail.
p2964_q(2,1.0) :- true.
p2964_q(X,f(b)) :- var(X).
p2964(B,f(h(a,123456789012345678901234567890,c))) :- (((A /\ 7) < max(7,1) ; !) ; (B \== f(1.5), p2964_q(B,B))).
p2964(A,A) :- ((A @> g(B,[]) *-> A = h(h(B,A,b),[B,-1,A|B],1) ; true), findall(B, (atomic(B)), C)).
sodp_prog(2964, random, [X,Y], p2964(X,Y), [p2964_q/2,p2964/2]).

:- set_prolog_flag(optimise, false).
p2965_q(c,c).
p2965_q(X,a) :- var(X).
p2965(B,f(f(C))) :- C = g(g(c,h(B,A,C)),A), ((p2965_q(1,C), p2965_q(B,_)), (p2965_q(f(a),B), p2965_q(C,C))).
p2965(B,B) :- throw(oops).
sodp_prog(2965, random, [X,Y], p2965(X,Y), [p2965_q/2,p2965/2]).

:- set_prolog_flag(optimise, false).
p2966_q(c,f(a)).
p2966_q([],f(b)).
p2966(1.0,1r3) :- ((A is (truncate(B) mod C) -> true ; B =@= g(f(1.5),B)), (true, true)).
p2966(A,[f(B)]) :- throw(ball(_)).
sodp_prog(2966, random, [X,Y], p2966(X,Y), [p2966_q/2,p2966/2]).

:- set_prolog_flag(optimise, false).
p2967(X,Y,A) :- cot(1) =< (2.5 << 3), A = [B,17,1r3], X = B.
p2967(X,Y,a) :- !, X = [h(-0.0,f,A),f(c),f(B)].
p2967(X,Y,B) :- !, Y = h(h(A,C,B),[B],g(-9223372036854775808,'A b')), A = h(-7r5,h(_,A,1),c).
sodp_prog(2967, head, [[g(_,c)],Y,Z,U,W], p2967([g(_,c)],Y,Z), [p2967/3]).

:- set_prolog_flag(optimise, false).
p2968(A,B,C) :- catch((A = [], nb_setval(p2968_k2, B), nb_current(p2968_k2, C)), error(E,_), C = e(E)).
p2968(x,y,z).
sodp_prog(2968, global, [A,B,C], p2968(A,B,C), [p2968/3]).

:- set_prolog_flag(optimise, true).
p2969_e(a,c,5).
p2969_e(b,a,4).
p2969_e(c,a,3).
p2969_e(c,b,3).
p2969_e(c,c,5).
:- table p2969_t/2.
p2969_t(X,X) :- p2969_e(X,_,_).
p2969_t(X,Y) :- p2969_t(X,Z), p2969_e(Z,Y,_).
p2969(L) :- findall(X-Y, (p2969_t(X,Y)), L0), sort(L0, L).
p2969_c(X,Y) :- p2969_t(X,X).
sodp_prog(2969, tabled, [L,M], (p2969(L), findall(X-Y, p2969_c(X,Y), M0), sort(M0,M)), [p2969_e/3,p2969/1]).
