% ORIGINAL: generated programs of test_s13oddprog_10_swipl.jl (written by s13oddprog_gen.py, seed 20261230).
:- style_check(-singleton).
:- style_check(-discontiguous).

:- set_prolog_flag(optimise, false).
p2970(0,A,B,R) :- R is (1 mod (B mod (100 mod 0))).
p2970(1,A,B,R) :- R is gcd((7 * -(-5)),(e * (1 * 0))).
p2970(2,A,B,R) :- ((1.5 * B) * (A * inf)) =< truncate(7), R is 2.5.
sodp_prog(2970, arith, [N,R], p2970(N,3,-1,R), [p2970/4]).

:- set_prolog_flag(optimise, false).
p2971_q(1r3,f(a)) :- true.
p2971_q(f(f(c)),2).
p2971_q(f(b),1.0).
p2971_q(123456789012345678901234567890,1.0).
p2971(f(A),A) :- A = g(C,g(h(C,123456789012345678901234567890,""),1.5)), p2971_q(A,A).
sodp_prog(2971, random, [X,Y], p2971(X,Y), [p2971_q/2,p2971/2]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, atom).
p2972("ab", X) :- X = "cd".
p2972(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(2972, flags, [A,B], p2972(A,B), [p2972/2]).

:- set_prolog_flag(optimise, true).
p2973_q(f(f(c)),123456789012345678901234567890).
p2973_q(1r3,_).
p2973(B,A) :- catch((max(100000000000000000000,2) =:= 2), _, (p2973_q(f(a),A))).
p2973(C,-7r5) :- ((true, fail) ; (C = h(A,f(B),-1) ; p2973_q(A,C))).
p2973(A,f(g(b,2))) :- call(',', p2973_q(C,_), !).
sodp_prog(2973, random, [X,Y], p2973(X,Y), [p2973_q/2,p2973/2]).

:- set_prolog_flag(optimise, false).
p2974_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2974_w(_) :- throw(end).
p2974_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p2974_h(K, O) ; Out = [B|O], p2974_h(K, O) ).
p2974(O,Os,E,B) :- findall(x, p2974_h(p2974_w([1,2,3]), O), Os).
sodp_prog(2974, shift, [O,Os,E,B], p2974(O,Os,E,B), [p2974/4,p2974_w/1,p2974_h/2]).

:- set_prolog_flag(optimise, false).
p2975_e(a,a,4).
p2975_e(c,b,4).
p2975_e(c,c,3).
:- table p2975_t/2 as subsumptive.
p2975_t(X,Y) :- p2975_e(X,Y,_).
p2975_t(X,Y) :- p2975_e(X,Z,_), p2975_t(Z,Y).
p2975(L,M) :- findall(x, p2975_t(_,_), L), findall(Y, p2975_t(b,Y), M0), sort(M0, M).
sodp_prog(2975, tabled, [L,M], p2975(L,M), [p2975_e/3,p2975/2]).

:- set_prolog_flag(optimise, false).
p2976_q([x],[x]).
p2976_q(f(X),_).
p2976(c,C) :- catch((C is 3), ball(E), (A = [C,f(B),1])).
p2976(2,C) :- throw(ball(C)).
p2976(1.0,C) :- findall(C, (call(((p2976_q(B,A), A = A)))), L).
sodp_prog(2976, random, [X,Y], p2976(X,Y), [p2976_q/2,p2976/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2977_d/1.
p2977_d(0).
p2977(X,M) :- p2977_d(X), retractall(p2977_d(_)), findall(Y, p2977_d(Y), M).
sodp_prog(2977, luv, [L,M], p2977(L,M), [p2977/2]).

:- set_prolog_flag(optimise, true).
p2978(X,Y,C) :- X = c, A = -7r5.
p2978(X,Y,A) :- !, Y = B, compare(A, B, f(C)), A = A, Y = f([-9223372036854775808,B,A|B]).
sodp_prog(2978, head, [[U|W],Y,Z,U,W], p2978([U|W],Y,Z), [p2978/3]).

:- set_prolog_flag(optimise, false).
p2979_q("ab",_).
p2979_q("ab",f(a)).
p2979(A,g([B,A],1.0)) :- (p2979_q(B,B) ; compare(A, B, g(1.5,A))).
p2979(B,A) :- call(->, p2979_q(B,_), true).
p2979(h(17,f(C),f(-0.0)),C) :- (p2979_q(_,C) ; p2979_q(B,A)).
sodp_prog(2979, random, [X,Y], p2979(X,Y), [p2979_q/2,p2979/2]).

:- set_prolog_flag(optimise, false).
p2980_e(a,b,5).
p2980_e(b,d,2).
p2980_e(c,c,2).
p2980_e(d,a,2).
p2980_e(d,b,2).
p2980_e(d,d,3).
:- table p2980_t/2.
p2980_t(X,X) :- p2980_e(X,_,_).
p2980_t(X,Y) :- p2980_e(X,Z,_), p2980_t(Z,Y).
p2980(L) :- findall(X-Y, (p2980_t(X,Y)), L0), sort(L0, L).
p2980_c(X,Y) :- p2980_t(a,Y).
sodp_prog(2980, tabled, [L,M], (p2980(L), findall(X-Y, p2980_c(X,Y), M0), sort(M0,M)), [p2980_e/3,p2980/1]).

:- set_prolog_flag(optimise, true).
p2981_q(c,f(b)) :- !.
p2981_q([],1r3) :- !.
p2981_q(c,1r3) :- fail.
p2981_q([x],1).
p2981_q(f(b),b).
p2981(123456789012345678901234567890,[],0) :- true.
p2981(X,_,1) :- !.
sodp_prog(2981, index, [K,V,I,Z], p2981("ab",f(Z),I), [p2981_q/2,p2981/3]).

:- set_prolog_flag(optimise, false).
p2982_q(_,a).
p2982_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, (X = 1 ; throw(two)), fail, fail), true, !.
p2982_i(last,_,_,_,_).
p2982(X,S,C,Ex,Z,L,B) :- catch(once(p2982_i(X,S,C,Ex,Z)), B, true).
sodp_prog(2982, cleanup, [X,S,C,Ex,Z,L,B], p2982(X,S,C,Ex,Z,L,B), [p2982_q/2,p2982/7,p2982_i/5]).

:- set_prolog_flag(optimise, false).
p2983_q(f(b),[]).
p2983_q(a,"ab") :- true.
p2983(A,C) :- (catch(((ground(B) -> B is (3 mod \(C)))), _, ((! ; !, p2983_q(1,B)))) *-> (findall(C, ((2.5 ^ -1) > (A mod "a")), L), (p2983_q(_,B) -> true)) ; (call((B = A)), (p2983_q(a,_), p2983_q(C,B)))).
p2983(f(f(B)),C) :- ((\+ (C = "ab") -> (B = [f(B),[B,C,a],f(-0.0)] ; !, fail) ; catch((p2983_q(f(a),C)), E, (A is 1))) -> (throw(oops) ; p2983_q(C,B))).
sodp_prog(2983, random, [X,Y], p2983(X,Y), [p2983_q/2,p2983/2]).

:- set_prolog_flag(optimise, true).
p2984_q(X,1) :- var(X).
p2984_q(X,c) :- nonvar(X).
p2984_q(f(f(c)),"ab").
p2984_q(X,"ab") :- var(X).
p2984(A,[17,g(C,B),f(-9223372036854775808)|C]) :- ((A = 1 -> p2984_q(a,A) ; p2984_q(_,A)) ; (B is ((1 xor 2) div (B ** 3)) *-> B = 'A b' ; C is 100)).
sodp_prog(2984, random, [X,Y], p2984(X,Y), [p2984_q/2,p2984/2]).

:- set_prolog_flag(optimise, true).
p2985(A,B,C) :- catch((b_getval(p2985_k, A), nb_current(p2985_k, B), nb_setval(p2985_k, g([1r3,C|C],C))), error(E,_), C = e(E)).
p2985(x,y,z).
sodp_prog(2985, global, [A,B,C], p2985(A,B,C), [p2985/3]).

:- set_prolog_flag(optimise, false).
p2986_q("ab",[]) :- !.
p2986_q("ab",a).
p2986_q(X,123456789012345678901234567890) :- var(X).
p2986_q(1r3,1r3).
p2986(A,A) :- (call(p2986_q, A, A), p2986_q(A,_)).
p2986(C,f([1,2|C])) :- B = A, p2986_q(C,A).
p2986(g([A,b],g(A,_)),B) :- A = f, catch((ignore(((nonvar(A) *-> 100 =:= (1 + 100) ; p2986_q(B,B))))), E, (((compare(C, C, [A]) *-> p2986_q(B,C) ; p2986_q(1,B)) -> (p2986_q(a,B) -> p2986_q(B,_) ; A \=@= -1) ; (C is (0 rem 1) -> C = C ; !)))).
sodp_prog(2986, random, [X,Y], p2986(X,Y), [p2986_q/2,p2986/2]).

:- set_prolog_flag(optimise, false).
p2987_q(1.0,123456789012345678901234567890).
p2987_q(b,f(f(c))).
p2987_q(f(a),1).
p2987(-9223372036854775808,A) :- throw(ball(_)).
p2987(A,B) :- (forall(p2987_q(A,B), (C is integer((3 << 10)))) *-> (is_list(C) -> compare(A, A, B) ; B = b) ; catch((compare(A, B, f(B))), ball(E), (p2987_q(_,C)))).
p2987(A,A) :- call((!)).
sodp_prog(2987, random, [X,Y], p2987(X,Y), [p2987_q/2,p2987/2]).

:- set_prolog_flag(optimise, true).
p2988_e(a,a,5).
p2988_e(a,b,2).
p2988_e(b,a,4).
:- table p2988_t(+,+,max).
p2988_t(X,Y,D) :- p2988_e(X,Y,D).
p2988(L) :- findall(X-Y-D, p2988_t(X,Y,D), L0), msort(L0, L).
sodp_prog(2988, tabled, [L], p2988(L), [p2988_e/3,p2988/1]).

:- set_prolog_flag(optimise, true).
p2989_q(2,1r3).
p2989_q(g(X,X),123456789012345678901234567890).
p2989_q(f(a),f(b)) :- true.
p2989_q(1.0,f(b)).
p2989(1.0,-1) :- ((p2989_q(B,_) ; throw(oops)), ((compare(A, C, "ab") ; !, C = A) *-> (C = 17 -> compare(C, B, B) ; !) ; throw(ball(_)))).
p2989(A,g(f(""),g(A,b))) :- C = g(g(f([]),C),1r3), call((p2989_q(C,_), !)).
sodp_prog(2989, random, [X,Y], p2989(X,Y), [p2989_q/2,p2989/2]).

:- set_prolog_flag(optimise, true).
p2990_e(a,b,3).
p2990_e(b,a,1).
p2990_e(d,a,1).
p2990_e(d,c,4).
:- table p2990_t/2.
p2990_t(X,X) :- p2990_e(X,_,_).
p2990_t(X,Y) :- p2990_e(X,Z,_), p2990_t(Z,Y).
p2990(L) :- findall(X-Y, (p2990_t(X,Y)), L0), sort(L0, L).
p2990_c(X,Y) :- p2990_t(X,X).
sodp_prog(2990, tabled, [L,M], (p2990(L), findall(X-Y, p2990_c(X,Y), M0), sort(M0,M)), [p2990_e/3,p2990/1]).

:- set_prolog_flag(optimise, false).
p2991_q(g(a,b),b).
p2991_q(f(a),f(b)).
p2991(A,C) :- C = -7r5, throw(C).
p2991(C,C) :- A = [1r3,h(C,h(2,B,A),[b,[]]),B], ((! ; A is C), p2991_q(C,B)).
p2991(B,B) :- (p2991_q(A,B) *-> (findall(A, (p2991_q(_,C)), B), (! -> p2991_q(_,C))) ; ((A = A, B is ((B >> -5) rem (A + 100))) -> call((p2991_q(C,_), !)))).
sodp_prog(2991, random, [X,Y], p2991(X,Y), [p2991_q/2,p2991/2]).

:- set_prolog_flag(optimise, false).
p2992(X,Y,B) :- Y = h(h(-0.0,-1,17),1r3,f(B)), B \= f(f(C)), Y = g(A,[B,B]).
p2992(X,Y,C) :- B is a, !, Y = [h(A,B,0),[1r3,2],f('A b')].
sodp_prog(2992, head, [[U|W],g(U,W),Z,U,W], p2992([U|W],g(U,W),Z), [p2992/3]).

:- set_prolog_flag(optimise, false).
p2993_q(123456789012345678901234567890,f(a)) :- true.
p2993_q(1r3,1).
p2993([],_,R), X > 0 => !, R = c.
p2993([],Z,R), p2993_q(X,_) => fail.
sodp_prog(2993, ssu, [[],K,R,Z,W], p2993([],K,R), [p2993_q/2,p2993/3]).

:- set_prolog_flag(optimise, true).
p2994_q(g(X,X),1r3).
p2994_q(b,123456789012345678901234567890).
p2994_q(1r3,[]).
p2994(-1,C) :- C = h(f(B),f(g([],A)),[g(b,f),_]), (((B = h(C,C,h("","",A)), C = b), (A =\= (3 rem 0) -> nonvar(A) ; !)) ; (p2994_q(A,_), \+ (C = h(-1,A,C)))).
sodp_prog(2994, random, [X,Y], p2994(X,Y), [p2994_q/2,p2994/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2995_d/1.
p2995_d(0).
p2995_d(1).
p2995(L,M) :- findall(X, (p2995_d(X), retract(p2995_d(X)), abolish(p2995_d/1)), L), findall(Y, p2995_d(Y), M).
sodp_prog(2995, luv, [L,M], p2995(L,M), [p2995/2]).

:- set_prolog_flag(optimise, true).
p2996(X,Y,A) :- Y = A, Y = g(B,b), C is ((2.5 // 1r3) >> C).
p2996(X,Y,A) :- Y = f(1.5), !.
sodp_prog(2996, head, [X,g(U,W),Z,U,W], p2996(X,g(U,W),Z), [p2996/3]).

:- set_prolog_flag(optimise, false).
p2997_q([],[]).
p2997_q([X|_],1).
p2997_q(2,f(a)).
p2997_t(A,B) :- B is 1/0.
p2997_t(A,B) :- A = 1, A is B + a.
p2997(X,Y,E,C,L,Z) :- catch(\+ p2997_t(X,Y), E, true).
sodp_prog(2997, exc, [X,Y,E,C,L,Z], p2997(X,Y,E,C,L,Z), [p2997_q/2,p2997/6,p2997_t/2]).

:- set_prolog_flag(optimise, false).
p2998_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p2998_w(_) :- true.
p2998_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p2998_h(K, O) ; Out = [B|O], p2998_h(K, O) ).
p2998(O,Os,E,B) :- findall(x, p2998_h(p2998_w([1,2,3,4]), O), Os).
sodp_prog(2998, shift, [O,Os,E,B], p2998(O,Os,E,B), [p2998/4,p2998_w/1,p2998_h/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p2999_d/1.
p2999_d(0).
p2999_d(1).
p2999_d(2).
p2999(L,M) :- findall(R-X, (clause(p2999_d(X), true, R0), retract(p2999_d(0)), (clause_property(R0, erased) -> R = er ; R = ok)), L), findall(Y, p2999_d(Y), M).
sodp_prog(2999, luv, [L,M], p2999(L,M), [p2999/2]).

:- set_prolog_flag(optimise, false).
p3000_e(a,a,2).
p3000_e(b,a,4).
p3000_e(b,b,4).
p3000_e(c,c,3).
:- table p3000_t/1, p3000_u/1.
p3000_t(X) :- p3000_e(X,Y,_), tnot(p3000_t(Y)).
p3000_u(X) :- member(X,[a,b]), tnot(p3000_u(X)).
p3000(X,T) :- member(X,[a,b,c,d]), call_delays(p3000_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(3000, tabled, [X,T], p3000(X,T), [p3000_e/3,p3000/2]).

:- set_prolog_flag(optimise, false).
p3001(X,Y,C) :- Y = g(g(A,A),f(A)), (7 xor A) >= 100, A = b, X = g(g(C,C),B).
p3001(X,Y,C) :- var(B), Y = 2, X = [C].
sodp_prog(3001, head, [X,_,Z,U,W], p3001(X,_,Z), [p3001/3]).

:- set_prolog_flag(optimise, false).
p3002_q(f(b),"ab") :- !.
p3002_q(123456789012345678901234567890,a).
p3002(C,f(A)) :- B = A, (call((B is (max(nan,2.5) ^ 0))) -> (C = f(C) ; !, p3002_q(1,B)) ; (C @< h([17,123456789012345678901234567890,123456789012345678901234567890],h(-1,C,B),f(C)) ; p3002_q(A,A))).
sodp_prog(3002, random, [X,Y], p3002(X,Y), [p3002_q/2,p3002/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p3003_d/1.
p3003_d(0).
p3003_d(1).
p3003_d(2).
p3003_d(3).
p3003_w(0) :- !.
p3003_w(N) :- ( p3003_d(_), retract(p3003_d(1)), fail ; true ), M is N - 1, p3003_w(M).
p3003(L,M) :- p3003_w(2), findall(Y, p3003_d(Y), L), M = x.
sodp_prog(3003, luv, [L,M], p3003(L,M), [p3003/2]).

:- set_prolog_flag(optimise, true).
p3004_q(X,f(b)) :- var(X).
p3004_q(X,Y) :- nonvar(X).
p3004(A,A) :- A = g(C,[B,[0,C]]), (((C is A -> atom(A)) *-> (callable(C) ; !) ; (!, A = A)), (\+ (p3004_q(1,C)) -> (! ; !, p3004_q(B,A)))).
p3004(B,C) :- call(p3004_q, C, B).
sodp_prog(3004, random, [X,Y], p3004(X,Y), [p3004_q/2,p3004/2]).

:- set_prolog_flag(optimise, true).
p3005(A,B,C) :- catch((b_setval(p3005_k2, f(A)), ( nb_setval(p3005_k, f(B)), fail ; true ), nb_delete(p3005_k)), error(E,_), C = e(E)).
p3005(x,y,z).
sodp_prog(3005, global, [A,B,C], p3005(A,B,C), [p3005/3]).

:- set_prolog_flag(optimise, false).
p3006_e(a,c,3).
p3006_e(b,b,3).
p3006_e(c,b,1).
p3006_e(c,c,3).
:- table p3006_t(+,+,+).
p3006_t(X,Y,D) :- p3006_e(X,Y,D).
p3006(L) :- findall(X-Y-D, p3006_t(X,Y,D), L0), msort(L0, L).
sodp_prog(3006, tabled, [L], p3006(L), [p3006_e/3,p3006/1]).

:- set_prolog_flag(optimise, false).
p3007(X,Y,f([_|A])) :- !, compare(C, C, []), A = "".
p3007(X,Y,B) :- !, A = f(h(B,A,C)).
p3007(X,Y,A) :- A = g(A,[17,C]), X = [[a,a,[]|B],B], !, X = B.
sodp_prog(3007, head, [f(U),Y,Z,U,W], p3007(f(U),Y,Z), [p3007/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p3008_d/1.
p3008_d(0).
p3008_d(1).
p3008_d(2).
p3008_d(3).
p3008(X,M) :- p3008_d(X), retract(p3008_d(X)), findall(Y, p3008_d(Y), M).
sodp_prog(3008, luv, [L,M], p3008(L,M), [p3008/2]).

:- set_prolog_flag(optimise, true).
p3009_q(g(a,b),1r3).
p3009_q(X,1r3) :- var(X).
p3009(C,A) :- ((p3009_q(f(a),B) -> p3009_q(C,A) ; A is (7 ** 1)), (number(A), A = c)).
sodp_prog(3009, random, [X,Y], p3009(X,Y), [p3009_q/2,p3009/2]).

:- set_prolog_flag(optimise, true).
p3010_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3010_w(_) :- shift(end).
p3010_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p3010_h(K, O) ; Out = [B|O], p3010_h(K, O) ).
p3010(O,Os,E,B) :- p3010_h(p3010_w([2,1]), O).
sodp_prog(3010, shift, [O,Os,E,B], p3010(O,Os,E,B), [p3010/4,p3010_w/1,p3010_h/2]).

:- set_prolog_flag(optimise, false).
p3011_q(1,_).
p3011_q(a,f(a)).
p3011_q(X,1r3) :- var(X).
p3011_t(A,B) :- arg(x, A, B).
p3011_t(A,B) :- true, call((A, B)).
p3011(X,Y,E,C,L,Z) :- catch(catch(p3011_t(X,Y), nomatch, throw(again(x))), again(Z), true).
sodp_prog(3011, exc, [X,Y,E,C,L,Z], p3011(X,Y,E,C,L,Z), [p3011_q/2,p3011/6,p3011_t/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p3012_d/1.
p3012_d(0).
p3012_w(0) :- !.
p3012_w(N) :- ( p3012_d(_), true, fail ; true ), M is N - 1, p3012_w(M).
p3012(L,M) :- p3012_w(2), findall(Y, p3012_d(Y), L), M = x.
sodp_prog(3012, luv, [L,M], p3012(L,M), [p3012/2]).

:- set_prolog_flag(optimise, false).
p3013_q(c,[x]).
p3013_q(f(f(c)),a).
p3013("ab",a,R), integer(X) => R = f(X,Y).
?=>((p3013([],K,R), atom(X)), (R = yes)).
p3013(f(X),K,R), X > 0 => !, R = c.
?=>((p3013(1,_,R), !), (R = f(X,Y))).
sodp_prog(3013, qssu, [g(1,1),K,R,Z,W], p3013(g(1,1),K,R), [p3013_q/2,p3013/3]).

:- set_prolog_flag(optimise, true).
p3014_q("ab",Y) :- !.
p3014_q(X,1.0) :- nonvar(X).
p3014_q(1,b).
p3014_q(1r3,c).
p3014([f(-1)],C) :- (((B = h(-0.0,"",h(A,A,B)) *-> compare(B, B, A) ; p3014_q(A,C)) -> findall(C, (!), A)), \+ ((p3014_q(f(a),A) ; p3014_q(C,C)))).
p3014(A,C) :- call((call(((!, !))))).
p3014(A,C) :- throw(ball(B)).
sodp_prog(3014, random, [X,Y], p3014(X,Y), [p3014_q/2,p3014/2]).

:- set_prolog_flag(optimise, false).
p3015_q(1,g(a,b)).
p3015_q("ab",123456789012345678901234567890).
p3015(C,f(a)) :- B = f, (throw(oops), ((p3015_q(A,_) *-> ! ; p3015_q(_,B)), (p3015_q(A,B) *-> C = -0.0 ; B = C))).
p3015(C,g(g('A b',B),h(A,"",2))) :- A = f(g(A,g(1r3,[]))), \+ (\+ ((3 * A) >= C)).
p3015(-9223372036854775808,h(g(A,1r3),h(A,C,C),h(A,C,B))) :- catch((((B @< g(A,h(A,C,C)) ; !, p3015_q(a,_)), catch(((B << 10) > a), error(E,_), (!)))), E, (((C is (integer(7) + 7) -> p3015_q(a,_) ; B @> h(g(1r3,B),C,[1,2|A])) *-> (compare(C, C, f([])) ; p3015_q(B,C)) ; (C \= A, compare(C, A, g(B,B)))))).
sodp_prog(3015, random, [X,Y], p3015(X,Y), [p3015_q/2,p3015/2]).

:- set_prolog_flag(optimise, false).
p3016_q(2,a).
p3016_q(b,c).
p3016(1.0,_,R), p3016_q(X,_) => R = X.
p3016(1.0,Z,R), integer(X) => R = X.
p3016(X,K,R), X > 0 => R = yes.
sodp_prog(3016, ssu, [Z,K,R,Z,W], p3016(Z,K,R), [p3016_q/2,p3016/3]).

:- set_prolog_flag(optimise, true).
p3017(X,Y,A) :- !, X = 'A b', Y = h([1.0,_|A],17,h(-9223372036854775808,B,1r3)), X = B.
p3017(X,Y,B) :- rational(B), A = h(f(C),A,f(-1)), X = [-1,1.0,h(A,"ab",B)|A].
p3017(X,Y,C) :- A = [f,[B,2,B|C]], A = g([_,B,-0.0|C],C), C >= 1.
sodp_prog(3017, head, [f(U),-1,Z,U,W], p3017(f(U),-1,Z), [p3017/3]).

:- set_prolog_flag(optimise, true).
p3018_q(X,1.0) :- var(X).
p3018_q(a,123456789012345678901234567890).
p3018(f(X),Z,R), integer(X) => R = X.
p3018(g(X,Y),_,R), p3018_q(X,_) => throw(ball(X)).
sodp_prog(3018, ssu, [Z,K,R,Z,W], p3018(Z,K,R), [p3018_q/2,p3018/3]).

:- set_prolog_flag(optimise, false).
p3019_q(1.0,2).
p3019_q(X,2) :- var(X).
p3019_q(g(a,b),c).
p3019_q(1,1.0).
p3019([g(C,1),C],C) :- A = [C,A|C], call((p3019_q(C,_), !)).
sodp_prog(3019, random, [X,Y], p3019(X,Y), [p3019_q/2,p3019/2]).

:- set_prolog_flag(optimise, true).
p3020(X,Y,C) :- Y = h(B,-1,c), Y = 1.0, !, X = [[B,0],f(B)|B].
p3020(X,Y,f(C)) :- Y = -0.0.
p3020(X,Y,h("ab",'A b',1)) :- is_list(C), Y = f(g(C,C)), Y = f("ab").
sodp_prog(3020, head, [f(U),g(U,W),Z,U,W], p3020(f(U),g(U,W),Z), [p3020/3]).

:- set_prolog_flag(optimise, false).
p3021_q(g(X,X),[x]).
p3021_q(1.0,1.0).
p3021_q(123456789012345678901234567890,123456789012345678901234567890).
p3021_t(A,B) :- arg(x, A, B).
p3021_t(A,B) :- A = 1, p3021_q(A,B).
p3021(X,Y,E,C,L,Z) :- catch((p3021_t(X,Y), fail ; X = after), error(E, context(C,_)), true).
sodp_prog(3021, exc, [X,Y,E,C,L,Z], p3021(X,Y,E,C,L,Z), [p3021_q/2,p3021/6,p3021_t/2]).

:- set_prolog_flag(optimise, true).
p3022_e(b,b,5).
p3022_e(c,c,1).
:- table p3022_t/1, p3022_u/1.
p3022_t(X) :- p3022_e(X,Y,_), tnot(p3022_t(Y)).
p3022_u(a) :- tnot(p3022_u(b)).
p3022_u(b) :- tnot(p3022_u(a)).
p3022_u(c) :- undefined.
p3022(X,T) :- member(X,[a,b,c,d]), call_delays(p3022_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(3022, tabled, [X,T], p3022(X,T), [p3022_e/3,p3022/2]).

:- set_prolog_flag(optimise, true).
p3023(X,Y,A) :- X = -0.0, !.
p3023(X,Y,C) :- X = g("ab",f), X = f(C).
p3023(X,Y,C) :- X = B.
sodp_prog(3023, head, [[U|W],Y,Z,U,W], p3023([U|W],Y,Z), [p3023/3]).

:- set_prolog_flag(optimise, true).
p3024_q(1r3,b).
p3024_q(a,g(a,b)).
p3024(C,B) :- (((compare(C, B, [-1,A|B]), p3024_q(1,_)) -> call((!)) ; (true, C is A)) -> findall(C, ((2.5 =< sqrt(C) -> p3024_q(C,C) ; !)), B) ; ((A = B ; !, random_float_x =:= 7), (A is ((A mod 100) xor truncate(2.5)) ; !, B is (truncate(B) - (-5 div 1))))).
p3024([h(B,"",C),g(A,A),C],C) :- call(p3024_q, C, A).
p3024(A,C) :- call((C = g(f,g(1.5,[])))).
sodp_prog(3024, random, [X,Y], p3024(X,Y), [p3024_q/2,p3024/2]).

:- set_prolog_flag(optimise, false).
p3025_q(a,_).
p3025_q("ab",a).
p3025([],a,R), nonvar(X) => !, R = c.
p3025("ab",K,R), X = Y => throw(ball(X)).
p3025(_,_,R), p3025_q(X,_) => R = yes.
p3025(_,a,R) => fail.
sodp_prog(3025, ssu, [1.0,K,R,Z,W], p3025(1.0,K,R), [p3025_q/2,p3025/3]).

:- set_prolog_flag(optimise, false).
p3026_q(2,"ab").
p3026_q(2,f(a)).
p3026([H|T],Z,R) => R = X.
p3026(f(X),a,R), ! => fail.
p3026(b,a,R), p3026_q(X,_) => !, R = c.
sodp_prog(3026, ssu, [g(1,1),K,R,Z,W], p3026(g(1,1),K,R), [p3026_q/2,p3026/3]).

:- set_prolog_flag(optimise, true).
p3027_e(b,b,3).
p3027_e(c,b,3).
p3027_e(c,c,2).
:- table p3027_t/2.
p3027_t(X,Y) :- p3027_e(X,Y,_).
p3027_t(X,Y) :- p3027_t(X,Z), p3027_t(Z,Y).
p3027(L) :- findall(X-Y, (p3027_t(X,Y)), L0), sort(L0, L).
p3027_c(X,Y) :- p3027_t(X,b).
sodp_prog(3027, tabled, [L,M], (p3027(L), findall(X-Y, p3027_c(X,Y), M0), sort(M0,M)), [p3027_e/3,p3027/1]).

:- set_prolog_flag(optimise, false).
p3028_q([],2).
p3028_q(1,_).
p3028(A,A) :- \+ ((true *-> ! ; !)).
sodp_prog(3028, random, [X,Y], p3028(X,Y), [p3028_q/2,p3028/2]).

:- set_prolog_flag(optimise, true).
p3029(X,Y,B) :- !, compound(C), Y = A.
p3029(X,Y,B) :- X = 1.
sodp_prog(3029, head, [123456789012345678901234567890,Y,Z,U,W], p3029(123456789012345678901234567890,Y,Z), [p3029/3]).

:- set_prolog_flag(optimise, true).
p3030_q(c,[]).
p3030_q([x],f(b)) :- true.
p3030_q(X,a) :- nonvar(X).
p3030_q(f(b),a).
p3030(B,B) :- ((p3030_q(B,C) ; !, B = B) -> call(p3030_q, A, A) ; (p3030_q(_,B) ; C @< [])).
p3030(-9223372036854775808,1) :- (! -> (3 // 100) > truncate(C) ; gcd(B,A) > (2.5 ** 3)).
sodp_prog(3030, random, [X,Y], p3030(X,Y), [p3030_q/2,p3030/2]).

:- set_prolog_flag(optimise, false).
p3031_q(123456789012345678901234567890,"ab").
p3031_q(b,1).
p3031_q(f(X),123456789012345678901234567890).
p3031(A,[h(17,A,B),g(C,_),g(A,B)|A]) :- ((p3031_q(1,C), p3031_q(f(a),_)), (!, !)).
p3031(1,A) :- A = f(f(h(B,B,C))), (catch((!), ball(E), (atom(B))) ; (!, C \== "")).
p3031(B,"") :- findall(B, (\+ (p3031_q(f(a),C))), A).
sodp_prog(3031, random, [X,Y], p3031(X,Y), [p3031_q/2,p3031/2]).

:- set_prolog_flag(optimise, false).
p3032_q([X|_],c).
p3032_q(1,[]).
p3032_q(123456789012345678901234567890,f(b)).
p3032(B,C) :- B = f(f(-9223372036854775808)), (p3032_q(B,B) *-> (forall(p3032_q(C,B), (!)) -> (true, !) ; p3032_q(C,C)) ; (G2 = (p3032_q(B,B), !), call(G2))).
p3032(B,C) :- call((p3032_q(C,B))).
sodp_prog(3032, random, [X,Y], p3032(X,Y), [p3032_q/2,p3032/2]).

:- set_prolog_flag(optimise, false).
p3033(0,A,B,R) :- (2.5 /\ (B xor -5)) < max_tagged_integer, R is B.
p3033(1,A,B,R) :- -((2.5 + pi)) =:= \(sqrt(3)), R is (gcd((3 >> B),-5) >> (3 / 7)).
p3033(2,A,B,R) :- (A << 10) =:= (min(B,A) * (a // A)), R is B.
sodp_prog(3033, arith, [N,R], p3033(N,2.5,5,R), [p3033/4]).

:- set_prolog_flag(optimise, false).
p3034(0,A,B,R) :- ( R is msb((0 / -5)) -> true ; R = no ).
p3034(1,A,B,R) :- catch(R is B, error(E,C), R = caught(E,C)).
p3034(2,A,B,R) :- (100 + gcd(B,A)) > (2.5 - A), R is (A / abs(1.5)).
sodp_prog(3034, arith, [N,R], p3034(N,1,0,R), [p3034/4]).

:- set_prolog_flag(optimise, true).
p3035_q(c,a).
p3035_q(X,f(f(c))) :- var(X).
p3035(g(B,A),g(f(c),123456789012345678901234567890)) :- (findall(A, ((A = C ; p3035_q(a,A))), A), call(((fail, !)))).
p3035(C,A) :- (p3035_q(B,C) ; !, throw(oops)).
p3035(-1,B) :- (((C = f(17) ; !, C = f), \+ (A = f(B))) ; ((A = g(g(_,A),h(C,B,1.0)) -> p3035_q(a,_) ; p3035_q(a,C)) ; catch((p3035_q(_,_)), _, (p3035_q(_,_))))).
sodp_prog(3035, random, [X,Y], p3035(X,Y), [p3035_q/2,p3035/2]).

:- set_prolog_flag(optimise, true).
p3036(X,Y,A) :- A = C, A = h(f("ab"),_,h(A,-0.0,_)), A = [h(1,17,"")], !.
p3036(X,Y,B) :- A = f(g(2,f)), A is ((-5 mod C) * max(1,2)), A = f(g(C,-1)).
p3036(X,Y,A) :- !, Y = h("ab","ab",h(A,B,C)).
sodp_prog(3036, head, [X,g(U,W),Z,U,W], p3036(X,g(U,W),Z), [p3036/3]).

:- set_prolog_flag(optimise, true).
p3037_q(1.0,2).
p3037_q(g(X,X),2).
p3037_q("ab",[x]).
p3037_q(123456789012345678901234567890,a).
p3037(B,A) :- (p3037_q(A,C) -> p3037_q(C,C)).
sodp_prog(3037, random, [X,Y], p3037(X,Y), [p3037_q/2,p3037/2]).

:- set_prolog_flag(optimise, false).
p3038_q(123456789012345678901234567890,f(a)).
p3038_q(g(a,b),1).
?=>((p3038(g(X,X),Z,R), integer(X)), (p3038_q(X,R))).
?=>(p3038(b,K,R), (R = f(X,Y))).
p3038(1,K,R), (X == a ; X == b) => R = X.
sodp_prog(3038, qssu, ["ab",K,R,Z,W], p3038("ab",K,R), [p3038_q/2,p3038/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p3039_d/1.
p3039_d(0).
p3039_d(1).
p3039_d(2).
p3039_d(3).
p3039(L,M) :- findall(X, (p3039_d(X), assertz((p3039_d(7) :- true)), retract(p3039_d(0))), L), findall(Y, p3039_d(Y), M).
sodp_prog(3039, luv, [L,M], p3039(L,M), [p3039/2]).

:- set_prolog_flag(optimise, false).
p3040_q(123456789012345678901234567890,b).
p3040_q(g(X,X),b) :- var(X).
p3040_q(b,1.0).
p3040(C,C) :- call(->, p3040_q(A,_), true).
sodp_prog(3040, random, [X,Y], p3040(X,Y), [p3040_q/2,p3040/2]).

:- set_prolog_flag(optimise, false).
p3041_q(a,a).
p3041_q(f(f(c)),"ab").
p3041(C,A) :- C = 123456789012345678901234567890, (A is 2, string(B)).
p3041([[C,1r3,1.0],-0.0|C],C) :- (((C = C ; B = h(-0.0,[B,C,1],h(B,A,A))) -> p3041_q(A,C) ; p3041_q(A,B)) ; p3041_q(B,C)).
p3041(C,B) :- (A = f(h(B,A,B)), p3041_q(A,C)).
sodp_prog(3041, random, [X,Y], p3041(X,Y), [p3041_q/2,p3041/2]).

:- set_prolog_flag(optimise, false).
p3042(A,B,C) :- catch((b_setval(p3042_k2, h(-7r5,c,g(1.0,A))), nb_delete(p3042_k), nb_setval(p3042_k2, C)), error(E,_), C = e(E)).
p3042(x,y,z).
sodp_prog(3042, global, [A,B,C], p3042(A,B,C), [p3042/3]).

:- set_prolog_flag(optimise, true).
p3043_e(a,b,4).
p3043_e(b,b,3).
p3043_e(c,a,1).
:- table p3043_t/2 as subsumptive.
p3043_t(X,Y) :- p3043_e(X,Y,_).
p3043_t(X,Y) :- p3043_e(X,Z,_), p3043_t(Z,Y).
p3043(L,M) :- findall(x, p3043_t(_,b), L), findall(Y, p3043_t(Y,Y), M0), sort(M0, M).
sodp_prog(3043, tabled, [L,M], p3043(L,M), [p3043_e/3,p3043/2]).

:- set_prolog_flag(optimise, true).
p3044_q([],a).
p3044_q(g(a,b),[]) :- !.
p3044_q(1r3,g(a,b)) :- fail.
p3044_q(b,2).
p3044(A,2) :- B = B, (p3044_q(C,_), !).
sodp_prog(3044, random, [X,Y], p3044(X,Y), [p3044_q/2,p3044/2]).

:- set_prolog_flag(optimise, false).
p3045_q(X,1.0) :- var(X).
p3045_q([x],123456789012345678901234567890).
p3045_q(g(a,b),_).
p3045_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p3045_q(_,X), external_exception(Ex), fail), true, !.
p3045_i(last,_,_,_,_).
p3045(X,S,C,Ex,Z,L,B) :- catch(p3045_i(X,S,C,Ex,Z), B, true).
sodp_prog(3045, cleanup, [X,S,C,Ex,Z,L,B], p3045(X,S,C,Ex,Z,L,B), [p3045_q/2,p3045/7,p3045_i/5]).

:- set_prolog_flag(optimise, false).
p3046(A,B,C) :- catch((b_getval(p3046_k2, A), b_getval(p3046_k2, B), nb_getval(p3046_k, C), ( nb_setval(p3046_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p3046(x,y,z).
sodp_prog(3046, global, [A,B,C], p3046(A,B,C), [p3046/3]).

:- set_prolog_flag(optimise, false).
p3047_q(2,[]).
p3047_q(1,a).
p3047(C,f(A)) :- A = g(-0.0,f(1r3)), catch((catch((C = A), error(E,_), (p3047_q(a,_)))), ball(E), ((A == A ; (C / B) =\= 0))).
p3047(B,a) :- throw(ball(B)).
sodp_prog(3047, random, [X,Y], p3047(X,Y), [p3047_q/2,p3047/2]).

:- set_prolog_flag(optimise, false).
p3048(0,A,B,R) :- B =< ((A >> B) << 2), R is (integer((B - 7)) /\ min(0,truncate(7))).
p3048(1,A,B,R) :- ( R is B -> true ; R = no ).
p3048(2,A,B,R) :- R is -5.
sodp_prog(3048, arith, [N,R], p3048(N,_,0.0,R), [p3048/4]).

:- set_prolog_flag(optimise, true).
p3049_q(_,g(a,b)).
p3049_q(X,Y) :- var(X).
p3049([H|T],K,R), nonvar(X) => R = f(X,Y).
?=>((p3049([],a,R), X = Y), (fail)).
sodp_prog(3049, qssu, [a,K,R,Z,W], p3049(a,K,R), [p3049_q/2,p3049/3]).

:- set_prolog_flag(optimise, true).
p3050(0,A,B,R) :- R is (1.5 div (min(2.5,100) // integer(B))), R == R, T is R.
p3050(1,A,B,R) :- A < (msb(A) mod (2 xor 0)), R is -5.
sodp_prog(3050, arith, [N,R], p3050(N,100000000000000000000,0,R), [p3050/4]).

:- set_prolog_flag(optimise, false).
p3051_q([x],c).
p3051_q(X,c) :- var(X).
p3051([],a,R) => fail.
p3051(1,K,R) => throw(ball(X)).
p3051(X,Z,R), nonvar(X) => R = f(X,Y).
p3051(X,a,R), X = Y => fail.
sodp_prog(3051, ssu, [1.0,K,R,Z,W], p3051(1.0,K,R), [p3051_q/2,p3051/3]).

:- set_prolog_flag(optimise, true).
p3052(A,B,C) :- catch((nb_getval(p3052_k2, A), nb_current(p3052_k2, B), nb_getval(p3052_k2, C)), error(E,_), C = e(E)).
p3052(x,y,z).
sodp_prog(3052, global, [A,B,C], p3052(A,B,C), [p3052/3]).

:- set_prolog_flag(optimise, true).
p3053_e(a,a,5).
p3053_e(a,b,5).
p3053_e(b,a,5).
p3053_e(b,c,1).
p3053_e(c,c,1).
:- table p3053_t/2 as subsumptive.
p3053_t(X,Y) :- p3053_e(X,Y,_).
p3053_t(X,Y) :- p3053_e(X,Z,_), p3053_t(Z,Y).
p3053(L,M) :- findall(x, p3053_t(_,b), L), findall(Y, p3053_t(Y,Y), M0), sort(M0, M).
sodp_prog(3053, tabled, [L,M], p3053(L,M), [p3053_e/3,p3053/2]).

:- set_prolog_flag(optimise, true).
p3054_q(g(a,b),f(a)).
p3054_q(f(X),"ab") :- fail.
p3054_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, member(X,[1,2,3]), throw(from_cleanup)), throw(after).
p3054_i(last,_,_,_,_).
p3054(X,S,C,Ex,Z,L,B) :- catch(findall(X-S-C-Z, p3054_i(X,S,C,Ex,Z), L), B, true).
sodp_prog(3054, cleanup, [X,S,C,Ex,Z,L,B], p3054(X,S,C,Ex,Z,L,B), [p3054_q/2,p3054/7,p3054_i/5]).

:- set_prolog_flag(optimise, false).
p3055_q(g(a,b),"ab").
p3055_q([x],b) :- fail.
?=>(p3055(b,a,R), (R = H-T)).
p3055(b,_,R), X = Y => R = H-T.
p3055(f(X),K,R), (X == a ; X == b) => !, R = c.
sodp_prog(3055, qssu, [[1,2],K,R,Z,W], p3055([1,2],K,R), [p3055_q/2,p3055/3]).

:- set_prolog_flag(optimise, true).
p3056_q("ab",2).
p3056_q("ab",f(b)).
p3056_q(X,_) :- nonvar(X).
p3056(f([_,B]),B) :- ((call((compare(A, C, h(B,C,_)))) ; (p3056_q(1,_) ; A @=< [f(C),"",[C]|A])), findall(C, ((p3056_q(f(a),C), p3056_q(f(a),C))), B)).
p3056(C,1.0) :- B = g(g([B],B),g(g(-7r5,A),f([]))), \+ (throw(oops)).
sodp_prog(3056, random, [X,Y], p3056(X,Y), [p3056_q/2,p3056/2]).

:- set_prolog_flag(optimise, false).
p3057_e(b,a,3).
p3057_e(c,a,3).
:- table p3057_t/2 as subsumptive.
p3057_t(X,Y) :- p3057_e(X,Y,_).
p3057_t(X,Y) :- p3057_e(X,Z,_), p3057_t(Z,Y).
p3057(L,M) :- findall(x, p3057_t(_,_), L), findall(Y, p3057_t(b,Y), M0), sort(M0, M).
sodp_prog(3057, tabled, [L,M], p3057(L,M), [p3057_e/3,p3057/2]).

:- set_prolog_flag(optimise, false).
p3058_q(1.0,_).
p3058_q("ab",g(a,b)).
p3058_q(g(a,b),c).
p3058_q(f(b),[x]) :- fail.
p3058(B,g(g(A,C),a)) :- C = h(C,1,h(h(C,B,A),f(A),f(C))), (((A \== f([B]), compound(C)), p3058_q(A,A)), throw(ball(C))).
p3058(B,C) :- catch((compare(C, C, g(-7r5,C))), ball(E), (A = C)).
p3058(g(h(_,A,B),[A]),f([A])) :- A = [], ((true, p3058_q(1,B)) ; (2.5 =\= 0 *-> p3058_q(A,_) ; p3058_q(1,C))).
sodp_prog(3058, random, [X,Y], p3058(X,Y), [p3058_q/2,p3058/2]).

:- set_prolog_flag(optimise, true).
p3059_q(g(X,X),1r3).
p3059_q(f(b),1).
p3059_q(g(a,b),c).
p3059_q(f(a),f(b)) :- true.
p3059(B,1.5) :- C = -7r5, (throw(oops), (A = 123456789012345678901234567890, !)).
p3059("ab",g(_,h(C,123456789012345678901234567890,f))) :- A = h('A b',f(f(B)),1), ((C @=< g(g(-9223372036854775808,1),h(1.5,C,0)) *-> ! ; A = [g(C,17)|A]) -> throw(ball(_)) ; \+ (compound(A))).
sodp_prog(3059, random, [X,Y], p3059(X,Y), [p3059_q/2,p3059/2]).

:- set_prolog_flag(optimise, false).
p3060_q(c,2) :- fail.
p3060_q(1r3,[x]).
p3060_q(X,f(f(c))) :- nonvar(X).
p3060_q(1r3,f(b)).
p3060(-9223372036854775808,C) :- call((throw(C))).
p3060(B,g(g(A,C),f(1r3))) :- (call(',', p3060_q(C,_), !), (\+ ((2 >> C) > -(100)), p3060_q(C,A))).
p3060(C,h([-7r5,"ab",B|A],f(17),B)) :- (\+ (B = f([A,B,a])), call((B @< g(2,123456789012345678901234567890)))).
sodp_prog(3060, random, [X,Y], p3060(X,Y), [p3060_q/2,p3060/2]).

:- set_prolog_flag(optimise, true).
p3061_q("ab","ab").
p3061_q([],f(f(c))) :- true.
p3061_q(g(X,X),f(b)).
p3061_q(1,f(a)).
p3061([B,_|C],-9223372036854775808) :- findall(B, (true), B).
sodp_prog(3061, random, [X,Y], p3061(X,Y), [p3061_q/2,p3061/2]).

:- set_prolog_flag(optimise, true).
p3062_t(X,Y) :- X = f(Y), Y \= X.
p3062(R,E) :- current_prolog_flag(occurs_check, O), set_prolog_flag(occurs_check, error), ( catch(p3062_t(X,Y), error(E0,_), true) -> (nonvar(E0) -> E0 = occurs_check(V,T), E = occ(V,T) ; acyclic_term(X-Y) -> R = X-Y ; R = cyclic) ; R = no ), set_prolog_flag(occurs_check, O).
sodp_prog(3062, flags, [R,E], p3062(R,E), [p3062/2,p3062_t/2]).

:- set_prolog_flag(optimise, true).
p3063_q(1r3,1.0).
p3063_q(a,f(b)).
p3063_q(1r3,a) :- fail.
p3063("ab",f(a),0).
p3063(f(b),[H|T],1).
p3063(h(_,_,d),"ab",2).
p3063(1,f(a),3) :- !.
p3063("ab",a,4).
sodp_prog(3063, index, [K,V,I,Z], p3063(1,V,I), [p3063_q/2,p3063/3]).

:- set_prolog_flag(optimise, true).
p3064(0,A,B,R) :- ((0 // pi) rem 2) =:= sign((-5 >> B)), R is gcd(sqrt((0 >> 1)),-5).
p3064(1,A,B,R) :- (msb(7) /\ 7) =:= 2, R is B.
sodp_prog(3064, arith, [N,R], p3064(N,a,0,R), [p3064/4]).

:- set_prolog_flag(optimise, true).
p3065(X,Y,A) :- A = g(f(1),-9223372036854775808), X = -9223372036854775808, B = "".
p3065(X,Y,B) :- Y = -9223372036854775808, A = f(-0.0).
sodp_prog(3065, head, [f(U),g(U,W),Z,U,W], p3065(f(U),g(U,W),Z), [p3065/3]).

:- set_prolog_flag(optimise, false).
p3066_q(X,[]) :- var(X).
p3066_q(1.0,1.0).
p3066_q(X,[x]) :- var(X).
p3066_q(123456789012345678901234567890,a).
p3066(A,1.0) :- (findall(C, ((true ; B = f([C]))), C) *-> catch(((true -> A = h(h(1r3,C,1),g(A,B),2) ; B is ((nan + 100) >> 3))), _, ((true, C is 2))) ; \+ ((A = [""] -> A = _))).
p3066(A,B) :- ((! -> B >= cot(1)) -> (p3066_q(C,C) *-> A \== f(g(1,-7r5)) ; true)).
sodp_prog(3066, random, [X,Y], p3066(X,Y), [p3066_q/2,p3066/2]).

:- set_prolog_flag(optimise, false).
p3067_e(a,c,1).
p3067_e(b,c,4).
p3067_e(c,c,4).
p3067_e(c,d,2).
:- table p3067_t/1, p3067_u/1.
p3067_t(X) :- p3067_e(X,Y,_), tnot(p3067_t(Y)).
p3067_u(X) :- member(X,[a,b]), tnot(p3067_u(X)).
p3067(X,T) :- member(X,[a,b,c,d]), call_delays(p3067_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(3067, tabled, [X,T], p3067(X,T), [p3067_e/3,p3067/2]).

:- set_prolog_flag(optimise, false).
p3068_q(_,[]).
p3068_q(f(X),a).
p3068_q(1.0,Y).
p3068_t(A,B) :- call(A).
p3068_t(A,B) :- p3068_q(A,B), atom_codes(A, B).
p3068(X,Y,E,C,L,Z) :- catch(\+ p3068_t(X,Y), E, true).
sodp_prog(3068, exc, [X,Y,E,C,L,Z], p3068(X,Y,E,C,L,Z), [p3068_q/2,p3068/6,p3068_t/2]).

:- set_prolog_flag(optimise, true).
p3069_q(g(a,b),f(b)) :- true.
p3069_q(f(a),b) :- fail.
p3069_q(123456789012345678901234567890,1.0).
p3069(f(f(-0.0)),[B,h(17,B,C),c|B]) :- p3069_q(B,_).
sodp_prog(3069, random, [X,Y], p3069(X,Y), [p3069_q/2,p3069/2]).

:- set_prolog_flag(optimise, false).
p3070_q(f(a),[x]) :- fail.
p3070_q([X|_],c).
p3070_q(f(f(c)),[x]).
p3070(g(h(B,C,A),C),f(A)) :- \+ (p3070_q(B,C)).
p3070(B,C) :- call(',', p3070_q(C,_), !).
p3070(["ab"|B],[-1]) :- call((fail ; !, p3070_q(C,_))).
sodp_prog(3070, random, [X,Y], p3070(X,Y), [p3070_q/2,p3070/2]).

:- set_prolog_flag(optimise, false).
p3071_q(f(X),1).
p3071_q(123456789012345678901234567890,g(a,b)).
p3071_q([X|_],a).
p3071(B,C) :- call(((C = g(g(A,"ab"),B) -> p3071_q(A,B) ; var(B)))).
sodp_prog(3071, random, [X,Y], p3071(X,Y), [p3071_q/2,p3071/2]).

:- set_prolog_flag(optimise, false).
p3072_q(f(b),123456789012345678901234567890) :- fail.
p3072_q(X,1r3) :- nonvar(X).
p3072_q(f(X),Y).
p3072_q([X|_],1r3) :- true.
p3072(A,-0.0) :- p3072_q(C,A).
sodp_prog(3072, random, [X,Y], p3072(X,Y), [p3072_q/2,p3072/2]).

:- set_prolog_flag(optimise, false).
p3073(0,A,B,R) :- R is -5.
p3073(1,A,B,R) :- A =< ((0 + A) ** -1), R is ((succ_x(1) >> (0 ** 1)) mod (B xor B)).
p3073(2,A,B,R) :- B > ((100 << -1) mod (-5 rem 9223372036854775807)), R is 3.
p3073(3,A,B,R) :- R is msb((abs(A) /\ (3 // 3))), R == R, T is R.
sodp_prog(3073, arith, [N,R], p3073(N,3,5,R), [p3073/4]).

:- set_prolog_flag(optimise, false).
p3074_q(123456789012345678901234567890,f(b)).
p3074_q(1,1).
p3074_q([],f(f(c))).
p3074(A,'A b') :- (((2.5 << 3) >= (-5 ^ 10) -> p3074_q(C,B)) ; catch((C = f([1,A|A])), E, (compare(C, C, [])))).
sodp_prog(3074, random, [X,Y], p3074(X,Y), [p3074_q/2,p3074/2]).

:- set_prolog_flag(optimise, false).
p3075_e(a,b,2).
p3075_e(a,c,4).
p3075_e(c,c,5).
:- table p3075_t/1, p3075_u/1.
p3075_t(X) :- p3075_e(X,Y,_), tnot(p3075_t(Y)).
p3075_u(a) :- tnot(p3075_u(b)).
p3075_u(b) :- tnot(p3075_u(a)).
p3075_u(c) :- undefined.
p3075(X,T) :- member(X,[a,b,c,d]), call_delays(p3075_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(3075, tabled, [X,T], p3075(X,T), [p3075_e/3,p3075/2]).

:- set_prolog_flag(optimise, false).
p3076_q(123456789012345678901234567890,g(a,b)).
p3076_q(X,a) :- nonvar(X).
p3076_q(c,123456789012345678901234567890).
p3076_q(g(X,X),a).
p3076(f(f(_)),A) :- ((findall(A, (p3076_q(A,C)), A), \+ (p3076_q(C,B))), ((! -> true ; !) -> throw(B) ; (fail *-> B = [B,[a]] ; B =\= min(C,1)))).
p3076(A,f([-0.0])) :- B = -7r5, (p3076_q(_,_), p3076_q(a,B)).
p3076(2,B) :- catch((findall(A, (p3076_q(f(a),B)), C)), ball(E), (catch((A = g(17,C)), ball(E), (p3076_q(C,B))))).
sodp_prog(3076, random, [X,Y], p3076(X,Y), [p3076_q/2,p3076/2]).

:- set_prolog_flag(optimise, false).
p3077_q(g(a,b),"ab") :- true.
p3077_q(1,f(f(c))).
p3077(b,a,R), atom(X) => R = H-T.
?=>((p3077([H|T],Z,R), nonvar(X)), (R = f(X,Y))).
?=>((p3077(a,Z,R), nonvar(X)), ((R = 1 ; R = 2))).
?=>((p3077(a,_,R), X = Y), ((R = 1 ; R = 2))).
sodp_prog(3077, qssu, [f(a),K,R,Z,W], p3077(f(a),K,R), [p3077_q/2,p3077/3]).

:- set_prolog_flag(optimise, false).
p3078_q(X,a) :- nonvar(X).
p3078_q(f(a),Y).
p3078(1,K,R), X \== Y => R = f(X,Y).
p3078(a,a,R), p3078_q(X,_) => p3078_q(X,R).
p3078(_,_,R) => throw(ball(X)).
p3078([],Z,R), ! => R = X.
sodp_prog(3078, ssu, [g(1,1),K,R,Z,W], p3078(g(1,1),K,R), [p3078_q/2,p3078/3]).

:- set_prolog_flag(optimise, true).
p3079_q(g(a,b),[x]).
p3079_q(g(X,X),1.0) :- true.
p3079_q(1.0,f(b)).
p3079_q(X,1.0) :- nonvar(X).
p3079_q(_,2).
p3079(1r3,1,0) :- !.
p3079(h(_,_,d),"ab",1).
p3079(f(X),"ab",2) :- !.
sodp_prog(3079, index, [K,V,I,Z], p3079(K,1r3,I), [p3079_q/2,p3079/3]).

:- set_prolog_flag(optimise, true).
p3080_q(1.0,[]).
p3080_q(c,"ab").
p3080(2,A) :- ((! -> true ; !) -> (B =@= C ; !, (0 xor 1r3) >= (-5 + A)) ; (! -> fail)).
p3080(C,f([C])) :- \+ (call((!))).
sodp_prog(3080, random, [X,Y], p3080(X,Y), [p3080_q/2,p3080/2]).

:- set_prolog_flag(optimise, true).
p3081_q(1.0,b).
p3081_q(1,123456789012345678901234567890).
p3081_q(c,1.0) :- true.
p3081(1.5,B) :- (p3081_q(A,_) -> (throw(ball(C)) -> call(p3081_q, A, B) ; call((fail ; !, p3081_q(C,C))))).
p3081(A,A) :- A = f, throw(B).
p3081([g(A,a)],g(g([],C),b)) :- A = g(B,f(f(C))), (A = g(f(B),h(_,2,C)), p3081_q(C,_)).
sodp_prog(3081, random, [X,Y], p3081(X,Y), [p3081_q/2,p3081/2]).

:- set_prolog_flag(optimise, false).
p3082_q([x],123456789012345678901234567890).
p3082_q(1,1r3).
p3082_q(_,f(b)).
p3082_q(a,[]).
p3082(A,0) :- B = f, (throw(ball(C)) -> findall(C, (throw(oops)), L) ; ((C = g(-1,0) *-> p3082_q(A,B) ; compare(B, B, B)), p3082_q(A,A))).
sodp_prog(3082, random, [X,Y], p3082(X,Y), [p3082_q/2,p3082/2]).

:- set_prolog_flag(optimise, true).
p3083(X,Y,g(123456789012345678901234567890,f(h(1.0,B,2)))) :- A = C, A = f([B,b|C]), 1 < (2.5 >> 100).
p3083(X,Y,-0.0) :- compare(C, A, g(-9223372036854775808,1.0)), Y = g(h(-0.0,C,B),h(B,'A b',B)).
p3083(X,Y,C) :- X = f(C), Y = C.
sodp_prog(3083, head, [[U|W],Y,Z,U,W], p3083([U|W],Y,Z), [p3083/3]).

:- set_prolog_flag(optimise, true).
p3084_e(a,d,4).
p3084_e(b,b,3).
p3084_e(b,c,1).
p3084_e(c,b,2).
:- table p3084_t/2.
p3084_t(X,Y) :- p3084_e(X,Y,_).
p3084_t(X,Y) :- p3084_e(X,Z,_), p3084_t(Z,Y).
p3084(L) :- findall(X-Y, (p3084_t(X,Y)), L0), sort(L0, L).
p3084_c(X,Y) :- p3084_t(X,b).
sodp_prog(3084, tabled, [L,M], (p3084(L), findall(X-Y, p3084_c(X,Y), M0), sort(M0,M)), [p3084_e/3,p3084/1]).

:- set_prolog_flag(optimise, true).
p3085_q(c,1.0).
p3085_q(a,g(a,b)).
p3085(A,B) :- catch((p3085_q(A,B)), _, (!)).
p3085(A,A) :- ((B @> f([]), B @=< B) -> (B = f(g(f,C)) ; true)).
p3085(A,C) :- B = g(b,f(B)), ((p3085_q(B,A) ; !, (true ; B is (min(7,C) xor (B mod 100)))) -> (catch((p3085_q(_,B)), E, (true)) ; (B = C *-> p3085_q(C,_) ; C is 3)) ; throw(ball(_))).
sodp_prog(3085, random, [X,Y], p3085(X,Y), [p3085_q/2,p3085/2]).

:- set_prolog_flag(optimise, false).
p3086_q(1r3,[]).
p3086_q(1r3,1r3).
p3086_q(_,123456789012345678901234567890).
p3086_q(g(X,X),1r3) :- !.
p3086_q(f(a),[]) :- fail.
p3086(X,b,0).
p3086(a,g(a,X),1) :- !.
sodp_prog(3086, index, [K,V,I,Z], p3086(K,1.0,I), [p3086_q/2,p3086/3]).

:- set_prolog_flag(optimise, true).
p3087_q(X,c) :- nonvar(X).
p3087_q(c,123456789012345678901234567890).
p3087_q(f(f(c)),f(b)).
p3087(A,B) :- C = [-7r5], findall(A, (((! -> C = 1) -> catch((!), error(E,_), (p3087_q(f(a),A))))), L).
p3087(C,A) :- B = f(b), findall(C, (catch(((true *-> true ; number(B))), error(E,_), ((fail *-> B @> g(C,h(C,A,C)) ; C \=@= [C])))), C).
sodp_prog(3087, random, [X,Y], p3087(X,Y), [p3087_q/2,p3087/2]).

:- set_prolog_flag(optimise, true).
p3088(X,Y,A) :- X = B, A = f(g(C,A)), Y = C.
p3088(X,Y,B) :- A = "ab", !, is_list(B), X = A, A = f(A).
p3088(X,Y,A) :- nonvar(A), X = "", X = b.
sodp_prog(3088, head, [f(U),"ab",Z,U,W], p3088(f(U),"ab",Z), [p3088/3]).

:- set_prolog_flag(optimise, true).
p3089_q(f(b),[]) :- true.
p3089_q([X|_],123456789012345678901234567890) :- var(X).
p3089_q(1,1).
p3089_t(A,B) :- A is B + a.
p3089_t(A,B) :- B = x, must_be(integer, A).
p3089(X,Y,E,C,L,Z) :- catch(p3089_t(X,Y), error(E,_), true).
sodp_prog(3089, exc, [X,Y,E,C,L,Z], p3089(X,Y,E,C,L,Z), [p3089_q/2,p3089/6,p3089_t/2]).

:- set_prolog_flag(optimise, false).
p3090_q(1r3,"ab").
p3090_q(X,Y) :- var(X).
p3090_q(f(X),123456789012345678901234567890).
p3090(g(X,b),1.0,0) :- !.
p3090(X,g(X,b),1) :- p3090_q(a,_).
sodp_prog(3090, index, [K,V,I,Z], p3090(K,[a],I), [p3090_q/2,p3090/3]).

:- set_prolog_flag(optimise, false).
p3091_q(a,1.0).
p3091_q(c,b).
p3091(C,h(g(-0.0,C),-7r5,B)) :- \+ (p3091_q(B,C)).
p3091([A],123456789012345678901234567890) :- (C = A, p3091_q(1,_)).
p3091(17,g(g(A,1.0),B)) :- (compare(A, B, [B]) -> A \== B ; true).
sodp_prog(3091, random, [X,Y], p3091(X,Y), [p3091_q/2,p3091/2]).

:- set_prolog_flag(optimise, true).
p3092_q(X,g(a,b)) :- var(X).
p3092_q([x],[x]) :- fail.
p3092_q([],f(b)) :- true.
p3092_q([],[x]).
p3092(B,C) :- C = f(f), throw(ball(_)).
sodp_prog(3092, random, [X,Y], p3092(X,Y), [p3092_q/2,p3092/2]).

:- set_prolog_flag(optimise, true).
p3093_q(X,[]) :- var(X).
p3093_q(f(f(c)),f(f(c))) :- !.
p3093(_,a,R), nonvar(X) => fail.
p3093("ab",a,R) => fail.
sodp_prog(3093, ssu, [b,K,R,Z,W], p3093(b,K,R), [p3093_q/2,p3093/3]).

:- set_prolog_flag(optimise, false).
p3094(X,Y,B) :- Y = [], A = B, C is -5.
p3094(X,Y,1) :- A = 'A b', atomic(C), A = g("ab",[C]).
sodp_prog(3094, head, [[U|W],Y,Z,U,W], p3094([U|W],Y,Z), [p3094/3]).

:- set_prolog_flag(optimise, false).
p3095_q(f(X),f(a)).
p3095_q(1.0,1r3).
p3095(B,B) :- (((B = g(h(B,B,A),f(123456789012345678901234567890)), C \= 2), call((B = f(g(C,C))))), ((fail ; p3095_q(1,A)) -> p3095_q(B,A) ; (-5 =< "a", A = g(f,B)))).
p3095(h(h(C,B,_),C,h(a,B,B)),[]) :- ((p3095_q(B,C) -> (B = g(A,A) *-> B \=@= "ab" ; B = h(g(A,B),g(-0.0,A),[B,A|A])) ; throw(ball(A))) -> findall(B, ((p3095_q(1,A) ; p3095_q(C,C))), C) ; (\+ (p3095_q(a,C)), p3095_q(B,A))).
sodp_prog(3095, random, [X,Y], p3095(X,Y), [p3095_q/2,p3095/2]).

:- set_prolog_flag(optimise, false).
p3096(X,Y,A) :- X = f(-1), !, Y = f(f(B)), C is C.
p3096(X,Y,A) :- Y = f([B|C]), C is float((C div 100)).
p3096(X,Y,C) :- X = g([B,B,-7r5|B],A), Y = 0, A = 'A b', max(0,B) =\= 0.
sodp_prog(3096, head, [[U|W],f(f(_)),Z,U,W], p3096([U|W],f(f(_)),Z), [p3096/3]).

:- set_prolog_flag(optimise, true).
p3097_q(1.0,1).
p3097_q(X,f(b)) :- nonvar(X).
p3097_q(c,b).
p3097_q(1r3,g(a,b)).
p3097(A,[B,g(C,A)]) :- \+ (call((p3097_q(_,C)))).
p3097(A,B) :- (p3097_q(1,A), min(C,100000000000000000000) < min(-5,A)).
p3097(-9223372036854775808,h(h("ab",2,A),[C,0],-1)) :- (((true, p3097_q(B,B)) ; (p3097_q(1,_) -> B is 0)) -> call(',', p3097_q(B,_), !) ; call((findall(B, (B \= _), C)))).
sodp_prog(3097, random, [X,Y], p3097(X,Y), [p3097_q/2,p3097/2]).

:- set_prolog_flag(optimise, false).
p3098_q([],f(b)).
p3098_q(g(a,b),123456789012345678901234567890).
p3098_q(g(X,X),c).
p3098_q(X,1r3) :- nonvar(X).
p3098(c,g(C,_)) :- \+ (B = f(f(-1))).
sodp_prog(3098, random, [X,Y], p3098(X,Y), [p3098_q/2,p3098/2]).

:- set_prolog_flag(optimise, true).
p3099_q(f(a),2) :- true.
p3099_q(123456789012345678901234567890,f(b)).
p3099_q(f(a),g(a,b)).
p3099(f(X),f(b),0).
p3099(X,[a,b|T],1) :- !.
p3099(f(X),1r3,2).
p3099(g(a,X),f(a),3) :- p3099_q(a,_).
p3099(X,[a,b|T],4) :- p3099_q(a,_).
sodp_prog(3099, index, [K,V,I,Z], p3099(1r3,V,I), [p3099_q/2,p3099/3]).

:- set_prolog_flag(optimise, false).
p3100_q(f(a),f(a)).
p3100_q(f(b),1.0).
p3100([f(B)|B],C) :- B = 1, p3100_q(B,C).
p3100(B,h(A,1r3,[b,-7r5,C|B])) :- ((B = B, rational(B)) ; (compound(B) ; C = B)).
p3100(B,A) :- B = B, (compare(A, A, h(A,C,C)) -> p3100_q(1,_)).
sodp_prog(3100, random, [X,Y], p3100(X,Y), [p3100_q/2,p3100/2]).

:- set_prolog_flag(optimise, false).
p3101_q(1.0,123456789012345678901234567890).
p3101_q(g(a,b),c).
p3101_q(c,123456789012345678901234567890).
p3101(h(g(123456789012345678901234567890,"ab"),f(B),h(B,C,B)),-7r5) :- throw(ball(A)).
sodp_prog(3101, random, [X,Y], p3101(X,Y), [p3101_q/2,p3101/2]).

:- set_prolog_flag(optimise, true).
p3102_q(1,123456789012345678901234567890).
p3102_q(1r3,"ab") :- !.
p3102_q(X,"ab") :- var(X).
p3102_q(b,123456789012345678901234567890).
p3102(B,B) :- ((call((integer(B))) -> (p3102_q(a,C), B is (A /\ (7 ** 2))) ; \+ (p3102_q(C,A))) -> (findall(B, (A = 123456789012345678901234567890), C), (compare(A, B, B), p3102_q(_,B)))).
sodp_prog(3102, random, [X,Y], p3102(X,Y), [p3102_q/2,p3102/2]).

:- set_prolog_flag(optimise, false).
p3103_q(f(b),2).
p3103_q(1,123456789012345678901234567890).
p3103_q(f(X),"ab").
p3103_t(A,B) :- arg(x, A, B).
p3103_t(A,B) :- B = x, A = f(B), throw(A).
p3103(X,Y,E,C,L,Z) :- catch(catch(p3103_t(X,Y), error(E,_), throw(again(x))), again(Z), true).
sodp_prog(3103, exc, [X,Y,E,C,L,Z], p3103(X,Y,E,C,L,Z), [p3103_q/2,p3103/6,p3103_t/2]).

:- set_prolog_flag(optimise, true).
p3104_q(X,123456789012345678901234567890) :- nonvar(X).
p3104_q(1r3,g(a,b)).
p3104_q(_,[]) :- true.
p3104_q(c,2).
p3104_q([X|_],Y) :- nonvar(X).
p3104_q(1,1.0).
p3104(1,[a],0).
p3104([H|T],h(a,b,c),1) :- true.
sodp_prog(3104, index, [K,V,I,Z], p3104(K,V,I), [p3104_q/2,p3104/3]).

:- set_prolog_flag(optimise, true).
p3105_q(123456789012345678901234567890,123456789012345678901234567890).
p3105_q(f(f(c)),b) :- !.
p3105_q(b,1.0).
p3105(g(X,b),h(_,_,d),0) :- true.
p3105(h(a,b,c),f(b),1) :- !.
p3105([a],1,2).
p3105([H|T],f(X),3).
p3105(h(_,_,d),"ab",4) :- p3105_q(a,_).
sodp_prog(3105, index, [K,V,I,Z], p3105(g(a,Z),V,I), [p3105_q/2,p3105/3]).

:- set_prolog_flag(optimise, true).
p3106_q(_,_).
p3106_q([],g(a,b)) :- fail.
p3106_q(2,2).
p3106(B,A) :- findall(C, (!), C).
p3106(f(g(-0.0,A)),1.0) :- (A is ((B // -5) - A), !).
sodp_prog(3106, random, [X,Y], p3106(X,Y), [p3106_q/2,p3106/2]).

:- set_prolog_flag(optimise, false).
p3107_q("ab",1r3).
p3107_q(2,"ab").
p3107_q(1.0,123456789012345678901234567890) :- !.
p3107_q(_,"ab").
p3107_q(1.0,b).
p3107_q(f(b),1.0).
p3107(b,1,0) :- !.
p3107(f(f(X)),"ab",1) :- !.
p3107(f(a),g(a,X),2) :- p3107_q(a,_).
sodp_prog(3107, index, [K,V,I,Z], p3107(f(Z),V,I), [p3107_q/2,p3107/3]).

:- set_prolog_flag(optimise, true).
p3108_q(X,2) :- nonvar(X).
p3108_q(X,f(b)) :- var(X).
p3108_q(c,1.0).
p3108(1.0,B) :- throw(ball(_)).
p3108(2,f(g(_,1r3))) :- A = [f(B),C,2], (((true ; !, B == h(f(b),[-0.0,C],[""])) ; (C == C, C = f(C))) -> (\+ (p3108_q(f(a),C)) -> p3108_q(A,B)) ; once((throw(ball(_))))).
sodp_prog(3108, random, [X,Y], p3108(X,Y), [p3108_q/2,p3108/2]).

:- set_prolog_flag(optimise, true).
p3109_q(b,[x]).
p3109_q(b,1.0).
p3109([H|T],a,R) => throw(ball(X)).
p3109(b,_,R), nonvar(X) => (R = 1 ; R = 2).
p3109(b,a,R), integer(X) => R = X.
p3109(g(X,X),Z,R), nonvar(X) => !, R = c.
sodp_prog(3109, ssu, [f(a),K,R,Z,W], p3109(f(a),K,R), [p3109_q/2,p3109/3]).

:- set_prolog_flag(optimise, true).
p3110(X,Y,A) :- X = c, X = g(B,f(A)), A = [123456789012345678901234567890|B].
p3110(X,Y,A) :- A = g(-7r5,B), A = g(A,h(_,C,-9223372036854775808)).
sodp_prog(3110, head, [f(U),Y,Z,U,W], p3110(f(U),Y,Z), [p3110/3]).

:- set_prolog_flag(optimise, false).
p3111_q(c,123456789012345678901234567890).
p3111_q("ab",f(f(c))).
p3111_q(f(f(c)),123456789012345678901234567890) :- fail.
p3111_q(f(b),[x]).
p3111_q(1.0,123456789012345678901234567890).
p3111_q(X,[]) :- var(X).
p3111(f(a),g(a,X),0) :- true.
p3111([],f(b),1) :- true.
p3111(f(f(X)),[],2).
p3111(f(b),f(a),3) :- !.
p3111(g(a,X),"ab",4).
sodp_prog(3111, index, [K,V,I,Z], p3111(K,"ab",I), [p3111_q/2,p3111/3]).

:- set_prolog_flag(optimise, true).
p3112_q(1,_).
p3112_q(f(X),f(f(c))).
p3112_q(g(X,X),f(a)) :- fail.
p3112(B,C) :- A = [[-9223372036854775808,[b,C,-9223372036854775808|A],C],g("",f(_))], (((compare(A, B, g(B,C)) -> p3112_q(a,_)), ignore((atom(A)))) -> call((\+ (!))) ; (p3112_q(C,_) ; call((B @> "")))).
p3112(h(B,f(A),h(f,C,2)),a) :- catch((integer(A)), error(E,_), (min(0,2) =< -5)).
sodp_prog(3112, random, [X,Y], p3112(X,Y), [p3112_q/2,p3112/2]).

:- set_prolog_flag(optimise, true).
p3113_q(X,a) :- var(X).
p3113_q(1r3,c).
p3113_q(g(X,X),_) :- fail.
p3113_q(f(X),[x]).
p3113(C,1.5) :- throw(C).
p3113(B,h([B,C,C],h(A,'A b',f),f(C))) :- B = A, call((C == g(c,B))).
p3113(C,_) :- (((compare(B, B, -1) ; !, p3113_q(_,C)), (C = g(_,f("ab")) ; p3113_q(f(a),C))), (call((compare(A, C, g(B,_)))), catch((rational(C)), _, (A @> -9223372036854775808)))).
sodp_prog(3113, random, [X,Y], p3113(X,Y), [p3113_q/2,p3113/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p3114_d/1.
p3114_d(0).
p3114_d(1).
p3114(X,M) :- p3114_d(X), asserta(p3114_d(8)), findall(Y, p3114_d(Y), M).
sodp_prog(3114, luv, [L,M], p3114(L,M), [p3114/2]).

:- set_prolog_flag(optimise, false).
p3115_q(f(X),2) :- true.
p3115_q(f(a),1r3) :- !.
p3115_q(g(a,b),"ab").
p3115_q("ab","ab").
p3115(A,C) :- ignore((catch(((C is (7 + -5) -> p3115_q(A,_) ; p3115_q(C,_))), ball(E), ((p3115_q(C,B) ; string(C)))))).
sodp_prog(3115, random, [X,Y], p3115(X,Y), [p3115_q/2,p3115/2]).

:- set_prolog_flag(optimise, false).
p3116_q([x],_) :- true.
p3116_q(b,1) :- fail.
p3116_q(f(f(c)),2).
p3116_q(2,f(a)).
p3116(A,C) :- A = f([[B,b|A],_,f(-0.0)]), (((A >= 100 ; C = C), (fail, B @=< g(17,A))) ; !, ((!, C = b), (true, number(B)))).
p3116(C,C) :- (fail ; !, A is 100).
sodp_prog(3116, random, [X,Y], p3116(X,Y), [p3116_q/2,p3116/2]).

:- set_prolog_flag(optimise, false).
p3117_q(X,[x]) :- var(X).
p3117_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, X = 1, Z = bound), fail.
p3117_i(last,_,_,_,_).
p3117(X,S,C,Ex,Z,L,B) :- catch((p3117_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(3117, cleanup, [X,S,C,Ex,Z,L,B], p3117(X,S,C,Ex,Z,L,B), [p3117_q/2,p3117/7,p3117_i/5]).

:- set_prolog_flag(optimise, false).
p3118(0,A,B,R) :- R is (0 xor (1r3 / (7 mod A))), R == R, T is R.
p3118(1,A,B,R) :- R is 3.
p3118(2,A,B,R) :- R is (((7 * 2) + (random_float_x /\ nan)) << 0).
sodp_prog(3118, arith, [N,R], p3118(N,1,5,R), [p3118/4]).

:- set_prolog_flag(optimise, true).
p3119_q(_,a).
p3119_q(f(b),[x]).
p3119(_,K,R) => throw(ball(X)).
p3119([H|T],a,R), p3119_q(X,_) => fail.
p3119(1.0,a,R), nonvar(X) => throw(ball(X)).
?=>(p3119(g(X,X),a,R), (R = X)).
sodp_prog(3119, qssu, [a,K,R,Z,W], p3119(a,K,R), [p3119_q/2,p3119/3]).

:- set_prolog_flag(optimise, false).
p3120_q(f(b),1r3).
p3120_q([x],1).
p3120_q(g(X,X),"ab").
p3120(B,f(B)) :- (! -> 0 =:= (C /\ 1) ; C == [g(17,B)|A]).
p3120(C,[[],f(B),C|A]) :- (A = B, !).
sodp_prog(3120, random, [X,Y], p3120(X,Y), [p3120_q/2,p3120/2]).

:- set_prolog_flag(optimise, false).
p3121_q([X|_],[x]) :- true.
p3121_q(f(f(c)),_) :- !.
p3121_q(1r3,b).
p3121_q(X,f(b)) :- var(X).
p3121_q(1r3,g(a,b)).
p3121_q(_,"ab").
p3121(f(b),1,0) :- p3121_q(a,_).
p3121(X,"ab",1).
sodp_prog(3121, index, [K,V,I,Z], p3121(K,V,I), [p3121_q/2,p3121/3]).

:- set_prolog_flag(optimise, true).
p3122_e(a,b,2).
:- table p3122_t/1, p3122_u/1.
p3122_t(X) :- p3122_e(X,Y,_), tnot(p3122_t(Y)).
p3122_u(X) :- member(X,[a,b]), tnot(p3122_u(X)).
p3122(X,T) :- member(X,[a,b,c,d]), call_delays(p3122_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(3122, tabled, [X,T], p3122(X,T), [p3122_e/3,p3122/2]).

:- set_prolog_flag(optimise, true).
p3123_q(1.0,Y).
p3123_q([],[x]) :- true.
p3123_q(1.0,[]).
p3123(g(1.5,g([],B)),B) :- (call(;, p3123_q(C,_), true) -> throw(ball(B))).
p3123(c,h(h(C,C,A),1.5,g(123456789012345678901234567890,a))) :- (catch((call(p3123_q, A, C)), ball(E), ((var(A), C = h([B,A,B|B],[C,a,_],f([]))))) -> (findall(C, (p3123_q(C,C)), C) ; (ground(A), A = A))).
p3123([C],B) :- A = f([g(A,_),h(_,_,B)]), ((throw(ball(_)) -> (float(3) >= C ; atom(A))) -> p3123_q(B,C) ; p3123_q(A,C)).
sodp_prog(3123, random, [X,Y], p3123(X,Y), [p3123_q/2,p3123/2]).

:- set_prolog_flag(optimise, false).
p3124_q(f(f(c)),1.0).
p3124_q(123456789012345678901234567890,2).
p3124(A,f(C)) :- A = [f(A),g("ab",f(C)),-1|A], call(;, p3124_q(A,_), true).
p3124(B,A) :- ((C \=@= f, B = g(g(A,-1),2)), (true, p3124_q(a,A))).
p3124(A,[g(1.5,C)]) :- catch(((((B // -5) =\= 3, A is inf) -> (compare(A, C, h(1.5,_,B)) -> A = h(C,B,g(B,_)) ; !))), E, (throw(ball(B)))).
sodp_prog(3124, random, [X,Y], p3124(X,Y), [p3124_q/2,p3124/2]).

:- set_prolog_flag(optimise, false).
p3125_q("ab",g(a,b)) :- true.
p3125_q(b,123456789012345678901234567890).
p3125(A,A) :- (! -> p3125_q(B,A) ; !).
p3125(f(f('A b')),h([1.0,B],f(A),g('A b',A))) :- A = 1, (p3125_q(A,B), !).
p3125(h(f(C),-1,g(B,A)),A) :- call((p3125_q(B,C))).
sodp_prog(3125, random, [X,Y], p3125(X,Y), [p3125_q/2,p3125/2]).

:- set_prolog_flag(optimise, false).
p3126_q(123456789012345678901234567890,b) :- !.
p3126_q(a,1r3) :- true.
p3126_q(1.0,f(f(c))).
p3126_q(a,"ab").
p3126(f(-0.0),f(123456789012345678901234567890)) :- findall(A, (once(((max(3,3) =< truncate("a"), p3126_q(f(a),B))))), B).
p3126(b,f(17)) :- (p3126_q(A,_) -> ((true -> C = g(f(B),[0|C])) -> p3126_q(C,_) ; (A is (3 // 3) -> p3126_q(1,B) ; B is (-5 xor (100 div A)))) ; catch((throw(ball(_))), error(E,_), ((B @=< C, p3126_q(A,B))))).
sodp_prog(3126, random, [X,Y], p3126(X,Y), [p3126_q/2,p3126/2]).

:- set_prolog_flag(optimise, true).
p3127_q(1r3,g(a,b)).
p3127_q(c,a).
p3127_q(f(b),_).
p3127_t(A,B) :- atom_codes(A, B).
p3127_t(A,B) :- B = x, B is 1/0.
p3127(X,Y,E,C,L,Z) :- catch(p3127_t(X,Y), E, true).
sodp_prog(3127, exc, [X,Y,E,C,L,Z], p3127(X,Y,E,C,L,Z), [p3127_q/2,p3127/6,p3127_t/2]).

:- set_prolog_flag(optimise, false).
p3128_q(f(b),1).
p3128_q([],g(a,b)).
p3128_q("ab",f(f(c))) :- true.
p3128_q(b,Y) :- !.
p3128(123456789012345678901234567890,b,0).
p3128(X,g(X,b),1) :- true.
sodp_prog(3128, index, [K,V,I,Z], p3128(f(f(c)),1.0,I), [p3128_q/2,p3128/3]).

:- set_prolog_flag(optimise, false).
p3129_q(f(a),[]).
p3129_q([],f(f(c))).
p3129_q(b,1.0).
p3129(A,B) :- (((max_tagged_integer - 100) > 7 ; !, C is (-5 rem (B >> B))) ; !, \+ (compare(A, B, C))).
sodp_prog(3129, random, [X,Y], p3129(X,Y), [p3129_q/2,p3129/2]).

:- set_prolog_flag(optimise, false).
p3130_q(a,c).
p3130_q(g(X,X),2).
p3130_q(X,a) :- nonvar(X).
p3130_q("ab",Y).
p3130(A,h(C,1r3,[b])) :- A = C, p3130_q(C,A).
p3130([f(C),[""|B],-9223372036854775808|A],f(A)) :- findall(C, (p3130_q(C,C)), B).
sodp_prog(3130, random, [X,Y], p3130(X,Y), [p3130_q/2,p3130/2]).

:- set_prolog_flag(optimise, false).
p3131_q(_,a).
p3131_q(f(b),_).
p3131_q([],Y) :- true.
p3131_q(1,[x]).
p3131(f(f(X)),1,0) :- p3131_q(a,_).
p3131(f(X),f(f(X)),1).
p3131([H|T],1,2).
sodp_prog(3131, index, [K,V,I,Z], p3131(K,V,I), [p3131_q/2,p3131/3]).

:- set_prolog_flag(optimise, true).
:- set_prolog_flag(double_quotes, codes).
p3132("ab", X) :- X = "cd".
p3132(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(3132, flags, [A,B], p3132(A,B), [p3132/2]).

:- set_prolog_flag(optimise, true).
p3133_q([X|_],f(a)).
p3133_q(b,123456789012345678901234567890) :- fail.
p3133_q(1.0,"ab").
p3133_q(1r3,1r3).
p3133_q(f(X),_) :- !.
p3133(h(a,b,c),[],0) :- true.
p3133(h(_,_,d),"ab",1).
p3133(h(a,b,c),1r3,2) :- p3133_q(a,_).
p3133(1r3,_,3) :- !.
p3133(g(X,b),a,4) :- true.
sodp_prog(3133, index, [K,V,I,Z], p3133("ab",V,I), [p3133_q/2,p3133/3]).

:- set_prolog_flag(optimise, false).
p3134_q(a,[]) :- !.
p3134_q(2,g(a,b)).
p3134_q(1.0,c).
p3134_t(A,B) :- A = f(B), throw(A).
p3134_t(A,B) :- true, p3134_q(A,B).
p3134(X,Y,E,C,L,Z) :- catch((p3134_t(X,Y), fail ; X = after), f(E,_,_), true).
sodp_prog(3134, exc, [X,Y,E,C,L,Z], p3134(X,Y,E,C,L,Z), [p3134_q/2,p3134/6,p3134_t/2]).

:- set_prolog_flag(optimise, true).
p3135(0,A,B,R) :- R is ((B << 2) * (float(A) * 7)).
p3135(1,A,B,R) :- R is gcd(truncate((2 div pi)),((2 / 2.5) rem A)), R == R, T is R.
sodp_prog(3135, arith, [N,R], p3135(N,3,5,R), [p3135/4]).

:- set_prolog_flag(optimise, false).
p3136_e(a,a,1).
p3136_e(a,b,4).
p3136_e(b,a,4).
p3136_e(b,b,1).
:- table p3136_t/2.
p3136_t(X,Y) :- p3136_e(X,Y,_).
p3136_t(X,Y) :- p3136_t(X,Z), p3136_e(Z,Y,_).
p3136(L) :- findall(X-Y, (p3136_t(X,Y)), L0), sort(L0, L).
p3136_c(X,Y) :- p3136_t(X,Y).
sodp_prog(3136, tabled, [L,M], (p3136(L), findall(X-Y, p3136_c(X,Y), M0), sort(M0,M)), [p3136_e/3,p3136/1]).

:- set_prolog_flag(optimise, false).
p3137(X,Y,C) :- A = B, C = g(A,f(C)).
p3137(X,Y,C) :- X = A, compare(C, B, [1.0,B,A]), A = g(0,g(A,1r3)), X = A.
p3137(X,Y,A) :- A = 0, Y = B, Y = C.
sodp_prog(3137, head, [1.0,"",Z,U,W], p3137(1.0,"",Z), [p3137/3]).

:- set_prolog_flag(optimise, false).
p3138_e(a,a,4).
p3138_e(a,c,4).
p3138_e(b,a,1).
p3138_e(c,a,2).
:- table p3138_t/2 as subsumptive.
p3138_t(X,Y) :- p3138_e(X,Y,_).
p3138_t(X,Y) :- p3138_e(X,Z,_), p3138_t(Z,Y).
p3138(L,M) :- findall(x, p3138_t(a,_), L), findall(Y, p3138_t(b,Y), M0), sort(M0, M).
sodp_prog(3138, tabled, [L,M], p3138(L,M), [p3138_e/3,p3138/2]).

:- set_prolog_flag(optimise, false).
p3139(A,B,C) :- catch((( nb_setval(p3139_k2, f(A)), fail ; true ), nb_setval(p3139_k2, B), C = 1r3, b_getval(p3139_k2, A)), error(E,_), C = e(E)).
p3139(x,y,z).
sodp_prog(3139, global, [A,B,C], p3139(A,B,C), [p3139/3]).

:- set_prolog_flag(optimise, false).
p3140_q("ab",1r3).
p3140_q(g(a,b),"ab").
p3140_q(1.0,1).
p3140(A,B) :- ((\+ (callable(C)), (p3140_q(1,A), C = g(f(B),g(123456789012345678901234567890,B)))), ((B is (7 xor -(C)) ; p3140_q(1,B)) ; (true ; fail))).
p3140(1,B) :- p3140_q(C,C).
p3140(C,f(A)) :- (p3140_q(A,B) ; C @< 2).
sodp_prog(3140, random, [X,Y], p3140(X,Y), [p3140_q/2,p3140/2]).

:- set_prolog_flag(optimise, true).
p3141(0,A,B,R) :- ( R is (min(-5,B) ^ 0) -> true ; R = no ).
p3141(1,A,B,R) :- C = (inf ** 1), D is C + 1, R is ((1 * A) - ((2 div A) - 0)), R2 = D.
p3141(2,A,B,R) :- C = (B >> 7), D is C + 1, R is integer(A), R2 = D.
p3141(3,A,B,R) :- 7 < 2.5, R is 100000000000000000000.
sodp_prog(3141, arith, [N,R], p3141(N,1r3,2,R), [p3141/4]).

:- set_prolog_flag(optimise, false).
p3142_q(1r3,f(f(c))).
p3142_q(123456789012345678901234567890,f(b)).
p3142_q(f(f(c)),1).
p3142(f,[1r3,[B|B],f]) :- (!, p3142_q(f(a),A)).
p3142(-0.0,C) :- A = C, catch((C is 3), E, (p3142_q(C,_))).
sodp_prog(3142, random, [X,Y], p3142(X,Y), [p3142_q/2,p3142/2]).

:- set_prolog_flag(optimise, false).
p3143_q(f(b),"ab") :- !.
p3143_q(f(X),b).
p3143(f(f(c)),B) :- B = A, (throw(ball(C)), p3143_q(B,B)).
p3143(A,B) :- \+ (((p3143_q(B,A) *-> ! ; !) ; !, findall(B, (3 =\= inf), C))).
p3143(h(f(B),C,f(2)),f(2)) :- A = A, (p3143_q(B,C), B = 1r3).
sodp_prog(3143, random, [X,Y], p3143(X,Y), [p3143_q/2,p3143/2]).

:- set_prolog_flag(optimise, false).
p3144_q(2,Y).
p3144_q("ab","ab").
p3144([H|T],_,R), atom(X) => fail.
p3144(g(X,Y),K,R) => throw(ball(X)).
p3144(f(X),Z,R) => (R = 1 ; R = 2).
sodp_prog(3144, ssu, ["ab",K,R,Z,W], p3144("ab",K,R), [p3144_q/2,p3144/3]).

:- set_prolog_flag(optimise, false).
p3145_q(1.0,1.0).
p3145_q(f(f(c)),Y).
p3145_q(1r3,a).
p3145_q(123456789012345678901234567890,c).
p3145_q(1r3,g(a,b)).
p3145([a,b|T],[],0) :- true.
p3145(f(X),1.0,1) :- !.
p3145(1.0,[a],2) :- !.
sodp_prog(3145, index, [K,V,I,Z], p3145([a],c,I), [p3145_q/2,p3145/3]).

:- set_prolog_flag(optimise, true).
p3146_q(a,f(f(c))).
p3146_q([X|_],[]).
p3146_q([x],a).
p3146(g(g(a,-9223372036854775808),b),'A b') :- A = A, p3146_q(B,A).
p3146(B,[_,h(B,A,C),f(B)|C]) :- call(->, p3146_q(A,_), true).
p3146(B,g(f(B),0)) :- A = h([A,B|B],A,[[B,A],B]), once((!)).
sodp_prog(3146, random, [X,Y], p3146(X,Y), [p3146_q/2,p3146/2]).

:- set_prolog_flag(optimise, true).
p3147_e(b,a,1).
p3147_e(c,c,2).
:- table p3147_t/2 as subsumptive.
p3147_t(X,Y) :- p3147_e(X,Y,_).
p3147_t(X,Y) :- p3147_e(X,Z,_), p3147_t(Z,Y).
p3147(L,M) :- findall(x, p3147_t(_,b), L), findall(Y, p3147_t(a,Y), M0), sort(M0, M).
sodp_prog(3147, tabled, [L,M], p3147(L,M), [p3147_e/3,p3147/2]).

:- set_prolog_flag(optimise, true).
p3148_q(_,"ab").
p3148_q(2,1) :- !.
p3148(h([c,A],f(1),f(1)),A) :- p3148_q(C,A).
p3148(C,C) :- p3148_q(B,C).
sodp_prog(3148, random, [X,Y], p3148(X,Y), [p3148_q/2,p3148/2]).

:- set_prolog_flag(optimise, false).
p3149(0,A,B,R) :- (A << -1) < 100000000000000000000, R is ((cot(2) << 10) >> (cot(A) - (max_tagged_integer xor 9223372036854775807))).
p3149(1,A,B,R) :- R is cot((B >> (2 * 2.5))).
sodp_prog(3149, arith, [N,R], p3149(N,2.5,2,R), [p3149/4]).

:- set_prolog_flag(optimise, true).
p3150_q(f(f(c)),1r3).
p3150_q(1,g(a,b)).
p3150_q(_,c).
p3150(123456789012345678901234567890,17) :- A = B, (((compare(B, B, B) ; !, p3150_q(1,A)) ; (atom(C), true)) *-> ((p3150_q(C,B) ; A is min((random_float_x >> [1]),"a")), call((float(C)))) ; ((1r3 >= abs(C) ; !) ; (nonvar(A) -> A = 0 ; p3150_q(C,C)))).
sodp_prog(3150, random, [X,Y], p3150(X,Y), [p3150_q/2,p3150/2]).

:- set_prolog_flag(optimise, false).
p3151_q([],123456789012345678901234567890).
p3151_q(b,_).
p3151(A,A) :- (((C @> A ; p3151_q(_,C)) ; (C is 1, C = b)), findall(B, ((C @=< g([],f(C)) ; p3151_q(C,_))), A)).
p3151(B,C) :- (call((compare(C, B, A))) -> (C = h(C,g(A,C),f(-9223372036854775808)) -> C \=@= g(["ab",A,2],f(1.5))) ; (C = g('A b',A) -> ! ; p3151_q(f(a),B))).
p3151(C,A) :- (p3151_q(B,C), true).
sodp_prog(3151, random, [X,Y], p3151(X,Y), [p3151_q/2,p3151/2]).

:- set_prolog_flag(optimise, false).
p3152_q(_,123456789012345678901234567890).
p3152_q(X,f(a)) :- nonvar(X).
p3152_q([],g(a,b)) :- fail.
p3152_q(b,[x]).
p3152(B,B) :- call((fail ; !, p3152_q(C,A))).
sodp_prog(3152, random, [X,Y], p3152(X,Y), [p3152_q/2,p3152/2]).

:- set_prolog_flag(optimise, true).
p3153_q([],[]) :- fail.
p3153_q(X,123456789012345678901234567890) :- nonvar(X).
p3153_q(123456789012345678901234567890,g(a,b)).
p3153(C,B) :- C = C, ((p3153_q(C,A) ; true), (compare(B, B, f(B)) ; !, true)).
p3153(B,1.0) :- catch((C = [[A,'A b',C],[C,A]]), error(E,_), (A = [b,A])).
p3153(B,g(B,f(A))) :- ((! -> compare(A, B, [_,"ab"]) ; p3153_q(B,C)) -> catch((p3153_q(A,_)), E, (C = B))).
sodp_prog(3153, random, [X,Y], p3153(X,Y), [p3153_q/2,p3153/2]).

:- set_prolog_flag(optimise, false).
p3154_q(1.0,1.0).
p3154_q(1,Y).
p3154_q(1r3,1).
p3154(C,[A,B]) :- (p3154_q(a,C), A is float(gcd(1,0))).
p3154(A,A) :- A = -1, (p3154_q(C,A), call((call((p3154_q(C,B)))))).
sodp_prog(3154, random, [X,Y], p3154(X,Y), [p3154_q/2,p3154/2]).

:- set_prolog_flag(optimise, false).
p3155_e(a,a,5).
p3155_e(a,b,1).
p3155_e(b,a,3).
p3155_e(b,b,3).
:- table p3155_t/1, p3155_u/1.
p3155_t(X) :- p3155_e(X,Y,_), tnot(p3155_t(Y)).
p3155_u(X) :- member(X,[a,b]), tnot(p3155_u(X)).
p3155(X,T) :- member(X,[a,b,c,d]), call_delays(p3155_t(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(3155, tabled, [X,T], p3155(X,T), [p3155_e/3,p3155/2]).

:- set_prolog_flag(optimise, false).
p3156_q(1r3,[x]).
p3156_q(X,Y) :- var(X).
p3156_q(1r3,"ab").
p3156_q(g(X,X),f(a)) :- fail.
p3156_q(1.0,1.0).
p3156(1,123456789012345678901234567890,0).
p3156(g(a,X),[],1) :- p3156_q(a,_).
p3156(b,h(_,_,d),2) :- !.
sodp_prog(3156, index, [K,V,I,Z], p3156(K,[],I), [p3156_q/2,p3156/3]).

:- set_prolog_flag(optimise, true).
p3157(A,B,C) :- catch((b_setval(p3157_k, f(h(A,A,123456789012345678901234567890))), nb_delete(p3157_k2), b_getval(p3157_k, C), nb_setval(p3157_k, f(h(A,"",A)))), error(E,_), C = e(E)).
p3157(x,y,z).
sodp_prog(3157, global, [A,B,C], p3157(A,B,C), [p3157/3]).

:- set_prolog_flag(optimise, false).
p3158_q([X|_],1.0).
p3158_q(X,g(a,b)) :- nonvar(X).
p3158_q(1.0,a).
p3158(C,A) :- (p3158_q(_,C) ; !, p3158_q(_,A)).
p3158(h(f(B),-1,g(B,A)),B) :- A = 0, (A = a, A is (A - -5)).
p3158(B,A) :- p3158_q(C,C).
sodp_prog(3158, random, [X,Y], p3158(X,Y), [p3158_q/2,p3158/2]).

:- set_prolog_flag(optimise, false).
p3159_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3159_w(_) :- throw(end).
p3159_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = go, Out = [X|O], p3159_h(K, O) ; Out = [B|O], p3159_h(K, O) ).
p3159(O,Os,E,B) :- findall(x, p3159_h(p3159_w([1,2,3]), O), Os).
sodp_prog(3159, shift, [O,Os,E,B], p3159(O,Os,E,B), [p3159/4,p3159_w/1,p3159_h/2]).

:- set_prolog_flag(optimise, true).
p3160_q(1.0,Y).
p3160_q(1,f(f(c))).
p3160_q(123456789012345678901234567890,c).
p3160_t(A,B) :- atom_length(A, B).
p3160_t(A,B) :- A = 1, call((A, B)).
p3160(X,Y,E,C,L,Z) :- catch(findall(X-Y, p3160_t(X,Y), L), E, true).
sodp_prog(3160, exc, [X,Y,E,C,L,Z], p3160(X,Y,E,C,L,Z), [p3160_q/2,p3160/6,p3160_t/2]).

:- set_prolog_flag(optimise, false).
p3161(A,B,C) :- catch((nb_delete(p3161_k), b_setval(p3161_k2, [g(17,"ab"),g(-0.0,B),'A b']), ( b_setval(p3161_k, f(C)), fail ; true ), ( nb_setval(p3161_k, f(A)), fail ; true )), error(E,_), C = e(E)).
p3161(x,y,z).
sodp_prog(3161, global, [A,B,C], p3161(A,B,C), [p3161/3]).

:- set_prolog_flag(optimise, false).
p3162_q([x],1).
p3162_q(g(X,X),f(f(c))) :- var(X).
p3162_q(f(a),1r3).
p3162_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p3162_q(a,X), C, fail), X == 1.
p3162_i(last,_,_,_,_).
p3162(X,S,C,Ex,Z,L,B) :- catch((p3162_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(3162, cleanup, [X,S,C,Ex,Z,L,B], p3162(X,S,C,Ex,Z,L,B), [p3162_q/2,p3162/7,p3162_i/5]).

:- set_prolog_flag(optimise, false).
p3163_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3163_w(_) :- fail.
p3163_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> R = stop, Out = [X|O], p3163_h(K, O) ; Out = [B|O], p3163_h(K, O) ).
p3163(O,Os,E,B) :- findall(x, p3163_h(p3163_w([2,1]), O), Os).
sodp_prog(3163, shift, [O,Os,E,B], p3163(O,Os,E,B), [p3163/4,p3163_w/1,p3163_h/2]).

:- set_prolog_flag(optimise, true).
p3164_e(a,b,1).
p3164_e(b,b,1).
p3164_e(c,b,1).
p3164_e(c,c,2).
:- table p3164_t(+,+,last).
p3164_t(X,Y,D) :- p3164_e(X,Y,D).
p3164(L) :- findall(X-Y-D, p3164_t(X,Y,D), L0), msort(L0, L).
sodp_prog(3164, tabled, [L], p3164(L), [p3164_e/3,p3164/1]).

:- set_prolog_flag(optimise, false).
p3165_q(2,1.0).
p3165_q([],123456789012345678901234567890) :- !.
p3165_q(123456789012345678901234567890,[]).
p3165(A,A) :- (((B = [[-1],g(C,-9223372036854775808)] *-> ground(A) ; p3165_q(1,C)) ; !, (p3165_q(_,C), p3165_q(f(a),C))) ; \+ ((atom(A), p3165_q(f(a),A)))).
p3165(f(f(17)),A) :- B = [C], findall(B, (p3165_q(B,_)), A).
p3165(C,A) :- C = -7r5, throw(ball(_)).
sodp_prog(3165, random, [X,Y], p3165(X,Y), [p3165_q/2,p3165/2]).

:- set_prolog_flag(optimise, true).
p3166(A,B,C) :- catch((( nb_setval(p3166_k2, f(A)), fail ; true ), nb_setval(p3166_k2, [g(B,17),c,_|B]), nb_delete(p3166_k2), nb_current(p3166_k2, A)), error(E,_), C = e(E)).
p3166(x,y,z).
sodp_prog(3166, global, [A,B,C], p3166(A,B,C), [p3166/3]).

:- set_prolog_flag(optimise, true).
p3167_q([x],1r3).
p3167_q(123456789012345678901234567890,1.0).
p3167(1.0,K,R), p3167_q(X,_) => true.
p3167(b,Z,R), atom(X) => R = f(X,Y).
p3167(_,Z,R) => p3167_q(X,R).
p3167([H|T],_,R), p3167_q(X,_) => R = yes.
sodp_prog(3167, ssu, [f(a),K,R,Z,W], p3167(f(a),K,R), [p3167_q/2,p3167/3]).

:- set_prolog_flag(optimise, false).
p3168(0,A,B,R) :- C = -(B), D is C + 1, R is -5, R2 = D.
p3168(1,A,B,R) :- R is ((7 * (1 - 1)) mod (2.5 /\ (2.5 /\ 1))).
sodp_prog(3168, arith, [N,R], p3168(N,a,5,R), [p3168/4]).

:- set_prolog_flag(optimise, true).
p3169_q(g(a,b),c).
p3169_q(g(X,X),c).
p3169(f(A),123456789012345678901234567890) :- B = [C,[B,C,f],f(f(17))], (((true ; !, p3169_q(B,B)), (fail, true)) -> p3169_q(B,B) ; ((compound(B), B = h(f(C),1.0,f(17))), (float(A), compare(A, B, [[],B,A])))).
p3169(1.0,B) :- (call(',', p3169_q(C,_), !), call((p3169_q(1,C)))).
sodp_prog(3169, random, [X,Y], p3169(X,Y), [p3169_q/2,p3169/2]).

:- set_prolog_flag(optimise, false).
p3170_q(a,f(a)).
p3170_q(1r3,b).
p3170_q(a,f(f(c))) :- fail.
p3170(f(a),_,0) :- !.
p3170(f(b),[a,b|T],1) :- true.
p3170(1r3,X,2).
p3170(1.0,f(a),3).
p3170("ab",123456789012345678901234567890,4).
sodp_prog(3170, index, [K,V,I,Z], p3170(K,V,I), [p3170_q/2,p3170/3]).

:- set_prolog_flag(optimise, false).
p3171_q(b,b).
p3171_q([X|_],f(a)).
p3171_q(1r3,b).
p3171([h("",1.5,B),g(B,C),g(A,1)],[]) :- (B is 2, A = A).
sodp_prog(3171, random, [X,Y], p3171(X,Y), [p3171_q/2,p3171/2]).

:- set_prolog_flag(optimise, false).
p3172(0,A,B,R) :- catch(R is 2, error(E,C), R = caught(E,C)).
p3172(1,A,B,R) :- R is \((2 ^ 0)), R == R, T is R.
p3172(2,A,B,R) :- catch(R is (1r3 ^ 2), error(E,C), R = caught(E,C)).
p3172(3,A,B,R) :- catch(R is gcd((sign(3) * (random_float_x * 1)),\(integer(-5))), error(E,C), R = caught(E,C)).
sodp_prog(3172, arith, [N,R], p3172(N,1r3,0,R), [p3172/4]).

:- set_prolog_flag(optimise, false).
p3173(0,A,B,R) :- 2.5 > (100000000000000000000 /\ (3 /\ 2)), R is (3 >> sqrt((1 * 0))).
p3173(1,A,B,R) :- R is -5.
sodp_prog(3173, arith, [N,R], p3173(N,1,0.0,R), [p3173/4]).

:- set_prolog_flag(optimise, false).
p3174_e(a,a,3).
p3174_e(a,b,1).
p3174_e(b,a,5).
p3174_e(c,a,3).
:- table p3174_t/2.
p3174_t(X,X) :- p3174_e(X,_,_).
p3174_t(X,Y) :- p3174_e(X,Z,_), p3174_t(Z,Y).
p3174(L) :- findall(X-Y, (p3174_t(X,Y)), L0), sort(L0, L).
p3174_c(X,Y) :- p3174_t(X,Y).
sodp_prog(3174, tabled, [L,M], (p3174(L), findall(X-Y, p3174_c(X,Y), M0), sort(M0,M)), [p3174_e/3,p3174/1]).

:- set_prolog_flag(optimise, false).
:- set_prolog_flag(double_quotes, chars).
p3175("ab", X) :- X = "cd".
p3175(X, Y) :- X = f(""), Y = ["a"|"b"].
:- set_prolog_flag(double_quotes, codes).
:- set_prolog_flag(double_quotes, string).
sodp_prog(3175, flags, [A,B], p3175(A,B), [p3175/2]).

:- set_prolog_flag(optimise, false).
p3176_q(1.0,1).
p3176_q(b,1r3) :- fail.
p3176_q([x],[x]) :- true.
p3176_q([x],1.0).
p3176(g(1r3,f(A)),g(C,f(1.0))) :- (call(((C = B, B @> f(g(17,A))))), ((p3176_q(A,_) ; !, A = 17), \+ (true))).
p3176(B,C) :- p3176_q(A,B).
p3176(B,h([2,17|A],b,B)) :- A = 1.0, ((p3176_q(a,B) -> C == f(f(1.5)) ; C = g(f,1)) -> catch((p3176_q(a,C)), error(E,_), (p3176_q(A,A))) ; (true, !)).
sodp_prog(3176, random, [X,Y], p3176(X,Y), [p3176_q/2,p3176/2]).

:- set_prolog_flag(optimise, false).
p3177_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3177_w(_) :- shift(end).
p3177_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p3177_h(K, O) ; Out = [B|O], p3177_h(K, O) ).
p3177(O,Os,E,B) :- catch(p3177_h(p3177_w([a,f(B),a]), O), E, true).
sodp_prog(3177, shift, [O,Os,E,B], p3177(O,Os,E,B), [p3177/4,p3177_w/1,p3177_h/2]).

:- set_prolog_flag(optimise, false).
p3178(A,B,C) :- catch((A = [], b_getval(p3178_k, B), b_getval(p3178_k, C), b_setval(p3178_k, "ab")), error(E,_), C = e(E)).
p3178(x,y,z).
sodp_prog(3178, global, [A,B,C], p3178(A,B,C), [p3178/3]).

:- set_prolog_flag(optimise, false).
p3179_q([x],a).
p3179_q("ab","ab").
?=>((p3179(1,Z,R), p3179_q(X,_)), (R = X)).
p3179(g(X,Y),_,R) => throw(ball(X)).
?=>((p3179(f(X),K,R), X \== Y), (!, R = c)).
sodp_prog(3179, qssu, [1,K,R,Z,W], p3179(1,K,R), [p3179_q/2,p3179/3]).

:- set_prolog_flag(optimise, true).
p3180_q("ab",Y).
p3180_q(1r3,"ab").
p3180(A,h(g(B,f),b,[])) :- (! *-> string(C) ; C = -1).
sodp_prog(3180, random, [X,Y], p3180(X,Y), [p3180_q/2,p3180/2]).

:- set_prolog_flag(optimise, false).
p3181_q(g(a,b),_).
p3181_q([x],1r3).
p3181_q(X,1) :- nonvar(X).
p3181_q([],[]) :- true.
p3181(123456789012345678901234567890,g(f(C),1r3)) :- call(((p3181_q(A,A), compare(C, C, [])))).
p3181(B,A) :- throw(ball(_)).
p3181(B,g(B,[17,1.0,17])) :- (p3181_q(A,C) -> (A = g(_,h(c,'A b',1.5)) *-> ! ; p3181_q(A,B)) ; (! ; fail)).
sodp_prog(3181, random, [X,Y], p3181(X,Y), [p3181_q/2,p3181/2]).

:- set_prolog_flag(optimise, true).
p3182_q("ab",[x]).
p3182_q([X|_],b).
p3182_q([],1).
p3182_t(A,B) :- msort(A, B).
p3182_t(A,B) :- B = x, call(A).
p3182(X,Y,E,C,L,Z) :- catch((p3182_t(X,Y), fail ; X = after), error(E,_), true).
sodp_prog(3182, exc, [X,Y,E,C,L,Z], p3182(X,Y,E,C,L,Z), [p3182_q/2,p3182/6,p3182_t/2]).

:- set_prolog_flag(optimise, false).
p3183_q(123456789012345678901234567890,123456789012345678901234567890).
p3183_q(f(b),1.0) :- !.
?=>((p3183("ab",Z,R), X \== Y), (R = H-T)).
p3183(b,Z,R), atom(X) => R = X.
p3183(X,K,R), integer(X) => R = yes.
sodp_prog(3183, qssu, [7,K,R,Z,W], p3183(7,K,R), [p3183_q/2,p3183/3]).

:- set_prolog_flag(optimise, true).
p3184_q(g(a,b),b).
p3184_q(2,"ab").
p3184(A,B) :- ((p3184_q(_,_) ; p3184_q(A,B)), ((nan << -1) > C, true)).
sodp_prog(3184, random, [X,Y], p3184(X,Y), [p3184_q/2,p3184/2]).

:- set_prolog_flag(optimise, false).
p3185_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3185_w(_) :- throw(end).
p3185_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p3185_h(K, O) ; Out = [B|O], p3185_h(K, O) ).
p3185(O,Os,E,B) :- p3185_h(p3185_w([2,1]), O).
sodp_prog(3185, shift, [O,Os,E,B], p3185(O,Os,E,B), [p3185/4,p3185_w/1,p3185_h/2]).

:- set_prolog_flag(optimise, true).
p3186_e(b,b,2).
p3186_e(c,a,2).
p3186_e(c,c,2).
:- table p3186_t/2 as subsumptive.
p3186_t(X,Y) :- p3186_e(X,Y,_).
p3186_t(X,Y) :- p3186_e(X,Z,_), p3186_t(Z,Y).
p3186(L,M) :- findall(x, p3186_t(a,_), L), findall(Y, p3186_t(Y,Y), M0), sort(M0, M).
sodp_prog(3186, tabled, [L,M], p3186(L,M), [p3186_e/3,p3186/2]).

:- set_prolog_flag(optimise, false).
p3187_q(g(X,X),f(b)).
p3187_q(f(b),b).
p3187(A,f(A)) :- findall(C, (true), A).
sodp_prog(3187, random, [X,Y], p3187(X,Y), [p3187_q/2,p3187/2]).

:- set_prolog_flag(optimise, true).
p3188(0,A,B,R) :- R is (random_float_x - 3).
p3188(1,A,B,R) :- R is B.
p3188(2,A,B,R) :- catch(R is max("a","a"), error(E,C), R = caught(E,C)).
sodp_prog(3188, arith, [N,R], p3188(N,a,0.0,R), [p3188/4]).

:- set_prolog_flag(optimise, true).
p3189(A,B,C) :- catch((A = -7r5, nb_current(p3189_k, B), ( nb_setval(p3189_k, f(C)), fail ; true ), nb_delete(p3189_k)), error(E,_), C = e(E)).
p3189(x,y,z).
sodp_prog(3189, global, [A,B,C], p3189(A,B,C), [p3189/3]).

:- set_prolog_flag(optimise, false).
p3190_q(X,f(a)) :- var(X).
p3190_q(f(f(c)),"ab").
p3190_q(2,f(f(c))).
p3190_t(A,B) :- A is B + a.
p3190_t(A,B) :- p3190_q(A,B), throw(f(A,B,_)).
p3190(X,Y,E,C,L,Z) :- catch(findall(X-Y, p3190_t(X,Y), L), E, true).
sodp_prog(3190, exc, [X,Y,E,C,L,Z], p3190(X,Y,E,C,L,Z), [p3190_q/2,p3190/6,p3190_t/2]).

:- set_prolog_flag(optimise, false).
p3191_q([],f(a)).
p3191_q(g(a,b),[]) :- fail.
p3191([B,g(1r3,_),17],B) :- p3191_q(B,A).
sodp_prog(3191, random, [X,Y], p3191(X,Y), [p3191_q/2,p3191/2]).

:- set_prolog_flag(optimise, true).
p3192_q("ab",b).
p3192_q([],2).
p3192_q(f(X),1r3) :- true.
p3192(C,A) :- p3192_q(B,_).
p3192(A,B) :- p3192_q(A,_).
p3192(h([123456789012345678901234567890,C,B],'A b',f([])),f([-7r5])) :- (p3192_q(A,C) ; !, B = 1r3).
sodp_prog(3192, random, [X,Y], p3192(X,Y), [p3192_q/2,p3192/2]).

:- set_prolog_flag(optimise, false).
p3193(0,A,B,R) :- nan > ((A / A) // (9223372036854775807 mod -5)), R is 0.
p3193(1,A,B,R) :- max(abs(2),(7 >> 1)) =< B, R is 0.
sodp_prog(3193, arith, [N,R], p3193(N,3,0.0,R), [p3193/4]).

:- set_prolog_flag(optimise, false).
p3194_q(X,[]) :- var(X).
p3194_q([],g(a,b)).
p3194(A,g(B,[-7r5,A,B|B])) :- B = g(g(g(17,C),h(B,C,c)),[f(A),f(A),g(A,A)]), (string(C) ; p3194_q(B,B)).
p3194(A,B) :- (C \== A -> compare(C, C, f(-0.0)) ; p3194_q(A,_)).
sodp_prog(3194, random, [X,Y], p3194(X,Y), [p3194_q/2,p3194/2]).

:- set_prolog_flag(optimise, true).
p3195_q("ab",f(b)).
p3195_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, !, exception(Ex), Z = bound), true, !.
p3195_i(last,_,_,_,_).
p3195(X,S,C,Ex,Z,L,B) :- catch(once(p3195_i(X,S,C,Ex,Z)), B, true).
sodp_prog(3195, cleanup, [X,S,C,Ex,Z,L,B], p3195(X,S,C,Ex,Z,L,B), [p3195_q/2,p3195/7,p3195_i/5]).

:- set_prolog_flag(optimise, true).
p3196_q(2,123456789012345678901234567890).
p3196_q([X|_],g(a,b)).
p3196_q("ab",2).
p3196_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, true, fail), fail.
p3196_i(last,_,_,_,_).
p3196(X,S,C,Ex,Z,L,B) :- catch((p3196_i(X,S,C,Ex,Z) -> true ; true), B, true).
sodp_prog(3196, cleanup, [X,S,C,Ex,Z,L,B], p3196(X,S,C,Ex,Z,L,B), [p3196_q/2,p3196/7,p3196_i/5]).

:- set_prolog_flag(optimise, false).
p3197_q([x],1.0).
p3197_q(c,1r3).
p3197_q(g(a,b),"ab").
p3197_q(f(f(c)),f(a)).
p3197(f(X),1,0) :- !.
p3197(f(f(X)),123456789012345678901234567890,1).
sodp_prog(3197, index, [K,V,I,Z], p3197(1r3,f(a),I), [p3197_q/2,p3197/3]).

:- set_prolog_flag(optimise, false).
p3198_q(g(a,b),2).
p3198_q(1,Y).
p3198(g(X,Y),Z,R), X == a => throw(ball(X)).
p3198("ab",K,R), nonvar(X) => !, R = c.
p3198(_,_,R), (X == a ; X == b) => fail.
sodp_prog(3198, ssu, [7,K,R,Z,W], p3198(7,K,R), [p3198_q/2,p3198/3]).

:- set_prolog_flag(optimise, true).
p3199(X,Y,A) :- Y = g(2,g(1.5,C)).
p3199(X,Y,C) :- X = "ab", X = 123456789012345678901234567890, Y = -0.0.
sodp_prog(3199, head, [X,Y,Z,U,W], p3199(X,Y,Z), [p3199/3]).

:- set_prolog_flag(optimise, true).
p3200_q(_,2).
p3200_q(1,[]).
p3200_q(X,f(b)) :- var(X).
p3200_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, p3200_q(a,X), true), true.
p3200_i(last,_,_,_,_).
p3200(X,S,C,Ex,Z,L,B) :- catch(p3200_i(X,S,C,Ex,Z), B, true).
sodp_prog(3200, cleanup, [X,S,C,Ex,Z,L,B], p3200(X,S,C,Ex,Z,L,B), [p3200_q/2,p3200/7,p3200_i/5]).

:- set_prolog_flag(optimise, false).
p3201(A,B,C) :- catch((b_getval(p3201_k, A), b_getval(p3201_k2, B), nb_setval(p3201_k, g(-9223372036854775808,0))), error(E,_), C = e(E)).
p3201(x,y,z).
sodp_prog(3201, global, [A,B,C], p3201(A,B,C), [p3201/3]).

:- set_prolog_flag(optimise, false).
p3202(X,Y,A) :- !, A = B, A = ["",h(B,C,C)], A is C, Y = h(f(C),1,f(B)).
p3202(X,Y,C) :- Y = g(f(B),'A b'), !.
p3202(X,Y,123456789012345678901234567890) :- Y = g(b,[c,A]).
sodp_prog(3202, head, [[[]],g(U,W),Z,U,W], p3202([[]],g(U,W),Z), [p3202/3]).

:- set_prolog_flag(optimise, true).
p3203_q(1r3,[]).
p3203_q(X,g(a,b)) :- nonvar(X).
p3203_q(2,f(a)).
p3203(C,c) :- B = f(A), throw(ball(C)).
p3203(B,B) :- C = B, call(p3203_q, A, B).
sodp_prog(3203, random, [X,Y], p3203(X,Y), [p3203_q/2,p3203/2]).

:- set_prolog_flag(optimise, true).
p3204_q(a,f(f(c))).
p3204_q(1,"ab").
p3204_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, true, !, Z = bound), X > 1.
p3204_i(last,_,_,_,_).
p3204(X,S,C,Ex,Z,L,B) :- catch(once(p3204_i(X,S,C,Ex,Z)), B, true).
sodp_prog(3204, cleanup, [X,S,C,Ex,Z,L,B], p3204(X,S,C,Ex,Z,L,B), [p3204_q/2,p3204/7,p3204_i/5]).

:- set_prolog_flag(optimise, false).
p3205_q(1.0,2).
p3205_q(f(f(c)),1r3).
p3205_q(_,f(a)).
p3205("ab",_,0).
p3205("ab",1.0,1) :- p3205_q(a,_).
p3205([a,b|T],g(X,b),2) :- p3205_q(a,_).
p3205(f(f(X)),b,3) :- p3205_q(a,_).
sodp_prog(3205, index, [K,V,I,Z], p3205([a,b,c],c,I), [p3205_q/2,p3205/3]).

:- set_prolog_flag(optimise, true).
p3206_q([X|_],c).
p3206_q(2,"ab").
p3206_q(a,b).
p3206_q(_,c).
p3206(f(1.0),C) :- findall(B, (((true -> true ; A @< h(f(B),f(f),g(1,B))), (\(2.5) > 1 -> C \=@= f(1) ; compare(B, A, h(-1,C,C))))), C).
p3206(g([-1,-9223372036854775808],f("ab")),g(h(c,A,B),[[],C,0])) :- B = f(b), findall(C, (C = h(A,f(0),f(C))), A).
sodp_prog(3206, random, [X,Y], p3206(X,Y), [p3206_q/2,p3206/2]).

:- set_prolog_flag(optimise, true).
p3207_q(f(a),1.0) :- !.
p3207_q(1,f(b)).
p3207(a,_,R) => (R = 1 ; R = 2).
p3207(_,K,R), X == a => throw(ball(X)).
p3207(g(X,X),a,R), p3207_q(X,_) => R = f(X,Y).
p3207([H|T],a,R) => throw(ball(X)).
sodp_prog(3207, ssu, [f(Z),K,R,Z,W], p3207(f(Z),K,R), [p3207_q/2,p3207/3]).

:- set_prolog_flag(optimise, true).
p3208(0,A,B,R) :- catch(R is e, error(E,C), R = caught(E,C)).
p3208(1,A,B,R) :- ((2 /\ 2) // (1 div pi)) =:= 100, R is A.
sodp_prog(3208, arith, [N,R], p3208(N,3,0,R), [p3208/4]).

:- set_prolog_flag(optimise, false).
p3209(0,A,B,R) :- R is B.
p3209(1,A,B,R) :- R is A, R == R, T is R.
p3209(2,A,B,R) :- R is (1 + (0 xor 7)), R == R, T is R.
sodp_prog(3209, arith, [N,R], p3209(N,-7,5,R), [p3209/4]).

:- set_prolog_flag(optimise, false).
p3210_q([x],2) :- !.
p3210_q(123456789012345678901234567890,[x]).
p3210_q(X,f(a)) :- var(X).
p3210_i(X,S,C,Ex,Z) :- setup_call_catcher_cleanup(S = set, p3210_q(_,X), !, Z = bound), throw(after).
p3210_i(last,_,_,_,_).
p3210(X,S,C,Ex,Z,L,B) :- catch((p3210_i(X,S,C,Ex,Z), !), B, true).
sodp_prog(3210, cleanup, [X,S,C,Ex,Z,L,B], p3210(X,S,C,Ex,Z,L,B), [p3210_q/2,p3210/7,p3210_i/5]).

:- set_prolog_flag(optimise, true).
p3211(X,Y,A) :- Y = f(-1).
p3211(X,Y,B) :- Y = f(f(B)).
sodp_prog(3211, head, [f(U),g(U,W),Z,U,W], p3211(f(U),g(U,W),Z), [p3211/3]).

:- set_prolog_flag(optimise, true).
p3212_q(f(b),1).
p3212_q(a,b).
p3212_q(f(b),1r3).
p3212_q(1,g(a,b)).
p3212_q(1r3,_).
p3212([a],1.0,0) :- !.
p3212(f(a),1r3,1) :- p3212_q(a,_).
p3212([a,b|T],h(_,_,d),2).
p3212(f(f(X)),"ab",3).
sodp_prog(3212, index, [K,V,I,Z], p3212(K,c,I), [p3212_q/2,p3212/3]).

:- set_prolog_flag(optimise, false).
:- dynamic p3213_d/1.
p3213_d(0).
p3213(X,M) :- p3213_d(X), retract(p3213_d(0)), findall(Y, p3213_d(Y), M).
sodp_prog(3213, luv, [L,M], p3213(L,M), [p3213/2]).

:- set_prolog_flag(optimise, false).
p3214_q(123456789012345678901234567890,2).
p3214_q(1.0,f(b)).
p3214(B,f(2)) :- (p3214_q(B,A) ; (p3214_q(B,A) ; p3214_q(1,A))).
p3214([h(A,C,_),-0.0,f(A)|B],B) :- (B = -0.0, p3214_q(f(a),C)).
sodp_prog(3214, random, [X,Y], p3214(X,Y), [p3214_q/2,p3214/2]).

:- set_prolog_flag(optimise, true).
p3215_q([],[]).
p3215_q(b,Y).
p3215_q(f(f(c)),1r3).
p3215_t(A,B) :- arg(x, A, B).
p3215_t(A,B) :- p3215_q(A,B), arg(x, A, B).
p3215(X,Y,E,C,L,Z) :- catch(findall(X-Y, p3215_t(X,Y), L), E, true).
sodp_prog(3215, exc, [X,Y,E,C,L,Z], p3215(X,Y,E,C,L,Z), [p3215_q/2,p3215/6,p3215_t/2]).

:- set_prolog_flag(optimise, false).
p3216_q(123456789012345678901234567890,1r3).
p3216_q(f(a),a).
p3216(1r3,C) :- p3216_q(A,_).
p3216(A,B) :- (((! -> p3216_q(_,A)) *-> (A = C, !) ; (A = B, C = A)) ; \+ ((!, rational(A)))).
p3216(f(h(B,a,B)),A) :- p3216_q(B,A).
sodp_prog(3216, random, [X,Y], p3216(X,Y), [p3216_q/2,p3216/2]).

:- set_prolog_flag(optimise, false).
:- dynamic p3217_d/1.
p3217_d(0).
p3217_d(1).
p3217_d(2).
p3217(X,M) :- p3217_d(X), retract(p3217_d(0)), findall(Y, p3217_d(Y), M).
sodp_prog(3217, luv, [L,M], p3217(L,M), [p3217/2]).

:- set_prolog_flag(optimise, false).
p3218_q(f(X),_) :- var(X).
p3218_q(c,c).
p3218([f(A),123456789012345678901234567890],f(f(c))) :- throw(B).
p3218(B,C) :- ((A = [f(17)|B] ; C = 123456789012345678901234567890) ; catch((true), _, (ground(A)))).
p3218(C,"") :- catch((((A = g(C,1.5), A is ((C mod 2.5) /\ (B // -5))), (B = h(g(A,C),"",h(1.0,0,C)) *-> p3218_q(B,A) ; C = B))), E, (call(((p3218_q(B,_), p3218_q(f(a),_)))))).
sodp_prog(3218, random, [X,Y], p3218(X,Y), [p3218_q/2,p3218/2]).

:- set_prolog_flag(optimise, false).
p3219(X,Y,B) :- X = B, Y = f(B).
p3219(X,Y,A) :- X = f(-7r5), Y = "ab", rational(C).
sodp_prog(3219, head, [f(-9223372036854775808),g("",1.0),Z,U,W], p3219(f(-9223372036854775808),g("",1.0),Z), [p3219/3]).

:- set_prolog_flag(optimise, true).
p3220_q(1r3,1.0).
p3220_q([X|_],b) :- true.
p3220(B,f(f(17))) :- B = h(_,f(g(C,A)),g(1r3,f(-0.0))), p3220_q(B,C).
p3220(B,A) :- findall(C, (compare(B, A, C)), A).
p3220([],B) :- p3220_q(A,C).
sodp_prog(3220, random, [X,Y], p3220(X,Y), [p3220_q/2,p3220/2]).

:- set_prolog_flag(optimise, false).
p3221_q(f(a),_).
p3221_q(c,[x]).
p3221_q(a,[]).
p3221_q("ab",b) :- fail.
p3221(A,C) :- (((! ; true), (p3221_q(B,A) -> true)), throw(oops)).
sodp_prog(3221, random, [X,Y], p3221(X,Y), [p3221_q/2,p3221/2]).

:- set_prolog_flag(optimise, false).
p3222_e(a,a,1).
p3222_e(c,b,3).
p3222_e(c,c,1).
p3222_e(c,d,4).
:- table p3222_t/1, p3222_u/1.
p3222_t(X) :- p3222_e(X,Y,_), tnot(p3222_t(Y)).
p3222_u(X) :- member(X,[a,b]), tnot(p3222_u(X)).
p3222(X,T) :- member(X,[a,b,c,d]), call_delays(p3222_u(X), D), ( D == true -> T = true ; T = undefined ) .
sodp_prog(3222, tabled, [X,T], p3222(X,T), [p3222_e/3,p3222/2]).

:- set_prolog_flag(optimise, false).
p3223_q(c,Y).
p3223_q(_,f(a)).
p3223([f('A b')],-0.0) :- catch((\+ (C = A)), ball(E), ((C is (cot(100) - (A * 1)), !))).
sodp_prog(3223, random, [X,Y], p3223(X,Y), [p3223_q/2,p3223/2]).

:- set_prolog_flag(optimise, false).
p3224_e(a,b,3).
p3224_e(a,c,4).
p3224_e(a,d,5).
p3224_e(c,a,2).
p3224_e(c,c,2).
p3224_e(c,d,5).
:- table p3224_t/2.
p3224_t(X,Y) :- p3224_e(X,Y,_).
p3224_t(X,Y) :- p3224_t(X,Z), p3224_t(Z,Y).
p3224(L) :- findall(X-Y, (p3224_t(X,Y)), L0), sort(L0, L).
p3224_c(X,Y) :- p3224_t(a,Y).
sodp_prog(3224, tabled, [L,M], (p3224(L), findall(X-Y, p3224_c(X,Y), M0), sort(M0,M)), [p3224_e/3,p3224/1]).

:- set_prolog_flag(optimise, false).
p3225(X,Y,B) :- X = 123456789012345678901234567890.
p3225(X,Y,B) :- !, A = c.
sodp_prog(3225, head, [X,Y,Z,U,W], p3225(X,Y,Z), [p3225/3]).

:- set_prolog_flag(optimise, true).
p3226_q("ab",1r3).
p3226_q(c,[]).
p3226_q(1r3,Y).
p3226_q(f(f(c)),b) :- fail.
p3226(f(B),B) :- \+ (p3226_q(C,A)).
p3226([h(B,B,1)],C) :- (p3226_q(_,A), C = B).
sodp_prog(3226, random, [X,Y], p3226(X,Y), [p3226_q/2,p3226/2]).

:- set_prolog_flag(optimise, true).
p3227_e(a,a,1).
p3227_e(a,b,5).
p3227_e(b,a,4).
p3227_e(b,b,5).
p3227_e(c,a,2).
p3227_e(c,b,4).
:- table p3227_t(+,+,lattice(shortest/3)).
shortest(A,B,C) :- ( A =< B -> C = A ; C = B ).
p3227_t(X,Y,D) :- p3227_e(X,Y,D).
p3227_t(X,Y,D) :- p3227_t(X,Z,D1), p3227_e(Z,Y,D2), D is D1+D2.
p3227(L) :- findall(X-Y-D, p3227_t(X,Y,D), L0), msort(L0, L).
sodp_prog(3227, tabled, [L], p3227(L), [p3227_e/3,p3227/1]).

:- set_prolog_flag(optimise, true).
p3228(X,Y,[g(f(-1),C),[]]) :- A = f(f(-1)), !.
p3228(X,Y,A) :- A = A, Y = g(B,2), A \=@= f(h(A,C,f)), X = g(f,g(C,C)).
p3228(X,Y,B) :- Y = f(c).
sodp_prog(3228, head, [f(U),g(1,[-7r5,1]),Z,U,W], p3228(f(U),g(1,[-7r5,1]),Z), [p3228/3]).

:- set_prolog_flag(optimise, true).
:- dynamic p3229_d/1.
p3229_d(0).
p3229_d(1).
p3229_w(0) :- !.
p3229_w(N) :- ( p3229_d(_), assertz((p3229_d(7) :- true)), fail ; true ), M is N - 1, p3229_w(M).
p3229(L,M) :- p3229_w(2), findall(Y, p3229_d(Y), L), M = x.
sodp_prog(3229, luv, [L,M], p3229(L,M), [p3229/2]).

:- set_prolog_flag(optimise, false).
p3230_q([],[]) :- fail.
p3230_q(123456789012345678901234567890,_).
p3230_q(c,[]) :- fail.
p3230(C,C) :- findall(A, (p3230_q(C,B)), A).
p3230([17,f(123456789012345678901234567890),A],B) :- (C = 1.5 -> C \=@= f(f(-7r5)) ; true).
p3230(h(f(1),0,h(A,B,A)),C) :- A = 123456789012345678901234567890, (p3230_q(B,B), A = A).
sodp_prog(3230, random, [X,Y], p3230(X,Y), [p3230_q/2,p3230/2]).

:- set_prolog_flag(optimise, false).
p3231_q(f(a),f(b)).
p3231_q(g(a,b),[x]).
p3231_q(b,b) :- !.
p3231_t(A,B) :- call(A).
p3231_t(A,B) :- p3231_q(A,B), succ(A, 0).
p3231(X,Y,E,C,L,Z) :- catch(findall(X-Y, p3231_t(X,Y), L), E, true).
sodp_prog(3231, exc, [X,Y,E,C,L,Z], p3231(X,Y,E,C,L,Z), [p3231_q/2,p3231/6,p3231_t/2]).

:- set_prolog_flag(optimise, true).
p3232_q(a,Y).
p3232_q(b,a).
p3232_q([x],[x]) :- fail.
p3232_q(X,_) :- nonvar(X).
p3232(1.0,_,0) :- true.
p3232([],f(f(X)),1).
p3232(h(_,_,d),1.0,2).
sodp_prog(3232, index, [K,V,I,Z], p3232(K,V,I), [p3232_q/2,p3232/3]).

:- set_prolog_flag(optimise, false).
p3233_q(2,b) :- fail.
p3233_q("ab",1r3).
p3233_q(X,f(b)) :- var(X).
p3233(h(c,'A b',f("ab")),A) :- throw(ball(_)).
sodp_prog(3233, random, [X,Y], p3233(X,Y), [p3233_q/2,p3233/2]).

:- set_prolog_flag(optimise, false).
p3234_q(c,a).
p3234_q(g(a,b),b).
p3234(A,h(f(A),['A b'|C],1r3)) :- ((!, p3234_q(a,A)) ; (C = A ; p3234_q(1,B))).
p3234(C,B) :- ((A is ((C * A) - 7) *-> ! ; compound(C)) -> p3234_q(B,C) ; (sqrt(B) =:= 3, A = A)).
p3234(B,C) :- B = 2, p3234_q(A,C).
sodp_prog(3234, random, [X,Y], p3234(X,Y), [p3234_q/2,p3234/2]).

:- set_prolog_flag(optimise, false).
p3235_q(X,"ab") :- nonvar(X).
p3235_q("ab",f(a)).
p3235(B,f(f(1r3))) :- catch((B = f(2)), _, (p3235_q(A,C))).
sodp_prog(3235, random, [X,Y], p3235(X,Y), [p3235_q/2,p3235/2]).

:- set_prolog_flag(optimise, true).
p3236_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3236_w(_) :- shift(end).
p3236_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p3236_h(K, O) ; Out = [B|O], p3236_h(K, O) ).
p3236(O,Os,E,B) :- (p3236_h(p3236_w([2,1]), O), !).
sodp_prog(3236, shift, [O,Os,E,B], p3236(O,Os,E,B), [p3236/4,p3236_w/1,p3236_h/2]).

:- set_prolog_flag(optimise, true).
p3237_q([],123456789012345678901234567890).
p3237_q(a,123456789012345678901234567890).
p3237_q(_,[]).
p3237(B,A) :- p3237_q(C,B).
p3237(f(1r3),C) :- (B \=@= A ; !, B = 123456789012345678901234567890).
sodp_prog(3237, random, [X,Y], p3237(X,Y), [p3237_q/2,p3237/2]).

:- set_prolog_flag(optimise, false).
p3238(0,A,B,R) :- C = 100, D is C + 1, R is B, R2 = D.
p3238(1,A,B,R) :- catch(R is (B * cot(min(pi,3))), error(E,C), R = caught(E,C)).
p3238(2,A,B,R) :- R is 2.5.
p3238(3,A,B,R) :- R is 2.5.
sodp_prog(3238, arith, [N,R], p3238(N,1r3,0.0,R), [p3238/4]).

:- set_prolog_flag(optimise, false).
p3239(0,A,B,R) :- catch(R is 2.5, error(E,C), R = caught(E,C)).
p3239(1,A,B,R) :- A =:= float(-(7)), R is ([1] >> ((B >> 100) div cot(9223372036854775807))).
p3239(2,A,B,R) :- R is 2.
p3239(3,A,B,R) :- 1 =:= 3, R is inf.
sodp_prog(3239, arith, [N,R], p3239(N,1,5,R), [p3239/4]).

:- set_prolog_flag(optimise, true).
p3240_q([x],a) :- fail.
p3240_q([X|_],2).
p3240_q(c,f(b)).
p3240_q([],f(a)).
p3240(g(C,h(B,A,B)),f(-0.0)) :- (p3240_q(A,A) ; p3240_q(a,C)).
p3240(-7r5,[B]) :- A = g(g(-0.0,[1.5,-9223372036854775808]),g(g(C,1.0),f(C))), p3240_q(A,C).
p3240(A,a) :- p3240_q(C,_).
sodp_prog(3240, random, [X,Y], p3240(X,Y), [p3240_q/2,p3240/2]).

:- set_prolog_flag(optimise, true).
p3241(X,Y,f(g(g(C,1.5),h(C,C,A)))) :- A = f(b), Y = B.
p3241(X,Y,B) :- A is ((0 ** 0) xor max(A,7)), !, X = A, X = 1, A = [h("","ab",B),[],1r3|C].
p3241(X,Y,C) :- X = f(f("")), A = 17, Y = -0.0, C = h([C|B],f(C),b).
sodp_prog(3241, head, [f(U),Y,Z,U,W], p3241(f(U),Y,Z), [p3241/3]).

:- set_prolog_flag(optimise, false).
p3242_q(X,c) :- var(X).
p3242_i(X,S,C,Ex,Z) :- setup_call_cleanup(S = set, member(X,[1,2,3]), throw(from_cleanup)), throw(after).
p3242_i(last,_,_,_,_).
p3242(X,S,C,Ex,Z,L,B) :- catch(p3242_i(X,S,C,Ex,Z), B, true).
sodp_prog(3242, cleanup, [X,S,C,Ex,Z,L,B], p3242(X,S,C,Ex,Z,L,B), [p3242_q/2,p3242/7,p3242_i/5]).

:- set_prolog_flag(optimise, true).
p3243_q(X,a) :- nonvar(X).
p3243_q(a,"ab").
p3243_q(f(b),[x]).
p3243_q([],1r3).
p3243(B,g(B,h(B,123456789012345678901234567890,""))) :- call(->, p3243_q(A,_), true).
sodp_prog(3243, random, [X,Y], p3243(X,Y), [p3243_q/2,p3243/2]).

:- set_prolog_flag(optimise, false).
p3244_q(2,Y) :- !.
p3244_q(f(a),1.0).
p3244_q(2,f(f(c))).
p3244(C,h(g(_,A),C,A)) :- B = B, ((p3244_q(a,C) ; p3244_q(A,C)) -> (C is (max(0,-5) << 3) -> C is 1.5)).
p3244(C,C) :- (p3244_q(_,_) ; p3244_q(1,_)).
sodp_prog(3244, random, [X,Y], p3244(X,Y), [p3244_q/2,p3244/2]).

:- set_prolog_flag(optimise, true).
p3245_q(f(f(c)),f(f(c))).
p3245_q(1,_).
p3245_q(b,123456789012345678901234567890).
p3245_q(1.0,2).
p3245(B,-7r5) :- B = 17, throw(ball(C)).
p3245(B,-0.0) :- (p3245_q(1,A) ; atomic(C)).
p3245(1r3,C) :- B = f(a), \+ ((! -> p3245_q(f(a),C) ; !)).
sodp_prog(3245, random, [X,Y], p3245(X,Y), [p3245_q/2,p3245/2]).

:- set_prolog_flag(optimise, true).
p3246_q([X|_],[x]).
p3246_q([X|_],b).
p3246(C,[[],f(123456789012345678901234567890)]) :- (p3246_q(C,A), C = h(f(C),[B],"")).
p3246(A,h(h(17,C,0),A,g(c,B))) :- B = f(g([17],g(f,B))), findall(A, ((p3246_q(C,B), is_list(A))), B).
sodp_prog(3246, random, [X,Y], p3246(X,Y), [p3246_q/2,p3246/2]).

:- set_prolog_flag(optimise, false).
p3247_q("ab",b).
p3247_q(f(f(c)),1r3).
p3247(g(X,Y),Z,R), X > 0 => R = yes.
p3247(b,_,R) => R = X.
sodp_prog(3247, ssu, [1.0,K,R,Z,W], p3247(1.0,K,R), [p3247_q/2,p3247/3]).

:- set_prolog_flag(optimise, false).
p3248_q(f(b),f(f(c))).
p3248_q("ab",a).
p3248([],A) :- (p3248_q(A,A) ; p3248_q(_,C)).
p3248(C,g(h(-7r5,A,B),f(C))) :- ((fail, A = B) ; !, ((9223372036854775807 /\ A) =:= (2 div 2.5) ; !, compare(C, C, g("",C)))).
sodp_prog(3248, random, [X,Y], p3248(X,Y), [p3248_q/2,p3248/2]).

:- set_prolog_flag(optimise, false).
p3249_q([],f(f(c))).
p3249_q(a,Y).
p3249_q(f(X),g(a,b)) :- var(X).
p3249_t(A,B) :- A = f(B), throw(A).
p3249_t(A,B) :- A = 1, throw(f(A,B,_)).
p3249(X,Y,E,C,L,Z) :- catch(catch(p3249_t(X,Y), ball(E), throw(again(x))), again(Z), true).
sodp_prog(3249, exc, [X,Y,E,C,L,Z], p3249(X,Y,E,C,L,Z), [p3249_q/2,p3249/6,p3249_t/2]).

:- set_prolog_flag(optimise, false).
p3250_q([x],g(a,b)).
p3250_q(1.0,f(f(c))).
p3250_q(f(X),"ab").
p3250(1.0,X,0) :- true.
p3250(f(X),X,1) :- !.
p3250(h(a,b,c),"ab",2) :- !.
sodp_prog(3250, index, [K,V,I,Z], p3250(f(f(c)),[a],I), [p3250_q/2,p3250/3]).

:- set_prolog_flag(optimise, false).
p3251_q([x],2).
p3251_q([X|_],1r3).
p3251_q(f(a),[x]) :- !.
p3251_q(1.0,[]).
p3251(B,C) :- ((true ; !, compare(A, B, B)), call((p3251_q(C,C)))).
p3251(C,C) :- C = g(f(f(_)),-7r5), throw(A).
sodp_prog(3251, random, [X,Y], p3251(X,Y), [p3251_q/2,p3251/2]).

:- set_prolog_flag(optimise, true).
p3252_q(f(b),123456789012345678901234567890).
p3252_q(1.0,f(b)).
p3252([g("ab",C),h(a,1,C)|B],g(-1,b)) :- (C = f([B,B,c]), p3252_q(B,_)).
sodp_prog(3252, random, [X,Y], p3252(X,Y), [p3252_q/2,p3252/2]).

:- set_prolog_flag(optimise, true).
p3253_q(f(a),g(a,b)).
p3253_q(1,123456789012345678901234567890).
p3253([],Z,R), X == a => true.
p3253(b,a,R), (X == a ; X == b) => R = H-T.
p3253(X,K,R) => (R = 1 ; R = 2).
sodp_prog(3253, ssu, [[],K,R,Z,W], p3253([],K,R), [p3253_q/2,p3253/3]).

:- set_prolog_flag(optimise, false).
p3254_q(2,[x]) :- !.
p3254_q([X|_],1r3).
p3254_q(1r3,a) :- true.
p3254(B,h(_,1,[123456789012345678901234567890|C])) :- C = g(1,b), ((p3254_q(A,A), var(C)) ; (B = f(C) -> p3254_q(1,A) ; compare(C, B, 17))).
sodp_prog(3254, random, [X,Y], p3254(X,Y), [p3254_q/2,p3254/2]).

:- set_prolog_flag(optimise, true).
p3255_q(g(a,b),f(f(c))) :- fail.
p3255_q("ab",g(a,b)).
p3255_q("ab",1r3) :- true.
p3255_q(X,123456789012345678901234567890) :- var(X).
p3255(h(_,_,d),[],0) :- true.
p3255(f(f(X)),123456789012345678901234567890,1) :- !.
p3255(h(a,b,c),X,2) :- !.
p3255(X,"ab",3) :- true.
p3255(1r3,[a],4) :- true.
sodp_prog(3255, index, [K,V,I,Z], p3255(K,V,I), [p3255_q/2,p3255/3]).

:- set_prolog_flag(optimise, false).
p3256_q(a,a).
p3256_q(c,123456789012345678901234567890).
p3256_q(_,f(a)) :- !.
p3256(A,B) :- call(((((100 / B) =\= (3 >> C) ; fail), \+ (succ_x(C) =\= 0)))).
p3256(-9223372036854775808,h([[]],h(_,b,0),g(1.0,1.5))) :- catch((A is min((A rem 100),sqrt(a))), ball(E), (atom(C))).
sodp_prog(3256, random, [X,Y], p3256(X,Y), [p3256_q/2,p3256/2]).

:- set_prolog_flag(optimise, true).
p3257(X,Y,C) :- compare(A, C, [C,B,-9223372036854775808|B]), Y = 1.5, A = B, X = g([1|B],f(b)).
p3257(X,Y,A) :- X = -9223372036854775808, atom(A).
p3257(X,Y,A) :- A is -(C), A = a, A = C, Y = h(h(b,b,C),f(0),[C,C,C|B]).
sodp_prog(3257, head, [f(U),Y,Z,U,W], p3257(f(U),Y,Z), [p3257/3]).

:- set_prolog_flag(optimise, false).
p3258_q(b,f(a)).
p3258_q(f(f(c)),123456789012345678901234567890).
p3258_q(g(X,X),f(a)).
p3258_q(a,1r3).
p3258([a,b|T],[a,b|T],0) :- p3258_q(a,_).
p3258(h(a,b,c),g(X,b),1) :- !.
p3258(h(_,_,d),123456789012345678901234567890,2).
p3258(b,f(X),3) :- true.
p3258([a,b|T],_,4).
sodp_prog(3258, index, [K,V,I,Z], p3258(1,b,I), [p3258_q/2,p3258/3]).

:- set_prolog_flag(optimise, true).
p3259_q(1,"ab") :- fail.
p3259_q(g(a,b),2).
p3259_q(f(f(c)),1).
p3259(C,f("ab")) :- call(((throw(oops) -> (p3259_q(_,C), p3259_q(a,_)) ; p3259_q(B,A)))).
sodp_prog(3259, random, [X,Y], p3259(X,Y), [p3259_q/2,p3259/2]).

:- set_prolog_flag(optimise, true).
p3260_q(123456789012345678901234567890,[]).
p3260_q(1.0,c).
p3260_q(X,f(a)) :- var(X).
p3260(g(17,g(A,C)),A) :- catch(((is_list(B), p3260_q(_,B))), _, ((! *-> C @=< b ; p3260_q(A,B)))).
p3260(h(g(2,A),h(C,0,A),A),g(C,"ab")) :- call((fail ; !, p3260_q(C,_))).
sodp_prog(3260, random, [X,Y], p3260(X,Y), [p3260_q/2,p3260/2]).

:- set_prolog_flag(optimise, false).
p3261_q([],2) :- true.
p3261_q(a,_).
p3261_q([],1r3).
p3261(-1,g(-7r5,'A b')) :- throw(ball(_)).
p3261(B,f(C)) :- ((nonvar(B), is_list(B)) -> (fail, p3261_q(_,B)) ; (true *-> p3261_q(B,_) ; !)).
sodp_prog(3261, random, [X,Y], p3261(X,Y), [p3261_q/2,p3261/2]).

:- set_prolog_flag(optimise, true).
p3262_q(1.0,c) :- fail.
p3262_q([],1.0).
p3262_q(g(a,b),b).
p3262_q(2,"ab").
p3262(B,-1) :- p3262_q(A,C).
p3262(B,A) :- A = f("ab"), throw(oops).
p3262(C,-1) :- (((float(C), C is min((C ^ 10),(100000000000000000000 >> 7))) -> (B = B ; !, p3262_q(B,B)) ; (succ_x(C) =< (B ** 10), p3262_q(A,A))) -> ((p3262_q(1,A) ; !) -> findall(C, (B = C), L) ; (([1] * A) =:= 100 -> p3262_q(f(a),C)))).
sodp_prog(3262, random, [X,Y], p3262(X,Y), [p3262_q/2,p3262/2]).

:- set_prolog_flag(optimise, false).
p3263_q(f(a),f(f(c))).
p3263_q(f(f(c)),[x]).
p3263_q(b,c).
p3263(a,1r3,0) :- p3263_q(a,_).
p3263([],[a],1).
p3263(b,123456789012345678901234567890,2).
p3263(f(a),g(X,b),3) :- !.
p3263([H|T],[a],4).
sodp_prog(3263, index, [K,V,I,Z], p3263(f(a),f(f(c)),I), [p3263_q/2,p3263/3]).

:- set_prolog_flag(optimise, true).
p3264_q([],Y).
p3264_q(1r3,b).
p3264_q(_,g(a,b)).
p3264_q(f(a),2).
p3264_q(g(X,X),a).
p3264_q(c,"ab") :- !.
p3264(f(X),h(a,b,c),0).
p3264("ab",b,1).
p3264([a,b|T],[a],2).
sodp_prog(3264, index, [K,V,I,Z], p3264(K,b,I), [p3264_q/2,p3264/3]).

:- set_prolog_flag(optimise, false).
p3265(X,Y,A) :- X = [h(B,1.0,A),f(A),g(B,A)|A], A = [A].
p3265(X,Y,B) :- A = g(h(B,A,'A b'),C), float(B), !.
sodp_prog(3265, head, [[U|W],_,Z,U,W], p3265([U|W],_,Z), [p3265/3]).

:- set_prolog_flag(optimise, false).
p3266_e(a,a,5).
p3266_e(a,c,5).
p3266_e(b,c,2).
p3266_e(c,a,2).
:- table p3266_t(+,+,first).
p3266_t(X,Y,D) :- p3266_e(X,Y,D).
p3266_t(X,Y,D) :- p3266_t(X,Z,D1), p3266_e(Z,Y,D2), D is D1+D2.
p3266(L) :- findall(X-Y-D, p3266_t(X,Y,D), L0), msort(L0, L).
sodp_prog(3266, tabled, [L], p3266(L), [p3266_e/3,p3266/1]).

:- set_prolog_flag(optimise, true).
p3267(0,A,B,R) :- R is -(100).
p3267(1,A,B,R) :- (2.5 * (A ** -1)) < (A /\ (A >> 2)), R is msb(2.5).
sodp_prog(3267, arith, [N,R], p3267(N,a,5,R), [p3267/4]).

:- set_prolog_flag(optimise, false).
:- dynamic p3268_d/1.
p3268_d(0).
p3268_d(1).
p3268_d(2).
p3268_d(3).
p3268_w(0) :- !.
p3268_w(N) :- ( p3268_d(_), asserta(p3268_d(8)), fail ; true ), M is N - 1, p3268_w(M).
p3268(L,M) :- p3268_w(2), findall(Y, p3268_d(Y), L), M = x.
sodp_prog(3268, luv, [L,M], p3268(L,M), [p3268/2]).

:- set_prolog_flag(optimise, true).
p3269_q(c,123456789012345678901234567890).
p3269_q(a,Y) :- fail.
p3269_q([X|_],g(a,b)) :- fail.
p3269_q(123456789012345678901234567890,b).
p3269(1.5,c) :- call(',', p3269_q(B,_), !).
p3269(C,g(C,A)) :- (findall(C, (catch((p3269_q(_,B)), _, (p3269_q(A,_)))), C) ; !, p3269_q(C,B)).
p3269([g(-0.0,"ab")],-9223372036854775808) :- (call(((atomic(C) -> C is ((A << 0) xor C) ; p3269_q(a,B)))), ((B = g(f(C),f("")) -> fail), \+ (C = f(B)))).
sodp_prog(3269, random, [X,Y], p3269(X,Y), [p3269_q/2,p3269/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p3270_d/1.
p3270_d(0).
p3270_d(1).
p3270_d(2).
p3270_w(0) :- !.
p3270_w(N) :- ( p3270_d(_), true, fail ; true ), M is N - 1, p3270_w(M).
p3270(L,M) :- p3270_w(2), findall(Y, p3270_d(Y), L), M = x.
sodp_prog(3270, luv, [L,M], p3270(L,M), [p3270/2]).

:- set_prolog_flag(optimise, false).
p3271(X,Y,A) :- X = h(1r3,[-0.0,A],-9223372036854775808), A @< [B,["ab",b,A],1.0].
p3271(X,Y,'A b') :- A = -7r5.
sodp_prog(3271, head, [[U|W],-0.0,Z,U,W], p3271([U|W],-0.0,Z), [p3271/3]).

:- set_prolog_flag(optimise, true).
p3272_e(a,a,1).
p3272_e(a,b,1).
:- table p3272_t/2 as subsumptive.
p3272_t(X,Y) :- p3272_e(X,Y,_).
p3272_t(X,Y) :- p3272_e(X,Z,_), p3272_t(Z,Y).
p3272(L,M) :- findall(x, p3272_t(_,_), L), findall(Y, p3272_t(b,Y), M0), sort(M0, M).
sodp_prog(3272, tabled, [L,M], p3272(L,M), [p3272_e/3,p3272/2]).

:- set_prolog_flag(optimise, false).
p3273_q([],c).
p3273_q(g(X,X),1r3).
p3273_q(X,123456789012345678901234567890) :- var(X).
p3273_q(X,f(b)) :- nonvar(X).
p3273_q(f(f(c)),Y).
p3273_q(g(X,X),"ab").
p3273(f(a),X,0).
p3273(f(a),g(X,b),1).
p3273(X,[],2).
p3273("ab",[a,b|T],3).
sodp_prog(3273, index, [K,V,I,Z], p3273([],1.0,I), [p3273_q/2,p3273/3]).

:- set_prolog_flag(optimise, true).
p3274_q(b,a).
p3274_q(X,_) :- nonvar(X).
p3274_q(c,123456789012345678901234567890) :- true.
p3274(f(A),[[1r3|A]]) :- C = g(-0.0,B), (throw(ball(_)) ; !, call(p3274_q, C, B)).
p3274(f(h("",1.0,1)),C) :- call(((p3274_q(C,C) *-> C =@= _ ; p3274_q(_,A)))).
p3274(f(1.0),C) :- A = g(C,f), (catch((true), error(E,_), (e =\= C)) -> (p3274_q(f(a),_), B = g(A,f(C))) ; (B is 0, !)).
sodp_prog(3274, random, [X,Y], p3274(X,Y), [p3274_q/2,p3274/2]).

:- set_prolog_flag(optimise, true).
:- dynamic p3275_d/1.
p3275_d(0).
p3275_d(1).
p3275_d(2).
p3275_d(3).
p3275_w(0) :- !.
p3275_w(N) :- ( p3275_d(_), assertz(p3275_d(9)), fail ; true ), M is N - 1, p3275_w(M).
p3275(L,M) :- p3275_w(2), findall(Y, p3275_d(Y), L), M = x.
sodp_prog(3275, luv, [L,M], p3275(L,M), [p3275/2]).

:- set_prolog_flag(optimise, false).
p3276_e(a,c,2).
p3276_e(c,a,3).
p3276_e(d,a,1).
p3276_e(d,c,2).
:- table p3276_t/2 as subsumptive.
p3276_t(X,Y) :- p3276_e(X,Y,_).
p3276_t(X,Y) :- p3276_e(X,Z,_), p3276_t(Z,Y).
p3276(L,M) :- findall(x, p3276_t(_,_), L), findall(Y, p3276_t(a,b), M0), sort(M0, M).
sodp_prog(3276, tabled, [L,M], p3276(L,M), [p3276_e/3,p3276/2]).

:- set_prolog_flag(optimise, true).
p3277_q(a,Y).
p3277_q(1r3,c).
p3277_q(2,f(b)).
p3277_q(X,"ab") :- var(X).
p3277_q("ab",b) :- !.
p3277([],[a],0) :- true.
p3277(f(a),b,1).
sodp_prog(3277, index, [K,V,I,Z], p3277(f(a),V,I), [p3277_q/2,p3277/3]).

:- set_prolog_flag(optimise, false).
p3278(0,A,B,R) :- R is (1 + (1 - 7)).
p3278(1,A,B,R) :- B =:= (gcd(B,7) ^ 1), R is ((gcd(B,1) + (2.5 rem 1)) // 7).
sodp_prog(3278, arith, [N,R], p3278(N,_,0,R), [p3278/4]).

:- set_prolog_flag(optimise, true).
p3279_q(a,1r3).
p3279_q(2,a).
p3279_q("ab",f(b)).
p3279_t(A,B) :- atom_length(A, B).
p3279_t(A,B) :- A = 1, atom_codes(A, B).
p3279(X,Y,E,C,L,Z) :- catch(catch(p3279_t(X,Y), ball(E), throw(again(x))), again(Z), true).
sodp_prog(3279, exc, [X,Y,E,C,L,Z], p3279(X,Y,E,C,L,Z), [p3279_q/2,p3279/6,p3279_t/2]).

:- set_prolog_flag(optimise, false).
p3280_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3280_w(_) :- true.
p3280_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> fail, Out = [X|O], p3280_h(K, O) ; Out = [B|O], p3280_h(K, O) ).
p3280(O,Os,E,B) :- catch(p3280_h(p3280_w([a,f(B),a]), O), E, true).
sodp_prog(3280, shift, [O,Os,E,B], p3280(O,Os,E,B), [p3280/4,p3280_w/1,p3280_h/2]).

:- set_prolog_flag(optimise, true).
p3281_q(X,Y) :- nonvar(X).
p3281_q(f(X),_).
?=>((p3281([H|T],K,R), nonvar(X)), (fail)).
?=>((p3281("ab",_,R), atom(X)), (R = f(X,Y))).
?=>(p3281(f(X),K,R), (fail)).
p3281(_,a,R), X = Y => R = X.
sodp_prog(3281, qssu, [f(a),K,R,Z,W], p3281(f(a),K,R), [p3281_q/2,p3281/3]).

:- set_prolog_flag(optimise, false).
p3282_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3282_w(_) :- true.
p3282_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> true, Out = [X|O], p3282_h(K, O) ; Out = [B|O], p3282_h(K, O) ).
p3282(O,Os,E,B) :- findall(x, p3282_h(p3282_w([a,f(B),a]), O), Os).
sodp_prog(3282, shift, [O,Os,E,B], p3282(O,Os,E,B), [p3282/4,p3282_w/1,p3282_h/2]).

:- set_prolog_flag(optimise, true).
p3283_q(X,123456789012345678901234567890) :- var(X).
p3283_q(c,g(a,b)).
p3283_q(X,b) :- var(X).
p3283_q(2,c).
p3283_q(123456789012345678901234567890,123456789012345678901234567890).
p3283_q(g(X,X),[x]) :- nonvar(X).
p3283([a],g(a,X),0).
p3283(X,[a,b|T],1).
p3283(1r3,f(b),2).
sodp_prog(3283, index, [K,V,I,Z], p3283(1,V,I), [p3283_q/2,p3283/3]).

:- set_prolog_flag(optimise, false).
p3284_q([],b).
p3284_q(f(a),1.0) :- !.
p3284_q([X|_],1).
p3284(A,[f(17),A,A|B]) :- throw(ball(A)).
sodp_prog(3284, random, [X,Y], p3284(X,Y), [p3284_q/2,p3284/2]).

:- set_prolog_flag(optimise, true).
p3285_q(c,a).
p3285_q(1,_).
p3285_q(1.0,123456789012345678901234567890).
p3285_q(f(b),Y).
p3285(C,[h(b,-9223372036854775808,f),-7r5|C]) :- throw(ball(C)).
p3285(A,C) :- C = 123456789012345678901234567890, (p3285_q(A,C), p3285_q(1,A)).
sodp_prog(3285, random, [X,Y], p3285(X,Y), [p3285_q/2,p3285/2]).

:- set_prolog_flag(optimise, true).
p3286_q([x],g(a,b)).
p3286_q(g(a,b),f(f(c))).
p3286("ab",Z,R) => throw(ball(X)).
p3286([],Z,R), ! => R = X.
sodp_prog(3286, ssu, ["ab",K,R,Z,W], p3286("ab",K,R), [p3286_q/2,p3286/3]).

:- set_prolog_flag(optimise, false).
p3287_q([x],f(a)) :- !.
p3287_q(123456789012345678901234567890,1) :- true.
p3287_q(f(X),1.0).
p3287_q(X,g(a,b)) :- var(X).
p3287(h(C,f(B),g(0,f)),h(f(C),g(1.5,B),-0.0)) :- (p3287_q(1,B), B = B).
sodp_prog(3287, random, [X,Y], p3287(X,Y), [p3287_q/2,p3287/2]).

:- set_prolog_flag(optimise, true).
p3288_q(1,123456789012345678901234567890) :- true.
p3288_q(b,123456789012345678901234567890).
p3288(f(X),a,R) => !, R = c.
p3288(1.0,K,R), (X == a ; X == b) => (R = 1 ; R = 2).
p3288(_,Z,R), p3288_q(X,_) => R = f(X,Y).
sodp_prog(3288, ssu, [f(a),K,R,Z,W], p3288(f(a),K,R), [p3288_q/2,p3288/3]).

:- set_prolog_flag(optimise, true).
p3289(0,A,B,R) :- R is max(((3 >> B) // (B / -5)),(nan mod (max_tagged_integer /\ 1))).
p3289(1,A,B,R) :- R is ((gcd(1,B) mod max(3,7)) div 7), R == R, T is R.
p3289(2,A,B,R) :- catch(R is (gcd((B // 3),pi) >> ((0 * A) mod (e rem B))), error(E,C), R = caught(E,C)).
p3289(3,A,B,R) :- catch(R is (min(A,min(7,1)) div (0 << 1)), error(E,C), R = caught(E,C)).
sodp_prog(3289, arith, [N,R], p3289(N,1r3,-1,R), [p3289/4]).

:- set_prolog_flag(optimise, false).
p3290_e(a,b,3).
p3290_e(a,c,3).
p3290_e(c,a,5).
:- table p3290_t(+,+,-).
p3290_t(X,Y,D) :- p3290_e(X,Y,D).
p3290_t(X,Y,D) :- p3290_t(X,Z,D1), p3290_e(Z,Y,D2), D is D1+D2.
p3290(L) :- findall(X-Y-D, p3290_t(X,Y,D), L0), msort(L0, L).
sodp_prog(3290, tabled, [L], p3290(L), [p3290_e/3,p3290/1]).

:- set_prolog_flag(optimise, true).
p3291_w(L) :- member(X, L), shift(v(X,R)), ( R == stop -> ! ; true ).
p3291_w(_) :- true.
p3291_h(G, Out) :- reset(G, B, K), ( K == 0 -> Out = [done] ; B = v(X,R) -> ( X == 2 -> R = stop ; R = go ), Out = [X|O], p3291_h(K, O) ; Out = [B|O], p3291_h(K, O) ).
p3291(O,Os,E,B) :- catch(p3291_h(p3291_w([1,2,3,4]), O), E, true).
sodp_prog(3291, shift, [O,Os,E,B], p3291(O,Os,E,B), [p3291/4,p3291_w/1,p3291_h/2]).

:- set_prolog_flag(optimise, true).
p3292_q(f(X),f(f(c))).
p3292_q(X,_) :- var(X).
p3292(0,C) :- C = g(17,h(h(C,b,""),h(-7r5,1.0,B),f(C))), ((p3292_q(A,A), (A = g(f(C),g("",_)) -> p3292_q(a,B))) ; p3292_q(C,A)).
p3292(-7r5,_) :- C = [h(C,A,0)|B], (((compare(A, B, f(C)) -> C is ((2 mod 100) mod (C * 7))) -> (B = c -> (2 rem A) > 1)) -> ((p3292_q(B,_), compare(A, C, C)) ; (p3292_q(a,A) -> compound(B) ; !)) ; (\+ (p3292_q(C,B)) -> (A < 3 -> B = g(B,h("ab",C,_)) ; B = [[-7r5|B],f(A)|B]) ; (B is C, p3292_q(_,A)))).
p3292(f(f(-9223372036854775808)),f("ab")) :- (p3292_q(A,B), p3292_q(A,C)).
sodp_prog(3292, random, [X,Y], p3292(X,Y), [p3292_q/2,p3292/2]).

:- set_prolog_flag(optimise, false).
p3293_e(a,b,4).
p3293_e(a,c,3).
p3293_e(b,b,1).
:- table p3293_t/2 as subsumptive.
p3293_t(X,Y) :- p3293_e(X,Y,_).
p3293_t(X,Y) :- p3293_e(X,Z,_), p3293_t(Z,Y).
p3293(L,M) :- findall(x, p3293_t(a,_), L), findall(Y, p3293_t(Y,Y), M0), sort(M0, M).
sodp_prog(3293, tabled, [L,M], p3293(L,M), [p3293_e/3,p3293/2]).

:- set_prolog_flag(optimise, true).
p3294_q([X|_],a).
p3294_q(2,1.0).
p3294_q(2,g(a,b)).
p3294(B,g(A,h(A,-9223372036854775808,1.5))) :- p3294_q(B,C).
p3294(B,h(c,B,b)) :- A = 1r3, catch((C = f(-0.0)), error(E,_), (string(C))).
p3294(A,[123456789012345678901234567890,g(C,-7r5),B]) :- call(p3294_q, B, C).
sodp_prog(3294, random, [X,Y], p3294(X,Y), [p3294_q/2,p3294/2]).

:- set_prolog_flag(optimise, true).
p3295_e(a,a,5).
p3295_e(a,b,3).
p3295_e(b,b,3).
:- table p3295_t(+,+,last).
p3295_t(X,Y,D) :- p3295_e(X,Y,D).
p3295(L) :- findall(X-Y-D, p3295_t(X,Y,D), L0), msort(L0, L).
sodp_prog(3295, tabled, [L], p3295(L), [p3295_e/3,p3295/1]).

:- set_prolog_flag(optimise, true).
p3296_q(X,f(b)) :- nonvar(X).
p3296_q(_,g(a,b)).
?=>((p3296(f(a),_,R), X \== Y), (fail)).
?=>((p3296(b,Z,R), p3296_q(X,_)), (throw(ball(X)))).
sodp_prog(3296, qssu, [7,K,R,Z,W], p3296(7,K,R), [p3296_q/2,p3296/3]).

:- set_prolog_flag(optimise, true).
p3297_q(1,a).
p3297_q([],f(b)).
p3297(a,Z,R) => R = X.
?=>((p3297([H|T],K,R), (X == a ; X == b)), (R = f(X,Y))).
?=>((p3297(f(X),_,R), X = Y), (!, R = c)).
?=>((p3297([H|T],K,R), atom(X)), (R = X)).
sodp_prog(3297, qssu, [7,K,R,Z,W], p3297(7,K,R), [p3297_q/2,p3297/3]).

:- set_prolog_flag(optimise, true).
p3298_q(2,a).
p3298_q([x],f(f(c))) :- true.
p3298_q(1.0,c).
p3298(A,B) :- (findall(B, (\+ (true)), B) ; p3298_q(A,B)).
p3298(_,C) :- B = 'A b', (p3298_q(f(a),B), atomic(B)).
sodp_prog(3298, random, [X,Y], p3298(X,Y), [p3298_q/2,p3298/2]).

:- set_prolog_flag(optimise, false).
p3299_e(a,b,1).
p3299_e(b,a,3).
p3299_e(c,c,4).
:- table p3299_t/2 as subsumptive.
p3299_t(X,Y) :- p3299_e(X,Y,_).
p3299_t(X,Y) :- p3299_e(X,Z,_), p3299_t(Z,Y).
p3299(L,M) :- findall(x, p3299_t(_,b), L), findall(Y, p3299_t(b,Y), M0), sort(M0, M).
sodp_prog(3299, tabled, [L,M], p3299(L,M), [p3299_e/3,p3299/2]).
