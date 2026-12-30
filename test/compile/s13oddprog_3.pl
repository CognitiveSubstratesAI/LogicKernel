% ORIGINAL: generated programs of test_s13oddprog_3_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, true).
p660_q(g(a,b),a).
p660_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, exit, writeq_x = writeq_x), fail.
p660_i(last,_,_,_,_).
p660(X,S,C,Ex,Z,L,B) :- catch((p660_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(660, cleanup, [X,S,C,Ex,Z,L,B], p660(X,S,C,Ex,Z,L,B), [p660_q/2,p660/7,p660_i/5]).

:- set_prolog_flag(optimise, false).
p661_e(a,b,1).
p661_e(b,a,3).
p661_e(b,b,2).
:- table p661_t(+,+,min).
p661_t(X,Y,D) :- p661_e(X,Y,D).
p661_t(X,Y,D) :- p661_t(X,Z,D1), p661_e(Z,Y,D2), D is D1+D2.
p661(L) :- findall(X-Y-D, p661_t(X,Y,D), L0), msort(L0, L).
sodp_prog(661, tabled, [L], p661(L), [p661_e/3,p661/1]).

:- set_prolog_flag(optimise, true).
p662_e(b,b,5).
p662_e(c,b,2).
:- table p662_t/1, p662_u/1.
p662_t(X) :- p662_e(X,Y,_), tnot(p662_t(Y)).
p662_u(a) :- tnot(p662_u(b)).
p662_u(b) :- tnot(p662_u(a)).
p662_u(c) :- true.
p662(X,T) :- member(X,[a,b,c,d]), call_delays(p662_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(662, tabled, [X,T], p662(X,T), [p662_e/3,p662/2]).

:- set_prolog_flag(optimise, true).
p663_q(2,a).
p663_q(a,_).
p663_q(2,f(f(c))).
p663(B,A) :- C = h(f([C,A,1r3|A]),h(f(B),f(B),g(-0.0,"")),-1), (p663_q(A,_) ; !, A is 100).
p663(A,C) :- p663_q(B,C).
sodp_prog(663, random, [X,Y], p663(X,Y), [p663_q/2,p663/2]).

:- set_prolog_flag(optimise, false).
p664(A,B,C) :- catch((b_setval(p664_k2, g([A],g("ab",c))), B = "ab", b_setval(p664_k2, -1), ( b_setval(p664_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p664(x,y,z).
sodp_prog(664, global, [A,B,C], p664(A,B,C), [p664/3]).

:- set_prolog_flag(optimise, true).
p665_q([],123456789012345678901234567890).
p665_q(f(X),_) :- fail.
p665_q(123456789012345678901234567890,g(a,b)) :- true.
p665_q(1r3,f(b)).
p665([a,b|T],a,0) :- !.
p665(h(a,b,c),[a,b|T],1).
p665(g(a,X),h(_,_,d),2).
p665(1.0,a,3).
p665(g(X,b),1r3,4) :- !.
sodp_prog(665, index, [K,V,I,Z], p665([a],V,I), [p665_q/2,p665/3]).

:- set_prolog_flag(optimise, false).
p666(0,A,B,R) :- ((A << 10) ^ 2) > (sign(B) // sign(A)), R is (-5 rem (max(2.5,2) << -1)).
p666(1,A,B,R) :- max((3 /\ B),A) > 100, R is ((B // A) /\ A).
p666(2,A,B,R) :- ( R is (100 >> max((a // a),2)) -> true ; R = no ).
p666(3,A,B,R) :- 100 > ((3 mod B) ^ 10), R is (B - (7 // (2.5 ^ 2))).
sodp_prog(666, arith, [N,R], p666(N,_,0.0,R), [p666/4]).

:- set_prolog_flag(optimise, true).
p667_q(f(f(c)),c) :- fail.
p667_q(1r3,"ab").
p667(C,A) :- (p667_q(C,A) -> p667_q(C,C) ; p667_q(C,_)).
p667(B,C) :- A = f(1.5), call((p667_q(B,_), !)).
sodp_prog(667, random, [X,Y], p667(X,Y), [p667_q/2,p667/2]).

:- set_prolog_flag(optimise, true).
p668_q(_,b) :- !.
p668_q([x],f(f(c))).
p668_q([],"ab").
p668_q(f(f(c)),f(f(c))) :- !.
p668(B,[B]) :- (p668_q(_,B) *-> true ; A @< g(f(a),f([]))).
p668(1.5,B) :- B = h([1.0,f(-9223372036854775808)],h(B,h(f,A,C),[B|B]),A), ((p668_q(C,C) -> (p668_q(_,B), C @< A) ; (fail ; p668_q(B,C))), call((fail ; !, p668_q(A,B)))).
p668(B,B) :- throw(A).
sodp_prog(668, random, [X,Y], p668(X,Y), [p668_q/2,p668/2]).

:- set_prolog_flag(optimise, false).
p669_q(1.0,g(a,b)).
p669_q(c,Y).
p669_q(1.0,Y).
p669(f(A),A) :- A = A, (true -> C = 1.5).
p669(C,'A b') :- C = [C,C], (compare(A, A, f(1)) *-> p669_q(_,C) ; p669_q(B,_)).
sodp_prog(669, random, [X,Y], p669(X,Y), [p669_q/2,p669/2]).

:- set_prolog_flag(optimise, true).
p670(A,B,C) :- catch((nb_current(p670_k, A), b_getval(p670_k, B), b_setval(p670_k, h(f(C),1r3,C))), error(E,_), C = e(E)).
p670(x,y,z).
sodp_prog(670, global, [A,B,C], p670(A,B,C), [p670/3]).

:- set_prolog_flag(optimise, true).
p671_e(a,a,5).
p671_e(b,a,5).
p671_e(b,c,3).
:- table p671_t/2.
p671_t(X,Y) :- p671_e(X,Y,_).
p671_t(X,Y) :- p671_t(X,Z), p671_t(Z,Y).
p671(L) :- findall(X-Y, (p671_t(X,Y)), L0), sort(L0, L).
p671_c(X,Y) :- p671_t(a,Y).
sodp_prog(671, tabled, [L,M], (p671(L), findall(X-Y, p671_c(X,Y), M0), sort(M0,M)), [p671_e/3,p671/1]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, codes).
p672("ab", X) :- X = "cd".
p672(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(672, flags, [A,B], p672(A,B), [p672/2]).

:- set_prolog_flag(optimise, true).
p673_q("ab",1.0).
p673_q(g(X,X),[]).
p673_q(b,a).
p673(f("ab"),B) :- C = f(f(g(2,C))), p673_q(B,_).
p673(C,A) :- p673_q(C,_).
p673(f(h(C,f,-7r5)),A) :- ((p673_q(a,A), p673_q(_,_)) *-> (true *-> true ; C = f(g([],A))) ; (p673_q(A,B) ; !, C @> h(h(B,C,1.5),h(2,B,C),[C|A]))).
sodp_prog(673, random, [X,Y], p673(X,Y), [p673_q/2,p673/2]).

:- set_prolog_flag(optimise, true).
p674_q(g(X,X),1.0).
p674_q(c,1r3).
p674(h(C,g(f,A),[B|A]),C) :- call((p674_q(_,B))).
p674(A,g([C|B],g(B,A))) :- p674_q(B,B).
sodp_prog(674, random, [X,Y], p674(X,Y), [p674_q/2,p674/2]).

:- set_prolog_flag(optimise, false).
p675_q(f(X),"ab") :- !.
p675_q(f(f(c)),[x]).
p675_q([x],f(a)).
p675_q([X|_],[x]) :- !.
p675(C,h(A,c,[_,A])) :- C = B, ((p675_q(a,B), !) -> (! *-> A = f("ab") ; p675_q(f(a),C)) ; (B is B, B = B)).
p675(g(f(-7r5),""),B) :- ((\+ (!) ; (B is ((-5 ^ 2) * sign(100)) -> nonvar(A))) ; p675_q(C,C)).
sodp_prog(675, random, [X,Y], p675(X,Y), [p675_q/2,p675/2]).

:- set_prolog_flag(optimise, true).
p676(0,A,B,R) :- C = truncate("a"), D is C + 1, R is 2.5, R2 = D.
p676(1,A,B,R) :- R is gcd(A,(1 rem B)).
sodp_prog(676, arith, [N,R], p676(N,-7,0.0,R), [p676/4]).

:- set_prolog_flag(optimise, false).
p677_e(a,b,5).
p677_e(a,d,3).
p677_e(c,d,2).
p677_e(d,a,3).
:- table p677_t(+,+,last).
p677_t(X,Y,D) :- p677_e(X,Y,D).
p677(L) :- findall(X-Y-D, p677_t(X,Y,D), L0), msort(L0, L).
sodp_prog(677, tabled, [L], p677(L), [p677_e/3,p677/1]).

:- set_prolog_flag(optimise, false).
p678_q(f(f(c)),123456789012345678901234567890).
p678_q(b,1).
p678_q(g(a,b),Y).
p678_q(X,b) :- nonvar(X).
p678(B,g(b,_)) :- C = C, ((B @> f(A), (1 / -5) =:= (7 ^ -1)), \+ (A = C)).
p678([g(A,"ab"),"",[[],C,B|B]],B) :- throw(oops).
p678(B,-0.0) :- (C = f([C|B]) -> p678_q(C,A) ; p678_q(1,_)).
sodp_prog(678, random, [X,Y], p678(X,Y), [p678_q/2,p678/2]).

:- set_prolog_flag(optimise, true).
p679_q(123456789012345678901234567890,Y).
p679_q(1r3,f(a)).
p679(a,Z,R), X == a => p679_q(X,R).
?=>((p679("ab",a,R), X = Y), (R = H-T)).
?=>((p679(X,a,R), X == a), (R = H-T)).
?=>((p679([],a,R), X > 0), (R = f(X,Y))).
sodp_prog(679, qssu, [f(Z),K,R,Z,W], p679(f(Z),K,R), [p679_q/2,p679/3]).

:- set_prolog_flag(optimise, true).
p680_q(1,1r3).
p680_q(f(f(c)),[x]).
p680_q(2,[x]).
p680_q(b,f(a)).
p680(B,A) :- (A \=@= h(h(A,1r3,A),C,B) ; C = 17).
p680(B,h(h(1.0,A,B),[B],123456789012345678901234567890)) :- (\+ (C = h(17,B,1.0)) *-> (true -> A = 0) ; (A = [f(B),1r3|B] -> true)).
p680(g(f(B),f(A)),C) :- (p680_q(B,B), p680_q(A,B)).
sodp_prog(680, random, [X,Y], p680(X,Y), [p680_q/2,p680/2]).

:- set_prolog_flag(optimise, true).
p681(A,B,C) :- catch((nb_current(p681_k, A), b_getval(p681_k2, B), nb_delete(p681_k2)), error(E,_), C = e(E)).
p681(x,y,z).
sodp_prog(681, global, [A,B,C], p681(A,B,C), [p681/3]).

:- set_prolog_flag(optimise, true).
p682_q([],f(b)).
p682_q(f(X),1r3).
p682_q(123456789012345678901234567890,f(a)).
p682([],f(X),0).
p682(1r3,g(a,X),1) :- p682_q(a,_).
p682(g(a,X),h(_,_,d),2) :- p682_q(a,_).
p682(b,f(a),3).
sodp_prog(682, index, [K,V,I,Z], p682(h(Z,b,d),V,I), [p682_q/2,p682/3]).

:- set_prolog_flag(optimise, true).
p683_q([x],a).
p683_q(f(a),1r3).
p683(1.5,h(g(A,A),A,-9223372036854775808)) :- p683_q(A,_).
p683(C,B) :- (p683_q(B,_), \+ (\+ (C = [g(C,_),f(A),f(B)]))).
sodp_prog(683, random, [X,Y], p683(X,Y), [p683_q/2,p683/2]).

:- set_prolog_flag(optimise, true).
p684(0,A,B,R) :- 3 > 3, R is ((3 * sqrt(max_tagged_integer)) /\ 100000000000000000000).
p684(1,A,B,R) :- A > A, R is ((gcd(2,0) ** 1) >> 0).
sodp_prog(684, arith, [N,R], p684(N,100000000000000000000,0,R), [p684/4]).

:- set_prolog_flag(optimise, true).
p685_q(g(a,b),f(b)).
p685_q(_,2).
p685(f(X),a,R), X > 0 => R = f(X,Y).
p685("ab",_,R), nonvar(X) => p685_q(X,R).
p685(_,Z,R), integer(X) => (R = 1 ; R = 2).
sodp_prog(685, ssu, [1,K,R,Z,W], p685(1,K,R), [p685_q/2,p685/3]).

:- set_prolog_flag(optimise, false).
p686_q(b,Y) :- fail.
p686_q(b,[x]).
p686_q(g(X,X),[x]) :- var(X).
p686(C,B) :- (call((true)), catch((!), ball(E), (p686_q(A,B)))).
p686(A,A) :- \+ (((B = A, !), findall(A, (B = h(g(A,A),A,C)), L))).
sodp_prog(686, random, [X,Y], p686(X,Y), [p686_q/2,p686/2]).

:- set_prolog_flag(optimise, false).
p687_q(X,1.0) :- var(X).
p687_q([X|_],c).
p687_q([],a).
p687_q(_,2).
p687(1r3,[a],0) :- p687_q(a,_).
p687(h(_,_,d),a,1).
sodp_prog(687, index, [K,V,I,Z], p687(K,g(a,Z),I), [p687_q/2,p687/3]).

:- set_prolog_flag(optimise, false).
p688_q(f(X),2).
p688_q(1,b).
p688(-7r5,g(g(C,123456789012345678901234567890),h(c,-7r5,2))) :- p688_q(C,B).
p688(1r3,C) :- C = g([f(B)|B],h(g(1,C),g(1.5,A),f(_))), ((C \== g(g(C,"ab"),A) ; true) -> throw(ball(_))).
sodp_prog(688, random, [X,Y], p688(X,Y), [p688_q/2,p688/2]).

:- set_prolog_flag(optimise, true).
p689_q(f(X),Y).
p689_q(a,1.0).
p689_q(g(a,b),b).
p689_q(_,c).
p689_q(g(X,X),[]).
p689(1,_,0).
p689(b,a,1) :- !.
p689([],g(X,b),2) :- p689_q(a,_).
sodp_prog(689, index, [K,V,I,Z], p689("ab",f(Z),I), [p689_q/2,p689/3]).

:- set_prolog_flag(optimise, true).
p690(A,B,C) :- catch((nb_current(p690_k, A), b_getval(p690_k, B), ( b_setval(p690_k2, f(C)), fail ; true ), b_getval(p690_k, A)), error(E,_), C = e(E)).
p690(x,y,z).
sodp_prog(690, global, [A,B,C], p690(A,B,C), [p690/3]).

:- set_prolog_flag(optimise, false).
p691_q(a,f(b)).
p691_q([x],c).
p691(b,a,R), (X == a ; X == b) => (R = 1 ; R = 2).
p691([],a,R) => R = yes.
p691(b,a,R), X > 0 => R = H-T.
sodp_prog(691, ssu, [7,K,R,Z,W], p691(7,K,R), [p691_q/2,p691/3]).

:- set_prolog_flag(optimise, true).
p692_q([X|_],[x]).
p692_q(a,f(b)).
p692_q(1,_).
p692(h([C,_,C],f(C),A),-1) :- throw(ball(_)).
p692(C,B) :- catch((p692_q(f(a),C)), _, (compare(A, A, f(B)))).
sodp_prog(692, random, [X,Y], p692(X,Y), [p692_q/2,p692/2]).

:- set_prolog_flag(optimise, false).
p693(X,Y,B) :- Y = B, !, B =\= (100 * C).
p693(X,Y,B) :- A = f(A), Y = f(B), A @=< h([B,_],[1.5,A],-9223372036854775808).
sodp_prog(693, head, [[U|W],g(U,W),Z,U,W], p693([U|W],g(U,W),Z), [p693/3]).

:- set_prolog_flag(optimise, false).
p694_q([X|_],g(a,b)) :- !.
p694_q(_,Y).
p694_q(123456789012345678901234567890,a) :- !.
p694_q(g(X,X),_) :- !.
p694_q(1,f(a)) :- fail.
p694_q(f(f(c)),g(a,b)).
p694(123456789012345678901234567890,f(a),0).
p694(h(a,b,c),_,1).
sodp_prog(694, index, [K,V,I,Z], p694(1r3,V,I), [p694_q/2,p694/3]).

:- set_prolog_flag(optimise, true).
p695_q(g(X,X),1r3).
p695_q(f(b),g(a,b)).
p695_q(1.0,f(b)).
p695_q(f(a),Y) :- fail.
p695(1r3,b,0) :- !.
p695([H|T],1r3,1).
p695([H|T],1r3,2) :- true.
sodp_prog(695, index, [K,V,I,Z], p695(K,1r3,I), [p695_q/2,p695/3]).

:- set_prolog_flag(optimise, false).
p696_q("ab",b).
p696_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, member(X,[1,2,3]), throw(from_cleanup)), fail.
p696_i(last,_,_,_,_).
p696(X,S,C,Ex,Z,L,B) :- catch((p696_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(696, cleanup, [X,S,C,Ex,Z,L,B], p696(X,S,C,Ex,Z,L,B), [p696_q/2,p696/7,p696_i/5]).

:- set_prolog_flag(optimise, false).
p697_q(X,1.0) :- var(X).
p697_q(X,[x]) :- nonvar(X).
p697_q(2,[x]).
p697_t(A,B) :- atom_length(A, B).
p697_t(A,B) :- A = 1, throw(f(A,B,_)).
p697(X,Y,E,C,L,Z) :- catch(findall(X-Y, p697_t(X,Y), L), E, true).
sodp_prog(697, exc, [X,Y,E,C,L,Z], p697(X,Y,E,C,L,Z), [p697_q/2,p697/6,p697_t/2]).

:- set_prolog_flag(optimise, false).
p698_q([x],f(b)) :- fail.
p698_q(X,[x]) :- var(X).
p698_q(2,b).
p698(A,C) :- A = h(g(f(C),123456789012345678901234567890),h(g(b,B),h(0,C,a),g(C,a)),C), catch((p698_q(_,_)), ball(E), (true)).
p698(C,A) :- ((C = 0 ; string(C)), catch((C is cot(\(A))), _, (fail))).
sodp_prog(698, random, [X,Y], p698(X,Y), [p698_q/2,p698/2]).

:- set_prolog_flag(optimise, false).
p699_e(a,a,2).
p699_e(b,b,3).
:- table p699_t/1, p699_u/1.
p699_t(X) :- p699_e(X,Y,_), tnot(p699_t(Y)).
p699_u(a) :- tnot(p699_u(b)).
p699_u(b) :- tnot(p699_u(a)).
p699_u(c) :- undefined.
p699(X,T) :- member(X,[a,b,c,d]), call_delays(p699_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(699, tabled, [X,T], p699(X,T), [p699_e/3,p699/2]).

:- set_prolog_flag(optimise, true).
p700_q(1r3,1.0).
p700_q(f(X),f(b)) :- nonvar(X).
p700_q([x],Y).
p700_q(f(X),a).
p700_q(a,f(b)) :- !.
p700([a,b|T],123456789012345678901234567890,0).
p700(f(a),[a],1) :- p700_q(a,_).
sodp_prog(700, index, [K,V,I,Z], p700("ab",V,I), [p700_q/2,p700/3]).

:- set_prolog_flag(optimise, true).
p701_q(c,123456789012345678901234567890).
p701_q(a,g(a,b)).
p701_q(X,2) :- var(X).
p701(C,h(1.0,1,f(1))) :- C = f(f(g(-0.0,C))), ((p701_q(B,C), (A is gcd(2.5,max(3,B)) ; !, compare(B, A, [_,"",C]))) -> (findall(B, (p701_q(B,_)), L), p701_q(B,B)) ; (throw(oops) -> (C = [f(A)] *-> A is ((0 ^ 10) >> e) ; B is succ_x(A)) ; call((p701_q(B,C))))).
p701(h(g(C,-9223372036854775808),C,f(_)),f(B)) :- (p701_q(C,_) -> (! -> p701_q(1,_)) ; (C = [f(a),f(A)], var(A))).
p701(A,B) :- (p701_q(A,C) ; \+ (p701_q(f(a),B))).
sodp_prog(701, random, [X,Y], p701(X,Y), [p701_q/2,p701/2]).

:- set_prolog_flag(optimise, false).
p702_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p702_w(_) :- shift(end).
p702_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p702_h(K, O) ; Out = [B|O], p702_h(K, O) ).
p702(O,Os,E,B) :- catch(p702_h(p702_w([2,1]), O), E, true).
sodp_prog(702, shift, [O,Os,E,B], p702(O,Os,E,B), [p702/4,p702_w/1,p702_h/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p703_d/1.
p703_d(0).
p703_d(1).
p703_d(2).
p703_d(3).
p703(L,M) :- findall(X, (p703_d(X), retract(p703_d(0)), retractall(p703_d(_))), L), findall(Y, p703_d(Y), M).
sodp_prog(703, luv, [L,M], p703(L,M), [p703/2]).

:- set_prolog_flag(optimise, true).
p704_q(b,g(a,b)) :- true.
p704_q(1,f(b)).
p704_q(a,f(b)).
p704(B,B) :- p704_q(A,B).
p704(B,C) :- ((p704_q(_,B), 2.5 > (nan rem 1)) *-> catch((p704_q(f(a),B)), ball(E), (p704_q(a,C))) ; call(p704_q, B, C)).
p704(-9223372036854775808,B) :- call((call((throw(ball(A)))))).
sodp_prog(704, random, [X,Y], p704(X,Y), [p704_q/2,p704/2]).

:- set_prolog_flag(optimise, false).
p705_e(a,b,3).
p705_e(b,a,2).
p705_e(b,b,4).
p705_e(c,c,5).
:- table p705_t/1, p705_u/1.
p705_t(X) :- p705_e(X,Y,_), tnot(p705_t(Y)).
p705_u(a) :- tnot(p705_u(b)).
p705_u(b) :- tnot(p705_u(a)).
p705_u(c) :- tnot(p705_u(a)).
p705(X,T) :- member(X,[a,b,c,d]), call_delays(p705_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(705, tabled, [X,T], p705(X,T), [p705_e/3,p705/2]).

:- set_prolog_flag(optimise, true).
p706_q(a,1.0).
p706_q("ab","ab").
p706_q(g(X,X),b).
p706_q(a,b).
p706(g(1,f(B)),g(0,f(-7r5))) :- B = f([f(B),1,[A,A|A]|C]), ((call((A = g(h(B,A,f),B))), findall(A, (!), A)) ; !, ((p706_q(A,A) -> true) -> (p706_q(A,C), B @> C))).
p706(A,g([A|A],f(-9223372036854775808))) :- (p706_q(A,C), (!, true)).
sodp_prog(706, random, [X,Y], p706(X,Y), [p706_q/2,p706/2]).

:- set_prolog_flag(optimise, true).
p707_q(X,_) :- var(X).
p707_q(2,123456789012345678901234567890) :- fail.
p707_q(g(X,X),1.0).
p707(B,C) :- B = A, call((p707_q(C,_), !)).
p707(B,b) :- A = f(f(g(_,b))), ((C - C) =< 3 -> p707_q(a,A) ; p707_q(B,C)).
sodp_prog(707, random, [X,Y], p707(X,Y), [p707_q/2,p707/2]).

:- set_prolog_flag(optimise, false).
p708_q(f(a),1r3).
p708_q(f(X),_) :- fail.
p708(B,h(h(0,-1,1.5),g(-1,2),h(-7r5,-7r5,C))) :- C = "ab", call((A = f(f(_)))).
sodp_prog(708, random, [X,Y], p708(X,Y), [p708_q/2,p708/2]).

:- set_prolog_flag(optimise, true).
p709_e(a,c,5).
:- table p709_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p709_t(X,Y,D) :- p709_e(X,Y,D).
p709_t(X,Y,D) :- p709_t(X,Z,D1), p709_e(Z,Y,D2), D is D1+D2.
p709(L) :- findall(X-Y-D, p709_t(X,Y,D), L0), msort(L0, L).
sodp_prog(709, tabled, [L], p709(L), [p709_e/3,p709/1]).

:- set_prolog_flag(optimise, true).
p710_q(X,b) :- var(X).
p710_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p710_q(_,X), fail, fail), X > 1.
p710_i(last,_,_,_,_).
p710(X,S,C,Ex,Z,L,B) :- catch(once(p710_i(X,S,C,Ex,Z)), B, true).
sodp_prog(710, cleanup, [X,S,C,Ex,Z,L,B], p710(X,S,C,Ex,Z,L,B), [p710_q/2,p710/7,p710_i/5]).

:- set_prolog_flag(optimise, false).
p711_q(g(X,X),g(a,b)) :- nonvar(X).
p711_q(1r3,f(f(c))).
p711(f(1),B) :- C = [f(f(c))|C], (once((nonvar(B))) -> throw(ball(B)) ; (!, C = f(h("",b,-9223372036854775808)))).
p711(C,B) :- call((B = g(g(-0.0,A),_))).
sodp_prog(711, random, [X,Y], p711(X,Y), [p711_q/2,p711/2]).

:- set_prolog_flag(optimise, false).
p712(A,B,C) :- catch((( nb_setval(p712_k2, f(A)), fail ; true ), ( nb_setval(p712_k2, f(B)), fail ; true ), nb_current(p712_k, C), ( b_setval(p712_k2, f(A)), fail ; true )), error(E,_), C = e(E)).
p712(x,y,z).
sodp_prog(712, global, [A,B,C], p712(A,B,C), [p712/3]).

:- set_prolog_flag(optimise, true).
p713_q(f(a),2).
p713_q(f(b),_).
p713_q(b,[]).
p713_q(_,2).
p713([H|T],f(f(X)),0) :- p713_q(a,_).
p713([a,b|T],X,1).
sodp_prog(713, index, [K,V,I,Z], p713(K,"ab",I), [p713_q/2,p713/3]).

:- set_prolog_flag(optimise, true).
p714_q([],"ab").
p714_q(1r3,f(f(c))) :- !.
p714_q(1,123456789012345678901234567890).
p714_q(f(f(c)),1).
p714_q(X,a) :- var(X).
p714(123456789012345678901234567890,1r3,0) :- p714_q(a,_).
p714(123456789012345678901234567890,h(a,b,c),1) :- true.
p714(f(X),[a],2).
p714("ab",a,3).
p714(h(_,_,d),f(b),4) :- true.
sodp_prog(714, index, [K,V,I,Z], p714(g(a,Z),V,I), [p714_q/2,p714/3]).

:- set_prolog_flag(optimise, true).
p715_q(1.0,Y).
p715_q(123456789012345678901234567890,1.0).
?=>((p715(f(a),Z,R), X = Y), (R = H-T)).
p715([H|T],K,R) => !, R = c.
sodp_prog(715, qssu, [7,K,R,Z,W], p715(7,K,R), [p715_q/2,p715/3]).

:- set_prolog_flag(optimise, false).
p716_q(f(X),f(f(c))).
p716_q([X|_],c).
p716_q(c,[x]).
p716_q(1r3,_).
p716(1r3,h(h(B,0,A),B,[123456789012345678901234567890])) :- ((call(;, p716_q(A,_), true), (true -> ! ; compare(C, B, h(C,B,-9223372036854775808)))), ((3 =\= 1 ; !), (p716_q(1,A) *-> true ; C = h([2,C],_,f(B))))).
p716([h(1.5,C,c)|B],B) :- once((B = "ab")).
sodp_prog(716, random, [X,Y], p716(X,Y), [p716_q/2,p716/2]).

:- set_prolog_flag(optimise, true).
p717_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p717_w(_) :- shift(end).
p717_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p717_h(K, O) ; Out = [B|O], p717_h(K, O) ).
p717(O,Os,E,B) :- catch(p717_h(p717_w([2,1]), O), E, true).
sodp_prog(717, shift, [O,Os,E,B], p717(O,Os,E,B), [p717/4,p717_w/1,p717_h/2]).

:- set_prolog_flag(optimise, true).
p718_q([],f(f(c))).
p718_q("ab",1).
p718_q(f(a),123456789012345678901234567890).
p718_q(1.0,g(a,b)).
p718('A b',C) :- (throw(C) ; (catch((!), ball(E), (p718_q(f(a),_))) ; !, (p718_q(A,_) *-> A = -1 ; atom(C)))).
sodp_prog(718, random, [X,Y], p718(X,Y), [p718_q/2,p718/2]).

:- set_prolog_flag(optimise, true).
p719(X,Y,g(g("",h(-9223372036854775808,_,"ab")),B)) :- X = [f("ab"),[B,f,C],""|B], C is (1.5 * (2.5 rem B)), A = h(f(C),g(B,2),c).
p719(X,Y,B) :- Y = h(A,f(C),-0.0), A = h([C,C|B],f(C),1.5), Y = g(f(C),[-7r5,"ab"]).
p719(X,Y,c) :- A = "ab", !, compare(A, B, f(C)), X = C, A = _.
sodp_prog(719, head, [f(f(-9223372036854775808)),f(f(_)),Z,U,W], p719(f(f(-9223372036854775808)),f(f(_)),Z), [p719/3]).

:- set_prolog_flag(optimise, false).
p720_q(_,b) :- !.
p720_q(g(a,b),f(a)).
p720_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), fail, fail), throw(after).
p720_i(last,_,_,_,_).
p720(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p720_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(720, cleanup, [X,S,C,Ex,Z,L,B], p720(X,S,C,Ex,Z,L,B), [p720_q/2,p720/7,p720_i/5]).

:- set_prolog_flag(optimise, true).
p721_q([x],f(b)).
p721_q([X|_],b) :- fail.
p721_q(X,[]) :- nonvar(X).
p721(h(B,[C],A),C) :- p721_q(C,A).
p721(A,B) :- B = -9223372036854775808, (((1r3 =\= (-5 /\ 3), p721_q(B,A)) ; (! -> C is 1 ; A == "")) -> catch((catch((B = g(a,[A,B])), E, (p721_q(a,A)))), error(E,_), (once((p721_q(f(a),C)))))).
p721(B,C) :- p721_q(C,_).
sodp_prog(721, random, [X,Y], p721(X,Y), [p721_q/2,p721/2]).

:- set_prolog_flag(optimise, true).
p722_q(a,[x]).
p722_q(2,_).
p722_q(c,2) :- true.
p722([A,_,-7r5],B) :- (throw(ball(A)) -> catch(((float(C) *-> B is 2.5 ; fail)), ball(E), (throw(ball(A))))).
sodp_prog(722, random, [X,Y], p722(X,Y), [p722_q/2,p722/2]).

:- set_prolog_flag(optimise, true).
p723_q(1r3,a).
p723_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, p723_q(a,X), nb_setval(p723_v, done)), X > 1.
p723_i(last,_,_,_,_).
p723(X,S,C,Ex,Z,L,B) :- catch((p723_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(723, cleanup, [X,S,C,Ex,Z,L,B], p723(X,S,C,Ex,Z,L,B), [p723_q/2,p723/7,p723_i/5]).

:- set_prolog_flag(optimise, false).
p724(X,Y,[g(A,f)]) :- X = 1, C is min(2.5,(C + 3)), Y = [g(C,1),h(C,B,1),f(2)|A], !, X = B.
p724(X,Y,g(B,f)) :- A = g(B,B), A is (-5 / -5).
sodp_prog(724, head, [[U|W],Y,Z,U,W], p724([U|W],Y,Z), [p724/3]).

:- set_prolog_flag(optimise, true).
p725(X,Y,h(B,g(_,f(a)),f([0,_,A|C]))) :- X = h(g('A b','A b'),1r3,[C]), !.
p725(X,Y,B) :- A = g(f(C),g(-1,C)), X = 17, !.
sodp_prog(725, head, [X,1.5,Z,U,W], p725(X,1.5,Z), [p725/3]).

:- set_prolog_flag(optimise, false).
p726_q(X,1) :- var(X).
p726_q(2,"ab").
p726_q(123456789012345678901234567890,f(b)).
p726(C,A) :- C = g([f,h(C,c,-1)|A],B), (p726_q(1,C) *-> p726_q(B,_) ; B =@= "ab").
p726(A,C) :- p726_q(B,B).
sodp_prog(726, random, [X,Y], p726(X,Y), [p726_q/2,p726/2]).

:- set_prolog_flag(optimise, false).
p727_q(b,c).
p727_q(X,1r3) :- var(X).
?=>((p727(f(X),_,R), integer(X)), (fail)).
?=>((p727(_,Z,R), X = Y), (throw(ball(X)))).
sodp_prog(727, qssu, [b,K,R,Z,W], p727(b,K,R), [p727_q/2,p727/3]).

:- set_prolog_flag(optimise, true).
p728_q(1,1).
p728_q(1,a) :- !.
p728_q(X,Y) :- var(X).
p728(f(""),B) :- (B is (1 / (2.5 mod 100)), p728_q(C,_)).
p728(B,g(f(1.0),g(A,""))) :- throw(ball(A)).
p728(A,1) :- ignore(((A = g(_,1.5), -(1) >= (B - inf)))).
sodp_prog(728, random, [X,Y], p728(X,Y), [p728_q/2,p728/2]).

:- set_prolog_flag(optimise, true).
p729_q(123456789012345678901234567890,[x]).
p729_q(g(X,X),"ab").
p729(B,[]) :- ((C == h(0,[f|C],h([],-9223372036854775808,"ab")) ; !, B is (C div 2)) -> (true -> B = 'A b' ; fail)).
p729(h(-0.0,-9223372036854775808,B),C) :- A = f(f(C)), ((p729_q(f(a),B), !) -> throw(oops) ; call((!))).
sodp_prog(729, random, [X,Y], p729(X,Y), [p729_q/2,p729/2]).

:- set_prolog_flag(optimise, true).
p730_q("ab",f(a)).
p730_q(b,Y).
p730_q(g(X,X),_).
p730_q("ab",a).
p730(B,f(17)) :- A = -7r5, p730_q(C,A).
p730(C,1r3) :- (catch(((p730_q(1,C) *-> B = f(b) ; p730_q(_,C))), ball(E), (catch((p730_q(_,C)), _, (B @=< h(B,[A,C,B],b))))), (call((p730_q(B,C))) -> (ground(B), A \== 'A b') ; (p730_q(_,C) ; B is 1))).
p730(f(A),B) :- p730_q(B,C).
sodp_prog(730, random, [X,Y], p730(X,Y), [p730_q/2,p730/2]).

:- set_prolog_flag(optimise, true).
p731_q([X|_],c) :- nonvar(X).
p731_q(1,f(f(c))) :- true.
p731_q([X|_],2).
p731_q(f(f(c)),[]).
p731(h([C,C|B],f(a),h(-1,A,c)),[[B,A,C|A],C,b|A]) :- B = g(f(g(1r3,C)),0), ((B = [f(2),C,C] ; A is A) ; !, findall(A, (!), A)).
p731(A,A) :- A = C, catch(((fail *-> nonvar(C) ; (2 ^ 0) =\= 1.5)), error(E,_), ((B = B, p731_q(A,_)))).
sodp_prog(731, random, [X,Y], p731(X,Y), [p731_q/2,p731/2]).

:- set_prolog_flag(optimise, true).
p732_q(f(X),f(b)).
p732_q(f(f(c)),f(f(c))).
p732(B,A) :- (!, p732_q(1,A)).
p732(B,A) :- (((p732_q(C,B) -> float(C)) -> (fail -> integer(A) ; !)) -> (p732_q(A,B) -> call((B is (max(C,"a") / 2))) ; (p732_q(C,B) ; !, A = g(f,A))) ; p732_q(B,B)).
p732(B,f([A,123456789012345678901234567890|C])) :- A = g(B,_), (throw(oops) *-> (p732_q(B,_), p732_q(C,C)) ; throw(C)).
sodp_prog(732, random, [X,Y], p732(X,Y), [p732_q/2,p732/2]).

:- set_prolog_flag(optimise, true).
p733_q(f(f(c)),[x]).
p733_q(1.0,1).
p733_q(f(f(c)),f(b)).
p733_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, _, throw(from_cleanup)), X > 1.
p733_i(last,_,_,_,_).
p733(X,S,C,Ex,Z,L,B) :- catch((p733_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(733, cleanup, [X,S,C,Ex,Z,L,B], p733(X,S,C,Ex,Z,L,B), [p733_q/2,p733/7,p733_i/5]).

:- set_prolog_flag(optimise, false).
p734_q(g(X,X),g(a,b)).
p734_q(f(X),c).
p734_q(c,"ab") :- fail.
p734_t(A,B) :- msort(A, B).
p734_t(A,B) :- B = x, arg(x, A, B).
p734(X,Y,E,C,L,Z) :- catch(\+ p734_t(X,Y), E, true).
sodp_prog(734, exc, [X,Y,E,C,L,Z], p734(X,Y,E,C,L,Z), [p734_q/2,p734/6,p734_t/2]).

:- set_prolog_flag(optimise, true).
p735_q(f(b),f(b)) :- !.
p735_q(g(a,b),c).
p735_q([X|_],"ab") :- true.
p735(C,C) :- (((2 rem 2.5) =\= min(C,3), compare(A, B, C)), (100 =\= 2 -> compare(B, B, g(B,A)))).
sodp_prog(735, random, [X,Y], p735(X,Y), [p735_q/2,p735/2]).

:- set_prolog_flag(optimise, true).
p736_q(g(X,X),f(f(c))).
p736_q([],1.0) :- !.
p736_q(b,g(a,b)).
p736([g(123456789012345678901234567890,2),f(b)],C) :- C = [123456789012345678901234567890,f(h(A,B,-1))], (A == [] *-> atom(A) ; A = h(f(b),f(b),A)).
p736(f,f(h(C,C,B))) :- ((B == f(f(b)) ; p736_q(a,A)) -> (! ; p736_q(B,C)) ; ((random_float_x >> 0) =< (1 >> C) -> C =< (0 /\ inf) ; !)).
p736(A,f(h(A,"",B))) :- B = [f(B),f(B)], (C = [[a,-9223372036854775808],[-9223372036854775808,f,17]], p736_q(a,_)).
sodp_prog(736, random, [X,Y], p736(X,Y), [p736_q/2,p736/2]).

:- set_prolog_flag(optimise, true).
p737_q(f(a),[]).
p737_q(X,Y) :- var(X).
p737(B,g(f(A),B)) :- (B == f([C]), !).
sodp_prog(737, random, [X,Y], p737(X,Y), [p737_q/2,p737/2]).

:- set_prolog_flag(optimise, true).
p738_q(g(X,X),f(a)).
p738_q(g(a,b),"ab").
p738_q(1r3,[x]).
p738(B,A) :- A = g(g(f(C),B),[2,A]), ((\+ (p738_q(_,_)), catch((true), ball(E), (C \= 17))), p738_q(A,_)).
p738(C,h(g(A,-0.0),[1|A],g(A,_))) :- throw(C).
sodp_prog(738, random, [X,Y], p738(X,Y), [p738_q/2,p738/2]).

:- set_prolog_flag(optimise, true).
p739_q(f(X),Y) :- nonvar(X).
p739_q(f(b),[x]) :- !.
p739_q(_,1) :- fail.
p739_t(A,B) :- msort(A, B).
p739_t(A,B) :- A = 1, B is 1/0.
p739(X,Y,E,C,L,Z) :- catch(catch(p739_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(739, exc, [X,Y,E,C,L,Z], p739(X,Y,E,C,L,Z), [p739_q/2,p739/6,p739_t/2]).

:- set_prolog_flag(optimise, true).
p740_q([x],1r3).
p740_q(g(a,b),f(f(c))).
p740_q(1,1r3).
p740('A b',B) :- A = B, \+ (throw(B)).
sodp_prog(740, random, [X,Y], p740(X,Y), [p740_q/2,p740/2]).

:- set_prolog_flag(optimise, true).
p741_q([],"ab").
p741_q(1,Y).
p741_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, (X = 1 ; X = 2), throw(from_cleanup)), true, !.
p741_i(last,_,_,_,_).
p741(X,S,C,Ex,Z,L,B) :- catch(p741_i(X,S,C,Ex,Z), B, true).
sodp_prog(741, cleanup, [X,S,C,Ex,Z,L,B], p741(X,S,C,Ex,Z,L,B), [p741_q/2,p741/7,p741_i/5]).

:- set_prolog_flag(optimise, false).
p742_q(1r3,a).
p742_q([X|_],Y) :- fail.
?=>((p742(1,a,R), X = Y), (!, R = c)).
p742(g(X,Y),_,R), ! => fail.
sodp_prog(742, qssu, ["ab",K,R,Z,W], p742("ab",K,R), [p742_q/2,p742/3]).

:- set_prolog_flag(optimise, false).
p743(A,B,C) :- catch((b_getval(p743_k2, A), B = 1, ( b_setval(p743_k2, f(C)), fail ; true )), error(E,_), C = e(E)).
p743(x,y,z).
sodp_prog(743, global, [A,B,C], p743(A,B,C), [p743/3]).

:- set_prolog_flag(optimise, true).
p744_q(1.0,123456789012345678901234567890).
p744_q(f(b),b).
p744_q([x],"ab").
p744(f(f(B)),B) :- A = [], (throw(ball(_)) -> catch((\+ (A = [])), ball(E), (p744_q(B,B))) ; (call((compare(A, B, g(A,B)))) ; !, (C = C ; !, C = [[1r3,_],A,A]))).
sodp_prog(744, random, [X,Y], p744(X,Y), [p744_q/2,p744/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p745_d/1.
p745_d(0).
p745_d(1).
p745_d(2).
p745(X,M) :- p745_d(X), retract(p745_d(2)), findall(Y, p745_d(Y), M).
sodp_prog(745, luv, [L,M], p745(L,M), [p745/2]).

:- set_prolog_flag(optimise, true).
p746_q(g(X,X),"ab").
p746_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, throw(ball(x)), writeq_x = writeq_x), !.
p746_i(last,_,_,_,_).
p746(X,S,C,Ex,Z,L,B) :- catch(once(p746_i(X,S,C,Ex,Z)), B, true).
sodp_prog(746, cleanup, [X,S,C,Ex,Z,L,B], p746(X,S,C,Ex,Z,L,B), [p746_q/2,p746/7,p746_i/5]).

:- set_prolog_flag(optimise, false).
:- dynamic p747_d/1.
p747_d(0).
p747_w(0) :- !.
p747_w(N) :- ( p747_d(_), asserta(p747_d(8)), fail ; true ), M is N - 1, p747_w(M).
p747(L,M) :- p747_w(2), findall(Y, p747_d(Y), L), M = x.
sodp_prog(747, luv, [L,M], p747(L,M), [p747/2]).

:- set_prolog_flag(optimise, false).
p748_q(b,[x]).
p748_q([X|_],[x]) :- fail.
p748_q(1r3,Y).
p748(A,B) :- (call((p748_q(C,_))), (fail ; !, true)).
sodp_prog(748, random, [X,Y], p748(X,Y), [p748_q/2,p748/2]).

:- set_prolog_flag(optimise, false).
p749(0,A,B,R) :- catch(R is msb((B div -5)), error(E,C), R = caught(E,C)).
p749(1,A,B,R) :- R is (3 + 3).
p749(2,A,B,R) :- ((B << 2) ^ -1) =:= (gcd(1r3,7) >> (1r3 rem 7)), R is 100.
p749(3,A,B,R) :- ((A // 3) ^ 0) < B, R is B.
sodp_prog(749, arith, [N,R], p749(N,100000000000000000000,5,R), [p749/4]).

:- set_prolog_flag(optimise, true).
p750_q([X|_],Y).
p750_q(c,b).
p750_q(X,f(a)) :- var(X).
p750_t(A,B) :- A =.. B.
p750_t(A,B) :- p750_q(A,B), msort(A, B).
p750(X,Y,E,C,L,Z) :- catch(\+ p750_t(X,Y), E, true).
sodp_prog(750, exc, [X,Y,E,C,L,Z], p750(X,Y,E,C,L,Z), [p750_q/2,p750/6,p750_t/2]).

:- set_prolog_flag(optimise, true).
p751_q(f(a),[x]).
p751_q(X,c) :- var(X).
p751_q([],2).
p751(B,17) :- \+ (((fail *-> p751_q(A,A) ; p751_q(B,C)) -> (true, pi =\= -5))).
sodp_prog(751, random, [X,Y], p751(X,Y), [p751_q/2,p751/2]).

:- set_prolog_flag(optimise, false).
p752_q(g(a,b),f(b)).
p752_q(g(a,b),1).
p752(A,[f(17)]) :- throw(oops).
sodp_prog(752, random, [X,Y], p752(X,Y), [p752_q/2,p752/2]).

:- set_prolog_flag(optimise, true).
p753(0,A,B,R) :- ((0 mod 7) - B) < ((B / 7) mod (2.5 /\ B)), R is max(cot(truncate(A)),((1 mod 3) ^ -1)).
p753(1,A,B,R) :- B =< 2.5, R is A.
sodp_prog(753, arith, [N,R], p753(N,100000000000000000000,2,R), [p753/4]).

:- set_prolog_flag(optimise, false).
p754_q(123456789012345678901234567890,1).
p754_q(X,123456789012345678901234567890) :- var(X).
?=>((p754(1,Z,R), X > 0), ((R = 1 ; R = 2))).
?=>((p754([H|T],K,R), X > 0), (R = f(X,Y))).
p754(1.0,a,R) => !, R = c.
sodp_prog(754, qssu, [Z,K,R,Z,W], p754(Z,K,R), [p754_q/2,p754/3]).

:- set_prolog_flag(optimise, false).
p755_q(g(a,b),g(a,b)).
p755_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, throw(ball(x)), true), fail.
p755_i(last,_,_,_,_).
p755(X,S,C,Ex,Z,L,B) :- catch(once(p755_i(X,S,C,Ex,Z)), B, true).
sodp_prog(755, cleanup, [X,S,C,Ex,Z,L,B], p755(X,S,C,Ex,Z,L,B), [p755_q/2,p755/7,p755_i/5]).

:- set_prolog_flag(optimise, true).
p756(0,A,B,R) :- -5 < -5, R is gcd((B + (100 ^ 10)),-((7 // -5))).
p756(1,A,B,R) :- 3 < 1, R is gcd(msb(2.5),(2 - -5)).
sodp_prog(756, arith, [N,R], p756(N,3,5,R), [p756/4]).

:- set_prolog_flag(optimise, false).
p757_q(2,c).
p757_q([x],c).
p757_q(1r3,f(a)).
p757_q(X,[]) :- var(X).
p757(A,[g(0,C),-7r5,h(B,-9223372036854775808,B)]) :- ((A @=< g([C],[1,B]), p757_q(a,C)) ; (p757_q(B,C) ; A is (2 / truncate(C)))).
p757([A,g(B,b)],g([17,A],f(A))) :- A = b, p757_q(C,C).
p757(B,B) :- (p757_q(_,A), A = B).
sodp_prog(757, random, [X,Y], p757(X,Y), [p757_q/2,p757/2]).

:- set_prolog_flag(optimise, false).
p758_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p758_w(_) :- throw(end).
p758_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p758_h(K, O) ; Out = [B|O], p758_h(K, O) ).
p758(O,Os,E,B) :- (p758_h(p758_w([1,2,3,4]), O), !).
sodp_prog(758, shift, [O,Os,E,B], p758(O,Os,E,B), [p758/4,p758_w/1,p758_h/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p759_d/1.
p759_d(0).
p759_d(1).
p759_d(2).
p759_d(3).
p759(L,M) :- findall(R-X, (clause(p759_d(X), true, R0), retract(p759_d(0)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p759_d(Y), M).
sodp_prog(759, luv, [L,M], p759(L,M), [p759/2]).

:- set_prolog_flag(optimise, true).
p760_q(g(X,X),1.0).
p760_q(123456789012345678901234567890,f(a)).
p760_q(1r3,Y) :- true.
p760_q(1.0,g(a,b)).
p760(X,[a,b|T],0) :- !.
p760(123456789012345678901234567890,[H|T],1) :- p760_q(a,_).
sodp_prog(760, index, [K,V,I,Z], p760(K,h(Z,b,d),I), [p760_q/2,p760/3]).

:- set_prolog_flag(optimise, true).
p761_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p761_w(_) :- throw(end).
p761_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p761_h(K, O) ; Out = [B|O], p761_h(K, O) ).
p761(O,Os,E,B) :- p761_h(p761_w([1,2,3]), O).
sodp_prog(761, shift, [O,Os,E,B], p761(O,Os,E,B), [p761/4,p761_w/1,p761_h/2]).

:- set_prolog_flag(optimise, false).
p762_q(g(a,b),f(b)) :- fail.
p762_q([x],[x]) :- true.
p762_q(f(X),a) :- var(X).
p762_t(A,B) :- arg(x, A, B).
p762_t(A,B) :- true, msort(A, B).
p762(X,Y,E,C,L,Z) :- catch(catch(p762_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(762, exc, [X,Y,E,C,L,Z], p762(X,Y,E,C,L,Z), [p762_q/2,p762/6,p762_t/2]).

:- set_prolog_flag(optimise, true).
p763_q(123456789012345678901234567890,[]).
p763_q("ab",1).
p763(C,h(A,h([],f,B),[[],C|C])) :- B = [[g(C,0)]], (fail ; !, p763_q(f(a),A)).
p763([[f,'A b']],f(-1)) :- A = f([g(-7r5,_),g(2,C),f(123456789012345678901234567890)]), findall(B, (!), C).
p763(B,f('A b')) :- (((C is \((100 div 2)), true) -> findall(C, (A = A), L)) ; ((!, p763_q(a,C)) -> (p763_q(C,B) ; true))).
sodp_prog(763, random, [X,Y], p763(X,Y), [p763_q/2,p763/2]).

:- set_prolog_flag(optimise, false).
p764(A,B,C) :- catch((b_getval(p764_k, A), ( nb_setval(p764_k2, f(B)), fail ; true ), ( nb_setval(p764_k, f(C)), fail ; true ), nb_delete(p764_k2)), error(E,_), C = e(E)).
p764(x,y,z).
sodp_prog(764, global, [A,B,C], p764(A,B,C), [p764/3]).

:- set_prolog_flag(optimise, false).
p765_e(b,b,4).
p765_e(d,c,3).
p765_e(d,d,1).
:- table p765_t/1, p765_u/1.
p765_t(X) :- p765_e(X,Y,_), tnot(p765_t(Y)).
p765_u(X) :- member(X,[a,b]), tnot(p765_u(X)).
p765(X,T) :- member(X,[a,b,c,d]), call_delays(p765_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(765, tabled, [X,T], p765(X,T), [p765_e/3,p765/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p766_d/1.
p766_d(0).
p766_d(1).
p766_w(0) :- !.
p766_w(N) :- ( p766_d(_), retract(p766_d(0)), fail ; true ), M is N - 1, p766_w(M).
p766(L,M) :- p766_w(2), findall(Y, p766_d(Y), L), M = x.
sodp_prog(766, luv, [L,M], p766(L,M), [p766/2]).

:- set_prolog_flag(optimise, false).
p767_q(f(b),f(f(c))) :- true.
p767_q(f(b),[]).
p767_q(c,a).
p767_q(f(f(c)),1r3).
p767(B,f(1.5)) :- (float(3) =\= (B + 2) *-> p767_q(_,_) ; compare(B, C, f(B))).
p767(B,h(A,C,f)) :- (\+ (A = f(C)) *-> call((A = [f(-9223372036854775808),1,1.0])) ; findall(B, (ground(A)), L)).
p767(C,[f(C),h(C,A,B),[-0.0,[]]]) :- A = C, (A is gcd(C,integer(7)) -> ! ; (1 * B) =< 7).
sodp_prog(767, random, [X,Y], p767(X,Y), [p767_q/2,p767/2]).

:- set_prolog_flag(optimise, false).
p768_q(1,Y) :- fail.
p768_q(f(X),_).
p768_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, p768_q(_,X), writeq_x = writeq_x), true, !.
p768_i(last,_,_,_,_).
p768(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p768_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(768, cleanup, [X,S,C,Ex,Z,L,B], p768(X,S,C,Ex,Z,L,B), [p768_q/2,p768/7,p768_i/5]).

:- set_prolog_flag(optimise, false).
p769_q(X,2) :- var(X).
p769_q(g(X,X),1).
p769_q(b,c) :- !.
p769_q(2,Y).
p769(123456789012345678901234567890,1.0,0) :- p769_q(a,_).
p769([a,b|T],f(X),1).
p769([a],[H|T],2) :- true.
p769(h(_,_,d),X,3) :- p769_q(a,_).
p769([],123456789012345678901234567890,4) :- !.
sodp_prog(769, index, [K,V,I,Z], p769(b,h(Z,b,d),I), [p769_q/2,p769/3]).

:- set_prolog_flag(optimise, false).
p770_q(f(a),[x]) :- true.
p770_q([X|_],[]) :- fail.
p770_q("ab",[]).
p770_q(1,123456789012345678901234567890).
p770_q(g(X,X),g(a,b)) :- var(X).
p770_q(1.0,1r3).
p770([a,b|T],[H|T],0) :- p770_q(a,_).
p770([H|T],h(a,b,c),1).
p770(1r3,X,2).
p770([a,b|T],_,3) :- !.
p770(a,123456789012345678901234567890,4).
sodp_prog(770, index, [K,V,I,Z], p770(a,[a],I), [p770_q/2,p770/3]).

:- set_prolog_flag(optimise, false).
p771_e(a,b,1).
p771_e(b,a,2).
p771_e(b,b,2).
:- table p771_t/1, p771_u/1.
p771_t(X) :- p771_e(X,Y,_), tnot(p771_t(Y)).
p771_u(X) :- member(X,[a,b]), tnot(p771_u(X)).
p771(X,T) :- member(X,[a,b,c,d]), call_delays(p771_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(771, tabled, [X,T], p771(X,T), [p771_e/3,p771/2]).

:- set_prolog_flag(optimise, false).
p772_q(1,g(a,b)).
p772_q(c,123456789012345678901234567890).
p772_q(2,f(f(c))).
p772_q(2,[x]).
p772(B,g(f(A),f(A))) :- ((C = ["",-7r5,g(a,A)] -> A is 100), (0 < 2.5 -> compare(B, A, []))).
p772(C,f(f(-1))) :- (string(C), A = g(0,C)).
sodp_prog(772, random, [X,Y], p772(X,Y), [p772_q/2,p772/2]).

:- set_prolog_flag(optimise, false).
p773_q(1,123456789012345678901234567890).
p773_q("ab",f(f(c))).
p773_q(f(b),c).
p773_q(X,[]) :- nonvar(X).
p773_q(g(X,X),a).
p773_q(f(b),f(b)).
p773(1,f(f(X)),0) :- p773_q(a,_).
p773([a],f(X),1).
p773(123456789012345678901234567890,[a],2) :- true.
sodp_prog(773, index, [K,V,I,Z], p773(K,1,I), [p773_q/2,p773/3]).

:- set_prolog_flag(optimise, true).
p774_q(f(f(c)),1r3) :- !.
p774_q(X,1r3) :- nonvar(X).
p774_q(X,f(b)) :- nonvar(X).
p774([H|T],g(a,X),0) :- true.
p774("ab",[a,b|T],1) :- true.
p774(g(X,b),"ab",2) :- !.
p774("ab",_,3) :- true.
p774(f(X),[H|T],4).
sodp_prog(774, index, [K,V,I,Z], p774(K,V,I), [p774_q/2,p774/3]).

:- set_prolog_flag(optimise, false).
p775_q([X|_],f(f(c))).
p775_q(1,c).
p775_q(2,c) :- !.
p775_q(f(X),b) :- nonvar(X).
p775(g(1.0,f(a)),C) :- A = "ab", p775_q(C,_).
p775(f(g(c,A)),1) :- ((\+ (A \== 0) ; (true, B = f(g(A,C)))) ; (call(p775_q, C, C) -> \+ (p775_q(_,A)) ; p775_q(A,B))).
p775(f(h(B,A,c)),B) :- A = g(f([C]),f(g(B,C))), catch((call((compare(C, A, _)))), _, (p775_q(B,A))).
sodp_prog(775, random, [X,Y], p775(X,Y), [p775_q/2,p775/2]).

:- set_prolog_flag(optimise, false).
p776_e(c,a,5).
p776_e(d,a,3).
p776_e(d,d,3).
:- table p776_t/2.
p776_t(X,Y) :- p776_e(X,Y,_).
p776_t(X,Y) :- p776_t(X,Z), p776_t(Z,Y).
p776(L) :- findall(X-Y, (p776_t(X,Y)), L0), sort(L0, L).
p776_c(X,Y) :- p776_t(a,Y).
sodp_prog(776, tabled, [L,M], (p776(L), findall(X-Y, p776_c(X,Y), M0), sort(M0,M)), [p776_e/3,p776/1]).

:- set_prolog_flag(optimise, false).
p777(0,A,B,R) :- catch(R is gcd((abs(0) /\ 2.5),A), error(E,C), R = caught(E,C)).
p777(1,A,B,R) :- 2 > (0 ^ -1), R is 1.
p777(2,A,B,R) :- ((3 - 3) + 1) =:= 2, R is 0.
sodp_prog(777, arith, [N,R], p777(N,100000000000000000000,5,R), [p777/4]).

:- set_prolog_flag(optimise, true).
p778_q(1r3,"ab").
p778_q(g(X,X),Y).
p778(g(X,X),K,R), X \== Y => (R = 1 ; R = 2).
p778(g(X,X),Z,R) => (R = 1 ; R = 2).
p778([H|T],Z,R) => R = H-T.
p778(X,Z,R), ! => (R = 1 ; R = 2).
sodp_prog(778, ssu, [g(1,2),K,R,Z,W], p778(g(1,2),K,R), [p778_q/2,p778/3]).

:- set_prolog_flag(optimise, true).
p779(0,A,B,R) :- catch(R is ((1 << 2) ^ -1), error(E,C), R = caught(E,C)).
p779(1,A,B,R) :- R is max(3,(0 xor B)).
p779(2,A,B,R) :- R is ("a" * ((7 >> B) xor -5)), R == R, T is R.
p779(3,A,B,R) :- R is (3 xor 2).
sodp_prog(779, arith, [N,R], p779(N,1r3,-1,R), [p779/4]).

:- set_prolog_flag(optimise, true).
p780(X,Y,B) :- X = f(17), !, A = f(C), X = f(f(2)).
p780(X,Y,C) :- !, B \= f(17), X = f(g(123456789012345678901234567890,A)), X = f(f('A b')), X = 1.5.
sodp_prog(780, head, [X,Y,Z,U,W], p780(X,Y,Z), [p780/3]).

:- set_prolog_flag(optimise, true).
p781_q(g(X,X),1r3).
p781_q(_,"ab").
p781_q([],_) :- fail.
p781_t(A,B) :- A =.. B.
p781_t(A,B) :- true, must_be(integer, A).
p781(X,Y,E,C,L,Z) :- catch(findall(X-Y, p781_t(X,Y), L), E, true).
sodp_prog(781, exc, [X,Y,E,C,L,Z], p781(X,Y,E,C,L,Z), [p781_q/2,p781/6,p781_t/2]).

:- set_prolog_flag(optimise, true).
p782_q(2,f(b)).
p782_q(X,Y) :- var(X).
p782_q(X,_) :- nonvar(X).
p782_q(b,"ab").
p782(A,f(f(B))) :- B = C, call((\+ ((B = f([[],1.5|B]) ; A = f(f(B)))))).
p782(C,A) :- ((p782_q(_,C), A = -7r5), (A = g(-9223372036854775808,B) -> string(B))).
p782(1.5,0) :- p782_q(A,C).
sodp_prog(782, random, [X,Y], p782(X,Y), [p782_q/2,p782/2]).

:- set_prolog_flag(optimise, true).
p783_q("ab",1).
p783_q(123456789012345678901234567890,f(b)).
p783(A,g(g(17,1.0),A)) :- (G2 = (p783_q(A,C), !), call(G2)).
p783(A,f(f(""))) :- p783_q(C,_).
p783(A,-0.0) :- findall(C, (catch(((true ; p783_q(a,B))), E, (p783_q(B,_)))), A).
sodp_prog(783, random, [X,Y], p783(X,Y), [p783_q/2,p783/2]).

:- set_prolog_flag(optimise, false).
p784_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p784_w(_) :- fail.
p784_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p784_h(K, O) ; Out = [B|O], p784_h(K, O) ).
p784(O,Os,E,B) :- findall(x, p784_h(p784_w([1,2,3,4]), O), Os).
sodp_prog(784, shift, [O,Os,E,B], p784(O,Os,E,B), [p784/4,p784_w/1,p784_h/2]).

:- set_prolog_flag(optimise, false).
p785_q(f(b),1).
p785_q(1.0,a).
p785_q(_,g(a,b)).
p785_q(f(a),_).
p785(C,f([B|A])) :- catch((\+ (\+ (C = [0]))), ball(E), ((call((2.5 >= 100)) *-> call(p785_q, C, B) ; (compound(A) ; p785_q(A,A))))).
sodp_prog(785, random, [X,Y], p785(X,Y), [p785_q/2,p785/2]).

:- set_prolog_flag(optimise, false).
p786(X,Y,B) :- X = B, Y = g(B,-9223372036854775808).
p786(X,Y,B) :- X = C, A = 2.
p786(X,Y,a) :- !, Y = g(f(A),C), X = f(0), A = ['A b',-1].
sodp_prog(786, head, [g(1.5,-1),_,Z,U,W], p786(g(1.5,-1),_,Z), [p786/3]).

:- set_prolog_flag(optimise, false).
p787_e(a,b,3).
p787_e(b,b,1).
:- table p787_t/2 as subsumptive.
p787_t(X,Y) :- p787_e(X,Y,_).
p787_t(X,Y) :- p787_e(X,Z,_), p787_t(Z,Y).
p787(L,M) :- findall(x, p787_t(a,_), L), findall(Y, p787_t(a,b), M0), sort(M0, M).
sodp_prog(787, tabled, [L,M], p787(L,M), [p787_e/3,p787/2]).

:- set_prolog_flag(optimise, false).
p788(0,A,B,R) :- truncate(0) =< (2 // pi), R is 7.
p788(1,A,B,R) :- C = 100, D is C + 1, R is 100, R2 = D.
p788(2,A,B,R) :- catch(R is A, error(E,C), R = caught(E,C)).
sodp_prog(788, arith, [N,R], p788(N,1r3,0.0,R), [p788/4]).

:- set_prolog_flag(optimise, false).
p789_q(2,g(a,b)) :- true.
p789_q([x],2).
p789_q(1.0,f(f(c))).
p789(A,f(-0.0)) :- ((atomic(C) ; !, 7 =\= truncate(2)), (p789_q(A,A) -> p789_q(f(a),C))).
sodp_prog(789, random, [X,Y], p789(X,Y), [p789_q/2,p789/2]).

:- set_prolog_flag(optimise, false).
p790(X,Y,A) :- X = f, Y = g([C,B],g(c,B)), A = 1.0, number(B).
p790(X,Y,C) :- Y = f(C), A = B, !, X = g(A,B).
sodp_prog(790, head, [f(U),Y,Z,U,W], p790(f(U),Y,Z), [p790/3]).

:- set_prolog_flag(optimise, true).
p791_q([],c) :- true.
p791_q(1r3,[x]) :- !.
p791_q(1,2).
p791(g(C,h(1.0,C,C)),A) :- throw(ball(A)).
p791(B,A) :- p791_q(A,C).
sodp_prog(791, random, [X,Y], p791(X,Y), [p791_q/2,p791/2]).

:- set_prolog_flag(optimise, true).
p792_q(b,"ab").
p792_q(_,123456789012345678901234567890).
p792_q(g(a,b),1) :- true.
p792_q(1.0,_).
p792_q(1.0,c).
p792_q(f(X),123456789012345678901234567890).
p792([a],g(a,X),0).
p792(h(a,b,c),h(a,b,c),1) :- true.
sodp_prog(792, index, [K,V,I,Z], p792(1.0,g(a,Z),I), [p792_q/2,p792/3]).

:- set_prolog_flag(optimise, false).
p793_q(1r3,1r3) :- true.
p793_q(f(b),2).
p793_q(a,1).
p793_q(123456789012345678901234567890,2).
p793_q(X,b) :- var(X).
p793(f(X),g(a,X),0) :- true.
p793(1,[a,b|T],1).
p793(a,[],2).
p793(h(_,_,d),[a],3).
sodp_prog(793, index, [K,V,I,Z], p793(K,V,I), [p793_q/2,p793/3]).

:- set_prolog_flag(optimise, false).
p794(X,Y,A) :- A = A, A == [h(A,B,2)|C], A = [[]], A = f(['A b'|A]).
p794(X,Y,B) :- (9223372036854775807 >> A) =< (B << 3), X = C.
sodp_prog(794, head, [g("",f),[g(1,c)],Z,U,W], p794(g("",f),[g(1,c)],Z), [p794/3]).

:- set_prolog_flag(optimise, false).
p795_q(f(X),1r3).
p795_q(f(a),[]).
p795_q(a,[]).
p795_q(c,_) :- !.
p795(h(g(a,-0.0),[_|A],h(B,123456789012345678901234567890,A)),g(f('A b'),2)) :- A = f(1.5), call((call(',', p795_q(B,_), !))).
sodp_prog(795, random, [X,Y], p795(X,Y), [p795_q/2,p795/2]).

:- set_prolog_flag(optimise, true).
p796_q([],_).
p796_q(a,123456789012345678901234567890).
p796(f([C,B|C]),B) :- A = f(g(-1,h(b,-0.0,[]))), (callable(C) -> (3 /\ A) >= e ; number(C)).
sodp_prog(796, random, [X,Y], p796(X,Y), [p796_q/2,p796/2]).

:- set_prolog_flag(optimise, true).
p797_q([x],g(a,b)).
p797_q(f(f(c)),1.0).
p797_q(f(a),1r3).
p797_q(a,"ab").
p797_q(b,[]) :- !.
p797_q(_,a).
p797(f(b),b,0).
p797(a,g(X,b),1) :- true.
sodp_prog(797, index, [K,V,I,Z], p797(c,V,I), [p797_q/2,p797/3]).

:- set_prolog_flag(optimise, false).
p798(X,Y,_) :- A = f(-9223372036854775808), compare(A, C, 1).
p798(X,Y,-7r5) :- Y = g([0|C],B), (3 rem 1) =< (100 // 2.5), Y = f(f(A)).
sodp_prog(798, head, [[U|W],g(U,W),Z,U,W], p798([U|W],g(U,W),Z), [p798/3]).

:- set_prolog_flag(optimise, false).
p799_q(123456789012345678901234567890,f(b)).
p799_q(_,1.0).
p799(g(X,Y),Z,R), (X == a ; X == b) => R = f(X,Y).
p799(b,_,R), X == a => (R = 1 ; R = 2).
p799(X,Z,R), X > 0 => !, R = c.
p799(X,a,R), X \== Y => R = yes.
sodp_prog(799, ssu, [f(Z),K,R,Z,W], p799(f(Z),K,R), [p799_q/2,p799/3]).

:- set_prolog_flag(optimise, true).
p800(X,Y,A) :- !, A = h(A,'A b',f(B)), A = B, A = [1.0|A].
p800(X,Y,B) :- !, A = -7r5, Y = f, Y = g([1.0,A,B|C],g(B,17)).
p800(X,Y,B) :- X = 0, 2 >= (2 << 2), A = f(0), X = B.
sodp_prog(800, head, [f(U),1.5,Z,U,W], p800(f(U),1.5,Z), [p800/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p801_d/1.
p801_d(0).
p801_d(1).
p801_d(2).
p801(L,M) :- findall(X, (p801_d(X), true, assertz(p801_d(9))), L), findall(Y, p801_d(Y), M).
sodp_prog(801, luv, [L,M], p801(L,M), [p801/2]).

:- set_prolog_flag(optimise, false).
p802_q(_,[]).
p802_q(f(b),g(a,b)) :- fail.
p802_q(f(f(c)),2).
p802_q(g(X,X),b).
p802(A,[]) :- (((pi ** -1) =< 2.5 *-> C = g(b,B) ; A = f(g(B,B))), (p802_q(a,_) ; !)).
p802([1.0,-7r5],h(g('A b',A),[-9223372036854775808,C|C],2)) :- B = [h(g(1.0,c),f(A),[A|C])], ((call((C \=@= g(g(C,1.5),C))) -> (p802_q(f(a),_) -> p802_q(1,_) ; !)) -> findall(A, ((! -> true)), L) ; findall(A, (throw(oops)), C)).
p802(A,B) :- (\+ (p802_q(f(a),A)), (A @< f(h(C,B,1r3)) -> atom(A) ; C @> f(C))).
sodp_prog(802, random, [X,Y], p802(X,Y), [p802_q/2,p802/2]).

:- set_prolog_flag(optimise, false).
p803(0,A,B,R) :- C = -(A), D is C + 1, R is 1, R2 = D.
p803(1,A,B,R) :- R is A, R == R, T is R.
p803(2,A,B,R) :- sqrt(7) =:= (0 // e), R is A.
p803(3,A,B,R) :- R is (truncate((a rem 0)) xor random_float_x), R == R, T is R.
sodp_prog(803, arith, [N,R], p803(N,1,-1,R), [p803/4]).

:- set_prolog_flag(optimise, true).
p804_q(f(f(c)),Y) :- true.
p804_q(_,[x]).
p804_q("ab",c).
p804_q(f(f(c)),123456789012345678901234567890).
p804(A,[h(-0.0,1.0,'A b'),A]) :- A = f, (catch((catch((compare(A, A, 1.0)), ball(E), (true))), ball(E), ((C = f(f(C)) ; integer(C)))), (p804_q(C,_) -> (p804_q(A,_) ; A is 1r3))).
p804([1.0,f(_),f(-0.0)],g(A,f(A))) :- (compare(A, A, 1.5) -> true ; B is ((0 xor C) >> C)).
sodp_prog(804, random, [X,Y], p804(X,Y), [p804_q/2,p804/2]).

:- set_prolog_flag(optimise, true).
p805(X,Y,[[f(1),h(2,B,0),h(C,C,B)|B],b,B]) :- C = 2, !, Y = A.
p805(X,Y,B) :- A = C, X = h(_,f,f(A)), X = -1, !, A = g(A,"").
p805(X,Y,C) :- nonvar(B), Y = 123456789012345678901234567890, A = f(h([],A,C)).
sodp_prog(805, head, [g(_,f(_)),g(U,W),Z,U,W], p805(g(_,f(_)),g(U,W),Z), [p805/3]).

:- set_prolog_flag(optimise, true).
p806_q(f(f(c)),a).
p806_q([],f(a)).
p806_q(b,f(f(c))).
p806_q(c,a).
p806(B,B) :- ((p806_q(C,B) -> p806_q(f(a),C) ; p806_q(B,_)) ; !, (p806_q(f(a),A), fail)).
p806(f(C),g(C,['A b',17|B])) :- ((C is gcd((B /\ B),(0 /\ 1r3)) -> p806_q(C,_) ; true), (p806_q(1,B) ; !)).
sodp_prog(806, random, [X,Y], p806(X,Y), [p806_q/2,p806/2]).

:- set_prolog_flag(optimise, true).
p807_q(f(a),b).
p807_q(f(b),123456789012345678901234567890).
p807_q([X|_],b).
p807(C,A) :- ((findall(C, (p807_q(1,_)), B) *-> (float(A) *-> compare(B, A, g(C,1.0)) ; compare(A, B, c)) ; throw(B)), catch((p807_q(C,A)), E, ((A = [[1,C],f(C),B], !)))).
p807(A,a) :- throw(C).
p807(f(f(-9223372036854775808)),f(A)) :- (p807_q(B,B) ; ((true ; !, !), \+ (C == f(h(1.0,c,C))))).
sodp_prog(807, random, [X,Y], p807(X,Y), [p807_q/2,p807/2]).

:- set_prolog_flag(optimise, false).
p808_q(1,Y).
p808_q(X,f(a)) :- var(X).
p808_q(f(a),f(a)).
p808_q(1,[]).
p808(A,C) :- (number(A) -> ! ; p808_q(B,_)).
p808(1.5,A) :- (! ; !).
p808(f(-0.0),f(f(1r3))) :- B = h(f(B),[g(B,B)],A), (((B @=< a ; !, compare(A, B, f(A))) ; (2 >= -5, p808_q(_,_))), findall(A, ((A = g(g(B,b),g(C,C)) -> p808_q(1,_))), B)).
sodp_prog(808, random, [X,Y], p808(X,Y), [p808_q/2,p808/2]).

:- set_prolog_flag(optimise, false).
p809_q([X|_],[]) :- nonvar(X).
p809_q([],f(b)).
p809_q(g(a,b),1.0).
p809_q(f(X),"ab").
p809(f([]),A) :- (A is (2 - (A ^ 0)) -> (A mod a) < -5 ; C = C).
p809(C,123456789012345678901234567890) :- (((G1 = (p809_q(A,B), !), call(G1)) ; (compare(C, C, B) ; B = h(f(A),f(B),1.5))) ; ((p809_q(a,B) -> A is -(B) ; true) ; findall(C, (A = b), L))).
sodp_prog(809, random, [X,Y], p809(X,Y), [p809_q/2,p809/2]).

:- set_prolog_flag(optimise, false).
p810_e(b,a,4).
p810_e(b,b,3).
p810_e(c,b,5).
:- table p810_t/2 as subsumptive.
p810_t(X,Y) :- p810_e(X,Y,_).
p810_t(X,Y) :- p810_e(X,Z,_), p810_t(Z,Y).
p810(L,M) :- findall(x, p810_t(_,b), L), findall(Y, p810_t(b,Y), M0), sort(M0, M).
sodp_prog(810, tabled, [L,M], p810(L,M), [p810_e/3,p810/2]).

:- set_prolog_flag(optimise, false).
p811_q(b,f(b)).
p811_q(f(b),1.0) :- !.
p811_q(1r3,1).
p811_q(X,b) :- var(X).
p811(A,A) :- p811_q(C,A).
p811(C,g(g(A,B),A)) :- call((p811_q(B,_))).
sodp_prog(811, random, [X,Y], p811(X,Y), [p811_q/2,p811/2]).

:- set_prolog_flag(optimise, false).
p812_q(X,_) :- var(X).
p812_q(f(a),1) :- !.
p812_q(c,f(b)).
p812(C,C) :- throw(B).
sodp_prog(812, random, [X,Y], p812(X,Y), [p812_q/2,p812/2]).

:- set_prolog_flag(optimise, true).
p813_q(c,1r3).
p813_q(1,g(a,b)).
p813_q(1.0,Y) :- true.
p813_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p813_q(_,X), exception(Ex), throw(from_cleanup)), !.
p813_i(last,_,_,_,_).
p813(X,S,C,Ex,Z,L,B) :- catch(once(p813_i(X,S,C,Ex,Z)), B, true).
sodp_prog(813, cleanup, [X,S,C,Ex,Z,L,B], p813(X,S,C,Ex,Z,L,B), [p813_q/2,p813/7,p813_i/5]).

:- set_prolog_flag(optimise, false).
p814(0,A,B,R) :- catch(R is ((max(A,A) ** 10) - ((A + 3) div 3)), error(E,C), R = caught(E,C)).
p814(1,A,B,R) :- ( R is \(max(succ_x("a"),(3 div B))) -> true ; R = no ).
p814(2,A,B,R) :- catch(R is 2, error(E,C), R = caught(E,C)).
sodp_prog(814, arith, [N,R], p814(N,a,0.0,R), [p814/4]).

:- set_prolog_flag(optimise, true).
p815_q(1,b).
p815_q(X,f(f(c))) :- nonvar(X).
p815_q(1,1.0) :- !.
p815_q(X,1r3) :- nonvar(X).
p815_q(f(a),g(a,b)).
p815(f(X),123456789012345678901234567890,0).
p815(g(X,b),h(a,b,c),1).
sodp_prog(815, index, [K,V,I,Z], p815([a,b,c],V,I), [p815_q/2,p815/3]).

:- set_prolog_flag(optimise, true).
p816_q([X|_],g(a,b)).
p816_q(f(X),f(b)).
p816(g(f(1.0),C),A) :- C = h([-0.0],g(g(1r3,B),f),g([],[B,1])), (((atom(C) ; B = h(h(A,-1,a),g(b,A),h(123456789012345678901234567890,B,_))) ; (p816_q(1,B), !)), (\+ (!) ; !, (C is (-5 xor (7 << 1)), p816_q(a,A)))).
p816(A,[h(f,B,[]),B]) :- p816_q(B,A).
sodp_prog(816, random, [X,Y], p816(X,Y), [p816_q/2,p816/2]).

:- set_prolog_flag(optimise, true).
p817_q(_,1.0).
p817_q([x],"ab") :- true.
p817_q([x],_) :- true.
p817_t(A,B) :- call((A, B)).
p817_t(A,B) :- p817_q(A,B), msort(A, B).
p817(X,Y,E,C,L,Z) :- catch(\+ p817_t(X,Y), E, true).
sodp_prog(817, exc, [X,Y,E,C,L,Z], p817(X,Y,E,C,L,Z), [p817_q/2,p817/6,p817_t/2]).

:- set_prolog_flag(optimise, true).
p818_q(2,f(b)) :- !.
p818_q(g(X,X),b).
p818_q(g(X,X),_).
p818_q(b,[x]) :- fail.
p818_q(c,Y).
p818("ab",1.0,0) :- true.
p818(123456789012345678901234567890,1r3,1).
p818(b,X,2) :- true.
p818([],1.0,3).
p818(1r3,[a],4) :- true.
sodp_prog(818, index, [K,V,I,Z], p818(K,V,I), [p818_q/2,p818/3]).

:- set_prolog_flag(optimise, false).
p819_q(f(b),f(b)).
p819_q(1.0,c) :- !.
p819_q([],123456789012345678901234567890).
p819_q(X,g(a,b)) :- var(X).
p819(g(17,[123456789012345678901234567890]),C) :- p819_q(C,_).
p819(C,B) :- (call((fail ; !, p819_q(C,B))) ; forall(p819_q(A,A), (p819_q(1,C)))).
p819(A,C) :- (p819_q(C,C), catch((!), E, (C = f(f(-7r5))))).
sodp_prog(819, random, [X,Y], p819(X,Y), [p819_q/2,p819/2]).

:- set_prolog_flag(optimise, true).
p820_q([x],123456789012345678901234567890).
p820_q(g(X,X),a).
p820_q(a,2) :- !.
p820_q(f(f(c)),123456789012345678901234567890).
p820(2,B) :- findall(B, (((p820_q(f(a),A) -> p820_q(1,_) ; p820_q(A,_)), catch((ground(B)), E, (atom(A))))), B).
p820(C,A) :- C = g("ab",h(g(B,1.0),[1r3,123456789012345678901234567890,_|A],f(B))), (C = h([C,B,C|A],A,f(A)) -> !).
sodp_prog(820, random, [X,Y], p820(X,Y), [p820_q/2,p820/2]).

:- set_prolog_flag(optimise, false).
p821_q(X,1.0) :- nonvar(X).
p821_q(a,1.0) :- true.
p821_q(f(f(c)),a).
p821_q(g(X,X),f(f(c))).
p821(1,C) :- (catch((p821_q(A,C)), error(E,_), (findall(C, (atom(A)), B))) -> throw(ball(A)) ; (throw(oops) ; (!, A is ((C << 1) mod max(2,2.5))))).
p821(B,A) :- catch((call(p821_q, B, B)), error(E,_), (call(((p821_q(1,B) ; true))))).
p821(B,_) :- (true, p821_q(A,C)).
sodp_prog(821, random, [X,Y], p821(X,Y), [p821_q/2,p821/2]).

:- set_prolog_flag(optimise, false).
p822_q(a,1).
p822_q(1r3,f(a)).
p822_q(f(X),_) :- fail.
p822_q(1.0,b).
p822_q(f(X),f(a)) :- nonvar(X).
p822(h(a,b,c),f(X),0).
p822(1,X,1) :- true.
sodp_prog(822, index, [K,V,I,Z], p822(1.0,V,I), [p822_q/2,p822/3]).

:- set_prolog_flag(optimise, true).
p823_q(f(X),f(f(c))) :- var(X).
p823_q(X,[]) :- var(X).
p823_q(c,[]).
p823_q(1,[]) :- fail.
p823_q(X,f(f(c))) :- var(X).
p823_q(X,[]) :- nonvar(X).
p823(f(X),1.0,0).
p823(h(_,_,d),123456789012345678901234567890,1).
p823(a,_,2).
sodp_prog(823, index, [K,V,I,Z], p823([],V,I), [p823_q/2,p823/3]).

:- set_prolog_flag(optimise, false).
p824_q([],[]).
p824_q(X,f(f(c))) :- var(X).
p824_q(a,[x]).
p824_q(1,1.0).
p824(C,A) :- (((A = 2 -> ! ; C @> h([C|B],B,h(B,c,[]))), (string(A) *-> p824_q(A,C) ; fail)) ; call((forall(p824_q(B,_), (B == f([C|A])))))).
sodp_prog(824, random, [X,Y], p824(X,Y), [p824_q/2,p824/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p825_d/1.
p825_d(0).
p825_w(0) :- !.
p825_w(N) :- ( p825_d(_), abolish(p825_d/1), fail ; true ), M is N - 1, p825_w(M).
p825(L,M) :- p825_w(2), findall(Y, p825_d(Y), L), M = x.
sodp_prog(825, luv, [L,M], p825(L,M), [p825/2]).

:- set_prolog_flag(optimise, false).
p826_q(c,1).
p826_q(b,"ab").
p826_q(1r3,[]).
p826_q(1,a).
p826([],g(C,A)) :- C = 123456789012345678901234567890, (forall(p826_q(B,_), ((A = g(B,g(C,-0.0)) ; C = h(C,f(A),B)))) -> (p826_q(B,B) ; \+ (compare(C, B, f(2)))) ; throw(ball(C))).
sodp_prog(826, random, [X,Y], p826(X,Y), [p826_q/2,p826/2]).

:- set_prolog_flag(optimise, true).
p827_q(a,a).
p827_q("ab",[x]).
p827(g(f(1.5),[17,B]),A) :- (call((A = g(g(A,B),g(B,A)))) ; !, (p827_q(_,B) -> C = f ; p827_q(B,_))).
sodp_prog(827, random, [X,Y], p827(X,Y), [p827_q/2,p827/2]).

:- set_prolog_flag(optimise, false).
p828_e(a,b,1).
p828_e(b,a,3).
p828_e(b,b,5).
:- table p828_t/2.
p828_t(X,X) :- p828_e(X,_,_).
p828_t(X,Y) :- p828_t(X,Z), p828_t(Z,Y).
p828(L) :- findall(X-Y, (p828_t(X,Y)), L0), sort(L0, L).
p828_c(X,Y) :- p828_t(X,Y).
sodp_prog(828, tabled, [L,M], (p828(L), findall(X-Y, p828_c(X,Y), M0), sort(M0,M)), [p828_e/3,p828/1]).

:- set_prolog_flag(optimise, false).
:- dynamic p829_d/1.
p829_d(0).
p829_d(1).
p829_d(2).
p829(L,M) :- findall(X, (p829_d(X), retract(p829_d(0)), ignore(retract(p829_d(3)))), L), findall(Y, p829_d(Y), M).
sodp_prog(829, luv, [L,M], p829(L,M), [p829/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p830_d/1.
p830_d(0).
p830_w(0) :- !.
p830_w(N) :- ( p830_d(_), abolish(p830_d/1), fail ; true ), M is N - 1, p830_w(M).
p830(L,M) :- p830_w(2), findall(Y, p830_d(Y), L), M = x.
sodp_prog(830, luv, [L,M], p830(L,M), [p830/2]).

:- set_prolog_flag(optimise, true).
p831_q(1.0,c) :- fail.
p831_q(2,1.0).
p831_q(1r3,1.0) :- !.
p831_q(X,1) :- nonvar(X).
p831([a,b|T],1,0).
p831([],X,1) :- true.
p831(h(a,b,c),f(a),2) :- true.
p831(b,1.0,3).
sodp_prog(831, index, [K,V,I,Z], p831(K,V,I), [p831_q/2,p831/3]).

:- set_prolog_flag(optimise, false).
p832_q("ab",[]).
p832_q([x],123456789012345678901234567890).
p832_q(g(X,X),_).
p832_q(1.0,1).
p832_q(f(b),a).
p832_q(a,Y).
p832(f(X),f(b),0).
p832(1r3,[a,b|T],1).
p832(h(a,b,c),[a,b|T],2).
p832(1r3,g(X,b),3) :- p832_q(a,_).
sodp_prog(832, index, [K,V,I,Z], p832(K,V,I), [p832_q/2,p832/3]).

:- set_prolog_flag(optimise, false).
p833_e(a,c,2).
p833_e(b,a,5).
p833_e(b,b,2).
p833_e(b,c,1).
:- table p833_t/1, p833_u/1.
p833_t(X) :- p833_e(X,Y,_), tnot(p833_t(Y)).
p833_u(X) :- member(X,[a,b]), tnot(p833_u(X)).
p833(X,T) :- member(X,[a,b,c,d]), call_delays(p833_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(833, tabled, [X,T], p833(X,T), [p833_e/3,p833/2]).

:- set_prolog_flag(optimise, false).
p834_q(f(b),1).
p834_q([x],1).
p834_q(c,f(a)).
p834_q(c,1r3).
p834([a],g(X,b),0) :- !.
p834("ab",[a],1).
p834(h(a,b,c),X,2) :- p834_q(a,_).
p834(f(a),f(b),3) :- !.
p834(g(a,X),b,4) :- !.
sodp_prog(834, index, [K,V,I,Z], p834(K,1r3,I), [p834_q/2,p834/3]).

:- set_prolog_flag(optimise, true).
p835(0,A,B,R) :- R is inf.
p835(1,A,B,R) :- ( R is A -> true ; R = no ).
p835(2,A,B,R) :- A < succ_x(0), R is (abs((pi * A)) ^ 1).
p835(3,A,B,R) :- C = (max_tagged_integer << 0), D is C + 1, R is nan, R2 = D.
sodp_prog(835, arith, [N,R], p835(N,2.5,0,R), [p835/4]).

:- set_prolog_flag(optimise, false).
p836(0,A,B,R) :- R is float(-5).
p836(1,A,B,R) :- catch(R is 7, error(E,C), R = caught(E,C)).
p836(2,A,B,R) :- B > min(B,\(A)), R is min(succ_x((0 / 7)),gcd(9223372036854775807,(B ** -1))).
sodp_prog(836, arith, [N,R], p836(N,1,-1,R), [p836/4]).

:- set_prolog_flag(optimise, false).
p837_q([X|_],f(a)) :- var(X).
p837_q(c,b).
p837(0,0) :- B = f(B), \+ (findall(A, (true), B)).
p837(B,g(C,"ab")) :- (p837_q(C,A) -> (((C xor 2) > 3, p837_q(C,_)) ; \+ (max(nan,B) < 2))).
sodp_prog(837, random, [X,Y], p837(X,Y), [p837_q/2,p837/2]).

:- set_prolog_flag(optimise, true).
p838(0,A,B,R) :- ( R is (2.5 >> (max(-5,100) rem ("a" + B))) -> true ; R = no ).
p838(1,A,B,R) :- catch(R is 7, error(E,C), R = caught(E,C)).
p838(2,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
p838(3,A,B,R) :- a =:= ((2.5 ^ 2) // (-5 + 0)), R is abs(((2 rem A) ^ 2)).
sodp_prog(838, arith, [N,R], p838(N,3,0,R), [p838/4]).

:- set_prolog_flag(optimise, false).
p839_q([X|_],123456789012345678901234567890).
p839_q([x],a).
?=>(p839(b,K,R), (R = X)).
?=>((p839(1,a,R), atom(X)), (throw(ball(X)))).
p839(1.0,Z,R), p839_q(X,_) => true.
sodp_prog(839, qssu, [1,K,R,Z,W], p839(1,K,R), [p839_q/2,p839/3]).

:- set_prolog_flag(optimise, false).
p840_e(a,a,4).
p840_e(a,b,5).
p840_e(b,a,3).
:- table p840_t(+,+,first).
p840_t(X,Y,D) :- p840_e(X,Y,D).
p840_t(X,Y,D) :- p840_t(X,Z,D1), p840_e(Z,Y,D2), D is D1+D2.
p840(L) :- findall(X-Y-D, p840_t(X,Y,D), L0), msort(L0, L).
sodp_prog(840, tabled, [L], p840(L), [p840_e/3,p840/1]).

:- set_prolog_flag(optimise, true).
p841_q([x],[x]) :- fail.
p841_q(b,_).
p841_q(a,b).
p841([a,b|T],1,0) :- !.
p841(g(a,X),_,1).
p841(b,f(a),2) :- true.
sodp_prog(841, index, [K,V,I,Z], p841(g(a,Z),1r3,I), [p841_q/2,p841/3]).

:- set_prolog_flag(optimise, false).
p842_q(X,f(b)) :- nonvar(X).
p842_q(f(a),1.0).
p842_q([x],a) :- !.
p842_q([],1).
p842_q(1r3,a).
p842_q([x],1).
p842(b,1r3,0) :- !.
p842(f(f(X)),f(a),1).
p842(1r3,1,2) :- !.
sodp_prog(842, index, [K,V,I,Z], p842(K,V,I), [p842_q/2,p842/3]).

:- set_prolog_flag(optimise, true).
p843_q(b,1.0).
p843_q(2,1).
p843_q(123456789012345678901234567890,[x]) :- !.
p843_q([x],[]).
p843([h(A,-0.0,A),h(A,C,A)|C],A) :- ((p843_q(f(a),_) -> fail ; !), (rational(C), B =:= (A ** -1))).
sodp_prog(843, random, [X,Y], p843(X,Y), [p843_q/2,p843/2]).

:- set_prolog_flag(optimise, true).
p844_e(a,b,3).
p844_e(b,b,3).
:- table p844_t/1, p844_u/1.
p844_t(X) :- p844_e(X,Y,_), tnot(p844_t(Y)).
p844_u(X) :- member(X,[a,b]), tnot(p844_u(X)).
p844(X,T) :- member(X,[a,b,c,d]), call_delays(p844_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(844, tabled, [X,T], p844(X,T), [p844_e/3,p844/2]).

:- set_prolog_flag(optimise, true).
p845_q(a,c).
p845_q(X,1) :- nonvar(X).
p845(C,c) :- catch((findall(B, (throw(C)), A)), ball(E), (forall(p845_q(B,A), ((B = g([_,B,17],f([])), p845_q(f(a),B)))))).
p845(B,g(C,f(_))) :- (((A \=@= f([C,A,f]) -> true ; C is ((C ** 10) xor C)) -> p845_q(A,A)), (throw(A) ; catch((C is 7), error(E,_), (compound(B))))).
p845(B,h(h(A,C,C),B,[f,-0.0])) :- call((p845_q(f(a),B))).
sodp_prog(845, random, [X,Y], p845(X,Y), [p845_q/2,p845/2]).

:- set_prolog_flag(optimise, false).
p846_e(a,b,3).
p846_e(c,a,1).
p846_e(c,d,4).
p846_e(d,a,2).
:- table p846_t(+,+,max).
p846_t(X,Y,D) :- p846_e(X,Y,D).
p846(L) :- findall(X-Y-D, p846_t(X,Y,D), L0), msort(L0, L).
sodp_prog(846, tabled, [L], p846(L), [p846_e/3,p846/1]).

:- set_prolog_flag(optimise, false).
:- dynamic p847_d/1.
p847_d(0).
p847_d(1).
p847_d(2).
p847(L,M) :- findall(R-X, (clause(p847_d(X), true, R0), abolish(p847_d/1), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p847_d(Y), M).
sodp_prog(847, luv, [L,M], p847(L,M), [p847/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p848_d/1.
p848_d(0).
p848_d(1).
p848_d(2).
p848_w(0) :- !.
p848_w(N) :- ( p848_d(_), assertz(p848_d(9)), fail ; true ), M is N - 1, p848_w(M).
p848(L,M) :- p848_w(2), findall(Y, p848_d(Y), L), M = x.
sodp_prog(848, luv, [L,M], p848(L,M), [p848/2]).

:- set_prolog_flag(optimise, true).
p849_q(2,1) :- !.
p849_q("ab",123456789012345678901234567890).
p849_q(1r3,"ab") :- !.
p849(f(a),[a,b|T],0).
p849(1.0,1.0,1).
p849("ab",f(f(X)),2).
sodp_prog(849, index, [K,V,I,Z], p849(f(f(c)),b,I), [p849_q/2,p849/3]).

:- set_prolog_flag(optimise, true).
p850_q(b,123456789012345678901234567890).
p850_q(1.0,f(b)).
p850_q(X,123456789012345678901234567890) :- nonvar(X).
p850_t(A,B) :- call((A, B)).
p850_t(A,B) :- true, B is 1/0.
p850(X,Y,E,C,L,Z) :- catch(p850_t(X,Y), E, true).
sodp_prog(850, exc, [X,Y,E,C,L,Z], p850(X,Y,E,C,L,Z), [p850_q/2,p850/6,p850_t/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p851_d/1.
p851_d(0).
p851(L,M) :- findall(X, (p851_d(X), abolish(p851_d/1), assertz((p851_d(7) :- true))), L), findall(Y, p851_d(Y), M).
sodp_prog(851, luv, [L,M], p851(L,M), [p851/2]).

:- set_prolog_flag(optimise, true).
p852(0,A,B,R) :- R is B.
p852(1,A,B,R) :- catch(R is (2 mod (B * (B - A))), error(E,C), R = caught(E,C)).
sodp_prog(852, arith, [N,R], p852(N,1,-1,R), [p852/4]).

:- set_prolog_flag(optimise, false).
p853_q(g(a,b),f(f(c))).
p853_q([X|_],[x]) :- nonvar(X).
p853(0,A) :- A = h(h(b,f(A),g(B,A)),f(g(C,B)),f(-9223372036854775808)), (C is ((3 rem A) * (C div 7)), C \=@= 1).
p853(C,C) :- B = _, (p853_q(C,A) ; (call(((0 << 0) =\= B)) ; (p853_q(B,C) -> compare(A, B, A) ; C = A))).
sodp_prog(853, random, [X,Y], p853(X,Y), [p853_q/2,p853/2]).

:- set_prolog_flag(optimise, true).
p854_q(2,_) :- fail.
p854_q(g(a,b),1r3).
p854_q(g(a,b),2) :- true.
p854_q(1r3,g(a,b)).
p854(f([A,A|C]),C) :- ignore((findall(B, ((G1 = (p854_q(A,_), !), call(G1))), A))).
p854(B,f(g(B,B))) :- throw(B).
p854(f(h(123456789012345678901234567890,C,0)),A) :- (p854_q(A,C), p854_q(f(a),C)).
sodp_prog(854, random, [X,Y], p854(X,Y), [p854_q/2,p854/2]).

:- set_prolog_flag(optimise, true).
p855_e(a,a,1).
p855_e(a,b,3).
p855_e(a,d,4).
:- table p855_t/2 as subsumptive.
p855_t(X,Y) :- p855_e(X,Y,_).
p855_t(X,Y) :- p855_e(X,Z,_), p855_t(Z,Y).
p855(L,M) :- findall(x, p855_t(_,_), L), findall(Y, p855_t(Y,Y), M0), sort(M0, M).
sodp_prog(855, tabled, [L,M], p855(L,M), [p855_e/3,p855/2]).

:- set_prolog_flag(optimise, true).
p856(0,A,B,R) :- C = (a div 100), D is C + 1, R is (1 rem -(abs(3))), R2 = D.
p856(1,A,B,R) :- ( R is (((2 >> "a") / (7 mod 7)) mod sign((B ^ 2))) -> true ; R = no ).
p856(2,A,B,R) :- R is 9223372036854775807, R == R, T is R.
p856(3,A,B,R) :- C = 3, D is C + 1, R is ((A mod 1) mod (B div 2)), R2 = D.
sodp_prog(856, arith, [N,R], p856(N,100000000000000000000,5,R), [p856/4]).

:- set_prolog_flag(optimise, true).
p857(0,A,B,R) :- A > (100 - A), R is nan.
p857(1,A,B,R) :- 100 < 2, R is cot(A).
p857(2,A,B,R) :- R is 3.
sodp_prog(857, arith, [N,R], p857(N,2.5,2,R), [p857/4]).

:- set_prolog_flag(optimise, false).
p858_q(1r3,1).
p858_q([X|_],Y).
p858_q([],1).
p858_t(A,B) :- atom_length(A, B).
p858_t(A,B) :- A = 1, length(A, a).
p858(X,Y,E,C,L,Z) :- catch(findall(X-Y, p858_t(X,Y), L), E, true).
sodp_prog(858, exc, [X,Y,E,C,L,Z], p858(X,Y,E,C,L,Z), [p858_q/2,p858/6,p858_t/2]).

:- set_prolog_flag(optimise, false).
p859_q(X,_) :- var(X).
p859_q(f(f(c)),123456789012345678901234567890).
p859(X,K,R), (X == a ; X == b) => (R = 1 ; R = 2).
p859("ab",K,R), (X == a ; X == b) => fail.
p859(1.0,a,R), p859_q(X,_) => true.
p859("ab",a,R) => R = X.
sodp_prog(859, ssu, [Z,K,R,Z,W], p859(Z,K,R), [p859_q/2,p859/3]).

:- set_prolog_flag(optimise, true).
p860_q(f(b),[x]) :- true.
p860_q(X,f(f(c))) :- var(X).
p860_q(1.0,_).
p860(g(f(C),g(C,0)),C) :- catch((p860_q(1,B)), error(E,_), (!)).
p860(-7r5,B) :- \+ (p860_q(C,A)).
sodp_prog(860, random, [X,Y], p860(X,Y), [p860_q/2,p860/2]).

:- set_prolog_flag(optimise, false).
p861_t(X,Y) :- X = f(Y), Y \= X.
p861(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p861_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(861, flags, [R,E], p861(R,E), [p861/2,p861_t/2]).

:- set_prolog_flag(optimise, false).
p862(X,Y,C) :- C is A, A = f(h(C,f,-0.0)), !.
p862(X,Y,A) :- X = C, X = B, !.
sodp_prog(862, head, [[U|W],g(U,W),Z,U,W], p862([U|W],g(U,W),Z), [p862/3]).

:- set_prolog_flag(optimise, true).
p863_q(c,f(a)).
p863_q(X,"ab") :- nonvar(X).
?=>((p863([],Z,R), !), (true)).
?=>(p863(_,_,R), (fail)).
p863(_,a,R), X > 0 => true.
?=>((p863(f(a),K,R), !), (fail)).
sodp_prog(863, qssu, ["ab",K,R,Z,W], p863("ab",K,R), [p863_q/2,p863/3]).

:- set_prolog_flag(optimise, false).
p864_q(g(a,b),_).
p864_q(f(b),1.0).
p864_q([],g(a,b)).
p864_q(f(f(c)),2).
p864(f(-9223372036854775808),f(g(f,A))) :- (catch((throw(oops)), error(E,_), (call((7 =\= (B << 10))))) ; ((true ; !, true) -> (compare(A, A, ["",A|A]) -> C is (100 >> (max_tagged_integer + 1)) ; p864_q(C,A)) ; (p864_q(A,B) ; true))).
p864([[123456789012345678901234567890|A],g(f,B)],B) :- B = f, ((call((compare(B, C, [A,1r3,-9223372036854775808]))) -> (p864_q(B,A), is_list(C)) ; throw(ball(_))) ; (call((B =@= h(g(0,-9223372036854775808),a,f('A b')))) -> (p864_q(a,_), B \=@= C))).
sodp_prog(864, random, [X,Y], p864(X,Y), [p864_q/2,p864/2]).

:- set_prolog_flag(optimise, true).
p865_q(X,1.0) :- var(X).
p865_q(123456789012345678901234567890,g(a,b)).
p865(1.0,_,R), (X == a ; X == b) => (R = 1 ; R = 2).
p865(1.0,a,R) => R = H-T.
sodp_prog(865, ssu, [f(Z),K,R,Z,W], p865(f(Z),K,R), [p865_q/2,p865/3]).

:- set_prolog_flag(optimise, false).
p866_q([X|_],c) :- true.
p866_q([x],f(a)).
p866(A,A) :- (\+ (p866_q(A,_)) -> (p866_q(A,A) ; !, atom(B))).
sodp_prog(866, random, [X,Y], p866(X,Y), [p866_q/2,p866/2]).

:- set_prolog_flag(optimise, true).
p867_q(c,f(b)) :- !.
p867_q(c,[x]).
p867_q(2,[x]) :- !.
p867_q(b,c) :- fail.
p867(a,[[123456789012345678901234567890|C],A]) :- p867_q(C,_).
p867(B,g(A,[A|C])) :- call((fail ; !, p867_q(B,A))).
p867(A,g(h(-7r5,A,123456789012345678901234567890),[B])) :- (((compare(A, B, [B]) *-> true ; B is ((2 - 3) rem float(3))) -> findall(C, (p867_q(1,C)), C) ; (true, B \=@= g(B,A))), (catch((A @=< 1r3), E, (!)), (B @> f(h('A b',"","")), p867_q(_,_)))).
sodp_prog(867, random, [X,Y], p867(X,Y), [p867_q/2,p867/2]).

:- set_prolog_flag(optimise, true).
p868_e(a,c,3).
p868_e(b,c,4).
p868_e(c,b,3).
p868_e(c,c,5).
:- table p868_t/2.
p868_t(X,Y) :- p868_e(X,Y,_).
p868_t(X,Y) :- p868_t(X,Z), p868_e(Z,Y,_).
p868(L) :- findall(X-Y, (p868_t(X,Y)), L0), sort(L0, L).
p868_c(X,Y) :- p868_t(a,Y).
sodp_prog(868, tabled, [L,M], (p868(L), findall(X-Y, p868_c(X,Y), M0), sort(M0,M)), [p868_e/3,p868/1]).

:- set_prolog_flag(optimise, false).
p869_e(a,a,1).
p869_e(a,b,4).
p869_e(b,a,4).
p869_e(b,b,2).
:- table p869_t/2 as subsumptive.
p869_t(X,Y) :- p869_e(X,Y,_).
p869_t(X,Y) :- p869_e(X,Z,_), p869_t(Z,Y).
p869(L,M) :- findall(x, p869_t(a,_), L), findall(Y, p869_t(a,Y), M0), sort(M0, M).
sodp_prog(869, tabled, [L,M], p869(L,M), [p869_e/3,p869/2]).

:- set_prolog_flag(optimise, true).
p870_q(c,1r3).
p870_q([x],1r3).
p870(f(X),_,R), ! => R = f(X,Y).
p870(f(X),Z,R), X == a => p870_q(X,R).
sodp_prog(870, ssu, [Z,K,R,Z,W], p870(Z,K,R), [p870_q/2,p870/3]).

:- set_prolog_flag(optimise, true).
p871_q(f(X),f(a)).
p871_q(g(a,b),a).
p871_q(_,g(a,b)).
p871(1.0,B) :- ((C == g(g(-7r5,1.0),[A,B,1]), p871_q(f(a),B)), findall(B, (p871_q(B,C)), C)).
p871(A,B) :- (B = _ ; B = c).
sodp_prog(871, random, [X,Y], p871(X,Y), [p871_q/2,p871/2]).

:- set_prolog_flag(optimise, true).
p872(X,Y,A) :- X = C, A = B.
p872(X,Y,B) :- !, C = h(f(a),[_],h(1.0,-9223372036854775808,A)), A = g(c,A).
sodp_prog(872, head, [[U|W],g(-9223372036854775808,1),Z,U,W], p872([U|W],g(-9223372036854775808,1),Z), [p872/3]).

:- set_prolog_flag(optimise, true).
p873(0,A,B,R) :- -(-5) =:= (-5 div max(2.5,B)), R is ((A ** 3) /\ 1).
p873(1,A,B,R) :- C = (7 rem 100), D is C + 1, R is 0, R2 = D.
p873(2,A,B,R) :- R is B, R == R, T is R.
p873(3,A,B,R) :- R is (((B // A) mod sqrt(max_tagged_integer)) * ([1] div -5)).
sodp_prog(873, arith, [N,R], p873(N,1r3,0,R), [p873/4]).

:- set_prolog_flag(optimise, false).
p874(0,A,B,R) :- R is B.
p874(1,A,B,R) :- max_tagged_integer =< (msb(7) - 7), R is abs(7).
sodp_prog(874, arith, [N,R], p874(N,a,2,R), [p874/4]).

:- set_prolog_flag(optimise, true).
p875_e(a,a,5).
p875_e(a,b,4).
:- table p875_t(+,+,last).
p875_t(X,Y,D) :- p875_e(X,Y,D).
p875(L) :- findall(X-Y-D, p875_t(X,Y,D), L0), msort(L0, L).
sodp_prog(875, tabled, [L], p875(L), [p875_e/3,p875/1]).

:- set_prolog_flag(optimise, false).
p876_q(123456789012345678901234567890,1).
p876_q(_,1).
p876_q(a,b).
p876_t(A,B) :- p876_q(A,B).
p876_t(A,B) :- true, throw(f(A,B,_)).
p876(X,Y,E,C,L,Z) :- catch(findall(X-Y, p876_t(X,Y), L), E, true).
sodp_prog(876, exc, [X,Y,E,C,L,Z], p876(X,Y,E,C,L,Z), [p876_q/2,p876/6,p876_t/2]).

:- set_prolog_flag(optimise, true).
p877(X,Y,f(f([_,B,A|B]))) :- A = "ab", A = g(f(123456789012345678901234567890),[A,C,_]).
p877(X,Y,B) :- X = "", A = c, Y = f(1r3).
p877(X,Y,A) :- A = 2, B = h(A,f(-9223372036854775808),g(A,A)).
sodp_prog(877, head, [X,Y,Z,U,W], p877(X,Y,Z), [p877/3]).

:- set_prolog_flag(optimise, true).
p878_q(X,Y) :- var(X).
p878_q(1,b) :- !.
p878_q(2,b).
p878_q(a,1.0).
p878_q(2,[x]).
p878(h(_,_,d),[a],0).
p878(123456789012345678901234567890,1,1) :- !.
p878(f(X),f(X),2) :- true.
p878(123456789012345678901234567890,1,3).
p878(123456789012345678901234567890,1.0,4).
sodp_prog(878, index, [K,V,I,Z], p878(K,1,I), [p878_q/2,p878/3]).

:- set_prolog_flag(optimise, false).
p879_q(f(a),f(b)).
p879_q(f(f(c)),Y).
p879_q(c,1r3) :- !.
p879(A,g(h("ab",B,1.0),f(A))) :- once((((C is (min(C,-5) / (0 + 0)) -> C is (2 - inf)) -> findall(A, (p879_q(1,C)), A) ; p879_q(C,_)))).
p879(h(_,A,C),B) :- (p879_q(C,B) -> (true, A is (truncate(max_tagged_integer) - 3)) ; call(;, p879_q(B,_), true)).
p879(B,g(A,f(17))) :- ((1 >> A) =:= B -> B < 2 ; (0 rem inf) =\= (-5 / A)).
sodp_prog(879, random, [X,Y], p879(X,Y), [p879_q/2,p879/2]).

:- set_prolog_flag(optimise, false).
p880_e(a,a,5).
p880_e(a,b,1).
p880_e(b,a,4).
p880_e(b,c,5).
p880_e(c,c,2).
:- table p880_t/1, p880_u/1.
p880_t(X) :- p880_e(X,Y,_), tnot(p880_t(Y)).
p880_u(a) :- tnot(p880_u(b)).
p880_u(b) :- tnot(p880_u(a)).
p880_u(c) :- tnot(p880_u(a)).
p880(X,T) :- member(X,[a,b,c,d]), call_delays(p880_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(880, tabled, [X,T], p880(X,T), [p880_e/3,p880/2]).

:- set_prolog_flag(optimise, true).
p881_q(2,Y).
p881_q(b,Y).
p881([],K,R), (X == a ; X == b) => R = X.
p881("ab",K,R) => true.
p881([],K,R), X \== Y => R = f(X,Y).
p881(g(X,X),_,R), (X == a ; X == b) => p881_q(X,R).
sodp_prog(881, ssu, [g(1,1),K,R,Z,W], p881(g(1,1),K,R), [p881_q/2,p881/3]).

:- set_prolog_flag(optimise, true).
p882_e(b,b,4).
p882_e(b,c,3).
:- table p882_t/1, p882_u/1.
p882_t(X) :- p882_e(X,Y,_), tnot(p882_t(Y)).
p882_u(X) :- member(X,[a,b]), tnot(p882_u(X)).
p882(X,T) :- member(X,[a,b,c,d]), call_delays(p882_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(882, tabled, [X,T], p882(X,T), [p882_e/3,p882/2]).

:- set_prolog_flag(optimise, true).
p883_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p883_w(_) :- shift(end).
p883_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p883_h(K, O) ; Out = [B|O], p883_h(K, O) ).
p883(O,Os,E,B) :- p883_h(p883_w([]), O).
sodp_prog(883, shift, [O,Os,E,B], p883(O,Os,E,B), [p883/4,p883_w/1,p883_h/2]).

:- set_prolog_flag(optimise, false).
p884_e(a,b,5).
p884_e(b,c,3).
p884_e(b,d,3).
p884_e(c,b,4).
:- table p884_t/1, p884_u/1.
p884_t(X) :- p884_e(X,Y,_), tnot(p884_t(Y)).
p884_u(X) :- member(X,[a,b]), tnot(p884_u(X)).
p884(X,T) :- member(X,[a,b,c,d]), call_delays(p884_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(884, tabled, [X,T], p884(X,T), [p884_e/3,p884/2]).

:- set_prolog_flag(optimise, false).
p885_q(123456789012345678901234567890,2).
p885_q(a,Y) :- !.
p885_q(_,1.0).
p885(A,h(g(C,B),1.0,f(B))) :- p885_q(B,B).
p885(B,C) :- C = f(17), (((B = g(h(B,A,[]),h("",0,B)) -> B \=@= g(g(A,"ab"),-0.0) ; var(B)) -> (p885_q(A,_), C \=@= f(C))) -> (\+ (true), throw(ball(_))) ; ((100 >= 2, B == c) -> (fail ; (C div 3) > (A mod 1r3)) ; (fail, A > B))).
p885([h(B,A,A)],17) :- (((0 < 3, float(A)) *-> call((compare(B, C, h(B,-7r5,"")))) ; (true, rational(C))) ; ((B = C *-> p885_q(f(a),_) ; compare(C, B, [A,[]])) -> (B == f(B) -> compare(C, A, g(0,A)) ; B = 2))).
sodp_prog(885, random, [X,Y], p885(X,Y), [p885_q/2,p885/2]).

:- set_prolog_flag(optimise, false).
p886(X,Y,B) :- Y = -9223372036854775808, compare(A, B, [C]).
p886(X,Y,B) :- Y = h(h(B,A,c),b,f("")), integer(B), X = f(h(A,-1,_)), Y = C.
sodp_prog(886, head, [[U|W],g(U,W),Z,U,W], p886([U|W],g(U,W),Z), [p886/3]).

:- set_prolog_flag(optimise, false).
p887_q(X,g(a,b)) :- nonvar(X).
p887_q(1.0,b).
p887(A,C) :- ((C = f(f(-1)) ; callable(C)) ; p887_q(A,C)).
p887(B,g([-7r5,C,_],f(1.5))) :- ((p887_q(A,C) ; !, true) -> (p887_q(1,A), compare(C, A, -9223372036854775808)) ; call((p887_q(A,_)))).
sodp_prog(887, random, [X,Y], p887(X,Y), [p887_q/2,p887/2]).

:- set_prolog_flag(optimise, true).
p888_q(a,_).
p888_q([X|_],c).
p888(f(g(B,A)),[[-7r5,f,C|B],f(A),f(-0.0)|C]) :- call(',', p888_q(B,_), !).
p888(A,A) :- B = [B,B], throw(ball(B)).
p888(f(f(A)),1) :- (((compare(C, A, 'A b') *-> C is 2.5 ; C == f('A b')) ; !, (p888_q(C,A), C @=< g(g("ab",_),g(A,C)))), (throw(A) *-> \+ (true) ; (compare(A, B, 2), C @=< b))).
sodp_prog(888, random, [X,Y], p888(X,Y), [p888_q/2,p888/2]).

:- set_prolog_flag(optimise, true).
p889(0,A,B,R) :- catch(R is ((gcd(100,A) << 1) /\ ((1 ^ 10) ** 3)), error(E,C), R = caught(E,C)).
p889(1,A,B,R) :- catch(R is 1, error(E,C), R = caught(E,C)).
sodp_prog(889, arith, [N,R], p889(N,3,2,R), [p889/4]).

:- set_prolog_flag(optimise, false).
p890_q(X,1) :- nonvar(X).
p890_q([],c).
p890(g(g(B,""),C),-0.0) :- findall(B, ((call((p890_q(a,C))), findall(A, (p890_q(C,C)), C))), L).
p890(f(A),C) :- call(->, p890_q(C,_), true).
sodp_prog(890, random, [X,Y], p890(X,Y), [p890_q/2,p890/2]).

:- set_prolog_flag(optimise, false).
p891_q(g(a,b),123456789012345678901234567890).
p891_q([X|_],"ab").
p891_q(X,123456789012345678901234567890) :- nonvar(X).
p891_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, throw(ball(x)), writeq_x = writeq_x), true.
p891_i(last,_,_,_,_).
p891(X,S,C,Ex,Z,L,B) :- catch((p891_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(891, cleanup, [X,S,C,Ex,Z,L,B], p891(X,S,C,Ex,Z,L,B), [p891_q/2,p891/7,p891_i/5]).

:- set_prolog_flag(optimise, true).
p892(X,Y,f(B)) :- A = -0.0, A = [C,h(0,B,A),f(B)], B @< f(h(A,-0.0,A)).
p892(X,Y,f(h(g(C,A),h(B,_,-9223372036854775808),f(123456789012345678901234567890)))) :- (1 rem -5) < 2.5, X = h(f(_),f(B),[_]), Y = f([B|A]), X = g(f(C),f(B)).
sodp_prog(892, head, [X,f,Z,U,W], p892(X,f,Z), [p892/3]).

:- set_prolog_flag(optimise, false).
p893_q(X,Y) :- var(X).
p893_q(_,"ab").
p893_q(g(X,X),Y).
p893(C,C) :- \+ (((A = f(C) *-> p893_q(B,A) ; p893_q(B,A)) -> call((compare(C, B, f(C)))))).
p893(h(f(A),g(C,B),"ab"),g(b,f(A))) :- A = f(f(b)), throw(B).
sodp_prog(893, random, [X,Y], p893(X,Y), [p893_q/2,p893/2]).

:- set_prolog_flag(optimise, false).
p894_q(f(a),"ab").
p894_q("ab",f(a)).
p894_q([X|_],f(b)).
p894_q(X,[]) :- var(X).
p894(g(g(C,c),h(C,C,A)),2) :- ((compare(C, C, [123456789012345678901234567890,-7r5,"ab"]), C is (gcd(3,0) mod (B mod -5))) ; !, (gcd(-5,3) > (100000000000000000000 + 1r3) *-> ! ; integer(C))).
sodp_prog(894, random, [X,Y], p894(X,Y), [p894_q/2,p894/2]).

:- set_prolog_flag(optimise, false).
p895_q(b,f(a)).
p895_q(1,2).
p895_q(X,f(f(c))) :- var(X).
p895(B,h(f("ab"),-7r5,A)) :- B = h(g(f(C),B),g(f(C),f(B)),f), p895_q(A,_).
p895(1r3,B) :- ((truncate(100000000000000000000) < (3 ^ -1) *-> string(A) ; A = A), (A = g(1,-9223372036854775808) -> C is 100 ; A = h([B,A],f,c))).
p895(C,C) :- findall(C, ((compare(B, C, 1), compound(B))), C).
sodp_prog(895, random, [X,Y], p895(X,Y), [p895_q/2,p895/2]).

:- set_prolog_flag(optimise, true).
p896_q(g(a,b),[x]).
p896_q(_,1.0) :- !.
p896(A,f(h(C,1.5,B))) :- catch(((100 > float(2), p896_q(A,B))), error(E,_), ((p896_q(a,_) -> B >= A))).
p896(f(h(B,17,B)),g(g(17,A),A)) :- call((!)).
p896(C,B) :- (p896_q(A,A) -> (call((p896_q(C,B))), (A = g([1.5|C],B), true))).
sodp_prog(896, random, [X,Y], p896(X,Y), [p896_q/2,p896/2]).

:- set_prolog_flag(optimise, false).
p897(X,Y,C) :- X = C, Y = g(_,f(2)).
p897(X,Y,C) :- A = A, Y = [A|C].
p897(X,Y,f(h(-0.0,g(A,-9223372036854775808),f))) :- A = g([-1,A],A), C = g(C,C), Y = [f(B),[0|A],17|A], X = g(f(B),g(17,A)).
sodp_prog(897, head, [X,f(-0.0),Z,U,W], p897(X,f(-0.0),Z), [p897/3]).

:- set_prolog_flag(optimise, false).
p898_q(f(X),f(b)) :- var(X).
p898_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), exit, Z = bound), X == 1.
p898_i(last,_,_,_,_).
p898(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p898_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(898, cleanup, [X,S,C,Ex,Z,L,B], p898(X,S,C,Ex,Z,L,B), [p898_q/2,p898/7,p898_i/5]).

:- set_prolog_flag(optimise, false).
p899_q(X,1r3) :- var(X).
p899_q(f(a),1).
p899_q(_,"ab") :- true.
p899(C,-9223372036854775808) :- (((B = B -> abs(2) >= min(random_float_x,B) ; p899_q(_,A)) -> p899_q(B,C) ; p899_q(A,_)) ; !, (\+ (true), \+ (compare(C, B, f(C))))).
sodp_prog(899, random, [X,Y], p899(X,Y), [p899_q/2,p899/2]).

:- set_prolog_flag(optimise, true).
p900_q(a,_).
p900_q(f(b),123456789012345678901234567890).
p900_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p900_q(a,X), external_exception(Ex), nb_setval(p900_v, done)), throw(after).
p900_i(last,_,_,_,_).
p900(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p900_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(900, cleanup, [X,S,C,Ex,Z,L,B], p900(X,S,C,Ex,Z,L,B), [p900_q/2,p900/7,p900_i/5]).

:- set_prolog_flag(optimise, true).
p901_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p901_w(_) :- fail.
p901_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p901_h(K, O) ; Out = [B|O], p901_h(K, O) ).
p901(O,Os,E,B) :- p901_h(p901_w([]), O).
sodp_prog(901, shift, [O,Os,E,B], p901(O,Os,E,B), [p901/4,p901_w/1,p901_h/2]).

:- set_prolog_flag(optimise, true).
p902_q(c,f(f(c))).
p902_q([],f(f(c))).
p902_q(g(X,X),f(b)).
p902_q([x],f(f(c))) :- true.
p902_q(a,[x]).
p902(123456789012345678901234567890,[H|T],0) :- true.
p902(h(_,_,d),"ab",1) :- true.
p902(1,1r3,2) :- !.
sodp_prog(902, index, [K,V,I,Z], p902(a,h(Z,b,d),I), [p902_q/2,p902/3]).

:- set_prolog_flag(optimise, true).
p903_q(f(a),[]).
p903_q("ab",a).
p903_q([],_).
p903_q([X|_],f(a)).
p903(h(A,C,h([],[],B)),B) :- (C = h(f(B),A,_) ; p903_q(A,_)).
p903(a,B) :- B = A, (findall(A, ((A = [[-1|B]|A] ; !)), B), ((B = f(f(A)) ; A = B), (B = g(A,f(C)) ; !))).
p903(B,A) :- (p903_q(A,B), A = g(C,C)).
sodp_prog(903, random, [X,Y], p903(X,Y), [p903_q/2,p903/2]).

:- set_prolog_flag(optimise, true).
p904_q(g(X,X),a).
p904_q([x],"ab").
p904(g(X,X),Z,R), p904_q(X,_) => true.
p904(1,_,R) => R = f(X,Y).
p904(a,_,R) => (R = 1 ; R = 2).
p904(g(X,Y),Z,R), X == a => R = f(X,Y).
sodp_prog(904, ssu, [1,K,R,Z,W], p904(1,K,R), [p904_q/2,p904/3]).

:- set_prolog_flag(optimise, false).
p905_q(b,c).
p905_q(g(X,X),_).
p905(B,17) :- (p905_q(a,B) -> ! ; atom(C)).
sodp_prog(905, random, [X,Y], p905(X,Y), [p905_q/2,p905/2]).

:- set_prolog_flag(optimise, false).
p906_q(f(a),1).
p906_q(_,"ab").
p906_q([],_).
p906_t(A,B) :- A is B + a.
p906_t(A,B) :- A = 1, A = f(B), throw(A).
p906(X,Y,E,C,L,Z) :- catch(findall(X-Y, p906_t(X,Y), L), E, true).
sodp_prog(906, exc, [X,Y,E,C,L,Z], p906(X,Y,E,C,L,Z), [p906_q/2,p906/6,p906_t/2]).

:- set_prolog_flag(optimise, false).
p907(A,B,C) :- catch((b_setval(p907_k, -7r5), nb_delete(p907_k), b_getval(p907_k2, C)), error(E,_), C = e(E)).
p907(x,y,z).
sodp_prog(907, global, [A,B,C], p907(A,B,C), [p907/3]).

:- set_prolog_flag(optimise, true).
p908_e(a,a,5).
p908_e(a,b,3).
p908_e(b,a,4).
p908_e(c,a,4).
:- table p908_t/2.
p908_t(X,Y) :- p908_e(X,Y,_).
p908_t(X,Y) :- p908_t(X,Z), p908_e(Z,Y,_).
p908(L) :- findall(X-Y, (p908_t(X,Y)), L0), sort(L0, L).
p908_c(X,Y) :- p908_t(X,Y).
sodp_prog(908, tabled, [L,M], (p908(L), findall(X-Y, p908_c(X,Y), M0), sort(M0,M)), [p908_e/3,p908/1]).

:- set_prolog_flag(optimise, false).
p909(0,A,B,R) :- B =< B, R is (7 >> (gcd(2.5,B) /\ 2.5)).
p909(1,A,B,R) :- R is ((\(B) >> (3 * B)) mod ((1.5 ^ 1) * gcd(A,[1]))).
p909(2,A,B,R) :- R is (((B // 1.5) * (A ** 1)) << 10).
sodp_prog(909, arith, [N,R], p909(N,2.5,0.0,R), [p909/4]).

:- set_prolog_flag(optimise, true).
p910(0,A,B,R) :- ((3 /\ B) << 1) =< 100, R is (B >> max(2,(A mod 2))).
p910(1,A,B,R) :- (B - truncate(100)) =< (pi xor gcd(B,2)), R is sign((1 /\ B)).
p910(2,A,B,R) :- catch(R is -(A), error(E,C), R = caught(E,C)).
sodp_prog(910, arith, [N,R], p910(N,a,0.0,R), [p910/4]).

:- set_prolog_flag(optimise, false).
p911(0,A,B,R) :- R is sign((100 mod 100)), R == R, T is R.
p911(1,A,B,R) :- R is B.
p911(2,A,B,R) :- ((2 - 7) * a) =< min(3,(3 div 1)), R is 2.
p911(3,A,B,R) :- R is B.
sodp_prog(911, arith, [N,R], p911(N,1,0.0,R), [p911/4]).

:- set_prolog_flag(optimise, false).
p912_q(2,"ab").
p912_q(2,Y).
p912_q("ab",[x]) :- !.
p912_q(1r3,1.0) :- !.
p912(1r3,f("ab")) :- ((fail -> A = B ; !) -> (C = B -> is_list(B) ; p912_q(f(a),_)) ; (C is 100, !)).
p912(B,B) :- (findall(B, (p912_q(1,B)), C) ; throw(oops)).
p912(f(f(-7r5)),f(C)) :- throw(ball(_)).
sodp_prog(912, random, [X,Y], p912(X,Y), [p912_q/2,p912/2]).

:- set_prolog_flag(optimise, false).
p913(X,Y,C) :- !, X = B.
p913(X,Y,A) :- Y = [C|B], X = h(A,[17,C,B],g(a,C)), Y = h([1,C,B],f(B),B).
sodp_prog(913, head, [X,g(U,W),Z,U,W], p913(X,g(U,W),Z), [p913/3]).

:- set_prolog_flag(optimise, true).
p914_q(123456789012345678901234567890,c).
p914_q(c,b).
p914_q(1r3,f(b)).
p914(f,[f(2),g(C,f)|C]) :- (\+ (B = 1.5), (! ; C < 7)).
p914(g(f(-1),f(A)),A) :- throw(B).
p914(C,A) :- \+ (B \=@= [C,h(0,1.0,B)]).
sodp_prog(914, random, [X,Y], p914(X,Y), [p914_q/2,p914/2]).

:- set_prolog_flag(optimise, false).
p915_q(f(X),g(a,b)).
p915_q(c,2) :- fail.
p915_q(_,f(a)).
p915(h(1.0,g(A,B),[B,C,'A b'|C]),17) :- ((p915_q(A,_) ; (B == -7r5, B is -(C))), ((B is (B // max(1,B)) ; rational(B)), (p915_q(_,A) ; !, C is (succ_x(0) ^ 10)))).
p915(-0.0,f(f(_))) :- (true ; p915_q(_,C)).
sodp_prog(915, random, [X,Y], p915(X,Y), [p915_q/2,p915/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p916_d/1.
p916_d(0).
p916_d(1).
p916_d(2).
p916_d(3).
p916(L,M) :- findall(X, (p916_d(X), asserta(p916_d(8)), retractall(p916_d(_))), L), findall(Y, p916_d(Y), M).
sodp_prog(916, luv, [L,M], p916(L,M), [p916/2]).

:- set_prolog_flag(optimise, true).
p917_q(b,1.0).
p917_q([x],[]).
p917(g(X,X),K,R) => fail.
p917("ab",_,R), nonvar(X) => fail.
sodp_prog(917, ssu, [g(1,1),K,R,Z,W], p917(g(1,1),K,R), [p917_q/2,p917/3]).

:- set_prolog_flag(optimise, false).
p918_q([],f(b)).
p918_q([X|_],[x]) :- fail.
p918_q(f(b),1).
p918_q(_,f(a)).
p918(A,C) :- (findall(B, (findall(C, ((C / 2) =< 3), L)), A), catch(((A = f(h(1.5,A,C)) ; !, A @> "ab")), error(E,_), ((p918_q(B,C), fail)))).
p918(B,C) :- ((!, p918_q(A,C)) ; (true -> ! ; compare(A, A, f(A)))).
p918(B,C) :- (p918_q(B,B) ; !, (!, B =@= f([C,""]))).
sodp_prog(918, random, [X,Y], p918(X,Y), [p918_q/2,p918/2]).

:- set_prolog_flag(optimise, true).
p919_q(f(a),f(f(c))).
p919_q(123456789012345678901234567890,123456789012345678901234567890).
p919_q(1,g(a,b)) :- true.
p919_q(X,2) :- nonvar(X).
p919(f(f(B)),A) :- ((C = 1r3, true) ; (p919_q(A,_), A = g(1.5,A))).
sodp_prog(919, random, [X,Y], p919(X,Y), [p919_q/2,p919/2]).

:- set_prolog_flag(optimise, true).
p920_q(1,2).
p920_q(2,b).
p920_q(f(b),1).
p920(B,f(A)) :- (true -> p920_q(a,_) ; p920_q(1,_)).
p920(f(0),A) :- (p920_q(a,_), p920_q(1,_)).
p920(B,[]) :- call((fail ; !, p920_q(C,B))).
sodp_prog(920, random, [X,Y], p920(X,Y), [p920_q/2,p920/2]).

:- set_prolog_flag(optimise, true).
p921_q(_,f(b)) :- true.
p921_q(_,1.0) :- true.
p921_q([],Y) :- fail.
p921_q(1.0,2).
p921(A,h(f(A),f(C),A)) :- (findall(B, (\+ (B is pi)), A) ; !, p921_q(B,_)).
p921(f(_),C) :- ((A = [g(C,B)] ; !, C = h(B,A,f(C))) -> (3 =< C, p921_q(f(a),C))).
p921(B,B) :- ((C = A -> B @=< h(g(C,B),f(2),g(B,B)) ; A = h(a,g(C,B),g(123456789012345678901234567890,0))) ; p921_q(A,B)).
sodp_prog(921, random, [X,Y], p921(X,Y), [p921_q/2,p921/2]).

:- set_prolog_flag(optimise, false).
p922_q(a,1r3).
p922_q(f(X),2).
p922(f([A,[]|C]),g(a,g(C,C))) :- \+ ((atomic(C), sign(a) =\= max(-5,2))).
p922([[A,B|B],[B,f,17],f],C) :- C = [[C,h(-9223372036854775808,C,C)|A],f(f(A))], ((C is A -> A is -5), catch((A is (min(e,C) ^ 10)), _, (A = A))).
p922([B,g(_,B),A],C) :- ((p922_q(f(a),A), p922_q(B,C)) *-> (fail, rational(C)) ; (sqrt(2) =\= B -> compare(A, A, a) ; A = B)).
sodp_prog(922, random, [X,Y], p922(X,Y), [p922_q/2,p922/2]).

:- set_prolog_flag(optimise, false).
p923_q([],g(a,b)) :- true.
p923_q(f(b),g(a,b)).
p923(X,a,R), X = Y => true.
p923(1.0,K,R) => p923_q(X,R).
sodp_prog(923, ssu, [[1,2],K,R,Z,W], p923([1,2],K,R), [p923_q/2,p923/3]).

:- set_prolog_flag(optimise, true).
p924(0,A,B,R) :- R is 1.
p924(1,A,B,R) :- ( R is 2 -> true ; R = no ).
p924(2,A,B,R) :- R is B.
p924(3,A,B,R) :- ( R is integer(B) -> true ; R = no ).
sodp_prog(924, arith, [N,R], p924(N,1r3,5,R), [p924/4]).

:- set_prolog_flag(optimise, false).
p925_q(b,Y).
p925_q(f(a),2).
p925_q(1.0,123456789012345678901234567890).
p925(B,[[f,B,B],B,a|C]) :- B = C, (true *-> p925_q(a,A) ; p925_q(C,C)).
p925(A,B) :- (call(p925_q, C, B) -> findall(C, (findall(B, (p925_q(C,A)), A)), A) ; ((B is cot((C / 100)) *-> p925_q(C,B) ; !), p925_q(B,_))).
p925(B,B) :- (call(;, p925_q(B,_), true) -> \+ (\+ (compare(B, B, 123456789012345678901234567890))) ; ((A is 100 -> C = 2 ; !) -> (p925_q(1,_) -> B is C ; sqrt(1) < min(A,A)) ; (B = [f(B),g(C,A),C], p925_q(B,_)))).
sodp_prog(925, random, [X,Y], p925(X,Y), [p925_q/2,p925/2]).

:- set_prolog_flag(optimise, true).
p926_q([x],a).
p926_q(X,f(a)) :- nonvar(X).
p926(C,C) :- B = 17, (compare(C, C, f(A)), C = B).
sodp_prog(926, random, [X,Y], p926(X,Y), [p926_q/2,p926/2]).

:- set_prolog_flag(optimise, false).
p927_q("ab",_).
p927_q(f(a),Y) :- !.
p927_q(f(X),1r3).
p927_q(f(b),123456789012345678901234567890) :- fail.
p927(A,f(h(-1,1,-0.0))) :- call((fail ; !, p927_q(C,A))).
p927(A,g(f(f),h(a,1.0,b))) :- ((B * inf) >= (7 + 1) ; !, atomic(A)).
sodp_prog(927, random, [X,Y], p927(X,Y), [p927_q/2,p927/2]).

:- set_prolog_flag(optimise, true).
p928_q(f(f(c)),1).
p928_q(1.0,"ab") :- fail.
p928_q([X|_],f(a)).
p928_t(A,B) :- call((A, B)).
p928_t(A,B) :- p928_q(A,B), call((A, B)).
p928(X,Y,E,C,L,Z) :- catch((p928_t(X,Y), fail ; X = after), E, true).
sodp_prog(928, exc, [X,Y,E,C,L,Z], p928(X,Y,E,C,L,Z), [p928_q/2,p928/6,p928_t/2]).

:- set_prolog_flag(optimise, true).
p929_q([x],1r3).
p929_q(a,f(f(c))).
p929_q(f(b),1).
p929(C,A) :- (B = f('A b') -> ! ; p929_q(_,B)).
p929(A,B) :- p929_q(A,C).
sodp_prog(929, random, [X,Y], p929(X,Y), [p929_q/2,p929/2]).

:- set_prolog_flag(optimise, false).
p930_q(g(X,X),a).
p930_q(f(a),a).
p930(c,[h(C,"",_)]) :- ((p930_q(A,B) -> call((p930_q(f(a),_)))), ((A = g(g("",0),A), A @=< g(f(-0.0),123456789012345678901234567890)) ; (! -> (3 rem B) =\= (7 * 1) ; !))).
p930(-1,g(A,B)) :- B = g(f,-7r5), (B = B -> true ; callable(C)).
p930(B,C) :- B = 1.5, ((C is 7 ; B @=< B), (p930_q(1,B) -> compare(A, A, C) ; p930_q(f(a),A))).
sodp_prog(930, random, [X,Y], p930(X,Y), [p930_q/2,p930/2]).

:- set_prolog_flag(optimise, false).
p931_q([],c).
p931_q([X|_],2).
p931_q([x],a).
p931_q([],1r3).
p931([c,-0.0,-7r5],C) :- catch((A = C), ball(E), (1.5 >= min(7,B))).
sodp_prog(931, random, [X,Y], p931(X,Y), [p931_q/2,p931/2]).

:- set_prolog_flag(optimise, true).
p932_q(2,1.0) :- true.
p932_q(_,_).
p932_q(123456789012345678901234567890,f(b)).
p932_t(A,B) :- A =.. B.
p932_t(A,B) :- A = 1, functor(A, B, 3).
p932(X,Y,E,C,L,Z) :- catch(catch(p932_t(X,Y), nomatch, throw(again(x))), again(Z), true).
sodp_prog(932, exc, [X,Y,E,C,L,Z], p932(X,Y,E,C,L,Z), [p932_q/2,p932/6,p932_t/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p933_d/1.
p933_d(0).
p933_w(0) :- !.
p933_w(N) :- ( p933_d(_), asserta(p933_d(8)), fail ; true ), M is N - 1, p933_w(M).
p933(L,M) :- p933_w(2), findall(Y, p933_d(Y), L), M = x.
sodp_prog(933, luv, [L,M], p933(L,M), [p933/2]).

:- set_prolog_flag(optimise, true).
p934(A,B,C) :- catch((b_setval(p934_k, A), nb_delete(p934_k), nb_current(p934_k, C), nb_current(p934_k2, A)), error(E,_), C = e(E)).
p934(x,y,z).
sodp_prog(934, global, [A,B,C], p934(A,B,C), [p934/3]).

:- set_prolog_flag(optimise, true).
p935(0,A,B,R) :- ( R is (1 xor 2) -> true ; R = no ).
p935(1,A,B,R) :- R is 100.
p935(2,A,B,R) :- ( R is A -> true ; R = no ).
p935(3,A,B,R) :- C = sign(B), D is C + 1, R is succ_x(A), R2 = D.
sodp_prog(935, arith, [N,R], p935(N,100000000000000000000,2,R), [p935/4]).

:- set_prolog_flag(optimise, true).
p936_q([],_).
p936_q([],f(a)).
p936_q(f(X),Y).
p936_t(A,B) :- must_be(integer, A).
p936_t(A,B) :- p936_q(A,B), msort(A, B).
p936(X,Y,E,C,L,Z) :- catch((p936_t(X,Y), fail ; X = after), error(E, context(C,_)), true).
sodp_prog(936, exc, [X,Y,E,C,L,Z], p936(X,Y,E,C,L,Z), [p936_q/2,p936/6,p936_t/2]).

:- set_prolog_flag(optimise, false).
p937_q(_,c).
p937_q("ab",g(a,b)).
p937_q(X,1.0) :- var(X).
p937_q(b,1r3).
p937(a,1r3,0) :- !.
p937(g(X,b),"ab",1) :- !.
p937(f(a),1r3,2) :- true.
p937(b,1.0,3) :- !.
sodp_prog(937, index, [K,V,I,Z], p937(h(Z,b,d),V,I), [p937_q/2,p937/3]).

:- set_prolog_flag(optimise, true).
p938(A,B,C) :- catch((( nb_setval(p938_k, f(A)), fail ; true ), nb_delete(p938_k), nb_setval(p938_k2, g(C,g(1.0,0)))), error(E,_), C = e(E)).
p938(x,y,z).
sodp_prog(938, global, [A,B,C], p938(A,B,C), [p938/3]).

:- set_prolog_flag(optimise, false).
p939_e(a,b,3).
p939_e(b,c,3).
p939_e(d,c,3).
:- table p939_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p939_t(X,Y,D) :- p939_e(X,Y,D).
p939_t(X,Y,D) :- p939_t(X,Z,D1), p939_e(Z,Y,D2), D is D1+D2.
p939(L) :- findall(X-Y-D, p939_t(X,Y,D), L0), msort(L0, L).
sodp_prog(939, tabled, [L], p939(L), [p939_e/3,p939/1]).

:- set_prolog_flag(optimise, false).
p940_q(X,c) :- var(X).
p940_q("ab",1r3).
p940_q(1.0,1r3).
p940_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), exit, writeq_x = writeq_x), throw(after).
p940_i(last,_,_,_,_).
p940(X,S,C,Ex,Z,L,B) :- catch((p940_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(940, cleanup, [X,S,C,Ex,Z,L,B], p940(X,S,C,Ex,Z,L,B), [p940_q/2,p940/7,p940_i/5]).

:- set_prolog_flag(optimise, true).
p941(A,B,C) :- catch((nb_delete(p941_k), nb_setval(p941_k2, f(f)), nb_getval(p941_k2, C)), error(E,_), C = e(E)).
p941(x,y,z).
sodp_prog(941, global, [A,B,C], p941(A,B,C), [p941/3]).

:- set_prolog_flag(optimise, false).
p942_q([X|_],f(f(c))).
p942_q(X,1.0) :- nonvar(X).
p942_q(b,a).
p942(g(g(A,C),g(A,2)),C) :- ((!, B = B) -> (-5 >= (100 * 2) -> C = B) ; findall(A, (C = g(2,f(1r3))), C)).
p942(C,C) :- (p942_q(A,A) ; !).
p942(A,f(g(B,A))) :- ((p942_q(A,_), p942_q(B,B)), findall(B, (p942_q(a,C)), L)).
sodp_prog(942, random, [X,Y], p942(X,Y), [p942_q/2,p942/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p943_d/1.
p943_d(0).
p943(L,M) :- findall(R-X, (clause(p943_d(X), true, R0), retract(p943_d(1)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p943_d(Y), M).
sodp_prog(943, luv, [L,M], p943(L,M), [p943/2]).

:- set_prolog_flag(optimise, true).
p944_q([x],f(a)).
p944_q(f(f(c)),f(b)).
p944_q([x],1.0) :- !.
p944_t(A,B) :- A =.. B.
p944_t(A,B) :- true, throw(f(A,B,_)).
p944(X,Y,E,C,L,Z) :- catch(findall(X-Y, p944_t(X,Y), L), E, true).
sodp_prog(944, exc, [X,Y,E,C,L,Z], p944(X,Y,E,C,L,Z), [p944_q/2,p944/6,p944_t/2]).

:- set_prolog_flag(optimise, true).
p945(0,A,B,R) :- R is (min((1 xor e),2) mod 1), R == R, T is R.
p945(1,A,B,R) :- A > 2, R is 2.
sodp_prog(945, arith, [N,R], p945(N,a,0.0,R), [p945/4]).

:- set_prolog_flag(optimise, false).
p946_q(X,f(b)) :- nonvar(X).
p946_q(1.0,_).
p946_q(X,1) :- var(X).
p946(A,B) :- (true, p946_q(C,_)).
p946(f(g(A,"")),A) :- C = 1.0, ((B is ((B / A) - (1r3 rem B)) *-> A is ((7 // 100) << 0) ; A == 1.0) -> (compare(A, A, h(B,B,0)), true) ; call((p946_q(1,B)))).
sodp_prog(946, random, [X,Y], p946(X,Y), [p946_q/2,p946/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p947_d/1.
p947_d(0).
p947_d(1).
p947_d(2).
p947_d(3).
p947_w(0) :- !.
p947_w(N) :- ( p947_d(_), assertz(p947_d(9)), fail ; true ), M is N - 1, p947_w(M).
p947(L,M) :- p947_w(2), findall(Y, p947_d(Y), L), M = x.
sodp_prog(947, luv, [L,M], p947(L,M), [p947/2]).

:- set_prolog_flag(optimise, true).
p948_e(a,a,3).
p948_e(b,c,4).
:- table p948_t(+,+,+).
p948_t(X,Y,D) :- p948_e(X,Y,D).
p948(L) :- findall(X-Y-D, p948_t(X,Y,D), L0), msort(L0, L).
sodp_prog(948, tabled, [L], p948(L), [p948_e/3,p948/1]).

:- set_prolog_flag(optimise, false).
p949(X,Y,C) :- X = A, Y = [C,g(C,A),[C,C]], !.
p949(X,Y,B) :- X = C, A = C, X = g([A],[-0.0|C]), !.
sodp_prog(949, head, [X,g(U,W),Z,U,W], p949(X,g(U,W),Z), [p949/3]).

:- set_prolog_flag(optimise, true).
p950_q([],_).
p950_q(1r3,g(a,b)).
p950_q([],_).
p950_q(1r3,2) :- true.
p950(B,B) :- catch((call(((B is ((-5 xor B) xor A) -> p950_q(A,A) ; (7 - 7) =:= (B >> 1))))), _, (p950_q(B,C))).
p950(-1,B) :- A = f(g(g("ab",A),g(A,a))), ((findall(B, (compare(C, C, C)), B), (p950_q(a,C) ; !)) ; !, call(((compare(C, C, c), C = A)))).
sodp_prog(950, random, [X,Y], p950(X,Y), [p950_q/2,p950/2]).

:- set_prolog_flag(optimise, true).
p951_q(f(b),1.0).
p951_q(2,2).
p951_q(123456789012345678901234567890,1).
p951_q(f(a),a).
p951(C,f(B)) :- ((p951_q(a,C) ; p951_q(1,B)) -> once((fail))).
p951(B,A) :- (\+ (catch((compare(C, B, _)), _, (p951_q(C,C)))) -> catch((throw(ball(_))), error(E,_), (findall(B, (p951_q(_,A)), A))) ; ((true *-> B = [] ; p951_q(1,_)) -> (B @< g(g(0,A),g(C,B)), p951_q(a,A)) ; (p951_q(A,B), fail))).
p951(B,C) :- (compare(C, B, g(A,c)) -> float(A)).
sodp_prog(951, random, [X,Y], p951(X,Y), [p951_q/2,p951/2]).

:- set_prolog_flag(optimise, false).
p952_e(a,a,3).
p952_e(a,b,2).
p952_e(b,a,3).
:- table p952_t(+,+,max).
p952_t(X,Y,D) :- p952_e(X,Y,D).
p952(L) :- findall(X-Y-D, p952_t(X,Y,D), L0), msort(L0, L).
sodp_prog(952, tabled, [L], p952(L), [p952_e/3,p952/1]).

:- set_prolog_flag(optimise, true).
p953_q(g(X,X),[]).
p953_q(g(X,X),1).
p953_q(g(a,b),b).
p953_t(A,B) :- length(A, a).
p953_t(A,B) :- p953_q(A,B), undefined_p953_x.
p953(X,Y,E,C,L,Z) :- catch(catch(p953_t(X,Y), nomatch, throw(again(x))), again(Z), true).
sodp_prog(953, exc, [X,Y,E,C,L,Z], p953(X,Y,E,C,L,Z), [p953_q/2,p953/6,p953_t/2]).

:- set_prolog_flag(optimise, true).
p954(X,Y,C) :- Y = 1r3, Y = B, X = A.
p954(X,Y,C) :- compare(B, C, A), A = B.
p954(X,Y,B) :- Y = f(f(B)), A = h([c,A|C],f(A),f(a)).
sodp_prog(954, head, ['A b',Y,Z,U,W], p954('A b',Y,Z), [p954/3]).

:- set_prolog_flag(optimise, false).
p955_q(f(b),2).
p955_q("ab",f(a)).
p955_q(1r3,Y).
p955_q(f(a),"ab").
p955_q(X,2) :- nonvar(X).
p955_q(g(X,X),[x]).
p955(1r3,1.0,0).
p955(b,_,1).
p955(a,f(f(X)),2).
p955([],h(_,_,d),3) :- true.
sodp_prog(955, index, [K,V,I,Z], p955(K,1.0,I), [p955_q/2,p955/3]).

:- set_prolog_flag(optimise, true).
p956(A,B,C) :- catch((b_getval(p956_k, A), ( nb_setval(p956_k2, f(B)), fail ; true ), nb_current(p956_k, C)), error(E,_), C = e(E)).
p956(x,y,z).
sodp_prog(956, global, [A,B,C], p956(A,B,C), [p956/3]).

:- set_prolog_flag(optimise, false).
p957_q(123456789012345678901234567890,a).
p957_q(1r3,_).
p957(1r3,C) :- (((p957_q(_,A), p957_q(1,C)), (A = -1 -> ! ; A = A)) -> throw(A) ; catch(((p957_q(B,C) -> ! ; !)), ball(E), ((true -> !)))).
sodp_prog(957, random, [X,Y], p957(X,Y), [p957_q/2,p957/2]).

:- set_prolog_flag(optimise, false).
p958_e(a,b,3).
p958_e(a,c,3).
p958_e(a,d,1).
p958_e(d,c,2).
p958_e(d,d,4).
:- table p958_t(+,+,-).
p958_t(X,Y,D) :- p958_e(X,Y,D).
p958_t(X,Y,D) :- p958_t(X,Z,D1), p958_e(Z,Y,D2), D is D1+D2.
p958(L) :- findall(X-Y-D, p958_t(X,Y,D), L0), msort(L0, L).
sodp_prog(958, tabled, [L], p958(L), [p958_e/3,p958/1]).

:- set_prolog_flag(optimise, false).
:- dynamic p959_d/1.
p959_d(0).
p959_d(1).
p959_d(2).
p959(L,M) :- findall(X, (p959_d(X), asserta(p959_d(8)), assertz(p959_d(9))), L), findall(Y, p959_d(Y), M).
sodp_prog(959, luv, [L,M], p959(L,M), [p959/2]).

:- set_prolog_flag(optimise, false).
p960_q(c,c).
p960_q(f(f(c)),"ab").
p960_q(X,_) :- nonvar(X).
p960_t(A,B) :- number_codes(A, "3x").
p960_t(A,B) :- p960_q(A,B), throw(ball(A)).
p960(X,Y,E,C,L,Z) :- catch((p960_t(X,Y), fail ; X = after), E, true).
sodp_prog(960, exc, [X,Y,E,C,L,Z], p960(X,Y,E,C,L,Z), [p960_q/2,p960/6,p960_t/2]).

:- set_prolog_flag(optimise, false).
p961_q(123456789012345678901234567890,123456789012345678901234567890).
p961_q(123456789012345678901234567890,f(b)).
p961_q(a,b).
p961_q(X,1.0) :- var(X).
p961(-7r5,"ab") :- (((p961_q(B,_) ; p961_q(1,B)) ; !, ignore((!))) -> catch(((C = B, integer(A))), E, ((!, p961_q(B,A)))) ; p961_q(B,C)).
p961("ab",g(B,C)) :- (compare(B, B, A) ; !, p961_q(_,_)).
sodp_prog(961, random, [X,Y], p961(X,Y), [p961_q/2,p961/2]).

:- set_prolog_flag(optimise, true).
p962_q(_,"ab").
p962_q(g(X,X),c).
p962_q(f(f(c)),a).
p962_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), exit, Z = bound), X > 1.
p962_i(last,_,_,_,_).
p962(X,S,C,Ex,Z,L,B) :- catch(once(p962_i(X,S,C,Ex,Z)), B, true).
sodp_prog(962, cleanup, [X,S,C,Ex,Z,L,B], p962(X,S,C,Ex,Z,L,B), [p962_q/2,p962/7,p962_i/5]).

:- set_prolog_flag(optimise, false).
p963_q(_,f(b)).
p963_q(b,g(a,b)).
p963(g(X,X),Z,R), nonvar(X) => R = f(X,Y).
p963(g(X,X),K,R), integer(X) => R = X.
p963(_,K,R), X = Y => !, R = c.
sodp_prog(963, ssu, [7,K,R,Z,W], p963(7,K,R), [p963_q/2,p963/3]).

:- set_prolog_flag(optimise, true).
p964(0,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
p964(1,A,B,R) :- 7 > (integer(2.5) // 100), R is -5.
p964(2,A,B,R) :- R is random_float_x, R == R, T is R.
p964(3,A,B,R) :- R is sqrt(A).
sodp_prog(964, arith, [N,R], p964(N,_,-1,R), [p964/4]).

:- set_prolog_flag(optimise, false).
p965_q(c,b).
p965_q(g(X,X),"ab").
p965_q(f(X),f(a)) :- true.
p965(X,f(X),0).
p965(1r3,g(a,X),1) :- p965_q(a,_).
p965(f(f(X)),g(a,X),2).
p965(1,h(a,b,c),3).
p965(f(X),[H|T],4).
sodp_prog(965, index, [K,V,I,Z], p965(f(f(c)),a,I), [p965_q/2,p965/3]).

:- set_prolog_flag(optimise, false).
p966_e(a,a,2).
p966_e(a,b,2).
p966_e(b,a,1).
:- table p966_t/2 as subsumptive.
p966_t(X,Y) :- p966_e(X,Y,_).
p966_t(X,Y) :- p966_e(X,Z,_), p966_t(Z,Y).
p966(L,M) :- findall(x, p966_t(a,_), L), findall(Y, p966_t(Y,Y), M0), sort(M0, M).
sodp_prog(966, tabled, [L,M], p966(L,M), [p966_e/3,p966/2]).

:- set_prolog_flag(optimise, false).
p967_q([],1).
p967_q(1,2).
p967_q([X|_],b).
p967_q(f(X),g(a,b)).
p967(b,h(_,_,d),0).
p967(f(X),g(X,b),1).
p967(1.0,f(a),2) :- !.
p967(1.0,f(a),3) :- true.
p967(f(X),[a],4) :- p967_q(a,_).
sodp_prog(967, index, [K,V,I,Z], p967([],V,I), [p967_q/2,p967/3]).

:- set_prolog_flag(optimise, false).
p968(0,A,B,R) :- R is min(min((100 mod 100),integer(0)),min(2,A)).
p968(1,A,B,R) :- C = [1], D is C + 1, R is (msb(7) << 2), R2 = D.
p968(2,A,B,R) :- R is float(A).
p968(3,A,B,R) :- ( R is (((A /\ B) >> (A << 1)) /\ A) -> true ; R = no ).
sodp_prog(968, arith, [N,R], p968(N,a,-1,R), [p968/4]).

:- set_prolog_flag(optimise, false).
p969_q(1,123456789012345678901234567890).
p969_q(a,a) :- !.
p969(g(f(1r3),2),g(17,f(_))) :- throw(ball(A)).
p969(g([C],f(0)),g([C,"",1r3],[b,_])) :- p969_q(C,B).
p969(A,B) :- ignore((B = [-7r5,""])).
sodp_prog(969, random, [X,Y], p969(X,Y), [p969_q/2,p969/2]).

:- set_prolog_flag(optimise, true).
p970(A,B,C) :- catch((b_setval(p970_k2, A), B = 0, nb_getval(p970_k, C)), error(E,_), C = e(E)).
p970(x,y,z).
sodp_prog(970, global, [A,B,C], p970(A,B,C), [p970/3]).

:- set_prolog_flag(optimise, true).
p971_q(f(a),a).
p971_q(g(a,b),f(b)).
p971_q(b,a).
p971_q([x],b) :- true.
p971(B,B) :- call((fail ; !, p971_q(B,_))).
p971(B,A) :- (call(((compare(A, C, g(a,-1)) -> C = f(17) ; A > 1.5))) -> (p971_q(A,A), once((!))) ; ((number(B), p971_q(1,A)) -> call((p971_q(a,A))) ; (compare(C, B, f(-1)) -> p971_q(C,C)))).
p971(B,g(f(C),1.5)) :- ((! -> compare(A, C, ['A b',B|C]) ; compare(B, C, f(B))), call((p971_q(1,_)))).
sodp_prog(971, random, [X,Y], p971(X,Y), [p971_q/2,p971/2]).

:- set_prolog_flag(optimise, true).
p972_q([x],Y).
p972_q(2,g(a,b)).
p972_q("ab",f(a)).
p972_q(b,1.0).
p972(2,B) :- (p972_q(f(a),_) ; !, A = f([a,f])).
sodp_prog(972, random, [X,Y], p972(X,Y), [p972_q/2,p972/2]).

:- set_prolog_flag(optimise, true).
p973_q(a,f(b)) :- !.
p973_q(2,b).
p973_q(a,_).
p973(B,A) :- C = [[],A,h(C,[C,B,1r3|C],g(B,_))|C], (findall(C, ((G1 = (p973_q(B,A), !), call(G1))), L), findall(C, ((B = f -> compare(C, C, [B,1,B]) ; p973_q(C,B))), C)).
sodp_prog(973, random, [X,Y], p973(X,Y), [p973_q/2,p973/2]).

:- set_prolog_flag(optimise, false).
p974_q(f(b),Y).
p974_q(123456789012345678901234567890,Y).
p974_q([x],1) :- true.
p974_q(g(a,b),b) :- true.
p974([C|B],A) :- throw(ball(_)).
p974(A,g(C,A)) :- C = [B,_,g(C,g(A,B))|C], ((B = h(f(1.5),1.0,f(2)), compare(B, A, f(C))) *-> (p974_q(_,A) ; p974_q(1,B)) ; call(p974_q, A, B)).
p974(A,1.0) :- (G1 = (p974_q(B,C), !), call(G1)).
sodp_prog(974, random, [X,Y], p974(X,Y), [p974_q/2,p974/2]).

:- set_prolog_flag(optimise, true).
p975_q(2,f(f(c))).
p975_q(2,[]).
p975_q(c,_) :- !.
p975(A,A) :- C = h(-9223372036854775808,f(h(1.0,B,f)),a), ((! ; B @> -7r5), (C is C, p975_q(_,C))).
p975(g(g(C,[]),[b]),B) :- ((p975_q(C,A), (compare(A, B, 0), C is max(9223372036854775807,gcd(3,C)))), (G2 = (p975_q(A,B), !), call(G2))).
p975(g(-0.0,""),f(a)) :- \+ (call((throw(B)))).
sodp_prog(975, random, [X,Y], p975(X,Y), [p975_q/2,p975/2]).

:- set_prolog_flag(optimise, false).
p976_q(X,g(a,b)) :- nonvar(X).
p976_q(b,"ab").
p976(_,K,R), integer(X) => true.
p976(_,a,R) => R = f(X,Y).
p976(f(a),a,R), p976_q(X,_) => R = X.
sodp_prog(976, ssu, [[1,2],K,R,Z,W], p976([1,2],K,R), [p976_q/2,p976/3]).

:- set_prolog_flag(optimise, false).
p977(X,Y,[g(a,"")]) :- nonvar(B), Y = h(1r3,C,f(B)), X = A, Y = h(h(2,B,-9223372036854775808),g(1.0,C),f(A)).
p977(X,Y,C) :- Y = h([A,B],f(-0.0),[B]), Y = C, A = g(1r3,g(f,C)), !.
sodp_prog(977, head, [X,Y,Z,U,W], p977(X,Y,Z), [p977/3]).

:- set_prolog_flag(optimise, true).
p978_q(2,g(a,b)).
p978_q(_,"ab").
p978_q(1,f(a)) :- !.
p978_q(f(a),_) :- true.
p978(C,g(c,g(B,"ab"))) :- (p978_q(B,_), true).
p978(g(g(C,C),g(C,2)),B) :- ((p978_q(a,B) -> p978_q(_,_) ; p978_q(_,A)) *-> (C = f(""), C is C) ; (compound(A), p978_q(A,_))).
p978("",h(g(A,A),[C,A,-7r5],C)) :- (C is 1 -> !).
sodp_prog(978, random, [X,Y], p978(X,Y), [p978_q/2,p978/2]).

:- set_prolog_flag(optimise, true).
p979_q(g(a,b),1) :- fail.
p979_q(g(X,X),f(a)).
p979_q([X|_],123456789012345678901234567890) :- true.
p979_t(A,B) :- must_be(integer, A).
p979_t(A,B) :- p979_q(A,B), undefined_p979_x.
p979(X,Y,E,C,L,Z) :- catch(p979_t(X,Y), E, true).
sodp_prog(979, exc, [X,Y,E,C,L,Z], p979(X,Y,E,C,L,Z), [p979_q/2,p979/6,p979_t/2]).

:- set_prolog_flag(optimise, true).
p980_q(g(X,X),[x]) :- nonvar(X).
p980_q(g(X,X),1).
p980_q(2,f(b)).
p980_q(a,2).
p980_q(b,a).
p980(1r3,g(a,X),0) :- !.
p980("ab",[a,b|T],1) :- !.
p980("ab",f(b),2) :- !.
p980(f(b),f(a),3).
sodp_prog(980, index, [K,V,I,Z], p980(f(Z),c,I), [p980_q/2,p980/3]).

:- set_prolog_flag(optimise, true).
p981_q(1,"ab").
p981_q(1r3,a).
p981_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), C, writeq_x = writeq_x), throw(after).
p981_i(last,_,_,_,_).
p981(X,S,C,Ex,Z,L,B) :- catch((p981_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(981, cleanup, [X,S,C,Ex,Z,L,B], p981(X,S,C,Ex,Z,L,B), [p981_q/2,p981/7,p981_i/5]).

:- set_prolog_flag(optimise, false).
p982_q("ab",1.0).
p982_q(1,c).
p982_q([x],f(b)).
p982(f(2),C) :- throw(ball(A)).
p982(123456789012345678901234567890,h([],B,C)) :- throw(ball(A)).
p982(A,B) :- findall(B, (fail), L).
sodp_prog(982, random, [X,Y], p982(X,Y), [p982_q/2,p982/2]).

:- set_prolog_flag(optimise, true).
p983_q(X,c) :- nonvar(X).
p983_q(b,b).
p983_q(X,[x]) :- var(X).
p983_q([x],123456789012345678901234567890).
p983(1.0,1r3,0) :- !.
p983(1.0,_,1) :- !.
p983([a,b|T],h(a,b,c),2) :- !.
sodp_prog(983, index, [K,V,I,Z], p983("ab","ab",I), [p983_q/2,p983/3]).

:- set_prolog_flag(optimise, false).
p984(X,Y,g(C,A)) :- A = B, compound(A), A = [f(C),2], !, Y = g(f(A),[-0.0,B]).
p984(X,Y,f([b,'A b'])) :- A = C, X = C, Y = [2,g(B,'A b'),c], B @=< f(f(_)).
sodp_prog(984, head, [[U|W],Y,Z,U,W], p984([U|W],Y,Z), [p984/3]).

:- set_prolog_flag(optimise, false).
p985_q(123456789012345678901234567890,[]).
p985_q(a,f(b)).
p985_q(123456789012345678901234567890,[]).
p985(A,g(g(f,C),'A b')) :- ((C is 7, integer(C)) -> p985_q(B,_)).
p985(A,f([A,f,B])) :- call((p985_q(a,B))).
p985(f(g(B,C)),1r3) :- (throw(oops) -> call(p985_q, A, C) ; \+ (C = B)).
sodp_prog(985, random, [X,Y], p985(X,Y), [p985_q/2,p985/2]).

:- set_prolog_flag(optimise, false).
p986_q(2,b).
p986_q(2,_).
p986_q(f(f(c)),f(a)).
p986_t(A,B) :- arg(x, A, B).
p986_t(A,B) :- B = x, assertz(atom_length(x,y)).
p986(X,Y,E,C,L,Z) :- catch(catch(p986_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(986, exc, [X,Y,E,C,L,Z], p986(X,Y,E,C,L,Z), [p986_q/2,p986/6,p986_t/2]).

:- set_prolog_flag(optimise, true).
p987(0,A,B,R) :- R is B.
p987(1,A,B,R) :- R is -(max(min(1r3,[1]),3)).
sodp_prog(987, arith, [N,R], p987(N,-7,5,R), [p987/4]).

:- set_prolog_flag(optimise, false).
p988_q(123456789012345678901234567890,b) :- fail.
p988_q(1.0,1.0).
p988_q(a,f(f(c))).
p988_q([X|_],1).
p988(A,C) :- p988_q(B,B).
sodp_prog(988, random, [X,Y], p988(X,Y), [p988_q/2,p988/2]).

:- set_prolog_flag(optimise, false).
p989_q(_,1.0) :- !.
p989_q(f(a),Y).
p989([],Z,R), integer(X) => R = H-T.
p989(1,a,R), integer(X) => R = H-T.
sodp_prog(989, ssu, [7,K,R,Z,W], p989(7,K,R), [p989_q/2,p989/3]).
