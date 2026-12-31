% ORIGINAL: generated programs of test_s13oddprog_2_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, true).
p330_q(b,1r3).
p330_q(g(X,X),[]).
p330_q(b,1.0).
p330_t(A,B) :- assertz(atom_length(x,y)).
p330_t(A,B) :- p330_q(A,B), length(A, a).
p330(X,Y,E,C,L,Z) :- catch(catch(p330_t(X,Y), error(E,_), throw(again(x))), again(Z), true).
sodp_prog(330, exc, [X,Y,E,C,L,Z], p330(X,Y,E,C,L,Z), [p330_q/2,p330/6,p330_t/2]).

:- set_prolog_flag(optimise, false).
p331_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p331_w(_) :- shift(end).
p331_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p331_h(K, O) ; Out = [B|O], p331_h(K, O) ).
p331(O,Os,E,B) :- (p331_h(p331_w([2,1]), O), !).
sodp_prog(331, shift, [O,Os,E,B], p331(O,Os,E,B), [p331/4,p331_w/1,p331_h/2]).

:- set_prolog_flag(optimise, true).
p332_e(a,c,1).
p332_e(b,a,2).
p332_e(c,a,2).
:- table p332_t/1, p332_u/1.
p332_t(X) :- p332_e(X,Y,_), tnot(p332_t(Y)).
p332_u(X) :- member(X,[a,b]), tnot(p332_u(X)).
p332(X,T) :- member(X,[a,b,c,d]), call_delays(p332_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(332, tabled, [X,T], p332(X,T), [p332_e/3,p332/2]).

:- set_prolog_flag(optimise, false).
p333_q(1.0,b).
p333_q(1,g(a,b)) :- true.
p333_q(g(a,b),f(b)).
p333([["",C,'A b'|B],f],A) :- B = ["ab",0,f(_)], findall(A, (true), C).
sodp_prog(333, random, [X,Y], p333(X,Y), [p333_q/2,p333/2]).

:- set_prolog_flag(optimise, false).
p334_q([x],f(a)).
p334_q("ab",2).
p334_q(f(a),Y).
p334_q(X,f(a)) :- nonvar(X).
p334(B,h(B,h(C,a,C),g(B,A))) :- B = -1, findall(A, ((gcd(inf,A) >= sign(B) -> p334_q(a,C) ; p334_q(A,C))), C).
sodp_prog(334, random, [X,Y], p334(X,Y), [p334_q/2,p334/2]).

:- set_prolog_flag(optimise, false).
p335_q(a,f(f(c))).
p335_q(_,1.0) :- true.
p335_q(X,f(a)) :- var(X).
p335_q(f(f(c)),_).
p335(a,B) :- ((! ; !, p335_q(A,A)), (C = f(B) -> p335_q(a,C))).
p335(B,B) :- B = c, ((throw(ball(_)), \+ (true)), forall(p335_q(A,C), ((B =\= 2.5 ; p335_q(B,A))))).
sodp_prog(335, random, [X,Y], p335(X,Y), [p335_q/2,p335/2]).

:- set_prolog_flag(optimise, false).
p336_q(f(a),[x]).
p336_q(a,a).
p336_q(X,g(a,b)) :- var(X).
p336(f(C),A) :- p336_q(C,B).
p336(B,a) :- B = g([[a,a|B]],B), (is_list(A) ; !, p336_q(B,B)).
sodp_prog(336, random, [X,Y], p336(X,Y), [p336_q/2,p336/2]).

:- set_prolog_flag(optimise, false).
p337(0,A,B,R) :- 1 =< ((1 >> 2.5) mod (7 << 3)), R is (msb(3) xor ((A + a) rem -(A))).
p337(1,A,B,R) :- R is 0, R == R, T is R.
p337(2,A,B,R) :- ( R is float((B ^ -1)) -> true ; R = no ).
sodp_prog(337, arith, [N,R], p337(N,2.5,-1,R), [p337/4]).

:- set_prolog_flag(optimise, true).
p338_q(g(X,X),1).
p338_q([],123456789012345678901234567890).
p338_q(f(f(c)),a).
p338(B,-7r5) :- C = _, ((! ; C = g([B|C],[123456789012345678901234567890|B])), p338_q(A,_)).
sodp_prog(338, random, [X,Y], p338(X,Y), [p338_q/2,p338/2]).

:- set_prolog_flag(optimise, true).
p339_q(123456789012345678901234567890,f(a)) :- fail.
p339_q(1.0,[x]).
p339("",B) :- ((call(;, p339_q(A,_), true) -> (compound(A) ; p339_q(C,_))) *-> (call(p339_q, C, B) -> (string(B) -> p339_q(_,B))) ; (\+ (B = h(C,f(B),[B,C])), (C = 0 ; !, A = g(f(B),g(A,B))))).
sodp_prog(339, random, [X,Y], p339(X,Y), [p339_q/2,p339/2]).

:- set_prolog_flag(optimise, false).
p340_q([],"ab").
p340_q(1r3,1r3).
p340(A,g(f(1.0),f(0))) :- throw(oops).
p340(c,B) :- B = -9223372036854775808, p340_q(B,B).
p340(1.5,g([],A)) :- p340_q(B,A).
sodp_prog(340, random, [X,Y], p340(X,Y), [p340_q/2,p340/2]).

:- set_prolog_flag(optimise, false).
p341_q(123456789012345678901234567890,"ab").
p341_q(f(f(c)),2).
p341_q(f(f(c)),1).
p341_t(A,B) :- undefined_p341_x.
p341_t(A,B) :- B = x, succ(A, 0).
p341(X,Y,E,C,L,Z) :- catch(catch(p341_t(X,Y), f(E,_,_), throw(again(x))), again(Z), true).
sodp_prog(341, exc, [X,Y,E,C,L,Z], p341(X,Y,E,C,L,Z), [p341_q/2,p341/6,p341_t/2]).

:- set_prolog_flag(optimise, false).
p342_q([],f(b)) :- !.
p342_q(g(X,X),b).
p342_q(f(X),[]).
p342_t(A,B) :- undefined_p342_x.
p342_t(A,B) :- B = x, A = f(B), throw(A).
p342(X,Y,E,C,L,Z) :- catch(findall(X-Y, p342_t(X,Y), L), E, true).
sodp_prog(342, exc, [X,Y,E,C,L,Z], p342(X,Y,E,C,L,Z), [p342_q/2,p342/6,p342_t/2]).

:- set_prolog_flag(optimise, true).
p343_q(1.0,Y).
p343_q(g(a,b),1.0).
p343_q(X,a) :- var(X).
p343(f(a),[H|T],0) :- true.
p343([H|T],g(X,b),1) :- p343_q(a,_).
p343(1r3,f(a),2) :- true.
p343(g(X,b),a,3).
sodp_prog(343, index, [K,V,I,Z], p343(b,V,I), [p343_q/2,p343/3]).

:- set_prolog_flag(optimise, true).
p344_e(a,a,5).
p344_e(a,b,4).
p344_e(b,b,4).
:- table p344_t/2.
p344_t(X,Y) :- p344_e(X,Y,_).
p344_t(X,Y) :- p344_t(X,Z), p344_t(Z,Y).
p344(L) :- findall(X-Y, (p344_t(X,Y)), L0), sort(L0, L).
p344_c(X,Y) :- p344_t(a,Y).
sodp_prog(344, tabled, [L,M], (p344(L), findall(X-Y, p344_c(X,Y), M0), sort(M0,M)), [p344_e/3,p344/1]).

:- set_prolog_flag(optimise, false).
:- dynamic p345_d/1.
p345_d(0).
p345_d(1).
p345_w(0) :- !.
p345_w(N) :- ( p345_d(_), assertz(p345_d(9)), fail ; true ), M is N - 1, p345_w(M).
p345(L,M) :- p345_w(2), findall(Y, p345_d(Y), L), M = x.
sodp_prog(345, luv, [L,M], p345(L,M), [p345/2]).

:- set_prolog_flag(optimise, true).
p346_q(f(a),1r3).
p346_q(g(a,b),Y) :- true.
p346(C,f(f(_))) :- (\+ (catch((true), E, (compound(B)))), ((true *-> p346_q(B,B) ; !) ; (!, A @< g(b,[B,A,A|C])))).
p346(B,[B]) :- call((is_list(A))).
p346(17,C) :- findall(B, ((catch((fail), E, (p346_q(1,C))) -> (B = 1.0, p346_q(_,C)) ; (p346_q(A,_), atomic(B)))), L).
sodp_prog(346, random, [X,Y], p346(X,Y), [p346_q/2,p346/2]).

:- set_prolog_flag(optimise, true).
p347_q([x],[]).
p347_q(b,[]) :- true.
p347_q([x],f(a)).
p347_q([],Y).
p347(C,B) :- \+ (!).
p347(C,[f(B),h(B,1.5,1),f(A)]) :- (catch((number(B)), E, (A \= C)) ; (C @< g(f(B),g(A,123456789012345678901234567890)) *-> A = h(h(c,-7r5,A),[C],C) ; !)).
p347(A,B) :- (((A = h(123456789012345678901234567890,[B,-0.0,1.5|B],b), p347_q(C,B)) ; !, (callable(C), fail)), (\+ (B = "ab"), (C = A -> B = C ; p347_q(B,C)))).
sodp_prog(347, random, [X,Y], p347(X,Y), [p347_q/2,p347/2]).

:- set_prolog_flag(optimise, false).
p348_q(a,[x]) :- fail.
p348_q("ab",[]).
p348_q(1,f(a)).
p348_q(g(X,X),"ab").
p348(g("ab",b),B) :- throw(oops).
sodp_prog(348, random, [X,Y], p348(X,Y), [p348_q/2,p348/2]).

:- set_prolog_flag(optimise, false).
p349_q(1,f(f(c))).
p349_q(1.0,_).
p349_q(1r3,[]).
p349_q(_,1).
p349(f(f(X)),f(f(X)),0).
p349("ab",h(_,_,d),1).
p349([a,b|T],"ab",2).
p349(f(b),f(b),3).
p349(b,1,4).
sodp_prog(349, index, [K,V,I,Z], p349(b,1,I), [p349_q/2,p349/3]).

:- set_prolog_flag(optimise, true).
p350_q(123456789012345678901234567890,[]).
p350_q(_,2).
p350_q(g(X,X),[x]).
p350_q(g(X,X),a) :- !.
p350(c,B) :- C = g(h([B,C,B|B],f,B),[-1,h(f,[],A)|A]), call((((p350_q(A,B), !), (p350_q(f(a),A) ; !, p350_q(A,_))))).
p350(C,"") :- A = f(-0.0), (! -> A is (float(7) div 2) ; B @=< f).
sodp_prog(350, random, [X,Y], p350(X,Y), [p350_q/2,p350/2]).

:- set_prolog_flag(optimise, false).
p351_q(g(a,b),[x]).
p351_q(g(X,X),123456789012345678901234567890) :- fail.
p351_q(X,c) :- nonvar(X).
p351_t(A,B) :- number_codes(A, "3x").
p351_t(A,B) :- A = 1, throw(f(A,B,_)).
p351(X,Y,E,C,L,Z) :- catch(p351_t(X,Y), nomatch, true).
sodp_prog(351, exc, [X,Y,E,C,L,Z], p351(X,Y,E,C,L,Z), [p351_q/2,p351/6,p351_t/2]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, atom).
p352("ab", X) :- X = "cd".
p352(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(352, flags, [A,B], p352(A,B), [p352/2]).

:- set_prolog_flag(optimise, true).
p353(X,Y,A) :- A = C, callable(B), X = -7r5, Y = B.
p353(X,Y,B) :- Y = C.
sodp_prog(353, head, [f(U),f([-0.0]),Z,U,W], p353(f(U),f([-0.0]),Z), [p353/3]).

:- set_prolog_flag(optimise, true).
p354_q(_,1.0).
p354_q("ab",_).
p354_q(_,f(a)).
p354_q(123456789012345678901234567890,2).
p354(B,C) :- throw(ball(_)).
p354(A,A) :- call((C = [f(c)|C])).
p354(C,B) :- p354_q(C,_).
sodp_prog(354, random, [X,Y], p354(X,Y), [p354_q/2,p354/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p355_d/1.
p355_d(0).
p355(X,M) :- p355_d(X), ignore(retract(p355_d(3))), findall(Y, p355_d(Y), M).
sodp_prog(355, luv, [L,M], p355(L,M), [p355/2]).

:- set_prolog_flag(optimise, false).
p356_q(123456789012345678901234567890,f(b)).
p356_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), fail, Z = bound), true.
p356_i(last,_,_,_,_).
p356(X,S,C,Ex,Z,L,B) :- catch(once(p356_i(X,S,C,Ex,Z)), B, true).
sodp_prog(356, cleanup, [X,S,C,Ex,Z,L,B], p356(X,S,C,Ex,Z,L,B), [p356_q/2,p356/7,p356_i/5]).

:- set_prolog_flag(optimise, false).
p357_q(1,Y).
p357_q(f(a),f(f(c))).
p357_q(X,[]) :- nonvar(X).
p357(h(f,1,f(A)),B) :- B = B, throw(A).
sodp_prog(357, random, [X,Y], p357(X,Y), [p357_q/2,p357/2]).

:- set_prolog_flag(optimise, true).
p358_q(1,c) :- !.
p358_q(X,g(a,b)) :- var(X).
p358_q([],2) :- true.
p358(a,C) :- ((call((C = g(f(A),g(123456789012345678901234567890,0)))), (C @> A -> string(B))), ((p358_q(C,A), B = h("",c,f(C))) ; !, (compare(B, B, C) -> p358_q(C,_)))).
p358(C,B) :- ((! -> A \= A ; C = -7r5), \+ (B = f(h(A,f,a)))).
sodp_prog(358, random, [X,Y], p358(X,Y), [p358_q/2,p358/2]).

:- set_prolog_flag(optimise, false).
p359_q(2,f(f(c))).
p359_q(f(a),a).
p359_q(f(b),[x]).
p359(B,C) :- p359_q(C,C).
sodp_prog(359, random, [X,Y], p359(X,Y), [p359_q/2,p359/2]).

:- set_prolog_flag(optimise, true).
p360_e(a,b,4).
p360_e(c,b,2).
p360_e(c,c,2).
:- table p360_t(+,+,last).
p360_t(X,Y,D) :- p360_e(X,Y,D).
p360(L) :- findall(X-Y-D, p360_t(X,Y,D), L0), msort(L0, L).
sodp_prog(360, tabled, [L], p360(L), [p360_e/3,p360/1]).

:- set_prolog_flag(optimise, false).
p361_q(2,a).
p361_q(1,f(a)).
p361_q(f(a),g(a,b)) :- fail.
p361_q([],1r3).
p361(C,f(f)) :- ((once((true)), (B = 'A b', compare(B, B, f("")))) ; call((fail ; !, p361_q(B,A)))).
p361(f(g(-9223372036854775808,B)),C) :- p361_q(C,_).
p361(f(h(C,"",C)),B) :- ((C = 'A b' -> p361_q(B,_) ; p361_q(_,B)), call((true))).
sodp_prog(361, random, [X,Y], p361(X,Y), [p361_q/2,p361/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p362_d/1.
p362_d(0).
p362_d(1).
p362(L,M) :- findall(X, (p362_d(X), retract(p362_d(X)), ignore(retract(p362_d(3)))), L), findall(Y, p362_d(Y), M).
sodp_prog(362, luv, [L,M], p362(L,M), [p362/2]).

:- set_prolog_flag(optimise, true).
p363_q(X,Y) :- var(X).
p363_q(1,[]).
p363_q(X,c) :- nonvar(X).
p363(C,C) :- A = h(g(f(f),B),B,a), p363_q(A,C).
p363(A,1.0) :- (p363_q(A,B) -> ((A @> f(a) ; !, true) ; findall(B, (p363_q(A,C)), L)) ; (catch((B = [1,g(B,1r3),g(C,C)]), ball(E), (atomic(A))) ; ignore((C = c)))).
sodp_prog(363, random, [X,Y], p363(X,Y), [p363_q/2,p363/2]).

:- set_prolog_flag(optimise, false).
p364_q(f(f(c)),f(f(c))).
p364_q([],1).
p364(A,C) :- B = 1.0, \+ (compare(B, A, C)).
p364(B,f(f(C))) :- (\+ ((! ; fail)), ((nonvar(B), p364_q(f(a),B)), call((nonvar(C))))).
p364(A,B) :- call((!)).
sodp_prog(364, random, [X,Y], p364(X,Y), [p364_q/2,p364/2]).

:- set_prolog_flag(optimise, true).
p365_q(c,_).
p365_q(f(b),g(a,b)).
p365_q(a,g(a,b)).
p365_q(a,Y) :- true.
p365(C,C) :- C = b, ((p365_q(a,B), compare(C, A, f(1.5))) *-> (G1 = (p365_q(C,B), !), call(G1)) ; (! ; fail)).
p365(h(g(C,'A b'),'A b',h(0,B,-9223372036854775808)),f(1)) :- ((call((p365_q(A,A))), (fail -> p365_q(1,A) ; (2.5 div random_float_x) < sqrt(A))) *-> ((p365_q(f(a),B), B = f(A)), p365_q(A,A)) ; ((B =@= A ; !), (true -> fail))).
sodp_prog(365, random, [X,Y], p365(X,Y), [p365_q/2,p365/2]).

:- set_prolog_flag(optimise, false).
p366_e(a,b,4).
p366_e(a,c,4).
p366_e(a,d,5).
p366_e(b,b,1).
p366_e(d,c,2).
:- table p366_t/2 as subsumptive.
p366_t(X,Y) :- p366_e(X,Y,_).
p366_t(X,Y) :- p366_e(X,Z,_), p366_t(Z,Y).
p366(L,M) :- findall(x, p366_t(a,_), L), findall(Y, p366_t(b,Y), M0), sort(M0, M).
sodp_prog(366, tabled, [L,M], p366(L,M), [p366_e/3,p366/2]).

:- set_prolog_flag(optimise, false).
p367_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p367_w(_) :- true.
p367_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p367_h(K, O) ; Out = [B|O], p367_h(K, O) ).
p367(O,Os,E,B) :- findall(x, p367_h(p367_w([1,2,3]), O), Os).
sodp_prog(367, shift, [O,Os,E,B], p367(O,Os,E,B), [p367/4,p367_w/1,p367_h/2]).

:- set_prolog_flag(optimise, false).
p368_q(c,2).
p368_q(1.0,"ab") :- fail.
p368_q(123456789012345678901234567890,1r3).
p368_q(f(b),_) :- fail.
p368(B,A) :- (p368_q(B,C) -> throw(ball(C)) ; (G2 = (p368_q(A,A), !), call(G2))).
p368(g(g(1r3,A),-7r5),C) :- A = C, p368_q(C,B).
p368(f(g(B,A)),A) :- (((B = h(f(B),'A b',1.5) ; p368_q(B,C)) ; call((fail ; !, p368_q(A,C)))) *-> ((C is (a // sign(100)) ; !, p368_q(C,B)) -> catch((p368_q(B,C)), error(E,_), (true))) ; catch((catch((C is C), ball(E), (C = [c,f(A),f(B)]))), error(E,_), ((compare(C, C, [B,-0.0]), C = B)))).
sodp_prog(368, random, [X,Y], p368(X,Y), [p368_q/2,p368/2]).

:- set_prolog_flag(optimise, false).
p369_q(g(a,b),2).
p369_q(1.0,Y).
p369_q(X,1.0) :- var(X).
p369([a,b|T],[H|T],0) :- p369_q(a,_).
p369(123456789012345678901234567890,h(_,_,d),1) :- true.
sodp_prog(369, index, [K,V,I,Z], p369("ab",f(Z),I), [p369_q/2,p369/3]).

:- set_prolog_flag(optimise, false).
p370_q(c,1.0).
p370_q(1,2).
p370_q(123456789012345678901234567890,Y) :- true.
p370_q(1.0,g(a,b)).
p370(1.5,A) :- ((p370_q(C,B), B is max(-(C),sqrt(A))), (var(B), p370_q(C,A))).
p370(g(f(A),b),[a,[C]]) :- (p370_q(_,_) -> A =@= [B|A] ; a =:= B).
p370(A,123456789012345678901234567890) :- ignore(((!, p370_q(f(a),_)))).
sodp_prog(370, random, [X,Y], p370(X,Y), [p370_q/2,p370/2]).

:- set_prolog_flag(optimise, true).
p371_q(f(a),1).
p371_q([X|_],f(a)).
?=>(p371(g(X,X),_,R), (R = H-T)).
?=>((p371(1,_,R), atom(X)), (true)).
sodp_prog(371, qssu, [[1,2],K,R,Z,W], p371([1,2],K,R), [p371_q/2,p371/3]).

:- set_prolog_flag(optimise, true).
p372_q(1.0,[]).
p372_q("ab",f(b)).
p372_q("ab",a).
p372_q(_,"ab").
p372(C,1r3) :- A = g(h(C,1.0,-7r5),C), (p372_q(_,_) -> compare(C, A, [17]) ; C == -7r5).
sodp_prog(372, random, [X,Y], p372(X,Y), [p372_q/2,p372/2]).

:- set_prolog_flag(optimise, false).
p373_q(1,"ab").
p373_q("ab","ab").
p373_q(f(a),[]).
p373_q([],1.0).
p373(0,[A]) :- (throw(ball(_)), (true *-> C is ((7 xor 7) mod (2.5 >> 3)) ; !)).
p373(C,0) :- throw(ball(_)).
sodp_prog(373, random, [X,Y], p373(X,Y), [p373_q/2,p373/2]).

:- set_prolog_flag(optimise, true).
p374_e(b,b,5).
p374_e(d,d,5).
:- table p374_t/2 as subsumptive.
p374_t(X,Y) :- p374_e(X,Y,_).
p374_t(X,Y) :- p374_e(X,Z,_), p374_t(Z,Y).
p374(L,M) :- findall(x, p374_t(_,b), L), findall(Y, p374_t(a,Y), M0), sort(M0, M).
sodp_prog(374, tabled, [L,M], p374(L,M), [p374_e/3,p374/2]).

:- set_prolog_flag(optimise, false).
p375_q(X,1r3) :- var(X).
p375_q(X,f(a)) :- var(X).
p375_q(g(a,b),1).
p375(A,A) :- B = f(h(h(f,-0.0,f),C,123456789012345678901234567890)), throw(oops).
p375(C,h('A b',g(C,C),1.5)) :- (call(;, p375_q(A,_), true) -> (p375_q(1,B), compare(B, C, [A,B])) ; (p375_q(C,A) ; compare(B, C, f(C)))).
p375(B,g([B|B],[])) :- ignore((throw(C))).
sodp_prog(375, random, [X,Y], p375(X,Y), [p375_q/2,p375/2]).

:- set_prolog_flag(optimise, false).
p376_q([x],g(a,b)).
p376_q(f(X),1) :- true.
p376_q(f(f(c)),Y) :- !.
p376(h(B,[C,f],g(123456789012345678901234567890,f)),A) :- C = 2, (call((p376_q(A,C))) ; catch((!), error(E,_), (p376_q(B,A)))).
sodp_prog(376, random, [X,Y], p376(X,Y), [p376_q/2,p376/2]).

:- set_prolog_flag(optimise, false).
p377_q(f(f(c)),1r3).
p377_q(X,Y) :- var(X).
p377_q(123456789012345678901234567890,2).
p377_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, !, nb_setval(p377_v, done)), X > 1.
p377_i(last,_,_,_,_).
p377(X,S,C,Ex,Z,L,B) :- catch((p377_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(377, cleanup, [X,S,C,Ex,Z,L,B], p377(X,S,C,Ex,Z,L,B), [p377_q/2,p377/7,p377_i/5]).

:- set_prolog_flag(optimise, false).
p378_q(X,[]) :- var(X).
p378_q("ab",1) :- !.
p378(g(X,X),_,R), p378_q(X,_) => (R = 1 ; R = 2).
p378(_,K,R), X = Y => true.
p378(1,_,R), X > 0 => R = yes.
p378(f(X),K,R), X > 0 => R = yes.
sodp_prog(378, ssu, [f(a),K,R,Z,W], p378(f(a),K,R), [p378_q/2,p378/3]).

:- set_prolog_flag(optimise, false).
p379_q(X,1) :- nonvar(X).
p379_q(X,Y) :- nonvar(X).
p379_q(g(X,X),f(a)) :- nonvar(X).
p379(C,C) :- (findall(A, ((100 // 1r3) =:= A), C), findall(C, (p379_q(B,A)), L)).
p379(A,[C]) :- \+ (C is (succ_x(1) ^ -1)).
sodp_prog(379, random, [X,Y], p379(X,Y), [p379_q/2,p379/2]).

:- set_prolog_flag(optimise, true).
p380(0,A,B,R) :- ((max_tagged_integer rem -5) ^ 2) < (gcd(1,100) - (2.5 rem 1)), R is (A rem (1 ** 10)).
p380(1,A,B,R) :- catch(R is 0, error(E,C), R = caught(E,C)).
p380(2,A,B,R) :- R is (succ_x(A) + gcd((2 + 2.5),(2 // A))).
sodp_prog(380, arith, [N,R], p380(N,-7,-1,R), [p380/4]).

:- set_prolog_flag(optimise, false).
p381_q(f(f(c)),g(a,b)).
p381_q(g(X,X),a).
p381_q([x],Y) :- !.
p381_q(123456789012345678901234567890,f(f(c))).
p381(B,g(h(A,-9223372036854775808,A),f(B))) :- C = B, (B = h(f(B),A,B) -> p381_q(f(a),A)).
p381(C,[f(B),a]) :- \+ (!).
sodp_prog(381, random, [X,Y], p381(X,Y), [p381_q/2,p381/2]).

:- set_prolog_flag(optimise, false).
p382_q(f(X),_) :- true.
p382_q(f(a),a).
p382_q(X,[x]) :- var(X).
p382(g(f(A),g("ab",A)),A) :- findall(C, ((call((p382_q(C,_), !)) ; !, (! *-> compound(A) ; B = h(f(B),h(B,C,A),g(A,C))))), C).
sodp_prog(382, random, [X,Y], p382(X,Y), [p382_q/2,p382/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p383_d/1.
p383_d(0).
p383_d(1).
p383(X,M) :- p383_d(X), retractall(p383_d(_)), findall(Y, p383_d(Y), M).
sodp_prog(383, luv, [L,M], p383(L,M), [p383/2]).

:- set_prolog_flag(optimise, false).
p384_q(f(a),1r3) :- fail.
p384_q(b,_).
p384_q(2,f(f(c))).
p384([a],[H|T],0) :- !.
p384(g(X,b),f(a),1).
p384([a,b|T],"ab",2).
p384(a,h(a,b,c),3).
p384([a],f(b),4) :- true.
sodp_prog(384, index, [K,V,I,Z], p384(K,V,I), [p384_q/2,p384/3]).

:- set_prolog_flag(optimise, false).
p385_q(f(b),c).
p385_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, external_exception(Ex), writeq_x = writeq_x), true, !.
p385_i(last,_,_,_,_).
p385(X,S,C,Ex,Z,L,B) :- catch((p385_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(385, cleanup, [X,S,C,Ex,Z,L,B], p385(X,S,C,Ex,Z,L,B), [p385_q/2,p385/7,p385_i/5]).

:- set_prolog_flag(optimise, true).
p386_q(X,_) :- var(X).
p386_q(2,b).
p386_q(1r3,1r3) :- fail.
p386(B,C) :- (fail -> integer(-5) >= min(C,random_float_x) ; fail).
p386(g(g(B,C),h(B,-0.0,C)),A) :- \+ ((call((A = B)) -> (msb(nan) > \(3) ; !, fail))).
sodp_prog(386, random, [X,Y], p386(X,Y), [p386_q/2,p386/2]).

:- set_prolog_flag(optimise, false).
p387_q(g(a,b),Y).
p387_q(c,_).
p387_q([],f(b)).
p387(f(123456789012345678901234567890),g(123456789012345678901234567890,C)) :- A = f(g(-7r5,-7r5)), (((A is nan, p387_q(B,C)), (compare(A, B, B) ; B == f(g(_,B)))) -> ((C is 2.5 ; !) -> p387_q(B,C) ; once((B \== B))) ; ((p387_q(_,A), A = [f(B),f|C]) -> call((p387_q(1,A))) ; (true, true))).
p387(C,B) :- C = h(f(-1),1,h(B,f(a),[f,123456789012345678901234567890,B])), (p387_q(A,A), p387_q(_,B)).
p387(A,A) :- (B @=< -7r5 ; compare(C, B, g(B,[]))).
sodp_prog(387, random, [X,Y], p387(X,Y), [p387_q/2,p387/2]).

:- set_prolog_flag(optimise, true).
p388(X,Y,C) :- Y = g([B,B,A],B), !, A = h(h(C,a,2),B,f(C)).
p388(X,Y,C) :- !, Y = f(f(A)), A = 1, X = C.
p388(X,Y,C) :- Y = C, C is 100, A = A, !, A = f(h(-0.0,C,-0.0)).
sodp_prog(388, head, [f(U),g(-9223372036854775808,g(1.0,1.0)),Z,U,W], p388(f(U),g(-9223372036854775808,g(1.0,1.0)),Z), [p388/3]).

:- set_prolog_flag(optimise, false).
p389_q(c,123456789012345678901234567890).
p389_q(1r3,b).
p389("ab",f([A,C])) :- A = C, call((throw(ball(C)))).
sodp_prog(389, random, [X,Y], p389(X,Y), [p389_q/2,p389/2]).

:- set_prolog_flag(optimise, false).
p390_q(g(X,X),g(a,b)) :- true.
p390_q(1r3,"ab").
p390_q(X,1r3) :- var(X).
p390_q(X,1.0) :- nonvar(X).
p390(g(h(B,C,1),g([],1)),f(g(A,A))) :- C = 17, ((catch((C \== h([C,B,17|A],h(A,1,123456789012345678901234567890),g(C,A))), ball(E), (var(A))), p390_q(A,B)), call((p390_q(C,_), !))).
p390(B,f(f(1r3))) :- A = [A,f(g(B,A)),f(f(c))|B], throw(C).
sodp_prog(390, random, [X,Y], p390(X,Y), [p390_q/2,p390/2]).

:- set_prolog_flag(optimise, true).
p391_q(2,f(a)).
p391_q(a,1.0).
p391_q([],1).
p391(B,f(B)) :- findall(A, (\+ ((p391_q(1,_) ; p391_q(f(a),A)))), L).
p391(C,g(f(B),[b,b|B])) :- C = b, throw(oops).
p391(0,C) :- (A @> B, p391_q(B,B)).
sodp_prog(391, random, [X,Y], p391(X,Y), [p391_q/2,p391/2]).

:- set_prolog_flag(optimise, false).
p392_q([],[x]) :- true.
p392_q(_,a).
p392([],a,R), atom(X) => R = X.
p392(f(X),K,R), X > 0 => (R = 1 ; R = 2).
sodp_prog(392, qssu, [Z,K,R,Z,W], p392(Z,K,R), [p392_q/2,p392/3]).

:- set_prolog_flag(optimise, false).
p393_q(2,f(b)) :- fail.
p393_q([X|_],[]) :- true.
p393_q([X|_],c).
p393_q(f(b),1.0).
p393_q(_,g(a,b)).
p393_q("ab",f(f(c))).
p393(b,a,0).
p393(123456789012345678901234567890,_,1) :- !.
p393(1,[],2) :- !.
sodp_prog(393, index, [K,V,I,Z], p393([],c,I), [p393_q/2,p393/3]).

:- set_prolog_flag(optimise, true).
p394_q(X,123456789012345678901234567890) :- var(X).
p394_q(g(a,b),1r3).
p394(g(f(_),-7r5),A) :- p394_q(B,A).
sodp_prog(394, random, [X,Y], p394(X,Y), [p394_q/2,p394/2]).

:- set_prolog_flag(optimise, true).
p395(X,Y,B) :- !, A = [-7r5|A], A = C, A \=@= A.
p395(X,Y,A) :- Y = A, X = 2, Y = h(17,g(A,17),A), !.
sodp_prog(395, head, [[U|W],Y,Z,U,W], p395([U|W],Y,Z), [p395/3]).

:- set_prolog_flag(optimise, false).
p396_q(X,[x]) :- var(X).
p396_q([X|_],[x]).
p396(A,A) :- (true, p396_q(a,A)).
p396(C,A) :- (throw(ball(_)) -> ((true *-> p396_q(A,_) ; p396_q(1,A)), call((p396_q(C,_)))) ; findall(C, (ignore((A = f('A b')))), L)).
sodp_prog(396, random, [X,Y], p396(X,Y), [p396_q/2,p396/2]).

:- set_prolog_flag(optimise, false).
p397_q(b,f(b)).
p397_q(123456789012345678901234567890,[]).
p397_q([],f(b)).
p397_t(A,B) :- B is 1/0.
p397_t(A,B) :- true, arg(x, A, B).
p397(X,Y,E,C,L,Z) :- catch(catch(p397_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(397, exc, [X,Y,E,C,L,Z], p397(X,Y,E,C,L,Z), [p397_q/2,p397/6,p397_t/2]).

:- set_prolog_flag(optimise, true).
p398_q(123456789012345678901234567890,b).
p398_q(2,f(b)).
p398(b,Z,R) => true.
p398(X,a,R), nonvar(X) => R = H-T.
p398([H|T],_,R), atom(X) => R = yes.
p398([],_,R), X \== Y => (R = 1 ; R = 2).
sodp_prog(398, ssu, [[],K,R,Z,W], p398([],K,R), [p398_q/2,p398/3]).

:- set_prolog_flag(optimise, true).
p399_q(f(a),g(a,b)) :- true.
p399_q(f(b),c).
p399(A,C) :- C = h(1.5,f(f(A)),[B,f(C),f(c)]), p399_q(B,_).
p399(B,A) :- A = g(C,h(f([]),-1,f(B))), call(((((7 << 1) >= succ_x(2.5) -> A is ((100 ^ 0) >> min(A,7)) ; compare(C, C, 2)) ; once((min(1,B) < min(2,3)))))).
p399(C,C) :- (((p399_q(_,A) -> compare(B, C, f(B)) ; p399_q(f(a),A)), (p399_q(C,_) ; B = B)) *-> p399_q(C,_) ; ((!, B @=< f([B])) ; p399_q(B,_))).
sodp_prog(399, random, [X,Y], p399(X,Y), [p399_q/2,p399/2]).

:- set_prolog_flag(optimise, false).
p400_q(f(b),a).
p400_q(1.0,a) :- true.
p400_q(X,[x]) :- nonvar(X).
p400_q(f(b),b).
p400_q([X|_],1r3).
p400_q(a,c) :- fail.
p400([H|T],f(X),0).
p400(1.0,[],1) :- true.
p400(a,1r3,2) :- p400_q(a,_).
p400(1r3,_,3).
p400(f(f(X)),[],4) :- p400_q(a,_).
sodp_prog(400, index, [K,V,I,Z], p400([a],f(a),I), [p400_q/2,p400/3]).

:- set_prolog_flag(optimise, false).
p401_q(123456789012345678901234567890,[]).
p401_q(_,1).
p401(f(a),_,R), p401_q(X,_) => R = f(X,Y).
p401([H|T],a,R), X = Y => true.
p401(X,K,R), X > 0 => (R = 1 ; R = 2).
sodp_prog(401, ssu, [g(1,1),K,R,Z,W], p401(g(1,1),K,R), [p401_q/2,p401/3]).

:- set_prolog_flag(optimise, false).
p402_q(1.0,c).
p402_q(X,b) :- nonvar(X).
p402(C,0) :- ((throw(ball(A)) ; p402_q(B,B)), (call((fail)), call((A = [g(A,a)])))).
p402(A,A) :- p402_q(C,_).
p402(g(h(f,_,A),g(1,1.0)),f(f(B))) :- ((! -> C = -7r5 ; compare(A, A, B)) -> call(',', p402_q(C,_), !) ; (fail *-> (2.5 ^ -1) =\= -(A) ; (B /\ 7) > (7 * 2))).
sodp_prog(402, random, [X,Y], p402(X,Y), [p402_q/2,p402/2]).

:- set_prolog_flag(optimise, true).
p403_q(b,Y).
p403_q([],g(a,b)).
p403_q(g(X,X),b).
p403_q(123456789012345678901234567890,f(b)).
p403([H|T],123456789012345678901234567890,0) :- !.
p403(f(b),X,1) :- p403_q(a,_).
sodp_prog(403, index, [K,V,I,Z], p403(K,f(a),I), [p403_q/2,p403/3]).

:- set_prolog_flag(optimise, true).
p404_q(b,a).
p404_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, !, true), true, !.
p404_i(last,_,_,_,_).
p404(X,S,C,Ex,Z,L,B) :- catch(once(p404_i(X,S,C,Ex,Z)), B, true).
sodp_prog(404, cleanup, [X,S,C,Ex,Z,L,B], p404(X,S,C,Ex,Z,L,B), [p404_q/2,p404/7,p404_i/5]).

:- set_prolog_flag(optimise, false).
p405(0,A,B,R) :- R is nan.
p405(1,A,B,R) :- C = -5, D is C + 1, R is gcd(sign(\(7)),sign(gcd(2,B))), R2 = D.
sodp_prog(405, arith, [N,R], p405(N,a,0.0,R), [p405/4]).

:- set_prolog_flag(optimise, true).
p406_q(X,1) :- var(X).
p406_q(f(f(c)),2) :- true.
p406_q(f(X),g(a,b)).
p406(b,1.0,0) :- !.
p406(f(X),"ab",1) :- !.
p406(b,f(a),2).
p406(f(a),_,3).
sodp_prog(406, index, [K,V,I,Z], p406(K,a,I), [p406_q/2,p406/3]).

:- set_prolog_flag(optimise, true).
p407_q(a,[]) :- fail.
p407_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), !, fail), fail.
p407_i(last,_,_,_,_).
p407(X,S,C,Ex,Z,L,B) :- catch(p407_i(X,S,C,Ex,Z), B, true).
sodp_prog(407, cleanup, [X,S,C,Ex,Z,L,B], p407(X,S,C,Ex,Z,L,B), [p407_q/2,p407/7,p407_i/5]).

:- set_prolog_flag(optimise, true).
p408_q(b,123456789012345678901234567890) :- !.
p408_q(c,f(b)).
p408_q(b,1).
p408_q(c,1r3).
p408_q(c,[]).
p408(f(a),1.0,0) :- true.
p408(g(X,b),[],1) :- !.
p408(a,[a],2).
p408([H|T],1r3,3).
p408(a,f(b),4).
sodp_prog(408, index, [K,V,I,Z], p408(K,f(Z),I), [p408_q/2,p408/3]).

:- set_prolog_flag(optimise, false).
p409_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p409_w(_) :- shift(end).
p409_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p409_h(K, O) ; Out = [B|O], p409_h(K, O) ).
p409(O,Os,E,B) :- findall(x, p409_h(p409_w([2,1]), O), Os).
sodp_prog(409, shift, [O,Os,E,B], p409(O,Os,E,B), [p409/4,p409_w/1,p409_h/2]).

:- set_prolog_flag(optimise, false).
p410_q(b,c) :- true.
p410_q(g(X,X),c).
p410_q(123456789012345678901234567890,Y).
p410_q([],"ab").
p410(B,b) :- (throw(oops), (\+ (A \= g(C,[B])) ; !, p410_q(A,B))).
sodp_prog(410, random, [X,Y], p410(X,Y), [p410_q/2,p410/2]).

:- set_prolog_flag(optimise, true).
p411_e(c,a,3).
:- table p411_t(+,+,max).
p411_t(X,Y,D) :- p411_e(X,Y,D).
p411(L) :- findall(X-Y-D, p411_t(X,Y,D), L0), msort(L0, L).
sodp_prog(411, tabled, [L], p411(L), [p411_e/3,p411/1]).

:- set_prolog_flag(optimise, false).
p412_q(X,f(a)) :- var(X).
p412_q(1,123456789012345678901234567890).
p412_q("ab",1r3).
p412_t(A,B) :- A =.. B.
p412_t(A,B) :- A = 1, functor(A, B, 3).
p412(X,Y,E,C,L,Z) :- catch(\+ p412_t(X,Y), E, true).
sodp_prog(412, exc, [X,Y,E,C,L,Z], p412(X,Y,E,C,L,Z), [p412_q/2,p412/6,p412_t/2]).

:- set_prolog_flag(optimise, true).
p413_q(g(X,X),f(f(c))) :- nonvar(X).
p413_q(g(a,b),f(a)).
p413(C,A) :- B = c, (A = [1,f,A|B] ; !, B =@= C).
p413(f(C),B) :- A = "", (p413_q(A,_) -> fail ; B >= (0 ^ 3)).
p413(f(f(f)),f([])) :- throw(ball(A)).
sodp_prog(413, random, [X,Y], p413(X,Y), [p413_q/2,p413/2]).

:- set_prolog_flag(optimise, false).
p414_q(g(a,b),1r3).
p414_q(1.0,g(a,b)).
p414_q(X,1.0) :- nonvar(X).
p414(B,A) :- ((G1 = (p414_q(A,B), !), call(G1)) -> (fail -> C = C ; A is sqrt((-5 div 2))) ; (p414_q(A,A) -> B is ((100 mod 3) div min(2,3)) ; p414_q(C,B))).
sodp_prog(414, random, [X,Y], p414(X,Y), [p414_q/2,p414/2]).

:- set_prolog_flag(optimise, true).
p415(A,B,C) :- catch((( b_setval(p415_k2, f(A)), fail ; true ), ( nb_setval(p415_k, f(B)), fail ; true ), ( nb_setval(p415_k, f(C)), fail ; true )), error(E,_), C = e(E)).
p415(x,y,z).
sodp_prog(415, global, [A,B,C], p415(A,B,C), [p415/3]).

:- set_prolog_flag(optimise, false).
p416_e(a,a,4).
p416_e(a,b,5).
p416_e(b,b,2).
:- table p416_t/1, p416_u/1.
p416_t(X) :- p416_e(X,Y,_), tnot(p416_t(Y)).
p416_u(a) :- tnot(p416_u(b)).
p416_u(b) :- tnot(p416_u(a)).
p416_u(c) :- fail.
p416(X,T) :- member(X,[a,b,c,d]), call_delays(p416_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(416, tabled, [X,T], p416(X,T), [p416_e/3,p416/2]).

:- set_prolog_flag(optimise, false).
p417_q("ab",[]).
p417_q(123456789012345678901234567890,b).
p417_q([x],g(a,b)) :- !.
p417_t(A,B) :- throw(ball(A)).
p417_t(A,B) :- p417_q(A,B), undefined_p417_x.
p417(X,Y,E,C,L,Z) :- catch(\+ p417_t(X,Y), E, true).
sodp_prog(417, exc, [X,Y,E,C,L,Z], p417(X,Y,E,C,L,Z), [p417_q/2,p417/6,p417_t/2]).

:- set_prolog_flag(optimise, false).
p418_q(_,1).
p418_q([X|_],f(b)).
p418(B,A) :- A = [1.0,[B,17|A],_], (C = 17 ; p418_q(C,C)).
p418(C,C) :- B = g(h(g(A,-0.0),['A b',B|A],h(17,-1,1.0)),C), (p418_q(_,B), !).
sodp_prog(418, random, [X,Y], p418(X,Y), [p418_q/2,p418/2]).

:- set_prolog_flag(optimise, true).
p419_q(b,123456789012345678901234567890) :- !.
p419_q("ab",2).
p419_q(X,b) :- var(X).
p419_q(f(f(c)),_).
p419(f(C),f) :- C = -0.0, ((throw(C), findall(A, (p419_q(f(a),A)), A)) ; call((catch((!), _, (p419_q(1,_)))))).
p419(f(g(A,f)),B) :- C = f(f(-1)), (p419_q(A,C) ; rational(B)).
sodp_prog(419, random, [X,Y], p419(X,Y), [p419_q/2,p419/2]).

:- set_prolog_flag(optimise, false).
p420_q(1,[x]).
p420_q(123456789012345678901234567890,[]) :- !.
p420_q(1.0,123456789012345678901234567890) :- true.
p420_q(f(b),c).
p420(1,f(X),0) :- !.
p420([],f(X),1) :- true.
p420(1,[a],2).
p420(1r3,"ab",3) :- true.
sodp_prog(420, index, [K,V,I,Z], p420(1r3,V,I), [p420_q/2,p420/3]).

:- set_prolog_flag(optimise, true).
p421_q(X,2) :- nonvar(X).
p421_q(f(X),[]).
p421_q([X|_],"ab").
p421_q(g(X,X),c).
p421(f(X),f(X),0) :- p421_q(a,_).
p421(f(a),1r3,1) :- !.
p421(1,g(a,X),2) :- p421_q(a,_).
p421(1.0,123456789012345678901234567890,3).
p421(a,[],4).
sodp_prog(421, index, [K,V,I,Z], p421(K,V,I), [p421_q/2,p421/3]).

:- set_prolog_flag(optimise, false).
p422_q(2,2).
p422_q(f(X),1r3) :- var(X).
p422_q([],f(a)).
p422([],C) :- (catch((number(A)), _, (p422_q(a,_))) -> p422_q(C,_)).
p422(f(g(B,f)),g(C,C)) :- ((atom(A), p422_q(a,_)) -> (B = A ; B = f(g(a,"ab"))) ; (A = f(A), true)).
sodp_prog(422, random, [X,Y], p422(X,Y), [p422_q/2,p422/2]).

:- set_prolog_flag(optimise, true).
p423_q(f(f(c)),[x]) :- fail.
p423_q(f(f(c)),123456789012345678901234567890).
p423_q(c,[]).
p423_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, exit, fail), X > 1.
p423_i(last,_,_,_,_).
p423(X,S,C,Ex,Z,L,B) :- catch((p423_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(423, cleanup, [X,S,C,Ex,Z,L,B], p423(X,S,C,Ex,Z,L,B), [p423_q/2,p423/7,p423_i/5]).

:- set_prolog_flag(optimise, true).
p424_q(b,a).
p424_q([],g(a,b)).
p424_q(1.0,2).
p424("ab",[],0) :- p424_q(a,_).
p424(1.0,f(a),1) :- !.
p424([a,b|T],123456789012345678901234567890,2).
p424(g(a,X),[a],3).
p424(f(X),h(a,b,c),4) :- p424_q(a,_).
sodp_prog(424, index, [K,V,I,Z], p424(K,V,I), [p424_q/2,p424/3]).

:- set_prolog_flag(optimise, false).
p425_q([x],123456789012345678901234567890).
p425_q(2,[x]).
p425_q(1,"ab").
p425_q(g(X,X),a) :- nonvar(X).
p425(A,A) :- ((p425_q(C,C) -> p425_q(A,C) ; 2.5 =:= (C << 1)) ; !, (true -> (e rem C) =\= 0)).
p425(C,A) :- (\+ (p425_q(1,A)) -> p425_q(B,A) ; (p425_q(B,C) ; p425_q(C,C))).
p425(g(f(""),B),B) :- (true ; !, p425_q(B,A)).
sodp_prog(425, random, [X,Y], p425(X,Y), [p425_q/2,p425/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p426_d/1.
p426_d(0).
p426_d(1).
p426_d(2).
p426(L,M) :- findall(X, (p426_d(X), ignore(retract(p426_d(3))), true), L), findall(Y, p426_d(Y), M).
sodp_prog(426, luv, [L,M], p426(L,M), [p426/2]).

:- set_prolog_flag(optimise, false).
p427_q(f(a),2).
p427_q([X|_],123456789012345678901234567890).
p427(B,B) :- C = c, (((p427_q(f(a),A) -> A @< h(1.0,123456789012345678901234567890,C) ; p427_q(C,B)) ; (!, p427_q(C,_))), ((!, C \= h(-7r5,f(C),g(C,1.0))) *-> (true ; p427_q(f(a),C)) ; (p427_q(B,C) ; !, p427_q(1,B)))).
sodp_prog(427, random, [X,Y], p427(X,Y), [p427_q/2,p427/2]).

:- set_prolog_flag(optimise, true).
p428(0,A,B,R) :- R is 0.
p428(1,A,B,R) :- R is ((B xor 2) >> (msb(2) // 1)).
p428(2,A,B,R) :- R is (A << 2).
p428(3,A,B,R) :- R is 7.
sodp_prog(428, arith, [N,R], p428(N,-7,-1,R), [p428/4]).

:- set_prolog_flag(optimise, true).
p429_q(1.0,_) :- true.
p429_q(f(a),"ab").
p429_q(X,2) :- nonvar(X).
p429_t(A,B) :- atom_length(A, B).
p429_t(A,B) :- B = x, undefined_p429_x.
p429(X,Y,E,C,L,Z) :- catch((p429_t(X,Y), fail ; X = after), error(E,_), true).
sodp_prog(429, exc, [X,Y,E,C,L,Z], p429(X,Y,E,C,L,Z), [p429_q/2,p429/6,p429_t/2]).

:- set_prolog_flag(optimise, false).
p430_q([x],g(a,b)).
p430_q(c,g(a,b)).
p430_q(b,[]).
p430(C,B) :- (p430_q(_,_), p430_q(f(a),C)).
p430([f(f),g(A,_)],C) :- (\+ ((p430_q(C,_), C = h(h("ab",C,C),h(A,-0.0,[]),B))) ; \+ (call((p430_q(B,B))))).
p430(h(_,["ab",1.5,A],h(2,C,C)),A) :- p430_q(C,C).
sodp_prog(430, random, [X,Y], p430(X,Y), [p430_q/2,p430/2]).

:- set_prolog_flag(optimise, true).
p431_q(2,1).
p431_q(c,f(a)).
p431_q(2,1).
p431_q(X,1.0) :- var(X).
p431(2,[C,g(B,1.5)]) :- B = A, (((p431_q(f(a),B) ; C = f(h(B,C,C))), (abs(100000000000000000000) >= 7, (7 ** 0) =< (0 * 2.5))) -> throw(ball(_)) ; ((B is \(C), p431_q(a,A)), (p431_q(f(a),B) -> A = B ; !))).
p431(1,h(_,C,h(C,"ab",B))) :- B = f(g(h(C,A,1),_)), (ignore((throw(ball(C)))) -> (call((p431_q(1,A))) -> findall(C, (p431_q(B,A)), L) ; (p431_q(B,B), B \=@= f(f(A)))) ; ((p431_q(_,_) ; true), (max(C,100) =\= max(2.5,A), A is (1 - -5)))).
p431("","ab") :- ((compare(C, A, h(A,B,'A b')) ; compare(B, B, f(0))), (A < min(e,0) -> A = f(g(A,C)))).
sodp_prog(431, random, [X,Y], p431(X,Y), [p431_q/2,p431/2]).

:- set_prolog_flag(optimise, false).
p432_q(1r3,f(f(c))).
p432_q(a,f(b)).
p432_q([X|_],[]).
p432(1r3,"ab",0) :- p432_q(a,_).
p432(X,1,1).
p432(f(f(X)),X,2) :- true.
sodp_prog(432, index, [K,V,I,Z], p432(f(a),V,I), [p432_q/2,p432/3]).

:- set_prolog_flag(optimise, false).
p433(X,Y,C) :- gcd(2.5,1) < min(0,3), !, A = C, Y = A, Y = 2.
p433(X,Y,B) :- (0 << -1) > ("a" ^ -1), !, X = -1.
p433(X,Y,A) :- A = g(C,1), X = g(A,f(1)).
sodp_prog(433, head, [[U|W],g(f(1r3),f(0)),Z,U,W], p433([U|W],g(f(1r3),f(0)),Z), [p433/3]).

:- set_prolog_flag(optimise, true).
p434_q(a,1r3).
p434_q(f(X),123456789012345678901234567890) :- var(X).
p434_q(123456789012345678901234567890,1r3).
p434(A,B) :- findall(C, (((B =@= g(A,g(C,f)), A =@= f(h(1.0,-0.0,B))) *-> (! ; C = h([B,0],1.0,B)) ; \+ (integer(B)))), C).
sodp_prog(434, random, [X,Y], p434(X,Y), [p434_q/2,p434/2]).

:- set_prolog_flag(optimise, false).
p435(X,Y,C) :- A = A, Y = g([2,B],g(B,A)), B is 2, !, A = g(_,B).
p435(X,Y,A) :- A = B, !.
p435(X,Y,f(h(1.0,A,h(c,B,C)))) :- A = [], Y = [[_]], !, C = h(h(0,"ab",1r3),g([],B),f(2)).
sodp_prog(435, head, [X,[],Z,U,W], p435(X,[],Z), [p435/3]).

:- set_prolog_flag(optimise, false).
p436_q([X|_],123456789012345678901234567890).
p436_q(1r3,b).
p436(f(g(B,-9223372036854775808)),C) :- (((compare(B, B, -1) -> p436_q(f(a),A) ; B = []) -> (p436_q(a,_) *-> A = C ; compare(B, A, f(B))) ; (true ; !, A @=< "ab")) ; !, call(->, p436_q(B,_), true)).
p436([g(B,A),g(B,A),h(B,C,_)],g(g(A,A),2)) :- throw(ball(A)).
p436(C,"") :- ((C = g(g(B,C),[B]) -> atomic(B) ; true), (C = -1, true)).
sodp_prog(436, random, [X,Y], p436(X,Y), [p436_q/2,p436/2]).

:- set_prolog_flag(optimise, true).
p437(X,Y,B) :- Y = f, !, Y = f(-0.0), Y = A.
p437(X,Y,C) :- A = g(C,A), !, (C xor 7) =:= -5, Y = B.
p437(X,Y,B) :- X = c, C \= f(h(C,_,123456789012345678901234567890)), X = [h(C,"ab",2)|A].
sodp_prog(437, head, [a,Y,Z,U,W], p437(a,Y,Z), [p437/3]).

:- set_prolog_flag(optimise, false).
p438_q(_,f(f(c))).
p438_q(123456789012345678901234567890,f(b)).
p438(B,g(B,f(B))) :- (call(((A = g(g(A,0),"ab"), true))), p438_q(B,B)).
p438(C,A) :- ((throw(ball(A)), catch((var(A)), E, (atom(C)))) -> (\+ (p438_q(C,B)), (compare(C, C, g(A,B)) ; !, true)) ; findall(A, ((compound(C), p438_q(B,A))), B)).
p438(B,[g(_,_),C|B]) :- call((throw(ball(_)))).
sodp_prog(438, random, [X,Y], p438(X,Y), [p438_q/2,p438/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p439_d/1.
p439_d(0).
p439_d(1).
p439_d(2).
p439_w(0) :- !.
p439_w(N) :- ( p439_d(_), abolish(p439_d/1), fail ; true ), M is N - 1, p439_w(M).
p439(L,M) :- p439_w(2), findall(Y, p439_d(Y), L), M = x.
sodp_prog(439, luv, [L,M], p439(L,M), [p439/2]).

:- set_prolog_flag(optimise, true).
p440_q(g(a,b),g(a,b)).
p440_q(1r3,123456789012345678901234567890).
p440_q(_,c).
p440_q(f(f(c)),"ab").
p440(a,g(a,X),0).
p440(f(X),X,1).
p440(123456789012345678901234567890,f(b),2) :- true.
p440(1,X,3) :- true.
sodp_prog(440, index, [K,V,I,Z], p440(K,1,I), [p440_q/2,p440/3]).

:- set_prolog_flag(optimise, false).
p441(X,Y,A) :- Y = 123456789012345678901234567890, Y = [g(f,A)|A], Y = [f(A),-7r5|A], truncate(7) < (A rem 7).
p441(X,Y,A) :- Y = B, B @< 1.5, X = h(f(A),'A b',f([])).
p441(X,Y,B) :- (7 ^ 1) =\= min(3,0), A = g(g(B,b),b).
sodp_prog(441, head, [X,Y,Z,U,W], p441(X,Y,Z), [p441/3]).

:- set_prolog_flag(optimise, true).
p442_q(1r3,f(b)).
p442_q("ab",2).
p442_q(2,Y).
p442_q(f(X),1.0).
p442_q([x],1) :- true.
p442_q(a,c).
p442("ab",g(X,b),0) :- p442_q(a,_).
p442(g(X,b),123456789012345678901234567890,1) :- p442_q(a,_).
p442(1r3,[],2).
p442(a,1.0,3) :- p442_q(a,_).
sodp_prog(442, index, [K,V,I,Z], p442("ab",V,I), [p442_q/2,p442/3]).

:- set_prolog_flag(optimise, true).
p443_q(a,[]).
p443_q(_,Y).
p443(B,C) :- (((compare(C, B, h(B,a,C)) -> -5 >= (3 << 2) ; p443_q(_,A)), catch((A \= C), ball(E), (integer(C) =\= B))) *-> call(;, p443_q(A,_), true) ; catch((findall(B, (A = 'A b'), C)), ball(E), (findall(B, (A = h(B,h(-9223372036854775808,b,C),g("ab",f))), A)))).
p443(C,A) :- throw(ball(_)).
sodp_prog(443, random, [X,Y], p443(X,Y), [p443_q/2,p443/2]).

:- set_prolog_flag(optimise, false).
p444_q(a,f(b)).
p444_q([x],b).
p444_q(f(X),"ab").
p444_q([x],"ab").
p444(B,g(B,C)) :- A = g(1.5,[2|B]), call(((catch((p444_q(1,A)), error(E,_), (p444_q(_,B))), (A = g(C,g(B,1)) *-> p444_q(B,C) ; true)))).
sodp_prog(444, random, [X,Y], p444(X,Y), [p444_q/2,p444/2]).

:- set_prolog_flag(optimise, true).
p445_q(g(X,X),b).
p445_q([],[x]).
p445_q(f(a),1.0).
p445(C,17) :- A = f(A), ((B = C -> A is gcd((100 ** 1),(2 div 7)) ; !) ; (compound(C) -> p445_q(B,C) ; string(A))).
sodp_prog(445, random, [X,Y], p445(X,Y), [p445_q/2,p445/2]).

:- set_prolog_flag(optimise, true).
p446_q(X,2) :- nonvar(X).
p446_q(g(X,X),1r3).
p446_q(f(a),[]).
p446(B,f(h(B,B,C))) :- ((compare(A, C, g(A,C)), p446_q(f(a),B)) -> call(p446_q, C, B) ; p446_q(C,A)).
p446(A,h(_,f("ab"),A)) :- ((A is pi, p446_q(1,C)) ; !, (p446_q(A,C) *-> p446_q(C,C) ; true)).
sodp_prog(446, random, [X,Y], p446(X,Y), [p446_q/2,p446/2]).

:- set_prolog_flag(optimise, true).
p447_e(a,a,2).
p447_e(b,b,3).
p447_e(b,c,5).
p447_e(c,a,5).
p447_e(c,b,3).
:- table p447_t/2 as subsumptive.
p447_t(X,Y) :- p447_e(X,Y,_).
p447_t(X,Y) :- p447_e(X,Z,_), p447_t(Z,Y).
p447(L,M) :- findall(x, p447_t(a,_), L), findall(Y, p447_t(Y,Y), M0), sort(M0, M).
sodp_prog(447, tabled, [L,M], p447(L,M), [p447_e/3,p447/2]).

:- set_prolog_flag(optimise, false).
p448_q(f(X),[]).
p448_q(a,1).
p448_q(g(X,X),f(f(c))) :- var(X).
p448(C,C) :- (ignore(((G1 = (p448_q(A,B), !), call(G1)))), call(p448_q, C, A)).
p448([A,A|B],f(A)) :- A = 0, p448_q(A,B).
p448(B,A) :- ((p448_q(C,_) -> p448_q(A,B)) *-> p448_q(B,B) ; ((A is gcd(max(B,B),max_tagged_integer) ; (nan - 2) >= 3), (p448_q(B,_), p448_q(B,_)))).
sodp_prog(448, random, [X,Y], p448(X,Y), [p448_q/2,p448/2]).

:- set_prolog_flag(optimise, false).
p449(0,A,B,R) :- catch(R is (((2 // 1) rem "a") xor cot((7 >> 3))), error(E,C), R = caught(E,C)).
p449(1,A,B,R) :- C = A, D is C + 1, R is -5, R2 = D.
p449(2,A,B,R) :- cot(A) < succ_x((1 rem 0)), R is 1.
p449(3,A,B,R) :- gcd(7,sign(7)) > 2, R is ((2 * integer(A)) * (2 << 0)).
sodp_prog(449, arith, [N,R], p449(N,2.5,5,R), [p449/4]).

:- set_prolog_flag(optimise, true).
p450_e(b,a,3).
p450_e(b,c,2).
p450_e(c,a,2).
p450_e(c,b,1).
p450_e(c,c,1).
:- table p450_t/2.
p450_t(X,Y) :- p450_e(X,Y,_).
p450_t(X,Y) :- p450_t(X,Z), p450_e(Z,Y,_).
p450(L) :- findall(X-Y, (p450_t(X,Y)), L0), sort(L0, L).
p450_c(X,Y) :- p450_t(X,b).
sodp_prog(450, tabled, [L,M], (p450(L), findall(X-Y, p450_c(X,Y), M0), sort(M0,M)), [p450_e/3,p450/1]).

:- set_prolog_flag(optimise, false).
p451_q([],1.0).
p451_q("ab",Y).
p451(1,a,R), X = Y => p451_q(X,R).
p451([H|T],a,R), p451_q(X,_) => R = f(X,Y).
p451("ab",K,R), X == a => R = yes.
sodp_prog(451, ssu, [g(Z,W),K,R,Z,W], p451(g(Z,W),K,R), [p451_q/2,p451/3]).

:- set_prolog_flag(optimise, true).
p452_q(_,f(b)) :- !.
p452_q(123456789012345678901234567890,[x]).
p452([f(0),B|A],_) :- (p452_q(B,C), call((C is 2.5))).
sodp_prog(452, random, [X,Y], p452(X,Y), [p452_q/2,p452/2]).

:- set_prolog_flag(optimise, false).
p453_q(b,c).
p453_q([X|_],Y) :- true.
p453_q(a,f(f(c))).
p453([h(C,1.5,f),h(C,_,f),f(a)|C],f(h(C,_,B))) :- B = "", (catch(((rational(B) ; !, C =< 2.5)), E, ((C \= "", B = C))) ; ((B = g(f(-1),123456789012345678901234567890) ; p453_q(a,_)) -> (p453_q(a,B) ; C = f(f(-1))) ; (nonvar(C) ; compare(C, C, g(b,17))))).
p453(A,A) :- findall(A, ((call((p453_q(1,_))) ; (fail ; integer(B)))), B).
p453(C,A) :- catch(((B = -7r5 ; A > (0 rem 2))), E, (call(->, p453_q(C,_), true))).
sodp_prog(453, random, [X,Y], p453(X,Y), [p453_q/2,p453/2]).

:- set_prolog_flag(optimise, false).
p454_e(a,a,2).
p454_e(a,b,5).
p454_e(b,a,5).
:- table p454_t/2.
p454_t(X,Y) :- p454_e(X,Y,_).
p454_t(X,Y) :- p454_t(X,Z), p454_e(Z,Y,_).
p454(L) :- findall(X-Y, (p454_t(X,Y)), L0), sort(L0, L).
p454_c(X,Y) :- p454_t(a,Y).
sodp_prog(454, tabled, [L,M], (p454(L), findall(X-Y, p454_c(X,Y), M0), sort(M0,M)), [p454_e/3,p454/1]).

:- set_prolog_flag(optimise, false).
p455_q(1.0,1).
p455_q([X|_],f(a)) :- nonvar(X).
p455_q(_,a).
p455(f(f),A) :- (true, B = A).
p455(B,C) :- p455_q(C,A).
p455(A,A) :- A = f(A), catch(((\+ (p455_q(B,B)) *-> p455_q(C,B) ; (p455_q(a,A) *-> B = f(h(A,B,123456789012345678901234567890)) ; p455_q(C,A)))), error(E,_), ((findall(C, (float(C)), L) ; !, (-5 =:= 3, compare(C, B, [B,A,B]))))).
sodp_prog(455, random, [X,Y], p455(X,Y), [p455_q/2,p455/2]).

:- set_prolog_flag(optimise, true).
p456_e(a,b,4).
p456_e(a,c,3).
:- table p456_t/2 as subsumptive.
p456_t(X,Y) :- p456_e(X,Y,_).
p456_t(X,Y) :- p456_e(X,Z,_), p456_t(Z,Y).
p456(L,M) :- findall(x, p456_t(_,b), L), findall(Y, p456_t(a,Y), M0), sort(M0, M).
sodp_prog(456, tabled, [L,M], p456(L,M), [p456_e/3,p456/2]).

:- set_prolog_flag(optimise, true).
p457_q(123456789012345678901234567890,[x]).
p457_q(1r3,b).
p457(g(f(A),B),C) :- call(((p457_q(B,C) *-> catch((p457_q(a,_)), _, (p457_q(a,B))) ; call((C = g(h(17,2,C),[_,B|C])))))).
p457(A,B) :- catch((((compare(C, C, h(A,A,B)) ; !, p457_q(C,A)) -> once((compare(B, C, 0))) ; (ground(C) ; number(A)))), ball(E), ((catch((C = h(123456789012345678901234567890,B,f(B))), E, (C = [g("",-1)])), (true, A = h([B],B,[123456789012345678901234567890,17,B]))))).
sodp_prog(457, random, [X,Y], p457(X,Y), [p457_q/2,p457/2]).

:- set_prolog_flag(optimise, false).
p458(X,Y,A) :- B is (gcd(100,7) << 10), A = f(h(0,A,17)).
p458(X,Y,C) :- A = f(h(A,C,1)), A = 1.5, A = h(-9223372036854775808,f(B),-7r5), compare(B, B, g(A,c)).
p458(X,Y,A) :- Y = _, Y = B, A is A, Y = C.
sodp_prog(458, head, [X,1.0,Z,U,W], p458(X,1.0,Z), [p458/3]).

:- set_prolog_flag(optimise, true).
p459_q(f(f(c)),_).
p459_q(f(X),1).
p459_q(f(a),Y) :- fail.
p459_q(_,2).
p459(g(2,h(c,B,_)),[b,f(_)]) :- ((p459_q(f(a),_), compare(B, A, f(A))) -> (! -> true) ; (C = g([[]],g(A,C)) ; atomic(C))).
sodp_prog(459, random, [X,Y], p459(X,Y), [p459_q/2,p459/2]).

:- set_prolog_flag(optimise, false).
p460(X,Y,C) :- X = f(h(A,B,[])), B is gcd((7 * 1),1), !.
p460(X,Y,B) :- X = B, C @> f(f(_)).
p460(X,Y,B) :- X = f(C), X = C, A = g(1.5,B).
sodp_prog(460, head, [f(U),g(U,W),Z,U,W], p460(f(U),g(U,W),Z), [p460/3]).

:- set_prolog_flag(optimise, true).
p461_q(123456789012345678901234567890,123456789012345678901234567890).
p461_q(c,1r3) :- !.
p461(A,C) :- throw(ball(_)).
p461(B,f(f(C))) :- (C @< C *-> (e * 100000000000000000000) =\= (2.5 ** 10) ; (-5 rem A) =< truncate(7)).
sodp_prog(461, random, [X,Y], p461(X,Y), [p461_q/2,p461/2]).

:- set_prolog_flag(optimise, true).
p462(A,B,C) :- catch((nb_getval(p462_k2, A), ( nb_setval(p462_k2, f(B)), fail ; true ), ( nb_setval(p462_k, f(C)), fail ; true )), error(E,_), C = e(E)).
p462(x,y,z).
sodp_prog(462, global, [A,B,C], p462(A,B,C), [p462/3]).

:- set_prolog_flag(optimise, false).
p463_q([X|_],2) :- var(X).
p463_q(1.0,1r3).
p463(g(f(A),["ab"]),A) :- ((p463_q(B,C), (p463_q(B,A), number(A))) *-> (findall(C, (fail), A), throw(oops)) ; ((! ; !), \+ (C = f(2)))).
sodp_prog(463, random, [X,Y], p463(X,Y), [p463_q/2,p463/2]).

:- set_prolog_flag(optimise, false).
p464_q(g(a,b),Y).
p464_q(1r3,f(f(c))).
p464_q(1,g(a,b)).
p464_t(A,B) :- call((A, B)).
p464_t(A,B) :- A = 1, atom_length(A, B).
p464(X,Y,E,C,L,Z) :- catch((p464_t(X,Y), fail ; X = after), error(E,_), true).
sodp_prog(464, exc, [X,Y,E,C,L,Z], p464(X,Y,E,C,L,Z), [p464_q/2,p464/6,p464_t/2]).

:- set_prolog_flag(optimise, false).
p465_q([X|_],_) :- nonvar(X).
p465_q([],c).
p465_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), fail, true), true.
p465_i(last,_,_,_,_).
p465(X,S,C,Ex,Z,L,B) :- catch((p465_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(465, cleanup, [X,S,C,Ex,Z,L,B], p465(X,S,C,Ex,Z,L,B), [p465_q/2,p465/7,p465_i/5]).

:- set_prolog_flag(optimise, true).
p466_q(c,f(b)) :- fail.
p466_q(f(X),1r3).
p466_q(a,c).
p466(B,B) :- \+ ((catch((p466_q(_,_)), _, (p466_q(a,B))), p466_q(A,B))).
sodp_prog(466, random, [X,Y], p466(X,Y), [p466_q/2,p466/2]).

:- set_prolog_flag(optimise, true).
p467(0,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
p467(1,A,B,R) :- R is -5.
sodp_prog(467, arith, [N,R], p467(N,2.5,-1,R), [p467/4]).

:- set_prolog_flag(optimise, false).
p468_e(a,a,1).
p468_e(a,b,5).
p468_e(c,a,1).
:- table p468_t/1, p468_u/1.
p468_t(X) :- p468_e(X,Y,_), tnot(p468_t(Y)).
p468_u(a) :- tnot(p468_u(b)).
p468_u(b) :- tnot(p468_u(a)).
p468_u(c) :- fail.
p468(X,T) :- member(X,[a,b,c,d]), call_delays(p468_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(468, tabled, [X,T], p468(X,T), [p468_e/3,p468/2]).

:- set_prolog_flag(optimise, false).
p469_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p469_w(_) :- fail.
p469_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p469_h(K, O) ; Out = [B|O], p469_h(K, O) ).
p469(O,Os,E,B) :- (p469_h(p469_w([2,1]), O), !).
sodp_prog(469, shift, [O,Os,E,B], p469(O,Os,E,B), [p469/4,p469_w/1,p469_h/2]).

:- set_prolog_flag(optimise, false).
p470_q(f(b),123456789012345678901234567890).
p470_q(1r3,2).
p470_q(X,g(a,b)) :- var(X).
p470_q(_,f(b)).
p470(h(f(-1),f(2),g(C,C)),B) :- (p470_q(B,C) -> ((! ; C is ((7 div B) mod ([1] << -1))) -> once((B is (2.5 << -1))) ; p470_q(B,A)) ; p470_q(B,A)).
sodp_prog(470, random, [X,Y], p470(X,Y), [p470_q/2,p470/2]).

:- set_prolog_flag(optimise, true).
p471_q(123456789012345678901234567890,f(b)).
p471_q(123456789012345678901234567890,_).
p471_q(1,b).
p471_t(A,B) :- succ(A, 0).
p471_t(A,B) :- A = 1, p471_q(A,B).
p471(X,Y,E,C,L,Z) :- catch((p471_t(X,Y), fail ; X = after), error(E,_), true).
sodp_prog(471, exc, [X,Y,E,C,L,Z], p471(X,Y,E,C,L,Z), [p471_q/2,p471/6,p471_t/2]).

:- set_prolog_flag(optimise, false).
p472_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p472_w(_) :- throw(end).
p472_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p472_h(K, O) ; Out = [B|O], p472_h(K, O) ).
p472(O,Os,E,B) :- catch(p472_h(p472_w([1,2,3]), O), E, true).
sodp_prog(472, shift, [O,Os,E,B], p472(O,Os,E,B), [p472/4,p472_w/1,p472_h/2]).

:- set_prolog_flag(optimise, false).
p473_q([X|_],g(a,b)) :- !.
p473_q(b,f(a)).
p473_q(X,f(a)) :- var(X).
p473_q(1,1r3).
p473(A,B) :- C = g(g(0,f(c)),f(A)), (throw(ball(_)), p473_q(C,C)).
p473(A,C) :- B = 'A b', call((call((p473_q(C,B))))).
sodp_prog(473, random, [X,Y], p473(X,Y), [p473_q/2,p473/2]).

:- set_prolog_flag(optimise, false).
p474_e(a,b,5).
p474_e(b,a,1).
p474_e(b,b,3).
:- table p474_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p474_t(X,Y,D) :- p474_e(X,Y,D).
p474_t(X,Y,D) :- p474_t(X,Z,D1), p474_e(Z,Y,D2), D is D1+D2.
p474(L) :- findall(X-Y-D, p474_t(X,Y,D), L0), msort(L0, L).
sodp_prog(474, tabled, [L], p474(L), [p474_e/3,p474/1]).

:- set_prolog_flag(optimise, true).
p475_q(f(a),[x]).
p475_q(X,[]) :- var(X).
p475_q(f(a),1.0).
p475_q(f(X),Y).
p475([f(C),[]],C) :- call((call((catch((true), _, (abs(3) =\= gcd(0,2.5))))))).
p475(g(1.0,-7r5),A) :- catch((call(((A = f(f(A)), p475_q(a,_))))), error(E,_), (((A is (truncate(C) rem 0), p475_q(B,_)) -> (B < (0 xor C), p475_q(B,C)) ; catch((A \== A), _, (B = h(_,[2,C],[A,A])))))).
p475(B,A) :- catch(((p475_q(C,C), compare(A, C, B))), error(E,_), ((! *-> B =< (7 mod C) ; compare(C, A, "")))).
sodp_prog(475, random, [X,Y], p475(X,Y), [p475_q/2,p475/2]).

:- set_prolog_flag(optimise, true).
p476(0,A,B,R) :- R is 2.5, R == R, T is R.
p476(1,A,B,R) :- R is 1.
p476(2,A,B,R) :- R is (max(0,(3 * 2.5)) * (truncate(2) - gcd(3,pi))).
sodp_prog(476, arith, [N,R], p476(N,2.5,2,R), [p476/4]).

:- set_prolog_flag(optimise, true).
p477_q(a,123456789012345678901234567890).
p477_q(1.0,1.0).
p477_q(f(a),g(a,b)) :- true.
p477(g('A b',h(B,"",1r3)),1) :- p477_q(B,A).
p477(g(1r3,a),g(17,g(1,1.0))) :- call((fail ; !, p477_q(B,_))).
p477(C,f([-1,17,'A b'|A])) :- A = h(g(g(C,0),h('A b',_,A)),1r3,g(g(C,C),f(0))), (B \= [f(C)] *-> p477_q(B,A) ; true).
sodp_prog(477, random, [X,Y], p477(X,Y), [p477_q/2,p477/2]).

:- set_prolog_flag(optimise, false).
p478_q(123456789012345678901234567890,a) :- fail.
p478_q(a,123456789012345678901234567890).
p478_q(f(a),[x]) :- fail.
p478_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), exit, Z = bound), !.
p478_i(last,_,_,_,_).
p478(X,S,C,Ex,Z,L,B) :- catch((p478_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(478, cleanup, [X,S,C,Ex,Z,L,B], p478(X,S,C,Ex,Z,L,B), [p478_q/2,p478/7,p478_i/5]).

:- set_prolog_flag(optimise, false).
p479(0,A,B,R) :- B < 2, R is (A /\ (max_tagged_integer // float(A))).
p479(1,A,B,R) :- ( R is 2.5 -> true ; R = no ).
p479(2,A,B,R) :- C = (7 rem max_tagged_integer), D is C + 1, R is ((truncate(B) ** 3) /\ 2), R2 = D.
p479(3,A,B,R) :- ( R is (((0 << 3) << 10) / (max(A,2) - (0 >> 7))) -> true ; R = no ).
sodp_prog(479, arith, [N,R], p479(N,3,2,R), [p479/4]).

:- set_prolog_flag(optimise, false).
p480_q(f(a),1).
p480_q(f(X),1r3).
p480_q(_,1.0).
p480("ab",[a,b|T],0) :- true.
p480("ab",b,1).
p480(1,1.0,2) :- true.
p480(h(_,_,d),[H|T],3).
p480(h(a,b,c),h(_,_,d),4) :- !.
sodp_prog(480, index, [K,V,I,Z], p480(K,f(f(c)),I), [p480_q/2,p480/3]).

:- set_prolog_flag(optimise, false).
p481_q([],f(f(c))).
p481_q(f(b),f(a)) :- !.
p481_q(a,g(a,b)).
p481_t(A,B) :- must_be(integer, A).
p481_t(A,B) :- B = x, undefined_p481_x.
p481(X,Y,E,C,L,Z) :- catch((p481_t(X,Y), fail ; X = after), error(E, context(C,_)), true).
sodp_prog(481, exc, [X,Y,E,C,L,Z], p481(X,Y,E,C,L,Z), [p481_q/2,p481/6,p481_t/2]).

:- set_prolog_flag(optimise, false).
p482_q(1r3,b).
p482_q(123456789012345678901234567890,Y).
p482_q(2,g(a,b)).
p482_q(2,[]).
p482(B,A) :- ((p482_q(B,A), p482_q(C,C)) ; p482_q(C,_)).
p482(f([17,C,C]),C) :- p482_q(C,_).
p482(A,A) :- C = [], call((((A == g("",g(C,A)), !) ; !, (p482_q(C,_), p482_q(B,_))))).
sodp_prog(482, random, [X,Y], p482(X,Y), [p482_q/2,p482/2]).

:- set_prolog_flag(optimise, true).
p483(X,Y,C) :- A = a.
p483(X,Y,B) :- Y = b, C is ((1r3 * 0) ** 10), !.
sodp_prog(483, head, [[U|W],g(U,W),Z,U,W], p483([U|W],g(U,W),Z), [p483/3]).

:- set_prolog_flag(optimise, false).
p484_q(X,a) :- nonvar(X).
p484_q(X,_) :- nonvar(X).
p484(A,f(f(-0.0))) :- ((compare(C, B, A) -> true ; B = f(C)) -> (A = "ab", C = g([C,1.0,-9223372036854775808],f(123456789012345678901234567890))) ; (C \=@= f([]) ; p484_q(a,B))).
sodp_prog(484, random, [X,Y], p484(X,Y), [p484_q/2,p484/2]).

:- set_prolog_flag(optimise, true).
p485(0,A,B,R) :- sqrt(2) < (max(A,A) << 2), R is 7.
p485(1,A,B,R) :- ((A >> 100) + cot(-5)) > (max_tagged_integer div sign(A)), R is (((A << -1) << 1) - A).
sodp_prog(485, arith, [N,R], p485(N,2.5,5,R), [p485/4]).

:- set_prolog_flag(optimise, true).
p486_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p486_w(_) :- true.
p486_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p486_h(K, O) ; Out = [B|O], p486_h(K, O) ).
p486(O,Os,E,B) :- (p486_h(p486_w([1,2,3]), O), !).
sodp_prog(486, shift, [O,Os,E,B], p486(O,Os,E,B), [p486/4,p486_w/1,p486_h/2]).

:- set_prolog_flag(optimise, true).
p487_q(X,1.0) :- nonvar(X).
p487_q(2,1) :- !.
p487_q(X,[x]) :- nonvar(X).
p487_q(f(b),f(b)) :- fail.
p487(B,B) :- (fail ; !).
p487(A,f(f(C))) :- C = f(h(g(1.0,C),g(B,1.0),"ab")), \+ (p487_q(_,B)).
p487(C,[]) :- p487_q(B,_).
sodp_prog(487, random, [X,Y], p487(X,Y), [p487_q/2,p487/2]).

:- set_prolog_flag(optimise, false).
p488(0,A,B,R) :- ( R is (100 >> 1) -> true ; R = no ).
p488(1,A,B,R) :- 100 < 2.5, R is min((7 rem succ_x(-5)),2.5).
p488(2,A,B,R) :- catch(R is (max(gcd(100000000000000000000,B),integer(A)) >> inf), error(E,C), R = caught(E,C)).
sodp_prog(488, arith, [N,R], p488(N,3,5,R), [p488/4]).

:- set_prolog_flag(optimise, false).
p489(0,A,B,R) :- catch(R is msb(gcd((2.5 / A),pi)), error(E,C), R = caught(E,C)).
p489(1,A,B,R) :- catch(R is 100000000000000000000, error(E,C), R = caught(E,C)).
sodp_prog(489, arith, [N,R], p489(N,a,2,R), [p489/4]).

:- set_prolog_flag(optimise, false).
p490_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p490_w(_) :- throw(end).
p490_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p490_h(K, O) ; Out = [B|O], p490_h(K, O) ).
p490(O,Os,E,B) :- findall(x, p490_h(p490_w([]), O), Os).
sodp_prog(490, shift, [O,Os,E,B], p490(O,Os,E,B), [p490/4,p490_w/1,p490_h/2]).

:- set_prolog_flag(optimise, true).
p491_q(1.0,[]) :- fail.
p491_q(123456789012345678901234567890,f(a)) :- !.
p491_q(1.0,[x]).
p491_q(123456789012345678901234567890,2).
p491_q(g(a,b),[]).
p491_q(f(b),f(a)).
p491(b,a,0) :- p491_q(a,_).
p491(f(b),f(X),1).
p491(f(f(X)),a,2).
p491([],g(a,X),3) :- !.
sodp_prog(491, index, [K,V,I,Z], p491(f(f(c)),V,I), [p491_q/2,p491/3]).

:- set_prolog_flag(optimise, true).
p492_q(c,2) :- true.
p492_q("ab",b).
p492_q(X,"ab") :- nonvar(X).
p492(B,A) :- C = h(f(-1),f(A),[]), (1r3 >= (C - B) -> p492_q(a,B)).
p492(B,A) :- call(',', p492_q(C,_), !).
sodp_prog(492, random, [X,Y], p492(X,Y), [p492_q/2,p492/2]).

:- set_prolog_flag(optimise, false).
p493_q(g(X,X),f(b)).
p493_q(123456789012345678901234567890,Y) :- true.
p493_q(123456789012345678901234567890,g(a,b)).
p493(A,g(B,A)) :- p493_q(C,A).
p493(f([C|A]),A) :- (catch((B is (100 rem gcd(1,9223372036854775807))), _, (rational(C))), (p493_q(_,A), p493_q(C,B))).
sodp_prog(493, random, [X,Y], p493(X,Y), [p493_q/2,p493/2]).

:- set_prolog_flag(optimise, true).
p494_q(f(b),123456789012345678901234567890).
p494_q(g(a,b),b).
p494_q(b,1.0).
p494(-9223372036854775808,C) :- ((number(C) -> fail ; rational(B)) -> \+ (p494_q(f(a),B))).
p494(A,B) :- ((B is C ; compare(C, A, c)), \+ (var(C))).
sodp_prog(494, random, [X,Y], p494(X,Y), [p494_q/2,p494/2]).

:- set_prolog_flag(optimise, true).
p495_q(123456789012345678901234567890,123456789012345678901234567890).
p495_q(X,g(a,b)) :- nonvar(X).
p495(f(a),a,R), nonvar(X) => R = yes.
p495(X,Z,R), X == a => true.
p495(f(X),K,R), integer(X) => (R = 1 ; R = 2).
sodp_prog(495, ssu, [Z,K,R,Z,W], p495(Z,K,R), [p495_q/2,p495/3]).

:- set_prolog_flag(optimise, true).
p496(0,A,B,R) :- 2 =:= 1, R is 3.
p496(1,A,B,R) :- ( R is (e xor (1 + -5)) -> true ; R = no ).
sodp_prog(496, arith, [N,R], p496(N,_,0.0,R), [p496/4]).

:- set_prolog_flag(optimise, true).
p497_q(1,2).
p497_q(1,"ab").
p497(B,A) :- p497_q(B,B).
p497(A,g([C|C],[C])) :- ((throw(ball(A)) -> (C = 2 ; A = _) ; (B @=< h(g('A b',1r3),[],h(A,_,C)) *-> ! ; p497_q(a,A))) ; ((fail, A is \(succ_x(2.5))) -> (p497_q(1,A) -> compare(C, A, A) ; p497_q(_,C)) ; p497_q(A,_))).
sodp_prog(497, random, [X,Y], p497(X,Y), [p497_q/2,p497/2]).

:- set_prolog_flag(optimise, true).
p498_q(1r3,f(b)).
p498_q(_,"ab").
p498_q([X|_],f(f(c))).
p498(1.5,2) :- A = h(f(C),0,A), (p498_q(B,C) -> (B = [[C],f(B),f(1.0)|A], p498_q(f(a),A))).
p498(f([1.0,B,-0.0|C]),A) :- call(p498_q, C, A).
sodp_prog(498, random, [X,Y], p498(X,Y), [p498_q/2,p498/2]).

:- set_prolog_flag(optimise, true).
p499_q(b,[x]).
p499_q(f(b),123456789012345678901234567890).
p499_q(f(a),1) :- true.
p499_q(f(b),[x]).
p499(f(g(_,A)),B) :- C = f(f), (p499_q(C,A) ; !, p499_q(B,A)).
p499(B,B) :- findall(A, (compare(C, B, 17)), C).
sodp_prog(499, random, [X,Y], p499(X,Y), [p499_q/2,p499/2]).

:- set_prolog_flag(optimise, false).
p500_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p500_w(_) :- throw(end).
p500_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p500_h(K, O) ; Out = [B|O], p500_h(K, O) ).
p500(O,Os,E,B) :- findall(x, p500_h(p500_w([]), O), Os).
sodp_prog(500, shift, [O,Os,E,B], p500(O,Os,E,B), [p500/4,p500_w/1,p500_h/2]).

:- set_prolog_flag(optimise, true).
p501_q(X,Y) :- var(X).
p501_q(c,c).
p501_q(123456789012345678901234567890,[x]).
p501(c,C) :- (p501_q(C,A) ; (!, p501_q(1,_))).
p501(g(b,17),A) :- A = [[1r3,A],-1,"ab"], throw(ball(_)).
sodp_prog(501, random, [X,Y], p501(X,Y), [p501_q/2,p501/2]).

:- set_prolog_flag(optimise, false).
p502(0,A,B,R) :- succ_x(0) =< (truncate(7) + succ_x(A)), R is ((msb(A) << -1) // float([1])).
p502(1,A,B,R) :- C = \(A), D is C + 1, R is (((2 /\ 0) rem (0 / 1)) + (cot(1) ** 0)), R2 = D.
sodp_prog(502, arith, [N,R], p502(N,1r3,-1,R), [p502/4]).

:- set_prolog_flag(optimise, false).
p503_q(2,1.0).
p503_q(123456789012345678901234567890,Y).
p503_q(b,123456789012345678901234567890) :- true.
p503_q(X,_) :- nonvar(X).
p503(B,h(g(A,123456789012345678901234567890),A,-9223372036854775808)) :- p503_q(C,A).
p503(B,h([""],[A,B],g(A,-7r5))) :- catch(((true, p503_q(_,_))), _, ((C = f(g(f,A)) -> A = B))).
sodp_prog(503, random, [X,Y], p503(X,Y), [p503_q/2,p503/2]).

:- set_prolog_flag(optimise, false).
p504_q(X,[x]) :- nonvar(X).
p504_q(g(X,X),[]).
p504(_,a,R), X > 0 => !, R = c.
p504(g(X,Y),_,R) => fail.
sodp_prog(504, ssu, [[1,2],K,R,Z,W], p504([1,2],K,R), [p504_q/2,p504/3]).

:- set_prolog_flag(optimise, false).
p505_q(2,[x]).
p505_q(f(a),c).
p505(f(c),f(f(C))) :- (((nonvar(C) *-> nonvar(B) ; C = h(h(A,C,B),_,h(A,1.0,A))) *-> (p505_q(C,B) *-> atomic(C) ; C = "ab") ; (p505_q(1,A) -> fail)) ; (throw(ball(_)) -> (true ; C = -9223372036854775808))).
sodp_prog(505, random, [X,Y], p505(X,Y), [p505_q/2,p505/2]).

:- set_prolog_flag(optimise, false).
p506_q(f(b),"ab").
p506_q(g(X,X),[x]).
p506_q([],Y).
p506([f(A),A,f(17)],C) :- (call((fail ; !, p506_q(B,B))) -> findall(C, (\+ (p506_q(A,_))), B)).
sodp_prog(506, random, [X,Y], p506(X,Y), [p506_q/2,p506/2]).

:- set_prolog_flag(optimise, true).
p507_q(123456789012345678901234567890,f(a)).
p507_q(1r3,f(f(c))).
p507_q([],f(f(c))).
p507_q([x],1).
p507_q(f(f(c)),_).
p507(123456789012345678901234567890,b,0).
p507([a,b|T],g(a,X),1).
p507(b,[a],2).
sodp_prog(507, index, [K,V,I,Z], p507(K,1r3,I), [p507_q/2,p507/3]).

:- set_prolog_flag(optimise, true).
p508(X,Y,f(f('A b'))) :- Y = [g(B,a),[C],-0.0], A = -9223372036854775808.
p508(X,Y,C) :- A = g([B,1|A],f(17)), Y = g(A,g([],123456789012345678901234567890)), B = 2.
sodp_prog(508, head, [X,Y,Z,U,W], p508(X,Y,Z), [p508/3]).

:- set_prolog_flag(optimise, false).
p509_e(a,a,1).
p509_e(b,a,4).
p509_e(b,b,2).
:- table p509_t/2 as subsumptive.
p509_t(X,Y) :- p509_e(X,Y,_).
p509_t(X,Y) :- p509_e(X,Z,_), p509_t(Z,Y).
p509(L,M) :- findall(x, p509_t(_,_), L), findall(Y, p509_t(b,Y), M0), sort(M0, M).
sodp_prog(509, tabled, [L,M], p509(L,M), [p509_e/3,p509/2]).

:- set_prolog_flag(optimise, true).
p510_q(f(a),[]).
p510_q(123456789012345678901234567890,123456789012345678901234567890).
p510_q(1r3,1r3).
p510(C,1.5) :- (call(((p510_q(B,B), atomic(B)))) ; !, (throw(ball(_)), (p510_q(C,_) ; !, p510_q(a,_)))).
sodp_prog(510, random, [X,Y], p510(X,Y), [p510_q/2,p510/2]).

:- set_prolog_flag(optimise, false).
p511_q(X,"ab") :- var(X).
p511_q(X,b) :- var(X).
p511(C,A) :- call(((C = b, true))).
p511(17,h(B,'A b',f(B))) :- ((B = b, B = f), (2 =< float(7), C = g(g(A,f),B))).
p511(B,B) :- A = -7r5, p511_q(A,_).
sodp_prog(511, random, [X,Y], p511(X,Y), [p511_q/2,p511/2]).

:- set_prolog_flag(optimise, true).
p512_q(1r3,f(b)).
p512_q(f(f(c)),f(a)).
p512_q(1.0,[x]).
p512_q(X,f(a)) :- nonvar(X).
p512(A,A) :- p512_q(B,A).
p512(g(h(B,1.0,C),g(_,-1)),g(17,[C])) :- C = 1, p512_q(B,A).
sodp_prog(512, random, [X,Y], p512(X,Y), [p512_q/2,p512/2]).

:- set_prolog_flag(optimise, true).
p513_e(a,a,3).
p513_e(a,b,3).
p513_e(b,a,4).
:- table p513_t/2 as subsumptive.
p513_t(X,Y) :- p513_e(X,Y,_).
p513_t(X,Y) :- p513_e(X,Z,_), p513_t(Z,Y).
p513(L,M) :- findall(x, p513_t(_,b), L), findall(Y, p513_t(Y,Y), M0), sort(M0, M).
sodp_prog(513, tabled, [L,M], p513(L,M), [p513_e/3,p513/2]).

:- set_prolog_flag(optimise, false).
p514_q(f(a),2).
p514_q(b,f(a)).
p514_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, !, writeq_x = writeq_x), !.
p514_i(last,_,_,_,_).
p514(X,S,C,Ex,Z,L,B) :- catch((p514_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(514, cleanup, [X,S,C,Ex,Z,L,B], p514(X,S,C,Ex,Z,L,B), [p514_q/2,p514/7,p514_i/5]).

:- set_prolog_flag(optimise, false).
p515_q(a,c).
p515_q([x],1.0) :- fail.
p515(g(X,X),K,R), X == a => !, R = c.
p515(g(X,X),K,R), X \== Y => p515_q(X,R).
sodp_prog(515, ssu, [Z,K,R,Z,W], p515(Z,K,R), [p515_q/2,p515/3]).

:- set_prolog_flag(optimise, true).
p516_q(f(f(c)),2).
p516_q(_,f(f(c))).
p516_q(_,2).
p516_q([],123456789012345678901234567890) :- true.
p516_q(g(a,b),1).
p516_q(g(X,X),f(a)) :- fail.
p516(a,f(a),0) :- !.
p516(X,"ab",1) :- true.
p516(123456789012345678901234567890,f(b),2).
p516(1,1r3,3).
p516(f(X),f(X),4).
sodp_prog(516, index, [K,V,I,Z], p516(K,c,I), [p516_q/2,p516/3]).

:- set_prolog_flag(optimise, false).
p517_q([X|_],1) :- var(X).
p517_q(1.0,f(a)).
p517(g(X,X),K,R), atom(X) => fail.
p517([H|T],_,R), X == a => R = f(X,Y).
p517(f(X),a,R), nonvar(X) => !, R = c.
p517(1,K,R), (X == a ; X == b) => true.
sodp_prog(517, ssu, [f(a),K,R,Z,W], p517(f(a),K,R), [p517_q/2,p517/3]).

:- set_prolog_flag(optimise, true).
p518_q(X,1.0) :- nonvar(X).
p518_q(a,1r3).
p518_q(X,c) :- var(X).
p518(B,C) :- call(->, p518_q(B,_), true).
p518(g(-9223372036854775808,h(C,_,A)),C) :- ((findall(A, (p518_q(B,A)), A) ; (C @> f(C), string(B))) ; ((p518_q(_,C), A is ((7 /\ 2) /\ A)), p518_q(A,_))).
p518(C,C) :- (p518_q(C,A) ; compare(A, B, A)).
sodp_prog(518, random, [X,Y], p518(X,Y), [p518_q/2,p518/2]).

:- set_prolog_flag(optimise, true).
p519_e(b,d,4).
p519_e(c,a,1).
p519_e(c,c,3).
p519_e(d,b,5).
:- table p519_t/2 as subsumptive.
p519_t(X,Y) :- p519_e(X,Y,_).
p519_t(X,Y) :- p519_e(X,Z,_), p519_t(Z,Y).
p519(L,M) :- findall(x, p519_t(a,_), L), findall(Y, p519_t(a,b), M0), sort(M0, M).
sodp_prog(519, tabled, [L,M], p519(L,M), [p519_e/3,p519/2]).

:- set_prolog_flag(optimise, true).
:- set_prolog_flag(double_quotes, codes).
p520("ab", X) :- X = "cd".
p520(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(520, flags, [A,B], p520(A,B), [p520/2]).

:- set_prolog_flag(optimise, false).
p521_q(f(a),[x]).
p521_q(X,f(f(c))) :- var(X).
p521_q([],f(a)).
p521_q(123456789012345678901234567890,f(b)).
p521(f(h(C,B,-9223372036854775808)),B) :- A = 'A b', \+ (A = g(g('A b',_),g("ab",-1))).
p521(A,C) :- (((gcd(0,3) < integer(3), p521_q(C,A)) -> (A is integer(0), B = f(A)) ; p521_q(B,_)) ; (p521_q(B,_), catch((p521_q(A,C)), _, (!)))).
p521(g(f(C),1.5),f(g(1.5,1.0))) :- A = A, ((is_list(A) ; max_tagged_integer =< (3 ** 3)), (p521_q(B,B) ; (A ^ 1) =:= (100 >> "a"))).
sodp_prog(521, random, [X,Y], p521(X,Y), [p521_q/2,p521/2]).

:- set_prolog_flag(optimise, true).
p522(0,A,B,R) :- R is ((A << 2) >> (-5 /\ -5)).
p522(1,A,B,R) :- catch(R is (((3 << -1) >> (7 / 2.5)) mod cot(min(1,100))), error(E,C), R = caught(E,C)).
p522(2,A,B,R) :- A < A, R is B.
sodp_prog(522, arith, [N,R], p522(N,1,-1,R), [p522/4]).

:- set_prolog_flag(optimise, true).
p523_q([X|_],b).
p523_q(g(a,b),Y) :- !.
p523(f([2,B,_|C]),A) :- A = C, (catch((p523_q(C,B)), _, (B is 0)), catch((compare(B, B, f([]))), _, ((C + B) =\= A))).
sodp_prog(523, random, [X,Y], p523(X,Y), [p523_q/2,p523/2]).

:- set_prolog_flag(optimise, false).
p524_q(c,1r3).
p524_q(f(X),Y).
p524_q(X,c) :- var(X).
p524_q(1r3,1).
p524_q([X|_],[x]).
p524(f(X),h(_,_,d),0) :- p524_q(a,_).
p524(X,[a],1).
p524(g(X,b),f(f(X)),2).
sodp_prog(524, index, [K,V,I,Z], p524(K,V,I), [p524_q/2,p524/3]).

:- set_prolog_flag(optimise, true).
p525(A,B,C) :- catch((b_setval(p525_k2, [-9223372036854775808,f(1)]), nb_getval(p525_k2, B), ( b_setval(p525_k2, f(C)), fail ; true )), error(E,_), C = e(E)).
p525(x,y,z).
sodp_prog(525, global, [A,B,C], p525(A,B,C), [p525/3]).

:- set_prolog_flag(optimise, false).
p526_q(1,a).
p526_q([X|_],1.0).
p526_q(b,123456789012345678901234567890).
p526_q(X,123456789012345678901234567890) :- var(X).
p526_q(X,a) :- var(X).
p526(1.0,f(b),0) :- p526_q(a,_).
p526(123456789012345678901234567890,[a],1).
sodp_prog(526, index, [K,V,I,Z], p526(1.0,V,I), [p526_q/2,p526/3]).

:- set_prolog_flag(optimise, false).
p527_e(a,a,1).
p527_e(a,b,1).
p527_e(b,b,2).
:- table p527_t/2.
p527_t(X,Y) :- p527_e(X,Y,_).
p527_t(X,Y) :- p527_t(X,Z), p527_t(Z,Y).
p527(L) :- findall(X-Y, (p527_t(X,Y)), L0), sort(L0, L).
p527_c(X,Y) :- p527_t(X,X).
sodp_prog(527, tabled, [L,M], (p527(L), findall(X-Y, p527_c(X,Y), M0), sort(M0,M)), [p527_e/3,p527/1]).

:- set_prolog_flag(optimise, true).
p528_q(g(X,X),f(b)).
p528_q(g(a,b),1r3).
p528_q(g(a,b),123456789012345678901234567890).
p528_q(b,1.0).
p528(B,B) :- B = f(-1), call(((! ; (B div nan) =:= C))).
p528(A,C) :- \+ (fail).
sodp_prog(528, random, [X,Y], p528(X,Y), [p528_q/2,p528/2]).

:- set_prolog_flag(optimise, false).
p529_e(a,b,5).
p529_e(b,a,1).
p529_e(b,b,4).
:- table p529_t(+,+,-).
p529_t(X,Y,D) :- p529_e(X,Y,D).
p529_t(X,Y,D) :- p529_t(X,Z,D1), p529_e(Z,Y,D2), D is D1+D2.
p529(L) :- findall(X-Y-D, p529_t(X,Y,D), L0), msort(L0, L).
sodp_prog(529, tabled, [L], p529(L), [p529_e/3,p529/1]).

:- set_prolog_flag(optimise, false).
p530_q(f(X),c).
p530_q("ab",Y).
p530_q(2,"ab").
p530(A,B) :- (catch((var(C)), E, (true)) -> forall(p530_q(C,_), (var(C))) ; (p530_q(A,B), B = A)).
p530(C,C) :- B = g(1r3,f(1r3)), (compare(C, C, h(C,C,b)), B is gcd(min(B,2.5),max_tagged_integer)).
sodp_prog(530, random, [X,Y], p530(X,Y), [p530_q/2,p530/2]).

:- set_prolog_flag(optimise, false).
p531_q(X,"ab") :- nonvar(X).
p531_q(g(X,X),f(f(c))).
p531_q(a,1).
p531_q(f(f(c)),b).
p531(1r3,h(B,-0.0,h(0,B,_))) :- (((C = -7r5 ; !, fail) -> forall(p531_q(B,A), (p531_q(f(a),C))) ; \+ (p531_q(A,A))), catch(((B = h([],C,-1) -> compare(C, C, g(B,B)) ; true)), E, (catch((p531_q(a,C)), E, (!))))).
sodp_prog(531, random, [X,Y], p531(X,Y), [p531_q/2,p531/2]).

:- set_prolog_flag(optimise, true).
p532_q(f(f(c)),a).
p532_q([X|_],c).
p532_q(123456789012345678901234567890,[x]).
p532_q(_,f(f(c))).
p532(1r3,"ab",0) :- !.
p532(1.0,X,1).
p532(f(f(X)),[],2).
p532([a,b|T],1r3,3).
p532(1r3,123456789012345678901234567890,4) :- !.
sodp_prog(532, index, [K,V,I,Z], p532(K,c,I), [p532_q/2,p532/3]).

:- set_prolog_flag(optimise, true).
p533_q([x],1.0).
p533_q(X,1.0) :- nonvar(X).
p533([H|T],Z,R), X \== Y => R = H-T.
p533(f(a),Z,R), X = Y => fail.
sodp_prog(533, ssu, [1,K,R,Z,W], p533(1,K,R), [p533_q/2,p533/3]).

:- set_prolog_flag(optimise, false).
p534_q(b,f(f(c))).
p534_q(b,Y) :- fail.
p534_q(2,_) :- !.
p534(B,A) :- C = A, \+ (p534_q(C,C)).
p534(C,B) :- throw(oops).
sodp_prog(534, random, [X,Y], p534(X,Y), [p534_q/2,p534/2]).

:- set_prolog_flag(optimise, true).
p535(X,Y,C) :- X = A.
p535(X,Y,g(h(-1,-1,B),h(C,1.0,c))) :- X = f('A b'), Y = [-7r5,C,C|B], compare(A, C, g(C,C)), A = 1.5.
sodp_prog(535, head, [1r3,g(f(f),h(1.0,_,'A b')),Z,U,W], p535(1r3,g(f(f),h(1.0,_,'A b')),Z), [p535/3]).

:- set_prolog_flag(optimise, false).
p536_q(1r3,1).
p536_q("ab",g(a,b)).
p536_q([X|_],b).
p536(B,B) :- B = A, p536_q(B,B).
p536(f(2),C) :- B = f(2), (B = 1, compare(B, B, [C,"ab",c])).
sodp_prog(536, random, [X,Y], p536(X,Y), [p536_q/2,p536/2]).

:- set_prolog_flag(optimise, false).
p537_q(g(X,X),2).
p537_q(g(X,X),2).
p537_q(b,b).
p537_t(A,B) :- must_be(integer, A).
p537_t(A,B) :- A = 1, throw(_).
p537(X,Y,E,C,L,Z) :- catch(catch(p537_t(X,Y), ball(E), throw(again(x))), again(Z), true).
sodp_prog(537, exc, [X,Y,E,C,L,Z], p537(X,Y,E,C,L,Z), [p537_q/2,p537/6,p537_t/2]).

:- set_prolog_flag(optimise, true).
p538_q(c,a).
p538_q(X,1) :- var(X).
p538_q(g(X,X),1r3) :- !.
p538_q(X,f(f(c))) :- nonvar(X).
p538(B,[123456789012345678901234567890]) :- B = h(f(2),[],c), call(p538_q, A, A).
sodp_prog(538, random, [X,Y], p538(X,Y), [p538_q/2,p538/2]).

:- set_prolog_flag(optimise, true).
:- set_prolog_flag(double_quotes, string).
p539("ab", X) :- X = "cd".
p539(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(539, flags, [A,B], p539(A,B), [p539/2]).

:- set_prolog_flag(optimise, false).
p540_q(123456789012345678901234567890,b).
p540_q(f(X),_).
p540_q(X,_) :- var(X).
p540_q([],1r3).
p540_q([X|_],"ab") :- fail.
p540_q(X,Y) :- var(X).
p540([H|T],123456789012345678901234567890,0).
p540(b,[a,b|T],1).
sodp_prog(540, index, [K,V,I,Z], p540(K,f(a),I), [p540_q/2,p540/3]).

:- set_prolog_flag(optimise, true).
p541_e(a,a,3).
p541_e(b,d,2).
p541_e(d,b,3).
p541_e(d,d,2).
:- table p541_t/1, p541_u/1.
p541_t(X) :- p541_e(X,Y,_), tnot(p541_t(Y)).
p541_u(X) :- member(X,[a,b]), tnot(p541_u(X)).
p541(X,T) :- member(X,[a,b,c,d]), call_delays(p541_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(541, tabled, [X,T], p541(X,T), [p541_e/3,p541/2]).

:- set_prolog_flag(optimise, true).
p542_q(_,[x]).
p542_q([X|_],f(a)).
p542([[C],f(a),g(B,[])],g(f(c),g(A,""))) :- (((A = h(B,f,B) -> fail), forall(p542_q(A,C), (compare(C, A, -0.0)))), (throw(oops) *-> findall(B, (B \== [A]), L) ; (C is -5, C @> C))).
p542(h(f(A),f(-7r5),[]),f(B)) :- (\+ (p542_q(A,A)), findall(A, (p542_q(A,B)), A)).
sodp_prog(542, random, [X,Y], p542(X,Y), [p542_q/2,p542/2]).

:- set_prolog_flag(optimise, true).
p543_q(_,g(a,b)) :- !.
p543_q(g(a,b),c).
p543(0,f) :- B = B, (p543_q(C,A), p543_q(1,A)).
sodp_prog(543, random, [X,Y], p543(X,Y), [p543_q/2,p543/2]).

:- set_prolog_flag(optimise, true).
p544_q([X|_],a) :- var(X).
p544_q(g(a,b),1).
p544_q(f(X),g(a,b)).
p544(h("",g(B,b),f(f)),C) :- call((p544_q(C,C))).
p544(A,C) :- (compare(C, B, g(b,B)) -> A = B ; B = g(g(f,17),B)).
p544(A,A) :- B = [[0,f],g("ab",B),-7r5], call(((catch((B = f(f(2))), _, (fail)), call((A @=< 17))))).
sodp_prog(544, random, [X,Y], p544(X,Y), [p544_q/2,p544/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p545_d/1.
p545_d(0).
p545_d(1).
p545_d(2).
p545_d(3).
p545_w(0) :- !.
p545_w(N) :- ( p545_d(_), retract(p545_d(1)), fail ; true ), M is N - 1, p545_w(M).
p545(L,M) :- p545_w(2), findall(Y, p545_d(Y), L), M = x.
sodp_prog(545, luv, [L,M], p545(L,M), [p545/2]).

:- set_prolog_flag(optimise, true).
p546_q(g(X,X),f(a)) :- fail.
p546_q([],[]) :- !.
p546_q(a,2).
p546(g(g([],-1),g(0,A)),h(f(1.0),C,b)) :- B = 2, (p546_q(A,B) -> ((A = [g(A,_),"ab"|C] -> p546_q(a,_) ; p546_q(B,A)), (rational(C), p546_q(A,C)))).
p546(B,'A b') :- ((C = g(A,f) ; !, true), (fail -> B is (truncate(1) << 1) ; A = g(g(C,C),h(C,B,A)))).
sodp_prog(546, random, [X,Y], p546(X,Y), [p546_q/2,p546/2]).

:- set_prolog_flag(optimise, true).
p547_q(X,1r3) :- var(X).
p547_q(f(a),[]).
p547("ab",B) :- B = g(['A b',h(C,C,[]),2],b), findall(B, (p547_q(C,A)), L).
sodp_prog(547, random, [X,Y], p547(X,Y), [p547_q/2,p547/2]).

:- set_prolog_flag(optimise, false).
p548_q(f(X),2).
p548_q(b,1.0).
p548_q(g(X,X),[x]).
p548_q(123456789012345678901234567890,[x]).
p548(B,A) :- call((B =@= f(b))).
sodp_prog(548, random, [X,Y], p548(X,Y), [p548_q/2,p548/2]).

:- set_prolog_flag(optimise, true).
:- set_prolog_flag(double_quotes, codes).
p549("ab", X) :- X = "cd".
p549(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(549, flags, [A,B], p549(A,B), [p549/2]).

:- set_prolog_flag(optimise, true).
p550(0,A,B,R) :- R is 100.
p550(1,A,B,R) :- R is ((3 << 2) /\ max(msb(B),float(2.5))).
p550(2,A,B,R) :- catch(R is gcd(integer(0),(A rem abs(A))), error(E,C), R = caught(E,C)).
sodp_prog(550, arith, [N,R], p550(N,_,5,R), [p550/4]).

:- set_prolog_flag(optimise, false).
p551_q(X,1r3) :- nonvar(X).
p551_q(f(X),f(a)).
p551(X,K,R), p551_q(X,_) => throw(ball(X)).
?=>((p551("ab",a,R), integer(X)), (R = H-T)).
?=>((p551(f(a),_,R), X == a), (throw(ball(X)))).
sodp_prog(551, qssu, [1.0,K,R,Z,W], p551(1.0,K,R), [p551_q/2,p551/3]).

:- set_prolog_flag(optimise, false).
p552(0,A,B,R) :- -5 =< ((2.5 // 2.5) / (A // 0)), R is 1.5.
p552(1,A,B,R) :- R is 2.
p552(2,A,B,R) :- B < 0, R is (gcd((7 rem -5),(2 - A)) << 1).
p552(3,A,B,R) :- catch(R is (-5 << 0), error(E,C), R = caught(E,C)).
sodp_prog(552, arith, [N,R], p552(N,_,0.0,R), [p552/4]).

:- set_prolog_flag(optimise, true).
p553(X,Y,B) :- X = A.
p553(X,Y,"") :- X = 0, X = g(h(B,A,2),1), \(A) > integer(100), Y = _.
p553(X,Y,B) :- A = [f(-0.0),[1.5,B,[]]], !, A = b, X = g(B,f(-7r5)).
sodp_prog(553, head, [[U|W],g(U,W),Z,U,W], p553([U|W],g(U,W),Z), [p553/3]).

:- set_prolog_flag(optimise, true).
p554_q(c,f(b)).
p554_q(1.0,1r3) :- !.
p554(f([B,-9223372036854775808,A]),[h(A,A,b),g(c,1.0)|C]) :- B = [B|A], (call(((C < (A / B) -> true ; p554_q(f(a),_)))) ; ((p554_q(a,A) *-> (C - 2) =:= (2.5 ^ -1) ; compare(B, A, -1)) ; (C = [B,[C,"",C]] *-> fail ; p554_q(a,_)))).
sodp_prog(554, random, [X,Y], p554(X,Y), [p554_q/2,p554/2]).

:- set_prolog_flag(optimise, false).
p555_q(f(X),1.0).
p555_q(X,f(f(c))) :- var(X).
p555_q(b,f(f(c))).
p555(A,f(f)) :- (float(C) -> C == B ; 7 =:= max(2.5,1)).
p555(C,f([1.5,A])) :- A = 2, (fail ; atom(C)).
sodp_prog(555, random, [X,Y], p555(X,Y), [p555_q/2,p555/2]).

:- set_prolog_flag(optimise, true).
p556(X,Y,B) :- X = h(g(C,17),h(C,a,A),g(1.0,[])), !, A = B, Y = a.
p556(X,Y,g(h(f(A),f(-7r5),B),[B,f(B),[C,B,B]])) :- B is (C rem B), !, A = [0,[c,-9223372036854775808]|A], A = f(['A b'|C]), Y = g(g(1.0,-9223372036854775808),h("",C,a)).
p556(X,Y,C) :- X = 2, A = h(g(A,f),-1,[a,-7r5,C]), C is (1.5 ** 1).
sodp_prog(556, head, [X,Y,Z,U,W], p556(X,Y,Z), [p556/3]).

:- set_prolog_flag(optimise, true).
p557_q(f(f(c)),g(a,b)).
p557_q("ab",123456789012345678901234567890) :- true.
p557_q([],f(a)).
p557_q(a,123456789012345678901234567890).
p557(C,B) :- findall(C, (findall(A, ((! *-> p557_q(f(a),B) ; p557_q(f(a),_))), B)), L).
p557(C,C) :- (true -> p557_q(_,B) ; C is 2).
p557(A,A) :- (p557_q(A,B), A = C).
sodp_prog(557, random, [X,Y], p557(X,Y), [p557_q/2,p557/2]).

:- set_prolog_flag(optimise, true).
p558(X,Y,C) :- X = g(B,0), B @< g(123456789012345678901234567890,c), !, Y = "", A = g(f(C),h(A,C,-9223372036854775808)).
p558(X,Y,B) :- Y = g(f([]),g(1,-9223372036854775808)), float(A).
sodp_prog(558, head, [f(U),Y,Z,U,W], p558(f(U),Y,Z), [p558/3]).

:- set_prolog_flag(optimise, true).
p559(X,Y,C) :- Y = 1, Y = _, X = A.
p559(X,Y,C) :- integer(A), X = f([1,B,B|C]), A = [f(C),g(A,'A b')], Y = g(g("",1.0),g(C,A)).
sodp_prog(559, head, [f(1),-0.0,Z,U,W], p559(f(1),-0.0,Z), [p559/3]).

:- set_prolog_flag(optimise, true).
p560_q(123456789012345678901234567890,f(a)).
p560_q([X|_],"ab").
p560_q([x],[x]).
p560_t(A,B) :- number_codes(A, "3x").
p560_t(A,B) :- A = 1, length(A, a).
p560(X,Y,E,C,L,Z) :- catch(findall(X-Y, p560_t(X,Y), L), E, true).
sodp_prog(560, exc, [X,Y,E,C,L,Z], p560(X,Y,E,C,L,Z), [p560_q/2,p560/6,p560_t/2]).

:- set_prolog_flag(optimise, true).
p561_q(1r3,b) :- fail.
p561_q(f(f(c)),1).
p561_q(X,1.0) :- var(X).
p561([A],h(C,[2],A)) :- p561_q(A,B).
p561(B,C) :- (A =@= B *-> B = f([B]) ; B is inf).
sodp_prog(561, random, [X,Y], p561(X,Y), [p561_q/2,p561/2]).

:- set_prolog_flag(optimise, false).
p562_q(f(b),123456789012345678901234567890) :- fail.
p562_q(f(a),f(f(c))).
p562_q(f(b),g(a,b)).
p562_q(f(b),g(a,b)) :- true.
p562("",A) :- C = f, (A = C, !).
p562(A,h(17,B,f('A b'))) :- p562_q(B,A).
p562(_,B) :- A = f, throw(B).
sodp_prog(562, random, [X,Y], p562(X,Y), [p562_q/2,p562/2]).

:- set_prolog_flag(optimise, false).
p563(X,Y,1.5) :- X = h(g(2,C),f(1.0),f(B)).
p563(X,Y,B) :- X = f(B), Y = g(2,c), Y = C.
sodp_prog(563, head, [f(U),Y,Z,U,W], p563(f(U),Y,Z), [p563/3]).

:- set_prolog_flag(optimise, false).
p564_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p564_w(_) :- fail.
p564_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p564_h(K, O) ; Out = [B|O], p564_h(K, O) ).
p564(O,Os,E,B) :- catch(p564_h(p564_w([]), O), E, true).
sodp_prog(564, shift, [O,Os,E,B], p564(O,Os,E,B), [p564/4,p564_w/1,p564_h/2]).

:- set_prolog_flag(optimise, true).
p565_t(X,Y) :- f(X,Y) = f(g(Y),1).
p565(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, true), ( catch(p565_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(565, flags, [R,E], p565(R,E), [p565/2,p565_t/2]).

:- set_prolog_flag(optimise, false).
p566_q(123456789012345678901234567890,123456789012345678901234567890) :- true.
p566_q([],f(f(c))) :- !.
p566_q(b,a).
p566_q(g(X,X),f(a)).
p566_q(b,f(b)).
p566([],[a,b|T],0).
p566(g(X,b),g(a,X),1) :- !.
p566(b,g(X,b),2).
sodp_prog(566, index, [K,V,I,Z], p566(K,V,I), [p566_q/2,p566/3]).

:- set_prolog_flag(optimise, false).
p567_q(_,[]).
p567_q(g(a,b),b).
p567(g(X,X),K,R) => R = yes.
p567(a,K,R), p567_q(X,_) => fail.
p567(g(X,X),a,R), integer(X) => R = yes.
sodp_prog(567, ssu, [1.0,K,R,Z,W], p567(1.0,K,R), [p567_q/2,p567/3]).

:- set_prolog_flag(optimise, false).
p568_q("ab",a).
p568_q(g(X,X),Y) :- !.
p568_q([x],_).
p568_q([X|_],1).
p568_q(f(X),b).
p568([],f(X),0) :- true.
p568(1.0,[],1) :- !.
sodp_prog(568, index, [K,V,I,Z], p568(h(Z,b,d),f(f(c)),I), [p568_q/2,p568/3]).

:- set_prolog_flag(optimise, true).
p569_q(2,[x]).
p569_q(f(b),[x]).
p569([H|T],a,R) => R = f(X,Y).
p569("ab",Z,R), atom(X) => p569_q(X,R).
p569(g(X,Y),a,R), p569_q(X,_) => (R = 1 ; R = 2).
sodp_prog(569, ssu, [[],K,R,Z,W], p569([],K,R), [p569_q/2,p569/3]).

:- set_prolog_flag(optimise, true).
p570_q(2,_) :- !.
p570_q([X|_],_).
p570_q(f(b),_).
p570_q(f(b),123456789012345678901234567890).
p570(A,C) :- (p570_q(f(a),A) ; true).
p570(B,[[C,A|C],f(a),B]) :- C = C, throw(oops).
p570(B,g(g(1,A),g(A,1r3))) :- (true, C = h('A b',1,f(-7r5))).
sodp_prog(570, random, [X,Y], p570(X,Y), [p570_q/2,p570/2]).

:- set_prolog_flag(optimise, true).
p571(0,A,B,R) :- (B ** 10) =:= cot((0 / A)), R is A.
p571(1,A,B,R) :- R is 2.
p571(2,A,B,R) :- ( R is (max(-5,(1r3 / B)) * ((random_float_x - -5) // (1 div 3))) -> true ; R = no ).
p571(3,A,B,R) :- R is ((B - 1) xor msb((1r3 // A))).
sodp_prog(571, arith, [N,R], p571(N,1,0,R), [p571/4]).

:- set_prolog_flag(optimise, true).
p572_q(X,_) :- var(X).
p572_q(X,_) :- var(X).
p572_q(2,b) :- fail.
p572(B,C) :- A = f(C), p572_q(A,B).
p572(A,B) :- ((p572_q(A,B) ; call(p572_q, C, C)) ; !, ((p572_q(C,A), p572_q(a,C)), (compare(A, A, C), p572_q(B,_)))).
p572(-9223372036854775808,g("ab",g(B,'A b'))) :- C = 0, call((p572_q(B,_), !)).
sodp_prog(572, random, [X,Y], p572(X,Y), [p572_q/2,p572/2]).

:- set_prolog_flag(optimise, false).
p573_q(_,123456789012345678901234567890) :- true.
p573_q([X|_],b).
p573_q(X,c) :- var(X).
p573_q([X|_],1) :- !.
p573(f(f(X)),a,0) :- p573_q(a,_).
p573(a,h(a,b,c),1).
p573(X,g(X,b),2) :- !.
p573("ab",b,3).
p573([H|T],g(X,b),4).
sodp_prog(573, index, [K,V,I,Z], p573(K,1.0,I), [p573_q/2,p573/3]).

:- set_prolog_flag(optimise, false).
p574_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p574_w(_) :- throw(end).
p574_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p574_h(K, O) ; Out = [B|O], p574_h(K, O) ).
p574(O,Os,E,B) :- findall(x, p574_h(p574_w([]), O), Os).
sodp_prog(574, shift, [O,Os,E,B], p574(O,Os,E,B), [p574/4,p574_w/1,p574_h/2]).

:- set_prolog_flag(optimise, true).
p575(0,A,B,R) :- C = (7 * A), D is C + 1, R is gcd(3,A), R2 = D.
p575(1,A,B,R) :- 7 =< sqrt(random_float_x), R is B.
p575(2,A,B,R) :- R is 100.
sodp_prog(575, arith, [N,R], p575(N,3,0.0,R), [p575/4]).

:- set_prolog_flag(optimise, false).
p576(A,B,C) :- catch((nb_getval(p576_k2, A), b_setval(p576_k, g(g(B,B),B)), C = 'A b'), error(E,_), C = e(E)).
p576(x,y,z).
sodp_prog(576, global, [A,B,C], p576(A,B,C), [p576/3]).

:- set_prolog_flag(optimise, false).
p577_q(X,g(a,b)) :- var(X).
p577_q(X,c) :- var(X).
p577_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, member(X,[1,2,3]), exit, true), true.
p577_i(last,_,_,_,_).
p577(X,S,C,Ex,Z,L,B) :- catch((p577_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(577, cleanup, [X,S,C,Ex,Z,L,B], p577(X,S,C,Ex,Z,L,B), [p577_q/2,p577/7,p577_i/5]).

:- set_prolog_flag(optimise, true).
p578_q(_,[x]) :- fail.
p578_q(f(b),1r3).
p578_q("ab",f(a)).
p578_t(A,B) :- A = f(B), throw(A).
p578_t(A,B) :- A = 1, number_codes(A, "3x").
p578(X,Y,E,C,L,Z) :- catch(catch(p578_t(X,Y), error(E, context(C,_)), throw(again(x))), again(Z), true).
sodp_prog(578, exc, [X,Y,E,C,L,Z], p578(X,Y,E,C,L,Z), [p578_q/2,p578/6,p578_t/2]).

:- set_prolog_flag(optimise, true).
p579_q(g(X,X),123456789012345678901234567890).
p579_q(1,b) :- !.
p579_q(f(X),"ab") :- !.
p579(A,h([A|B],_,b)) :- call(->, p579_q(A,_), true).
p579(C,C) :- A = f(f(C)), p579_q(A,B).
p579(A,B) :- A = g(h([B|A],h(B,2,C),h(-7r5,C,b)),""), (compare(A, C, g(A,2)), !).
sodp_prog(579, random, [X,Y], p579(X,Y), [p579_q/2,p579/2]).

:- set_prolog_flag(optimise, false).
p580_q(f(f(c)),_) :- fail.
p580_q(c,1.0).
p580_q(1.0,f(a)).
p580(X,[a,b|T],0) :- p580_q(a,_).
p580([a],1r3,1).
p580(f(X),a,2) :- !.
p580(f(X),[a,b|T],3) :- p580_q(a,_).
p580(f(f(X)),b,4).
sodp_prog(580, index, [K,V,I,Z], p580(K,[a,b,c],I), [p580_q/2,p580/3]).

:- set_prolog_flag(optimise, false).
p581_q(1r3,b).
p581_q(123456789012345678901234567890,[]).
p581(_,_,R), integer(X) => R = X.
?=>((p581([H|T],a,R), atom(X)), (throw(ball(X)))).
p581(g(X,Y),_,R), atom(X) => R = f(X,Y).
sodp_prog(581, qssu, [f(Z),K,R,Z,W], p581(f(Z),K,R), [p581_q/2,p581/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p582_d/1.
p582_d(0).
p582_d(1).
p582_w(0) :- !.
p582_w(N) :- ( p582_d(_), true, fail ; true ), M is N - 1, p582_w(M).
p582(L,M) :- p582_w(2), findall(Y, p582_d(Y), L), M = x.
sodp_prog(582, luv, [L,M], p582(L,M), [p582/2]).

:- set_prolog_flag(optimise, true).
p583_q(X,f(b)) :- var(X).
p583_q(f(X),f(f(c))).
p583(1.0,a,R), X \== Y => (R = 1 ; R = 2).
p583(_,a,R), (X == a ; X == b) => (R = 1 ; R = 2).
p583(X,a,R), X \== Y => fail.
p583(f(X),K,R), nonvar(X) => R = f(X,Y).
sodp_prog(583, ssu, [g(1,1),K,R,Z,W], p583(g(1,1),K,R), [p583_q/2,p583/3]).

:- set_prolog_flag(optimise, true).
p584_q(1.0,a).
p584_q([x],g(a,b)).
p584_q("ab",[x]).
p584_q(123456789012345678901234567890,a).
p584_q(123456789012345678901234567890,b).
p584_q(1r3,f(a)).
p584(1,[a],0).
p584([],h(a,b,c),1).
p584(h(a,b,c),[a,b|T],2).
p584(h(a,b,c),[a,b|T],3).
sodp_prog(584, index, [K,V,I,Z], p584([a],V,I), [p584_q/2,p584/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p585_d/1.
p585_d(0).
p585_d(1).
p585_d(2).
p585(X,M) :- p585_d(X), retract(p585_d(0)), findall(Y, p585_d(Y), M).
sodp_prog(585, luv, [L,M], p585(L,M), [p585/2]).

:- set_prolog_flag(optimise, true).
p586(0,A,B,R) :- B > A, R is 1r3.
p586(1,A,B,R) :- ( R is (A mod ((-5 div 3) // 1r3)) -> true ; R = no ).
sodp_prog(586, arith, [N,R], p586(N,2.5,5,R), [p586/4]).

:- set_prolog_flag(optimise, false).
p587_q(f(b),1).
p587_q(a,2).
p587([],a,R), ! => !, R = c.
p587(b,K,R), integer(X) => (R = 1 ; R = 2).
p587(g(X,Y),_,R), atom(X) => R = X.
p587(b,_,R), atom(X) => (R = 1 ; R = 2).
sodp_prog(587, ssu, ["ab",K,R,Z,W], p587("ab",K,R), [p587_q/2,p587/3]).

:- set_prolog_flag(optimise, false).
p588_q(a,1.0).
p588_q(g(a,b),Y).
p588_q(f(X),c) :- var(X).
p588_q(1.0,a).
p588(B,B) :- call((C @=< h(g(C,B),0,[B]))).
p588(B,f(g(123456789012345678901234567890,C))) :- (!, true).
sodp_prog(588, random, [X,Y], p588(X,Y), [p588_q/2,p588/2]).

:- set_prolog_flag(optimise, true).
p589_q(a,123456789012345678901234567890).
p589_q(f(X),f(b)).
p589(g(f(1.5),1),B) :- (G3 = (p589_q(B,A), !), call(G3)).
p589(g([C,2,b|C],f(b)),B) :- p589_q(C,C).
sodp_prog(589, random, [X,Y], p589(X,Y), [p589_q/2,p589/2]).

:- set_prolog_flag(optimise, false).
p590(0,A,B,R) :- C = 2, D is C + 1, R is gcd((2 - (1r3 * -5)),-(e)), R2 = D.
p590(1,A,B,R) :- min((-5 * -5),B) < -(min(0,2.5)), R is -5.
p590(2,A,B,R) :- 100 > A, R is 100.
sodp_prog(590, arith, [N,R], p590(N,-7,0.0,R), [p590/4]).

:- set_prolog_flag(optimise, true).
p591_q(1r3,1).
p591_q(1.0,1r3).
p591_q(1,"ab").
p591(A,C) :- p591_q(C,B).
p591(C,h(g(C,A),f(-0.0),h(_,C,1))) :- C = A, (C = f(["ab",C,A]) -> p591_q(a,A) ; !).
p591(B,C) :- (p591_q(C,_), (\+ ((A ^ 3) =< (2.5 + 7)) -> p591_q(B,B) ; p591_q(B,B))).
sodp_prog(591, random, [X,Y], p591(X,Y), [p591_q/2,p591/2]).

:- set_prolog_flag(optimise, false).
p592_q(f(a),_).
p592_q(_,1.0).
p592_q([x],c).
p592_t(A,B) :- call((A, B)).
p592_t(A,B) :- true, undefined_p592_x.
p592(X,Y,E,C,L,Z) :- catch(findall(X-Y, p592_t(X,Y), L), E, true).
sodp_prog(592, exc, [X,Y,E,C,L,Z], p592(X,Y,E,C,L,Z), [p592_q/2,p592/6,p592_t/2]).

:- set_prolog_flag(optimise, false).
p593_q([X|_],1) :- fail.
p593_q(c,f(b)).
p593_q(c,2).
p593_q(123456789012345678901234567890,2).
p593(B,f(h(B,A,-1))) :- B = 1, (ignore((p593_q(f(a),B))), (compare(A, A, [C]), C \== g(B,B))).
p593(B,A) :- C = g(g([b,B,-9223372036854775808|A],g(B,"")),C), findall(C, ((!, p593_q(_,C))), A).
p593(g(f(C),B),1.0) :- p593_q(C,_).
sodp_prog(593, random, [X,Y], p593(X,Y), [p593_q/2,p593/2]).

:- set_prolog_flag(optimise, true).
p594_q(X,f(b)) :- var(X).
p594_q(X,g(a,b)) :- nonvar(X).
p594_q(c,f(a)).
p594_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, _, true), !.
p594_i(last,_,_,_,_).
p594(X,S,C,Ex,Z,L,B) :- catch(once(p594_i(X,S,C,Ex,Z)), B, true).
sodp_prog(594, cleanup, [X,S,C,Ex,Z,L,B], p594(X,S,C,Ex,Z,L,B), [p594_q/2,p594/7,p594_i/5]).

:- set_prolog_flag(optimise, true).
p595_q(1r3,1).
p595_q(f(X),g(a,b)).
p595_q([],_).
p595(C,A) :- ((p595_q(A,A), !) ; (!, p595_q(_,A))).
p595(B,B) :- findall(B, (throw(oops)), B).
sodp_prog(595, random, [X,Y], p595(X,Y), [p595_q/2,p595/2]).

:- set_prolog_flag(optimise, true).
p596_q([],Y).
p596_q(f(X),1).
p596(b,-7r5) :- (p596_q(C,C) -> C \= g(h(1r3,f,_),f('A b')) ; p596_q(B,C)).
sodp_prog(596, random, [X,Y], p596(X,Y), [p596_q/2,p596/2]).

:- set_prolog_flag(optimise, false).
p597_q([],f(b)).
p597_q(1r3,Y).
p597_q([x],1) :- true.
p597([f(A),1.5,'A b'|A],A) :- \+ ((1 =\= (B ** 1) ; !, B = -9223372036854775808)).
p597(C,h(B,A,g("",-9223372036854775808))) :- A = f([f(_),1]), throw(A).
p597(A,B) :- B = f(f(g(C,A))), ((!, 7 =:= succ_x(inf)) -> throw(ball(_)) ; (C = [-1], p597_q(C,A))).
sodp_prog(597, random, [X,Y], p597(X,Y), [p597_q/2,p597/2]).

:- set_prolog_flag(optimise, false).
p598_e(a,d,1).
p598_e(b,c,1).
:- table p598_t/2 as subsumptive.
p598_t(X,Y) :- p598_e(X,Y,_).
p598_t(X,Y) :- p598_e(X,Z,_), p598_t(Z,Y).
p598(L,M) :- findall(x, p598_t(a,_), L), findall(Y, p598_t(a,Y), M0), sort(M0, M).
sodp_prog(598, tabled, [L,M], p598(L,M), [p598_e/3,p598/2]).

:- set_prolog_flag(optimise, true).
p599_q(1,[]).
p599_q(f(a),_).
p599_q([],_) :- !.
p599_q(f(f(c)),1.0).
p599(A,C) :- ((p599_q(B,A) ; (p599_q(B,C) -> fail ; A = B)), ((p599_q(f(a),A) -> p599_q(C,_) ; 7 >= (100 div 100)) ; (! *-> A \= f([_|A]) ; fail))).
sodp_prog(599, random, [X,Y], p599(X,Y), [p599_q/2,p599/2]).

:- set_prolog_flag(optimise, true).
p600_q(c,123456789012345678901234567890).
p600_q(1r3,123456789012345678901234567890).
p600_q([],_).
p600_q(g(X,X),a).
p600([[_,a|B],h(B,B,-7r5),g(C,1)],C) :- B = 123456789012345678901234567890, (catch((p600_q(B,C)), _, (p600_q(B,B))) ; !, p600_q(B,_)).
p600(A,B) :- (p600_q(1,_) -> string(A) ; p600_q(a,A)).
p600(g(f(C),g(C,C)),C) :- findall(A, (((true -> p600_q(f(a),B) ; p600_q(f(a),C)) -> (p600_q(f(a),A) -> p600_q(f(a),B)))), C).
sodp_prog(600, random, [X,Y], p600(X,Y), [p600_q/2,p600/2]).

:- set_prolog_flag(optimise, true).
p601(0,A,B,R) :- ((2 >> nan) /\ max(1,-5)) > (min(B,A) mod -(100)), R is -(7).
p601(1,A,B,R) :- 100 =< max((2.5 >> 0),B), R is 0.
p601(2,A,B,R) :- ((B * nan) // 0) > A, R is (0 ^ 10).
sodp_prog(601, arith, [N,R], p601(N,2.5,2,R), [p601/4]).

:- set_prolog_flag(optimise, false).
p602_q(_,1r3).
p602_q(f(a),_) :- !.
p602(B,B) :- ((call((true)) ; !, (C = A -> p602_q(f(a),_) ; C is a)), catch(((true, p602_q(_,A))), E, ((B = b ; !, (0 xor B) < -5)))).
p602(C,C) :- ((p602_q(C,_) ; compare(C, C, f(A))) ; (p602_q(C,B), p602_q(_,B))).
sodp_prog(602, random, [X,Y], p602(X,Y), [p602_q/2,p602/2]).

:- set_prolog_flag(optimise, true).
p603_q("ab",f(f(c))).
p603_q(2,f(b)).
p603_q(g(X,X),123456789012345678901234567890) :- fail.
p603(C,h(f(A),f(""),f(B))) :- B = [A], ((p603_q(_,C), p603_q(_,A)) -> catch((B \= [A,f(B)]), ball(E), (100 >= (100 xor 2)))).
p603(A,f) :- A = B, p603_q(C,A).
p603(C,A) :- findall(B, (p603_q(1,B)), C).
sodp_prog(603, random, [X,Y], p603(X,Y), [p603_q/2,p603/2]).

:- set_prolog_flag(optimise, true).
p604_q(f(X),b) :- true.
p604_q(2,_).
p604_q(b,c).
p604_q(1,a).
p604_q(X,1.0) :- var(X).
p604(g(X,b),123456789012345678901234567890,0) :- !.
p604(g(a,X),1.0,1).
p604([],_,2) :- !.
sodp_prog(604, index, [K,V,I,Z], p604(K,V,I), [p604_q/2,p604/3]).

:- set_prolog_flag(optimise, false).
p605_q(X,a) :- var(X).
p605_q(X,f(f(c))) :- var(X).
p605(2,[h(A,[],B)|B]) :- (((A = C -> B @=< g(g(A,1),a) ; p605_q(a,_)), (1 =\= -5, B is a)) ; ((p605_q(1,C) ; p605_q(f(a),C)), (fail ; p605_q(A,C)))).
p605(C,B) :- ((call((p605_q(_,_))) ; !, (B is ((A ^ 0) /\ 3), p605_q(_,_))), throw(C)).
sodp_prog(605, random, [X,Y], p605(X,Y), [p605_q/2,p605/2]).

:- set_prolog_flag(optimise, false).
p606_q(a,"ab").
p606_q(g(X,X),[]).
p606_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, !, fail), true, !.
p606_i(last,_,_,_,_).
p606(X,S,C,Ex,Z,L,B) :- catch((p606_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(606, cleanup, [X,S,C,Ex,Z,L,B], p606(X,S,C,Ex,Z,L,B), [p606_q/2,p606/7,p606_i/5]).

:- set_prolog_flag(optimise, true).
p607_q(1.0,f(f(c))).
p607_q(123456789012345678901234567890,2).
p607_q(1,[x]).
p607_q(1.0,1.0).
p607_q(b,[x]).
p607_q(X,_) :- var(X).
p607([],h(_,_,d),0) :- !.
p607(1.0,[a],1).
p607([a],[a],2).
p607(1,f(X),3).
sodp_prog(607, index, [K,V,I,Z], p607(1r3,V,I), [p607_q/2,p607/3]).

:- set_prolog_flag(optimise, false).
p608_q(f(b),1.0).
p608_q(X,_) :- nonvar(X).
p608(g(X,X),_,R), nonvar(X) => true.
p608(a,K,R), atom(X) => (R = 1 ; R = 2).
p608(f(a),_,R), X \== Y => p608_q(X,R).
sodp_prog(608, qssu, [a,K,R,Z,W], p608(a,K,R), [p608_q/2,p608/3]).

:- set_prolog_flag(optimise, false).
p609_q([X|_],1.0).
p609_q(g(X,X),Y).
p609_q(b,a).
p609_q(g(X,X),_).
p609_q(g(a,b),123456789012345678901234567890).
p609(g(a,X),f(a),0) :- true.
p609(f(b),"ab",1) :- !.
p609(a,X,2) :- true.
p609(f(X),h(_,_,d),3) :- !.
sodp_prog(609, index, [K,V,I,Z], p609(a,V,I), [p609_q/2,p609/3]).

:- set_prolog_flag(optimise, true).
p610(0,A,B,R) :- R is (-5 /\ 3), R == R, T is R.
p610(1,A,B,R) :- catch(R is (100 div 1), error(E,C), R = caught(E,C)).
p610(2,A,B,R) :- B =< pi, R is -(cot((0 ^ -1))).
sodp_prog(610, arith, [N,R], p610(N,-7,5,R), [p610/4]).

:- set_prolog_flag(optimise, false).
p611_q(f(X),[]).
p611_q(X,b) :- var(X).
p611_q(1r3,f(a)) :- !.
p611_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, fail, writeq_x = writeq_x), throw(after).
p611_i(last,_,_,_,_).
p611(X,S,C,Ex,Z,L,B) :- catch(p611_i(X,S,C,Ex,Z), B, true).
sodp_prog(611, cleanup, [X,S,C,Ex,Z,L,B], p611(X,S,C,Ex,Z,L,B), [p611_q/2,p611/7,p611_i/5]).

:- set_prolog_flag(optimise, false).
p612(X,Y,B) :- X = [A,B|C], C is ((-5 ^ 1) xor A).
p612(X,Y,C) :- Y = f(C), Y = g(g(C,1),g(A,1.0)), A = f(f(C)).
sodp_prog(612, head, [[U|W],g(U,W),Z,U,W], p612([U|W],g(U,W),Z), [p612/3]).

:- set_prolog_flag(optimise, true).
p613_q(g(X,X),2).
p613_q(_,b).
p613_q(g(a,b),123456789012345678901234567890) :- !.
p613_q([X|_],123456789012345678901234567890) :- !.
p613_q([X|_],a) :- !.
p613(g(a,X),g(X,b),0).
p613(123456789012345678901234567890,f(X),1) :- !.
p613([a,b|T],f(b),2).
p613([],1.0,3).
sodp_prog(613, index, [K,V,I,Z], p613(K,c,I), [p613_q/2,p613/3]).

:- set_prolog_flag(optimise, true).
p614_q(2,c).
p614_q([x],f(b)).
p614(A,C) :- A = 0, (((fail, B = f(f(B))), \+ (B = B)) ; call(p614_q, A, A)).
p614(B,f(C)) :- once((((C - 0) =:= (0 + A) -> rational(A) ; true))).
p614(B,B) :- A = f(g("ab",[-9223372036854775808,c,A])), (compare(C, B, f(A)) ; B is (nan rem 1)).
sodp_prog(614, random, [X,Y], p614(X,Y), [p614_q/2,p614/2]).

:- set_prolog_flag(optimise, true).
p615_q(2,f(b)).
p615_q(b,f(a)).
p615_q(f(b),[]) :- !.
p615(B,g(A,[A,"ab"|C])) :- call((p615_q(B,C))).
sodp_prog(615, random, [X,Y], p615(X,Y), [p615_q/2,p615/2]).

:- set_prolog_flag(optimise, false).
p616_q(X,1r3) :- var(X).
p616_q(1.0,Y).
p616(f(B),"ab") :- A = [h(h(A,'A b',B),17,g(_,C))|A], (((p616_q(_,A), B is C), findall(A, (A = C), L)) -> ((compare(A, B, []) ; !, C = f(h(A,B,C))), (B = g(h(C,_,2),A) *-> C = f(f(A)) ; A @> -1)) ; ((! ; B @< A), (! ; !))).
sodp_prog(616, random, [X,Y], p616(X,Y), [p616_q/2,p616/2]).

:- set_prolog_flag(optimise, false).
p617_e(a,b,2).
p617_e(a,c,1).
p617_e(b,a,2).
p617_e(c,b,5).
:- table p617_t/2.
p617_t(X,X) :- p617_e(X,_,_).
p617_t(X,Y) :- p617_t(X,Z), p617_e(Z,Y,_).
p617(L) :- findall(X-Y, (p617_t(X,Y)), L0), sort(L0, L).
p617_c(X,Y) :- p617_t(X,X).
sodp_prog(617, tabled, [L,M], (p617(L), findall(X-Y, p617_c(X,Y), M0), sort(M0,M)), [p617_e/3,p617/1]).

:- set_prolog_flag(optimise, true).
p618_q(X,f(f(c))) :- var(X).
p618_q(f(b),1r3).
p618_q(a,[x]).
p618_q([X|_],1r3).
p618_q(g(X,X),"ab").
p618_q(b,2).
p618(b,h(_,_,d),0).
p618(1r3,1r3,1).
p618(h(a,b,c),g(X,b),2).
sodp_prog(618, index, [K,V,I,Z], p618(h(Z,b,d),1,I), [p618_q/2,p618/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p619_d/1.
p619_d(0).
p619_d(1).
p619_d(2).
p619_d(3).
p619(L,M) :- findall(R-X, (clause(p619_d(X), true, R0), retract(p619_d(X)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p619_d(Y), M).
sodp_prog(619, luv, [L,M], p619(L,M), [p619/2]).

:- set_prolog_flag(optimise, true).
p620_q(1r3,f(f(c))).
p620_q(g(X,X),_) :- fail.
p620(17,B) :- A = [f(f(C)),'A b'], (C = [g(C,A),1.0|A], fail).
p620(A,f(h(A,C,B))) :- ((findall(C, (!), A), (p620_q(_,C), !)) ; ((p620_q(A,A), A \== f(B)), (true -> p620_q(1,A)))).
sodp_prog(620, random, [X,Y], p620(X,Y), [p620_q/2,p620/2]).

:- set_prolog_flag(optimise, false).
p621_q(f(b),123456789012345678901234567890).
p621_q(g(X,X),123456789012345678901234567890).
p621_q(c,123456789012345678901234567890).
p621_q(1.0,"ab").
p621(B,C) :- p621_q(B,A).
p621(A,A) :- B = g([f("ab"),1],[g([],B),f,[C]]), ((A @< f(0), p621_q(B,C)) -> (callable(A), B = [17,C,g(1.5,B)])).
p621(C,f([B|C])) :- (catch(((p621_q(a,A) -> !)), error(E,_), (findall(C, (p621_q(B,C)), C))), (p621_q(C,C) -> p621_q(B,A) ; ignore((A = f(B))))).
sodp_prog(621, random, [X,Y], p621(X,Y), [p621_q/2,p621/2]).

:- set_prolog_flag(optimise, true).
p622_q(f(X),2).
p622_q(f(b),_).
p622_q(123456789012345678901234567890,1.0).
p622([a],g(a,X),0) :- p622_q(a,_).
p622(h(a,b,c),h(a,b,c),1).
p622(b,h(a,b,c),2).
sodp_prog(622, index, [K,V,I,Z], p622(1r3,f(Z),I), [p622_q/2,p622/3]).

:- set_prolog_flag(optimise, false).
p623_q("ab",_).
p623_q(g(a,b),Y).
p623_q(1.0,a).
p623_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, fail, fail, !), X > 1.
p623_i(last,_,_,_,_).
p623(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p623_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(623, cleanup, [X,S,C,Ex,Z,L,B], p623(X,S,C,Ex,Z,L,B), [p623_q/2,p623/7,p623_i/5]).

:- set_prolog_flag(optimise, true).
p624_q(f(b),c).
p624_q(b,f(f(c))).
p624_q(_,a).
p624_t(A,B) :- assertz(atom_length(x,y)).
p624_t(A,B) :- A = 1, A =.. B.
p624(X,Y,E,C,L,Z) :- catch(findall(X-Y, p624_t(X,Y), L), E, true).
sodp_prog(624, exc, [X,Y,E,C,L,Z], p624(X,Y,E,C,L,Z), [p624_q/2,p624/6,p624_t/2]).

:- set_prolog_flag(optimise, false).
p625_q(2,[x]).
p625_q([X|_],"ab") :- !.
p625_q(f(X),f(a)) :- !.
p625(C,[f(A),f(f),[_,a,""|B]]) :- A = f(f(g(2,A))), (call((p625_q(C,_), !)) ; (p625_q(1,_) -> number(A))).
p625(A,C) :- catch(((p625_q(B,_) -> float(C) ; compare(B, B, 1.0))), E, ((!, A = g("",g(_,b))))).
p625(g(g(B,1r3),""),g(f(b),h(-1,A,A))) :- (findall(B, (100 >= a), B) ; ([1] =\= truncate(-5) -> p625_q(B,C) ; !)).
sodp_prog(625, random, [X,Y], p625(X,Y), [p625_q/2,p625/2]).

:- set_prolog_flag(optimise, true).
p626_q(g(a,b),f(b)).
p626_q(_,g(a,b)).
p626_q(c,123456789012345678901234567890).
p626(g(g(1,B),f(B)),h(f(C),h(B,1r3,A),[-9223372036854775808,123456789012345678901234567890,A])) :- call((p626_q(C,_), !)).
p626(A,C) :- (p626_q(B,B), p626_q(f(a),C)).
sodp_prog(626, random, [X,Y], p626(X,Y), [p626_q/2,p626/2]).

:- set_prolog_flag(optimise, true).
p627_q(2,[x]) :- !.
p627_q(c,f(a)).
p627_q(X,f(b)) :- var(X).
p627_t(A,B) :- atom_length(A, B).
p627_t(A,B) :- B = x, msort(A, B).
p627(X,Y,E,C,L,Z) :- catch(catch(p627_t(X,Y), nomatch, throw(again(x))), again(Z), true).
sodp_prog(627, exc, [X,Y,E,C,L,Z], p627(X,Y,E,C,L,Z), [p627_q/2,p627/6,p627_t/2]).

:- set_prolog_flag(optimise, true).
p628_e(b,b,2).
:- table p628_t(+,+,first).
p628_t(X,Y,D) :- p628_e(X,Y,D).
p628_t(X,Y,D) :- p628_t(X,Z,D1), p628_e(Z,Y,D2), D is D1+D2.
p628(L) :- findall(X-Y-D, p628_t(X,Y,D), L0), msort(L0, L).
sodp_prog(628, tabled, [L], p628(L), [p628_e/3,p628/1]).

:- set_prolog_flag(optimise, true).
p629_e(a,b,3).
p629_e(c,a,1).
:- table p629_t/2 as subsumptive.
p629_t(X,Y) :- p629_e(X,Y,_).
p629_t(X,Y) :- p629_e(X,Z,_), p629_t(Z,Y).
p629(L,M) :- findall(x, p629_t(_,_), L), findall(Y, p629_t(a,Y), M0), sort(M0, M).
sodp_prog(629, tabled, [L,M], p629(L,M), [p629_e/3,p629/2]).

:- set_prolog_flag(optimise, true).
p630_q(1.0,f(a)).
p630_q(X,a) :- nonvar(X).
p630(C,A) :- p630_q(C,C).
p630(g(123456789012345678901234567890,g(A,123456789012345678901234567890)),f([C])) :- call(((p630_q(A,A), (min(7,B) =\= (C /\ e) ; !, p630_q(A,_))))).
p630(C,f(h(2,1,A))) :- findall(B, ((p630_q(C,A), (p630_q(_,C), p630_q(C,B)))), A).
sodp_prog(630, random, [X,Y], p630(X,Y), [p630_q/2,p630/2]).

:- set_prolog_flag(optimise, true).
p631_e(b,a,5).
p631_e(d,c,1).
:- table p631_t/1, p631_u/1.
p631_t(X) :- p631_e(X,Y,_), tnot(p631_t(Y)).
p631_u(X) :- member(X,[a,b]), tnot(p631_u(X)).
p631(X,T) :- member(X,[a,b,c,d]), call_delays(p631_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(631, tabled, [X,T], p631(X,T), [p631_e/3,p631/2]).

:- set_prolog_flag(optimise, false).
p632_q(f(a),Y) :- !.
p632_q(g(X,X),a).
p632_q([X|_],f(b)).
p632_q(f(f(c)),1).
p632_q(1.0,c) :- !.
p632_q(f(f(c)),[x]) :- true.
p632(f(a),[],0) :- true.
p632(X,[H|T],1).
p632(f(f(X)),b,2) :- p632_q(a,_).
p632(g(X,b),f(b),3).
sodp_prog(632, index, [K,V,I,Z], p632(K,g(a,Z),I), [p632_q/2,p632/3]).

:- set_prolog_flag(optimise, false).
p633_q(b,1r3).
p633_q(g(a,b),f(a)).
p633(B,B) :- \+ (p633_q(_,_)).
p633(A,C) :- ((compound(A) -> fail ; A =@= "") -> catch((compare(C, B, [2,A,"ab"])), E, (p633_q(C,B)))).
p633(C,B) :- (C is (nan >> 2.5) -> B is gcd(-5,100) ; !).
sodp_prog(633, random, [X,Y], p633(X,Y), [p633_q/2,p633/2]).

:- set_prolog_flag(optimise, true).
p634_q(1.0,f(b)).
p634_q(g(X,X),a) :- var(X).
p634(C,f(C)) :- A = f(h(h(C,B,B),c,g(C,1.0))), p634_q(B,C).
sodp_prog(634, random, [X,Y], p634(X,Y), [p634_q/2,p634/2]).

:- set_prolog_flag(optimise, false).
p635_q(f(X),2) :- true.
p635_q(f(b),Y).
p635_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; throw(two)), fail, nb_setval(p635_v, done)), X > 1.
p635_i(last,_,_,_,_).
p635(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p635_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(635, cleanup, [X,S,C,Ex,Z,L,B], p635(X,S,C,Ex,Z,L,B), [p635_q/2,p635/7,p635_i/5]).

:- set_prolog_flag(optimise, true).
p636_q(f(X),Y).
p636_q(f(f(c)),f(a)).
p636("",1) :- (compare(C, C, A) ; !).
p636(C,-1) :- catch((((A = B ; !, ([1] ** -1) =:= 100) -> (p636_q(B,_) ; A is C) ; (A = f(h(17,A,c)), p636_q(f(a),_)))), _, (((p636_q(1,C) -> true ; B = B), (C = "ab", B @> 1.5)))).
p636(f,C) :- B = 1, catch((throw(C)), error(E,_), ((throw(oops), catch((p636_q(C,B)), error(E,_), (!))))).
sodp_prog(636, random, [X,Y], p636(X,Y), [p636_q/2,p636/2]).

:- set_prolog_flag(optimise, false).
p637_q([X|_],f(a)).
p637_q(1,_) :- fail.
p637_q(123456789012345678901234567890,Y).
p637(A,A) :- B = [f([B,f])|C], (((C = f(A), B @< f(h(1.5,A,1.5))) -> p637_q(C,C) ; ignore((p637_q(B,C)))), p637_q(B,C)).
sodp_prog(637, random, [X,Y], p637(X,Y), [p637_q/2,p637/2]).

:- set_prolog_flag(optimise, false).
p638_q(2,123456789012345678901234567890) :- true.
p638_q(2,a) :- true.
p638_q(_,"ab").
p638_q(1.0,f(f(c))).
p638_q(f(b),123456789012345678901234567890) :- fail.
p638_q(g(X,X),[x]) :- true.
p638(123456789012345678901234567890,f(b),0) :- true.
p638(f(X),a,1).
p638(g(X,b),b,2).
p638([a],b,3).
p638(1,[H|T],4).
sodp_prog(638, index, [K,V,I,Z], p638(K,b,I), [p638_q/2,p638/3]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, chars).
p639("ab", X) :- X = "cd".
p639(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(639, flags, [A,B], p639(A,B), [p639/2]).

:- set_prolog_flag(optimise, true).
p640_q(a,123456789012345678901234567890) :- true.
p640_q(f(b),f(a)) :- fail.
p640_q("ab",2).
p640(C,C) :- p640_q(A,A).
p640(B,B) :- (integer(A) -> p640_q(B,_) ; compare(B, C, B)).
sodp_prog(640, random, [X,Y], p640(X,Y), [p640_q/2,p640/2]).

:- set_prolog_flag(optimise, true).
p641_q([x],f(b)) :- !.
p641_q(f(b),g(a,b)).
p641_q(f(f(c)),f(f(c))).
p641_q([X|_],Y).
p641(A,C) :- (((is_list(A) ; p641_q(A,_)) -> throw(oops) ; (fail, p641_q(a,A))) -> ((p641_q(A,B) *-> true ; B = h(B,C,C)) ; !, throw(ball(_)))).
p641(B,B) :- p641_q(B,A).
p641(B,C) :- findall(B, (B @> [A]), L).
sodp_prog(641, random, [X,Y], p641(X,Y), [p641_q/2,p641/2]).

:- set_prolog_flag(optimise, false).
p642_q(f(X),_) :- nonvar(X).
p642_q(f(a),1r3).
p642_q(1.0,2).
p642_q(X,_) :- var(X).
p642(B,C) :- \+ (compare(A, A, "ab")).
p642(C,[f(A)]) :- A = g(0,g(123456789012345678901234567890,f(A))), (p642_q(1,_), callable(C)).
sodp_prog(642, random, [X,Y], p642(X,Y), [p642_q/2,p642/2]).

:- set_prolog_flag(optimise, true).
p643_q([X|_],"ab").
p643_q(1,2).
p643(A,g([B,_,A|A],f(17))) :- (((atomic(B), number(B)), (compare(B, B, f(B)), p643_q(B,C))) -> findall(B, ((C = f([C,1r3]) ; !, true)), B)).
sodp_prog(643, random, [X,Y], p643(X,Y), [p643_q/2,p643/2]).

:- set_prolog_flag(optimise, true).
p644_q(1.0,g(a,b)).
p644_q(g(a,b),f(f(c))).
p644_q(X,123456789012345678901234567890) :- nonvar(X).
p644_q(123456789012345678901234567890,2) :- !.
p644(f(a),g(X,b),0) :- true.
p644([H|T],1,1).
p644(f(a),f(f(X)),2).
sodp_prog(644, index, [K,V,I,Z], p644(b,V,I), [p644_q/2,p644/3]).

:- set_prolog_flag(optimise, false).
p645_q(X,f(f(c))) :- var(X).
p645_q(c,b) :- fail.
p645_q(1,[]).
p645_q(a,c).
p645(B,C) :- B = B, (A \= f(17) -> C = 1r3 ; p645_q(A,A)).
p645([B,B,[[],C]],"") :- A = f(h(h(b,B,[]),B,17)), ((B is (3 / 1) ; B = f(f(C))), findall(C, (is_list(B)), C)).
sodp_prog(645, random, [X,Y], p645(X,Y), [p645_q/2,p645/2]).

:- set_prolog_flag(optimise, false).
p646_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p646_w(_) :- true.
p646_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p646_h(K, O) ; Out = [B|O], p646_h(K, O) ).
p646(O,Os,E,B) :- findall(x, p646_h(p646_w([1,2,3,4]), O), Os).
sodp_prog(646, shift, [O,Os,E,B], p646(O,Os,E,B), [p646/4,p646_w/1,p646_h/2]).

:- set_prolog_flag(optimise, false).
p647_q("ab","ab") :- !.
p647_q(1.0,f(f(c))) :- !.
p647_q([X|_],c) :- fail.
p647(1.0,B) :- B = f([]), ((7 / 2) > succ_x(2), p647_q(A,C)).
p647(_,h(A,0,A)) :- (!, p647_q(C,_)).
sodp_prog(647, random, [X,Y], p647(X,Y), [p647_q/2,p647/2]).

:- set_prolog_flag(optimise, true).
p648(0,A,B,R) :- R is (7 div abs(2)).
p648(1,A,B,R) :- ( R is succ_x(gcd(abs(1.5),abs(B))) -> true ; R = no ).
p648(2,A,B,R) :- ( R is ((min(1,-5) xor (1 div 0)) /\ e) -> true ; R = no ).
sodp_prog(648, arith, [N,R], p648(N,2.5,0.0,R), [p648/4]).

:- set_prolog_flag(optimise, false).
p649_q(f(b),[x]).
p649_q(2,2).
p649(f(X),K,R), X = Y => true.
p649(g(X,Y),a,R), (X == a ; X == b) => R = f(X,Y).
p649(g(X,X),K,R), X = Y => (R = 1 ; R = 2).
p649(1.0,a,R), X = Y => R = yes.
sodp_prog(649, ssu, [g(Z,W),K,R,Z,W], p649(g(Z,W),K,R), [p649_q/2,p649/3]).

:- set_prolog_flag(optimise, true).
p650_q([x],1).
p650_q(f(X),1r3) :- var(X).
p650_q("ab","ab").
p650_q(f(X),2).
p650_q(b,1.0).
p650_q(1,[x]).
p650([a,b|T],h(a,b,c),0).
p650(123456789012345678901234567890,_,1) :- !.
p650(f(a),[],2).
p650(h(_,_,d),a,3).
sodp_prog(650, index, [K,V,I,Z], p650(b,V,I), [p650_q/2,p650/3]).

:- set_prolog_flag(optimise, false).
p651_e(a,b,5).
p651_e(b,b,3).
:- table p651_t/2.
p651_t(X,X) :- p651_e(X,_,_).
p651_t(X,Y) :- p651_t(X,Z), p651_t(Z,Y).
p651(L) :- findall(X-Y, (p651_t(X,Y)), L0), sort(L0, L).
p651_c(X,Y) :- p651_t(a,a).
sodp_prog(651, tabled, [L,M], (p651(L), findall(X-Y, p651_c(X,Y), M0), sort(M0,M)), [p651_e/3,p651/1]).

:- set_prolog_flag(optimise, false).
p652_q(c,c).
p652_q([],Y) :- true.
p652_q(g(X,X),"ab").
p652(A,A) :- (A < (3 - -5), p652_q(B,A)).
sodp_prog(652, random, [X,Y], p652(X,Y), [p652_q/2,p652/2]).

:- set_prolog_flag(optimise, true).
p653_e(b,b,1).
p653_e(d,c,1).
p653_e(d,d,4).
:- table p653_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p653_t(X,Y,D) :- p653_e(X,Y,D).
p653_t(X,Y,D) :- p653_t(X,Z,D1), p653_e(Z,Y,D2), D is D1+D2.
p653(L) :- findall(X-Y-D, p653_t(X,Y,D), L0), msort(L0, L).
sodp_prog(653, tabled, [L], p653(L), [p653_e/3,p653/1]).

:- set_prolog_flag(optimise, true).
p654_q(_,f(a)).
p654_q(X,123456789012345678901234567890) :- nonvar(X).
p654_q([],1.0).
p654([123456789012345678901234567890|A],A) :- A = 1r3, (throw(oops), (catch((float(B)), E, (p654_q(A,C))) -> ((2.5 /\ C) =:= (-5 xor 2.5) ; number(B)) ; \+ (C \=@= h(B,f(C),C)))).
p654(C,0) :- A = f([]), ((100 >= C ; !, p654_q(A,_)), p654_q(A,A)).
p654(_,A) :- throw(ball(A)).
sodp_prog(654, random, [X,Y], p654(X,Y), [p654_q/2,p654/2]).

:- set_prolog_flag(optimise, false).
p655_q(X,1.0) :- nonvar(X).
p655_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, true, nb_setval(p655_v, done)), throw(after).
p655_i(last,_,_,_,_).
p655(X,S,C,Ex,Z,L,B) :- catch((p655_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(655, cleanup, [X,S,C,Ex,Z,L,B], p655(X,S,C,Ex,Z,L,B), [p655_q/2,p655/7,p655_i/5]).

:- set_prolog_flag(optimise, true).
p656_q(123456789012345678901234567890,1).
p656_q(b,[]).
p656_q(1.0,_) :- true.
p656(B,f([])) :- findall(B, (C = C), L).
p656(h(C,h("",A,1.0),g(A,B)),"ab") :- A = g([C],[g(A,A),h(A,C,C)|B]), ((integer(C) -> p656_q(1,C)) -> (p656_q(1,B) -> compound(B) ; min(100000000000000000000,1) > -(1)) ; \+ (p656_q(1,B))).
p656(C,_) :- ((B = f(0), p656_q(a,A)) ; p656_q(B,A)).
sodp_prog(656, random, [X,Y], p656(X,Y), [p656_q/2,p656/2]).

:- set_prolog_flag(optimise, true).
p657_q("ab",1r3).
p657_q(f(b),g(a,b)).
p657([f(b),1.5],A) :- (call(((p657_q(B,C), A = g(f(123456789012345678901234567890),-7r5)))), call(->, p657_q(B,_), true)).
p657(B,B) :- B = [[g(A,_),g(123456789012345678901234567890,B)],[-1,f|A],-1], catch(((p657_q(f(a),_), p657_q(B,_))), error(E,_), ((B \== h(h(C,_,B),C,h(B,B,'A b')), !))).
p657(C,g(B,-0.0)) :- B = f(C), throw(A).
sodp_prog(657, random, [X,Y], p657(X,Y), [p657_q/2,p657/2]).

:- set_prolog_flag(optimise, true).
p658_q(1r3,a) :- true.
p658_q(1r3,f(a)) :- true.
p658_q(X,c) :- nonvar(X).
p658_q(123456789012345678901234567890,Y).
p658(1.0,"ab",0) :- p658_q(a,_).
p658(h(_,_,d),[a,b|T],1).
p658([a,b|T],g(a,X),2) :- p658_q(a,_).
sodp_prog(658, index, [K,V,I,Z], p658(K,b,I), [p658_q/2,p658/3]).

:- set_prolog_flag(optimise, false).
p659_e(a,c,1).
p659_e(b,a,4).
p659_e(c,a,1).
:- table p659_t/2 as subsumptive.
p659_t(X,Y) :- p659_e(X,Y,_).
p659_t(X,Y) :- p659_e(X,Z,_), p659_t(Z,Y).
p659(L,M) :- findall(x, p659_t(a,_), L), findall(Y, p659_t(a,b), M0), sort(M0, M).
sodp_prog(659, tabled, [L,M], p659(L,M), [p659_e/3,p659/2]).
