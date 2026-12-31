% ORIGINAL: generated programs of test_s13oddprog_1_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, true).
p0_q(2,f(a)).
p0_q(f(a),f(b)) :- !.
?=>((p0(g(X,Y),_,R), X \== Y), (R = H-T)).
?=>(p0(g(X,X),Z,R), (!, R = c)).
p0(f(X),a,R), ! => true.
sodp_prog(0, qssu, [b,K,R,Z,W], p0(b,K,R), [p0_q/2,p0/3]).

:- set_prolog_flag(optimise, true).
p1(0,A,B,R) :- catch(R is 2, error(E,C), R = caught(E,C)).
p1(1,A,B,R) :- 100000000000000000000 < cot((3 mod a)), R is 3.
p1(2,A,B,R) :- catch(R is A, error(E,C), R = caught(E,C)).
p1(3,A,B,R) :- catch(R is (pi >> (-(0) + max(100,3))), error(E,C), R = caught(E,C)).
sodp_prog(1, arith, [N,R], p1(N,3,2,R), [p1/4]).

:- set_prolog_flag(optimise, true).
p2(0,A,B,R) :- R is (\(2) // sign((B ** 0))).
p2(1,A,B,R) :- R is truncate(((A div 1) mod 100000000000000000000)).
p2(2,A,B,R) :- R is 2.
sodp_prog(2, arith, [N,R], p2(N,a,-1,R), [p2/4]).

:- set_prolog_flag(optimise, true).
p3_e(a,b,2).
p3_e(b,a,5).
p3_e(c,b,4).
p3_e(c,c,1).
:- table p3_t/2 as subsumptive.
p3_t(X,Y) :- p3_e(X,Y,_).
p3_t(X,Y) :- p3_e(X,Z,_), p3_t(Z,Y).
p3(L,M) :- findall(x, p3_t(_,_), L), findall(Y, p3_t(a,Y), M0), sort(M0, M).
sodp_prog(3, tabled, [L,M], p3(L,M), [p3_e/3,p3/2]).

:- set_prolog_flag(optimise, false).
p4_q([],"ab").
p4_q(c,1r3).
p4_q(c,f(b)).
p4_q(a,Y).
p4_q(c,[]).
p4_q(g(a,b),2).
p4(g(a,X),g(a,X),0).
p4(a,1r3,1) :- p4_q(a,_).
p4(1.0,f(f(X)),2).
p4(f(b),_,3).
sodp_prog(4, index, [K,V,I,Z], p4(1r3,f(a),I), [p4_q/2,p4/3]).

:- set_prolog_flag(optimise, false).
p5(0,A,B,R) :- ( R is min(((2.5 div -5) // 1.5),A) -> true ; R = no ).
p5(1,A,B,R) :- C = 1, D is C + 1, R is ((B rem (2 - 1)) + 1.5), R2 = D.
p5(2,A,B,R) :- B < (max(7,3) >> B), R is (((B ** 2) << 0) // cot(2.5)).
sodp_prog(5, arith, [N,R], p5(N,1,-1,R), [p5/4]).

:- set_prolog_flag(optimise, true).
p6_q(f(X),"ab").
p6_q(f(X),a).
p6_q(c,Y).
p6_q(1r3,[x]) :- !.
p6_q(f(f(c)),123456789012345678901234567890) :- fail.
p6_q(1r3,a).
p6(f(a),a,0).
p6(1r3,X,1).
sodp_prog(6, index, [K,V,I,Z], p6(b,f(f(c)),I), [p6_q/2,p6/3]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, string).
p7("ab", X) :- X = "cd".
p7(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(7, flags, [A,B], p7(A,B), [p7/2]).

:- set_prolog_flag(optimise, true).
p8_q("ab",1).
p8_q(f(X),[]) :- true.
p8_q(f(b),f(a)).
p8(A,C) :- findall(C, (A = [[-0.0,B,A],B,A]), B).
p8(f(B),[B,g(C,B)]) :- p8_q(C,C).
p8(B,B) :- (p8_q(C,A), B is ((0 // 2) / (C ** 1))).
sodp_prog(8, random, [X,Y], p8(X,Y), [p8_q/2,p8/2]).

:- set_prolog_flag(optimise, false).
p9(A,B,C) :- catch((nb_setval(p9_k2, ""), b_setval(p9_k2, f(f('A b'))), C = 123456789012345678901234567890), error(E,_), C = e(E)).
p9(x,y,z).
sodp_prog(9, global, [A,B,C], p9(A,B,C), [p9/3]).

:- set_prolog_flag(optimise, false).
p10(X,Y,A) :- !, A = a, A = -1.
p10(X,Y,C) :- C = C, X = g(f(A),B).
p10(X,Y,C) :- X = [1], A = B, X = f(-1).
sodp_prog(10, head, [X,Y,Z,U,W], p10(X,Y,Z), [p10/3]).

:- set_prolog_flag(optimise, false).
p11(0,A,B,R) :- (min(A,1) + gcd(A,A)) < -5, R is A.
p11(1,A,B,R) :- catch(R is (A rem integer(100)), error(E,C), R = caught(E,C)).
p11(2,A,B,R) :- integer((A xor 0)) > 1, R is 100000000000000000000.
p11(3,A,B,R) :- R is (((7 + -5) + (-5 + -5)) >> gcd((1 xor -5),(B /\ A))).
sodp_prog(11, arith, [N,R], p11(N,1r3,0.0,R), [p11/4]).

:- set_prolog_flag(optimise, true).
p12_e(b,a,5).
p12_e(b,b,3).
:- table p12_t/2 as subsumptive.
p12_t(X,Y) :- p12_e(X,Y,_).
p12_t(X,Y) :- p12_e(X,Z,_), p12_t(Z,Y).
p12(L,M) :- findall(x, p12_t(a,_), L), findall(Y, p12_t(a,Y), M0), sort(M0, M).
sodp_prog(12, tabled, [L,M], p12(L,M), [p12_e/3,p12/2]).

:- set_prolog_flag(optimise, false).
p13_q(X,[]) :- nonvar(X).
p13_q(f(X),b).
p13_q([x],b).
p13_q(X,f(f(c))) :- var(X).
p13(B,g(1.5,17)) :- (compare(C, C, f(1r3)) ; compare(A, A, A)).
p13(A,[_]) :- (catch(((compare(B, C, "ab") ; (9223372036854775807 rem random_float_x) =< max("a",3))), ball(E), ((p13_q(C,A), p13_q(f(a),C)))) ; catch((findall(B, (true), B)), _, ((true -> p13_q(f(a),A))))).
sodp_prog(13, random, [X,Y], p13(X,Y), [p13_q/2,p13/2]).

:- set_prolog_flag(optimise, false).
p14_q(1,_) :- fail.
p14_q(f(f(c)),"ab").
p14_q(b,f(a)).
p14(b,A) :- (fail, B = a).
p14(C,[]) :- ((! -> C = h(f(B),f(c),0) ; B is cot((C >> 3))) *-> p14_q(A,A) ; (! *-> B = [g(2,_),1] ; (0 rem -5) =:= max(C,3))).
sodp_prog(14, random, [X,Y], p14(X,Y), [p14_q/2,p14/2]).

:- set_prolog_flag(optimise, false).
p15_q(123456789012345678901234567890,_) :- !.
p15_q(f(X),c).
p15("ab",K,R), (X == a ; X == b) => R = f(X,Y).
p15(X,K,R), p15_q(X,_) => (R = 1 ; R = 2).
p15("ab",a,R), nonvar(X) => throw(ball(X)).
sodp_prog(15, ssu, [1,K,R,Z,W], p15(1,K,R), [p15_q/2,p15/3]).

:- set_prolog_flag(optimise, false).
p16_e(a,b,5).
p16_e(c,a,1).
p16_e(c,c,1).
:- table p16_t(+,+,first).
p16_t(X,Y,D) :- p16_e(X,Y,D).
p16_t(X,Y,D) :- p16_t(X,Z,D1), p16_e(Z,Y,D2), D is D1+D2.
p16(L) :- findall(X-Y-D, p16_t(X,Y,D), L0), msort(L0, L).
sodp_prog(16, tabled, [L], p16(L), [p16_e/3,p16/1]).

:- set_prolog_flag(optimise, true).
p17_q([X|_],_) :- nonvar(X).
p17_q(f(X),[x]) :- nonvar(X).
p17_q(a,2).
p17_t(A,B) :- throw(f(A,B,_)).
p17_t(A,B) :- A = 1, msort(A, B).
p17(X,Y,E,C,L,Z) :- catch((p17_t(X,Y), fail ; X = after), f(E,_,_), true).
sodp_prog(17, exc, [X,Y,E,C,L,Z], p17(X,Y,E,C,L,Z), [p17_q/2,p17/6,p17_t/2]).

:- set_prolog_flag(optimise, true).
p18_q(f(a),f(a)).
p18_q(a,f(b)).
p18_q(g(a,b),a) :- true.
p18(g(C,0),B) :- C = 1r3, (B @< B, A = g(g(C,1.5),f(B))).
p18(1.5,C) :- ((compare(C, A, a), A \= -9223372036854775808) *-> (C is max(C,(A << 0)) ; !, p18_q(B,A)) ; throw(oops)).
sodp_prog(18, random, [X,Y], p18(X,Y), [p18_q/2,p18/2]).

:- set_prolog_flag(optimise, true).
p19(X,Y,A) :- !, number(A), X = 0.
p19(X,Y,C) :- X = 1r3.
sodp_prog(19, head, [X,g(U,W),Z,U,W], p19(X,g(U,W),Z), [p19/3]).

:- set_prolog_flag(optimise, false).
p20_q(f(a),f(f(c))).
p20_q(g(X,X),2).
p20_q(2,[x]).
p20(B,C) :- catch((((!, A = g([A,""|C],2)) -> catch((!), error(E,_), (p20_q(1,C))))), error(E,_), (call((p20_q(B,_), !)))).
p20(C,f("")) :- C = g(h(f([]),1,C),B), (((A \=@= h(C,C,f(-1)), C = f(b)), \+ (B is (B >> (-5 ^ 10)))), (call(->, p20_q(B,_), true) -> (A = h(A,B,-1), p20_q(C,_)))).
sodp_prog(20, random, [X,Y], p20(X,Y), [p20_q/2,p20/2]).

:- set_prolog_flag(optimise, true).
p21_e(b,a,5).
:- table p21_t(+,+,max).
p21_t(X,Y,D) :- p21_e(X,Y,D).
p21(L) :- findall(X-Y-D, p21_t(X,Y,D), L0), msort(L0, L).
sodp_prog(21, tabled, [L], p21(L), [p21_e/3,p21/1]).

:- set_prolog_flag(optimise, true).
p22(0,A,B,R) :- ( R is (A /\ 1) -> true ; R = no ).
p22(1,A,B,R) :- ( R is msb(((A * A) /\ B)) -> true ; R = no ).
p22(2,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
sodp_prog(22, arith, [N,R], p22(N,100000000000000000000,-1,R), [p22/4]).

:- set_prolog_flag(optimise, true).
p23_q([x],[]).
p23_q(g(X,X),Y).
p23(A,"") :- C = g(g(b,g(-0.0,f)),[[C],b,g(_,B)|B]), ((0 =:= (1 - 0) -> p23_q(_,A) ; A = [h(B,B,_),A|B]) -> (fail ; B is 2.5) ; (C = A, compare(B, C, c))).
p23(C,B) :- throw(ball(_)).
p23("",g(g([],A),f(C))) :- A = A, (((C == f, A = []), (p23_q(B,B), B = [f(A)])) *-> (\+ (C = A) ; (compound(A), B \= f(1.0))) ; (throw(ball(_)), (p23_q(C,A) -> p23_q(a,_) ; !))).
sodp_prog(23, random, [X,Y], p23(X,Y), [p23_q/2,p23/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p24_d/1.
p24_d(0).
p24_d(1).
p24(L,M) :- findall(X, (p24_d(X), assertz((p24_d(7) :- true)), assertz(p24_d(9))), L), findall(Y, p24_d(Y), M).
sodp_prog(24, luv, [L,M], p24(L,M), [p24/2]).

:- set_prolog_flag(optimise, false).
p25_q(2,b).
p25_q(1.0,f(a)).
p25_q(X,c) :- nonvar(X).
p25_q(c,1.0).
p25(g(h(-9223372036854775808,C,B),A),C) :- A = [h(g(A,c),f(a),f("ab"))|C], p25_q(A,_).
sodp_prog(25, random, [X,Y], p25(X,Y), [p25_q/2,p25/2]).

:- set_prolog_flag(optimise, true).
p26_q(g(X,X),[x]).
p26_q(1r3,g(a,b)).
p26_q(a,2).
p26_q(f(a),Y).
p26(B,C) :- (((A = 0 ; !, p26_q(B,A)) ; (C = f(-7r5), !)) ; ((compare(B, C, 17), B = g(f(1.0),f(1.5))), (nonvar(B), true))).
p26(f(f(B)),C) :- B = A, p26_q(C,A).
sodp_prog(26, random, [X,Y], p26(X,Y), [p26_q/2,p26/2]).

:- set_prolog_flag(optimise, false).
p27_q(1r3,f(f(c))).
p27_q(a,1.0).
p27_q(_,c) :- !.
p27_q(X,[]) :- var(X).
p27("ab",_,0).
p27(f(b),X,1) :- !.
p27(h(_,_,d),g(X,b),2).
sodp_prog(27, index, [K,V,I,Z], p27(K,V,I), [p27_q/2,p27/3]).

:- set_prolog_flag(optimise, true).
p28_e(b,b,1).
p28_e(b,c,1).
p28_e(c,a,3).
:- table p28_t/2 as subsumptive.
p28_t(X,Y) :- p28_e(X,Y,_).
p28_t(X,Y) :- p28_e(X,Z,_), p28_t(Z,Y).
p28(L,M) :- findall(x, p28_t(_,b), L), findall(Y, p28_t(b,Y), M0), sort(M0, M).
sodp_prog(28, tabled, [L,M], p28(L,M), [p28_e/3,p28/2]).

:- set_prolog_flag(optimise, true).
p29_q(123456789012345678901234567890,1.0).
p29_q(c,Y) :- fail.
p29_q(1,"ab").
p29_t(A,B) :- undefined_p29_x.
p29_t(A,B) :- B = x, A = f(B), throw(A).
p29(X,Y,E,C,L,Z) :- catch(\+ p29_t(X,Y), E, true).
sodp_prog(29, exc, [X,Y,E,C,L,Z], p29(X,Y,E,C,L,Z), [p29_q/2,p29/6,p29_t/2]).

:- set_prolog_flag(optimise, false).
p30_e(a,c,3).
p30_e(a,d,3).
p30_e(b,a,5).
p30_e(b,d,3).
:- table p30_t/1, p30_u/1.
p30_t(X) :- p30_e(X,Y,_), tnot(p30_t(Y)).
p30_u(X) :- member(X,[a,b]), tnot(p30_u(X)).
p30(X,T) :- member(X,[a,b,c,d]), call_delays(p30_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(30, tabled, [X,T], p30(X,T), [p30_e/3,p30/2]).

:- set_prolog_flag(optimise, false).
p31_q(g(X,X),1r3) :- fail.
p31_q(_,123456789012345678901234567890).
p31_q(f(f(c)),Y) :- !.
p31_q(2,2) :- true.
p31_q(X,f(f(c))) :- var(X).
p31(h(a,b,c),h(_,_,d),0) :- true.
p31(123456789012345678901234567890,1r3,1) :- p31_q(a,_).
p31(1r3,[a],2).
sodp_prog(31, index, [K,V,I,Z], p31(K,V,I), [p31_q/2,p31/3]).

:- set_prolog_flag(optimise, true).
p32_q([],c) :- fail.
p32_q(g(X,X),123456789012345678901234567890) :- true.
p32(A,B) :- (\+ ((A = f([B]), !)), \+ ((C is (gcd(B,2.5) xor 1.5), p32_q(1,B)))).
sodp_prog(32, random, [X,Y], p32(X,Y), [p32_q/2,p32/2]).

:- set_prolog_flag(optimise, false).
p33_q(X,[x]) :- nonvar(X).
p33_q(X,1.0) :- nonvar(X).
p33(1,K,R) => R = yes.
?=>(p33(b,K,R), (R = X)).
sodp_prog(33, qssu, [[1,2],K,R,Z,W], p33([1,2],K,R), [p33_q/2,p33/3]).

:- set_prolog_flag(optimise, true).
p34(0,A,B,R) :- R is gcd(0,(2 mod cot(7))).
p34(1,A,B,R) :- (-5 - (-5 /\ A)) < (succ_x(7) mod (7 / 0)), R is 7.
p34(2,A,B,R) :- C = max(0,-5), D is C + 1, R is 0, R2 = D.
sodp_prog(34, arith, [N,R], p34(N,a,-1,R), [p34/4]).

:- set_prolog_flag(optimise, true).
p35_q(g(X,X),f(f(c))).
p35_q(X,2) :- var(X).
p35_q(_,[]).
p35_q(c,[]) :- !.
p35("ab",B) :- ((G1 = (p35_q(C,C), !), call(G1)) *-> (B is 2.5 *-> ! ; p35_q(_,A)) ; p35_q(B,C)).
p35(A,[b,h(B,b,2)]) :- ((! -> (2 /\ 7) > (3 /\ 1) ; p35_q(1,A)) ; !, (!, C == -0.0)).
p35(g([B,C,A],B),17) :- p35_q(B,C).
sodp_prog(35, random, [X,Y], p35(X,Y), [p35_q/2,p35/2]).

:- set_prolog_flag(optimise, false).
p36_q([],g(a,b)) :- true.
p36_q(2,1) :- true.
p36(17,h(g(B,A),f(C),g(_,17))) :- B = h(B,c,g([-9223372036854775808,A|B],[B,123456789012345678901234567890,2])), call(;, p36_q(B,_), true).
p36([B,'A b',B|C],C) :- B = g(f([A,B,B]),[f(A)]), (compare(B, B, g(C,1.5)), p36_q(C,C)).
sodp_prog(36, random, [X,Y], p36(X,Y), [p36_q/2,p36/2]).

:- set_prolog_flag(optimise, true).
p37_q(123456789012345678901234567890,f(a)).
p37_q("ab",1.0).
p37(X,K,R), X == a => R = H-T.
p37(g(X,Y),K,R), X \== Y => R = H-T.
p37(_,K,R), X == a => R = f(X,Y).
sodp_prog(37, ssu, [[],K,R,Z,W], p37([],K,R), [p37_q/2,p37/3]).

:- set_prolog_flag(optimise, true).
p38_e(b,d,1).
p38_e(d,b,2).
:- table p38_t/1, p38_u/1.
p38_t(X) :- p38_e(X,Y,_), tnot(p38_t(Y)).
p38_u(X) :- member(X,[a,b]), tnot(p38_u(X)).
p38(X,T) :- member(X,[a,b,c,d]), call_delays(p38_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(38, tabled, [X,T], p38(X,T), [p38_e/3,p38/2]).

:- set_prolog_flag(optimise, false).
p39(A,B,C) :- catch((( b_setval(p39_k, f(A)), fail ; true ), nb_setval(p39_k2, h([1r3],"ab",h(B,B,c))), ( nb_setval(p39_k, f(C)), fail ; true )), error(E,_), C = e(E)).
p39(x,y,z).
sodp_prog(39, global, [A,B,C], p39(A,B,C), [p39/3]).

:- set_prolog_flag(optimise, false).
p40_q(f(a),[]).
p40_q(f(X),[x]) :- fail.
p40_q([],[]).
p40(C,B) :- (p40_q(B,A) ; ((B == f(f(C)), !) ; (p40_q(a,B) ; B is ((C + 3) * (100 / 2))))).
sodp_prog(40, random, [X,Y], p40(X,Y), [p40_q/2,p40/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p41_d/1.
p41_d(0).
p41_d(1).
p41(X,M) :- p41_d(X), assertz((p41_d(7) :- true)), findall(Y, p41_d(Y), M).
sodp_prog(41, luv, [L,M], p41(L,M), [p41/2]).

:- set_prolog_flag(optimise, false).
p42_q(123456789012345678901234567890,[]).
p42_q(f(X),1.0).
p42(C,A) :- throw(ball(B)).
p42(f(g(A,0)),[[B],[A],h(A,c,C)]) :- (!, p42_q(_,C)).
sodp_prog(42, random, [X,Y], p42(X,Y), [p42_q/2,p42/2]).

:- set_prolog_flag(optimise, true).
p43_q(f(b),123456789012345678901234567890).
p43_q([X|_],f(f(c))).
p43(h(f(-0.0),c,B),C) :- (B == -9223372036854775808, p43_q(_,A)).
p43([g(f,A),h(C,0,1),[]],C) :- ((C is (integer(B) ^ 0), A \== f(f(a))) *-> (B = 1r3 ; true) ; (! -> float(C) ; p43_q(C,A))).
sodp_prog(43, random, [X,Y], p43(X,Y), [p43_q/2,p43/2]).

:- set_prolog_flag(optimise, true).
p44_q(f(f(c)),"ab").
p44_q(b,"ab").
p44_q(g(X,X),1.0).
p44_q(c,[]) :- !.
p44_q(c,c).
p44(g(X,b),h(_,_,d),0).
p44([a],[a,b|T],1).
p44(X,[a,b|T],2).
p44(g(a,X),f(b),3) :- !.
sodp_prog(44, index, [K,V,I,Z], p44(1,V,I), [p44_q/2,p44/3]).

:- set_prolog_flag(optimise, false).
p45_q([X|_],f(b)).
p45_q(c,f(a)).
p45_q([x],f(a)).
p45(A,C) :- forall(p45_q(A,A), ((C is (100 >> B) -> A = g(g(f,C),[B]) ; B =\= 0))).
sodp_prog(45, random, [X,Y], p45(X,Y), [p45_q/2,p45/2]).

:- set_prolog_flag(optimise, true).
p46_q(2,"ab") :- true.
p46_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, member(X,[1,2,3]), fail, nb_setval(p46_v, done)), throw(after).
p46_i(last,_,_,_,_).
p46(X,S,C,Ex,Z,L,B) :- catch((p46_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(46, cleanup, [X,S,C,Ex,Z,L,B], p46(X,S,C,Ex,Z,L,B), [p46_q/2,p46/7,p46_i/5]).

:- set_prolog_flag(optimise, false).
p47_e(a,a,4).
p47_e(a,b,1).
:- table p47_t/2.
p47_t(X,X) :- p47_e(X,_,_).
p47_t(X,Y) :- p47_t(X,Z), p47_e(Z,Y,_).
p47(L) :- findall(X-Y, (p47_t(X,Y)), L0), sort(L0, L).
p47_c(X,Y) :- p47_t(X,b).
sodp_prog(47, tabled, [L,M], (p47(L), findall(X-Y, p47_c(X,Y), M0), sort(M0,M)), [p47_e/3,p47/1]).

:- set_prolog_flag(optimise, false).
p48_e(a,c,5).
p48_e(b,b,4).
p48_e(b,c,3).
p48_e(c,c,3).
:- table p48_t/2.
p48_t(X,Y) :- p48_e(X,Y,_).
p48_t(X,Y) :- p48_t(X,Z), p48_e(Z,Y,_).
p48(L) :- findall(X-Y, (p48_t(X,Y)), L0), sort(L0, L).
p48_c(X,Y) :- p48_t(a,a).
sodp_prog(48, tabled, [L,M], (p48(L), findall(X-Y, p48_c(X,Y), M0), sort(M0,M)), [p48_e/3,p48/1]).

:- set_prolog_flag(optimise, false).
p49_q(a,1r3).
p49_q([],c).
p49(X,_,R), (X == a ; X == b) => R = X.
p49([H|T],K,R), X > 0 => p49_q(X,R).
p49(1.0,K,R), X \== Y => true.
p49([],Z,R), ! => R = X.
sodp_prog(49, ssu, [7,K,R,Z,W], p49(7,K,R), [p49_q/2,p49/3]).

:- set_prolog_flag(optimise, false).
p50_q(f(X),Y).
p50_q(f(a),f(f(c))).
p50_q(f(b),123456789012345678901234567890).
p50_q([X|_],b).
p50(f(A),A) :- C = f(g(g(a,a),[123456789012345678901234567890])), (string(B), B is 2).
sodp_prog(50, random, [X,Y], p50(X,Y), [p50_q/2,p50/2]).

:- set_prolog_flag(optimise, true).
p51_q(1,[]).
p51_q(1r3,_).
p51_q(f(b),[]).
p51_q(b,b).
p51(C,"ab") :- (findall(C, (p51_q(A,B)), L), \+ (!)).
p51(A,C) :- findall(A, (p51_q(A,C)), B).
sodp_prog(51, random, [X,Y], p51(X,Y), [p51_q/2,p51/2]).

:- set_prolog_flag(optimise, true).
p52_q(1r3,b).
p52_q(X,c) :- var(X).
p52_q(2,[]).
p52_q(X,a) :- nonvar(X).
p52(C,C) :- (catch(((p52_q(B,C), p52_q(_,B))), error(E,_), ((B = h(h(C,1.5,c),a,g(A,A)) -> compare(C, A, f(A)) ; A = g(f,g(1r3,C))))), call((catch((compare(A, A, f(-0.0))), ball(E), (B is -(0)))))).
p52(C,[g(A,B),g(A,A)]) :- (true, compare(B, C, [A,f,A|B])).
p52(A,B) :- (compare(B, B, g(c,B)) -> fail).
sodp_prog(52, random, [X,Y], p52(X,Y), [p52_q/2,p52/2]).

:- set_prolog_flag(optimise, true).
p53(0,A,B,R) :- C = 0, D is C + 1, R is A, R2 = D.
p53(1,A,B,R) :- R is (3 ^ -1).
p53(2,A,B,R) :- catch(R is 0, error(E,C), R = caught(E,C)).
sodp_prog(53, arith, [N,R], p53(N,-7,2,R), [p53/4]).

:- set_prolog_flag(optimise, false).
p54(X,Y,A) :- X = A, Y = f(g(C,B)), string(B), X = f(f(A)).
p54(X,Y,C) :- A = [A,A,[C,C|B]], X = g(g("",c),f(B)), X = h([A,17,_],f(B),2).
p54(X,Y,[B]) :- !, Y = [B,A|A], X = [], B = 2.
sodp_prog(54, head, [f(U),g(U,W),Z,U,W], p54(f(U),g(U,W),Z), [p54/3]).

:- set_prolog_flag(optimise, true).
p55_q(X,[]) :- nonvar(X).
p55_q([],b).
p55(B,f([0,A,C|A])) :- throw(ball(B)).
p55(A,h([C,B],g(A,B),h("",C,a))) :- C = C, ((B @> g(g(B,-0.0),[a,A]), C = f([17,-0.0,-9223372036854775808])), (A = "", p55_q(_,A))).
sodp_prog(55, random, [X,Y], p55(X,Y), [p55_q/2,p55/2]).

:- set_prolog_flag(optimise, true).
p56_q(1.0,_).
p56_q(b,1.0) :- true.
p56(B,B) :- p56_q(C,B).
p56(f(f(C)),B) :- call(;, p56_q(C,_), true).
sodp_prog(56, random, [X,Y], p56(X,Y), [p56_q/2,p56/2]).

:- set_prolog_flag(optimise, false).
p57_q(b,123456789012345678901234567890) :- !.
p57_q(X,Y) :- var(X).
p57(f(a),a,R), integer(X) => R = yes.
p57(f(X),_,R), nonvar(X) => fail.
p57(f(a),Z,R), p57_q(X,_) => R = H-T.
sodp_prog(57, ssu, ["ab",K,R,Z,W], p57("ab",K,R), [p57_q/2,p57/3]).

:- set_prolog_flag(optimise, true).
p58(X,Y,C) :- A = h(f(2),g(C,-9223372036854775808),C), Y = [a,17,1r3|C].
p58(X,Y,B) :- Y = h(1,[B,C,'A b'|C],C).
p58(X,Y,A) :- A = B, C is (1 >> 2).
sodp_prog(58, head, [[U|W],h(f(-1),17,f(-0.0)),Z,U,W], p58([U|W],h(f(-1),17,f(-0.0)),Z), [p58/3]).

:- set_prolog_flag(optimise, false).
p59_e(b,d,3).
p59_e(d,a,5).
:- table p59_t(+,+,-).
p59_t(X,Y,D) :- p59_e(X,Y,D).
p59_t(X,Y,D) :- p59_t(X,Z,D1), p59_e(Z,Y,D2), D is D1+D2.
p59(L) :- findall(X-Y-D, p59_t(X,Y,D), L0), msort(L0, L).
sodp_prog(59, tabled, [L], p59(L), [p59_e/3,p59/1]).

:- set_prolog_flag(optimise, true).
p60(A,B,C) :- catch((A = 1r3, ( nb_setval(p60_k2, f(B)), fail ; true ), ( nb_setval(p60_k, f(C)), fail ; true ), ( nb_setval(p60_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p60(x,y,z).
sodp_prog(60, global, [A,B,C], p60(A,B,C), [p60/3]).

:- set_prolog_flag(optimise, true).
p61_q(2,[x]).
p61_q(c,"ab").
p61_q(2,"ab").
p61_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), !, Z = bound), X > 1.
p61_i(last,_,_,_,_).
p61(X,S,C,Ex,Z,L,B) :- catch(once(p61_i(X,S,C,Ex,Z)), B, true).
sodp_prog(61, cleanup, [X,S,C,Ex,Z,L,B], p61(X,S,C,Ex,Z,L,B), [p61_q/2,p61/7,p61_i/5]).

:- set_prolog_flag(optimise, true).
p62_q(_,1).
p62_q("ab","ab") :- !.
p62_q(f(a),c).
p62(A,B) :- p62_q(A,_).
p62(f(h(A,17,A)),g(f(A),A)) :- B = [h(g(A,f),0,123456789012345678901234567890),[],f([C,A,B|A])], (p62_q(f(a),A) ; -5 =:= A).
sodp_prog(62, random, [X,Y], p62(X,Y), [p62_q/2,p62/2]).

:- set_prolog_flag(optimise, true).
p63_q(f(b),_).
p63_q(f(b),123456789012345678901234567890).
p63_q(f(X),g(a,b)).
p63(g(B,g(B,2)),A) :- p63_q(A,_).
sodp_prog(63, random, [X,Y], p63(X,Y), [p63_q/2,p63/2]).

:- set_prolog_flag(optimise, false).
p64_e(b,a,1).
p64_e(c,a,4).
:- table p64_t/2.
p64_t(X,X) :- p64_e(X,_,_).
p64_t(X,Y) :- p64_e(X,Z,_), p64_t(Z,Y).
p64(L) :- findall(X-Y, (p64_t(X,Y)), L0), sort(L0, L).
p64_c(X,Y) :- p64_t(a,a).
sodp_prog(64, tabled, [L,M], (p64(L), findall(X-Y, p64_c(X,Y), M0), sort(M0,M)), [p64_e/3,p64/1]).

:- set_prolog_flag(optimise, false).
p65(0,A,B,R) :- 0 < (min(B,B) << 0), R is ((truncate(1) div max(7,B)) - 3).
p65(1,A,B,R) :- ( R is float(((2.5 - [1]) // 1)) -> true ; R = no ).
p65(2,A,B,R) :- ( R is B -> true ; R = no ).
sodp_prog(65, arith, [N,R], p65(N,a,2,R), [p65/4]).

:- set_prolog_flag(optimise, false).
p66_q(g(X,X),"ab").
p66_q(g(X,X),Y).
p66_q(1.0,2).
p66(C,g(-0.0,["ab",A,_])) :- findall(C, (3 < B), B).
p66(f(h(b,B,C)),A) :- p66_q(B,_).
p66(C,1.0) :- C = [A|C], (throw(B) -> \+ (p66_q(a,_))).
sodp_prog(66, random, [X,Y], p66(X,Y), [p66_q/2,p66/2]).

:- set_prolog_flag(optimise, true).
p67_q(f(f(c)),1) :- fail.
p67_q(f(b),Y).
p67_q("ab",1r3).
p67([a],f(X),0) :- true.
p67(f(X),f(X),1) :- p67_q(a,_).
sodp_prog(67, index, [K,V,I,Z], p67([a,b,c],h(Z,b,d),I), [p67_q/2,p67/3]).

:- set_prolog_flag(optimise, false).
p68_q(1,1).
p68_q(123456789012345678901234567890,1r3) :- fail.
p68_q(2,g(a,b)).
p68_q(f(f(c)),f(b)) :- true.
p68(B,f(a)) :- (\+ (true) -> throw(C)).
p68(g(f(a),-0.0),g(g("",-1),2)) :- B = h(f(f(c)),b,g(g(B,A),1)), (p68_q(B,C) ; !, p68_q(B,_)).
sodp_prog(68, random, [X,Y], p68(X,Y), [p68_q/2,p68/2]).

:- set_prolog_flag(optimise, false).
p69(A,B,C) :- catch((( nb_setval(p69_k, f(A)), fail ; true ), b_getval(p69_k, B), ( nb_setval(p69_k, f(C)), fail ; true )), error(E,_), C = e(E)).
p69(x,y,z).
sodp_prog(69, global, [A,B,C], p69(A,B,C), [p69/3]).

:- set_prolog_flag(optimise, false).
p70_q(g(a,b),[]).
p70_q(123456789012345678901234567890,1.0).
p70(B,g(f(C),C)) :- (throw(oops) ; p70_q(C,B)).
p70(B,B) :- findall(B, (!), C).
sodp_prog(70, random, [X,Y], p70(X,Y), [p70_q/2,p70/2]).

:- set_prolog_flag(optimise, true).
p71_q(X,f(a)) :- nonvar(X).
p71_q(g(a,b),[x]) :- true.
p71_q(X,b) :- nonvar(X).
p71_q(1r3,g(a,b)).
p71(b,A) :- (call(',', p71_q(A,_), !), ((! ; var(A)) ; throw(B))).
sodp_prog(71, random, [X,Y], p71(X,Y), [p71_q/2,p71/2]).

:- set_prolog_flag(optimise, true).
p72_q(g(a,b),1).
p72_q(c,1r3).
p72_q(f(f(c)),_).
p72_q(f(a),123456789012345678901234567890) :- !.
p72_q(X,Y) :- nonvar(X).
p72([a,b|T],a,0).
p72(g(a,X),g(X,b),1) :- true.
p72(f(b),f(X),2).
p72(a,[a],3) :- true.
sodp_prog(72, index, [K,V,I,Z], p72(1,f(Z),I), [p72_q/2,p72/3]).

:- set_prolog_flag(optimise, true).
p73_q(a,[x]) :- true.
p73_q(1,f(b)).
p73_q(f(a),g(a,b)).
p73_q(1r3,2) :- fail.
p73(B,1.5) :- \+ (p73_q(C,B)).
sodp_prog(73, random, [X,Y], p73(X,Y), [p73_q/2,p73/2]).

:- set_prolog_flag(optimise, false).
p74_q([x],2).
p74_q(a,c).
p74_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, member(X,[1,2,3]), nb_setval(p74_v, done)), throw(after).
p74_i(last,_,_,_,_).
p74(X,S,C,Ex,Z,L,B) :- catch(p74_i(X,S,C,Ex,Z), B, true).
sodp_prog(74, cleanup, [X,S,C,Ex,Z,L,B], p74(X,S,C,Ex,Z,L,B), [p74_q/2,p74/7,p74_i/5]).

:- set_prolog_flag(optimise, true).
p75_q(b,a).
p75_q(1r3,1) :- !.
p75_q(a,b).
p75(C,C) :- A = 1r3, (((A = f, compare(A, C, g(B,-7r5))) ; !, p75_q(B,_)) ; ((B @> ["",g("ab",a)] ; p75_q(B,A)), \+ (is_list(B)))).
p75(B,A) :- (p75_q(1,B), !).
p75(f(f(A)),A) :- ((is_list(C), float(A)) ; (fail, !)).
sodp_prog(75, random, [X,Y], p75(X,Y), [p75_q/2,p75/2]).

:- set_prolog_flag(optimise, true).
p76_t(X,Y) :- f(X,Y) = f(g(Y),1).
p76(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, error), ( catch(p76_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(76, flags, [R,E], p76(R,E), [p76/2,p76_t/2]).

:- set_prolog_flag(optimise, false).
p77(0,A,B,R) :- R is (min((3 + B),(100 rem -5)) div 0).
p77(1,A,B,R) :- catch(R is -5, error(E,C), R = caught(E,C)).
p77(2,A,B,R) :- catch(R is ((integer(100) mod (A rem 0)) div ((B >> 100) - 3)), error(E,C), R = caught(E,C)).
p77(3,A,B,R) :- ( R is ((A // B) xor B) -> true ; R = no ).
sodp_prog(77, arith, [N,R], p77(N,1r3,0,R), [p77/4]).

:- set_prolog_flag(optimise, false).
p78(A,B,C) :- catch((b_getval(p78_k2, A), nb_getval(p78_k2, B), nb_setval(p78_k2, C)), error(E,_), C = e(E)).
p78(x,y,z).
sodp_prog(78, global, [A,B,C], p78(A,B,C), [p78/3]).

:- set_prolog_flag(optimise, false).
p79_q(g(X,X),c).
p79_q(c,f(a)).
p79(h([_],h(A,A,'A b'),-1),A) :- \+ (\+ ((p79_q(1,C) ; p79_q(f(a),B)))).
p79(B,f(1r3)) :- C = [f(h(-9223372036854775808,c,[]))], call(',', p79_q(C,_), !).
sodp_prog(79, random, [X,Y], p79(X,Y), [p79_q/2,p79/2]).

:- set_prolog_flag(optimise, true).
p80_e(a,a,3).
p80_e(b,a,3).
:- table p80_t/2 as subsumptive.
p80_t(X,Y) :- p80_e(X,Y,_).
p80_t(X,Y) :- p80_e(X,Z,_), p80_t(Z,Y).
p80(L,M) :- findall(x, p80_t(_,b), L), findall(Y, p80_t(b,Y), M0), sort(M0, M).
sodp_prog(80, tabled, [L,M], p80(L,M), [p80_e/3,p80/2]).

:- set_prolog_flag(optimise, true).
p81_q(f(X),[x]).
p81_q(_,2).
p81(b,a,R), ! => !, R = c.
p81(1.0,a,R), nonvar(X) => fail.
sodp_prog(81, ssu, [f(a),K,R,Z,W], p81(f(a),K,R), [p81_q/2,p81/3]).

:- set_prolog_flag(optimise, true).
p82_q(X,f(a)) :- nonvar(X).
p82_q(_,1).
p82(f(a),a,R), ! => R = yes.
p82([H|T],_,R), X \== Y => (R = 1 ; R = 2).
sodp_prog(82, ssu, [7,K,R,Z,W], p82(7,K,R), [p82_q/2,p82/3]).

:- set_prolog_flag(optimise, true).
p83_q(a,[]).
p83_q(X,[]) :- var(X).
p83_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p83_q(_,X), fail, fail), throw(after).
p83_i(last,_,_,_,_).
p83(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p83_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(83, cleanup, [X,S,C,Ex,Z,L,B], p83(X,S,C,Ex,Z,L,B), [p83_q/2,p83/7,p83_i/5]).

:- set_prolog_flag(optimise, true).
p84_q(f(f(c)),a).
p84_q(f(f(c)),a) :- fail.
p84_q(X,2) :- var(X).
p84(C,B) :- call((!)).
p84(f([B,1.5,A|C]),g(b,A)) :- (!, compare(A, B, B)).
sodp_prog(84, random, [X,Y], p84(X,Y), [p84_q/2,p84/2]).

:- set_prolog_flag(optimise, false).
p85_e(a,a,3).
p85_e(a,b,3).
p85_e(b,b,3).
p85_e(c,a,3).
:- table p85_t(+,+,first).
p85_t(X,Y,D) :- p85_e(X,Y,D).
p85_t(X,Y,D) :- p85_t(X,Z,D1), p85_e(Z,Y,D2), D is D1+D2.
p85(L) :- findall(X-Y-D, p85_t(X,Y,D), L0), msort(L0, L).
sodp_prog(85, tabled, [L], p85(L), [p85_e/3,p85/1]).

:- set_prolog_flag(optimise, false).
p86_q(b,1.0).
p86_q(f(X),2).
p86_q(1.0,Y).
p86_t(A,B) :- length(A, a).
p86_t(A,B) :- A = 1, throw(ball(A)).
p86(X,Y,E,C,L,Z) :- catch((p86_t(X,Y), fail ; X = after), E, true).
sodp_prog(86, exc, [X,Y,E,C,L,Z], p86(X,Y,E,C,L,Z), [p86_q/2,p86/6,p86_t/2]).

:- set_prolog_flag(optimise, true).
p87_q(1r3,"ab") :- true.
p87_q("ab",b).
p87_q(f(X),f(b)).
p87_q(2,_).
p87(C,B) :- findall(B, (((! *-> true ; compare(B, C, h(c,C,1.5))) *-> (compare(A, C, A) ; atom(A)) ; p87_q(B,C))), A).
p87(f(g(c,C)),f([C,1r3|A])) :- catch(((A = B, p87_q(C,B))), ball(E), (catch((B is max(C,3)), E, (B \== 17)))).
p87(1r3,g(C,[C])) :- call((callable(A))).
sodp_prog(87, random, [X,Y], p87(X,Y), [p87_q/2,p87/2]).

:- set_prolog_flag(optimise, true).
p88_q(f(f(c)),[x]) :- !.
p88_q(2,1).
p88(f(h(B,123456789012345678901234567890,B)),f(1)) :- p88_q(A,C).
p88(f(h(1r3,B,B)),[[1.5,C,A]]) :- call((throw(ball(A)))).
sodp_prog(88, random, [X,Y], p88(X,Y), [p88_q/2,p88/2]).

:- set_prolog_flag(optimise, true).
p89(X,Y,A) :- X = f(g(A,a)), X = f(g(1.5,A)), A = C, (2 // 7) < sqrt(B).
p89(X,Y,C) :- A = B, B is 1, Y = g(f(B),B).
sodp_prog(89, head, [f(U),2,Z,U,W], p89(f(U),2,Z), [p89/3]).

:- set_prolog_flag(optimise, true).
p90_q(f(f(c)),c).
p90_q(f(X),a).
p90(X,K,R) => R = f(X,Y).
p90(1.0,Z,R), nonvar(X) => throw(ball(X)).
sodp_prog(90, ssu, [f(a),K,R,Z,W], p90(f(a),K,R), [p90_q/2,p90/3]).

:- set_prolog_flag(optimise, true).
p91_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p91_w(_) :- throw(end).
p91_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p91_h(K, O) ; Out = [B|O], p91_h(K, O) ).
p91(O,Os,E,B) :- p91_h(p91_w([1,2,3]), O).
sodp_prog(91, shift, [O,Os,E,B], p91(O,Os,E,B), [p91/4,p91_w/1,p91_h/2]).

:- set_prolog_flag(optimise, false).
p92_q(1r3,b).
p92_q(X,2) :- var(X).
p92_q(_,_).
p92_t(A,B) :- A is B + a.
p92_t(A,B) :- p92_q(A,B), A is B + a.
p92(X,Y,E,C,L,Z) :- catch(\+ p92_t(X,Y), E, true).
sodp_prog(92, exc, [X,Y,E,C,L,Z], p92(X,Y,E,C,L,Z), [p92_q/2,p92/6,p92_t/2]).

:- set_prolog_flag(optimise, true).
p93_q(f(X),c).
p93_q(f(f(c)),123456789012345678901234567890).
p93_q(g(a,b),_).
p93(f(b),h(a,b,c),0).
p93([a],"ab",1).
p93(f(f(X)),g(a,X),2) :- true.
p93(b,h(a,b,c),3).
sodp_prog(93, index, [K,V,I,Z], p93(c,V,I), [p93_q/2,p93/3]).

:- set_prolog_flag(optimise, true).
p94(0,A,B,R) :- R is gcd(0,-5).
p94(1,A,B,R) :- C = A, D is C + 1, R is A, R2 = D.
p94(2,A,B,R) :- (A // max(-5,1)) > A, R is ((-(B) / (e // "a")) rem ((0 / 7) / 100)).
p94(3,A,B,R) :- ((3 rem 0) // B) > ((1 << 10) / cot(A)), R is -(((7 ^ 10) + -5)).
sodp_prog(94, arith, [N,R], p94(N,-7,5,R), [p94/4]).

:- set_prolog_flag(optimise, true).
p95_q(a,Y).
p95_q(1,c).
p95_q(g(a,b),2) :- !.
p95([],1r3,0).
p95([H|T],[],1).
p95([],a,2) :- !.
p95(1.0,f(f(X)),3) :- true.
p95(f(f(X)),_,4) :- p95_q(a,_).
sodp_prog(95, index, [K,V,I,Z], p95(1,g(a,Z),I), [p95_q/2,p95/3]).

:- set_prolog_flag(optimise, true).
p96_q(123456789012345678901234567890,[]).
p96_q(f(a),2).
p96_q(_,Y).
p96_q(X,_) :- nonvar(X).
p96(B,A) :- A = f(f(f(_))), (p96_q(a,B), A is (-5 + (100 * 100))).
sodp_prog(96, random, [X,Y], p96(X,Y), [p96_q/2,p96/2]).

:- set_prolog_flag(optimise, true).
p97_q(f(b),g(a,b)).
p97_q(_,1).
p97_q(2,c).
p97_q(_,[x]).
p97(A,A) :- \+ (C \=@= h(_,["ab",B],[B,f,C])).
sodp_prog(97, random, [X,Y], p97(X,Y), [p97_q/2,p97/2]).

:- set_prolog_flag(optimise, true).
p98_q(g(X,X),[x]) :- !.
p98_q([x],a).
p98_q(f(f(c)),2).
p98_q(f(X),b) :- true.
p98_q(g(X,X),_).
p98_q(f(b),f(f(c))).
p98(X,h(_,_,d),0).
p98(123456789012345678901234567890,h(_,_,d),1).
p98([a,b|T],b,2) :- p98_q(a,_).
p98(1r3,1.0,3).
sodp_prog(98, index, [K,V,I,Z], p98(1,V,I), [p98_q/2,p98/3]).

:- set_prolog_flag(optimise, false).
p99_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p99_w(_) :- fail.
p99_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p99_h(K, O) ; Out = [B|O], p99_h(K, O) ).
p99(O,Os,E,B) :- (p99_h(p99_w([a,f(B),a]), O), !).
sodp_prog(99, shift, [O,Os,E,B], p99(O,Os,E,B), [p99/4,p99_w/1,p99_h/2]).

:- set_prolog_flag(optimise, false).
p100_q(b,[]) :- !.
p100_q(f(a),f(b)).
p100_q(1r3,[x]).
p100(B,B) :- B = f(f(f(1r3))), ((findall(C, (p100_q(_,B)), C) -> (C = f, A = f(h(b,b,A)))) -> throw(C)).
p100(C,A) :- ((nonvar(B), C = [f(B),g(-9223372036854775808,0),"ab"|C]), findall(C, (B = f([_])), A)).
p100(C,1r3) :- (findall(C, (throw(C)), L), ((B is 1 -> C = a) ; (B is 100000000000000000000 ; !, fail))).
sodp_prog(100, random, [X,Y], p100(X,Y), [p100_q/2,p100/2]).

:- set_prolog_flag(optimise, true).
p101_q([x],b) :- true.
p101_q(f(b),b).
p101_q(123456789012345678901234567890,c) :- !.
p101_q(1,f(b)) :- fail.
p101(A,[[C,a|C],[B,_,A|A],-1]) :- C = A, (\+ (p101_q(C,C)), (p101_q(C,C) *-> ! ; compare(C, B, -0.0))).
p101("ab",f('A b')) :- B = A, (a =:= (3 - -5) -> ! ; B @< g(A,f(c))).
sodp_prog(101, random, [X,Y], p101(X,Y), [p101_q/2,p101/2]).

:- set_prolog_flag(optimise, true).
p102(0,A,B,R) :- catch(R is cot(((2 << -1) - (3 div A))), error(E,C), R = caught(E,C)).
p102(1,A,B,R) :- (e * gcd(-5,1)) > -5, R is ([1] - (3 rem (7 * B))).
p102(2,A,B,R) :- catch(R is [1], error(E,C), R = caught(E,C)).
p102(3,A,B,R) :- (sign(2) /\ (-5 mod pi)) =:= -5, R is A.
sodp_prog(102, arith, [N,R], p102(N,1r3,0,R), [p102/4]).

:- set_prolog_flag(optimise, true).
p103_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p103_w(_) :- fail.
p103_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p103_h(K, O) ; Out = [B|O], p103_h(K, O) ).
p103(O,Os,E,B) :- findall(x, p103_h(p103_w([1,2,3,4]), O), Os).
sodp_prog(103, shift, [O,Os,E,B], p103(O,Os,E,B), [p103/4,p103_w/1,p103_h/2]).

:- set_prolog_flag(optimise, true).
p104(A,B,C) :- catch((nb_delete(p104_k), b_getval(p104_k2, B), nb_current(p104_k2, C)), error(E,_), C = e(E)).
p104(x,y,z).
sodp_prog(104, global, [A,B,C], p104(A,B,C), [p104/3]).

:- set_prolog_flag(optimise, false).
p105_q(X,b) :- nonvar(X).
p105_q([X|_],f(a)).
?=>((p105(g(X,X),Z,R), (X == a ; X == b)), (!, R = c)).
?=>((p105(f(a),a,R), X = Y), (true)).
p105("ab",Z,R), integer(X) => R = H-T.
sodp_prog(105, qssu, [7,K,R,Z,W], p105(7,K,R), [p105_q/2,p105/3]).

:- set_prolog_flag(optimise, true).
p106(X,Y,f(C)) :- A = [], !, Y = 1.5, A = 2.
p106(X,Y,C) :- Y = [17|C], Y = h(f(C),[-1,C|A],-0.0).
sodp_prog(106, head, [[U|W],[1],Z,U,W], p106([U|W],[1],Z), [p106/3]).

:- set_prolog_flag(optimise, true).
p107(X,Y,g(g(C,c),[A,g(C,f)])) :- C is (max(7,B) xor 2.5), X = 1.5.
p107(X,Y,A) :- B is (C // 7), Y = C, A = [g(B,B)|A].
p107(X,Y,0) :- X = 17, compare(A, B, B).
sodp_prog(107, head, [f(U),Y,Z,U,W], p107(f(U),Y,Z), [p107/3]).

:- set_prolog_flag(optimise, true).
p108(0,A,B,R) :- C = A, D is C + 1, R is 1, R2 = D.
p108(1,A,B,R) :- catch(R is A, error(E,C), R = caught(E,C)).
sodp_prog(108, arith, [N,R], p108(N,_,0,R), [p108/4]).

:- set_prolog_flag(optimise, true).
p109(0,A,B,R) :- gcd(min(B,B),succ_x(3)) =< (truncate(B) div (100 + 1)), R is 2.5.
p109(1,A,B,R) :- catch(R is 1, error(E,C), R = caught(E,C)).
p109(2,A,B,R) :- R is 2.
p109(3,A,B,R) :- 1 < (A ** 0), R is A.
sodp_prog(109, arith, [N,R], p109(N,_,0.0,R), [p109/4]).

:- set_prolog_flag(optimise, false).
p110_q(f(X),Y).
p110_q(X,1) :- nonvar(X).
p110_q(g(a,b),[]).
p110(0,C) :- B = A, findall(A, ((p110_q(A,_), p110_q(a,B))), A).
sodp_prog(110, random, [X,Y], p110(X,Y), [p110_q/2,p110/2]).

:- set_prolog_flag(optimise, false).
p111_q([],f(a)) :- fail.
p111_q(X,Y) :- nonvar(X).
p111([H|T],Z,R), p111_q(X,_) => R = X.
p111(1,_,R), X = Y => R = X.
sodp_prog(111, ssu, [b,K,R,Z,W], p111(b,K,R), [p111_q/2,p111/3]).

:- set_prolog_flag(optimise, true).
p112(0,A,B,R) :- catch(R is 1, error(E,C), R = caught(E,C)).
p112(1,A,B,R) :- (succ_x(0) / gcd(2,B)) =:= ((7 >> 3) << 10), R is (A rem 7).
p112(2,A,B,R) :- catch(R is (-((B mod 100)) + A), error(E,C), R = caught(E,C)).
sodp_prog(112, arith, [N,R], p112(N,a,0,R), [p112/4]).

:- set_prolog_flag(optimise, true).
p113(X,Y,[1,[f(B)],2]) :- !, X = f([1r3,[],-7r5]), X = h(g(C,b),f(A),h(-7r5,B,C)), Y = g(-0.0,[B,123456789012345678901234567890|B]).
p113(X,Y,B) :- !, X = h(f(C),f(B),g(-7r5,B)), compound(A).
sodp_prog(113, head, [X,Y,Z,U,W], p113(X,Y,Z), [p113/3]).

:- set_prolog_flag(optimise, true).
p114(A,B,C) :- catch((nb_delete(p114_k), nb_current(p114_k2, B), nb_delete(p114_k), nb_delete(p114_k)), error(E,_), C = e(E)).
p114(x,y,z).
sodp_prog(114, global, [A,B,C], p114(A,B,C), [p114/3]).

:- set_prolog_flag(optimise, false).
p115_q([X|_],1) :- fail.
p115_q(f(X),1.0) :- var(X).
p115("ab",K,R), X == a => true.
?=>((p115(a,a,R), (X == a ; X == b)), (R = yes)).
sodp_prog(115, qssu, [a,K,R,Z,W], p115(a,K,R), [p115_q/2,p115/3]).

:- set_prolog_flag(optimise, true).
p116_q(g(X,X),_).
p116_q(1.0,"ab").
p116_q(g(a,b),f(b)).
p116_q(1,a).
p116(f([1]),g([A,1|A],f)) :- A = 1.0, once((p116_q(C,_))).
sodp_prog(116, random, [X,Y], p116(X,Y), [p116_q/2,p116/2]).

:- set_prolog_flag(optimise, true).
p117_q(X,Y) :- var(X).
p117_q(1.0,b) :- true.
p117(g(X,X),K,R), p117_q(X,_) => !, R = c.
p117([H|T],_,R), nonvar(X) => fail.
p117([],Z,R), atom(X) => true.
p117(f(X),_,R) => R = f(X,Y).
sodp_prog(117, ssu, [1,K,R,Z,W], p117(1,K,R), [p117_q/2,p117/3]).

:- set_prolog_flag(optimise, false).
p118(A,B,C) :- catch((nb_setval(p118_k2, f(g(A,A))), b_getval(p118_k2, B), nb_delete(p118_k)), error(E,_), C = e(E)).
p118(x,y,z).
sodp_prog(118, global, [A,B,C], p118(A,B,C), [p118/3]).

:- set_prolog_flag(optimise, true).
p119_q(f(a),1.0) :- !.
p119_q(a,[]).
p119_q(f(X),f(a)).
p119_q(2,b).
p119([B|C],B) :- A = 2, (p119_q(C,A) ; ((B \=@= f, C == A), p119_q(B,_))).
p119(g(h(A,1.0,'A b'),_),[g(C,B),17]) :- (call(p119_q, A, A), (A = A, atom(A))).
sodp_prog(119, random, [X,Y], p119(X,Y), [p119_q/2,p119/2]).

:- set_prolog_flag(optimise, false).
p120_q(1.0,[x]).
p120_q(1.0,f(a)).
p120_q(_,f(a)).
p120_q(c,f(f(c))) :- fail.
p120_q(X,Y) :- var(X).
p120(b,X,0).
p120(g(X,b),X,1) :- true.
p120(X,_,2) :- p120_q(a,_).
p120([a,b|T],g(a,X),3).
p120([a],a,4).
sodp_prog(120, index, [K,V,I,Z], p120(K,f(f(c)),I), [p120_q/2,p120/3]).

:- set_prolog_flag(optimise, false).
p121_q(X,[x]) :- nonvar(X).
p121_q([x],1.0).
p121_q(f(X),1.0) :- true.
p121(B,[2|C]) :- ((p121_q(B,A) *-> (A is msb(succ_x(3)) -> B = -1 ; fail) ; findall(A, (compare(A, C, A)), B)), ((p121_q(_,B) *-> ! ; p121_q(1,A)), catch((p121_q(C,A)), _, (A \= [-1,"ab"])))).
p121(B,A) :- ((compare(A, B, -1) -> p121_q(_,B) ; p121_q(C,B)), (compare(B, B, 0), true)).
sodp_prog(121, random, [X,Y], p121(X,Y), [p121_q/2,p121/2]).

:- set_prolog_flag(optimise, false).
p122_q(g(a,b),123456789012345678901234567890) :- fail.
p122_q(123456789012345678901234567890,1r3).
p122_q(1.0,_).
p122([H|T],[H|T],0) :- !.
p122(g(X,b),123456789012345678901234567890,1).
p122(1,f(a),2).
sodp_prog(122, index, [K,V,I,Z], p122(f(f(c)),V,I), [p122_q/2,p122/3]).

:- set_prolog_flag(optimise, false).
p123_q(X,1r3) :- var(X).
p123_q(_,[]).
p123_q(f(f(c)),1.0).
p123(C,B) :- catch((compare(C, B, [b,C|A])), error(E,_), (!)).
sodp_prog(123, random, [X,Y], p123(X,Y), [p123_q/2,p123/2]).

:- set_prolog_flag(optimise, true).
p124_q("ab",_).
p124_q(123456789012345678901234567890,f(b)).
p124([H|T],_,R), integer(X) => true.
p124(f(X),K,R), atom(X) => p124_q(X,R).
p124([H|T],a,R), X \== Y => !, R = c.
sodp_prog(124, ssu, [f(Z),K,R,Z,W], p124(f(Z),K,R), [p124_q/2,p124/3]).

:- set_prolog_flag(optimise, false).
p125_q([X|_],f(a)).
p125_q(g(a,b),1.0).
p125(C,B) :- once((p125_q(1,A))).
p125([B,[C|A]],h([A,1.5],g(C,B),[B,a])) :- (fail, A is (gcd(B,2) * cot(B))).
sodp_prog(125, random, [X,Y], p125(X,Y), [p125_q/2,p125/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p126_d/1.
p126_d(0).
p126_d(1).
p126_d(2).
p126_d(3).
p126(X,M) :- p126_d(X), true, findall(Y, p126_d(Y), M).
sodp_prog(126, luv, [L,M], p126(L,M), [p126/2]).

:- set_prolog_flag(optimise, true).
p127_q(X,1.0) :- nonvar(X).
p127_q(f(b),[x]).
p127_q(g(X,X),g(a,b)).
p127_t(A,B) :- A = f(B), throw(A).
p127_t(A,B) :- true, call((A, B)).
p127(X,Y,E,C,L,Z) :- catch(findall(X-Y, p127_t(X,Y), L), E, true).
sodp_prog(127, exc, [X,Y,E,C,L,Z], p127(X,Y,E,C,L,Z), [p127_q/2,p127/6,p127_t/2]).

:- set_prolog_flag(optimise, false).
p128_q(123456789012345678901234567890,f(a)).
p128_q(1.0,f(a)).
p128_q(X,2) :- nonvar(X).
p128(f('A b'),A) :- (findall(C, (C @> g(f([]),C)), C) *-> \+ (true) ; ignore((!))).
p128(A,f(g(1r3,c))) :- A = f(g([_],h(C,B,""))), (\+ ((p128_q(a,B) ; !, !)) *-> catch(((p128_q(A,B) ; !, p128_q(C,_))), _, (\+ (C = f('A b')))) ; (catch((true), ball(E), (compare(B, B, []))) ; !, (C = _ *-> A is 0 ; fail))).
sodp_prog(128, random, [X,Y], p128(X,Y), [p128_q/2,p128/2]).

:- set_prolog_flag(optimise, false).
p129_e(a,a,5).
p129_e(a,b,4).
p129_e(b,a,1).
p129_e(b,b,3).
p129_e(c,a,4).
p129_e(c,c,2).
:- table p129_t/2 as subsumptive.
p129_t(X,Y) :- p129_e(X,Y,_).
p129_t(X,Y) :- p129_e(X,Z,_), p129_t(Z,Y).
p129(L,M) :- findall(x, p129_t(_,b), L), findall(Y, p129_t(a,Y), M0), sort(M0, M).
sodp_prog(129, tabled, [L,M], p129(L,M), [p129_e/3,p129/2]).

:- set_prolog_flag(optimise, true).
p130_q(f(X),a).
p130_q(f(f(c)),Y).
p130(A,B) :- C = ["ab",h(2,C,f(-9223372036854775808))], (call(p130_q, A, A) *-> findall(B, ((B is A, !)), L) ; ((p130_q(A,B), !) -> (fail -> A \== 123456789012345678901234567890 ; compare(B, A, C)) ; (!, fail))).
p130(C,h(b,h(-9223372036854775808,B,f),g(B,1.0))) :- (((p130_q(f(a),A), (1 /\ 100) > (3 div B)) -> p130_q(C,A) ; (C = f(C) ; !, !)) -> p130_q(A,C) ; (throw(A) ; (p130_q(f(a),A) ; (7 * C) >= 1))).
sodp_prog(130, random, [X,Y], p130(X,Y), [p130_q/2,p130/2]).

:- set_prolog_flag(optimise, false).
p131_q([X|_],1r3) :- !.
p131_q(_,g(a,b)).
p131_q(2,1).
p131(A,g("ab",g(C,1.5))) :- A = B, \+ (p131_q(C,B)).
sodp_prog(131, random, [X,Y], p131(X,Y), [p131_q/2,p131/2]).

:- set_prolog_flag(optimise, false).
p132_e(a,a,3).
p132_e(b,a,4).
p132_e(b,c,2).
p132_e(c,b,3).
:- table p132_t/1, p132_u/1.
p132_t(X) :- p132_e(X,Y,_), tnot(p132_t(Y)).
p132_u(a) :- tnot(p132_u(b)).
p132_u(b) :- tnot(p132_u(a)).
p132_u(c) :- true.
p132(X,T) :- member(X,[a,b,c,d]), call_delays(p132_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(132, tabled, [X,T], p132(X,T), [p132_e/3,p132/2]).

:- set_prolog_flag(optimise, false).
p133_q([x],2).
p133_q(c,a).
p133_q([X|_],b) :- true.
p133_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, (X = 1 ; X = 2), nb_setval(p133_v, done)), !.
p133_i(last,_,_,_,_).
p133(X,S,C,Ex,Z,L,B) :- catch((p133_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(133, cleanup, [X,S,C,Ex,Z,L,B], p133(X,S,C,Ex,Z,L,B), [p133_q/2,p133/7,p133_i/5]).

:- set_prolog_flag(optimise, true).
p134_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p134_w(_) :- shift(end).
p134_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p134_h(K, O) ; Out = [B|O], p134_h(K, O) ).
p134(O,Os,E,B) :- (p134_h(p134_w([1,2,3,4]), O), !).
sodp_prog(134, shift, [O,Os,E,B], p134(O,Os,E,B), [p134/4,p134_w/1,p134_h/2]).

:- set_prolog_flag(optimise, false).
p135_q(1.0,f(b)) :- !.
p135_q(2,a).
p135_q(f(f(c)),f(f(c))).
p135_q([X|_],f(f(c))).
p135_q(b,g(a,b)).
p135(g(a,X),[a,b|T],0).
p135(f(a),[a],1).
p135(h(a,b,c),X,2).
p135(X,1,3).
sodp_prog(135, index, [K,V,I,Z], p135(K,f(a),I), [p135_q/2,p135/3]).

:- set_prolog_flag(optimise, false).
p136_q(f(f(c)),f(a)).
p136_q(_,_).
p136(_,Z,R), X \== Y => R = yes.
p136(X,_,R) => R = f(X,Y).
p136(1,_,R) => R = X.
sodp_prog(136, ssu, [f(a),K,R,Z,W], p136(f(a),K,R), [p136_q/2,p136/3]).

:- set_prolog_flag(optimise, false).
p137_q(b,[]).
p137_q(X,c) :- var(X).
p137_q(c,_).
p137(f(a),[a,b|T],0) :- p137_q(a,_).
p137(1,[],1) :- true.
p137(123456789012345678901234567890,[a],2).
p137(f(f(X)),123456789012345678901234567890,3) :- !.
sodp_prog(137, index, [K,V,I,Z], p137(1,V,I), [p137_q/2,p137/3]).

:- set_prolog_flag(optimise, true).
p138(X,Y,C) :- A = [], !, A = g([B,C],f(c)), X = [[B,17,c],A|A].
p138(X,Y,[1.5,g("ab",[123456789012345678901234567890,a|A]),g(h(B,f,B),g(B,a))|B]) :- X = h(C,A,-0.0), !, C is 100.
p138(X,Y,C) :- !, Y = h(b,1.5,f(C)).
sodp_prog(138, head, [[U|W],g(U,W),Z,U,W], p138([U|W],g(U,W),Z), [p138/3]).

:- set_prolog_flag(optimise, true).
p139_q(g(a,b),Y).
p139_q([x],b).
p139_q(2,_) :- true.
p139_t(A,B) :- atom_length(A, B).
p139_t(A,B) :- B = x, arg(x, A, B).
p139(X,Y,E,C,L,Z) :- catch(catch(p139_t(X,Y), error(E,_), throw(again(x))), again(Z), true).
sodp_prog(139, exc, [X,Y,E,C,L,Z], p139(X,Y,E,C,L,Z), [p139_q/2,p139/6,p139_t/2]).

:- set_prolog_flag(optimise, false).
p140_e(a,b,4).
p140_e(b,a,5).
:- table p140_t/1, p140_u/1.
p140_t(X) :- p140_e(X,Y,_), tnot(p140_t(Y)).
p140_u(a) :- tnot(p140_u(b)).
p140_u(b) :- tnot(p140_u(a)).
p140_u(c) :- tnot(p140_u(a)).
p140(X,T) :- member(X,[a,b,c,d]), call_delays(p140_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(140, tabled, [X,T], p140(X,T), [p140_e/3,p140/2]).

:- set_prolog_flag(optimise, true).
p141_q([x],1.0).
p141_q([X|_],Y) :- !.
?=>((p141("ab",K,R), atom(X)), (throw(ball(X)))).
p141(X,a,R) => !, R = c.
p141(f(a),_,R), (X == a ; X == b) => R = H-T.
sodp_prog(141, qssu, [Z,K,R,Z,W], p141(Z,K,R), [p141_q/2,p141/3]).

:- set_prolog_flag(optimise, true).
p142_t(X,Y) :- X = f(Y), Y \= X.
p142(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p142_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(142, flags, [R,E], p142(R,E), [p142/2,p142_t/2]).

:- set_prolog_flag(optimise, true).
p143_q([x],f(a)).
p143_q([x],[]) :- true.
p143("ab",a,R) => R = yes.
p143("ab",Z,R), (X == a ; X == b) => R = H-T.
sodp_prog(143, ssu, [g(1,2),K,R,Z,W], p143(g(1,2),K,R), [p143_q/2,p143/3]).

:- set_prolog_flag(optimise, true).
p144_q(c,c).
p144_q([],[]).
p144_q(X,[x]) :- nonvar(X).
p144_q(g(X,X),_).
p144(1r3,1,0).
p144(1,b,1) :- p144_q(a,_).
p144(X,g(X,b),2) :- !.
sodp_prog(144, index, [K,V,I,Z], p144(c,h(Z,b,d),I), [p144_q/2,p144/3]).

:- set_prolog_flag(optimise, false).
p145_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p145_w(_) :- fail.
p145_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p145_h(K, O) ; Out = [B|O], p145_h(K, O) ).
p145(O,Os,E,B) :- findall(x, p145_h(p145_w([2,1]), O), Os).
sodp_prog(145, shift, [O,Os,E,B], p145(O,Os,E,B), [p145/4,p145_w/1,p145_h/2]).

:- set_prolog_flag(optimise, false).
p146_q(b,1.0).
p146_q(_,2) :- !.
p146(B,A) :- B = 1.5, \+ (!).
p146(A,B) :- (p146_q(B,A) ; (throw(oops) ; !, (A = h(h(A,0,B),f(B),f(a)) ; compound(A)))).
sodp_prog(146, random, [X,Y], p146(X,Y), [p146_q/2,p146/2]).

:- set_prolog_flag(optimise, true).
p147(0,A,B,R) :- C = 2.5, D is C + 1, R is A, R2 = D.
p147(1,A,B,R) :- catch(R is sign(((1 ** 3) >> (B div 3))), error(E,C), R = caught(E,C)).
sodp_prog(147, arith, [N,R], p147(N,2.5,0,R), [p147/4]).

:- set_prolog_flag(optimise, false).
p148_q([X|_],f(a)).
p148_q(_,[]).
p148_q(f(X),Y) :- var(X).
p148_q(2,a).
p148(f(f(B)),A) :- B = "ab", call(((findall(C, (A = 2), A) -> (p148_q(1,_) ; !, B == f(g(C,a))) ; catch((C is (B // msb(7))), error(E,_), (B is (\(A) << 10)))))).
p148(h(f(B),A,B),f(A)) :- B = 2, p148_q(B,C).
p148([g(2,C)|C],f(g(1.0,1.5))) :- C = -1, call((p148_q(B,B))).
sodp_prog(148, random, [X,Y], p148(X,Y), [p148_q/2,p148/2]).

:- set_prolog_flag(optimise, false).
p149_e(a,c,4).
p149_e(b,c,3).
:- table p149_t/1, p149_u/1.
p149_t(X) :- p149_e(X,Y,_), tnot(p149_t(Y)).
p149_u(a) :- tnot(p149_u(b)).
p149_u(b) :- tnot(p149_u(a)).
p149_u(c) :- undefined.
p149(X,T) :- member(X,[a,b,c,d]), call_delays(p149_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(149, tabled, [X,T], p149(X,T), [p149_e/3,p149/2]).

:- set_prolog_flag(optimise, true).
p150_q([x],1r3) :- true.
p150_q(g(a,b),Y).
p150_q(1.0,1.0).
p150_q(f(a),b).
p150(C,A) :- B = C, (catch((throw(ball(_))), _, (throw(ball(_)))) *-> (call((fail)), catch((!), _, (p150_q(C,B)))) ; (throw(ball(C)), (p150_q(A,_) ; B is -5))).
sodp_prog(150, random, [X,Y], p150(X,Y), [p150_q/2,p150/2]).

:- set_prolog_flag(optimise, true).
p151_q(X,Y) :- nonvar(X).
p151_q("ab",f(a)).
p151_q(2,[x]).
p151_q([],2).
p151([],C) :- catch((p151_q(C,A)), ball(E), ((call((B is 2)) -> (compare(A, C, -0.0) -> p151_q(A,C) ; !) ; p151_q(C,_)))).
p151(h(b,[C,C,C|A],B),1.5) :- (C = f(h(A,C,B)) -> C = f(A) ; p151_q(B,C)).
sodp_prog(151, random, [X,Y], p151(X,Y), [p151_q/2,p151/2]).

:- set_prolog_flag(optimise, true).
p152_q(2,f(f(c))).
p152_q(f(f(c)),"ab").
p152_q(123456789012345678901234567890,1.0).
p152(h(f(A),f(C),g(A,2)),C) :- (((p152_q(_,B) ; !, integer(2.5) < ([1] // A)), (ground(A), p152_q(B,A))), (catch((compare(C, B, f(B))), _, (B = [B])), (! *-> B = g(B,h(C,C,1.5)) ; rational(B)))).
p152(C,A) :- A = c, findall(C, (catch((sqrt(B) =\= 100), ball(E), (callable(B)))), L).
sodp_prog(152, random, [X,Y], p152(X,Y), [p152_q/2,p152/2]).

:- set_prolog_flag(optimise, true).
p153_q(123456789012345678901234567890,f(f(c))).
p153_q(1,123456789012345678901234567890) :- fail.
p153(C,f(g(C,_))) :- call(((p153_q(C,_), p153_q(a,C)))).
p153(C,g("ab",f)) :- call(((call((fail ; !, p153_q(A,_))), (B is (abs(-5) + (-5 rem 3)), A is float((-5 ** 1)))))).
p153(g(g(2,B),[C]),f(f(A))) :- (A = B ; !, p153_q(C,C)).
sodp_prog(153, random, [X,Y], p153(X,Y), [p153_q/2,p153/2]).

:- set_prolog_flag(optimise, true).
p154_e(a,d,1).
:- table p154_t/2 as subsumptive.
p154_t(X,Y) :- p154_e(X,Y,_).
p154_t(X,Y) :- p154_e(X,Z,_), p154_t(Z,Y).
p154(L,M) :- findall(x, p154_t(a,_), L), findall(Y, p154_t(a,Y), M0), sort(M0, M).
sodp_prog(154, tabled, [L,M], p154(L,M), [p154_e/3,p154/2]).

:- set_prolog_flag(optimise, false).
p155_e(a,a,3).
p155_e(a,b,3).
p155_e(b,a,3).
:- table p155_t/2 as subsumptive.
p155_t(X,Y) :- p155_e(X,Y,_).
p155_t(X,Y) :- p155_e(X,Z,_), p155_t(Z,Y).
p155(L,M) :- findall(x, p155_t(a,_), L), findall(Y, p155_t(a,Y), M0), sort(M0, M).
sodp_prog(155, tabled, [L,M], p155(L,M), [p155_e/3,p155/2]).

:- set_prolog_flag(optimise, true).
p156_t(X,Y) :- Y = X, X = [a|Y].
p156(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, true), ( catch(p156_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(156, flags, [R,E], p156(R,E), [p156/2,p156_t/2]).

:- set_prolog_flag(optimise, false).
p157_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p157_w(_) :- shift(end).
p157_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p157_h(K, O) ; Out = [B|O], p157_h(K, O) ).
p157(O,Os,E,B) :- p157_h(p157_w([2,1]), O).
sodp_prog(157, shift, [O,Os,E,B], p157(O,Os,E,B), [p157/4,p157_w/1,p157_h/2]).

:- set_prolog_flag(optimise, false).
p158_q(g(X,X),g(a,b)) :- nonvar(X).
p158_q(2,[x]) :- true.
p158([g(-1,A),g(1.5,C),g(a,a)|C],A) :- (compare(A, C, 17) *-> true ; p158_q(1,C)).
sodp_prog(158, random, [X,Y], p158(X,Y), [p158_q/2,p158/2]).

:- set_prolog_flag(optimise, false).
p159_q("ab",1.0).
p159_q([],"ab").
p159_q(1r3,f(a)).
p159_q(f(b),c).
p159(C,f(["ab",B,B|C])) :- p159_q(B,B).
p159(f(h(1,17,B)),C) :- (((B = -0.0 ; true) -> (p159_q(a,C) *-> compare(B, C, ["",C,B|B]) ; !) ; catch((p159_q(f(a),_)), _, (integer(A)))), forall(p159_q(A,_), ((p159_q(B,C) -> p159_q(f(a),C) ; !)))).
p159(f(g("",B)),B) :- (\+ (A @> f(f(a))) -> findall(B, (B = [f(B)]), A) ; (p159_q(B,_) -> (2 >> a) < 2 ; C is 1)).
sodp_prog(159, random, [X,Y], p159(X,Y), [p159_q/2,p159/2]).

:- set_prolog_flag(optimise, true).
p160_q(X,"ab") :- var(X).
p160_q(X,[x]) :- nonvar(X).
p160_q(g(X,X),b).
p160_q(f(b),1).
p160(B,A) :- \+ (!).
p160(A,B) :- call((p160_q(f(a),B))).
sodp_prog(160, random, [X,Y], p160(X,Y), [p160_q/2,p160/2]).

:- set_prolog_flag(optimise, false).
p161_q(f(b),_) :- true.
p161_q(X,2) :- var(X).
p161(g(-9223372036854775808,2),A) :- call(;, p161_q(B,_), true).
p161(-7r5,C) :- (throw(ball(_)) ; \+ (p161_q(A,B))).
p161([f(A)],f(g(b,B))) :- (atomic(B), C = c).
sodp_prog(161, random, [X,Y], p161(X,Y), [p161_q/2,p161/2]).

:- set_prolog_flag(optimise, true).
p162_q(1.0,1r3).
p162_q(g(X,X),1.0) :- fail.
p162_q(X,"ab") :- var(X).
p162_q(X,f(a)) :- nonvar(X).
p162([],C) :- (((p162_q(f(a),C), B @> []) -> (C = B -> !) ; call(;, p162_q(B,_), true)), (catch((p162_q(a,_)), E, (p162_q(_,C))), (B == h(f(B),B,f(0)), true))).
p162(C,B) :- A = [b], (((compare(A, B, h(c,A,B)) ; is_list(C)) ; (C = A, p162_q(B,A))), p162_q(A,B)).
sodp_prog(162, random, [X,Y], p162(X,Y), [p162_q/2,p162/2]).

:- set_prolog_flag(optimise, false).
p163_q(X,[]) :- nonvar(X).
p163_q("ab",1.0).
p163_q(_,1).
p163_q(123456789012345678901234567890,f(f(c))).
p163(A,A) :- ((call((p163_q(C,C))), (p163_q(1,_) -> ground(C) ; B = f(g(f,C)))), once(((C = g(h(B,A,A),h(C,-9223372036854775808,B)) -> "a" =\= -5 ; p163_q(A,A))))).
sodp_prog(163, random, [X,Y], p163(X,Y), [p163_q/2,p163/2]).

:- set_prolog_flag(optimise, true).
p164_q("ab",1.0).
p164_q(1,1).
p164_q(1r3,123456789012345678901234567890).
p164_q(2,1.0).
p164(B,g(C,f(B))) :- p164_q(B,C).
sodp_prog(164, random, [X,Y], p164(X,Y), [p164_q/2,p164/2]).

:- set_prolog_flag(optimise, true).
p165_q(f(a),b) :- !.
p165_q(c,1.0) :- true.
p165(B,C) :- ((! ; !, 7 < 2), (B = C ; !, compare(A, C, f(A)))).
p165(g(-7r5,C),h(g(A,_),2,f(f))) :- ((throw(ball(B)) ; call((true))), ((! -> compare(A, A, A) ; A = [1,f(B),h(_,B,b)|A]) ; (! -> fail ; p165_q(a,_)))).
p165(B,A) :- p165_q(B,A).
sodp_prog(165, random, [X,Y], p165(X,Y), [p165_q/2,p165/2]).

:- set_prolog_flag(optimise, true).
p166_q(_,1.0).
p166_q(1r3,g(a,b)).
p166(A,h('A b',B,[c,B])) :- A = A, findall(C, (p166_q(f(a),C)), A).
sodp_prog(166, random, [X,Y], p166(X,Y), [p166_q/2,p166/2]).

:- set_prolog_flag(optimise, false).
p167_q(X,[]) :- var(X).
p167_q(g(a,b),f(b)).
p167_q(1r3,f(a)).
p167_q(X,[]) :- nonvar(X).
p167_q(b,f(b)).
p167([H|T],f(X),0) :- !.
p167(a,f(X),1) :- true.
p167(h(a,b,c),X,2).
sodp_prog(167, index, [K,V,I,Z], p167(K,[a,b,c],I), [p167_q/2,p167/3]).

:- set_prolog_flag(optimise, true).
p168_q(f(a),g(a,b)).
p168_q([X|_],f(b)).
p168_q(g(X,X),a) :- !.
p168_q(f(X),1.0).
p168(A,h(g(c,B),A,[C,C|A])) :- (\+ ((!, p168_q(C,A))) *-> ((C =@= [[],A], A = C) ; (p168_q(C,_) ; !)) ; (call((fail ; !, p168_q(B,_))) -> (p168_q(A,_), compare(C, C, f(C))))).
sodp_prog(168, random, [X,Y], p168(X,Y), [p168_q/2,p168/2]).

:- set_prolog_flag(optimise, true).
p169_e(a,b,5).
p169_e(a,c,2).
p169_e(c,a,5).
p169_e(c,b,2).
:- table p169_t/2.
p169_t(X,Y) :- p169_e(X,Y,_).
p169_t(X,Y) :- p169_e(X,Z,_), p169_t(Z,Y).
p169(L) :- findall(X-Y, (p169_t(X,Y)), L0), sort(L0, L).
p169_c(X,Y) :- p169_t(a,a).
sodp_prog(169, tabled, [L,M], (p169(L), findall(X-Y, p169_c(X,Y), M0), sort(M0,M)), [p169_e/3,p169/1]).

:- set_prolog_flag(optimise, true).
p170_q(f(X),[x]).
p170_q(f(f(c)),"ab").
p170_q(f(X),1) :- fail.
p170_t(A,B) :- atom_codes(A, B).
p170_t(A,B) :- true, arg(x, A, B).
p170(X,Y,E,C,L,Z) :- catch(\+ p170_t(X,Y), E, true).
sodp_prog(170, exc, [X,Y,E,C,L,Z], p170(X,Y,E,C,L,Z), [p170_q/2,p170/6,p170_t/2]).

:- set_prolog_flag(optimise, true).
p171_q(f(b),b).
p171_q(X,1.0) :- var(X).
p171_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; throw(two)), fail, !), !.
p171_i(last,_,_,_,_).
p171(X,S,C,Ex,Z,L,B) :- catch((p171_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(171, cleanup, [X,S,C,Ex,Z,L,B], p171(X,S,C,Ex,Z,L,B), [p171_q/2,p171/7,p171_i/5]).

:- set_prolog_flag(optimise, true).
p172_e(a,d,5).
p172_e(c,c,3).
p172_e(c,d,2).
p172_e(d,d,2).
:- table p172_t/1, p172_u/1.
p172_t(X) :- p172_e(X,Y,_), tnot(p172_t(Y)).
p172_u(a) :- tnot(p172_u(b)).
p172_u(b) :- tnot(p172_u(a)).
p172_u(c) :- undefined.
p172(X,T) :- member(X,[a,b,c,d]), call_delays(p172_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(172, tabled, [X,T], p172(X,T), [p172_e/3,p172/2]).

:- set_prolog_flag(optimise, false).
p173(0,A,B,R) :- (B << 2) < 2.5, R is max(7,sqrt((B xor 2))).
p173(1,A,B,R) :- ( R is 2.5 -> true ; R = no ).
p173(2,A,B,R) :- R is sign((integer(3) // 100)), R == R, T is R.
p173(3,A,B,R) :- C = 2, D is C + 1, R is min(A,max(max(2,2.5),(A mod 0))), R2 = D.
sodp_prog(173, arith, [N,R], p173(N,1r3,-1,R), [p173/4]).

:- set_prolog_flag(optimise, false).
p174_q(g(a,b),1).
p174_q(g(a,b),b).
p174(1.0,C) :- \+ (call(((B = A -> C = g(h(A,17,A),2) ; B \=@= _)))).
sodp_prog(174, random, [X,Y], p174(X,Y), [p174_q/2,p174/2]).

:- set_prolog_flag(optimise, true).
p175(X,Y,B) :- Y = f(h(-9223372036854775808,"",A)), !, A = g(1,[B,C,B]).
p175(X,Y,C) :- Y = [f(C),f(1),17|C].
sodp_prog(175, head, [X,f(f(1.0)),Z,U,W], p175(X,f(f(1.0)),Z), [p175/3]).

:- set_prolog_flag(optimise, true).
p176_q(1,a).
p176_q(f(b),Y) :- true.
p176_q([X|_],"ab") :- true.
p176_q(f(X),1) :- true.
p176(A,-7r5) :- p176_q(A,_).
p176(B,C) :- (((A =@= g(h(B,17,c),[C]) -> ! ; p176_q(_,B)), p176_q(A,B)) *-> ((p176_q(C,B), A = _), call(',', p176_q(B,_), !)) ; (throw(ball(_)), (p176_q(B,C) *-> B = [f(1r3),f,f("")] ; A is max(\(1),(B >> nan))))).
p176(A,h([B,f,C],f(-1),C)) :- (catch(((C is A, p176_q(a,_))), _, (ignore((true)))), throw(oops)).
sodp_prog(176, random, [X,Y], p176(X,Y), [p176_q/2,p176/2]).

:- set_prolog_flag(optimise, false).
p177_e(b,b,2).
p177_e(d,d,4).
:- table p177_t/1, p177_u/1.
p177_t(X) :- p177_e(X,Y,_), tnot(p177_t(Y)).
p177_u(a) :- tnot(p177_u(b)).
p177_u(b) :- tnot(p177_u(a)).
p177_u(c) :- true.
p177(X,T) :- member(X,[a,b,c,d]), call_delays(p177_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(177, tabled, [X,T], p177(X,T), [p177_e/3,p177/2]).

:- set_prolog_flag(optimise, false).
p178_q(X,[]) :- var(X).
p178_q(g(X,X),1.0) :- !.
p178_q(X,123456789012345678901234567890) :- nonvar(X).
p178_q(X,1.0) :- nonvar(X).
p178(B,g(C,C)) :- B = [], findall(B, (once((p178_q(a,_)))), C).
sodp_prog(178, random, [X,Y], p178(X,Y), [p178_q/2,p178/2]).

:- set_prolog_flag(optimise, true).
p179_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p179_w(_) :- throw(end).
p179_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p179_h(K, O) ; Out = [B|O], p179_h(K, O) ).
p179(O,Os,E,B) :- catch(p179_h(p179_w([1,2,3,4]), O), E, true).
sodp_prog(179, shift, [O,Os,E,B], p179(O,Os,E,B), [p179/4,p179_w/1,p179_h/2]).

:- set_prolog_flag(optimise, false).
p180_q("ab",[]).
p180_q(f(b),a).
p180([[A,-1],g(C,B)|C],C) :- C = h(h(g(A,C),A,0),-0.0,h(f(A),f,h(A,A,C))), throw(oops).
sodp_prog(180, random, [X,Y], p180(X,Y), [p180_q/2,p180/2]).

:- set_prolog_flag(optimise, false).
p181(X,Y,B) :- compare(C, B, 0), Y = 17.
p181(X,Y,A) :- C is sign(sqrt(3)), Y = 17.
sodp_prog(181, head, [1,g(U,W),Z,U,W], p181(1,g(U,W),Z), [p181/3]).

:- set_prolog_flag(optimise, false).
p182_q(1.0,a).
p182_q(f(f(c)),1.0) :- true.
p182(A,_) :- p182_q(C,A).
p182(f([B,C,C]),f([C,1r3,A|B])) :- A = f(B), (call((A is (B /\ C))) -> call(((A rem C) < B)) ; (A = 1.0, p182_q(C,_))).
p182(C,f(f(0))) :- (((p182_q(_,C) *-> C =< e ; p182_q(a,B)), p182_q(B,A)) ; ((p182_q(_,B) *-> p182_q(1,_) ; p182_q(A,A)) ; !, (p182_q(1,A) -> p182_q(C,B) ; A \=@= [-0.0,B,-1|B]))).
sodp_prog(182, random, [X,Y], p182(X,Y), [p182_q/2,p182/2]).

:- set_prolog_flag(optimise, false).
p183_q(X,a) :- var(X).
p183_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, true, nb_setval(p183_v, done)), X == 1.
p183_i(last,_,_,_,_).
p183(X,S,C,Ex,Z,L,B) :- catch(once(p183_i(X,S,C,Ex,Z)), B, true).
sodp_prog(183, cleanup, [X,S,C,Ex,Z,L,B], p183(X,S,C,Ex,Z,L,B), [p183_q/2,p183/7,p183_i/5]).

:- set_prolog_flag(optimise, false).
p184_q(2,g(a,b)) :- fail.
p184_q([X|_],123456789012345678901234567890) :- nonvar(X).
p184_q(123456789012345678901234567890,_).
p184(g(g(B,A),h(0,B,C)),A) :- (true ; 3 =:= (C // 100)).
p184(f(g(-0.0,C)),A) :- A = "", throw(ball(B)).
p184(g(g(A,B),g(f,a)),C) :- A = A, (p184_q(f(a),B) *-> p184_q(f(a),A) ; p184_q(C,B)).
sodp_prog(184, random, [X,Y], p184(X,Y), [p184_q/2,p184/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p185_d/1.
p185_d(0).
p185_d(1).
p185_d(2).
p185_d(3).
p185(X,M) :- p185_d(X), retract(p185_d(1)), findall(Y, p185_d(Y), M).
sodp_prog(185, luv, [L,M], p185(L,M), [p185/2]).

:- set_prolog_flag(optimise, false).
p186_q(f(a),[x]).
p186_q(c,[x]).
p186_q(2,f(a)).
p186(g([A,B|A],g(1r3,C)),B) :- ((true ; p186_q(1,_)), p186_q(A,C)).
p186(-1,B) :- C = 2, (findall(B, ((p186_q(1,C) ; !, B = f(g(1,_)))), C) -> ((p186_q(B,A), B @=< B) ; throw(ball(C)))).
sodp_prog(186, random, [X,Y], p186(X,Y), [p186_q/2,p186/2]).

:- set_prolog_flag(optimise, true).
p187(A,B,C) :- catch((nb_getval(p187_k, A), nb_getval(p187_k, B), nb_current(p187_k2, C), ( b_setval(p187_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p187(x,y,z).
sodp_prog(187, global, [A,B,C], p187(A,B,C), [p187/3]).

:- set_prolog_flag(optimise, true).
p188_q(g(X,X),[]).
p188_q(b,a).
p188_q([],c).
p188_q(c,2) :- true.
p188(-0.0,C) :- A = B, (((B = g(A,1r3) ; fail) ; !, (C is ((1.5 mod 3) xor (-5 >> 1)) -> (3 ^ 10) >= -5 ; A =@= g([B,C,C|C],[b,B,A]))), call(((nonvar(A), fail)))).
sodp_prog(188, random, [X,Y], p188(X,Y), [p188_q/2,p188/2]).

:- set_prolog_flag(optimise, false).
p189_q(g(X,X),f(a)) :- true.
p189_q(f(f(c)),[x]).
p189_q(1.0,a).
p189_q(1.0,1.0).
p189(f(1.0),A) :- (((number(B) -> p189_q(A,_) ; !), (p189_q(1,_), p189_q(_,C))), findall(C, (call((p189_q(a,A)))), L)).
p189(B,g(g(B,A),A)) :- C = f([C,h(-1,B,f),f(A)]), throw(oops).
p189(A,h(B,C,[-7r5])) :- findall(A, ((! -> p189_q(1,C))), C).
sodp_prog(189, random, [X,Y], p189(X,Y), [p189_q/2,p189/2]).

:- set_prolog_flag(optimise, true).
p190_e(c,a,3).
p190_e(c,c,3).
:- table p190_t/2 as subsumptive.
p190_t(X,Y) :- p190_e(X,Y,_).
p190_t(X,Y) :- p190_e(X,Z,_), p190_t(Z,Y).
p190(L,M) :- findall(x, p190_t(_,_), L), findall(Y, p190_t(a,Y), M0), sort(M0, M).
sodp_prog(190, tabled, [L,M], p190(L,M), [p190_e/3,p190/2]).

:- set_prolog_flag(optimise, true).
p191_q(a,2).
p191_q(1r3,c).
p191_q(X,_) :- var(X).
p191(g(g(C,a),f(A)),C) :- A = g(f(f(A)),0), call((C =@= f)).
p191(A,'A b') :- C = f(f(g(1,A))), (compare(B, B, h(c,C,b)) -> callable(C) ; A = f(A)).
p191(g([A],f(B)),-9223372036854775808) :- call((fail ; !, p191_q(B,B))).
sodp_prog(191, random, [X,Y], p191(X,Y), [p191_q/2,p191/2]).

:- set_prolog_flag(optimise, false).
p192(X,Y,C) :- A = C, X = g(B,h(A,A,C)), !, A is 2, A = A.
p192(X,Y,A) :- Y = f(f(b)), !, C \= a, Y = _, X = f(-7r5).
sodp_prog(192, head, [X,g(U,W),Z,U,W], p192(X,g(U,W),Z), [p192/3]).

:- set_prolog_flag(optimise, true).
p193_e(a,a,5).
p193_e(a,b,4).
p193_e(b,a,2).
p193_e(b,b,3).
p193_e(c,b,3).
:- table p193_t/2.
p193_t(X,X) :- p193_e(X,_,_).
p193_t(X,Y) :- p193_e(X,Z,_), p193_t(Z,Y).
p193(L) :- findall(X-Y, (p193_t(X,Y)), L0), sort(L0, L).
p193_c(X,Y) :- p193_t(X,b).
sodp_prog(193, tabled, [L,M], (p193(L), findall(X-Y, p193_c(X,Y), M0), sort(M0,M)), [p193_e/3,p193/1]).

:- set_prolog_flag(optimise, false).
p194_q(1r3,[x]).
p194_q(X,b) :- nonvar(X).
p194(C,A) :- (C = [f(1.0)], B = C).
p194(B,[[A,B,B],C|A]) :- (((true, compound(A)), (p194_q(_,A) -> !)) -> forall(p194_q(B,C), (call((C = [[],f(B)|C]))))).
sodp_prog(194, random, [X,Y], p194(X,Y), [p194_q/2,p194/2]).

:- set_prolog_flag(optimise, false).
p195_q(1,"ab").
p195_q(X,1) :- var(X).
p195_q(f(X),[x]).
p195(f,B) :- \+ ((! ; !, compare(C, B, [a|B]))).
p195(A,A) :- C = -9223372036854775808, (p195_q(1,C) ; 2 =\= B).
sodp_prog(195, random, [X,Y], p195(X,Y), [p195_q/2,p195/2]).

:- set_prolog_flag(optimise, true).
p196_q(1,b) :- true.
p196_q(b,"ab").
p196_q(c,123456789012345678901234567890).
p196(f(-1),B) :- C = h(B,[g(f,1r3)],0), (throw(ball(_)) ; p196_q(A,A)).
sodp_prog(196, random, [X,Y], p196(X,Y), [p196_q/2,p196/2]).

:- set_prolog_flag(optimise, true).
p197_q(_,[x]).
p197_q(1,c).
p197(C,0) :- p197_q(B,B).
p197(C,B) :- (findall(B, (catch((p197_q(C,B)), error(E,_), (p197_q(B,B)))), L), ((!, p197_q(C,C)) ; (p197_q(f(a),C) -> 1 =< (a rem 1) ; p197_q(A,C)))).
sodp_prog(197, random, [X,Y], p197(X,Y), [p197_q/2,p197/2]).

:- set_prolog_flag(optimise, false).
p198_q(123456789012345678901234567890,[]).
p198_q(f(a),a).
p198_q(1.0,g(a,b)).
p198(1.0,[H|T],0) :- true.
p198("ab",X,1) :- p198_q(a,_).
p198(h(a,b,c),X,2).
sodp_prog(198, index, [K,V,I,Z], p198("ab",g(a,Z),I), [p198_q/2,p198/3]).

:- set_prolog_flag(optimise, true).
p199_q(a,123456789012345678901234567890).
p199_q(b,"ab") :- !.
p199(A,A) :- (p199_q(A,_), call((findall(C, (true), C)))).
p199(B,A) :- (findall(C, ((p199_q(1,B) -> C is (max(100,-5) - (2 * 100)))), A), ((C = g(-0.0,C), !) -> (A = [f(1)] ; fail))).
p199(C,h(h(B,B,A),g(B,c),f(A))) :- A = [B,[],f(g(a,C))|C], ((p199_q(B,C), (! ; C = "")) ; !, ((p199_q(1,B), A is gcd(3,sqrt(C))), (p199_q(a,_), p199_q(C,A)))).
sodp_prog(199, random, [X,Y], p199(X,Y), [p199_q/2,p199/2]).

:- set_prolog_flag(optimise, false).
p200_q([],g(a,b)) :- true.
p200_q([x],c).
p200_q(_,_).
p200(B,f(C)) :- (true ; p200_q(A,B)).
p200(f(h(C,1.5,-9223372036854775808)),g(g(C,1.0),f(1))) :- ((p200_q(B,C) ; p200_q(B,C)) -> call((!)) ; ([1] =< e ; p200_q(a,B))).
p200(f(B),C) :- (findall(A, ((p200_q(1,_) ; A @> f([2,A,b]))), B) ; !, ((true -> C = [f(A),f([]),g(A,123456789012345678901234567890)] ; C = A) -> (0 > gcd(100,C), A = C) ; (C is 9223372036854775807 -> p200_q(_,A) ; C = B))).
sodp_prog(200, random, [X,Y], p200(X,Y), [p200_q/2,p200/2]).

:- set_prolog_flag(optimise, true).
p201_q([],_).
p201_q(1,_).
p201_q(f(b),_).
p201_t(A,B) :- number_codes(A, "3x").
p201_t(A,B) :- true, A is B + a.
p201(X,Y,E,C,L,Z) :- catch(p201_t(X,Y), f(E,_,_), true).
sodp_prog(201, exc, [X,Y,E,C,L,Z], p201(X,Y,E,C,L,Z), [p201_q/2,p201/6,p201_t/2]).

:- set_prolog_flag(optimise, true).
p202_q(X,[]) :- nonvar(X).
p202_q(f(b),Y).
p202_q(X,1) :- nonvar(X).
p202_q([x],a).
p202(B,A) :- A = h(h(C,h(1.0,[],1),[]),h(g('A b',1r3),[b,B|B],C),c), findall(C, (catch((A = f(f(C))), _, (!))), B).
p202(123456789012345678901234567890,A) :- A = C, (((p202_q(f(a),_) -> p202_q(_,_)) -> (p202_q(1,B), C is gcd((B >> 7),0)) ; (p202_q(1,C) -> number(A))), ((p202_q(B,A) ; !, compare(C, B, [B,A,-0.0])) -> (p202_q(1,B), is_list(C)) ; (B = g(17,[B,c,A]), B is msb(([1] mod A))))).
sodp_prog(202, random, [X,Y], p202(X,Y), [p202_q/2,p202/2]).

:- set_prolog_flag(optimise, true).
p203_q(1,"ab").
p203_q(1.0,f(f(c))).
p203_q(g(a,b),b).
p203_q(X,[]) :- var(X).
p203(["ab",B,A],C) :- C = 1.5, \+ (catch((p203_q(1,C)), _, (2 =\= 100))).
sodp_prog(203, random, [X,Y], p203(X,Y), [p203_q/2,p203/2]).

:- set_prolog_flag(optimise, false).
p204_t(X,Y) :- Y = X, X = [a|Y].
p204(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p204_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(204, flags, [R,E], p204(R,E), [p204/2,p204_t/2]).

:- set_prolog_flag(optimise, true).
p205_q(f(f(c)),1.0) :- fail.
p205_q(_,Y) :- !.
p205_q([x],Y).
p205_q(1.0,_).
p205(1r3,123456789012345678901234567890,0) :- !.
p205(h(a,b,c),f(a),1) :- true.
sodp_prog(205, index, [K,V,I,Z], p205([],1r3,I), [p205_q/2,p205/3]).

:- set_prolog_flag(optimise, false).
p206_q(g(X,X),a).
p206_q(f(f(c)),123456789012345678901234567890).
p206([[_],h(A,C,-0.0),f(C)|B],B) :- findall(B, (((A = _ -> A \== f([B,0,"ab"]) ; compound(C)) ; catch((!), error(E,_), (!)))), C).
p206(A,B) :- (callable(C), p206_q(1,B)).
p206(A,2) :- B = f(f(h("",0,_))), call(((A \== f(C), p206_q(C,B)))).
sodp_prog(206, random, [X,Y], p206(X,Y), [p206_q/2,p206/2]).

:- set_prolog_flag(optimise, true).
p207_q(1r3,c).
p207_q([x],1) :- !.
p207_q([X|_],123456789012345678901234567890).
p207(1r3,1r3,0) :- !.
p207(f(f(X)),[a,b|T],1) :- true.
sodp_prog(207, index, [K,V,I,Z], p207(K,1r3,I), [p207_q/2,p207/3]).

:- set_prolog_flag(optimise, true).
p208_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p208_w(_) :- fail.
p208_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p208_h(K, O) ; Out = [B|O], p208_h(K, O) ).
p208(O,Os,E,B) :- findall(x, p208_h(p208_w([]), O), Os).
sodp_prog(208, shift, [O,Os,E,B], p208(O,Os,E,B), [p208/4,p208_w/1,p208_h/2]).

:- set_prolog_flag(optimise, true).
p209_q(f(a),f(b)).
p209_q(g(a,b),[]).
p209_q(b,f(b)).
p209_q(X,1) :- nonvar(X).
p209(A,1.0) :- (call((p209_q(C,_))) ; (B is min(0,gcd(7,100)), A = 2)).
p209(C,C) :- B = h([C|B],_,[f(1.0),B,"ab"|B]), p209_q(C,B).
p209("ab",1.0) :- ((100 << 2) =:= 7, p209_q(A,A)).
sodp_prog(209, random, [X,Y], p209(X,Y), [p209_q/2,p209/2]).

:- set_prolog_flag(optimise, false).
p210(X,Y,C) :- A = [h(c,B,A),-7r5,h("",C,A)], Y = g(f(A),B).
p210(X,Y,C) :- B = f(-0.0), A = A.
p210(X,Y,A) :- A = 1.0, Y = 1.
sodp_prog(210, head, [X,Y,Z,U,W], p210(X,Y,Z), [p210/3]).

:- set_prolog_flag(optimise, false).
p211(X,Y,C) :- X = 0, X = h(1r3,f(B),g(A,B)), X = 17.
p211(X,Y,C) :- C is 2, X = a, Y = 'A b'.
sodp_prog(211, head, [X,Y,Z,U,W], p211(X,Y,Z), [p211/3]).

:- set_prolog_flag(optimise, false).
p212(X,Y,C) :- Y = A, X = g(f(A),h(A,c,[])), X = A, compare(A, B, B).
p212(X,Y,g(A,B)) :- X = f(f(1)), !, string(C).
sodp_prog(212, head, [g('A b',f(-1)),g(U,W),Z,U,W], p212(g('A b',f(-1)),g(U,W),Z), [p212/3]).

:- set_prolog_flag(optimise, false).
p213(X,Y,A) :- A = [g(B,f)], !, Y = [h(C,B,a)|C], (100 mod 9223372036854775807) =:= (7 / -5), A = [[C,A],[b,2|C]].
p213(X,Y,B) :- Y = A, !.
sodp_prog(213, head, [123456789012345678901234567890,[[1r3],f('A b')],Z,U,W], p213(123456789012345678901234567890,[[1r3],f('A b')],Z), [p213/3]).

:- set_prolog_flag(optimise, true).
p214_q(f(X),2).
p214_q(1r3,1) :- true.
p214_q(f(f(c)),g(a,b)).
p214(A,f("")) :- findall(B, (B = f(f(A))), A).
p214(B,g(['A b',C],C)) :- \+ ((catch((A is 100), ball(E), (p214_q(_,B))), (B = A -> fail ; p214_q(C,C)))).
sodp_prog(214, random, [X,Y], p214(X,Y), [p214_q/2,p214/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p215_d/1.
p215_d(0).
p215(L,M) :- findall(R-X, (clause(p215_d(X), true, R0), true, (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p215_d(Y), M).
sodp_prog(215, luv, [L,M], p215(L,M), [p215/2]).

:- set_prolog_flag(optimise, true).
p216_q([X|_],c).
p216_q(c,2).
p216_q(1r3,Y).
p216_q(f(f(c)),123456789012345678901234567890).
p216(B,[g(B,C),h(B,B,C)]) :- once((p216_q(C,A))).
sodp_prog(216, random, [X,Y], p216(X,Y), [p216_q/2,p216/2]).

:- set_prolog_flag(optimise, true).
p217_q(f(f(c)),f(b)).
p217_q(g(a,b),f(b)).
p217_q(g(a,b),1r3).
p217_q(f(b),f(b)).
p217(g(f(-9223372036854775808),-0.0),f(C)) :- A = f(f), (p217_q(C,A), (B = h(f(A),f([]),f(C)) -> p217_q(_,_) ; -(2) =\= A)).
sodp_prog(217, random, [X,Y], p217(X,Y), [p217_q/2,p217/2]).

:- set_prolog_flag(optimise, true).
p218_q(1.0,c).
p218_q([],a).
p218_q(f(X),"ab").
p218_q(X,f(b)) :- var(X).
p218(C,f(f(C))) :- C = 1, (catch((max([1],2) =\= C), E, (!)), p218_q(B,_)).
sodp_prog(218, random, [X,Y], p218(X,Y), [p218_q/2,p218/2]).

:- set_prolog_flag(optimise, true).
p219(X,Y,h(f(-9223372036854775808),g('A b',g(B,-0.0)),[B])) :- A = h(f,[1r3|B],A), X = f(0), number(C).
p219(X,Y,c) :- A = f([B,C|A]), 2 >= (-5 div A).
p219(X,Y,C) :- X = g(g(-7r5,1.5),"").
sodp_prog(219, head, [f(b),g(U,W),Z,U,W], p219(f(b),g(U,W),Z), [p219/3]).

:- set_prolog_flag(optimise, false).
p220_q(b,1.0).
p220_q(1,1r3).
p220(123456789012345678901234567890,C) :- call((p220_q(A,_), !)).
sodp_prog(220, random, [X,Y], p220(X,Y), [p220_q/2,p220/2]).

:- set_prolog_flag(optimise, true).
p221_e(a,d,5).
p221_e(b,c,4).
p221_e(d,d,5).
:- table p221_t/2 as subsumptive.
p221_t(X,Y) :- p221_e(X,Y,_).
p221_t(X,Y) :- p221_e(X,Z,_), p221_t(Z,Y).
p221(L,M) :- findall(x, p221_t(_,_), L), findall(Y, p221_t(Y,Y), M0), sort(M0, M).
sodp_prog(221, tabled, [L,M], p221(L,M), [p221_e/3,p221/2]).

:- set_prolog_flag(optimise, true).
p222(X,Y,"") :- Y = 17, X = [f(C)], A = g(-1,g(C,C)).
p222(X,Y,B) :- !, A = f(_), Y = B.
sodp_prog(222, head, [X,g(g(-0.0,123456789012345678901234567890),-9223372036854775808),Z,U,W], p222(X,g(g(-0.0,123456789012345678901234567890),-9223372036854775808),Z), [p222/3]).

:- set_prolog_flag(optimise, false).
p223(0,A,B,R) :- (B * B) > A, R is 0.
p223(1,A,B,R) :- R is ((-5 ** 10) << 10).
p223(2,A,B,R) :- ( R is e -> true ; R = no ).
sodp_prog(223, arith, [N,R], p223(N,3,-1,R), [p223/4]).

:- set_prolog_flag(optimise, false).
p224_q(f(f(c)),f(b)) :- true.
p224_q(g(a,b),2).
p224_q(a,"ab") :- !.
p224(B,B) :- B = 1, (p224_q(B,A) -> catch((p224_q(C,C)), _, (C \=@= [2,2,h(2,A,B)])) ; ((2.5 rem 2.5) =< (1 - A) -> p224_q(_,_) ; C = g(b,-0.0))).
p224(f(g(-0.0,A)),h(h(A,B,B),g(C,B),g([],A))) :- A = [C,f(g(B,A))], ((findall(B, (!), L) -> (C = h([A,2],g(A,A),g(0,"")) *-> p224_q(B,A) ; !)) -> throw(ball(_)) ; (catch((p224_q(1,_)), ball(E), (B @< C)) ; (B \== b -> p224_q(_,A) ; p224_q(f(a),B)))).
p224(C,[g(-0.0,f),123456789012345678901234567890]) :- (((!, A = [h(C,B,B)|A]) ; (C = f(f(C)) ; A = f(B))), ((p224_q(A,C), fail) *-> p224_q(C,B) ; findall(A, (p224_q(A,A)), B))).
sodp_prog(224, random, [X,Y], p224(X,Y), [p224_q/2,p224/2]).

:- set_prolog_flag(optimise, false).
p225_q(f(b),1.0).
p225_q(f(a),f(b)).
p225([],K,R), ! => p225_q(X,R).
p225(g(X,X),K,R), X > 0 => p225_q(X,R).
sodp_prog(225, ssu, [f(Z),K,R,Z,W], p225(f(Z),K,R), [p225_q/2,p225/3]).

:- set_prolog_flag(optimise, false).
p226_q(f(f(c)),"ab").
p226_q(f(b),1.0).
p226_q(b,b) :- true.
p226_q(2,g(a,b)).
p226_q(2,f(f(c))).
p226_q(f(a),f(f(c))).
p226(1.0,b,0) :- !.
p226(b,f(b),1).
sodp_prog(226, index, [K,V,I,Z], p226(g(a,Z),V,I), [p226_q/2,p226/3]).

:- set_prolog_flag(optimise, true).
p227_q(f(b),1.0).
p227_q(c,1r3).
p227_q(f(f(c)),g(a,b)).
p227(g(C,f("ab")),g(B,f(123456789012345678901234567890))) :- (min(A,7) >= msb(e), !).
p227(g(123456789012345678901234567890,1r3),A) :- A = 'A b', (G1 = (p227_q(C,B), !), call(G1)).
p227(C,f('A b')) :- B = f(C), catch((((C == 1r3, A @=< A), call((p227_q(C,B))))), E, (\+ (p227_q(A,_)))).
sodp_prog(227, random, [X,Y], p227(X,Y), [p227_q/2,p227/2]).

:- set_prolog_flag(optimise, true).
p228_q(1.0,1).
p228_q(X,123456789012345678901234567890) :- var(X).
p228_q([x],[]).
p228_t(A,B) :- succ(A, 0).
p228_t(A,B) :- p228_q(A,B), atom_codes(A, B).
p228(X,Y,E,C,L,Z) :- catch(catch(p228_t(X,Y), ball(E), throw(again(x))), again(Z), true).
sodp_prog(228, exc, [X,Y,E,C,L,Z], p228(X,Y,E,C,L,Z), [p228_q/2,p228/6,p228_t/2]).

:- set_prolog_flag(optimise, true).
p229_q(f(X),[]).
p229_q(f(a),c) :- true.
p229_q(b,_).
p229_t(A,B) :- p229_q(A,B).
p229_t(A,B) :- p229_q(A,B), A = f(B), throw(A).
p229(X,Y,E,C,L,Z) :- catch(\+ p229_t(X,Y), E, true).
sodp_prog(229, exc, [X,Y,E,C,L,Z], p229(X,Y,E,C,L,Z), [p229_q/2,p229/6,p229_t/2]).

:- set_prolog_flag(optimise, true).
p230_q([],[x]).
p230_q(2,_).
p230_q(1.0,2).
p230(B,f(f('A b'))) :- B = h(f(""),A,""), (true -> \(B) >= min(100000000000000000000,C) ; B = f(h(-7r5,2,C))).
p230(C,C) :- ((p230_q(_,_) -> atom(C) ; C = f([""])), (p230_q(B,A) ; -5 < 7)).
sodp_prog(230, random, [X,Y], p230(X,Y), [p230_q/2,p230/2]).

:- set_prolog_flag(optimise, false).
p231_q(a,2).
p231_q(a,b).
p231_q(a,f(a)).
p231_q(123456789012345678901234567890,1).
p231(B,B) :- C = B, (B = g(1.0,1.0), p231_q(a,B)).
sodp_prog(231, random, [X,Y], p231(X,Y), [p231_q/2,p231/2]).

:- set_prolog_flag(optimise, true).
p232_q(_,_).
p232_q(f(a),a).
p232_q(f(a),1r3) :- !.
p232(f(a),f(b),0).
p232(b,1r3,1) :- p232_q(a,_).
p232(a,h(a,b,c),2).
p232([H|T],1,3).
sodp_prog(232, index, [K,V,I,Z], p232(K,[],I), [p232_q/2,p232/3]).

:- set_prolog_flag(optimise, false).
p233_q(1r3,f(b)).
p233_q([X|_],f(a)).
p233(A,f(f(C))) :- ((throw(oops) ; p233_q(C,_)) ; catch(((!, C = g(g(123456789012345678901234567890,1.0),A))), error(E,_), ((G1 = (p233_q(B,A), !), call(G1))))).
sodp_prog(233, random, [X,Y], p233(X,Y), [p233_q/2,p233/2]).

:- set_prolog_flag(optimise, false).
p234(X,Y,A) :- Y = h(C,-0.0,f(1.5)), Y = C.
p234(X,Y,C) :- Y = h(A,-9223372036854775808,-1), compare(A, B, ""), !, A = f(C).
p234(X,Y,B) :- Y = [A], C is msb(-5), A = f([0,_,0]), !, Y = 123456789012345678901234567890.
sodp_prog(234, head, [X,Y,Z,U,W], p234(X,Y,Z), [p234/3]).

:- set_prolog_flag(optimise, true).
p235_q(2,Y).
p235_q(X,_) :- var(X).
p235_q(2,[]).
p235_q(X,_) :- var(X).
p235([H|T],123456789012345678901234567890,0).
p235(g(X,b),f(a),1) :- p235_q(a,_).
sodp_prog(235, index, [K,V,I,Z], p235(h(Z,b,d),V,I), [p235_q/2,p235/3]).

:- set_prolog_flag(optimise, true).
p236(0,A,B,R) :- R is truncate(-(7)).
p236(1,A,B,R) :- 2.5 =:= B, R is (0 << 2).
p236(2,A,B,R) :- ( R is truncate(0) -> true ; R = no ).
p236(3,A,B,R) :- R is (-5 // 1), R == R, T is R.
sodp_prog(236, arith, [N,R], p236(N,1,-1,R), [p236/4]).

:- set_prolog_flag(optimise, true).
p237_q(f(b),Y).
p237_q(c,f(f(c))) :- !.
p237_q(X,[x]) :- nonvar(X).
p237(C,h(f(A),_,h(B,'A b',B))) :- ((call((p237_q(A,B))) *-> (compare(A, C, f(-7r5)), B @=< C) ; (p237_q(A,_) *-> atom(C) ; (2 * 2) < C)), (findall(B, (!), A), (B \== f([A,C,123456789012345678901234567890|B]) *-> p237_q(A,_) ; C = -7r5))).
p237(h(h(C,B,1),[a,2|B],g(C,C)),B) :- (\+ (\+ (B @=< A)) *-> call((findall(A, (p237_q(f(a),B)), C))) ; findall(C, ((p237_q(_,B) ; !, A = [C,a,f(C)|A])), L)).
p237(A,g(_,g(1r3,C))) :- \+ (findall(B, (ignore((p237_q(1,A)))), L)).
sodp_prog(237, random, [X,Y], p237(X,Y), [p237_q/2,p237/2]).

:- set_prolog_flag(optimise, false).
p238_q("ab",c).
p238_q(f(a),c) :- !.
p238(C,f(C)) :- ignore(((p238_q(A,_) -> rational(A) ; p238_q(A,_)))).
p238(A,C) :- (call((B =@= f(B))), findall(A, (B is ((C xor 3) << 10)), C)).
p238(B,B) :- (B @=< b ; p238_q(_,C)).
sodp_prog(238, random, [X,Y], p238(X,Y), [p238_q/2,p238/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p239_d/1.
p239_d(0).
p239_d(1).
p239(L,M) :- findall(X, (p239_d(X), retract(p239_d(1)), retract(p239_d(1))), L), findall(Y, p239_d(Y), M).
sodp_prog(239, luv, [L,M], p239(L,M), [p239/2]).

:- set_prolog_flag(optimise, true).
p240_q([X|_],f(f(c))).
p240_q(1,2) :- true.
p240(A,B) :- A = g(C,C), call((fail ; !, p240_q(A,_))).
p240(1r3,h(h(B,"ab",123456789012345678901234567890),'A b',g(17,-9223372036854775808))) :- \+ (((B @< f(C) ; !, number(A)), (true, fail))).
sodp_prog(240, random, [X,Y], p240(X,Y), [p240_q/2,p240/2]).

:- set_prolog_flag(optimise, true).
p241_q([],[]) :- fail.
p241_q(1.0,c).
p241_q([],"ab").
p241(C,h(f(B),f(C),[1.5,A])) :- B = A, ((B = A, B = f(h(C,A,A))) *-> p241_q(A,_) ; (p241_q(C,_) -> p241_q(_,_))).
p241(g(f(A),g(C,a)),C) :- call(((! ; integer(A)))).
sodp_prog(241, random, [X,Y], p241(X,Y), [p241_q/2,p241/2]).

:- set_prolog_flag(optimise, false).
p242_q(f(X),"ab") :- !.
p242_q([X|_],1.0).
?=>((p242(f(a),_,R), X = Y), (R = yes)).
p242(b,a,R), (X == a ; X == b) => !, R = c.
?=>((p242("ab",Z,R), !), (R = yes)).
?=>(p242(_,Z,R), (!, R = c)).
sodp_prog(242, qssu, [g(1,2),K,R,Z,W], p242(g(1,2),K,R), [p242_q/2,p242/3]).

:- set_prolog_flag(optimise, false).
p243_q([],_).
p243_q([X|_],a).
p243_q(_,b).
p243("ab",B) :- (p243_q(C,A), (p243_q(C,B), p243_q(f(a),A))).
p243(_,-7r5) :- B = 1, (p243_q(B,B) ; \+ (A @> b)).
sodp_prog(243, random, [X,Y], p243(X,Y), [p243_q/2,p243/2]).

:- set_prolog_flag(optimise, true).
p244(X,Y,A) :- Y = A, X = 0, X = [].
p244(X,Y,B) :- Y = f(-1), A = h(g(B,A),h(A,-1,17),[C|A]), A = f(A), !.
p244(X,Y,A) :- Y = B, X = 1r3, X = f(h(1r3,123456789012345678901234567890,1)).
sodp_prog(244, head, [[1.5,1.5,-7r5],g(U,W),Z,U,W], p244([1.5,1.5,-7r5],g(U,W),Z), [p244/3]).

:- set_prolog_flag(optimise, false).
p245_q(f(f(c)),1r3).
p245_q(2,2).
p245(C,A) :- (((A = [C|A], !), (p245_q(_,C) ; p245_q(C,C))) -> call(',', p245_q(A,_), !) ; ignore(((A = [b,A,g(B,-1)] ; !, p245_q(A,A))))).
sodp_prog(245, random, [X,Y], p245(X,Y), [p245_q/2,p245/2]).

:- set_prolog_flag(optimise, true).
p246_q([x],c).
p246_q([],123456789012345678901234567890).
p246(g(X,X),_,R), nonvar(X) => R = X.
p246(b,a,R) => (R = 1 ; R = 2).
p246(X,Z,R), X = Y => !, R = c.
sodp_prog(246, ssu, [f(Z),K,R,Z,W], p246(f(Z),K,R), [p246_q/2,p246/3]).

:- set_prolog_flag(optimise, false).
p247_e(a,a,2).
p247_e(a,b,2).
p247_e(b,b,5).
:- table p247_t/2 as subsumptive.
p247_t(X,Y) :- p247_e(X,Y,_).
p247_t(X,Y) :- p247_e(X,Z,_), p247_t(Z,Y).
p247(L,M) :- findall(x, p247_t(a,_), L), findall(Y, p247_t(a,b), M0), sort(M0, M).
sodp_prog(247, tabled, [L,M], p247(L,M), [p247_e/3,p247/2]).

:- set_prolog_flag(optimise, false).
p248_q(1.0,[]).
p248_q(g(X,X),[]).
p248_q(1,1.0).
p248_q(g(X,X),[]) :- nonvar(X).
p248(A,f([f|A])) :- ((var(C) *-> A = h([C,A|A],f(-0.0),g(C,B)) ; C = f(f(C))) ; !, (p248_q(B,_) -> p248_q(A,_) ; max(7,0) =< C)).
p248(A,C) :- ((C is (C ** 10) ; !, !) -> call(p248_q, C, C) ; (A = 1.5 -> ! ; compare(B, B, h(C,b,1)))).
p248(A,A) :- A = B, ((B is 3 ; A > 2) -> (p248_q(A,B) ; A = 1.5)).
sodp_prog(248, random, [X,Y], p248(X,Y), [p248_q/2,p248/2]).

:- set_prolog_flag(optimise, true).
p249_e(a,a,1).
p249_e(a,b,2).
p249_e(b,a,1).
:- table p249_t/1, p249_u/1.
p249_t(X) :- p249_e(X,Y,_), tnot(p249_t(Y)).
p249_u(a) :- tnot(p249_u(b)).
p249_u(b) :- tnot(p249_u(a)).
p249_u(c) :- true.
p249(X,T) :- member(X,[a,b,c,d]), call_delays(p249_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(249, tabled, [X,T], p249(X,T), [p249_e/3,p249/2]).

:- set_prolog_flag(optimise, true).
:- set_prolog_flag(double_quotes, codes).
p250("ab", X) :- X = "cd".
p250(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(250, flags, [A,B], p250(A,B), [p250/2]).

:- set_prolog_flag(optimise, false).
p251_q(a,_) :- true.
p251_q(1.0,[]).
p251_q(1r3,Y).
p251_t(A,B) :- undefined_p251_x.
p251_t(A,B) :- p251_q(A,B), A is B + a.
p251(X,Y,E,C,L,Z) :- catch(findall(X-Y, p251_t(X,Y), L), E, true).
sodp_prog(251, exc, [X,Y,E,C,L,Z], p251(X,Y,E,C,L,Z), [p251_q/2,p251/6,p251_t/2]).

:- set_prolog_flag(optimise, true).
p252_q(c,c).
p252_q(a,_).
p252_q(1.0,"ab").
p252_q(1,a).
p252(f(f(A)),B) :- C = g(f(B),f("")), (B is C, p252_q(1,A)).
sodp_prog(252, random, [X,Y], p252(X,Y), [p252_q/2,p252/2]).

:- set_prolog_flag(optimise, true).
p253_q(g(a,b),[]).
p253_q(1.0,[x]).
p253_q(f(b),a).
p253(C,g(A,g(-0.0,""))) :- ((!, p253_q(B,B)), (fail, is_list(B))).
p253(B,[f(B),1.5]) :- C = g([[A,A,B],[2,-7r5,C|C]],17), ((p253_q(B,_), (p253_q(B,B) *-> B @> 1.0 ; p253_q(f(a),B))), call(',', p253_q(C,_), !)).
p253(c,C) :- (fail, compare(C, C, f(C))).
sodp_prog(253, random, [X,Y], p253(X,Y), [p253_q/2,p253/2]).

:- set_prolog_flag(optimise, false).
p254_q(_,a).
p254_q(X,b) :- nonvar(X).
p254_q(c,f(f(c))).
p254_q([x],f(f(c))).
p254([H|T],f(b),0) :- p254_q(a,_).
p254([a],_,1).
p254("ab",f(b),2) :- p254_q(a,_).
p254(h(_,_,d),_,3).
p254(f(X),b,4) :- !.
sodp_prog(254, index, [K,V,I,Z], p254(K,V,I), [p254_q/2,p254/3]).

:- set_prolog_flag(optimise, true).
p255(A,B,C) :- catch((nb_getval(p255_k2, A), b_getval(p255_k, B), nb_setval(p255_k2, C)), error(E,_), C = e(E)).
p255(x,y,z).
sodp_prog(255, global, [A,B,C], p255(A,B,C), [p255/3]).

:- set_prolog_flag(optimise, true).
p256_e(a,a,5).
p256_e(a,b,5).
p256_e(b,b,5).
:- table p256_t/2.
p256_t(X,X) :- p256_e(X,_,_).
p256_t(X,Y) :- p256_t(X,Z), p256_t(Z,Y).
p256(L) :- findall(X-Y, (p256_t(X,Y)), L0), sort(L0, L).
p256_c(X,Y) :- p256_t(X,b).
sodp_prog(256, tabled, [L,M], (p256(L), findall(X-Y, p256_c(X,Y), M0), sort(M0,M)), [p256_e/3,p256/1]).

:- set_prolog_flag(optimise, false).
p257_e(b,a,4).
p257_e(b,b,1).
:- table p257_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p257_t(X,Y,D) :- p257_e(X,Y,D).
p257_t(X,Y,D) :- p257_t(X,Z,D1), p257_e(Z,Y,D2), D is D1+D2.
p257(L) :- findall(X-Y-D, p257_t(X,Y,D), L0), msort(L0, L).
sodp_prog(257, tabled, [L], p257(L), [p257_e/3,p257/1]).

:- set_prolog_flag(optimise, false).
p258_e(a,a,4).
p258_e(b,b,5).
:- table p258_t/2.
p258_t(X,Y) :- p258_e(X,Y,_).
p258_t(X,Y) :- p258_e(X,Z,_), p258_t(Z,Y).
p258(L) :- findall(X-Y, (p258_t(X,Y)), L0), sort(L0, L).
p258_c(X,Y) :- p258_t(X,b).
sodp_prog(258, tabled, [L,M], (p258(L), findall(X-Y, p258_c(X,Y), M0), sort(M0,M)), [p258_e/3,p258/1]).

:- set_prolog_flag(optimise, false).
p259_q(a,_).
p259_q("ab",c).
p259_q([],_).
p259(C,C) :- B = g(f,g(-0.0,h(1,B,-0.0))), catch((ignore((\+ (p259_q(_,B))))), error(E,_), ((call((B = B)) *-> p259_q(A,A) ; p259_q(C,_)))).
sodp_prog(259, random, [X,Y], p259(X,Y), [p259_q/2,p259/2]).

:- set_prolog_flag(optimise, true).
p260(X,Y,C) :- A = 123456789012345678901234567890, A = f(h(B,123456789012345678901234567890,A)), Y = g([A,a|B],h(B,B,c)), A = b, !.
p260(X,Y,B) :- X = B.
p260(X,Y,A) :- X = "ab", X = C.
sodp_prog(260, head, [f(U),f,Z,U,W], p260(f(U),f,Z), [p260/3]).

:- set_prolog_flag(optimise, true).
p261_q(2,f(b)) :- fail.
p261_q(X,_) :- var(X).
p261_q(a,f(b)).
p261(f(f(2)),h(_,[A,123456789012345678901234567890],f(C))) :- B = [B,A,C|B], p261_q(B,C).
sodp_prog(261, random, [X,Y], p261(X,Y), [p261_q/2,p261/2]).

:- set_prolog_flag(optimise, false).
p262_q(2,1).
p262_q(f(a),f(a)).
p262_q(X,g(a,b)) :- nonvar(X).
p262('A b',h(f(C),h(C,123456789012345678901234567890,B),f(C))) :- (((C is 2, C = 0) ; (A = h(f(b),[C,-9223372036854775808|C],1), B \=@= b)), ((true, A =@= -1) ; !, once((true)))).
p262(C,a) :- (A is 2.5, p262_q(C,C)).
p262([17,A|C],C) :- C = 1.0, throw(ball(A)).
sodp_prog(262, random, [X,Y], p262(X,Y), [p262_q/2,p262/2]).

:- set_prolog_flag(optimise, true).
p263_q(b,123456789012345678901234567890).
p263_q(c,a) :- true.
p263_q(1.0,2) :- true.
p263_q([],"ab").
p263(B,A) :- B = g(f(123456789012345678901234567890),g([-1,""],-9223372036854775808)), (compare(A, C, f(-9223372036854775808)), C is 2).
sodp_prog(263, random, [X,Y], p263(X,Y), [p263_q/2,p263/2]).

:- set_prolog_flag(optimise, true).
p264_q(c,f(f(c))).
p264_q(b,[x]).
p264_q([],1r3) :- fail.
p264(A,A) :- catch((A = A), error(E,_), (integer(B))).
sodp_prog(264, random, [X,Y], p264(X,Y), [p264_q/2,p264/2]).

:- set_prolog_flag(optimise, false).
p265_q(f(a),Y).
p265_q(g(X,X),[]).
p265(B,B) :- (var(C), float(1) =< 3).
p265(A,A) :- (!, atomic(B)).
p265(A,C) :- B = 0, throw(ball(B)).
sodp_prog(265, random, [X,Y], p265(X,Y), [p265_q/2,p265/2]).

:- set_prolog_flag(optimise, false).
p266_q(g(a,b),g(a,b)).
p266_q(f(X),c) :- fail.
p266_q(a,_) :- !.
p266(1r3,A) :- (atomic(A) ; C = -1).
p266(B,B) :- (throw(ball(A)) -> \+ (call((p266_q(A,_), !))) ; catch((throw(ball(_))), error(E,_), (p266_q(C,_)))).
sodp_prog(266, random, [X,Y], p266(X,Y), [p266_q/2,p266/2]).

:- set_prolog_flag(optimise, true).
p267_q(g(a,b),_).
p267_q(X,f(f(c))) :- nonvar(X).
p267_q([X|_],g(a,b)).
p267(f(f(X)),f(X),0) :- p267_q(a,_).
p267(f(X),f(X),1).
p267(b,a,2).
p267([a],f(b),3).
p267(h(a,b,c),[a],4) :- p267_q(a,_).
sodp_prog(267, index, [K,V,I,Z], p267(f(a),1,I), [p267_q/2,p267/3]).

:- set_prolog_flag(optimise, true).
p268_q(f(a),g(a,b)).
p268_q(f(a),f(f(c))) :- true.
p268_q(1.0,Y) :- !.
p268_t(A,B) :- A = f(B), throw(A).
p268_t(A,B) :- A = 1, atom_codes(A, B).
p268(X,Y,E,C,L,Z) :- catch(\+ p268_t(X,Y), E, true).
sodp_prog(268, exc, [X,Y,E,C,L,Z], p268(X,Y,E,C,L,Z), [p268_q/2,p268/6,p268_t/2]).

:- set_prolog_flag(optimise, false).
p269(A,B,C) :- catch((b_getval(p269_k, A), nb_current(p269_k, B), ( nb_setval(p269_k2, f(C)), fail ; true ), nb_setval(p269_k, A)), error(E,_), C = e(E)).
p269(x,y,z).
sodp_prog(269, global, [A,B,C], p269(A,B,C), [p269/3]).

:- set_prolog_flag(optimise, false).
p270_q(X,"ab") :- nonvar(X).
p270_q(2,c) :- !.
p270_q(123456789012345678901234567890,c).
p270(A,B) :- B = a, catch(((ground(C) *-> B = [-1,g(1.0,a),g(B,0)] ; p270_q(B,B))), _, (once((!)))).
p270(-1,A) :- (p270_q(C,A), ((A = [], C = 2) -> (! ; !, !))).
p270([B,g(A,B),_],C) :- A = [-0.0,g([],h(A,123456789012345678901234567890,123456789012345678901234567890)),""], forall(p270_q(B,A), (compare(A, B, g(c,A)))).
sodp_prog(270, random, [X,Y], p270(X,Y), [p270_q/2,p270/2]).

:- set_prolog_flag(optimise, false).
p271_q("ab",123456789012345678901234567890).
p271_q([],1.0).
p271(A,f(1r3)) :- (p271_q(A,C), p271_q(A,C)).
p271(f(f(B)),C) :- (p271_q(A,C) -> ((A = g(f(2),f(2)) -> compare(A, A, [1.0,C])) -> call((!)))).
sodp_prog(271, random, [X,Y], p271(X,Y), [p271_q/2,p271/2]).

:- set_prolog_flag(optimise, true).
p272_q(_,f(b)) :- fail.
p272_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p272_q(a,X), _, writeq_x = writeq_x), throw(after).
p272_i(last,_,_,_,_).
p272(X,S,C,Ex,Z,L,B) :- catch((p272_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(272, cleanup, [X,S,C,Ex,Z,L,B], p272(X,S,C,Ex,Z,L,B), [p272_q/2,p272/7,p272_i/5]).

:- set_prolog_flag(optimise, true).
p273_e(a,a,4).
p273_e(b,a,5).
:- table p273_t/2 as subsumptive.
p273_t(X,Y) :- p273_e(X,Y,_).
p273_t(X,Y) :- p273_e(X,Z,_), p273_t(Z,Y).
p273(L,M) :- findall(x, p273_t(_,b), L), findall(Y, p273_t(a,Y), M0), sort(M0, M).
sodp_prog(273, tabled, [L,M], p273(L,M), [p273_e/3,p273/2]).

:- set_prolog_flag(optimise, false).
p274_q(b,g(a,b)).
p274_q(g(a,b),Y).
p274("ab",_,R), p274_q(X,_) => R = X.
?=>(p274(1,a,R), (R = H-T)).
p274([],_,R), X > 0 => (R = 1 ; R = 2).
sodp_prog(274, qssu, [Z,K,R,Z,W], p274(Z,K,R), [p274_q/2,p274/3]).

:- set_prolog_flag(optimise, false).
p275_q(f(X),2).
p275_q(2,_).
p275_q(f(b),[]).
p275_t(A,B) :- B is 1/0.
p275_t(A,B) :- p275_q(A,B), functor(A, B, 3).
p275(X,Y,E,C,L,Z) :- catch(findall(X-Y, p275_t(X,Y), L), E, true).
sodp_prog(275, exc, [X,Y,E,C,L,Z], p275(X,Y,E,C,L,Z), [p275_q/2,p275/6,p275_t/2]).

:- set_prolog_flag(optimise, false).
p276_e(b,a,1).
:- table p276_t(+,+,min).
p276_t(X,Y,D) :- p276_e(X,Y,D).
p276_t(X,Y,D) :- p276_t(X,Z,D1), p276_e(Z,Y,D2), D is D1+D2.
p276(L) :- findall(X-Y-D, p276_t(X,Y,D), L0), msort(L0, L).
sodp_prog(276, tabled, [L], p276(L), [p276_e/3,p276/1]).

:- set_prolog_flag(optimise, true).
p277_q(1.0,Y).
p277_q(2,f(a)) :- !.
p277_q(f(X),b) :- fail.
p277_q("ab",2).
p277(g(a,X),h(a,b,c),0) :- p277_q(a,_).
p277(1,[a],1).
p277(h(a,b,c),b,2) :- p277_q(a,_).
p277(f(a),1.0,3) :- !.
sodp_prog(277, index, [K,V,I,Z], p277(f(f(c)),V,I), [p277_q/2,p277/3]).

:- set_prolog_flag(optimise, false).
p278_q(2,g(a,b)).
p278_q(X,"ab") :- var(X).
p278_q(c,b) :- fail.
p278_q(_,f(a)).
p278(C,B) :- (rational(C), B is ((nan ** 1) ^ 1)).
p278(f(1),A) :- C = 'A b', (compare(C, C, [-9223372036854775808,c]) -> A = 1.0).
p278(B,g(h(1,f,C),h(-9223372036854775808,[],-7r5))) :- ((B is 0 -> C = g(h(123456789012345678901234567890,"ab",B),1.5) ; true), (A @=< [-0.0,f(A)] -> C @=< C ; p278_q(_,A))).
sodp_prog(278, random, [X,Y], p278(X,Y), [p278_q/2,p278/2]).

:- set_prolog_flag(optimise, true).
p279_q(f(X),Y) :- true.
p279_q([x],[x]).
p279(a,a,R), nonvar(X) => (R = 1 ; R = 2).
p279("ab",K,R), (X == a ; X == b) => R = yes.
p279(1,_,R), ! => true.
sodp_prog(279, ssu, [1,K,R,Z,W], p279(1,K,R), [p279_q/2,p279/3]).

:- set_prolog_flag(optimise, false).
p280_e(b,b,3).
p280_e(b,c,2).
p280_e(c,b,3).
:- table p280_t/2 as subsumptive.
p280_t(X,Y) :- p280_e(X,Y,_).
p280_t(X,Y) :- p280_e(X,Z,_), p280_t(Z,Y).
p280(L,M) :- findall(x, p280_t(_,b), L), findall(Y, p280_t(Y,Y), M0), sort(M0, M).
sodp_prog(280, tabled, [L,M], p280(L,M), [p280_e/3,p280/2]).

:- set_prolog_flag(optimise, false).
p281(0,A,B,R) :- R is cot(max(1,-(A))).
p281(1,A,B,R) :- R is sign(min(max(A,9223372036854775807),(2.5 rem A))).
p281(2,A,B,R) :- (B * B) =< abs(2), R is (succ_x(2) // 2.5).
p281(3,A,B,R) :- R is (A - (sqrt(nan) rem 100)).
sodp_prog(281, arith, [N,R], p281(N,2.5,0.0,R), [p281/4]).

:- set_prolog_flag(optimise, true).
p282_q(g(X,X),2).
p282_q(1r3,"ab") :- !.
p282_q(X,[]) :- var(X).
p282_q(2,c).
p282(f(A),1) :- ((catch((B = g(1.5,B)), E, (atomic(C))) -> (p282_q(B,C), p282_q(B,A))) *-> findall(A, ((B \=@= 'A b', !)), B) ; (findall(B, (B = c), C) ; !, (p282_q(C,A) -> float(B)))).
p282(f(f),B) :- \+ (A =@= C).
sodp_prog(282, random, [X,Y], p282(X,Y), [p282_q/2,p282/2]).

:- set_prolog_flag(optimise, true).
p283_e(a,b,1).
p283_e(a,c,2).
p283_e(c,c,3).
:- table p283_t(+,+,last).
p283_t(X,Y,D) :- p283_e(X,Y,D).
p283(L) :- findall(X-Y-D, p283_t(X,Y,D), L0), msort(L0, L).
sodp_prog(283, tabled, [L], p283(L), [p283_e/3,p283/1]).

:- set_prolog_flag(optimise, true).
p284_e(a,a,5).
p284_e(a,b,3).
:- table p284_t/2 as subsumptive.
p284_t(X,Y) :- p284_e(X,Y,_).
p284_t(X,Y) :- p284_e(X,Z,_), p284_t(Z,Y).
p284(L,M) :- findall(x, p284_t(_,_), L), findall(Y, p284_t(a,b), M0), sort(M0, M).
sodp_prog(284, tabled, [L,M], p284(L,M), [p284_e/3,p284/2]).

:- set_prolog_flag(optimise, false).
p285_q(g(a,b),[]).
p285_q(f(a),f(a)).
p285_q(f(f(c)),[]).
p285_q(b,c).
p285(A,f("")) :- C = "", ((p285_q(f(a),A) ; !, B = [f(b),C|A]), (p285_q(B,B), compare(A, A, f(C)))).
sodp_prog(285, random, [X,Y], p285(X,Y), [p285_q/2,p285/2]).

:- set_prolog_flag(optimise, false).
p286_q(f(b),f(a)).
p286_q(1.0,Y).
p286_q("ab",1).
p286_q(g(a,b),f(b)).
p286(C,A) :- (A \== 2 -> true ; fail).
p286(g(h(-9223372036854775808,-7r5,-1),h(-7r5,C,-9223372036854775808)),f([B,c|B])) :- (! ; p286_q(1,C)).
p286(B,A) :- \+ (A is [1]).
sodp_prog(286, random, [X,Y], p286(X,Y), [p286_q/2,p286/2]).

:- set_prolog_flag(optimise, true).
p287_q(X,1) :- var(X).
p287_q(X,2) :- nonvar(X).
p287_q(1,b) :- true.
p287_q([],2).
p287(C,B) :- C = b, \+ (A = h(C,f(C),h(b,A,C))).
sodp_prog(287, random, [X,Y], p287(X,Y), [p287_q/2,p287/2]).

:- set_prolog_flag(optimise, false).
p288(X,Y,[123456789012345678901234567890,f(g("ab",B))|C]) :- A = a, C is C, A = A, X = A.
p288(X,Y,g(g("",1r3),-0.0)) :- Y = c, A = f(h(A,C,C)), 0 =:= C.
sodp_prog(288, head, [f(-0.0),Y,Z,U,W], p288(f(-0.0),Y,Z), [p288/3]).

:- set_prolog_flag(optimise, false).
p289_q(123456789012345678901234567890,_).
p289_q(c,f(f(c))).
p289(C,[f(2)|A]) :- catch(((float(C) -> !)), error(E,_), ((A == f ; fail))).
sodp_prog(289, random, [X,Y], p289(X,Y), [p289_q/2,p289/2]).

:- set_prolog_flag(optimise, false).
p290_q(c,f(f(c))).
p290_q("ab",[x]).
p290_q(X,b) :- var(X).
p290_q(1r3,f(b)).
p290(C,f(C)) :- catch((call(p290_q, A, C)), error(E,_), (\+ (integer(C)))).
sodp_prog(290, random, [X,Y], p290(X,Y), [p290_q/2,p290/2]).

:- set_prolog_flag(optimise, true).
p291(X,Y,C) :- Y = g(f(123456789012345678901234567890),[B,B,-9223372036854775808]), C is integer([1]), A = c.
p291(X,Y,A) :- Y = f([]), !.
sodp_prog(291, head, [b,Y,Z,U,W], p291(b,Y,Z), [p291/3]).

:- set_prolog_flag(optimise, true).
p292_q(123456789012345678901234567890,[x]) :- true.
p292_q(1.0,2).
p292_q(g(X,X),1r3) :- true.
p292_q(1,c).
p292(-1,C) :- \+ (!).
p292(0,[[C,A,_|A],[],h(b,c,C)]) :- A = f(f), findall(C, (true), A).
p292(C,C) :- (findall(A, (A = B), C), (C = A ; !, p292_q(_,B))).
sodp_prog(292, random, [X,Y], p292(X,Y), [p292_q/2,p292/2]).

:- set_prolog_flag(optimise, true).
p293_q(1.0,[]).
p293_q(a,f(b)).
p293_q([x],"ab").
p293(g(a,X),f(b),0).
p293([a],g(X,b),1) :- !.
p293(f(f(X)),[H|T],2) :- !.
sodp_prog(293, index, [K,V,I,Z], p293(K,1,I), [p293_q/2,p293/3]).

:- set_prolog_flag(optimise, true).
p294_q(b,g(a,b)) :- !.
p294_q(f(X),[x]) :- fail.
p294(C,h(-0.0,C,f)) :- C = C, (p294_q(A,A), A = h(2,A,h(A,_,B))).
p294(B,-9223372036854775808) :- (throw(oops) -> \+ ((C is cot((3 rem -5)) ; A == f(h(C,A,b)))) ; ((p294_q(A,C), p294_q(B,_)) *-> (!, A \= h('A b',h(1.5,A,C),1r3)) ; (!, C = 0))).
p294(A,[B,g(17,1),A|C]) :- call((compound(B))).
sodp_prog(294, random, [X,Y], p294(X,Y), [p294_q/2,p294/2]).

:- set_prolog_flag(optimise, true).
p295_q(f(a),123456789012345678901234567890).
p295_q(c,"ab") :- true.
p295_q(f(X),1r3).
p295_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p295_q(_,X), !, throw(from_cleanup)), true.
p295_i(last,_,_,_,_).
p295(X,S,C,Ex,Z,L,B) :- catch((p295_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(295, cleanup, [X,S,C,Ex,Z,L,B], p295(X,S,C,Ex,Z,L,B), [p295_q/2,p295/7,p295_i/5]).

:- set_prolog_flag(optimise, false).
p296(0,A,B,R) :- R is A.
p296(1,A,B,R) :- ( R is sqrt(float(B)) -> true ; R = no ).
p296(2,A,B,R) :- catch(R is 7, error(E,C), R = caught(E,C)).
p296(3,A,B,R) :- R is (((7 * A) / (0 >> 2.5)) rem ((-5 << 10) ** 2)).
sodp_prog(296, arith, [N,R], p296(N,_,2,R), [p296/4]).

:- set_prolog_flag(optimise, true).
p297_q(f(X),123456789012345678901234567890) :- fail.
p297_q(f(a),Y).
p297_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p297_q(_,X), !, Z = bound), throw(after).
p297_i(last,_,_,_,_).
p297(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p297_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(297, cleanup, [X,S,C,Ex,Z,L,B], p297(X,S,C,Ex,Z,L,B), [p297_q/2,p297/7,p297_i/5]).

:- set_prolog_flag(optimise, false).
p298_q(f(X),f(a)).
p298_q(123456789012345678901234567890,g(a,b)).
p298(f(g(_,0)),A) :- \+ ((B = B -> A = "" ; !)).
sodp_prog(298, random, [X,Y], p298(X,Y), [p298_q/2,p298/2]).

:- set_prolog_flag(optimise, false).
p299_q(f(b),a).
p299_q(X,Y) :- nonvar(X).
p299_q([],[x]) :- !.
p299_t(A,B) :- msort(A, B).
p299_t(A,B) :- B = x, undefined_p299_x.
p299(X,Y,E,C,L,Z) :- catch(\+ p299_t(X,Y), E, true).
sodp_prog(299, exc, [X,Y,E,C,L,Z], p299(X,Y,E,C,L,Z), [p299_q/2,p299/6,p299_t/2]).

:- set_prolog_flag(optimise, true).
p300_q(b,b).
p300_q(g(a,b),1r3).
p300("ab",a,R), X = Y => R = X.
p300(g(X,X),Z,R), X = Y => R = X.
p300([],_,R), p300_q(X,_) => R = X.
sodp_prog(300, ssu, [Z,K,R,Z,W], p300(Z,K,R), [p300_q/2,p300/3]).

:- set_prolog_flag(optimise, false).
p301_q(1.0,g(a,b)).
p301_q(c,f(a)) :- !.
p301(B,A) :- ((p301_q(a,B), compare(B, B, B)), call((p301_q(B,A)))).
p301(f(h(A,17,A)),a) :- p301_q(C,A).
sodp_prog(301, random, [X,Y], p301(X,Y), [p301_q/2,p301/2]).

:- set_prolog_flag(optimise, false).
p302_q(f(X),f(f(c))).
p302_q(c,a).
p302_q(g(X,X),f(a)) :- nonvar(X).
p302_q(a,b).
p302(h(h(B,1,-9223372036854775808),h(1r3,-1,A),[]),A) :- A = B, (catch((p302_q(C,A)), ball(E), (findall(A, (p302_q(a,B)), L))), findall(C, (\+ (atomic(B))), C)).
p302(B,f(2)) :- (compare(B, C, [123456789012345678901234567890]) -> true).
sodp_prog(302, random, [X,Y], p302(X,Y), [p302_q/2,p302/2]).

:- set_prolog_flag(optimise, false).
p303_q(f(X),Y) :- !.
p303_q(g(X,X),f(a)) :- true.
p303_q("ab",_).
p303_q(123456789012345678901234567890,_).
p303_q(c,g(a,b)).
p303(1,1,0) :- !.
p303(X,b,1).
p303(f(f(X)),1r3,2).
p303(h(_,_,d),X,3) :- p303_q(a,_).
p303(1,_,4) :- !.
sodp_prog(303, index, [K,V,I,Z], p303(K,V,I), [p303_q/2,p303/3]).

:- set_prolog_flag(optimise, false).
p304_q(b,123456789012345678901234567890).
p304_q([X|_],Y) :- nonvar(X).
p304_q(2,g(a,b)).
p304_q([X|_],Y) :- fail.
p304(1.0,B) :- C = g(h(g(C,1),f(B),f(A)),h(h(2,A,B),A,h(B,123456789012345678901234567890,""))), (A is B ; !, !).
p304(A,-7r5) :- ((A = 17 -> atomic(B) ; !) *-> call((compare(C, A, 1.5))) ; (compare(C, A, 1) ; !, C =@= g(h(C,a,B),[-9223372036854775808,C,2]))).
p304(B,B) :- A = f(f(g(1r3,C))), (((C = [1] ; !, p304_q(f(a),A)) -> (C == g(B,A), B is gcd((random_float_x - B),2)) ; (atom(B) ; C is nan)) ; !, (catch((A = f(C)), ball(E), (B = "ab")) ; !, (p304_q(f(a),_) -> p304_q(a,_) ; (7 /\ B) >= (-5 xor 7)))).
sodp_prog(304, random, [X,Y], p304(X,Y), [p304_q/2,p304/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p305_d/1.
p305_d(0).
p305_d(1).
p305_d(2).
p305(X,M) :- p305_d(X), ignore(retract(p305_d(3))), findall(Y, p305_d(Y), M).
sodp_prog(305, luv, [L,M], p305(L,M), [p305/2]).

:- set_prolog_flag(optimise, false).
p306_q(1r3,g(a,b)) :- fail.
p306_q(1,f(b)).
p306(g(X,Y),a,R), X > 0 => (R = 1 ; R = 2).
p306(1,Z,R), integer(X) => fail.
sodp_prog(306, ssu, [[],K,R,Z,W], p306([],K,R), [p306_q/2,p306/3]).

:- set_prolog_flag(optimise, false).
p307(0,A,B,R) :- R is A, R == R, T is R.
p307(1,A,B,R) :- R is sqrt(max_tagged_integer).
p307(2,A,B,R) :- R is (A div sign(max(7,100))).
p307(3,A,B,R) :- R is B.
sodp_prog(307, arith, [N,R], p307(N,a,0.0,R), [p307/4]).

:- set_prolog_flag(optimise, false).
p308_q(f(f(c)),f(b)).
p308_q(a,[]).
p308(_,a,R) => !, R = c.
p308(b,Z,R), nonvar(X) => throw(ball(X)).
sodp_prog(308, ssu, [Z,K,R,Z,W], p308(Z,K,R), [p308_q/2,p308/3]).

:- set_prolog_flag(optimise, true).
p309(X,Y,C) :- X = g(a,f(1.0)), A = h(f(1),g("",0),""), A = 1.5.
p309(X,Y,B) :- A = A.
sodp_prog(309, head, [f(f('A b')),f([-0.0,2]),Z,U,W], p309(f(f('A b')),f([-0.0,2]),Z), [p309/3]).

:- set_prolog_flag(optimise, true).
p310_q(1.0,g(a,b)).
p310_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, X = 1, writeq_x = writeq_x), X > 1.
p310_i(last,_,_,_,_).
p310(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p310_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(310, cleanup, [X,S,C,Ex,Z,L,B], p310(X,S,C,Ex,Z,L,B), [p310_q/2,p310/7,p310_i/5]).

:- set_prolog_flag(optimise, false).
p311(0,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
p311(1,A,B,R) :- B =:= integer((-5 - 7)), R is ((max(7,inf) /\ 100) / B).
sodp_prog(311, arith, [N,R], p311(N,3,2,R), [p311/4]).

:- set_prolog_flag(optimise, true).
p312(0,A,B,R) :- R is 3.
p312(1,A,B,R) :- R is ((2.5 div gcd(1,7)) xor ((3 + 0) + (3 ^ 3))).
sodp_prog(312, arith, [N,R], p312(N,_,2,R), [p312/4]).

:- set_prolog_flag(optimise, true).
p313_q(123456789012345678901234567890,f(b)).
p313_q(c,b) :- !.
p313(A,C) :- A = f(h(f(B),B,[b,[],-1])), p313_q(C,A).
sodp_prog(313, random, [X,Y], p313(X,Y), [p313_q/2,p313/2]).

:- set_prolog_flag(optimise, true).
p314_q([],1r3) :- !.
p314_q(123456789012345678901234567890,1r3).
p314_q(1r3,f(f(c))).
p314(B,C) :- call(((p314_q(a,C), p314_q(A,B)))).
sodp_prog(314, random, [X,Y], p314(X,Y), [p314_q/2,p314/2]).

:- set_prolog_flag(optimise, false).
p315_q(X,[]) :- nonvar(X).
p315_q(f(a),f(b)).
p315_q(2,[x]).
p315_q([X|_],1.0) :- var(X).
p315(h("",A,f(C)),C) :- throw(C).
p315(a,f(0)) :- A = g(c,g(h(B,B,_),f(C))), p315_q(C,_).
sodp_prog(315, random, [X,Y], p315(X,Y), [p315_q/2,p315/2]).

:- set_prolog_flag(optimise, false).
p316_q(2,2).
p316_q(123456789012345678901234567890,[x]) :- true.
p316_q(f(f(c)),a).
p316_q(X,Y) :- nonvar(X).
p316(f("ab"),C) :- A = g(h(1.0,[-1,-0.0,A],B),"ab"), (((compare(B, C, g(C,C)) -> p316_q(_,_) ; true) -> catch((C is (truncate(1) * (C // 100))), _, (!))) ; !, ((B \= f(B) -> p316_q(f(a),B) ; C = [B]), (fail ; !, fail))).
p316(h(B,[C|A],[1.0,C,[]|A]),g([c|B],f(17))) :- A = [h(f(A),B,-9223372036854775808)|B], ((p316_q(C,A) ; (A is A ; p316_q(_,C))), (findall(A, (B = [1r3]), C) ; !, (fail, B = C))).
sodp_prog(316, random, [X,Y], p316(X,Y), [p316_q/2,p316/2]).

:- set_prolog_flag(optimise, false).
p317_q(f(X),f(b)).
p317_q(f(b),f(f(c))) :- fail.
p317_q(f(X),1.0) :- true.
p317_q(123456789012345678901234567890,2).
p317(A,C) :- (((p317_q(C,C), p317_q(1,C)) *-> p317_q(A,C) ; (! *-> C = [[C],A|B] ; C = B)) ; !, ((compare(B, B, g(2,c)) -> ! ; !), (compare(A, B, A), p317_q(A,B)))).
p317(f([]),f(f(-7r5))) :- B = [h(A,g(A,-7r5),f(A)),f(g(A,B))|B], ((A is C, p317_q(_,C)) -> \+ ((100000000000000000000 // B) > C) ; p317_q(A,C)).
sodp_prog(317, random, [X,Y], p317(X,Y), [p317_q/2,p317/2]).

:- set_prolog_flag(optimise, false).
p318(0,A,B,R) :- R is (A * (2.5 << 2)).
p318(1,A,B,R) :- (sqrt(3) ** 1) < 7, R is 2.
p318(2,A,B,R) :- ( R is a -> true ; R = no ).
sodp_prog(318, arith, [N,R], p318(N,1r3,-1,R), [p318/4]).

:- set_prolog_flag(optimise, false).
p319_q(f(X),g(a,b)).
p319_q("ab",a).
p319_q(c,f(a)).
p319(f(X),X,0).
p319(f(f(X)),X,1).
p319(f(b),f(a),2).
p319([a],[a],3) :- true.
p319(f(a),123456789012345678901234567890,4) :- p319_q(a,_).
sodp_prog(319, index, [K,V,I,Z], p319(K,1,I), [p319_q/2,p319/3]).

:- set_prolog_flag(optimise, false).
p320_q(f(X),f(f(c))).
p320_q(f(a),1.0).
p320_q(b,g(a,b)).
p320_q(X,[]) :- var(X).
p320_q(a,1.0).
p320(f(X),h(a,b,c),0) :- !.
p320([H|T],f(a),1) :- true.
p320(g(a,X),[a],2).
sodp_prog(320, index, [K,V,I,Z], p320(K,V,I), [p320_q/2,p320/3]).

:- set_prolog_flag(optimise, true).
p321_q(X,[]) :- nonvar(X).
p321_q(1.0,1r3).
p321(_,a,R), atom(X) => fail.
p321(g(X,X),a,R), integer(X) => R = f(X,Y).
sodp_prog(321, ssu, [b,K,R,Z,W], p321(b,K,R), [p321_q/2,p321/3]).

:- set_prolog_flag(optimise, false).
p322_q([],123456789012345678901234567890).
p322_q("ab",[x]) :- !.
p322_q(_,f(a)).
p322_q(g(a,b),f(f(c))).
p322(f(123456789012345678901234567890),g(g(-1,f),1.0)) :- ((catch(((B * 7) =< gcd(-5,100)), error(E,_), (p322_q(C,A))) -> (p322_q(A,A) -> ! ; A = g(B,C))), ((p322_q(1,C) ; B is -5) ; !, (p322_q(1,A) -> fail))).
p322(f([A,B,123456789012345678901234567890]),B) :- ((B = c, A = g(g(B,C),h(1.0,A,A))) ; (!, p322_q(f(a),A))).
sodp_prog(322, random, [X,Y], p322(X,Y), [p322_q/2,p322/2]).

:- set_prolog_flag(optimise, true).
p323_t(X,Y) :- X = f(X).
p323(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, error), ( catch(p323_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(323, flags, [R,E], p323(R,E), [p323/2,p323_t/2]).

:- set_prolog_flag(optimise, false).
p324_q([x],a) :- true.
p324_q(f(b),f(b)) :- true.
p324_q(2,[x]) :- !.
p324(A,g(17,"ab")) :- \+ (((p324_q(1,B) -> A is 1), \+ (compare(A, C, 'A b')))).
p324([f("ab"),[1.0,A,A],-0.0|B],g(B,1)) :- A = 17, ((C @> -9223372036854775808 *-> true ; A = A) ; (p324_q(f(a),B) -> C @> h(g(B,1r3),"",[C,A]) ; p324_q(_,B))).
p324(A,[f([]),1.5]) :- p324_q(C,C).
sodp_prog(324, random, [X,Y], p324(X,Y), [p324_q/2,p324/2]).

:- set_prolog_flag(optimise, true).
p325(0,A,B,R) :- R is (integer((B /\ 1)) / B), R == R, T is R.
p325(1,A,B,R) :- R is (succ_x(0) /\ (max_tagged_integer * (2.5 ^ 0))).
p325(2,A,B,R) :- C = max(-5,A), D is C + 1, R is (((100 / 2.5) ** -1) - 3), R2 = D.
p325(3,A,B,R) :- ( R is (3 rem (2.5 rem 1)) -> true ; R = no ).
sodp_prog(325, arith, [N,R], p325(N,3,5,R), [p325/4]).

:- set_prolog_flag(optimise, true).
p326_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p326_w(_) :- shift(end).
p326_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p326_h(K, O) ; Out = [B|O], p326_h(K, O) ).
p326(O,Os,E,B) :- p326_h(p326_w([1,2,3]), O).
sodp_prog(326, shift, [O,Os,E,B], p326(O,Os,E,B), [p326/4,p326_w/1,p326_h/2]).

:- set_prolog_flag(optimise, false).
p327_q(_,b).
p327_q(f(a),f(b)) :- !.
p327([f(C),[C],g(-1,A)],B) :- B = g(["ab",'A b'|B],B), (integer(A), C = 17).
p327(B,[C,h(-0.0,f,C)|B]) :- ((atom(B), true) ; !, call((A @< g([B,A],f(17))))).
sodp_prog(327, random, [X,Y], p327(X,Y), [p327_q/2,p327/2]).

:- set_prolog_flag(optimise, true).
p328_q(g(X,X),1.0).
p328_q(g(X,X),f(f(c))).
p328(C,[B,[B,b,""]]) :- ((C = A ; A @< [C]), forall(p328_q(B,B), (p328_q(f(a),A)))).
sodp_prog(328, random, [X,Y], p328(X,Y), [p328_q/2,p328/2]).

:- set_prolog_flag(optimise, true).
p329_q(_,2).
p329_q(f(b),f(b)).
p329_q(c,Y).
p329(A,A) :- (((C is (-5 - (100 * -5)), A is 2.5) ; (fail -> (B xor 100000000000000000000) < \(2) ; p329_q(f(a),C))) -> (p329_q(B,C), (A @=< A ; !, nonvar(A))) ; ((true, B == g(B,h(-0.0,123456789012345678901234567890,A))), (B = g([b],f(2)), C = ['A b',h(B,A,C),123456789012345678901234567890]))).
sodp_prog(329, random, [X,Y], p329(X,Y), [p329_q/2,p329/2]).
