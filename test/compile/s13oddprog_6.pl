% ORIGINAL: generated programs of test_s13oddprog_6_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, false).
p1650_q(X,b) :- nonvar(X).
p1650_q(X,_) :- nonvar(X).
p1650_q(f(b),1.0).
p1650_q(1r3,1).
p1650(g(a,X),f(b),0).
p1650("ab",f(f(X)),1) :- p1650_q(a,_).
p1650([a,b|T],_,2).
p1650("ab",X,3).
p1650(b,h(a,b,c),4).
sodp_prog(1650, index, [K,V,I,Z], p1650(K,V,I), [p1650_q/2,p1650/3]).

:- set_prolog_flag(optimise, false).
p1651_q(f(b),b).
p1651_q("ab",Y).
p1651(f,C) :- call((((p1651_q(C,B), A is (0 rem (2 * 100000000000000000000))), p1651_q(C,_)))).
p1651(C,B) :- p1651_q(B,C).
p1651([[A|C]|C],C) :- (compare(B, C, g(A,B)) ; !, compare(A, B, f(A))).
sodp_prog(1651, random, [X,Y], p1651(X,Y), [p1651_q/2,p1651/2]).

:- set_prolog_flag(optimise, false).
p1652_q(1,"ab").
p1652_q([x],[x]) :- true.
p1652_q(f(a),b).
p1652(g([A],C),-9223372036854775808) :- ((p1652_q(C,_) -> (callable(B), C = 1r3) ; findall(A, (p1652_q(1,A)), B)), ((fail, p1652_q(f(a),C)), (string(C), compare(B, B, B)))).
p1652(B,f(f(B))) :- (p1652_q(C,B), ((A = h(A,'A b',g(_,A)) ; !, p1652_q(1,C)) ; !, (!, compare(B, B, B)))).
p1652(C,f('A b')) :- C = f(f(f)), (((true, A = 17) ; call((fail))) -> throw(oops) ; catch((catch((p1652_q(B,B)), E, ((A - 3) =:= A))), _, (\+ (A =@= b)))).
sodp_prog(1652, random, [X,Y], p1652(X,Y), [p1652_q/2,p1652/2]).

:- set_prolog_flag(optimise, true).
p1653_q(X,f(f(c))) :- nonvar(X).
p1653_q(f(b),2).
p1653(B,B) :- findall(B, (throw(A)), A).
p1653(B,A) :- A = h(g(-0.0,2),123456789012345678901234567890,C), (((p1653_q(C,A), fail) -> (B = f(f(C)) -> var(C) ; var(C)) ; call((atomic(C)))) ; (p1653_q(A,B), (true ; !, A == f))).
sodp_prog(1653, random, [X,Y], p1653(X,Y), [p1653_q/2,p1653/2]).

:- set_prolog_flag(optimise, true).
:- set_prolog_flag(double_quotes, codes).
p1654("ab", X) :- X = "cd".
p1654(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(1654, flags, [A,B], p1654(A,B), [p1654/2]).

:- set_prolog_flag(optimise, true).
p1655_e(a,c,5).
p1655_e(b,a,2).
p1655_e(b,b,5).
p1655_e(c,a,4).
p1655_e(c,c,2).
:- table p1655_t/2.
p1655_t(X,Y) :- p1655_e(X,Y,_).
p1655_t(X,Y) :- p1655_t(X,Z), p1655_t(Z,Y).
p1655(L) :- findall(X-Y, (p1655_t(X,Y)), L0), sort(L0, L).
p1655_c(X,Y) :- p1655_t(a,Y).
sodp_prog(1655, tabled, [L,M], (p1655(L), findall(X-Y, p1655_c(X,Y), M0), sort(M0,M)), [p1655_e/3,p1655/1]).

:- set_prolog_flag(optimise, true).
p1656(0,A,B,R) :- R is A.
p1656(1,A,B,R) :- R is ((B xor (1 * A)) ** 3).
p1656(2,A,B,R) :- ((B * max_tagged_integer) /\ max(100000000000000000000,-5)) =< (-5 div (1 rem B)), R is B.
sodp_prog(1656, arith, [N,R], p1656(N,2.5,-1,R), [p1656/4]).

:- set_prolog_flag(optimise, true).
p1657_q([x],2).
p1657_q(1r3,g(a,b)).
p1657_q("ab",g(a,b)).
p1657(1r3,"ab",0) :- p1657_q(a,_).
p1657(123456789012345678901234567890,1.0,1).
p1657(a,a,2).
p1657(f(X),[H|T],3).
p1657(1r3,1.0,4) :- !.
sodp_prog(1657, index, [K,V,I,Z], p1657([a,b,c],1,I), [p1657_q/2,p1657/3]).

:- set_prolog_flag(optimise, false).
p1658_q(123456789012345678901234567890,123456789012345678901234567890) :- !.
p1658_q(f(X),b) :- fail.
?=>((p1658(f(X),Z,R), integer(X)), (fail)).
?=>((p1658("ab",K,R), p1658_q(X,_)), (fail)).
sodp_prog(1658, qssu, [b,K,R,Z,W], p1658(b,K,R), [p1658_q/2,p1658/3]).

:- set_prolog_flag(optimise, true).
p1659(0,A,B,R) :- R is (((-5 ^ 1) rem 3) << 1), R == R, T is R.
p1659(1,A,B,R) :- abs(A) < ((1.5 >> A) << 0), R is max(((1 << 10) ^ 0),((0 xor 0) ** 2)).
sodp_prog(1659, arith, [N,R], p1659(N,a,2,R), [p1659/4]).

:- set_prolog_flag(optimise, false).
p1660_q(123456789012345678901234567890,1).
p1660_q(g(a,b),Y) :- !.
p1660(1,A) :- (B == h(f(C),f(1),g(A,1)), C =:= (max_tagged_integer div 1)).
p1660(C,B) :- (((p1660_q(a,B), A = B) -> (B \=@= C, A is (integer(A) div 7)) ; throw(ball(_))) *-> ((fail -> p1660_q(_,A)), \+ (callable(B))) ; ((B \= g(g(B,b),[C,C,A]), p1660_q(C,B)), (p1660_q(A,C) ; C = f(_)))).
sodp_prog(1660, random, [X,Y], p1660(X,Y), [p1660_q/2,p1660/2]).

:- set_prolog_flag(optimise, false).
p1661_q(2,f(f(c))) :- true.
p1661_q([X|_],c) :- !.
p1661_q(g(X,X),1.0).
p1661_q(1r3,123456789012345678901234567890).
p1661(B,A) :- (true -> fail).
p1661(f(f(C)),g([-0.0,C,1r3|A],"ab")) :- p1661_q(B,B).
sodp_prog(1661, random, [X,Y], p1661(X,Y), [p1661_q/2,p1661/2]).

:- set_prolog_flag(optimise, true).
p1662_q([X|_],2).
p1662_q(g(X,X),123456789012345678901234567890).
p1662_q(1r3,f(f(c))) :- !.
p1662_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, exception(Ex), writeq_x = writeq_x), X == 1.
p1662_i(last,_,_,_,_).
p1662(X,S,C,Ex,Z,L,B) :- catch(once(p1662_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1662, cleanup, [X,S,C,Ex,Z,L,B], p1662(X,S,C,Ex,Z,L,B), [p1662_q/2,p1662/7,p1662_i/5]).

:- set_prolog_flag(optimise, true).
p1663_q(f(X),b).
p1663_q(a,b).
p1663(1.0,a,R) => throw(ball(X)).
p1663(X,Z,R), atom(X) => R = yes.
p1663(g(X,Y),K,R), X = Y => R = X.
sodp_prog(1663, ssu, [Z,K,R,Z,W], p1663(Z,K,R), [p1663_q/2,p1663/3]).

:- set_prolog_flag(optimise, true).
p1664(A,B,C) :- catch((( nb_setval(p1664_k2, f(A)), fail ; true ), nb_delete(p1664_k2), b_getval(p1664_k2, C)), error(E,_), C = e(E)).
p1664(x,y,z).
sodp_prog(1664, global, [A,B,C], p1664(A,B,C), [p1664/3]).

:- set_prolog_flag(optimise, false).
p1665_q(f(b),a).
p1665_q(f(a),Y).
p1665_q(1,f(a)).
p1665(h(f(c),f(-1),C),B) :- ((compare(B, B, h(0,B,17)), nonvar(B)) *-> (p1665_q(C,_) ; (A /\ 0) =\= msb(A)) ; (B == g(f(-0.0),g(A,B)) ; compare(C, A, g(A,-0.0)))).
p1665(C,f(g(A,-1))) :- A = A, (p1665_q(B,C) *-> ground(B) ; !).
sodp_prog(1665, random, [X,Y], p1665(X,Y), [p1665_q/2,p1665/2]).

:- set_prolog_flag(optimise, false).
p1666_q(f(b),[x]) :- true.
p1666_q(f(X),_).
p1666(h([_,A,B],f(0),-7r5),C) :- ((2.5 =:= max(2.5,3) -> B = [h(b,A,_)] ; B = f(h(B,A,A))) ; p1666_q(B,C)).
p1666(B,g(_,A)) :- \+ ((p1666_q(1,C) -> true)).
p1666(C,B) :- C = A, (A = g(f(_),h(A,B,1.0)) ; 100 > 1).
sodp_prog(1666, random, [X,Y], p1666(X,Y), [p1666_q/2,p1666/2]).

:- set_prolog_flag(optimise, false).
p1667_e(a,a,3).
p1667_e(a,c,5).
p1667_e(b,c,3).
p1667_e(c,c,5).
:- table p1667_t/2.
p1667_t(X,Y) :- p1667_e(X,Y,_).
p1667_t(X,Y) :- p1667_e(X,Z,_), p1667_t(Z,Y).
p1667(L) :- findall(X-Y, (p1667_t(X,Y)), L0), sort(L0, L).
p1667_c(X,Y) :- p1667_t(X,X).
sodp_prog(1667, tabled, [L,M], (p1667(L), findall(X-Y, p1667_c(X,Y), M0), sort(M0,M)), [p1667_e/3,p1667/1]).

:- set_prolog_flag(optimise, false).
p1668(0,A,B,R) :- R is ((9223372036854775807 ** 0) div 1), R == R, T is R.
p1668(1,A,B,R) :- ( R is 2 -> true ; R = no ).
sodp_prog(1668, arith, [N,R], p1668(N,1,-1,R), [p1668/4]).

:- set_prolog_flag(optimise, false).
p1669_e(a,b,5).
p1669_e(b,b,1).
p1669_e(c,c,5).
:- table p1669_t/2 as subsumptive.
p1669_t(X,Y) :- p1669_e(X,Y,_).
p1669_t(X,Y) :- p1669_e(X,Z,_), p1669_t(Z,Y).
p1669(L,M) :- findall(x, p1669_t(_,b), L), findall(Y, p1669_t(a,b), M0), sort(M0, M).
sodp_prog(1669, tabled, [L,M], p1669(L,M), [p1669_e/3,p1669/2]).

:- set_prolog_flag(optimise, false).
p1670_q(f(b),Y).
p1670_q([x],c).
p1670_q(1,1.0).
p1670_q([],f(a)).
p1670(h(_,_,d),1,0).
p1670(123456789012345678901234567890,g(a,X),1).
p1670([a],[a,b|T],2) :- !.
p1670(f(a),h(_,_,d),3).
p1670(1.0,_,4).
sodp_prog(1670, index, [K,V,I,Z], p1670(K,[],I), [p1670_q/2,p1670/3]).

:- set_prolog_flag(optimise, false).
p1671_q(b,g(a,b)) :- fail.
p1671_q(1r3,g(a,b)).
p1671_q(f(a),a).
p1671(123456789012345678901234567890,h(_,_,d),0) :- p1671_q(a,_).
p1671([H|T],f(X),1) :- !.
p1671(b,[H|T],2).
p1671([a],g(X,b),3) :- p1671_q(a,_).
p1671(f(a),b,4).
sodp_prog(1671, index, [K,V,I,Z], p1671("ab",f(a),I), [p1671_q/2,p1671/3]).

:- set_prolog_flag(optimise, false).
p1672_q(_,"ab").
p1672_q(g(X,X),"ab") :- true.
?=>((p1672([],a,R), atom(X)), (fail)).
?=>(p1672(X,a,R), (R = yes)).
p1672(1,_,R), X == a => R = f(X,Y).
?=>((p1672(g(X,Y),_,R), X > 0), (throw(ball(X)))).
sodp_prog(1672, qssu, [Z,K,R,Z,W], p1672(Z,K,R), [p1672_q/2,p1672/3]).

:- set_prolog_flag(optimise, false).
p1673_q(X,a) :- var(X).
p1673_q(1,[x]).
p1673([f(C),"",g(17,A)|C],C) :- ((catch((!), ball(E), (B \== 'A b')) ; (rational(B), p1673_q(1,B))) ; ((p1673_q(1,_), compare(B, C, 17)), call((p1673_q(A,B))))).
p1673(B,f) :- ((p1673_q(B,B) *-> (C is (inf rem (nan xor 2)), p1673_q(A,A)) ; (C = C ; !, B = g(B,[c,B,B]))) *-> ((true *-> C = h(B,B,[B,C]) ; true), (G1 = (p1673_q(B,_), !), call(G1))) ; call((call((fail ; !, p1673_q(B,A)))))).
p1673(B,f(f(C))) :- (\+ (p1673_q(B,C)), (p1673_q(C,A), p1673_q(C,_))).
sodp_prog(1673, random, [X,Y], p1673(X,Y), [p1673_q/2,p1673/2]).

:- set_prolog_flag(optimise, false).
p1674_q(X,1.0) :- nonvar(X).
p1674_q(b,1r3).
p1674_q([x],"ab").
p1674_t(A,B) :- A = f(B), throw(A).
p1674_t(A,B) :- true, A is B + a.
p1674(X,Y,E,C,L,Z) :- catch(catch(p1674_t(X,Y), ball(E), throw(again(x))), again(Z), true).
sodp_prog(1674, exc, [X,Y,E,C,L,Z], p1674(X,Y,E,C,L,Z), [p1674_q/2,p1674/6,p1674_t/2]).

:- set_prolog_flag(optimise, true).
p1675_q(1r3,Y).
p1675_q(1r3,[]).
p1675_q(g(X,X),a) :- var(X).
p1675_q(g(X,X),g(a,b)).
p1675(C,C) :- (p1675_q(B,B), (p1675_q(a,_), !)).
p1675(A,f([0,_])) :- C = g(-0.0,123456789012345678901234567890), call((p1675_q(A,B))).
p1675(f(1.0),g(A,f(1))) :- call((throw(oops))).
sodp_prog(1675, random, [X,Y], p1675(X,Y), [p1675_q/2,p1675/2]).

:- set_prolog_flag(optimise, true).
p1676_q(X,[]) :- var(X).
p1676_q([x],2).
p1676_q("ab",Y).
p1676(g(h(-0.0,B,C),f(B)),h([A,c,A],f(B),"")) :- B = 0, (p1676_q(B,_), call((fail ; !, p1676_q(A,B)))).
sodp_prog(1676, random, [X,Y], p1676(X,Y), [p1676_q/2,p1676/2]).

:- set_prolog_flag(optimise, false).
p1677_q(f(a),"ab").
p1677_q(1r3,f(b)) :- !.
p1677_q([],_).
p1677(g([2,A],[B,_,B|C]),C) :- p1677_q(C,A).
p1677(B,f(f([]))) :- C = g(f([C]),f(f(C))), ((A = f([B|C]) *-> [1] =:= (A >> 7) ; B = B), p1677_q(C,C)).
sodp_prog(1677, random, [X,Y], p1677(X,Y), [p1677_q/2,p1677/2]).

:- set_prolog_flag(optimise, true).
p1678(0,A,B,R) :- ((random_float_x mod B) + (B rem 0)) > 0, R is msb((1 << 1)).
p1678(1,A,B,R) :- C = A, D is C + 1, R is (((a /\ 3) - e) >> (2.5 / 100)), R2 = D.
p1678(2,A,B,R) :- R is A.
p1678(3,A,B,R) :- R is ((A / truncate(B)) mod A).
sodp_prog(1678, arith, [N,R], p1678(N,-7,-1,R), [p1678/4]).

:- set_prolog_flag(optimise, true).
p1679_q("ab",1r3).
p1679_q(b,123456789012345678901234567890) :- fail.
p1679_q(1,2).
p1679_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, !, throw(from_cleanup)), throw(after).
p1679_i(last,_,_,_,_).
p1679(X,S,C,Ex,Z,L,B) :- catch((p1679_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1679, cleanup, [X,S,C,Ex,Z,L,B], p1679(X,S,C,Ex,Z,L,B), [p1679_q/2,p1679/7,p1679_i/5]).

:- set_prolog_flag(optimise, true).
p1680_q(f(a),b).
p1680_q(f(X),[]).
p1680([],B) :- p1680_q(A,C).
p1680(h(A,0,[B,-1]),B) :- catch((C \=@= h([C],[123456789012345678901234567890,1],f(f))), error(E,_), (C == f)).
p1680(C,C) :- throw(ball(_)).
sodp_prog(1680, random, [X,Y], p1680(X,Y), [p1680_q/2,p1680/2]).

:- set_prolog_flag(optimise, true).
p1681_q(123456789012345678901234567890,g(a,b)).
p1681_q(X,1.0) :- nonvar(X).
p1681_q([],[]).
p1681_q(X,g(a,b)) :- var(X).
p1681(A,g("ab",B)) :- ((B is a ; p1681_q(A,_)), (fail, fail)).
p1681(A,A) :- C = g(B,g([C],[1.0])), call((fail ; !, p1681_q(B,_))).
sodp_prog(1681, random, [X,Y], p1681(X,Y), [p1681_q/2,p1681/2]).

:- set_prolog_flag(optimise, true).
p1682_q(1.0,"ab").
p1682_q(1,Y).
p1682_q(X,123456789012345678901234567890) :- nonvar(X).
p1682_q(123456789012345678901234567890,f(a)).
p1682(X,f(X),0) :- p1682_q(a,_).
p1682(X,g(a,X),1).
p1682([a],123456789012345678901234567890,2).
p1682(123456789012345678901234567890,g(X,b),3).
p1682(f(a),123456789012345678901234567890,4) :- p1682_q(a,_).
sodp_prog(1682, index, [K,V,I,Z], p1682([],V,I), [p1682_q/2,p1682/3]).

:- set_prolog_flag(optimise, true).
p1683(A,B,C) :- catch((b_getval(p1683_k, A), ( nb_setval(p1683_k, f(B)), fail ; true ), ( b_setval(p1683_k2, f(C)), fail ; true )), error(E,_), C = e(E)).
p1683(x,y,z).
sodp_prog(1683, global, [A,B,C], p1683(A,B,C), [p1683/3]).

:- set_prolog_flag(optimise, false).
p1684(A,B,C) :- catch((nb_getval(p1684_k, A), B = "", ( b_setval(p1684_k2, f(C)), fail ; true )), error(E,_), C = e(E)).
p1684(x,y,z).
sodp_prog(1684, global, [A,B,C], p1684(A,B,C), [p1684/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p1685_d/1.
p1685_d(0).
p1685_d(1).
p1685_d(2).
p1685(X,M) :- p1685_d(X), retract(p1685_d(0)), findall(Y, p1685_d(Y), M).
sodp_prog(1685, luv, [L,M], p1685(L,M), [p1685/2]).

:- set_prolog_flag(optimise, true).
p1686_q(X,b) :- nonvar(X).
p1686_q([],Y).
p1686_q(f(X),b).
p1686_q(a,1.0).
p1686_q(f(b),a).
p1686_q(X,a) :- nonvar(X).
p1686(f(X),_,0).
p1686(f(b),h(_,_,d),1).
sodp_prog(1686, index, [K,V,I,Z], p1686("ab",1r3,I), [p1686_q/2,p1686/3]).

:- set_prolog_flag(optimise, false).
p1687_q(a,1.0).
p1687_q(_,2).
p1687_q([],1.0).
p1687_t(A,B) :- p1687_q(A,B).
p1687_t(A,B) :- A = 1, must_be(integer, A).
p1687(X,Y,E,C,L,Z) :- catch(\+ p1687_t(X,Y), E, true).
sodp_prog(1687, exc, [X,Y,E,C,L,Z], p1687(X,Y,E,C,L,Z), [p1687_q/2,p1687/6,p1687_t/2]).

:- set_prolog_flag(optimise, false).
p1688_q(f(a),[x]).
p1688_q(a,1).
p1688_q(123456789012345678901234567890,f(f(c))) :- true.
p1688_t(A,B) :- call(A).
p1688_t(A,B) :- A = 1, assertz(atom_length(x,y)).
p1688(X,Y,E,C,L,Z) :- catch(catch(p1688_t(X,Y), error(E,_), throw(again(x))), again(Z), true).
sodp_prog(1688, exc, [X,Y,E,C,L,Z], p1688(X,Y,E,C,L,Z), [p1688_q/2,p1688/6,p1688_t/2]).

:- set_prolog_flag(optimise, false).
p1689_q(g(a,b),1.0).
p1689_q(f(f(c)),c).
p1689(X,Z,R) => R = H-T.
p1689("ab",Z,R) => R = yes.
p1689([],a,R), X == a => fail.
sodp_prog(1689, ssu, [1,K,R,Z,W], p1689(1,K,R), [p1689_q/2,p1689/3]).

:- set_prolog_flag(optimise, true).
p1690_q(2,123456789012345678901234567890).
p1690_q(g(X,X),2).
p1690(C,h(g(A,C),A,17)) :- catch((A = h(C,g(_,B),f(B))), error(E,_), (A = h(g("",C),[B,B,-9223372036854775808],2))).
p1690([f(C)],C) :- B = B, (compare(C, A, f(c)) -> p1690_q(C,_)).
p1690(C,A) :- call((p1690_q(A,_), !)).
sodp_prog(1690, random, [X,Y], p1690(X,Y), [p1690_q/2,p1690/2]).

:- set_prolog_flag(optimise, true).
p1691_q(f(X),f(f(c))).
p1691_q([X|_],f(f(c))).
p1691_q(f(X),"ab").
p1691_t(A,B) :- number_codes(A, "3x").
p1691_t(A,B) :- A = 1, p1691_q(A,B).
p1691(X,Y,E,C,L,Z) :- catch(findall(X-Y, p1691_t(X,Y), L), E, true).
sodp_prog(1691, exc, [X,Y,E,C,L,Z], p1691(X,Y,E,C,L,Z), [p1691_q/2,p1691/6,p1691_t/2]).

:- set_prolog_flag(optimise, true).
p1692(0,A,B,R) :- abs((B / 7)) =:= max(1,(B ** 3)), R is (A >> ((2.5 div 7) * truncate(B))).
p1692(1,A,B,R) :- catch(R is max(B,(cot(0) + 2)), error(E,C), R = caught(E,C)).
sodp_prog(1692, arith, [N,R], p1692(N,1r3,0.0,R), [p1692/4]).

:- set_prolog_flag(optimise, true).
p1693_q(c,[]) :- fail.
p1693_q([],a).
p1693_q(b,_).
p1693_q(X,f(b)) :- var(X).
p1693(A,B) :- (p1693_q(A,B) ; (! -> p1693_q(B,A) ; C = f(g(C,C)))).
p1693(C,f(B)) :- (p1693_q(B,B) ; call((!))).
sodp_prog(1693, random, [X,Y], p1693(X,Y), [p1693_q/2,p1693/2]).

:- set_prolog_flag(optimise, false).
p1694(X,Y,C) :- compare(B, B, 1r3), Y = [g(B,a)].
p1694(X,Y,C) :- X = 17, A = [g(A,1)], A = C.
p1694(X,Y,B) :- A = g(h(a,A,-1),f(B)), A = 123456789012345678901234567890, !.
sodp_prog(1694, head, [h(f(2),h(1r3,_,1.0),g('A b',0)),Y,Z,U,W], p1694(h(f(2),h(1r3,_,1.0),g('A b',0)),Y,Z), [p1694/3]).

:- set_prolog_flag(optimise, true).
p1695_q([],f(f(c))).
p1695_q(c,[]).
p1695_q(f(X),[x]).
p1695(B,B) :- (B = g(h(A,f,A),f(c)) -> nonvar(A)).
p1695(A,A) :- B = g(f(a),123456789012345678901234567890), ((p1695_q(1,A), A > (7 /\ B)) ; findall(A, (compare(C, A, 0)), C)).
p1695(g(B,2),A) :- B = h(f(g(A,B)),1.5,B), call(->, p1695_q(A,_), true).
sodp_prog(1695, random, [X,Y], p1695(X,Y), [p1695_q/2,p1695/2]).

:- set_prolog_flag(optimise, false).
p1696_e(b,d,3).
p1696_e(c,c,3).
:- table p1696_t/1, p1696_u/1.
p1696_t(X) :- p1696_e(X,Y,_), tnot(p1696_t(Y)).
p1696_u(X) :- member(X,[a,b]), tnot(p1696_u(X)).
p1696(X,T) :- member(X,[a,b,c,d]), call_delays(p1696_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1696, tabled, [X,T], p1696(X,T), [p1696_e/3,p1696/2]).

:- set_prolog_flag(optimise, true).
p1697(X,Y,C) :- X = b, X = b, B == f(-0.0).
p1697(X,Y,h(f(b),h(C,B,g(B,A)),f(f(B)))) :- B @> f([A,1.5]), Y = g(b,A).
sodp_prog(1697, head, [[U|W],g(U,W),Z,U,W], p1697([U|W],g(U,W),Z), [p1697/3]).

:- set_prolog_flag(optimise, false).
p1698_q(X,1) :- nonvar(X).
p1698_q(123456789012345678901234567890,_).
p1698(f(X),a,R), atom(X) => fail.
p1698(1,Z,R), (X == a ; X == b) => R = f(X,Y).
p1698(g(X,Y),a,R), (X == a ; X == b) => !, R = c.
sodp_prog(1698, ssu, [1.0,K,R,Z,W], p1698(1.0,K,R), [p1698_q/2,p1698/3]).

:- set_prolog_flag(optimise, true).
p1699_q(123456789012345678901234567890,_).
p1699_q(f(f(c)),b) :- true.
p1699_q(X,[]) :- var(X).
p1699(h(_,B,f(C)),C) :- B = h(B,17,[f(A)]), (\+ (B @< h(['A b',[]|C],f(C),f(A))), (p1699_q(1,B) ; float(C))).
sodp_prog(1699, random, [X,Y], p1699(X,Y), [p1699_q/2,p1699/2]).

:- set_prolog_flag(optimise, true).
p1700_q(f(f(c)),g(a,b)).
p1700_q(f(X),g(a,b)).
p1700_q(f(a),[]) :- fail.
p1700_q(1.0,1r3).
p1700([h([],a,1.5)|B],h(c,C,f(A))) :- p1700_q(A,B).
sodp_prog(1700, random, [X,Y], p1700(X,Y), [p1700_q/2,p1700/2]).

:- set_prolog_flag(optimise, true).
p1701_q(f(b),[]).
p1701_q(X,g(a,b)) :- nonvar(X).
p1701_q(_,"ab").
p1701_q("ab",f(b)).
p1701(C,f(g(C,0))) :- B = f(f(B)), findall(C, (A = h(C,f(A),'A b')), L).
p1701(C,C) :- catch((findall(A, (throw(C)), L)), error(E,_), (throw(oops))).
sodp_prog(1701, random, [X,Y], p1701(X,Y), [p1701_q/2,p1701/2]).

:- set_prolog_flag(optimise, false).
p1702_q(1.0,[x]) :- true.
p1702_q([X|_],c).
p1702(g(B,1r3),B) :- findall(A, (p1702_q(B,_)), B).
p1702(f(h(C,B,1.0)),g(B,g(C,1))) :- ((p1702_q(C,C) -> (atom(B), p1702_q(C,B)) ; (B = B ; !, string(B))) ; (p1702_q(A,C) -> (p1702_q(A,C) -> p1702_q(f(a),A)))).
sodp_prog(1702, random, [X,Y], p1702(X,Y), [p1702_q/2,p1702/2]).

:- set_prolog_flag(optimise, false).
p1703_q(123456789012345678901234567890,f(f(c))).
p1703_q(123456789012345678901234567890,a) :- !.
p1703_q(2,[]).
p1703([A|A],17) :- ((-5 + -5) =:= (C + 0) ; !, p1703_q(A,A)).
p1703([h(-9223372036854775808,A,[]),h(A,1.0,B),f("ab")],[a]) :- B = B, ((p1703_q(C,A), (2 rem A) > (C ** 10)) -> (p1703_q(C,B), compare(C, A, c)) ; (p1703_q(_,_) ; !, fail)).
sodp_prog(1703, random, [X,Y], p1703(X,Y), [p1703_q/2,p1703/2]).

:- set_prolog_flag(optimise, false).
p1704_q(1r3,[x]).
p1704_q(_,f(a)).
p1704_q(f(X),f(f(c))) :- nonvar(X).
p1704_q([x],_) :- !.
p1704_q(a,1r3).
p1704(b,g(a,X),0).
p1704(b,a,1) :- !.
p1704("ab",[],2) :- !.
p1704(a,1.0,3).
sodp_prog(1704, index, [K,V,I,Z], p1704(h(Z,b,d),g(a,Z),I), [p1704_q/2,p1704/3]).

:- set_prolog_flag(optimise, false).
p1705_q(1,g(a,b)).
p1705_q([],2).
p1705(B,B) :- call(((throw(ball(C)), (p1705_q(C,_), p1705_q(_,C))))).
sodp_prog(1705, random, [X,Y], p1705(X,Y), [p1705_q/2,p1705/2]).

:- set_prolog_flag(optimise, true).
p1706_q(a,g(a,b)).
p1706_q(123456789012345678901234567890,"ab") :- true.
p1706([],Z,R), p1706_q(X,_) => true.
p1706([H|T],Z,R) => R = H-T.
sodp_prog(1706, ssu, [g(1,2),K,R,Z,W], p1706(g(1,2),K,R), [p1706_q/2,p1706/3]).

:- set_prolog_flag(optimise, true).
p1707_q(a,g(a,b)).
p1707_q(X,Y) :- var(X).
p1707_q(a,Y) :- true.
p1707(g(A,1.0),f(A)) :- A = -7r5, (catch((C is -5), E, (A is ((3 xor B) /\ 7))), \+ (compare(C, A, g(A,B)))).
p1707(h(f(A),f(C),-7r5),f(f(B))) :- C = -0.0, (findall(A, (number(C)), C) -> call((C is sqrt((2 >> 2.5))))).
sodp_prog(1707, random, [X,Y], p1707(X,Y), [p1707_q/2,p1707/2]).

:- set_prolog_flag(optimise, false).
p1708_q(1.0,[]).
p1708_q(1,b).
p1708_q(c,_).
p1708_q([X|_],_).
p1708(C,-1) :- ((A is B -> fail ; true) *-> (A = [f(-0.0),h(1.0,C,0)], A \== f(f(A))) ; (!, true)).
sodp_prog(1708, random, [X,Y], p1708(X,Y), [p1708_q/2,p1708/2]).

:- set_prolog_flag(optimise, false).
p1709_q(123456789012345678901234567890,"ab").
p1709_q(f(f(c)),b).
p1709_q(c,1).
p1709_q(f(f(c)),Y).
p1709(f(f(-9223372036854775808)),C) :- C = 2, (p1709_q(f(a),C), p1709_q(1,_)).
p1709(h([C,'A b'],f(C),g(B,A)),h(2,["ab",'A b',A|C],B)) :- throw(ball(B)).
sodp_prog(1709, random, [X,Y], p1709(X,Y), [p1709_q/2,p1709/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1710_d/1.
p1710_d(0).
p1710_d(1).
p1710_d(2).
p1710_d(3).
p1710(X,M) :- p1710_d(X), retract(p1710_d(1)), findall(Y, p1710_d(Y), M).
sodp_prog(1710, luv, [L,M], p1710(L,M), [p1710/2]).

:- set_prolog_flag(optimise, true).
p1711_q(f(f(c)),f(b)).
p1711_q(a,123456789012345678901234567890).
p1711_q(f(b),123456789012345678901234567890).
p1711(C,g(C,B)) :- A = C, (B = A, p1711_q(A,B)).
sodp_prog(1711, random, [X,Y], p1711(X,Y), [p1711_q/2,p1711/2]).

:- set_prolog_flag(optimise, true).
p1712_q(g(X,X),2) :- true.
p1712_q([x],[]).
p1712_q([],_) :- true.
p1712(C,[f(2),g(C,1r3)]) :- (call((p1712_q(C,_))) *-> ((C is 2, true) ; !, (p1712_q(f(a),A), B =@= 123456789012345678901234567890)) ; throw(C)).
p1712(f(f(a)),A) :- p1712_q(C,_).
p1712(g(_,g(2,1)),g(h(B,C,C),b)) :- (call((findall(A, (C = h(f(B),A,[C])), C))) *-> (\+ (A is 2.5), (! *-> atomic(B) ; true)) ; findall(A, (throw(A)), C)).
sodp_prog(1712, random, [X,Y], p1712(X,Y), [p1712_q/2,p1712/2]).

:- set_prolog_flag(optimise, true).
p1713(0,A,B,R) :- C = (100 /\ 7), D is C + 1, R is 2.5, R2 = D.
p1713(1,A,B,R) :- (A >> (-5 ^ 10)) =:= 2, R is ((-5 * succ_x(7)) - max(B,100)).
p1713(2,A,B,R) :- 2 =< 0, R is nan.
p1713(3,A,B,R) :- R is 0, R == R, T is R.
sodp_prog(1713, arith, [N,R], p1713(N,1,5,R), [p1713/4]).

:- set_prolog_flag(optimise, true).
p1714(X,Y,C) :- nonvar(C), !, A = f(A), X = 123456789012345678901234567890.
p1714(X,Y,A) :- Y = [C,a], A = f, X = B, [1] =\= 2.
p1714(X,Y,A) :- Y = C.
sodp_prog(1714, head, [f(U),g(U,W),Z,U,W], p1714(f(U),g(U,W),Z), [p1714/3]).

:- set_prolog_flag(optimise, false).
p1715_e(a,c,2).
p1715_e(b,a,3).
p1715_e(c,c,5).
p1715_e(c,d,5).
p1715_e(d,a,5).
:- table p1715_t/1, p1715_u/1.
p1715_t(X) :- p1715_e(X,Y,_), tnot(p1715_t(Y)).
p1715_u(a) :- tnot(p1715_u(b)).
p1715_u(b) :- tnot(p1715_u(a)).
p1715_u(c) :- fail.
p1715(X,T) :- member(X,[a,b,c,d]), call_delays(p1715_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1715, tabled, [X,T], p1715(X,T), [p1715_e/3,p1715/2]).

:- set_prolog_flag(optimise, false).
p1716_q(f(X),2).
p1716_q(a,f(b)) :- fail.
p1716_q([x],f(b)).
p1716([a],g(a,X),0).
p1716(b,[H|T],1).
sodp_prog(1716, index, [K,V,I,Z], p1716(K,1.0,I), [p1716_q/2,p1716/3]).

:- set_prolog_flag(optimise, true).
p1717_q(g(a,b),123456789012345678901234567890).
p1717_q(c,f(f(c))).
p1717_q(X,[x]) :- nonvar(X).
p1717_q(f(f(c)),1).
p1717(1.0,_,0).
p1717(1.0,[H|T],1) :- p1717_q(a,_).
p1717([a],123456789012345678901234567890,2).
p1717(1r3,g(a,X),3).
sodp_prog(1717, index, [K,V,I,Z], p1717(K,h(Z,b,d),I), [p1717_q/2,p1717/3]).

:- set_prolog_flag(optimise, false).
p1718_q(_,g(a,b)) :- !.
p1718_q(c,123456789012345678901234567890) :- true.
p1718_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, fail, fail, nb_setval(p1718_v, done)), X > 1.
p1718_i(last,_,_,_,_).
p1718(X,S,C,Ex,Z,L,B) :- catch(p1718_i(X,S,C,Ex,Z), B, true).
sodp_prog(1718, cleanup, [X,S,C,Ex,Z,L,B], p1718(X,S,C,Ex,Z,L,B), [p1718_q/2,p1718/7,p1718_i/5]).

:- set_prolog_flag(optimise, true).
p1719(X,Y,g(a,f(g(-0.0,B)))) :- !, Y = f(f(-7r5)), A is max(2,(9223372036854775807 // 2)), X = 1, Y = -9223372036854775808.
p1719(X,Y,A) :- Y = h([a,1,A],f(C),g(-1,C)), Y = [""].
sodp_prog(1719, head, [X,g(U,W),Z,U,W], p1719(X,g(U,W),Z), [p1719/3]).

:- set_prolog_flag(optimise, false).
p1720_q(f(X),2).
p1720_q(1.0,"ab").
p1720(f(g(A,A)),f(g(A,B))) :- call((A == g([17|A],B))).
p1720(B,g(f(B),g(A,f))) :- B = f([A]), p1720_q(B,C).
sodp_prog(1720, random, [X,Y], p1720(X,Y), [p1720_q/2,p1720/2]).

:- set_prolog_flag(optimise, false).
p1721_q([X|_],g(a,b)).
p1721_q([X|_],f(b)).
p1721_q(1.0,f(a)).
p1721_q(_,"ab").
p1721(A,f) :- catch(((call(->, p1721_q(A,_), true), findall(A, (0 > min(2,100000000000000000000)), A))), _, ((p1721_q(C,_), call((p1721_q(f(a),C)))))).
sodp_prog(1721, random, [X,Y], p1721(X,Y), [p1721_q/2,p1721/2]).

:- set_prolog_flag(optimise, true).
p1722_q(2,a).
p1722_q(f(a),2).
p1722_q([],f(b)).
p1722(g(f,A),f(f(b))) :- A = f(g(g([],_),-7r5)), catch(((3 // max_tagged_integer) > (C xor C)), ball(E), (p1722_q(_,A))).
p1722(C,C) :- forall(p1722_q(B,C), (throw(ball(_)))).
sodp_prog(1722, random, [X,Y], p1722(X,Y), [p1722_q/2,p1722/2]).

:- set_prolog_flag(optimise, true).
p1723_q(1r3,f(a)).
p1723_q(g(a,b),123456789012345678901234567890).
p1723_q(f(f(c)),[]).
p1723_t(A,B) :- length(A, a).
p1723_t(A,B) :- p1723_q(A,B), functor(A, B, 3).
p1723(X,Y,E,C,L,Z) :- catch(\+ p1723_t(X,Y), E, true).
sodp_prog(1723, exc, [X,Y,E,C,L,Z], p1723(X,Y,E,C,L,Z), [p1723_q/2,p1723/6,p1723_t/2]).

:- set_prolog_flag(optimise, true).
p1724_q([X|_],1.0).
p1724_q([x],1).
p1724_q(1.0,1.0).
p1724(h("",c,[A,A]),b) :- catch((A is A), ball(E), (p1724_q(C,B))).
sodp_prog(1724, random, [X,Y], p1724(X,Y), [p1724_q/2,p1724/2]).

:- set_prolog_flag(optimise, true).
p1725_q(f(b),1).
p1725_q(X,g(a,b)) :- nonvar(X).
p1725(1.0,Z,R), p1725_q(X,_) => R = yes.
p1725("ab",a,R), atom(X) => fail.
sodp_prog(1725, ssu, [7,K,R,Z,W], p1725(7,K,R), [p1725_q/2,p1725/3]).

:- set_prolog_flag(optimise, true).
p1726_q(a,c).
p1726_q(a,"ab").
p1726_q(f(f(c)),Y).
p1726_q(X,2) :- nonvar(X).
p1726(1,123456789012345678901234567890,0).
p1726("ab",1r3,1).
p1726(b,f(X),2) :- p1726_q(a,_).
sodp_prog(1726, index, [K,V,I,Z], p1726(K,"ab",I), [p1726_q/2,p1726/3]).

:- set_prolog_flag(optimise, false).
p1727_q(1,a).
p1727_q(f(a),123456789012345678901234567890).
p1727(C,h(g(C,C),C,C)) :- p1727_q(B,_).
p1727(g(b,f(-9223372036854775808)),B) :- C = h(f([C|A]),-9223372036854775808,[f(2),A,a]), (call((2.5 =\= (B ** 10))), catch((B is ((0 * 100) / 1)), _, (A = A))).
sodp_prog(1727, random, [X,Y], p1727(X,Y), [p1727_q/2,p1727/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1728_d/1.
p1728_d(0).
p1728(X,M) :- p1728_d(X), retract(p1728_d(1)), findall(Y, p1728_d(Y), M).
sodp_prog(1728, luv, [L,M], p1728(L,M), [p1728/2]).

:- set_prolog_flag(optimise, false).
p1729_q(X,[x]) :- nonvar(X).
p1729_q([X|_],[x]).
p1729_q(2,1).
p1729_q("ab",1).
p1729(g(a,X),[a,b|T],0).
p1729([H|T],g(X,b),1).
p1729([a,b|T],1.0,2) :- !.
p1729(123456789012345678901234567890,1,3).
p1729(g(X,b),g(a,X),4).
sodp_prog(1729, index, [K,V,I,Z], p1729(b,c,I), [p1729_q/2,p1729/3]).

:- set_prolog_flag(optimise, true).
p1730_q(f(X),b) :- true.
p1730_q([x],[x]) :- true.
p1730_q(g(a,b),Y).
p1730(A,B) :- (compare(C, C, f(_)), p1730_q(f(a),C)).
p1730(B,f(C)) :- (findall(C, (C = g(f,h(B,C,C))), B), \+ (p1730_q(A,A))).
sodp_prog(1730, random, [X,Y], p1730(X,Y), [p1730_q/2,p1730/2]).

:- set_prolog_flag(optimise, false).
p1731_q(1.0,2).
p1731_q(b,123456789012345678901234567890).
p1731([],Z,R), X == a => p1731_q(X,R).
p1731([H|T],a,R), X > 0 => true.
p1731(1.0,K,R), nonvar(X) => p1731_q(X,R).
sodp_prog(1731, ssu, [[1,2],K,R,Z,W], p1731([1,2],K,R), [p1731_q/2,p1731/3]).

:- set_prolog_flag(optimise, false).
p1732_q(2,g(a,b)).
p1732_q([x],[]).
p1732_q(123456789012345678901234567890,[x]).
p1732(g(X,b),a,0) :- p1732_q(a,_).
p1732(h(_,_,d),h(a,b,c),1).
p1732(1.0,h(a,b,c),2).
p1732(f(b),f(b),3).
sodp_prog(1732, index, [K,V,I,Z], p1732(1r3,V,I), [p1732_q/2,p1732/3]).

:- set_prolog_flag(optimise, true).
p1733_q(X,_) :- nonvar(X).
p1733_q([X|_],2).
p1733(B,B) :- ((p1733_q(A,C) -> ! ; true) ; call(p1733_q, B, B)).
p1733(g([B,C],[C|A]),C) :- (! -> C = f(1.5) ; !).
p1733(A,[]) :- ((true, (1.5 div A) >= 100), (C = 1.0 ; p1733_q(B,_))).
sodp_prog(1733, random, [X,Y], p1733(X,Y), [p1733_q/2,p1733/2]).

:- set_prolog_flag(optimise, true).
p1734_q(a,b) :- fail.
p1734_q(2,1.0).
p1734(1.0,_,R), ! => R = f(X,Y).
p1734([],a,R), X = Y => R = X.
sodp_prog(1734, ssu, [7,K,R,Z,W], p1734(7,K,R), [p1734_q/2,p1734/3]).

:- set_prolog_flag(optimise, true).
p1735(X,Y,"ab") :- Y = g(B,[0,B]), A = 0.
p1735(X,Y,h(h(B,g(B,A),g(B,B)),A,2)) :- A @=< f("ab"), A = h(g(B,B),A,g(_,c)).
p1735(X,Y,B) :- Y = C, Y = A, A = [h(A,A,B),A,g(17,B)], A = g(_,f(B)).
sodp_prog(1735, head, [f(U),Y,Z,U,W], p1735(f(U),Y,Z), [p1735/3]).

:- set_prolog_flag(optimise, false).
p1736_e(a,b,1).
p1736_e(b,a,3).
p1736_e(b,b,5).
:- table p1736_t(+,+,last).
p1736_t(X,Y,D) :- p1736_e(X,Y,D).
p1736(L) :- findall(X-Y-D, p1736_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1736, tabled, [L], p1736(L), [p1736_e/3,p1736/1]).

:- set_prolog_flag(optimise, false).
p1737_q(f(b),Y).
p1737_q(g(a,b),123456789012345678901234567890).
p1737_q("ab",a) :- true.
p1737([f,f(C)],g(f(123456789012345678901234567890),f(B))) :- findall(A, ((! *-> C is (\(A) div max(C,inf)) ; max(2.5,C) >= gcd(C,C))), L).
p1737(B,f(-9223372036854775808)) :- ((((B * 0) =\= (B + 3) *-> B == f(f(B)) ; p1737_q(A,B)) ; !, throw(ball(_))), catch(((is_list(C), A is (-5 // (1 ** 2)))), ball(E), (\+ (2.5 >= (100 ^ -1))))).
sodp_prog(1737, random, [X,Y], p1737(X,Y), [p1737_q/2,p1737/2]).

:- set_prolog_flag(optimise, true).
p1738_q(f(f(c)),f(f(c))) :- true.
p1738_q(1.0,1).
p1738_q(2,1.0).
p1738_q(1.0,Y).
p1738(f(f(C)),f(f(1.5))) :- (((p1738_q(a,A) -> string(A)), (true, nonvar(B))) ; ((p1738_q(A,B) -> ! ; !) *-> (number(B) -> A = h(f(123456789012345678901234567890),f,[A|C]) ; true) ; (fail ; C = A))).
p1738([g(a,A)],B) :- catch(((C xor 2) =:= (0 / 7)), _, ((2.5 div 2.5) =< msb(3))).
sodp_prog(1738, random, [X,Y], p1738(X,Y), [p1738_q/2,p1738/2]).

:- set_prolog_flag(optimise, true).
p1739(0,A,B,R) :- max_tagged_integer > B, R is (((pi - 2) >> integer(2.5)) << -1).
p1739(1,A,B,R) :- R is (((A xor 1) div -5) // (max(2.5,A) xor (B xor pi))), R == R, T is R.
p1739(2,A,B,R) :- catch(R is (100 + 1), error(E,C), R = caught(E,C)).
sodp_prog(1739, arith, [N,R], p1739(N,1,0,R), [p1739/4]).

:- set_prolog_flag(optimise, false).
p1740(X,Y,A) :- X = A, Y = f(A), A = B.
p1740(X,Y,[g(h(A,C,123456789012345678901234567890),C)]) :- X = -1.
p1740(X,Y,C) :- compare(A, C, f), A = 1.5, !, Y = A.
sodp_prog(1740, head, [f(U),'A b',Z,U,W], p1740(f(U),'A b',Z), [p1740/3]).

:- set_prolog_flag(optimise, true).
p1741_e(a,a,2).
p1741_e(a,b,1).
p1741_e(b,a,5).
p1741_e(b,b,1).
:- table p1741_t(+,+,last).
p1741_t(X,Y,D) :- p1741_e(X,Y,D).
p1741(L) :- findall(X-Y-D, p1741_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1741, tabled, [L], p1741(L), [p1741_e/3,p1741/1]).

:- set_prolog_flag(optimise, false).
p1742(0,A,B,R) :- R is B.
p1742(1,A,B,R) :- A > (gcd(0,B) /\ (2.5 ** 0)), R is succ_x(7).
p1742(2,A,B,R) :- R is (B / -((1.5 ^ 3))).
sodp_prog(1742, arith, [N,R], p1742(N,-7,2,R), [p1742/4]).

:- set_prolog_flag(optimise, false).
p1743(X,Y,B) :- A = [[C,1.0]|A], X = -0.0.
p1743(X,Y,A) :- Y = A, C is (truncate(1) / gcd(3,C)), A = a, A = f(f(A)).
sodp_prog(1743, head, [X,Y,Z,U,W], p1743(X,Y,Z), [p1743/3]).

:- set_prolog_flag(optimise, false).
p1744(0,A,B,R) :- R is (0 rem ((nan rem 2) /\ 100)), R == R, T is R.
p1744(1,A,B,R) :- (gcd(max_tagged_integer,B) << 2) > -(100000000000000000000), R is B.
p1744(2,A,B,R) :- R is A.
p1744(3,A,B,R) :- R is B.
sodp_prog(1744, arith, [N,R], p1744(N,2.5,-1,R), [p1744/4]).

:- set_prolog_flag(optimise, false).
p1745_q(_,2) :- true.
p1745_q(c,1r3).
p1745_q(f(X),1.0).
p1745_q(X,1) :- nonvar(X).
p1745("ab",g(h(C,-9223372036854775808,B),b)) :- ((C = C ; float(A)) ; !, ((A >> C) > (a /\ B), p1745_q(f(a),B))).
p1745(B,C) :- B = g(17,g(h(B,A,C),C)), (call(((! ; p1745_q(C,A)))) -> \+ (catch((p1745_q(A,B)), _, (C = [0,'A b',"ab"|A]))) ; ((p1745_q(A,B) -> fail ; compare(B, C, -0.0)) *-> (A = B, p1745_q(1,B)) ; (!, !))).
p1745(f(A),A) :- throw(B).
sodp_prog(1745, random, [X,Y], p1745(X,Y), [p1745_q/2,p1745/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1746_d/1.
p1746_d(0).
p1746(L,M) :- findall(X, (p1746_d(X), abolish(p1746_d/1), retractall(p1746_d(_))), L), findall(Y, p1746_d(Y), M).
sodp_prog(1746, luv, [L,M], p1746(L,M), [p1746/2]).

:- set_prolog_flag(optimise, true).
p1747_e(a,b,2).
p1747_e(b,a,5).
:- table p1747_t(+,+,+).
p1747_t(X,Y,D) :- p1747_e(X,Y,D).
p1747(L) :- findall(X-Y-D, p1747_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1747, tabled, [L], p1747(L), [p1747_e/3,p1747/1]).

:- set_prolog_flag(optimise, false).
p1748_q(b,f(f(c))).
p1748_q([x],Y).
?=>(p1748("ab",K,R), (true)).
?=>(p1748(1,K,R), (R = f(X,Y))).
?=>((p1748([],Z,R), X == a), (R = X)).
sodp_prog(1748, qssu, [g(1,1),K,R,Z,W], p1748(g(1,1),K,R), [p1748_q/2,p1748/3]).

:- set_prolog_flag(optimise, true).
p1749_q(1,Y).
p1749_q("ab","ab") :- fail.
p1749(B,B) :- call((catch((true), _, (!)))).
sodp_prog(1749, random, [X,Y], p1749(X,Y), [p1749_q/2,p1749/2]).

:- set_prolog_flag(optimise, false).
p1750_q(a,[]).
p1750_q(b,1).
p1750_q(g(a,b),a) :- fail.
p1750_q(f(a),123456789012345678901234567890).
p1750(-0.0,A) :- (((truncate(1) < gcd(max_tagged_integer,3) ; B = C) ; throw(ball(_))) ; (throw(oops) -> throw(ball(_)) ; (number(C), !))).
sodp_prog(1750, random, [X,Y], p1750(X,Y), [p1750_q/2,p1750/2]).

:- set_prolog_flag(optimise, true).
p1751_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1751_w(_) :- throw(end).
p1751_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p1751_h(K, O) ; Out = [B|O], p1751_h(K, O) ).
p1751(O,Os,E,B) :- findall(x, p1751_h(p1751_w([2,1]), O), Os).
sodp_prog(1751, shift, [O,Os,E,B], p1751(O,Os,E,B), [p1751/4,p1751_w/1,p1751_h/2]).

:- set_prolog_flag(optimise, true).
p1752(X,Y,C) :- X = f(g(1,A)), !, X = h(h(-1,f,B),_,f([])).
p1752(X,Y,C) :- B @=< f(h(123456789012345678901234567890,[],A)), X = B, X = h(A,[b,[]|B],f(-9223372036854775808)), X = g(g(c,b),B).
sodp_prog(1752, head, [f(h(1.5,2,c)),Y,Z,U,W], p1752(f(h(1.5,2,c)),Y,Z), [p1752/3]).

:- set_prolog_flag(optimise, true).
p1753_q(2,1.0).
p1753_q(X,f(b)) :- var(X).
p1753_q("ab",_).
p1753_q(X,_) :- nonvar(X).
p1753(C,g(B,_)) :- B = A, p1753_q(C,C).
p1753(B,c) :- once((true)).
p1753(g(f(1r3),g(C,-1)),B) :- (p1753_q(C,B) ; !, (call((fail ; !, p1753_q(B,C))), catch((p1753_q(a,_)), E, (p1753_q(C,C))))).
sodp_prog(1753, random, [X,Y], p1753(X,Y), [p1753_q/2,p1753/2]).

:- set_prolog_flag(optimise, false).
p1754(0,A,B,R) :- catch(R is (max((B /\ B),0) // 1.5), error(E,C), R = caught(E,C)).
p1754(1,A,B,R) :- (-5 * 2.5) > e, R is (float((A /\ A)) + (7 / 100)).
sodp_prog(1754, arith, [N,R], p1754(N,2.5,2,R), [p1754/4]).

:- set_prolog_flag(optimise, true).
p1755_e(b,a,4).
p1755_e(c,a,3).
p1755_e(c,b,1).
p1755_e(c,c,2).
:- table p1755_t(+,+,max).
p1755_t(X,Y,D) :- p1755_e(X,Y,D).
p1755(L) :- findall(X-Y-D, p1755_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1755, tabled, [L], p1755(L), [p1755_e/3,p1755/1]).

:- set_prolog_flag(optimise, true).
p1756_q(X,c) :- nonvar(X).
p1756_q(123456789012345678901234567890,f(f(c))).
p1756_q(f(X),1r3) :- nonvar(X).
p1756_q(f(X),f(b)) :- nonvar(X).
p1756(f(-9223372036854775808),1) :- (p1756_q(f(a),_), !).
p1756(['A b',h(A,"ab",-1),g(A,-0.0)|C],B) :- (((! *-> ! ; true) -> call(;, p1756_q(B,_), true) ; (A = h([C,b],1.5,c), p1756_q(1,C))) -> catch((((C + B) > C -> A = C)), ball(E), (catch((!), _, (true)))) ; p1756_q(A,B)).
sodp_prog(1756, random, [X,Y], p1756(X,Y), [p1756_q/2,p1756/2]).

:- set_prolog_flag(optimise, false).
p1757_q(a,123456789012345678901234567890).
p1757_q(_,"ab") :- true.
p1757_q(f(f(c)),f(a)).
p1757_q([X|_],g(a,b)).
p1757(C,f(g(A,f))) :- (\+ (A = f(g(1.0,C))) ; (! ; !, B = f(B))).
p1757(C,C) :- (p1757_q(f(a),C), A is ((2.5 << -1) >> 2)).
sodp_prog(1757, random, [X,Y], p1757(X,Y), [p1757_q/2,p1757/2]).

:- set_prolog_flag(optimise, true).
p1758_q(123456789012345678901234567890,"ab").
p1758_q(_,123456789012345678901234567890).
p1758_q(X,b) :- var(X).
p1758_t(A,B) :- must_be(integer, A).
p1758_t(A,B) :- A = 1, must_be(integer, A).
p1758(X,Y,E,C,L,Z) :- catch(findall(X-Y, p1758_t(X,Y), L), E, true).
sodp_prog(1758, exc, [X,Y,E,C,L,Z], p1758(X,Y,E,C,L,Z), [p1758_q/2,p1758/6,p1758_t/2]).

:- set_prolog_flag(optimise, false).
p1759_q(123456789012345678901234567890,2).
p1759_q(X,[]) :- nonvar(X).
p1759_q([],1r3).
p1759_q(1,"ab").
p1759([B,g(C,17)|B],A) :- ((A = h(B,f(1),[]), !) -> throw(ball(B)) ; (p1759_q(1,C), C = f(g(B,C)))).
p1759([f(C),g(A,A),g(B,A)],h(h(B,B,f),a,h(1r3,B,[]))) :- (\+ (B is ((B // -5) >> (3 div C))) ; !, p1759_q(B,A)).
p1759([['A b',B|A]|B],B) :- catch(((call(->, p1759_q(C,_), true), findall(A, (A \=@= h(g(-7r5,B),h("ab",123456789012345678901234567890,B),C)), L))), ball(E), ((p1759_q(A,_), (3 > (7 + A), C is 0)))).
sodp_prog(1759, random, [X,Y], p1759(X,Y), [p1759_q/2,p1759/2]).

:- set_prolog_flag(optimise, false).
p1760_q(123456789012345678901234567890,[x]).
p1760_q(f(X),c) :- !.
p1760_q(X,1.0) :- var(X).
p1760(C,C) :- C = 2, throw(oops).
p1760(C,[f(B),""|B]) :- throw(ball(_)).
p1760(h(g(1r3,A),[A],C),h('A b',C,C)) :- C = f, (p1760_q(1,_), !).
sodp_prog(1760, random, [X,Y], p1760(X,Y), [p1760_q/2,p1760/2]).

:- set_prolog_flag(optimise, true).
p1761_q(c,1.0) :- true.
p1761_q(a,g(a,b)).
p1761(B,B) :- p1761_q(B,_).
sodp_prog(1761, random, [X,Y], p1761(X,Y), [p1761_q/2,p1761/2]).

:- set_prolog_flag(optimise, false).
p1762_q(1,c).
p1762_q(1.0,g(a,b)).
p1762_q(123456789012345678901234567890,f(b)).
p1762_q(f(f(c)),1.0) :- true.
p1762(C,A) :- A = [g(-1,h(A,B,B)),h(-9223372036854775808,f([]),C)], ((C = f(g("",c)) ; C @< g(g(B,B),f)) ; !, (! ; fail)).
p1762(C,g("ab",A)) :- (p1762_q(B,A) ; !, true).
p1762(A,B) :- (findall(B, (!), B), call((fail ; !, p1762_q(B,B)))).
sodp_prog(1762, random, [X,Y], p1762(X,Y), [p1762_q/2,p1762/2]).

:- set_prolog_flag(optimise, false).
p1763(0,A,B,R) :- catch(R is abs(((2.5 div B) rem (100 >> 100))), error(E,C), R = caught(E,C)).
p1763(1,A,B,R) :- (1 div (2 - A)) > sign(A), R is (gcd((3 ** 1),-5) div (max(B,max_tagged_integer) - B)).
sodp_prog(1763, arith, [N,R], p1763(N,2.5,0,R), [p1763/4]).

:- set_prolog_flag(optimise, false).
p1764(X,Y,B) :- Y = [g(A,-9223372036854775808)], Y = f, A @< 1r3.
p1764(X,Y,C) :- !, A = h(f([]),g(1.5,A),17).
p1764(X,Y,f(g(B,g(B,B)))) :- A = g([[]],C), B is (0 mod (B rem 100)).
sodp_prog(1764, head, [f(-0.0),Y,Z,U,W], p1764(f(-0.0),Y,Z), [p1764/3]).

:- set_prolog_flag(optimise, true).
p1765_q([X|_],Y) :- nonvar(X).
p1765_q(1.0,Y).
p1765_q(1.0,_).
p1765_q(f(a),f(a)).
p1765(A,B) :- (throw(ball(_)), \+ ((compare(C, C, [A,B,C]) ; !, p1765_q(A,C)))).
sodp_prog(1765, random, [X,Y], p1765(X,Y), [p1765_q/2,p1765/2]).

:- set_prolog_flag(optimise, false).
p1766(0,A,B,R) :- catch(R is 9223372036854775807, error(E,C), R = caught(E,C)).
p1766(1,A,B,R) :- catch(R is pi, error(E,C), R = caught(E,C)).
sodp_prog(1766, arith, [N,R], p1766(N,100000000000000000000,-1,R), [p1766/4]).

:- set_prolog_flag(optimise, false).
p1767(A,B,C) :- catch((b_setval(p1767_k, 1r3), nb_current(p1767_k2, B), nb_getval(p1767_k2, C)), error(E,_), C = e(E)).
p1767(x,y,z).
sodp_prog(1767, global, [A,B,C], p1767(A,B,C), [p1767/3]).

:- set_prolog_flag(optimise, true).
p1768_q([X|_],"ab").
p1768_q([x],a).
p1768_q(b,[x]).
p1768_q(f(X),f(b)).
p1768(A,h(C,[],g(B,f))) :- A = 17, throw(ball(B)).
p1768(B,C) :- ((true, C = f(b)) *-> p1768_q(B,A) ; (A \= A, p1768_q(A,C))).
sodp_prog(1768, random, [X,Y], p1768(X,Y), [p1768_q/2,p1768/2]).

:- set_prolog_flag(optimise, true).
p1769_q(_,1).
p1769_q(b,f(a)) :- true.
p1769(f(a),Z,R), p1769_q(X,_) => fail.
p1769(1,K,R), p1769_q(X,_) => throw(ball(X)).
p1769(a,Z,R), X \== Y => fail.
sodp_prog(1769, ssu, [a,K,R,Z,W], p1769(a,K,R), [p1769_q/2,p1769/3]).

:- set_prolog_flag(optimise, false).
p1770(X,Y,B) :- callable(B), Y = A, X = b, A = [f(B),'A b',A|B].
p1770(X,Y,[['A b',h(A,"",B)],C,B|A]) :- A = 123456789012345678901234567890, A = [f("")], Y = f(f(17)), X = f(-7r5).
p1770(X,Y,C) :- ([1] // A) > 2.5, A = g(C,f(B)), Y = f(B), Y = g(-1,f(A)).
sodp_prog(1770, head, [[U|W],_,Z,U,W], p1770([U|W],_,Z), [p1770/3]).

:- set_prolog_flag(optimise, true).
p1771_q(f(f(c)),c) :- !.
p1771_q([X|_],f(f(c))) :- true.
p1771_q(1r3,f(a)).
p1771_q(2,Y).
p1771(B,C) :- p1771_q(B,C).
p1771(B,f(C)) :- C = f(A), p1771_q(B,A).
p1771(C,B) :- findall(A, (p1771_q(f(a),C)), L).
sodp_prog(1771, random, [X,Y], p1771(X,Y), [p1771_q/2,p1771/2]).

:- set_prolog_flag(optimise, false).
p1772_q(f(b),b).
p1772_q([],1.0).
p1772_q(f(X),b).
p1772_q(1,c).
p1772(B,[[B,B]]) :- ((p1772_q(a,C) -> C is (A / (2.5 ** 1)) ; p1772_q(B,_)) -> (A is 2.5 ; B is (7 << 1)) ; (p1772_q(A,B) ; !, B = 1r3)).
p1772(B,A) :- p1772_q(A,C).
p1772(B,B) :- ((C is 0 ; C is (-5 + 100)) *-> p1772_q(C,A) ; (100 =< (nan xor A), A \= C)).
sodp_prog(1772, random, [X,Y], p1772(X,Y), [p1772_q/2,p1772/2]).

:- set_prolog_flag(optimise, false).
p1773_q([x],1r3).
p1773_q(_,1) :- true.
p1773_q(X,f(b)) :- nonvar(X).
p1773_q(1,2) :- true.
p1773(f(f(A)),A) :- (p1773_q(C,A) -> compare(C, B, B) ; compare(B, C, h(-7r5,B,1.5))).
p1773(h([C,A],g(b,b),B),[-7r5,B,[c,'A b'|A]]) :- p1773_q(B,C).
sodp_prog(1773, random, [X,Y], p1773(X,Y), [p1773_q/2,p1773/2]).

:- set_prolog_flag(optimise, false).
p1774_q(c,"ab").
p1774_q(X,2) :- var(X).
p1774_q(2,[x]) :- true.
p1774(A,B) :- call((((C = [A,g(a,_)] ; fail) -> throw(ball(A))))).
p1774(A,A) :- C = "ab", p1774_q(A,C).
sodp_prog(1774, random, [X,Y], p1774(X,Y), [p1774_q/2,p1774/2]).

:- set_prolog_flag(optimise, false).
p1775_q(123456789012345678901234567890,Y).
p1775_q(1.0,a).
p1775(f('A b'),[f(-0.0),[17,C],1r3|B]) :- ((p1775_q(A,B), !) -> (atom(C) -> B is ((-5 * 7) // A) ; B @< A)).
sodp_prog(1775, random, [X,Y], p1775(X,Y), [p1775_q/2,p1775/2]).

:- set_prolog_flag(optimise, true).
p1776_q(f(X),b).
p1776_q(g(X,X),_) :- nonvar(X).
p1776(C,-9223372036854775808) :- (call((p1776_q(B,_), !)), (C is min((B ^ 3),2.5) ; p1776_q(_,C))).
p1776([g(A,A),2,B],B) :- ((G2 = (p1776_q(A,A), !), call(G2)) -> \+ (throw(B)) ; (throw(ball(_)) ; \+ (B = g(-1,2)))).
p1776(0,B) :- C = f(g(f(c),[a,C])), ((ignore((p1776_q(a,B))), p1776_q(C,C)) *-> throw(oops) ; (call((p1776_q(C,_), !)) -> (compare(C, A, 1r3), p1776_q(B,_)) ; call(p1776_q, C, B))).
sodp_prog(1776, random, [X,Y], p1776(X,Y), [p1776_q/2,p1776/2]).

:- set_prolog_flag(optimise, false).
p1777_q(b,_).
p1777_q(1r3,f(a)) :- !.
p1777_q(1,2).
p1777_q(f(a),g(a,b)).
p1777(B,A) :- \+ ((compare(C, B, [f,"",C]) *-> ! ; C = 123456789012345678901234567890)).
p1777(B,B) :- C = B, (call((fail ; !, p1777_q(B,A))) -> p1777_q(B,A)).
p1777(A,C) :- ((true, p1777_q(f(a),C)) -> throw(ball(_))).
sodp_prog(1777, random, [X,Y], p1777(X,Y), [p1777_q/2,p1777/2]).

:- set_prolog_flag(optimise, true).
p1778_q(f(a),f(b)).
p1778_q([],g(a,b)).
p1778_q(X,123456789012345678901234567890) :- var(X).
p1778_q(c,123456789012345678901234567890).
p1778(f(f(A)),C) :- findall(B, (p1778_q(a,_)), L).
p1778(B,A) :- ((A = -9223372036854775808 ; !, C is (a rem 1)) -> call((p1778_q(A,A)))).
p1778(B,f([])) :- B = _, throw(oops).
sodp_prog(1778, random, [X,Y], p1778(X,Y), [p1778_q/2,p1778/2]).

:- set_prolog_flag(optimise, false).
p1779_q(f(a),a).
p1779_q("ab",_).
p1779_q(X,1) :- nonvar(X).
p1779(g(f(f),g(C,f)),B) :- \+ (p1779_q(A,C)).
sodp_prog(1779, random, [X,Y], p1779(X,Y), [p1779_q/2,p1779/2]).

:- set_prolog_flag(optimise, false).
p1780_q(123456789012345678901234567890,f(f(c))).
p1780_q(c,f(a)) :- true.
p1780(A,B) :- (C is msb((C /\ nan)) -> B is 100 ; A < (7 ** 1)).
p1780(-9223372036854775808,1.0) :- (\+ (p1780_q(A,_)) *-> p1780_q(A,_) ; ((p1780_q(f(a),_) ; p1780_q(_,_)), call(p1780_q, B, C))).
sodp_prog(1780, random, [X,Y], p1780(X,Y), [p1780_q/2,p1780/2]).

:- set_prolog_flag(optimise, true).
p1781_q(1r3,1r3).
p1781_q(123456789012345678901234567890,[x]).
p1781(C,A) :- catch(((\+ (p1781_q(a,A)) *-> (p1781_q(a,A), !) ; (-5 >= max(3,e) -> p1781_q(1,A) ; p1781_q(_,A)))), _, (call((throw(ball(A)))))).
p1781(A,f(f(123456789012345678901234567890))) :- ((p1781_q(_,C), C = [f(A),f(C),g(123456789012345678901234567890,2)|C]) ; !, (B = f(f(A)) -> callable(A) ; p1781_q(1,B))).
p1781(C,B) :- (compare(A, B, B), C is -5).
sodp_prog(1781, random, [X,Y], p1781(X,Y), [p1781_q/2,p1781/2]).

:- set_prolog_flag(optimise, false).
p1782_q(a,[x]).
p1782_q([X|_],[x]).
p1782(f(X),_,R), X \== Y => !, R = c.
p1782(b,Z,R), (X == a ; X == b) => R = yes.
sodp_prog(1782, ssu, [g(1,2),K,R,Z,W], p1782(g(1,2),K,R), [p1782_q/2,p1782/3]).

:- set_prolog_flag(optimise, false).
p1783_q("ab",_).
p1783_q(1,f(a)).
p1783_q([x],1r3).
p1783_q(f(f(c)),"ab") :- fail.
p1783_q(g(a,b),123456789012345678901234567890).
p1783_q(f(f(c)),g(a,b)).
p1783(1,f(a),0).
p1783(f(X),b,1).
sodp_prog(1783, index, [K,V,I,Z], p1783([a,b,c],V,I), [p1783_q/2,p1783/3]).

:- set_prolog_flag(optimise, true).
p1784_q([x],f(a)).
p1784_q(f(f(c)),"ab").
p1784([H|T],a,R), X = Y => R = H-T.
p1784([],Z,R), atom(X) => p1784_q(X,R).
p1784(_,a,R), p1784_q(X,_) => R = X.
p1784(g(X,X),Z,R), X == a => (R = 1 ; R = 2).
sodp_prog(1784, ssu, ["ab",K,R,Z,W], p1784("ab",K,R), [p1784_q/2,p1784/3]).

:- set_prolog_flag(optimise, false).
p1785_q(c,1.0).
p1785_q(123456789012345678901234567890,c).
p1785_q(1r3,[]).
p1785(a,h(g(1.0,A),123456789012345678901234567890,A)) :- A = B, catch((((!, true), (p1785_q(B,C), p1785_q(_,B)))), ball(E), (call(;, p1785_q(C,_), true))).
sodp_prog(1785, random, [X,Y], p1785(X,Y), [p1785_q/2,p1785/2]).

:- set_prolog_flag(optimise, false).
p1786_q(f(X),1r3).
p1786_q(b,Y).
p1786_q(f(b),c).
p1786_q(123456789012345678901234567890,2).
p1786(C,B) :- B = A, (true -> gcd(A,C) >= max_tagged_integer ; true).
p1786(A,B) :- ((p1786_q(A,A), B is 9223372036854775807), (p1786_q(C,A) ; !, B @> C)).
sodp_prog(1786, random, [X,Y], p1786(X,Y), [p1786_q/2,p1786/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1787_d/1.
p1787_d(0).
p1787_d(1).
p1787_d(2).
p1787_d(3).
p1787_w(0) :- !.
p1787_w(N) :- ( p1787_d(_), retract(p1787_d(1)), fail ; true ), M is N - 1, p1787_w(M).
p1787(L,M) :- p1787_w(2), findall(Y, p1787_d(Y), L), M = x.
sodp_prog(1787, luv, [L,M], p1787(L,M), [p1787/2]).

:- set_prolog_flag(optimise, false).
p1788_q(f(b),Y).
p1788_q(_,[x]).
p1788('A b',B) :- call((C = h([_,[],""],f(B),g(C,B)))).
p1788(C,C) :- \+ ((p1788_q(_,A), p1788_q(f(a),B))).
sodp_prog(1788, random, [X,Y], p1788(X,Y), [p1788_q/2,p1788/2]).

:- set_prolog_flag(optimise, true).
p1789_e(a,c,2).
p1789_e(b,a,2).
p1789_e(b,b,3).
:- table p1789_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p1789_t(X,Y,D) :- p1789_e(X,Y,D).
p1789_t(X,Y,D) :- p1789_t(X,Z,D1), p1789_e(Z,Y,D2), D is D1+D2.
p1789(L) :- findall(X-Y-D, p1789_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1789, tabled, [L], p1789(L), [p1789_e/3,p1789/1]).

:- set_prolog_flag(optimise, false).
p1790_q(a,1).
p1790_q(f(f(c)),1r3).
p1790_q(a,1r3).
p1790(C,C) :- C = -0.0, findall(B, (A = g(f(C),f(C))), A).
p1790([0,B,"ab"|B],['A b',[-9223372036854775808],f("")|C]) :- (((1 ^ 3) =\= -5 -> B = [A] ; compare(A, B, B)) -> (p1790_q(B,_), !) ; findall(A, (integer(C)), L)).
p1790(C,C) :- (((C = g(f(C),17), compare(A, A, "ab")) ; (C = A, 2 =\= 1)) *-> ((p1790_q(_,B) ; !, B @=< -0.0), findall(B, (C = f(g(B,123456789012345678901234567890))), B)) ; ((p1790_q(1,_), A = -9223372036854775808) -> (p1790_q(f(a),B), p1790_q(f(a),_)))).
sodp_prog(1790, random, [X,Y], p1790(X,Y), [p1790_q/2,p1790/2]).

:- set_prolog_flag(optimise, true).
p1791_q(1.0,[]).
p1791_q(X,f(b)) :- var(X).
p1791("ab",_,R), X > 0 => fail.
p1791(_,Z,R) => R = f(X,Y).
sodp_prog(1791, ssu, [f(Z),K,R,Z,W], p1791(f(Z),K,R), [p1791_q/2,p1791/3]).

:- set_prolog_flag(optimise, true).
p1792(0,A,B,R) :- catch(R is (msb(A) >> 0), error(E,C), R = caught(E,C)).
p1792(1,A,B,R) :- C = (3 mod 0), D is C + 1, R is (A rem 0), R2 = D.
p1792(2,A,B,R) :- R is (((A * A) << 2) /\ ((A // B) ** 2)).
sodp_prog(1792, arith, [N,R], p1792(N,_,2,R), [p1792/4]).

:- set_prolog_flag(optimise, true).
p1793_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1793_w(_) :- shift(end).
p1793_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p1793_h(K, O) ; Out = [B|O], p1793_h(K, O) ).
p1793(O,Os,E,B) :- findall(x, p1793_h(p1793_w([2,1]), O), Os).
sodp_prog(1793, shift, [O,Os,E,B], p1793(O,Os,E,B), [p1793/4,p1793_w/1,p1793_h/2]).

:- set_prolog_flag(optimise, true).
p1794_e(c,c,4).
p1794_e(c,d,2).
p1794_e(d,a,1).
:- table p1794_t/2 as subsumptive.
p1794_t(X,Y) :- p1794_e(X,Y,_).
p1794_t(X,Y) :- p1794_e(X,Z,_), p1794_t(Z,Y).
p1794(L,M) :- findall(x, p1794_t(_,b), L), findall(Y, p1794_t(b,Y), M0), sort(M0, M).
sodp_prog(1794, tabled, [L,M], p1794(L,M), [p1794_e/3,p1794/2]).

:- set_prolog_flag(optimise, false).
p1795_q([x],123456789012345678901234567890).
p1795_q(1.0,c).
p1795_q(2,g(a,b)).
p1795(g(1,f(f)),17) :- (B = f(B) ; C = B).
p1795(B,B) :- call((findall(C, (inf > (7 rem B)), C))).
sodp_prog(1795, random, [X,Y], p1795(X,Y), [p1795_q/2,p1795/2]).

:- set_prolog_flag(optimise, false).
p1796(A,B,C) :- catch((nb_getval(p1796_k, A), nb_setval(p1796_k, a), C = "ab", A = f), error(E,_), C = e(E)).
p1796(x,y,z).
sodp_prog(1796, global, [A,B,C], p1796(A,B,C), [p1796/3]).

:- set_prolog_flag(optimise, false).
p1797_t(X,Y) :- X = f(Y), Y = g(X).
p1797(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, true), ( catch(p1797_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(1797, flags, [R,E], p1797(R,E), [p1797/2,p1797_t/2]).

:- set_prolog_flag(optimise, true).
p1798_e(c,a,1).
p1798_e(c,b,4).
p1798_e(c,c,5).
p1798_e(c,d,4).
:- table p1798_t/2 as subsumptive.
p1798_t(X,Y) :- p1798_e(X,Y,_).
p1798_t(X,Y) :- p1798_e(X,Z,_), p1798_t(Z,Y).
p1798(L,M) :- findall(x, p1798_t(_,_), L), findall(Y, p1798_t(a,b), M0), sort(M0, M).
sodp_prog(1798, tabled, [L,M], p1798(L,M), [p1798_e/3,p1798/2]).

:- set_prolog_flag(optimise, true).
p1799_q(_,c).
p1799_q(b,f(b)) :- true.
p1799_q(g(X,X),f(a)).
p1799(A,B) :- catch(((B is ((1r3 ** 2) ^ -1) -> C = -0.0 ; (A xor 3) =< B)), ball(E), ((C = "", compare(A, C, 1)))).
p1799(C,A) :- C = f(B), p1799_q(A,A).
p1799(A,f(C)) :- C = 1.0, (((integer(C), A is 3), \+ (C = g(h([],B,B),f(B)))), throw(oops)).
sodp_prog(1799, random, [X,Y], p1799(X,Y), [p1799_q/2,p1799/2]).

:- set_prolog_flag(optimise, false).
p1800(0,A,B,R) :- catch(R is (1 + max(float(A),0)), error(E,C), R = caught(E,C)).
p1800(1,A,B,R) :- -5 < B, R is inf.
sodp_prog(1800, arith, [N,R], p1800(N,-7,2,R), [p1800/4]).

:- set_prolog_flag(optimise, true).
p1801_q(X,_) :- var(X).
p1801_q(1.0,a).
p1801(b,_,R), ! => throw(ball(X)).
p1801([],_,R), X = Y => (R = 1 ; R = 2).
p1801(b,Z,R), X \== Y => p1801_q(X,R).
sodp_prog(1801, ssu, [f(a),K,R,Z,W], p1801(f(a),K,R), [p1801_q/2,p1801/3]).

:- set_prolog_flag(optimise, false).
p1802_q(f(a),f(b)).
p1802_q("ab",[]).
p1802_q("ab",f(f(c))).
p1802_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p1802_q(a,X), _, Z = bound), true.
p1802_i(last,_,_,_,_).
p1802(X,S,C,Ex,Z,L,B) :- catch((p1802_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1802, cleanup, [X,S,C,Ex,Z,L,B], p1802(X,S,C,Ex,Z,L,B), [p1802_q/2,p1802/7,p1802_i/5]).

:- set_prolog_flag(optimise, true).
p1803_q(f(b),1.0).
p1803_q("ab",a).
p1803(C,C) :- (p1803_q(B,_) ; (compare(C, B, B) -> B = a ; compare(C, A, A))).
p1803(A,B) :- catch((((7 =< sqrt(A) ; !, p1803_q(A,A)), (p1803_q(C,B) *-> p1803_q(_,C) ; p1803_q(a,B)))), _, (((p1803_q(f(a),A) ; C = B) ; !, (p1803_q(B,B), !)))).
sodp_prog(1803, random, [X,Y], p1803(X,Y), [p1803_q/2,p1803/2]).

:- set_prolog_flag(optimise, true).
p1804_q([X|_],[]).
p1804_q(1.0,b).
p1804_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, (X = 1 ; throw(two)), Z = bound), !.
p1804_i(last,_,_,_,_).
p1804(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p1804_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(1804, cleanup, [X,S,C,Ex,Z,L,B], p1804(X,S,C,Ex,Z,L,B), [p1804_q/2,p1804/7,p1804_i/5]).

:- set_prolog_flag(optimise, true).
p1805_q(f(X),Y).
p1805_q([x],[x]) :- !.
p1805_q(f(X),Y).
p1805_q(1.0,f(a)).
p1805(A,[g(C,A),g(0,A)]) :- p1805_q(C,B).
sodp_prog(1805, random, [X,Y], p1805(X,Y), [p1805_q/2,p1805/2]).

:- set_prolog_flag(optimise, false).
p1806_q(123456789012345678901234567890,Y) :- true.
p1806_q(g(a,b),f(a)).
p1806_q(_,c) :- fail.
p1806_t(A,B) :- call((A, B)).
p1806_t(A,B) :- p1806_q(A,B), call(A).
p1806(X,Y,E,C,L,Z) :- catch(catch(p1806_t(X,Y), nomatch, throw(again(x))), again(Z), true).
sodp_prog(1806, exc, [X,Y,E,C,L,Z], p1806(X,Y,E,C,L,Z), [p1806_q/2,p1806/6,p1806_t/2]).

:- set_prolog_flag(optimise, false).
p1807_q(2,1.0).
p1807_q(1,Y).
p1807_q(b,f(b)).
p1807(B,C) :- (p1807_q(C,C) -> !).
sodp_prog(1807, random, [X,Y], p1807(X,Y), [p1807_q/2,p1807/2]).

:- set_prolog_flag(optimise, false).
p1808_q(123456789012345678901234567890,a).
p1808_q("ab",[x]).
p1808_q([],"ab") :- !.
p1808(C,g(B,a)) :- (compare(B, B, 1.5), C @< -0.0).
p1808(2,A) :- (C = g(A,C) -> C @=< C ; p1808_q(1,B)).
sodp_prog(1808, random, [X,Y], p1808(X,Y), [p1808_q/2,p1808/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1809_d/1.
p1809_d(0).
p1809_d(1).
p1809_d(2).
p1809_d(3).
p1809(L,M) :- findall(X, (p1809_d(X), ignore(retract(p1809_d(3))), asserta(p1809_d(8))), L), findall(Y, p1809_d(Y), M).
sodp_prog(1809, luv, [L,M], p1809(L,M), [p1809/2]).

:- set_prolog_flag(optimise, true).
p1810(X,Y,A) :- A = [0,_], !, A = f(g(A,A)), A = [f(-9223372036854775808),C,g(C,C)].
p1810(X,Y,C) :- X = [f(C),f(17)|C], Y = b, nonvar(B).
p1810(X,Y,1.0) :- A \=@= f(f(-9223372036854775808)), X = B.
sodp_prog(1810, head, [f(U),123456789012345678901234567890,Z,U,W], p1810(f(U),123456789012345678901234567890,Z), [p1810/3]).

:- set_prolog_flag(optimise, true).
p1811_q(X,b) :- var(X).
p1811_q(X,[]) :- var(X).
p1811(h("",f(a),C),B) :- findall(A, (!), C).
p1811(B,B) :- (p1811_q(C,B), (catch((!), _, (!)), (p1811_q(1,B), compare(B, C, "")))).
sodp_prog(1811, random, [X,Y], p1811(X,Y), [p1811_q/2,p1811/2]).

:- set_prolog_flag(optimise, false).
p1812_q(123456789012345678901234567890,[x]).
p1812_q(f(X),c).
p1812([],Z,R), X = Y => true.
p1812(1.0,Z,R), X = Y => R = f(X,Y).
p1812(1.0,_,R), p1812_q(X,_) => R = f(X,Y).
sodp_prog(1812, ssu, [1,K,R,Z,W], p1812(1,K,R), [p1812_q/2,p1812/3]).

:- set_prolog_flag(optimise, true).
p1813_q(123456789012345678901234567890,_).
p1813_q(_,123456789012345678901234567890).
p1813(C,C) :- (p1813_q(C,B) ; \+ (C is 2)).
p1813(A,C) :- C = h(h(g(C,A),f(C),C),g(h(A,1,A),C),g(g(_,A),f(B))), findall(B, (catch((throw(oops)), error(E,_), ((p1813_q(1,_), !)))), A).
sodp_prog(1813, random, [X,Y], p1813(X,Y), [p1813_q/2,p1813/2]).

:- set_prolog_flag(optimise, false).
p1814_q(g(X,X),a).
p1814_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, exception(Ex), true), true, !.
p1814_i(last,_,_,_,_).
p1814(X,S,C,Ex,Z,L,B) :- catch(p1814_i(X,S,C,Ex,Z), B, true).
sodp_prog(1814, cleanup, [X,S,C,Ex,Z,L,B], p1814(X,S,C,Ex,Z,L,B), [p1814_q/2,p1814/7,p1814_i/5]).

:- set_prolog_flag(optimise, true).
p1815_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1815_w(_) :- fail.
p1815_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1815_h(K, O) ; Out = [B|O], p1815_h(K, O) ).
p1815(O,Os,E,B) :- findall(x, p1815_h(p1815_w([a,f(B),a]), O), Os).
sodp_prog(1815, shift, [O,Os,E,B], p1815(O,Os,E,B), [p1815/4,p1815_w/1,p1815_h/2]).

:- set_prolog_flag(optimise, false).
p1816_q(1,[]).
p1816_q("ab",1.0) :- fail.
p1816_q(2,[]).
p1816([a],f(X),0).
p1816(X,b,1).
sodp_prog(1816, index, [K,V,I,Z], p1816(K,h(Z,b,d),I), [p1816_q/2,p1816/3]).

:- set_prolog_flag(optimise, true).
p1817_q(b,a).
p1817_q(g(X,X),Y) :- true.
p1817_q(f(X),g(a,b)).
p1817([B,1r3],A) :- throw(ball(_)).
p1817(C,C) :- p1817_q(B,B).
p1817(f(a),C) :- \+ (!).
sodp_prog(1817, random, [X,Y], p1817(X,Y), [p1817_q/2,p1817/2]).

:- set_prolog_flag(optimise, false).
p1818_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1818_w(_) :- throw(end).
p1818_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p1818_h(K, O) ; Out = [B|O], p1818_h(K, O) ).
p1818(O,Os,E,B) :- catch(p1818_h(p1818_w([]), O), E, true).
sodp_prog(1818, shift, [O,Os,E,B], p1818(O,Os,E,B), [p1818/4,p1818_w/1,p1818_h/2]).

:- set_prolog_flag(optimise, true).
p1819_q(_,1).
p1819_q(1.0,1.0).
p1819_q(123456789012345678901234567890,Y).
p1819_t(A,B) :- throw(f(A,B,_)).
p1819_t(A,B) :- p1819_q(A,B), atom_length(A, B).
p1819(X,Y,E,C,L,Z) :- catch(catch(p1819_t(X,Y), error(E, context(C,_)), throw(again(x))), again(Z), true).
sodp_prog(1819, exc, [X,Y,E,C,L,Z], p1819(X,Y,E,C,L,Z), [p1819_q/2,p1819/6,p1819_t/2]).

:- set_prolog_flag(optimise, false).
p1820_q(X,[x]) :- nonvar(X).
p1820_q(f(f(c)),a).
p1820_q(g(X,X),[]).
p1820(B,C) :- findall(C, (A = [[-0.0,""|A]]), B).
p1820(A,f(A)) :- ((p1820_q(B,B) -> true ; fail), (p1820_q(C,_) *-> p1820_q(a,B) ; p1820_q(a,B))).
sodp_prog(1820, random, [X,Y], p1820(X,Y), [p1820_q/2,p1820/2]).

:- set_prolog_flag(optimise, true).
p1821(X,Y,C) :- A = [[-1,B|B]], X = f(0), is_list(B), !.
p1821(X,Y,A) :- C @=< f, A = g(B,B), A = f, X = h(h(f,B,1),f(_),_).
sodp_prog(1821, head, [X,Y,Z,U,W], p1821(X,Y,Z), [p1821/3]).

:- set_prolog_flag(optimise, false).
p1822_q(f(f(c)),f(f(c))).
p1822_q(f(X),a).
p1822(A,f(f(C))) :- catch((call(p1822_q, A, C)), E, (throw(ball(C)))).
sodp_prog(1822, random, [X,Y], p1822(X,Y), [p1822_q/2,p1822/2]).

:- set_prolog_flag(optimise, true).
p1823_q(1,"ab").
p1823_q([x],"ab").
p1823_q(123456789012345678901234567890,123456789012345678901234567890).
p1823(h(a,b,c),b,0).
p1823([a],"ab",1).
p1823(f(b),1r3,2) :- !.
p1823([a],f(b),3).
p1823(1r3,X,4).
sodp_prog(1823, index, [K,V,I,Z], p1823(K,V,I), [p1823_q/2,p1823/3]).

:- set_prolog_flag(optimise, false).
p1824_q(X,_) :- var(X).
p1824_q(a,123456789012345678901234567890) :- fail.
?=>((p1824(g(X,Y),_,R), atom(X)), (R = X)).
p1824([H|T],K,R) => R = yes.
p1824([H|T],Z,R), X > 0 => R = f(X,Y).
sodp_prog(1824, qssu, [g(Z,W),K,R,Z,W], p1824(g(Z,W),K,R), [p1824_q/2,p1824/3]).

:- set_prolog_flag(optimise, false).
p1825_q(X,"ab") :- nonvar(X).
p1825_q(g(X,X),2).
p1825_q(f(b),f(a)).
p1825_q(g(X,X),a).
p1825(B,B) :- call((p1825_q(A,_), !)).
p1825(f([f|B]),A) :- ((p1825_q(A,C), \+ (atom(B))), ((p1825_q(a,A) *-> fail ; A \=@= g(B,0)), p1825_q(B,B))).
sodp_prog(1825, random, [X,Y], p1825(X,Y), [p1825_q/2,p1825/2]).

:- set_prolog_flag(optimise, true).
p1826_q([x],c).
p1826_q(f(b),f(b)).
p1826_q(X,f(a)) :- var(X).
p1826(c,C) :- (((max_tagged_integer =\= cot(0) -> compare(A, B, f(1)) ; p1826_q(1,C)) -> (p1826_q(A,_) -> compare(B, B, f(-9223372036854775808)) ; C = C)), ((true -> B = a ; B \== C), catch((p1826_q(_,_)), ball(E), (!)))).
sodp_prog(1826, random, [X,Y], p1826(X,Y), [p1826_q/2,p1826/2]).

:- set_prolog_flag(optimise, true).
p1827_q(1.0,_).
p1827_q(f(X),1r3).
p1827_q(b,f(b)) :- true.
p1827(B,f(f(A))) :- ((inf /\ 1) =\= (A + 7), B = C).
p1827(C,A) :- ((fail, 0 =< (0 / 100)), \+ (p1827_q(f(a),C))).
sodp_prog(1827, random, [X,Y], p1827(X,Y), [p1827_q/2,p1827/2]).

:- set_prolog_flag(optimise, false).
p1828_q("ab",Y) :- true.
p1828_q(X,c) :- nonvar(X).
p1828(X,_,R), X \== Y => !, R = c.
p1828(a,Z,R), (X == a ; X == b) => p1828_q(X,R).
sodp_prog(1828, ssu, [7,K,R,Z,W], p1828(7,K,R), [p1828_q/2,p1828/3]).

:- set_prolog_flag(optimise, true).
p1829_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1829_w(_) :- throw(end).
p1829_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p1829_h(K, O) ; Out = [B|O], p1829_h(K, O) ).
p1829(O,Os,E,B) :- (p1829_h(p1829_w([]), O), !).
sodp_prog(1829, shift, [O,Os,E,B], p1829(O,Os,E,B), [p1829/4,p1829_w/1,p1829_h/2]).

:- set_prolog_flag(optimise, false).
p1830_q(f(b),b).
p1830_q(f(a),1).
p1830(g(B,[B]),g([A],B)) :- findall(B, (call((catch((compare(B, A, [-0.0|C])), _, (p1830_q(1,A)))))), C).
p1830(C,g(g(-7r5,-9223372036854775808),f(f))) :- B = A, ((true, A \= C), (true ; B = f(C))).
sodp_prog(1830, random, [X,Y], p1830(X,Y), [p1830_q/2,p1830/2]).

:- set_prolog_flag(optimise, false).
p1831_q(1.0,f(b)).
p1831_q(f(f(c)),c).
p1831_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, X = 1, Z = bound), X > 1.
p1831_i(last,_,_,_,_).
p1831(X,S,C,Ex,Z,L,B) :- catch((p1831_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(1831, cleanup, [X,S,C,Ex,Z,L,B], p1831(X,S,C,Ex,Z,L,B), [p1831_q/2,p1831/7,p1831_i/5]).

:- set_prolog_flag(optimise, false).
p1832_q(f(X),2).
p1832_q([x],c).
p1832_q(g(X,X),g(a,b)).
p1832_q([x],"ab") :- true.
p1832(h(h(C,"",1),f(1),g(A,'A b')),B) :- call((A = 1)).
sodp_prog(1832, random, [X,Y], p1832(X,Y), [p1832_q/2,p1832/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1833_d/1.
p1833_d(0).
p1833_d(1).
p1833_d(2).
p1833_d(3).
p1833(X,M) :- p1833_d(X), retractall(p1833_d(_)), findall(Y, p1833_d(Y), M).
sodp_prog(1833, luv, [L,M], p1833(L,M), [p1833/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1834_d/1.
p1834_d(0).
p1834_d(1).
p1834(L,M) :- findall(X, (p1834_d(X), assertz(p1834_d(9)), retract(p1834_d(1))), L), findall(Y, p1834_d(Y), M).
sodp_prog(1834, luv, [L,M], p1834(L,M), [p1834/2]).

:- set_prolog_flag(optimise, true).
p1835_e(a,b,5).
p1835_e(b,a,5).
p1835_e(b,b,5).
:- table p1835_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p1835_t(X,Y,D) :- p1835_e(X,Y,D).
p1835_t(X,Y,D) :- p1835_t(X,Z,D1), p1835_e(Z,Y,D2), D is D1+D2.
p1835(L) :- findall(X-Y-D, p1835_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1835, tabled, [L], p1835(L), [p1835_e/3,p1835/1]).

:- set_prolog_flag(optimise, false).
p1836(A,B,C) :- catch((( nb_setval(p1836_k, f(A)), fail ; true ), nb_current(p1836_k, B), nb_delete(p1836_k2), A = 'A b'), error(E,_), C = e(E)).
p1836(x,y,z).
sodp_prog(1836, global, [A,B,C], p1836(A,B,C), [p1836/3]).

:- set_prolog_flag(optimise, false).
p1837_q("ab",f(f(c))).
p1837_q(X,1r3) :- var(X).
p1837_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p1837_q(a,X), C, Z = bound), true.
p1837_i(last,_,_,_,_).
p1837(X,S,C,Ex,Z,L,B) :- catch(once(p1837_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1837, cleanup, [X,S,C,Ex,Z,L,B], p1837(X,S,C,Ex,Z,L,B), [p1837_q/2,p1837/7,p1837_i/5]).

:- set_prolog_flag(optimise, false).
p1838_q(2,[]).
p1838_q(1,g(a,b)).
p1838(C,f(g(C,B))) :- (B is gcd(B,(7 rem 100000000000000000000)) ; p1838_q(B,_)).
sodp_prog(1838, random, [X,Y], p1838(X,Y), [p1838_q/2,p1838/2]).

:- set_prolog_flag(optimise, true).
p1839_q(123456789012345678901234567890,c).
p1839_q(f(X),1.0).
p1839_q(f(X),[]).
p1839("ab",f(f(X)),0) :- !.
p1839(f(b),[H|T],1).
p1839(f(b),f(X),2) :- true.
p1839(123456789012345678901234567890,[H|T],3) :- !.
p1839([a,b|T],f(X),4).
sodp_prog(1839, index, [K,V,I,Z], p1839(1,V,I), [p1839_q/2,p1839/3]).

:- set_prolog_flag(optimise, true).
p1840_q(f(a),1.0).
p1840_q(1.0,g(a,b)) :- fail.
p1840(B,B) :- throw(C).
sodp_prog(1840, random, [X,Y], p1840(X,Y), [p1840_q/2,p1840/2]).

:- set_prolog_flag(optimise, false).
p1841_q(c,c).
p1841_q(c,Y).
p1841(1.5,C) :- ((p1841_q(B,A), (compare(B, A, h(_,A,'A b')) -> p1841_q(_,C))) -> throw(ball(B))).
p1841(B,g(g(B,A),h(B,b,c))) :- B = [f(g("",_)),[1.0,A,f(_)],h(f(-0.0),_,g(_,123456789012345678901234567890))], throw(A).
sodp_prog(1841, random, [X,Y], p1841(X,Y), [p1841_q/2,p1841/2]).

:- set_prolog_flag(optimise, true).
p1842_q(123456789012345678901234567890,Y).
p1842_q(X,1.0) :- var(X).
p1842_q(X,2) :- var(X).
p1842_q(c,Y).
p1842_q(a,g(a,b)).
p1842_q([],1.0).
p1842(1r3,f(f(X)),0).
p1842(X,h(a,b,c),1) :- !.
p1842("ab",h(_,_,d),2) :- true.
p1842([a,b|T],g(a,X),3).
p1842(f(X),[H|T],4).
sodp_prog(1842, index, [K,V,I,Z], p1842(K,1r3,I), [p1842_q/2,p1842/3]).

:- set_prolog_flag(optimise, false).
p1843_q(123456789012345678901234567890,1r3).
p1843_q([x],f(f(c))) :- true.
p1843_q([X|_],a).
p1843_q(X,[]) :- nonvar(X).
p1843(f('A b'),1.5) :- (B = f([[],C]) ; !, true).
p1843(f(f(A)),1.0) :- (ignore((!)) ; (p1843_q(f(a),_), true)).
p1843(B,B) :- throw(oops).
sodp_prog(1843, random, [X,Y], p1843(X,Y), [p1843_q/2,p1843/2]).

:- set_prolog_flag(optimise, false).
p1844_q(f(a),2) :- !.
p1844_q(123456789012345678901234567890,Y).
p1844(B,C) :- (p1844_q(1,C) ; compare(A, B, g(17,123456789012345678901234567890))).
p1844(f(g(B,-9223372036854775808)),g(1.0,f(_))) :- B = A, \+ (A = f(g(123456789012345678901234567890,C))).
p1844(C,g(g(C,C),2)) :- (C = 123456789012345678901234567890, C = 1.5).
sodp_prog(1844, random, [X,Y], p1844(X,Y), [p1844_q/2,p1844/2]).

:- set_prolog_flag(optimise, false).
p1845_q(X,[]) :- var(X).
p1845_q(2,g(a,b)).
p1845_q(X,g(a,b)) :- var(X).
p1845_q("ab",g(a,b)).
p1845_q(X,[]) :- nonvar(X).
p1845(h(a,b,c),h(_,_,d),0).
p1845(f(f(X)),1r3,1).
sodp_prog(1845, index, [K,V,I,Z], p1845(g(a,Z),V,I), [p1845_q/2,p1845/3]).

:- set_prolog_flag(optimise, false).
p1846_q([],Y) :- !.
p1846_q([],123456789012345678901234567890).
p1846_q(g(X,X),c) :- !.
p1846(f(g(123456789012345678901234567890,B)),a) :- throw(oops).
p1846(g(A,B),1) :- A = B, throw(ball(_)).
sodp_prog(1846, random, [X,Y], p1846(X,Y), [p1846_q/2,p1846/2]).

:- set_prolog_flag(optimise, false).
p1847_q("ab",g(a,b)).
p1847_q(f(X),g(a,b)).
p1847_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, external_exception(Ex), throw(from_cleanup)), true, !.
p1847_i(last,_,_,_,_).
p1847(X,S,C,Ex,Z,L,B) :- catch((p1847_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1847, cleanup, [X,S,C,Ex,Z,L,B], p1847(X,S,C,Ex,Z,L,B), [p1847_q/2,p1847/7,p1847_i/5]).

:- set_prolog_flag(optimise, false).
p1848_q(c,_).
p1848_q(1.0,2).
p1848(f(c),f("ab")) :- (p1848_q(_,_), p1848_q(A,C)).
p1848(h(_,f(B),g(B,0)),A) :- (findall(A, (((3 xor C) =< (2 div B), C is 3)), C), catch((call(',', p1848_q(A,_), !)), ball(E), (throw(ball(C))))).
sodp_prog(1848, random, [X,Y], p1848(X,Y), [p1848_q/2,p1848/2]).

:- set_prolog_flag(optimise, true).
p1849_q(g(X,X),123456789012345678901234567890).
p1849_q(1.0,1) :- fail.
p1849_q(1,1r3).
p1849(1r3,B) :- (catch(((! -> A = C ; p1849_q(B,B))), error(E,_), ((p1849_q(B,_), p1849_q(A,A)))), throw(A)).
sodp_prog(1849, random, [X,Y], p1849(X,Y), [p1849_q/2,p1849/2]).

:- set_prolog_flag(optimise, true).
p1850_q([X|_],Y).
p1850_q(1.0,f(f(c))).
p1850_q(1,f(a)).
p1850_q(c,a).
p1850(h(0,123456789012345678901234567890,""),f(g(C,b))) :- (A = f([B,_,C]) -> A is 2 ; A @< [h('A b',B,123456789012345678901234567890)]).
p1850(C,"ab") :- (call((callable(A))) -> catch((p1850_q(B,B)), error(E,_), (compare(C, B, h(_,C,C)))) ; (A = -0.0 ; A == B)).
p1850(B,h(g(B,B),B,f(_))) :- (((var(B) ; !, B = h(f(-7r5),A,f(B))), (p1850_q(f(a),C) *-> A == [f(-0.0),g(A,B)] ; 100 > (C - -5))), ((!, p1850_q(f(a),B)), (B < (B // B) ; !, true))).
sodp_prog(1850, random, [X,Y], p1850(X,Y), [p1850_q/2,p1850/2]).

:- set_prolog_flag(optimise, false).
p1851_e(a,c,1).
p1851_e(b,b,5).
p1851_e(c,a,1).
p1851_e(c,b,1).
:- table p1851_t/1, p1851_u/1.
p1851_t(X) :- p1851_e(X,Y,_), tnot(p1851_t(Y)).
p1851_u(X) :- member(X,[a,b]), tnot(p1851_u(X)).
p1851(X,T) :- member(X,[a,b,c,d]), call_delays(p1851_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1851, tabled, [X,T], p1851(X,T), [p1851_e/3,p1851/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1852_d/1.
p1852_d(0).
p1852_d(1).
p1852_d(2).
p1852(L,M) :- findall(R-X, (clause(p1852_d(X), true, R0), retract(p1852_d(0)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p1852_d(Y), M).
sodp_prog(1852, luv, [L,M], p1852(L,M), [p1852/2]).

:- set_prolog_flag(optimise, true).
p1853_q(b,b).
p1853_q(1.0,c).
p1853(f(X),Z,R), (X == a ; X == b) => R = H-T.
p1853(b,_,R), X \== Y => throw(ball(X)).
p1853(_,Z,R) => fail.
sodp_prog(1853, ssu, [f(Z),K,R,Z,W], p1853(f(Z),K,R), [p1853_q/2,p1853/3]).

:- set_prolog_flag(optimise, true).
p1854_q([],a).
p1854_q(f(X),a).
p1854(C,A) :- \+ (((p1854_q(B,A), p1854_q(A,C)), catch((p1854_q(f(a),_)), error(E,_), (!)))).
p1854(C,C) :- B = [[b,g(C,-1)],f(a),h(B,g(a,0),0)|B], (A is min(succ_x(100),gcd(-5,B)) -> true).
sodp_prog(1854, random, [X,Y], p1854(X,Y), [p1854_q/2,p1854/2]).

:- set_prolog_flag(optimise, true).
p1855_q(f(X),1.0) :- true.
p1855_q(X,a) :- nonvar(X).
p1855_q("ab",2).
p1855(C,f(f(a))) :- C = [f(g(A,B))|A], (B = h([B,_],g(B,A),B), p1855_q(B,_)).
p1855(g(f(C),f('A b')),A) :- p1855_q(B,C).
p1855(A,g(B,123456789012345678901234567890)) :- C = f(h(f("ab"),B,a)), (\+ ((p1855_q(1,A), fail)) ; !, ((ground(B), p1855_q(B,A)) ; (p1855_q(B,A) ; !, p1855_q(A,C)))).
sodp_prog(1855, random, [X,Y], p1855(X,Y), [p1855_q/2,p1855/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p1856_d/1.
p1856_d(0).
p1856_d(1).
p1856_d(2).
p1856(L,M) :- findall(R-X, (clause(p1856_d(X), true, R0), abolish(p1856_d/1), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p1856_d(Y), M).
sodp_prog(1856, luv, [L,M], p1856(L,M), [p1856/2]).

:- set_prolog_flag(optimise, true).
p1857_q(_,g(a,b)).
p1857_q(1r3,f(f(c))) :- fail.
p1857(X,_,R), X = Y => !, R = c.
p1857([],Z,R) => R = X.
sodp_prog(1857, ssu, [[1,2],K,R,Z,W], p1857([1,2],K,R), [p1857_q/2,p1857/3]).

:- set_prolog_flag(optimise, true).
p1858(A,B,C) :- catch((b_setval(p1858_k, []), b_getval(p1858_k, B), b_setval(p1858_k, 1.0)), error(E,_), C = e(E)).
p1858(x,y,z).
sodp_prog(1858, global, [A,B,C], p1858(A,B,C), [p1858/3]).

:- set_prolog_flag(optimise, false).
p1859_q(1r3,1).
p1859_q(g(a,b),b) :- !.
p1859_q(f(f(c)),1).
p1859_q([x],g(a,b)).
p1859([f(B),f(2)|C],_) :- C = f(g(f(C),[A,1r3|C])), ((p1859_q(C,B), compare(C, B, h(a,A,0))), (A is gcd(gcd(2.5,2),2.5) ; true)).
p1859(A,C) :- ((p1859_q(C,A) ; B = g(B,g(C,1r3))), (p1859_q(a,_) *-> B = f(B) ; true)).
p1859(B,g(f(2),g(A,C))) :- A = [], ((p1859_q(C,B), \+ (ground(A))), (\+ (p1859_q(f(a),B)) -> p1859_q(A,C))).
sodp_prog(1859, random, [X,Y], p1859(X,Y), [p1859_q/2,p1859/2]).

:- set_prolog_flag(optimise, false).
p1860_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1860_w(_) :- fail.
p1860_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p1860_h(K, O) ; Out = [B|O], p1860_h(K, O) ).
p1860(O,Os,E,B) :- p1860_h(p1860_w([a,f(B),a]), O).
sodp_prog(1860, shift, [O,Os,E,B], p1860(O,Os,E,B), [p1860/4,p1860_w/1,p1860_h/2]).

:- set_prolog_flag(optimise, false).
p1861_q(a,b) :- !.
p1861_q(g(X,X),f(b)) :- fail.
p1861_q([X|_],f(f(c))).
p1861(C,A) :- ((p1861_q(_,A), p1861_q(1,A)) -> (C = B ; p1861_q(1,C)) ; (true, B @> f(h(C,A,B)))).
p1861(g(1.5,f(b)),A) :- C = f(h(f(_),f(A),f(2))), ((p1861_q(C,C), p1861_q(A,B)) -> (is_list(C) -> p1861_q(1,A) ; B = [c,f(1.0)]) ; findall(B, (B = [[A],C,123456789012345678901234567890]), L)).
sodp_prog(1861, random, [X,Y], p1861(X,Y), [p1861_q/2,p1861/2]).

:- set_prolog_flag(optimise, false).
p1862_e(a,a,3).
p1862_e(a,b,4).
p1862_e(b,a,4).
p1862_e(b,b,1).
p1862_e(d,b,3).
:- table p1862_t/1, p1862_u/1.
p1862_t(X) :- p1862_e(X,Y,_), tnot(p1862_t(Y)).
p1862_u(a) :- tnot(p1862_u(b)).
p1862_u(b) :- tnot(p1862_u(a)).
p1862_u(c) :- tnot(p1862_u(a)).
p1862(X,T) :- member(X,[a,b,c,d]), call_delays(p1862_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1862, tabled, [X,T], p1862(X,T), [p1862_e/3,p1862/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1863_d/1.
p1863_d(0).
p1863(L,M) :- findall(R-X, (clause(p1863_d(X), true, R0), assertz((p1863_d(7) :- true)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p1863_d(Y), M).
sodp_prog(1863, luv, [L,M], p1863(L,M), [p1863/2]).

:- set_prolog_flag(optimise, true).
p1864_q(1,g(a,b)).
p1864_q([X|_],_).
p1864_q(c,b) :- !.
p1864(C,A) :- C = B, ((p1864_q(B,C), string(A)) ; call((p1864_q(f(a),A)))).
sodp_prog(1864, random, [X,Y], p1864(X,Y), [p1864_q/2,p1864/2]).

:- set_prolog_flag(optimise, false).
p1865_e(a,b,4).
p1865_e(b,a,1).
p1865_e(b,b,1).
:- table p1865_t/2 as subsumptive.
p1865_t(X,Y) :- p1865_e(X,Y,_).
p1865_t(X,Y) :- p1865_e(X,Z,_), p1865_t(Z,Y).
p1865(L,M) :- findall(x, p1865_t(a,_), L), findall(Y, p1865_t(a,b), M0), sort(M0, M).
sodp_prog(1865, tabled, [L,M], p1865(L,M), [p1865_e/3,p1865/2]).

:- set_prolog_flag(optimise, false).
p1866_q(X,1) :- var(X).
p1866_q(g(a,b),Y).
p1866_q(g(X,X),123456789012345678901234567890) :- var(X).
p1866(B,C) :- call((p1866_q(C,B))).
p1866(C,B) :- ((p1866_q(C,C) ; (2 div 1) =\= (100 << 3)), (fail -> true)).
sodp_prog(1866, random, [X,Y], p1866(X,Y), [p1866_q/2,p1866/2]).

:- set_prolog_flag(optimise, false).
p1867_q([x],f(f(c))).
p1867_q(g(X,X),f(f(c))).
p1867(1.0,K,R) => R = f(X,Y).
p1867(1.0,K,R), X = Y => (R = 1 ; R = 2).
sodp_prog(1867, ssu, [f(Z),K,R,Z,W], p1867(f(Z),K,R), [p1867_q/2,p1867/3]).

:- set_prolog_flag(optimise, false).
p1868_q(_,_).
p1868_q([],[x]).
p1868_q(_,g(a,b)).
p1868(h(h(-1,B,A),f(B),h("ab",17,1.0)),B) :- (p1868_q(A,_), !).
p1868(B,A) :- B = g(f(g([],B)),f(c)), throw(ball(A)).
sodp_prog(1868, random, [X,Y], p1868(X,Y), [p1868_q/2,p1868/2]).

:- set_prolog_flag(optimise, true).
p1869_q(f(X),123456789012345678901234567890).
p1869_q("ab",_).
p1869_q(1.0,2).
p1869_q(c,[]).
p1869(C,B) :- A = [f(C)], (A \== f -> p1869_q(_,B)).
sodp_prog(1869, random, [X,Y], p1869(X,Y), [p1869_q/2,p1869/2]).

:- set_prolog_flag(optimise, true).
p1870_q(2,a).
p1870_q([X|_],f(b)).
p1870_q(g(X,X),c).
p1870_q(f(a),Y) :- fail.
p1870(C,-7r5) :- ((call(;, p1870_q(C,_), true) *-> (atomic(A) ; !, !) ; (C = [g(A,[]),A,c], C is max((A div 100),3))) -> \+ ((C = g(f(C),C) ; !, compare(A, C, f(B))))).
sodp_prog(1870, random, [X,Y], p1870(X,Y), [p1870_q/2,p1870/2]).

:- set_prolog_flag(optimise, true).
p1871_q(123456789012345678901234567890,"ab").
p1871_q(b,f(f(c))).
p1871(A,-9223372036854775808) :- (true -> p1871_q(B,C) ; A = h(C,A,f)).
sodp_prog(1871, random, [X,Y], p1871(X,Y), [p1871_q/2,p1871/2]).

:- set_prolog_flag(optimise, false).
p1872_q([x],123456789012345678901234567890) :- true.
p1872_q(g(a,b),g(a,b)).
p1872_q(1,"ab") :- !.
p1872_q(1.0,a).
p1872(C,17) :- C = g("",[[B,C|C]|A]), (p1872_q(_,B) ; true).
p1872(C,[[B,-0.0|A]]) :- (true, var(C)).
p1872([],A) :- (C \== g(C,g(-0.0,123456789012345678901234567890)), var(B)).
sodp_prog(1872, random, [X,Y], p1872(X,Y), [p1872_q/2,p1872/2]).

:- set_prolog_flag(optimise, true).
p1873(A,B,C) :- catch((( nb_setval(p1873_k2, f(A)), fail ; true ), ( b_setval(p1873_k2, f(B)), fail ; true ), ( b_setval(p1873_k2, f(C)), fail ; true ), nb_setval(p1873_k, f(A))), error(E,_), C = e(E)).
p1873(x,y,z).
sodp_prog(1873, global, [A,B,C], p1873(A,B,C), [p1873/3]).

:- set_prolog_flag(optimise, true).
p1874_q([x],1).
p1874_q(c,2).
p1874(h(f(A),h(c,-0.0,f),C),C) :- A = -1, (-5 < (C * 2) ; p1874_q(A,_)).
p1874(C,A) :- B = f([g(17,_),h(a,-1,A),17]), (catch(((!, compare(C, A, -1))), ball(E), ((B = [g(A,B),f(C),h(C,C,_)] ; C is (C mod 0)))), ((p1874_q(f(a),C), A \= "ab") ; (C is A, fail))).
sodp_prog(1874, random, [X,Y], p1874(X,Y), [p1874_q/2,p1874/2]).

:- set_prolog_flag(optimise, false).
p1875_e(a,a,3).
p1875_e(a,c,5).
p1875_e(c,a,4).
:- table p1875_t/2.
p1875_t(X,Y) :- p1875_e(X,Y,_).
p1875_t(X,Y) :- p1875_t(X,Z), p1875_t(Z,Y).
p1875(L) :- findall(X-Y, (p1875_t(X,Y)), L0), sort(L0, L).
p1875_c(X,Y) :- p1875_t(a,a).
sodp_prog(1875, tabled, [L,M], (p1875(L), findall(X-Y, p1875_c(X,Y), M0), sort(M0,M)), [p1875_e/3,p1875/1]).

:- set_prolog_flag(optimise, false).
p1876(0,A,B,R) :- R is (2.5 ** 10).
p1876(1,A,B,R) :- ( R is ((B // (1 * 1.5)) /\ ((A /\ 3) rem A)) -> true ; R = no ).
p1876(2,A,B,R) :- (inf // 7) =< (A ** -1), R is -5.
p1876(3,A,B,R) :- ( R is ((1 ** 10) /\ B) -> true ; R = no ).
sodp_prog(1876, arith, [N,R], p1876(N,a,2,R), [p1876/4]).

:- set_prolog_flag(optimise, true).
p1877_q(1.0,g(a,b)).
p1877_q(b,b) :- fail.
p1877(a,_,R), X == a => throw(ball(X)).
p1877(a,K,R), X > 0 => R = X.
p1877(b,a,R) => R = H-T.
sodp_prog(1877, ssu, [a,K,R,Z,W], p1877(a,K,R), [p1877_q/2,p1877/3]).

:- set_prolog_flag(optimise, false).
p1878_q(1r3,2).
p1878_q([],a).
p1878_q(123456789012345678901234567890,1r3).
p1878_q(1,[]).
p1878_q(g(X,X),f(f(c))).
p1878_q(_,[]).
p1878(1r3,g(a,X),0).
p1878([a],1r3,1).
p1878([H|T],1r3,2).
sodp_prog(1878, index, [K,V,I,Z], p1878(K,"ab",I), [p1878_q/2,p1878/3]).

:- set_prolog_flag(optimise, false).
p1879_e(a,a,4).
p1879_e(a,b,1).
p1879_e(b,b,3).
:- table p1879_t/1, p1879_u/1.
p1879_t(X) :- p1879_e(X,Y,_), tnot(p1879_t(Y)).
p1879_u(a) :- tnot(p1879_u(b)).
p1879_u(b) :- tnot(p1879_u(a)).
p1879_u(c) :- fail.
p1879(X,T) :- member(X,[a,b,c,d]), call_delays(p1879_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1879, tabled, [X,T], p1879(X,T), [p1879_e/3,p1879/2]).

:- set_prolog_flag(optimise, false).
p1880_q([],c).
p1880_q(2,f(a)).
p1880_q([],g(a,b)).
p1880_q(f(a),1.0).
p1880(B,h('A b',g(17,"ab"),f(A))) :- \+ (call(->, p1880_q(B,_), true)).
p1880(A,B) :- A = B, \+ (call(->, p1880_q(B,_), true)).
p1880(0,B) :- ((compare(C, B, 1.0), A = C) ; findall(B, (p1880_q(a,C)), C)).
sodp_prog(1880, random, [X,Y], p1880(X,Y), [p1880_q/2,p1880/2]).

:- set_prolog_flag(optimise, true).
p1881_q(123456789012345678901234567890,_).
p1881_q(f(a),f(b)).
p1881(f(a),A) :- (! *-> p1881_q(1,C) ; p1881_q(B,B)).
sodp_prog(1881, random, [X,Y], p1881(X,Y), [p1881_q/2,p1881/2]).

:- set_prolog_flag(optimise, true).
p1882_q("ab",Y).
p1882_q(X,2) :- var(X).
p1882_q(g(a,b),"ab").
p1882_q(c,f(b)).
p1882_q(f(f(c)),123456789012345678901234567890).
p1882(f(X),1r3,0).
p1882(b,X,1).
sodp_prog(1882, index, [K,V,I,Z], p1882(K,V,I), [p1882_q/2,p1882/3]).

:- set_prolog_flag(optimise, false).
p1883_q([X|_],c) :- nonvar(X).
p1883_q(f(X),1).
p1883_q(f(a),_) :- fail.
p1883(f([A]),C) :- A = h(f([_,1.5|A]),f(f(A)),g(a,g(C,"ab"))), (findall(A, ((B = g(123456789012345678901234567890,h(C,_,2)), atomic(B))), L) -> (p1883_q(C,C) *-> (B = "", !) ; throw(oops)) ; ((A = f ; !, true) -> (p1883_q(f(a),_) ; number(B)) ; findall(B, (compare(A, B, f(_))), A))).
p1883(f(_),C) :- call((p1883_q(B,_), !)).
p1883([g(A,2),g(A,B)],B) :- B = g(g(g(c,A),g("ab",B)),[]), forall(p1883_q(C,_), (\+ (ignore((!))))).
sodp_prog(1883, random, [X,Y], p1883(X,Y), [p1883_q/2,p1883/2]).

:- set_prolog_flag(optimise, true).
p1884_q(f(X),c).
p1884_q([x],1.0).
p1884_q(f(b),2).
p1884_t(A,B) :- call((A, B)).
p1884_t(A,B) :- A = 1, arg(x, A, B).
p1884(X,Y,E,C,L,Z) :- catch(\+ p1884_t(X,Y), E, true).
sodp_prog(1884, exc, [X,Y,E,C,L,Z], p1884(X,Y,E,C,L,Z), [p1884_q/2,p1884/6,p1884_t/2]).

:- set_prolog_flag(optimise, true).
p1885_q(X,f(a)) :- nonvar(X).
p1885_q(_,b).
p1885(B,B) :- C = f([A,B|B]), forall(p1885_q(A,A), (forall(p1885_q(C,C), ((B = f(h(B,C,B)) *-> B = A ; p1885_q(C,_)))))).
sodp_prog(1885, random, [X,Y], p1885(X,Y), [p1885_q/2,p1885/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p1886_d/1.
p1886_d(0).
p1886_d(1).
p1886_d(2).
p1886_d(3).
p1886(L,M) :- findall(X, (p1886_d(X), assertz((p1886_d(7) :- true)), retractall(p1886_d(_))), L), findall(Y, p1886_d(Y), M).
sodp_prog(1886, luv, [L,M], p1886(L,M), [p1886/2]).

:- set_prolog_flag(optimise, false).
p1887_q(g(X,X),f(a)).
p1887_q(2,f(b)).
p1887_q(g(X,X),a) :- true.
p1887("",g([B,B|B],g(B,A))) :- findall(C, (call(((B = [17,g(B,b),[]|B] ; A = h(1,h(1.5,1,"ab"),B))))), L).
p1887([],B) :- p1887_q(A,_).
sodp_prog(1887, random, [X,Y], p1887(X,Y), [p1887_q/2,p1887/2]).

:- set_prolog_flag(optimise, false).
p1888(0,A,B,R) :- min((-5 ** 0),B) =:= (B div B), R is 7.
p1888(1,A,B,R) :- R is gcd((succ_x(1) mod (B ** 2)),-5), R == R, T is R.
p1888(2,A,B,R) :- catch(R is (2 rem ((B - 100) >> gcd(7,B))), error(E,C), R = caught(E,C)).
p1888(3,A,B,R) :- R is 2.5.
sodp_prog(1888, arith, [N,R], p1888(N,1,5,R), [p1888/4]).

:- set_prolog_flag(optimise, false).
p1889_q(f(X),123456789012345678901234567890).
p1889_q(f(X),a) :- nonvar(X).
p1889(f([C,C,1.5]),f(h(f,123456789012345678901234567890,""))) :- p1889_q(C,C).
p1889(C,h(g(-9223372036854775808,-7r5),f(B),h(_,C,1.0))) :- C = [f(C),[g(-7r5,[])|B]], (throw(oops), findall(B, ((p1889_q(C,_) ; !, (C mod 2) =\= (C ^ 10))), L)).
p1889(g(A,f(C)),C) :- ((compare(A, B, h(A,B,'A b')) ; !, var(C)) ; (! ; !)).
sodp_prog(1889, random, [X,Y], p1889(X,Y), [p1889_q/2,p1889/2]).

:- set_prolog_flag(optimise, true).
p1890_q(X,Y) :- nonvar(X).
p1890_q(1.0,[]).
p1890_q([],123456789012345678901234567890) :- fail.
p1890(f(X),1.0,0).
p1890([],g(X,b),1).
p1890(g(X,b),[a],2) :- true.
sodp_prog(1890, index, [K,V,I,Z], p1890(K,a,I), [p1890_q/2,p1890/3]).

:- set_prolog_flag(optimise, false).
p1891_q([X|_],f(a)).
p1891_q(1r3,123456789012345678901234567890) :- !.
p1891_q(X,f(a)) :- nonvar(X).
p1891(B,-9223372036854775808) :- ((B = 1.5 -> A is (2 ^ 3)), (C = [C], 3 < B)).
p1891(g(C,f(a)),C) :- p1891_q(A,A).
p1891([1.0],B) :- (p1891_q(f(a),B), !).
sodp_prog(1891, random, [X,Y], p1891(X,Y), [p1891_q/2,p1891/2]).

:- set_prolog_flag(optimise, true).
p1892_q(g(X,X),2).
p1892_q(1,b) :- !.
p1892(A,A) :- A = [B,f([-0.0,A,B]),1r3], (\+ (!) ; call((true))).
sodp_prog(1892, random, [X,Y], p1892(X,Y), [p1892_q/2,p1892/2]).

:- set_prolog_flag(optimise, false).
p1893_q(g(X,X),f(f(c))).
p1893_q(f(a),1).
p1893_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, p1893_q(a,X), true), throw(after).
p1893_i(last,_,_,_,_).
p1893(X,S,C,Ex,Z,L,B) :- catch(once(p1893_i(X,S,C,Ex,Z)), B, true).
sodp_prog(1893, cleanup, [X,S,C,Ex,Z,L,B], p1893(X,S,C,Ex,Z,L,B), [p1893_q/2,p1893/7,p1893_i/5]).

:- set_prolog_flag(optimise, true).
p1894_q(a,f(b)).
p1894_q([X|_],f(a)).
p1894_q([X|_],f(a)).
p1894([[B,A,f]|A],B) :- p1894_q(B,B).
p1894(C,C) :- C = A, (\+ ((A is 1, !)) -> catch(((rational(C) -> C is (2.5 ^ 3) ; true)), error(E,_), ((A = g("",f(1r3)), B = C))) ; p1894_q(A,A)).
sodp_prog(1894, random, [X,Y], p1894(X,Y), [p1894_q/2,p1894/2]).

:- set_prolog_flag(optimise, true).
p1895(0,A,B,R) :- R is (sign(gcd(B,3)) /\ ((A ** 1) - gcd(2,2))).
p1895(1,A,B,R) :- (B div -5) =:= 2.5, R is A.
p1895(2,A,B,R) :- C = A, D is C + 1, R is gcd(sqrt((2 div A)),((3 / 2) + pi)), R2 = D.
p1895(3,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
sodp_prog(1895, arith, [N,R], p1895(N,1r3,0,R), [p1895/4]).

:- set_prolog_flag(optimise, true).
p1896_e(a,a,2).
p1896_e(b,a,3).
:- table p1896_t/2 as subsumptive.
p1896_t(X,Y) :- p1896_e(X,Y,_).
p1896_t(X,Y) :- p1896_e(X,Z,_), p1896_t(Z,Y).
p1896(L,M) :- findall(x, p1896_t(a,_), L), findall(Y, p1896_t(a,Y), M0), sort(M0, M).
sodp_prog(1896, tabled, [L,M], p1896(L,M), [p1896_e/3,p1896/2]).

:- set_prolog_flag(optimise, false).
p1897_q(c,f(a)) :- fail.
p1897_q("ab",_).
p1897_q(f(a),b).
p1897_t(A,B) :- throw(_).
p1897_t(A,B) :- true, functor(A, B, 3).
p1897(X,Y,E,C,L,Z) :- catch(\+ p1897_t(X,Y), E, true).
sodp_prog(1897, exc, [X,Y,E,C,L,Z], p1897(X,Y,E,C,L,Z), [p1897_q/2,p1897/6,p1897_t/2]).

:- set_prolog_flag(optimise, false).
p1898(0,A,B,R) :- R is 3.
p1898(1,A,B,R) :- R is gcd(max((A * A),(1r3 >> 7)),1), R == R, T is R.
p1898(2,A,B,R) :- truncate((A rem 3)) > 2.5, R is (0 div ((B // 100) /\ 2)).
p1898(3,A,B,R) :- A =< ((-5 << 10) >> abs(A)), R is A.
sodp_prog(1898, arith, [N,R], p1898(N,a,-1,R), [p1898/4]).

:- set_prolog_flag(optimise, true).
p1899_q(c,"ab").
p1899_q(X,123456789012345678901234567890) :- var(X).
p1899_q(2,[x]) :- true.
p1899_t(A,B) :- call((A, B)).
p1899_t(A,B) :- p1899_q(A,B), length(A, a).
p1899(X,Y,E,C,L,Z) :- catch(findall(X-Y, p1899_t(X,Y), L), E, true).
sodp_prog(1899, exc, [X,Y,E,C,L,Z], p1899(X,Y,E,C,L,Z), [p1899_q/2,p1899/6,p1899_t/2]).

:- set_prolog_flag(optimise, false).
p1900(0,A,B,R) :- catch(R is a, error(E,C), R = caught(E,C)).
p1900(1,A,B,R) :- ((-5 /\ 0) div 2.5) =< (2.5 ** -1), R is (2 / 7).
p1900(2,A,B,R) :- catch(R is (\(B) >> ((2.5 << -1) ^ 1)), error(E,C), R = caught(E,C)).
sodp_prog(1900, arith, [N,R], p1900(N,_,0,R), [p1900/4]).

:- set_prolog_flag(optimise, true).
p1901(A,B,C) :- catch((( b_setval(p1901_k, f(A)), fail ; true ), ( nb_setval(p1901_k2, f(B)), fail ; true ), ( b_setval(p1901_k2, f(C)), fail ; true ), b_getval(p1901_k2, A)), error(E,_), C = e(E)).
p1901(x,y,z).
sodp_prog(1901, global, [A,B,C], p1901(A,B,C), [p1901/3]).

:- set_prolog_flag(optimise, true).
p1902_e(a,c,3).
p1902_e(b,b,4).
p1902_e(b,c,5).
p1902_e(c,c,3).
:- table p1902_t/2 as subsumptive.
p1902_t(X,Y) :- p1902_e(X,Y,_).
p1902_t(X,Y) :- p1902_e(X,Z,_), p1902_t(Z,Y).
p1902(L,M) :- findall(x, p1902_t(a,_), L), findall(Y, p1902_t(b,Y), M0), sort(M0, M).
sodp_prog(1902, tabled, [L,M], p1902(L,M), [p1902_e/3,p1902/2]).

:- set_prolog_flag(optimise, false).
p1903_q(1,f(a)).
p1903_q(1r3,f(a)).
p1903_q(2,f(b)).
p1903(B,B) :- C = g([f(_),[C,C,B]],[[B,1r3,B]]), (true ; !).
p1903(C,B) :- catch(((p1903_q(a,_), compare(C, B, f(A)))), error(E,_), (findall(B, (fail), C))).
p1903(B,[c]) :- (p1903_q(B,_) -> (p1903_q(1,_), p1903_q(C,_)) ; \+ (C @> f(C))).
sodp_prog(1903, random, [X,Y], p1903(X,Y), [p1903_q/2,p1903/2]).

:- set_prolog_flag(optimise, false).
p1904(A,B,C) :- catch((nb_setval(p1904_k2, A), ( nb_setval(p1904_k, f(B)), fail ; true ), nb_current(p1904_k, C), nb_setval(p1904_k2, f([]))), error(E,_), C = e(E)).
p1904(x,y,z).
sodp_prog(1904, global, [A,B,C], p1904(A,B,C), [p1904/3]).

:- set_prolog_flag(optimise, false).
p1905_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1905_w(_) :- true.
p1905_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p1905_h(K, O) ; Out = [B|O], p1905_h(K, O) ).
p1905(O,Os,E,B) :- p1905_h(p1905_w([1,2,3]), O).
sodp_prog(1905, shift, [O,Os,E,B], p1905(O,Os,E,B), [p1905/4,p1905_w/1,p1905_h/2]).

:- set_prolog_flag(optimise, false).
p1906(X,Y,123456789012345678901234567890) :- ground(A), A = g(1.0,f(-7r5)), Y = h([A,B,C],[A|B],g(A,A)), Y = f([-9223372036854775808,C,a|C]).
p1906(X,Y,B) :- compare(A, C, B), A = f(f(17)).
p1906(X,Y,C) :- A = f([a,0,A]), atomic(A), A = 17.
sodp_prog(1906, head, [X,f(h(2,_,-9223372036854775808)),Z,U,W], p1906(X,f(h(2,_,-9223372036854775808)),Z), [p1906/3]).

:- set_prolog_flag(optimise, true).
p1907_q(123456789012345678901234567890,b).
p1907_q(2,"ab").
p1907_q(123456789012345678901234567890,a).
p1907_q(X,2) :- var(X).
p1907(B,h(g(B,""),-1,-1)) :- p1907_q(C,C).
p1907(B,C) :- findall(C, (((B \== f(1.0), A @< f), (p1907_q(_,A) *-> B = f(g(1r3,-7r5)) ; !))), B).
p1907(A,A) :- (p1907_q(C,A), throw(oops)).
sodp_prog(1907, random, [X,Y], p1907(X,Y), [p1907_q/2,p1907/2]).

:- set_prolog_flag(optimise, false).
p1908_q(1.0,f(b)).
p1908_q(a,2) :- !.
p1908(B,f(C)) :- (p1908_q(_,_), C is ((0 ^ 0) ^ 2)).
p1908(-0.0,f(1)) :- call(->, p1908_q(A,_), true).
p1908(A,g(h(c,b,C),C)) :- A = h(g(17,C),h(h(B,[],B),f(A),h(B,-0.0,C)),B), call((B = g(g(1r3,-7r5),g(A,1r3)))).
sodp_prog(1908, random, [X,Y], p1908(X,Y), [p1908_q/2,p1908/2]).

:- set_prolog_flag(optimise, false).
p1909(0,A,B,R) :- catch(R is (((1r3 ** -1) * max(max_tagged_integer,[1])) >> 3), error(E,C), R = caught(E,C)).
p1909(1,A,B,R) :- C = abs(7), D is C + 1, R is A, R2 = D.
p1909(2,A,B,R) :- R is (((A * 3) >> (A xor 0)) ** 3).
sodp_prog(1909, arith, [N,R], p1909(N,1r3,0,R), [p1909/4]).

:- set_prolog_flag(optimise, true).
p1910_q(b,1.0).
p1910_q(2,c).
p1910(f(X),K,R), X > 0 => !, R = c.
p1910(g(X,Y),a,R), p1910_q(X,_) => p1910_q(X,R).
p1910(f(a),Z,R) => true.
sodp_prog(1910, ssu, [g(1,2),K,R,Z,W], p1910(g(1,2),K,R), [p1910_q/2,p1910/3]).

:- set_prolog_flag(optimise, true).
p1911(X,Y,B) :- B =< B, Y = f(1.5).
p1911(X,Y,C) :- A = g(A,f(B)), A = f(A).
sodp_prog(1911, head, [X,"",Z,U,W], p1911(X,"",Z), [p1911/3]).

:- set_prolog_flag(optimise, false).
p1912_q(a,f(f(c))) :- !.
p1912_q(X,[]) :- var(X).
p1912_q(g(a,b),1.0).
p1912(C,[1.5,f(1r3)]) :- p1912_q(C,A).
p1912(B,A) :- (true ; p1912_q(C,B)).
p1912(g([C,-9223372036854775808],1r3),A) :- (A \== B ; true).
sodp_prog(1912, random, [X,Y], p1912(X,Y), [p1912_q/2,p1912/2]).

:- set_prolog_flag(optimise, true).
p1913_q(a,f(f(c))).
p1913_q(X,f(f(c))) :- var(X).
p1913_q(_,123456789012345678901234567890) :- !.
p1913_q(f(b),[x]) :- true.
p1913(C,C) :- ((throw(oops), (p1913_q(f(a),_), 0 =:= (0 >> A))) ; (findall(B, (compare(A, B, h(1.0,f,0))), C), (B is 2.5 *-> true ; p1913_q(_,C)))).
p1913(C,-9223372036854775808) :- findall(C, (p1913_q(B,A)), A).
p1913(B,A) :- (findall(A, ((C = [g(A,B)] ; !, p1913_q(1,_))), B) -> (\+ (true), (compare(B, B, [A]) ; ground(B))) ; catch(((B = [f("ab"),[17,A]] -> p1913_q(A,C) ; true)), _, (p1913_q(B,C)))).
sodp_prog(1913, random, [X,Y], p1913(X,Y), [p1913_q/2,p1913/2]).

:- set_prolog_flag(optimise, false).
p1914_q([x],Y).
p1914_q(b,Y).
p1914(f(X),_,R), X == a => true.
p1914(1,K,R), X = Y => throw(ball(X)).
p1914(b,_,R) => p1914_q(X,R).
sodp_prog(1914, ssu, [f(Z),K,R,Z,W], p1914(f(Z),K,R), [p1914_q/2,p1914/3]).

:- set_prolog_flag(optimise, true).
p1915_q(_,f(b)).
p1915_q(b,1r3).
p1915(B,B) :- C = h(g(g([],B),_),f(g(A,"")),[g(_,123456789012345678901234567890)|C]), (p1915_q(B,C) -> p1915_q(C,B)).
p1915(C,A) :- \+ (p1915_q(C,A)).
p1915(C,h([1.0,123456789012345678901234567890|C],a,h(A,c,A))) :- (catch((p1915_q(A,A)), E, (p1915_q(B,C))), catch((B = f(B)), error(E,_), (fail))).
sodp_prog(1915, random, [X,Y], p1915(X,Y), [p1915_q/2,p1915/2]).

:- set_prolog_flag(optimise, false).
p1916_q(f(X),"ab").
p1916_q(2,f(f(c))).
p1916_q(1r3,c).
p1916_q([],"ab").
p1916(g(-1,[A]),A) :- findall(B, ((call((p1916_q(a,C))), (! *-> p1916_q(A,B) ; p1916_q(_,C)))), C).
sodp_prog(1916, random, [X,Y], p1916(X,Y), [p1916_q/2,p1916/2]).

:- set_prolog_flag(optimise, true).
p1917_e(a,a,4).
p1917_e(a,b,3).
p1917_e(b,b,1).
p1917_e(c,b,2).
:- table p1917_t/2.
p1917_t(X,X) :- p1917_e(X,_,_).
p1917_t(X,Y) :- p1917_t(X,Z), p1917_e(Z,Y,_).
p1917(L) :- findall(X-Y, (p1917_t(X,Y)), L0), sort(L0, L).
p1917_c(X,Y) :- p1917_t(X,Y).
sodp_prog(1917, tabled, [L,M], (p1917(L), findall(X-Y, p1917_c(X,Y), M0), sort(M0,M)), [p1917_e/3,p1917/1]).

:- set_prolog_flag(optimise, false).
p1918_e(a,a,1).
p1918_e(a,b,5).
p1918_e(b,b,3).
:- table p1918_t/2 as subsumptive.
p1918_t(X,Y) :- p1918_e(X,Y,_).
p1918_t(X,Y) :- p1918_e(X,Z,_), p1918_t(Z,Y).
p1918(L,M) :- findall(x, p1918_t(a,_), L), findall(Y, p1918_t(b,Y), M0), sort(M0, M).
sodp_prog(1918, tabled, [L,M], p1918(L,M), [p1918_e/3,p1918/2]).

:- set_prolog_flag(optimise, false).
p1919(0,A,B,R) :- C = max(A,B), D is C + 1, R is (((-5 / 2) // succ_x(1r3)) >> 1), R2 = D.
p1919(1,A,B,R) :- C = 2, D is C + 1, R is \(((100 - random_float_x) ** 0)), R2 = D.
sodp_prog(1919, arith, [N,R], p1919(N,2.5,-1,R), [p1919/4]).

:- set_prolog_flag(optimise, true).
p1920_q(1r3,_).
p1920_q([X|_],[x]) :- var(X).
p1920_q(2,2).
p1920([[B],["ab",A,123456789012345678901234567890]],f(g(B,1.5))) :- B = g(1.0,h('A b',[A,C,B],A)), (catch(((A = f(2), true)), ball(E), ((p1920_q(_,C), C is (A ** 3)))) -> (call((fail ; !, p1920_q(B,B))), (p1920_q(C,_), B = f(-9223372036854775808))) ; throw(ball(A))).
sodp_prog(1920, random, [X,Y], p1920(X,Y), [p1920_q/2,p1920/2]).

:- set_prolog_flag(optimise, true).
p1921_q(1.0,Y).
p1921_q(f(X),[x]) :- var(X).
p1921(C,B) :- A = [f(f(A))], ((B is 2 -> p1921_q(A,B)), call(',', p1921_q(A,_), !)).
sodp_prog(1921, random, [X,Y], p1921(X,Y), [p1921_q/2,p1921/2]).

:- set_prolog_flag(optimise, false).
p1922_q(f(f(c)),f(b)).
p1922_q(2,1r3).
p1922([H|T],Z,R), X == a => R = X.
p1922(f(X),Z,R) => R = X.
p1922(_,_,R), X \== Y => R = H-T.
sodp_prog(1922, ssu, [g(1,2),K,R,Z,W], p1922(g(1,2),K,R), [p1922_q/2,p1922/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p1923_d/1.
p1923_d(0).
p1923_d(1).
p1923_w(0) :- !.
p1923_w(N) :- ( p1923_d(_), retract(p1923_d(1)), fail ; true ), M is N - 1, p1923_w(M).
p1923(L,M) :- p1923_w(2), findall(Y, p1923_d(Y), L), M = x.
sodp_prog(1923, luv, [L,M], p1923(L,M), [p1923/2]).

:- set_prolog_flag(optimise, true).
p1924_q(c,f(f(c))).
p1924_q(f(a),b).
p1924_q(2,1r3).
p1924_q(g(X,X),f(a)).
p1924(B,B) :- A = f(f(1.5)), (p1924_q(C,B), throw(B)).
p1924(A,h(g(-1,_),f(-0.0),C)) :- B = f(f(C)), ((p1924_q(1,B) ; p1924_q(C,_)), (p1924_q(1,_) -> A = B ; p1924_q(C,A))).
sodp_prog(1924, random, [X,Y], p1924(X,Y), [p1924_q/2,p1924/2]).

:- set_prolog_flag(optimise, true).
p1925_q(b,c).
p1925_q(_,g(a,b)).
p1925_q(c,123456789012345678901234567890).
p1925_q(1r3,Y) :- fail.
p1925(h(f(1.5),-7r5,["",A,_|A]),1) :- call((p1925_q(A,C))).
sodp_prog(1925, random, [X,Y], p1925(X,Y), [p1925_q/2,p1925/2]).

:- set_prolog_flag(optimise, false).
p1926_q("ab","ab").
p1926_q(f(b),f(f(c))).
p1926_q(c,1r3).
p1926(A,B) :- ((findall(B, (B = g(f(C),C)), A) -> (B @< f(B) -> ! ; p1926_q(B,_))), (p1926_q(B,_), p1926_q(C,B))).
p1926([2,C,g(C,-7r5)],f(f(C))) :- A = f(f(h(B,C,C))), (throw(ball(_)) ; !, ((A = g(f(A),f(-0.0)) -> var(A)), \+ (p1926_q(B,B)))).
sodp_prog(1926, random, [X,Y], p1926(X,Y), [p1926_q/2,p1926/2]).

:- set_prolog_flag(optimise, false).
p1927_q(g(X,X),a).
p1927_q("ab",[x]).
p1927(B,B) :- findall(B, (((true, p1927_q(1,_)), (p1927_q(1,C) ; !, B = [h(b,a,B),[1.5,B,B|C],C]))), C).
p1927(C,a) :- p1927_q(C,B).
p1927(B,B) :- ((p1927_q(A,C), C = A), call((fail ; !, p1927_q(C,A)))).
sodp_prog(1927, random, [X,Y], p1927(X,Y), [p1927_q/2,p1927/2]).

:- set_prolog_flag(optimise, true).
p1928_q(g(X,X),b).
p1928_q(2,1r3).
p1928_q(X,1) :- nonvar(X).
p1928_q(X,_) :- var(X).
p1928(h(C,_,1.5),h(C,C,1r3)) :- (\+ ((B = [g(c,B),A|B] -> A is (7 ** 0) ; fail)) ; !, (findall(A, (A = 17), C), throw(ball(_)))).
sodp_prog(1928, random, [X,Y], p1928(X,Y), [p1928_q/2,p1928/2]).

:- set_prolog_flag(optimise, true).
p1929_q(1,[x]) :- fail.
p1929_q(1r3,f(f(c))).
p1929(f(X),Z,R), integer(X) => p1929_q(X,R).
p1929([H|T],Z,R), p1929_q(X,_) => (R = 1 ; R = 2).
sodp_prog(1929, ssu, [g(1,1),K,R,Z,W], p1929(g(1,1),K,R), [p1929_q/2,p1929/3]).

:- set_prolog_flag(optimise, true).
p1930_e(a,a,5).
p1930_e(a,b,3).
p1930_e(b,a,2).
p1930_e(b,b,5).
:- table p1930_t(+,+,-).
p1930_t(X,Y,D) :- p1930_e(X,Y,D).
p1930_t(X,Y,D) :- p1930_t(X,Z,D1), p1930_e(Z,Y,D2), D is D1+D2.
p1930(L) :- findall(X-Y-D, p1930_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1930, tabled, [L], p1930(L), [p1930_e/3,p1930/1]).

:- set_prolog_flag(optimise, true).
p1931(0,A,B,R) :- R is (max_tagged_integer + pi).
p1931(1,A,B,R) :- R is 0.
p1931(2,A,B,R) :- C = (3 ^ 10), D is C + 1, R is 100, R2 = D.
sodp_prog(1931, arith, [N,R], p1931(N,_,5,R), [p1931/4]).

:- set_prolog_flag(optimise, true).
:- dynamic p1932_d/1.
p1932_d(0).
p1932(L,M) :- findall(X, (p1932_d(X), retract(p1932_d(1)), ignore(retract(p1932_d(3)))), L), findall(Y, p1932_d(Y), M).
sodp_prog(1932, luv, [L,M], p1932(L,M), [p1932/2]).

:- set_prolog_flag(optimise, false).
p1933_q(f(a),[]) :- true.
p1933_q(1.0,"ab") :- true.
p1933_q(f(a),Y).
p1933_q(g(a,b),1r3) :- true.
p1933(A,A) :- B = h(-0.0,f(B),C), (call((fail ; !, p1933_q(C,A))), \+ (findall(A, (p1933_q(a,B)), C))).
p1933(A,g(17,f(A))) :- B = 0, throw(oops).
p1933(B,17) :- (!, p1933_q(1,C)).
sodp_prog(1933, random, [X,Y], p1933(X,Y), [p1933_q/2,p1933/2]).

:- set_prolog_flag(optimise, false).
p1934_e(a,c,1).
p1934_e(b,c,1).
p1934_e(d,a,1).
:- table p1934_t/2.
p1934_t(X,X) :- p1934_e(X,_,_).
p1934_t(X,Y) :- p1934_e(X,Z,_), p1934_t(Z,Y).
p1934(L) :- findall(X-Y, (p1934_t(X,Y)), L0), sort(L0, L).
p1934_c(X,Y) :- p1934_t(a,a).
sodp_prog(1934, tabled, [L,M], (p1934(L), findall(X-Y, p1934_c(X,Y), M0), sort(M0,M)), [p1934_e/3,p1934/1]).

:- set_prolog_flag(optimise, false).
p1935(A,B,C) :- catch((b_getval(p1935_k, A), ( b_setval(p1935_k2, f(B)), fail ; true ), nb_getval(p1935_k, C)), error(E,_), C = e(E)).
p1935(x,y,z).
sodp_prog(1935, global, [A,B,C], p1935(A,B,C), [p1935/3]).

:- set_prolog_flag(optimise, false).
p1936_e(b,a,3).
p1936_e(c,a,5).
p1936_e(c,b,1).
p1936_e(c,c,5).
:- table p1936_t/2 as subsumptive.
p1936_t(X,Y) :- p1936_e(X,Y,_).
p1936_t(X,Y) :- p1936_e(X,Z,_), p1936_t(Z,Y).
p1936(L,M) :- findall(x, p1936_t(_,_), L), findall(Y, p1936_t(Y,Y), M0), sort(M0, M).
sodp_prog(1936, tabled, [L,M], p1936(L,M), [p1936_e/3,p1936/2]).

:- set_prolog_flag(optimise, true).
p1937_q(g(X,X),2).
p1937_q([X|_],Y).
p1937_q([X|_],[]).
p1937_t(A,B) :- throw(_).
p1937_t(A,B) :- p1937_q(A,B), A = f(B), throw(A).
p1937(X,Y,E,C,L,Z) :- catch(\+ p1937_t(X,Y), E, true).
sodp_prog(1937, exc, [X,Y,E,C,L,Z], p1937(X,Y,E,C,L,Z), [p1937_q/2,p1937/6,p1937_t/2]).

:- set_prolog_flag(optimise, true).
p1938_e(a,d,5).
p1938_e(b,b,4).
:- table p1938_t(+,+,first).
p1938_t(X,Y,D) :- p1938_e(X,Y,D).
p1938_t(X,Y,D) :- p1938_t(X,Z,D1), p1938_e(Z,Y,D2), D is D1+D2.
p1938(L) :- findall(X-Y-D, p1938_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1938, tabled, [L], p1938(L), [p1938_e/3,p1938/1]).

:- set_prolog_flag(optimise, false).
p1939(X,Y,b) :- A = A.
p1939(X,Y,A) :- A = g(-7r5,g(a,C)), A = -7r5, B = f(C), X = f(f(C)).
p1939(X,Y,"ab") :- A = f(f(B)), !.
sodp_prog(1939, head, [[U|W],Y,Z,U,W], p1939([U|W],Y,Z), [p1939/3]).

:- set_prolog_flag(optimise, true).
p1940_q(X,1.0) :- var(X).
p1940_q(X,f(b)) :- nonvar(X).
p1940_q(f(X),b).
p1940_t(A,B) :- A is B + a.
p1940_t(A,B) :- B = x, undefined_p1940_x.
p1940(X,Y,E,C,L,Z) :- catch(catch(p1940_t(X,Y), E, throw(again(x))), again(Z), true).
sodp_prog(1940, exc, [X,Y,E,C,L,Z], p1940(X,Y,E,C,L,Z), [p1940_q/2,p1940/6,p1940_t/2]).

:- set_prolog_flag(optimise, true).
p1941_q(1r3,"ab").
p1941_q(f(X),1).
p1941_q(a,2).
p1941_q(f(a),g(a,b)).
p1941(B,B) :- call((C = 123456789012345678901234567890)).
p1941(g(-1,g(-0.0,A)),-7r5) :- (p1941_q(a,_), B = [g(B,A),1|A]).
p1941(A,C) :- (once(((!, A \= C))) -> ((p1941_q(B,_) -> p1941_q(C,_) ; 7 > (B ** 10)) -> ((2.5 /\ "a") > (B div A) -> p1941_q(C,B) ; p1941_q(_,A))) ; \+ (findall(C, (p1941_q(C,_)), C))).
sodp_prog(1941, random, [X,Y], p1941(X,Y), [p1941_q/2,p1941/2]).

:- set_prolog_flag(optimise, true).
p1942_q(f(X),1).
p1942_q([],Y).
p1942(_,K,R), ! => R = H-T.
p1942(g(X,Y),K,R), (X == a ; X == b) => R = f(X,Y).
p1942(X,Z,R), p1942_q(X,_) => R = yes.
sodp_prog(1942, ssu, [1,K,R,Z,W], p1942(1,K,R), [p1942_q/2,p1942/3]).

:- set_prolog_flag(optimise, true).
p1943_q(1,[]) :- !.
p1943_q([X|_],g(a,b)) :- var(X).
p1943_q(f(X),1.0).
p1943_t(A,B) :- number_codes(A, "3x").
p1943_t(A,B) :- p1943_q(A,B), A =.. B.
p1943(X,Y,E,C,L,Z) :- catch(\+ p1943_t(X,Y), E, true).
sodp_prog(1943, exc, [X,Y,E,C,L,Z], p1943(X,Y,E,C,L,Z), [p1943_q/2,p1943/6,p1943_t/2]).

:- set_prolog_flag(optimise, false).
p1944_q(1.0,1r3).
p1944_q(f(a),[]) :- true.
p1944(A,B) :- C = C, ((call((p1944_q(A,C))), once((compare(B, A, A)))), ((C = "ab" *-> p1944_q(f(a),_) ; B = -1) -> (! -> rational(B) ; compare(C, C, 1.5)) ; findall(C, ((A mod A) >= -5), L))).
p1944(a,C) :- findall(C, (p1944_q(a,C)), C).
p1944(g(a,2),A) :- ((A = h(C,g(C,A),f(B)) ; !, true) ; !, p1944_q(A,_)).
sodp_prog(1944, random, [X,Y], p1944(X,Y), [p1944_q/2,p1944/2]).

:- set_prolog_flag(optimise, false).
p1945_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1945_w(_) :- throw(end).
p1945_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p1945_h(K, O) ; Out = [B|O], p1945_h(K, O) ).
p1945(O,Os,E,B) :- (p1945_h(p1945_w([]), O), !).
sodp_prog(1945, shift, [O,Os,E,B], p1945(O,Os,E,B), [p1945/4,p1945_w/1,p1945_h/2]).

:- set_prolog_flag(optimise, false).
p1946_q(b,g(a,b)).
p1946_q([x],[x]).
p1946(C,A) :- (call((call((C is 2)))) -> (p1946_q(A,_), (p1946_q(_,C) ; !, p1946_q(A,_)))).
sodp_prog(1946, random, [X,Y], p1946(X,Y), [p1946_q/2,p1946/2]).

:- set_prolog_flag(optimise, false).
p1947_q(1r3,2).
p1947_q(f(X),[x]) :- true.
p1947_q(X,f(a)) :- var(X).
p1947(A,B) :- (findall(C, (p1947_q(A,_)), A) ; (catch((A = 'A b'), E, (A @=< _)), catch(((7 // 2.5) < (2.5 /\ C)), E, (C = [1,f(B)])))).
p1947(g(f(A),B),A) :- call(;, p1947_q(A,_), true).
p1947(B,h(h(B,"",-9223372036854775808),-0.0,1r3)) :- (\+ (compare(C, C, [1.0,B,1.0|B])) -> p1947_q(C,C) ; (p1947_q(B,A) ; A = f(B))).
sodp_prog(1947, random, [X,Y], p1947(X,Y), [p1947_q/2,p1947/2]).

:- set_prolog_flag(optimise, true).
p1948_q(X,f(a)) :- nonvar(X).
p1948_q(_,b) :- true.
p1948_q(g(X,X),b).
p1948_q(f(b),_).
p1948(f("ab"),[f(-7r5)|B]) :- (call((call((fail ; !, p1948_q(A,A))))), (throw(oops) -> ((1.5 / A) >= (100 ** -1), p1948_q(_,_)))).
sodp_prog(1948, random, [X,Y], p1948(X,Y), [p1948_q/2,p1948/2]).

:- set_prolog_flag(optimise, true).
p1949(X,Y,h(g(f(A),1),g(C,f(A)),f(f(2)))) :- Y = C.
p1949(X,Y,[]) :- is_list(C), X = f(g(B,0)), A = f(C), X = f(g(B,C)).
sodp_prog(1949, head, [[U|W],g(U,W),Z,U,W], p1949([U|W],g(U,W),Z), [p1949/3]).

:- set_prolog_flag(optimise, true).
p1950_q(1,Y).
p1950_q([X|_],1).
p1950(f(a),Z,R), p1950_q(X,_) => true.
p1950(a,_,R), X > 0 => !, R = c.
sodp_prog(1950, ssu, [g(Z,W),K,R,Z,W], p1950(g(Z,W),K,R), [p1950_q/2,p1950/3]).

:- set_prolog_flag(optimise, true).
p1951_e(b,d,2).
p1951_e(c,b,3).
p1951_e(c,c,5).
p1951_e(d,a,1).
:- table p1951_t/1, p1951_u/1.
p1951_t(X) :- p1951_e(X,Y,_), tnot(p1951_t(Y)).
p1951_u(a) :- tnot(p1951_u(b)).
p1951_u(b) :- tnot(p1951_u(a)).
p1951_u(c) :- fail.
p1951(X,T) :- member(X,[a,b,c,d]), call_delays(p1951_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1951, tabled, [X,T], p1951(X,T), [p1951_e/3,p1951/2]).

:- set_prolog_flag(optimise, true).
p1952_q(1.0,[x]).
p1952_q(X,[x]) :- nonvar(X).
?=>((p1952(a,Z,R), p1952_q(X,_)), (fail)).
p1952([],a,R), ! => throw(ball(X)).
?=>((p1952(1.0,Z,R), nonvar(X)), (true)).
sodp_prog(1952, qssu, [7,K,R,Z,W], p1952(7,K,R), [p1952_q/2,p1952/3]).

:- set_prolog_flag(optimise, false).
p1953_q([x],[]).
p1953_q(1r3,1).
p1953_q(1.0,1).
p1953_q(f(f(c)),a).
p1953([1.0,-0.0],C) :- (catch((p1953_q(A,C)), ball(E), (p1953_q(B,B))) -> ((! ; p1953_q(f(a),C)) -> (p1953_q(f(a),B), A \= [""])) ; ((C \=@= h('A b',f(B),f(B)) *-> true ; fail), p1953_q(B,A))).
p1953(A,g(-0.0,f("ab"))) :- A = a, ((C is (9223372036854775807 /\ (-5 ^ -1)), p1953_q(_,A)), (p1953_q(a,A) ; p1953_q(B,C))).
p1953(A,B) :- (B = C, p1953_q(_,C)).
sodp_prog(1953, random, [X,Y], p1953(X,Y), [p1953_q/2,p1953/2]).

:- set_prolog_flag(optimise, false).
p1954_q(f(a),[x]).
p1954_q(1.0,1r3).
p1954_q(b,123456789012345678901234567890).
p1954(h(f(C),h(A,C,_),h(C,[],B)),A) :- (B \= g("",g(1r3,1.5)) *-> A \=@= A ; true).
p1954(1r3,B) :- call(',', p1954_q(B,_), !).
p1954(A,A) :- ((B \=@= A -> !) -> (G1 = (p1954_q(C,A), !), call(G1)) ; (B = B -> B == [] ; compare(C, C, B))).
sodp_prog(1954, random, [X,Y], p1954(X,Y), [p1954_q/2,p1954/2]).

:- set_prolog_flag(optimise, true).
p1955_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1955_w(_) :- true.
p1955_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p1955_h(K, O) ; Out = [B|O], p1955_h(K, O) ).
p1955(O,Os,E,B) :- findall(x, p1955_h(p1955_w([1,2,3]), O), Os).
sodp_prog(1955, shift, [O,Os,E,B], p1955(O,Os,E,B), [p1955/4,p1955_w/1,p1955_h/2]).

:- set_prolog_flag(optimise, false).
p1956_q("ab",c).
p1956_q(2,1.0) :- fail.
p1956(1,Z,R), X > 0 => true.
p1956(f(a),Z,R), ! => R = yes.
sodp_prog(1956, ssu, [f(a),K,R,Z,W], p1956(f(a),K,R), [p1956_q/2,p1956/3]).

:- set_prolog_flag(optimise, true).
p1957(0,A,B,R) :- 3 < 2.5, R is 1.
p1957(1,A,B,R) :- C = min(A,-5), D is C + 1, R is 0, R2 = D.
p1957(2,A,B,R) :- ( R is min(2,(sign(2.5) xor nan)) -> true ; R = no ).
sodp_prog(1957, arith, [N,R], p1957(N,_,0,R), [p1957/4]).

:- set_prolog_flag(optimise, false).
p1958_q([],2).
p1958_q(X,"ab") :- nonvar(X).
p1958_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), exit, Z = bound), X == 1.
p1958_i(last,_,_,_,_).
p1958(X,S,C,Ex,Z,L,B) :- catch((p1958_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(1958, cleanup, [X,S,C,Ex,Z,L,B], p1958(X,S,C,Ex,Z,L,B), [p1958_q/2,p1958/7,p1958_i/5]).

:- set_prolog_flag(optimise, true).
p1959_e(a,c,3).
p1959_e(a,d,1).
p1959_e(b,c,3).
p1959_e(c,b,4).
p1959_e(d,c,3).
:- table p1959_t/2 as subsumptive.
p1959_t(X,Y) :- p1959_e(X,Y,_).
p1959_t(X,Y) :- p1959_e(X,Z,_), p1959_t(Z,Y).
p1959(L,M) :- findall(x, p1959_t(_,b), L), findall(Y, p1959_t(a,b), M0), sort(M0, M).
sodp_prog(1959, tabled, [L,M], p1959(L,M), [p1959_e/3,p1959/2]).

:- set_prolog_flag(optimise, false).
p1960_q(f(X),_).
p1960_q(f(a),1.0).
p1960_q(2,f(a)).
p1960(h(a,b,c),123456789012345678901234567890,0).
p1960(f(f(X)),1,1) :- p1960_q(a,_).
sodp_prog(1960, index, [K,V,I,Z], p1960(K,1r3,I), [p1960_q/2,p1960/3]).

:- set_prolog_flag(optimise, false).
p1961_q(a,1r3).
p1961_q(123456789012345678901234567890,f(f(c))).
p1961(C,f([C,1.0,A])) :- B = B, (fail, p1961_q(C,C)).
p1961(B,g([B],1.0)) :- (B = f(f(A)), p1961_q(1,B)).
sodp_prog(1961, random, [X,Y], p1961(X,Y), [p1961_q/2,p1961/2]).

:- set_prolog_flag(optimise, false).
p1962_q(g(a,b),123456789012345678901234567890).
p1962_q(_,1).
p1962_q(1r3,1.0).
p1962_q(b,f(a)).
p1962("ab",[],0).
p1962(g(X,b),f(a),1) :- true.
p1962(1,f(X),2).
p1962(1r3,a,3).
sodp_prog(1962, index, [K,V,I,Z], p1962(f(f(c)),h(Z,b,d),I), [p1962_q/2,p1962/3]).

:- set_prolog_flag(optimise, false).
p1963_q(X,f(a)) :- nonvar(X).
p1963_q(g(X,X),[x]).
p1963_q(1.0,a) :- true.
p1963_q(1,1.0).
p1963_q(g(a,b),b).
p1963(a,"ab",0) :- !.
p1963(g(a,X),[a],1) :- !.
p1963("ab",g(X,b),2).
sodp_prog(1963, index, [K,V,I,Z], p1963(1.0,V,I), [p1963_q/2,p1963/3]).

:- set_prolog_flag(optimise, true).
p1964_q(1.0,b).
p1964_q(b,Y).
p1964_q(f(a),[x]) :- !.
p1964_q("ab",[]).
p1964(f(h(B,17,C)),B) :- (p1964_q(a,_) ; p1964_q(A,A)).
p1964(A,B) :- throw(ball(C)).
p1964([],123456789012345678901234567890) :- call((p1964_q(B,A))).
sodp_prog(1964, random, [X,Y], p1964(X,Y), [p1964_q/2,p1964/2]).

:- set_prolog_flag(optimise, false).
p1965_q([X|_],1) :- nonvar(X).
p1965_q(X,g(a,b)) :- nonvar(X).
p1965_q([x],1r3).
p1965(C,C) :- call(->, p1965_q(B,_), true).
p1965(C,C) :- (\+ (p1965_q(C,C)) -> p1965_q(C,_) ; ((A = [] ; p1965_q(a,_)), catch((max(1r3,9223372036854775807) =\= (7 - 0)), _, (!)))).
p1965([g(A,C)|C],g(A,g(B,-7r5))) :- ((p1965_q(A,C) *-> p1965_q(C,_) ; (p1965_q(A,B), compare(C, C, [C]))) -> call((fail ; !, p1965_q(B,B))) ; ((compare(C, B, g(B,B)), compare(B, B, [B|C])), call((B = C)))).
sodp_prog(1965, random, [X,Y], p1965(X,Y), [p1965_q/2,p1965/2]).

:- set_prolog_flag(optimise, true).
p1966_e(a,b,5).
:- table p1966_t/1, p1966_u/1.
p1966_t(X) :- p1966_e(X,Y,_), tnot(p1966_t(Y)).
p1966_u(X) :- member(X,[a,b]), tnot(p1966_u(X)).
p1966(X,T) :- member(X,[a,b,c,d]), call_delays(p1966_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1966, tabled, [X,T], p1966(X,T), [p1966_e/3,p1966/2]).

:- set_prolog_flag(optimise, false).
p1967_q("ab",[]) :- fail.
p1967_q(_,[]).
p1967(g([B],f("ab")),[h(A,B,2)|B]) :- B = g(g(1r3,[C]),B), call((p1967_q(f(a),A))).
p1967(A,C) :- p1967_q(B,A).
sodp_prog(1967, random, [X,Y], p1967(X,Y), [p1967_q/2,p1967/2]).

:- set_prolog_flag(optimise, true).
p1968_q([X|_],f(a)).
p1968_q(c,_).
p1968_q(X,2) :- var(X).
p1968_t(A,B) :- arg(x, A, B).
p1968_t(A,B) :- A = 1, p1968_q(A,B).
p1968(X,Y,E,C,L,Z) :- catch(findall(X-Y, p1968_t(X,Y), L), E, true).
sodp_prog(1968, exc, [X,Y,E,C,L,Z], p1968(X,Y,E,C,L,Z), [p1968_q/2,p1968/6,p1968_t/2]).

:- set_prolog_flag(optimise, false).
p1969_e(a,b,5).
p1969_e(b,a,5).
p1969_e(b,b,5).
:- table p1969_t(+,+,max).
p1969_t(X,Y,D) :- p1969_e(X,Y,D).
p1969(L) :- findall(X-Y-D, p1969_t(X,Y,D), L0), msort(L0, L).
sodp_prog(1969, tabled, [L], p1969(L), [p1969_e/3,p1969/1]).

:- set_prolog_flag(optimise, false).
p1970(X,Y,B) :- A = g(f(C),B), A = B, A = [_], compare(B, B, g(C,C)).
p1970(X,Y,c) :- Y = C, atom(A), X = B, A = g(f(A),f(C)).
sodp_prog(1970, head, [1.0,Y,Z,U,W], p1970(1.0,Y,Z), [p1970/3]).

:- set_prolog_flag(optimise, false).
p1971_q(f(a),c).
p1971_q(c,b).
p1971_q(f(X),[x]) :- fail.
p1971(a,f(X),0) :- p1971_q(a,_).
p1971(a,1.0,1).
p1971([],a,2) :- p1971_q(a,_).
p1971(f(a),f(b),3) :- !.
sodp_prog(1971, index, [K,V,I,Z], p1971([a,b,c],V,I), [p1971_q/2,p1971/3]).

:- set_prolog_flag(optimise, true).
p1972_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p1972_w(_) :- shift(end).
p1972_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p1972_h(K, O) ; Out = [B|O], p1972_h(K, O) ).
p1972(O,Os,E,B) :- (p1972_h(p1972_w([1,2,3,4]), O), !).
sodp_prog(1972, shift, [O,Os,E,B], p1972(O,Os,E,B), [p1972/4,p1972_w/1,p1972_h/2]).

:- set_prolog_flag(optimise, false).
p1973(X,Y,C) :- 100000000000000000000 =\= (-5 << 10), X = "", Y = [g(1r3,B),2,g(1,C)|B], Y = 1.0.
p1973(X,Y,g(f(f(1r3)),h([],A,_))) :- B = [h(0,A,b),g(2,C),A], X = g(-9223372036854775808,[b,C|A]), X = [B,f(C)|A], A = -9223372036854775808.
sodp_prog(1973, head, [[U|W],Y,Z,U,W], p1973([U|W],Y,Z), [p1973/3]).

:- set_prolog_flag(optimise, false).
p1974_q(1.0,"ab").
p1974_q([],a).
p1974(b,"") :- B = [f(a),f(1.0),f(B)], (p1974_q(C,A) *-> ((compound(B), A is ((A rem 100) /\ (B mod A))) -> (p1974_q(_,B) ; C \= [[2|B]]) ; p1974_q(B,B)) ; \+ ((compare(A, C, f("")) *-> p1974_q(C,A) ; p1974_q(B,C)))).
sodp_prog(1974, random, [X,Y], p1974(X,Y), [p1974_q/2,p1974/2]).

:- set_prolog_flag(optimise, false).
p1975_e(a,a,3).
p1975_e(a,b,5).
p1975_e(b,a,3).
p1975_e(b,b,1).
:- table p1975_t/1, p1975_u/1.
p1975_t(X) :- p1975_e(X,Y,_), tnot(p1975_t(Y)).
p1975_u(X) :- member(X,[a,b]), tnot(p1975_u(X)).
p1975(X,T) :- member(X,[a,b,c,d]), call_delays(p1975_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(1975, tabled, [X,T], p1975(X,T), [p1975_e/3,p1975/2]).

:- set_prolog_flag(optimise, true).
p1976(X,Y,B) :- C @=< 2, Y = g(_,B), X = f('A b'), !, A = f(g("",A)).
p1976(X,Y,B) :- A = g(-9223372036854775808,g(A,B)).
p1976(X,Y,A) :- !, Y = g(h(B,B,A),_), Y = f(B), rational(C), A = f(C).
sodp_prog(1976, head, [[U|W],Y,Z,U,W], p1976([U|W],Y,Z), [p1976/3]).

:- set_prolog_flag(optimise, false).
p1977_q(123456789012345678901234567890,f(b)) :- true.
p1977_q(b,"ab").
p1977_q(f(f(c)),1) :- true.
p1977_q(1r3,f(f(c))).
p1977(g(g(17,B),g(B,A)),A) :- (catch((throw(ball(_))), error(E,_), ((p1977_q(C,_) *-> p1977_q(C,_) ; compare(B, C, f(-0.0))))), p1977_q(A,C)).
p1977(B,C) :- \+ ((\+ (!) ; \+ (C @< g(f(A),0)))).
sodp_prog(1977, random, [X,Y], p1977(X,Y), [p1977_q/2,p1977/2]).

:- set_prolog_flag(optimise, true).
p1978(X,Y,A) :- !, X = f(1r3), A = -7r5.
p1978(X,Y,[g([17],b)|C]) :- Y = [B], A = C, X = 0, !, B = A.
p1978(X,Y,A) :- X = g(["ab"],h(-1,C,'A b')), !, A = -9223372036854775808.
sodp_prog(1978, head, [X,-7r5,Z,U,W], p1978(X,-7r5,Z), [p1978/3]).

:- set_prolog_flag(optimise, true).
p1979_q(123456789012345678901234567890,b).
p1979_q(2,1r3).
p1979_q(1.0,b).
p1979_q(f(f(c)),a).
p1979_q(X,1.0) :- nonvar(X).
p1979([a],[],0) :- true.
p1979(X,a,1).
p1979(f(a),h(_,_,d),2) :- p1979_q(a,_).
sodp_prog(1979, index, [K,V,I,Z], p1979(g(a,Z),V,I), [p1979_q/2,p1979/3]).
