% ORIGINAL: generated programs of test_s13oddprog_8_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, true).
p2310_q(1r3,c).
p2310_q(123456789012345678901234567890,1r3).
p2310([],B) :- (((p2310_q(_,C), compare(C, C, h("",A,A))), call(->, p2310_q(B,_), true)), (call((true)) *-> (p2310_q(_,_) ; !, !) ; (p2310_q(1,C) -> true))).
p2310([g(C,C),-0.0,-7r5],B) :- (p2310_q(B,_) ; nan > C).
p2310(C,-1) :- (\+ (p2310_q(f(a),_)) ; (B @< f(h(-0.0,B,1r3)) -> (nan - C) < (2 xor 7))).
sodp_prog(2310, random, [X,Y], p2310(X,Y), [p2310_q/2,p2310/2]).

:- set_prolog_flag(optimise, false).
p2311_q(g(a,b),_).
p2311_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, external_exception(Ex), writeq_x = writeq_x), !.
p2311_i(last,_,_,_,_).
p2311(X,S,C,Ex,Z,L,B) :- catch((p2311_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2311, cleanup, [X,S,C,Ex,Z,L,B], p2311(X,S,C,Ex,Z,L,B), [p2311_q/2,p2311/7,p2311_i/5]).

:- set_prolog_flag(optimise, false).
:- dynamic p2312_d/1.
p2312_d(0).
p2312(L,M) :- findall(X, (p2312_d(X), retract(p2312_d(2)), assertz((p2312_d(7) :- true))), L), findall(Y, p2312_d(Y), M).
sodp_prog(2312, luv, [L,M], p2312(L,M), [p2312/2]).

:- set_prolog_flag(optimise, false).
p2313(0,A,B,R) :- C = sqrt(A), D is C + 1, R is A, R2 = D.
p2313(1,A,B,R) :- catch(R is pi, error(E,C), R = caught(E,C)).
sodp_prog(2313, arith, [N,R], p2313(N,3,2,R), [p2313/4]).

:- set_prolog_flag(optimise, true).
p2314_q(f(X),f(a)).
p2314_q(f(f(c)),f(a)).
p2314_q(2,a).
p2314(f(-7r5),A) :- B = 1.0, ignore((integer(C))).
p2314(1r3,f(B)) :- (true -> C = g(c,g(C,A)) ; compound(C)).
p2314(B,2) :- call(->, p2314_q(A,_), true).
sodp_prog(2314, random, [X,Y], p2314(X,Y), [p2314_q/2,p2314/2]).

:- set_prolog_flag(optimise, true).
p2315(0,A,B,R) :- R is B.
p2315(1,A,B,R) :- (100 << 10) =:= (7 - msb(100)), R is ((3 >> min(1,100)) ^ 10).
p2315(2,A,B,R) :- catch(R is (3 * (A >> 7)), error(E,C), R = caught(E,C)).
p2315(3,A,B,R) :- (float(0) / max(A,1)) =< ((-5 << 2) rem (B mod 3)), R is (0 ^ 3).
sodp_prog(2315, arith, [N,R], p2315(N,100000000000000000000,-1,R), [p2315/4]).

:- set_prolog_flag(optimise, false).
p2316_q(X,1r3) :- nonvar(X).
p2316_q([],1).
p2316_q(f(b),[]).
p2316_q(2,1).
p2316(B,b) :- p2316_q(A,C).
p2316(A,B) :- C = B, ((fail ; (7 ^ 10) =\= (-5 / C)) -> catch((B = A), error(E,_), (B = g(b,f(a)))) ; (compare(A, A, [-0.0]) -> A = B)).
sodp_prog(2316, random, [X,Y], p2316(X,Y), [p2316_q/2,p2316/2]).

:- set_prolog_flag(optimise, true).
p2317_e(a,a,4).
p2317_e(a,c,4).
p2317_e(b,b,3).
p2317_e(c,c,4).
:- table p2317_t/1, p2317_u/1.
p2317_t(X) :- p2317_e(X,Y,_), tnot(p2317_t(Y)).
p2317_u(a) :- tnot(p2317_u(b)).
p2317_u(b) :- tnot(p2317_u(a)).
p2317_u(c) :- true.
p2317(X,T) :- member(X,[a,b,c,d]), call_delays(p2317_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2317, tabled, [X,T], p2317(X,T), [p2317_e/3,p2317/2]).

:- set_prolog_flag(optimise, false).
p2318_q(f(f(c)),"ab") :- fail.
p2318_q([X|_],123456789012345678901234567890).
p2318_q(c,"ab").
p2318_q(X,b) :- nonvar(X).
p2318(1,b,0).
p2318(123456789012345678901234567890,f(a),1) :- p2318_q(a,_).
p2318(1r3,1.0,2).
p2318(f(f(X)),f(a),3).
p2318([a],a,4).
sodp_prog(2318, index, [K,V,I,Z], p2318(K,V,I), [p2318_q/2,p2318/3]).

:- set_prolog_flag(optimise, true).
p2319_q(b,g(a,b)).
p2319_q([],123456789012345678901234567890).
p2319_q(X,_) :- nonvar(X).
p2319(A,B) :- A = -0.0, (C = g(g(c,-1),h(A,C,A)), compare(A, A, [C,C,C])).
sodp_prog(2319, random, [X,Y], p2319(X,Y), [p2319_q/2,p2319/2]).

:- set_prolog_flag(optimise, true).
p2320_q([X|_],1).
p2320_q(X,1) :- nonvar(X).
p2320_q("ab",g(a,b)).
p2320_t(A,B) :- A = f(B), throw(A).
p2320_t(A,B) :- p2320_q(A,B), must_be(integer, A).
p2320(X,Y,E,C,L,Z) :- catch(catch(p2320_t(X,Y), f(E,_,_), throw(again(x))), again(Z), true).
sodp_prog(2320, exc, [X,Y,E,C,L,Z], p2320(X,Y,E,C,L,Z), [p2320_q/2,p2320/6,p2320_t/2]).

:- set_prolog_flag(optimise, false).
p2321_q(2,g(a,b)).
p2321_q(g(a,b),b).
p2321_q([X|_],123456789012345678901234567890) :- fail.
p2321_t(A,B) :- A is B + a.
p2321_t(A,B) :- p2321_q(A,B), msort(A, B).
p2321(X,Y,E,C,L,Z) :- catch((p2321_t(X,Y), fail ; X = after), nomatch, true).
sodp_prog(2321, exc, [X,Y,E,C,L,Z], p2321(X,Y,E,C,L,Z), [p2321_q/2,p2321/6,p2321_t/2]).

:- set_prolog_flag(optimise, false).
p2322_q(f(a),a).
p2322_q([X|_],[x]) :- nonvar(X).
p2322(g(a,b),A) :- call(((A = [A,123456789012345678901234567890,"ab"] ; p2322_q(C,B)))).
p2322(f([B,b]),h(h(B,c,2),h(A,A,17),g(A,123456789012345678901234567890))) :- A = 1.5, (catch((p2322_q(A,C)), ball(E), ((B @> g(1r3,[1.5,1.0|C]), A = f([-0.0,A,C])))) -> (call((A = -0.0)), (true ; !, p2322_q(B,B))) ; catch(((B = f, fail)), error(E,_), ((C == 17 ; p2322_q(f(a),C))))).
p2322(g(B,[C,B]),C) :- (B @> f(f(B)), p2322_q(_,C)).
sodp_prog(2322, random, [X,Y], p2322(X,Y), [p2322_q/2,p2322/2]).

:- set_prolog_flag(optimise, true).
p2323_q(1,123456789012345678901234567890).
p2323_q(b,g(a,b)).
p2323(X,_,R), X \== Y => R = yes.
p2323([H|T],_,R), p2323_q(X,_) => throw(ball(X)).
p2323(_,Z,R), ! => !, R = c.
p2323("ab",a,R) => R = H-T.
sodp_prog(2323, ssu, [Z,K,R,Z,W], p2323(Z,K,R), [p2323_q/2,p2323/3]).

:- set_prolog_flag(optimise, true).
p2324_q(1r3,a).
p2324_q(b,"ab") :- fail.
p2324_q(X,[x]) :- nonvar(X).
p2324(C,[f(B),17,[B,0]|C]) :- throw(B).
sodp_prog(2324, random, [X,Y], p2324(X,Y), [p2324_q/2,p2324/2]).

:- set_prolog_flag(optimise, true).
p2325_q(a,2).
p2325_q([X|_],"ab").
p2325_q(f(X),[]).
p2325_q(f(X),a).
p2325(A,B) :- (G1 = (p2325_q(A,B), !), call(G1)).
sodp_prog(2325, random, [X,Y], p2325(X,Y), [p2325_q/2,p2325/2]).

:- set_prolog_flag(optimise, true).
p2326_q(X,b) :- var(X).
p2326_q(f(f(c)),1r3) :- fail.
p2326_q(1.0,1r3).
p2326(B,1.5) :- ((call((var(A))) -> (p2326_q(_,C) *-> A = h(-7r5,B,A) ; !)) -> call(;, p2326_q(A,_), true)).
p2326(B,B) :- B = [], p2326_q(C,C).
sodp_prog(2326, random, [X,Y], p2326(X,Y), [p2326_q/2,p2326/2]).

:- set_prolog_flag(optimise, false).
p2327_q(X,c) :- var(X).
p2327_q([X|_],b).
p2327_q(f(X),a).
p2327_q(f(a),1).
p2327(b,g(h(0,1r3,C),[1.5,C|B])) :- (p2327_q(B,_) ; !, findall(B, (fail), A)).
p2327(g(h(A,123456789012345678901234567890,B),f(B)),A) :- A = C, \+ (p2327_q(a,C)).
sodp_prog(2327, random, [X,Y], p2327(X,Y), [p2327_q/2,p2327/2]).

:- set_prolog_flag(optimise, true).
p2328_q([x],1.0).
p2328_q(f(X),b).
p2328_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), exception(Ex), Z = bound), !.
p2328_i(last,_,_,_,_).
p2328(X,S,C,Ex,Z,L,B) :- catch(once(p2328_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2328, cleanup, [X,S,C,Ex,Z,L,B], p2328(X,S,C,Ex,Z,L,B), [p2328_q/2,p2328/7,p2328_i/5]).

:- set_prolog_flag(optimise, true).
p2329_q(f(a),f(b)) :- fail.
p2329_q([x],1.0).
p2329(B,A) :- p2329_q(C,_).
sodp_prog(2329, random, [X,Y], p2329(X,Y), [p2329_q/2,p2329/2]).

:- set_prolog_flag(optimise, false).
p2330_q([x],f(a)).
p2330_q(f(X),f(b)).
p2330(f(X),Z,R) => (R = 1 ; R = 2).
p2330(1.0,Z,R), X \== Y => R = f(X,Y).
sodp_prog(2330, ssu, [1.0,K,R,Z,W], p2330(1.0,K,R), [p2330_q/2,p2330/3]).

:- set_prolog_flag(optimise, false).
p2331_q(c,1).
p2331_q(1,a).
p2331_q([],f(f(c))) :- true.
p2331_q(1,[]).
p2331(-1,B) :- (C = A, compare(B, B, h(1.0,B,B))).
p2331(A,B) :- ((G1 = (p2331_q(C,A), !), call(G1)) -> p2331_q(B,C) ; (A = -9223372036854775808 -> true ; p2331_q(A,B))).
sodp_prog(2331, random, [X,Y], p2331(X,Y), [p2331_q/2,p2331/2]).

:- set_prolog_flag(optimise, false).
p2332_q(2,1.0) :- true.
p2332_q(a,f(a)).
p2332_q([X|_],1.0).
p2332_q(1.0,f(a)).
p2332_q(123456789012345678901234567890,1).
p2332_q(2,b).
p2332(h(a,b,c),f(a),0).
p2332(f(a),b,1).
sodp_prog(2332, index, [K,V,I,Z], p2332(K,g(a,Z),I), [p2332_q/2,p2332/3]).

:- set_prolog_flag(optimise, true).
p2333(0,A,B,R) :- (100 << 2) =< (cot(1) xor 7), R is (((1 ** -1) div (2 xor B)) xor (msb(A) rem B)).
p2333(1,A,B,R) :- ( R is (((-5 // 3) + (2 - 0)) + succ_x(max(a,A))) -> true ; R = no ).
p2333(2,A,B,R) :- R is min((max(100,"a") div (7 xor 3)),(-5 div (A mod 2.5))), R == R, T is R.
sodp_prog(2333, arith, [N,R], p2333(N,1,2,R), [p2333/4]).

:- set_prolog_flag(optimise, true).
p2334_e(a,b,3).
p2334_e(b,b,1).
:- table p2334_t(+,+,last).
p2334_t(X,Y,D) :- p2334_e(X,Y,D).
p2334(L) :- findall(X-Y-D, p2334_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2334, tabled, [L], p2334(L), [p2334_e/3,p2334/1]).

:- set_prolog_flag(optimise, false).
p2335_e(a,a,2).
p2335_e(a,b,4).
p2335_e(b,a,2).
:- table p2335_t/2 as subsumptive.
p2335_t(X,Y) :- p2335_e(X,Y,_).
p2335_t(X,Y) :- p2335_e(X,Z,_), p2335_t(Z,Y).
p2335(L,M) :- findall(x, p2335_t(a,_), L), findall(Y, p2335_t(Y,Y), M0), sort(M0, M).
sodp_prog(2335, tabled, [L,M], p2335(L,M), [p2335_e/3,p2335/2]).

:- set_prolog_flag(optimise, false).
p2336(A,B,C) :- catch((nb_delete(p2336_k), b_setval(p2336_k2, B), nb_setval(p2336_k, g(g(_,C),f([])))), error(E,_), C = e(E)).
p2336(x,y,z).
sodp_prog(2336, global, [A,B,C], p2336(A,B,C), [p2336/3]).

:- set_prolog_flag(optimise, true).
p2337(A,B,C) :- catch((b_getval(p2337_k, A), nb_getval(p2337_k, B), b_setval(p2337_k, f(g(C,2)))), error(E,_), C = e(E)).
p2337(x,y,z).
sodp_prog(2337, global, [A,B,C], p2337(A,B,C), [p2337/3]).

:- set_prolog_flag(optimise, false).
p2338(A,B,C) :- catch((nb_delete(p2338_k2), B = f, b_getval(p2338_k, C)), error(E,_), C = e(E)).
p2338(x,y,z).
sodp_prog(2338, global, [A,B,C], p2338(A,B,C), [p2338/3]).

:- set_prolog_flag(optimise, false).
p2339_q(a,[]).
p2339_q(g(a,b),f(a)).
p2339_q(f(X),[x]).
p2339(B,f(-7r5)) :- A = [A|A], call((p2339_q(B,A))).
p2339(C,C) :- C = f(A), call((call((compare(B, B, f(-9223372036854775808)))))).
p2339(C,h(h(A,c,B),"ab",f(17))) :- (integer(C) ; p2339_q(C,C)).
sodp_prog(2339, random, [X,Y], p2339(X,Y), [p2339_q/2,p2339/2]).

:- set_prolog_flag(optimise, true).
p2340_q(_,[]).
p2340_q(2,b) :- fail.
p2340_q([],2).
p2340(f(b),1,0) :- !.
p2340(X,[H|T],1).
p2340(f(f(X)),123456789012345678901234567890,2) :- !.
sodp_prog(2340, index, [K,V,I,Z], p2340(1r3,g(a,Z),I), [p2340_q/2,p2340/3]).

:- set_prolog_flag(optimise, false).
p2341_q(c,[]).
p2341_q([],b).
p2341_q(1.0,1.0).
p2341(h(B,g(A,B),g(2,[])),B) :- (p2341_q(_,B), p2341_q(a,_)).
sodp_prog(2341, random, [X,Y], p2341(X,Y), [p2341_q/2,p2341/2]).

:- set_prolog_flag(optimise, true).
p2342_e(a,a,4).
p2342_e(a,b,2).
p2342_e(a,c,3).
p2342_e(b,b,5).
p2342_e(c,c,3).
:- table p2342_t/2.
p2342_t(X,Y) :- p2342_e(X,Y,_).
p2342_t(X,Y) :- p2342_t(X,Z), p2342_e(Z,Y,_).
p2342(L) :- findall(X-Y, (p2342_t(X,Y)), L0), sort(L0, L).
p2342_c(X,Y) :- p2342_t(a,Y).
sodp_prog(2342, tabled, [L,M], (p2342(L), findall(X-Y, p2342_c(X,Y), M0), sort(M0,M)), [p2342_e/3,p2342/1]).

:- set_prolog_flag(optimise, false).
p2343_q([x],f(f(c))).
p2343_q(2,[x]).
p2343(A,g([B,-7r5,1|B],f(B))) :- (((C = f(B), is_list(B)), (p2343_q(C,C), B = A)) ; (((A + -5) >= 3 ; p2343_q(a,C)) ; (p2343_q(C,_) *-> p2343_q(B,_) ; A = f(f(A))))).
sodp_prog(2343, random, [X,Y], p2343(X,Y), [p2343_q/2,p2343/2]).

:- set_prolog_flag(optimise, true).
p2344_q(c,a) :- true.
p2344_q(b,"ab").
p2344(B,C) :- C = f(1), forall(p2344_q(B,C), (p2344_q(C,A))).
p2344(A,C) :- (((compare(A, A, g(C,B)) ; !, p2344_q(_,_)) *-> (compound(B), p2344_q(_,A)) ; (B = [h(a,B,A),C,B], B = C)), ((A >= cot(1), p2344_q(B,C)) -> (p2344_q(C,B), true) ; throw(ball(_)))).
p2344(C,B) :- A = h(f(f(B)),B,g(C,B)), \+ ((B = -7r5 ; (3 * 0) =< max(nan,B))).
sodp_prog(2344, random, [X,Y], p2344(X,Y), [p2344_q/2,p2344/2]).

:- set_prolog_flag(optimise, true).
p2345_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2345_w(_) :- fail.
p2345_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p2345_h(K, O) ; Out = [B|O], p2345_h(K, O) ).
p2345(O,Os,E,B) :- catch(p2345_h(p2345_w([]), O), E, true).
sodp_prog(2345, shift, [O,Os,E,B], p2345(O,Os,E,B), [p2345/4,p2345_w/1,p2345_h/2]).

:- set_prolog_flag(optimise, false).
p2346_q(f(f(c)),g(a,b)).
p2346_q(1r3,123456789012345678901234567890) :- true.
p2346([],_,R), p2346_q(X,_) => true.
p2346(g(X,Y),K,R), X \== Y => R = yes.
sodp_prog(2346, ssu, [b,K,R,Z,W], p2346(b,K,R), [p2346_q/2,p2346/3]).

:- set_prolog_flag(optimise, false).
p2347_q(f(a),_).
p2347_q(f(a),"ab").
p2347(2,_) :- throw(ball(A)).
p2347(C,C) :- ((100 >> A) < (100000000000000000000 >> 100) ; B = 'A b').
p2347(f([123456789012345678901234567890,c,C|B]),B) :- ((A @> h(-0.0,h(B,-0.0,C),g(B,C)), C @=< C), throw(ball(_))).
sodp_prog(2347, random, [X,Y], p2347(X,Y), [p2347_q/2,p2347/2]).

:- set_prolog_flag(optimise, false).
p2348_q(X,123456789012345678901234567890) :- var(X).
p2348_q(2,2).
p2348_q(g(X,X),c).
p2348(C,B) :- C = g(g(a,g(C,C)),h(1r3,f(_),h(1r3,A,B))), call(->, p2348_q(A,_), true).
p2348(h(f(B),g(A,""),[C,C]),C) :- catch(((A = f(h(-0.0,1.0,_)) ; true)), _, (call((rational(B))))).
sodp_prog(2348, random, [X,Y], p2348(X,Y), [p2348_q/2,p2348/2]).

:- set_prolog_flag(optimise, false).
p2349(0,A,B,R) :- C = (2 mod a), D is C + 1, R is 100, R2 = D.
p2349(1,A,B,R) :- ( R is 9223372036854775807 -> true ; R = no ).
p2349(2,A,B,R) :- ( R is 2 -> true ; R = no ).
sodp_prog(2349, arith, [N,R], p2349(N,1r3,0.0,R), [p2349/4]).

:- set_prolog_flag(optimise, false).
p2350_q(_,b).
p2350_q(c,123456789012345678901234567890).
p2350(h(h(1r3,_,B),g(1.0,123456789012345678901234567890),B),C) :- A = B, (((p2350_q(C,C), !) -> throw(oops) ; throw(ball(B))), (\+ (p2350_q(_,C)) ; p2350_q(C,B))).
p2350(f(g(B,C)),C) :- B = g([g(-1,1.5),B,h(C,C,"")|A],g(f(A),1)), (compare(B, C, g(C,[])), compound(C)).
p2350(A,C) :- call(((\+ (compare(C, B, C)), (p2350_q(1,A) ; !, compare(A, A, A))))).
sodp_prog(2350, random, [X,Y], p2350(X,Y), [p2350_q/2,p2350/2]).

:- set_prolog_flag(optimise, false).
p2351_q(b,f(b)).
p2351_q(X,1.0) :- nonvar(X).
p2351_q(b,[x]).
p2351(B,h(A,[B],17)) :- (\+ (B = ""), findall(B, (true), B)).
p2351(C,h(C,g(B,_),[A,A,A])) :- ((call((A = [A,B])) ; (p2351_q(1,A) *-> ground(C) ; p2351_q(f(a),_))), (p2351_q(A,C), catch((B = f(h(c,"",-0.0))), ball(E), (p2351_q(f(a),A))))).
p2351(C,C) :- C = 1.0, (p2351_q(A,B) ; p2351_q(B,B)).
sodp_prog(2351, random, [X,Y], p2351(X,Y), [p2351_q/2,p2351/2]).

:- set_prolog_flag(optimise, false).
p2352_q(f(b),a).
p2352_q(c,b).
p2352_q(f(a),"ab").
p2352([[B|B]|B],C) :- (throw(ball(B)) ; catch((p2352_q(f(a),B)), ball(E), (true))).
p2352(A,A) :- C = A, ((p2352_q(A,B), p2352_q(B,_)), ((A rem 0) < pi, C = f(C))).
sodp_prog(2352, random, [X,Y], p2352(X,Y), [p2352_q/2,p2352/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2353_d/1.
p2353_d(0).
p2353(L,M) :- findall(R-X, (clause(p2353_d(X), true, R0), abolish(p2353_d/1), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2353_d(Y), M).
sodp_prog(2353, luv, [L,M], p2353(L,M), [p2353/2]).

:- set_prolog_flag(optimise, false).
p2354_q([x],2) :- true.
p2354_q(f(a),"ab").
p2354_q([X|_],g(a,b)).
p2354_q(1r3,g(a,b)) :- true.
p2354(17,A) :- (G1 = (p2354_q(B,C), !), call(G1)).
p2354(B,h(-9223372036854775808,h(C,1.0,C),["ab"])) :- call(((p2354_q(C,A) ; !))).
sodp_prog(2354, random, [X,Y], p2354(X,Y), [p2354_q/2,p2354/2]).

:- set_prolog_flag(optimise, false).
p2355_q(1r3,g(a,b)).
p2355_q(_,f(f(c))).
p2355_q(1.0,f(f(c))).
p2355(C,"ab") :- B = "ab", (((p2355_q(A,_) -> fail ; A is abs(integer(A))) -> (C is 0 ; nonvar(B))) -> throw(ball(C))).
p2355(B,f(h(C,"ab",1.5))) :- C = B, p2355_q(C,C).
p2355(A,B) :- ((compare(A, A, [B]) ; p2355_q(a,_)) -> call(p2355_q, C, C) ; \+ (truncate(3) > msb(C))).
sodp_prog(2355, random, [X,Y], p2355(X,Y), [p2355_q/2,p2355/2]).

:- set_prolog_flag(optimise, false).
p2356(X,Y,A) :- !, Y = C, (2.5 mod -5) =\= min(A,100).
p2356(X,Y,B) :- Y = A, X = C, Y = g(f(A),C).
sodp_prog(2356, head, [[U|W],"",Z,U,W], p2356([U|W],"",Z), [p2356/3]).

:- set_prolog_flag(optimise, false).
p2357_q(_,a).
p2357_q(f(X),2).
p2357_q("ab",[x]).
p2357_q(f(X),1).
p2357(B,B) :- A = g(h(f,g(1,""),"ab"),[h(B,C,'A b')|A]), throw(B).
sodp_prog(2357, random, [X,Y], p2357(X,Y), [p2357_q/2,p2357/2]).

:- set_prolog_flag(optimise, false).
p2358_q(f(a),"ab").
p2358_q(g(a,b),123456789012345678901234567890) :- true.
p2358_q(f(f(c)),_).
p2358_q(1,[]).
p2358(g(f(A),A),123456789012345678901234567890) :- C = f, throw(ball(_)).
sodp_prog(2358, random, [X,Y], p2358(X,Y), [p2358_q/2,p2358/2]).

:- set_prolog_flag(optimise, false).
p2359_q(f(X),_).
p2359_q(f(f(c)),g(a,b)).
p2359_q([],f(b)).
p2359_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p2359_q(a,X), exception(Ex), fail), throw(after).
p2359_i(last,_,_,_,_).
p2359(X,S,C,Ex,Z,L,B) :- catch(once(p2359_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2359, cleanup, [X,S,C,Ex,Z,L,B], p2359(X,S,C,Ex,Z,L,B), [p2359_q/2,p2359/7,p2359_i/5]).

:- set_prolog_flag(optimise, false).
p2360_q([X|_],123456789012345678901234567890).
p2360_q(1,_).
p2360(B,A) :- B = g(B,[f(C),-9223372036854775808]), (G3 = (p2360_q(B,B), !), call(G3)).
p2360(A,A) :- findall(C, ((A = -7r5 ; p2360_q(f(a),C))), A).
p2360(C,B) :- (B @> [2,[_,0|A]|A] ; true).
sodp_prog(2360, random, [X,Y], p2360(X,Y), [p2360_q/2,p2360/2]).

:- set_prolog_flag(optimise, false).
p2361_q(123456789012345678901234567890,b).
p2361_q("ab",f(f(c))).
p2361_q([X|_],a).
p2361_q(f(f(c)),c).
p2361(a,h(_,_,d),0) :- !.
p2361(g(a,X),1,1).
p2361("ab",[a],2) :- !.
p2361(f(f(X)),f(X),3).
p2361(f(a),_,4) :- !.
sodp_prog(2361, index, [K,V,I,Z], p2361(f(a),V,I), [p2361_q/2,p2361/3]).

:- set_prolog_flag(optimise, false).
p2362_e(a,b,4).
p2362_e(b,a,5).
p2362_e(b,b,4).
:- table p2362_t/2.
p2362_t(X,Y) :- p2362_e(X,Y,_).
p2362_t(X,Y) :- p2362_t(X,Z), p2362_t(Z,Y).
p2362(L) :- findall(X-Y, (p2362_t(X,Y)), L0), sort(L0, L).
p2362_c(X,Y) :- p2362_t(X,X).
sodp_prog(2362, tabled, [L,M], (p2362(L), findall(X-Y, p2362_c(X,Y), M0), sort(M0,M)), [p2362_e/3,p2362/1]).

:- set_prolog_flag(optimise, true).
p2363_q(g(X,X),"ab").
p2363_q(1,a).
p2363_q(f(f(c)),b).
p2363_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, X = 1, Z = bound), !.
p2363_i(last,_,_,_,_).
p2363(X,S,C,Ex,Z,L,B) :- catch(once(p2363_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2363, cleanup, [X,S,C,Ex,Z,L,B], p2363(X,S,C,Ex,Z,L,B), [p2363_q/2,p2363/7,p2363_i/5]).

:- set_prolog_flag(optimise, false).
p2364_q(f(f(c)),f(a)).
p2364_q([x],123456789012345678901234567890) :- fail.
p2364_q(g(a,b),f(f(c))) :- !.
p2364_q(f(X),b).
p2364(1,C) :- (((1 >> 3) < (-5 div 2) -> C = _ ; 1 > (100000000000000000000 // 100)), (0 < (2.5 rem 1) -> !)).
p2364(B,B) :- ((throw(C), \+ (p2364_q(_,A))) ; p2364_q(C,_)).
sodp_prog(2364, random, [X,Y], p2364(X,Y), [p2364_q/2,p2364/2]).

:- set_prolog_flag(optimise, false).
p2365_q(123456789012345678901234567890,1r3).
p2365_q(123456789012345678901234567890,[]).
p2365_q(2,_).
p2365_t(A,B) :- call((A, B)).
p2365_t(A,B) :- true, assertz(atom_length(x,y)).
p2365(X,Y,E,C,L,Z) :- catch(p2365_t(X,Y), error(E,_), true).
sodp_prog(2365, exc, [X,Y,E,C,L,Z], p2365(X,Y,E,C,L,Z), [p2365_q/2,p2365/6,p2365_t/2]).

:- set_prolog_flag(optimise, true).
p2366(X,Y,g(b,1)) :- A = B, A = f([1r3]), X = g([B,A],B), Y = "ab".
p2366(X,Y,C) :- Y = f([B,B]), A @< 'A b', X = f(g(a,B)).
sodp_prog(2366, head, [X,Y,Z,U,W], p2366(X,Y,Z), [p2366/3]).

:- set_prolog_flag(optimise, true).
p2367_q(f(b),Y).
p2367_q(X,1r3) :- nonvar(X).
p2367(X,_,R), ! => true.
?=>((p2367(1,a,R), atom(X)), (throw(ball(X)))).
?=>((p2367("ab",a,R), X \== Y), (R = f(X,Y))).
?=>((p2367(_,_,R), (X == a ; X == b)), (R = yes)).
sodp_prog(2367, qssu, [b,K,R,Z,W], p2367(b,K,R), [p2367_q/2,p2367/3]).

:- set_prolog_flag(optimise, false).
p2368_e(c,b,3).
p2368_e(c,d,4).
p2368_e(d,d,5).
:- table p2368_t/2.
p2368_t(X,Y) :- p2368_e(X,Y,_).
p2368_t(X,Y) :- p2368_t(X,Z), p2368_t(Z,Y).
p2368(L) :- findall(X-Y, (p2368_t(X,Y)), L0), sort(L0, L).
p2368_c(X,Y) :- p2368_t(X,b).
sodp_prog(2368, tabled, [L,M], (p2368(L), findall(X-Y, p2368_c(X,Y), M0), sort(M0,M)), [p2368_e/3,p2368/1]).

:- set_prolog_flag(optimise, false).
p2369_q(a,123456789012345678901234567890).
p2369_q(g(X,X),1.0).
p2369_q(_,"ab") :- true.
p2369_q(_,a).
p2369(C,1.0) :- C = f(f(g(0,0))), catch((!), _, (\(A) < 0)).
p2369(B,g(g(-7r5,f),g(A,-9223372036854775808))) :- B = A, (B = A, C \=@= h(C,h(123456789012345678901234567890,123456789012345678901234567890,123456789012345678901234567890),f(2))).
p2369(A,B) :- p2369_q(B,A).
sodp_prog(2369, random, [X,Y], p2369(X,Y), [p2369_q/2,p2369/2]).

:- set_prolog_flag(optimise, false).
p2370_q("ab",a).
p2370_q(1.0,123456789012345678901234567890).
p2370_q(1r3,[x]).
p2370([h(A,B,1r3),g(-7r5,[])|B],C) :- p2370_q(B,B).
p2370(h(C,[1.0,C],[0,C]),g(b,f)) :- C = f(A), ((((0 ^ 3) > (C - 2.5) ; p2370_q(A,B)), (C = [A] ; true)), (findall(C, (p2370_q(a,A)), L) ; (callable(C) -> !))).
p2370(C,C) :- C = 17, throw(A).
sodp_prog(2370, random, [X,Y], p2370(X,Y), [p2370_q/2,p2370/2]).

:- set_prolog_flag(optimise, true).
p2371_q(g(X,X),1r3) :- !.
p2371_q(1r3,f(f(c))) :- !.
p2371_q(f(b),[x]).
p2371_q(X,a) :- var(X).
p2371_q([X|_],1) :- nonvar(X).
p2371([],1r3,0).
p2371(a,h(_,_,d),1).
p2371(123456789012345678901234567890,f(b),2).
sodp_prog(2371, index, [K,V,I,Z], p2371([a,b,c],1r3,I), [p2371_q/2,p2371/3]).

:- set_prolog_flag(optimise, false).
p2372_q(1r3,f(f(c))).
p2372_q(123456789012345678901234567890,1.0) :- !.
p2372_q("ab",f(a)) :- fail.
p2372(C,2) :- ((C = g(f(a),g(b,-0.0)) -> C = g(b,[C,A,A]) ; p2372_q(B,_)), (p2372_q(_,B) ; (-5 xor B) < min(B,7))).
p2372(B,C) :- throw(B).
p2372(C,A) :- (throw(ball(_)), (p2372_q(C,B) -> p2372_q(B,B) ; compare(C, A, [B,B,A|A]))).
sodp_prog(2372, random, [X,Y], p2372(X,Y), [p2372_q/2,p2372/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2373_d/1.
p2373_d(0).
p2373_d(1).
p2373_d(2).
p2373_d(3).
p2373(X,M) :- p2373_d(X), retract(p2373_d(0)), findall(Y, p2373_d(Y), M).
sodp_prog(2373, luv, [L,M], p2373(L,M), [p2373/2]).

:- set_prolog_flag(optimise, true).
p2374_q(X,f(a)) :- nonvar(X).
p2374_q(1.0,123456789012345678901234567890) :- true.
p2374_q("ab",1r3).
p2374_q(f(f(c)),c).
p2374(C,C) :- call((p2374_q(B,_))).
p2374(A,A) :- (catch((B is sign(2)), error(E,_), (p2374_q(1,C))), (B is (sqrt(2) // (C mod 100)) ; B = g([A,C,C],_))).
p2374(f(C),C) :- C = f([C]), findall(B, (!), C).
sodp_prog(2374, random, [X,Y], p2374(X,Y), [p2374_q/2,p2374/2]).

:- set_prolog_flag(optimise, false).
p2375_q(123456789012345678901234567890,f(f(c))).
p2375_q(g(X,X),2).
p2375(g(X,Y),_,R), ! => throw(ball(X)).
p2375(g(X,Y),a,R), integer(X) => (R = 1 ; R = 2).
p2375(1,Z,R), nonvar(X) => p2375_q(X,R).
p2375("ab",_,R), nonvar(X) => true.
sodp_prog(2375, ssu, [g(1,1),K,R,Z,W], p2375(g(1,1),K,R), [p2375_q/2,p2375/3]).

:- set_prolog_flag(optimise, true).
p2376_q(c,c).
p2376_q(g(a,b),[]).
p2376_q("ab",_).
p2376(-7r5,C) :- B = f(f), call(->, p2376_q(A,_), true).
p2376(B,h([f,C],A,g(123456789012345678901234567890,123456789012345678901234567890))) :- call(((max(B,nan) > 1 ; !, p2376_q(C,_)))).
p2376(f(B),C) :- C = [f([[],B,C])|C], ((pi / 1) =\= max(0,2), compare(B, B, g(-0.0,B))).
sodp_prog(2376, random, [X,Y], p2376(X,Y), [p2376_q/2,p2376/2]).

:- set_prolog_flag(optimise, false).
p2377_e(a,a,2).
p2377_e(a,b,4).
:- table p2377_t(+,+,min).
p2377_t(X,Y,D) :- p2377_e(X,Y,D).
p2377_t(X,Y,D) :- p2377_t(X,Z,D1), p2377_e(Z,Y,D2), D is D1+D2.
p2377(L) :- findall(X-Y-D, p2377_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2377, tabled, [L], p2377(L), [p2377_e/3,p2377/1]).

:- set_prolog_flag(optimise, false).
p2378_e(a,d,4).
p2378_e(b,c,5).
p2378_e(c,b,5).
p2378_e(d,b,4).
:- table p2378_t/1, p2378_u/1.
p2378_t(X) :- p2378_e(X,Y,_), tnot(p2378_t(Y)).
p2378_u(a) :- tnot(p2378_u(b)).
p2378_u(b) :- tnot(p2378_u(a)).
p2378_u(c) :- tnot(p2378_u(a)).
p2378(X,T) :- member(X,[a,b,c,d]), call_delays(p2378_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2378, tabled, [X,T], p2378(X,T), [p2378_e/3,p2378/2]).

:- set_prolog_flag(optimise, false).
p2379_q(_,_).
p2379_q([X|_],[]).
p2379_q(1r3,2) :- !.
p2379(C,-7r5) :- ((p2379_q(A,A), (C // 2) =\= (B >> 7)) ; (A is ((0 mod A) - truncate(1r3)), p2379_q(f(a),C))).
sodp_prog(2379, random, [X,Y], p2379(X,Y), [p2379_q/2,p2379/2]).

:- set_prolog_flag(optimise, false).
p2380_q(1,1).
p2380_q([X|_],Y).
p2380(A,f(g(A,-9223372036854775808))) :- C = A, (! ; p2380_q(C,_)).
sodp_prog(2380, random, [X,Y], p2380(X,Y), [p2380_q/2,p2380/2]).

:- set_prolog_flag(optimise, false).
p2381_t(X,Y) :- X = f(Y), Y \= X.
p2381(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, true), ( catch(p2381_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(2381, flags, [R,E], p2381(R,E), [p2381/2,p2381_t/2]).

:- set_prolog_flag(optimise, true).
p2382_q(c,1r3).
p2382_q("ab",1).
p2382_q("ab",123456789012345678901234567890).
p2382(C,C) :- C = B, (findall(C, ((! -> B @> -1)), C), ((p2382_q(1,A) -> C = h(-9223372036854775808,C,[C,C]) ; A is ((3 ^ 0) / cot(e))) ; (p2382_q(A,_), p2382_q(A,B)))).
p2382(B,C) :- (forall(p2382_q(B,_), (call((2 < (A >> B))))) ; (catch((p2382_q(_,A)), E, ((C >> [1]) =\= (max_tagged_integer mod 7))), (C = f(h(C,-7r5,123456789012345678901234567890)) -> A = 1.0 ; A = -9223372036854775808))).
sodp_prog(2382, random, [X,Y], p2382(X,Y), [p2382_q/2,p2382/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2383_d/1.
p2383_d(0).
p2383_d(1).
p2383_w(0) :- !.
p2383_w(N) :- ( p2383_d(_), abolish(p2383_d/1), fail ; true ), M is N - 1, p2383_w(M).
p2383(L,M) :- p2383_w(2), findall(Y, p2383_d(Y), L), M = x.
sodp_prog(2383, luv, [L,M], p2383(L,M), [p2383/2]).

:- set_prolog_flag(optimise, true).
p2384(0,A,B,R) :- (max(2.5,B) << 10) < ((-5 mod 100) ** 1), R is -5.
p2384(1,A,B,R) :- R is A.
sodp_prog(2384, arith, [N,R], p2384(N,2.5,0.0,R), [p2384/4]).

:- set_prolog_flag(optimise, true).
p2385_q(X,g(a,b)) :- nonvar(X).
p2385_q(f(a),_) :- !.
p2385_q(1,1.0).
p2385_t(A,B) :- must_be(integer, A).
p2385_t(A,B) :- p2385_q(A,B), assertz(atom_length(x,y)).
p2385(X,Y,E,C,L,Z) :- catch(catch(p2385_t(X,Y), error(E, context(C,_)), throw(again(x))), again(Z), true).
sodp_prog(2385, exc, [X,Y,E,C,L,Z], p2385(X,Y,E,C,L,Z), [p2385_q/2,p2385/6,p2385_t/2]).

:- set_prolog_flag(optimise, false).
p2386_q([x],[]) :- true.
p2386_q([],g(a,b)).
p2386_q(f(a),b).
p2386(A,A) :- B = c, (p2386_q(_,B) -> ! ; p2386_q(B,_)).
p2386(A,0) :- ((atomic(A) -> C is A ; p2386_q(_,C)) -> (!, compare(B, A, g(B,-1))) ; (p2386_q(a,B), fail)).
p2386(f(f(C)),17) :- findall(C, (p2386_q(C,C)), C).
sodp_prog(2386, random, [X,Y], p2386(X,Y), [p2386_q/2,p2386/2]).

:- set_prolog_flag(optimise, false).
p2387_q(_,123456789012345678901234567890) :- !.
p2387_q(a,123456789012345678901234567890).
p2387_q(f(X),a).
p2387(B,B) :- call(((p2387_q(f(a),C), !))).
sodp_prog(2387, random, [X,Y], p2387(X,Y), [p2387_q/2,p2387/2]).

:- set_prolog_flag(optimise, true).
p2388_e(a,a,1).
p2388_e(b,b,4).
p2388_e(d,d,2).
:- table p2388_t(+,+,+).
p2388_t(X,Y,D) :- p2388_e(X,Y,D).
p2388(L) :- findall(X-Y-D, p2388_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2388, tabled, [L], p2388(L), [p2388_e/3,p2388/1]).

:- set_prolog_flag(optimise, false).
p2389_q(f(f(c)),b).
p2389_q([X|_],c) :- true.
p2389_q([X|_],Y).
p2389(h([A],"",h([],'A b',-7r5)),A) :- (call(((p2389_q(1,B), number(C)))), p2389_q(B,B)).
p2389(C,g(A,"ab")) :- call(->, p2389_q(C,_), true).
p2389(h(f(C),[B|A],f(C)),B) :- ((A = [] *-> C \=@= f(g(A,f)) ; !) ; !, catch((!), error(E,_), (A \= f(f(-7r5))))).
sodp_prog(2389, random, [X,Y], p2389(X,Y), [p2389_q/2,p2389/2]).

:- set_prolog_flag(optimise, true).
p2390(X,Y,B) :- !, Y = g(f(2),_).
p2390(X,Y,B) :- C \=@= g(B,h(B,A,A)), X = h(C,f,a), X = g(C,f(B)).
sodp_prog(2390, head, [f(U),f(0),Z,U,W], p2390(f(U),f(0),Z), [p2390/3]).

:- set_prolog_flag(optimise, false).
p2391_q(f(f(c)),"ab").
p2391_q(f(X),_) :- true.
p2391_q(f(b),_).
p2391_q("ab",b).
p2391_q(1r3,2).
p2391(h(_,_,d),f(X),0).
p2391(f(f(X)),[],1) :- p2391_q(a,_).
p2391(h(a,b,c),[H|T],2).
sodp_prog(2391, index, [K,V,I,Z], p2391([],V,I), [p2391_q/2,p2391/3]).

:- set_prolog_flag(optimise, false).
p2392_q(f(a),_).
p2392_q(f(f(c)),f(b)).
p2392(a,a,R) => (R = 1 ; R = 2).
p2392(a,a,R), integer(X) => (R = 1 ; R = 2).
p2392(f(a),Z,R), X \== Y => p2392_q(X,R).
p2392(f(a),Z,R), atom(X) => fail.
sodp_prog(2392, ssu, [[],K,R,Z,W], p2392([],K,R), [p2392_q/2,p2392/3]).

:- set_prolog_flag(optimise, false).
p2393_e(a,a,1).
p2393_e(a,b,1).
p2393_e(b,a,1).
p2393_e(b,b,5).
:- table p2393_t/2.
p2393_t(X,X) :- p2393_e(X,_,_).
p2393_t(X,Y) :- p2393_t(X,Z), p2393_e(Z,Y,_).
p2393(L) :- findall(X-Y, (p2393_t(X,Y)), L0), sort(L0, L).
p2393_c(X,Y) :- p2393_t(X,X).
sodp_prog(2393, tabled, [L,M], (p2393(L), findall(X-Y, p2393_c(X,Y), M0), sort(M0,M)), [p2393_e/3,p2393/1]).

:- set_prolog_flag(optimise, false).
p2394_q(1.0,1r3).
p2394_q(2,c).
p2394_q(1r3,c) :- true.
p2394(B,A) :- findall(A, ((p2394_q(B,C) *-> (fail, p2394_q(B,A)) ; (p2394_q(a,C), p2394_q(1,B)))), L).
p2394([B|C],B) :- (findall(B, ((B is 7 ; true)), C), (throw(ball(A)) *-> \+ (A = g(_,17)) ; (p2394_q(f(a),B) -> ! ; A = C))).
p2394(A,B) :- (p2394_q(a,B), p2394_q(f(a),C)).
sodp_prog(2394, random, [X,Y], p2394(X,Y), [p2394_q/2,p2394/2]).

:- set_prolog_flag(optimise, false).
p2395_q(123456789012345678901234567890,g(a,b)) :- true.
p2395_q("ab",b).
p2395_q(c,1).
p2395_q([],"ab").
p2395(1.0,b,0) :- p2395_q(a,_).
p2395([a],f(b),1).
p2395(1r3,X,2) :- p2395_q(a,_).
p2395(1.0,b,3) :- true.
sodp_prog(2395, index, [K,V,I,Z], p2395(K,V,I), [p2395_q/2,p2395/3]).

:- set_prolog_flag(optimise, false).
p2396_q(g(a,b),1).
p2396_q(c,Y).
p2396_q(_,[]).
p2396([H|T],1r3,0) :- !.
p2396(X,g(X,b),1).
p2396([a,b|T],_,2) :- true.
p2396(a,f(b),3).
p2396(g(X,b),f(f(X)),4).
sodp_prog(2396, index, [K,V,I,Z], p2396(f(f(c)),[a,b,c],I), [p2396_q/2,p2396/3]).

:- set_prolog_flag(optimise, false).
p2397(0,A,B,R) :- -5 =< -5, R is (min((100 div nan),7) xor (B div 0)).
p2397(1,A,B,R) :- R is cot(float(A)).
sodp_prog(2397, arith, [N,R], p2397(N,100000000000000000000,-1,R), [p2397/4]).

:- set_prolog_flag(optimise, true).
p2398(0,A,B,R) :- catch(R is (2 mod B), error(E,C), R = caught(E,C)).
p2398(1,A,B,R) :- R is B.
p2398(2,A,B,R) :- ( R is B -> true ; R = no ).
p2398(3,A,B,R) :- R is (sqrt(-5) - 0).
sodp_prog(2398, arith, [N,R], p2398(N,3,0,R), [p2398/4]).

:- set_prolog_flag(optimise, false).
p2399_q(b,2) :- fail.
p2399_q(a,g(a,b)).
p2399_q(1.0,[x]).
p2399([h(B,B,B),[C],['A b','A b']|A],A) :- catch((((B =@= C -> rational(C) ; A = A) *-> catch((B is ((100 >> C) // (-5 /\ -5))), _, (p2399_q(C,_))) ; (! ; !, B = g(g(17,B),f(A))))), _, (((p2399_q(C,B) *-> p2399_q(B,C) ; p2399_q(a,A)) -> ((-5 / 9223372036854775807) < cot(7) ; !, compare(A, A, f(_))) ; call((!))))).
p2399(f(g(-9223372036854775808,B)),f(g(A,[]))) :- ((B is (\(7) xor gcd(pi,C)), true) -> (true -> B = [1.5,2]) ; (p2399_q(B,C), !)).
sodp_prog(2399, random, [X,Y], p2399(X,Y), [p2399_q/2,p2399/2]).

:- set_prolog_flag(optimise, true).
p2400_q(g(X,X),123456789012345678901234567890).
p2400_q([X|_],g(a,b)).
p2400_q(X,1) :- nonvar(X).
p2400(g(X,b),_,0) :- !.
p2400(1.0,[H|T],1).
sodp_prog(2400, index, [K,V,I,Z], p2400(K,[a],I), [p2400_q/2,p2400/3]).

:- set_prolog_flag(optimise, true).
p2401(X,Y,A) :- A = f("ab"), !, A = f(g(B,A)), A = f([-1]).
p2401(X,Y,A) :- Y = 0, !, A = B, Y = C.
sodp_prog(2401, head, [[U|W],2,Z,U,W], p2401([U|W],2,Z), [p2401/3]).

:- set_prolog_flag(optimise, false).
p2402(0,A,B,R) :- R is -(2), R == R, T is R.
p2402(1,A,B,R) :- (0 >> min(0,B)) =:= (9223372036854775807 << 10), R is (B << 10).
p2402(2,A,B,R) :- catch(R is 7, error(E,C), R = caught(E,C)).
sodp_prog(2402, arith, [N,R], p2402(N,1r3,0,R), [p2402/4]).

:- set_prolog_flag(optimise, false).
p2403_q(f(f(c)),c).
p2403_q(1.0,1.0).
p2403_q([x],f(b)).
p2403_t(A,B) :- call((A, B)).
p2403_t(A,B) :- B = x, A =.. B.
p2403(X,Y,E,C,L,Z) :- catch(p2403_t(X,Y), ball(E), true).
sodp_prog(2403, exc, [X,Y,E,C,L,Z], p2403(X,Y,E,C,L,Z), [p2403_q/2,p2403/6,p2403_t/2]).

:- set_prolog_flag(optimise, false).
p2404(X,Y,A) :- A = A, A = f(B), C = ['A b',1.5|A].
p2404(X,Y,B) :- A = C, A = 'A b'.
p2404(X,Y,B) :- !, A = [-0.0,-1], X = f(g(B,1r3)), Y = [g(1,-9223372036854775808),1r3,A].
sodp_prog(2404, head, [f(U),Y,Z,U,W], p2404(f(U),Y,Z), [p2404/3]).

:- set_prolog_flag(optimise, true).
p2405_e(a,a,4).
p2405_e(c,c,3).
:- table p2405_t/1, p2405_u/1.
p2405_t(X) :- p2405_e(X,Y,_), tnot(p2405_t(Y)).
p2405_u(X) :- member(X,[a,b]), tnot(p2405_u(X)).
p2405(X,T) :- member(X,[a,b,c,d]), call_delays(p2405_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2405, tabled, [X,T], p2405(X,T), [p2405_e/3,p2405/2]).

:- set_prolog_flag(optimise, true).
p2406_q(c,1) :- true.
p2406_q(f(b),[]).
p2406_q(X,"ab") :- var(X).
p2406_t(A,B) :- undefined_p2406_x.
p2406_t(A,B) :- A = 1, number_codes(A, "3x").
p2406(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2406_t(X,Y), L), E, true).
sodp_prog(2406, exc, [X,Y,E,C,L,Z], p2406(X,Y,E,C,L,Z), [p2406_q/2,p2406/6,p2406_t/2]).

:- set_prolog_flag(optimise, false).
p2407_q(b,"ab").
p2407_q(f(a),1r3).
p2407_q(g(a,b),Y).
p2407_t(A,B) :- arg(x, A, B).
p2407_t(A,B) :- p2407_q(A,B), A = f(B), throw(A).
p2407(X,Y,E,C,L,Z) :- catch(catch(p2407_t(X,Y), error(E,_), throw(again(x))), again(Z), true).
sodp_prog(2407, exc, [X,Y,E,C,L,Z], p2407(X,Y,E,C,L,Z), [p2407_q/2,p2407/6,p2407_t/2]).

:- set_prolog_flag(optimise, false).
p2408_q(2,a).
p2408_q(g(a,b),[]).
p2408([C|C],f(-0.0)) :- (p2408_q(B,C), true).
p2408(A,h(f,0,f(C))) :- B = h(-0.0,A,f("ab")), (call(((p2408_q(C,C) -> (A / 2.5) =< (7 ^ 0)))), throw(A)).
p2408(C,B) :- B = h(h(g(A,-1),a,f(A)),g(A,A),h(17,g(-0.0,1r3),f(_))), ((! -> B is C) -> p2408_q(C,C)).
sodp_prog(2408, random, [X,Y], p2408(X,Y), [p2408_q/2,p2408/2]).

:- set_prolog_flag(optimise, false).
p2409_q(f(b),Y).
p2409_q([x],[]).
p2409_q(123456789012345678901234567890,1) :- !.
p2409(A,B) :- ((true -> p2409_q(1,C) ; C is ((0 >> C) ^ 10)) ; findall(B, (p2409_q(f(a),B)), C)).
p2409(f(h(C,C,_)),B) :- (B \== [g(C,C)], C = 17).
sodp_prog(2409, random, [X,Y], p2409(X,Y), [p2409_q/2,p2409/2]).

:- set_prolog_flag(optimise, false).
p2410(X,Y,B) :- C = B, Y = A, A = h(g(C,B),f(f),[B,1.5|A]).
p2410(X,Y,B) :- Y = 1.5, float(C), X = -7r5.
p2410(X,Y,B) :- Y = f(C), !.
sodp_prog(2410, head, [X,Y,Z,U,W], p2410(X,Y,Z), [p2410/3]).

:- set_prolog_flag(optimise, false).
p2411_q(123456789012345678901234567890,b).
p2411_q(g(a,b),1r3).
p2411_q(1r3,"ab").
p2411(A,-1) :- B = [[],_], ((A = [-1] -> B = B ; C = b), (p2411_q(_,B) ; true)).
sodp_prog(2411, random, [X,Y], p2411(X,Y), [p2411_q/2,p2411/2]).

:- set_prolog_flag(optimise, false).
p2412_q(c,g(a,b)).
p2412_q(f(f(c)),"ab").
p2412_q(1,1.0) :- !.
p2412(g(f(A),g(A,_)),B) :- ((throw(ball(_)) -> findall(A, (C = f(c)), A)) -> catch(((! -> p2412_q(f(a),C) ; p2412_q(1,B))), E, ((C = h(h(B,a,C),g(1.0,""),f), p2412_q(C,A)))) ; p2412_q(C,C)).
sodp_prog(2412, random, [X,Y], p2412(X,Y), [p2412_q/2,p2412/2]).

:- set_prolog_flag(optimise, false).
p2413_q(f(a),f(b)).
p2413_q(_,"ab") :- !.
p2413_q(1.0,f(a)).
p2413_t(A,B) :- call(A).
p2413_t(A,B) :- true, call((A, B)).
p2413(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2413_t(X,Y), L), E, true).
sodp_prog(2413, exc, [X,Y,E,C,L,Z], p2413(X,Y,E,C,L,Z), [p2413_q/2,p2413/6,p2413_t/2]).

:- set_prolog_flag(optimise, false).
p2414(X,Y,g([h(A,A,'A b'),[C,1r3,B|A],-9223372036854775808],f(g(A,C)))) :- compare(A, A, -1), Y = g(C,g(-1,C)), X = a.
p2414(X,Y,A) :- A = h(g(0,C),[],g(_,'A b')), Y = g(f(C),g(C,B)), A == g(h(B,-1,C),1.0).
sodp_prog(2414, head, [[U|W],1r3,Z,U,W], p2414([U|W],1r3,Z), [p2414/3]).

:- set_prolog_flag(optimise, false).
p2415_q(X,1) :- nonvar(X).
p2415_q(c,_).
p2415_q(123456789012345678901234567890,123456789012345678901234567890).
p2415(C,g(h(1.0,123456789012345678901234567890,C),g(a,B))) :- (p2415_q(C,B), (C = f(a) -> B \= [C|C])).
p2415(C,A) :- (A > (3 + B), p2415_q(B,A)).
p2415(B,f(g(B,B))) :- B = A, ((ignore((A @< g([b,123456789012345678901234567890],17))) ; (true, fail)) ; ((p2415_q(1,B) ; compare(C, C, A)), p2415_q(B,_))).
sodp_prog(2415, random, [X,Y], p2415(X,Y), [p2415_q/2,p2415/2]).

:- set_prolog_flag(optimise, true).
p2416_e(a,a,1).
p2416_e(a,b,3).
p2416_e(b,a,2).
p2416_e(b,c,3).
p2416_e(c,b,5).
:- table p2416_t/2.
p2416_t(X,X) :- p2416_e(X,_,_).
p2416_t(X,Y) :- p2416_t(X,Z), p2416_e(Z,Y,_).
p2416(L) :- findall(X-Y, (p2416_t(X,Y)), L0), sort(L0, L).
p2416_c(X,Y) :- p2416_t(X,b).
sodp_prog(2416, tabled, [L,M], (p2416(L), findall(X-Y, p2416_c(X,Y), M0), sort(M0,M)), [p2416_e/3,p2416/1]).

:- set_prolog_flag(optimise, false).
p2417(A,B,C) :- catch((A = 0, ( b_setval(p2417_k, f(B)), fail ; true ), ( nb_setval(p2417_k, f(C)), fail ; true )), error(E,_), C = e(E)).
p2417(x,y,z).
sodp_prog(2417, global, [A,B,C], p2417(A,B,C), [p2417/3]).

:- set_prolog_flag(optimise, false).
p2418_q(1.0,f(a)).
p2418_q(f(X),g(a,b)) :- !.
p2418_q(a,f(b)).
p2418(A,B) :- \+ (((A is 1, C = 123456789012345678901234567890) ; call((p2418_q(C,_), !)))).
p2418(B,C) :- (call((A = C)) ; !, call((p2418_q(C,_), !))).
sodp_prog(2418, random, [X,Y], p2418(X,Y), [p2418_q/2,p2418/2]).

:- set_prolog_flag(optimise, false).
p2419_q(X,g(a,b)) :- nonvar(X).
p2419_q(b,a).
p2419_q(X,c) :- nonvar(X).
p2419_q([X|_],123456789012345678901234567890).
p2419(f(f(B)),B) :- findall(B, ((\+ (p2419_q(1,A)) -> (p2419_q(B,A) ; p2419_q(C,B)) ; p2419_q(A,B))), A).
p2419(f(B),B) :- \+ ((findall(C, (A \= f(1.0)), C), (A is C ; (C - 3) =:= (0 - 2)))).
p2419(B,C) :- ((fail ; !, C = f([[],-9223372036854775808])) ; !, (number(A) ; A = "ab")).
sodp_prog(2419, random, [X,Y], p2419(X,Y), [p2419_q/2,p2419/2]).

:- set_prolog_flag(optimise, true).
p2420_q(X,f(f(c))) :- var(X).
p2420_q([X|_],g(a,b)).
p2420([],A) :- p2420_q(C,B).
p2420(B,C) :- (true *-> string(A) ; C = B).
p2420(C,C) :- (call((fail ; !, p2420_q(C,_))), call((p2420_q(B,_), !))).
sodp_prog(2420, random, [X,Y], p2420(X,Y), [p2420_q/2,p2420/2]).

:- set_prolog_flag(optimise, false).
p2421(0,A,B,R) :- catch(R is -((max(100,2.5) - (2 div 2))), error(E,C), R = caught(E,C)).
p2421(1,A,B,R) :- ((2.5 * 3) + 1) < (2.5 /\ 2.5), R is -5.
sodp_prog(2421, arith, [N,R], p2421(N,3,0,R), [p2421/4]).

:- set_prolog_flag(optimise, true).
p2422(0,A,B,R) :- R is (gcd((2 /\ max_tagged_integer),3) + (msb(7) /\ A)).
p2422(1,A,B,R) :- C = msb(B), D is C + 1, R is max(max(msb(1),float(A)),B), R2 = D.
p2422(2,A,B,R) :- C = -5, D is C + 1, R is \(msb((B - 100))), R2 = D.
p2422(3,A,B,R) :- C = -5, D is C + 1, R is 0, R2 = D.
sodp_prog(2422, arith, [N,R], p2422(N,1,0.0,R), [p2422/4]).

:- set_prolog_flag(optimise, false).
p2423_q([],[]).
p2423_q(_,Y) :- !.
p2423_q(f(f(c)),f(f(c))).
p2423(a,B) :- p2423_q(B,B).
sodp_prog(2423, random, [X,Y], p2423(X,Y), [p2423_q/2,p2423/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2424_d/1.
p2424_d(0).
p2424_d(1).
p2424(L,M) :- findall(R-X, (clause(p2424_d(X), true, R0), retract(p2424_d(2)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2424_d(Y), M).
sodp_prog(2424, luv, [L,M], p2424(L,M), [p2424/2]).

:- set_prolog_flag(optimise, false).
p2425_q(f(f(c)),123456789012345678901234567890) :- fail.
p2425_q(c,1.0).
p2425([],B) :- (((compare(A, C, f(A)) ; !, string(A)) -> throw(A) ; catch((p2425_q(_,_)), E, (true))), p2425_q(C,C)).
sodp_prog(2425, random, [X,Y], p2425(X,Y), [p2425_q/2,p2425/2]).

:- set_prolog_flag(optimise, false).
p2426_e(a,a,3).
p2426_e(a,b,2).
p2426_e(b,a,1).
:- table p2426_t/1, p2426_u/1.
p2426_t(X) :- p2426_e(X,Y,_), tnot(p2426_t(Y)).
p2426_u(X) :- member(X,[a,b]), tnot(p2426_u(X)).
p2426(X,T) :- member(X,[a,b,c,d]), call_delays(p2426_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2426, tabled, [X,T], p2426(X,T), [p2426_e/3,p2426/2]).

:- set_prolog_flag(optimise, false).
p2427_q(123456789012345678901234567890,Y).
p2427_q(g(X,X),1.0).
p2427_q([],Y).
p2427(C,['A b'|B]) :- throw(oops).
sodp_prog(2427, random, [X,Y], p2427(X,Y), [p2427_q/2,p2427/2]).

:- set_prolog_flag(optimise, false).
p2428_e(a,b,4).
p2428_e(b,a,3).
p2428_e(b,b,1).
p2428_e(b,c,2).
p2428_e(c,b,3).
:- table p2428_t/2 as subsumptive.
p2428_t(X,Y) :- p2428_e(X,Y,_).
p2428_t(X,Y) :- p2428_e(X,Z,_), p2428_t(Z,Y).
p2428(L,M) :- findall(x, p2428_t(_,b), L), findall(Y, p2428_t(Y,Y), M0), sort(M0, M).
sodp_prog(2428, tabled, [L,M], p2428(L,M), [p2428_e/3,p2428/2]).

:- set_prolog_flag(optimise, true).
p2429_q([],f(b)).
p2429_q("ab",a).
p2429(C,B) :- (p2429_q(f(a),A) -> p2429_q(f(a),_) ; p2429_q(_,_)).
p2429(h([f,B],C,[-9223372036854775808|C]),A) :- ((call((p2429_q(a,A))), (p2429_q(f(a),C), B is "a")) -> \+ ((fail, p2429_q(a,A)))).
p2429(f(f(C)),[g(B,f)|A]) :- ((p2429_q(B,B) ; (atomic(C), atom(B))), throw(ball(B))).
sodp_prog(2429, random, [X,Y], p2429(X,Y), [p2429_q/2,p2429/2]).

:- set_prolog_flag(optimise, false).
p2430_q([],1.0).
p2430_q(123456789012345678901234567890,1.0) :- !.
p2430_q(g(X,X),g(a,b)) :- fail.
p2430_q(f(a),a) :- !.
p2430(X,h(_,_,d),0) :- p2430_q(a,_).
p2430(1r3,"ab",1) :- p2430_q(a,_).
p2430(1.0,123456789012345678901234567890,2).
p2430(1,1r3,3).
sodp_prog(2430, index, [K,V,I,Z], p2430(K,V,I), [p2430_q/2,p2430/3]).

:- set_prolog_flag(optimise, true).
p2431_q(f(b),a).
p2431_q(2,_).
p2431(B,2) :- ((string(B), B @< g([],A)) ; !, call((A = B))).
p2431(A,B) :- p2431_q(C,C).
p2431(f(f),g(B,h(17,[],_))) :- (G3 = (p2431_q(C,C), !), call(G3)).
sodp_prog(2431, random, [X,Y], p2431(X,Y), [p2431_q/2,p2431/2]).

:- set_prolog_flag(optimise, false).
p2432_q(X,c) :- nonvar(X).
p2432_q(b,f(a)).
p2432_q(2,2).
p2432(123456789012345678901234567890,g(g(B,_),"")) :- ((rational(A) -> ! ; p2432_q(C,C)) -> (!, p2432_q(a,A)) ; throw(C)).
p2432(B,[C]) :- (!, !).
sodp_prog(2432, random, [X,Y], p2432(X,Y), [p2432_q/2,p2432/2]).

:- set_prolog_flag(optimise, false).
p2433_e(a,b,1).
p2433_e(a,c,4).
p2433_e(d,c,2).
p2433_e(d,d,4).
:- table p2433_t(+,+,last).
p2433_t(X,Y,D) :- p2433_e(X,Y,D).
p2433(L) :- findall(X-Y-D, p2433_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2433, tabled, [L], p2433(L), [p2433_e/3,p2433/1]).

:- set_prolog_flag(optimise, true).
p2434_q(g(X,X),_).
p2434_q(123456789012345678901234567890,[x]).
p2434_q(2,[]).
p2434_q(f(X),[x]).
p2434_q(_,c).
p2434_q(1.0,1) :- fail.
p2434(a,a,0).
p2434(b,a,1) :- !.
p2434(f(f(X)),f(a),2).
p2434(1r3,h(a,b,c),3) :- true.
p2434(g(X,b),h(_,_,d),4) :- p2434_q(a,_).
sodp_prog(2434, index, [K,V,I,Z], p2434(h(Z,b,d),[a],I), [p2434_q/2,p2434/3]).

:- set_prolog_flag(optimise, true).
p2435_q(f(f(c)),c) :- true.
p2435_q(f(X),_).
p2435(2,f(h(A,B,A))) :- (G3 = (p2435_q(B,C), !), call(G3)).
sodp_prog(2435, random, [X,Y], p2435(X,Y), [p2435_q/2,p2435/2]).

:- set_prolog_flag(optimise, true).
p2436_q(2,Y).
p2436_q(2,1) :- !.
p2436_q([x],[x]).
p2436(C,A) :- (catch((A \= g("ab",f(A))), ball(E), (!)), p2436_q(A,B)).
p2436([h(A,-7r5,A)],h(h(A,A,-7r5),g([],B),h(123456789012345678901234567890,a,1r3))) :- (p2436_q(C,B), catch((C @=< -9223372036854775808), error(E,_), (A = A))).
p2436([1.0,h(f,'A b',A),0],A) :- ((A = f(0) -> B \=@= B ; p2436_q(a,B)) -> (true, 3 >= min(1r3,0)) ; catch((B = A), error(E,_), (p2436_q(a,C)))).
sodp_prog(2436, random, [X,Y], p2436(X,Y), [p2436_q/2,p2436/2]).

:- set_prolog_flag(optimise, true).
p2437_q([X|_],"ab").
p2437_q(f(f(c)),[]).
p2437_q(g(X,X),1).
p2437_q(123456789012345678901234567890,[x]) :- fail.
p2437(b,f(h(-7r5,A,17))) :- C = C, ((((A >> B) < (2.5 div 0), p2437_q(a,C)), (true, B = [A,1.5,a])), call(((p2437_q(a,B), p2437_q(a,C))))).
p2437(A,-7r5) :- call((A >= max(1,1))).
sodp_prog(2437, random, [X,Y], p2437(X,Y), [p2437_q/2,p2437/2]).

:- set_prolog_flag(optimise, true).
p2438_q([],[]).
p2438_q(1,2) :- true.
p2438(B,C) :- ((p2438_q(f(a),C) *-> C = C ; var(A)) -> (p2438_q(C,B) ; A = -9223372036854775808)).
p2438([C|C],A) :- ((atom(C) -> compound(B) ; p2438_q(a,A)) ; (!, p2438_q(_,_))).
p2438(C,B) :- throw(ball(_)).
sodp_prog(2438, random, [X,Y], p2438(X,Y), [p2438_q/2,p2438/2]).

:- set_prolog_flag(optimise, true).
p2439_q([x],c).
p2439_q(_,Y).
p2439(B,B) :- (call((fail ; !, p2439_q(A,C))) ; findall(A, (C = 0), A)).
p2439(h(1,A,B),B) :- call((p2439_q(A,C))).
sodp_prog(2439, random, [X,Y], p2439(X,Y), [p2439_q/2,p2439/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2440_d/1.
p2440_d(0).
p2440_d(1).
p2440_d(2).
p2440_d(3).
p2440_w(0) :- !.
p2440_w(N) :- ( p2440_d(_), retract(p2440_d(X)), fail ; true ), M is N - 1, p2440_w(M).
p2440(L,M) :- p2440_w(2), findall(Y, p2440_d(Y), L), M = x.
sodp_prog(2440, luv, [L,M], p2440(L,M), [p2440/2]).

:- set_prolog_flag(optimise, true).
p2441_t(X,Y) :- f(X,Y) = f(g(Y),1).
p2441(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p2441_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(2441, flags, [R,E], p2441(R,E), [p2441/2,p2441_t/2]).

:- set_prolog_flag(optimise, false).
p2442_e(a,a,5).
p2442_e(b,a,5).
p2442_e(b,b,4).
:- table p2442_t/1, p2442_u/1.
p2442_t(X) :- p2442_e(X,Y,_), tnot(p2442_t(Y)).
p2442_u(a) :- tnot(p2442_u(b)).
p2442_u(b) :- tnot(p2442_u(a)).
p2442_u(c) :- true.
p2442(X,T) :- member(X,[a,b,c,d]), call_delays(p2442_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2442, tabled, [X,T], p2442(X,T), [p2442_e/3,p2442/2]).

:- set_prolog_flag(optimise, false).
p2443_q(1.0,Y).
p2443_q(X,f(a)) :- var(X).
p2443_q(_,"ab").
p2443_q(c,Y).
p2443(f([-1]),A) :- (B \= 0 ; ground(C)).
p2443(g(g(C,A),g(-9223372036854775808,B)),A) :- throw(A).
sodp_prog(2443, random, [X,Y], p2443(X,Y), [p2443_q/2,p2443/2]).

:- set_prolog_flag(optimise, false).
p2444_q(2,a).
p2444_q(f(f(c)),1).
p2444_q(f(f(c)),_).
p2444_q(f(b),123456789012345678901234567890).
p2444(f(a),X,0).
p2444(1.0,1r3,1) :- true.
p2444([H|T],[],2) :- p2444_q(a,_).
p2444(1r3,g(X,b),3) :- p2444_q(a,_).
sodp_prog(2444, index, [K,V,I,Z], p2444(K,[],I), [p2444_q/2,p2444/3]).

:- set_prolog_flag(optimise, false).
p2445_q(1,g(a,b)) :- true.
p2445_q(123456789012345678901234567890,f(a)) :- true.
p2445_q(b,f(b)).
p2445_q(c,f(b)) :- !.
p2445(C,[]) :- call(p2445_q, C, A).
p2445(g("ab",-0.0),h(g(A,C),h(-9223372036854775808,A,B),f(B))) :- catch(((true -> p2445_q(1,_) ; p2445_q(1,_))), _, (findall(C, (p2445_q(_,C)), L))).
p2445(B,B) :- ((p2445_q(A,_), (fail -> C @=< A ; p2445_q(A,A))), (p2445_q(A,A) *-> (1 >= (B mod C), !) ; p2445_q(B,_))).
sodp_prog(2445, random, [X,Y], p2445(X,Y), [p2445_q/2,p2445/2]).

:- set_prolog_flag(optimise, false).
p2446_e(a,a,5).
p2446_e(b,c,4).
p2446_e(c,a,4).
p2446_e(c,b,2).
:- table p2446_t/2.
p2446_t(X,Y) :- p2446_e(X,Y,_).
p2446_t(X,Y) :- p2446_e(X,Z,_), p2446_t(Z,Y).
p2446(L) :- findall(X-Y, (p2446_t(X,Y)), L0), sort(L0, L).
p2446_c(X,Y) :- p2446_t(X,b).
sodp_prog(2446, tabled, [L,M], (p2446(L), findall(X-Y, p2446_c(X,Y), M0), sort(M0,M)), [p2446_e/3,p2446/1]).

:- set_prolog_flag(optimise, true).
p2447_q(1r3,a).
p2447_q(1r3,_) :- true.
p2447_q([X|_],b).
p2447(C,C) :- throw(B).
p2447(B,h(f(B),g(-7r5,'A b'),0)) :- catch((var(B)), E, (fail)).
p2447([[]],B) :- call((C = g([B,17],c))).
sodp_prog(2447, random, [X,Y], p2447(X,Y), [p2447_q/2,p2447/2]).

:- set_prolog_flag(optimise, true).
p2448_e(a,b,1).
p2448_e(a,c,4).
:- table p2448_t(+,+,+).
p2448_t(X,Y,D) :- p2448_e(X,Y,D).
p2448(L) :- findall(X-Y-D, p2448_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2448, tabled, [L], p2448(L), [p2448_e/3,p2448/1]).

:- set_prolog_flag(optimise, true).
p2449_q(g(X,X),2) :- !.
p2449_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, !, fail), X == 1.
p2449_i(last,_,_,_,_).
p2449(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2449_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2449, cleanup, [X,S,C,Ex,Z,L,B], p2449(X,S,C,Ex,Z,L,B), [p2449_q/2,p2449/7,p2449_i/5]).

:- set_prolog_flag(optimise, false).
p2450(A,B,C) :- catch((nb_delete(p2450_k), nb_setval(p2450_k2, f(B)), ( b_setval(p2450_k, f(C)), fail ; true ), ( b_setval(p2450_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p2450(x,y,z).
sodp_prog(2450, global, [A,B,C], p2450(A,B,C), [p2450/3]).

:- set_prolog_flag(optimise, true).
p2451_q("ab",123456789012345678901234567890).
p2451_q(c,1r3) :- true.
?=>((p2451(a,K,R), atom(X)), ((R = 1 ; R = 2))).
?=>((p2451(_,a,R), integer(X)), ((R = 1 ; R = 2))).
?=>((p2451([H|T],Z,R), X > 0), (R = f(X,Y))).
sodp_prog(2451, qssu, [g(Z,W),K,R,Z,W], p2451(g(Z,W),K,R), [p2451_q/2,p2451/3]).

:- set_prolog_flag(optimise, true).
p2452_q(f(b),123456789012345678901234567890).
p2452_q(X,b) :- nonvar(X).
p2452(C,C) :- call((fail ; !, p2452_q(B,B))).
p2452(A,f(h(0,C,""))) :- (A =@= 1, !).
sodp_prog(2452, random, [X,Y], p2452(X,Y), [p2452_q/2,p2452/2]).

:- set_prolog_flag(optimise, true).
p2453_e(a,c,3).
p2453_e(b,b,4).
p2453_e(c,c,5).
:- table p2453_t(+,+,-).
p2453_t(X,Y,D) :- p2453_e(X,Y,D).
p2453_t(X,Y,D) :- p2453_t(X,Z,D1), p2453_e(Z,Y,D2), D is D1+D2.
p2453(L) :- findall(X-Y-D, p2453_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2453, tabled, [L], p2453(L), [p2453_e/3,p2453/1]).

:- set_prolog_flag(optimise, true).
p2454(A,B,C) :- catch((nb_current(p2454_k2, A), B = a, b_setval(p2454_k2, g(C,[C,-0.0])), ( nb_setval(p2454_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p2454(x,y,z).
sodp_prog(2454, global, [A,B,C], p2454(A,B,C), [p2454/3]).

:- set_prolog_flag(optimise, false).
p2455_e(b,b,5).
:- table p2455_t(+,+,first).
p2455_t(X,Y,D) :- p2455_e(X,Y,D).
p2455_t(X,Y,D) :- p2455_t(X,Z,D1), p2455_e(Z,Y,D2), D is D1+D2.
p2455(L) :- findall(X-Y-D, p2455_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2455, tabled, [L], p2455(L), [p2455_e/3,p2455/1]).

:- set_prolog_flag(optimise, true).
p2456_q(f(a),[]).
p2456_q(b,1.0).
p2456(B,A) :- ((B @< C -> C = C ; p2456_q(_,B)) ; p2456_q(B,_)).
p2456(A,-0.0) :- catch((C is 2.5), error(E,_), (compare(C, A, f(A)))).
p2456(C,A) :- (p2456_q(1,_) -> p2456_q(A,C) ; A = h(A,f(C),'A b')).
sodp_prog(2456, random, [X,Y], p2456(X,Y), [p2456_q/2,p2456/2]).

:- set_prolog_flag(optimise, false).
p2457_q(f(f(c)),b).
p2457_q(1.0,f(f(c))).
p2457_q(f(X),g(a,b)) :- !.
p2457_q(b,b).
p2457(C,B) :- C = g(g(C,g(123456789012345678901234567890,a)),[f(A),h(B,-1,_),g(1,B)|C]), p2457_q(B,A).
p2457([["ab"],f(A)],A) :- catch((var(B)), E, (compare(B, C, [C,C|B]))).
sodp_prog(2457, random, [X,Y], p2457(X,Y), [p2457_q/2,p2457/2]).

:- set_prolog_flag(optimise, false).
p2458_q(X,a) :- nonvar(X).
p2458_q(_,f(f(c))).
p2458_q(X,"ab") :- var(X).
p2458(B,f(f(A))) :- A = a, (catch((compare(A, B, g(0,c))), _, (B = A)), p2458_q(B,_)).
sodp_prog(2458, random, [X,Y], p2458(X,Y), [p2458_q/2,p2458/2]).

:- set_prolog_flag(optimise, true).
p2459_q(g(a,b),b) :- true.
p2459_q(g(a,b),g(a,b)).
p2459_q(f(a),f(b)).
p2459(C,1r3) :- findall(A, (true), C).
p2459(B,A) :- (throw(ball(C)), (A = c -> B = [])).
sodp_prog(2459, random, [X,Y], p2459(X,Y), [p2459_q/2,p2459/2]).

:- set_prolog_flag(optimise, true).
p2460_q(f(f(c)),f(b)).
p2460_q(X,f(a)) :- nonvar(X).
p2460(B,_) :- B = C, ((p2460_q(B,B) ; p2460_q(C,_)) -> call((B = 1r3))).
p2460(B,A) :- C = h([-1,f(B)],1,1.5), ((ground(C), p2460_q(B,_)), ((100 mod max_tagged_integer) >= 2.5 *-> p2460_q(a,_) ; p2460_q(A,B))).
p2460(B,-0.0) :- (ignore(((C = g(h(0,C,C),A) -> C = -7r5))), \+ (catch((compare(C, A, "ab")), error(E,_), (p2460_q(B,_))))).
sodp_prog(2460, random, [X,Y], p2460(X,Y), [p2460_q/2,p2460/2]).

:- set_prolog_flag(optimise, true).
p2461_q(g(a,b),1).
p2461_q(1r3,c).
p2461_q(1.0,f(a)).
p2461(A,"ab") :- (C = h('A b',g(B,-7r5),C) ; fail).
p2461(g(_,g(B,1.5)),h(f,f(C),f)) :- p2461_q(B,B).
p2461(g(B,g(A,-0.0)),f(A)) :- p2461_q(A,A).
sodp_prog(2461, random, [X,Y], p2461(X,Y), [p2461_q/2,p2461/2]).

:- set_prolog_flag(optimise, false).
p2462_q([x],a).
p2462_q(g(a,b),f(a)).
p2462(C,B) :- ((p2462_q(_,A) -> float(B) ; (1r3 xor 100000000000000000000) =:= (0 mod B)), p2462_q(C,C)).
p2462(B,A) :- p2462_q(A,A).
p2462(B,A) :- (((C @> "", C = f(B)) ; ((B ** 0) =< truncate(C) -> p2462_q(B,B) ; true)) ; !, catch(((C =:= (B xor C) ; !, p2462_q(_,B))), E, (throw(oops)))).
sodp_prog(2462, random, [X,Y], p2462(X,Y), [p2462_q/2,p2462/2]).

:- set_prolog_flag(optimise, true).
p2463_q(f(a),[]).
p2463_q([],c).
p2463_q(c,_).
p2463_t(A,B) :- msort(A, B).
p2463_t(A,B) :- B = x, throw(f(A,B,_)).
p2463(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2463_t(X,Y), L), E, true).
sodp_prog(2463, exc, [X,Y,E,C,L,Z], p2463(X,Y,E,C,L,Z), [p2463_q/2,p2463/6,p2463_t/2]).

:- set_prolog_flag(optimise, true).
p2464_q(2,Y).
p2464_q([],1).
p2464(A,A) :- (p2464_q(B,_), p2464_q(_,A)).
sodp_prog(2464, random, [X,Y], p2464(X,Y), [p2464_q/2,p2464/2]).

:- set_prolog_flag(optimise, false).
p2465_q([],Y).
p2465_q(f(f(c)),b).
p2465_q(f(b),c) :- !.
p2465_q([x],1.0).
p2465(A,C) :- catch((p2465_q(1,_)), E, (true)).
sodp_prog(2465, random, [X,Y], p2465(X,Y), [p2465_q/2,p2465/2]).

:- set_prolog_flag(optimise, false).
p2466_q(X,1) :- nonvar(X).
p2466_q("ab",1r3) :- true.
p2466_q(f(X),f(b)).
p2466(B,[h(A,B,0)|C]) :- (((2 /\ 3) =\= (0 ^ -1) *-> p2466_q(B,B) ; A is ((A xor A) / (100 rem 2.5))) ; (number(C), p2466_q(f(a),_))).
p2466(C,f(f(f))) :- A = f([1,C|C]), (C =@= 1.5 -> !).
sodp_prog(2466, random, [X,Y], p2466(X,Y), [p2466_q/2,p2466/2]).

:- set_prolog_flag(optimise, true).
p2467_q(c,"ab").
p2467_q(X,Y) :- var(X).
p2467_q(f(f(c)),f(f(c))).
p2467(h(_,_,d),123456789012345678901234567890,0).
p2467(1.0,_,1).
p2467(h(a,b,c),f(f(X)),2).
p2467(g(a,X),h(_,_,d),3).
p2467([H|T],f(b),4) :- !.
sodp_prog(2467, index, [K,V,I,Z], p2467(K,V,I), [p2467_q/2,p2467/3]).

:- set_prolog_flag(optimise, true).
p2468_e(a,a,3).
p2468_e(a,b,1).
p2468_e(b,a,3).
p2468_e(b,b,1).
:- table p2468_t/1, p2468_u/1.
p2468_t(X) :- p2468_e(X,Y,_), tnot(p2468_t(Y)).
p2468_u(X) :- member(X,[a,b]), tnot(p2468_u(X)).
p2468(X,T) :- member(X,[a,b,c,d]), call_delays(p2468_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2468, tabled, [X,T], p2468(X,T), [p2468_e/3,p2468/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2469_d/1.
p2469_d(0).
p2469_d(1).
p2469_d(2).
p2469_d(3).
p2469(L,M) :- findall(R-X, (clause(p2469_d(X), true, R0), ignore(retract(p2469_d(3))), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2469_d(Y), M).
sodp_prog(2469, luv, [L,M], p2469(L,M), [p2469/2]).

:- set_prolog_flag(optimise, false).
p2470(0,A,B,R) :- ((2 >> A) // (7 xor 100)) =< 100, R is (cot((2.5 ^ 10)) - 0).
p2470(1,A,B,R) :- ( R is (B ** 10) -> true ; R = no ).
p2470(2,A,B,R) :- R is e.
p2470(3,A,B,R) :- R is sign(((-5 ** 2) >> cot(A))).
sodp_prog(2470, arith, [N,R], p2470(N,2.5,-1,R), [p2470/4]).

:- set_prolog_flag(optimise, false).
p2471_q(1r3,Y).
p2471_q([],1).
p2471_q(1r3,c) :- fail.
p2471(C,[f(1.5),C]) :- call(((G1 = (p2471_q(B,C), !), call(G1)))).
p2471([h(B,123456789012345678901234567890,2)],C) :- (((!, p2471_q(a,_)), (B = -0.0 -> compare(A, C, f("ab")))), ((true ; C == b) -> p2471_q(A,_) ; (p2471_q(A,C), p2471_q(A,_)))).
sodp_prog(2471, random, [X,Y], p2471(X,Y), [p2471_q/2,p2471/2]).

:- set_prolog_flag(optimise, true).
p2472(X,Y,g(f("ab"),0)) :- Y = a, !.
p2472(X,Y,A) :- X = g([123456789012345678901234567890,C,A|C],f(b)), compare(A, B, B).
sodp_prog(2472, head, [X,_,Z,U,W], p2472(X,_,Z), [p2472/3]).

:- set_prolog_flag(optimise, false).
p2473_e(a,a,3).
:- table p2473_t/2.
p2473_t(X,X) :- p2473_e(X,_,_).
p2473_t(X,Y) :- p2473_t(X,Z), p2473_t(Z,Y).
p2473(L) :- findall(X-Y, (p2473_t(X,Y)), L0), sort(L0, L).
p2473_c(X,Y) :- p2473_t(X,X).
sodp_prog(2473, tabled, [L,M], (p2473(L), findall(X-Y, p2473_c(X,Y), M0), sort(M0,M)), [p2473_e/3,p2473/1]).

:- set_prolog_flag(optimise, false).
p2474_q(1.0,b).
p2474_q(123456789012345678901234567890,Y) :- fail.
p2474_q(X,123456789012345678901234567890) :- nonvar(X).
p2474_q(f(a),[x]) :- fail.
p2474(B,A) :- call(->, p2474_q(B,_), true).
sodp_prog(2474, random, [X,Y], p2474(X,Y), [p2474_q/2,p2474/2]).

:- set_prolog_flag(optimise, true).
p2475_q(1.0,g(a,b)).
p2475_q(_,g(a,b)).
p2475_q(X,a) :- nonvar(X).
p2475_t(A,B) :- atom_length(A, B).
p2475_t(A,B) :- true, A =.. B.
p2475(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2475_t(X,Y), L), E, true).
sodp_prog(2475, exc, [X,Y,E,C,L,Z], p2475(X,Y,E,C,L,Z), [p2475_q/2,p2475/6,p2475_t/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2476_d/1.
p2476_d(0).
p2476_d(1).
p2476_d(2).
p2476(L,M) :- findall(R-X, (clause(p2476_d(X), true, R0), abolish(p2476_d/1), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2476_d(Y), M).
sodp_prog(2476, luv, [L,M], p2476(L,M), [p2476/2]).

:- set_prolog_flag(optimise, false).
p2477_q(1.0,g(a,b)).
p2477_q(f(a),1r3).
p2477(A,C) :- A = f([C,1r3]), (p2477_q(A,B) ; (! -> p2477_q(a,B) ; !)).
p2477(C,g(A,A)) :- p2477_q(C,_).
p2477(B,f(f(B))) :- (((compare(B, B, C) *-> p2477_q(1,C) ; !), (C = C -> A = B ; !)), (findall(A, (p2477_q(f(a),C)), L) ; (C \== C, p2477_q(A,A)))).
sodp_prog(2477, random, [X,Y], p2477(X,Y), [p2477_q/2,p2477/2]).

:- set_prolog_flag(optimise, false).
p2478_q(g(X,X),f(b)).
p2478_q(1.0,f(a)).
p2478_q(1.0,f(f(c))) :- !.
p2478(B,B) :- ((p2478_q(B,A), p2478_q(C,A)), p2478_q(B,A)).
sodp_prog(2478, random, [X,Y], p2478(X,Y), [p2478_q/2,p2478/2]).

:- set_prolog_flag(optimise, true).
p2479_q(g(a,b),1.0).
p2479_q(X,c) :- nonvar(X).
p2479_q(f(b),f(a)).
p2479_q(c,c).
p2479(f(f),B) :- (G1 = (p2479_q(A,A), !), call(G1)).
sodp_prog(2479, random, [X,Y], p2479(X,Y), [p2479_q/2,p2479/2]).

:- set_prolog_flag(optimise, true).
p2480_q(g(X,X),_).
p2480_q([x],123456789012345678901234567890).
p2480_q(c,f(a)).
p2480_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, X = 1, Z = bound), fail.
p2480_i(last,_,_,_,_).
p2480(X,S,C,Ex,Z,L,B) :- catch(p2480_i(X,S,C,Ex,Z), B, true).
sodp_prog(2480, cleanup, [X,S,C,Ex,Z,L,B], p2480(X,S,C,Ex,Z,L,B), [p2480_q/2,p2480/7,p2480_i/5]).

:- set_prolog_flag(optimise, true).
p2481(X,Y,B) :- A = A, !, A \= g(C,g(f,17)), Y = B.
p2481(X,Y,g(B,h(B,C,1))) :- A = g([C,0,123456789012345678901234567890|B],0), 1 > [1], Y = f([B,B]).
sodp_prog(2481, head, [X,1r3,Z,U,W], p2481(X,1r3,Z), [p2481/3]).

:- set_prolog_flag(optimise, true).
p2482_e(b,b,4).
p2482_e(c,b,4).
:- table p2482_t/1, p2482_u/1.
p2482_t(X) :- p2482_e(X,Y,_), tnot(p2482_t(Y)).
p2482_u(a) :- tnot(p2482_u(b)).
p2482_u(b) :- tnot(p2482_u(a)).
p2482_u(c) :- fail.
p2482(X,T) :- member(X,[a,b,c,d]), call_delays(p2482_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2482, tabled, [X,T], p2482(X,T), [p2482_e/3,p2482/2]).

:- set_prolog_flag(optimise, false).
p2483_q(a,c).
p2483_q(1,b).
p2483_q(a,1r3).
p2483_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p2483_q(a,X), exit, throw(from_cleanup)), true, !.
p2483_i(last,_,_,_,_).
p2483(X,S,C,Ex,Z,L,B) :- catch((p2483_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(2483, cleanup, [X,S,C,Ex,Z,L,B], p2483(X,S,C,Ex,Z,L,B), [p2483_q/2,p2483/7,p2483_i/5]).

:- set_prolog_flag(optimise, false).
p2484(0,A,B,R) :- R is 0, R == R, T is R.
p2484(1,A,B,R) :- ( R is inf -> true ; R = no ).
p2484(2,A,B,R) :- R is (((A >> 2) / A) // ((A ** 1) >> (100000000000000000000 mod 0))), R == R, T is R.
sodp_prog(2484, arith, [N,R], p2484(N,-7,-1,R), [p2484/4]).

:- set_prolog_flag(optimise, true).
p2485_q(f(a),1).
p2485_q([x],"ab") :- !.
?=>(p2485([H|T],Z,R), (!, R = c)).
?=>((p2485(1.0,_,R), nonvar(X)), ((R = 1 ; R = 2))).
sodp_prog(2485, qssu, [b,K,R,Z,W], p2485(b,K,R), [p2485_q/2,p2485/3]).

:- set_prolog_flag(optimise, false).
p2486_q(f(f(c)),123456789012345678901234567890).
p2486_q(123456789012345678901234567890,2).
p2486_q(1r3,Y).
p2486(-0.0,A) :- (compare(A, B, C), p2486_q(C,A)).
sodp_prog(2486, random, [X,Y], p2486(X,Y), [p2486_q/2,p2486/2]).

:- set_prolog_flag(optimise, true).
p2487_q(_,2).
p2487_q(b,f(b)) :- fail.
p2487(A,a) :- ((C \=@= g('A b',1), !) *-> findall(B, (!), B) ; p2487_q(A,_)).
p2487(1.5,f(-7r5)) :- catch((p2487_q(1,B)), error(E,_), (p2487_q(f(a),C))).
p2487(-7r5,g(B,1.5)) :- C = g(h(f(C),f(1.5),B),g(-1,f(123456789012345678901234567890))), ((p2487_q(A,A) ; !, (C is nan, 3 < (pi ^ 0))) -> (catch((!), error(E,_), (p2487_q(_,B))), (C = A *-> C = [h(f,A,""),A,[b,'A b']] ; rational(B))) ; ((compare(B, A, f(c)) -> true ; p2487_q(f(a),_)), (p2487_q(f(a),_) ; !, C \=@= A))).
sodp_prog(2487, random, [X,Y], p2487(X,Y), [p2487_q/2,p2487/2]).

:- set_prolog_flag(optimise, false).
p2488_q(g(X,X),2).
p2488_q([X|_],f(f(c))).
p2488_q(g(X,X),2).
p2488("ab",_) :- (B = C -> B = f(C) ; is_list(A)).
p2488(h(-0.0,-7r5,C),B) :- A = f(A), call((((C = f -> A == 'A b'), (p2488_q(C,_) ; A is 0)))).
p2488(A,B) :- throw(ball(A)).
sodp_prog(2488, random, [X,Y], p2488(X,Y), [p2488_q/2,p2488/2]).

:- set_prolog_flag(optimise, true).
p2489(0,A,B,R) :- ( R is (A // gcd(msb(0),0)) -> true ; R = no ).
p2489(1,A,B,R) :- (A /\ e) =:= A, R is (nan + ((1r3 * 2) ** 3)).
p2489(2,A,B,R) :- R is (2.5 div (1 /\ (2.5 / -5))).
p2489(3,A,B,R) :- R is (((inf / -5) ** 0) ** 10).
sodp_prog(2489, arith, [N,R], p2489(N,-7,2,R), [p2489/4]).

:- set_prolog_flag(optimise, false).
:- dynamic p2490_d/1.
p2490_d(0).
p2490_d(1).
p2490(L,M) :- findall(X, (p2490_d(X), ignore(retract(p2490_d(3))), ignore(retract(p2490_d(3)))), L), findall(Y, p2490_d(Y), M).
sodp_prog(2490, luv, [L,M], p2490(L,M), [p2490/2]).

:- set_prolog_flag(optimise, true).
p2491_q(1.0,"ab").
p2491_q(f(f(c)),f(f(c))).
p2491_q(f(X),Y).
p2491_q(g(X,X),[x]).
p2491(h(g(123456789012345678901234567890,A),f(1),1r3),g("ab",[C,a])) :- (throw(ball(_)), \+ ((C == B, p2491_q(1,A)))).
sodp_prog(2491, random, [X,Y], p2491(X,Y), [p2491_q/2,p2491/2]).

:- set_prolog_flag(optimise, true).
p2492_q(X,f(f(c))) :- var(X).
p2492_q(1.0,1.0).
p2492(A,A) :- forall(p2492_q(B,B), ((\+ (A = 1.5) ; (abs(2) >= min(A,nan) ; !, p2492_q(1,C))))).
p2492(B,C) :- C = h(B,B,f(B)), (p2492_q(1,B), compare(C, C, A)).
sodp_prog(2492, random, [X,Y], p2492(X,Y), [p2492_q/2,p2492/2]).

:- set_prolog_flag(optimise, true).
p2493_q(g(X,X),Y).
p2493_q(1r3,a).
p2493_q(f(f(c)),b) :- !.
p2493_q(f(X),Y).
p2493_q(2,123456789012345678901234567890).
p2493(f(a),[a],0) :- !.
p2493(h(a,b,c),g(X,b),1).
sodp_prog(2493, index, [K,V,I,Z], p2493(1,g(a,Z),I), [p2493_q/2,p2493/3]).

:- set_prolog_flag(optimise, false).
p2494_q(g(X,X),f(a)).
p2494_q(123456789012345678901234567890,g(a,b)).
p2494(b,_,R), (X == a ; X == b) => fail.
p2494(a,Z,R), X > 0 => R = X.
p2494(1.0,Z,R), X = Y => fail.
p2494(1.0,a,R), X \== Y => R = yes.
sodp_prog(2494, ssu, [7,K,R,Z,W], p2494(7,K,R), [p2494_q/2,p2494/3]).

:- set_prolog_flag(optimise, true).
p2495_q([],"ab").
p2495_q([x],a).
p2495(B,C) :- (call(',', p2495_q(C,_), !) ; (p2495_q(A,B), (true ; A \= 1))).
p2495(C,A) :- (throw(B), (p2495_q(A,A) -> p2495_q(C,_))).
sodp_prog(2495, random, [X,Y], p2495(X,Y), [p2495_q/2,p2495/2]).

:- set_prolog_flag(optimise, false).
p2496_q(f(f(c)),1).
p2496_q(b,c) :- fail.
p2496_q("ab",[x]).
p2496_q(_,1.0).
p2496(f(f(1)),B) :- (p2496_q(A,_) ; (p2496_q(_,A), p2496_q(B,C))).
sodp_prog(2496, random, [X,Y], p2496(X,Y), [p2496_q/2,p2496/2]).

:- set_prolog_flag(optimise, false).
p2497(0,A,B,R) :- R is -5, R == R, T is R.
p2497(1,A,B,R) :- R is (7 ** -1).
sodp_prog(2497, arith, [N,R], p2497(N,1r3,0.0,R), [p2497/4]).

:- set_prolog_flag(optimise, true).
p2498_q(f(f(c)),[x]).
p2498_q(f(b),"ab").
p2498_q(X,f(a)) :- nonvar(X).
p2498_t(A,B) :- throw(ball(A)).
p2498_t(A,B) :- p2498_q(A,B), A =.. B.
p2498(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2498_t(X,Y), L), E, true).
sodp_prog(2498, exc, [X,Y,E,C,L,Z], p2498(X,Y,E,C,L,Z), [p2498_q/2,p2498/6,p2498_t/2]).

:- set_prolog_flag(optimise, true).
p2499_q(f(f(c)),b).
p2499_q(b,g(a,b)) :- fail.
p2499_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, X = 1, external_exception(Ex), writeq_x = writeq_x), throw(after).
p2499_i(last,_,_,_,_).
p2499(X,S,C,Ex,Z,L,B) :- catch((p2499_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2499, cleanup, [X,S,C,Ex,Z,L,B], p2499(X,S,C,Ex,Z,L,B), [p2499_q/2,p2499/7,p2499_i/5]).

:- set_prolog_flag(optimise, false).
p2500_q(2,_).
p2500_q(f(b),f(b)).
p2500_q(X,2) :- nonvar(X).
p2500_q(_,f(f(c))).
p2500(C,f(B)) :- findall(A, (findall(A, (findall(A, (B = [f('A b'),g(A,C)]), L)), L)), C).
sodp_prog(2500, random, [X,Y], p2500(X,Y), [p2500_q/2,p2500/2]).

:- set_prolog_flag(optimise, false).
p2501(A,B,C) :- catch((nb_current(p2501_k, A), nb_current(p2501_k, B), nb_current(p2501_k, C), A = b), error(E,_), C = e(E)).
p2501(x,y,z).
sodp_prog(2501, global, [A,B,C], p2501(A,B,C), [p2501/3]).

:- set_prolog_flag(optimise, true).
p2502_q([],[]).
p2502_q(b,1) :- fail.
p2502(C,C) :- B = g(f(C),f(1)), ((A is \((C - 3)) *-> p2502_q(C,B) ; C = f) *-> (2.5 =:= min(A,[1]) ; !, p2502_q(_,B)) ; (B is 0, B @=< [[-7r5]|B])).
p2502('A b',C) :- (B = -0.0 -> p2502_q(A,_) ; B =:= (e ^ 1)).
sodp_prog(2502, random, [X,Y], p2502(X,Y), [p2502_q/2,p2502/2]).

:- set_prolog_flag(optimise, false).
p2503_q(_,[x]).
p2503_q(g(a,b),g(a,b)).
p2503_q(g(a,b),1r3).
p2503_q(g(a,b),_).
p2503_q(123456789012345678901234567890,f(f(c))).
p2503(123456789012345678901234567890,a,0).
p2503(1r3,g(X,b),1).
sodp_prog(2503, index, [K,V,I,Z], p2503([],[a,b,c],I), [p2503_q/2,p2503/3]).

:- set_prolog_flag(optimise, true).
p2504(0,A,B,R) :- catch(R is \((max(A,A) >> 7)), error(E,C), R = caught(E,C)).
p2504(1,A,B,R) :- ( R is A -> true ; R = no ).
p2504(2,A,B,R) :- catch(R is min(1,1), error(E,C), R = caught(E,C)).
p2504(3,A,B,R) :- R is 0.
sodp_prog(2504, arith, [N,R], p2504(N,-7,0,R), [p2504/4]).

:- set_prolog_flag(optimise, true).
p2505_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2505_w(_) :- shift(end).
p2505_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p2505_h(K, O) ; Out = [B|O], p2505_h(K, O) ).
p2505(O,Os,E,B) :- (p2505_h(p2505_w([2,1]), O), !).
sodp_prog(2505, shift, [O,Os,E,B], p2505(O,Os,E,B), [p2505/4,p2505_w/1,p2505_h/2]).

:- set_prolog_flag(optimise, false).
p2506_q(1r3,1).
p2506_q(g(X,X),1.0).
p2506_q(_,g(a,b)) :- fail.
p2506_q(g(X,X),"ab").
p2506(b,C) :- (findall(B, (p2506_q(B,_)), L) ; !, (true ; C = g(g(B,C),h(-7r5,B,B)))).
p2506(B,A) :- (\+ ((A xor 7) =< 7) ; ((C / 1) > (random_float_x // 1r3) ; !, !)).
sodp_prog(2506, random, [X,Y], p2506(X,Y), [p2506_q/2,p2506/2]).

:- set_prolog_flag(optimise, false).
p2507_q(b,_).
p2507_q(a,[x]).
p2507_q(f(X),f(b)).
p2507_q(f(b),123456789012345678901234567890).
p2507(f(X),X,0) :- p2507_q(a,_).
p2507(a,[a],1) :- p2507_q(a,_).
p2507(1.0,h(_,_,d),2).
p2507(f(a),f(f(X)),3).
p2507(1r3,b,4) :- true.
sodp_prog(2507, index, [K,V,I,Z], p2507(K,V,I), [p2507_q/2,p2507/3]).

:- set_prolog_flag(optimise, true).
p2508_q(a,c) :- true.
p2508_q(1r3,a).
p2508(A,c) :- (integer(C) -> p2508_q(a,B) ; B = [g(B,'A b')]).
p2508(g(g(A,B),h(123456789012345678901234567890,A,C)),h(f(B),[-9223372036854775808],b)) :- B = 0, ((true, p2508_q(A,C)), (compare(A, A, B) ; (2 - 1) =< -5)).
p2508(A,C) :- p2508_q(B,C).
sodp_prog(2508, random, [X,Y], p2508(X,Y), [p2508_q/2,p2508/2]).

:- set_prolog_flag(optimise, false).
p2509_q(f(a),[x]).
p2509_q(f(X),1.0).
p2509(1,Z,R), atom(X) => (R = 1 ; R = 2).
p2509(b,K,R), (X == a ; X == b) => R = H-T.
sodp_prog(2509, ssu, [[1,2],K,R,Z,W], p2509([1,2],K,R), [p2509_q/2,p2509/3]).

:- set_prolog_flag(optimise, true).
p2510_q(1r3,2).
p2510_q(X,f(b)) :- nonvar(X).
p2510_q("ab",Y) :- !.
p2510_q(f(X),f(f(c))).
p2510(B,B) :- C = C, call(p2510_q, A, B).
p2510(C,C) :- findall(C, (p2510_q(_,_)), A).
sodp_prog(2510, random, [X,Y], p2510(X,Y), [p2510_q/2,p2510/2]).

:- set_prolog_flag(optimise, true).
p2511_t(X,Y) :- f(X,Y) = f(g(Y),1).
p2511(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, false), ( catch(p2511_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(2511, flags, [R,E], p2511(R,E), [p2511/2,p2511_t/2]).

:- set_prolog_flag(optimise, true).
p2512_q([X|_],f(b)).
p2512_q([],g(a,b)).
p2512_q([],a).
p2512(f(X),[a],0) :- p2512_q(a,_).
p2512(123456789012345678901234567890,g(a,X),1).
p2512([H|T],123456789012345678901234567890,2).
sodp_prog(2512, index, [K,V,I,Z], p2512(b,V,I), [p2512_q/2,p2512/3]).

:- set_prolog_flag(optimise, true).
p2513_q([X|_],g(a,b)).
p2513_q(X,a) :- var(X).
p2513_q(g(a,b),f(a)).
p2513(B,0) :- catch(((C = B, p2513_q(_,_))), _, ((fail ; C @=< f([123456789012345678901234567890,B])))).
p2513(A,B) :- A = B, catch((call((fail ; !, p2513_q(C,C)))), _, (call((p2513_q(A,_), !)))).
sodp_prog(2513, random, [X,Y], p2513(X,Y), [p2513_q/2,p2513/2]).

:- set_prolog_flag(optimise, true).
p2514_q(b,1.0) :- !.
p2514_q(1r3,1) :- fail.
p2514_q([X|_],c).
p2514(f(a),1r3,0) :- p2514_q(a,_).
p2514(f(f(X)),_,1).
p2514([a],[],2).
p2514(1,[],3) :- !.
sodp_prog(2514, index, [K,V,I,Z], p2514(f(a),V,I), [p2514_q/2,p2514/3]).

:- set_prolog_flag(optimise, false).
p2515_q(b,g(a,b)).
p2515_q([x],c) :- fail.
p2515_q(a,123456789012345678901234567890).
p2515_q(a,_).
p2515("",a) :- B = f(g(A,f(C))), (findall(C, (p2515_q(1,A)), C) -> (C is 0 ; p2515_q(_,C)) ; (true -> p2515_q(A,B) ; p2515_q(f(a),C))).
sodp_prog(2515, random, [X,Y], p2515(X,Y), [p2515_q/2,p2515/2]).

:- set_prolog_flag(optimise, true).
p2516(0,A,B,R) :- R is (((7 ** 2) ^ 0) /\ succ_x((1 << 10))).
p2516(1,A,B,R) :- ( R is (sqrt((B ** -1)) / sign(-5)) -> true ; R = no ).
sodp_prog(2516, arith, [N,R], p2516(N,100000000000000000000,5,R), [p2516/4]).

:- set_prolog_flag(optimise, true).
p2517_q([X|_],1.0).
p2517_q(f(a),"ab").
p2517(A,[f(C)|C]) :- (! -> A = g(f(1),_)).
p2517(A,B) :- (call(;, p2517_q(A,_), true) ; !, (fail, !)).
p2517(-1,B) :- (catch((B = h(-1,C,B)), _, (B = A)), throw(ball(_))).
sodp_prog(2517, random, [X,Y], p2517(X,Y), [p2517_q/2,p2517/2]).

:- set_prolog_flag(optimise, false).
p2518_q(f(b),f(f(c))) :- !.
p2518_q(b,c).
p2518(_,K,R), X = Y => throw(ball(X)).
p2518([],a,R), integer(X) => R = f(X,Y).
sodp_prog(2518, ssu, ["ab",K,R,Z,W], p2518("ab",K,R), [p2518_q/2,p2518/3]).

:- set_prolog_flag(optimise, false).
p2519_e(c,a,4).
:- table p2519_t/2.
p2519_t(X,Y) :- p2519_e(X,Y,_).
p2519_t(X,Y) :- p2519_t(X,Z), p2519_e(Z,Y,_).
p2519(L) :- findall(X-Y, (p2519_t(X,Y)), L0), sort(L0, L).
p2519_c(X,Y) :- p2519_t(X,b).
sodp_prog(2519, tabled, [L,M], (p2519(L), findall(X-Y, p2519_c(X,Y), M0), sort(M0,M)), [p2519_e/3,p2519/1]).

:- set_prolog_flag(optimise, true).
p2520(X,Y,B) :- A = h(B,h(B,C,b),g(-0.0,[])), X = B, A = h(['A b',C],B,A).
p2520(X,Y,A) :- Y = [f(-9223372036854775808),h(B,-1,""),g(A,C)|C], Y = 1.5, X = g("",h(C,C,A)), C = A.
p2520(X,Y,A) :- X = f(h(1,C,C)).
sodp_prog(2520, head, [[U|W],Y,Z,U,W], p2520([U|W],Y,Z), [p2520/3]).

:- set_prolog_flag(optimise, false).
p2521_q(X,f(a)) :- nonvar(X).
p2521_q(f(X),f(a)).
p2521_q(b,f(a)).
p2521_q(c,f(f(c))) :- true.
p2521(123456789012345678901234567890,a,0) :- p2521_q(a,_).
p2521(b,[],1).
p2521(h(a,b,c),a,2).
p2521([H|T],f(b),3).
p2521(h(_,_,d),1.0,4) :- p2521_q(a,_).
sodp_prog(2521, index, [K,V,I,Z], p2521(K,c,I), [p2521_q/2,p2521/3]).

:- set_prolog_flag(optimise, false).
p2522(0,A,B,R) :- 3 =:= B, R is gcd(1,integer(0)).
p2522(1,A,B,R) :- catch(R is -(A), error(E,C), R = caught(E,C)).
p2522(2,A,B,R) :- R is cot(7).
sodp_prog(2522, arith, [N,R], p2522(N,1,5,R), [p2522/4]).

:- set_prolog_flag(optimise, true).
p2523_q("ab","ab").
p2523_q(123456789012345678901234567890,1r3).
p2523_q(f(X),f(a)) :- fail.
p2523_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; throw(two)), exit, !), true.
p2523_i(last,_,_,_,_).
p2523(X,S,C,Ex,Z,L,B) :- catch(p2523_i(X,S,C,Ex,Z), B, true).
sodp_prog(2523, cleanup, [X,S,C,Ex,Z,L,B], p2523(X,S,C,Ex,Z,L,B), [p2523_q/2,p2523/7,p2523_i/5]).

:- set_prolog_flag(optimise, false).
p2524_e(a,a,4).
p2524_e(a,b,3).
:- table p2524_t/2 as subsumptive.
p2524_t(X,Y) :- p2524_e(X,Y,_).
p2524_t(X,Y) :- p2524_e(X,Z,_), p2524_t(Z,Y).
p2524(L,M) :- findall(x, p2524_t(_,_), L), findall(Y, p2524_t(Y,Y), M0), sort(M0, M).
sodp_prog(2524, tabled, [L,M], p2524(L,M), [p2524_e/3,p2524/2]).

:- set_prolog_flag(optimise, true).
p2525_q([X|_],b) :- fail.
p2525_q("ab",c).
p2525_q(c,2).
p2525(B,C) :- (call((fail ; !, p2525_q(A,_))) ; (p2525_q(B,_) -> p2525_q(_,B))).
sodp_prog(2525, random, [X,Y], p2525(X,Y), [p2525_q/2,p2525/2]).

:- set_prolog_flag(optimise, false).
p2526_q(1,[x]).
p2526_q("ab",f(a)).
p2526_q(f(b),b).
p2526_q(1,g(a,b)).
p2526(A,-0.0) :- B = -1, (((p2526_q(_,C), compare(B, C, C)) *-> p2526_q(A,B) ; (p2526_q(A,A) ; !, C is random_float_x)) *-> ((var(A), C = f(h(C,b,1r3))) ; !, (true ; C = f(g(-9223372036854775808,C)))) ; throw(oops)).
p2526(C,C) :- ((p2526_q(1,_), C = A) *-> (0 =< (2 /\ [1]) ; p2526_q(f(a),A)) ; findall(C, (p2526_q(f(a),B)), C)).
sodp_prog(2526, random, [X,Y], p2526(X,Y), [p2526_q/2,p2526/2]).

:- set_prolog_flag(optimise, true).
p2527(A,B,C) :- catch((nb_setval(p2527_k, f([123456789012345678901234567890])), nb_delete(p2527_k), C = [], nb_setval(p2527_k, A)), error(E,_), C = e(E)).
p2527(x,y,z).
sodp_prog(2527, global, [A,B,C], p2527(A,B,C), [p2527/3]).

:- set_prolog_flag(optimise, false).
p2528_q(1,1.0).
p2528_q(c,"ab") :- !.
p2528_q([X|_],[]).
p2528_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p2528_q(a,X), external_exception(Ex), !), fail.
p2528_i(last,_,_,_,_).
p2528(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2528_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2528, cleanup, [X,S,C,Ex,Z,L,B], p2528(X,S,C,Ex,Z,L,B), [p2528_q/2,p2528/7,p2528_i/5]).

:- set_prolog_flag(optimise, false).
p2529_q(1.0,1).
p2529_q(f(a),f(a)).
p2529_q(2,f(f(c))).
p2529_t(A,B) :- atom_length(A, B).
p2529_t(A,B) :- true, number_codes(A, "3x").
p2529(X,Y,E,C,L,Z) :- catch((p2529_t(X,Y), fail ; X = after), error(E, context(C,_)), true).
sodp_prog(2529, exc, [X,Y,E,C,L,Z], p2529(X,Y,E,C,L,Z), [p2529_q/2,p2529/6,p2529_t/2]).

:- set_prolog_flag(optimise, true).
p2530_q([],"ab") :- !.
p2530_q(_,c).
p2530_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, fail, throw(from_cleanup)), fail.
p2530_i(last,_,_,_,_).
p2530(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2530_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2530, cleanup, [X,S,C,Ex,Z,L,B], p2530(X,S,C,Ex,Z,L,B), [p2530_q/2,p2530/7,p2530_i/5]).

:- set_prolog_flag(optimise, true).
p2531_q(c,f(b)) :- true.
p2531_q(123456789012345678901234567890,1r3).
p2531_q([],[x]) :- fail.
p2531_q(X,[]) :- nonvar(X).
p2531(17,[]) :- A = _, (((p2531_q(f(a),C) -> A is max((2.5 /\ 2),min(C,3)) ; e =\= A) -> call(p2531_q, B, B) ; call((B = f('A b')))), ((compare(C, A, h(A,b,f)), !) *-> \+ (C is min(inf,(1 /\ A))) ; (p2531_q(a,_) -> p2531_q(f(a),_)))).
p2531(B,A) :- findall(A, (A @< C), L).
sodp_prog(2531, random, [X,Y], p2531(X,Y), [p2531_q/2,p2531/2]).

:- set_prolog_flag(optimise, false).
p2532_q(X,g(a,b)) :- var(X).
p2532_q(g(a,b),Y).
p2532_q(f(X),123456789012345678901234567890).
p2532(B,A) :- findall(A, ((true, compare(C, A, B))), C).
sodp_prog(2532, random, [X,Y], p2532(X,Y), [p2532_q/2,p2532/2]).

:- set_prolog_flag(optimise, true).
p2533_q(a,Y).
p2533_q(X,"ab") :- var(X).
p2533(f(a),_,R), X = Y => throw(ball(X)).
p2533(b,Z,R), integer(X) => p2533_q(X,R).
p2533(_,a,R), p2533_q(X,_) => !, R = c.
sodp_prog(2533, ssu, [1.0,K,R,Z,W], p2533(1.0,K,R), [p2533_q/2,p2533/3]).

:- set_prolog_flag(optimise, true).
p2534_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2534_w(_) :- true.
p2534_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p2534_h(K, O) ; Out = [B|O], p2534_h(K, O) ).
p2534(O,Os,E,B) :- catch(p2534_h(p2534_w([a,f(B),a]), O), E, true).
sodp_prog(2534, shift, [O,Os,E,B], p2534(O,Os,E,B), [p2534/4,p2534_w/1,p2534_h/2]).

:- set_prolog_flag(optimise, false).
p2535_q(123456789012345678901234567890,f(b)).
p2535_q("ab",[]).
p2535(f(f(B)),B) :- (! -> B = -9223372036854775808 ; (-5 rem C) =:= A).
p2535(B,g([],"")) :- B = g(g(123456789012345678901234567890,A),1), (nonvar(A), p2535_q(_,C)).
p2535(c,g(A,f([]))) :- A = [f(g(B,B)),f(g(-1,A)),-7r5], (((C is 3 ; p2535_q(B,_)) ; (p2535_q(_,C) -> C = -1 ; fail)), (findall(A, (A is 2.5), L), (p2535_q(1,C), B is (-(B) ^ 0)))).
sodp_prog(2535, random, [X,Y], p2535(X,Y), [p2535_q/2,p2535/2]).

:- set_prolog_flag(optimise, true).
p2536_q(123456789012345678901234567890,f(a)).
p2536_q(X,f(f(c))) :- var(X).
p2536_q(g(a,b),a).
p2536_t(A,B) :- functor(A, B, 3).
p2536_t(A,B) :- true, msort(A, B).
p2536(X,Y,E,C,L,Z) :- catch(p2536_t(X,Y), nomatch, true).
sodp_prog(2536, exc, [X,Y,E,C,L,Z], p2536(X,Y,E,C,L,Z), [p2536_q/2,p2536/6,p2536_t/2]).

:- set_prolog_flag(optimise, true).
p2537_e(a,a,5).
p2537_e(b,a,2).
p2537_e(b,c,2).
p2537_e(d,b,2).
p2537_e(d,c,4).
:- table p2537_t/1, p2537_u/1.
p2537_t(X) :- p2537_e(X,Y,_), tnot(p2537_t(Y)).
p2537_u(a) :- tnot(p2537_u(b)).
p2537_u(b) :- tnot(p2537_u(a)).
p2537_u(c) :- true.
p2537(X,T) :- member(X,[a,b,c,d]), call_delays(p2537_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2537, tabled, [X,T], p2537(X,T), [p2537_e/3,p2537/2]).

:- set_prolog_flag(optimise, true).
p2538_q(a,f(a)).
p2538_q(f(b),123456789012345678901234567890).
p2538_q(f(X),123456789012345678901234567890).
p2538_q(f(b),Y).
p2538([g(-7r5,_),'A b'],B) :- findall(B, (call((float(A)))), B).
p2538(B,f(f(c))) :- throw(oops).
p2538(C,['A b'|C]) :- B = f(a), (p2538_q(A,A), p2538_q(f(a),B)).
sodp_prog(2538, random, [X,Y], p2538(X,Y), [p2538_q/2,p2538/2]).

:- set_prolog_flag(optimise, false).
p2539_e(c,d,3).
p2539_e(d,a,1).
:- table p2539_t/2.
p2539_t(X,X) :- p2539_e(X,_,_).
p2539_t(X,Y) :- p2539_t(X,Z), p2539_t(Z,Y).
p2539(L) :- findall(X-Y, (p2539_t(X,Y)), L0), sort(L0, L).
p2539_c(X,Y) :- p2539_t(X,b).
sodp_prog(2539, tabled, [L,M], (p2539(L), findall(X-Y, p2539_c(X,Y), M0), sort(M0,M)), [p2539_e/3,p2539/1]).

:- set_prolog_flag(optimise, false).
p2540_q(g(a,b),_).
p2540_q(X,"ab") :- var(X).
p2540_q([x],1).
p2540_q(f(X),"ab").
p2540(B,C) :- (((!, p2540_q(a,B)), (p2540_q(a,A) -> C = [A] ; !)) ; \+ ((number(B) -> B >= 100 ; compare(B, A, 1.0)))).
p2540(g(g(B,2),1.0),-7r5) :- call(((\+ (B is (-5 xor (7 ** 1))) -> p2540_q(A,_) ; p2540_q(B,A)))).
sodp_prog(2540, random, [X,Y], p2540(X,Y), [p2540_q/2,p2540/2]).

:- set_prolog_flag(optimise, false).
p2541_q(_,[]).
p2541_q(X,123456789012345678901234567890) :- nonvar(X).
p2541_q([],a) :- !.
p2541_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, member(X,[1,2,3]), exception(Ex), !), true, !.
p2541_i(last,_,_,_,_).
p2541(X,S,C,Ex,Z,L,B) :- catch(p2541_i(X,S,C,Ex,Z), B, true).
sodp_prog(2541, cleanup, [X,S,C,Ex,Z,L,B], p2541(X,S,C,Ex,Z,L,B), [p2541_q/2,p2541/7,p2541_i/5]).

:- set_prolog_flag(optimise, true).
p2542_q([X|_],_).
p2542_q(f(a),_).
p2542_q(2,_) :- !.
p2542_q("ab",a).
p2542_q(f(b),Y).
p2542_q(1r3,2).
p2542(123456789012345678901234567890,g(a,X),0).
p2542(f(X),123456789012345678901234567890,1) :- !.
p2542(b,h(_,_,d),2).
sodp_prog(2542, index, [K,V,I,Z], p2542(K,V,I), [p2542_q/2,p2542/3]).

:- set_prolog_flag(optimise, false).
p2543_e(b,c,2).
p2543_e(c,b,4).
p2543_e(c,d,4).
p2543_e(d,c,4).
p2543_e(d,d,4).
:- table p2543_t/2.
p2543_t(X,X) :- p2543_e(X,_,_).
p2543_t(X,Y) :- p2543_t(X,Z), p2543_e(Z,Y,_).
p2543(L) :- findall(X-Y, (p2543_t(X,Y)), L0), sort(L0, L).
p2543_c(X,Y) :- p2543_t(X,b).
sodp_prog(2543, tabled, [L,M], (p2543(L), findall(X-Y, p2543_c(X,Y), M0), sort(M0,M)), [p2543_e/3,p2543/1]).

:- set_prolog_flag(optimise, false).
p2544_q(f(f(c)),a).
p2544_q(X,c) :- nonvar(X).
p2544_q(_,[]).
p2544_q(123456789012345678901234567890,f(f(c))).
p2544([],A) :- ((call((!)) -> (7 =< (B /\ 7) -> ! ; compare(B, B, _)) ; p2544_q(B,B)), (findall(C, (!), B) ; !, (B is (1.5 // 2) ; !, A = g(C,g(A,B))))).
sodp_prog(2544, random, [X,Y], p2544(X,Y), [p2544_q/2,p2544/2]).

:- set_prolog_flag(optimise, false).
p2545_q(f(X),[x]).
p2545_q(123456789012345678901234567890,a).
p2545_q(1r3,123456789012345678901234567890).
p2545(A,h([_,_],C,C)) :- (catch((!), ball(E), (p2545_q(1,_))), (p2545_q(B,C) ; p2545_q(C,A))).
p2545(A,C) :- call((fail ; !, p2545_q(B,B))).
p2545([],A) :- C = f(f(1)), (findall(B, (B is ((B mod A) /\ 7)), B) ; (p2545_q(C,C) ; !, B = A)).
sodp_prog(2545, random, [X,Y], p2545(X,Y), [p2545_q/2,p2545/2]).

:- set_prolog_flag(optimise, false).
p2546_q([],1).
p2546_q(_,1.0).
p2546_q(f(b),2).
p2546(C,C) :- \+ (A = g(f(C),"ab")).
sodp_prog(2546, random, [X,Y], p2546(X,Y), [p2546_q/2,p2546/2]).

:- set_prolog_flag(optimise, false).
p2547_q(f(f(c)),[x]) :- true.
p2547_q(_,b) :- true.
p2547_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), C, Z = bound), X == 1.
p2547_i(last,_,_,_,_).
p2547(X,S,C,Ex,Z,L,B) :- catch(once(p2547_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2547, cleanup, [X,S,C,Ex,Z,L,B], p2547(X,S,C,Ex,Z,L,B), [p2547_q/2,p2547/7,p2547_i/5]).

:- set_prolog_flag(optimise, true).
p2548_q(123456789012345678901234567890,123456789012345678901234567890).
p2548_q(123456789012345678901234567890,f(f(c))).
p2548_q(X,1.0) :- nonvar(X).
p2548_q(a,f(a)).
p2548(B,f(A)) :- C = h(-1,[h(A,A,123456789012345678901234567890),g(-9223372036854775808,B),[-7r5,'A b',A]],g([],123456789012345678901234567890)), throw(ball(A)).
sodp_prog(2548, random, [X,Y], p2548(X,Y), [p2548_q/2,p2548/2]).

:- set_prolog_flag(optimise, false).
p2549_q(1r3,f(b)).
p2549_q([],[]).
p2549_q([x],2).
p2549(B,B) :- (findall(A, (C is 0), C) ; (1 > (B << 2), p2549_q(C,A))).
p2549([h(A,C,A),f(1.5)],B) :- B = f(C), ((C = h([-9223372036854775808,A|C],f(A),B) ; compare(B, A, g(C,A))) ; (compare(A, A, g(B,C)), true)).
sodp_prog(2549, random, [X,Y], p2549(X,Y), [p2549_q/2,p2549/2]).

:- set_prolog_flag(optimise, true).
p2550(A,B,C) :- catch((nb_setval(p2550_k2, c), b_getval(p2550_k2, B), nb_delete(p2550_k), b_getval(p2550_k, A)), error(E,_), C = e(E)).
p2550(x,y,z).
sodp_prog(2550, global, [A,B,C], p2550(A,B,C), [p2550/3]).

:- set_prolog_flag(optimise, true).
p2551_q(X,1.0) :- nonvar(X).
p2551_q([x],f(a)).
p2551_q(g(a,b),_).
p2551(A,B) :- findall(B, ((p2551_q(a,_), !)), L).
sodp_prog(2551, random, [X,Y], p2551(X,Y), [p2551_q/2,p2551/2]).

:- set_prolog_flag(optimise, false).
p2552(X,Y,A) :- msb(7) >= (-5 / 0), X = h(-9223372036854775808,f(B),g(A,A)).
p2552(X,Y,A) :- X = h(f(_),f(1.5),1.5), A = [[B,A,B],2|A], C @< B, X = c.
p2552(X,Y,B) :- !, A = h(B,A,f(B)).
sodp_prog(2552, head, [g(h(a,"",-9223372036854775808),1.5),Y,Z,U,W], p2552(g(h(a,"",-9223372036854775808),1.5),Y,Z), [p2552/3]).

:- set_prolog_flag(optimise, false).
p2553(0,A,B,R) :- R is random_float_x, R == R, T is R.
p2553(1,A,B,R) :- R is 0.
sodp_prog(2553, arith, [N,R], p2553(N,1,2,R), [p2553/4]).

:- set_prolog_flag(optimise, true).
p2554(0,A,B,R) :- R is 2.5.
p2554(1,A,B,R) :- ( R is B -> true ; R = no ).
sodp_prog(2554, arith, [N,R], p2554(N,a,0.0,R), [p2554/4]).

:- set_prolog_flag(optimise, true).
p2555_q(_,a).
p2555_q(1,"ab") :- !.
p2555_q(a,f(f(c))) :- !.
p2555_q(f(f(c)),Y).
p2555_q(f(X),f(a)).
p2555(h(a,b,c),b,0) :- p2555_q(a,_).
p2555([],123456789012345678901234567890,1).
p2555(123456789012345678901234567890,[a,b|T],2) :- p2555_q(a,_).
sodp_prog(2555, index, [K,V,I,Z], p2555(a,b,I), [p2555_q/2,p2555/3]).

:- set_prolog_flag(optimise, false).
p2556_q(a,Y) :- true.
p2556_q(_,f(a)).
p2556(a,a,R), nonvar(X) => R = X.
?=>((p2556(X,a,R), integer(X)), (!, R = c)).
sodp_prog(2556, qssu, [g(1,2),K,R,Z,W], p2556(g(1,2),K,R), [p2556_q/2,p2556/3]).

:- set_prolog_flag(optimise, true).
p2557_q(a,_) :- !.
p2557_q(2,[x]).
p2557_q([X|_],g(a,b)) :- fail.
p2557_q("ab",f(f(c))) :- fail.
p2557(f(B),h(h(1.0,-1,c),f(c),h(B,B,B))) :- C = 1, (B = [B|C] ; p2557_q(f(a),B)).
sodp_prog(2557, random, [X,Y], p2557(X,Y), [p2557_q/2,p2557/2]).

:- set_prolog_flag(optimise, true).
p2558_q(c,1).
p2558_q([X|_],b) :- true.
p2558(a,_,R), X \== Y => p2558_q(X,R).
p2558(g(X,X),Z,R), integer(X) => p2558_q(X,R).
sodp_prog(2558, ssu, [a,K,R,Z,W], p2558(a,K,R), [p2558_q/2,p2558/3]).

:- set_prolog_flag(optimise, false).
p2559_q(f(a),1).
p2559_q("ab","ab").
p2559(g(-1,[A,""]),B) :- ((true ; p2559_q(C,_)) ; throw(ball(A))).
sodp_prog(2559, random, [X,Y], p2559(X,Y), [p2559_q/2,p2559/2]).

:- set_prolog_flag(optimise, true).
p2560_q(1,f(b)) :- !.
p2560_q(b,1.0).
p2560_q(a,b) :- fail.
p2560([[17,C,1r3],B,[-9223372036854775808,A,A]|A],C) :- p2560_q(B,_).
sodp_prog(2560, random, [X,Y], p2560(X,Y), [p2560_q/2,p2560/2]).

:- set_prolog_flag(optimise, true).
p2561(X,Y,B) :- Y = f([]).
p2561(X,Y,A) :- Y = [A].
sodp_prog(2561, head, [f(f(2)),g(U,W),Z,U,W], p2561(f(f(2)),g(U,W),Z), [p2561/3]).

:- set_prolog_flag(optimise, false).
p2562_q(f(b),1).
p2562_q(b,1.0).
p2562_q(_,b).
p2562(A,A) :- ((call((min(0,3) > 2)) -> (!, B is float((100000000000000000000 * -5))) ; (min(2,C) =\= 0 -> B = B ; A = g(g(C,'A b'),C))), ((B is max(-5,(100000000000000000000 * 0)) ; !, p2562_q(C,B)) -> (fail, p2562_q(f(a),B)))).
sodp_prog(2562, random, [X,Y], p2562(X,Y), [p2562_q/2,p2562/2]).

:- set_prolog_flag(optimise, false).
p2563_q(2,b) :- !.
p2563_q([],1.0).
p2563_q(1,Y) :- !.
p2563_t(A,B) :- msort(A, B).
p2563_t(A,B) :- p2563_q(A,B), arg(x, A, B).
p2563(X,Y,E,C,L,Z) :- catch(catch(p2563_t(X,Y), error(E, context(C,_)), throw(again(x))), again(Z), true).
sodp_prog(2563, exc, [X,Y,E,C,L,Z], p2563(X,Y,E,C,L,Z), [p2563_q/2,p2563/6,p2563_t/2]).

:- set_prolog_flag(optimise, true).
p2564_e(a,a,2).
p2564_e(a,b,5).
p2564_e(b,b,4).
:- table p2564_t(+,+,max).
p2564_t(X,Y,D) :- p2564_e(X,Y,D).
p2564(L) :- findall(X-Y-D, p2564_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2564, tabled, [L], p2564(L), [p2564_e/3,p2564/1]).

:- set_prolog_flag(optimise, true).
p2565_q(1r3,f(a)) :- fail.
p2565_q([x],g(a,b)).
p2565_q(f(b),1).
p2565_q(f(f(c)),1).
p2565([h(B,1.5,-7r5),g(_,B)],C) :- C = A, \+ (B \== h(f([]),f(2),C)).
sodp_prog(2565, random, [X,Y], p2565(X,Y), [p2565_q/2,p2565/2]).

:- set_prolog_flag(optimise, true).
p2566_q(g(X,X),a).
p2566_q(X,[x]) :- var(X).
p2566_q(g(a,b),b) :- true.
p2566_q("ab",c).
p2566(B,[g(_,A),g(A,-7r5),C|B]) :- (!, !).
p2566(A,B) :- (\+ ((p2566_q(a,B) ; C = g(f(B),f(C)))), ((true, p2566_q(B,A)) ; call((p2566_q(C,_), !)))).
p2566(B,-9223372036854775808) :- (C = [[1.0,"",B|A],g(2,B),h("ab",C,a)|A] ; p2566_q(f(a),A)).
sodp_prog(2566, random, [X,Y], p2566(X,Y), [p2566_q/2,p2566/2]).

:- set_prolog_flag(optimise, false).
p2567_q([x],1r3).
p2567_q(c,c) :- fail.
p2567_q([x],c) :- true.
p2567_q(f(X),[x]) :- var(X).
p2567(A,B) :- (B = f(C), p2567_q(1,B)).
sodp_prog(2567, random, [X,Y], p2567(X,Y), [p2567_q/2,p2567/2]).

:- set_prolog_flag(optimise, true).
p2568_q([X|_],1r3) :- fail.
p2568_q(g(a,b),b).
p2568("ab",K,R), X == a => R = H-T.
p2568([],Z,R), X > 0 => R = H-T.
sodp_prog(2568, ssu, [Z,K,R,Z,W], p2568(Z,K,R), [p2568_q/2,p2568/3]).

:- set_prolog_flag(optimise, true).
p2569(X,Y,[["",f(a),C]]) :- X = f(g(123456789012345678901234567890,-0.0)), compare(C, A, [-9223372036854775808|B]), A = f, Y = [f(C)].
p2569(X,Y,g([['A b',B,A],A|C],g(g(A,1),""))) :- A = -7r5, X = h(C,g(1.5,a),C), !, X = g(f(-1),-9223372036854775808), is_list(B).
p2569(X,Y,C) :- X = f(h(_,C,"")), Y = f([-7r5,2,B|A]), A @> f(f(A)).
sodp_prog(2569, head, [[U|W],g(U,W),Z,U,W], p2569([U|W],g(U,W),Z), [p2569/3]).

:- set_prolog_flag(optimise, false).
p2570(X,Y,B) :- Y = B, A @=< g(h(C,A,A),f(1.5)), Y = g(b,f(C)).
p2570(X,Y,A) :- X = f(f(B)), B is \(gcd([1],A)).
p2570(X,Y,B) :- Y = g(-7r5,B), A = C, !.
sodp_prog(2570, head, [X,Y,Z,U,W], p2570(X,Y,Z), [p2570/3]).

:- set_prolog_flag(optimise, false).
p2571_q(f(b),f(b)).
p2571_q(X,c) :- nonvar(X).
p2571_q(1r3,2).
p2571_q(f(a),1).
p2571_q(X,123456789012345678901234567890) :- nonvar(X).
p2571_q(b,1.0).
p2571([H|T],f(f(X)),0).
p2571(1r3,h(a,b,c),1) :- !.
p2571([H|T],f(a),2).
p2571(f(X),_,3).
sodp_prog(2571, index, [K,V,I,Z], p2571(a,V,I), [p2571_q/2,p2571/3]).

:- set_prolog_flag(optimise, false).
p2572(X,Y,g(f(f('A b')),B)) :- A is ("a" << 2), Y = [f(A),f(17),f(C)], X = f(f(B)).
p2572(X,Y,B) :- ground(C), A = "", !, A = a.
sodp_prog(2572, head, [X,Y,Z,U,W], p2572(X,Y,Z), [p2572/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p2573_d/1.
p2573_d(0).
p2573_d(1).
p2573(L,M) :- findall(R-X, (clause(p2573_d(X), true, R0), abolish(p2573_d/1), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2573_d(Y), M).
sodp_prog(2573, luv, [L,M], p2573(L,M), [p2573/2]).

:- set_prolog_flag(optimise, true).
p2574_q(c,b).
p2574_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), exception(Ex), writeq_x = writeq_x), true.
p2574_i(last,_,_,_,_).
p2574(X,S,C,Ex,Z,L,B) :- catch(p2574_i(X,S,C,Ex,Z), B, true).
sodp_prog(2574, cleanup, [X,S,C,Ex,Z,L,B], p2574(X,S,C,Ex,Z,L,B), [p2574_q/2,p2574/7,p2574_i/5]).

:- set_prolog_flag(optimise, false).
p2575_q(_,2).
p2575_q(1,[]).
p2575(B,A) :- (findall(C, (p2575_q(1,A)), A) ; !, (p2575_q(C,A), C = C)).
sodp_prog(2575, random, [X,Y], p2575(X,Y), [p2575_q/2,p2575/2]).

:- set_prolog_flag(optimise, false).
p2576_q(g(a,b),[]) :- fail.
p2576_q(f(X),f(f(c))).
p2576_q("ab",[x]).
p2576_q([X|_],"ab").
p2576_q(123456789012345678901234567890,f(a)).
p2576_q(_,"ab").
p2576(X,[a],0) :- p2576_q(a,_).
p2576(f(b),1r3,1).
p2576([a],g(X,b),2) :- !.
sodp_prog(2576, index, [K,V,I,Z], p2576(K,V,I), [p2576_q/2,p2576/3]).

:- set_prolog_flag(optimise, false).
p2577_q(f(b),c).
p2577_q(f(X),c).
p2577_q(f(f(c)),f(a)) :- true.
p2577(A,f(h(0,C,C))) :- B = h(f(g(-0.0,1)),h("ab",f("ab"),h(B,f,b)),f(g(-0.0,B))), (p2577_q(A,_) -> call(',', p2577_q(A,_), !) ; ((true ; p2577_q(f(a),C)) ; (true -> A is 0 ; B = h(C,f(A),g(A,A))))).
p2577(A,C) :- (p2577_q(C,C) ; !, true).
sodp_prog(2577, random, [X,Y], p2577(X,Y), [p2577_q/2,p2577/2]).

:- set_prolog_flag(optimise, false).
p2578(X,Y,B) :- Y = g(1r3,f(C)), X = C.
p2578(X,Y,A) :- A = f(f(-0.0)), Y = -9223372036854775808, A = g("ab",A).
sodp_prog(2578, head, [X,Y,Z,U,W], p2578(X,Y,Z), [p2578/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p2579_d/1.
p2579_d(0).
p2579_d(1).
p2579_w(0) :- !.
p2579_w(N) :- ( p2579_d(_), retract(p2579_d(0)), fail ; true ), M is N - 1, p2579_w(M).
p2579(L,M) :- p2579_w(2), findall(Y, p2579_d(Y), L), M = x.
sodp_prog(2579, luv, [L,M], p2579(L,M), [p2579/2]).

:- set_prolog_flag(optimise, true).
p2580_q([X|_],f(f(c))) :- !.
p2580_q(f(X),1r3) :- var(X).
p2580_q([],123456789012345678901234567890).
p2580_q([X|_],f(f(c))).
p2580(C,[B,h(C,A,17),C|C]) :- B = B, (call(p2580_q, B, B), (B = f(f(B)), A = g(f([]),f(A)))).
p2580(C,f(f(-7r5))) :- p2580_q(B,B).
sodp_prog(2580, random, [X,Y], p2580(X,Y), [p2580_q/2,p2580/2]).

:- set_prolog_flag(optimise, true).
p2581_q(1,f(f(c))).
p2581_q(f(f(c)),123456789012345678901234567890).
p2581_q(f(a),"ab").
p2581_q([],[]) :- true.
p2581(f(f(a)),B) :- B = 1.5, throw(ball(B)).
sodp_prog(2581, random, [X,Y], p2581(X,Y), [p2581_q/2,p2581/2]).

:- set_prolog_flag(optimise, false).
p2582(X,Y,B) :- A = [A], B is 2, A = A, Y = g([B],g(A,B)).
p2582(X,Y,C) :- A = B, !.
sodp_prog(2582, head, [X,h(_,g(1r3,2),[c,123456789012345678901234567890,1.5]),Z,U,W], p2582(X,h(_,g(1r3,2),[c,123456789012345678901234567890,1.5]),Z), [p2582/3]).

:- set_prolog_flag(optimise, false).
p2583(X,Y,A) :- X = f(f).
p2583(X,Y,B) :- !, A = g(B,B), A = c.
p2583(X,Y,B) :- A = h(f('A b'),f(A),17), compare(A, C, -1), Y = f(h(C,C,B)).
sodp_prog(2583, head, [f(U),b,Z,U,W], p2583(f(U),b,Z), [p2583/3]).

:- set_prolog_flag(optimise, false).
p2584_q(123456789012345678901234567890,_) :- true.
p2584_q(c,2).
p2584([A|A],[_,C,c|C]) :- findall(A, ((C \= b, C = f(h(b,B,B)))), L).
sodp_prog(2584, random, [X,Y], p2584(X,Y), [p2584_q/2,p2584/2]).

:- set_prolog_flag(optimise, true).
p2585_e(a,a,4).
p2585_e(a,b,5).
p2585_e(b,c,3).
:- table p2585_t/2.
p2585_t(X,X) :- p2585_e(X,_,_).
p2585_t(X,Y) :- p2585_e(X,Z,_), p2585_t(Z,Y).
p2585(L) :- findall(X-Y, (p2585_t(X,Y)), L0), sort(L0, L).
p2585_c(X,Y) :- p2585_t(a,a).
sodp_prog(2585, tabled, [L,M], (p2585(L), findall(X-Y, p2585_c(X,Y), M0), sort(M0,M)), [p2585_e/3,p2585/1]).

:- set_prolog_flag(optimise, false).
p2586_q(f(b),f(b)).
p2586_q(g(a,b),Y).
?=>(p2586(X,_,R), (true)).
p2586(b,K,R), atom(X) => R = X.
sodp_prog(2586, qssu, ["ab",K,R,Z,W], p2586("ab",K,R), [p2586_q/2,p2586/3]).

:- set_prolog_flag(optimise, true).
p2587_e(a,c,2).
p2587_e(c,b,5).
p2587_e(c,d,4).
p2587_e(d,a,2).
:- table p2587_t/2.
p2587_t(X,Y) :- p2587_e(X,Y,_).
p2587_t(X,Y) :- p2587_e(X,Z,_), p2587_t(Z,Y).
p2587(L) :- findall(X-Y, (p2587_t(X,Y)), L0), sort(L0, L).
p2587_c(X,Y) :- p2587_t(X,b).
sodp_prog(2587, tabled, [L,M], (p2587(L), findall(X-Y, p2587_c(X,Y), M0), sort(M0,M)), [p2587_e/3,p2587/1]).

:- set_prolog_flag(optimise, false).
p2588_q(1r3,2).
p2588_q([x],1r3) :- !.
p2588_q(1r3,Y) :- !.
p2588(17,h(f(_),[],1.0)) :- \+ (p2588_q(C,_)).
sodp_prog(2588, random, [X,Y], p2588(X,Y), [p2588_q/2,p2588/2]).

:- set_prolog_flag(optimise, true).
p2589(0,A,B,R) :- R is B.
p2589(1,A,B,R) :- catch(R is 100, error(E,C), R = caught(E,C)).
sodp_prog(2589, arith, [N,R], p2589(N,2.5,-1,R), [p2589/4]).

:- set_prolog_flag(optimise, false).
p2590(0,A,B,R) :- R is (0 xor msb(cot(A))), R == R, T is R.
p2590(1,A,B,R) :- A =< A, R is ("a" /\ (integer(B) >> 0)).
sodp_prog(2590, arith, [N,R], p2590(N,100000000000000000000,2,R), [p2590/4]).

:- set_prolog_flag(optimise, true).
p2591_q([],_) :- fail.
p2591_q(1.0,[]).
p2591_q(X,2) :- nonvar(X).
p2591_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, fail, !, Z = bound), !.
p2591_i(last,_,_,_,_).
p2591(X,S,C,Ex,Z,L,B) :- catch((p2591_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(2591, cleanup, [X,S,C,Ex,Z,L,B], p2591(X,S,C,Ex,Z,L,B), [p2591_q/2,p2591/7,p2591_i/5]).

:- set_prolog_flag(optimise, true).
p2592_e(a,a,1).
p2592_e(a,b,2).
:- table p2592_t/1, p2592_u/1.
p2592_t(X) :- p2592_e(X,Y,_), tnot(p2592_t(Y)).
p2592_u(a) :- tnot(p2592_u(b)).
p2592_u(b) :- tnot(p2592_u(a)).
p2592_u(c) :- true.
p2592(X,T) :- member(X,[a,b,c,d]), call_delays(p2592_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2592, tabled, [X,T], p2592(X,T), [p2592_e/3,p2592/2]).

:- set_prolog_flag(optimise, false).
p2593_q([X|_],123456789012345678901234567890).
p2593_q([X|_],f(f(c))) :- !.
p2593_q(2,f(b)).
p2593(f(b),"ab",0).
p2593(f(X),f(b),1).
sodp_prog(2593, index, [K,V,I,Z], p2593([],[a,b,c],I), [p2593_q/2,p2593/3]).

:- set_prolog_flag(optimise, false).
p2594_q(1.0,[]) :- fail.
p2594_q([X|_],g(a,b)) :- !.
p2594_q(1,1).
p2594_t(A,B) :- throw(f(A,B,_)).
p2594_t(A,B) :- A = 1, B is 1/0.
p2594(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2594_t(X,Y), L), E, true).
sodp_prog(2594, exc, [X,Y,E,C,L,Z], p2594(X,Y,E,C,L,Z), [p2594_q/2,p2594/6,p2594_t/2]).

:- set_prolog_flag(optimise, true).
p2595_q(1r3,a).
p2595_q(f(X),b) :- fail.
p2595_q([X|_],f(a)).
p2595_q(1,g(a,b)).
p2595(B,B) :- (catch(((p2595_q(A,B), ground(B))), error(E,_), (call((C @> f('A b'))))) *-> throw(A) ; (findall(C, (true), B), \+ (B = [[C|C],B]))).
p2595(-1,A) :- ((B = f *-> C = f(g(B,-9223372036854775808)) ; (-5 // B) < min(C,B)) *-> p2595_q(A,A) ; findall(C, (!), L)).
p2595(h("ab",f(A),f(C)),B) :- A = h(-1,a,f(A)), ((p2595_q(B,A) *-> fail ; p2595_q(1,A)), p2595_q(C,_)).
sodp_prog(2595, random, [X,Y], p2595(X,Y), [p2595_q/2,p2595/2]).

:- set_prolog_flag(optimise, false).
p2596_q(X,1.0) :- nonvar(X).
p2596_q(2,[x]).
p2596_q(_,g(a,b)).
p2596(C,1.0) :- B = b, ((! ; B \== []), p2596_q(B,B)).
p2596(g(-7r5,[C|C]),f(A)) :- A = f(-0.0), call((B =< (1 ** 10))).
p2596(g(g(A,B),g(f,B)),1r3) :- ((p2596_q(_,_) -> p2596_q(1,C)) ; catch((!), _, (p2596_q(_,A)))).
sodp_prog(2596, random, [X,Y], p2596(X,Y), [p2596_q/2,p2596/2]).

:- set_prolog_flag(optimise, true).
p2597_q(1.0,[]).
p2597_q([x],c).
p2597_q(b,1).
p2597_q(g(a,b),b).
p2597(h(a,b,c),[],0).
p2597(f(b),1r3,1) :- !.
p2597(1r3,[a,b|T],2) :- p2597_q(a,_).
p2597(h(a,b,c),a,3).
p2597(f(f(X)),123456789012345678901234567890,4).
sodp_prog(2597, index, [K,V,I,Z], p2597(1,f(a),I), [p2597_q/2,p2597/3]).

:- set_prolog_flag(optimise, true).
p2598_e(a,a,2).
p2598_e(a,b,3).
p2598_e(b,a,5).
p2598_e(b,b,4).
:- table p2598_t/2 as subsumptive.
p2598_t(X,Y) :- p2598_e(X,Y,_).
p2598_t(X,Y) :- p2598_e(X,Z,_), p2598_t(Z,Y).
p2598(L,M) :- findall(x, p2598_t(a,_), L), findall(Y, p2598_t(Y,Y), M0), sort(M0, M).
sodp_prog(2598, tabled, [L,M], p2598(L,M), [p2598_e/3,p2598/2]).

:- set_prolog_flag(optimise, true).
p2599_q(X,f(a)) :- var(X).
p2599_q(a,b).
p2599(g(X,Y),a,R), (X == a ; X == b) => R = H-T.
?=>((p2599([],Z,R), atom(X)), (throw(ball(X)))).
p2599(g(X,Y),a,R), atom(X) => true.
?=>((p2599([H|T],K,R), X \== Y), (!, R = c)).
sodp_prog(2599, qssu, [g(1,1),K,R,Z,W], p2599(g(1,1),K,R), [p2599_q/2,p2599/3]).

:- set_prolog_flag(optimise, false).
p2600_q(b,Y).
p2600_q(f(a),f(f(c))).
p2600_q("ab",_).
p2600_t(A,B) :- p2600_q(A,B).
p2600_t(A,B) :- p2600_q(A,B), call(A).
p2600(X,Y,E,C,L,Z) :- catch(catch(p2600_t(X,Y), ball(E), throw(again(x))), again(Z), true).
sodp_prog(2600, exc, [X,Y,E,C,L,Z], p2600(X,Y,E,C,L,Z), [p2600_q/2,p2600/6,p2600_t/2]).

:- set_prolog_flag(optimise, false).
p2601_q([x],123456789012345678901234567890).
p2601_q(b,[]).
p2601_q(g(X,X),f(f(c))) :- nonvar(X).
p2601(123456789012345678901234567890,g(a,X),0) :- true.
p2601([a,b|T],[],1).
sodp_prog(2601, index, [K,V,I,Z], p2601(h(Z,b,d),"ab",I), [p2601_q/2,p2601/3]).

:- set_prolog_flag(optimise, true).
p2602_q(b,2).
p2602_q(b,1).
p2602_q(f(a),g(a,b)).
p2602_q([x],1r3).
p2602(b,1.0,0) :- true.
p2602([],[a],1) :- p2602_q(a,_).
p2602(a,h(_,_,d),2).
sodp_prog(2602, index, [K,V,I,Z], p2602(K,f(a),I), [p2602_q/2,p2602/3]).

:- set_prolog_flag(optimise, true).
p2603_q(123456789012345678901234567890,Y).
p2603_q([x],Y).
p2603(g(X,Y),a,R), integer(X) => !, R = c.
?=>((p2603(1.0,a,R), nonvar(X)), (fail)).
p2603(g(X,X),_,R), X \== Y => p2603_q(X,R).
?=>((p2603(X,Z,R), integer(X)), (R = H-T)).
sodp_prog(2603, qssu, [g(Z,W),K,R,Z,W], p2603(g(Z,W),K,R), [p2603_q/2,p2603/3]).

:- set_prolog_flag(optimise, false).
p2604_e(a,a,1).
p2604_e(b,b,3).
:- table p2604_t/2 as subsumptive.
p2604_t(X,Y) :- p2604_e(X,Y,_).
p2604_t(X,Y) :- p2604_e(X,Z,_), p2604_t(Z,Y).
p2604(L,M) :- findall(x, p2604_t(_,b), L), findall(Y, p2604_t(a,b), M0), sort(M0, M).
sodp_prog(2604, tabled, [L,M], p2604(L,M), [p2604_e/3,p2604/2]).

:- set_prolog_flag(optimise, true).
p2605_q(b,2).
p2605_q(a,[]).
p2605(A,A) :- (p2605_q(f(a),A), C =@= g(h(A,-1,B),A)).
sodp_prog(2605, random, [X,Y], p2605(X,Y), [p2605_q/2,p2605/2]).

:- set_prolog_flag(optimise, false).
p2606_q("ab",1r3).
p2606_q([],_) :- !.
p2606_q(g(X,X),c).
p2606_q(c,1r3).
p2606([],f(a),0).
p2606(f(a),g(X,b),1).
p2606(f(f(X)),b,2) :- p2606_q(a,_).
sodp_prog(2606, index, [K,V,I,Z], p2606(f(f(c)),f(f(c)),I), [p2606_q/2,p2606/3]).

:- set_prolog_flag(optimise, true).
p2607_q(1.0,b).
p2607_q(f(X),g(a,b)) :- true.
p2607_q(f(f(c)),[x]) :- fail.
p2607(f(f(B)),C) :- (p2607_q(A,A) ; ((B = g(A,f(1r3)), A is ((random_float_x / B) + min(2.5,3))) *-> call((true)) ; (p2607_q(1,C), true))).
p2607(f(-9223372036854775808),B) :- findall(C, ((true, C is (sqrt(max_tagged_integer) / (A / -5)))), C).
p2607(C,A) :- A = g(f(f(_)),f(g(B,A))), ((findall(C, (p2607_q(1,B)), L) ; (A = g(f(B),f("ab")), B = f(b))), (findall(B, (B = -1), B) ; !, (! ; !, B == g(h(A,A,A),B)))).
sodp_prog(2607, random, [X,Y], p2607(X,Y), [p2607_q/2,p2607/2]).

:- set_prolog_flag(optimise, true).
p2608_q(f(X),1).
p2608_q(c,1.0).
p2608_q(b,_).
p2608_q("ab",1r3).
p2608(B,A) :- A = h(h(B,h(C,1r3,A),A),f,f([B,C|B])), p2608_q(B,C).
sodp_prog(2608, random, [X,Y], p2608(X,Y), [p2608_q/2,p2608/2]).

:- set_prolog_flag(optimise, false).
p2609_q(X,_) :- var(X).
p2609_q(f(f(c)),1r3).
p2609("ab",a,R) => R = H-T.
p2609(X,_,R), integer(X) => p2609_q(X,R).
sodp_prog(2609, ssu, [1.0,K,R,Z,W], p2609(1.0,K,R), [p2609_q/2,p2609/3]).

:- set_prolog_flag(optimise, false).
p2610(A,B,C) :- catch((( nb_setval(p2610_k2, f(A)), fail ; true ), b_setval(p2610_k2, f("ab")), C = ""), error(E,_), C = e(E)).
p2610(x,y,z).
sodp_prog(2610, global, [A,B,C], p2610(A,B,C), [p2610/3]).

:- set_prolog_flag(optimise, true).
p2611_q(2,f(f(c))).
p2611_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; X = 2), C, fail), X == 1.
p2611_i(last,_,_,_,_).
p2611(X,S,C,Ex,Z,L,B) :- catch((p2611_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(2611, cleanup, [X,S,C,Ex,Z,L,B], p2611(X,S,C,Ex,Z,L,B), [p2611_q/2,p2611/7,p2611_i/5]).

:- set_prolog_flag(optimise, false).
p2612(A,B,C) :- catch((nb_current(p2612_k2, A), b_getval(p2612_k2, B), nb_delete(p2612_k2)), error(E,_), C = e(E)).
p2612(x,y,z).
sodp_prog(2612, global, [A,B,C], p2612(A,B,C), [p2612/3]).

:- set_prolog_flag(optimise, true).
p2613_q(g(a,b),1.0) :- fail.
p2613_q(f(X),a).
p2613(B,[g(A,1)]) :- A = B, ((findall(A, (p2613_q(B,B)), L), (!, !)) -> p2613_q(A,B) ; p2613_q(C,_)).
p2613(g(g(_,B),[A]),A) :- (true -> ! ; !).
sodp_prog(2613, random, [X,Y], p2613(X,Y), [p2613_q/2,p2613/2]).

:- set_prolog_flag(optimise, false).
p2614(X,Y,C) :- Y = f(B), X = f(1).
p2614(X,Y,g(f(f(B)),B)) :- string(B), X = [g(-9223372036854775808,C),[B,""]], !.
sodp_prog(2614, head, [[U|W],Y,Z,U,W], p2614([U|W],Y,Z), [p2614/3]).

:- set_prolog_flag(optimise, false).
p2615(A,B,C) :- catch((( b_setval(p2615_k, f(A)), fail ; true ), b_setval(p2615_k, f(f(B))), nb_current(p2615_k2, C)), error(E,_), C = e(E)).
p2615(x,y,z).
sodp_prog(2615, global, [A,B,C], p2615(A,B,C), [p2615/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p2616_d/1.
p2616_d(0).
p2616_d(1).
p2616(L,M) :- findall(X, (p2616_d(X), true, true), L), findall(Y, p2616_d(Y), M).
sodp_prog(2616, luv, [L,M], p2616(L,M), [p2616/2]).

:- set_prolog_flag(optimise, false).
p2617_q(f(a),1.0).
p2617_q([x],g(a,b)).
p2617(B,A) :- (7 =\= gcd(0,3) -> 2 > 7 ; !).
p2617("",g(f(-1),g(C,b))) :- catch((p2617_q(C,B)), error(E,_), ((fail, C = ""))).
sodp_prog(2617, random, [X,Y], p2617(X,Y), [p2617_q/2,p2617/2]).

:- set_prolog_flag(optimise, false).
p2618(X,Y,g(f(1),1.0)) :- compare(B, C, f(A)), X = C, A = [f(17),h(C,-0.0,A)], A = f(-7r5).
p2618(X,Y,B) :- X = f(g(A,C)), A = h(h(1.5,A,c),[B,A],[B|A]), X = B, 0 =< A.
p2618(X,Y,'A b') :- !, Y = 2, (B xor 1.5) < -5.
sodp_prog(2618, head, [f(U),Y,Z,U,W], p2618(f(U),Y,Z), [p2618/3]).

:- set_prolog_flag(optimise, false).
p2619_q(a,_).
p2619_q(f(X),123456789012345678901234567890).
p2619_q(f(f(c)),[]).
p2619(C,C) :- ((! ; compare(B, B, 1.5)) ; !, p2619_q(B,_)).
p2619(C,h(g(B,1),123456789012345678901234567890,g(a,2))) :- C = [[[a,B,1.0|C],B|C],B], ((p2619_q(a,C), is_list(A)) -> (C = [] -> B = [b|C]) ; call((B = A))).
p2619(C,B) :- (((B \= [f(C),g('A b',C),A] ; p2619_q(B,B)), (rational(A), p2619_q(A,_))), call(((!, p2619_q(1,B))))).
sodp_prog(2619, random, [X,Y], p2619(X,Y), [p2619_q/2,p2619/2]).

:- set_prolog_flag(optimise, true).
p2620_e(a,a,2).
p2620_e(b,a,3).
p2620_e(c,b,3).
:- table p2620_t/1, p2620_u/1.
p2620_t(X) :- p2620_e(X,Y,_), tnot(p2620_t(Y)).
p2620_u(a) :- tnot(p2620_u(b)).
p2620_u(b) :- tnot(p2620_u(a)).
p2620_u(c) :- tnot(p2620_u(a)).
p2620(X,T) :- member(X,[a,b,c,d]), call_delays(p2620_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2620, tabled, [X,T], p2620(X,T), [p2620_e/3,p2620/2]).

:- set_prolog_flag(optimise, false).
p2621_q([x],1r3).
p2621_q(a,_).
p2621_q(X,[x]) :- var(X).
p2621_q([],c) :- true.
p2621(C,C) :- C = 1, (p2621_q(f(a),A) -> A = f(C) ; p2621_q(f(a),A)).
sodp_prog(2621, random, [X,Y], p2621(X,Y), [p2621_q/2,p2621/2]).

:- set_prolog_flag(optimise, true).
p2622(0,A,B,R) :- 100 < 2, R is min(msb((2 div A)),(max(0,-5) ** 2)).
p2622(1,A,B,R) :- (A * B) =< ((A // B) ** 1), R is min(0,(sign(inf) ^ 1)).
p2622(2,A,B,R) :- R is (0 // (gcd(B,100000000000000000000) rem min(3,3))).
p2622(3,A,B,R) :- R is ((3 ** 0) /\ ((A ** 3) div (B ** -1))).
sodp_prog(2622, arith, [N,R], p2622(N,2.5,2,R), [p2622/4]).

:- set_prolog_flag(optimise, false).
p2623_q(f(a),_) :- !.
p2623_q(X,f(b)) :- var(X).
p2623_q(X,b) :- var(X).
p2623(C,[f(C)]) :- B = f(g(f(A),f(b))), (!, !).
p2623("",C) :- A = [], (p2623_q(A,A) *-> once((call((true)))) ; p2623_q(A,A)).
p2623(C,A) :- B = h(h(123456789012345678901234567890,h(17,C,C),f(17)),17,f(17)), (findall(B, (A = B), C), findall(C, (A = g(B,[A,C|A])), C)).
sodp_prog(2623, random, [X,Y], p2623(X,Y), [p2623_q/2,p2623/2]).

:- set_prolog_flag(optimise, false).
p2624_e(a,a,4).
p2624_e(a,c,4).
p2624_e(b,b,4).
:- table p2624_t/1, p2624_u/1.
p2624_t(X) :- p2624_e(X,Y,_), tnot(p2624_t(Y)).
p2624_u(a) :- tnot(p2624_u(b)).
p2624_u(b) :- tnot(p2624_u(a)).
p2624_u(c) :- undefined.
p2624(X,T) :- member(X,[a,b,c,d]), call_delays(p2624_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(2624, tabled, [X,T], p2624(X,T), [p2624_e/3,p2624/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p2625_d/1.
p2625_d(0).
p2625_d(1).
p2625_d(2).
p2625(L,M) :- findall(R-X, (clause(p2625_d(X), true, R0), retract(p2625_d(2)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2625_d(Y), M).
sodp_prog(2625, luv, [L,M], p2625(L,M), [p2625/2]).

:- set_prolog_flag(optimise, false).
p2626_q([X|_],1r3).
p2626_q(g(X,X),f(b)).
p2626_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, fail, throw(from_cleanup)), X > 1.
p2626_i(last,_,_,_,_).
p2626(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p2626_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(2626, cleanup, [X,S,C,Ex,Z,L,B], p2626(X,S,C,Ex,Z,L,B), [p2626_q/2,p2626/7,p2626_i/5]).

:- set_prolog_flag(optimise, false).
p2627_q(f(a),2).
p2627_q(f(a),"ab").
p2627_q(f(f(c)),123456789012345678901234567890).
p2627_q(f(b),"ab") :- !.
p2627_q(1r3,f(a)).
p2627(h(_,_,d),f(a),0) :- true.
p2627(f(b),f(X),1).
p2627("ab",a,2) :- true.
sodp_prog(2627, index, [K,V,I,Z], p2627(K,V,I), [p2627_q/2,p2627/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p2628_d/1.
p2628_d(0).
p2628_d(1).
p2628_d(2).
p2628_d(3).
p2628(X,M) :- p2628_d(X), retract(p2628_d(2)), findall(Y, p2628_d(Y), M).
sodp_prog(2628, luv, [L,M], p2628(L,M), [p2628/2]).

:- set_prolog_flag(optimise, false).
p2629_q([x],2).
p2629_q(f(X),_).
p2629_q(g(a,b),c) :- true.
p2629([H|T],f(b),0).
p2629([a,b|T],[H|T],1).
p2629(f(a),123456789012345678901234567890,2).
sodp_prog(2629, index, [K,V,I,Z], p2629([],f(a),I), [p2629_q/2,p2629/3]).

:- set_prolog_flag(optimise, true).
p2630_q([x],"ab").
p2630_q(X,g(a,b)) :- var(X).
p2630_q(2,2).
p2630_q(b,f(b)).
p2630_q(X,f(b)) :- nonvar(X).
p2630(h(_,_,d),1r3,0).
p2630([a,b|T],g(a,X),1).
p2630(f(X),h(a,b,c),2) :- p2630_q(a,_).
p2630(f(b),h(_,_,d),3).
sodp_prog(2630, index, [K,V,I,Z], p2630(a,V,I), [p2630_q/2,p2630/3]).

:- set_prolog_flag(optimise, false).
p2631_q([],2).
p2631_q([x],2).
p2631_q(b,b).
p2631_t(A,B) :- throw(ball(A)).
p2631_t(A,B) :- B = x, atom_codes(A, B).
p2631(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2631_t(X,Y), L), E, true).
sodp_prog(2631, exc, [X,Y,E,C,L,Z], p2631(X,Y,E,C,L,Z), [p2631_q/2,p2631/6,p2631_t/2]).

:- set_prolog_flag(optimise, true).
p2632(X,Y,h(f(-7r5),[-0.0,h(C,1,B)|A],g(g(C,_),h(-9223372036854775808,A,C)))) :- X = A, X = h(a,h(A,1,'A b'),2), B = B, A = f.
p2632(X,Y,B) :- Y = -1, A = g(f,g(1r3,C)).
sodp_prog(2632, head, [[U|W],g(U,W),Z,U,W], p2632([U|W],g(U,W),Z), [p2632/3]).

:- set_prolog_flag(optimise, false).
p2633_q(f(X),b).
p2633_q(1r3,_).
p2633_q(f(b),b).
p2633_q(b,1) :- !.
p2633(B,g([B,A,C|B],g(C,1.5))) :- (((true, !), \+ (C == f(C))), ((p2633_q(a,_) ; (100 xor B) > C) -> (compare(C, B, f(C)) -> p2633_q(B,B) ; B is sign(abs(100))) ; p2633_q(B,A))).
p2633(A,[g([],-0.0),["",-9223372036854775808,A],f(-9223372036854775808)]) :- (!, !).
sodp_prog(2633, random, [X,Y], p2633(X,Y), [p2633_q/2,p2633/2]).

:- set_prolog_flag(optimise, true).
p2634(0,A,B,R) :- R is (1 // truncate(sqrt("a"))).
p2634(1,A,B,R) :- R is 3, R == R, T is R.
p2634(2,A,B,R) :- B > ((3 << -1) rem -5), R is (100000000000000000000 * ((1 * 3) >> (100 div 0))).
p2634(3,A,B,R) :- R is -(B).
sodp_prog(2634, arith, [N,R], p2634(N,a,0.0,R), [p2634/4]).

:- set_prolog_flag(optimise, false).
p2635(0,A,B,R) :- R is abs((max(B,A) ** -1)).
p2635(1,A,B,R) :- R is 100.
p2635(2,A,B,R) :- ( R is (-5 rem (0 - 0)) -> true ; R = no ).
sodp_prog(2635, arith, [N,R], p2635(N,-7,-1,R), [p2635/4]).

:- set_prolog_flag(optimise, false).
p2636_q(_,c) :- fail.
p2636_q(X,1.0) :- nonvar(X).
p2636_q([],f(f(c))).
p2636_t(A,B) :- call(A).
p2636_t(A,B) :- true, must_be(integer, A).
p2636(X,Y,E,C,L,Z) :- catch(findall(X-Y, p2636_t(X,Y), L), E, true).
sodp_prog(2636, exc, [X,Y,E,C,L,Z], p2636(X,Y,E,C,L,Z), [p2636_q/2,p2636/6,p2636_t/2]).

:- set_prolog_flag(optimise, true).
p2637_q(f(X),Y).
p2637_q(f(f(c)),g(a,b)).
p2637_q(f(a),[]).
p2637(f(f(1.0)),g(A,h(A,A,A))) :- (true *-> p2637_q(_,B) ; B @< 0).
p2637(A,h(g(A,A),f(0),[B,C])) :- (p2637_q(C,B) ; (p2637_q(B,C) -> (C = g(g(A,C),f("ab")) ; compound(B)))).
p2637(f(g(A,C)),A) :- ((throw(ball(_)), (p2637_q(_,_), C = A)) -> (catch((true), _, (!)), (true, A = 1.5)) ; ((p2637_q(1,C), C = C) ; !, throw(ball(_)))).
sodp_prog(2637, random, [X,Y], p2637(X,Y), [p2637_q/2,p2637/2]).

:- set_prolog_flag(optimise, false).
p2638_q(123456789012345678901234567890,[x]).
p2638_q(g(a,b),1r3) :- fail.
p2638_q("ab",[x]).
p2638(17,f(h(A,'A b',-1))) :- ((B = [A] ; p2638_q(_,_)), \+ (C = h(_,h(C,A,"ab"),f(-0.0)))).
sodp_prog(2638, random, [X,Y], p2638(X,Y), [p2638_q/2,p2638/2]).

:- set_prolog_flag(optimise, false).
p2639_q(123456789012345678901234567890,c) :- fail.
p2639_q(123456789012345678901234567890,c).
p2639_q(g(X,X),b).
p2639_q(f(X),f(f(c))) :- nonvar(X).
p2639(A,C) :- ((p2639_q(1,A), p2639_q(B,B)), (p2639_q(1,B), C = [_,b|C])).
p2639(g(g(A,""),f(A)),[_,h([],A,C)|C]) :- catch((\+ (throw(ball(_)))), E, (findall(C, ((!, true)), C))).
sodp_prog(2639, random, [X,Y], p2639(X,Y), [p2639_q/2,p2639/2]).
