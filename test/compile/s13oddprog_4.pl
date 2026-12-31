% ORIGINAL: generated programs of test_s13oddprog_4_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, false).
p990(0,A,B,R) :- R is max(B,A).
p990(1,A,B,R) :- C = (A ^ 1), D is C + 1, R is 2, R2 = D.
sodp_prog(990, arith, [N,R], p990(N,a,-1,R), [p990/4]).

:- set_prolog_flag(optimise, true).
p991(X,Y,A) :- A = "ab", X = g(h(1,-0.0,C),g(B,0)), A is A.
p991(X,Y,f(B)) :- compare(A, A, g(B,0)), X = A, X = A, A = g(f(-7r5),B).
p991(X,Y,A) :- !, X = h(h(B,C,-1),A,g(1r3,-1)).
sodp_prog(991, head, [g(g(c,"ab"),[_,[]]),Y,Z,U,W], p991(g(g(c,"ab"),[_,[]]),Y,Z), [p991/3]).

:- set_prolog_flag(optimise, true).
p992_q(1.0,1).
p992_q(1,1.0).
p992_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, fail, !), true, !.
p992_i(last,_,_,_,_).
p992(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p992_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(992, cleanup, [X,S,C,Ex,Z,L,B], p992(X,S,C,Ex,Z,L,B), [p992_q/2,p992/7,p992_i/5]).

:- set_prolog_flag(optimise, false).
p993(X,Y,B) :- X = "", Y = f('A b'), Y = 1.0.
p993(X,Y,B) :- A is C, X = B.
p993(X,Y,c) :- Y = f(f(C)), Y = 1.5, X = g(-9223372036854775808,f(A)), !.
sodp_prog(993, head, [[U|W],1r3,Z,U,W], p993([U|W],1r3,Z), [p993/3]).

:- set_prolog_flag(optimise, true).
p994_q([],g(a,b)).
p994_q(123456789012345678901234567890,a).
p994_q(g(X,X),2) :- nonvar(X).
p994(B,B) :- p994_q(C,B).
sodp_prog(994, random, [X,Y], p994(X,Y), [p994_q/2,p994/2]).

:- set_prolog_flag(optimise, true).
p995_e(a,a,3).
p995_e(a,c,1).
p995_e(b,a,4).
:- table p995_t(+,+,-).
p995_t(X,Y,D) :- p995_e(X,Y,D).
p995_t(X,Y,D) :- p995_t(X,Z,D1), p995_e(Z,Y,D2), D is D1+D2.
p995(L) :- findall(X-Y-D, p995_t(X,Y,D), L0), msort(L0, L).
sodp_prog(995, tabled, [L], p995(L), [p995_e/3,p995/1]).

:- set_prolog_flag(optimise, true).
p996_q([x],123456789012345678901234567890).
p996_q(c,123456789012345678901234567890).
p996_q(g(X,X),f(b)).
p996(A,123456789012345678901234567890) :- B = f(C), (compare(A, B, h(C,"ab",B)) -> A = f(g(1.5,A)) ; compare(B, B, g(-7r5,C))).
p996(h(f(C),[c,17,2|B],A),f('A b')) :- B = f(h(17,h(A,-1,"ab"),-7r5)), \+ ((p996_q(B,B), compare(B, C, A))).
p996([B],'A b') :- ((catch((true), _, (p996_q(B,C))) -> (p996_q(_,C) ; p996_q(f(a),_)) ; call((!))), p996_q(A,C)).
sodp_prog(996, random, [X,Y], p996(X,Y), [p996_q/2,p996/2]).

:- set_prolog_flag(optimise, false).
p997_e(a,b,2).
p997_e(b,a,4).
:- table p997_t/2 as subsumptive.
p997_t(X,Y) :- p997_e(X,Y,_).
p997_t(X,Y) :- p997_e(X,Z,_), p997_t(Z,Y).
p997(L,M) :- findall(x, p997_t(a,_), L), findall(Y, p997_t(b,Y), M0), sort(M0, M).
sodp_prog(997, tabled, [L,M], p997(L,M), [p997_e/3,p997/2]).

:- set_prolog_flag(optimise, false).
p998_q([x],[x]).
p998_q(1,"ab") :- fail.
p998(f(X),_,R), integer(X) => R = X.
p998("ab",Z,R), X = Y => fail.
p998(g(X,Y),K,R), X = Y => p998_q(X,R).
p998(1,_,R) => R = yes.
sodp_prog(998, ssu, [g(1,2),K,R,Z,W], p998(g(1,2),K,R), [p998_q/2,p998/3]).

:- set_prolog_flag(optimise, true).
p999_q(a,f(b)).
p999_q(_,c).
p999(0,A) :- (call(((! ; p999_q(A,A)))) ; ((compare(A, A, a) -> A = 1r3) ; call((p999_q(a,_))))).
p999(A,C) :- (forall(p999_q(B,B), (call((!)))), (p999_q(B,B) -> findall(C, (p999_q(_,C)), L) ; (p999_q(a,A), p999_q(_,_)))).
p999(A,f(B)) :- \+ (throw(oops)).
sodp_prog(999, random, [X,Y], p999(X,Y), [p999_q/2,p999/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1000_d/1.
p1000_d(0).
p1000_d(1).
p1000(L,M) :- findall(X, (p1000_d(X), retract(p1000_d(2)), retract(p1000_d(2))), L), findall(Y, p1000_d(Y), M).
sodp_prog(1000, luv, [L,M], p1000(L,M), [p1000/2]).

:- set_prolog_flag(optimise, false).
p1001_q(1,a).
p1001_q(a,2) :- true.
p1001_q(b,f(a)).
p1001_q(a,1).
p1001(A,f(C)) :- (gcd(2,C) < A, A = f([C,1.5,a])).
p1001(-7r5,A) :- ((A > (2 >> A), fail) *-> (! -> (3 // B) =\= cot(100) ; A = f(c)) ; forall(p1001_q(A,_), (var(C)))).
sodp_prog(1001, random, [X,Y], p1001(X,Y), [p1001_q/2,p1001/2]).

:- set_prolog_flag(optimise, false).
p1002(A,B,C) :- catch((b_getval(p1002_k, A), ( nb_setval(p1002_k, f(B)), fail ; true ), C = 1r3), error(E,_), C = e(E)).
p1002(x,y,z).
sodp_prog(1002, global, [A,B,C], p1002(A,B,C), [p1002/3]).

:- set_prolog_flag(optimise, true).
p1003(A,B,C) :- catch((nb_delete(p1003_k), nb_getval(p1003_k2, B), ( b_setval(p1003_k, f(C)), fail ; true )), error(E,_), C = e(E)).
p1003(x,y,z).
sodp_prog(1003, global, [A,B,C], p1003(A,B,C), [p1003/3]).

:- set_prolog_flag(optimise, false).
p1004_q([x],2).
p1004_q([],123456789012345678901234567890).
?=>((p1004("ab",_,R), p1004_q(X,_)), (!, R = c)).
?=>(p1004(f(a),_,R), (R = X)).
?=>((p1004([H|T],_,R), p1004_q(X,_)), (!, R = c)).
?=>((p1004(b,_,R), (X == a ; X == b)), (R = f(X,Y))).
sodp_prog(1004, qssu, [7,K,R,Z,W], p1004(7,K,R), [p1004_q/2,p1004/3]).

:- set_prolog_flag(optimise, false).
p1005_q(1r3,2) :- true.
p1005_q(1r3,"ab") :- !.
p1005(h(g(A,B),C,g(123456789012345678901234567890,0)),B) :- (((! ; A = B) ; !, (compare(B, A, [A]) -> p1005_q(C,C))), ((p1005_q(1,_) ; !, C = h([A],g(C,1r3),f(C))) ; throw(oops))).
p1005(h([A,A|A],C,[]),g(123456789012345678901234567890,[-9223372036854775808,C,B|C])) :- C = B, p1005_q(B,B).
sodp_prog(1005, random, [X,Y], p1005(X,Y), [p1005_q/2,p1005/2]).

:- set_prolog_flag(optimise, true).
p1006_q([X|_],[]).
p1006_q([X|_],[]).
p1006_q(f(a),2).
p1006_q(f(f(c)),f(b)).
p1006(C,-9223372036854775808) :- A = f(f(f(b))), (p1006_q(B,A) ; p1006_q(C,A)).
p1006(A,f(g([],1.0))) :- (call((compare(B, C, a))), (p1006_q(a,A), fail)).
p1006(1.0,-0.0) :- p1006_q(B,A).
sodp_prog(1006, random, [X,Y], p1006(X,Y), [p1006_q/2,p1006/2]).

:- set_prolog_flag(optimise, false).
p1007_q(b,1r3).
p1007_q([x],123456789012345678901234567890).
p1007_q(2,f(f(c))) :- true.
p1007_q(b,"ab") :- fail.
p1007(g([A,_,0],h(B,c,B)),B) :- ((compound(A), (C - 3) > C), (compare(A, C, [C]), C is max(-(1),100000000000000000000))).
sodp_prog(1007, random, [X,Y], p1007(X,Y), [p1007_q/2,p1007/2]).

:- set_prolog_flag(optimise, false).
p1008_q(f(f(c)),"ab").
p1008_q(f(X),f(f(c))) :- var(X).
p1008_q([X|_],g(a,b)).
p1008_q(g(X,X),Y).
p1008(a,f(B)) :- p1008_q(C,_).
sodp_prog(1008, random, [X,Y], p1008(X,Y), [p1008_q/2,p1008/2]).

:- set_prolog_flag(optimise, true).
p1009_q(f(a),[x]) :- !.
p1009_q(f(f(c)),2).
p1009_q(123456789012345678901234567890,Y).
p1009_q(1.0,[]).
p1009(f(f(X)),g(a,X),0) :- true.
p1009(1r3,a,1) :- p1009_q(a,_).
p1009([a,b|T],f(f(X)),2).
sodp_prog(1009, index, [K,V,I,Z], p1009(K,V,I), [p1009_q/2,p1009/3]).

:- set_prolog_flag(optimise, false).
p1010_q(1r3,_).
p1010_q([X|_],_) :- fail.
p1010_q(f(a),1) :- !.
p1010_t(A,B) :- call((A, B)).
p1010_t(A,B) :- p1010_q(A,B), number_codes(A, "3x").
p1010(X,Y,E,C,L,Z) :- catch(findall(X-Y, p1010_t(X,Y), L), E, true).
sodp_prog(1010, exc, [X,Y,E,C,L,Z], p1010(X,Y,E,C,L,Z), [p1010_q/2,p1010/6,p1010_t/2]).

:- set_prolog_flag(optimise, false).
p1011_q([X|_],f(f(c))) :- nonvar(X).
p1011_q(123456789012345678901234567890,g(a,b)).
p1011_q(1,1).
p1011_q([],2).
p1011(f([A,B]),B) :- throw(ball(C)).
p1011(B,f(_)) :- (call((p1011_q(_,_))), ("a" =< 2.5, p1011_q(A,C))).
sodp_prog(1011, random, [X,Y], p1011(X,Y), [p1011_q/2,p1011/2]).

:- set_prolog_flag(optimise, false).
p1012_e(a,a,4).
p1012_e(b,c,5).
p1012_e(c,a,4).
p1012_e(c,b,3).
p1012_e(c,c,1).
:- table p1012_t/2 as subsumptive.
p1012_t(X,Y) :- p1012_e(X,Y,_).
p1012_t(X,Y) :- p1012_e(X,Z,_), p1012_t(Z,Y).
p1012(L,M) :- findall(x, p1012_t(_,b), L), findall(Y, p1012_t(Y,Y), M0), sort(M0, M).
sodp_prog(1012, tabled, [L,M], p1012(L,M), [p1012_e/3,p1012/2]).

:- set_prolog_flag(optimise, true).
p1013_q(a,1).
p1013_q(g(X,X),123456789012345678901234567890).
p1013_q(g(a,b),1r3) :- true.
p1013_q("ab",2).
p1013(B,f(A)) :- \+ (true).
sodp_prog(1013, random, [X,Y], p1013(X,Y), [p1013_q/2,p1013/2]).

:- set_prolog_flag(optimise, true).
p1014_q([X|_],2).
p1014_q(123456789012345678901234567890,f(b)).
p1014_q(X,a) :- var(X).
p1014(1,B) :- ((true, A = h([f,A,A|B],2,B)) ; !, (C is -5 *-> B @> g(f,f(B)) ; A is B)).
p1014(c,f(h(B,A,b))) :- (((! ; nonvar(C)) ; !, (p1014_q(_,_), nonvar(A))) -> ((B = f(f(b)) -> p1014_q(B,C) ; true) -> findall(C, (callable(A)), C) ; p1014_q(A,B))).
sodp_prog(1014, random, [X,Y], p1014(X,Y), [p1014_q/2,p1014/2]).

:- set_prolog_flag(optimise, true).
p1015_q(b,2) :- fail.
p1015_q(g(a,b),1.0).
p1015_q(2,[]).
p1015_q(f(a),b).
p1015(b,-9223372036854775808) :- p1015_q(A,A).
sodp_prog(1015, random, [X,Y], p1015(X,Y), [p1015_q/2,p1015/2]).

:- set_prolog_flag(optimise, false).
p1016_q(123456789012345678901234567890,c).
p1016_q(f(b),[x]).
p1016(2,B) :- \+ (C < -5).
p1016(g([],f(C)),B) :- ((1 / 0) < B -> p1016_q(1,C) ; compound(C)).
sodp_prog(1016, random, [X,Y], p1016(X,Y), [p1016_q/2,p1016/2]).

:- set_prolog_flag(optimise, false).
p1017_q([x],f(f(c))).
p1017_q(X,Y) :- nonvar(X).
p1017_q(c,1.0).
p1017_t(A,B) :- msort(A, B).
p1017_t(A,B) :- p1017_q(A,B), call(A).
p1017(X,Y,E,C,L,Z) :- catch((p1017_t(X,Y), fail ; X = after), nomatch, true).
sodp_prog(1017, exc, [X,Y,E,C,L,Z], p1017(X,Y,E,C,L,Z), [p1017_q/2,p1017/6,p1017_t/2]).

:- set_prolog_flag(optimise, false).
p1018_q(f(f(c)),[x]) :- fail.
p1018_q(f(X),f(b)).
p1018_q(1,_) :- true.
p1018_t(A,B) :- number_codes(A, "3x").
p1018_t(A,B) :- true, atom_codes(A, B).
p1018(X,Y,E,C,L,Z) :- catch(catch(p1018_t(X,Y), error(E,_), throw(again(x))), again(Z), true).
sodp_prog(1018, exc, [X,Y,E,C,L,Z], p1018(X,Y,E,C,L,Z), [p1018_q/2,p1018/6,p1018_t/2]).

:- set_prolog_flag(optimise, false).
p1019_q(g(a,b),g(a,b)) :- true.
p1019_q(g(a,b),123456789012345678901234567890) :- !.
p1019_q(f(f(c)),f(a)).
p1019(C,C) :- ((p1019_q(_,C), B is ((B * A) div (C - 100))) ; call(p1019_q, A, B)).
sodp_prog(1019, random, [X,Y], p1019(X,Y), [p1019_q/2,p1019/2]).

:- set_prolog_flag(optimise, true).
p1020_q(1,123456789012345678901234567890).
p1020_q(f(a),1r3) :- true.
p1020(f([C,A,A|C]),A) :- B = 2, (string(A), p1020_q(A,B)).
sodp_prog(1020, random, [X,Y], p1020(X,Y), [p1020_q/2,p1020/2]).

:- set_prolog_flag(optimise, true).
p1021(0,A,B,R) :- catch(R is 0, error(E,C), R = caught(E,C)).
p1021(1,A,B,R) :- catch(R is A, error(E,C), R = caught(E,C)).
p1021(2,A,B,R) :- R is 7, R == R, T is R.
sodp_prog(1021, arith, [N,R], p1021(N,-7,2,R), [p1021/4]).

:- set_prolog_flag(optimise, true).
p1022_q("ab",_).
p1022_q(f(f(c)),"ab").
p1022_q(123456789012345678901234567890,[]).
p1022(C,h(C,[-0.0],h(C,A,""))) :- (((!, p1022_q(A,_)), (! ; !, nonvar(A))) -> ((true, fail), (p1022_q(C,C), p1022_q(1,_)))).
p1022(C,[A]) :- C = [C,f(A),[h(b,A,-0.0)]|B], (call(((compare(C, B, g(A,B)) *-> ! ; compare(B, B, c)))), ((fail -> A @< 'A b'), (p1022_q(B,B) -> C = g([B],C) ; true))).
p1022(C,C) :- findall(A, (((B == 123456789012345678901234567890, is_list(C)) ; !, p1022_q(A,_))), C).
sodp_prog(1022, random, [X,Y], p1022(X,Y), [p1022_q/2,p1022/2]).

:- set_prolog_flag(optimise, true).
p1023(A,B,C) :- catch((nb_current(p1023_k, A), nb_getval(p1023_k2, B), C = -9223372036854775808, b_getval(p1023_k2, A)), error(E,_), C = e(E)).
p1023(x,y,z).
sodp_prog(1023, global, [A,B,C], p1023(A,B,C), [p1023/3]).

:- set_prolog_flag(optimise, true).
p1024_q("ab",_).
p1024_q(1r3,f(a)).
p1024_q(f(X),1.0) :- fail.
p1024_t(A,B) :- p1024_q(A,B).
p1024_t(A,B) :- A = 1, A = f(B), throw(A).
p1024(X,Y,E,C,L,Z) :- catch(catch(p1024_t(X,Y), error(E, context(C,_)), throw(again(x))), again(Z), true).
sodp_prog(1024, exc, [X,Y,E,C,L,Z], p1024(X,Y,E,C,L,Z), [p1024_q/2,p1024/6,p1024_t/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1025_d/1.
p1025_d(0).
p1025_d(1).
p1025_d(2).
p1025_w(0) :- !.
p1025_w(N) :- ( p1025_d(_), true, fail ; true ), M is N - 1, p1025_w(M).
p1025(L,M) :- p1025_w(2), findall(Y, p1025_d(Y), L), M = x.
sodp_prog(1025, luv, [L,M], p1025(L,M), [p1025/2]).

:- set_prolog_flag(optimise, true).
p1026_q(a,a).
p1026_q(c,1r3) :- !.
p1026([],K,R), atom(X) => throw(ball(X)).
p1026([H|T],Z,R), X > 0 => !, R = c.
p1026(_,K,R), X > 0 => throw(ball(X)).
p1026(1.0,Z,R) => p1026_q(X,R).
sodp_prog(1026, ssu, [g(1,2),K,R,Z,W], p1026(g(1,2),K,R), [p1026_q/2,p1026/3]).

:- set_prolog_flag(optimise, false).
p1027_q(g(X,X),1.0).
p1027_q(X,f(a)) :- var(X).
p1027(g(X,Y),a,R), (X == a ; X == b) => fail.
p1027(_,K,R), ! => true.
sodp_prog(1027, ssu, [[1,2],K,R,Z,W], p1027([1,2],K,R), [p1027_q/2,p1027/3]).

:- set_prolog_flag(optimise, false).
p1028_q(g(a,b),_).
p1028_q(f(f(c)),1.0).
p1028_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, external_exception(Ex), throw(from_cleanup)), fail.
p1028_i(last,_,_,_,_).
p1028(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1028_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1028, cleanup, [X,S,C,Ex,Z,L,B], p1028(X,S,C,Ex,Z,L,B), [p1028_q/2,p1028/7,p1028_i/5]).

:- set_prolog_flag(optimise, false).
p1029_q(g(a,b),1.0).
p1029_q(1r3,[x]).
p1029_q(2,f(b)) :- !.
p1029_q(a,1r3) :- fail.
p1029_q(c,[x]).
p1029([H|T],f(f(X)),0) :- true.
p1029(a,f(a),1) :- !.
p1029(1,a,2).
sodp_prog(1029, index, [K,V,I,Z], p1029(h(Z,b,d),1,I), [p1029_q/2,p1029/3]).

:- set_prolog_flag(optimise, true).
p1030_q(b,g(a,b)).
p1030_q(b,2).
p1030(f(X),_,R) => throw(ball(X)).
p1030(f(X),_,R), X = Y => throw(ball(X)).
p1030([H|T],a,R), (X == a ; X == b) => throw(ball(X)).
sodp_prog(1030, ssu, [g(1,2),K,R,Z,W], p1030(g(1,2),K,R), [p1030_q/2,p1030/3]).

:- set_prolog_flag(optimise, false).
p1031_q(1.0,a) :- true.
p1031_q(X,1) :- nonvar(X).
p1031_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, exception(Ex), true), X == 1.
p1031_i(last,_,_,_,_).
p1031(X,S,C,Ex,Z,L,B) :- catch((p1031_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(1031, cleanup, [X,S,C,Ex,Z,L,B], p1031(X,S,C,Ex,Z,L,B), [p1031_q/2,p1031/7,p1031_i/5]).

:- set_prolog_flag(optimise, false).
p1032_e(a,a,2).
p1032_e(a,b,2).
p1032_e(b,a,3).
p1032_e(b,b,5).
:- table p1032_t(+,+,last).
p1032_t(X,Y,D) :- p1032_e(X,Y,D).
p1032(L) :- findall(X-Y-D, p1032_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1032, tabled, [L], p1032(L), [p1032_e/3,p1032/1]).

:- set_prolog_flag(optimise, false).
p1033_q(X,Y) :- nonvar(X).
p1033_q([x],_).
p1033(f(X),_,R) => R = yes.
p1033(X,Z,R), X \== Y => throw(ball(X)).
sodp_prog(1033, ssu, [[],K,R,Z,W], p1033([],K,R), [p1033_q/2,p1033/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p1034_d/1.
p1034_d(0).
p1034_d(1).
p1034_d(2).
p1034_d(3).
p1034(X,M) :- p1034_d(X), ignore(retract(p1034_d(3))), findall(Y, p1034_d(Y), M).
sodp_prog(1034, luv, [L,M], p1034(L,M), [p1034/2]).

:- set_prolog_flag(optimise, true).
p1035_q(f(f(c)),a) :- true.
p1035_q(2,"ab").
p1035(h([A,1.5,A],2,-7r5),B) :- (true ; B is C).
p1035(C,B) :- ((p1035_q(C,A), B @> g(A,B)) -> catch((B = b), ball(E), (p1035_q(f(a),A))) ; (true -> ! ; A = h(A,g(c,_),f(1.5)))).
sodp_prog(1035, random, [X,Y], p1035(X,Y), [p1035_q/2,p1035/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1036_d/1.
p1036_d(0).
p1036_d(1).
p1036(X,M) :- p1036_d(X), abolish(p1036_d/1), findall(Y, p1036_d(Y), M).
sodp_prog(1036, luv, [L,M], p1036(L,M), [p1036/2]).

:- set_prolog_flag(optimise, false).
p1037_q(123456789012345678901234567890,123456789012345678901234567890).
p1037_q(1.0,1.0).
p1037(C,C) :- C = f(a), ((catch((gcd(1,A) =:= 100), _, (p1037_q(a,A))), (p1037_q(C,A) -> ! ; true)), call(((!, B = g("ab",-1))))).
p1037(C,A) :- catch(((call((fail ; !, p1037_q(B,C))), findall(A, (A is (B ** 3)), C))), _, ((findall(C, (C \=@= C), A) ; !, (p1037_q(f(a),C) ; p1037_q(f(a),B))))).
sodp_prog(1037, random, [X,Y], p1037(X,Y), [p1037_q/2,p1037/2]).

:- set_prolog_flag(optimise, true).
p1038_q(c,1r3).
p1038_q(f(X),f(b)).
p1038(A,B) :- ((call((p1038_q(f(a),A))) ; (C = 2 ; !, B @> g([C|A],g(C,C)))) -> call(((A @< -7r5, compare(C, A, g(B,[])))))).
sodp_prog(1038, random, [X,Y], p1038(X,Y), [p1038_q/2,p1038/2]).

:- set_prolog_flag(optimise, false).
p1039_q(f(b),_).
p1039_q(1r3,Y).
p1039("ab",_,R), (X == a ; X == b) => R = H-T.
p1039("ab",K,R), integer(X) => throw(ball(X)).
p1039(_,K,R) => !, R = c.
sodp_prog(1039, ssu, [1,K,R,Z,W], p1039(1,K,R), [p1039_q/2,p1039/3]).

:- set_prolog_flag(optimise, true).
p1040(0,A,B,R) :- ( R is (B - (B div (1 div -5))) -> true ; R = no ).
p1040(1,A,B,R) :- ((A - B) >> (7 >> A)) =< ((-5 / "a") div (1 /\ 1)), R is 0.
p1040(2,A,B,R) :- ( R is succ_x(nan) -> true ; R = no ).
sodp_prog(1040, arith, [N,R], p1040(N,a,-1,R), [p1040/4]).

:- set_prolog_flag(optimise, true).
p1041_q(_,f(f(c))).
p1041_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), _, nb_setval(p1041_v, done)), throw(after).
p1041_i(last,_,_,_,_).
p1041(X,S,C,Ex,Z,L,B) :- catch((p1041_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1041, cleanup, [X,S,C,Ex,Z,L,B], p1041(X,S,C,Ex,Z,L,B), [p1041_q/2,p1041/7,p1041_i/5]).

:- set_prolog_flag(optimise, false).
p1042_q(f(f(c)),b).
p1042_q(f(f(c)),b).
p1042_q(f(a),"ab").
p1042_q(1r3,1).
p1042(g([1,B],B),C) :- call(;, p1042_q(C,_), true).
p1042(A,h(f(B),h(A,[],B),1.5)) :- ((integer(C) -> compare(A, B, g(f,B)) ; float(B)) *-> (p1042_q(f(a),B), is_list(B)) ; (B @< C, p1042_q(B,C))).
sodp_prog(1042, random, [X,Y], p1042(X,Y), [p1042_q/2,p1042/2]).

:- set_prolog_flag(optimise, true).
p1043_q([X|_],a).
p1043_q(X,_) :- var(X).
p1043_q(g(X,X),1.0).
p1043_q([x],123456789012345678901234567890).
p1043(C,f([A,B])) :- B = [g(g(C,B),g(C,A)),g(f(B),h(A,-9223372036854775808,'A b'))], (throw(oops), call(((p1043_q(1,C), (C + 2) =\= 0)))).
sodp_prog(1043, random, [X,Y], p1043(X,Y), [p1043_q/2,p1043/2]).

:- set_prolog_flag(optimise, false).
p1044_e(b,c,5).
p1044_e(d,b,5).
:- table p1044_t/2.
p1044_t(X,Y) :- p1044_e(X,Y,_).
p1044_t(X,Y) :- p1044_e(X,Z,_), p1044_t(Z,Y).
p1044(L) :- findall(X-Y, (p1044_t(X,Y)), L0), sort(L0, L).
p1044_c(X,Y) :- p1044_t(a,a).
sodp_prog(1044, tabled, [L,M], (p1044(L), findall(X-Y, p1044_c(X,Y), M0), sort(M0,M)), [p1044_e/3,p1044/1]).

:- set_prolog_flag(optimise, false).
p1045_q(1r3,f(b)).
p1045_q(c,f(a)).
p1045_q(a,c) :- fail.
p1045_q(f(b),Y) :- true.
p1045(C,g(A,g(17,c))) :- (((p1045_q(f(a),A) ; (2.5 - 2.5) =\= abs(100)), call((p1045_q(1,B)))) ; throw(ball(_))).
p1045(A,A) :- p1045_q(A,_).
sodp_prog(1045, random, [X,Y], p1045(X,Y), [p1045_q/2,p1045/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1046_d/1.
p1046_d(0).
p1046_w(0) :- !.
p1046_w(N) :- ( p1046_d(_), true, fail ; true ), M is N - 1, p1046_w(M).
p1046(L,M) :- p1046_w(2), findall(Y, p1046_d(Y), L), M = x.
sodp_prog(1046, luv, [L,M], p1046(L,M), [p1046/2]).

:- set_prolog_flag(optimise, false).
p1047_e(b,a,4).
p1047_e(b,b,2).
:- table p1047_t(+,+,+).
p1047_t(X,Y,D) :- p1047_e(X,Y,D).
p1047(L) :- findall(X-Y-D, p1047_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1047, tabled, [L], p1047(L), [p1047_e/3,p1047/1]).

:- set_prolog_flag(optimise, true).
p1048_q([x],123456789012345678901234567890).
p1048_q([x],g(a,b)).
p1048_q(1.0,a).
p1048_q(g(X,X),2) :- fail.
p1048(h(a,b,c),f(a),0).
p1048(X,f(a),1).
sodp_prog(1048, index, [K,V,I,Z], p1048(K,V,I), [p1048_q/2,p1048/3]).

:- set_prolog_flag(optimise, true).
p1049_q(2,Y).
p1049_q(X,1) :- var(X).
p1049_q([X|_],g(a,b)).
p1049(f([C]),A) :- (p1049_q(A,_), !).
p1049(A,B) :- B = h(-7r5,B,f(f(A))), ((call((true)) ; !, catch((!), E, (p1049_q(1,C)))), (throw(ball(A)), (p1049_q(a,C), true))).
p1049([f(""),f(B),f(17)],B) :- (p1049_q(B,_) *-> compare(C, A, h(A,_,C)) ; !).
sodp_prog(1049, random, [X,Y], p1049(X,Y), [p1049_q/2,p1049/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1050_d/1.
p1050_d(0).
p1050_d(1).
p1050(L,M) :- findall(R-X, (clause(p1050_d(X), true, R0), assertz(p1050_d(9)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p1050_d(Y), M).
sodp_prog(1050, luv, [L,M], p1050(L,M), [p1050/2]).

:- set_prolog_flag(optimise, true).
p1051_q(c,123456789012345678901234567890).
p1051_q(f(X),1.0).
p1051(h(f(-7r5),f(A),C),B) :- (((is_list(A), fail), (p1051_q(B,_) -> p1051_q(f(a),C) ; C = A)), (\+ (compare(B, B, h(C,A,C))) ; p1051_q(A,C))).
p1051(C,g(C,[B|B])) :- A = g(_,g(g([],C),f(f))), call(',', p1051_q(C,_), !).
p1051(B,B) :- ((p1051_q(B,B), (A = f(A) ; string(A))) -> call((p1051_q(C,C))) ; ((true, true) -> catch((!), _, (A = g(h(1,'A b',C),h(B,C,B)))))).
sodp_prog(1051, random, [X,Y], p1051(X,Y), [p1051_q/2,p1051/2]).

:- set_prolog_flag(optimise, true).
p1052_q(_,2) :- !.
p1052_q(1r3,1r3).
p1052([f(B),f(A),g(C,_)],C) :- ((! *-> p1052_q(a,A) ; B == 123456789012345678901234567890) -> catch((C = a), _, (true)) ; (A = h(A,[-9223372036854775808,A],h(A,A,B)) -> true ; A = h(g(-1,1r3),0,g(B,0)))).
sodp_prog(1052, random, [X,Y], p1052(X,Y), [p1052_q/2,p1052/2]).

:- set_prolog_flag(optimise, true).
p1053_q(f(b),c) :- fail.
p1053_q(2,1.0).
p1053([B,B],A) :- (p1053_q(f(a),A) -> C \== f(b) ; (C ^ 2) >= 1).
sodp_prog(1053, random, [X,Y], p1053(X,Y), [p1053_q/2,p1053/2]).

:- set_prolog_flag(optimise, false).
p1054_q(1r3,c).
p1054_q(123456789012345678901234567890,2).
p1054([],a,R) => fail.
p1054(_,Z,R), X > 0 => fail.
sodp_prog(1054, ssu, [7,K,R,Z,W], p1054(7,K,R), [p1054_q/2,p1054/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p1055_d/1.
p1055_d(0).
p1055_d(1).
p1055_d(2).
p1055_w(0) :- !.
p1055_w(N) :- ( p1055_d(_), retract(p1055_d(1)), fail ; true ), M is N - 1, p1055_w(M).
p1055(L,M) :- p1055_w(2), findall(Y, p1055_d(Y), L), M = x.
sodp_prog(1055, luv, [L,M], p1055(L,M), [p1055/2]).

:- set_prolog_flag(optimise, true).
p1056_q(2,1).
p1056_q(a,c).
p1056_q(X,Y) :- var(X).
p1056_q(_,c).
p1056(A,f([A])) :- call(->, p1056_q(C,_), true).
p1056(C,[C,h(-1,2,B),C|C]) :- ((p1056_q(B,C) -> ! ; compound(C)), (p1056_q(B,B) ; p1056_q(a,_))).
sodp_prog(1056, random, [X,Y], p1056(X,Y), [p1056_q/2,p1056/2]).

:- set_prolog_flag(optimise, false).
p1057_q(123456789012345678901234567890,f(b)).
p1057_q(b,[]) :- true.
p1057(C,_) :- (call((!)), (A \=@= "ab", p1057_q(C,C))).
p1057(C,-9223372036854775808) :- p1057_q(A,C).
sodp_prog(1057, random, [X,Y], p1057(X,Y), [p1057_q/2,p1057/2]).

:- set_prolog_flag(optimise, true).
p1058(A,B,C) :- catch((nb_setval(p1058_k2, f), b_getval(p1058_k2, B), ( nb_setval(p1058_k, f(C)), fail ; true )), error(E,_), C = e(E)).
p1058(x,y,z).
sodp_prog(1058, global, [A,B,C], p1058(A,B,C), [p1058/3]).

:- set_prolog_flag(optimise, false).
p1059_q(b,c).
p1059_q(f(b),a).
p1059_q(f(b),2).
p1059_q(2,c).
p1059(_,B) :- B = B, p1059_q(B,A).
p1059(B,f(f(B))) :- call(->, p1059_q(A,_), true).
p1059(A,g('A b',g(C,C))) :- p1059_q(C,C).
sodp_prog(1059, random, [X,Y], p1059(X,Y), [p1059_q/2,p1059/2]).

:- set_prolog_flag(optimise, true).
p1060_q(X,1.0) :- nonvar(X).
p1060_q([x],f(f(c))) :- true.
p1060_q(X,f(a)) :- var(X).
p1060(2,17) :- catch(((\+ (string(C)) ; !, (p1060_q(a,A), A = C))), ball(E), (p1060_q(A,B))).
p1060(h(h(B,C,A),B,[123456789012345678901234567890,0,""]),A) :- B = A, catch(((catch((p1060_q(A,C)), E, (p1060_q(f(a),_))) *-> (B is ((B xor -5) // float(0)), is_list(B)) ; (atomic(C), A is float(7)))), _, (catch((p1060_q(B,B)), ball(E), ((is_list(C) *-> true ; p1060_q(B,_)))))).
p1060(A,B) :- C = "", (\+ (\+ ((C + B) =:= 2)) ; call(((B \= A *-> rational(C) ; A is (abs(2.5) + 2))))).
sodp_prog(1060, random, [X,Y], p1060(X,Y), [p1060_q/2,p1060/2]).

:- set_prolog_flag(optimise, true).
p1061_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1061_w(_) :- throw(end).
p1061_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1061_h(K, O) ; Out = [B|O], p1061_h(K, O) ).
p1061(O,Os,E,B) :- p1061_h(p1061_w([]), O).
sodp_prog(1061, shift, [O,Os,E,B], p1061(O,Os,E,B), [p1061/4,p1061_w/1,p1061_h/2]).

:- set_prolog_flag(optimise, false).
p1062_q([X|_],a).
p1062_q(123456789012345678901234567890,"ab").
?=>((p1062(a,Z,R), X == a), (!, R = c)).
?=>((p1062(X,_,R), X > 0), (throw(ball(X)))).
sodp_prog(1062, qssu, [a,K,R,Z,W], p1062(a,K,R), [p1062_q/2,p1062/3]).

:- set_prolog_flag(optimise, true).
p1063_q(b,a).
p1063_q(f(b),123456789012345678901234567890).
p1063_q(g(a,b),123456789012345678901234567890).
p1063_q(f(b),[]).
p1063_q("ab",g(a,b)).
p1063_q(g(X,X),1.0).
p1063([a],f(f(X)),0) :- p1063_q(a,_).
p1063(f(b),123456789012345678901234567890,1).
sodp_prog(1063, index, [K,V,I,Z], p1063(K,[],I), [p1063_q/2,p1063/3]).

:- set_prolog_flag(optimise, false).
p1064_t(X,Y) :- f(X,Y) = f(g(Y),1).
p1064(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, error), ( catch(p1064_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(1064, flags, [R,E], p1064(R,E), [p1064/2,p1064_t/2]).

:- set_prolog_flag(optimise, true).
p1065(0,A,B,R) :- R is B.
p1065(1,A,B,R) :- C = (A * 3), D is C + 1, R is min(((3 << 2) rem B),A), R2 = D.
p1065(2,A,B,R) :- ( R is gcd((1 xor msb(100)),gcd((1 * 1),(B mod 0))) -> true ; R = no ).
sodp_prog(1065, arith, [N,R], p1065(N,_,0,R), [p1065/4]).

:- set_prolog_flag(optimise, false).
p1066_q(X,1) :- nonvar(X).
p1066_q(a,Y) :- true.
p1066(f(a),_,R), X = Y => R = yes.
p1066("ab",Z,R), (X == a ; X == b) => throw(ball(X)).
p1066(g(X,Y),a,R) => R = H-T.
p1066(g(X,X),K,R), (X == a ; X == b) => throw(ball(X)).
sodp_prog(1066, ssu, [7,K,R,Z,W], p1066(7,K,R), [p1066_q/2,p1066/3]).

:- set_prolog_flag(optimise, true).
p1067(0,A,B,R) :- catch(R is ((B /\ (B xor A)) rem (B << 2)), error(E,C), R = caught(E,C)).
p1067(1,A,B,R) :- C = sqrt(B), D is C + 1, R is B, R2 = D.
p1067(2,A,B,R) :- R is 2.5.
p1067(3,A,B,R) :- 0 < A, R is ((100 / B) // (0 xor (1 /\ 3))).
sodp_prog(1067, arith, [N,R], p1067(N,3,0.0,R), [p1067/4]).

:- set_prolog_flag(optimise, false).
p1068_q(g(X,X),g(a,b)) :- fail.
p1068_q([],[x]).
p1068_q(a,1.0).
p1068_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), exception(Ex), writeq_x = writeq_x), X > 1.
p1068_i(last,_,_,_,_).
p1068(X,S,C,Ex,Z,L,B) :- catch(once(p1068_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1068, cleanup, [X,S,C,Ex,Z,L,B], p1068(X,S,C,Ex,Z,L,B), [p1068_q/2,p1068/7,p1068_i/5]).

:- set_prolog_flag(optimise, true).
p1069_q(123456789012345678901234567890,a).
p1069_q(1,g(a,b)).
p1069_q(X,1) :- var(X).
p1069_q(1,1.0).
p1069([h(0,B,1)],123456789012345678901234567890) :- call(((p1069_q(B,B), (p1069_q(C,_), !)))).
p1069(h(['A b',B],C,g(B,c)),C) :- C = 1, ((\+ (C = -7r5) -> findall(A, (2 =\= (0 /\ 100)), A) ; (A = g(-0.0,A) ; A = _)), call(((C =< integer(inf) *-> p1069_q(_,_) ; B is 7)))).
p1069(A,g(-9223372036854775808,C)) :- findall(A, (call((C = 17))), B).
sodp_prog(1069, random, [X,Y], p1069(X,Y), [p1069_q/2,p1069/2]).

:- set_prolog_flag(optimise, true).
p1070_q(g(a,b),"ab").
p1070_q(_,1) :- true.
p1070_q(b,f(b)).
p1070(C,A) :- B = g(b,'A b'), (p1070_q(f(a),C) ; !).
p1070(g(g(-0.0,A),h(B,1r3,A)),[1.0,g(0,-9223372036854775808)]) :- p1070_q(A,B).
sodp_prog(1070, random, [X,Y], p1070(X,Y), [p1070_q/2,p1070/2]).

:- set_prolog_flag(optimise, true).
p1071_q(X,_) :- nonvar(X).
p1071_q([],2).
p1071([],K,R), atom(X) => !, R = c.
p1071(f(a),a,R), X \== Y => R = yes.
sodp_prog(1071, ssu, [g(1,2),K,R,Z,W], p1071(g(1,2),K,R), [p1071_q/2,p1071/3]).

:- set_prolog_flag(optimise, true).
p1072_q(123456789012345678901234567890,b) :- true.
p1072_q(g(a,b),_).
p1072_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, !, fail), throw(after).
p1072_i(last,_,_,_,_).
p1072(X,S,C,Ex,Z,L,B) :- catch(p1072_i(X,S,C,Ex,Z), B, true).
sodp_prog(1072, cleanup, [X,S,C,Ex,Z,L,B], p1072(X,S,C,Ex,Z,L,B), [p1072_q/2,p1072/7,p1072_i/5]).

:- set_prolog_flag(optimise, true).
p1073_q(2,2).
p1073_q([X|_],f(b)).
p1073_q(X,[]) :- var(X).
p1073_q(f(f(c)),g(a,b)).
p1073(B,A) :- findall(A, ((p1073_q(C,A) -> (p1073_q(1,_) -> p1073_q(a,B) ; float(A)) ; (integer(0) > A -> p1073_q(_,_) ; A = h(B,g(f,A),A)))), B).
p1073(f(g(1.5,B)),f(C)) :- \+ ((p1073_q(A,B) -> B is gcd(C,0))).
sodp_prog(1073, random, [X,Y], p1073(X,Y), [p1073_q/2,p1073/2]).

:- set_prolog_flag(optimise, false).
p1074_e(a,b,1).
p1074_e(b,c,1).
p1074_e(c,c,3).
:- table p1074_t/1, p1074_u/1.
p1074_t(X) :- p1074_e(X,Y,_), tnot(p1074_t(Y)).
p1074_u(a) :- tnot(p1074_u(b)).
p1074_u(b) :- tnot(p1074_u(a)).
p1074_u(c) :- tnot(p1074_u(a)).
p1074(X,T) :- member(X,[a,b,c,d]), call_delays(p1074_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1074, tabled, [X,T], p1074(X,T), [p1074_e/3,p1074/2]).

:- set_prolog_flag(optimise, false).
p1075_q(1,c).
p1075_q(g(X,X),[]).
p1075_q(1,f(f(c))).
p1075_t(A,B) :- B is 1/0.
p1075_t(A,B) :- A = 1, call(A).
p1075(X,Y,E,C,L,Z) :- catch(\+ p1075_t(X,Y), E, true).
sodp_prog(1075, exc, [X,Y,E,C,L,Z], p1075(X,Y,E,C,L,Z), [p1075_q/2,p1075/6,p1075_t/2]).

:- set_prolog_flag(optimise, true).
p1076_q([x],g(a,b)).
p1076_q(2,1.0).
p1076(B,f(h(C,B,B))) :- ((p1076_q(C,A), (! ; !)), ((p1076_q(C,B), fail), (B = f(A) *-> p1076_q(B,_) ; C = C))).
p1076(C,f(f(C))) :- ((throw(ball(_)), (p1076_q(A,A) -> true ; C @=< g(h(C,C,C),-7r5))) ; !, (throw(ball(C)) ; !, (B = 'A b' -> compare(B, C, h(C,B,B)) ; !))).
p1076(f(f(1.0)),"ab") :- findall(A, ((p1076_q(C,A), (compare(C, B, h(B,"",C)) -> A \= g("ab",A) ; p1076_q(f(a),_)))), C).
sodp_prog(1076, random, [X,Y], p1076(X,Y), [p1076_q/2,p1076/2]).

:- set_prolog_flag(optimise, false).
p1077_q(f(X),f(a)).
p1077_q(f(b),1r3).
p1077_q(f(f(c)),_).
p1077(C,123456789012345678901234567890) :- C = g([f],f(f(A))), ((B = C ; B is (min(-5,1) ^ 0)) ; !, ((B ** 0) >= "a" ; C is B)).
p1077('A b',-1) :- A = 1r3, ((-(3) < min(0,C), p1077_q(C,A)) -> (p1077_q(_,B) ; p1077_q(C,A)) ; (C = 1r3 ; p1077_q(1,B))).
p1077(h(g("ab",-0.0),g(C,C),A),C) :- throw(ball(_)).
sodp_prog(1077, random, [X,Y], p1077(X,Y), [p1077_q/2,p1077/2]).

:- set_prolog_flag(optimise, false).
p1078_q(123456789012345678901234567890,f(a)).
p1078_q(X,g(a,b)) :- nonvar(X).
p1078(-7r5,"") :- A = 123456789012345678901234567890, call(((fail, p1078_q(C,C)))).
p1078(A,C) :- throw(B).
sodp_prog(1078, random, [X,Y], p1078(X,Y), [p1078_q/2,p1078/2]).

:- set_prolog_flag(optimise, true).
p1079_q(X,c) :- nonvar(X).
p1079_q(f(X),1.0).
p1079_q(f(a),1.0).
p1079_q(X,[]) :- nonvar(X).
p1079(A,A) :- B = [[B]], catch((compare(A, A, A)), _, (A = f(1r3))).
sodp_prog(1079, random, [X,Y], p1079(X,Y), [p1079_q/2,p1079/2]).

:- set_prolog_flag(optimise, false).
p1080_q(1,c).
p1080_q(a,1).
p1080(_,K,R), nonvar(X) => true.
p1080([],a,R), nonvar(X) => fail.
p1080(_,_,R) => (R = 1 ; R = 2).
p1080(b,a,R), nonvar(X) => fail.
sodp_prog(1080, ssu, [Z,K,R,Z,W], p1080(Z,K,R), [p1080_q/2,p1080/3]).

:- set_prolog_flag(optimise, false).
p1081(X,Y,g(C,1r3)) :- X = B, Y = f([-7r5,C]), A = f(C).
p1081(X,Y,[B,B,g(f(A),0)]) :- Y = h(f,1.5,[A]), X = -9223372036854775808, A = f(123456789012345678901234567890).
p1081(X,Y,B) :- X = g("ab",f(1.5)).
sodp_prog(1081, head, [X,[123456789012345678901234567890,f(-1),_],Z,U,W], p1081(X,[123456789012345678901234567890,f(-1),_],Z), [p1081/3]).

:- set_prolog_flag(optimise, true).
p1082(0,A,B,R) :- C = (A xor 2), D is C + 1, R is 9223372036854775807, R2 = D.
p1082(1,A,B,R) :- (min(A,B) mod 1) =:= -5, R is (2 * sign(7)).
p1082(2,A,B,R) :- catch(R is -5, error(E,C), R = caught(E,C)).
p1082(3,A,B,R) :- 0 =< B, R is 2.5.
sodp_prog(1082, arith, [N,R], p1082(N,1r3,5,R), [p1082/4]).

:- set_prolog_flag(optimise, true).
p1083(0,A,B,R) :- (2.5 mod (inf ** 2)) =:= ((-5 << 2) - B), R is (9223372036854775807 /\ ((A >> 2.5) mod (3 div 7))).
p1083(1,A,B,R) :- ( R is (2 ** 1) -> true ; R = no ).
sodp_prog(1083, arith, [N,R], p1083(N,1r3,0.0,R), [p1083/4]).

:- set_prolog_flag(optimise, true).
p1084_q(X,_) :- var(X).
p1084_q(a,1r3).
p1084(B,C) :- (p1084_q(f(a),C) -> p1084_q(A,B) ; C = [A,h(-7r5,B,A),[B]]).
sodp_prog(1084, random, [X,Y], p1084(X,Y), [p1084_q/2,p1084/2]).

:- set_prolog_flag(optimise, true).
p1085_q(f(X),1.0).
p1085_q(X,Y) :- var(X).
p1085_q(b,123456789012345678901234567890).
p1085_q([X|_],[x]) :- nonvar(X).
p1085(f(a),f(a),0) :- p1085_q(a,_).
p1085(1,f(f(X)),1) :- true.
p1085("ab",X,2).
p1085(f(b),[H|T],3).
p1085(f(X),X,4).
sodp_prog(1085, index, [K,V,I,Z], p1085(b,"ab",I), [p1085_q/2,p1085/3]).

:- set_prolog_flag(optimise, true).
p1086_e(a,a,4).
p1086_e(b,a,5).
:- table p1086_t(+,+,last).
p1086_t(X,Y,D) :- p1086_e(X,Y,D).
p1086(L) :- findall(X-Y-D, p1086_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1086, tabled, [L], p1086(L), [p1086_e/3,p1086/1]).

:- set_prolog_flag(optimise, true).
:- dynamic p1087_d/1.
p1087_d(0).
p1087_d(1).
p1087_d(2).
p1087_d(3).
p1087(X,M) :- p1087_d(X), assertz(p1087_d(9)), findall(Y, p1087_d(Y), M).
sodp_prog(1087, luv, [L,M], p1087(L,M), [p1087/2]).

:- set_prolog_flag(optimise, false).
p1088_q(f(f(c)),[]).
p1088_q(123456789012345678901234567890,Y).
p1088(X,_,R), p1088_q(X,_) => !, R = c.
p1088(X,K,R), atom(X) => fail.
p1088("ab",K,R), ! => p1088_q(X,R).
sodp_prog(1088, ssu, [f(a),K,R,Z,W], p1088(f(a),K,R), [p1088_q/2,p1088/3]).

:- set_prolog_flag(optimise, true).
p1089_e(a,a,3).
p1089_e(a,b,4).
p1089_e(a,d,2).
p1089_e(c,a,2).
p1089_e(c,b,1).
:- table p1089_t/2 as subsumptive.
p1089_t(X,Y) :- p1089_e(X,Y,_).
p1089_t(X,Y) :- p1089_e(X,Z,_), p1089_t(Z,Y).
p1089(L,M) :- findall(x, p1089_t(_,b), L), findall(Y, p1089_t(a,Y), M0), sort(M0, M).
sodp_prog(1089, tabled, [L,M], p1089(L,M), [p1089_e/3,p1089/2]).

:- set_prolog_flag(optimise, false).
p1090_e(a,b,4).
p1090_e(b,a,4).
p1090_e(b,b,4).
:- table p1090_t/2.
p1090_t(X,X) :- p1090_e(X,_,_).
p1090_t(X,Y) :- p1090_e(X,Z,_), p1090_t(Z,Y).
p1090(L) :- findall(X-Y, (p1090_t(X,Y)), L0), sort(L0, L).
p1090_c(X,Y) :- p1090_t(X,Y).
sodp_prog(1090, tabled, [L,M], (p1090(L), findall(X-Y, p1090_c(X,Y), M0), sort(M0,M)), [p1090_e/3,p1090/1]).

:- set_prolog_flag(optimise, false).
p1091_q(_,Y).
p1091_q(c,1.0).
p1091_q(1.0,_) :- fail.
p1091_q(_,Y).
p1091_q(1r3,1.0) :- !.
p1091_q(1.0,b) :- !.
p1091(h(_,_,d),1.0,0).
p1091(f(X),f(a),1).
p1091(1,[a],2) :- p1091_q(a,_).
p1091(f(f(X)),1r3,3).
p1091(f(a),a,4) :- p1091_q(a,_).
sodp_prog(1091, index, [K,V,I,Z], p1091(1r3,c,I), [p1091_q/2,p1091/3]).

:- set_prolog_flag(optimise, true).
p1092_q(1r3,f(b)).
p1092_q(a,1.0).
p1092_q([x],g(a,b)).
p1092_t(A,B) :- atom_length(A, B).
p1092_t(A,B) :- A = 1, undefined_p1092_x.
p1092(X,Y,E,C,L,Z) :- catch(\+ p1092_t(X,Y), E, true).
sodp_prog(1092, exc, [X,Y,E,C,L,Z], p1092(X,Y,E,C,L,Z), [p1092_q/2,p1092/6,p1092_t/2]).

:- set_prolog_flag(optimise, true).
p1093_q(2,1r3) :- !.
p1093_q(f(f(c)),a).
p1093(f(X),Z,R), p1093_q(X,_) => R = yes.
p1093(g(X,X),Z,R), nonvar(X) => !, R = c.
p1093(a,K,R), integer(X) => fail.
p1093(_,a,R), integer(X) => fail.
sodp_prog(1093, ssu, [7,K,R,Z,W], p1093(7,K,R), [p1093_q/2,p1093/3]).

:- set_prolog_flag(optimise, true).
p1094_q(g(a,b),2).
p1094_q(f(f(c)),1).
p1094(C,A) :- C = A, call((p1094_q(C,C))).
p1094(A,A) :- p1094_q(B,B).
p1094(C,-7r5) :- (findall(B, ((compare(A, C, 'A b'), p1094_q(a,A))), L), throw(ball(B))).
sodp_prog(1094, random, [X,Y], p1094(X,Y), [p1094_q/2,p1094/2]).

:- set_prolog_flag(optimise, true).
p1095_q("ab",f(f(c))).
p1095_q([],[]).
p1095_q([],123456789012345678901234567890) :- !.
p1095(C,h(h(A,c,B),1.0,1.5)) :- C = C, (p1095_q(A,A) ; ((p1095_q(a,_) ; !), (true, integer(C)))).
p1095(C,f("ab")) :- \+ ((catch((p1095_q(B,A)), E, (!)), (fail, max(2,A) =:= min(A,C)))).
p1095(C,A) :- B = f(f(B)), ((p1095_q(A,A), once((true))), (p1095_q(A,A) -> (p1095_q(a,C), compare(C, B, f(B))) ; throw(oops))).
sodp_prog(1095, random, [X,Y], p1095(X,Y), [p1095_q/2,p1095/2]).

:- set_prolog_flag(optimise, false).
p1096_q(f(f(c)),a).
p1096_q(1.0,"ab").
p1096(A,[f(b)]) :- C = g(h(-7r5,1r3,g(123456789012345678901234567890,C)),g([A,'A b',B],b)), ((\+ (p1096_q(A,A)), (p1096_q(C,A) *-> (A rem 100) =\= 7 ; p1096_q(_,_))), ((p1096_q(A,C) -> A is (1 - (B div 2)) ; true), call((fail ; !, p1096_q(B,C))))).
p1096(f(B),B) :- (\+ (p1096_q(_,A)) *-> (compare(C, A, f(C)) -> compare(C, A, h(C,A,"ab")) ; compare(C, B, C)) ; findall(A, (C @> [-7r5,1r3,1.5]), L)).
sodp_prog(1096, random, [X,Y], p1096(X,Y), [p1096_q/2,p1096/2]).

:- set_prolog_flag(optimise, true).
p1097(0,A,B,R) :- R is (100 // B).
p1097(1,A,B,R) :- catch(R is (((3 - 2) xor B) << -1), error(E,C), R = caught(E,C)).
sodp_prog(1097, arith, [N,R], p1097(N,1,0,R), [p1097/4]).

:- set_prolog_flag(optimise, false).
p1098(A,B,C) :- catch((( nb_setval(p1098_k, f(A)), fail ; true ), b_setval(p1098_k2, B), nb_current(p1098_k2, C)), error(E,_), C = e(E)).
p1098(x,y,z).
sodp_prog(1098, global, [A,B,C], p1098(A,B,C), [p1098/3]).

:- set_prolog_flag(optimise, false).
p1099_q(f(f(c)),b).
p1099_q(g(a,b),f(b)).
p1099(-1,A) :- (\+ (!) -> (A = f(g(B,B)), A = g(f(A),f(1))) ; (A @=< B, compare(A, B, a))).
sodp_prog(1099, random, [X,Y], p1099(X,Y), [p1099_q/2,p1099/2]).

:- set_prolog_flag(optimise, false).
p1100_q(g(a,b),Y).
p1100_q(a,Y) :- true.
p1100_q(f(b),Y).
p1100_q(X,"ab") :- var(X).
p1100(b,g(a,X),0) :- p1100_q(a,_).
p1100(h(_,_,d),f(b),1).
p1100(1r3,f(X),2).
p1100(1.0,g(X,b),3).
p1100(f(X),[a],4) :- p1100_q(a,_).
sodp_prog(1100, index, [K,V,I,Z], p1100(c,V,I), [p1100_q/2,p1100/3]).

:- set_prolog_flag(optimise, true).
p1101(X,Y,A) :- C is ((0 // A) - (2 // -5)), X = h(1.0,_,A).
p1101(X,Y,C) :- X = f(g(B,'A b')), Y = f(A).
p1101(X,Y,A) :- X = "ab".
sodp_prog(1101, head, [f(g(c,_)),Y,Z,U,W], p1101(f(g(c,_)),Y,Z), [p1101/3]).

:- set_prolog_flag(optimise, true).
p1102_q(X,Y) :- nonvar(X).
p1102_q([],1.0).
p1102(g(X,Y),Z,R), X > 0 => fail.
p1102("ab",a,R), p1102_q(X,_) => p1102_q(X,R).
p1102([H|T],K,R), integer(X) => R = f(X,Y).
p1102(1,Z,R), X == a => R = H-T.
sodp_prog(1102, ssu, [a,K,R,Z,W], p1102(a,K,R), [p1102_q/2,p1102/3]).

:- set_prolog_flag(optimise, true).
p1103_q(1,123456789012345678901234567890).
p1103_q(123456789012345678901234567890,a).
p1103_q([x],f(f(c))).
p1103(A,"") :- A = C, (((p1103_q(a,A) ; p1103_q(f(a),B)) -> (compare(C, A, 'A b') -> C \=@= C ; B is (1 * C)) ; (compare(A, C, g(A,B)), p1103_q(a,B))), ((p1103_q(a,C) ; 2 > ("a" >> 2.5)), p1103_q(B,B))).
sodp_prog(1103, random, [X,Y], p1103(X,Y), [p1103_q/2,p1103/2]).

:- set_prolog_flag(optimise, false).
p1104(0,A,B,R) :- R is (integer((2 xor A)) div -(sign(B))).
p1104(1,A,B,R) :- R is (2.5 ^ 0).
p1104(2,A,B,R) :- 0 < (msb(100) - (2 ** -1)), R is random_float_x.
p1104(3,A,B,R) :- catch(R is 2, error(E,C), R = caught(E,C)).
sodp_prog(1104, arith, [N,R], p1104(N,2.5,0.0,R), [p1104/4]).

:- set_prolog_flag(optimise, false).
p1105_q(g(a,b),f(f(c))) :- true.
p1105_q("ab",Y).
p1105_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, member(X,[1,2,3]), Z = bound), !.
p1105_i(last,_,_,_,_).
p1105(X,S,C,Ex,Z,L,B) :- catch(once(p1105_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1105, cleanup, [X,S,C,Ex,Z,L,B], p1105(X,S,C,Ex,Z,L,B), [p1105_q/2,p1105/7,p1105_i/5]).

:- set_prolog_flag(optimise, true).
p1106_q([],f(a)).
p1106_q(123456789012345678901234567890,b) :- fail.
p1106_q(X,1r3) :- var(X).
p1106(C,-7r5) :- C = g(g([123456789012345678901234567890,c,C],f('A b')),[h(B,_,1.5),g(A,123456789012345678901234567890),[A,A|C]]), findall(B, (((p1106_q(C,_), B = c) -> (A = g(g(A,B),0) *-> p1106_q(1,B) ; compare(C, C, g(C,A))) ; (-5 > gcd(A,2.5), fail))), A).
p1106(A,g(c,1r3)) :- (catch(((A = f("ab"), !)), ball(E), (ignore((A = g("ab",A))))) *-> ((B is 3 -> !), call((p1106_q(C,_), !))) ; call((throw(ball(B))))).
sodp_prog(1106, random, [X,Y], p1106(X,Y), [p1106_q/2,p1106/2]).

:- set_prolog_flag(optimise, true).
p1107_q(g(X,X),[]).
p1107_q(123456789012345678901234567890,[x]).
p1107_q(f(X),[]).
p1107_q(2,1.0) :- true.
p1107(C,h(A,h(f,A,A),g(1r3,A))) :- A = g(g(g(1,_),g(A,B)),[]), throw(ball(C)).
sodp_prog(1107, random, [X,Y], p1107(X,Y), [p1107_q/2,p1107/2]).

:- set_prolog_flag(optimise, true).
p1108_q(1,g(a,b)).
p1108_q(f(b),1.0).
p1108_q([X|_],Y).
p1108_t(A,B) :- A =.. B.
p1108_t(A,B) :- B = x, msort(A, B).
p1108(X,Y,E,C,L,Z) :- catch((p1108_t(X,Y), fail ; X = after), nomatch, true).
sodp_prog(1108, exc, [X,Y,E,C,L,Z], p1108(X,Y,E,C,L,Z), [p1108_q/2,p1108/6,p1108_t/2]).

:- set_prolog_flag(optimise, true).
p1109_q([X|_],"ab").
p1109_q(g(X,X),a).
p1109_q(X,1) :- var(X).
p1109_q(X,f(a)) :- var(X).
p1109_q([x],_) :- !.
p1109(X,"ab",0) :- !.
p1109(h(_,_,d),1r3,1) :- !.
p1109(f(a),123456789012345678901234567890,2).
p1109(f(a),1.0,3) :- true.
sodp_prog(1109, index, [K,V,I,Z], p1109(K,b,I), [p1109_q/2,p1109/3]).

:- set_prolog_flag(optimise, true).
p1110_e(a,c,5).
p1110_e(c,a,3).
p1110_e(c,b,2).
p1110_e(c,d,4).
p1110_e(d,b,5).
:- table p1110_t/1, p1110_u/1.
p1110_t(X) :- p1110_e(X,Y,_), tnot(p1110_t(Y)).
p1110_u(X) :- member(X,[a,b]), tnot(p1110_u(X)).
p1110(X,T) :- member(X,[a,b,c,d]), call_delays(p1110_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1110, tabled, [X,T], p1110(X,T), [p1110_e/3,p1110/2]).

:- set_prolog_flag(optimise, true).
p1111(0,A,B,R) :- R is sqrt((integer(-5) / max(0,2.5))).
p1111(1,A,B,R) :- ( R is float(((1 ^ 1) * A)) -> true ; R = no ).
p1111(2,A,B,R) :- C = 0, D is C + 1, R is ((1r3 xor float(1)) / ((2.5 rem 2.5) ** 2)), R2 = D.
p1111(3,A,B,R) :- R is (2 xor ((-5 + B) >> succ_x(pi))).
sodp_prog(1111, arith, [N,R], p1111(N,1,0,R), [p1111/4]).

:- set_prolog_flag(optimise, true).
p1112(X,Y,"") :- !, Y = h(h(C,A,1),1r3,B), X = f(f(C)), nonvar(B), A = 123456789012345678901234567890.
p1112(X,Y,B) :- A = [B,A,_], A = f(f(-1)), A = h("ab",h([],B,B),h(C,B,-1)).
p1112(X,Y,A) :- A = f, !, A is ((A + 3) * 7).
sodp_prog(1112, head, [f(U),g(U,W),Z,U,W], p1112(f(U),g(U,W),Z), [p1112/3]).

:- set_prolog_flag(optimise, true).
p1113_q(X,f(f(c))) :- nonvar(X).
p1113_q(1.0,f(a)).
p1113([],a,R), ! => R = H-T.
p1113(g(X,X),a,R), atom(X) => R = H-T.
p1113([],_,R), atom(X) => R = H-T.
p1113(f(a),a,R) => R = f(X,Y).
sodp_prog(1113, ssu, [b,K,R,Z,W], p1113(b,K,R), [p1113_q/2,p1113/3]).

:- set_prolog_flag(optimise, true).
p1114_q(123456789012345678901234567890,[x]).
p1114_q(g(a,b),Y).
p1114_q(X,Y) :- nonvar(X).
p1114_t(A,B) :- call((A, B)).
p1114_t(A,B) :- true, throw(_).
p1114(X,Y,E,C,L,Z) :- catch((p1114_t(X,Y), fail ; X = after), error(E, context(C,_)), true).
sodp_prog(1114, exc, [X,Y,E,C,L,Z], p1114(X,Y,E,C,L,Z), [p1114_q/2,p1114/6,p1114_t/2]).

:- set_prolog_flag(optimise, true).
p1115_q(_,1).
p1115_q(g(a,b),1.0).
p1115([-0.0,f(-9223372036854775808),f(1r3)|A],C) :- \+ (call(',', p1115_q(C,_), !)).
p1115(f(h(-7r5,B,B)),[B]) :- (((p1115_q(_,_) ; p1115_q(B,_)) -> \+ (compare(B, B, ['A b',b]))) -> throw(ball(B))).
p1115(B,A) :- (throw(ball(_)), call((fail ; !, p1115_q(C,_)))).
sodp_prog(1115, random, [X,Y], p1115(X,Y), [p1115_q/2,p1115/2]).

:- set_prolog_flag(optimise, false).
p1116_q(f(X),[x]) :- nonvar(X).
p1116_q(X,g(a,b)) :- nonvar(X).
p1116_q(1.0,g(a,b)).
p1116_q([x],Y).
p1116_q(X,1.0) :- var(X).
p1116_q(X,123456789012345678901234567890) :- var(X).
p1116(b,[a],0) :- !.
p1116(1r3,f(a),1) :- true.
p1116([a,b|T],[a],2).
p1116(1.0,a,3) :- p1116_q(a,_).
sodp_prog(1116, index, [K,V,I,Z], p1116(K,V,I), [p1116_q/2,p1116/3]).

:- set_prolog_flag(optimise, false).
p1117_e(a,a,5).
p1117_e(b,c,3).
p1117_e(c,c,3).
p1117_e(d,b,3).
:- table p1117_t(+,+,last).
p1117_t(X,Y,D) :- p1117_e(X,Y,D).
p1117(L) :- findall(X-Y-D, p1117_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1117, tabled, [L], p1117(L), [p1117_e/3,p1117/1]).

:- set_prolog_flag(optimise, false).
p1118_t(X,Y) :- unify_with_occurs_check(X, f(Y)).
p1118(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p1118_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(1118, flags, [R,E], p1118(R,E), [p1118/2,p1118_t/2]).

:- set_prolog_flag(optimise, false).
p1119_q(f(X),[]).
p1119_q(2,2).
p1119_q(123456789012345678901234567890,f(b)).
p1119_q([x],f(b)).
p1119_q(1.0,1).
p1119(f(a),f(b),0).
p1119(f(a),X,1).
p1119([a,b|T],g(a,X),2) :- p1119_q(a,_).
sodp_prog(1119, index, [K,V,I,Z], p1119([],f(a),I), [p1119_q/2,p1119/3]).

:- set_prolog_flag(optimise, false).
p1120_q(1r3,[x]).
p1120_q(f(f(c)),f(a)).
p1120_q(g(a,b),c).
p1120_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, external_exception(Ex), writeq_x = writeq_x), X > 1.
p1120_i(last,_,_,_,_).
p1120(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1120_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1120, cleanup, [X,S,C,Ex,Z,L,B], p1120(X,S,C,Ex,Z,L,B), [p1120_q/2,p1120/7,p1120_i/5]).

:- set_prolog_flag(optimise, true).
p1121_t(X,Y) :- unify_with_occurs_check(X, f(Y)).
p1121(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p1121_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(1121, flags, [R,E], p1121(R,E), [p1121/2,p1121_t/2]).

:- set_prolog_flag(optimise, true).
p1122_q(c,[]).
p1122_q(g(a,b),2).
p1122_q(f(b),Y) :- fail.
p1122(C,"") :- catch(((A = [-9223372036854775808,A,B], string(A))), ball(E), ((A = g(C,f(C)), A = f(f(C))))).
p1122(c,"") :- (p1122_q(B,A), (p1122_q(f(a),B) ; p1122_q(a,A))).
sodp_prog(1122, random, [X,Y], p1122(X,Y), [p1122_q/2,p1122/2]).

:- set_prolog_flag(optimise, false).
p1123_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1123_w(_) :- fail.
p1123_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p1123_h(K, O) ; Out = [B|O], p1123_h(K, O) ).
p1123(O,Os,E,B) :- findall(x, p1123_h(p1123_w([1,2,3]), O), Os).
sodp_prog(1123, shift, [O,Os,E,B], p1123(O,Os,E,B), [p1123/4,p1123_w/1,p1123_h/2]).

:- set_prolog_flag(optimise, false).
p1124_q(X,Y) :- var(X).
p1124_q(c,b) :- true.
p1124_q(f(f(c)),f(a)).
p1124_q(2,_).
p1124(C,_) :- A = a, ((! -> p1124_q(a,B)) ; !, (p1124_q(a,C) -> C = [1r3,C|C])).
p1124(C,-7r5) :- (((p1124_q(1,A), B = [[A|B],[],1.0]), (B = A, p1124_q(1,C))) ; ((true, p1124_q(C,A)) -> (B is 100, !))).
sodp_prog(1124, random, [X,Y], p1124(X,Y), [p1124_q/2,p1124/2]).

:- set_prolog_flag(optimise, false).
p1125(0,A,B,R) :- catch(R is (2.5 + A), error(E,C), R = caught(E,C)).
p1125(1,A,B,R) :- R is 1.
p1125(2,A,B,R) :- ( R is (A rem B) -> true ; R = no ).
p1125(3,A,B,R) :- catch(R is ((B ^ 2) ^ 1), error(E,C), R = caught(E,C)).
sodp_prog(1125, arith, [N,R], p1125(N,2.5,-1,R), [p1125/4]).

:- set_prolog_flag(optimise, true).
p1126_q(123456789012345678901234567890,a).
p1126_q(X,f(a)) :- var(X).
p1126_q(g(a,b),b).
p1126_q([],1) :- !.
p1126(B,C) :- B = _, \+ (((true ; !, p1126_q(a,C)), catch((!), E, (!)))).
p1126(B,A) :- ((p1126_q(A,B), ignore((B = f(C)))), ((!, p1126_q(a,A)) ; (true, A is ((inf ** 2) ** 10)))).
p1126(A,A) :- A = C, (C = g(2,123456789012345678901234567890), p1126_q(f(a),A)).
sodp_prog(1126, random, [X,Y], p1126(X,Y), [p1126_q/2,p1126/2]).

:- set_prolog_flag(optimise, true).
p1127_q(f(a),f(f(c))).
p1127_q(g(X,X),1r3).
p1127_q(1.0,f(a)).
p1127_q(123456789012345678901234567890,Y).
p1127(B,B) :- call((fail ; !, p1127_q(C,B))).
p1127(f(g(A,-7r5)),[C]) :- (catch((B @> h("",A,[B,A])), error(E,_), (!)) ; !, (var(B), p1127_q(_,_))).
sodp_prog(1127, random, [X,Y], p1127(X,Y), [p1127_q/2,p1127/2]).

:- set_prolog_flag(optimise, true).
p1128_q(X,[x]) :- nonvar(X).
p1128_q(1,123456789012345678901234567890).
p1128_q(g(X,X),1) :- var(X).
p1128(B,C) :- p1128_q(B,B).
sodp_prog(1128, random, [X,Y], p1128(X,Y), [p1128_q/2,p1128/2]).

:- set_prolog_flag(optimise, false).
p1129_q(c,b).
p1129_q(f(X),f(f(c))).
p1129_q(X,"ab") :- nonvar(X).
p1129_q([x],"ab") :- fail.
p1129(A,f(B)) :- B = f(-1), (compare(A, C, f([])) ; A is 1).
p1129(B,B) :- ((p1129_q(A,C) *-> p1129_q(_,A) ; fail) ; (C is (1r3 mod (0 mod B)), p1129_q(B,C))).
sodp_prog(1129, random, [X,Y], p1129(X,Y), [p1129_q/2,p1129/2]).

:- set_prolog_flag(optimise, true).
p1130_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1130_w(_) :- throw(end).
p1130_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p1130_h(K, O) ; Out = [B|O], p1130_h(K, O) ).
p1130(O,Os,E,B) :- findall(x, p1130_h(p1130_w([2,1]), O), Os).
sodp_prog(1130, shift, [O,Os,E,B], p1130(O,Os,E,B), [p1130/4,p1130_w/1,p1130_h/2]).

:- set_prolog_flag(optimise, true).
p1131_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1131_w(_) :- shift(end).
p1131_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p1131_h(K, O) ; Out = [B|O], p1131_h(K, O) ).
p1131(O,Os,E,B) :- catch(p1131_h(p1131_w([a,f(B),a]), O), E, true).
sodp_prog(1131, shift, [O,Os,E,B], p1131(O,Os,E,B), [p1131/4,p1131_w/1,p1131_h/2]).

:- set_prolog_flag(optimise, false).
p1132_q([],1r3).
p1132_q(f(X),1r3) :- nonvar(X).
p1132_q(b,[]) :- true.
p1132_q([],g(a,b)).
p1132(g(g([],B),A),A) :- C = f(h("",[B|A],h(1.5,B,C))), (A @< f(f(A)) -> (A / nan) < 100 ; true).
p1132(C,f(1)) :- p1132_q(A,A).
sodp_prog(1132, random, [X,Y], p1132(X,Y), [p1132_q/2,p1132/2]).

:- set_prolog_flag(optimise, false).
p1133_q([X|_],1) :- var(X).
p1133_q([x],f(f(c))).
p1133_q(f(X),a).
p1133(C,C) :- A = C, \+ (integer(C)).
sodp_prog(1133, random, [X,Y], p1133(X,Y), [p1133_q/2,p1133/2]).

:- set_prolog_flag(optimise, true).
p1134_q(_,a).
p1134_q(1.0,1).
p1134_q(f(a),2).
p1134_t(A,B) :- functor(A, B, 3).
p1134_t(A,B) :- A = 1, p1134_q(A,B).
p1134(X,Y,E,C,L,Z) :- catch(\+ p1134_t(X,Y), E, true).
sodp_prog(1134, exc, [X,Y,E,C,L,Z], p1134(X,Y,E,C,L,Z), [p1134_q/2,p1134/6,p1134_t/2]).

:- set_prolog_flag(optimise, false).
p1135_q(f(a),Y) :- true.
p1135_q(f(a),1).
p1135(f(a),K,R), X > 0 => (R = 1 ; R = 2).
p1135(f(X),a,R), atom(X) => R = f(X,Y).
p1135(g(X,X),K,R), atom(X) => (R = 1 ; R = 2).
sodp_prog(1135, ssu, [g(Z,W),K,R,Z,W], p1135(g(Z,W),K,R), [p1135_q/2,p1135/3]).

:- set_prolog_flag(optimise, true).
p1136_q(X,g(a,b)) :- var(X).
p1136_q(1,f(f(c))).
p1136("",f(B)) :- p1136_q(A,A).
p1136(B,A) :- (true *-> truncate(B) >= -5 ; A = g(C,A)).
p1136(g(f(A),17),C) :- ((!, C is B), (var(C), p1136_q(C,B))).
sodp_prog(1136, random, [X,Y], p1136(X,Y), [p1136_q/2,p1136/2]).

:- set_prolog_flag(optimise, true).
p1137(X,Y,B) :- C @=< [f(B),h(-1,B,C)], !, A = h([B,B,17],h(C,B,B),f(B)).
p1137(X,Y,A) :- A = _, X = g(f(1),g(1.5,C)), A = h(A,[A,0,'A b'],B), is_list(C).
p1137(X,Y,A) :- Y = [A], A = -1, Y = f(B), A = h(C,h(A,2,A),g(-7r5,1.0)).
sodp_prog(1137, head, [X,g(U,W),Z,U,W], p1137(X,g(U,W),Z), [p1137/3]).

:- set_prolog_flag(optimise, false).
p1138_q(123456789012345678901234567890,123456789012345678901234567890).
p1138_q(123456789012345678901234567890,c).
p1138_q("ab",g(a,b)).
p1138_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, !, fail), true, !.
p1138_i(last,_,_,_,_).
p1138(X,S,C,Ex,Z,L,B) :- catch(p1138_i(X,S,C,Ex,Z), B, true).
sodp_prog(1138, cleanup, [X,S,C,Ex,Z,L,B], p1138(X,S,C,Ex,Z,L,B), [p1138_q/2,p1138/7,p1138_i/5]).

:- set_prolog_flag(optimise, true).
p1139_q([X|_],1.0).
p1139_q(g(a,b),1r3).
p1139_q(f(X),a).
p1139_q(X,Y) :- var(X).
p1139(C,f(g(A,_))) :- B = [A,h(h(A,C,A),f(""),A)], ((C = g([C],g(a,b)) ; p1139_q(C,C)), (p1139_q(f(a),C), B = A)).
p1139(C,C) :- ((is_list(A) -> C = 'A b'), (C = A, C = f(B))).
p1139(B,A) :- (ignore(((!, A is 7))), ((p1139_q(C,B), A = "ab") ; (p1139_q(f(a),A) ; C == h(A,h(1.0,B,c),f(C))))).
sodp_prog(1139, random, [X,Y], p1139(X,Y), [p1139_q/2,p1139/2]).

:- set_prolog_flag(optimise, true).
p1140_q(c,Y).
p1140_q(1,g(a,b)).
p1140_q(f(a),a).
p1140_t(A,B) :- atom_codes(A, B).
p1140_t(A,B) :- B = x, A is B + a.
p1140(X,Y,E,C,L,Z) :- catch(p1140_t(X,Y), f(E,_,_), true).
sodp_prog(1140, exc, [X,Y,E,C,L,Z], p1140(X,Y,E,C,L,Z), [p1140_q/2,p1140/6,p1140_t/2]).

:- set_prolog_flag(optimise, false).
p1141_q([X|_],f(b)).
p1141_q(g(a,b),2).
p1141_q(2,f(b)).
p1141(A,C) :- C = B, call((fail ; !, p1141_q(C,B))).
p1141(f,B) :- (!, p1141_q(f(a),C)).
p1141(A,C) :- throw(ball(B)).
sodp_prog(1141, random, [X,Y], p1141(X,Y), [p1141_q/2,p1141/2]).

:- set_prolog_flag(optimise, true).
p1142_e(a,b,2).
p1142_e(b,b,5).
p1142_e(c,a,3).
:- table p1142_t/2 as subsumptive.
p1142_t(X,Y) :- p1142_e(X,Y,_).
p1142_t(X,Y) :- p1142_e(X,Z,_), p1142_t(Z,Y).
p1142(L,M) :- findall(x, p1142_t(a,_), L), findall(Y, p1142_t(a,Y), M0), sort(M0, M).
sodp_prog(1142, tabled, [L,M], p1142(L,M), [p1142_e/3,p1142/2]).

:- set_prolog_flag(optimise, true).
p1143_e(a,b,5).
p1143_e(b,a,2).
p1143_e(c,a,1).
p1143_e(c,b,2).
p1143_e(c,c,4).
:- table p1143_t/1, p1143_u/1.
p1143_t(X) :- p1143_e(X,Y,_), tnot(p1143_t(Y)).
p1143_u(X) :- member(X,[a,b]), tnot(p1143_u(X)).
p1143(X,T) :- member(X,[a,b,c,d]), call_delays(p1143_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1143, tabled, [X,T], p1143(X,T), [p1143_e/3,p1143/2]).

:- set_prolog_flag(optimise, true).
p1144_q(1,c) :- !.
p1144_q("ab",123456789012345678901234567890).
p1144_q(a,2).
p1144(A,C) :- (p1144_q(A,_), !).
p1144(C,C) :- A = _, (call(',', p1144_q(B,_), !), ((fail, C = [0,[B,-0.0|B]]) ; (p1144_q(a,B), callable(C)))).
p1144(h(f(A),C,h(C,A,C)),[f(B),C,[]]) :- ((p1144_q(A,B), p1144_q(a,C)), call((B = 1))).
sodp_prog(1144, random, [X,Y], p1144(X,Y), [p1144_q/2,p1144/2]).

:- set_prolog_flag(optimise, true).
p1145_e(b,a,5).
p1145_e(c,a,2).
:- table p1145_t/1, p1145_u/1.
p1145_t(X) :- p1145_e(X,Y,_), tnot(p1145_t(Y)).
p1145_u(X) :- member(X,[a,b]), tnot(p1145_u(X)).
p1145(X,T) :- member(X,[a,b,c,d]), call_delays(p1145_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1145, tabled, [X,T], p1145(X,T), [p1145_e/3,p1145/2]).

:- set_prolog_flag(optimise, false).
p1146_q([],123456789012345678901234567890).
p1146_q(a,a).
p1146_q(_,f(f(c))).
p1146(A,g(h(A,a,C),1r3)) :- (throw(oops), findall(B, ((A = [f(C),[A|A],[]] ; C is 1)), B)).
p1146(C,B) :- (! -> A = g(h(f,_,B),B)).
sodp_prog(1146, random, [X,Y], p1146(X,Y), [p1146_q/2,p1146/2]).

:- set_prolog_flag(optimise, true).
p1147_q([],f(f(c))).
p1147_q([],f(f(c))) :- true.
p1147_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), C, nb_setval(p1147_v, done)), X > 1.
p1147_i(last,_,_,_,_).
p1147(X,S,C,Ex,Z,L,B) :- catch((p1147_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1147, cleanup, [X,S,C,Ex,Z,L,B], p1147(X,S,C,Ex,Z,L,B), [p1147_q/2,p1147/7,p1147_i/5]).

:- set_prolog_flag(optimise, false).
p1148_q(f(a),1r3).
p1148_q([X|_],[x]).
p1148(g(X,Y),Z,R), atom(X) => !, R = c.
p1148(1,K,R), ! => R = yes.
p1148([H|T],a,R), atom(X) => R = X.
p1148(_,_,R), nonvar(X) => true.
sodp_prog(1148, ssu, [g(1,2),K,R,Z,W], p1148(g(1,2),K,R), [p1148_q/2,p1148/3]).

:- set_prolog_flag(optimise, false).
p1149_q(2,[x]).
p1149_q(f(X),f(f(c))) :- true.
p1149_q(g(a,b),"ab").
p1149(A,C) :- (A \== f(f(2)) ; fail).
p1149([B,1.5,g(2,C)],A) :- A = C, (catch(((rational(B) -> p1149_q(a,C))), error(E,_), (call((B = -7r5)))), (findall(C, ((2.5 + 2) < (1 div 3)), A) -> (B = [123456789012345678901234567890,-1,f(B)|C] ; !, p1149_q(A,B)))).
p1149(f(C),C) :- A = g(1.0,g(f(A),a)), ((B = f(h(A,B,B)), compare(C, B, a)) ; (atom(B) -> p1149_q(C,B))).
sodp_prog(1149, random, [X,Y], p1149(X,Y), [p1149_q/2,p1149/2]).

:- set_prolog_flag(optimise, true).
p1150_q(X,"ab") :- var(X).
p1150_q(f(X),a).
p1150(B,A) :- catch((!), ball(E), (p1150_q(a,_))).
p1150(B,2) :- ((call((!)), (p1150_q(_,_) ; p1150_q(B,B))), ((p1150_q(B,C) -> p1150_q(B,A) ; p1150_q(A,A)), (compare(A, A, f(1)), compare(A, B, A)))).
sodp_prog(1150, random, [X,Y], p1150(X,Y), [p1150_q/2,p1150/2]).

:- set_prolog_flag(optimise, true).
p1151(X,Y,A) :- X = f(f(A)), (-5 div 2.5) =\= 0.
p1151(X,Y,B) :- C is sign((0 >> [1])), X = -9223372036854775808.
sodp_prog(1151, head, [a,Y,Z,U,W], p1151(a,Y,Z), [p1151/3]).

:- set_prolog_flag(optimise, false).
p1152(0,A,B,R) :- R is (100 / (1 /\ (B + 3))).
p1152(1,A,B,R) :- R is (-(100) rem max((nan ^ 0),min(-5,e))).
p1152(2,A,B,R) :- R is max(7,(min(a,random_float_x) >> B)), R == R, T is R.
p1152(3,A,B,R) :- R is 2.
sodp_prog(1152, arith, [N,R], p1152(N,-7,0,R), [p1152/4]).

:- set_prolog_flag(optimise, false).
p1153_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1153_w(_) :- true.
p1153_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p1153_h(K, O) ; Out = [B|O], p1153_h(K, O) ).
p1153(O,Os,E,B) :- (p1153_h(p1153_w([1,2,3]), O), !).
sodp_prog(1153, shift, [O,Os,E,B], p1153(O,Os,E,B), [p1153/4,p1153_w/1,p1153_h/2]).

:- set_prolog_flag(optimise, true).
p1154_t(X,Y) :- f(X,Y) = f(g(Y),1).
p1154(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, true), ( catch(p1154_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(1154, flags, [R,E], p1154(R,E), [p1154/2,p1154_t/2]).

:- set_prolog_flag(optimise, true).
p1155_q(X,b) :- var(X).
p1155_q(2,Y).
p1155_q(f(a),1r3).
p1155_t(A,B) :- atom_codes(A, B).
p1155_t(A,B) :- B = x, throw(f(A,B,_)).
p1155(X,Y,E,C,L,Z) :- catch(catch(p1155_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(1155, exc, [X,Y,E,C,L,Z], p1155(X,Y,E,C,L,Z), [p1155_q/2,p1155/6,p1155_t/2]).

:- set_prolog_flag(optimise, false).
p1156_q(a,"ab") :- !.
p1156_q(f(a),1r3).
p1156(A,[123456789012345678901234567890,0]) :- (\+ (call((p1156_q(A,_), !))) -> call(->, p1156_q(C,_), true) ; (p1156_q(B,_) -> throw(ball(_)) ; (!, !))).
p1156([1r3,h(A,C,C)],C) :- ((p1156_q(a,C), true), catch((true), E, (B @=< f(g(-0.0,C))))).
sodp_prog(1156, random, [X,Y], p1156(X,Y), [p1156_q/2,p1156/2]).

:- set_prolog_flag(optimise, true).
p1157_e(a,a,5).
p1157_e(a,c,4).
p1157_e(b,b,1).
p1157_e(c,b,5).
p1157_e(c,c,2).
:- table p1157_t(+,+,min).
p1157_t(X,Y,D) :- p1157_e(X,Y,D).
p1157_t(X,Y,D) :- p1157_t(X,Z,D1), p1157_e(Z,Y,D2), D is D1+D2.
p1157(L) :- findall(X-Y-D, p1157_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1157, tabled, [L], p1157(L), [p1157_e/3,p1157/1]).

:- set_prolog_flag(optimise, true).
p1158(0,A,B,R) :- R is 1r3.
p1158(1,A,B,R) :- R is -5, R == R, T is R.
sodp_prog(1158, arith, [N,R], p1158(N,-7,0.0,R), [p1158/4]).

:- set_prolog_flag(optimise, true).
p1159_q(_,2).
p1159_q("ab",1r3).
p1159_q(_,[x]).
p1159_t(A,B) :- A =.. B.
p1159_t(A,B) :- true, A =.. B.
p1159(X,Y,E,C,L,Z) :- catch(\+ p1159_t(X,Y), E, true).
sodp_prog(1159, exc, [X,Y,E,C,L,Z], p1159(X,Y,E,C,L,Z), [p1159_q/2,p1159/6,p1159_t/2]).

:- set_prolog_flag(optimise, false).
p1160_q(1r3,123456789012345678901234567890).
p1160_q(f(a),1.0) :- !.
p1160_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, fail, writeq_x = writeq_x), throw(after).
p1160_i(last,_,_,_,_).
p1160(X,S,C,Ex,Z,L,B) :- catch(once(p1160_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1160, cleanup, [X,S,C,Ex,Z,L,B], p1160(X,S,C,Ex,Z,L,B), [p1160_q/2,p1160/7,p1160_i/5]).

:- set_prolog_flag(optimise, false).
p1161(X,Y,A) :- X = g([1.0,-9223372036854775808,A],B), compare(C, B, h(C,C,A)).
p1161(X,Y,C) :- X = 17, A = a, succ_x(C) < (7 div 3), X = g(h(A,B,B),[C|B]).
p1161(X,Y,C) :- X = f(-0.0), !, A = C, A = f(g(A,1.5)).
sodp_prog(1161, head, [f(U),Y,Z,U,W], p1161(f(U),Y,Z), [p1161/3]).

:- set_prolog_flag(optimise, false).
p1162_q(X,f(f(c))) :- nonvar(X).
p1162_q([x],1r3) :- !.
p1162(C,g(g(C,C),f(_))) :- ignore((((sign(1r3) =\= \(C), B is ((7 / C) div 2.5)), call((p1162_q(A,_), !))))).
p1162(B,h(g(c,B),g(C,_),[2|B])) :- findall(C, (((compare(C, A, -9223372036854775808) *-> A = f(C) ; 1.5 =\= (C div 7)) -> (p1162_q(a,C) -> p1162_q(f(a),_)))), A).
p1162(B,C) :- (p1162_q(a,C), p1162_q(B,_)).
sodp_prog(1162, random, [X,Y], p1162(X,Y), [p1162_q/2,p1162/2]).

:- set_prolog_flag(optimise, true).
p1163_q("ab",[x]).
p1163_q(f(b),[]).
p1163_q("ab",c) :- !.
p1163_q([x],[]) :- true.
p1163_q([X|_],c).
p1163(f(a),g(a,X),0).
p1163(f(b),[a],1) :- true.
sodp_prog(1163, index, [K,V,I,Z], p1163(1.0,1r3,I), [p1163_q/2,p1163/3]).

:- set_prolog_flag(optimise, true).
p1164_q(123456789012345678901234567890,a).
p1164_q(X,[]) :- nonvar(X).
p1164(f(X),Z,R) => (R = 1 ; R = 2).
?=>((p1164([H|T],_,R), X == a), (p1164_q(X,R))).
p1164(g(X,X),Z,R), nonvar(X) => R = f(X,Y).
?=>((p1164(1.0,_,R), X > 0), (R = X)).
sodp_prog(1164, qssu, [1,K,R,Z,W], p1164(1,K,R), [p1164_q/2,p1164/3]).

:- set_prolog_flag(optimise, true).
p1165_q(X,g(a,b)) :- var(X).
p1165_q([x],f(a)).
p1165_q("ab",g(a,b)).
p1165_q(f(a),f(f(c))).
p1165(g('A b',1.5),1r3) :- A = -7r5, ((p1165_q(f(a),B), true) *-> (C = f([B]) *-> compare(C, B, A) ; p1165_q(B,C)) ; call(->, p1165_q(C,_), true)).
sodp_prog(1165, random, [X,Y], p1165(X,Y), [p1165_q/2,p1165/2]).

:- set_prolog_flag(optimise, true).
p1166(0,A,B,R) :- min(abs(B),gcd(1,0)) < 0, R is ((gcd(7,pi) + A) ** 3).
p1166(1,A,B,R) :- (2 / (2 + A)) > (A / (A - A)), R is ((B + A) xor (B ^ 1)).
p1166(2,A,B,R) :- truncate(abs(A)) =< gcd(max(1,-5),inf), R is 100.
sodp_prog(1166, arith, [N,R], p1166(N,-7,-1,R), [p1166/4]).

:- set_prolog_flag(optimise, false).
p1167_q(2,f(f(c))).
p1167_q(X,2) :- nonvar(X).
p1167_q(g(a,b),f(f(c))).
p1167_t(A,B) :- assertz(atom_length(x,y)).
p1167_t(A,B) :- B = x, throw(_).
p1167(X,Y,E,C,L,Z) :- catch(catch(p1167_t(X,Y), nomatch, throw(again(x))), again(Z), true).
sodp_prog(1167, exc, [X,Y,E,C,L,Z], p1167(X,Y,E,C,L,Z), [p1167_q/2,p1167/6,p1167_t/2]).

:- set_prolog_flag(optimise, false).
p1168(0,A,B,R) :- R is min(succ_x((2 ** 10)),B).
p1168(1,A,B,R) :- ( R is ((A /\ (-5 /\ 1)) ^ 1) -> true ; R = no ).
p1168(2,A,B,R) :- ( R is ((succ_x("a") // (7 // -5)) /\ sqrt((B ** 0))) -> true ; R = no ).
p1168(3,A,B,R) :- R is sqrt(cot((2 ** 2))).
sodp_prog(1168, arith, [N,R], p1168(N,1,0.0,R), [p1168/4]).

:- set_prolog_flag(optimise, false).
p1169(X,Y,_) :- X = h(C,g(_,b),g(B,1.5)), !, atomic(B).
p1169(X,Y,b) :- X = g(B,A), A = g(A,f(C)), X = 1.
p1169(X,Y,B) :- !, (a * random_float_x) < (A - C), Y = _, A = g([123456789012345678901234567890,B,-7r5|C],f(C)).
sodp_prog(1169, head, [[U|W],g(U,W),Z,U,W], p1169([U|W],g(U,W),Z), [p1169/3]).

:- set_prolog_flag(optimise, false).
p1170_q(f(a),c) :- fail.
p1170_q(f(a),_) :- fail.
p1170_q(f(b),Y).
p1170(B,A) :- (p1170_q(a,B), A = g(f(B),B)).
p1170([g(B,A)],1r3) :- throw(oops).
sodp_prog(1170, random, [X,Y], p1170(X,Y), [p1170_q/2,p1170/2]).

:- set_prolog_flag(optimise, false).
p1171_q([X|_],c).
p1171_q(1.0,"ab").
p1171_q(f(X),2) :- !.
p1171_q(123456789012345678901234567890,c).
p1171(C,[1.5]) :- throw(ball(B)).
sodp_prog(1171, random, [X,Y], p1171(X,Y), [p1171_q/2,p1171/2]).

:- set_prolog_flag(optimise, false).
p1172_t(X,Y) :- Y = X, X = [a|Y].
p1172(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p1172_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(1172, flags, [R,E], p1172(R,E), [p1172/2,p1172_t/2]).

:- set_prolog_flag(optimise, true).
p1173_q([X|_],b).
p1173_q(a,f(a)).
p1173_q(_,f(a)).
p1173(C,B) :- catch((throw(oops)), E, (call(',', p1173_q(B,_), !))).
sodp_prog(1173, random, [X,Y], p1173(X,Y), [p1173_q/2,p1173/2]).

:- set_prolog_flag(optimise, true).
p1174_q([x],g(a,b)).
p1174_q(1.0,123456789012345678901234567890).
p1174_q(1r3,Y) :- true.
p1174(A,A) :- p1174_q(C,B).
p1174(C,g(h(A,b,A),C)) :- ignore((throw(ball(_)))).
sodp_prog(1174, random, [X,Y], p1174(X,Y), [p1174_q/2,p1174/2]).

:- set_prolog_flag(optimise, false).
p1175_e(c,b,5).
p1175_e(c,d,3).
p1175_e(d,c,1).
:- table p1175_t/1, p1175_u/1.
p1175_t(X) :- p1175_e(X,Y,_), tnot(p1175_t(Y)).
p1175_u(X) :- member(X,[a,b]), tnot(p1175_u(X)).
p1175(X,T) :- member(X,[a,b,c,d]), call_delays(p1175_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1175, tabled, [X,T], p1175(X,T), [p1175_e/3,p1175/2]).

:- set_prolog_flag(optimise, false).
p1176_q(a,_).
p1176_q(_,a).
p1176_q(2,b).
p1176_q(1r3,1.0).
p1176(f(b),a,0).
p1176([a,b|T],_,1) :- p1176_q(a,_).
p1176(f(a),"ab",2).
sodp_prog(1176, index, [K,V,I,Z], p1176(K,V,I), [p1176_q/2,p1176/3]).

:- set_prolog_flag(optimise, false).
p1177_q(g(X,X),2).
p1177_q(X,1) :- nonvar(X).
p1177_q(X,1.0) :- nonvar(X).
p1177(123456789012345678901234567890,f(f(X)),0).
p1177("ab","ab",1) :- !.
sodp_prog(1177, index, [K,V,I,Z], p1177(K,a,I), [p1177_q/2,p1177/3]).

:- set_prolog_flag(optimise, false).
p1178_q(X,123456789012345678901234567890) :- var(X).
p1178_q(f(f(c)),2).
p1178_q(1r3,1).
p1178_t(A,B) :- A =.. B.
p1178_t(A,B) :- true, B is 1/0.
p1178(X,Y,E,C,L,Z) :- catch(catch(p1178_t(X,Y), f(E,_,_), throw(again(x))), again(Z), true).
sodp_prog(1178, exc, [X,Y,E,C,L,Z], p1178(X,Y,E,C,L,Z), [p1178_q/2,p1178/6,p1178_t/2]).

:- set_prolog_flag(optimise, true).
p1179_q(123456789012345678901234567890,[x]).
p1179_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, !, !), fail.
p1179_i(last,_,_,_,_).
p1179(X,S,C,Ex,Z,L,B) :- catch((p1179_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(1179, cleanup, [X,S,C,Ex,Z,L,B], p1179(X,S,C,Ex,Z,L,B), [p1179_q/2,p1179/7,p1179_i/5]).

:- set_prolog_flag(optimise, false).
p1180(X,Y,-7r5) :- Y = f(["ab",A|B]), X = h([-0.0],f(123456789012345678901234567890),h(C,A,c)), Y = -7r5, !.
p1180(X,Y,A) :- A = f(f(1.0)), !.
p1180(X,Y,B) :- Y = g(g(B,C),[B,-9223372036854775808]), Y = B, atom(A), Y = A.
sodp_prog(1180, head, [f(U),g(U,W),Z,U,W], p1180(f(U),g(U,W),Z), [p1180/3]).

:- set_prolog_flag(optimise, true).
p1181_q(f(b),123456789012345678901234567890) :- true.
p1181_q(f(a),1).
p1181(_,a,R), atom(X) => p1181_q(X,R).
p1181(1,_,R), (X == a ; X == b) => p1181_q(X,R).
p1181(a,_,R), X > 0 => true.
sodp_prog(1181, ssu, [f(a),K,R,Z,W], p1181(f(a),K,R), [p1181_q/2,p1181/3]).

:- set_prolog_flag(optimise, true).
p1182_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1182_w(_) :- shift(end).
p1182_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p1182_h(K, O) ; Out = [B|O], p1182_h(K, O) ).
p1182(O,Os,E,B) :- findall(x, p1182_h(p1182_w([2,1]), O), Os).
sodp_prog(1182, shift, [O,Os,E,B], p1182(O,Os,E,B), [p1182/4,p1182_w/1,p1182_h/2]).

:- set_prolog_flag(optimise, false).
p1183_q(f(f(c)),1r3).
p1183_q(1,Y).
p1183_q(a,_).
p1183_t(A,B) :- functor(A, B, 3).
p1183_t(A,B) :- true, A = f(B), throw(A).
p1183(X,Y,E,C,L,Z) :- catch(catch(p1183_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(1183, exc, [X,Y,E,C,L,Z], p1183(X,Y,E,C,L,Z), [p1183_q/2,p1183/6,p1183_t/2]).

:- set_prolog_flag(optimise, false).
p1184_q(1.0,b).
p1184_q(f(f(c)),Y).
p1184_q(1,f(f(c))).
p1184(C,C) :- call(((7 =:= (100 mod 0) ; true))).
sodp_prog(1184, random, [X,Y], p1184(X,Y), [p1184_q/2,p1184/2]).

:- set_prolog_flag(optimise, true).
p1185_q(1.0,Y).
p1185_q(f(X),[x]).
p1185(a,Z,R), (X == a ; X == b) => R = X.
p1185(g(X,Y),_,R), X = Y => p1185_q(X,R).
p1185(g(X,X),K,R), X \== Y => true.
p1185(f(X),Z,R), p1185_q(X,_) => R = yes.
sodp_prog(1185, ssu, [[],K,R,Z,W], p1185([],K,R), [p1185_q/2,p1185/3]).

:- set_prolog_flag(optimise, false).
p1186_q(f(b),2).
p1186_q(2,f(a)).
p1186_q(b,a).
p1186(b,X,0).
p1186(g(X,b),1.0,1).
p1186(f(a),h(_,_,d),2) :- !.
p1186(a,f(b),3).
sodp_prog(1186, index, [K,V,I,Z], p1186([a,b,c],f(f(c)),I), [p1186_q/2,p1186/3]).

:- set_prolog_flag(optimise, true).
p1187_q(X,[x]) :- nonvar(X).
p1187_q(123456789012345678901234567890,123456789012345678901234567890) :- !.
p1187_q(X,123456789012345678901234567890) :- nonvar(X).
p1187_q(X,_) :- var(X).
p1187("ab",A) :- p1187_q(C,C).
p1187(g(123456789012345678901234567890,B),A) :- (call((C = 1.0)) -> throw(ball(_)) ; (true *-> B = f(C) ; compound(C))).
p1187(B,f([17,a])) :- once((call(((fail -> msb(2.5) > 0 ; 7 =:= (9223372036854775807 /\ C)))))).
sodp_prog(1187, random, [X,Y], p1187(X,Y), [p1187_q/2,p1187/2]).

:- set_prolog_flag(optimise, true).
p1188_q([],"ab").
p1188_q(f(X),123456789012345678901234567890).
p1188_q(2,2).
p1188_q(a,2).
p1188(A,A) :- \+ (p1188_q(B,C)).
sodp_prog(1188, random, [X,Y], p1188(X,Y), [p1188_q/2,p1188/2]).

:- set_prolog_flag(optimise, true).
p1189_q("ab",_).
p1189_q("ab",Y).
p1189(A,[f(A),g(B,A)]) :- C = A, call((C = g(c,f(B)))).
p1189(B,B) :- (p1189_q(C,_), compare(B, C, C)).
sodp_prog(1189, random, [X,Y], p1189(X,Y), [p1189_q/2,p1189/2]).

:- set_prolog_flag(optimise, true).
p1190_q(2,[]).
p1190_q(X,f(b)) :- nonvar(X).
p1190([H|T],Z,R) => p1190_q(X,R).
p1190(g(X,Y),K,R), ! => !, R = c.
sodp_prog(1190, ssu, [[1,2],K,R,Z,W], p1190([1,2],K,R), [p1190_q/2,p1190/3]).

:- set_prolog_flag(optimise, true).
p1191_q(c,"ab").
p1191_q(g(X,X),Y).
p1191(-7r5,2) :- \+ ((var(B), !)).
p1191(c,A) :- (fail ; C = f(1)).
p1191(A,h(b,f(B),g(A,A))) :- (findall(C, (C < msb([1])), C) *-> (p1191_q(a,_), B is integer(-5)) ; call(;, p1191_q(B,_), true)).
sodp_prog(1191, random, [X,Y], p1191(X,Y), [p1191_q/2,p1191/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1192_d/1.
p1192_d(0).
p1192_d(1).
p1192_w(0) :- !.
p1192_w(N) :- ( p1192_d(_), asserta(p1192_d(8)), fail ; true ), M is N - 1, p1192_w(M).
p1192(L,M) :- p1192_w(2), findall(Y, p1192_d(Y), L), M = x.
sodp_prog(1192, luv, [L,M], p1192(L,M), [p1192/2]).

:- set_prolog_flag(optimise, true).
p1193(X,Y,B) :- X = C, A = g(g(C,a),g(123456789012345678901234567890,C)), B = g(A,f(A)), !.
p1193(X,Y,A) :- Y = B, A = -7r5, Y = f(g(A,_)), 9223372036854775807 =:= 2.5.
p1193(X,Y,B) :- !, A = f(1.5), compare(B, B, _).
sodp_prog(1193, head, [f(U),g(U,W),Z,U,W], p1193(f(U),g(U,W),Z), [p1193/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p1194_d/1.
p1194_d(0).
p1194_d(1).
p1194_d(2).
p1194_d(3).
p1194(X,M) :- p1194_d(X), assertz(p1194_d(9)), findall(Y, p1194_d(Y), M).
sodp_prog(1194, luv, [L,M], p1194(L,M), [p1194/2]).

:- set_prolog_flag(optimise, true).
p1195_q(1.0,123456789012345678901234567890).
p1195_q(X,f(a)) :- nonvar(X).
p1195_q(a,"ab").
p1195(f(a),[],0).
p1195(1,1.0,1) :- p1195_q(a,_).
p1195([],g(a,X),2) :- true.
p1195(f(a),f(b),3) :- !.
p1195(f(a),h(a,b,c),4) :- !.
sodp_prog(1195, index, [K,V,I,Z], p1195(K,c,I), [p1195_q/2,p1195/3]).

:- set_prolog_flag(optimise, true).
p1196_q(2,Y) :- !.
p1196_q(g(X,X),Y).
p1196_q(g(a,b),f(f(c))).
p1196(g(f(""),g([],1.5)),C) :- (A = B, p1196_q(B,_)).
p1196(A,h(A,h(-0.0,1.5,B),[-0.0,C])) :- throw(ball(C)).
sodp_prog(1196, random, [X,Y], p1196(X,Y), [p1196_q/2,p1196/2]).

:- set_prolog_flag(optimise, true).
p1197_q(g(X,X),1r3).
p1197_q(f(X),1r3).
p1197_q(1,1r3).
p1197(f(b),"ab",0).
p1197([a,b|T],b,1) :- !.
p1197(f(a),X,2) :- !.
p1197(h(_,_,d),f(f(X)),3).
sodp_prog(1197, index, [K,V,I,Z], p1197(K,"ab",I), [p1197_q/2,p1197/3]).

:- set_prolog_flag(optimise, false).
p1198_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1198_w(_) :- throw(end).
p1198_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1198_h(K, O) ; Out = [B|O], p1198_h(K, O) ).
p1198(O,Os,E,B) :- findall(x, p1198_h(p1198_w([a,f(B),a]), O), Os).
sodp_prog(1198, shift, [O,Os,E,B], p1198(O,Os,E,B), [p1198/4,p1198_w/1,p1198_h/2]).

:- set_prolog_flag(optimise, true).
p1199_q(X,Y) :- var(X).
p1199_q(b,f(b)).
p1199_q(1,f(a)) :- true.
p1199_q(g(X,X),1) :- !.
p1199(A,1.5) :- A = 1.0, catch((true), _, (p1199_q(1,_))).
p1199(C,'A b') :- (B @< g(B,B), C is max_tagged_integer).
sodp_prog(1199, random, [X,Y], p1199(X,Y), [p1199_q/2,p1199/2]).

:- set_prolog_flag(optimise, true).
p1200(0,A,B,R) :- C = -5, D is C + 1, R is ((7 ** 1) mod 100000000000000000000), R2 = D.
p1200(1,A,B,R) :- 2 < 2.5, R is sign(B).
p1200(2,A,B,R) :- sign(B) > A, R is -(((B div A) // abs(A))).
sodp_prog(1200, arith, [N,R], p1200(N,-7,5,R), [p1200/4]).

:- set_prolog_flag(optimise, false).
p1201_q("ab",2).
p1201_q(f(X),[x]).
p1201_q(123456789012345678901234567890,f(b)) :- !.
p1201(1,A) :- A = [-9223372036854775808,g(f(A),C)|B], catch(((C = 2, C = f(h(17,123456789012345678901234567890,_)))), ball(E), ((true, A is 3))).
sodp_prog(1201, random, [X,Y], p1201(X,Y), [p1201_q/2,p1201/2]).

:- set_prolog_flag(optimise, true).
p1202_q([X|_],Y) :- fail.
p1202_q(1,Y) :- fail.
p1202_q([],a).
p1202_q(X,1.0) :- var(X).
p1202_q(f(f(c)),f(f(c))).
p1202(g(X,b),b,0).
p1202([a,b|T],1,1).
p1202(g(X,b),[],2) :- p1202_q(a,_).
p1202(b,[a],3) :- true.
p1202(h(a,b,c),1r3,4).
sodp_prog(1202, index, [K,V,I,Z], p1202(K,[a,b,c],I), [p1202_q/2,p1202/3]).

:- set_prolog_flag(optimise, false).
p1203_q(f(f(c)),_).
p1203_q(b,[x]).
p1203_q(f(a),a).
p1203(A,B) :- call((true)).
p1203(g(f(123456789012345678901234567890),B),g(C,g(A,0))) :- A = f(g(f(B),f(_))), (rational(A), p1203_q(_,C)).
sodp_prog(1203, random, [X,Y], p1203(X,Y), [p1203_q/2,p1203/2]).

:- set_prolog_flag(optimise, true).
p1204_q(g(X,X),b).
p1204_q(1r3,c).
p1204(B,A) :- (\+ ((integer(2) =\= (2.5 div A) ; p1204_q(f(a),_))), catch(((! ; A = h(1.5,_,B))), ball(E), (throw(oops)))).
p1204(C,g([f,C|A],g(1,C))) :- ((compare(B, C, []), A = g(g(A,B),B)), p1204_q(C,C)).
p1204(C,"") :- C = f(f(g(A,C))), (p1204_q(B,A), throw(B)).
sodp_prog(1204, random, [X,Y], p1204(X,Y), [p1204_q/2,p1204/2]).

:- set_prolog_flag(optimise, true).
p1205_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1205_w(_) :- shift(end).
p1205_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p1205_h(K, O) ; Out = [B|O], p1205_h(K, O) ).
p1205(O,Os,E,B) :- findall(x, p1205_h(p1205_w([1,2,3,4]), O), Os).
sodp_prog(1205, shift, [O,Os,E,B], p1205(O,Os,E,B), [p1205/4,p1205_w/1,p1205_h/2]).

:- set_prolog_flag(optimise, false).
p1206(0,A,B,R) :- R is 2.
p1206(1,A,B,R) :- R is 3.
p1206(2,A,B,R) :- A < B, R is ((100 - 2) >> gcd((nan rem 7),B)).
p1206(3,A,B,R) :- R is min(min(gcd(A,-5),2.5),((3 rem A) >> msb(100))).
sodp_prog(1206, arith, [N,R], p1206(N,1,-1,R), [p1206/4]).

:- set_prolog_flag(optimise, true).
p1207_q(1.0,1.0).
p1207_q(f(a),f(a)).
p1207(1,a,R), X == a => (R = 1 ; R = 2).
p1207(f(X),a,R), ! => R = H-T.
sodp_prog(1207, ssu, [f(Z),K,R,Z,W], p1207(f(Z),K,R), [p1207_q/2,p1207/3]).

:- set_prolog_flag(optimise, true).
p1208_q(g(X,X),"ab").
p1208_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, C, true), throw(after).
p1208_i(last,_,_,_,_).
p1208(X,S,C,Ex,Z,L,B) :- catch((p1208_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1208, cleanup, [X,S,C,Ex,Z,L,B], p1208(X,S,C,Ex,Z,L,B), [p1208_q/2,p1208/7,p1208_i/5]).

:- set_prolog_flag(optimise, true).
p1209_e(a,a,4).
p1209_e(a,b,5).
p1209_e(b,a,4).
:- table p1209_t/1, p1209_u/1.
p1209_t(X) :- p1209_e(X,Y,_), tnot(p1209_t(Y)).
p1209_u(a) :- tnot(p1209_u(b)).
p1209_u(b) :- tnot(p1209_u(a)).
p1209_u(c) :- fail.
p1209(X,T) :- member(X,[a,b,c,d]), call_delays(p1209_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1209, tabled, [X,T], p1209(X,T), [p1209_e/3,p1209/2]).

:- set_prolog_flag(optimise, true).
p1210_e(a,a,4).
p1210_e(b,b,3).
:- table p1210_t(+,+,min).
p1210_t(X,Y,D) :- p1210_e(X,Y,D).
p1210_t(X,Y,D) :- p1210_t(X,Z,D1), p1210_e(Z,Y,D2), D is D1+D2.
p1210(L) :- findall(X-Y-D, p1210_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1210, tabled, [L], p1210(L), [p1210_e/3,p1210/1]).

:- set_prolog_flag(optimise, true).
p1211_q(a,_).
p1211_q(123456789012345678901234567890,g(a,b)).
p1211_q(X,a) :- var(X).
p1211_q(_,[]).
p1211(B,[g(C,1r3),h(C,A,B)]) :- (C =@= f(f(B)) *-> ! ; B = f(C)).
p1211([1r3,"ab"],f(17)) :- call(((nonvar(A), p1211_q(a,_)))).
sodp_prog(1211, random, [X,Y], p1211(X,Y), [p1211_q/2,p1211/2]).

:- set_prolog_flag(optimise, false).
p1212(0,A,B,R) :- random_float_x > ((2.5 << -1) // (7 << 2)), R is truncate(B).
p1212(1,A,B,R) :- (B - 3) < max(random_float_x,(2 xor A)), R is (-5 mod ((3 mod 7) ^ 1)).
p1212(2,A,B,R) :- R is msb(((A << 2) + inf)).
sodp_prog(1212, arith, [N,R], p1212(N,-7,0,R), [p1212/4]).

:- set_prolog_flag(optimise, true).
p1213(A,B,C) :- catch((nb_delete(p1213_k), b_setval(p1213_k, h(['A b',B,B],-0.0,B)), C = a, nb_setval(p1213_k2, f(["ab",'A b']))), error(E,_), C = e(E)).
p1213(x,y,z).
sodp_prog(1213, global, [A,B,C], p1213(A,B,C), [p1213/3]).

:- set_prolog_flag(optimise, false).
p1214_q(1r3,1r3).
p1214_q(g(X,X),f(b)) :- fail.
?=>((p1214(g(X,X),a,R), integer(X)), (R = X)).
p1214(1,_,R), X \== Y => p1214_q(X,R).
p1214("ab",a,R), X \== Y => p1214_q(X,R).
p1214(1.0,a,R), integer(X) => true.
sodp_prog(1214, qssu, [g(1,2),K,R,Z,W], p1214(g(1,2),K,R), [p1214_q/2,p1214/3]).

:- set_prolog_flag(optimise, true).
p1215_q(f(f(c)),c) :- !.
p1215_q(c,c).
p1215_q("ab",1.0).
p1215(a,C) :- \+ ((B \== 1r3 -> p1215_q(B,A) ; A = B)).
p1215(C,[g(123456789012345678901234567890,-1),g(0,A)]) :- (findall(B, (call(p1215_q, C, A)), B) -> ((true -> callable(B) ; p1215_q(A,_)) *-> (p1215_q(a,_), p1215_q(1,A)) ; p1215_q(A,B)) ; ((!, compare(C, C, B)), (!, !))).
p1215(B,B) :- findall(A, (throw(ball(_))), L).
sodp_prog(1215, random, [X,Y], p1215(X,Y), [p1215_q/2,p1215/2]).

:- set_prolog_flag(optimise, true).
p1216_e(a,d,3).
p1216_e(b,d,1).
p1216_e(c,b,4).
p1216_e(d,c,1).
:- table p1216_t/2.
p1216_t(X,X) :- p1216_e(X,_,_).
p1216_t(X,Y) :- p1216_t(X,Z), p1216_e(Z,Y,_).
p1216(L) :- findall(X-Y, (p1216_t(X,Y)), L0), sort(L0, L).
p1216_c(X,Y) :- p1216_t(X,X).
sodp_prog(1216, tabled, [L,M], (p1216(L), findall(X-Y, p1216_c(X,Y), M0), sort(M0,M)), [p1216_e/3,p1216/1]).

:- set_prolog_flag(optimise, true).
p1217_q(X,f(b)) :- var(X).
p1217_q([x],"ab").
?=>((p1217([H|T],Z,R), !), (R = yes)).
?=>((p1217(X,K,R), X > 0), (R = f(X,Y))).
?=>((p1217([H|T],Z,R), atom(X)), (p1217_q(X,R))).
p1217([],a,R), (X == a ; X == b) => throw(ball(X)).
sodp_prog(1217, qssu, [b,K,R,Z,W], p1217(b,K,R), [p1217_q/2,p1217/3]).

:- set_prolog_flag(optimise, false).
p1218_q([x],c).
p1218_q(1r3,[]) :- !.
p1218_q(X,Y) :- nonvar(X).
p1218([],f([-1,"ab"])) :- p1218_q(A,A).
sodp_prog(1218, random, [X,Y], p1218(X,Y), [p1218_q/2,p1218/2]).

:- set_prolog_flag(optimise, false).
p1219(0,A,B,R) :- R is (((A * 7) mod (B mod 3)) mod (1r3 rem A)).
p1219(1,A,B,R) :- R is ((abs(1) // 7) // msb(2.5)), R == R, T is R.
sodp_prog(1219, arith, [N,R], p1219(N,100000000000000000000,5,R), [p1219/4]).

:- set_prolog_flag(optimise, false).
p1220(0,A,B,R) :- ( R is 100 -> true ; R = no ).
p1220(1,A,B,R) :- ( R is 2 -> true ; R = no ).
sodp_prog(1220, arith, [N,R], p1220(N,_,5,R), [p1220/4]).

:- set_prolog_flag(optimise, false).
p1221_q(1,1.0).
p1221_q(c,_) :- true.
p1221(A,["ab",h(B,2,_),-1]) :- throw(oops).
p1221(A,g(A,B)) :- B = h(1r3,-1,f(C)), ((A = g(C,f(B)) ; !, A = f), (p1221_q(1,C) ; p1221_q(C,B))).
p1221(C,C) :- A = B, ((B mod 2.5) < -5 ; !, p1221_q(C,B)).
sodp_prog(1221, random, [X,Y], p1221(X,Y), [p1221_q/2,p1221/2]).

:- set_prolog_flag(optimise, false).
p1222_q([x],g(a,b)).
p1222_q(b,1.0).
p1222_q(1,b) :- fail.
p1222_t(A,B) :- call(A).
p1222_t(A,B) :- B = x, call((A, B)).
p1222(X,Y,E,C,L,Z) :- catch(catch(p1222_t(X,Y), nomatch, throw(again(x))), again(Z), true).
sodp_prog(1222, exc, [X,Y,E,C,L,Z], p1222(X,Y,E,C,L,Z), [p1222_q/2,p1222/6,p1222_t/2]).

:- set_prolog_flag(optimise, true).
p1223_e(a,a,2).
p1223_e(a,c,2).
p1223_e(b,c,2).
p1223_e(c,b,1).
p1223_e(c,c,2).
p1223_e(d,a,3).
:- table p1223_t(+,+,last).
p1223_t(X,Y,D) :- p1223_e(X,Y,D).
p1223(L) :- findall(X-Y-D, p1223_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1223, tabled, [L], p1223(L), [p1223_e/3,p1223/1]).

:- set_prolog_flag(optimise, false).
p1224_q(f(a),c).
p1224_q(1r3,f(a)) :- !.
p1224_q(123456789012345678901234567890,_).
p1224_q([],[]).
p1224(h(a,b,c),_,0) :- !.
p1224([a],123456789012345678901234567890,1) :- true.
sodp_prog(1224, index, [K,V,I,Z], p1224(K,V,I), [p1224_q/2,p1224/3]).

:- set_prolog_flag(optimise, false).
p1225_q(g(X,X),c).
p1225_q(f(f(c)),g(a,b)).
p1225_q(X,1r3) :- nonvar(X).
p1225(C,123456789012345678901234567890) :- call(;, p1225_q(B,_), true).
p1225(B,B) :- A = -7r5, (((C = f(f(1.0)) ; ground(B)), throw(oops)) *-> findall(C, ((C =\= (1 + 3), rational(A))), C) ; (findall(C, (p1225_q(f(a),C)), B) *-> (C = h(f(b),f(1),f(B)) -> B = [h(C,A,[]),b,f(B)] ; p1225_q(1,C)) ; (true, C < 100))).
p1225(A,C) :- (C is max(\(1),(1.5 / 0)) -> B = g(C,2) ; B = f('A b')).
sodp_prog(1225, random, [X,Y], p1225(X,Y), [p1225_q/2,p1225/2]).

:- set_prolog_flag(optimise, true).
p1226_q("ab",[]).
p1226_q([],1.0) :- true.
p1226_q(f(a),2).
p1226_q(1r3,123456789012345678901234567890).
p1226_q(b,f(f(c))).
p1226_q([x],b).
p1226(1.0,g(X,b),0) :- true.
p1226(h(_,_,d),_,1) :- p1226_q(a,_).
sodp_prog(1226, index, [K,V,I,Z], p1226(c,V,I), [p1226_q/2,p1226/3]).

:- set_prolog_flag(optimise, false).
p1227(X,Y,C) :- X = h(g(B,C),'A b',"ab"), rational(B), A = A.
p1227(X,Y,C) :- Y = g(h(B,C,0),g(A,A)), A is max((100 /\ 3),inf), X = B, Y = f(h(-1,2,B)).
p1227(X,Y,h(f(f(-0.0)),f(h(c,A,b)),h(g(b,C),["ab",B,1.0],f(A)))) :- !, Y = f(f(C)).
sodp_prog(1227, head, [1.0,[g(123456789012345678901234567890,2)],Z,U,W], p1227(1.0,[g(123456789012345678901234567890,2)],Z), [p1227/3]).

:- set_prolog_flag(optimise, true).
p1229_q(_,f(b)).
p1229_q([x],1r3).
p1229(g(g(_,a),f(A)),-0.0) :- A = [B|B], ((! ; B \== f(f('A b'))) ; !, throw(A)).
p1229(C,A) :- ((p1229_q(C,_) ; (! -> integer(B))) -> (\+ (p1229_q(A,B)), (C = h(B,[_,A],'A b') -> (3 // -5) =:= float(3) ; p1229_q(f(a),A)))).
sodp_prog(1229, random, [X,Y], p1229(X,Y), [p1229_q/2,p1229/2]).

:- set_prolog_flag(optimise, false).
p1230_q([],f(b)).
p1230_q([],1r3).
p1230_q(X,f(b)) :- nonvar(X).
p1230_t(A,B) :- length(A, a).
p1230_t(A,B) :- true, functor(A, B, 3).
p1230(X,Y,E,C,L,Z) :- catch(findall(X-Y, p1230_t(X,Y), L), E, true).
sodp_prog(1230, exc, [X,Y,E,C,L,Z], p1230(X,Y,E,C,L,Z), [p1230_q/2,p1230/6,p1230_t/2]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, string).
p1231("ab", X) :- X = "cd".
p1231(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(1231, flags, [A,B], p1231(A,B), [p1231/2]).

:- set_prolog_flag(optimise, true).
p1232_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1232_w(_) :- shift(end).
p1232_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p1232_h(K, O) ; Out = [B|O], p1232_h(K, O) ).
p1232(O,Os,E,B) :- findall(x, p1232_h(p1232_w([1,2,3]), O), Os).
sodp_prog(1232, shift, [O,Os,E,B], p1232(O,Os,E,B), [p1232/4,p1232_w/1,p1232_h/2]).

:- set_prolog_flag(optimise, false).
p1233(A,B,C) :- catch((b_setval(p1233_k, A), nb_getval(p1233_k2, B), nb_getval(p1233_k, C)), error(E,_), C = e(E)).
p1233(x,y,z).
sodp_prog(1233, global, [A,B,C], p1233(A,B,C), [p1233/3]).

:- set_prolog_flag(optimise, false).
p1234_q(c,Y).
p1234_q(a,[x]).
p1234_q(b,1r3).
p1234_q(2,f(b)).
p1234(C,B) :- ((p1234_q(B,A) -> (!, p1234_q(_,_)) ; catch((compare(C, A, A)), error(E,_), (p1234_q(f(a),C)))), p1234_q(A,B)).
p1234(f(-1),[h(B,"ab",A),f(A),g(f,C)]) :- catch((2.5 > (-5 / -5)), E, (p1234_q(A,_))).
p1234(h(f(C),17,[B,f,[]]),h([B],['A b',B,C],g(1,C))) :- catch(((B < (0 + 2.5) *-> ! ; p1234_q(_,_))), error(E,_), (p1234_q(C,B))).
sodp_prog(1234, random, [X,Y], p1234(X,Y), [p1234_q/2,p1234/2]).

:- set_prolog_flag(optimise, false).
p1235_q(X,123456789012345678901234567890) :- nonvar(X).
p1235_q(f(b),[x]) :- true.
p1235_q(1,[]).
p1235_q(g(a,b),c).
p1235(A,B) :- (((A = 2 ; !, p1235_q(_,_)), (A = g(A,[]) ; p1235_q(f(a),C))) ; p1235_q(A,_)).
p1235(C,A) :- A = g(g(f(B),h(B,B,C)),-1), (B = 'A b' -> atomic(A) ; p1235_q(_,A)).
p1235(C,C) :- (p1235_q(f(a),B) *-> p1235_q(_,_) ; A = f(1)).
sodp_prog(1235, random, [X,Y], p1235(X,Y), [p1235_q/2,p1235/2]).

:- set_prolog_flag(optimise, false).
p1236(X,Y,[B,1.5]) :- compare(A, A, 1r3), A = B, A = 1r3.
p1236(X,Y,C) :- A = g(f(c),g(A,"ab")), A = f(g(B,-0.0)), A = a.
p1236(X,Y,h(2,B,B)) :- X = f([0,2,A|C]), Y = 'A b', A = 0.
sodp_prog(1236, head, [X,g(U,W),Z,U,W], p1236(X,g(U,W),Z), [p1236/3]).

:- set_prolog_flag(optimise, false).
p1237_q([x],123456789012345678901234567890) :- true.
p1237_q(b,[x]).
p1237_q(c,1).
p1237_t(A,B) :- throw(ball(A)).
p1237_t(A,B) :- A = 1, throw(_).
p1237(X,Y,E,C,L,Z) :- catch((p1237_t(X,Y), fail ; X = after), nomatch, true).
sodp_prog(1237, exc, [X,Y,E,C,L,Z], p1237(X,Y,E,C,L,Z), [p1237_q/2,p1237/6,p1237_t/2]).

:- set_prolog_flag(optimise, true).
p1238(X,Y,-9223372036854775808) :- Y = f(f(C)), !.
p1238(X,Y,C) :- Y = g([C,1.0|A],-7r5), compare(B, B, f(A)), Y = [f,'A b'|B], X = B.
sodp_prog(1238, head, [f(U),Y,Z,U,W], p1238(f(U),Y,Z), [p1238/3]).

:- set_prolog_flag(optimise, true).
p1239_q("ab",[]).
p1239_q([x],f(a)).
p1239_q([],a).
p1239(['A b'|C],f(f(123456789012345678901234567890))) :- (p1239_q(B,B) *-> B is max(truncate(C),(1 * 7)) ; p1239_q(B,A)).
p1239(g(f(A),g(C,B)),A) :- catch((((1.5 =:= (2.5 // A), !) -> (B \=@= -0.0 -> B is integer((A mod 2)) ; A \== C) ; \+ (p1239_q(1,C)))), error(E,_), (p1239_q(B,C))).
sodp_prog(1239, random, [X,Y], p1239(X,Y), [p1239_q/2,p1239/2]).

:- set_prolog_flag(optimise, true).
p1240_q(b,1).
p1240_q(123456789012345678901234567890,b) :- !.
p1240_q([x],c).
p1240_q([],Y) :- fail.
p1240(f,C) :- p1240_q(A,C).
p1240(B,C) :- \+ ((p1240_q(C,B), (p1240_q(1,A), true))).
sodp_prog(1240, random, [X,Y], p1240(X,Y), [p1240_q/2,p1240/2]).

:- set_prolog_flag(optimise, true).
p1241(0,A,B,R) :- R is max(B,(A << -1)).
p1241(1,A,B,R) :- C = succ_x(A), D is C + 1, R is B, R2 = D.
sodp_prog(1241, arith, [N,R], p1241(N,3,-1,R), [p1241/4]).

:- set_prolog_flag(optimise, true).
p1242_q(1.0,f(b)).
p1242_q([],123456789012345678901234567890) :- fail.
p1242_q(g(a,b),c).
p1242_q(f(b),[x]).
p1242(B,A) :- catch((p1242_q(B,A)), _, (p1242_q(B,B))).
p1242(A,C) :- A = f(f(f('A b'))), ((B = f(1), max(e,B) =\= C) ; p1242_q(A,A)).
p1242(B,C) :- B = "ab", (call((call(;, p1242_q(C,_), true))) *-> call((findall(B, (p1242_q(B,_)), A))) ; (p1242_q(A,A) ; !, (p1242_q(B,A), C = C))).
sodp_prog(1242, random, [X,Y], p1242(X,Y), [p1242_q/2,p1242/2]).

:- set_prolog_flag(optimise, true).
p1243_e(a,a,3).
p1243_e(a,b,4).
p1243_e(b,b,1).
:- table p1243_t(+,+,last).
p1243_t(X,Y,D) :- p1243_e(X,Y,D).
p1243(L) :- findall(X-Y-D, p1243_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1243, tabled, [L], p1243(L), [p1243_e/3,p1243/1]).

:- set_prolog_flag(optimise, false).
p1244_q(f(f(c)),Y).
p1244_q(X,1.0) :- var(X).
p1244(A,A) :- ((((B mod C) =\= C, p1244_q(f(a),A)) ; (B \== 2, C = -0.0)), ((B \= g(f,1.5) -> compare(B, A, 1) ; A = 1) ; p1244_q(A,B))).
sodp_prog(1244, random, [X,Y], p1244(X,Y), [p1244_q/2,p1244/2]).

:- set_prolog_flag(optimise, true).
p1245_q(123456789012345678901234567890,1r3).
p1245_q(1,Y) :- !.
p1245_q([x],a).
p1245_q(f(X),b) :- nonvar(X).
p1245(C,B) :- ((!, A \= _), findall(C, ((B /\ B) =:= nan), A)).
p1245(-0.0,f(g(C,f))) :- throw(ball(C)).
p1245(C,f(B)) :- \+ ((B = g(f(C),C) *-> true ; !)).
sodp_prog(1245, random, [X,Y], p1245(X,Y), [p1245_q/2,p1245/2]).

:- set_prolog_flag(optimise, false).
p1246_q(a,c).
p1246_q("ab",[x]).
p1246([1,[A|A]],A) :- A = C, call((fail ; !, p1246_q(C,C))).
p1246(B,A) :- \+ ((\+ (p1246_q(B,_)), (C = "ab" -> p1246_q(A,_) ; !))).
p1246(g(f(B),f(1)),A) :- B = C, (\+ (!) -> (p1246_q(1,C) ; !, B = g(A,g(A,'A b')))).
sodp_prog(1246, random, [X,Y], p1246(X,Y), [p1246_q/2,p1246/2]).

:- set_prolog_flag(optimise, true).
p1247_q(f(f(c)),[x]).
p1247_q(1,123456789012345678901234567890).
p1247_q([X|_],[]).
p1247_q(a,a) :- true.
p1247(C,C) :- ((A is ((1 mod 0) /\ (C // inf)), p1247_q(C,_)) -> (A is nan, C == 'A b')).
p1247(g(g(_,A),g(C,_)),C) :- B = h(h(C,f(A),f(-0.0)),0,h(g(C,c),123456789012345678901234567890,h(1.5,A,C))), ((!, A @> f("ab")), (C =@= g(h(-9223372036854775808,C,"ab"),2) ; B \== h(h(C,C,B),[B,A,f],B))).
p1247(f(1.5),f(B)) :- throw(ball(C)).
sodp_prog(1247, random, [X,Y], p1247(X,Y), [p1247_q/2,p1247/2]).

:- set_prolog_flag(optimise, true).
p1248(0,A,B,R) :- catch(R is 1, error(E,C), R = caught(E,C)).
p1248(1,A,B,R) :- R is 7.
sodp_prog(1248, arith, [N,R], p1248(N,-7,5,R), [p1248/4]).

:- set_prolog_flag(optimise, false).
p1249_q(2,_).
p1249_q(X,a) :- var(X).
p1249_q([X|_],c) :- !.
p1249(h(a,b,c),h(_,_,d),0) :- true.
p1249(123456789012345678901234567890,a,1) :- true.
sodp_prog(1249, index, [K,V,I,Z], p1249(K,V,I), [p1249_q/2,p1249/3]).

:- set_prolog_flag(optimise, true).
p1250(A,B,C) :- catch((nb_setval(p1250_k, A), nb_delete(p1250_k2), nb_current(p1250_k, C), nb_delete(p1250_k)), error(E,_), C = e(E)).
p1250(x,y,z).
sodp_prog(1250, global, [A,B,C], p1250(A,B,C), [p1250/3]).

:- set_prolog_flag(optimise, false).
p1251_q("ab",c).
p1251_q(c,1.0).
p1251_q([],Y).
p1251_q(a,b).
p1251(f(['A b',0,1]),C) :- findall(A, (p1251_q(A,A)), L).
p1251(B,B) :- A = f(g(f(B),f(C))), \+ (throw(oops)).
sodp_prog(1251, random, [X,Y], p1251(X,Y), [p1251_q/2,p1251/2]).

:- set_prolog_flag(optimise, false).
p1252_q(g(a,b),1r3).
p1252_q(g(a,b),1r3) :- !.
p1252(1,f(f(c))) :- A = A, ((A is B ; !, fail), (p1252_q(C,B), C is 3)).
p1252(B,A) :- A = B, (fail *-> p1252_q(1,C) ; compare(A, A, f(1r3))).
sodp_prog(1252, random, [X,Y], p1252(X,Y), [p1252_q/2,p1252/2]).

:- set_prolog_flag(optimise, false).
p1253_q(1,c).
p1253_q(2,123456789012345678901234567890).
p1253(f(A),A) :- (\+ ((compare(B, C, f) -> C = f(f(B)))) ; !, ((p1253_q(C,B), compare(A, B, f(C))) ; (p1253_q(f(a),C) -> p1253_q(a,B) ; !))).
sodp_prog(1253, random, [X,Y], p1253(X,Y), [p1253_q/2,p1253/2]).

:- set_prolog_flag(optimise, false).
p1254_q(a,f(a)).
p1254_q(2,_) :- fail.
p1254(1.0,C) :- (call((is_list(B))) *-> \+ (p1254_q(A,C)) ; catch((p1254_q(B,_)), ball(E), (C == 'A b'))).
p1254(B,f(h(-7r5,C,B))) :- (!, compare(A, B, f(C))).
p1254(g([B,A|A],f(_)),f(2)) :- \+ ((throw(A), (C is float(1) ; p1254_q(1,A)))).
sodp_prog(1254, random, [X,Y], p1254(X,Y), [p1254_q/2,p1254/2]).

:- set_prolog_flag(optimise, false).
p1255_q(_,f(f(c))).
p1255_q(g(a,b),_).
p1255([H|T],a,R), X \== Y => R = H-T.
p1255(f(a),_,R), p1255_q(X,_) => (R = 1 ; R = 2).
sodp_prog(1255, ssu, [7,K,R,Z,W], p1255(7,K,R), [p1255_q/2,p1255/3]).

:- set_prolog_flag(optimise, false).
p1256_q(_,_).
p1256_q(b,f(b)) :- !.
p1256_q([X|_],2).
p1256(A,A) :- (p1256_q(A,_) -> p1256_q(C,B) ; compare(B, A, f(-1))).
p1256(C,B) :- (ground(C) -> var(C) ; p1256_q(1,_)).
sodp_prog(1256, random, [X,Y], p1256(X,Y), [p1256_q/2,p1256/2]).

:- set_prolog_flag(optimise, true).
p1257_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1257_w(_) :- true.
p1257_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p1257_h(K, O) ; Out = [B|O], p1257_h(K, O) ).
p1257(O,Os,E,B) :- catch(p1257_h(p1257_w([2,1]), O), E, true).
sodp_prog(1257, shift, [O,Os,E,B], p1257(O,Os,E,B), [p1257/4,p1257_w/1,p1257_h/2]).

:- set_prolog_flag(optimise, true).
p1258_q(f(b),a).
p1258_q(X,[]) :- var(X).
p1258_q([x],"ab").
p1258_q("ab",1).
p1258(B,C) :- B = f(C), ((p1258_q(_,A) ; !, B is A) ; !, throw(oops)).
p1258(A,C) :- A = -1, (p1258_q(A,_) ; p1258_q(f(a),C)).
p1258(A,C) :- B = h(g(g(B,A),f(A)),h(C,g(1r3,1),h(1,A,B)),h(f,h(A,"",B),B)), (p1258_q(A,A), (call((A = B)) *-> (p1258_q(a,C) ; A = C) ; p1258_q(A,B))).
sodp_prog(1258, random, [X,Y], p1258(X,Y), [p1258_q/2,p1258/2]).

:- set_prolog_flag(optimise, true).
p1259_q([X|_],c) :- fail.
p1259_q(a,[x]).
p1259(B,B) :- (throw(ball(_)) -> (string(C) -> true) ; p1259_q(A,_)).
sodp_prog(1259, random, [X,Y], p1259(X,Y), [p1259_q/2,p1259/2]).

:- set_prolog_flag(optimise, true).
p1260_q(f(b),"ab").
p1260_q(X,g(a,b)) :- nonvar(X).
p1260_q(X,"ab") :- nonvar(X).
p1260_t(A,B) :- succ(A, 0).
p1260_t(A,B) :- p1260_q(A,B), succ(A, 0).
p1260(X,Y,E,C,L,Z) :- catch(findall(X-Y, p1260_t(X,Y), L), E, true).
sodp_prog(1260, exc, [X,Y,E,C,L,Z], p1260(X,Y,E,C,L,Z), [p1260_q/2,p1260/6,p1260_t/2]).

:- set_prolog_flag(optimise, false).
p1261(X,Y,f(f([C,B,C]))) :- A = "", A = f(B), Y = A, X = 1.
p1261(X,Y,C) :- Y = g(h(_,C,A),f(B)), X = [f('A b'),f,123456789012345678901234567890], Y = [123456789012345678901234567890,g(2,C),h(C,[],1)|B].
p1261(X,Y,C) :- X = h([-0.0],f(B),g(B,"")), A = [f(B),123456789012345678901234567890], Y = f(f(B)), A = [A,g(C,0)|A].
sodp_prog(1261, head, [[U|W],1,Z,U,W], p1261([U|W],1,Z), [p1261/3]).

:- set_prolog_flag(optimise, false).
p1262_q(X,c) :- var(X).
p1262_q([X|_],g(a,b)).
p1262_q(c,f(f(c))) :- true.
p1262(B,1.5) :- B = [f(C)], (C \= A -> p1262_q(B,B)).
p1262(1.5,g(g(B,A),17)) :- C = g([1.5,-1,1.0],B), (p1262_q(C,A) -> p1262_q(C,_) ; compare(B, B, C)).
sodp_prog(1262, random, [X,Y], p1262(X,Y), [p1262_q/2,p1262/2]).

:- set_prolog_flag(optimise, true).
p1263(0,A,B,R) :- 1 > min((2 * A),(B - 3)), R is 3.
p1263(1,A,B,R) :- C = cot(A), D is C + 1, R is 2, R2 = D.
p1263(2,A,B,R) :- R is abs((integer(B) /\ \(B))).
sodp_prog(1263, arith, [N,R], p1263(N,3,0,R), [p1263/4]).

:- set_prolog_flag(optimise, false).
p1264(0,A,B,R) :- R is a.
p1264(1,A,B,R) :- catch(R is ((7 << 3) << 1), error(E,C), R = caught(E,C)).
p1264(2,A,B,R) :- R is (0 xor 7).
p1264(3,A,B,R) :- gcd(min(2.5,B),(1 >> 7)) > (1 / B), R is nan.
sodp_prog(1264, arith, [N,R], p1264(N,2.5,2,R), [p1264/4]).

:- set_prolog_flag(optimise, false).
p1265(X,Y,-9223372036854775808) :- Y = g(f,f(A)), Y = A, C is 2.
p1265(X,Y,B) :- A @> [h(A,A,B)|C], X = f(h(A,A,C)).
sodp_prog(1265, head, [X,g(U,W),Z,U,W], p1265(X,g(U,W),Z), [p1265/3]).

:- set_prolog_flag(optimise, false).
p1266_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1266_w(_) :- true.
p1266_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1266_h(K, O) ; Out = [B|O], p1266_h(K, O) ).
p1266(O,Os,E,B) :- (p1266_h(p1266_w([a,f(B),a]), O), !).
sodp_prog(1266, shift, [O,Os,E,B], p1266(O,Os,E,B), [p1266/4,p1266_w/1,p1266_h/2]).

:- set_prolog_flag(optimise, true).
p1267(0,A,B,R) :- catch(R is (max((A >> 2.5),2.5) xor 7), error(E,C), R = caught(E,C)).
p1267(1,A,B,R) :- R is a.
sodp_prog(1267, arith, [N,R], p1267(N,1,0,R), [p1267/4]).

:- set_prolog_flag(optimise, true).
p1268_t(X,Y) :- X = f(Y), Y \= X.
p1268(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p1268_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(1268, flags, [R,E], p1268(R,E), [p1268/2,p1268_t/2]).

:- set_prolog_flag(optimise, true).
p1269_e(a,a,4).
p1269_e(b,a,2).
p1269_e(b,b,2).
p1269_e(c,b,4).
:- table p1269_t/2.
p1269_t(X,Y) :- p1269_e(X,Y,_).
p1269_t(X,Y) :- p1269_t(X,Z), p1269_e(Z,Y,_).
p1269(L) :- findall(X-Y, (p1269_t(X,Y)), L0), sort(L0, L).
p1269_c(X,Y) :- p1269_t(a,Y).
sodp_prog(1269, tabled, [L,M], (p1269(L), findall(X-Y, p1269_c(X,Y), M0), sort(M0,M)), [p1269_e/3,p1269/1]).

:- set_prolog_flag(optimise, true).
p1270_q(1.0,f(a)).
p1270_q(g(X,X),c) :- true.
p1270_q(f(b),1).
p1270_q([],1.0).
p1270(123456789012345678901234567890,C) :- B = B, ((A = C, var(A)), (B is 100000000000000000000, B = B)).
p1270(C,g(f(C),f(A))) :- \+ (call(->, p1270_q(C,_), true)).
sodp_prog(1270, random, [X,Y], p1270(X,Y), [p1270_q/2,p1270/2]).

:- set_prolog_flag(optimise, false).
p1271_q(c,f(f(c))).
p1271_q([x],b).
p1271("ab",Z,R) => throw(ball(X)).
p1271([],_,R), integer(X) => R = H-T.
p1271([H|T],K,R), p1271_q(X,_) => R = f(X,Y).
p1271(g(X,Y),K,R) => (R = 1 ; R = 2).
sodp_prog(1271, ssu, [b,K,R,Z,W], p1271(b,K,R), [p1271_q/2,p1271/3]).

:- set_prolog_flag(optimise, false).
p1272_q(a,c).
p1272_q(1.0,a) :- fail.
p1272_q(X,f(f(c))) :- var(X).
p1272_q(123456789012345678901234567890,1.0).
p1272("ab",g(C,f(1))) :- p1272_q(B,_).
sodp_prog(1272, random, [X,Y], p1272(X,Y), [p1272_q/2,p1272/2]).

:- set_prolog_flag(optimise, true).
p1273_q(X,f(b)) :- var(X).
p1273_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, p1273_q(a,X), true), X > 1.
p1273_i(last,_,_,_,_).
p1273(X,S,C,Ex,Z,L,B) :- catch(once(p1273_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1273, cleanup, [X,S,C,Ex,Z,L,B], p1273(X,S,C,Ex,Z,L,B), [p1273_q/2,p1273/7,p1273_i/5]).

:- set_prolog_flag(optimise, true).
p1274_q(f(b),1).
p1274_q(X,1r3) :- nonvar(X).
p1274(1,Z,R), integer(X) => R = H-T.
p1274(g(X,Y),_,R), X > 0 => R = X.
sodp_prog(1274, ssu, ["ab",K,R,Z,W], p1274("ab",K,R), [p1274_q/2,p1274/3]).

:- set_prolog_flag(optimise, false).
p1275_q(_,_).
p1275_q([],b).
p1275_q(f(a),f(b)).
p1275_q(1,2).
p1275(f(f(X)),[H|T],0).
p1275(123456789012345678901234567890,g(a,X),1).
p1275([],[a,b|T],2) :- p1275_q(a,_).
p1275([H|T],f(X),3).
p1275(f(f(X)),X,4) :- true.
sodp_prog(1275, index, [K,V,I,Z], p1275(K,V,I), [p1275_q/2,p1275/3]).

:- set_prolog_flag(optimise, false).
p1276_e(a,a,4).
p1276_e(a,d,4).
p1276_e(c,b,3).
p1276_e(c,d,2).
:- table p1276_t/1, p1276_u/1.
p1276_t(X) :- p1276_e(X,Y,_), tnot(p1276_t(Y)).
p1276_u(X) :- member(X,[a,b]), tnot(p1276_u(X)).
p1276(X,T) :- member(X,[a,b,c,d]), call_delays(p1276_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1276, tabled, [X,T], p1276(X,T), [p1276_e/3,p1276/2]).

:- set_prolog_flag(optimise, true).
p1277_q("ab",c) :- true.
p1277_q(1.0,g(a,b)).
p1277_q("ab",1).
p1277_q(1.0,f(f(c))).
p1277(123456789012345678901234567890,"ab",0) :- p1277_q(a,_).
p1277(1,X,1) :- !.
sodp_prog(1277, index, [K,V,I,Z], p1277(K,V,I), [p1277_q/2,p1277/3]).

:- set_prolog_flag(optimise, false).
p1278_q(X,1r3) :- nonvar(X).
p1278_q(g(a,b),a).
p1278_q(_,123456789012345678901234567890).
p1278_q(123456789012345678901234567890,"ab").
p1278_q(_,[]).
p1278([H|T],123456789012345678901234567890,0) :- true.
p1278("ab",123456789012345678901234567890,1).
p1278(1r3,1r3,2) :- true.
p1278([H|T],h(_,_,d),3).
p1278(h(_,_,d),g(X,b),4) :- true.
sodp_prog(1278, index, [K,V,I,Z], p1278(K,f(a),I), [p1278_q/2,p1278/3]).

:- set_prolog_flag(optimise, true).
p1279(0,A,B,R) :- R is 3, R == R, T is R.
p1279(1,A,B,R) :- R is (A xor A).
p1279(2,A,B,R) :- ( R is abs((msb(0) << 0)) -> true ; R = no ).
sodp_prog(1279, arith, [N,R], p1279(N,_,2,R), [p1279/4]).

:- set_prolog_flag(optimise, false).
p1280_q([X|_],2).
p1280_q(a,[x]) :- true.
p1280_q([],[x]) :- true.
p1280_q(a,1.0).
p1280(-1,C) :- B = f(B), \+ ((\+ (compare(C, A, g(A,C))) -> (p1280_q(B,_) -> B = 17) ; p1280_q(B,_))).
sodp_prog(1280, random, [X,Y], p1280(X,Y), [p1280_q/2,p1280/2]).

:- set_prolog_flag(optimise, true).
p1281_q("ab",f(a)).
p1281_q([],f(f(c))).
p1281_q(_,1) :- true.
p1281_q([],1) :- !.
p1281(X,a,0).
p1281([],g(X,b),1) :- !.
sodp_prog(1281, index, [K,V,I,Z], p1281([a,b,c],V,I), [p1281_q/2,p1281/3]).

:- set_prolog_flag(optimise, true).
p1282_e(a,d,1).
p1282_e(b,a,2).
p1282_e(b,b,1).
p1282_e(b,d,4).
p1282_e(d,a,5).
p1282_e(d,c,4).
:- table p1282_t/2 as subsumptive.
p1282_t(X,Y) :- p1282_e(X,Y,_).
p1282_t(X,Y) :- p1282_e(X,Z,_), p1282_t(Z,Y).
p1282(L,M) :- findall(x, p1282_t(_,b), L), findall(Y, p1282_t(a,b), M0), sort(M0, M).
sodp_prog(1282, tabled, [L,M], p1282(L,M), [p1282_e/3,p1282/2]).

:- set_prolog_flag(optimise, true).
p1283_q(a,"ab").
p1283_q([],Y).
p1283_q(X,1) :- var(X).
p1283_q(_,[]).
p1283(C,-0.0) :- (\+ (compare(A, C, _)), (!, p1283_q(1,_))).
sodp_prog(1283, random, [X,Y], p1283(X,Y), [p1283_q/2,p1283/2]).

:- set_prolog_flag(optimise, false).
p1284_q(123456789012345678901234567890,"ab") :- fail.
p1284_q("ab",1.0).
p1284(B,A) :- A = f(B), throw(ball(_)).
p1284(g(g(B,C),f(B)),C) :- A = 17, call((\+ ((!, float(B))))).
p1284(_,B) :- ((B = h(f(A),B,'A b') *-> C is -5 ; C @=< -1), (B == [g(B,c),f(2),'A b'] ; fail)).
sodp_prog(1284, random, [X,Y], p1284(X,Y), [p1284_q/2,p1284/2]).

:- set_prolog_flag(optimise, true).
p1285_q(f(X),2) :- var(X).
p1285_q([],1r3).
p1285(C,B) :- A = f(f(C)), ((p1285_q(a,C), C is 3) ; p1285_q(B,_)).
p1285(A,C) :- (catch((compare(A, C, f(B))), _, (true)) ; (p1285_q(C,C) -> p1285_q(A,C) ; C = f(g(-0.0,A)))).
sodp_prog(1285, random, [X,Y], p1285(X,Y), [p1285_q/2,p1285/2]).

:- set_prolog_flag(optimise, true).
p1286(X,Y,C) :- !, callable(C), X = f(C).
p1286(X,Y,A) :- integer(B), X = f(f(C)), Y = B.
p1286(X,Y,B) :- 100 =< max(1,1), Y = h(f(C),f(f),[b]), A = g(1.5,h(c,B,C)).
sodp_prog(1286, head, [X,-0.0,Z,U,W], p1286(X,-0.0,Z), [p1286/3]).

:- set_prolog_flag(optimise, false).
p1287_q(c,f(f(c))).
p1287_q(g(X,X),c).
p1287_q([],1) :- !.
p1287_q(_,c).
p1287(B,[]) :- catch(((B @=< f(-9223372036854775808), callable(C))), error(E,_), ((p1287_q(f(a),C), p1287_q(_,C)))).
sodp_prog(1287, random, [X,Y], p1287(X,Y), [p1287_q/2,p1287/2]).

:- set_prolog_flag(optimise, true).
p1288_q(f(a),[x]).
p1288_q([],f(f(c))).
p1288_q(g(a,b),f(b)).
p1288_q("ab",2).
p1288_q([],1r3).
p1288(f(b),[a],0) :- true.
p1288([],[H|T],1).
p1288(f(b),[H|T],2).
p1288(g(X,b),g(a,X),3).
sodp_prog(1288, index, [K,V,I,Z], p1288(1.0,V,I), [p1288_q/2,p1288/3]).

:- set_prolog_flag(optimise, false).
p1289_q(b,f(b)).
p1289_q([x],1) :- !.
p1289_q(b,1).
p1289_q(1r3,1) :- !.
p1289(f(f("")),f(B)) :- throw(ball(C)).
p1289(1.5,_) :- ((B is -(C) ; compare(C, A, g(B,A))) ; (p1289_q(C,C), 2.5 =< 2)).
sodp_prog(1289, random, [X,Y], p1289(X,Y), [p1289_q/2,p1289/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1290_d/1.
p1290_d(0).
p1290_d(1).
p1290_d(2).
p1290(X,M) :- p1290_d(X), retract(p1290_d(X)), findall(Y, p1290_d(Y), M).
sodp_prog(1290, luv, [L,M], p1290(L,M), [p1290/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1291_d/1.
p1291_d(0).
p1291_d(1).
p1291_d(2).
p1291_d(3).
p1291(L,M) :- findall(R-X, (clause(p1291_d(X), true, R0), true, (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p1291_d(Y), M).
sodp_prog(1291, luv, [L,M], p1291(L,M), [p1291/2]).

:- set_prolog_flag(optimise, false).
p1292_q([],[]).
p1292_q(g(X,X),a) :- nonvar(X).
p1292_q(_,2).
p1292_q(b,f(f(c))).
p1292(f(1),a) :- B = C, call((((! ; !, 7 >= (0 ** -1)) ; !, (C = h(f('A b'),C,f(C)), B == 1.5)))).
p1292(h([17],f(B),[]),C) :- ((compare(C, B, B) -> compound(B)) -> ignore((p1292_q(B,A)))).
sodp_prog(1292, random, [X,Y], p1292(X,Y), [p1292_q/2,p1292/2]).

:- set_prolog_flag(optimise, true).
p1293_q(g(X,X),"ab").
p1293_q(f(X),"ab").
p1293_q(_,"ab") :- fail.
p1293(a,"") :- catch((call(((B is C, callable(A))))), _, (((compare(B, B, [0|B]) -> p1293_q(A,B) ; C = f) *-> (compare(B, A, [B,c,b]) ; A = -1) ; (B =@= f(C), (2.5 >> max_tagged_integer) >= (pi + -5))))).
p1293(g(g(B,C),h(C,-1,B)),f(g(A,A))) :- throw(ball(_)).
p1293(g(g(A,A),[17,B,1.0]),C) :- (C is ((0 mod C) /\ (3 // C)) -> B = h('A b',[b,C|C],g(C,A)) ; p1293_q(f(a),A)).
sodp_prog(1293, random, [X,Y], p1293(X,Y), [p1293_q/2,p1293/2]).

:- set_prolog_flag(optimise, false).
p1294_q(X,_) :- nonvar(X).
p1294_q(c,f(a)) :- fail.
p1294_q(2,f(f(c))).
p1294_q("ab","ab") :- !.
p1294_q(123456789012345678901234567890,[]).
p1294(X,f(f(X)),0) :- true.
p1294(f(a),1r3,1).
p1294([H|T],f(a),2) :- p1294_q(a,_).
p1294([H|T],1,3) :- p1294_q(a,_).
p1294(123456789012345678901234567890,h(a,b,c),4) :- p1294_q(a,_).
sodp_prog(1294, index, [K,V,I,Z], p1294(h(Z,b,d),1,I), [p1294_q/2,p1294/3]).

:- set_prolog_flag(optimise, true).
p1295(0,A,B,R) :- 2 < gcd(A,(inf >> 100)), R is 2.
p1295(1,A,B,R) :- R is min(-5,(7 ^ 3)).
p1295(2,A,B,R) :- (\(B) - (B - 2.5)) =< ((1 /\ max_tagged_integer) - A), R is 100.
sodp_prog(1295, arith, [N,R], p1295(N,100000000000000000000,2,R), [p1295/4]).

:- set_prolog_flag(optimise, true).
p1296_q(123456789012345678901234567890,1).
p1296_q(1r3,b) :- !.
p1296_q(X,"ab") :- nonvar(X).
p1296_q(c,[]).
p1296(-1,h(f(2),f(B),B)) :- findall(C, ((findall(B, (B is gcd(100,(C / A))), A), (var(B) -> p1296_q(C,C)))), C).
sodp_prog(1296, random, [X,Y], p1296(X,Y), [p1296_q/2,p1296/2]).

:- set_prolog_flag(optimise, true).
p1297_q(1.0,Y).
p1297_q(X,"ab") :- nonvar(X).
p1297(1.0,a,R) => R = H-T.
p1297(1.0,_,R) => throw(ball(X)).
p1297(X,Z,R), X \== Y => R = H-T.
p1297(g(X,X),_,R), X = Y => R = X.
sodp_prog(1297, ssu, [f(a),K,R,Z,W], p1297(f(a),K,R), [p1297_q/2,p1297/3]).

:- set_prolog_flag(optimise, true).
p1298_q([x],1) :- !.
p1298_q(b,c) :- true.
p1298_q(b,"ab").
p1298(B,f('A b')) :- p1298_q(C,A).
p1298(A,[_,C,C]) :- throw(ball(_)).
p1298(A,f(f(C))) :- A = B, (throw(ball(_)), throw(oops)).
sodp_prog(1298, random, [X,Y], p1298(X,Y), [p1298_q/2,p1298/2]).

:- set_prolog_flag(optimise, false).
p1299_q("ab",f(a)).
p1299_q(g(a,b),[]).
p1299_q("ab",g(a,b)).
p1299_q(c,g(a,b)).
p1299_q(f(X),a).
p1299_q(a,c).
p1299([a,b|T],f(X),0) :- true.
p1299(h(_,_,d),[a],1) :- !.
p1299(X,[],2) :- p1299_q(a,_).
p1299(a,_,3).
sodp_prog(1299, index, [K,V,I,Z], p1299(g(a,Z),[a,b,c],I), [p1299_q/2,p1299/3]).

:- set_prolog_flag(optimise, false).
p1300_q(a,f(f(c))) :- true.
p1300_q(f(b),"ab").
p1300_q("ab",123456789012345678901234567890).
p1300_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), external_exception(Ex), throw(from_cleanup)), !.
p1300_i(last,_,_,_,_).
p1300(X,S,C,Ex,Z,L,B) :- catch((p1300_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1300, cleanup, [X,S,C,Ex,Z,L,B], p1300(X,S,C,Ex,Z,L,B), [p1300_q/2,p1300/7,p1300_i/5]).

:- set_prolog_flag(optimise, false).
p1301_q(f(f(c)),123456789012345678901234567890).
p1301_q(f(X),[]).
p1301_q(f(f(c)),2).
p1301(A,B) :- (call((p1301_q(A,_), !)), \+ (findall(B, (p1301_q(1,A)), B))).
p1301(1.0,A) :- throw(ball(B)).
sodp_prog(1301, random, [X,Y], p1301(X,Y), [p1301_q/2,p1301/2]).

:- set_prolog_flag(optimise, true).
p1302_e(a,b,5).
p1302_e(c,a,2).
:- table p1302_t/1, p1302_u/1.
p1302_t(X) :- p1302_e(X,Y,_), tnot(p1302_t(Y)).
p1302_u(X) :- member(X,[a,b]), tnot(p1302_u(X)).
p1302(X,T) :- member(X,[a,b,c,d]), call_delays(p1302_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1302, tabled, [X,T], p1302(X,T), [p1302_e/3,p1302/2]).

:- set_prolog_flag(optimise, false).
p1303_q(X,2) :- nonvar(X).
p1303_q(f(X),[]).
p1303_q([X|_],f(b)).
p1303(B,B) :- (B = g('A b',g(B,_)), fail).
sodp_prog(1303, random, [X,Y], p1303(X,Y), [p1303_q/2,p1303/2]).

:- set_prolog_flag(optimise, false).
p1304_e(a,b,5).
p1304_e(b,a,5).
p1304_e(b,b,3).
:- table p1304_t/2.
p1304_t(X,Y) :- p1304_e(X,Y,_).
p1304_t(X,Y) :- p1304_e(X,Z,_), p1304_t(Z,Y).
p1304(L) :- findall(X-Y, (p1304_t(X,Y)), L0), sort(L0, L).
p1304_c(X,Y) :- p1304_t(X,Y).
sodp_prog(1304, tabled, [L,M], (p1304(L), findall(X-Y, p1304_c(X,Y), M0), sort(M0,M)), [p1304_e/3,p1304/1]).

:- set_prolog_flag(optimise, true).
p1305(X,Y,C) :- Y = A, (100 - 100) > 3, Y = g(C,C).
p1305(X,Y,[[2,g(1r3,B)]]) :- Y = 'A b', Y = h(f(C),B,a), X = -1, !, (3 div C) =:= 100.
p1305(X,Y,B) :- A = f(h([],1,b)), C @< A, !.
sodp_prog(1305, head, [[U|W],g(U,W),Z,U,W], p1305([U|W],g(U,W),Z), [p1305/3]).

:- set_prolog_flag(optimise, false).
p1306_q(f(f(c)),g(a,b)).
p1306_q(f(b),[x]).
p1306([g(C,C)],A) :- ((p1306_q(C,_), C is ((-5 << 3) * truncate(0))), (G1 = (p1306_q(A,C), !), call(G1))).
sodp_prog(1306, random, [X,Y], p1306(X,Y), [p1306_q/2,p1306/2]).

:- set_prolog_flag(optimise, true).
p1307_q(_,"ab").
p1307_q(123456789012345678901234567890,[x]).
p1307_q([x],Y) :- fail.
p1307(C,A) :- C = [C,2], ((true, !), (! -> C = h(B,A,f(-0.0)) ; p1307_q(1,A))).
p1307(B,C) :- ((C \= f([1|A]) ; !, p1307_q(_,_)), \+ (p1307_q(B,A))).
p1307(C,f('A b')) :- (p1307_q(A,A) -> (true -> ! ; p1307_q(_,_))).
sodp_prog(1307, random, [X,Y], p1307(X,Y), [p1307_q/2,p1307/2]).

:- set_prolog_flag(optimise, true).
p1308(X,Y,B) :- !, Y = C, A is (-5 xor (3 * 1)).
p1308(X,Y,A) :- !, A = A.
sodp_prog(1308, head, [X,g(U,W),Z,U,W], p1308(X,g(U,W),Z), [p1308/3]).

:- set_prolog_flag(optimise, false).
p1309_q(f(a),a).
p1309_q(_,123456789012345678901234567890).
p1309_q(f(b),f(a)).
p1309_t(A,B) :- call(A).
p1309_t(A,B) :- true, arg(x, A, B).
p1309(X,Y,E,C,L,Z) :- catch(\+ p1309_t(X,Y), E, true).
sodp_prog(1309, exc, [X,Y,E,C,L,Z], p1309(X,Y,E,C,L,Z), [p1309_q/2,p1309/6,p1309_t/2]).

:- set_prolog_flag(optimise, false).
p1310_q(f(a),c).
p1310_q(c,[x]).
p1310_q(b,Y).
p1310_q("ab",g(a,b)).
p1310(A,b) :- ((C is 0 ; true), p1310_q(B,C)).
sodp_prog(1310, random, [X,Y], p1310(X,Y), [p1310_q/2,p1310/2]).

:- set_prolog_flag(optimise, false).
p1311_q(1.0,1r3).
p1311_q(a,f(f(c))).
p1311_q(1.0,1r3).
p1311_q(f(X),[x]) :- fail.
p1311_q(1,1r3).
p1311(f(a),123456789012345678901234567890,0).
p1311(1r3,h(a,b,c),1).
sodp_prog(1311, index, [K,V,I,Z], p1311(c,V,I), [p1311_q/2,p1311/3]).

:- set_prolog_flag(optimise, false).
p1312_q([x],Y).
p1312_q("ab",f(f(c))).
p1312_q(X,2) :- nonvar(X).
p1312([g("ab",A)],C) :- throw(ball(_)).
p1312(C,'A b') :- B = [A], (compare(C, B, 1) -> p1312_q(a,_) ; true).
sodp_prog(1312, random, [X,Y], p1312(X,Y), [p1312_q/2,p1312/2]).

:- set_prolog_flag(optimise, true).
p1313_q(c,123456789012345678901234567890) :- fail.
p1313_q(f(a),_).
p1313_q("ab",c) :- fail.
p1313(123456789012345678901234567890,123456789012345678901234567890,0) :- true.
p1313(h(_,_,d),h(a,b,c),1) :- true.
p1313(f(f(X)),[a,b|T],2) :- true.
p1313(X,[H|T],3).
p1313(X,g(X,b),4) :- true.
sodp_prog(1313, index, [K,V,I,Z], p1313(K,V,I), [p1313_q/2,p1313/3]).

:- set_prolog_flag(optimise, true).
p1314(0,A,B,R) :- R is ((\(3) // 2.5) xor (A / (7 * 7))).
p1314(1,A,B,R) :- R is (1 // gcd((-5 ** -1),B)).
sodp_prog(1314, arith, [N,R], p1314(N,2.5,0.0,R), [p1314/4]).

:- set_prolog_flag(optimise, false).
p1315_q(f(a),c).
p1315_q(X,2) :- nonvar(X).
p1315_q([X|_],1).
p1315(g(g(b,A),[_]),g(-9223372036854775808,f(C))) :- (C = [C,[C,1r3,-0.0|B]] *-> true ; B = [C,B,f(f)]).
p1315([-0.0,[],""],A) :- B = 1.5, throw(oops).
sodp_prog(1315, random, [X,Y], p1315(X,Y), [p1315_q/2,p1315/2]).

:- set_prolog_flag(optimise, true).
p1316_q(f(b),[x]).
p1316_q(2,g(a,b)) :- !.
p1316_q(f(a),f(f(c))).
p1316_q([],c).
p1316_q(f(X),Y).
p1316_q(f(b),_).
p1316(1.0,[],0).
p1316(X,a,1) :- true.
p1316(123456789012345678901234567890,f(a),2) :- true.
p1316(a,f(f(X)),3) :- !.
p1316(1,f(a),4) :- p1316_q(a,_).
sodp_prog(1316, index, [K,V,I,Z], p1316(1.0,c,I), [p1316_q/2,p1316/3]).

:- set_prolog_flag(optimise, false).
p1317_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1317_w(_) :- true.
p1317_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p1317_h(K, O) ; Out = [B|O], p1317_h(K, O) ).
p1317(O,Os,E,B) :- p1317_h(p1317_w([1,2,3]), O).
sodp_prog(1317, shift, [O,Os,E,B], p1317(O,Os,E,B), [p1317/4,p1317_w/1,p1317_h/2]).

:- set_prolog_flag(optimise, true).
p1318_q(f(X),123456789012345678901234567890).
p1318_q(_,"ab").
p1318_q(c,b).
p1318_q(f(f(c)),f(f(c))).
p1318(B,B) :- ((0 - max_tagged_integer) >= (2.5 xor 0) ; A = 17).
p1318(A,B) :- C = a, ((\+ (compare(C, C, h(a,A,A))) ; (!, p1318_q(f(a),C))) ; !, findall(A, ((!, p1318_q(A,A))), B)).
sodp_prog(1318, random, [X,Y], p1318(X,Y), [p1318_q/2,p1318/2]).

:- set_prolog_flag(optimise, true).
p1319_e(a,a,3).
:- table p1319_t/2.
p1319_t(X,X) :- p1319_e(X,_,_).
p1319_t(X,Y) :- p1319_t(X,Z), p1319_t(Z,Y).
p1319(L) :- findall(X-Y, (p1319_t(X,Y)), L0), sort(L0, L).
p1319_c(X,Y) :- p1319_t(X,b).
sodp_prog(1319, tabled, [L,M], (p1319(L), findall(X-Y, p1319_c(X,Y), M0), sort(M0,M)), [p1319_e/3,p1319/1]).
