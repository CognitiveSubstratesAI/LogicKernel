% ORIGINAL: generated programs of test_s13oddprog_7_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, true).
p1980_q(a,c).
p1980_q([X|_],[]).
p1980_q(2,"ab").
p1980_q(1,"ab").
p1980(A,C) :- call((fail ; !, p1980_q(A,_))).
p1980(a,g(A,g(B,A))) :- ((C = f(g(C,C)) *-> atomic(B) ; (C ** 1) =< B), (atom(C) ; !, p1980_q(C,B))).
p1980(f(f(C)),B) :- A = g(2,f(f(1r3))), ((C is 2, A = g(f(B),[B,c,C])) -> ((B - B) < (100 mod 9223372036854775807) -> B \=@= f(['A b',A]) ; B is 2.5) ; (!, p1980_q(1,A))).
sodp_prog(1980, random, [X,Y], p1980(X,Y), [p1980_q/2,p1980/2]).

:- set_prolog_flag(optimise, false).
p1981_q(1,Y) :- true.
p1981_q(f(a),a) :- !.
p1981_q(b,[]).
p1981_q(g(X,X),b) :- !.
p1981(A,A) :- \+ (p1981_q(A,B)).
sodp_prog(1981, random, [X,Y], p1981(X,Y), [p1981_q/2,p1981/2]).

:- set_prolog_flag(optimise, false).
p1982_q(2,_).
p1982_q(f(b),_) :- true.
p1982_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), fail, fail), true, !.
p1982_i(last,_,_,_,_).
p1982(X,S,C,Ex,Z,L,B) :- catch((p1982_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1982, cleanup, [X,S,C,Ex,Z,L,B], p1982(X,S,C,Ex,Z,L,B), [p1982_q/2,p1982/7,p1982_i/5]).

:- set_prolog_flag(optimise, false).
p1983_q("ab",f(a)).
p1983_q(2,_).
p1983("ab",_,R), (X == a ; X == b) => R = f(X,Y).
p1983(1,a,R), (X == a ; X == b) => R = X.
sodp_prog(1983, ssu, [f(a),K,R,Z,W], p1983(f(a),K,R), [p1983_q/2,p1983/3]).

:- set_prolog_flag(optimise, true).
p1984_q(c,123456789012345678901234567890).
p1984_q(1r3,123456789012345678901234567890).
p1984_q("ab",g(a,b)).
p1984(h(_,_,d),b,0) :- !.
p1984(1r3,[a,b|T],1).
p1984(b,a,2).
p1984([a],X,3) :- true.
p1984(g(a,X),b,4).
sodp_prog(1984, index, [K,V,I,Z], p1984(K,h(Z,b,d),I), [p1984_q/2,p1984/3]).

:- set_prolog_flag(optimise, false).
p1985_q([],1).
p1985_q(1.0,c) :- !.
p1985_q(f(a),g(a,b)).
p1985(C,f(123456789012345678901234567890)) :- A = A, \+ (p1985_q(C,C)).
p1985(h(A,f(a),f(f)),[_|B]) :- C = [f(g(f,C))], (findall(C, ((B = 17 -> C = f([B,0,B]) ; C =@= f(1r3))), C) -> ((compound(B) *-> true ; !) ; !, throw(B)) ; (call((fail ; !, p1985_q(A,C))) ; !, throw(B))).
p1985([f(_),B,C|A],"ab") :- ((throw(A) ; (compare(A, B, [A,A|C]), C = [f("")])) -> call(((p1985_q(a,C), fail)))).
sodp_prog(1985, random, [X,Y], p1985(X,Y), [p1985_q/2,p1985/2]).

:- set_prolog_flag(optimise, false).
p1986(X,Y,A) :- Y = f(A), !, Y = h(g(A,17),1,[A,123456789012345678901234567890]), X = h(h(C,1r3,B),A,g(B,B)), A is (1 * sign(1)).
p1986(X,Y,h([f(C),g(C,1.5),[f|B]],123456789012345678901234567890,[f(A),f(-7r5),f(B)])) :- X = 1r3, X = f(B), X = f(B).
p1986(X,Y,A) :- B = C, X = c.
sodp_prog(1986, head, [[U|W],Y,Z,U,W], p1986([U|W],Y,Z), [p1986/3]).

:- set_prolog_flag(optimise, false).
p1987_q(a,f(f(c))).
p1987_q(X,"ab") :- var(X).
p1987_q(f(a),f(a)).
p1987_q("ab",Y) :- fail.
p1987(h(C,b,g(B,B)),A) :- call((fail ; !, p1987_q(C,C))).
sodp_prog(1987, random, [X,Y], p1987(X,Y), [p1987_q/2,p1987/2]).

:- set_prolog_flag(optimise, true).
p1988_q(g(X,X),2).
p1988_q(X,Y) :- var(X).
p1988_q(X,1) :- nonvar(X).
p1988_q(a,1.0).
p1988_q(f(b),c).
p1988_q(1.0,_).
p1988(b,f(a),0).
p1988(X,h(a,b,c),1).
p1988(a,"ab",2).
p1988(f(X),[],3).
p1988(1.0,a,4).
sodp_prog(1988, index, [K,V,I,Z], p1988(K,f(Z),I), [p1988_q/2,p1988/3]).

:- set_prolog_flag(optimise, false).
p1989_q(1,g(a,b)).
p1989_q(2,1.0) :- fail.
p1989_q(2,g(a,b)).
p1989(_,"") :- \+ ((compare(A, C, f(A)), !)).
p1989(C,A) :- findall(C, (throw(ball(A))), A).
p1989(_,[g(A,b)|B]) :- catch((float(A)), error(E,_), (B = f(f(2)))).
sodp_prog(1989, random, [X,Y], p1989(X,Y), [p1989_q/2,p1989/2]).

:- set_prolog_flag(optimise, false).
p1990_q(c,2).
p1990_q(123456789012345678901234567890,f(a)).
p1990_q(1r3,[]).
p1990(B,f(0)) :- A = -1, (((compare(A, B, g(C,a)) -> p1990_q(A,A) ; C = a), p1990_q(B,_)), findall(C, ((true -> p1990_q(a,_))), B)).
sodp_prog(1990, random, [X,Y], p1990(X,Y), [p1990_q/2,p1990/2]).

:- set_prolog_flag(optimise, true).
p1991_q(1r3,Y).
p1991_q(a,1).
p1991_q(X,1r3) :- nonvar(X).
p1991_q(_,1r3).
p1991(B,f(-1)) :- call(->, p1991_q(A,_), true).
sodp_prog(1991, random, [X,Y], p1991(X,Y), [p1991_q/2,p1991/2]).

:- set_prolog_flag(optimise, false).
p1992_e(a,d,2).
p1992_e(b,a,4).
p1992_e(b,c,2).
:- table p1992_t/1, p1992_u/1.
p1992_t(X) :- p1992_e(X,Y,_), tnot(p1992_t(Y)).
p1992_u(X) :- member(X,[a,b]), tnot(p1992_u(X)).
p1992(X,T) :- member(X,[a,b,c,d]), call_delays(p1992_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1992, tabled, [X,T], p1992(X,T), [p1992_e/3,p1992/2]).

:- set_prolog_flag(optimise, true).
p1993_q([x],f(a)).
p1993_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, !, !), fail.
p1993_i(last,_,_,_,_).
p1993(X,S,C,Ex,Z,L,B) :- catch(p1993_i(X,S,C,Ex,Z), B, true).
sodp_prog(1993, cleanup, [X,S,C,Ex,Z,L,B], p1993(X,S,C,Ex,Z,L,B), [p1993_q/2,p1993/7,p1993_i/5]).

:- set_prolog_flag(optimise, false).
p1994_q(g(a,b),1r3).
p1994_q(1r3,c) :- !.
p1994(A,"") :- ((!, p1994_q(a,C)) ; !, p1994_q(C,A)).
p1994(123456789012345678901234567890,B) :- (((p1994_q(f(a),B) -> A @=< 1.5 ; true), (p1994_q(1,B) -> p1994_q(_,_))), (findall(A, (A \== ""), C), findall(C, (A is (cot(B) / (1 // -5))), B))).
p1994(h([A,1.0,A],B,C),B) :- catch((p1994_q(B,A)), error(E,_), ((p1994_q(B,A) -> call(p1994_q, A, C) ; (p1994_q(A,A) ; C = [g(-0.0,C),A])))).
sodp_prog(1994, random, [X,Y], p1994(X,Y), [p1994_q/2,p1994/2]).

:- set_prolog_flag(optimise, false).
p1995_q(123456789012345678901234567890,1).
p1995_q([],1) :- !.
p1995_q(c,[x]).
p1995_t(A,B) :- call(A).
p1995_t(A,B) :- B = x, assertz(atom_length(x,y)).
p1995(X,Y,E,C,L,Z) :- catch((p1995_t(X,Y), fail ; X = after), f(E,_,_), true).
sodp_prog(1995, exc, [X,Y,E,C,L,Z], p1995(X,Y,E,C,L,Z), [p1995_q/2,p1995/6,p1995_t/2]).

:- set_prolog_flag(optimise, true).
p1996_q([x],b).
p1996_q(1,Y) :- !.
p1996(A,A) :- C = B, once((((C \=@= 'A b' -> p1996_q(a,B) ; B = [[-9223372036854775808|C]]) -> catch((p1996_q(A,B)), _, (B is ((0 xor C) ** 1)))))).
p1996(f(g(_,C)),C) :- C = [f(A),A], catch((((A is ((2.5 // B) + min(100,9223372036854775807)), compare(A, C, f(C))) ; !, call((fail ; !, p1996_q(C,B))))), error(E,_), ((findall(B, (!), A) *-> (p1996_q(B,_), A is (integer(-5) << 0)) ; ignore((p1996_q(A,B)))))).
sodp_prog(1996, random, [X,Y], p1996(X,Y), [p1996_q/2,p1996/2]).

:- set_prolog_flag(optimise, true).
p1997_q(123456789012345678901234567890,1r3).
p1997_q("ab",f(f(c))).
p1997_q(1,1.0) :- true.
p1997(h(B,"ab",h(1.5,C,C)),f(f(1.0))) :- A = g(h(-7r5,"",B),g(f(""),1.0)), (p1997_q(C,B) *-> (p1997_q(1,_) ; !, B = h([B,B],A,1.5)) ; (p1997_q(B,A) -> p1997_q(_,A) ; A = A)).
p1997(A,A) :- (forall(p1997_q(A,_), ((! -> p1997_q(C,B) ; C = g(h(1,C,C),h(A,B,B))))), ((C = 1.5 ; !, !) *-> throw(ball(B)) ; (B @< f(f(-9223372036854775808)) ; p1997_q(f(a),C)))).
p1997(C,c) :- A = f(A), (B @> f -> ground(A)).
sodp_prog(1997, random, [X,Y], p1997(X,Y), [p1997_q/2,p1997/2]).

:- set_prolog_flag(optimise, false).
p1998_q([X|_],c).
p1998_q(1.0,[x]) :- !.
p1998_q(f(a),f(a)).
p1998(B,h(1.0,2,f(B))) :- call(',', p1998_q(A,_), !).
p1998(C,C) :- catch((B is (cot(B) ^ 2)), ball(E), (B is A)).
p1998(1.0,f(f(_))) :- (true ; C == B).
sodp_prog(1998, random, [X,Y], p1998(X,Y), [p1998_q/2,p1998/2]).

:- set_prolog_flag(optimise, true).
p1999_q([x],[]).
p1999_q(_,f(f(c))).
?=>(p1999(g(X,Y),K,R), (true)).
?=>((p1999(b,_,R), X = Y), (R = f(X,Y))).
?=>(p1999(b,Z,R), (R = f(X,Y))).
?=>((p1999(_,K,R), !), (R = X)).
sodp_prog(1999, qssu, [[1,2],K,R,Z,W], p1999([1,2],K,R), [p1999_q/2,p1999/3]).

:- set_prolog_flag(optimise, true).
p2000(0,A,B,R) :- C = (B xor 0), D is C + 1, R is 0, R2 = D.
p2000(1,A,B,R) :- ( R is (A << 0) -> true ; R = no ).
sodp_prog(2000, arith, [N,R], p2000(N,1r3,0.0,R), [p2000/4]).

:- set_prolog_flag(optimise, false).
p2001_q(1.0,c) :- fail.
p2001_q(c,1.0).
p2001_q(X,1r3) :- nonvar(X).
p2001_q(b,g(a,b)) :- true.
p2001(1.5,-9223372036854775808) :- (compare(C, A, a) -> A =@= g(g(C,1),[C,[]]) ; p2001_q(a,_)).
sodp_prog(2001, random, [X,Y], p2001(X,Y), [p2001_q/2,p2001/2]).

:- set_prolog_flag(optimise, false).
p2002_q(a,b) :- !.
p2002_q(c,[x]).
?=>((p2002(X,Z,R), (X == a ; X == b)), (R = yes)).
?=>((p2002(1,K,R), X > 0), (R = X)).
p2002(g(X,X),a,R), (X == a ; X == b) => true.
sodp_prog(2002, qssu, [1,K,R,Z,W], p2002(1,K,R), [p2002_q/2,p2002/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p2003_d/1.
p2003_d(0).
p2003_d(1).
p2003(L,M) :- findall(X, (p2003_d(X), retract(p2003_d(2)), retract(p2003_d(0))), L), findall(Y, p2003_d(Y), M).
sodp_prog(2003, luv, [L,M], p2003(L,M), [p2003/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2004_d/1.
p2004_d(0).
p2004_d(1).
p2004_d(2).
p2004_d(3).
p2004(X,M) :- p2004_d(X), retract(p2004_d(X)), findall(Y, p2004_d(Y), M).
sodp_prog(2004, luv, [L,M], p2004(L,M), [p2004/2]).

:- set_prolog_flag(optimise, true).
p2005_q(a,[x]).
p2005_q(2,f(b)).
p2005_q(X,c) :- var(X).
p2005_q(g(X,X),Y).
p2005_q([X|_],a).
p2005_q(1,123456789012345678901234567890).
p2005(1.0,123456789012345678901234567890,0) :- !.
p2005([],X,1) :- true.
p2005(g(X,b),1,2) :- p2005_q(a,_).
p2005(123456789012345678901234567890,X,3) :- p2005_q(a,_).
sodp_prog(2005, index, [K,V,I,Z], p2005(K,f(Z),I), [p2005_q/2,p2005/3]).

:- set_prolog_flag(optimise, true).
p2006_e(a,b,1).
p2006_e(b,a,1).
:- table p2006_t/1, p2006_u/1.
p2006_t(X) :- p2006_e(X,Y,_), tnot(p2006_t(Y)).
p2006_u(X) :- member(X,[a,b]), tnot(p2006_u(X)).
p2006(X,T) :- member(X,[a,b,c,d]), call_delays(p2006_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2006, tabled, [X,T], p2006(X,T), [p2006_e/3,p2006/2]).

:- set_prolog_flag(optimise, true).
p2007(0,A,B,R) :- (7 << 10) < (min(2.5,B) * (A + 3)), R is 2.5.
p2007(1,A,B,R) :- 1 =:= ((0 rem B) << 1), R is B.
p2007(2,A,B,R) :- catch(R is (B /\ B), error(E,C), R = caught(E,C)).
p2007(3,A,B,R) :- R is A.
sodp_prog(2007, arith, [N,R], p2007(N,3,0,R), [p2007/4]).

:- set_prolog_flag(optimise, false).
p2008_q(X,b) :- nonvar(X).
p2008_q([],"ab").
?=>((p2008(b,K,R), X == a), (throw(ball(X)))).
p2008(f(a),a,R), p2008_q(X,_) => (R = 1 ; R = 2).
sodp_prog(2008, qssu, [b,K,R,Z,W], p2008(b,K,R), [p2008_q/2,p2008/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p2009_d/1.
p2009_d(0).
p2009_d(1).
p2009_d(2).
p2009(X,M) :- p2009_d(X), retract(p2009_d(2)), findall(Y, p2009_d(Y), M).
sodp_prog(2009, luv, [L,M], p2009(L,M), [p2009/2]).

:- set_prolog_flag(optimise, true).
p2010_q(f(b),f(f(c))).
p2010_q(X,g(a,b)) :- var(X).
p2010_q(g(X,X),_) :- var(X).
p2010(f([C,A]),f(f(C))) :- (p2010_q(C,B) -> (p2010_q(f(a),C), !) ; (A = g([1r3],f(C)), is_list(A))).
p2010([g(1.5,B)],B) :- (p2010_q(C,B) -> p2010_q(f(a),B) ; p2010_q(1,B)).
sodp_prog(2010, random, [X,Y], p2010(X,Y), [p2010_q/2,p2010/2]).

:- set_prolog_flag(optimise, false).
p2011_q(X,1.0) :- nonvar(X).
p2011_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; throw(two)), external_exception(Ex), !), throw(after).
p2011_i(last,_,_,_,_).
p2011(X,S,C,Ex,Z,L,B) :- catch((p2011_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2011, cleanup, [X,S,C,Ex,Z,L,B], p2011(X,S,C,Ex,Z,L,B), [p2011_q/2,p2011/7,p2011_i/5]).

:- set_prolog_flag(optimise, true).
p2012(0,A,B,R) :- catch(R is ((A /\ (B >> a)) / succ_x(B)), error(E,C), R = caught(E,C)).
p2012(1,A,B,R) :- A < A, R is max((gcd(100000000000000000000,2) + B),((B - 100000000000000000000) ** 0)).
p2012(2,A,B,R) :- R is B.
p2012(3,A,B,R) :- R is (gcd(1,(3 / B)) div 100).
sodp_prog(2012, arith, [N,R], p2012(N,a,5,R), [p2012/4]).

:- set_prolog_flag(optimise, false).
p2013(A,B,C) :- catch((A = 17, nb_getval(p2013_k2, B), ( nb_setval(p2013_k2, f(C)), fail ; true ), nb_delete(p2013_k)), error(E,_), C = e(E)).
p2013(x,y,z).
sodp_prog(2013, global, [A,B,C], p2013(A,B,C), [p2013/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p2014_d/1.
p2014_d(0).
p2014_d(1).
p2014_d(2).
p2014(X,M) :- p2014_d(X), asserta(p2014_d(8)), findall(Y, p2014_d(Y), M).
sodp_prog(2014, luv, [L,M], p2014(L,M), [p2014/2]).

:- set_prolog_flag(optimise, true).
p2015_q(123456789012345678901234567890,c) :- true.
p2015_q(1.0,1).
p2015(a,K,R), atom(X) => R = X.
p2015(X,_,R) => R = H-T.
sodp_prog(2015, ssu, [g(Z,W),K,R,Z,W], p2015(g(Z,W),K,R), [p2015_q/2,p2015/3]).

:- set_prolog_flag(optimise, false).
p2016_q(1r3,b).
p2016_q(f(b),2).
p2016(f(a),_,R), X > 0 => fail.
p2016([],_,R) => p2016_q(X,R).
sodp_prog(2016, ssu, [g(Z,W),K,R,Z,W], p2016(g(Z,W),K,R), [p2016_q/2,p2016/3]).

:- set_prolog_flag(optimise, false).
p2017(A,B,C) :- catch((nb_delete(p2017_k), ( b_setval(p2017_k2, f(B)), fail ; true ), nb_current(p2017_k, C)), error(E,_), C = e(E)).
p2017(x,y,z).
sodp_prog(2017, global, [A,B,C], p2017(A,B,C), [p2017/3]).

:- set_prolog_flag(optimise, true).
p2018(0,A,B,R) :- catch(R is 100, error(E,C), R = caught(E,C)).
p2018(1,A,B,R) :- ((100 - 7) ** 3) =< 100, R is 2.5.
p2018(2,A,B,R) :- R is ((gcd(100000000000000000000,1) // A) ** 0).
sodp_prog(2018, arith, [N,R], p2018(N,100000000000000000000,0.0,R), [p2018/4]).

:- set_prolog_flag(optimise, true).
p2019_q(f(b),c) :- true.
p2019_q([X|_],1.0) :- true.
p2019(g([1r3,B,A],f(C)),0) :- catch((C = [C,h(A,-9223372036854775808,-0.0)]), ball(E), (p2019_q(f(a),_))).
p2019(B,g(17,A)) :- p2019_q(A,_).
sodp_prog(2019, random, [X,Y], p2019(X,Y), [p2019_q/2,p2019/2]).

:- set_prolog_flag(optimise, true).
p2020(0,A,B,R) :- ( R is (("a" - -(A)) + ((-5 >> 1) * "a")) -> true ; R = no ).
p2020(1,A,B,R) :- R is gcd((-(B) * min(A,9223372036854775807)),7).
sodp_prog(2020, arith, [N,R], p2020(N,-7,5,R), [p2020/4]).

:- set_prolog_flag(optimise, true).
p2021_q(123456789012345678901234567890,1.0).
p2021_q([x],_).
p2021_q(g(a,b),f(f(c))) :- true.
p2021_q(X,1r3) :- var(X).
p2021(g(a,X),"ab",0).
p2021(f(X),[a],1) :- true.
sodp_prog(2021, index, [K,V,I,Z], p2021(K,V,I), [p2021_q/2,p2021/3]).

:- set_prolog_flag(optimise, true).
p2022_q(1,[]).
p2022_q(123456789012345678901234567890,[x]) :- !.
p2022_q("ab",123456789012345678901234567890).
p2022_q(_,[x]).
p2022(f(1),f(f(A))) :- catch((((B \=@= [[B,1.5|B],f(B),g(B,"ab")], fail) -> p2022_q(A,B))), _, (\+ (\+ (p2022_q(f(a),C))))).
p2022(B,A) :- catch((((true, C = -9223372036854775808) -> (compare(A, B, [C,2,b|C]) *-> p2022_q(C,A) ; B is max(2.5,(100 ** 3))) ; \+ (fail))), E, (call(->, p2022_q(C,_), true))).
sodp_prog(2022, random, [X,Y], p2022(X,Y), [p2022_q/2,p2022/2]).

:- set_prolog_flag(optimise, false).
p2023(X,Y,-7r5) :- !, Y = a, A = h(f(123456789012345678901234567890),C,f(C)).
p2023(X,Y,g(g(g("",B),A),f(f(B)))) :- A = g("ab",B), A = 17, X = g(1.5,C), -5 < C.
sodp_prog(2023, head, [[U|W],g(U,W),Z,U,W], p2023([U|W],g(U,W),Z), [p2023/3]).

:- set_prolog_flag(optimise, false).
p2024_q(g(a,b),b).
p2024_q(_,f(b)).
p2024(B,C) :- ((integer(C), p2024_q(B,B)) -> (C @> 1r3 ; true)).
p2024(A,A) :- B = 0, (((p2024_q(f(a),A) ; B = h("",h(C,b,A),B)), (p2024_q(a,_) ; !, p2024_q(C,B))) ; ((p2024_q(f(a),C), A = A), \+ (!))).
sodp_prog(2024, random, [X,Y], p2024(X,Y), [p2024_q/2,p2024/2]).

:- set_prolog_flag(optimise, false).
p2025(A,B,C) :- catch((nb_current(p2025_k2, A), nb_setval(p2025_k, f(f(B))), ( b_setval(p2025_k2, f(C)), fail ; true ), nb_getval(p2025_k, A)), error(E,_), C = e(E)).
p2025(x,y,z).
sodp_prog(2025, global, [A,B,C], p2025(A,B,C), [p2025/3]).

:- set_prolog_flag(optimise, true).
p2026_q(1r3,f(f(c))).
p2026_q(f(a),a).
p2026_q("ab",f(a)).
p2026_q(a,f(f(c))).
p2026(17,f(2)) :- call((fail ; !, p2026_q(A,A))).
p2026(f(-9223372036854775808),f([A,B])) :- (p2026_q(A,_) ; throw(A)).
p2026(-0.0,g(f(A),f(C))) :- call((p2026_q(a,_))).
sodp_prog(2026, random, [X,Y], p2026(X,Y), [p2026_q/2,p2026/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2027_d/1.
p2027_d(0).
p2027_d(1).
p2027(X,M) :- p2027_d(X), retract(p2027_d(X)), findall(Y, p2027_d(Y), M).
sodp_prog(2027, luv, [L,M], p2027(L,M), [p2027/2]).

:- set_prolog_flag(optimise, false).
p2028_q(1.0,2).
p2028_q(123456789012345678901234567890,[x]).
p2028_q(f(f(c)),c).
p2028_q("ab",c).
p2028(B,a) :- (((p2028_q(a,_) ; !, p2028_q(C,B)), (p2028_q(a,_) -> compound(C))), ((p2028_q(C,B) ; p2028_q(a,A)) -> (p2028_q(B,C), !))).
p2028(2,B) :- B = B, (p2028_q(f(a),_) -> B is (succ_x(max_tagged_integer) + 100) ; p2028_q(B,A)).
p2028(A,-9223372036854775808) :- call(((true, p2028_q(A,C)))).
sodp_prog(2028, random, [X,Y], p2028(X,Y), [p2028_q/2,p2028/2]).

:- set_prolog_flag(optimise, false).
p2029_q("ab",1).
p2029_q([X|_],[]).
p2029_q(g(a,b),Y).
p2029(B,a) :- ((\+ (nonvar(A)), (!, B = 123456789012345678901234567890)) *-> findall(A, (throw(ball(A))), A) ; ((B is sign(1r3) ; !, string(A)) ; (string(A) -> p2029_q(B,_) ; B @=< g(g(_,1),f(C))))).
p2029([0,[B,C]|A],B) :- throw(ball(_)).
sodp_prog(2029, random, [X,Y], p2029(X,Y), [p2029_q/2,p2029/2]).

:- set_prolog_flag(optimise, true).
p2030_q(1,f(f(c))).
p2030_q(123456789012345678901234567890,a).
p2030(g(X,Y),K,R), X > 0 => throw(ball(X)).
p2030([H|T],Z,R), integer(X) => R = yes.
p2030([H|T],_,R), ! => R = X.
sodp_prog(2030, ssu, [Z,K,R,Z,W], p2030(Z,K,R), [p2030_q/2,p2030/3]).

:- set_prolog_flag(optimise, false).
p2031_q([x],1).
p2031_q(b,123456789012345678901234567890).
p2031(g(C,[]),123456789012345678901234567890) :- (p2031_q(a,_), compound(A)).
p2031(B,A) :- catch((p2031_q(B,B)), E, (call(->, p2031_q(B,_), true))).
p2031(B,B) :- C = g(g(g(C,""),B),g(h(A,0,A),g(B,""))), ((true, p2031_q(C,B)) -> (A = 0 ; p2031_q(1,_))).
sodp_prog(2031, random, [X,Y], p2031(X,Y), [p2031_q/2,p2031/2]).

:- set_prolog_flag(optimise, true).
p2032(X,Y,A) :- compare(A, B, g(-1,C)), X = [].
p2032(X,Y,17) :- Y = g(["",'A b'],A), X = h(c,f,g(0,-9223372036854775808)), compare(C, C, g(A,_)).
p2032(X,Y,B) :- A = h(f(B),f(""),g(b,1.5)), Y = h(f(A),g([],_),"ab"), Y = _.
sodp_prog(2032, head, [X,Y,Z,U,W], p2032(X,Y,Z), [p2032/3]).

:- set_prolog_flag(optimise, false).
p2033_q(1.0,1r3).
p2033_q(1,[]).
p2033_q(a,"ab").
p2033(C,c) :- (\+ ((C = B -> ! ; compound(B))) ; !, ((B = 'A b' -> A is 2 ; !) ; !, (p2033_q(B,_), p2033_q(1,A)))).
p2033(g(f(_),g(B,C)),f(c)) :- catch((((A @=< f([A,A,a|A]), B = f(A)) -> (C \=@= B *-> C \= f(f(A)) ; ground(B)) ; catch((compare(B, B, f(C))), E, (p2033_q(a,A))))), E, (((compare(B, A, [B,C,'A b']) ; p2033_q(C,B)), catch((A \= b), E, (p2033_q(f(a),A)))))).
p2033(B,g(f(2),g(C,A))) :- C = f(h('A b',[123456789012345678901234567890,_,C],f(B))), catch((p2033_q(A,_)), E, (!)).
sodp_prog(2033, random, [X,Y], p2033(X,Y), [p2033_q/2,p2033/2]).

:- set_prolog_flag(optimise, false).
p2034_q(a,1.0).
p2034_q(f(b),Y) :- fail.
p2034(b,a,R), (X == a ; X == b) => R = yes.
p2034(g(X,Y),Z,R), nonvar(X) => throw(ball(X)).
p2034(_,a,R) => !, R = c.
p2034(a,Z,R), X = Y => (R = 1 ; R = 2).
sodp_prog(2034, ssu, ["ab",K,R,Z,W], p2034("ab",K,R), [p2034_q/2,p2034/3]).

:- set_prolog_flag(optimise, false).
p2035_q(X,2) :- nonvar(X).
p2035_q(a,f(f(c))).
p2035_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, C, writeq_x = writeq_x), X == 1.
p2035_i(last,_,_,_,_).
p2035(X,S,C,Ex,Z,L,B) :- catch((p2035_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2035, cleanup, [X,S,C,Ex,Z,L,B], p2035(X,S,C,Ex,Z,L,B), [p2035_q/2,p2035/7,p2035_i/5]).

:- set_prolog_flag(optimise, true).
:- dynamic p2036_d/1.
p2036_d(0).
p2036_d(1).
p2036(L,M) :- findall(X, (p2036_d(X), true, abolish(p2036_d/1)), L), findall(Y, p2036_d(Y), M).
sodp_prog(2036, luv, [L,M], p2036(L,M), [p2036/2]).

:- set_prolog_flag(optimise, false).
p2037_q(c,"ab").
p2037_q(X,f(b)) :- nonvar(X).
p2037_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, throw(ball(x)), true), X == 1.
p2037_i(last,_,_,_,_).
p2037(X,S,C,Ex,Z,L,B) :- catch((p2037_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(2037, cleanup, [X,S,C,Ex,Z,L,B], p2037(X,S,C,Ex,Z,L,B), [p2037_q/2,p2037/7,p2037_i/5]).

:- set_prolog_flag(optimise, true).
p2038_q(X,1r3) :- var(X).
p2038_q(X,1) :- var(X).
p2038_q(1r3,g(a,b)).
p2038_t(A,B) :- undefined_p2038_x.
p2038_t(A,B) :- true, A is B + a.
p2038(X,Y,E,C,L,Z) :- catch((p2038_t(X,Y), fail ; X = after), ball(E), true).
sodp_prog(2038, exc, [X,Y,E,C,L,Z], p2038(X,Y,E,C,L,Z), [p2038_q/2,p2038/6,p2038_t/2]).

:- set_prolog_flag(optimise, false).
p2039(A,B,C) :- catch((b_getval(p2039_k2, A), b_setval(p2039_k, B), ( b_setval(p2039_k2, f(C)), fail ; true ), nb_setval(p2039_k2, f(1.5))), error(E,_), C = e(E)).
p2039(x,y,z).
sodp_prog(2039, global, [A,B,C], p2039(A,B,C), [p2039/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p2040_d/1.
p2040_d(0).
p2040_d(1).
p2040_d(2).
p2040(L,M) :- findall(R-X, (clause(p2040_d(X), true, R0), retract(p2040_d(0)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2040_d(Y), M).
sodp_prog(2040, luv, [L,M], p2040(L,M), [p2040/2]).

:- set_prolog_flag(optimise, true).
p2041_q(2,[x]).
p2041_q([X|_],[]).
p2041_q(f(f(c)),1).
p2041(A,f(C)) :- ((! -> B is 0) -> findall(A, (C \== 1), A) ; (p2041_q(_,A) ; float(0) > (0 div B))).
p2041(1,g(g(B,2),[_,B,C])) :- (call(->, p2041_q(C,_), true), (C = f, p2041_q(a,C))).
sodp_prog(2041, random, [X,Y], p2041(X,Y), [p2041_q/2,p2041/2]).

:- set_prolog_flag(optimise, false).
p2042_q(b,g(a,b)).
p2042_q(f(b),c) :- true.
p2042_q(1r3,g(a,b)).
p2042_q(123456789012345678901234567890,1).
p2042(B,A) :- (B = 1 ; C = C).
p2042(B,A) :- catch((p2042_q(C,_)), E, ((\+ ((1 / 2.5) < (C - 100)) -> (!, p2042_q(B,_)) ; call((p2042_q(C,_)))))).
p2042(B,C) :- findall(C, (p2042_q(C,B)), A).
sodp_prog(2042, random, [X,Y], p2042(X,Y), [p2042_q/2,p2042/2]).

:- set_prolog_flag(optimise, true).
p2043_q(123456789012345678901234567890,f(f(c))) :- !.
p2043_q(c,"ab").
p2043([H|T],a,R), ! => throw(ball(X)).
p2043("ab",K,R), X > 0 => fail.
p2043(X,_,R), X = Y => fail.
sodp_prog(2043, ssu, [7,K,R,Z,W], p2043(7,K,R), [p2043_q/2,p2043/3]).

:- set_prolog_flag(optimise, false).
p2044(0,A,B,R) :- (truncate(B) * 7) =:= (3 >> -5), R is (sqrt((2.5 div 0)) + ((2.5 xor 7) // (9223372036854775807 << 2))).
p2044(1,A,B,R) :- gcd((2.5 ^ -1),"a") > ((2.5 - B) >> gcd(A,3)), R is (100000000000000000000 + abs((-5 << 2))).
sodp_prog(2044, arith, [N,R], p2044(N,a,0.0,R), [p2044/4]).

:- set_prolog_flag(optimise, true).
p2045_q([],1r3).
p2045_q(c,1).
p2045([H|T],_,R) => p2045_q(X,R).
p2045("ab",_,R) => !, R = c.
p2045("ab",K,R), ! => p2045_q(X,R).
p2045(g(X,X),_,R) => R = f(X,Y).
sodp_prog(2045, ssu, [g(Z,W),K,R,Z,W], p2045(g(Z,W),K,R), [p2045_q/2,p2045/3]).

:- set_prolog_flag(optimise, true).
p2046_q(f(X),123456789012345678901234567890).
p2046_q(1,f(a)).
p2046_q(b,123456789012345678901234567890).
p2046_q(X,123456789012345678901234567890) :- nonvar(X).
p2046(A,g(g("ab",B),B)) :- (\+ ((A == a, A is abs(A))) ; ((p2046_q(f(a),B) -> p2046_q(C,_) ; true) ; \+ (!))).
p2046(C,C) :- throw(B).
sodp_prog(2046, random, [X,Y], p2046(X,Y), [p2046_q/2,p2046/2]).

:- set_prolog_flag(optimise, true).
p2047_q([x],f(f(c))) :- fail.
p2047_q(f(a),a) :- true.
p2047(X,a,R), nonvar(X) => R = H-T.
p2047(X,Z,R) => throw(ball(X)).
p2047(_,K,R), nonvar(X) => R = f(X,Y).
p2047(X,a,R), X == a => R = H-T.
sodp_prog(2047, ssu, [Z,K,R,Z,W], p2047(Z,K,R), [p2047_q/2,p2047/3]).

:- set_prolog_flag(optimise, false).
p2048_q([x],_).
p2048_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p2048_q(a,X), exception(Ex), Z = bound), X == 1.
p2048_i(last,_,_,_,_).
p2048(X,S,C,Ex,Z,L,B) :- catch(once(p2048_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2048, cleanup, [X,S,C,Ex,Z,L,B], p2048(X,S,C,Ex,Z,L,B), [p2048_q/2,p2048/7,p2048_i/5]).

:- set_prolog_flag(optimise, true).
p2049_e(a,a,2).
p2049_e(b,a,5).
p2049_e(b,b,5).
:- table p2049_t/2.
p2049_t(X,X) :- p2049_e(X,_,_).
p2049_t(X,Y) :- p2049_t(X,Z), p2049_t(Z,Y).
p2049(L) :- findall(X-Y, (p2049_t(X,Y)), L0), sort(L0, L).
p2049_c(X,Y) :- p2049_t(a,a).
sodp_prog(2049, tabled, [L,M], (p2049(L), findall(X-Y, p2049_c(X,Y), M0), sort(M0,M)), [p2049_e/3,p2049/1]).

:- set_prolog_flag(optimise, false).
p2050_q(f(a),1r3).
p2050_q(f(a),1.0).
p2050(B,g(h(-9223372036854775808,2,C),17)) :- call(->, p2050_q(B,_), true).
p2050(1.5,123456789012345678901234567890) :- (p2050_q(1,_) -> p2050_q(A,B) ; string(B)).
p2050(A,h(1.0,[C,C,C],g(C,_))) :- A = g(a,g(C,A)), call(((p2050_q(_,_), atom(C)))).
sodp_prog(2050, random, [X,Y], p2050(X,Y), [p2050_q/2,p2050/2]).

:- set_prolog_flag(optimise, false).
p2051_q(1.0,1.0).
p2051_q("ab",g(a,b)) :- !.
p2051_q(g(a,b),f(f(c))).
p2051_q(123456789012345678901234567890,f(a)).
p2051(f(-9223372036854775808),B) :- A = C, ((call((A @=< g(g(C,A),1.0))) *-> (B = C ; !, 0 =:= (100000000000000000000 * A)) ; call((A is ((2 mod 1r3) ^ 3)))) -> (\+ (compare(B, B, h(-7r5,A,A))) ; (p2051_q(B,C) -> A \=@= B)) ; ((compare(B, C, g(A,A)), compare(A, C, h(-9223372036854775808,-1,A))) ; (A @< C, p2051_q(_,B)))).
sodp_prog(2051, random, [X,Y], p2051(X,Y), [p2051_q/2,p2051/2]).

:- set_prolog_flag(optimise, true).
p2052_q(c,f(f(c))).
p2052_q(1r3,123456789012345678901234567890).
p2052_q(123456789012345678901234567890,Y).
p2052(B,[[]]) :- p2052_q(C,B).
p2052(B,B) :- (((rational(C) *-> integer(B) ; p2052_q(1,_)) ; (C = 'A b', !)) -> p2052_q(A,_) ; ((A is C *-> A is max(B,(B ** 3)) ; B = [123456789012345678901234567890]) ; (p2052_q(C,_) *-> compare(A, B, g(C,A)) ; true))).
p2052(f(g(C,-7r5)),a) :- (p2052_q(B,A) -> B = g(-9223372036854775808,[A,B|B]) ; true).
sodp_prog(2052, random, [X,Y], p2052(X,Y), [p2052_q/2,p2052/2]).

:- set_prolog_flag(optimise, true).
p2053_q(f(a),g(a,b)).
p2053_q(a,b).
p2053_q(b,1.0) :- fail.
p2053_t(A,B) :- B is 1/0.
p2053_t(A,B) :- B = x, A =.. B.
p2053(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2053_t(X,Y), L), E, true).
sodp_prog(2053, exc, [X,Y,E,C,L,Z], p2053(X,Y,E,C,L,Z), [p2053_q/2,p2053/6,p2053_t/2]).

:- set_prolog_flag(optimise, true).
p2054_e(d,a,1).
p2054_e(d,c,3).
:- table p2054_t/2 as subsumptive.
p2054_t(X,Y) :- p2054_e(X,Y,_).
p2054_t(X,Y) :- p2054_e(X,Z,_), p2054_t(Z,Y).
p2054(L,M) :- findall(x, p2054_t(a,_), L), findall(Y, p2054_t(b,Y), M0), sort(M0, M).
sodp_prog(2054, tabled, [L,M], p2054(L,M), [p2054_e/3,p2054/2]).

:- set_prolog_flag(optimise, false).
p2055_e(a,a,4).
p2055_e(b,c,4).
p2055_e(c,c,3).
:- table p2055_t(+,+,first).
p2055_t(X,Y,D) :- p2055_e(X,Y,D).
p2055_t(X,Y,D) :- p2055_t(X,Z,D1), p2055_e(Z,Y,D2), D is D1+D2.
p2055(L) :- findall(X-Y-D, p2055_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2055, tabled, [L], p2055(L), [p2055_e/3,p2055/1]).

:- set_prolog_flag(optimise, false).
p2056_q(g(X,X),g(a,b)).
p2056_q(X,f(a)) :- var(X).
p2056_q(f(f(c)),123456789012345678901234567890).
p2056(A,B) :- call(->, p2056_q(B,_), true).
p2056(B,1) :- A = f, (((true, !), (A \== f(g("",'A b')), string(A))), \+ (throw(ball(_)))).
sodp_prog(2056, random, [X,Y], p2056(X,Y), [p2056_q/2,p2056/2]).

:- set_prolog_flag(optimise, false).
p2057_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2057_w(_) :- shift(end).
p2057_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p2057_h(K, O) ; Out = [B|O], p2057_h(K, O) ).
p2057(O,Os,E,B) :- catch(p2057_h(p2057_w([a,f(B),a]), O), E, true).
sodp_prog(2057, shift, [O,Os,E,B], p2057(O,Os,E,B), [p2057/4,p2057_w/1,p2057_h/2]).

:- set_prolog_flag(optimise, false).
p2058(0,A,B,R) :- catch(R is ((3 xor gcd(2.5,pi)) ** 0), error(E,C), R = caught(E,C)).
p2058(1,A,B,R) :- float(min(A,100)) =< ((0 - 7) div (1.5 // 2.5)), R is 100000000000000000000.
sodp_prog(2058, arith, [N,R], p2058(N,3,0,R), [p2058/4]).

:- set_prolog_flag(optimise, true).
p2059_q(X,"ab") :- nonvar(X).
p2059_q(f(X),b) :- !.
p2059_q([X|_],c) :- var(X).
p2059_t(A,B) :- call(A).
p2059_t(A,B) :- true, B is 1/0.
p2059(X,Y,E,C,L,Z) :- catch(catch(p2059_t(X,Y), f(E,_,_), throw(again(x))), again(Z), true).
sodp_prog(2059, exc, [X,Y,E,C,L,Z], p2059(X,Y,E,C,L,Z), [p2059_q/2,p2059/6,p2059_t/2]).

:- set_prolog_flag(optimise, true).
p2060_q(f(X),2).
p2060_q(f(X),2).
p2060_q([x],[]).
p2060_q(X,1) :- var(X).
p2060_q(123456789012345678901234567890,_).
p2060(f(a),1,0) :- true.
p2060([a],g(X,b),1) :- true.
p2060(123456789012345678901234567890,[H|T],2) :- !.
sodp_prog(2060, index, [K,V,I,Z], p2060(K,f(a),I), [p2060_q/2,p2060/3]).

:- set_prolog_flag(optimise, true).
p2061_q(1r3,f(b)) :- true.
p2061_q([X|_],f(b)).
p2061_q(f(X),1.0).
p2061_q(f(b),[]).
p2061(B,C) :- C = f, (call((p2061_q(C,_), !)), (B \= A ; C is (C div (2.5 // -5)))).
p2061([f(b),A],g(-9223372036854775808,B)) :- (p2061_q(C,_), ((p2061_q(_,B), p2061_q(1,B)) ; !, (A = B -> true))).
sodp_prog(2061, random, [X,Y], p2061(X,Y), [p2061_q/2,p2061/2]).

:- set_prolog_flag(optimise, true).
p2062_q([x],c) :- !.
p2062_q(_,[x]) :- true.
p2062(b,K,R) => R = H-T.
p2062(f(X),a,R), nonvar(X) => R = H-T.
p2062(_,_,R), X > 0 => R = H-T.
sodp_prog(2062, ssu, [[1,2],K,R,Z,W], p2062([1,2],K,R), [p2062_q/2,p2062/3]).

:- set_prolog_flag(optimise, true).
p2063_q(f(f(c)),_) :- !.
p2063_q(123456789012345678901234567890,g(a,b)).
p2063_q(f(b),1.0).
p2063(f(-7r5),B) :- throw(oops).
p2063(B,B) :- ((call((B = h(b,-0.0,g(A,-1)))), once((p2063_q(B,C)))) *-> ((fail -> ! ; true) -> (p2063_q(B,B), fail) ; (p2063_q(a,B) ; !)) ; p2063_q(C,_)).
sodp_prog(2063, random, [X,Y], p2063(X,Y), [p2063_q/2,p2063/2]).

:- set_prolog_flag(optimise, true).
p2064_q(c,b).
p2064_q([x],Y).
p2064_q(f(X),b) :- !.
p2064([f(B),-7r5,"ab"],A) :- p2064_q(C,B).
p2064(B,C) :- B = 1.5, catch((((B = h('A b',-1,g(123456789012345678901234567890,b)), C = [g(A,B),[1r3,0,-7r5]]) ; catch((!), E, (p2064_q(f(a),C))))), error(E,_), (call((\+ (A = B))))).
p2064(f(h(B,"ab",-7r5)),C) :- C = "", (catch((true), E, (A is (succ_x(3) rem gcd(A,100000000000000000000)))), call((p2064_q(C,_), !))).
sodp_prog(2064, random, [X,Y], p2064(X,Y), [p2064_q/2,p2064/2]).

:- set_prolog_flag(optimise, false).
p2065_e(a,a,2).
p2065_e(a,c,3).
p2065_e(b,c,2).
p2065_e(c,a,4).
p2065_e(c,b,1).
:- table p2065_t/2.
p2065_t(X,X) :- p2065_e(X,_,_).
p2065_t(X,Y) :- p2065_t(X,Z), p2065_t(Z,Y).
p2065(L) :- findall(X-Y, (p2065_t(X,Y)), L0), sort(L0, L).
p2065_c(X,Y) :- p2065_t(X,Y).
sodp_prog(2065, tabled, [L,M], (p2065(L), findall(X-Y, p2065_c(X,Y), M0), sort(M0,M)), [p2065_e/3,p2065/1]).

:- set_prolog_flag(optimise, false).
p2066(A,B,C) :- catch((A = 123456789012345678901234567890, B = 1r3, b_setval(p2066_k2, g(f(C),""))), error(E,_), C = e(E)).
p2066(x,y,z).
sodp_prog(2066, global, [A,B,C], p2066(A,B,C), [p2066/3]).

:- set_prolog_flag(optimise, true).
p2067_e(a,b,5).
p2067_e(b,a,2).
:- table p2067_t/1, p2067_u/1.
p2067_t(X) :- p2067_e(X,Y,_), tnot(p2067_t(Y)).
p2067_u(X) :- member(X,[a,b]), tnot(p2067_u(X)).
p2067(X,T) :- member(X,[a,b,c,d]), call_delays(p2067_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2067, tabled, [X,T], p2067(X,T), [p2067_e/3,p2067/2]).

:- set_prolog_flag(optimise, true).
p2068_q([X|_],f(f(c))).
p2068_q(f(X),"ab").
p2068(b,_,R), p2068_q(X,_) => true.
p2068(X,Z,R) => R = H-T.
p2068(f(X),_,R), p2068_q(X,_) => (R = 1 ; R = 2).
sodp_prog(2068, ssu, [Z,K,R,Z,W], p2068(Z,K,R), [p2068_q/2,p2068/3]).

:- set_prolog_flag(optimise, false).
p2069_q([x],f(a)).
p2069_q("ab",_).
p2069(1.0,a,R), p2069_q(X,_) => fail.
p2069(1.0,Z,R), X > 0 => throw(ball(X)).
sodp_prog(2069, ssu, [7,K,R,Z,W], p2069(7,K,R), [p2069_q/2,p2069/3]).

:- set_prolog_flag(optimise, true).
p2070_q("ab",b).
p2070_q(a,g(a,b)) :- fail.
p2070_q(f(X),123456789012345678901234567890).
p2070_q(_,[x]).
p2070_q(X,f(f(c))) :- var(X).
p2070(h(_,_,d),g(X,b),0) :- p2070_q(a,_).
p2070(f(b),1,1) :- !.
p2070(f(a),[a],2).
p2070(1r3,h(a,b,c),3).
p2070(h(a,b,c),f(b),4) :- p2070_q(a,_).
sodp_prog(2070, index, [K,V,I,Z], p2070(f(Z),"ab",I), [p2070_q/2,p2070/3]).

:- set_prolog_flag(optimise, true).
p2071_q(X,g(a,b)) :- var(X).
p2071_q([],1r3).
p2071_q("ab",1).
p2071_q(b,c).
p2071(0,B) :- throw(ball(C)).
p2071(1r3,[f(A),f(B),g(c,A)|A]) :- C = A, call((((B = f([B,C,A]) ; A = g(h(B,A,1.0),f(C))), (compare(A, A, B), A = A)))).
p2071(C,[g(-9223372036854775808,C),h(A,1.5,C)]) :- (((!, p2071_q(B,C)), (p2071_q(f(a),_) -> p2071_q(a,_) ; p2071_q(A,C))) ; (catch((gcd(A,100) =< -(7)), E, (!)), (0 =< (C ^ 0), (7 << 0) < (1 - 2.5)))).
sodp_prog(2071, random, [X,Y], p2071(X,Y), [p2071_q/2,p2071/2]).

:- set_prolog_flag(optimise, false).
p2072_e(a,a,2).
p2072_e(a,b,4).
p2072_e(b,b,5).
:- table p2072_t/1, p2072_u/1.
p2072_t(X) :- p2072_e(X,Y,_), tnot(p2072_t(Y)).
p2072_u(X) :- member(X,[a,b]), tnot(p2072_u(X)).
p2072(X,T) :- member(X,[a,b,c,d]), call_delays(p2072_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2072, tabled, [X,T], p2072(X,T), [p2072_e/3,p2072/2]).

:- set_prolog_flag(optimise, false).
p2073(0,A,B,R) :- R is (((3 // -5) / (1 << -1)) >> 0).
p2073(1,A,B,R) :- ( R is max_tagged_integer -> true ; R = no ).
p2073(2,A,B,R) :- R is (0 // min((7 mod 1),(3 - -5))).
p2073(3,A,B,R) :- R is 3.
sodp_prog(2073, arith, [N,R], p2073(N,-7,2,R), [p2073/4]).

:- set_prolog_flag(optimise, false).
p2074(0,A,B,R) :- R is (A >> max((3 /\ 7),(7 ^ 10))).
p2074(1,A,B,R) :- ((100 rem 0) xor (-5 / e)) < (truncate(2) ^ 10), R is abs(abs(inf)).
p2074(2,A,B,R) :- 1 > float(7), R is (max(integer(3),(3 /\ 3)) ^ -1).
sodp_prog(2074, arith, [N,R], p2074(N,_,0.0,R), [p2074/4]).

:- set_prolog_flag(optimise, false).
p2075_q(f(a),[x]).
p2075_q(f(X),_) :- fail.
p2075_q(f(X),b).
p2075_q(2,"ab") :- true.
p2075(B,[A,f(a)]) :- (call(->, p2075_q(C,_), true), (p2075_q(A,B) *-> p2075_q(B,_) ; compare(A, B, 1.0))).
p2075(2,f(f(-9223372036854775808))) :- ((call(p2075_q, B, B) -> p2075_q(B,A)), call(((! -> (1 - 100) < (1 ^ 1))))).
p2075(A,1) :- C = f(C), ((atom(B), C = f(1.5)) -> catch((B = 17), error(E,_), (compare(B, A, g(-7r5,c)))) ; call((compare(B, A, [B|B])))).
sodp_prog(2075, random, [X,Y], p2075(X,Y), [p2075_q/2,p2075/2]).

:- set_prolog_flag(optimise, true).
p2076_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2076_w(_) :- throw(end).
p2076_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p2076_h(K, O) ; Out = [B|O], p2076_h(K, O) ).
p2076(O,Os,E,B) :- (p2076_h(p2076_w([a,f(B),a]), O), !).
sodp_prog(2076, shift, [O,Os,E,B], p2076(O,Os,E,B), [p2076/4,p2076_w/1,p2076_h/2]).

:- set_prolog_flag(optimise, false).
p2077_q(X,_) :- var(X).
p2077_q(_,f(b)).
p2077_q(X,_) :- nonvar(X).
p2077_q(b,Y).
p2077(a,C) :- (p2077_q(A,C) *-> findall(B, (p2077_q(a,C)), B) ; p2077_q(B,_)).
p2077(B,A) :- C = g(0,a), p2077_q(B,C).
sodp_prog(2077, random, [X,Y], p2077(X,Y), [p2077_q/2,p2077/2]).

:- set_prolog_flag(optimise, true).
p2078_q(f(a),_).
p2078_q([],[x]).
p2078_q([x],"ab").
p2078_q(X,1.0) :- var(X).
p2078([f(-7r5),A],1r3) :- (p2078_q(f(a),A) ; B is 100).
p2078(B,A) :- B = [f(f(B)),h([_,C,C],f(C),f(-7r5))], (p2078_q(C,_) ; !, p2078_q(A,C)).
sodp_prog(2078, random, [X,Y], p2078(X,Y), [p2078_q/2,p2078/2]).

:- set_prolog_flag(optimise, true).
p2079_q(1,Y).
p2079_q(123456789012345678901234567890,b).
p2079(_,K,R), p2079_q(X,_) => R = H-T.
p2079(_,K,R), p2079_q(X,_) => fail.
p2079(1,a,R), X = Y => true.
p2079(f(a),_,R) => R = H-T.
sodp_prog(2079, ssu, [a,K,R,Z,W], p2079(a,K,R), [p2079_q/2,p2079/3]).

:- set_prolog_flag(optimise, false).
p2080_q(2,Y).
p2080_q(a,a).
p2080_q(f(X),c).
p2080(C,[-0.0,B,c]) :- p2080_q(A,_).
sodp_prog(2080, random, [X,Y], p2080(X,Y), [p2080_q/2,p2080/2]).

:- set_prolog_flag(optimise, false).
p2081_q([x],123456789012345678901234567890).
p2081_q(2,[]).
p2081_q(g(a,b),1).
p2081(h(a,b,c),h(_,_,d),0) :- p2081_q(a,_).
p2081(123456789012345678901234567890,h(a,b,c),1) :- !.
sodp_prog(2081, index, [K,V,I,Z], p2081(c,V,I), [p2081_q/2,p2081/3]).

:- set_prolog_flag(optimise, true).
p2082_q(f(X),1r3).
p2082_q(f(X),a).
p2082_q(f(X),a) :- var(X).
p2082_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, C, writeq_x = writeq_x), !.
p2082_i(last,_,_,_,_).
p2082(X,S,C,Ex,Z,L,B) :- catch(p2082_i(X,S,C,Ex,Z), B, true).
sodp_prog(2082, cleanup, [X,S,C,Ex,Z,L,B], p2082(X,S,C,Ex,Z,L,B), [p2082_q/2,p2082/7,p2082_i/5]).

:- set_prolog_flag(optimise, false).
:- dynamic p2083_d/1.
p2083_d(0).
p2083_d(1).
p2083_d(2).
p2083(X,M) :- p2083_d(X), retract(p2083_d(2)), findall(Y, p2083_d(Y), M).
sodp_prog(2083, luv, [L,M], p2083(L,M), [p2083/2]).

:- set_prolog_flag(optimise, true).
p2084_q(123456789012345678901234567890,f(b)).
p2084_q(1,2).
p2084(B,B) :- call(((! ; compound(A)))).
p2084(1.0,B) :- (p2084_q(1,B) -> C = 1 ; atomic(B)).
sodp_prog(2084, random, [X,Y], p2084(X,Y), [p2084_q/2,p2084/2]).

:- set_prolog_flag(optimise, false).
p2085_q(X,g(a,b)) :- nonvar(X).
p2085_q(a,f(f(c))).
p2085(1,Z,R) => p2085_q(X,R).
p2085([],a,R), X > 0 => R = yes.
p2085(g(X,X),Z,R), integer(X) => R = X.
p2085("ab",a,R), p2085_q(X,_) => throw(ball(X)).
sodp_prog(2085, ssu, [7,K,R,Z,W], p2085(7,K,R), [p2085_q/2,p2085/3]).

:- set_prolog_flag(optimise, true).
p2086_q(g(a,b),1).
p2086_q(a,a) :- !.
p2086_q([x],a) :- fail.
p2086(1r3,[],0) :- p2086_q(a,_).
p2086(a,"ab",1) :- !.
p2086([H|T],_,2).
p2086(h(_,_,d),f(X),3) :- !.
sodp_prog(2086, index, [K,V,I,Z], p2086(K,V,I), [p2086_q/2,p2086/3]).

:- set_prolog_flag(optimise, false).
p2087_q(f(a),_).
p2087_q(f(b),g(a,b)).
p2087(a,K,R), X \== Y => (R = 1 ; R = 2).
?=>((p2087(g(X,Y),_,R), integer(X)), (fail)).
p2087([H|T],a,R), nonvar(X) => R = yes.
p2087(X,a,R), (X == a ; X == b) => !, R = c.
sodp_prog(2087, qssu, [a,K,R,Z,W], p2087(a,K,R), [p2087_q/2,p2087/3]).

:- set_prolog_flag(optimise, true).
p2088_q(_,[]).
p2088_q(1r3,f(a)).
p2088_q(b,"ab").
p2088(A,C) :- findall(A, (((p2088_q(B,_) ; !, B @=< h(c,f(1.0),0)) ; findall(B, (p2088_q(B,A)), B))), L).
p2088(B,A) :- catch((call((B @> h(C,A,g(A,B))))), E, (findall(C, (true), L))).
p2088(B,A) :- A = [f(0)|A], (C = g([0,B,""],g("",-0.0)) -> ! ; p2088_q(f(a),A)).
sodp_prog(2088, random, [X,Y], p2088(X,Y), [p2088_q/2,p2088/2]).

:- set_prolog_flag(optimise, true).
p2089_e(a,a,4).
p2089_e(b,a,2).
p2089_e(b,b,2).
:- table p2089_t/2.
p2089_t(X,X) :- p2089_e(X,_,_).
p2089_t(X,Y) :- p2089_e(X,Z,_), p2089_t(Z,Y).
p2089(L) :- findall(X-Y, (p2089_t(X,Y)), L0), sort(L0, L).
p2089_c(X,Y) :- p2089_t(a,Y).
sodp_prog(2089, tabled, [L,M], (p2089(L), findall(X-Y, p2089_c(X,Y), M0), sort(M0,M)), [p2089_e/3,p2089/1]).

:- set_prolog_flag(optimise, false).
p2090_q([x],[]) :- true.
p2090_q(f(f(c)),_) :- fail.
p2090_q("ab",123456789012345678901234567890) :- fail.
p2090_q("ab",c) :- true.
p2090_q(f(X),[x]).
p2090_q(a,b).
p2090([a],[a],0) :- true.
p2090(a,g(a,X),1).
p2090(1,h(a,b,c),2) :- !.
p2090([],f(b),3).
sodp_prog(2090, index, [K,V,I,Z], p2090([],V,I), [p2090_q/2,p2090/3]).

:- set_prolog_flag(optimise, false).
p2091_q(a,1.0).
p2091_q(f(a),Y).
p2091(-9223372036854775808,[f(A),C,A]) :- B = h([0],g(A,C),h(g(-0.0,b),"",[])), call(->, p2091_q(B,_), true).
p2091(c,B) :- (((compare(A, C, f(A)), nonvar(B)) ; !, (p2091_q(B,A), A is abs(max(3,A)))), ((! ; C = 17) -> catch((p2091_q(A,C)), error(E,_), (A = h(-1,h(c,C,A),[]))) ; (A = [a,A] -> p2091_q(f(a),A) ; p2091_q(1,B)))).
sodp_prog(2091, random, [X,Y], p2091(X,Y), [p2091_q/2,p2091/2]).

:- set_prolog_flag(optimise, true).
p2092_q(1r3,f(a)).
p2092_q(f(a),g(a,b)) :- fail.
p2092_q(c,[]).
p2092_t(A,B) :- length(A, a).
p2092_t(A,B) :- p2092_q(A,B), must_be(integer, A).
p2092(X,Y,E,C,L,Z) :- catch((p2092_t(X,Y), fail ; X = after), ball(E), true).
sodp_prog(2092, exc, [X,Y,E,C,L,Z], p2092(X,Y,E,C,L,Z), [p2092_q/2,p2092/6,p2092_t/2]).

:- set_prolog_flag(optimise, true).
p2093_q("ab",b).
p2093_q(f(X),a) :- fail.
p2093_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, fail, nb_setval(p2093_v, done)), true, !.
p2093_i(last,_,_,_,_).
p2093(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2093_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2093, cleanup, [X,S,C,Ex,Z,L,B], p2093(X,S,C,Ex,Z,L,B), [p2093_q/2,p2093/7,p2093_i/5]).

:- set_prolog_flag(optimise, false).
p2094_q([X|_],1.0) :- !.
p2094_q(2,2).
p2094_q(1.0,c) :- true.
p2094_q(1.0,a) :- fail.
p2094(f(g(-0.0,c)),B) :- (((C is gcd(float(7),1) -> compare(C, A, 1) ; true) *-> p2094_q(B,_) ; (p2094_q(1,A), C is 7)) ; ((A is A, C == g(h(C,"",C),[1.0])) -> (string(A) -> C is 1 ; 1 >= (1 / 1)) ; p2094_q(C,A))).
sodp_prog(2094, random, [X,Y], p2094(X,Y), [p2094_q/2,p2094/2]).

:- set_prolog_flag(optimise, false).
p2095_q(f(f(c)),f(b)) :- !.
p2095_q(c,[x]) :- !.
p2095_q(f(b),c).
p2095_q(g(a,b),1).
p2095_q(g(X,X),f(f(c))).
p2095_q(1,1.0).
p2095(f(a),1r3,0) :- !.
p2095("ab",1r3,1).
p2095(X,g(X,b),2).
sodp_prog(2095, index, [K,V,I,Z], p2095(f(f(c)),1r3,I), [p2095_q/2,p2095/3]).

:- set_prolog_flag(optimise, true).
p2096_q(a,g(a,b)) :- true.
p2096_q([],1).
p2096_q(1r3,1).
p2096(f(A),f("")) :- A = A, (C = f(0) -> B = f(_) ; true).
p2096(B,B) :- findall(C, (catch((findall(C, (p2096_q(f(a),A)), A)), E, ((! *-> compare(A, B, C) ; C @< f)))), C).
sodp_prog(2096, random, [X,Y], p2096(X,Y), [p2096_q/2,p2096/2]).

:- set_prolog_flag(optimise, false).
p2097(0,A,B,R) :- catch(R is float((max(100,9223372036854775807) // 2)), error(E,C), R = caught(E,C)).
p2097(1,A,B,R) :- ( R is B -> true ; R = no ).
p2097(2,A,B,R) :- ((7 - 2.5) mod (B << 0)) < (100 >> min(7,0)), R is (7 + -(7)).
sodp_prog(2097, arith, [N,R], p2097(N,100000000000000000000,0,R), [p2097/4]).

:- set_prolog_flag(optimise, true).
p2098(X,Y,B) :- A = C.
p2098(X,Y,A) :- !, Y = C, Y = C.
sodp_prog(2098, head, [[U|W],g(U,W),Z,U,W], p2098([U|W],g(U,W),Z), [p2098/3]).

:- set_prolog_flag(optimise, true).
p2099(X,Y,B) :- A = A, var(B), X = f('A b').
p2099(X,Y,f(h(h(B,-9223372036854775808,B),g(C,B),h(-1,123456789012345678901234567890,a)))) :- A = f([A,[]|C]).
p2099(X,Y,B) :- !, Y = f(f).
sodp_prog(2099, head, [X,g(U,W),Z,U,W], p2099(X,g(U,W),Z), [p2099/3]).

:- set_prolog_flag(optimise, false).
p2100_e(a,a,1).
p2100_e(a,b,1).
p2100_e(b,b,2).
p2100_e(b,c,5).
p2100_e(c,b,1).
:- table p2100_t(+,+,last).
p2100_t(X,Y,D) :- p2100_e(X,Y,D).
p2100(L) :- findall(X-Y-D, p2100_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2100, tabled, [L], p2100(L), [p2100_e/3,p2100/1]).

:- set_prolog_flag(optimise, false).
p2101_e(a,d,2).
p2101_e(b,c,5).
p2101_e(d,b,5).
p2101_e(d,c,5).
p2101_e(d,d,5).
:- table p2101_t/2.
p2101_t(X,Y) :- p2101_e(X,Y,_).
p2101_t(X,Y) :- p2101_e(X,Z,_), p2101_t(Z,Y).
p2101(L) :- findall(X-Y, (p2101_t(X,Y)), L0), sort(L0, L).
p2101_c(X,Y) :- p2101_t(X,X).
sodp_prog(2101, tabled, [L,M], (p2101(L), findall(X-Y, p2101_c(X,Y), M0), sort(M0,M)), [p2101_e/3,p2101/1]).

:- set_prolog_flag(optimise, false).
p2102_q(f(b),[]).
p2102_q([],f(f(c))).
p2102_q(f(X),g(a,b)) :- !.
p2102_q(f(a),Y).
p2102(g(h(2,A,B),f(C)),C) :- (\+ ((p2102_q(B,C) ; true)) ; findall(A, (p2102_q(A,C)), A)).
p2102("",C) :- C = A, \+ (true).
p2102(A,C) :- (C = g(f(C),h(0,C,_)), B is 7).
sodp_prog(2102, random, [X,Y], p2102(X,Y), [p2102_q/2,p2102/2]).

:- set_prolog_flag(optimise, true).
p2103_q(f(f(c)),a).
p2103_q(a,1r3).
p2103("ab",K,R), integer(X) => throw(ball(X)).
p2103(_,Z,R) => throw(ball(X)).
sodp_prog(2103, ssu, [g(1,2),K,R,Z,W], p2103(g(1,2),K,R), [p2103_q/2,p2103/3]).

:- set_prolog_flag(optimise, true).
p2104_q(a,f(f(c))).
p2104_q([x],"ab").
p2104_q([X|_],[]) :- var(X).
p2104_q(_,"ab") :- fail.
p2104([g(C,2)],B) :- A = C, (throw(ball(_)), \+ (!)).
p2104(f(h(A,1,123456789012345678901234567890)),['A b',[C,C],[B|C]]) :- B = h(c,f([B]),f(A)), (p2104_q(_,C), C = C).
p2104(f(g(1.0,0)),f(g(-0.0,-9223372036854775808))) :- A = A, ((true -> p2104_q(a,_) ; fail), findall(B, (p2104_q(_,A)), C)).
sodp_prog(2104, random, [X,Y], p2104(X,Y), [p2104_q/2,p2104/2]).

:- set_prolog_flag(optimise, false).
p2105_q(1,1r3).
p2105_q(X,f(b)) :- nonvar(X).
p2105_q(f(f(c)),1).
p2105_q(1,[]).
p2105_q(g(X,X),123456789012345678901234567890) :- var(X).
p2105(123456789012345678901234567890,[H|T],0).
p2105([a],h(a,b,c),1).
p2105(1r3,f(f(X)),2) :- p2105_q(a,_).
sodp_prog(2105, index, [K,V,I,Z], p2105(K,V,I), [p2105_q/2,p2105/3]).

:- set_prolog_flag(optimise, false).
p2106_q(f(X),f(f(c))).
p2106_q(b,f(a)) :- !.
p2106_q(f(b),g(a,b)) :- true.
p2106(A,C) :- p2106_q(B,A).
p2106(g(1.0,1.0),B) :- p2106_q(C,B).
p2106(B,A) :- (call(((p2106_q(A,A) ; !, !))), ((var(A) -> C = _), (A = [b,[A,C,""]], compare(B, C, f(C))))).
sodp_prog(2106, random, [X,Y], p2106(X,Y), [p2106_q/2,p2106/2]).

:- set_prolog_flag(optimise, false).
p2107_e(b,b,1).
p2107_e(c,b,1).
p2107_e(c,c,1).
:- table p2107_t/1, p2107_u/1.
p2107_t(X) :- p2107_e(X,Y,_), tnot(p2107_t(Y)).
p2107_u(X) :- member(X,[a,b]), tnot(p2107_u(X)).
p2107(X,T) :- member(X,[a,b,c,d]), call_delays(p2107_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2107, tabled, [X,T], p2107(X,T), [p2107_e/3,p2107/2]).

:- set_prolog_flag(optimise, false).
p2108(X,Y,A) :- Y = C, var(B), A = f(f(1)), !.
p2108(X,Y,C) :- X = h(g(a,B),[0],f(B)), Y = [].
p2108(X,Y,B) :- C = h([C],1.5,A), A = h(A,f(0),a), !, Y = g(f(17),-9223372036854775808), Y = f(C).
sodp_prog(2108, head, [f(U),g(U,W),Z,U,W], p2108(f(U),g(U,W),Z), [p2108/3]).

:- set_prolog_flag(optimise, true).
p2109_q(g(a,b),b) :- true.
p2109_q(f(b),1) :- true.
p2109(B,h(1r3,f(B),A)) :- A = f(B), (true ; p2109_q(A,A)).
p2109(C,A) :- ((100 > A -> B = h(-1,-0.0,b) ; B @< g(b,g(17,C))), ((B / B) =:= (2.5 // 2), 1.5 =\= (3 << 1))).
p2109(B,A) :- (compare(A, C, g(123456789012345678901234567890,A)), p2109_q(a,A)).
sodp_prog(2109, random, [X,Y], p2109(X,Y), [p2109_q/2,p2109/2]).

:- set_prolog_flag(optimise, false).
p2110_q([],[x]).
p2110_q(X,123456789012345678901234567890) :- var(X).
p2110_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, fail, nb_setval(p2110_v, done)), throw(after).
p2110_i(last,_,_,_,_).
p2110(X,S,C,Ex,Z,L,B) :- catch(once(p2110_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2110, cleanup, [X,S,C,Ex,Z,L,B], p2110(X,S,C,Ex,Z,L,B), [p2110_q/2,p2110/7,p2110_i/5]).

:- set_prolog_flag(optimise, true).
p2111(X,Y,A) :- X = C, integer(C), X = 123456789012345678901234567890, A = f([B|C]).
p2111(X,Y,C) :- A = 0, compare(A, C, h(B,B,B)).
p2111(X,Y,A) :- Y = f(f(17)), Y = [C,g(B,A)].
sodp_prog(2111, head, [1.5,Y,Z,U,W], p2111(1.5,Y,Z), [p2111/3]).

:- set_prolog_flag(optimise, false).
p2112_q(g(X,X),1) :- var(X).
p2112_q([],1r3).
p2112_q([x],f(a)) :- true.
p2112_q([x],f(f(c))).
p2112(g(17,a),C) :- throw(B).
sodp_prog(2112, random, [X,Y], p2112(X,Y), [p2112_q/2,p2112/2]).

:- set_prolog_flag(optimise, false).
p2113_q(f(a),f(b)).
p2113_q(X,1r3) :- nonvar(X).
p2113(B,[[A,1.5]|A]) :- A = f(C), (! -> A = -9223372036854775808 ; p2113_q(B,_)).
sodp_prog(2113, random, [X,Y], p2113(X,Y), [p2113_q/2,p2113/2]).

:- set_prolog_flag(optimise, true).
p2114(0,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
p2114(1,A,B,R) :- C = (B mod pi), D is C + 1, R is (B / A), R2 = D.
sodp_prog(2114, arith, [N,R], p2114(N,2.5,-1,R), [p2114/4]).

:- set_prolog_flag(optimise, false).
p2115_e(b,b,1).
p2115_e(b,c,3).
p2115_e(b,d,4).
p2115_e(c,c,2).
p2115_e(d,c,1).
:- table p2115_t/1, p2115_u/1.
p2115_t(X) :- p2115_e(X,Y,_), tnot(p2115_t(Y)).
p2115_u(a) :- tnot(p2115_u(b)).
p2115_u(b) :- tnot(p2115_u(a)).
p2115_u(c) :- tnot(p2115_u(a)).
p2115(X,T) :- member(X,[a,b,c,d]), call_delays(p2115_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2115, tabled, [X,T], p2115(X,T), [p2115_e/3,p2115/2]).

:- set_prolog_flag(optimise, true).
p2116_q("ab",1r3).
p2116_q(_,g(a,b)).
?=>((p2116(_,_,R), p2116_q(X,_)), (!, R = c)).
p2116(f(X),a,R), (X == a ; X == b) => !, R = c.
?=>((p2116(X,K,R), atom(X)), (R = f(X,Y))).
sodp_prog(2116, qssu, [g(1,2),K,R,Z,W], p2116(g(1,2),K,R), [p2116_q/2,p2116/3]).

:- set_prolog_flag(optimise, false).
p2117(0,A,B,R) :- C = sqrt(3), D is C + 1, R is ((-5 - 7) div min(0,(3 /\ 7))), R2 = D.
p2117(1,A,B,R) :- a < 2.5, R is (100 >> (sign(2) ^ 10)).
sodp_prog(2117, arith, [N,R], p2117(N,2.5,0,R), [p2117/4]).

:- set_prolog_flag(optimise, false).
p2118_q(a,_).
p2118_q(c,f(a)).
p2118_q([x],123456789012345678901234567890) :- true.
p2118_q([],[x]).
p2118_q(b,2).
p2118(X,f(X),0).
p2118(b,[],1) :- true.
p2118(1,[H|T],2).
p2118(a,[],3).
p2118(1r3,1,4) :- p2118_q(a,_).
sodp_prog(2118, index, [K,V,I,Z], p2118(1,V,I), [p2118_q/2,p2118/3]).

:- set_prolog_flag(optimise, true).
p2119_q([],f(a)).
p2119_q(g(X,X),f(b)) :- nonvar(X).
p2119_q(f(f(c)),2).
p2119_q(f(f(c)),Y).
p2119(1,f(b),0).
p2119(a,1,1).
p2119([H|T],f(f(X)),2) :- p2119_q(a,_).
p2119([a,b|T],f(f(X)),3) :- true.
p2119(h(_,_,d),h(a,b,c),4) :- true.
sodp_prog(2119, index, [K,V,I,Z], p2119(K,V,I), [p2119_q/2,p2119/3]).

:- set_prolog_flag(optimise, true).
p2120_q([],"ab").
p2120_q("ab",b).
p2120_q("ab",2).
p2120_q(g(a,b),[]).
p2120(A,f(-0.0)) :- call((((C = f([C,C,_]), C \== h(B,f(B),-9223372036854775808)), (p2120_q(B,C) -> p2120_q(A,A) ; p2120_q(A,A))))).
p2120(C,-1) :- (catch((p2120_q(f(a),A)), error(E,_), (p2120_q(1,B))), (p2120_q(f(a),_), p2120_q(_,_))).
sodp_prog(2120, random, [X,Y], p2120(X,Y), [p2120_q/2,p2120/2]).

:- set_prolog_flag(optimise, true).
p2121_q(X,g(a,b)) :- nonvar(X).
p2121_q([],b) :- !.
p2121(C,f(h(B,_,1r3))) :- (catch(((p2121_q(A,A) ; atom(C))), ball(E), ((B = [g(C,B)] *-> p2121_q(B,C) ; p2121_q(a,B)))), (((C + 2.5) =< (7 << 10) ; fail), (p2121_q(A,A), p2121_q(B,B)))).
sodp_prog(2121, random, [X,Y], p2121(X,Y), [p2121_q/2,p2121/2]).

:- set_prolog_flag(optimise, false).
p2122_e(a,b,2).
p2122_e(b,b,1).
p2122_e(c,a,2).
p2122_e(c,b,3).
p2122_e(c,c,3).
:- table p2122_t/2 as subsumptive.
p2122_t(X,Y) :- p2122_e(X,Y,_).
p2122_t(X,Y) :- p2122_e(X,Z,_), p2122_t(Z,Y).
p2122(L,M) :- findall(x, p2122_t(a,_), L), findall(Y, p2122_t(b,Y), M0), sort(M0, M).
sodp_prog(2122, tabled, [L,M], p2122(L,M), [p2122_e/3,p2122/2]).

:- set_prolog_flag(optimise, false).
p2123_q(c,c).
p2123_q(a,g(a,b)).
p2123_q(g(a,b),b).
p2123(B,B) :- B = C, p2123_q(A,C).
p2123(B,C) :- once((fail)).
p2123(A,h(f(1),a,B)) :- (((p2123_q(a,C), p2123_q(A,C)), findall(B, (compare(C, C, 1.5)), L)), call(((B == A *-> p2123_q(A,_) ; p2123_q(a,B))))).
sodp_prog(2123, random, [X,Y], p2123(X,Y), [p2123_q/2,p2123/2]).

:- set_prolog_flag(optimise, false).
p2124_q(a,1.0).
p2124_q(2,_).
p2124_q(2,1r3).
p2124_q(1r3,Y).
p2124(A,-1) :- call((p2124_q(A,_), !)).
p2124([-7r5,g(A,C),C|A],f(C)) :- p2124_q(A,B).
sodp_prog(2124, random, [X,Y], p2124(X,Y), [p2124_q/2,p2124/2]).

:- set_prolog_flag(optimise, true).
p2125_q(f(b),g(a,b)).
p2125_q(b,_) :- true.
p2125(_,Z,R), atom(X) => throw(ball(X)).
p2125(1,K,R), X \== Y => R = f(X,Y).
p2125("ab",K,R) => fail.
p2125(g(X,X),Z,R), X \== Y => (R = 1 ; R = 2).
sodp_prog(2125, ssu, [a,K,R,Z,W], p2125(a,K,R), [p2125_q/2,p2125/3]).

:- set_prolog_flag(optimise, false).
p2126(0,A,B,R) :- ( R is gcd((integer(random_float_x) << 1),((100 * 7) << 1)) -> true ; R = no ).
p2126(1,A,B,R) :- (gcd(A,7) >> (2 << 1)) > ((A div 2) /\ (B mod 9223372036854775807)), R is (-5 xor (A mod integer(7))).
sodp_prog(2126, arith, [N,R], p2126(N,_,5,R), [p2126/4]).

:- set_prolog_flag(optimise, false).
p2127_q(f(X),"ab").
p2127_q(a,[]).
p2127_q(2,[x]).
p2127(A,[A,A,h([],B,A)]) :- C = B, p2127_q(A,A).
sodp_prog(2127, random, [X,Y], p2127(X,Y), [p2127_q/2,p2127/2]).

:- set_prolog_flag(optimise, false).
p2128(0,A,B,R) :- R is gcd(((B - A) ^ 2),((B << 2) + (B mod 1))).
p2128(1,A,B,R) :- ( R is ((2.5 >> A) mod -5) -> true ; R = no ).
p2128(2,A,B,R) :- (2.5 /\ 100) > B, R is 0.
p2128(3,A,B,R) :- (B xor 2) < float((A ** 10)), R is (100 / ((3 div 100000000000000000000) << -1)).
sodp_prog(2128, arith, [N,R], p2128(N,a,-1,R), [p2128/4]).

:- set_prolog_flag(optimise, true).
p2129(0,A,B,R) :- R is 2.5.
p2129(1,A,B,R) :- R is (((1.5 >> A) rem (A mod 2)) /\ truncate(2)).
p2129(2,A,B,R) :- catch(R is 7, error(E,C), R = caught(E,C)).
p2129(3,A,B,R) :- R is msb(0), R == R, T is R.
sodp_prog(2129, arith, [N,R], p2129(N,2.5,5,R), [p2129/4]).

:- set_prolog_flag(optimise, true).
p2130_q(f(a),1r3) :- true.
p2130_q(1r3,f(f(c))).
p2130_q(f(f(c)),[x]).
p2130_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, true, nb_setval(p2130_v, done)), throw(after).
p2130_i(last,_,_,_,_).
p2130(X,S,C,Ex,Z,L,B) :- catch(p2130_i(X,S,C,Ex,Z), B, true).
sodp_prog(2130, cleanup, [X,S,C,Ex,Z,L,B], p2130(X,S,C,Ex,Z,L,B), [p2130_q/2,p2130/7,p2130_i/5]).

:- set_prolog_flag(optimise, false).
p2131_q(b,[x]).
p2131_q([],2) :- fail.
p2131(B,A) :- (p2131_q(_,_), B = A).
p2131(B,A) :- (p2131_q(A,C) ; (p2131_q(f(a),B), !)).
p2131(C,B) :- C = C, (call((fail ; !, p2131_q(B,A))) -> (compare(A, A, f(A)), true) ; findall(A, (max(A,C) =:= (3 + 2)), A)).
sodp_prog(2131, random, [X,Y], p2131(X,Y), [p2131_q/2,p2131/2]).

:- set_prolog_flag(optimise, false).
p2132_q(1r3,1).
p2132_q(1,f(b)).
p2132_q(1r3,f(a)).
p2132(g(a,X),b,0).
p2132(1.0,1.0,1) :- p2132_q(a,_).
p2132([H|T],f(f(X)),2).
p2132(f(X),h(_,_,d),3).
p2132(f(a),[a],4).
sodp_prog(2132, index, [K,V,I,Z], p2132(1.0,1.0,I), [p2132_q/2,p2132/3]).

:- set_prolog_flag(optimise, true).
p2133_q(1,_) :- true.
p2133_q(_,f(b)) :- !.
p2133(f(X),_,R), X = Y => !, R = c.
p2133(X,_,R), X > 0 => R = H-T.
p2133(_,_,R), X \== Y => !, R = c.
sodp_prog(2133, ssu, [7,K,R,Z,W], p2133(7,K,R), [p2133_q/2,p2133/3]).

:- set_prolog_flag(optimise, true).
p2134_e(a,a,2).
p2134_e(b,a,3).
p2134_e(b,b,5).
p2134_e(c,a,5).
p2134_e(c,b,4).
p2134_e(c,c,3).
:- table p2134_t/2.
p2134_t(X,X) :- p2134_e(X,_,_).
p2134_t(X,Y) :- p2134_t(X,Z), p2134_e(Z,Y,_).
p2134(L) :- findall(X-Y, (p2134_t(X,Y)), L0), sort(L0, L).
p2134_c(X,Y) :- p2134_t(X,Y).
sodp_prog(2134, tabled, [L,M], (p2134(L), findall(X-Y, p2134_c(X,Y), M0), sort(M0,M)), [p2134_e/3,p2134/1]).

:- set_prolog_flag(optimise, false).
p2135_q([X|_],"ab").
p2135_q(a,_) :- !.
p2135_q(g(X,X),f(f(c))).
p2135_q(a,g(a,b)).
p2135(B,C) :- A = h(h(g(A,'A b'),f(-1),g(C,B)),1.5,g(g(B,B),g(A,1))), (p2135_q(A,B), p2135_q(C,C)).
sodp_prog(2135, random, [X,Y], p2135(X,Y), [p2135_q/2,p2135/2]).

:- set_prolog_flag(optimise, false).
p2136_q(123456789012345678901234567890,[]).
p2136_q(a,g(a,b)).
p2136_q(f(f(c)),1.0) :- fail.
p2136_q([X|_],g(a,b)) :- fail.
p2136_q("ab",2) :- fail.
p2136_q("ab",Y).
p2136(g(X,b),f(f(X)),0).
p2136(1.0,1,1) :- !.
sodp_prog(2136, index, [K,V,I,Z], p2136(1r3,f(f(c)),I), [p2136_q/2,p2136/3]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, atom).
p2137("ab", X) :- X = "cd".
p2137(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(2137, flags, [A,B], p2137(A,B), [p2137/2]).

:- set_prolog_flag(optimise, false).
p2138_q(b,[x]).
p2138_q(f(b),b).
p2138_q(_,c).
p2138_t(A,B) :- A =.. B.
p2138_t(A,B) :- B = x, must_be(integer, A).
p2138(X,Y,E,C,L,Z) :- catch(\+ p2138_t(X,Y), E, true).
sodp_prog(2138, exc, [X,Y,E,C,L,Z], p2138(X,Y,E,C,L,Z), [p2138_q/2,p2138/6,p2138_t/2]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, chars).
p2139("ab", X) :- X = "cd".
p2139(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(2139, flags, [A,B], p2139(A,B), [p2139/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2140_d/1.
p2140_d(0).
p2140_d(1).
p2140_d(2).
p2140(L,M) :- findall(X, (p2140_d(X), retractall(p2140_d(_)), retract(p2140_d(X))), L), findall(Y, p2140_d(Y), M).
sodp_prog(2140, luv, [L,M], p2140(L,M), [p2140/2]).

:- set_prolog_flag(optimise, true).
p2141_q(2,f(a)).
p2141_q(1r3,Y).
p2141_q(f(b),1).
p2141_q(g(a,b),[]) :- true.
p2141(C,B) :- throw(ball(_)).
p2141(A,C) :- (ground(C), p2141_q(1,B)).
sodp_prog(2141, random, [X,Y], p2141(X,Y), [p2141_q/2,p2141/2]).

:- set_prolog_flag(optimise, true).
p2142_q(f(a),[x]).
p2142_q(g(X,X),f(a)) :- true.
p2142_q(X,f(f(c))) :- nonvar(X).
p2142("",B) :- C = f(f(c)), call((\+ (B = g(h(1,B,A),f('A b'))))).
sodp_prog(2142, random, [X,Y], p2142(X,Y), [p2142_q/2,p2142/2]).

:- set_prolog_flag(optimise, true).
p2143_q(a,b).
p2143_q(a,Y) :- fail.
p2143_q(1r3,"ab").
p2143(B,[1r3]) :- (A < 2 -> p2143_q(A,A) ; fail).
p2143(f(B),g(f(B),g(C,B))) :- p2143_q(A,_).
sodp_prog(2143, random, [X,Y], p2143(X,Y), [p2143_q/2,p2143/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2144_d/1.
p2144_d(0).
p2144_d(1).
p2144_d(2).
p2144(L,M) :- findall(R-X, (clause(p2144_d(X), true, R0), true, (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2144_d(Y), M).
sodp_prog(2144, luv, [L,M], p2144(L,M), [p2144/2]).

:- set_prolog_flag(optimise, true).
p2145(X,Y,C) :- A = f(A), !.
p2145(X,Y,C) :- !, Y = C, X = A, compare(A, B, g(B,B)).
sodp_prog(2145, head, [[U|W],Y,Z,U,W], p2145([U|W],Y,Z), [p2145/3]).

:- set_prolog_flag(optimise, true).
p2146_q(g(X,X),Y) :- !.
p2146_q(g(a,b),1).
p2146(C,h(A,123456789012345678901234567890,f(C))) :- (p2146_q(B,C) -> ((100 xor C) =< msb(2.5) ; p2146_q(A,_))).
p2146(17,A) :- C = g(f(B),A), catch((((A = A -> C = [c,-1|B] ; p2146_q(A,A)), (callable(A), C = -0.0))), E, (p2146_q(C,A))).
p2146(C,f([C,A,A|A])) :- (throw(C) -> (C = C -> 0 =\= \(B) ; p2146_q(a,A))).
sodp_prog(2146, random, [X,Y], p2146(X,Y), [p2146_q/2,p2146/2]).

:- set_prolog_flag(optimise, true).
p2147_e(a,a,1).
p2147_e(a,b,2).
p2147_e(b,b,4).
p2147_e(c,a,3).
p2147_e(c,b,2).
:- table p2147_t/1, p2147_u/1.
p2147_t(X) :- p2147_e(X,Y,_), tnot(p2147_t(Y)).
p2147_u(X) :- member(X,[a,b]), tnot(p2147_u(X)).
p2147(X,T) :- member(X,[a,b,c,d]), call_delays(p2147_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2147, tabled, [X,T], p2147(X,T), [p2147_e/3,p2147/2]).

:- set_prolog_flag(optimise, false).
p2148_q("ab","ab").
p2148_q(b,2).
p2148(C,B) :- (\+ ((fail, compare(B, C, [1.0|C]))) -> catch(((B @< f(g(B,C)), p2148_q(B,A))), _, ((integer(C) ; !, true))) ; call((p2148_q(A,A)))).
sodp_prog(2148, random, [X,Y], p2148(X,Y), [p2148_q/2,p2148/2]).

:- set_prolog_flag(optimise, true).
p2149_q([X|_],b).
p2149_q(b,1).
p2149(g([_,17,C|B],f(C)),B) :- ignore((p2149_q(1,B))).
p2149([[C,b,B],g(A,B)|A],[[17,A],2]) :- A = [[[B|A],a],B,f(h(2,17,A))], (A = h(f(-7r5),-7r5,[1r3,b,1.5]), C =@= [_,b|A]).
sodp_prog(2149, random, [X,Y], p2149(X,Y), [p2149_q/2,p2149/2]).

:- set_prolog_flag(optimise, false).
p2150_q(a,b).
p2150_q(X,g(a,b)) :- nonvar(X).
p2150(f(X),_,R), nonvar(X) => fail.
p2150(1.0,a,R), nonvar(X) => R = f(X,Y).
sodp_prog(2150, ssu, [b,K,R,Z,W], p2150(b,K,R), [p2150_q/2,p2150/3]).

:- set_prolog_flag(optimise, false).
p2151_q(g(a,b),1.0).
p2151_q(f(a),f(b)).
p2151_q(1,1r3).
p2151(1,17) :- throw(ball(_)).
p2151(f([A,-0.0,B|B]),C) :- \+ (B is ((A div 2.5) * (1 /\ 100))).
p2151(A,[g(_,A),"ab",h(C,A,-0.0)]) :- (fail *-> C = A ; compound(B)).
sodp_prog(2151, random, [X,Y], p2151(X,Y), [p2151_q/2,p2151/2]).

:- set_prolog_flag(optimise, false).
p2152(A,B,C) :- catch((nb_delete(p2152_k2), nb_getval(p2152_k2, B), nb_delete(p2152_k2), nb_getval(p2152_k2, A)), error(E,_), C = e(E)).
p2152(x,y,z).
sodp_prog(2152, global, [A,B,C], p2152(A,B,C), [p2152/3]).

:- set_prolog_flag(optimise, true).
p2153_q(b,Y).
p2153_q(f(a),f(f(c))).
p2153_q(1r3,1r3).
p2153_t(A,B) :- call((A, B)).
p2153_t(A,B) :- A = 1, msort(A, B).
p2153(X,Y,E,C,L,Z) :- catch((p2153_t(X,Y), fail ; X = after), f(E,_,_), true).
sodp_prog(2153, exc, [X,Y,E,C,L,Z], p2153(X,Y,E,C,L,Z), [p2153_q/2,p2153/6,p2153_t/2]).

:- set_prolog_flag(optimise, false).
p2154_q(_,123456789012345678901234567890).
p2154_q(X,f(b)) :- nonvar(X).
p2154_q([],[]) :- !.
p2154_q(123456789012345678901234567890,123456789012345678901234567890).
p2154(f(1),1.0) :- call((p2154_q(B,_), !)).
sodp_prog(2154, random, [X,Y], p2154(X,Y), [p2154_q/2,p2154/2]).

:- set_prolog_flag(optimise, true).
p2155(0,A,B,R) :- 1 < A, R is (((B / "a") << 3) xor 3).
p2155(1,A,B,R) :- ( R is (100 ^ 1) -> true ; R = no ).
sodp_prog(2155, arith, [N,R], p2155(N,_,5,R), [p2155/4]).

:- set_prolog_flag(optimise, true).
p2156_q(123456789012345678901234567890,g(a,b)).
p2156_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), external_exception(Ex), true), true.
p2156_i(last,_,_,_,_).
p2156(X,S,C,Ex,Z,L,B) :- catch(once(p2156_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2156, cleanup, [X,S,C,Ex,Z,L,B], p2156(X,S,C,Ex,Z,L,B), [p2156_q/2,p2156/7,p2156_i/5]).

:- set_prolog_flag(optimise, false).
p2157_e(a,c,5).
p2157_e(a,d,1).
p2157_e(b,d,1).
p2157_e(c,c,1).
p2157_e(d,b,3).
p2157_e(d,d,4).
:- table p2157_t/2 as subsumptive.
p2157_t(X,Y) :- p2157_e(X,Y,_).
p2157_t(X,Y) :- p2157_e(X,Z,_), p2157_t(Z,Y).
p2157(L,M) :- findall(x, p2157_t(a,_), L), findall(Y, p2157_t(a,Y), M0), sort(M0, M).
sodp_prog(2157, tabled, [L,M], p2157(L,M), [p2157_e/3,p2157/2]).

:- set_prolog_flag(optimise, true).
p2158_e(a,a,3).
p2158_e(a,b,1).
:- table p2158_t(+,+,+).
p2158_t(X,Y,D) :- p2158_e(X,Y,D).
p2158(L) :- findall(X-Y-D, p2158_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2158, tabled, [L], p2158(L), [p2158_e/3,p2158/1]).

:- set_prolog_flag(optimise, false).
p2159_e(a,d,1).
p2159_e(d,b,3).
p2159_e(d,c,4).
:- table p2159_t/1, p2159_u/1.
p2159_t(X) :- p2159_e(X,Y,_), tnot(p2159_t(Y)).
p2159_u(X) :- member(X,[a,b]), tnot(p2159_u(X)).
p2159(X,T) :- member(X,[a,b,c,d]), call_delays(p2159_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2159, tabled, [X,T], p2159(X,T), [p2159_e/3,p2159/2]).

:- set_prolog_flag(optimise, true).
p2160_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2160_w(_) :- throw(end).
p2160_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p2160_h(K, O) ; Out = [B|O], p2160_h(K, O) ).
p2160(O,Os,E,B) :- findall(x, p2160_h(p2160_w([a,f(B),a]), O), Os).
sodp_prog(2160, shift, [O,Os,E,B], p2160(O,Os,E,B), [p2160/4,p2160_w/1,p2160_h/2]).

:- set_prolog_flag(optimise, false).
p2161(0,A,B,R) :- ( R is float(-(A)) -> true ; R = no ).
p2161(1,A,B,R) :- min(2,(7 mod A)) =:= gcd(abs(2),1), R is (min(max(3,3),(-5 mod 0)) mod 0).
p2161(2,A,B,R) :- R is gcd((truncate(B) mod 0),(7 >> (-5 /\ 100))).
sodp_prog(2161, arith, [N,R], p2161(N,1,2,R), [p2161/4]).

:- set_prolog_flag(optimise, true).
p2162_q(f(f(c)),[x]).
p2162_q(c,2) :- fail.
p2162_q(X,[x]) :- var(X).
p2162_q(X,1r3) :- nonvar(X).
p2162([g(C,C),"ab",1.0|A],B) :- (p2162_q(1,C) -> A is (-5 >> (1 ** 3)) ; p2162_q(f(a),_)).
p2162(A,B) :- (B is min((100 div 2),A) -> float(B) ; B is msb(-5)).
sodp_prog(2162, random, [X,Y], p2162(X,Y), [p2162_q/2,p2162/2]).

:- set_prolog_flag(optimise, false).
p2163_q(a,a).
p2163_q(f(f(c)),f(f(c))).
p2163(1.0,K,R), ! => !, R = c.
p2163(b,K,R) => R = X.
p2163(_,_,R) => throw(ball(X)).
p2163(a,K,R), atom(X) => true.
sodp_prog(2163, ssu, ["ab",K,R,Z,W], p2163("ab",K,R), [p2163_q/2,p2163/3]).

:- set_prolog_flag(optimise, true).
p2164_q(X,[]) :- nonvar(X).
p2164_q(f(a),"ab").
p2164_q(2,g(a,b)) :- !.
p2164_q(g(a,b),1).
p2164(-7r5,"ab") :- call((fail ; !, p2164_q(A,_))).
sodp_prog(2164, random, [X,Y], p2164(X,Y), [p2164_q/2,p2164/2]).

:- set_prolog_flag(optimise, false).
p2165_q(c,[]).
p2165_q(_,f(f(c))).
p2165_q(123456789012345678901234567890,1).
p2165_q(f(X),Y).
p2165(h([_,B],g(123456789012345678901234567890,B),f(A)),-1) :- (p2165_q(C,B) ; p2165_q(f(a),_)).
sodp_prog(2165, random, [X,Y], p2165(X,Y), [p2165_q/2,p2165/2]).

:- set_prolog_flag(optimise, true).
p2166_q(g(X,X),[x]) :- !.
p2166_q(f(f(c)),1).
p2166_q([],2).
p2166_q("ab",123456789012345678901234567890) :- !.
p2166(A,f(g(C,c))) :- C = -7r5, (B = g([],-0.0), p2166_q(A,A)).
sodp_prog(2166, random, [X,Y], p2166(X,Y), [p2166_q/2,p2166/2]).

:- set_prolog_flag(optimise, true).
p2167_q(1r3,123456789012345678901234567890).
p2167_q(2,1.0).
p2167(A,B) :- findall(A, (catch((findall(B, (p2167_q(_,A)), C)), E, ((A \=@= g(a,[C,C,a|C]), compare(A, C, 1.0))))), B).
sodp_prog(2167, random, [X,Y], p2167(X,Y), [p2167_q/2,p2167/2]).

:- set_prolog_flag(optimise, false).
p2168_q(1,123456789012345678901234567890).
p2168_q(X,[]) :- nonvar(X).
p2168_q(X,_) :- var(X).
p2168_q(1.0,[x]).
p2168(B,B) :- throw(ball(A)).
sodp_prog(2168, random, [X,Y], p2168(X,Y), [p2168_q/2,p2168/2]).

:- set_prolog_flag(optimise, true).
p2169_q(f(f(c)),"ab").
p2169_q(f(a),a) :- fail.
p2169_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, exception(Ex), Z = bound), X == 1.
p2169_i(last,_,_,_,_).
p2169(X,S,C,Ex,Z,L,B) :- catch(once(p2169_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2169, cleanup, [X,S,C,Ex,Z,L,B], p2169(X,S,C,Ex,Z,L,B), [p2169_q/2,p2169/7,p2169_i/5]).

:- set_prolog_flag(optimise, true).
p2170_q("ab",_).
p2170_q(f(X),g(a,b)).
p2170(B,A) :- throw(ball(_)).
sodp_prog(2170, random, [X,Y], p2170(X,Y), [p2170_q/2,p2170/2]).

:- set_prolog_flag(optimise, true).
p2171_q(123456789012345678901234567890,Y).
p2171_q(b,_).
p2171(C,B) :- catch((call(((p2171_q(C,A) -> B = g(f(A),f(B)) ; atom(A))))), ball(E), (((atom(A), C is max(0,3)) ; !, throw(A)))).
p2171(1,[[B],A,h(A,1,A)]) :- B = g(h(B,1.0,g(C,"ab")),[1]), call(;, p2171_q(C,_), true).
sodp_prog(2171, random, [X,Y], p2171(X,Y), [p2171_q/2,p2171/2]).

:- set_prolog_flag(optimise, false).
p2172_q(2,g(a,b)).
p2172_q(1,123456789012345678901234567890).
p2172_q(f(X),1r3) :- true.
p2172_q(g(a,b),a).
p2172(B,h([1.0,-0.0|C],B,f(a))) :- B = A, findall(B, (catch((p2172_q(C,_)), _, (p2172_q(_,_)))), L).
sodp_prog(2172, random, [X,Y], p2172(X,Y), [p2172_q/2,p2172/2]).

:- set_prolog_flag(optimise, false).
p2173_q(_,Y).
p2173_q(f(X),[x]).
p2173_q(123456789012345678901234567890,Y).
p2173([H|T],g(a,X),0).
p2173(f(f(X)),[a],1).
sodp_prog(2173, index, [K,V,I,Z], p2173(a,V,I), [p2173_q/2,p2173/3]).

:- set_prolog_flag(optimise, false).
p2174_q(b,[]).
p2174_q(f(f(c)),[]).
p2174_q(_,b).
p2174_q(c,a).
p2174(h(C,f(C),A),g([B],123456789012345678901234567890)) :- (findall(B, (catch((C is ((3 xor 2) ** 10)), error(E,_), (B is B))), A) ; !, findall(A, ((true ; A is max((C xor 2),C))), L)).
p2174(B,B) :- B = f(2), p2174_q(C,A).
sodp_prog(2174, random, [X,Y], p2174(X,Y), [p2174_q/2,p2174/2]).

:- set_prolog_flag(optimise, false).
p2175_q(X,1.0) :- var(X).
p2175_q([x],Y).
p2175_q([X|_],c).
p2175(h(g(C,B),f(C),A),A) :- B = A, \+ (B = A).
p2175(1,A) :- ((true -> fail ; A = g([123456789012345678901234567890,B|C],[C,123456789012345678901234567890])) ; !, (callable(B), atom(C))).
sodp_prog(2175, random, [X,Y], p2175(X,Y), [p2175_q/2,p2175/2]).

:- set_prolog_flag(optimise, true).
p2176_q(c,[]).
p2176_q(_,[]).
p2176_q(123456789012345678901234567890,f(a)).
p2176_t(A,B) :- p2176_q(A,B).
p2176_t(A,B) :- true, arg(x, A, B).
p2176(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2176_t(X,Y), L), E, true).
sodp_prog(2176, exc, [X,Y,E,C,L,Z], p2176(X,Y,E,C,L,Z), [p2176_q/2,p2176/6,p2176_t/2]).

:- set_prolog_flag(optimise, true).
p2177_q(g(a,b),1) :- !.
p2177_q(2,f(f(c))) :- !.
p2177_q(1,123456789012345678901234567890).
p2177_q(123456789012345678901234567890,f(a)).
p2177(A,c) :- (A is 1 -> p2177_q(_,_) ; true).
p2177(B,C) :- \+ (catch((compare(B, B, a)), ball(E), (p2177_q(1,C)))).
p2177(f(a),A) :- ((A @< a, p2177_q(A,_)) -> p2177_q(C,_)).
sodp_prog(2177, random, [X,Y], p2177(X,Y), [p2177_q/2,p2177/2]).

:- set_prolog_flag(optimise, true).
p2178_q(g(X,X),[x]) :- !.
p2178_q([x],1.0).
p2178_q(X,1r3) :- var(X).
p2178_q(b,123456789012345678901234567890).
p2178(A,C) :- (call((p2178_q(C,_), !)) -> call(p2178_q, C, B)).
p2178(g(1.0,C),B) :- ((true ; !) -> (true, p2178_q(_,_)) ; (fail ; A is ((100 - 7) ** 10))).
sodp_prog(2178, random, [X,Y], p2178(X,Y), [p2178_q/2,p2178/2]).

:- set_prolog_flag(optimise, true).
p2179_q(c,Y).
p2179_q(f(a),Y).
p2179_q(a,[x]) :- !.
p2179_q(b,"ab") :- fail.
p2179(h(_,_,d),f(a),0) :- !.
p2179(1r3,"ab",1) :- true.
p2179(X,f(X),2).
sodp_prog(2179, index, [K,V,I,Z], p2179(K,V,I), [p2179_q/2,p2179/3]).

:- set_prolog_flag(optimise, false).
p2180_q(1r3,1.0) :- !.
p2180_q(2,[x]).
p2180_q(1r3,f(b)).
p2180(17,B) :- call(;, p2180_q(B,_), true).
p2180(_,C) :- (compare(C, B, f(C)), p2180_q(A,A)).
p2180(B,C) :- (p2180_q(a,A), (A * "a") =\= (B >> C)).
sodp_prog(2180, random, [X,Y], p2180(X,Y), [p2180_q/2,p2180/2]).

:- set_prolog_flag(optimise, true).
p2181_q(f(f(c)),1).
p2181_q([x],f(f(c))).
p2181_q(2,1.0).
p2181_q([],1) :- !.
p2181_q(_,"ab") :- !.
p2181(1.0,b,0) :- p2181_q(a,_).
p2181(1r3,f(b),1) :- p2181_q(a,_).
p2181(h(_,_,d),[H|T],2) :- true.
p2181(g(a,X),h(a,b,c),3) :- p2181_q(a,_).
p2181(b,g(X,b),4).
sodp_prog(2181, index, [K,V,I,Z], p2181(K,[a,b,c],I), [p2181_q/2,p2181/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p2182_d/1.
p2182_d(0).
p2182_d(1).
p2182_d(2).
p2182_d(3).
p2182(L,M) :- findall(R-X, (clause(p2182_d(X), true, R0), assertz(p2182_d(9)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2182_d(Y), M).
sodp_prog(2182, luv, [L,M], p2182(L,M), [p2182/2]).

:- set_prolog_flag(optimise, true).
p2183_e(a,a,2).
p2183_e(a,b,1).
p2183_e(b,b,5).
:- table p2183_t/2.
p2183_t(X,X) :- p2183_e(X,_,_).
p2183_t(X,Y) :- p2183_e(X,Z,_), p2183_t(Z,Y).
p2183(L) :- findall(X-Y, (p2183_t(X,Y)), L0), sort(L0, L).
p2183_c(X,Y) :- p2183_t(X,b).
sodp_prog(2183, tabled, [L,M], (p2183(L), findall(X-Y, p2183_c(X,Y), M0), sort(M0,M)), [p2183_e/3,p2183/1]).

:- set_prolog_flag(optimise, true).
p2184_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2184_w(_) :- throw(end).
p2184_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p2184_h(K, O) ; Out = [B|O], p2184_h(K, O) ).
p2184(O,Os,E,B) :- (p2184_h(p2184_w([]), O), !).
sodp_prog(2184, shift, [O,Os,E,B], p2184(O,Os,E,B), [p2184/4,p2184_w/1,p2184_h/2]).

:- set_prolog_flag(optimise, true).
p2185_q([],1r3).
p2185_q(1.0,1r3).
p2185_q([],Y).
p2185_q(123456789012345678901234567890,2).
p2185_q(f(b),f(b)) :- true.
p2185([a,b|T],a,0) :- p2185_q(a,_).
p2185(f(f(X)),"ab",1) :- !.
sodp_prog(2185, index, [K,V,I,Z], p2185([],V,I), [p2185_q/2,p2185/3]).

:- set_prolog_flag(optimise, false).
p2186_q(g(a,b),"ab").
p2186_q(f(a),1).
p2186_q("ab",c).
p2186(f(17),B) :- catch((throw(ball(B))), E, ((true ; !, !))).
p2186(C,f(h(c,B,""))) :- B = f([g(B,c)]), (call((B = g([f,B,1r3],[A|A]))) ; !, (p2186_q(C,A) ; !, 7 > (1 * C))).
p2186(g("",g(B,17)),B) :- (true ; p2186_q(B,B)).
sodp_prog(2186, random, [X,Y], p2186(X,Y), [p2186_q/2,p2186/2]).

:- set_prolog_flag(optimise, true).
p2187(0,A,B,R) :- (\(3) * (100 >> a)) > (B + 7), R is e.
p2187(1,A,B,R) :- A =:= (B div -5), R is 2.5.
p2187(2,A,B,R) :- catch(R is ((3 * (-5 // -5)) div max(100,2.5)), error(E,C), R = caught(E,C)).
p2187(3,A,B,R) :- R is (3 ^ 10).
sodp_prog(2187, arith, [N,R], p2187(N,a,-1,R), [p2187/4]).

:- set_prolog_flag(optimise, true).
p2188_q([],c).
p2188_q(c,[x]).
p2188_q(f(f(c)),b).
p2188_q([],[x]) :- true.
p2188(f(17),B) :- catch((findall(A, ((! *-> ! ; !)), A)), error(E,_), (\+ ((true, true)))).
p2188(A,C) :- B = f(A), findall(B, ((findall(A, (!), L), catch((atomic(A)), E, (compare(C, B, f(A)))))), A).
p2188(f(g(B,'A b')),A) :- A = h(A,g(123456789012345678901234567890,f(-9223372036854775808)),h(C,[C],-7r5)), call((((2.5 =:= gcd(100,A), true), p2188_q(B,C)))).
sodp_prog(2188, random, [X,Y], p2188(X,Y), [p2188_q/2,p2188/2]).

:- set_prolog_flag(optimise, true).
p2189_q(f(a),Y).
p2189_q(X,[]) :- nonvar(X).
p2189([],a,R), X = Y => R = X.
p2189(_,a,R), nonvar(X) => p2189_q(X,R).
p2189(a,K,R), ! => !, R = c.
p2189([H|T],_,R), X > 0 => p2189_q(X,R).
sodp_prog(2189, ssu, [a,K,R,Z,W], p2189(a,K,R), [p2189_q/2,p2189/3]).

:- set_prolog_flag(optimise, false).
p2190_q(123456789012345678901234567890,f(f(c))).
p2190_q(1.0,2).
p2190(_,_,R) => (R = 1 ; R = 2).
p2190(b,_,R), X == a => !, R = c.
p2190(X,Z,R) => R = f(X,Y).
sodp_prog(2190, ssu, [7,K,R,Z,W], p2190(7,K,R), [p2190_q/2,p2190/3]).

:- set_prolog_flag(optimise, false).
p2191_q(X,f(f(c))) :- nonvar(X).
p2191_q(X,1r3) :- var(X).
p2191(1,Z,R) => R = H-T.
p2191("ab",K,R), X == a => p2191_q(X,R).
p2191(f(a),Z,R), nonvar(X) => true.
sodp_prog(2191, ssu, [g(1,2),K,R,Z,W], p2191(g(1,2),K,R), [p2191_q/2,p2191/3]).

:- set_prolog_flag(optimise, false).
p2192_q(_,1r3).
p2192_q(b,1r3).
p2192_q(X,b) :- nonvar(X).
p2192_q(a,f(f(c))).
p2192_q([x],1).
p2192([H|T],h(a,b,c),0) :- p2192_q(a,_).
p2192([H|T],[a],1) :- p2192_q(a,_).
sodp_prog(2192, index, [K,V,I,Z], p2192(1.0,[a,b,c],I), [p2192_q/2,p2192/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p2193_d/1.
p2193_d(0).
p2193_d(1).
p2193_d(2).
p2193(X,M) :- p2193_d(X), retract(p2193_d(0)), findall(Y, p2193_d(Y), M).
sodp_prog(2193, luv, [L,M], p2193(L,M), [p2193/2]).

:- set_prolog_flag(optimise, true).
p2194_q(b,b).
p2194_q([],Y) :- true.
p2194(-9223372036854775808,A) :- call((((3 div 7) > 0 -> B @< 1r3 ; B is sign((3 << 0))))).
p2194(B,A) :- A = f(g(1.0,f(C))), call((((p2194_q(1,C) -> p2194_q(C,_) ; A @< A) ; call((A = f(f(C))))))).
p2194(B,[h(B,B,""),g(C,"ab"),f(a)|A]) :- ((call((p2194_q(_,C))), (p2194_q(_,B) ; !, B = 1)) ; (catch((C = -9223372036854775808), error(E,_), (p2194_q(A,_))) *-> (!, p2194_q(_,C)) ; (! ; A == h(1.5,123456789012345678901234567890,'A b')))).
sodp_prog(2194, random, [X,Y], p2194(X,Y), [p2194_q/2,p2194/2]).

:- set_prolog_flag(optimise, false).
p2195(0,A,B,R) :- R is truncate(\((2.5 >> 1))).
p2195(1,A,B,R) :- R is ((-(1) // (2 << 10)) - min(B,(0 - -5))).
p2195(2,A,B,R) :- ((B mod 2) / A) > (A * (2.5 + 100)), R is gcd(A,7).
sodp_prog(2195, arith, [N,R], p2195(N,-7,-1,R), [p2195/4]).

:- set_prolog_flag(optimise, false).
p2196_q(f(f(c)),1).
p2196_q(f(b),g(a,b)).
p2196_q(b,1.0).
p2196_q(_,"ab").
p2196(1,f(a),0) :- !.
p2196(a,[H|T],1).
p2196(123456789012345678901234567890,1,2) :- true.
p2196(X,h(_,_,d),3).
sodp_prog(2196, index, [K,V,I,Z], p2196(K,c,I), [p2196_q/2,p2196/3]).

:- set_prolog_flag(optimise, true).
p2197_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2197_w(_) :- shift(end).
p2197_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p2197_h(K, O) ; Out = [B|O], p2197_h(K, O) ).
p2197(O,Os,E,B) :- catch(p2197_h(p2197_w([1,2,3,4]), O), E, true).
sodp_prog(2197, shift, [O,Os,E,B], p2197(O,Os,E,B), [p2197/4,p2197_w/1,p2197_h/2]).

:- set_prolog_flag(optimise, true).
p2198(X,Y,B) :- atom(C), !, Y = f([]), A = [g(2,C),f(a)], X = 1.0.
p2198(X,Y,C) :- A = f(C), Y = f(-0.0), max(3,2) =:= 7, !, Y = 123456789012345678901234567890.
p2198(X,Y,A) :- A = f(g(A,-9223372036854775808)), Y = ["",A], max(A,1) > 7.
sodp_prog(2198, head, [[U|W],h(h(-7r5,0,1),f(a),g(123456789012345678901234567890,17)),Z,U,W], p2198([U|W],h(h(-7r5,0,1),f(a),g(123456789012345678901234567890,17)),Z), [p2198/3]).

:- set_prolog_flag(optimise, false).
p2199(0,A,B,R) :- R is 0.
p2199(1,A,B,R) :- catch(R is 2.5, error(E,C), R = caught(E,C)).
p2199(2,A,B,R) :- C = 2.5, D is C + 1, R is (100000000000000000000 ^ 0), R2 = D.
sodp_prog(2199, arith, [N,R], p2199(N,_,5,R), [p2199/4]).

:- set_prolog_flag(optimise, false).
p2200(X,Y,g(-0.0,g(B,h(1r3,b,C)))) :- A = f([C|C]).
p2200(X,Y,-1) :- A = f(0), X = B.
p2200(X,Y,A) :- X = g(A,f(17)), atomic(A), A = f(0), X = [g(C,1.5),g(_,b),f(A)].
sodp_prog(2200, head, [f(U),g(g(f,-1),-0.0),Z,U,W], p2200(f(U),g(g(f,-1),-0.0),Z), [p2200/3]).

:- set_prolog_flag(optimise, true).
p2201_q(1,1r3).
p2201_q(123456789012345678901234567890,[x]) :- !.
p2201_q(c,_).
p2201_q("ab",f(b)).
p2201(123456789012345678901234567890,C) :- (findall(A, ((B = A ; C < 0)), C), catch((call(->, p2201_q(C,_), true)), error(E,_), (catch((atom(A)), E, (A = [f(1),c,1.5]))))).
p2201(A,[B,f(A)]) :- forall(p2201_q(A,C), (throw(oops))).
sodp_prog(2201, random, [X,Y], p2201(X,Y), [p2201_q/2,p2201/2]).

:- set_prolog_flag(optimise, true).
p2202(X,Y,B) :- Y = g([C|B],g(C,"")), A = A.
p2202(X,Y,h(f([C,A]),f,f(f(123456789012345678901234567890)))) :- Y = g("ab",f(C)), !.
sodp_prog(2202, head, [c,f([0,"ab",c]),Z,U,W], p2202(c,f([0,"ab",c]),Z), [p2202/3]).

:- set_prolog_flag(optimise, true).
p2203_q(f(a),"ab").
p2203_q(1r3,Y).
p2203(f(X),K,R), X \== Y => R = H-T.
p2203([],a,R), atom(X) => fail.
p2203(f(a),a,R), nonvar(X) => !, R = c.
sodp_prog(2203, ssu, [1.0,K,R,Z,W], p2203(1.0,K,R), [p2203_q/2,p2203/3]).

:- set_prolog_flag(optimise, true).
p2204_q(g(a,b),123456789012345678901234567890).
p2204_q(f(X),_).
p2204_q(b,g(a,b)) :- true.
p2204_q(_,1).
p2204(B,C) :- (rational(B), ground(A)).
p2204(C,A) :- catch((A is max_tagged_integer), E, (var(B))).
p2204(C,f(f(f))) :- (call((-(pi) < A)), (compare(C, A, ["",-9223372036854775808,C]), !)).
sodp_prog(2204, random, [X,Y], p2204(X,Y), [p2204_q/2,p2204/2]).

:- set_prolog_flag(optimise, false).
p2205_q([X|_],[x]).
p2205_q(f(X),f(f(c))).
p2205_q(1r3,g(a,b)).
p2205(C,B) :- ((! ; C is succ_x(A)), throw(ball(_))).
sodp_prog(2205, random, [X,Y], p2205(X,Y), [p2205_q/2,p2205/2]).

:- set_prolog_flag(optimise, true).
p2206_q(_,2).
p2206_q(123456789012345678901234567890,1.0).
p2206_q(2,1r3).
p2206_q(2,c).
p2206(h(_,_,d),g(X,b),0).
p2206([H|T],[a,b|T],1).
p2206(g(X,b),"ab",2).
sodp_prog(2206, index, [K,V,I,Z], p2206([],V,I), [p2206_q/2,p2206/3]).

:- set_prolog_flag(optimise, false).
p2207_e(a,b,2).
p2207_e(b,a,3).
p2207_e(b,b,4).
p2207_e(c,a,3).
:- table p2207_t/1, p2207_u/1.
p2207_t(X) :- p2207_e(X,Y,_), tnot(p2207_t(Y)).
p2207_u(a) :- tnot(p2207_u(b)).
p2207_u(b) :- tnot(p2207_u(a)).
p2207_u(c) :- tnot(p2207_u(a)).
p2207(X,T) :- member(X,[a,b,c,d]), call_delays(p2207_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2207, tabled, [X,T], p2207(X,T), [p2207_e/3,p2207/2]).

:- set_prolog_flag(optimise, true).
p2208_q(f(X),f(f(c))).
p2208_q([],a) :- fail.
p2208_q(X,b) :- nonvar(X).
p2208_q(f(X),1.0) :- fail.
p2208(b,A) :- (findall(C, (C = -0.0), C), call(p2208_q, C, A)).
p2208(C,[f('A b'),A]) :- C = g(A,A), \+ (((B = h(g(C,B),[_],f(C)), A is (3 div (0 * 100))) ; (float(A) ; !, p2208_q(a,B)))).
sodp_prog(2208, random, [X,Y], p2208(X,Y), [p2208_q/2,p2208/2]).

:- set_prolog_flag(optimise, true).
p2209_q(2,Y).
p2209_q(f(a),f(f(c))) :- true.
p2209_q(1.0,a).
p2209(A,C) :- (call(;, p2209_q(B,_), true) ; (p2209_q(a,_) -> compare(C, C, g(A,B)) ; fail)).
sodp_prog(2209, random, [X,Y], p2209(X,Y), [p2209_q/2,p2209/2]).

:- set_prolog_flag(optimise, true).
p2210_q(b,1.0).
p2210_q(123456789012345678901234567890,f(a)).
p2210_q(c,"ab").
p2210_q(f(b),Y).
p2210_q(X,f(b)) :- var(X).
p2210([a],_,0).
p2210(h(_,_,d),"ab",1) :- true.
p2210(1.0,X,2) :- !.
p2210(b,g(a,X),3).
p2210(a,[H|T],4).
sodp_prog(2210, index, [K,V,I,Z], p2210(f(Z),V,I), [p2210_q/2,p2210/3]).

:- set_prolog_flag(optimise, false).
p2211_q(g(X,X),f(b)) :- fail.
p2211_q([x],Y).
p2211_q(f(f(c)),1.0) :- fail.
p2211_q([x],c) :- fail.
p2211_q(123456789012345678901234567890,"ab").
p2211(X,h(_,_,d),0).
p2211(f(a),g(a,X),1) :- p2211_q(a,_).
p2211(f(b),[],2) :- true.
p2211([H|T],[],3).
p2211(f(b),[],4).
sodp_prog(2211, index, [K,V,I,Z], p2211(K,[],I), [p2211_q/2,p2211/3]).

:- set_prolog_flag(optimise, false).
p2212(0,A,B,R) :- nan =:= B, R is ([1] ^ 1).
p2212(1,A,B,R) :- \(min(nan,A)) =:= (gcd(2,-5) /\ (A / 2.5)), R is ((max(random_float_x,-5) // B) div \(float(0))).
p2212(2,A,B,R) :- (B mod A) < B, R is (pi << 0).
sodp_prog(2212, arith, [N,R], p2212(N,a,0,R), [p2212/4]).

:- set_prolog_flag(optimise, false).
p2213(0,A,B,R) :- R is ((100 xor 2.5) >> (max(-5,1r3) div 1)).
p2213(1,A,B,R) :- R is gcd(msb(([1] xor A)),0), R == R, T is R.
sodp_prog(2213, arith, [N,R], p2213(N,_,2,R), [p2213/4]).

:- set_prolog_flag(optimise, true).
p2214_q([X|_],1).
p2214_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, member(X,[1,2,3]), Z = bound), X == 1.
p2214_i(last,_,_,_,_).
p2214(X,S,C,Ex,Z,L,B) :- catch((p2214_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(2214, cleanup, [X,S,C,Ex,Z,L,B], p2214(X,S,C,Ex,Z,L,B), [p2214_q/2,p2214/7,p2214_i/5]).

:- set_prolog_flag(optimise, false).
p2215(X,Y,C) :- compare(A, C, f), Y = g([A],[A|A]).
p2215(X,Y,f(h([C|C],h(A,0,A),17))) :- C @=< 2, Y = c, Y = f, A = f(f(A)).
p2215(X,Y,A) :- X = [g([],1),[0,A,_]|C].
sodp_prog(2215, head, [h(g(a,-7r5),_,g(c,2)),Y,Z,U,W], p2215(h(g(a,-7r5),_,g(c,2)),Y,Z), [p2215/3]).

:- set_prolog_flag(optimise, true).
p2216_q(X,c) :- nonvar(X).
p2216_q(a,f(b)).
p2216_q(1,Y) :- fail.
p2216(C,h(g(C,A),f(b),f(C))) :- (p2216_q(A,B), C = g(A,a)).
sodp_prog(2216, random, [X,Y], p2216(X,Y), [p2216_q/2,p2216/2]).

:- set_prolog_flag(optimise, false).
p2217_q(123456789012345678901234567890,[]).
p2217_q("ab",1).
p2217(h([A],f(C),h(B,-0.0,c)),C) :- B = "ab", (p2217_q(f(a),_) ; !, C = [h(C,C,'A b'),17|C]).
sodp_prog(2217, random, [X,Y], p2217(X,Y), [p2217_q/2,p2217/2]).

:- set_prolog_flag(optimise, false).
p2218_q(f(f(c)),[x]).
p2218_q(f(X),1).
p2218_q(1.0,2).
p2218(A,C) :- B = f([g(1.5,b),C,A|B]), ((p2218_q(A,B) ; A is (0 mod (1.5 xor 1))) *-> (is_list(A) *-> C @< a ; true) ; throw(ball(_))).
sodp_prog(2218, random, [X,Y], p2218(X,Y), [p2218_q/2,p2218/2]).

:- set_prolog_flag(optimise, true).
p2219_q(1.0,2).
p2219_q([],[x]).
p2219_q(2,123456789012345678901234567890).
p2219(B,h([A],_,f(123456789012345678901234567890))) :- (((p2219_q(A,B), B < max(B,A)) -> (p2219_q(_,_), B = g(h(A,"",-9223372036854775808),"")) ; (p2219_q(B,C), p2219_q(f(a),_))) ; throw(oops)).
p2219(C,B) :- A = [17], (p2219_q(B,_) -> (p2219_q(a,A), C = A)).
sodp_prog(2219, random, [X,Y], p2219(X,Y), [p2219_q/2,p2219/2]).

:- set_prolog_flag(optimise, true).
p2220_q(123456789012345678901234567890,1).
p2220_q(b,a).
p2220_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, member(X,[1,2,3]), writeq_x = writeq_x), throw(after).
p2220_i(last,_,_,_,_).
p2220(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2220_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2220, cleanup, [X,S,C,Ex,Z,L,B], p2220(X,S,C,Ex,Z,L,B), [p2220_q/2,p2220/7,p2220_i/5]).

:- set_prolog_flag(optimise, false).
p2221(0,A,B,R) :- (max(100,A) + min(A,100)) < -((1 / 7)), R is (7 / (B / (7 >> B))).
p2221(1,A,B,R) :- R is -(((1 /\ 2) / (100 xor -5))).
sodp_prog(2221, arith, [N,R], p2221(N,1r3,0,R), [p2221/4]).

:- set_prolog_flag(optimise, true).
:- dynamic p2222_d/1.
p2222_d(0).
p2222_d(1).
p2222_d(2).
p2222(L,M) :- findall(X, (p2222_d(X), retract(p2222_d(1)), retract(p2222_d(2))), L), findall(Y, p2222_d(Y), M).
sodp_prog(2222, luv, [L,M], p2222(L,M), [p2222/2]).

:- set_prolog_flag(optimise, false).
p2223(0,A,B,R) :- R is 2, R == R, T is R.
p2223(1,A,B,R) :- ( R is A -> true ; R = no ).
p2223(2,A,B,R) :- catch(R is (((2 >> B) ** 1) xor integer(min(B,3))), error(E,C), R = caught(E,C)).
sodp_prog(2223, arith, [N,R], p2223(N,1r3,-1,R), [p2223/4]).

:- set_prolog_flag(optimise, false).
p2224_q(1.0,123456789012345678901234567890).
p2224_q("ab",123456789012345678901234567890).
p2224_q(2,123456789012345678901234567890) :- !.
p2224_t(A,B) :- throw(f(A,B,_)).
p2224_t(A,B) :- B = x, call(A).
p2224(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2224_t(X,Y), L), E, true).
sodp_prog(2224, exc, [X,Y,E,C,L,Z], p2224(X,Y,E,C,L,Z), [p2224_q/2,p2224/6,p2224_t/2]).

:- set_prolog_flag(optimise, false).
p2225_q(2,f(b)).
p2225_q(_,Y).
p2225_q(b,f(b)).
p2225_q(123456789012345678901234567890,[]) :- fail.
p2225(g(1.5,h([],"ab",B)),-0.0) :- B = "ab", call(p2225_q, C, B).
p2225(1.0,B) :- catch(((findall(A, (compare(C, C, f(C))), B), catch((C \== b), ball(E), (true)))), ball(E), (p2225_q(B,_))).
p2225(A,f(B)) :- throw(ball(C)).
sodp_prog(2225, random, [X,Y], p2225(X,Y), [p2225_q/2,p2225/2]).

:- set_prolog_flag(optimise, true).
p2226_q(c,f(b)) :- true.
p2226_q(1r3,"ab") :- fail.
p2226_q(f(X),1r3) :- fail.
p2226_q([X|_],f(b)).
p2226(h(g(B,f),2,[1r3]),A) :- C = "ab", (((fail, C = f(2)) ; (compare(B, C, f(B)), p2226_q(_,C))) -> (throw(C), (p2226_q(_,A), true)) ; catch(((var(B) ; p2226_q(B,A))), ball(E), (throw(B)))).
p2226(A,C) :- B = b, call((p2226_q(A,_), !)).
sodp_prog(2226, random, [X,Y], p2226(X,Y), [p2226_q/2,p2226/2]).

:- set_prolog_flag(optimise, false).
p2227_q(123456789012345678901234567890,1).
p2227_q(f(a),2).
p2227_q(X,g(a,b)) :- var(X).
p2227_q(f(a),f(a)) :- fail.
p2227(A,C) :- ((integer(B) *-> true ; p2227_q(A,A)), (C = A *-> p2227_q(a,_) ; true)).
sodp_prog(2227, random, [X,Y], p2227(X,Y), [p2227_q/2,p2227/2]).

:- set_prolog_flag(optimise, false).
p2228(X,Y,_) :- !, A = g([[],C|A],g(B,1)), 100 < 3.
p2228(X,Y,A) :- X = c, Y = [h(-9223372036854775808,-7r5,C),A|B].
sodp_prog(2228, head, [X,Y,Z,U,W], p2228(X,Y,Z), [p2228/3]).

:- set_prolog_flag(optimise, true).
p2229_q([X|_],f(b)).
p2229_q(_,c).
p2229(A,1.5) :- B = _, (\+ (A = f(h(A,f,b))), (C is (min(B,a) rem -5), p2229_q(B,_))).
p2229(A,C) :- ((catch((C = h(f(1),g(A,A),[A])), _, (fail)) -> (!, !) ; catch((compare(B, A, C)), E, (p2229_q(1,B)))) *-> (call(;, p2229_q(B,_), true), throw(ball(B))) ; (catch((compare(A, C, [f|C])), _, (p2229_q(f(a),C))) ; (C is C ; !, is_list(C)))).
p2229(A,B) :- C = f(A), (call((fail ; !, p2229_q(A,_))) -> (fail *-> C is 1 ; C = g(-0.0,f(A))) ; findall(A, (true), L)).
sodp_prog(2229, random, [X,Y], p2229(X,Y), [p2229_q/2,p2229/2]).

:- set_prolog_flag(optimise, true).
p2230(0,A,B,R) :- catch(R is (-5 // A), error(E,C), R = caught(E,C)).
p2230(1,A,B,R) :- -5 > (100 rem (B - 100)), R is A.
p2230(2,A,B,R) :- R is gcd(nan,succ_x((1 >> 2.5))).
sodp_prog(2230, arith, [N,R], p2230(N,1,0.0,R), [p2230/4]).

:- set_prolog_flag(optimise, false).
:- dynamic p2231_d/1.
p2231_d(0).
p2231_w(0) :- !.
p2231_w(N) :- ( p2231_d(_), true, fail ; true ), M is N - 1, p2231_w(M).
p2231(L,M) :- p2231_w(2), findall(Y, p2231_d(Y), L), M = x.
sodp_prog(2231, luv, [L,M], p2231(L,M), [p2231/2]).

:- set_prolog_flag(optimise, false).
p2232_q(123456789012345678901234567890,Y).
p2232_q(f(f(c)),c).
p2232_q(X,1) :- var(X).
p2232_t(A,B) :- msort(A, B).
p2232_t(A,B) :- true, number_codes(A, "3x").
p2232(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2232_t(X,Y), L), E, true).
sodp_prog(2232, exc, [X,Y,E,C,L,Z], p2232(X,Y,E,C,L,Z), [p2232_q/2,p2232/6,p2232_t/2]).

:- set_prolog_flag(optimise, true).
p2233(0,A,B,R) :- ((A rem 1) - -5) < (3 - (2 div 2)), R is gcd((cot(B) rem (A xor A)),((B mod random_float_x) div 3)).
p2233(1,A,B,R) :- catch(R is 2.5, error(E,C), R = caught(E,C)).
sodp_prog(2233, arith, [N,R], p2233(N,_,5,R), [p2233/4]).

:- set_prolog_flag(optimise, false).
p2234_q(f(a),[]) :- fail.
p2234_q([X|_],a).
p2234_q(f(X),Y).
p2234_t(A,B) :- call((A, B)).
p2234_t(A,B) :- B = x, arg(x, A, B).
p2234(X,Y,E,C,L,Z) :- catch(\+ p2234_t(X,Y), E, true).
sodp_prog(2234, exc, [X,Y,E,C,L,Z], p2234(X,Y,E,C,L,Z), [p2234_q/2,p2234/6,p2234_t/2]).

:- set_prolog_flag(optimise, false).
p2235_q(2,c).
p2235_q(f(X),2) :- nonvar(X).
p2235_q(X,g(a,b)) :- nonvar(X).
p2235_q(g(X,X),f(b)) :- !.
p2235_q(f(a),f(f(c))).
p2235_q(g(X,X),g(a,b)).
p2235("ab",X,0).
p2235(X,f(f(X)),1).
sodp_prog(2235, index, [K,V,I,Z], p2235(h(Z,b,d),g(a,Z),I), [p2235_q/2,p2235/3]).

:- set_prolog_flag(optimise, false).
p2236_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2236_w(_) :- shift(end).
p2236_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p2236_h(K, O) ; Out = [B|O], p2236_h(K, O) ).
p2236(O,Os,E,B) :- p2236_h(p2236_w([1,2,3]), O).
sodp_prog(2236, shift, [O,Os,E,B], p2236(O,Os,E,B), [p2236/4,p2236_w/1,p2236_h/2]).

:- set_prolog_flag(optimise, true).
p2237_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2237_w(_) :- throw(end).
p2237_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p2237_h(K, O) ; Out = [B|O], p2237_h(K, O) ).
p2237(O,Os,E,B) :- catch(p2237_h(p2237_w([a,f(B),a]), O), E, true).
sodp_prog(2237, shift, [O,Os,E,B], p2237(O,Os,E,B), [p2237/4,p2237_w/1,p2237_h/2]).

:- set_prolog_flag(optimise, true).
p2238_q([X|_],1).
p2238_q(c,b).
p2238_q(1,c) :- fail.
p2238_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, external_exception(Ex), Z = bound), true, !.
p2238_i(last,_,_,_,_).
p2238(X,S,C,Ex,Z,L,B) :- catch(p2238_i(X,S,C,Ex,Z), B, true).
sodp_prog(2238, cleanup, [X,S,C,Ex,Z,L,B], p2238(X,S,C,Ex,Z,L,B), [p2238_q/2,p2238/7,p2238_i/5]).

:- set_prolog_flag(optimise, true).
p2239_q(2,123456789012345678901234567890) :- !.
p2239_q(a,f(f(c))) :- !.
p2239(g(g(A,17),b),f(B)) :- (((B is ((100000000000000000000 << 2) xor (2 ^ 10)) *-> compare(C, A, A) ; p2239_q(f(a),C)) *-> (!, !) ; (p2239_q(C,C), fail)) -> p2239_q(C,B) ; (call((p2239_q(_,C))), \+ (B == g(B,[B,_])))).
sodp_prog(2239, random, [X,Y], p2239(X,Y), [p2239_q/2,p2239/2]).

:- set_prolog_flag(optimise, false).
p2240_e(a,b,2).
p2240_e(b,b,1).
p2240_e(b,c,1).
p2240_e(c,a,5).
p2240_e(c,c,1).
:- table p2240_t/2.
p2240_t(X,Y) :- p2240_e(X,Y,_).
p2240_t(X,Y) :- p2240_t(X,Z), p2240_t(Z,Y).
p2240(L) :- findall(X-Y, (p2240_t(X,Y)), L0), sort(L0, L).
p2240_c(X,Y) :- p2240_t(X,Y).
sodp_prog(2240, tabled, [L,M], (p2240(L), findall(X-Y, p2240_c(X,Y), M0), sort(M0,M)), [p2240_e/3,p2240/1]).

:- set_prolog_flag(optimise, true).
p2241_q(g(X,X),[x]) :- var(X).
p2241_q("ab",_).
p2241_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p2241_q(_,X), _, !), fail.
p2241_i(last,_,_,_,_).
p2241(X,S,C,Ex,Z,L,B) :- catch((p2241_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2241, cleanup, [X,S,C,Ex,Z,L,B], p2241(X,S,C,Ex,Z,L,B), [p2241_q/2,p2241/7,p2241_i/5]).

:- set_prolog_flag(optimise, false).
p2242(A,B,C) :- catch((nb_delete(p2242_k), nb_setval(p2242_k, f(f(B))), b_getval(p2242_k, C), ( nb_setval(p2242_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p2242(x,y,z).
sodp_prog(2242, global, [A,B,C], p2242(A,B,C), [p2242/3]).

:- set_prolog_flag(optimise, false).
p2243_q([x],Y) :- !.
p2243_q(2,1.0).
p2243_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p2243_q(a,X), external_exception(Ex), !), X > 1.
p2243_i(last,_,_,_,_).
p2243(X,S,C,Ex,Z,L,B) :- catch((p2243_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2243, cleanup, [X,S,C,Ex,Z,L,B], p2243(X,S,C,Ex,Z,L,B), [p2243_q/2,p2243/7,p2243_i/5]).

:- set_prolog_flag(optimise, false).
p2244_q(_,g(a,b)).
p2244_q([],b).
p2244_q(b,"ab").
p2244_q(a,123456789012345678901234567890).
p2244(b,h(_,_,d),0).
p2244([H|T],123456789012345678901234567890,1) :- p2244_q(a,_).
p2244(1.0,a,2).
p2244(X,"ab",3).
sodp_prog(2244, index, [K,V,I,Z], p2244(f(f(c)),1r3,I), [p2244_q/2,p2244/3]).

:- set_prolog_flag(optimise, true).
p2245_e(b,c,2).
p2245_e(c,b,3).
:- table p2245_t/2.
p2245_t(X,Y) :- p2245_e(X,Y,_).
p2245_t(X,Y) :- p2245_t(X,Z), p2245_e(Z,Y,_).
p2245(L) :- findall(X-Y, (p2245_t(X,Y)), L0), sort(L0, L).
p2245_c(X,Y) :- p2245_t(X,Y).
sodp_prog(2245, tabled, [L,M], (p2245(L), findall(X-Y, p2245_c(X,Y), M0), sort(M0,M)), [p2245_e/3,p2245/1]).

:- set_prolog_flag(optimise, false).
p2246_q([x],1.0).
p2246_q(g(X,X),_).
p2246(B,A) :- findall(C, ((-5 << -1) < 3), A).
sodp_prog(2246, random, [X,Y], p2246(X,Y), [p2246_q/2,p2246/2]).

:- set_prolog_flag(optimise, false).
p2247_q(a,1).
p2247_q(X,_) :- nonvar(X).
p2247_q(1r3,Y) :- fail.
p2247_q(123456789012345678901234567890,f(b)).
p2247(f(B),-7r5) :- A = h(c,g(2,a),f(f(_))), \+ ((catch((true), _, (A is 7)) ; catch((p2247_q(f(a),C)), _, (p2247_q(_,C))))).
sodp_prog(2247, random, [X,Y], p2247(X,Y), [p2247_q/2,p2247/2]).

:- set_prolog_flag(optimise, false).
p2248_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2248_w(_) :- fail.
p2248_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p2248_h(K, O) ; Out = [B|O], p2248_h(K, O) ).
p2248(O,Os,E,B) :- findall(x, p2248_h(p2248_w([1,2,3,4]), O), Os).
sodp_prog(2248, shift, [O,Os,E,B], p2248(O,Os,E,B), [p2248/4,p2248_w/1,p2248_h/2]).

:- set_prolog_flag(optimise, false).
p2249_q(f(a),a) :- fail.
p2249_q(g(a,b),f(f(c))).
p2249_q(X,1.0) :- var(X).
p2249_q(f(f(c)),Y).
p2249(B,f(f(f))) :- ((C is 0, p2249_q(a,A)), (p2249_q(C,_) -> p2249_q(a,_) ; B = g(g(B,C),h(B,C,"ab")))).
p2249(B,A) :- forall(p2249_q(A,_), ((! -> C = [f(C),1]))).
p2249(C,C) :- C = f(_), p2249_q(B,B).
sodp_prog(2249, random, [X,Y], p2249(X,Y), [p2249_q/2,p2249/2]).

:- set_prolog_flag(optimise, true).
p2250_q(f(f(c)),[x]).
p2250_q(_,1).
p2250_q([],1.0).
p2250_q(c,1r3).
p2250(h(f(B),B,A),B) :- (sqrt(C) =\= 2.5 -> p2250_q(A,A)).
p2250(B,B) :- (p2250_q(a,B) *-> float(C) ; A = h(g(B,1),B,g(B,""))).
sodp_prog(2250, random, [X,Y], p2250(X,Y), [p2250_q/2,p2250/2]).

:- set_prolog_flag(optimise, false).
p2251_e(a,a,3).
p2251_e(a,b,3).
p2251_e(a,c,5).
p2251_e(c,d,2).
:- table p2251_t(+,+,min).
p2251_t(X,Y,D) :- p2251_e(X,Y,D).
p2251_t(X,Y,D) :- p2251_t(X,Z,D1), p2251_e(Z,Y,D2), D is D1+D2.
p2251(L) :- findall(X-Y-D, p2251_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2251, tabled, [L], p2251(L), [p2251_e/3,p2251/1]).

:- set_prolog_flag(optimise, false).
p2252(0,A,B,R) :- R is (gcd((B xor B),7) rem ((2.5 div a) + B)), R == R, T is R.
p2252(1,A,B,R) :- ( R is (7 >> (1 << 3)) -> true ; R = no ).
p2252(2,A,B,R) :- R is (-5 ** 2).
p2252(3,A,B,R) :- catch(R is ((-(100) rem 3) / float((0 << 10))), error(E,C), R = caught(E,C)).
sodp_prog(2252, arith, [N,R], p2252(N,1r3,-1,R), [p2252/4]).

:- set_prolog_flag(optimise, false).
p2253_q(123456789012345678901234567890,"ab").
p2253_q(f(a),f(a)).
p2253_q(2,f(f(c))) :- fail.
p2253_t(A,B) :- p2253_q(A,B).
p2253_t(A,B) :- true, B is 1/0.
p2253(X,Y,E,C,L,Z) :- catch(p2253_t(X,Y), ball(E), true).
sodp_prog(2253, exc, [X,Y,E,C,L,Z], p2253(X,Y,E,C,L,Z), [p2253_q/2,p2253/6,p2253_t/2]).

:- set_prolog_flag(optimise, false).
p2254_q(b,Y).
p2254_q(g(X,X),[]) :- fail.
p2254_q(f(a),_).
p2254_q(123456789012345678901234567890,g(a,b)).
p2254(A,A) :- throw(ball(_)).
p2254(g(A,g(-7r5,B)),C) :- catch(((! ; compare(C, B, A))), error(E,_), ((p2254_q(1,_) ; p2254_q(C,_)))).
p2254(h(["ab",C,0],g(C,B),-7r5),-1) :- (call((p2254_q(B,C))), ((p2254_q(_,A) *-> B \=@= 0 ; B is C) -> (p2254_q(_,A) ; !, B = B) ; \+ (p2254_q(B,B)))).
sodp_prog(2254, random, [X,Y], p2254(X,Y), [p2254_q/2,p2254/2]).

:- set_prolog_flag(optimise, true).
p2255_q(a,Y).
p2255_q(g(X,X),"ab").
p2255(B,g(g(_,C),f(B))) :- A = [c|C], p2255_q(B,C).
p2255(A,g([B,C,0],A)) :- p2255_q(C,A).
p2255(B,A) :- (C =@= C -> A @< g(f(C),f(a)) ; C = [[1r3,C]|C]).
sodp_prog(2255, random, [X,Y], p2255(X,Y), [p2255_q/2,p2255/2]).

:- set_prolog_flag(optimise, true).
p2256_e(a,a,3).
p2256_e(c,a,1).
p2256_e(c,b,1).
p2256_e(c,c,5).
:- table p2256_t(+,+,first).
p2256_t(X,Y,D) :- p2256_e(X,Y,D).
p2256_t(X,Y,D) :- p2256_t(X,Z,D1), p2256_e(Z,Y,D2), D is D1+D2.
p2256(L) :- findall(X-Y-D, p2256_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2256, tabled, [L], p2256(L), [p2256_e/3,p2256/1]).

:- set_prolog_flag(optimise, true).
p2257_q(f(X),c).
p2257_q("ab",c) :- fail.
p2257(A,C) :- ((p2257_q(1,_) -> p2257_q(1,A) ; true) -> (p2257_q(B,A), !)).
p2257(h([A|C],f(C),A),B) :- ((7 =:= -(A) ; p2257_q(B,B)), (string(B), !)).
sodp_prog(2257, random, [X,Y], p2257(X,Y), [p2257_q/2,p2257/2]).

:- set_prolog_flag(optimise, false).
p2258(0,A,B,R) :- ((100 * B) rem 7) =:= A, R is 0.
p2258(1,A,B,R) :- catch(R is (((A div A) /\ (100 div 7)) xor B), error(E,C), R = caught(E,C)).
p2258(2,A,B,R) :- R is (2 * gcd((2 xor 2),(A ^ 3))), R == R, T is R.
sodp_prog(2258, arith, [N,R], p2258(N,_,0,R), [p2258/4]).

:- set_prolog_flag(optimise, true).
p2259_e(a,d,1).
p2259_e(c,d,5).
:- table p2259_t/2 as subsumptive.
p2259_t(X,Y) :- p2259_e(X,Y,_).
p2259_t(X,Y) :- p2259_e(X,Z,_), p2259_t(Z,Y).
p2259(L,M) :- findall(x, p2259_t(_,b), L), findall(Y, p2259_t(Y,Y), M0), sort(M0, M).
sodp_prog(2259, tabled, [L,M], p2259(L,M), [p2259_e/3,p2259/2]).

:- set_prolog_flag(optimise, true).
p2260_q(1r3,"ab").
p2260_q("ab","ab").
p2260_q(g(X,X),a).
p2260(g(C,g(B,C)),B) :- C = [f(f(a))], p2260_q(B,_).
p2260(f(f(B)),B) :- throw(ball(C)).
p2260(g(123456789012345678901234567890,[1r3,-9223372036854775808,C|B]),-9223372036854775808) :- (true, p2260_q(a,B)).
sodp_prog(2260, random, [X,Y], p2260(X,Y), [p2260_q/2,p2260/2]).

:- set_prolog_flag(optimise, true).
p2261_q(X,123456789012345678901234567890) :- var(X).
p2261_q(1,_) :- fail.
p2261_q(g(X,X),[x]) :- !.
p2261_q(f(X),g(a,b)) :- !.
p2261(B,h(f(1),"ab",C)) :- throw(oops).
p2261(A,B) :- \+ ((p2261_q(C,_) ; p2261_q(C,B))).
sodp_prog(2261, random, [X,Y], p2261(X,Y), [p2261_q/2,p2261/2]).

:- set_prolog_flag(optimise, true).
p2262_q(a,1).
p2262_q(f(X),123456789012345678901234567890).
p2262_q([],f(a)).
p2262_q(c,g(a,b)).
p2262(B,B) :- A = 1r3, (p2262_q(C,A), nonvar(A)).
p2262(b,f(h(c,_,B))) :- call((((p2262_q(a,_), compare(B, C, g(-0.0,A))), (C = h(b,g(-9223372036854775808,C),[[],C|C]), !)))).
sodp_prog(2262, random, [X,Y], p2262(X,Y), [p2262_q/2,p2262/2]).

:- set_prolog_flag(optimise, true).
p2263_q(f(b),a).
p2263_q(f(f(c)),123456789012345678901234567890).
p2263_q(f(X),2).
p2263(f(A),C) :- C = f(A), catch((p2263_q(C,B)), error(E,_), (p2263_q(A,A))).
p2263(B,[0]) :- B = f(h(g(_,_),f(-7r5),c)), throw(ball(B)).
p2263(A,[b,h(_,B,1.5)]) :- A = f([[-1],1.0]), findall(C, (A = f(f(1))), C).
sodp_prog(2263, random, [X,Y], p2263(X,Y), [p2263_q/2,p2263/2]).

:- set_prolog_flag(optimise, true).
p2264_q(1.0,c).
p2264_q(_,1).
p2264(g(B,-7r5),A) :- catch(((findall(A, (true), L), p2264_q(C,B))), _, (call(((B = C, C @=< A))))).
p2264(f(1),1) :- (findall(C, (call((C = 'A b'))), A), ((true, p2264_q(C,B)) ; (fail -> p2264_q(1,C)))).
sodp_prog(2264, random, [X,Y], p2264(X,Y), [p2264_q/2,p2264/2]).

:- set_prolog_flag(optimise, false).
p2265_e(a,a,4).
p2265_e(a,b,2).
p2265_e(b,a,3).
p2265_e(b,b,3).
:- table p2265_t/1, p2265_u/1.
p2265_t(X) :- p2265_e(X,Y,_), tnot(p2265_t(Y)).
p2265_u(X) :- member(X,[a,b]), tnot(p2265_u(X)).
p2265(X,T) :- member(X,[a,b,c,d]), call_delays(p2265_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2265, tabled, [X,T], p2265(X,T), [p2265_e/3,p2265/2]).

:- set_prolog_flag(optimise, true).
p2266_q(1.0,_) :- fail.
p2266_q(f(a),f(f(c))).
p2266_q(X,"ab") :- nonvar(X).
p2266_q(1.0,1.0).
p2266_q([X|_],b).
p2266_q(1r3,1r3).
p2266(f(f(X)),X,0) :- true.
p2266(1,1r3,1).
p2266("ab",X,2) :- !.
p2266(h(a,b,c),[a,b|T],3) :- !.
p2266([],[],4) :- p2266_q(a,_).
sodp_prog(2266, index, [K,V,I,Z], p2266(K,V,I), [p2266_q/2,p2266/3]).

:- set_prolog_flag(optimise, true).
p2267_q(1r3,2) :- true.
p2267_q(X,1) :- var(X).
p2267_q(_,Y).
p2267(B,A) :- p2267_q(B,A).
p2267(C,C) :- ((B is inf, fail), p2267_q(A,A)).
p2267(f(1.0),[g(a,-7r5),B|B]) :- (p2267_q(A,B) ; B = g(h(-9223372036854775808,b,c),a)).
sodp_prog(2267, random, [X,Y], p2267(X,Y), [p2267_q/2,p2267/2]).

:- set_prolog_flag(optimise, true).
p2268_q(1.0,f(f(c))).
p2268_q([],g(a,b)).
p2268_q(1r3,1r3) :- fail.
p2268(B,h(['A b',C],[A],17)) :- (call((B = h(0,g(1,B),f(C)))) ; !, findall(B, (A is (sqrt(100) ** 2)), A)).
p2268(17,h(f(2),A,[A|A])) :- A = 1, \+ ((p2268_q(C,A), \+ (p2268_q(C,A)))).
sodp_prog(2268, random, [X,Y], p2268(X,Y), [p2268_q/2,p2268/2]).

:- set_prolog_flag(optimise, false).
p2269_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2269_w(_) :- throw(end).
p2269_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p2269_h(K, O) ; Out = [B|O], p2269_h(K, O) ).
p2269(O,Os,E,B) :- findall(x, p2269_h(p2269_w([a,f(B),a]), O), Os).
sodp_prog(2269, shift, [O,Os,E,B], p2269(O,Os,E,B), [p2269/4,p2269_w/1,p2269_h/2]).

:- set_prolog_flag(optimise, true).
p2270_q([],f(b)).
p2270_q(123456789012345678901234567890,c) :- !.
p2270("ab",K,R), X == a => (R = 1 ; R = 2).
p2270([],_,R), X == a => (R = 1 ; R = 2).
p2270([],K,R) => R = yes.
p2270(b,Z,R), X \== Y => true.
sodp_prog(2270, ssu, [g(Z,W),K,R,Z,W], p2270(g(Z,W),K,R), [p2270_q/2,p2270/3]).

:- set_prolog_flag(optimise, true).
p2271_e(a,a,2).
p2271_e(a,b,4).
:- table p2271_t(+,+,max).
p2271_t(X,Y,D) :- p2271_e(X,Y,D).
p2271(L) :- findall(X-Y-D, p2271_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2271, tabled, [L], p2271(L), [p2271_e/3,p2271/1]).

:- set_prolog_flag(optimise, true).
p2272_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2272_w(_) :- fail.
p2272_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p2272_h(K, O) ; Out = [B|O], p2272_h(K, O) ).
p2272(O,Os,E,B) :- p2272_h(p2272_w([]), O).
sodp_prog(2272, shift, [O,Os,E,B], p2272(O,Os,E,B), [p2272/4,p2272_w/1,p2272_h/2]).

:- set_prolog_flag(optimise, false).
p2273_q([X|_],123456789012345678901234567890) :- !.
p2273_q(123456789012345678901234567890,f(f(c))).
p2273_q(c,Y).
p2273_q(_,g(a,b)).
p2273_q([X|_],"ab").
p2273_q(a,[x]).
p2273(a,f(b),0) :- !.
p2273(g(a,X),[a],1) :- !.
p2273(b,f(X),2) :- !.
p2273(a,f(X),3).
sodp_prog(2273, index, [K,V,I,Z], p2273(K,V,I), [p2273_q/2,p2273/3]).

:- set_prolog_flag(optimise, true).
p2274_e(b,a,3).
p2274_e(c,c,4).
:- table p2274_t(+,+,max).
p2274_t(X,Y,D) :- p2274_e(X,Y,D).
p2274(L) :- findall(X-Y-D, p2274_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2274, tabled, [L], p2274(L), [p2274_e/3,p2274/1]).

:- set_prolog_flag(optimise, false).
p2275_q([],123456789012345678901234567890).
p2275_q(f(b),_).
p2275_q([X|_],2).
p2275_q(b,f(b)) :- !.
p2275_q(f(f(c)),g(a,b)) :- fail.
p2275(a,123456789012345678901234567890,0).
p2275(g(X,b),f(f(X)),1).
p2275(1,h(a,b,c),2) :- p2275_q(a,_).
p2275(1r3,g(X,b),3).
sodp_prog(2275, index, [K,V,I,Z], p2275(K,a,I), [p2275_q/2,p2275/3]).

:- set_prolog_flag(optimise, false).
p2276_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2276_w(_) :- shift(end).
p2276_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p2276_h(K, O) ; Out = [B|O], p2276_h(K, O) ).
p2276(O,Os,E,B) :- (p2276_h(p2276_w([]), O), !).
sodp_prog(2276, shift, [O,Os,E,B], p2276(O,Os,E,B), [p2276/4,p2276_w/1,p2276_h/2]).

:- set_prolog_flag(optimise, true).
p2277_q(f(a),c) :- true.
p2277_q(1.0,"ab").
p2277_q(1.0,Y).
p2277_q(2,c).
p2277(h(_,_,d),a,0) :- p2277_q(a,_).
p2277(h(_,_,d),1r3,1) :- !.
p2277(123456789012345678901234567890,X,2) :- p2277_q(a,_).
p2277(b,f(a),3).
p2277([H|T],g(a,X),4).
sodp_prog(2277, index, [K,V,I,Z], p2277([a],[a,b,c],I), [p2277_q/2,p2277/3]).

:- set_prolog_flag(optimise, false).
p2278_e(a,a,3).
p2278_e(b,b,3).
:- table p2278_t(+,+,first).
p2278_t(X,Y,D) :- p2278_e(X,Y,D).
p2278_t(X,Y,D) :- p2278_t(X,Z,D1), p2278_e(Z,Y,D2), D is D1+D2.
p2278(L) :- findall(X-Y-D, p2278_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2278, tabled, [L], p2278(L), [p2278_e/3,p2278/1]).

:- set_prolog_flag(optimise, true).
p2279_q(f(f(c)),g(a,b)).
p2279_q(1,"ab").
p2279(f(c),f([C,[]|A])) :- call(((catch((p2279_q(f(a),B)), error(E,_), (!)), (nonvar(A) -> p2279_q(f(a),B) ; string(A))))).
sodp_prog(2279, random, [X,Y], p2279(X,Y), [p2279_q/2,p2279/2]).

:- set_prolog_flag(optimise, true).
p2280(0,A,B,R) :- R is 2.5, R == R, T is R.
p2280(1,A,B,R) :- truncate(max(1r3,2)) =:= ((2.5 << -1) * (-5 xor B)), R is ((1 xor B) div ((A xor 3) /\ nan)).
p2280(2,A,B,R) :- C = 3, D is C + 1, R is abs(-5), R2 = D.
sodp_prog(2280, arith, [N,R], p2280(N,1r3,0.0,R), [p2280/4]).

:- set_prolog_flag(optimise, false).
p2281_q(1,a).
p2281_q(_,[]).
p2281(B,C) :- B = C, (catch(((0 > (2 - 100) ; p2281_q(A,C))), E, ((p2281_q(a,C) -> sign(100) =:= 2.5 ; atomic(C)))) -> p2281_q(B,_)).
p2281(C,C) :- A = f(A), ((G2 = (p2281_q(C,_), !), call(G2)) ; \+ (call((compare(B, C, [B]))))).
sodp_prog(2281, random, [X,Y], p2281(X,Y), [p2281_q/2,p2281/2]).

:- set_prolog_flag(optimise, false).
p2282_e(a,a,1).
p2282_e(a,b,3).
p2282_e(b,a,1).
:- table p2282_t/1, p2282_u/1.
p2282_t(X) :- p2282_e(X,Y,_), tnot(p2282_t(Y)).
p2282_u(a) :- tnot(p2282_u(b)).
p2282_u(b) :- tnot(p2282_u(a)).
p2282_u(c) :- undefined.
p2282(X,T) :- member(X,[a,b,c,d]), call_delays(p2282_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2282, tabled, [X,T], p2282(X,T), [p2282_e/3,p2282/2]).

:- set_prolog_flag(optimise, false).
p2283_q("ab",123456789012345678901234567890).
p2283_q(1,f(f(c))).
p2283_q(g(a,b),1) :- fail.
p2283_q(_,_).
p2283(2,[h(A,-7r5,2),h(C,2,123456789012345678901234567890),g(-7r5,A)|A]) :- ((true, C = h(C,h(A,A,a),B)) ; (compare(C, B, 17), p2283_q(A,_))).
sodp_prog(2283, random, [X,Y], p2283(X,Y), [p2283_q/2,p2283/2]).

:- set_prolog_flag(optimise, true).
p2284_q(123456789012345678901234567890,f(b)).
p2284_q(X,"ab") :- var(X).
p2284_q(f(f(c)),b).
p2284(C,C) :- A = g(f(f(C)),C), (catch(((A = [f(B),g(A,B)], p2284_q(A,C))), ball(E), (\+ (A = f('A b')))) *-> ((B is max(min(-5,e),(A - C)) ; rational(A)), (p2284_q(A,B), p2284_q(B,B))) ; catch((p2284_q(B,A)), ball(E), (\+ (true)))).
p2284([f(A),'A b'],B) :- B = f(-1), (p2284_q(a,A) ; B = g(f(C),B)).
sodp_prog(2284, random, [X,Y], p2284(X,Y), [p2284_q/2,p2284/2]).

:- set_prolog_flag(optimise, false).
p2285_q(c,a).
p2285_q(g(a,b),Y).
p2285(g(g(C,1),B),B) :- A = 1, call((p2285_q(A,_), !)).
sodp_prog(2285, random, [X,Y], p2285(X,Y), [p2285_q/2,p2285/2]).

:- set_prolog_flag(optimise, true).
p2286(0,A,B,R) :- R is -5.
p2286(1,A,B,R) :- R is B.
sodp_prog(2286, arith, [N,R], p2286(N,_,0.0,R), [p2286/4]).

:- set_prolog_flag(optimise, true).
p2287_q(1,Y).
p2287_q(1r3,1r3).
p2287_q(b,1r3).
p2287_q(1r3,b).
p2287(C,[_,[C,B|C]|B]) :- (findall(B, ((p2287_q(A,B) ; !, B = [f('A b'),[B,A,B|A]|C])), C), ((G1 = (p2287_q(A,B), !), call(G1)), (true, is_list(C)))).
p2287(B,C) :- (compound(B) -> true ; true).
p2287([B],f(B)) :- p2287_q(C,A).
sodp_prog(2287, random, [X,Y], p2287(X,Y), [p2287_q/2,p2287/2]).

:- set_prolog_flag(optimise, true).
p2288_q(X,1) :- var(X).
p2288_q([],1).
p2288_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, throw(ball(x)), !, Z = bound), fail.
p2288_i(last,_,_,_,_).
p2288(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2288_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2288, cleanup, [X,S,C,Ex,Z,L,B], p2288(X,S,C,Ex,Z,L,B), [p2288_q/2,p2288/7,p2288_i/5]).

:- set_prolog_flag(optimise, false).
p2289_q(a,[x]) :- !.
p2289_q(g(a,b),2).
p2289(_,_,R) => throw(ball(X)).
p2289(g(X,Y),Z,R), atom(X) => !, R = c.
sodp_prog(2289, ssu, [a,K,R,Z,W], p2289(a,K,R), [p2289_q/2,p2289/3]).

:- set_prolog_flag(optimise, false).
p2290_q([],c).
p2290_q(f(X),[x]).
p2290([],[17,h('A b',b,-9223372036854775808),f(123456789012345678901234567890)]) :- findall(C, (p2290_q(B,_)), C).
p2290(B,B) :- B = A, (A is sign(C) -> ! ; p2290_q(1,C)).
sodp_prog(2290, random, [X,Y], p2290(X,Y), [p2290_q/2,p2290/2]).

:- set_prolog_flag(optimise, true).
p2291_q(b,1.0) :- !.
p2291_q(b,a).
p2291(C,b) :- (! -> p2291_q(f(a),B)).
p2291(h([],B,b),C) :- call(;, p2291_q(A,_), true).
p2291(A,1) :- (throw(B), (p2291_q(f(a),A) -> compare(B, C, 1r3) ; B = f(f(1r3)))).
sodp_prog(2291, random, [X,Y], p2291(X,Y), [p2291_q/2,p2291/2]).

:- set_prolog_flag(optimise, false).
p2292_q(f(b),f(f(c))).
p2292_q(1,1) :- !.
p2292(B,C) :- call(p2292_q, B, C).
p2292(B,C) :- call((p2292_q(B,A))).
p2292(-7r5,A) :- call(->, p2292_q(B,_), true).
sodp_prog(2292, random, [X,Y], p2292(X,Y), [p2292_q/2,p2292/2]).

:- set_prolog_flag(optimise, true).
p2293(0,A,B,R) :- ( R is gcd(((-5 - 0) / 100),B) -> true ; R = no ).
p2293(1,A,B,R) :- ( R is 7 -> true ; R = no ).
p2293(2,A,B,R) :- C = (2.5 xor 9223372036854775807), D is C + 1, R is integer(e), R2 = D.
sodp_prog(2293, arith, [N,R], p2293(N,_,0,R), [p2293/4]).

:- set_prolog_flag(optimise, false).
p2294_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2294_w(_) :- throw(end).
p2294_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p2294_h(K, O) ; Out = [B|O], p2294_h(K, O) ).
p2294(O,Os,E,B) :- p2294_h(p2294_w([1,2,3]), O).
sodp_prog(2294, shift, [O,Os,E,B], p2294(O,Os,E,B), [p2294/4,p2294_w/1,p2294_h/2]).

:- set_prolog_flag(optimise, false).
p2295_q(X,Y) :- nonvar(X).
p2295_q(f(f(c)),[x]).
p2295_q(g(X,X),c) :- fail.
p2295(g(-7r5,f("ab")),C) :- call(((A xor A) =:= max_tagged_integer)).
sodp_prog(2295, random, [X,Y], p2295(X,Y), [p2295_q/2,p2295/2]).

:- set_prolog_flag(optimise, false).
p2296_q([X|_],[x]).
p2296_q(f(X),1).
p2296_q(1,1.0) :- fail.
p2296(B,A) :- findall(A, (findall(C, (p2296_q(C,B)), L)), A).
p2296([_,g(123456789012345678901234567890,123456789012345678901234567890),C|A],[g(A,B),h(B,C,A),f([])|A]) :- C = h(f(g(A,1r3)),g(-9223372036854775808,A),f([A|B])), (C = f(f(A)) ; p2296_q(1,B)).
p2296(A,A) :- (fail, p2296_q(A,C)).
sodp_prog(2296, random, [X,Y], p2296(X,Y), [p2296_q/2,p2296/2]).

:- set_prolog_flag(optimise, true).
p2297_e(a,b,4).
p2297_e(b,d,2).
p2297_e(c,c,3).
p2297_e(d,c,5).
:- table p2297_t/2 as subsumptive.
p2297_t(X,Y) :- p2297_e(X,Y,_).
p2297_t(X,Y) :- p2297_e(X,Z,_), p2297_t(Z,Y).
p2297(L,M) :- findall(x, p2297_t(_,_), L), findall(Y, p2297_t(Y,Y), M0), sort(M0, M).
sodp_prog(2297, tabled, [L,M], p2297(L,M), [p2297_e/3,p2297/2]).

:- set_prolog_flag(optimise, true).
p2298_q(_,a).
p2298_q(2,2).
p2298_q(X,2) :- var(X).
p2298_t(A,B) :- atom_length(A, B).
p2298_t(A,B) :- p2298_q(A,B), arg(x, A, B).
p2298(X,Y,E,C,L,Z) :- catch(catch(p2298_t(X,Y), nomatch, throw(again(x))), again(Z), true).
sodp_prog(2298, exc, [X,Y,E,C,L,Z], p2298(X,Y,E,C,L,Z), [p2298_q/2,p2298/6,p2298_t/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2299_d/1.
p2299_d(0).
p2299_d(1).
p2299_d(2).
p2299_d(3).
p2299(X,M) :- p2299_d(X), asserta(p2299_d(8)), findall(Y, p2299_d(Y), M).
sodp_prog(2299, luv, [L,M], p2299(L,M), [p2299/2]).

:- set_prolog_flag(optimise, false).
p2300_q(f(a),f(a)).
p2300_q(b,2).
p2300_q(f(X),c).
p2300(A,[-9223372036854775808,f(C)]) :- p2300_q(B,C).
sodp_prog(2300, random, [X,Y], p2300(X,Y), [p2300_q/2,p2300/2]).

:- set_prolog_flag(optimise, true).
p2301_q(f(f(c)),1.0) :- true.
p2301_q([],123456789012345678901234567890).
p2301_q("ab",123456789012345678901234567890).
p2301(B,C) :- C = f(_), once(((catch((A \= f(f(0))), error(E,_), (C @< f(-9223372036854775808))) ; !, call(',', p2301_q(C,_), !)))).
p2301(B,[f(1r3),B,123456789012345678901234567890]) :- B = g(-1,f(f(C))), ((fail -> compare(C, A, g(B,-1))), (A is B -> p2301_q(C,_))).
p2301([C],A) :- p2301_q(A,_).
sodp_prog(2301, random, [X,Y], p2301(X,Y), [p2301_q/2,p2301/2]).

:- set_prolog_flag(optimise, false).
p2302_q("ab",_) :- fail.
p2302_q(f(a),c).
p2302(C,C) :- (p2302_q(a,A) -> p2302_q(C,C) ; p2302_q(f(a),_)).
p2302(A,B) :- ((G2 = (p2302_q(B,C), !), call(G2)), ((p2302_q(1,A) ; !, p2302_q(1,_)), (true -> !))).
sodp_prog(2302, random, [X,Y], p2302(X,Y), [p2302_q/2,p2302/2]).

:- set_prolog_flag(optimise, false).
p2303_q(f(f(c)),_) :- fail.
p2303_q(g(a,b),a) :- !.
p2303_q(f(b),f(a)).
p2303_q(X,f(b)) :- var(X).
p2303(g(X,b),[a],0) :- p2303_q(a,_).
p2303([H|T],f(X),1) :- !.
p2303(1.0,1r3,2).
p2303(a,[H|T],3) :- !.
sodp_prog(2303, index, [K,V,I,Z], p2303(1,f(Z),I), [p2303_q/2,p2303/3]).

:- set_prolog_flag(optimise, true).
p2304_q(b,c) :- fail.
p2304_q([X|_],Y).
p2304_q("ab",_) :- true.
p2304([["",-0.0]],[a,[],f]) :- ignore(((call((p2304_q(1,B))), catch((p2304_q(a,B)), error(E,_), (A \=@= g("",h(-1,a,B))))))).
p2304(A,A) :- C = f(17), (true ; nonvar(C)).
sodp_prog(2304, random, [X,Y], p2304(X,Y), [p2304_q/2,p2304/2]).

:- set_prolog_flag(optimise, true).
p2305_q(a,1.0).
p2305_q("ab",Y) :- fail.
?=>(p2305(f(X),Z,R), (R = X)).
?=>((p2305(1,a,R), atom(X)), (throw(ball(X)))).
p2305(f(a),K,R) => true.
sodp_prog(2305, qssu, ["ab",K,R,Z,W], p2305("ab",K,R), [p2305_q/2,p2305/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p2306_d/1.
p2306_d(0).
p2306_d(1).
p2306_d(2).
p2306_w(0) :- !.
p2306_w(N) :- ( p2306_d(_), true, fail ; true ), M is N - 1, p2306_w(M).
p2306(L,M) :- p2306_w(2), findall(Y, p2306_d(Y), L), M = x.
sodp_prog(2306, luv, [L,M], p2306(L,M), [p2306/2]).

:- set_prolog_flag(optimise, false).
p2307_q(_,[]).
p2307_q(f(X),a).
p2307_q([X|_],Y) :- nonvar(X).
p2307([],1.0,0).
p2307(1,_,1) :- true.
sodp_prog(2307, index, [K,V,I,Z], p2307(K,V,I), [p2307_q/2,p2307/3]).

:- set_prolog_flag(optimise, false).
p2308(0,A,B,R) :- (-5 - B) < ((7 << 3) /\ 2), R is sqrt(((7 * 2) rem 2)).
p2308(1,A,B,R) :- R is B, R == R, T is R.
p2308(2,A,B,R) :- ( R is abs(100) -> true ; R = no ).
p2308(3,A,B,R) :- ( R is abs(A) -> true ; R = no ).
sodp_prog(2308, arith, [N,R], p2308(N,-7,-1,R), [p2308/4]).

:- set_prolog_flag(optimise, true).
p2309_q(b,1r3).
p2309_q(b,2).
p2309_q(2,[x]).
p2309(B,f([f])) :- A = h(f,f(C),a), (((C \= g(C,1.5) *-> C is (C mod (C ** 1)) ; p2309_q(C,C)), (compare(C, C, [C,-1,0]) *-> ground(B) ; fail)) ; (findall(B, (p2309_q(a,_)), B), ignore((p2309_q(a,C))))).
p2309(g(f(A),f(B)),1.5) :- call((!)).
p2309(A,h(C,f(C),g(_,c))) :- A = f(f(f([]))), (G2 = (p2309_q(C,_), !), call(G2)).
sodp_prog(2309, random, [X,Y], p2309(X,Y), [p2309_q/2,p2309/2]).
