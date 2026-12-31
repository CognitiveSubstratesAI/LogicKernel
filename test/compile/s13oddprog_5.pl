% ORIGINAL: generated programs of test_s13oddprog_5_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, false).
p1320(0,A,B,R) :- R is 2.5, R == R, T is R.
p1320(1,A,B,R) :- R is (B ^ -1), R == R, T is R.
p1320(2,A,B,R) :- B > integer(gcd(2.5,0)), R is 100.
sodp_prog(1320, arith, [N,R], p1320(N,2.5,0,R), [p1320/4]).

:- set_prolog_flag(optimise, false).
p1321_q(f(f(c)),a).
p1321_q(c,Y) :- fail.
p1321_q([],[]) :- fail.
p1321(C,1.0) :- ignore(((p1321_q(A,C) ; !, p1321_q(1,C)))).
p1321(1.5,A) :- C = f([C,[A,-7r5],[B]]), (fail -> C = A).
p1321([1,[C,C,1r3]],C) :- (p1321_q(_,C) -> ! ; compare(C, A, g(B,C))).
sodp_prog(1321, random, [X,Y], p1321(X,Y), [p1321_q/2,p1321/2]).

:- set_prolog_flag(optimise, true).
p1322_e(b,a,4).
p1322_e(b,c,3).
p1322_e(c,b,5).
:- table p1322_t(+,+,-).
p1322_t(X,Y,D) :- p1322_e(X,Y,D).
p1322_t(X,Y,D) :- p1322_t(X,Z,D1), p1322_e(Z,Y,D2), D is D1+D2.
p1322(L) :- findall(X-Y-D, p1322_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1322, tabled, [L], p1322(L), [p1322_e/3,p1322/1]).

:- set_prolog_flag(optimise, true).
p1323_q(c,[x]).
p1323_q(f(b),[x]).
p1323(A,B) :- ((catch((true), _, (compare(C, A, f(B)))) ; call((!))), (((C << 1) >= (B ** -1), p1323_q(B,B)) -> (C is C ; !, atomic(B)) ; throw(ball(A)))).
sodp_prog(1323, random, [X,Y], p1323(X,Y), [p1323_q/2,p1323/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1324_d/1.
p1324_d(0).
p1324_d(1).
p1324(L,M) :- findall(X, (p1324_d(X), assertz(p1324_d(9)), retract(p1324_d(0))), L), findall(Y, p1324_d(Y), M).
sodp_prog(1324, luv, [L,M], p1324(L,M), [p1324/2]).

:- set_prolog_flag(optimise, true).
p1325(0,A,B,R) :- R is B.
p1325(1,A,B,R) :- (-5 rem 100) > min(B,(2.5 xor B)), R is (((100 rem 100) // (0 >> 1)) << 0).
sodp_prog(1325, arith, [N,R], p1325(N,_,0.0,R), [p1325/4]).

:- set_prolog_flag(optimise, false).
p1326_q([X|_],a).
p1326_q(g(a,b),123456789012345678901234567890) :- fail.
p1326_q(c,1.0).
p1326_q(g(X,X),f(f(c))).
p1326_q(2,f(b)).
p1326_q(f(b),b).
p1326("ab",X,0) :- !.
p1326(f(b),_,1) :- p1326_q(a,_).
p1326([],[a,b|T],2).
p1326(h(_,_,d),[H|T],3).
p1326([a],h(a,b,c),4) :- p1326_q(a,_).
sodp_prog(1326, index, [K,V,I,Z], p1326(f(f(c)),V,I), [p1326_q/2,p1326/3]).

:- set_prolog_flag(optimise, true).
p1327_q(f(f(c)),f(a)) :- fail.
p1327_q(f(b),1r3).
p1327_q(a,1r3).
p1327([a,b|T],b,0).
p1327(1.0,h(a,b,c),1).
sodp_prog(1327, index, [K,V,I,Z], p1327(K,[a],I), [p1327_q/2,p1327/3]).

:- set_prolog_flag(optimise, false).
p1328_q(f(a),f(b)).
p1328_q(X,"ab") :- nonvar(X).
p1328_q(f(X),2) :- !.
p1328_q([X|_],1.0).
p1328(h(_,_,d),_,0) :- !.
p1328(f(b),1,1).
p1328(h(a,b,c),1r3,2) :- !.
sodp_prog(1328, index, [K,V,I,Z], p1328(K,V,I), [p1328_q/2,p1328/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p1329_d/1.
p1329_d(0).
p1329_d(1).
p1329_d(2).
p1329(L,M) :- findall(X, (p1329_d(X), abolish(p1329_d/1), true), L), findall(Y, p1329_d(Y), M).
sodp_prog(1329, luv, [L,M], p1329(L,M), [p1329/2]).

:- set_prolog_flag(optimise, false).
p1330_q(X,"ab") :- var(X).
p1330_q(f(f(c)),123456789012345678901234567890) :- !.
p1330(A,_) :- (fail *-> p1330_q(C,B) ; A is max(1,nan)).
sodp_prog(1330, random, [X,Y], p1330(X,Y), [p1330_q/2,p1330/2]).

:- set_prolog_flag(optimise, true).
p1331_q(X,g(a,b)) :- nonvar(X).
p1331_q(g(X,X),[x]) :- nonvar(X).
p1331(h(f,f(_),123456789012345678901234567890),B) :- B = f(A), \+ (B is (2.5 / 3)).
p1331([[C,_]|A],C) :- ((! -> compare(B, B, 1.5) ; A = g(1.5,h(B,-0.0,A))), call((A = 'A b'))).
p1331(g(g(a,1.5),g([],1r3)),f(f(1.0))) :- A = 1, (C is (gcd(B,7) ^ 1), true).
sodp_prog(1331, random, [X,Y], p1331(X,Y), [p1331_q/2,p1331/2]).

:- set_prolog_flag(optimise, false).
p1332_q(a,g(a,b)) :- fail.
p1332_q(b,1r3).
p1332_q(X,"ab") :- var(X).
p1332_q(f(X),[]).
p1332_q([],a).
p1332(f(f(X)),g(X,b),0).
p1332([a,b|T],a,1) :- !.
p1332(g(a,X),h(a,b,c),2).
p1332(g(X,b),a,3) :- !.
p1332(g(a,X),g(a,X),4) :- p1332_q(a,_).
sodp_prog(1332, index, [K,V,I,Z], p1332(K,V,I), [p1332_q/2,p1332/3]).

:- set_prolog_flag(optimise, false).
p1333_q([x],a).
p1333_q(_,2).
p1333(A,_) :- C = g(B,g(A,f(1r3))), p1333_q(A,A).
sodp_prog(1333, random, [X,Y], p1333(X,Y), [p1333_q/2,p1333/2]).

:- set_prolog_flag(optimise, true).
p1334_q(a,f(a)).
p1334_q(f(b),123456789012345678901234567890) :- !.
p1334_q(_,a).
p1334_q(c,c) :- true.
p1334_q(f(X),2) :- nonvar(X).
p1334(g(X,b),_,0).
p1334(1r3,_,1) :- true.
sodp_prog(1334, index, [K,V,I,Z], p1334([a],V,I), [p1334_q/2,p1334/3]).

:- set_prolog_flag(optimise, false).
p1335_t(X,Y) :- X = f(Y), Y \= X.
p1335(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, error), ( catch(p1335_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(1335, flags, [R,E], p1335(R,E), [p1335/2,p1335_t/2]).

:- set_prolog_flag(optimise, false).
p1336_q([X|_],c).
p1336_q(f(f(c)),2).
p1336_q(123456789012345678901234567890,1).
p1336_q(f(b),Y).
p1336(B,g(C,f(f))) :- ((p1336_q(B,B) *-> compare(A, B, A) ; p1336_q(C,C)), findall(B, (p1336_q(C,A)), L)).
sodp_prog(1336, random, [X,Y], p1336(X,Y), [p1336_q/2,p1336/2]).

:- set_prolog_flag(optimise, false).
p1337_q(g(a,b),b).
p1337_q(g(X,X),1r3).
p1337_q(1.0,[]).
p1337_q(_,1.0) :- fail.
p1337(A,B) :- (findall(C, (call((!))), B) -> (p1337_q(C,C), call(',', p1337_q(C,_), !))).
sodp_prog(1337, random, [X,Y], p1337(X,Y), [p1337_q/2,p1337/2]).

:- set_prolog_flag(optimise, true).
p1338_q(X,1.0) :- nonvar(X).
p1338_q(_,Y).
p1338_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, fail, _, nb_setval(p1338_v, done)), !.
p1338_i(last,_,_,_,_).
p1338(X,S,C,Ex,Z,L,B) :- catch(once(p1338_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1338, cleanup, [X,S,C,Ex,Z,L,B], p1338(X,S,C,Ex,Z,L,B), [p1338_q/2,p1338/7,p1338_i/5]).

:- set_prolog_flag(optimise, true).
:- set_prolog_flag(double_quotes, codes).
p1339("ab", X) :- X = "cd".
p1339(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(1339, flags, [A,B], p1339(A,B), [p1339/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1340_d/1.
p1340_d(0).
p1340_d(1).
p1340(L,M) :- findall(X, (p1340_d(X), retract(p1340_d(2)), retract(p1340_d(X))), L), findall(Y, p1340_d(Y), M).
sodp_prog(1340, luv, [L,M], p1340(L,M), [p1340/2]).

:- set_prolog_flag(optimise, false).
p1341_e(a,c,1).
p1341_e(c,a,3).
p1341_e(c,c,5).
:- table p1341_t/2 as subsumptive.
p1341_t(X,Y) :- p1341_e(X,Y,_).
p1341_t(X,Y) :- p1341_e(X,Z,_), p1341_t(Z,Y).
p1341(L,M) :- findall(x, p1341_t(a,_), L), findall(Y, p1341_t(a,Y), M0), sort(M0, M).
sodp_prog(1341, tabled, [L,M], p1341(L,M), [p1341_e/3,p1341/2]).

:- set_prolog_flag(optimise, true).
p1342_q(g(X,X),g(a,b)).
p1342_q(f(f(c)),g(a,b)).
p1342_q(1.0,"ab").
p1342_t(A,B) :- undefined_p1342_x.
p1342_t(A,B) :- B = x, call(A).
p1342(X,Y,E,C,L,Z) :- catch(p1342_t(X,Y), E, true).
sodp_prog(1342, exc, [X,Y,E,C,L,Z], p1342(X,Y,E,C,L,Z), [p1342_q/2,p1342/6,p1342_t/2]).

:- set_prolog_flag(optimise, false).
p1343_e(a,b,5).
p1343_e(b,b,4).
p1343_e(c,a,1).
p1343_e(c,c,5).
:- table p1343_t(+,+,-).
p1343_t(X,Y,D) :- p1343_e(X,Y,D).
p1343_t(X,Y,D) :- p1343_t(X,Z,D1), p1343_e(Z,Y,D2), D is D1+D2.
p1343(L) :- findall(X-Y-D, p1343_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1343, tabled, [L], p1343(L), [p1343_e/3,p1343/1]).

:- set_prolog_flag(optimise, true).
p1344(0,A,B,R) :- R is (3 / B).
p1344(1,A,B,R) :- 2 < (2.5 ** -1), R is 7.
p1344(2,A,B,R) :- (0 >> A) > (sign(1) << 3), R is ((min(100,A) // 1.5) rem A).
sodp_prog(1344, arith, [N,R], p1344(N,2.5,0.0,R), [p1344/4]).

:- set_prolog_flag(optimise, false).
p1345_q(c,[x]) :- !.
p1345_q(f(a),1).
p1345([g(2,[]),g(C,B),h(B,C,1.5)],B) :- p1345_q(B,A).
p1345(_,C) :- call(p1345_q, C, C).
sodp_prog(1345, random, [X,Y], p1345(X,Y), [p1345_q/2,p1345/2]).

:- set_prolog_flag(optimise, false).
p1346_q(X,1.0) :- var(X).
p1346_q(1r3,f(b)).
p1346(g(C,f(A)),C) :- (sign(3) >= B -> atom(B) ; p1346_q(a,C)).
p1346(C,B) :- catch((((min(a,B) < A -> callable(B) ; B = B) ; \+ (B = h(f(B),f(C),A)))), E, (p1346_q(A,A))).
p1346(A,A) :- (((number(A), p1346_q(f(a),A)) *-> (B = [] *-> p1346_q(1,_) ; fail) ; throw(ball(B))) *-> throw(ball(C)) ; (throw(B) -> (compare(A, B, 1), p1346_q(f(a),A)))).
sodp_prog(1346, random, [X,Y], p1346(X,Y), [p1346_q/2,p1346/2]).

:- set_prolog_flag(optimise, false).
p1347_q(f(f(c)),1).
p1347_q(2,[x]).
p1347_q(X,f(a)) :- var(X).
p1347_q(f(b),Y) :- true.
p1347(B,A) :- catch(((call((p1347_q(C,_), !)) -> (C = -7r5, p1347_q(f(a),A)) ; (p1347_q(A,C) ; C = h(g(a,17),h(A,1r3,1r3),_)))), E, (p1347_q(B,C))).
p1347(g(f(C),1.0),A) :- (fail, true).
sodp_prog(1347, random, [X,Y], p1347(X,Y), [p1347_q/2,p1347/2]).

:- set_prolog_flag(optimise, false).
p1348_e(a,b,5).
p1348_e(c,d,2).
p1348_e(d,b,2).
p1348_e(d,c,1).
:- table p1348_t(+,+,max).
p1348_t(X,Y,D) :- p1348_e(X,Y,D).
p1348(L) :- findall(X-Y-D, p1348_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1348, tabled, [L], p1348(L), [p1348_e/3,p1348/1]).

:- set_prolog_flag(optimise, false).
p1349_q(1.0,b).
p1349_q(b,a).
p1349(g(X,X),_,R), integer(X) => R = H-T.
p1349("ab",_,R), X = Y => p1349_q(X,R).
p1349(f(X),_,R) => true.
p1349(f(X),K,R) => R = X.
sodp_prog(1349, ssu, [g(1,2),K,R,Z,W], p1349(g(1,2),K,R), [p1349_q/2,p1349/3]).

:- set_prolog_flag(optimise, false).
p1350_q(g(X,X),"ab").
p1350_q(a,f(a)).
p1350_q(_,_).
p1350_q(f(f(c)),Y).
p1350(B,f(f(1.5))) :- C = f([B]), findall(A, (((p1350_q(B,B) -> fail) ; p1350_q(B,A))), A).
sodp_prog(1350, random, [X,Y], p1350(X,Y), [p1350_q/2,p1350/2]).

:- set_prolog_flag(optimise, true).
p1351_q(X,"ab") :- nonvar(X).
p1351_q(f(X),[]).
p1351_q(a,1.0).
p1351_q(2,Y).
p1351([h(1r3,C,C)],h(g(b,f),2,17)) :- (p1351_q(A,C) -> p1351_q(a,B) ; A = g(_,g(C,-9223372036854775808))).
p1351(A,A) :- B = f(C), ((findall(C, (p1351_q(_,_)), C), throw(ball(_))) -> p1351_q(A,C) ; findall(B, ((! -> C = f(g(C,17)) ; C \= g(123456789012345678901234567890,g(b,A)))), A)).
sodp_prog(1351, random, [X,Y], p1351(X,Y), [p1351_q/2,p1351/2]).

:- set_prolog_flag(optimise, true).
p1352(A,B,C) :- catch((( nb_setval(p1352_k, f(A)), fail ; true ), nb_setval(p1352_k, f(g(B,B))), C = c), error(E,_), C = e(E)).
p1352(x,y,z).
sodp_prog(1352, global, [A,B,C], p1352(A,B,C), [p1352/3]).

:- set_prolog_flag(optimise, true).
p1353_q(1,c) :- true.
p1353_q([x],c).
p1353(f(_),B) :- (((C = 1 -> A is 0 ; p1353_q(f(a),B)), (B @< g([_,1,C],f(c)) -> A \=@= f(-7r5) ; A is pi)) ; !, (catch((string(A)), E, (p1353_q(A,_))) *-> (C = g(f,h(A,A,C)), true) ; (p1353_q(a,B), callable(A)))).
p1353(B,A) :- (A is 7, fail).
p1353(g(g(C,A),g(A,C)),17) :- p1353_q(C,A).
sodp_prog(1353, random, [X,Y], p1353(X,Y), [p1353_q/2,p1353/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1354_d/1.
p1354_d(0).
p1354_w(0) :- !.
p1354_w(N) :- ( p1354_d(_), retractall(p1354_d(_)), fail ; true ), M is N - 1, p1354_w(M).
p1354(L,M) :- p1354_w(2), findall(Y, p1354_d(Y), L), M = x.
sodp_prog(1354, luv, [L,M], p1354(L,M), [p1354/2]).

:- set_prolog_flag(optimise, true).
p1355_q(X,_) :- var(X).
p1355_q([],_).
p1355(A,f) :- A = g(g(h(B,c,-7r5),[B]),"ab"), (p1355_q(C,_) ; !, ((string(A) ; rational(C)) ; findall(A, (C = g(g(C,f),f("ab"))), L))).
p1355(B,[f(A)]) :- C = [2,g(c,g(-7r5,1.0)),f|A], (throw(ball(B)) -> ((B = g(h(C,a,B),h(1.5,C,B)) -> B = f("")) ; \+ (p1355_q(1,C))) ; call(',', p1355_q(C,_), !)).
p1355("ab",A) :- ((true ; A = f(1)) ; (!, !)).
sodp_prog(1355, random, [X,Y], p1355(X,Y), [p1355_q/2,p1355/2]).

:- set_prolog_flag(optimise, true).
p1356(X,Y,B) :- A = B, Y = [], (B ^ 0) =< (0 + 2.5), X = 1r3.
p1356(X,Y,A) :- !, X = 1r3, A = [A,B,f(1r3)], A = 1.5.
sodp_prog(1356, head, [X,g(U,W),Z,U,W], p1356(X,g(U,W),Z), [p1356/3]).

:- set_prolog_flag(optimise, false).
p1357(X,Y,C) :- Y = g(c,[A|B]), A = g(g(A,A),f(a)).
p1357(X,Y,f(h(h(B,A,-7r5),g("",-9223372036854775808),B))) :- Y = A.
p1357(X,Y,g(-1,c)) :- Y = h(f(_),C,A), A \== C, A = f(h(A,A,B)).
sodp_prog(1357, head, [f(U),g(U,W),Z,U,W], p1357(f(U),g(U,W),Z), [p1357/3]).

:- set_prolog_flag(optimise, false).
p1358_q(X,1) :- var(X).
p1358_q([X|_],_).
p1358_q(X,[x]) :- var(X).
p1358_q(123456789012345678901234567890,2).
p1358_q(X,c) :- nonvar(X).
p1358_q([x],f(f(c))) :- true.
p1358(X,f(f(X)),0).
p1358([],f(X),1) :- p1358_q(a,_).
p1358(1r3,g(a,X),2) :- !.
sodp_prog(1358, index, [K,V,I,Z], p1358(f(Z),f(f(c)),I), [p1358_q/2,p1358/3]).

:- set_prolog_flag(optimise, false).
p1359_q(1.0,1).
p1359_q(1r3,g(a,b)).
p1359(g(-9223372036854775808,f(a)),B) :- ((C = f([-1,b]), C \== -0.0), catch((A = g(-9223372036854775808,"")), _, (compare(C, C, h('A b',-1,C))))).
p1359(A,B) :- B = h(C,f(-7r5),g(B,[1|A])), (call((!)) ; (p1359_q(a,B) ; !, B = [[C,B],A,f(B)])).
p1359(B,A) :- p1359_q(B,_).
sodp_prog(1359, random, [X,Y], p1359(X,Y), [p1359_q/2,p1359/2]).

:- set_prolog_flag(optimise, true).
p1360_e(a,a,4).
p1360_e(a,c,2).
p1360_e(b,c,3).
p1360_e(c,b,3).
p1360_e(c,c,1).
:- table p1360_t/1, p1360_u/1.
p1360_t(X) :- p1360_e(X,Y,_), tnot(p1360_t(Y)).
p1360_u(a) :- tnot(p1360_u(b)).
p1360_u(b) :- tnot(p1360_u(a)).
p1360_u(c) :- tnot(p1360_u(a)).
p1360(X,T) :- member(X,[a,b,c,d]), call_delays(p1360_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1360, tabled, [X,T], p1360(X,T), [p1360_e/3,p1360/2]).

:- set_prolog_flag(optimise, false).
p1361_e(a,a,4).
p1361_e(a,b,2).
p1361_e(b,a,4).
p1361_e(b,b,4).
:- table p1361_t/1, p1361_u/1.
p1361_t(X) :- p1361_e(X,Y,_), tnot(p1361_t(Y)).
p1361_u(a) :- tnot(p1361_u(b)).
p1361_u(b) :- tnot(p1361_u(a)).
p1361_u(c) :- tnot(p1361_u(a)).
p1361(X,T) :- member(X,[a,b,c,d]), call_delays(p1361_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1361, tabled, [X,T], p1361(X,T), [p1361_e/3,p1361/2]).

:- set_prolog_flag(optimise, false).
p1362_e(a,c,3).
p1362_e(b,d,5).
p1362_e(c,a,2).
p1362_e(c,b,4).
p1362_e(d,d,5).
:- table p1362_t(+,+,last).
p1362_t(X,Y,D) :- p1362_e(X,Y,D).
p1362(L) :- findall(X-Y-D, p1362_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1362, tabled, [L], p1362(L), [p1362_e/3,p1362/1]).

:- set_prolog_flag(optimise, true).
p1363(X,Y,A) :- A = -9223372036854775808, Y = A.
p1363(X,Y,A) :- A = B, X = f(h(B,1.5,A)), X = h(A,C,f(A)).
sodp_prog(1363, head, [[U|W],g(h(123456789012345678901234567890,f,_),[-0.0,123456789012345678901234567890,a]),Z,U,W], p1363([U|W],g(h(123456789012345678901234567890,f,_),[-0.0,123456789012345678901234567890,a]),Z), [p1363/3]).

:- set_prolog_flag(optimise, true).
p1364_q(f(b),_).
p1364_q(123456789012345678901234567890,f(b)).
p1364_q(f(f(c)),f(f(c))) :- true.
p1364(C,f(C)) :- (call(((B = g(A,A) -> C = 1r3 ; A is 7))) ; ((p1364_q(a,_), p1364_q(A,C)) *-> (p1364_q(A,C) *-> p1364_q(C,A) ; !) ; \+ (p1364_q(B,_)))).
p1364(B,g(f(b),[1,-1,[]])) :- A = -7r5, call(',', p1364_q(B,_), !).
sodp_prog(1364, random, [X,Y], p1364(X,Y), [p1364_q/2,p1364/2]).

:- set_prolog_flag(optimise, true).
p1365_q(123456789012345678901234567890,f(b)).
p1365_q(2,[x]).
p1365(B,h(-7r5,-1,f(1))) :- \+ (((p1365_q(f(a),_), A = g(g(A,""),g(A,-1))), (a > truncate(100) -> (100 / C) =< (1 >> B)))).
p1365(g([B,A],g(A,A)),B) :- throw(ball(_)).
sodp_prog(1365, random, [X,Y], p1365(X,Y), [p1365_q/2,p1365/2]).

:- set_prolog_flag(optimise, true).
p1366_q(f(X),f(b)) :- fail.
p1366_q(X,g(a,b)) :- var(X).
p1366(g(C,C),g([B,B,C|B],A)) :- (true, p1366_q(_,B)).
sodp_prog(1366, random, [X,Y], p1366(X,Y), [p1366_q/2,p1366/2]).

:- set_prolog_flag(optimise, false).
p1367_q(2,_).
p1367_q(X,"ab") :- nonvar(X).
p1367_q([X|_],a).
p1367_q(a,f(b)).
p1367(C,f(f)) :- (p1367_q(a,C), p1367_q(1,A)).
p1367(B,f(123456789012345678901234567890)) :- C = h(C,g(B,_),A), ((p1367_q(C,C) -> ! ; p1367_q(a,B)) ; catch((!), error(E,_), (rational(B)))).
p1367(B,h(C,[A,C],f)) :- ((C = C ; !), (compare(B, A, f) -> A = g(0,h(b,C,B)) ; A = B)).
sodp_prog(1367, random, [X,Y], p1367(X,Y), [p1367_q/2,p1367/2]).

:- set_prolog_flag(optimise, true).
p1368_q(_,b).
p1368_q(f(b),2).
p1368_q(2,f(b)).
p1368_t(A,B) :- must_be(integer, A).
p1368_t(A,B) :- A = 1, p1368_q(A,B).
p1368(X,Y,E,C,L,Z) :- catch(\+ p1368_t(X,Y), E, true).
sodp_prog(1368, exc, [X,Y,E,C,L,Z], p1368(X,Y,E,C,L,Z), [p1368_q/2,p1368/6,p1368_t/2]).

:- set_prolog_flag(optimise, true).
p1369_q([x],[]).
p1369_q(X,a) :- var(X).
p1369_q(a,f(a)).
p1369_q([],"ab").
p1369_q(123456789012345678901234567890,a) :- !.
p1369_q([x],g(a,b)).
p1369(h(_,_,d),[],0) :- p1369_q(a,_).
p1369(b,g(X,b),1).
p1369(1r3,_,2) :- p1369_q(a,_).
p1369(1,[a],3) :- p1369_q(a,_).
p1369(f(X),b,4) :- !.
sodp_prog(1369, index, [K,V,I,Z], p1369(K,V,I), [p1369_q/2,p1369/3]).

:- set_prolog_flag(optimise, false).
p1370(0,A,B,R) :- R is 100, R == R, T is R.
p1370(1,A,B,R) :- R is -5.
p1370(2,A,B,R) :- R is 3.
sodp_prog(1370, arith, [N,R], p1370(N,2.5,-1,R), [p1370/4]).

:- set_prolog_flag(optimise, false).
p1371_q(1.0,g(a,b)) :- true.
p1371_q([],1).
p1371_q([x],1.0) :- !.
p1371_t(A,B) :- must_be(integer, A).
p1371_t(A,B) :- A = 1, throw(_).
p1371(X,Y,E,C,L,Z) :- catch(catch(p1371_t(X,Y), f(E,_,_), throw(again(x))), again(Z), true).
sodp_prog(1371, exc, [X,Y,E,C,L,Z], p1371(X,Y,E,C,L,Z), [p1371_q/2,p1371/6,p1371_t/2]).

:- set_prolog_flag(optimise, true).
p1372_q(b,2).
p1372_q(c,f(a)) :- true.
p1372_q(b,123456789012345678901234567890).
p1372_q(f(X),a).
p1372(C,f(h(C,C,-1))) :- (p1372_q(B,C) -> (((C ^ 3) > 7 ; A = [_,f(0),B|A]), (p1372_q(1,C) -> ! ; p1372_q(1,B))) ; ((A is ((A ^ 2) rem (C /\ 2)), C = 1) ; !, call((C = [g(f,0),B,B])))).
p1372(f(123456789012345678901234567890),A) :- (((B = g([B,C],A) ; !, !) *-> (fail ; C \== f(h(A,C,1.0))) ; (p1372_q(A,A), compare(C, A, g(A,_)))) -> (\+ (A is (gcd(-5,0) // B)) -> call(;, p1372_q(A,_), true))).
p1372(f(h(A,A,B)),C) :- (p1372_q(C,A), (findall(B, (p1372_q(A,B)), B), (A = g(A,h(B,-7r5,1)), !))).
sodp_prog(1372, random, [X,Y], p1372(X,Y), [p1372_q/2,p1372/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1373_d/1.
p1373_d(0).
p1373_d(1).
p1373_d(2).
p1373_d(3).
p1373(L,M) :- findall(R-X, (clause(p1373_d(X), true, R0), ignore(retract(p1373_d(3))), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p1373_d(Y), M).
sodp_prog(1373, luv, [L,M], p1373(L,M), [p1373/2]).

:- set_prolog_flag(optimise, true).
p1374_q(c,c).
p1374_q(g(a,b),Y).
p1374(X,_,R), atom(X) => R = X.
p1374(b,Z,R), (X == a ; X == b) => !, R = c.
p1374(g(X,Y),K,R), nonvar(X) => R = X.
sodp_prog(1374, ssu, [[1,2],K,R,Z,W], p1374([1,2],K,R), [p1374_q/2,p1374/3]).

:- set_prolog_flag(optimise, false).
p1375_q("ab",f(b)).
p1375_q(b,"ab") :- true.
p1375_q(f(a),_).
p1375_q(X,Y) :- var(X).
p1375(C,A) :- (true, true).
p1375(A,A) :- A = h(C,C,g(B,"")), ((rational(B) ; !, p1375_q(B,B)) ; (true ; !, A @< c)).
p1375(1,A) :- B = g(g("ab",[-7r5,B,1.5]),h(-0.0,c,[C,-0.0,B|B])), (fail *-> (2 ^ -1) =\= A ; C =:= A).
sodp_prog(1375, random, [X,Y], p1375(X,Y), [p1375_q/2,p1375/2]).

:- set_prolog_flag(optimise, false).
p1376_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1376_w(_) :- fail.
p1376_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p1376_h(K, O) ; Out = [B|O], p1376_h(K, O) ).
p1376(O,Os,E,B) :- catch(p1376_h(p1376_w([a,f(B),a]), O), E, true).
sodp_prog(1376, shift, [O,Os,E,B], p1376(O,Os,E,B), [p1376/4,p1376_w/1,p1376_h/2]).

:- set_prolog_flag(optimise, false).
p1377_q(f(b),"ab").
p1377_q("ab",f(a)) :- fail.
?=>((p1377(g(X,X),K,R), atom(X)), (R = yes)).
p1377(_,_,R), p1377_q(X,_) => R = H-T.
?=>((p1377(_,Z,R), X > 0), ((R = 1 ; R = 2))).
sodp_prog(1377, qssu, [g(1,1),K,R,Z,W], p1377(g(1,1),K,R), [p1377_q/2,p1377/3]).

:- set_prolog_flag(optimise, true).
p1378_e(a,c,4).
p1378_e(b,c,1).
p1378_e(c,b,4).
p1378_e(c,d,4).
p1378_e(d,c,1).
p1378_e(d,d,2).
:- table p1378_t/1, p1378_u/1.
p1378_t(X) :- p1378_e(X,Y,_), tnot(p1378_t(Y)).
p1378_u(a) :- tnot(p1378_u(b)).
p1378_u(b) :- tnot(p1378_u(a)).
p1378_u(c) :- fail.
p1378(X,T) :- member(X,[a,b,c,d]), call_delays(p1378_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1378, tabled, [X,T], p1378(X,T), [p1378_e/3,p1378/2]).

:- set_prolog_flag(optimise, true).
p1379_q(X,2) :- var(X).
p1379_q(a,g(a,b)) :- true.
p1379_q("ab",2).
p1379(g(C,B),C) :- (call((catch(((1 mod B) >= (100 * C)), ball(E), (B \=@= [_|B])))), ((p1379_q(f(a),A), A is (min(C,2.5) rem (2.5 rem 7))), (p1379_q(1,B) -> B = A ; B = A))).
p1379(B,f(g(A,B))) :- A = 1r3, (atom(C), p1379_q(B,_)).
p1379(0,B) :- C = [h(h(B,A,1.0),[C,b,a],[0,c]),g([A,A|A],B)|B], (p1379_q(B,A), throw(ball(_))).
sodp_prog(1379, random, [X,Y], p1379(X,Y), [p1379_q/2,p1379/2]).

:- set_prolog_flag(optimise, false).
p1380_q(f(b),123456789012345678901234567890).
p1380_q([],1.0).
p1380(C,C) :- p1380_q(B,_).
p1380(g(A,[-1|B]),f(h(-7r5,B,A))) :- A = g(h(g(A,1.0),h(B,B,0),g(C,0)),1r3), ((throw(B) ; (!, A = f([C,-7r5,0]))), p1380_q(C,A)).
p1380(a,g(h(B,c,C),[B|A])) :- p1380_q(C,C).
sodp_prog(1380, random, [X,Y], p1380(X,Y), [p1380_q/2,p1380/2]).

:- set_prolog_flag(optimise, true).
p1381(X,Y,B) :- Y = f([B,C|A]), X = [g(C,C),C].
p1381(X,Y,B) :- X = [A,g("ab",C),f(A)], Y = B, A = g(g(C,1),g(B,C)).
p1381(X,Y,B) :- A = f(B), Y = B, Y = A.
sodp_prog(1381, head, [[U|W],Y,Z,U,W], p1381([U|W],Y,Z), [p1381/3]).

:- set_prolog_flag(optimise, true).
p1382_q(X,c) :- var(X).
p1382_q([],123456789012345678901234567890).
p1382_q(X,f(f(c))) :- var(X).
p1382_q([],b).
p1382(C,f) :- call((call((p1382_q(a,_))))).
sodp_prog(1382, random, [X,Y], p1382(X,Y), [p1382_q/2,p1382/2]).

:- set_prolog_flag(optimise, false).
p1383_q(123456789012345678901234567890,g(a,b)).
p1383_q([x],_).
p1383_q(g(X,X),c).
p1383(A,B) :- (fail, compare(A, C, g(_,'A b'))).
sodp_prog(1383, random, [X,Y], p1383(X,Y), [p1383_q/2,p1383/2]).

:- set_prolog_flag(optimise, true).
p1384_q([x],f(b)).
p1384_q([x],f(b)).
p1384(B,A) :- (((C = 1.5, B is gcd(0,(C ** 0))) *-> \+ (A is B) ; call((p1384_q(a,_)))) ; !, ((p1384_q(A,A), float(B)), \+ (A =@= 17))).
p1384(B,f(h(_,C,1))) :- findall(C, (is_list(C)), L).
p1384([],f(2)) :- call(((C = g(f(A),-9223372036854775808), B == c))).
sodp_prog(1384, random, [X,Y], p1384(X,Y), [p1384_q/2,p1384/2]).

:- set_prolog_flag(optimise, true).
p1385_q(123456789012345678901234567890,f(f(c))).
p1385_q(123456789012345678901234567890,"ab").
p1385_q(_,[]).
p1385(A,A) :- (p1385_q(B,C) *-> fail ; !).
sodp_prog(1385, random, [X,Y], p1385(X,Y), [p1385_q/2,p1385/2]).

:- set_prolog_flag(optimise, false).
p1386(X,Y,g(B,g(B,C))) :- Y = g(h(2,A,A),-9223372036854775808), X = B, X = [[C,B|A],h(B,"ab",A)], B = -9223372036854775808.
p1386(X,Y,B) :- X = g(B,C), !, A = h(A,_,A), A = h("",f(A),g(B,1.0)).
sodp_prog(1386, head, [X,g(U,W),Z,U,W], p1386(X,g(U,W),Z), [p1386/3]).

:- set_prolog_flag(optimise, false).
p1387_q([x],1r3).
p1387_q(f(f(c)),_).
p1387([],_,R) => throw(ball(X)).
p1387(1,a,R), p1387_q(X,_) => throw(ball(X)).
p1387(g(X,Y),a,R), atom(X) => throw(ball(X)).
p1387(a,a,R), X = Y => throw(ball(X)).
sodp_prog(1387, ssu, [1,K,R,Z,W], p1387(1,K,R), [p1387_q/2,p1387/3]).

:- set_prolog_flag(optimise, true).
p1388_q(2,[x]).
p1388_q(c,1) :- true.
p1388_q(123456789012345678901234567890,1).
p1388_q(1r3,1.0).
p1388(f(g(A,B)),B) :- catch((A = "ab"), ball(E), (B = "ab")).
p1388(B,f(g(b,C))) :- catch(((p1388_q(a,_), A = 123456789012345678901234567890)), _, ((!, fail))).
sodp_prog(1388, random, [X,Y], p1388(X,Y), [p1388_q/2,p1388/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1389_d/1.
p1389_d(0).
p1389_d(1).
p1389(X,M) :- p1389_d(X), ignore(retract(p1389_d(3))), findall(Y, p1389_d(Y), M).
sodp_prog(1389, luv, [L,M], p1389(L,M), [p1389/2]).

:- set_prolog_flag(optimise, false).
p1390_q([],1).
p1390_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; throw(two)), !, throw(from_cleanup)), !.
p1390_i(last,_,_,_,_).
p1390(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1390_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1390, cleanup, [X,S,C,Ex,Z,L,B], p1390(X,S,C,Ex,Z,L,B), [p1390_q/2,p1390/7,p1390_i/5]).

:- set_prolog_flag(optimise, true).
p1391(0,A,B,R) :- R is abs(abs(max("a",A))).
p1391(1,A,B,R) :- A > cot(100), R is 1.
sodp_prog(1391, arith, [N,R], p1391(N,3,0,R), [p1391/4]).

:- set_prolog_flag(optimise, true).
p1392_q(f(X),c) :- var(X).
p1392_q(f(X),1r3) :- fail.
p1392_q(X,b) :- var(X).
p1392_q(X,c) :- nonvar(X).
p1392(B,f) :- (! -> p1392_q(A,B) ; fail).
p1392(1r3,C) :- (findall(C, ((integer(B) *-> ! ; A is (3 rem -5))), A), ((fail, !), ((1 // 100) > (2.5 mod 0) -> ! ; p1392_q(1,B)))).
sodp_prog(1392, random, [X,Y], p1392(X,Y), [p1392_q/2,p1392/2]).

:- set_prolog_flag(optimise, false).
p1393_q(1,Y).
p1393_q([x],Y) :- true.
p1393(_,K,R), (X == a ; X == b) => R = yes.
p1393(1.0,K,R) => (R = 1 ; R = 2).
p1393([],_,R), nonvar(X) => fail.
p1393(a,Z,R), nonvar(X) => !, R = c.
sodp_prog(1393, ssu, [g(1,2),K,R,Z,W], p1393(g(1,2),K,R), [p1393_q/2,p1393/3]).

:- set_prolog_flag(optimise, false).
p1394_e(a,a,2).
p1394_e(b,a,2).
p1394_e(b,b,4).
:- table p1394_t/2.
p1394_t(X,Y) :- p1394_e(X,Y,_).
p1394_t(X,Y) :- p1394_t(X,Z), p1394_t(Z,Y).
p1394(L) :- findall(X-Y, (p1394_t(X,Y)), L0), sort(L0, L).
p1394_c(X,Y) :- p1394_t(X,Y).
sodp_prog(1394, tabled, [L,M], (p1394(L), findall(X-Y, p1394_c(X,Y), M0), sort(M0,M)), [p1394_e/3,p1394/1]).

:- set_prolog_flag(optimise, false).
p1395_q(f(X),[x]).
p1395_q(123456789012345678901234567890,1.0).
p1395_q(c,1.0).
p1395_q(f(X),f(a)) :- fail.
p1395(f(b),g(a,X),0).
p1395("ab",h(_,_,d),1).
p1395(h(a,b,c),[a],2).
sodp_prog(1395, index, [K,V,I,Z], p1395([a],a,I), [p1395_q/2,p1395/3]).

:- set_prolog_flag(optimise, true).
p1396(X,Y,A) :- A = 17.
p1396(X,Y,B) :- A = -1, A = a, B is 2.5, Y = A.
p1396(X,Y,g(f(h(C,17,A)),b)) :- A = [f,f(123456789012345678901234567890),f(123456789012345678901234567890)], Y = [g(A,A)|B], Y = g(g("",17),f(C)).
sodp_prog(1396, head, [[U|W],g(U,W),Z,U,W], p1396([U|W],g(U,W),Z), [p1396/3]).

:- set_prolog_flag(optimise, true).
p1397_q(1r3,c) :- fail.
p1397_q([X|_],123456789012345678901234567890).
p1397_q([],2).
p1397(A,1.5) :- (throw(ball(A)), findall(A, ((p1397_q(a,C) -> B = f ; true)), L)).
p1397(C,A) :- ((throw(ball(A)) ; (A \= 1.0 -> true ; p1397_q(f(a),B))), (call((2 =\= (1.5 // B))), (p1397_q(A,A), !))).
p1397(-1,[A,f(A),f(C)]) :- A = f(f(A)), \+ (rational(C)).
sodp_prog(1397, random, [X,Y], p1397(X,Y), [p1397_q/2,p1397/2]).

:- set_prolog_flag(optimise, false).
p1398_q(f(X),f(f(c))).
p1398_q(c,f(f(c))).
p1398_q(1,[x]).
p1398_q([],b) :- !.
p1398_q(1,[]).
p1398_q(_,1).
p1398(f(b),1.0,0).
p1398(f(a),1,1).
p1398([H|T],[],2).
p1398(1r3,X,3) :- !.
p1398(f(X),[],4).
sodp_prog(1398, index, [K,V,I,Z], p1398(h(Z,b,d),b,I), [p1398_q/2,p1398/3]).

:- set_prolog_flag(optimise, true).
p1399_q(g(X,X),_).
p1399_q("ab",f(a)).
?=>((p1399(1.0,K,R), integer(X)), (R = yes)).
?=>((p1399(X,_,R), !), (R = yes)).
?=>((p1399([H|T],a,R), !), (fail)).
sodp_prog(1399, qssu, [Z,K,R,Z,W], p1399(Z,K,R), [p1399_q/2,p1399/3]).

:- set_prolog_flag(optimise, true).
p1400_e(b,c,4).
p1400_e(b,d,2).
p1400_e(c,c,3).
p1400_e(d,b,2).
:- table p1400_t/2.
p1400_t(X,X) :- p1400_e(X,_,_).
p1400_t(X,Y) :- p1400_e(X,Z,_), p1400_t(Z,Y).
p1400(L) :- findall(X-Y, (p1400_t(X,Y)), L0), sort(L0, L).
p1400_c(X,Y) :- p1400_t(X,Y).
sodp_prog(1400, tabled, [L,M], (p1400(L), findall(X-Y, p1400_c(X,Y), M0), sort(M0,M)), [p1400_e/3,p1400/1]).

:- set_prolog_flag(optimise, false).
p1401_q(2,1.0) :- true.
p1401_q(b,2).
p1401_q(g(X,X),f(a)).
p1401_q(123456789012345678901234567890,f(b)).
p1401(h(-9223372036854775808,B,[-0.0,C,B]),A) :- p1401_q(A,C).
p1401(g(h(1.5,C,B),'A b'),1.5) :- ((p1401_q(a,B) *-> 0 > -5 ; A is 1) *-> catch((B = B), _, (p1401_q(B,B))) ; call((B = B))).
p1401(B,[g(_,[]),f(A),A|B]) :- forall(p1401_q(B,B), (p1401_q(a,A))).
sodp_prog(1401, random, [X,Y], p1401(X,Y), [p1401_q/2,p1401/2]).

:- set_prolog_flag(optimise, false).
p1402_q("ab",2) :- fail.
p1402_q(g(a,b),1.0).
p1402(A,B) :- findall(A, (p1402_q(f(a),B)), B).
p1402(c,[g(f,A),["ab",B]|B]) :- A = g(h(f(C),a,g(A,2)),1r3), call(->, p1402_q(C,_), true).
sodp_prog(1402, random, [X,Y], p1402(X,Y), [p1402_q/2,p1402/2]).

:- set_prolog_flag(optimise, true).
p1403_e(a,b,4).
p1403_e(b,a,3).
p1403_e(b,b,1).
:- table p1403_t/2.
p1403_t(X,Y) :- p1403_e(X,Y,_).
p1403_t(X,Y) :- p1403_t(X,Z), p1403_t(Z,Y).
p1403(L) :- findall(X-Y, (p1403_t(X,Y)), L0), sort(L0, L).
p1403_c(X,Y) :- p1403_t(a,Y).
sodp_prog(1403, tabled, [L,M], (p1403(L), findall(X-Y, p1403_c(X,Y), M0), sort(M0,M)), [p1403_e/3,p1403/1]).

:- set_prolog_flag(optimise, false).
p1404_q(g(X,X),f(f(c))).
p1404_q(f(X),123456789012345678901234567890).
p1404_q(g(X,X),_).
p1404_q("ab",123456789012345678901234567890) :- !.
p1404_q(f(b),123456789012345678901234567890).
p1404_q(1,_).
p1404("ab","ab",0).
p1404([a],1.0,1).
sodp_prog(1404, index, [K,V,I,Z], p1404(K,V,I), [p1404_q/2,p1404/3]).

:- set_prolog_flag(optimise, false).
p1405_q([X|_],1.0).
p1405_q(2,f(b)) :- !.
p1405([[17,C,123456789012345678901234567890],[],h(_,_,17)|A],B) :- \+ (p1405_q(A,A)).
p1405(-9223372036854775808,f) :- p1405_q(C,_).
p1405(h(-1,[b,A,0],1.0),C) :- \+ ((A = f, true)).
sodp_prog(1405, random, [X,Y], p1405(X,Y), [p1405_q/2,p1405/2]).

:- set_prolog_flag(optimise, true).
p1406_q(g(a,b),[x]).
p1406_q(f(f(c)),2).
p1406_q(f(a),"ab").
p1406_t(A,B) :- throw(f(A,B,_)).
p1406_t(A,B) :- B = x, throw(_).
p1406(X,Y,E,C,L,Z) :- catch((p1406_t(X,Y), fail ; X = after), f(E,_,_), true).
sodp_prog(1406, exc, [X,Y,E,C,L,Z], p1406(X,Y,E,C,L,Z), [p1406_q/2,p1406/6,p1406_t/2]).

:- set_prolog_flag(optimise, false).
p1407(0,A,B,R) :- R is max(min(3,2),succ_x(0)).
p1407(1,A,B,R) :- R is (((3 rem B) rem 0) * ((0 ** -1) * -5)).
p1407(2,A,B,R) :- R is max_tagged_integer.
sodp_prog(1407, arith, [N,R], p1407(N,2.5,0,R), [p1407/4]).

:- set_prolog_flag(optimise, true).
p1408_q(f(b),f(f(c))).
p1408_q(f(b),g(a,b)).
p1408_q(_,2).
p1408(A,C) :- (C is max(sign(-5),-5) ; !, p1408_q(_,B)).
p1408(A,f(1r3)) :- A = B, ((p1408_q(_,_) ; !, p1408_q(_,B)) -> (B @> "" *-> ! ; A =@= f(C)) ; (compare(C, B, f(C)), var(C))).
sodp_prog(1408, random, [X,Y], p1408(X,Y), [p1408_q/2,p1408/2]).

:- set_prolog_flag(optimise, false).
p1409(X,Y,B) :- Y = 'A b', A = C, !.
p1409(X,Y,B) :- Y = 0, A is ((3 * 100) - inf).
p1409(X,Y,f(g(B,-0.0))) :- 2 =< pi, X = g(17,C), X = B.
sodp_prog(1409, head, [X,Y,Z,U,W], p1409(X,Y,Z), [p1409/3]).

:- set_prolog_flag(optimise, true).
p1410_q(2,2).
p1410_q(g(X,X),_).
p1410_q([x],"ab").
p1410_q(f(X),g(a,b)).
p1410(g(A,[""|A]),h(A,0,g(C,A))) :- (((7 >= (B // 2.5), A @< h([B,B|A],h(a,B,A),[c])), findall(A, (p1410_q(B,B)), L)) -> ((!, (9223372036854775807 >> C) >= (0 xor C)) ; !, (C = g(f(A),f), C is min((7 << 3),(2 ^ 3)))) ; (throw(ball(_)) -> (p1410_q(f(a),B) ; p1410_q(f(a),C)))).
p1410(B,f(1.5)) :- (p1410_q(a,C) *-> 0 >= B ; p1410_q(B,A)).
sodp_prog(1410, random, [X,Y], p1410(X,Y), [p1410_q/2,p1410/2]).

:- set_prolog_flag(optimise, true).
p1411_e(a,b,4).
p1411_e(d,b,2).
:- table p1411_t(+,+,min).
p1411_t(X,Y,D) :- p1411_e(X,Y,D).
p1411_t(X,Y,D) :- p1411_t(X,Z,D1), p1411_e(Z,Y,D2), D is D1+D2.
p1411(L) :- findall(X-Y-D, p1411_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1411, tabled, [L], p1411(L), [p1411_e/3,p1411/1]).

:- set_prolog_flag(optimise, true).
p1412_q("ab",2).
p1412_q("ab",[]).
p1412(C,B) :- ((B is (1 ^ 2), atomic(A)), \+ (C = A)).
p1412(B,B) :- (B is 3, B =@= _).
p1412(B,[f(C)]) :- (float(C), A \== C).
sodp_prog(1412, random, [X,Y], p1412(X,Y), [p1412_q/2,p1412/2]).

:- set_prolog_flag(optimise, true).
p1413_q(f(f(c)),f(b)).
p1413_q(2,f(f(c))).
p1413_q([x],g(a,b)).
p1413_q(1.0,2).
p1413(B,C) :- ((p1413_q(B,A), (compare(C, B, C), B is C)) ; (catch((B = g(f(-7r5),1)), E, (C @=< B)), \+ (!))).
p1413([g(A,""),[A,B]|C],C) :- A = B, \+ ((p1413_q(C,_), p1413_q(B,B))).
sodp_prog(1413, random, [X,Y], p1413(X,Y), [p1413_q/2,p1413/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1414_d/1.
p1414_d(0).
p1414_w(0) :- !.
p1414_w(N) :- ( p1414_d(_), retract(p1414_d(0)), fail ; true ), M is N - 1, p1414_w(M).
p1414(L,M) :- p1414_w(2), findall(Y, p1414_d(Y), L), M = x.
sodp_prog(1414, luv, [L,M], p1414(L,M), [p1414/2]).

:- set_prolog_flag(optimise, true).
p1415_q(X,1r3) :- nonvar(X).
p1415_q(_,a).
p1415_q(f(X),1.0).
p1415_q(f(f(c)),a).
p1415(f(-1),_) :- (((p1415_q(1,C) ; B = f('A b')) ; !, \+ (B \== g(1.5,C))) *-> catch(((!, A = f(b))), error(E,_), (((7 div [1]) > 2, !))) ; (p1415_q(C,A), call(',', p1415_q(C,_), !))).
sodp_prog(1415, random, [X,Y], p1415(X,Y), [p1415_q/2,p1415/2]).

:- set_prolog_flag(optimise, true).
p1416_q(g(a,b),f(f(c))).
p1416_q(g(X,X),"ab") :- !.
p1416_q(f(X),2) :- var(X).
p1416("ab",f(a),0) :- true.
p1416(g(a,X),g(X,b),1) :- true.
sodp_prog(1416, index, [K,V,I,Z], p1416(1.0,b,I), [p1416_q/2,p1416/3]).

:- set_prolog_flag(optimise, false).
p1417(0,A,B,R) :- ( R is gcd(2.5,gcd((1 xor 1),(0 ^ 2))) -> true ; R = no ).
p1417(1,A,B,R) :- B =< A, R is \(A).
p1417(2,A,B,R) :- min(3,(7 * -5)) =< 100, R is A.
sodp_prog(1417, arith, [N,R], p1417(N,1,2,R), [p1417/4]).

:- set_prolog_flag(optimise, true).
p1418_e(a,b,1).
p1418_e(a,c,4).
p1418_e(b,b,3).
p1418_e(c,c,3).
:- table p1418_t/2 as subsumptive.
p1418_t(X,Y) :- p1418_e(X,Y,_).
p1418_t(X,Y) :- p1418_e(X,Z,_), p1418_t(Z,Y).
p1418(L,M) :- findall(x, p1418_t(_,_), L), findall(Y, p1418_t(a,Y), M0), sort(M0, M).
sodp_prog(1418, tabled, [L,M], p1418(L,M), [p1418_e/3,p1418/2]).

:- set_prolog_flag(optimise, false).
p1419_q(2,f(b)).
p1419_q(b,_).
p1419_q([X|_],1.0).
p1419([],C) :- throw(ball(_)).
p1419(A,C) :- (catch(((p1419_q(C,C) -> true ; e > (C mod C))), E, (throw(ball(_)))), (\+ (p1419_q(A,C)) *-> (p1419_q(_,_) ; A is (3 ^ 10)) ; \+ (B = 2))).
p1419(C,B) :- (((A \== g('A b',g(B,1)) -> B is nan ; p1419_q(A,_)) ; !, (rational(B) ; !, p1419_q(B,_))), (((A rem 2) =< 3 -> true) ; \+ (B is ((0 div B) + 9223372036854775807)))).
sodp_prog(1419, random, [X,Y], p1419(X,Y), [p1419_q/2,p1419/2]).

:- set_prolog_flag(optimise, false).
p1420(X,Y,C) :- atomic(C), Y = 0.
p1420(X,Y,B) :- Y = g(g(0,B),123456789012345678901234567890), X = 1r3.
p1420(X,Y,C) :- !, compare(C, A, f(C)), A = g([C],f(C)), X = b.
sodp_prog(1420, head, [[U|W],1,Z,U,W], p1420([U|W],1,Z), [p1420/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p1421_d/1.
p1421_d(0).
p1421_d(1).
p1421_d(2).
p1421_d(3).
p1421(L,M) :- findall(X, (p1421_d(X), retract(p1421_d(X)), abolish(p1421_d/1)), L), findall(Y, p1421_d(Y), M).
sodp_prog(1421, luv, [L,M], p1421(L,M), [p1421/2]).

:- set_prolog_flag(optimise, false).
p1422_q(f(a),c).
p1422_q(123456789012345678901234567890,c).
p1422(g(X,Y),Z,R), X == a => (R = 1 ; R = 2).
p1422(g(X,X),a,R), X > 0 => throw(ball(X)).
p1422(X,Z,R), ! => throw(ball(X)).
p1422("ab",a,R), p1422_q(X,_) => throw(ball(X)).
sodp_prog(1422, ssu, [g(1,1),K,R,Z,W], p1422(g(1,1),K,R), [p1422_q/2,p1422/3]).

:- set_prolog_flag(optimise, true).
p1423_q(f(f(c)),1).
p1423_q(c,123456789012345678901234567890).
p1423_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p1423_q(a,X), exit, true), X > 1.
p1423_i(last,_,_,_,_).
p1423(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1423_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1423, cleanup, [X,S,C,Ex,Z,L,B], p1423(X,S,C,Ex,Z,L,B), [p1423_q/2,p1423/7,p1423_i/5]).

:- set_prolog_flag(optimise, false).
p1424_q(f(b),c).
p1424_q(X,"ab") :- nonvar(X).
p1424_q([X|_],b).
p1424_q(1r3,123456789012345678901234567890).
p1424(B,c) :- ((p1424_q(B,A), p1424_q(C,A)) -> p1424_q(B,C)).
p1424(C,[]) :- B = A, call(',', p1424_q(B,_), !).
sodp_prog(1424, random, [X,Y], p1424(X,Y), [p1424_q/2,p1424/2]).

:- set_prolog_flag(optimise, false).
p1425(0,A,B,R) :- ( R is truncate(7) -> true ; R = no ).
p1425(1,A,B,R) :- R is (max((100 /\ 0),1) >> 1).
sodp_prog(1425, arith, [N,R], p1425(N,a,5,R), [p1425/4]).

:- set_prolog_flag(optimise, false).
p1426_q(c,f(b)).
p1426_q(g(X,X),1r3).
p1426_q(123456789012345678901234567890,g(a,b)).
p1426(C,C) :- findall(A, (C = g([f,-1,C|A],f(-1))), A).
p1426(1.5,C) :- call((fail ; !, p1426_q(B,C))).
p1426(C,A) :- B = c, ((p1426_q(C,A), (compare(B, B, h(A,_,2)) *-> B is (-5 * (2.5 << 10)) ; C = f(1))) -> ((p1426_q(A,C), p1426_q(A,B)) *-> (p1426_q(1,B) ; A = [f(B)|A]) ; (A \= h(A,g(17,C),g(C,B)) -> B = 1.0)) ; (call((p1426_q(C,B))) ; (p1426_q(_,A) ; B = [f]))).
sodp_prog(1426, random, [X,Y], p1426(X,Y), [p1426_q/2,p1426/2]).

:- set_prolog_flag(optimise, false).
p1427_q(1r3,b).
p1427_q(1,123456789012345678901234567890).
p1427_q(g(a,b),g(a,b)) :- !.
p1427(g(A,[B,B,""]),f(g(C,1.5))) :- (p1427_q(f(a),B) ; true).
sodp_prog(1427, random, [X,Y], p1427(X,Y), [p1427_q/2,p1427/2]).

:- set_prolog_flag(optimise, false).
p1428_q(f(f(c)),c).
p1428_q(f(f(c)),f(b)) :- !.
p1428_q(g(a,b),c) :- fail.
p1428_q("ab",[]).
p1428_q(f(X),Y) :- var(X).
p1428_q("ab",123456789012345678901234567890).
p1428([a,b|T],h(_,_,d),0).
p1428([a],[a,b|T],1).
p1428(a,g(a,X),2) :- true.
p1428(X,g(a,X),3).
p1428([H|T],h(_,_,d),4) :- !.
sodp_prog(1428, index, [K,V,I,Z], p1428(1,1r3,I), [p1428_q/2,p1428/3]).

:- set_prolog_flag(optimise, false).
p1429_q([x],f(b)).
p1429_q(f(a),1).
p1429_q(f(X),"ab").
p1429(B,f([0|C])) :- C = g(f(-0.0),f(f(C))), (catch(((A is cot(integer(B)), B = h(g(C,C),b,f(_)))), _, ((A =< \(1), true))) ; p1429_q(A,C)).
p1429("ab",h(g(c,B),-9223372036854775808,g(A,C))) :- C = [f(h(-7r5,B,c))|C], catch(((fail ; !, p1429_q(1,A))), error(E,_), (p1429_q(A,_))).
sodp_prog(1429, random, [X,Y], p1429(X,Y), [p1429_q/2,p1429/2]).

:- set_prolog_flag(optimise, false).
p1430_q(1,g(a,b)) :- !.
p1430_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p1430_q(_,X), external_exception(Ex), writeq_x = writeq_x), true.
p1430_i(last,_,_,_,_).
p1430(X,S,C,Ex,Z,L,B) :- catch(once(p1430_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1430, cleanup, [X,S,C,Ex,Z,L,B], p1430(X,S,C,Ex,Z,L,B), [p1430_q/2,p1430/7,p1430_i/5]).

:- set_prolog_flag(optimise, true).
p1431_q(123456789012345678901234567890,1).
p1431_q("ab",1.0).
p1431_q(1.0,[x]) :- !.
p1431_q(g(a,b),g(a,b)).
p1431(A,C) :- A = h(f(f([])),f(f(A)),""), (p1431_q(C,B) -> (p1431_q(B,_) *-> true ; A = h(h(A,0,-0.0),h(B,f,A),f(A)))).
sodp_prog(1431, random, [X,Y], p1431(X,Y), [p1431_q/2,p1431/2]).

:- set_prolog_flag(optimise, true).
p1432(0,A,B,R) :- 100 =< ((B rem 2.5) >> gcd(100,100)), R is 3.
p1432(1,A,B,R) :- R is \(1.5).
p1432(2,A,B,R) :- catch(R is 2, error(E,C), R = caught(E,C)).
sodp_prog(1432, arith, [N,R], p1432(N,1,-1,R), [p1432/4]).

:- set_prolog_flag(optimise, true).
p1433_q(b,Y).
p1433_q(c,1.0).
p1433(B,h(C,[-7r5],h("",C,A))) :- (fail, A = -7r5).
p1433([[B,C]|B],f(B)) :- A = [f(1.5)], call((B =@= B)).
p1433(g(g(A,C),0),C) :- C = g(C,h(f(B),g(-9223372036854775808,B),[])), (A = f(a), compare(C, B, 17)).
sodp_prog(1433, random, [X,Y], p1433(X,Y), [p1433_q/2,p1433/2]).

:- set_prolog_flag(optimise, false).
p1434_e(a,a,3).
p1434_e(b,b,2).
p1434_e(b,c,5).
p1434_e(c,d,3).
p1434_e(d,c,4).
:- table p1434_t/2 as subsumptive.
p1434_t(X,Y) :- p1434_e(X,Y,_).
p1434_t(X,Y) :- p1434_e(X,Z,_), p1434_t(Z,Y).
p1434(L,M) :- findall(x, p1434_t(a,_), L), findall(Y, p1434_t(Y,Y), M0), sort(M0, M).
sodp_prog(1434, tabled, [L,M], p1434(L,M), [p1434_e/3,p1434/2]).

:- set_prolog_flag(optimise, false).
p1435(0,A,B,R) :- 100 =< ((2 div 3) - 7), R is -5.
p1435(1,A,B,R) :- 0 =< 2, R is (0 ** 0).
sodp_prog(1435, arith, [N,R], p1435(N,1,0,R), [p1435/4]).

:- set_prolog_flag(optimise, false).
p1436_q(1r3,f(b)).
p1436_q(b,_).
p1436_q(1.0,c).
p1436_t(A,B) :- B is 1/0.
p1436_t(A,B) :- p1436_q(A,B), atom_length(A, B).
p1436(X,Y,E,C,L,Z) :- catch(p1436_t(X,Y), error(E, context(C,_)), true).
sodp_prog(1436, exc, [X,Y,E,C,L,Z], p1436(X,Y,E,C,L,Z), [p1436_q/2,p1436/6,p1436_t/2]).

:- set_prolog_flag(optimise, false).
p1437_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1437_w(_) :- shift(end).
p1437_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1437_h(K, O) ; Out = [B|O], p1437_h(K, O) ).
p1437(O,Os,E,B) :- catch(p1437_h(p1437_w([]), O), E, true).
sodp_prog(1437, shift, [O,Os,E,B], p1437(O,Os,E,B), [p1437/4,p1437_w/1,p1437_h/2]).

:- set_prolog_flag(optimise, false).
p1438_q(b,c).
p1438_q(1r3,[]).
p1438(A,0) :- B = g(f(h(1,A,-9223372036854775808)),c), (!, (100 ^ 1) >= truncate(2.5)).
p1438(A,A) :- (p1438_q(f(a),A), compare(C, B, [c])).
sodp_prog(1438, random, [X,Y], p1438(X,Y), [p1438_q/2,p1438/2]).

:- set_prolog_flag(optimise, true).
p1439_q(f(X),"ab") :- true.
p1439_q(c,1.0).
p1439_q(1,a) :- !.
p1439_q(c,1).
p1439(B,1) :- (call((callable(A))) ; (number(A) ; fail)).
sodp_prog(1439, random, [X,Y], p1439(X,Y), [p1439_q/2,p1439/2]).

:- set_prolog_flag(optimise, true).
p1440_q([],1).
p1440_q(g(a,b),a).
p1440(B,B) :- throw(B).
sodp_prog(1440, random, [X,Y], p1440(X,Y), [p1440_q/2,p1440/2]).

:- set_prolog_flag(optimise, false).
p1441_q([X|_],2).
p1441_q(X,2) :- var(X).
p1441_q([x],f(a)).
p1441_q(f(a),2).
p1441(B,f(h(B,B,1))) :- B = h(1.5,[g(C,-0.0),f(1r3)],[[_,"ab",A]|A]), catch(((! ; p1441_q(a,A))), error(E,_), ((p1441_q(B,A), A =@= C))).
p1441(B,2) :- ((2.5 - 2.5) =:= (2 ^ 3), A = B).
sodp_prog(1441, random, [X,Y], p1441(X,Y), [p1441_q/2,p1441/2]).

:- set_prolog_flag(optimise, false).
p1442_q(f(b),c).
p1442_q(f(b),1r3) :- fail.
p1442_q(_,"ab").
p1442_q(f(f(c)),123456789012345678901234567890).
p1442(123456789012345678901234567890,[a],0).
p1442(f(b),f(a),1).
sodp_prog(1442, index, [K,V,I,Z], p1442(1.0,V,I), [p1442_q/2,p1442/3]).

:- set_prolog_flag(optimise, true).
p1443_q(1,[]).
p1443_q(c,f(f(c))).
p1443([],Z,R), (X == a ; X == b) => R = f(X,Y).
?=>(p1443([],a,R), (R = X)).
?=>((p1443(1.0,_,R), X == a), (fail)).
sodp_prog(1443, qssu, [f(Z),K,R,Z,W], p1443(f(Z),K,R), [p1443_q/2,p1443/3]).

:- set_prolog_flag(optimise, false).
p1444_q(a,[]) :- !.
p1444_q(c,b) :- !.
p1444_q([],123456789012345678901234567890).
p1444_q(b,a).
p1444(C,C) :- (call((p1444_q(C,_), !)) ; catch((call((true))), E, ((true, p1444_q(a,_))))).
p1444(_,-9223372036854775808) :- ((B = g(1,g([],-7r5)) -> fail) -> (p1444_q(B,A), C = f(["ab",c,C]))).
p1444(f('A b'),f(A)) :- p1444_q(C,B).
sodp_prog(1444, random, [X,Y], p1444(X,Y), [p1444_q/2,p1444/2]).

:- set_prolog_flag(optimise, true).
p1445_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1445_w(_) :- true.
p1445_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1445_h(K, O) ; Out = [B|O], p1445_h(K, O) ).
p1445(O,Os,E,B) :- (p1445_h(p1445_w([2,1]), O), !).
sodp_prog(1445, shift, [O,Os,E,B], p1445(O,Os,E,B), [p1445/4,p1445_w/1,p1445_h/2]).

:- set_prolog_flag(optimise, true).
p1446(0,A,B,R) :- ( R is gcd(A,gcd(7,(1 xor 0))) -> true ; R = no ).
p1446(1,A,B,R) :- catch(R is -((2 rem float(B))), error(E,C), R = caught(E,C)).
sodp_prog(1446, arith, [N,R], p1446(N,3,0,R), [p1446/4]).

:- set_prolog_flag(optimise, true).
p1447_q(1,123456789012345678901234567890).
p1447_q(1r3,c).
?=>((p1447([H|T],K,R), X == a), (!, R = c)).
?=>((p1447([H|T],K,R), X \== Y), (R = f(X,Y))).
sodp_prog(1447, qssu, [[1,2],K,R,Z,W], p1447([1,2],K,R), [p1447_q/2,p1447/3]).

:- set_prolog_flag(optimise, true).
p1448_q(2,_).
p1448_q(b,g(a,b)).
p1448_q(a,g(a,b)).
p1448_q(X,[x]) :- nonvar(X).
p1448(g(g(B,1.0),B),C) :- p1448_q(C,C).
p1448(B,C) :- (!, true).
p1448([],B) :- p1448_q(C,B).
sodp_prog(1448, random, [X,Y], p1448(X,Y), [p1448_q/2,p1448/2]).

:- set_prolog_flag(optimise, false).
p1449(X,Y,B) :- !, Y = C, A = 'A b', Y = f, B \=@= A.
p1449(X,Y,h(b,[f(C),g(C,C)],1.0)) :- A = B, Y = f(f(C)), B == [-1|C].
p1449(X,Y,h(B,f(1r3),[-9223372036854775808])) :- X = [g(_,""),"",g(B,C)], !.
sodp_prog(1449, head, [h(f(b),g(2,c),h(b,1r3,1r3)),g(U,W),Z,U,W], p1449(h(f(b),g(2,c),h(b,1r3,1r3)),g(U,W),Z), [p1449/3]).

:- set_prolog_flag(optimise, true).
p1450_q([],b).
p1450_q("ab",b).
p1450_q([x],f(f(c))).
p1450_t(A,B) :- A = f(B), throw(A).
p1450_t(A,B) :- p1450_q(A,B), length(A, a).
p1450(X,Y,E,C,L,Z) :- catch(\+ p1450_t(X,Y), E, true).
sodp_prog(1450, exc, [X,Y,E,C,L,Z], p1450(X,Y,E,C,L,Z), [p1450_q/2,p1450/6,p1450_t/2]).

:- set_prolog_flag(optimise, false).
p1451_q(g(a,b),b).
p1451_q(1r3,2).
p1451(_,Z,R), ! => (R = 1 ; R = 2).
p1451(f(X),a,R), X = Y => p1451_q(X,R).
p1451(b,Z,R), ! => true.
sodp_prog(1451, ssu, [a,K,R,Z,W], p1451(a,K,R), [p1451_q/2,p1451/3]).

:- set_prolog_flag(optimise, true).
p1452_q(X,"ab") :- nonvar(X).
p1452_q(123456789012345678901234567890,f(f(c))).
p1452_q("ab",f(a)) :- fail.
p1452(C,[17,2,f(C)]) :- A = C, findall(A, (B = [-1,[],[B,B,-9223372036854775808|C]]), B).
p1452(C,A) :- ((\+ (p1452_q(1,C)) ; (compare(A, C, _), C = 123456789012345678901234567890)) ; p1452_q(A,C)).
sodp_prog(1452, random, [X,Y], p1452(X,Y), [p1452_q/2,p1452/2]).

:- set_prolog_flag(optimise, false).
p1453_q(X,f(b)) :- var(X).
p1453_q(_,1r3).
p1453(B,C) :- ((p1453_q(C,B), rational(C)) ; (C = f(g(B,1.5)) -> nonvar(B) ; p1453_q(B,_))).
sodp_prog(1453, random, [X,Y], p1453(X,Y), [p1453_q/2,p1453/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1454_d/1.
p1454_d(0).
p1454_d(1).
p1454_w(0) :- !.
p1454_w(N) :- ( p1454_d(_), retractall(p1454_d(_)), fail ; true ), M is N - 1, p1454_w(M).
p1454(L,M) :- p1454_w(2), findall(Y, p1454_d(Y), L), M = x.
sodp_prog(1454, luv, [L,M], p1454(L,M), [p1454/2]).

:- set_prolog_flag(optimise, false).
p1455_q(g(a,b),1.0).
p1455_q(_,[]) :- !.
p1455_q(f(X),f(f(c))).
p1455_q([X|_],a).
p1455_q([],b) :- fail.
p1455(a,g(a,X),0) :- p1455_q(a,_).
p1455(1.0,f(a),1) :- true.
p1455(h(_,_,d),g(a,X),2).
sodp_prog(1455, index, [K,V,I,Z], p1455(K,c,I), [p1455_q/2,p1455/3]).

:- set_prolog_flag(optimise, true).
p1456_e(c,a,3).
p1456_e(d,b,4).
:- table p1456_t/1, p1456_u/1.
p1456_t(X) :- p1456_e(X,Y,_), tnot(p1456_t(Y)).
p1456_u(a) :- tnot(p1456_u(b)).
p1456_u(b) :- tnot(p1456_u(a)).
p1456_u(c) :- true.
p1456(X,T) :- member(X,[a,b,c,d]), call_delays(p1456_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1456, tabled, [X,T], p1456(X,T), [p1456_e/3,p1456/2]).

:- set_prolog_flag(optimise, false).
p1457_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1457_w(_) :- shift(end).
p1457_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p1457_h(K, O) ; Out = [B|O], p1457_h(K, O) ).
p1457(O,Os,E,B) :- p1457_h(p1457_w([1,2,3,4]), O).
sodp_prog(1457, shift, [O,Os,E,B], p1457(O,Os,E,B), [p1457/4,p1457_w/1,p1457_h/2]).

:- set_prolog_flag(optimise, true).
p1458_q(a,[]).
p1458_q([x],123456789012345678901234567890).
p1458_q(_,"ab").
p1458_q(a,1.0).
p1458_q([x],Y).
p1458([],_,0) :- !.
p1458(f(f(X)),f(X),1) :- !.
sodp_prog(1458, index, [K,V,I,Z], p1458("ab",V,I), [p1458_q/2,p1458/3]).

:- set_prolog_flag(optimise, true).
p1459_q(1r3,b).
p1459_q(f(b),f(b)).
p1459(_,a,R), atom(X) => R = H-T.
p1459(a,_,R), X = Y => R = H-T.
sodp_prog(1459, ssu, [g(1,2),K,R,Z,W], p1459(g(1,2),K,R), [p1459_q/2,p1459/3]).

:- set_prolog_flag(optimise, false).
p1460_q(123456789012345678901234567890,1.0).
p1460_q(123456789012345678901234567890,a).
p1460(A,f(g(-9223372036854775808,_))) :- p1460_q(B,B).
p1460(A,C) :- (100 > cot(2) -> C = h(g(C,1.0),1r3,f(B)) ; !).
sodp_prog(1460, random, [X,Y], p1460(X,Y), [p1460_q/2,p1460/2]).

:- set_prolog_flag(optimise, false).
p1461_q([],_).
p1461_q(f(f(c)),f(f(c))).
p1461_q(1,1.0).
p1461_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, member(X,[1,2,3]), fail, writeq_x = writeq_x), true.
p1461_i(last,_,_,_,_).
p1461(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1461_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1461, cleanup, [X,S,C,Ex,Z,L,B], p1461(X,S,C,Ex,Z,L,B), [p1461_q/2,p1461/7,p1461_i/5]).

:- set_prolog_flag(optimise, false).
p1462_q(2,1.0).
p1462_q(b,[]) :- fail.
p1462_q(f(b),b).
p1462_q(2,[x]).
p1462_q(c,[]).
p1462([a,b|T],[H|T],0).
p1462(a,1,1).
p1462([a,b|T],a,2).
sodp_prog(1462, index, [K,V,I,Z], p1462(g(a,Z),V,I), [p1462_q/2,p1462/3]).

:- set_prolog_flag(optimise, true).
p1463_q("ab",a).
p1463_q(f(a),b).
p1463_q(c,f(b)) :- !.
p1463_q(c,[]).
p1463([f(C),g(A,2)],[]) :- (true, p1463_q(B,A)).
sodp_prog(1463, random, [X,Y], p1463(X,Y), [p1463_q/2,p1463/2]).

:- set_prolog_flag(optimise, true).
p1464_q(123456789012345678901234567890,1.0).
p1464_q(1r3,_).
p1464(h(f(B),f(C),B),A) :- A = B, ((!, C = 1.5), \+ (!)).
sodp_prog(1464, random, [X,Y], p1464(X,Y), [p1464_q/2,p1464/2]).

:- set_prolog_flag(optimise, true).
p1465_q(1,1.0).
p1465_q(a,f(a)).
p1465_q(g(X,X),f(b)).
p1465_q(1,2).
p1465(g(-7r5,[1]),B) :- call(p1465_q, B, B).
p1465(C,[h(0,1.0,A)]) :- A = 1r3, (ignore(((p1465_q(a,_) -> p1465_q(a,C)))) -> (G2 = (p1465_q(C,C), !), call(G2)) ; (call(->, p1465_q(C,_), true) ; p1465_q(B,A))).
p1465(C,A) :- A = 1r3, (p1465_q(A,A) ; p1465_q(B,C)).
sodp_prog(1465, random, [X,Y], p1465(X,Y), [p1465_q/2,p1465/2]).

:- set_prolog_flag(optimise, false).
p1466_q(1r3,a).
p1466_q(g(a,b),f(f(c))).
p1466_q(f(f(c)),123456789012345678901234567890) :- !.
p1466(-9223372036854775808,h(A,g(C,C),f(A))) :- (p1466_q(A,C) *-> ! ; A = g(B,f(A))).
p1466([h(C,A,123456789012345678901234567890),1],B) :- throw(ball(_)).
sodp_prog(1466, random, [X,Y], p1466(X,Y), [p1466_q/2,p1466/2]).

:- set_prolog_flag(optimise, false).
p1467_e(a,c,4).
p1467_e(c,b,3).
:- table p1467_t/2.
p1467_t(X,Y) :- p1467_e(X,Y,_).
p1467_t(X,Y) :- p1467_t(X,Z), p1467_t(Z,Y).
p1467(L) :- findall(X-Y, (p1467_t(X,Y)), L0), sort(L0, L).
p1467_c(X,Y) :- p1467_t(X,X).
sodp_prog(1467, tabled, [L,M], (p1467(L), findall(X-Y, p1467_c(X,Y), M0), sort(M0,M)), [p1467_e/3,p1467/1]).

:- set_prolog_flag(optimise, false).
p1468_q([X|_],1r3).
p1468_q([],f(f(c))).
p1468(A,a) :- C = A, call((nonvar(C))).
sodp_prog(1468, random, [X,Y], p1468(X,Y), [p1468_q/2,p1468/2]).

:- set_prolog_flag(optimise, false).
p1469(A,B,C) :- catch((b_getval(p1469_k, A), nb_delete(p1469_k), ( b_setval(p1469_k2, f(C)), fail ; true ), A = []), error(E,_), C = e(E)).
p1469(x,y,z).
sodp_prog(1469, global, [A,B,C], p1469(A,B,C), [p1469/3]).

:- set_prolog_flag(optimise, true).
p1470_e(a,a,4).
p1470_e(b,b,5).
p1470_e(c,b,1).
:- table p1470_t(+,+,max).
p1470_t(X,Y,D) :- p1470_e(X,Y,D).
p1470(L) :- findall(X-Y-D, p1470_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1470, tabled, [L], p1470(L), [p1470_e/3,p1470/1]).

:- set_prolog_flag(optimise, true).
p1471_q(X,f(b)) :- nonvar(X).
p1471_q(f(b),[]).
p1471_q([x],a).
p1471_q([],b).
p1471_q(2,b).
p1471_q([x],g(a,b)).
p1471(123456789012345678901234567890,a,0) :- true.
p1471(f(X),1r3,1).
p1471(f(a),a,2) :- true.
p1471(1,"ab",3).
sodp_prog(1471, index, [K,V,I,Z], p1471(K,V,I), [p1471_q/2,p1471/3]).

:- set_prolog_flag(optimise, false).
p1472_q([x],[]) :- fail.
p1472_q(1r3,f(b)).
p1472(A,C) :- catch((p1472_q(A,C)), _, (\+ (A = ['A b']))).
sodp_prog(1472, random, [X,Y], p1472(X,Y), [p1472_q/2,p1472/2]).

:- set_prolog_flag(optimise, true).
p1473_q(1.0,2).
p1473_q(f(f(c)),"ab").
p1473_q(f(X),g(a,b)).
p1473_q(1.0,"ab").
p1473(C,B) :- (((1 * 100) =:= 0 ; A = [g(2,A)]) *-> forall(p1473_q(C,A), (B == f(B))) ; (C = g(h(A,"ab",'A b'),[17,A|A]), p1473_q(f(a),C))).
p1473(a,C) :- A = f(17), findall(C, ((true ; p1473_q(_,_))), B).
sodp_prog(1473, random, [X,Y], p1473(X,Y), [p1473_q/2,p1473/2]).

:- set_prolog_flag(optimise, true).
p1474_q(a,f(a)).
p1474_q(c,a).
p1474([A,f(A)|B],B) :- B = h(f(A),0,-1), findall(B, (((B = A ; p1474_q(1,A)), p1474_q(C,A))), C).
p1474("",g(b,f(b))) :- (fail ; true).
sodp_prog(1474, random, [X,Y], p1474(X,Y), [p1474_q/2,p1474/2]).

:- set_prolog_flag(optimise, false).
p1475_q([X|_],b).
p1475_q(X,f(b)) :- var(X).
p1475(X,Z,R), p1475_q(X,_) => R = f(X,Y).
p1475("ab",a,R), X \== Y => (R = 1 ; R = 2).
p1475(b,Z,R) => R = X.
p1475(g(X,X),_,R), X = Y => R = H-T.
sodp_prog(1475, ssu, [1.0,K,R,Z,W], p1475(1.0,K,R), [p1475_q/2,p1475/3]).

:- set_prolog_flag(optimise, true).
p1476_q(1r3,b).
p1476_q(2,Y) :- fail.
p1476_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, (X = 1 ; throw(two)), writeq_x = writeq_x), throw(after).
p1476_i(last,_,_,_,_).
p1476(X,S,C,Ex,Z,L,B) :- catch(p1476_i(X,S,C,Ex,Z), B, true).
sodp_prog(1476, cleanup, [X,S,C,Ex,Z,L,B], p1476(X,S,C,Ex,Z,L,B), [p1476_q/2,p1476/7,p1476_i/5]).

:- set_prolog_flag(optimise, false).
p1477_q(X,123456789012345678901234567890) :- var(X).
p1477_q([],123456789012345678901234567890).
p1477(C,B) :- ((true, p1477_q(A,A)) *-> (p1477_q(a,C) -> p1477_q(_,C) ; p1477_q(_,B)) ; catch((C = f(17)), ball(E), (!))).
p1477(C,B) :- A = g(g(B,g(A,A)),f(f(123456789012345678901234567890))), (((A = 1r3 -> ! ; compare(A, B, -7r5)) -> (true ; nonvar(C))), (throw(ball(_)) -> (p1477_q(B,_) -> nonvar(A) ; p1477_q(1,C)) ; (p1477_q(A,B) -> !))).
sodp_prog(1477, random, [X,Y], p1477(X,Y), [p1477_q/2,p1477/2]).

:- set_prolog_flag(optimise, false).
p1478_q(b,[x]) :- !.
p1478_q(g(a,b),b) :- !.
p1478_q(g(a,b),2) :- !.
p1478(f(b),1.0,0) :- p1478_q(a,_).
p1478(g(a,X),b,1) :- p1478_q(a,_).
p1478(X,f(X),2) :- !.
p1478(X,f(X),3) :- p1478_q(a,_).
sodp_prog(1478, index, [K,V,I,Z], p1478(f(f(c)),V,I), [p1478_q/2,p1478/3]).

:- set_prolog_flag(optimise, true).
p1479_q(123456789012345678901234567890,a).
p1479_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, p1479_q(_,X), fail), fail.
p1479_i(last,_,_,_,_).
p1479(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1479_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1479, cleanup, [X,S,C,Ex,Z,L,B], p1479(X,S,C,Ex,Z,L,B), [p1479_q/2,p1479/7,p1479_i/5]).

:- set_prolog_flag(optimise, true).
p1480(A,B,C) :- catch((b_getval(p1480_k2, A), ( nb_setval(p1480_k, f(B)), fail ; true ), b_getval(p1480_k2, C), b_getval(p1480_k2, A)), error(E,_), C = e(E)).
p1480(x,y,z).
sodp_prog(1480, global, [A,B,C], p1480(A,B,C), [p1480/3]).

:- set_prolog_flag(optimise, true).
p1481_q(1r3,1) :- fail.
p1481_q(f(a),Y).
p1481_q(f(X),Y) :- var(X).
p1481_t(A,B) :- atom_codes(A, B).
p1481_t(A,B) :- A = 1, undefined_p1481_x.
p1481(X,Y,E,C,L,Z) :- catch((p1481_t(X,Y), fail ; X = after), f(E,_,_), true).
sodp_prog(1481, exc, [X,Y,E,C,L,Z], p1481(X,Y,E,C,L,Z), [p1481_q/2,p1481/6,p1481_t/2]).

:- set_prolog_flag(optimise, false).
p1482_q(_,g(a,b)).
p1482_q(g(X,X),"ab").
p1482_q(2,"ab").
p1482_q(f(X),f(a)) :- fail.
p1482_q(_,1r3).
p1482(f(b),g(X,b),0).
p1482(1,f(f(X)),1) :- true.
p1482(g(X,b),g(X,b),2).
p1482([],b,3) :- p1482_q(a,_).
p1482(g(a,X),g(X,b),4) :- true.
sodp_prog(1482, index, [K,V,I,Z], p1482(K,V,I), [p1482_q/2,p1482/3]).

:- set_prolog_flag(optimise, true).
p1483(A,B,C) :- catch((b_setval(p1483_k, A), ( b_setval(p1483_k, f(B)), fail ; true ), C = a), error(E,_), C = e(E)).
p1483(x,y,z).
sodp_prog(1483, global, [A,B,C], p1483(A,B,C), [p1483/3]).

:- set_prolog_flag(optimise, false).
p1484_q(f(f(c)),123456789012345678901234567890) :- true.
p1484_q([X|_],"ab").
p1484(f(123456789012345678901234567890),A) :- C = C, call(',', p1484_q(A,_), !).
sodp_prog(1484, random, [X,Y], p1484(X,Y), [p1484_q/2,p1484/2]).

:- set_prolog_flag(optimise, true).
p1485_e(a,a,1).
:- table p1485_t/2 as subsumptive.
p1485_t(X,Y) :- p1485_e(X,Y,_).
p1485_t(X,Y) :- p1485_e(X,Z,_), p1485_t(Z,Y).
p1485(L,M) :- findall(x, p1485_t(a,_), L), findall(Y, p1485_t(Y,Y), M0), sort(M0, M).
sodp_prog(1485, tabled, [L,M], p1485(L,M), [p1485_e/3,p1485/2]).

:- set_prolog_flag(optimise, true).
p1486_q(1r3,2).
p1486_q(1,f(a)).
p1486_q(1r3,f(f(c))).
p1486_q(c,[]).
p1486(A,B) :- ((fail, true), (p1486_q(f(a),A) -> (2.5 * 100000000000000000000) > (-5 ^ 3) ; C = c)).
p1486([-0.0,g(-9223372036854775808,C)|C],-1) :- (catch((p1486_q(f(a),_)), error(E,_), (fail)), \+ (B is (100 - A))).
sodp_prog(1486, random, [X,Y], p1486(X,Y), [p1486_q/2,p1486/2]).

:- set_prolog_flag(optimise, true).
p1487_q([X|_],"ab") :- !.
p1487_q(f(f(c)),f(f(c))).
p1487(X,a,R) => (R = 1 ; R = 2).
p1487(_,K,R) => true.
p1487(f(X),K,R) => p1487_q(X,R).
p1487(b,K,R), nonvar(X) => true.
sodp_prog(1487, ssu, [a,K,R,Z,W], p1487(a,K,R), [p1487_q/2,p1487/3]).

:- set_prolog_flag(optimise, true).
p1488_e(b,b,5).
p1488_e(b,c,3).
p1488_e(c,b,1).
:- table p1488_t(+,+,first).
p1488_t(X,Y,D) :- p1488_e(X,Y,D).
p1488_t(X,Y,D) :- p1488_t(X,Z,D1), p1488_e(Z,Y,D2), D is D1+D2.
p1488(L) :- findall(X-Y-D, p1488_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1488, tabled, [L], p1488(L), [p1488_e/3,p1488/1]).

:- set_prolog_flag(optimise, false).
p1489_e(a,a,1).
p1489_e(a,b,3).
p1489_e(b,a,5).
p1489_e(b,b,5).
p1489_e(c,b,2).
p1489_e(d,b,1).
:- table p1489_t/2 as subsumptive.
p1489_t(X,Y) :- p1489_e(X,Y,_).
p1489_t(X,Y) :- p1489_e(X,Z,_), p1489_t(Z,Y).
p1489(L,M) :- findall(x, p1489_t(a,_), L), findall(Y, p1489_t(b,Y), M0), sort(M0, M).
sodp_prog(1489, tabled, [L,M], p1489(L,M), [p1489_e/3,p1489/2]).

:- set_prolog_flag(optimise, false).
p1490(X,Y,C) :- A = -0.0, A = f(A), X = g(B,1), C is (2 - (7 rem 3)), !.
p1490(X,Y,C) :- !, Y = [-1], Y = h(g(C,C),B,g(B,C)).
sodp_prog(1490, head, [[U|W],Y,Z,U,W], p1490([U|W],Y,Z), [p1490/3]).

:- set_prolog_flag(optimise, false).
p1491_q(_,123456789012345678901234567890).
p1491_q(c,"ab") :- !.
p1491_q(g(X,X),1.0).
p1491(f(f(X)),_,0).
p1491(b,a,1) :- p1491_q(a,_).
p1491([H|T],b,2).
sodp_prog(1491, index, [K,V,I,Z], p1491(K,c,I), [p1491_q/2,p1491/3]).

:- set_prolog_flag(optimise, false).
p1492_q(g(a,b),g(a,b)).
p1492_q(b,[]).
p1492_q(1.0,1r3).
p1492_q(1.0,Y).
p1492(f(f(X)),b,0).
p1492(X,f(b),1).
p1492(h(_,_,d),f(b),2).
p1492("ab",[a],3).
p1492(b,[H|T],4) :- !.
sodp_prog(1492, index, [K,V,I,Z], p1492(K,b,I), [p1492_q/2,p1492/3]).

:- set_prolog_flag(optimise, false).
p1493_q(c,a).
p1493_q(X,c) :- var(X).
p1493([],Z,R) => R = f(X,Y).
p1493(_,a,R), ! => !, R = c.
p1493(1.0,Z,R), X > 0 => R = f(X,Y).
p1493([H|T],K,R), atom(X) => throw(ball(X)).
sodp_prog(1493, ssu, [a,K,R,Z,W], p1493(a,K,R), [p1493_q/2,p1493/3]).

:- set_prolog_flag(optimise, false).
p1494(0,A,B,R) :- C = 1, D is C + 1, R is float(2), R2 = D.
p1494(1,A,B,R) :- C = 0, D is C + 1, R is ((1.5 ** 10) * A), R2 = D.
p1494(2,A,B,R) :- R is (((100 + 100) div \(1)) >> gcd(gcd(B,7),\(0))), R == R, T is R.
sodp_prog(1494, arith, [N,R], p1494(N,2.5,2,R), [p1494/4]).

:- set_prolog_flag(optimise, true).
p1495(0,A,B,R) :- R is min(A,((B // 100) * A)), R == R, T is R.
p1495(1,A,B,R) :- min(A,7) > 0, R is 3.
sodp_prog(1495, arith, [N,R], p1495(N,-7,5,R), [p1495/4]).

:- set_prolog_flag(optimise, true).
p1496_e(a,b,5).
p1496_e(b,b,5).
:- table p1496_t/2 as subsumptive.
p1496_t(X,Y) :- p1496_e(X,Y,_).
p1496_t(X,Y) :- p1496_e(X,Z,_), p1496_t(Z,Y).
p1496(L,M) :- findall(x, p1496_t(_,b), L), findall(Y, p1496_t(Y,Y), M0), sort(M0, M).
sodp_prog(1496, tabled, [L,M], p1496(L,M), [p1496_e/3,p1496/2]).

:- set_prolog_flag(optimise, true).
p1497_q(g(a,b),1r3) :- !.
p1497_q(a,[]).
p1497_q("ab",1).
p1497_q(f(a),1.0) :- !.
p1497(A,h(a,1r3,f)) :- findall(B, (((C = C *-> true ; 2.5 =:= (C * C)) -> catch((is_list(B)), error(E,_), (A = g(B,f("")))) ; (p1497_q(C,A) *-> C = h(f(A),g(A,'A b'),C) ; A = [g(C,A)|C]))), B).
p1497(g(-0.0,g(C,1.0)),A) :- A = g(B,B), catch(((B = g(17,A) -> p1497_q(C,_) ; !)), ball(E), (p1497_q(B,A))).
sodp_prog(1497, random, [X,Y], p1497(X,Y), [p1497_q/2,p1497/2]).

:- set_prolog_flag(optimise, true).
p1498_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1498_w(_) :- true.
p1498_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p1498_h(K, O) ; Out = [B|O], p1498_h(K, O) ).
p1498(O,Os,E,B) :- findall(x, p1498_h(p1498_w([2,1]), O), Os).
sodp_prog(1498, shift, [O,Os,E,B], p1498(O,Os,E,B), [p1498/4,p1498_w/1,p1498_h/2]).

:- set_prolog_flag(optimise, true).
p1499_q(123456789012345678901234567890,f(f(c))).
p1499_q(f(f(c)),1r3).
p1499(A,g(f(C),g(-7r5,[]))) :- B = h(-9223372036854775808,A,[-7r5|A]), (p1499_q(C,B), (7 =:= (2.5 << 1) ; compound(A))).
p1499(A,B) :- findall(B, (B is ((100 * random_float_x) >> 100)), A).
p1499(A,B) :- p1499_q(C,_).
sodp_prog(1499, random, [X,Y], p1499(X,Y), [p1499_q/2,p1499/2]).

:- set_prolog_flag(optimise, false).
p1500(A,B,C) :- catch((nb_setval(p1500_k2, h(g(A,A),A,A)), nb_getval(p1500_k2, B), b_getval(p1500_k2, C), nb_getval(p1500_k, A)), error(E,_), C = e(E)).
p1500(x,y,z).
sodp_prog(1500, global, [A,B,C], p1500(A,B,C), [p1500/3]).

:- set_prolog_flag(optimise, true).
p1501(0,A,B,R) :- catch(R is (truncate((100 xor 0)) / ((7 ^ -1) ^ 2)), error(E,C), R = caught(E,C)).
p1501(1,A,B,R) :- (2.5 ** 10) > float(inf), R is (2 mod (0 / (2.5 rem 7))).
sodp_prog(1501, arith, [N,R], p1501(N,-7,0.0,R), [p1501/4]).

:- set_prolog_flag(optimise, true).
p1502_q(X,123456789012345678901234567890) :- var(X).
p1502_q(X,g(a,b)) :- var(X).
p1502(C,[b,A,g(B,0)]) :- catch(((p1502_q(f(a),B) -> A is A ; !)), _, (p1502_q(B,_))).
p1502(C,g(b,[B|A])) :- C = f(C), (compare(A, B, g(B,B)) -> true ; -5 < C).
p1502(B,B) :- B = [0], (B = C, p1502_q(_,C)).
sodp_prog(1502, random, [X,Y], p1502(X,Y), [p1502_q/2,p1502/2]).

:- set_prolog_flag(optimise, true).
p1503(0,A,B,R) :- R is A, R == R, T is R.
p1503(1,A,B,R) :- R is (((2.5 mod 0) >> B) >> (\(0) /\ (2.5 ^ 2))).
p1503(2,A,B,R) :- R is -5.
sodp_prog(1503, arith, [N,R], p1503(N,1r3,-1,R), [p1503/4]).

:- set_prolog_flag(optimise, true).
p1504_q(1r3,f(b)) :- true.
p1504_q("ab",b) :- !.
p1504(f(-1),B) :- (A = 1.5, B \= 0).
sodp_prog(1504, random, [X,Y], p1504(X,Y), [p1504_q/2,p1504/2]).

:- set_prolog_flag(optimise, true).
p1505_q([],1).
p1505_q(g(a,b),_).
?=>((p1505(X,a,R), X \== Y), (!, R = c)).
p1505(a,Z,R), ! => fail.
?=>((p1505([],K,R), !), (p1505_q(X,R))).
p1505(g(X,Y),K,R), p1505_q(X,_) => throw(ball(X)).
sodp_prog(1505, qssu, [[1,2],K,R,Z,W], p1505([1,2],K,R), [p1505_q/2,p1505/3]).

:- set_prolog_flag(optimise, true).
p1506_q(1.0,[]).
p1506_q(f(f(c)),"ab").
p1506(A,f(f(A))) :- B = A, ((!, A = g(h(1r3,C,C),f(C))) -> (compare(B, C, g(-1,C)), B = 2) ; (p1506_q(B,B) -> p1506_q(1,B) ; B = f([A,"ab",B]))).
sodp_prog(1506, random, [X,Y], p1506(X,Y), [p1506_q/2,p1506/2]).

:- set_prolog_flag(optimise, false).
p1507_q(g(a,b),1.0).
p1507_q(1,"ab").
p1507_q(a,c).
p1507_q(c,1.0).
p1507_q(1r3,f(f(c))).
p1507_q(2,f(f(c))).
p1507(1.0,[a,b|T],0).
p1507([],[],1) :- !.
sodp_prog(1507, index, [K,V,I,Z], p1507(K,g(a,Z),I), [p1507_q/2,p1507/3]).

:- set_prolog_flag(optimise, true).
p1508_q("ab",2).
p1508_q([],_) :- fail.
p1508(c,h(g(A,2),-9223372036854775808,g(C,C))) :- A = B, (! ; true).
p1508(h(h(0,A,2),h(123456789012345678901234567890,A,B),c),f(B)) :- (! ; A = h(C,g(1r3,A),g(2,C))).
p1508(A,B) :- B = f(f(h(-7r5,1r3,A))), (C = g("ab",h(C,B,C)) ; !, !).
sodp_prog(1508, random, [X,Y], p1508(X,Y), [p1508_q/2,p1508/2]).

:- set_prolog_flag(optimise, false).
p1509_q(X,f(f(c))) :- var(X).
p1509_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, exception(Ex), fail), true, !.
p1509_i(last,_,_,_,_).
p1509(X,S,C,Ex,Z,L,B) :- catch((p1509_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1509, cleanup, [X,S,C,Ex,Z,L,B], p1509(X,S,C,Ex,Z,L,B), [p1509_q/2,p1509/7,p1509_i/5]).

:- set_prolog_flag(optimise, true).
p1510_e(a,b,1).
p1510_e(b,a,4).
p1510_e(b,b,4).
:- table p1510_t/1, p1510_u/1.
p1510_t(X) :- p1510_e(X,Y,_), tnot(p1510_t(Y)).
p1510_u(X) :- member(X,[a,b]), tnot(p1510_u(X)).
p1510(X,T) :- member(X,[a,b,c,d]), call_delays(p1510_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1510, tabled, [X,T], p1510(X,T), [p1510_e/3,p1510/2]).

:- set_prolog_flag(optimise, false).
p1511_q(123456789012345678901234567890,[x]).
p1511_q(_,Y).
p1511_q(g(X,X),[]).
p1511_t(A,B) :- atom_length(A, B).
p1511_t(A,B) :- p1511_q(A,B), A = f(B), throw(A).
p1511(X,Y,E,C,L,Z) :- catch(p1511_t(X,Y), error(E,_), true).
sodp_prog(1511, exc, [X,Y,E,C,L,Z], p1511(X,Y,E,C,L,Z), [p1511_q/2,p1511/6,p1511_t/2]).

:- set_prolog_flag(optimise, true).
p1512_q([],a).
p1512_q(123456789012345678901234567890,[x]).
p1512(C,B) :- (p1512_q(B,_) ; !, compare(C, C, f(B))).
p1512(-9223372036854775808,"ab") :- call((\+ ((compare(B, A, B), p1512_q(a,A))))).
p1512(C,f(g(f,C))) :- (((compound(A) ; min(7,100) < 3), (p1512_q(B,B), p1512_q(B,_))) ; ((p1512_q(B,A), gcd(-5,100) < (3 div A)) ; p1512_q(B,C))).
sodp_prog(1512, random, [X,Y], p1512(X,Y), [p1512_q/2,p1512/2]).

:- set_prolog_flag(optimise, false).
p1513_q(1.0,_).
p1513_q(g(a,b),1).
p1513_q(f(X),[x]).
p1513_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), exception(Ex), true), X == 1.
p1513_i(last,_,_,_,_).
p1513(X,S,C,Ex,Z,L,B) :- catch(p1513_i(X,S,C,Ex,Z), B, true).
sodp_prog(1513, cleanup, [X,S,C,Ex,Z,L,B], p1513(X,S,C,Ex,Z,L,B), [p1513_q/2,p1513/7,p1513_i/5]).

:- set_prolog_flag(optimise, true).
p1514_q(1.0,"ab").
p1514_q(_,1.0).
p1514_q(1.0,1.0).
p1514_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, fail, fail), X == 1.
p1514_i(last,_,_,_,_).
p1514(X,S,C,Ex,Z,L,B) :- catch((p1514_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1514, cleanup, [X,S,C,Ex,Z,L,B], p1514(X,S,C,Ex,Z,L,B), [p1514_q/2,p1514/7,p1514_i/5]).

:- set_prolog_flag(optimise, true).
p1515(0,A,B,R) :- catch(R is 2.5, error(E,C), R = caught(E,C)).
p1515(1,A,B,R) :- C = float(-5), D is C + 1, R is (msb(min(7,3)) // ((0 * 3) << 10)), R2 = D.
sodp_prog(1515, arith, [N,R], p1515(N,1r3,5,R), [p1515/4]).

:- set_prolog_flag(optimise, true).
p1516(X,Y,A) :- A = c, B = B, X = a, !, A = a.
p1516(X,Y,B) :- A = f(c), A = B, B = [A,A].
p1516(X,Y,C) :- A = 123456789012345678901234567890.
sodp_prog(1516, head, [[U|W],Y,Z,U,W], p1516([U|W],Y,Z), [p1516/3]).

:- set_prolog_flag(optimise, false).
p1517_q(X,2) :- nonvar(X).
p1517_q(1r3,[]).
p1517_q(g(X,X),123456789012345678901234567890) :- nonvar(X).
p1517_q([],c) :- fail.
p1517([],a,0) :- !.
p1517([a,b|T],[a],1).
p1517(h(a,b,c),123456789012345678901234567890,2).
sodp_prog(1517, index, [K,V,I,Z], p1517(K,f(Z),I), [p1517_q/2,p1517/3]).

:- set_prolog_flag(optimise, true).
p1518_q(f(f(c)),f(a)).
p1518_q(g(a,b),"ab").
p1518_q("ab",123456789012345678901234567890).
p1518_q(f(X),123456789012345678901234567890).
p1518_q([x],f(f(c))).
p1518_q(b,[x]).
p1518(b,1,0).
p1518(1.0,f(b),1).
p1518(g(X,b),f(f(X)),2).
sodp_prog(1518, index, [K,V,I,Z], p1518([a],V,I), [p1518_q/2,p1518/3]).

:- set_prolog_flag(optimise, false).
p1519_q(g(X,X),a).
p1519_q("ab",_).
p1519(g(f(B),f(-0.0)),0) :- (B \== B, p1519_q(1,C)).
sodp_prog(1519, random, [X,Y], p1519(X,Y), [p1519_q/2,p1519/2]).

:- set_prolog_flag(optimise, true).
p1520_q(f(X),1).
p1520_q(_,123456789012345678901234567890) :- !.
p1520_q(f(X),c) :- var(X).
p1520_q(X,1) :- var(X).
p1520(f(f(a)),a) :- findall(C, ((call(->, p1520_q(A,_), true), findall(A, (fail), A))), L).
p1520(g([A],f(B)),0) :- C = f(0), (p1520_q(1,_), A @=< [c]).
p1520(f(b),A) :- throw(A).
sodp_prog(1520, random, [X,Y], p1520(X,Y), [p1520_q/2,p1520/2]).

:- set_prolog_flag(optimise, false).
p1521_q(a,123456789012345678901234567890).
p1521_q(2,1r3).
p1521_q([x],1r3).
p1521(h(-9223372036854775808,f(B),h(B,A,B)),B) :- ((fail, true) ; !, (B = "ab" -> p1521_q(C,C) ; B \=@= g(g(B,_),h(C,-0.0,123456789012345678901234567890)))).
sodp_prog(1521, random, [X,Y], p1521(X,Y), [p1521_q/2,p1521/2]).

:- set_prolog_flag(optimise, false).
p1522_q(123456789012345678901234567890,1).
p1522_q(f(X),1.0) :- true.
p1522(B,B) :- C = 1r3, ((p1522_q(_,A), p1522_q(_,A)), (p1522_q(B,A) ; !, p1522_q(A,B))).
sodp_prog(1522, random, [X,Y], p1522(X,Y), [p1522_q/2,p1522/2]).

:- set_prolog_flag(optimise, false).
p1523_q(g(a,b),_).
p1523_q(g(X,X),g(a,b)).
p1523_q([x],f(f(c))).
p1523(f(f(B)),A) :- ((p1523_q(1,C), true) -> p1523_q(A,A)).
p1523(B,B) :- catch((p1523_q(A,_)), E, (p1523_q(B,_))).
p1523(A,B) :- call((findall(A, (call(p1523_q, B, B)), B))).
sodp_prog(1523, random, [X,Y], p1523(X,Y), [p1523_q/2,p1523/2]).

:- set_prolog_flag(optimise, true).
p1524_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1524_w(_) :- true.
p1524_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1524_h(K, O) ; Out = [B|O], p1524_h(K, O) ).
p1524(O,Os,E,B) :- findall(x, p1524_h(p1524_w([1,2,3]), O), Os).
sodp_prog(1524, shift, [O,Os,E,B], p1524(O,Os,E,B), [p1524/4,p1524_w/1,p1524_h/2]).

:- set_prolog_flag(optimise, false).
p1525_q([],1r3) :- fail.
p1525_q(f(b),Y).
p1525(B,C) :- A = f(B), p1525_q(A,A).
p1525(A,A) :- catch(((callable(C), !)), ball(E), ((C == [[],[]], C = B))).
p1525(g(f(C),g(A,B)),g([B,_],1.0)) :- forall(p1525_q(A,C), (p1525_q(_,B))).
sodp_prog(1525, random, [X,Y], p1525(X,Y), [p1525_q/2,p1525/2]).

:- set_prolog_flag(optimise, true).
p1526_q(f(X),[]).
p1526_q(f(X),f(f(c))).
p1526_q(c,g(a,b)) :- fail.
p1526([H|T],g(a,X),0) :- !.
p1526(b,1r3,1) :- true.
p1526(a,[H|T],2) :- !.
sodp_prog(1526, index, [K,V,I,Z], p1526([a,b,c],V,I), [p1526_q/2,p1526/3]).

:- set_prolog_flag(optimise, true).
p1527(X,Y,B) :- !, A = [h(c,C,C),123456789012345678901234567890], A = b, Y = _.
p1527(X,Y,[f(f(-1)),[g(c,A)],g(f(2),2)]) :- Y = [h(A,"",'A b'),[B,0,A|C]|B], A is (B / min(C,C)), !.
p1527(X,Y,[B]) :- X = f(f(1r3)), A = -0.0.
sodp_prog(1527, head, [X,g(U,W),Z,U,W], p1527(X,g(U,W),Z), [p1527/3]).

:- set_prolog_flag(optimise, false).
p1528_q(f(b),f(b)) :- true.
p1528_q(2,Y).
p1528_q(f(f(c)),2) :- true.
p1528_q([x],"ab").
p1528(B,A) :- findall(A, (p1528_q(a,_)), A).
p1528(A,f(f(C))) :- ((! -> ! ; p1528_q(A,C)), (true ; C \=@= _)).
p1528(B,[B]) :- B = f([h(-0.0,A,B)]), call((((p1528_q(A,A) ; p1528_q(1,_)) ; (!, !)))).
sodp_prog(1528, random, [X,Y], p1528(X,Y), [p1528_q/2,p1528/2]).

:- set_prolog_flag(optimise, true).
p1529_q(123456789012345678901234567890,123456789012345678901234567890).
p1529_q([],"ab").
p1529(B,B) :- call(->, p1529_q(B,_), true).
p1529(A,C) :- call((p1529_q(A,_), !)).
p1529(C,B) :- catch((p1529_q(B,C)), _, (p1529_q(A,_))).
sodp_prog(1529, random, [X,Y], p1529(X,Y), [p1529_q/2,p1529/2]).

:- set_prolog_flag(optimise, true).
p1530(0,A,B,R) :- catch(R is (1r3 mod sqrt(succ_x(100))), error(E,C), R = caught(E,C)).
p1530(1,A,B,R) :- R is (((0 + -5) mod -5) xor ((A // "a") rem A)).
p1530(2,A,B,R) :- R is 1r3.
p1530(3,A,B,R) :- C = 7, D is C + 1, R is 100, R2 = D.
sodp_prog(1530, arith, [N,R], p1530(N,3,-1,R), [p1530/4]).

:- set_prolog_flag(optimise, false).
p1531_q("ab",f(f(c))) :- !.
p1531_q(f(a),[]).
p1531_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p1531_q(_,X), !, nb_setval(p1531_v, done)), true.
p1531_i(last,_,_,_,_).
p1531(X,S,C,Ex,Z,L,B) :- catch(p1531_i(X,S,C,Ex,Z), B, true).
sodp_prog(1531, cleanup, [X,S,C,Ex,Z,L,B], p1531(X,S,C,Ex,Z,L,B), [p1531_q/2,p1531/7,p1531_i/5]).

:- set_prolog_flag(optimise, false).
p1532_q(1,[x]).
p1532_q(1.0,[x]).
p1532_q(123456789012345678901234567890,[x]).
p1532(B,1.0) :- C = c, \+ (p1532_q(C,B)).
p1532([[""|C],[]|A],[f(C),[]|C]) :- B = 0, (A is integer(100) -> compound(B)).
p1532(C,B) :- C = g(g(C,g([],A)),f(h(a,A,-1))), ((p1532_q(A,B), \+ (!)), ((compare(B, B, A) -> p1532_q(1,A) ; p1532_q(_,B)) -> catch(((A ** 3) < 100), error(E,_), (fail)) ; findall(B, (p1532_q(C,A)), A))).
sodp_prog(1532, random, [X,Y], p1532(X,Y), [p1532_q/2,p1532/2]).

:- set_prolog_flag(optimise, true).
p1533_q(1.0,[x]) :- true.
p1533_q(X,123456789012345678901234567890) :- nonvar(X).
p1533_q(1.0,_).
p1533_q(g(X,X),2).
p1533(f(a),g(X,b),0) :- p1533_q(a,_).
p1533("ab",h(a,b,c),1) :- true.
p1533(h(_,_,d),[H|T],2) :- true.
p1533([H|T],a,3).
sodp_prog(1533, index, [K,V,I,Z], p1533(K,V,I), [p1533_q/2,p1533/3]).

:- set_prolog_flag(optimise, false).
p1534_q(a,Y).
p1534_q(g(a,b),a) :- fail.
p1534_q(1.0,f(f(c))).
p1534_t(A,B) :- assertz(atom_length(x,y)).
p1534_t(A,B) :- true, call(A).
p1534(X,Y,E,C,L,Z) :- catch(\+ p1534_t(X,Y), E, true).
sodp_prog(1534, exc, [X,Y,E,C,L,Z], p1534(X,Y,E,C,L,Z), [p1534_q/2,p1534/6,p1534_t/2]).

:- set_prolog_flag(optimise, true).
p1535(0,A,B,R) :- C = -5, D is C + 1, R is A, R2 = D.
p1535(1,A,B,R) :- R is ((0 - (1 mod 0)) // succ_x(3)).
p1535(2,A,B,R) :- ((B mod B) rem (B >> 7)) =< (7 xor 2.5), R is -5.
p1535(3,A,B,R) :- ((A * A) div (100 << 2)) < max((A mod 100),(A rem 2.5)), R is 100.
sodp_prog(1535, arith, [N,R], p1535(N,_,0,R), [p1535/4]).

:- set_prolog_flag(optimise, true).
p1536_e(a,c,3).
p1536_e(b,b,2).
p1536_e(b,c,2).
p1536_e(b,d,2).
:- table p1536_t/2 as subsumptive.
p1536_t(X,Y) :- p1536_e(X,Y,_).
p1536_t(X,Y) :- p1536_e(X,Z,_), p1536_t(Z,Y).
p1536(L,M) :- findall(x, p1536_t(a,_), L), findall(Y, p1536_t(b,Y), M0), sort(M0, M).
sodp_prog(1536, tabled, [L,M], p1536(L,M), [p1536_e/3,p1536/2]).

:- set_prolog_flag(optimise, true).
p1537_e(a,b,3).
p1537_e(a,c,1).
p1537_e(c,a,5).
p1537_e(d,a,2).
p1537_e(d,b,2).
:- table p1537_t(+,+,last).
p1537_t(X,Y,D) :- p1537_e(X,Y,D).
p1537(L) :- findall(X-Y-D, p1537_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1537, tabled, [L], p1537(L), [p1537_e/3,p1537/1]).

:- set_prolog_flag(optimise, true).
p1538_q(X,1) :- nonvar(X).
p1538_q(X,c) :- var(X).
p1538_q(f(a),1r3).
p1538_q(b,123456789012345678901234567890).
p1538(f(a),f(a),0).
p1538(h(_,_,d),h(a,b,c),1) :- p1538_q(a,_).
p1538(f(b),f(a),2) :- true.
p1538(X,123456789012345678901234567890,3).
sodp_prog(1538, index, [K,V,I,Z], p1538(K,V,I), [p1538_q/2,p1538/3]).

:- set_prolog_flag(optimise, true).
p1539_q(f(X),[]).
p1539_q([X|_],2).
p1539(X,_,R), (X == a ; X == b) => throw(ball(X)).
p1539("ab",K,R), atom(X) => R = yes.
p1539(g(X,Y),K,R), integer(X) => R = f(X,Y).
sodp_prog(1539, ssu, [1.0,K,R,Z,W], p1539(1.0,K,R), [p1539_q/2,p1539/3]).

:- set_prolog_flag(optimise, true).
p1540_e(b,a,2).
p1540_e(b,c,1).
p1540_e(c,c,3).
:- table p1540_t/2.
p1540_t(X,X) :- p1540_e(X,_,_).
p1540_t(X,Y) :- p1540_e(X,Z,_), p1540_t(Z,Y).
p1540(L) :- findall(X-Y, (p1540_t(X,Y)), L0), sort(L0, L).
p1540_c(X,Y) :- p1540_t(X,X).
sodp_prog(1540, tabled, [L,M], (p1540(L), findall(X-Y, p1540_c(X,Y), M0), sort(M0,M)), [p1540_e/3,p1540/1]).

:- set_prolog_flag(optimise, false).
p1541_q("ab",[x]).
p1541_q([],[x]) :- fail.
p1541(B,B) :- (p1541_q(B,A) ; (compound(C) *-> C = [h(B,a,B)] ; compare(B, B, f(a)))).
sodp_prog(1541, random, [X,Y], p1541(X,Y), [p1541_q/2,p1541/2]).

:- set_prolog_flag(optimise, false).
p1542_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1542_w(_) :- shift(end).
p1542_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1542_h(K, O) ; Out = [B|O], p1542_h(K, O) ).
p1542(O,Os,E,B) :- catch(p1542_h(p1542_w([a,f(B),a]), O), E, true).
sodp_prog(1542, shift, [O,Os,E,B], p1542(O,Os,E,B), [p1542/4,p1542_w/1,p1542_h/2]).

:- set_prolog_flag(optimise, true).
p1543_e(a,b,2).
p1543_e(b,b,4).
:- table p1543_t/1, p1543_u/1.
p1543_t(X) :- p1543_e(X,Y,_), tnot(p1543_t(Y)).
p1543_u(X) :- member(X,[a,b]), tnot(p1543_u(X)).
p1543(X,T) :- member(X,[a,b,c,d]), call_delays(p1543_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1543, tabled, [X,T], p1543(X,T), [p1543_e/3,p1543/2]).

:- set_prolog_flag(optimise, true).
p1544_e(a,a,5).
p1544_e(a,c,3).
p1544_e(b,a,4).
p1544_e(c,b,5).
p1544_e(c,c,3).
:- table p1544_t/2.
p1544_t(X,X) :- p1544_e(X,_,_).
p1544_t(X,Y) :- p1544_t(X,Z), p1544_e(Z,Y,_).
p1544(L) :- findall(X-Y, (p1544_t(X,Y)), L0), sort(L0, L).
p1544_c(X,Y) :- p1544_t(X,X).
sodp_prog(1544, tabled, [L,M], (p1544(L), findall(X-Y, p1544_c(X,Y), M0), sort(M0,M)), [p1544_e/3,p1544/1]).

:- set_prolog_flag(optimise, false).
p1545_q(1r3,Y) :- fail.
p1545_q(123456789012345678901234567890,1.0).
p1545_q(X,f(b)) :- var(X).
p1545([[B,_,1.5],f(1.5)|B],[]) :- (call(p1545_q, B, B) *-> ((e < sign(A) *-> p1545_q(a,_) ; C is a) -> (A = [[f,B],[]], B is ((B /\ a) * 2))) ; (call((true)), (A is integer(C), p1545_q(f(a),C)))).
p1545(B,C) :- C = 17, p1545_q(A,A).
sodp_prog(1545, random, [X,Y], p1545(X,Y), [p1545_q/2,p1545/2]).

:- set_prolog_flag(optimise, true).
p1546_q([x],b).
p1546_q(X,[x]) :- nonvar(X).
p1546_q(f(a),f(a)).
p1546(B,A) :- ((C is (2 rem abs(B)) ; !, p1546_q(a,A)) -> (p1546_q(A,A), p1546_q(C,B))).
sodp_prog(1546, random, [X,Y], p1546(X,Y), [p1546_q/2,p1546/2]).

:- set_prolog_flag(optimise, false).
p1547_q(_,1.0) :- true.
p1547_q(a,f(b)).
p1547_q([x],1.0).
p1547_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, external_exception(Ex), Z = bound), throw(after).
p1547_i(last,_,_,_,_).
p1547(X,S,C,Ex,Z,L,B) :- catch((p1547_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1547, cleanup, [X,S,C,Ex,Z,L,B], p1547(X,S,C,Ex,Z,L,B), [p1547_q/2,p1547/7,p1547_i/5]).

:- set_prolog_flag(optimise, false).
p1548_q(f(f(c)),1.0) :- !.
p1548_q([x],2).
p1548_q(g(a,b),[x]).
p1548_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, fail, Z = bound), true.
p1548_i(last,_,_,_,_).
p1548(X,S,C,Ex,Z,L,B) :- catch((p1548_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1548, cleanup, [X,S,C,Ex,Z,L,B], p1548(X,S,C,Ex,Z,L,B), [p1548_q/2,p1548/7,p1548_i/5]).

:- set_prolog_flag(optimise, true).
p1549_q([X|_],_).
p1549_q(b,g(a,b)).
p1549(A,g(C,f(C))) :- (p1549_q(B,C) -> ((!, true) ; !, (C = [f,1r3,_], A = _))).
p1549(g(-7r5,1r3),[h(A,123456789012345678901234567890,b),f]) :- (! ; p1549_q(_,C)).
p1549(A,[]) :- forall(p1549_q(A,B), (p1549_q(A,C))).
sodp_prog(1549, random, [X,Y], p1549(X,Y), [p1549_q/2,p1549/2]).

:- set_prolog_flag(optimise, true).
p1550_q(f(a),f(a)).
p1550_q([X|_],123456789012345678901234567890).
p1550([],_,R), (X == a ; X == b) => R = X.
p1550(f(X),a,R), atom(X) => R = f(X,Y).
p1550([H|T],K,R), X > 0 => R = yes.
p1550(1.0,_,R), nonvar(X) => !, R = c.
sodp_prog(1550, ssu, [Z,K,R,Z,W], p1550(Z,K,R), [p1550_q/2,p1550/3]).

:- set_prolog_flag(optimise, false).
p1551_q(2,1).
p1551_q(g(a,b),f(b)).
p1551_q(_,_).
p1551_q(123456789012345678901234567890,[x]).
p1551_q(1.0,f(b)).
p1551(a,"ab",0) :- p1551_q(a,_).
p1551([],h(_,_,d),1).
p1551(g(a,X),[H|T],2).
sodp_prog(1551, index, [K,V,I,Z], p1551(K,V,I), [p1551_q/2,p1551/3]).

:- set_prolog_flag(optimise, true).
p1552_q([x],[]).
p1552_q(1,"ab").
p1552_q(_,g(a,b)).
p1552_q(1.0,123456789012345678901234567890).
p1552(C,B) :- ((compare(A, B, _), true) ; p1552_q(C,B)).
p1552(f(A),f(A)) :- (((p1552_q(_,B), C is 0) -> (number(A) ; !, C = C) ; (compound(B) -> B = h(f(C),-7r5,1.0))), p1552_q(C,A)).
sodp_prog(1552, random, [X,Y], p1552(X,Y), [p1552_q/2,p1552/2]).

:- set_prolog_flag(optimise, false).
p1553_q([],123456789012345678901234567890).
p1553_q(g(X,X),Y).
p1553(f(X),_,R) => R = yes.
p1553(X,K,R), p1553_q(X,_) => p1553_q(X,R).
p1553(a,Z,R), p1553_q(X,_) => throw(ball(X)).
sodp_prog(1553, ssu, ["ab",K,R,Z,W], p1553("ab",K,R), [p1553_q/2,p1553/3]).

:- set_prolog_flag(optimise, true).
p1554_q([],123456789012345678901234567890).
p1554_q([X|_],1).
p1554_q(f(f(c)),[x]).
p1554_q(f(a),2).
p1554(g(h(B,A,B),g(1r3,C)),A) :- call((throw(A))).
p1554(C,f(g("ab",C))) :- (B = f(h(A,B,a)) -> !).
sodp_prog(1554, random, [X,Y], p1554(X,Y), [p1554_q/2,p1554/2]).

:- set_prolog_flag(optimise, false).
p1555_q(f(f(c)),1).
p1555_q(g(X,X),[]).
p1555_q(a,_).
p1555_q(a,1).
p1555(C,C) :- findall(A, ((C @> f(h("",A,A)) ; !, C is 3)), C).
sodp_prog(1555, random, [X,Y], p1555(X,Y), [p1555_q/2,p1555/2]).

:- set_prolog_flag(optimise, true).
p1556(0,A,B,R) :- R is succ_x(7).
p1556(1,A,B,R) :- 1 < ((1.5 rem 0) ** 2), R is cot(2).
sodp_prog(1556, arith, [N,R], p1556(N,_,2,R), [p1556/4]).

:- set_prolog_flag(optimise, true).
p1557_q(X,g(a,b)) :- nonvar(X).
p1557_q("ab",2).
p1557_q(f(X),1).
p1557(A,A) :- throw(oops).
sodp_prog(1557, random, [X,Y], p1557(X,Y), [p1557_q/2,p1557/2]).

:- set_prolog_flag(optimise, false).
p1558_e(a,a,1).
p1558_e(c,b,4).
p1558_e(c,d,3).
p1558_e(d,d,1).
:- table p1558_t/2.
p1558_t(X,X) :- p1558_e(X,_,_).
p1558_t(X,Y) :- p1558_t(X,Z), p1558_e(Z,Y,_).
p1558(L) :- findall(X-Y, (p1558_t(X,Y)), L0), sort(L0, L).
p1558_c(X,Y) :- p1558_t(X,X).
sodp_prog(1558, tabled, [L,M], (p1558(L), findall(X-Y, p1558_c(X,Y), M0), sort(M0,M)), [p1558_e/3,p1558/1]).

:- set_prolog_flag(optimise, true).
p1559_q(1.0,f(b)).
p1559_q(1r3,f(b)).
p1559_q("ab",a).
p1559(B,B) :- C = [g(f(A),B)|C], p1559_q(A,B).
p1559(B,c) :- B = C, ((p1559_q(A,A) ; call((p1559_q(B,_), !))) ; ((A is ((C + 1) mod (1.5 // -5)) *-> true ; B @< f(g(B,_))) -> (nonvar(C) ; !, !) ; call(->, p1559_q(B,_), true))).
sodp_prog(1559, random, [X,Y], p1559(X,Y), [p1559_q/2,p1559/2]).

:- set_prolog_flag(optimise, false).
p1560_q(X,123456789012345678901234567890) :- var(X).
p1560_q(X,g(a,b)) :- var(X).
p1560_q([x],f(a)) :- fail.
p1560_q([],g(a,b)).
p1560(f(a),[H|T],0) :- !.
p1560(f(f(X)),[a,b|T],1).
sodp_prog(1560, index, [K,V,I,Z], p1560([],f(f(c)),I), [p1560_q/2,p1560/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p1561_d/1.
p1561_d(0).
p1561_d(1).
p1561(L,M) :- findall(X, (p1561_d(X), asserta(p1561_d(8)), retract(p1561_d(1))), L), findall(Y, p1561_d(Y), M).
sodp_prog(1561, luv, [L,M], p1561(L,M), [p1561/2]).

:- set_prolog_flag(optimise, false).
p1562_q(1,Y).
p1562_q(f(X),[]) :- fail.
p1562_q(123456789012345678901234567890,"ab").
p1562_q(f(X),[x]).
p1562_q(_,f(a)).
p1562(f(f(X)),123456789012345678901234567890,0).
p1562(g(X,b),1,1) :- true.
p1562(1.0,X,2).
p1562(1.0,1r3,3).
p1562(h(a,b,c),1,4).
sodp_prog(1562, index, [K,V,I,Z], p1562(f(Z),f(f(c)),I), [p1562_q/2,p1562/3]).

:- set_prolog_flag(optimise, false).
p1563_q(f(f(c)),[]).
p1563_q(1,2).
p1563_q(X,f(a)) :- nonvar(X).
p1563_q(a,1r3).
p1563(C,B) :- \+ (p1563_q(B,_)).
p1563(C,f) :- C = [g(A,0),C,f(B)], ((p1563_q(A,B), (B @> C -> B @> _)) -> (p1563_q(C,B), findall(A, (true), C)) ; ((p1563_q(A,B), !) ; throw(oops))).
sodp_prog(1563, random, [X,Y], p1563(X,Y), [p1563_q/2,p1563/2]).

:- set_prolog_flag(optimise, false).
p1564_q(1r3,[]).
p1564_q(123456789012345678901234567890,[]).
?=>((p1564(g(X,Y),a,R), nonvar(X)), ((R = 1 ; R = 2))).
p1564(f(a),_,R), X = Y => (R = 1 ; R = 2).
p1564(X,K,R), X \== Y => R = yes.
?=>((p1564([H|T],a,R), integer(X)), (R = yes)).
sodp_prog(1564, qssu, [[1,2],K,R,Z,W], p1564([1,2],K,R), [p1564_q/2,p1564/3]).

:- set_prolog_flag(optimise, true).
p1565(0,A,B,R) :- C = succ_x(2), D is C + 1, R is 100, R2 = D.
p1565(1,A,B,R) :- catch(R is 2.5, error(E,C), R = caught(E,C)).
p1565(2,A,B,R) :- C = min(inf,A), D is C + 1, R is 0, R2 = D.
p1565(3,A,B,R) :- ( R is (succ_x(nan) + (float(-5) xor (2 + 2.5))) -> true ; R = no ).
sodp_prog(1565, arith, [N,R], p1565(N,1,5,R), [p1565/4]).

:- set_prolog_flag(optimise, false).
p1566(A,B,C) :- catch((A = "", B = 1.0, C = 123456789012345678901234567890, ( b_setval(p1566_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p1566(x,y,z).
sodp_prog(1566, global, [A,B,C], p1566(A,B,C), [p1566/3]).

:- set_prolog_flag(optimise, false).
p1567_q(f(X),a).
p1567_q(1,f(a)).
p1567_q(f(b),f(a)) :- !.
p1567_q(f(X),f(a)).
p1567(g(f(B),"ab"),g(1.0,g(A,f))) :- C = "ab", p1567_q(C,B).
sodp_prog(1567, random, [X,Y], p1567(X,Y), [p1567_q/2,p1567/2]).

:- set_prolog_flag(optimise, false).
p1568_q(f(X),1).
p1568_q([],1.0).
p1568_q(1r3,f(a)) :- true.
p1568_q([x],[x]) :- true.
p1568_q(f(a),1.0).
p1568(g(X,b),1.0,0) :- p1568_q(a,_).
p1568([a],[H|T],1).
p1568(g(X,b),1.0,2) :- true.
sodp_prog(1568, index, [K,V,I,Z], p1568(K,V,I), [p1568_q/2,p1568/3]).

:- set_prolog_flag(optimise, true).
p1569_q([X|_],[x]).
p1569_q(1.0,b).
p1569_q(f(b),c).
p1569_q(_,b) :- !.
p1569(A,g(B,g(A,2))) :- ((true, 3 =\= 2.5), catch((p1569_q(A,_)), _, (!))).
p1569(g([f],1r3),B) :- A = h(B,-7r5,1.5), findall(A, ((atom(C) -> compare(C, B, f(17)))), A).
sodp_prog(1569, random, [X,Y], p1569(X,Y), [p1569_q/2,p1569/2]).

:- set_prolog_flag(optimise, true).
p1570_e(a,a,5).
p1570_e(b,a,2).
p1570_e(b,b,3).
:- table p1570_t/2 as subsumptive.
p1570_t(X,Y) :- p1570_e(X,Y,_).
p1570_t(X,Y) :- p1570_e(X,Z,_), p1570_t(Z,Y).
p1570(L,M) :- findall(x, p1570_t(a,_), L), findall(Y, p1570_t(a,b), M0), sort(M0, M).
sodp_prog(1570, tabled, [L,M], p1570(L,M), [p1570_e/3,p1570/2]).

:- set_prolog_flag(optimise, false).
p1571_e(a,a,1).
p1571_e(c,a,3).
:- table p1571_t(+,+,-).
p1571_t(X,Y,D) :- p1571_e(X,Y,D).
p1571_t(X,Y,D) :- p1571_t(X,Z,D1), p1571_e(Z,Y,D2), D is D1+D2.
p1571(L) :- findall(X-Y-D, p1571_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1571, tabled, [L], p1571(L), [p1571_e/3,p1571/1]).

:- set_prolog_flag(optimise, false).
p1572_q(2,c).
p1572_q(f(f(c)),Y).
p1572(g([17],f(c)),C) :- B = g(A,1r3), findall(B, (p1572_q(B,_)), C).
p1572(C,A) :- C = A, (B = [f(B),f(C)], !).
sodp_prog(1572, random, [X,Y], p1572(X,Y), [p1572_q/2,p1572/2]).

:- set_prolog_flag(optimise, true).
p1573_q("ab",Y) :- fail.
p1573_q(1,1).
p1573_q(g(X,X),f(a)).
p1573(C,C) :- (findall(C, (findall(A, (C \== "ab"), L)), L) ; !, once((catch((!), _, (!))))).
p1573(g(1.0,B),[g(C,A),g(A,B),A|C]) :- (\+ ((p1573_q(C,_), !)) *-> p1573_q(C,B) ; ((A is (float(1) // sqrt(2.5)), A = f(B)) -> (!, C = 123456789012345678901234567890))).
sodp_prog(1573, random, [X,Y], p1573(X,Y), [p1573_q/2,p1573/2]).

:- set_prolog_flag(optimise, true).
p1574(0,A,B,R) :- R is (((0 div A) ^ 10) /\ gcd((a xor 1),(A - nan))).
p1574(1,A,B,R) :- ( R is (nan >> A) -> true ; R = no ).
sodp_prog(1574, arith, [N,R], p1574(N,1,-1,R), [p1574/4]).

:- set_prolog_flag(optimise, false).
p1575_q(1,f(a)) :- !.
p1575_q(1.0,1.0).
p1575_q([],"ab").
p1575(B,A) :- (call((fail ; !, p1575_q(C,B))), \+ (p1575_q(B,B))).
p1575(A,A) :- (compare(C, B, c), C = -1).
p1575(a,g(c,-9223372036854775808)) :- B = [g(17,'A b'),f(B)|A], p1575_q(B,_).
sodp_prog(1575, random, [X,Y], p1575(X,Y), [p1575_q/2,p1575/2]).

:- set_prolog_flag(optimise, true).
p1576_e(b,a,3).
p1576_e(b,c,4).
:- table p1576_t/2.
p1576_t(X,Y) :- p1576_e(X,Y,_).
p1576_t(X,Y) :- p1576_t(X,Z), p1576_e(Z,Y,_).
p1576(L) :- findall(X-Y, (p1576_t(X,Y)), L0), sort(L0, L).
p1576_c(X,Y) :- p1576_t(X,Y).
sodp_prog(1576, tabled, [L,M], (p1576(L), findall(X-Y, p1576_c(X,Y), M0), sort(M0,M)), [p1576_e/3,p1576/1]).

:- set_prolog_flag(optimise, false).
p1577_e(a,a,5).
p1577_e(b,a,1).
p1577_e(b,b,3).
:- table p1577_t/1, p1577_u/1.
p1577_t(X) :- p1577_e(X,Y,_), tnot(p1577_t(Y)).
p1577_u(X) :- member(X,[a,b]), tnot(p1577_u(X)).
p1577(X,T) :- member(X,[a,b,c,d]), call_delays(p1577_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1577, tabled, [X,T], p1577(X,T), [p1577_e/3,p1577/2]).

:- set_prolog_flag(optimise, true).
p1578_q(b,123456789012345678901234567890) :- fail.
p1578_q(1,[]).
p1578(a,Z,R), ! => !, R = c.
p1578(1.0,Z,R), (X == a ; X == b) => R = H-T.
p1578(f(a),Z,R) => p1578_q(X,R).
sodp_prog(1578, ssu, [1,K,R,Z,W], p1578(1,K,R), [p1578_q/2,p1578/3]).

:- set_prolog_flag(optimise, false).
p1579_q(f(f(c)),1r3) :- true.
p1579_q(1.0,"ab").
p1579([],Z,R), X = Y => throw(ball(X)).
?=>((p1579(f(a),_,R), (X == a ; X == b)), ((R = 1 ; R = 2))).
sodp_prog(1579, qssu, [g(1,1),K,R,Z,W], p1579(g(1,1),K,R), [p1579_q/2,p1579/3]).

:- set_prolog_flag(optimise, true).
p1580(X,Y,C) :- A = _, C = 2.
p1580(X,Y,C) :- Y = A, A = f(B).
sodp_prog(1580, head, [X,Y,Z,U,W], p1580(X,Y,Z), [p1580/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p1581_d/1.
p1581_d(0).
p1581_d(1).
p1581_d(2).
p1581_d(3).
p1581(L,M) :- findall(R-X, (clause(p1581_d(X), true, R0), ignore(retract(p1581_d(3))), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p1581_d(Y), M).
sodp_prog(1581, luv, [L,M], p1581(L,M), [p1581/2]).

:- set_prolog_flag(optimise, false).
p1582_q(1r3,Y) :- true.
p1582_q(123456789012345678901234567890,_).
p1582_q([X|_],Y).
p1582_q(1,2).
p1582(A,B) :- throw(oops).
sodp_prog(1582, random, [X,Y], p1582(X,Y), [p1582_q/2,p1582/2]).

:- set_prolog_flag(optimise, false).
p1583_q([],2).
p1583_q(1r3,2) :- true.
p1583_q(2,_).
p1583_q([],"ab").
p1583(-0.0,B) :- A = A, throw(oops).
p1583(B,B) :- call(->, p1583_q(B,_), true).
p1583(A,f(f(-1))) :- (((! -> p1583_q(C,B) ; p1583_q(B,B)), (B = f(f), B is ((2.5 ^ 1) - (7 ^ 1)))), catch((catch((p1583_q(C,_)), ball(E), (B is gcd(2,gcd(B,1r3))))), error(E,_), (throw(C)))).
sodp_prog(1583, random, [X,Y], p1583(X,Y), [p1583_q/2,p1583/2]).

:- set_prolog_flag(optimise, false).
p1584_q([X|_],f(a)).
p1584_q(b,1.0) :- !.
p1584_q(f(b),1r3).
p1584_q(2,1.0) :- true.
p1584(B,A) :- C = g(1,h(-0.0,g(C,C),B)), throw(ball(_)).
sodp_prog(1584, random, [X,Y], p1584(X,Y), [p1584_q/2,p1584/2]).

:- set_prolog_flag(optimise, false).
p1585_q("ab",f(b)).
p1585_q(a,_).
p1585(f(a),_,R), integer(X) => R = yes.
p1585(g(X,Y),Z,R) => p1585_q(X,R).
sodp_prog(1585, ssu, [g(1,1),K,R,Z,W], p1585(g(1,1),K,R), [p1585_q/2,p1585/3]).

:- set_prolog_flag(optimise, true).
p1586_q(a,f(f(c))).
p1586_q(1r3,b) :- true.
p1586_q(c,2).
p1586_t(A,B) :- A =.. B.
p1586_t(A,B) :- A = 1, throw(ball(A)).
p1586(X,Y,E,C,L,Z) :- catch(\+ p1586_t(X,Y), E, true).
sodp_prog(1586, exc, [X,Y,E,C,L,Z], p1586(X,Y,E,C,L,Z), [p1586_q/2,p1586/6,p1586_t/2]).

:- set_prolog_flag(optimise, false).
p1587(X,Y,B) :- A \=@= [h(C,'A b',[])], !, A = A, X = -9223372036854775808.
p1587(X,Y,A) :- C = 1, !, A = f(f(C)), A = h([A,B,A],f(A),-7r5).
p1587(X,Y,g([g(C,A),2,h(C,C,-7r5)],f(f(A)))) :- X = g(a,[C]), compare(A, C, 1.0), Y = g(h(B,[],1.0),h(B,"ab",B)).
sodp_prog(1587, head, [X,1.0,Z,U,W], p1587(X,1.0,Z), [p1587/3]).

:- set_prolog_flag(optimise, false).
p1588(X,Y,C) :- Y = f(B), (2 xor -5) > (C >> 1), !, A = 123456789012345678901234567890.
p1588(X,Y,B) :- !, A = _, A = A.
p1588(X,Y,A) :- Y = [], X = B, Y = 123456789012345678901234567890, atomic(B).
sodp_prog(1588, head, [f(U),Y,Z,U,W], p1588(f(U),Y,Z), [p1588/3]).

:- set_prolog_flag(optimise, true).
p1589_q(a,_).
p1589_q(f(a),_).
p1589_q([],f(f(c))) :- true.
p1589_q(b,Y).
p1589(f(C),A) :- B = "ab", catch(((! -> p1589_q(a,A) ; C = f(g(C,1.5)))), E, ((!, A = -0.0))).
p1589(g(g(A,C),g(A,_)),B) :- (throw(ball(_)) -> (! -> p1589_q(C,C) ; compare(C, C, _)) ; (A is B ; !, 7 < 2.5)).
sodp_prog(1589, random, [X,Y], p1589(X,Y), [p1589_q/2,p1589/2]).

:- set_prolog_flag(optimise, false).
p1590_q(a,g(a,b)).
p1590_q([X|_],1).
?=>((p1590(f(a),_,R), X = Y), (true)).
p1590(_,a,R), X \== Y => R = X.
p1590(f(X),a,R), integer(X) => fail.
sodp_prog(1590, qssu, [g(1,1),K,R,Z,W], p1590(g(1,1),K,R), [p1590_q/2,p1590/3]).

:- set_prolog_flag(optimise, true).
p1591_q(1.0,Y) :- true.
p1591_q(2,_).
p1591_q(2,[]).
p1591_q(123456789012345678901234567890,a).
p1591([g(-7r5,c),h(C,2,A),f(B)],g(B,2)) :- B = h(h([C,[],A],f(C),g(C,B)),0,A), (A \=@= f([B,A,-7r5]), B = f(g(B,B))).
sodp_prog(1591, random, [X,Y], p1591(X,Y), [p1591_q/2,p1591/2]).

:- set_prolog_flag(optimise, false).
p1592_q(X,[x]) :- var(X).
p1592_q(123456789012345678901234567890,[]).
p1592(C,h(C,f(b),g(1r3,A))) :- ((!, p1592_q(a,A)) -> call((true)) ; (p1592_q(1,B) -> B = 1.5 ; C \=@= g(C,f(B)))).
p1592(A,C) :- (catch(((A = C ; p1592_q(A,_))), _, ((! -> A \= 1.5 ; !))) ; (catch((p1592_q(f(a),A)), error(E,_), ((2 /\ C) < -5)) *-> (C = -7r5, C @< f(g(_,B))) ; throw(ball(_)))).
sodp_prog(1592, random, [X,Y], p1592(X,Y), [p1592_q/2,p1592/2]).

:- set_prolog_flag(optimise, false).
p1593(0,A,B,R) :- R is (0 rem 1.5).
p1593(1,A,B,R) :- ( R is (succ_x(2.5) - ((A mod 1) /\ a)) -> true ; R = no ).
p1593(2,A,B,R) :- R is float(((-5 ^ 3) << 3)).
sodp_prog(1593, arith, [N,R], p1593(N,100000000000000000000,0.0,R), [p1593/4]).

:- set_prolog_flag(optimise, true).
p1594_q("ab",a).
p1594_q(f(X),c).
p1594(h(g(C,A),h(1.0,A,A),[B,"",B|A]),B) :- B = C, (findall(B, ((ground(B) -> B \== A ; A = C)), A), (p1594_q(B,_) *-> (A = h(g(1.0,A),f(B),f(A)) ; p1594_q(_,A)) ; (p1594_q(1,B), p1594_q(1,A)))).
sodp_prog(1594, random, [X,Y], p1594(X,Y), [p1594_q/2,p1594/2]).

:- set_prolog_flag(optimise, true).
p1595(X,Y,A) :- A = g(h(A,C,_),1.5), A = -0.0, C is ((e >> 2.5) >> (C /\ 0)).
p1595(X,Y,C) :- C is min((3 * 3),(-5 ** 10)), !, X = [h(1,A,C),A,-9223372036854775808].
sodp_prog(1595, head, [[U|W],g(U,W),Z,U,W], p1595([U|W],g(U,W),Z), [p1595/3]).

:- set_prolog_flag(optimise, true).
p1596_e(a,a,1).
p1596_e(b,a,4).
p1596_e(b,b,5).
:- table p1596_t/2.
p1596_t(X,Y) :- p1596_e(X,Y,_).
p1596_t(X,Y) :- p1596_t(X,Z), p1596_t(Z,Y).
p1596(L) :- findall(X-Y, (p1596_t(X,Y)), L0), sort(L0, L).
p1596_c(X,Y) :- p1596_t(a,a).
sodp_prog(1596, tabled, [L,M], (p1596(L), findall(X-Y, p1596_c(X,Y), M0), sort(M0,M)), [p1596_e/3,p1596/1]).

:- set_prolog_flag(optimise, false).
p1597_q(f(f(c)),[x]).
p1597_q(f(f(c)),123456789012345678901234567890).
p1597_q(X,f(a)) :- nonvar(X).
p1597(f(a),1r3,0).
p1597(1,f(a),1) :- true.
p1597(g(X,b),[a,b|T],2).
p1597(f(b),1r3,3).
p1597(f(b),h(a,b,c),4) :- !.
sodp_prog(1597, index, [K,V,I,Z], p1597(f(a),V,I), [p1597_q/2,p1597/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p1598_d/1.
p1598_d(0).
p1598_d(1).
p1598_d(2).
p1598_d(3).
p1598(L,M) :- findall(X, (p1598_d(X), true, retract(p1598_d(2))), L), findall(Y, p1598_d(Y), M).
sodp_prog(1598, luv, [L,M], p1598(L,M), [p1598/2]).

:- set_prolog_flag(optimise, false).
p1599_q(X,_) :- nonvar(X).
p1599_q("ab",f(f(c))).
p1599_q(f(f(c)),1) :- !.
p1599_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, !, throw(from_cleanup)), fail.
p1599_i(last,_,_,_,_).
p1599(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1599_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1599, cleanup, [X,S,C,Ex,Z,L,B], p1599(X,S,C,Ex,Z,L,B), [p1599_q/2,p1599/7,p1599_i/5]).

:- set_prolog_flag(optimise, false).
p1600_q(X,f(f(c))) :- nonvar(X).
p1600_q(X,c) :- nonvar(X).
p1600_q(f(f(c)),f(f(c))).
p1600_t(A,B) :- B is 1/0.
p1600_t(A,B) :- p1600_q(A,B), atom_codes(A, B).
p1600(X,Y,E,C,L,Z) :- catch(p1600_t(X,Y), f(E,_,_), true).
sodp_prog(1600, exc, [X,Y,E,C,L,Z], p1600(X,Y,E,C,L,Z), [p1600_q/2,p1600/6,p1600_t/2]).

:- set_prolog_flag(optimise, false).
p1601_q(X,f(f(c))) :- var(X).
p1601_q(f(b),[x]).
p1601_q([],[x]) :- !.
p1601(1.0,f(X),0) :- p1601_q(a,_).
p1601("ab",X,1).
p1601([a,b|T],f(a),2) :- !.
p1601(1r3,[],3).
sodp_prog(1601, index, [K,V,I,Z], p1601(f(Z),[a,b,c],I), [p1601_q/2,p1601/3]).

:- set_prolog_flag(optimise, true).
p1602_q([x],f(f(c))).
p1602_q(X,2) :- var(X).
p1602_q(X,g(a,b)) :- nonvar(X).
p1602_q(g(a,b),b).
p1602_q(g(a,b),[x]).
p1602(g(a,X),1.0,0).
p1602([a,b|T],[a],1).
p1602(g(X,b),b,2).
p1602(1,1r3,3) :- !.
sodp_prog(1602, index, [K,V,I,Z], p1602(K,[a,b,c],I), [p1602_q/2,p1602/3]).

:- set_prolog_flag(optimise, false).
p1603_q(f(X),_) :- var(X).
p1603_q([X|_],Y) :- true.
p1603_q(1,1) :- true.
p1603(C,A) :- A = f(""), findall(B, ((catch((true), _, (B is -5)) -> throw(ball(_)) ; call(;, p1603_q(C,_), true))), L).
p1603(A,A) :- once((C = [[A]])).
p1603(A,[h(1.5,_,A),g(C,B),123456789012345678901234567890]) :- B = A, call((((!, A @=< f(f(""))), (true *-> p1603_q(B,_) ; p1603_q(1,A))))).
sodp_prog(1603, random, [X,Y], p1603(X,Y), [p1603_q/2,p1603/2]).

:- set_prolog_flag(optimise, true).
p1604_q(2,b).
p1604_q(f(X),b).
p1604_q(b,f(b)).
p1604_q([X|_],"ab").
p1604_q(b,g(a,b)).
p1604("ab",_,0).
p1604(1.0,g(a,X),1).
sodp_prog(1604, index, [K,V,I,Z], p1604([],V,I), [p1604_q/2,p1604/3]).

:- set_prolog_flag(optimise, false).
p1605_q(X,1r3) :- nonvar(X).
p1605_q(c,g(a,b)).
p1605_q(_,f(f(c))).
p1605_q(X,f(f(c))) :- nonvar(X).
p1605(A,"") :- (((fail -> ! ; !), \+ (p1605_q(_,_))) ; !, call(((C = f(f(C)) -> C is A)))).
sodp_prog(1605, random, [X,Y], p1605(X,Y), [p1605_q/2,p1605/2]).

:- set_prolog_flag(optimise, false).
p1606_q(g(X,X),123456789012345678901234567890).
p1606_q([x],123456789012345678901234567890) :- fail.
p1606_q([x],c) :- true.
p1606_q(1r3,b).
p1606_q(a,1.0).
p1606(f(a),1,0).
p1606(b,h(a,b,c),1).
p1606(g(a,X),1.0,2) :- p1606_q(a,_).
sodp_prog(1606, index, [K,V,I,Z], p1606(K,V,I), [p1606_q/2,p1606/3]).

:- set_prolog_flag(optimise, true).
p1607_q(2,f(f(c))).
p1607_q(g(X,X),123456789012345678901234567890) :- fail.
p1607_q(1,[]).
p1607_q(_,f(f(c))).
p1607(A,-0.0) :- C = 1.5, (catch((p1607_q(A,B)), E, (\+ (!))) -> (p1607_q(B,A) -> (C @> h(a,f(_),B), (7 /\ C) >= 1))).
p1607(B,-0.0) :- (call(',', p1607_q(A,_), !) *-> (p1607_q(1,B), C = f([C])) ; call((gcd(random_float_x,100) >= 3))).
p1607(h(h(C,B,A),-7r5,f(a)),g(2,f(c))) :- A = f(g(A,g(1.5,B))), call(->, p1607_q(B,_), true).
sodp_prog(1607, random, [X,Y], p1607(X,Y), [p1607_q/2,p1607/2]).

:- set_prolog_flag(optimise, true).
p1608_e(a,a,5).
p1608_e(a,b,5).
p1608_e(b,b,1).
:- table p1608_t/1, p1608_u/1.
p1608_t(X) :- p1608_e(X,Y,_), tnot(p1608_t(Y)).
p1608_u(X) :- member(X,[a,b]), tnot(p1608_u(X)).
p1608(X,T) :- member(X,[a,b,c,d]), call_delays(p1608_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1608, tabled, [X,T], p1608(X,T), [p1608_e/3,p1608/2]).

:- set_prolog_flag(optimise, false).
p1609_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1609_w(_) :- shift(end).
p1609_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p1609_h(K, O) ; Out = [B|O], p1609_h(K, O) ).
p1609(O,Os,E,B) :- catch(p1609_h(p1609_w([a,f(B),a]), O), E, true).
sodp_prog(1609, shift, [O,Os,E,B], p1609(O,Os,E,B), [p1609/4,p1609_w/1,p1609_h/2]).

:- set_prolog_flag(optimise, true).
p1610(0,A,B,R) :- ((7 ^ -1) /\ (2.5 << 1)) =:= -(-(100)), R is 1.5.
p1610(1,A,B,R) :- R is (A + -5), R == R, T is R.
p1610(2,A,B,R) :- R is (abs(max(3,100)) / ((2 * 3) ** 10)).
p1610(3,A,B,R) :- R is (((3 xor 0) div (1 mod 1)) ^ 10).
sodp_prog(1610, arith, [N,R], p1610(N,2.5,2,R), [p1610/4]).

:- set_prolog_flag(optimise, true).
p1611_q([X|_],1.0).
p1611_q(X,b) :- var(X).
p1611_q(c,c) :- !.
p1611_t(A,B) :- number_codes(A, "3x").
p1611_t(A,B) :- B = x, succ(A, 0).
p1611(X,Y,E,C,L,Z) :- catch(catch(p1611_t(X,Y), error(E,_), throw(again(x))), again(Z), true).
sodp_prog(1611, exc, [X,Y,E,C,L,Z], p1611(X,Y,E,C,L,Z), [p1611_q/2,p1611/6,p1611_t/2]).

:- set_prolog_flag(optimise, true).
p1612_q([],1.0) :- fail.
p1612_q(1.0,1.0).
p1612_q(2,c).
p1612(-7r5,g(C,1)) :- (p1612_q(C,A) -> p1612_q(A,_)).
sodp_prog(1612, random, [X,Y], p1612(X,Y), [p1612_q/2,p1612/2]).

:- set_prolog_flag(optimise, false).
p1613_q(X,1r3) :- var(X).
p1613_q(a,123456789012345678901234567890).
p1613_q(1r3,123456789012345678901234567890).
p1613_q(1.0,c) :- true.
p1613(g(f(f),f(A)),h([A|B],-9223372036854775808,123456789012345678901234567890)) :- \+ (((G1 = (p1613_q(C,C), !), call(G1)), (atom(C), p1613_q(_,_)))).
sodp_prog(1613, random, [X,Y], p1613(X,Y), [p1613_q/2,p1613/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1614_d/1.
p1614_d(0).
p1614_d(1).
p1614(L,M) :- findall(X, (p1614_d(X), retractall(p1614_d(_)), retract(p1614_d(2))), L), findall(Y, p1614_d(Y), M).
sodp_prog(1614, luv, [L,M], p1614(L,M), [p1614/2]).

:- set_prolog_flag(optimise, true).
p1615_q(g(a,b),c) :- fail.
p1615_q(1r3,c).
p1615(g(X,X),K,R), nonvar(X) => true.
p1615(X,K,R), X = Y => throw(ball(X)).
p1615(1,K,R), (X == a ; X == b) => true.
p1615(a,_,R), X > 0 => true.
sodp_prog(1615, ssu, [g(1,2),K,R,Z,W], p1615(g(1,2),K,R), [p1615_q/2,p1615/3]).

:- set_prolog_flag(optimise, true).
p1616_q(1r3,1).
p1616_q(1,f(b)).
p1616_q(g(a,b),c).
p1616_q("ab",g(a,b)).
p1616("",A) :- p1616_q(C,B).
p1616(h(f(-7r5),"",g(A,_)),C) :- call((p1616_q(A,B))).
sodp_prog(1616, random, [X,Y], p1616(X,Y), [p1616_q/2,p1616/2]).

:- set_prolog_flag(optimise, true).
p1617_q(g(X,X),_).
p1617_q([],"ab").
p1617_q(g(a,b),1).
p1617_q(X,1) :- nonvar(X).
p1617_q(123456789012345678901234567890,2) :- fail.
p1617_q(b,f(b)).
p1617(f(b),1r3,0) :- p1617_q(a,_).
p1617(b,f(X),1).
p1617(1,h(_,_,d),2) :- p1617_q(a,_).
p1617(f(X),[a],3).
p1617(h(a,b,c),[H|T],4) :- !.
sodp_prog(1617, index, [K,V,I,Z], p1617(c,V,I), [p1617_q/2,p1617/3]).

:- set_prolog_flag(optimise, false).
p1618_q(f(a),c) :- !.
p1618_q([X|_],123456789012345678901234567890) :- nonvar(X).
p1618_q("ab",g(a,b)) :- true.
p1618_t(A,B) :- number_codes(A, "3x").
p1618_t(A,B) :- true, A =.. B.
p1618(X,Y,E,C,L,Z) :- catch((p1618_t(X,Y), fail ; X = after), f(E,_,_), true).
sodp_prog(1618, exc, [X,Y,E,C,L,Z], p1618(X,Y,E,C,L,Z), [p1618_q/2,p1618/6,p1618_t/2]).

:- set_prolog_flag(optimise, false).
p1619_q(f(f(c)),_).
p1619_q("ab",1).
p1619_q(a,123456789012345678901234567890).
p1619(h(_,_,d),[a],0).
p1619(123456789012345678901234567890,g(a,X),1).
p1619(g(a,X),f(a),2) :- true.
sodp_prog(1619, index, [K,V,I,Z], p1619("ab",V,I), [p1619_q/2,p1619/3]).

:- set_prolog_flag(optimise, false).
p1620_q(f(a),"ab").
p1620_q(g(a,b),2).
p1620_q(g(a,b),f(f(c))).
p1620_q([x],f(f(c))).
p1620(C,f(-7r5)) :- (fail ; p1620_q(B,C)).
p1620(C,C) :- (((var(B) *-> compare(C, A, g(17,_)) ; p1620_q(_,C)), (p1620_q(f(a),_) ; C @> [A,g(-7r5,B)])) -> ((true, B @< f) *-> p1620_q(B,C) ; p1620_q(C,A)) ; call(;, p1620_q(A,_), true)).
p1620(-0.0,A) :- \+ (p1620_q(A,_)).
sodp_prog(1620, random, [X,Y], p1620(X,Y), [p1620_q/2,p1620/2]).

:- set_prolog_flag(optimise, false).
p1621_e(b,a,2).
p1621_e(b,b,2).
p1621_e(b,c,3).
p1621_e(c,b,3).
:- table p1621_t/2.
p1621_t(X,X) :- p1621_e(X,_,_).
p1621_t(X,Y) :- p1621_e(X,Z,_), p1621_t(Z,Y).
p1621(L) :- findall(X-Y, (p1621_t(X,Y)), L0), sort(L0, L).
p1621_c(X,Y) :- p1621_t(a,Y).
sodp_prog(1621, tabled, [L,M], (p1621(L), findall(X-Y, p1621_c(X,Y), M0), sort(M0,M)), [p1621_e/3,p1621/1]).

:- set_prolog_flag(optimise, false).
p1622(A,B,C) :- catch((b_getval(p1622_k, A), nb_delete(p1622_k), C = [], b_setval(p1622_k2, "")), error(E,_), C = e(E)).
p1622(x,y,z).
sodp_prog(1622, global, [A,B,C], p1622(A,B,C), [p1622/3]).

:- set_prolog_flag(optimise, true).
p1623_q([],123456789012345678901234567890).
p1623_q(g(a,b),1.0).
p1623_q([X|_],1).
p1623_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, p1623_q(_,X), Z = bound), true, !.
p1623_i(last,_,_,_,_).
p1623(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1623_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1623, cleanup, [X,S,C,Ex,Z,L,B], p1623(X,S,C,Ex,Z,L,B), [p1623_q/2,p1623/7,p1623_i/5]).

:- set_prolog_flag(optimise, false).
p1624_e(b,a,2).
p1624_e(d,a,5).
:- table p1624_t(+,+,+).
p1624_t(X,Y,D) :- p1624_e(X,Y,D).
p1624(L) :- findall(X-Y-D, p1624_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1624, tabled, [L], p1624(L), [p1624_e/3,p1624/1]).

:- set_prolog_flag(optimise, true).
p1625_q([],2).
p1625_q("ab",_).
p1625(A,B) :- throw(oops).
sodp_prog(1625, random, [X,Y], p1625(X,Y), [p1625_q/2,p1625/2]).

:- set_prolog_flag(optimise, false).
p1626_q(a,1.0).
p1626_q(X,Y) :- var(X).
p1626_q(a,Y).
p1626([g("ab",A),-1],A) :- ((B @> "", A is cot(B)) *-> (p1626_q(B,C) -> p1626_q(_,C)) ; throw(ball(_))).
p1626(B,A) :- throw(ball(C)).
sodp_prog(1626, random, [X,Y], p1626(X,Y), [p1626_q/2,p1626/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1627_d/1.
p1627_d(0).
p1627_d(1).
p1627_d(2).
p1627_d(3).
p1627(X,M) :- p1627_d(X), retract(p1627_d(X)), findall(Y, p1627_d(Y), M).
sodp_prog(1627, luv, [L,M], p1627(L,M), [p1627/2]).

:- set_prolog_flag(optimise, true).
p1628_q("ab",f(b)).
p1628_q([x],f(b)).
p1628_q(g(X,X),f(a)).
p1628_q([X|_],f(f(c))).
p1628(A,[[],f(C)]) :- (p1628_q(C,_) *-> (!, compare(A, C, g(a,C))) ; (p1628_q(C,A), C =:= (2 / 3))).
p1628(C,h(f(1.0),g(c,A),C)) :- A = 17, ((B is -5 ; !, p1628_q(C,_)), (A @< A -> A = a)).
sodp_prog(1628, random, [X,Y], p1628(X,Y), [p1628_q/2,p1628/2]).

:- set_prolog_flag(optimise, true).
p1629(X,Y,A) :- X = g(A,f(c)), X = g(C,"ab"), C = [[A],g(17,f),f(17)|C].
p1629(X,Y,1) :- !, A = g(g(B,C),f(1r3)), A = h(C,h(1.0,c,A),[A|C]), Y = C, B is abs((3 // C)).
p1629(X,Y,C) :- B = g(1,f(A)), X = f(f(1r3)), A = f(h(C,17,1r3)).
sodp_prog(1629, head, [-9223372036854775808,Y,Z,U,W], p1629(-9223372036854775808,Y,Z), [p1629/3]).

:- set_prolog_flag(optimise, false).
p1630(0,A,B,R) :- a < B, R is (1 rem 7).
p1630(1,A,B,R) :- catch(R is (msb((B div B)) // (truncate(max_tagged_integer) * (3 << 0))), error(E,C), R = caught(E,C)).
p1630(2,A,B,R) :- catch(R is -5, error(E,C), R = caught(E,C)).
p1630(3,A,B,R) :- catch(R is 0, error(E,C), R = caught(E,C)).
sodp_prog(1630, arith, [N,R], p1630(N,a,0.0,R), [p1630/4]).

:- set_prolog_flag(optimise, true).
p1631_q(1r3,1) :- fail.
p1631_q([],2).
p1631_q([X|_],123456789012345678901234567890) :- fail.
p1631_t(A,B) :- A =.. B.
p1631_t(A,B) :- B = x, atom_length(A, B).
p1631(X,Y,E,C,L,Z) :- catch(catch(p1631_t(X,Y), error(E,_), throw(again(x))), again(Z), true).
sodp_prog(1631, exc, [X,Y,E,C,L,Z], p1631(X,Y,E,C,L,Z), [p1631_q/2,p1631/6,p1631_t/2]).

:- set_prolog_flag(optimise, false).
p1632_q(b,f(f(c))).
p1632_q(g(a,b),a) :- fail.
p1632_q([],1).
p1632_q(b,1.0).
p1632_q(X,1) :- var(X).
p1632(h(a,b,c),f(X),0) :- true.
p1632(f(X),"ab",1).
p1632(f(f(X)),b,2) :- !.
sodp_prog(1632, index, [K,V,I,Z], p1632(1.0,V,I), [p1632_q/2,p1632/3]).

:- set_prolog_flag(optimise, false).
p1633_q(1r3,"ab").
p1633_q(2,123456789012345678901234567890).
p1633(f(h(A,C,A)),g(g(-0.0,-9223372036854775808),g(A,1))) :- (p1633_q(B,B) ; !, fail).
p1633(C,f(_)) :- throw(A).
p1633(1r3,f(B)) :- (((p1633_q(A,C), p1633_q(a,A)) ; (A \=@= f(f(A)) -> p1633_q(f(a),A) ; compare(A, B, C))), ((p1633_q(f(a),_) *-> B is A ; C = h(f(1),h(A,17,A),h(-0.0,-9223372036854775808,1))), (p1633_q(A,C), p1633_q(1,_)))).
sodp_prog(1633, random, [X,Y], p1633(X,Y), [p1633_q/2,p1633/2]).

:- set_prolog_flag(optimise, false).
p1634(X,Y,A) :- A > min(B,B), X = [B,C], Y = f(g(1.5,1.5)), Y = 'A b'.
p1634(X,Y,h(C,f([C]),g(0,0))) :- A = h(g(-7r5,B),B,h(A,C,1r3)), Y = _, A = c.
sodp_prog(1634, head, [[U|W],g(U,W),Z,U,W], p1634([U|W],g(U,W),Z), [p1634/3]).

:- set_prolog_flag(optimise, false).
p1635_q(f(b),f(b)).
p1635_q(b,f(b)).
p1635_q(_,f(a)).
p1635_q(X,c) :- nonvar(X).
p1635(C,[g(A,f)|B]) :- p1635_q(B,C).
p1635(_,h(b,[C|B],1.0)) :- C = C, ((p1635_q(_,_) ; !, true) *-> (atom(B), p1635_q(a,C)) ; (C is 2, integer(-5) =< 1r3)).
sodp_prog(1635, random, [X,Y], p1635(X,Y), [p1635_q/2,p1635/2]).

:- set_prolog_flag(optimise, false).
p1636_q(c,f(f(c))).
p1636_q(1.0,[]).
p1636([H|T],K,R), (X == a ; X == b) => R = yes.
p1636(g(X,Y),_,R), X == a => !, R = c.
p1636([H|T],Z,R), integer(X) => p1636_q(X,R).
sodp_prog(1636, ssu, [7,K,R,Z,W], p1636(7,K,R), [p1636_q/2,p1636/3]).

:- set_prolog_flag(optimise, true).
p1637_q(X,_) :- var(X).
p1637_q(g(a,b),"ab").
p1637_q(X,1) :- nonvar(X).
p1637_q(g(X,X),1).
p1637(C,A) :- ((cot(7) < (100 ^ 0) -> B \=@= -9223372036854775808 ; p1637_q(A,C)), (p1637_q(A,C) -> A = f(g(B,1.5)) ; C = f(f(2)))).
sodp_prog(1637, random, [X,Y], p1637(X,Y), [p1637_q/2,p1637/2]).

:- set_prolog_flag(optimise, false).
p1638(0,A,B,R) :- R is sqrt(B).
p1638(1,A,B,R) :- ( R is (((3 div 3) rem 1) /\ ((0 >> 7) ^ -1)) -> true ; R = no ).
sodp_prog(1638, arith, [N,R], p1638(N,100000000000000000000,0,R), [p1638/4]).

:- set_prolog_flag(optimise, true).
p1639_q([X|_],b).
p1639_q(_,g(a,b)).
p1639(C,C) :- (((p1639_q(a,C) -> 1 >= -5 ; C is succ_x(-5)), \+ (msb(100) >= gcd(B,-5))) ; \+ ((p1639_q(B,C), p1639_q(f(a),A)))).
p1639(A,g(c,B)) :- ((B \=@= C, fail), p1639_q(A,C)).
p1639(g(A,g(C,A)),C) :- p1639_q(B,A).
sodp_prog(1639, random, [X,Y], p1639(X,Y), [p1639_q/2,p1639/2]).

:- set_prolog_flag(optimise, true).
p1640_q([x],b) :- fail.
p1640_q(1,a).
p1640_q(_,_).
p1640_q("ab",f(a)).
p1640_q(a,c) :- true.
p1640_q(f(X),2).
p1640(1r3,b,0) :- p1640_q(a,_).
p1640(1,f(X),1).
p1640([H|T],f(X),2).
sodp_prog(1640, index, [K,V,I,Z], p1640(K,1,I), [p1640_q/2,p1640/3]).

:- set_prolog_flag(optimise, false).
p1641_q(123456789012345678901234567890,2).
p1641_q(X,f(b)) :- nonvar(X).
p1641(f(X),a,R), atom(X) => R = yes.
p1641(_,a,R), (X == a ; X == b) => R = f(X,Y).
p1641(X,a,R), (X == a ; X == b) => true.
sodp_prog(1641, qssu, [Z,K,R,Z,W], p1641(Z,K,R), [p1641_q/2,p1641/3]).

:- set_prolog_flag(optimise, false).
p1642(A,B,C) :- catch((nb_setval(p1642_k, g([0,_,A],A)), b_getval(p1642_k, B), nb_delete(p1642_k), b_setval(p1642_k2, A)), error(E,_), C = e(E)).
p1642(x,y,z).
sodp_prog(1642, global, [A,B,C], p1642(A,B,C), [p1642/3]).

:- set_prolog_flag(optimise, true).
p1643_q(1,123456789012345678901234567890).
p1643_q(_,a).
p1643_q(f(X),1).
p1643_q(g(X,X),f(b)) :- var(X).
p1643_q(_,b).
p1643(g(X,b),b,0).
p1643(1.0,123456789012345678901234567890,1) :- !.
p1643(1.0,b,2) :- !.
sodp_prog(1643, index, [K,V,I,Z], p1643(K,V,I), [p1643_q/2,p1643/3]).

:- set_prolog_flag(optimise, true).
p1644(0,A,B,R) :- C = 7, D is C + 1, R is (((B + A) rem gcd(A,3)) mod a), R2 = D.
p1644(1,A,B,R) :- R is 0.
p1644(2,A,B,R) :- (integer(B) ** 10) =< (3 // (A div 100)), R is a.
p1644(3,A,B,R) :- R is (sign(7) // -((-5 ** 3))).
sodp_prog(1644, arith, [N,R], p1644(N,_,5,R), [p1644/4]).

:- set_prolog_flag(optimise, false).
p1645_q(2,1).
p1645_q(f(X),f(f(c))).
p1645_q([X|_],f(b)) :- true.
p1645_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; throw(two)), fail, writeq_x = writeq_x), true, !.
p1645_i(last,_,_,_,_).
p1645(X,S,C,Ex,Z,L,B) :- catch(once(p1645_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1645, cleanup, [X,S,C,Ex,Z,L,B], p1645(X,S,C,Ex,Z,L,B), [p1645_q/2,p1645/7,p1645_i/5]).

:- set_prolog_flag(optimise, true).
p1646_q(1.0,2).
p1646_q([],2).
p1646_q("ab",1r3) :- true.
p1646_q(f(f(c)),_).
p1646(C,[f(B),1r3,[2,C,B|B]]) :- (call((!)), (p1646_q(f(a),B) *-> C is ((3 /\ 100000000000000000000) * max_tagged_integer) ; p1646_q(C,B))).
p1646(A,C) :- \+ (B = g(-1,[1.0|A])).
p1646(h(g(B,1),f,A),A) :- A = f(1r3), call(;, p1646_q(A,_), true).
sodp_prog(1646, random, [X,Y], p1646(X,Y), [p1646_q/2,p1646/2]).

:- set_prolog_flag(optimise, true).
p1647_q(c,1).
p1647_q(_,[x]).
p1647_q([],1r3).
p1647(C,B) :- (p1647_q(_,A), p1647_q(A,B)).
p1647(B,C) :- p1647_q(A,_).
sodp_prog(1647, random, [X,Y], p1647(X,Y), [p1647_q/2,p1647/2]).

:- set_prolog_flag(optimise, true).
p1648_q(X,2) :- nonvar(X).
p1648_q(f(a),b).
p1648(h(f("ab"),C,g(f,B)),f(f(_))) :- (compare(A, C, f(C)) -> p1648_q(a,C) ; p1648_q(1,A)).
p1648(B,"ab") :- (number(B), fail).
sodp_prog(1648, random, [X,Y], p1648(X,Y), [p1648_q/2,p1648/2]).

:- set_prolog_flag(optimise, false).
p1649_q(_,1).
p1649_q(b,Y).
p1649_q(f(a),_) :- true.
p1649_q("ab",b).
p1649(g(X,b),h(a,b,c),0).
p1649(h(a,b,c),g(X,b),1).
p1649([a,b|T],[],2).
p1649(a,"ab",3).
sodp_prog(1649, index, [K,V,I,Z], p1649("ab",f(a),I), [p1649_q/2,p1649/3]).
