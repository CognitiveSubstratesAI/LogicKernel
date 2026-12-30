% ORIGINAL: the rows of test/core_lang/test_s13divbisim_edge_swipl.jl: pl-bisim.c's edges: bad arguments with their error terms, attributed variables, special leaves, deep terms.
% test_s13divbisim_edge.out is swipl 11.1.0's standard output of `swipl -q -f none -F none` on this file.
:- initialization(main).
p(L,G) :- write(L), write(' '), (catch(G,E,(print_e(E))) -> write(' yes') ; write(' no')), nl.
print_e(error(F,C)) :- !, (F = resource_error(_) -> write(error(F)) ; copy_term(F-C,X), numbervars(X,0,_), write_canonical(X)).
print_e(E) :- write_canonical(E).
w(T) :- copy_term(T,C,_), numbervars(C,0,_), write_canonical(C).
chain(0,X,X) :- !.
chain(N,X,f(Y)) :- M is N-1, chain(M,X,Y).
main :-
  p(e1,(term_factorized(_,S,U),w(S-U))), p(e2,(term_factorized(a,b,U),w(U))), p(e3,(term_factorized(f(a),x,_))),
  p(e4,(term_factorized(f(X,X),S,U,[minimal(foo)]))), p(e5,term_factorized(a,_,_,foo)), p(e6,term_factorized(a,_,_,[_|_])),
  p(e7,term_factorized(a,_,_,[opaque(_)])), p(e8,(term_factorized(f(g(a),g(a)),S8,U8,[opaque(1)]),w(S8-U8))),
  p(e9,(term_factorized(f(g(a),g(a)),S9,U9,[opaque(g/1)]),w(S9-U9))), p(e10,(term_factorized(f(g(a),g(a)),S10,U10,[unknown(1)]),w(S10-U10))),
  p(e11,(term_factorized(f(g(a),g(a)),S11,U11,[minimal(true),minimal(false)]),w(S11-U11))),
  p(a1,(put_attr(V,foo,bar), term_factorized(f(V,g(V),g(V)),S12,U12), term_attvars(S12-U12,AV), length(AV,NA), w(NA-S12))),
  p(a2,(put_attr(V2,foo,bar), term_minimal(f(V2,g(V2),g(V2)),M2), term_attvars(M2,AV2), length(AV2,NA2), w(NA2))),
  p(a3,(put_attr(V3,foo,bar), '$term_canonical_form'(f(V3,g(V3)),C3), w(C3))),
  p(a4,(put_attr(V4,foo,bar), term_automaton(f(V4,g(V4)),A4), term_attvars(A4,AV4), length(AV4,NA4), w(NA4))),
  p(a5,(put_attr(V5,foo,bar), automaton_minimal(automaton(f(2,2),V5),M5), term_attvars(M5,AV5), length(AV5,NA5), w(NA5))),
  p(d1,(chain(200000,a,T1), term_minimal(T1,M1), M1==T1)),
  p(d2,(chain(200000,a,T2), term_factorized(T2,_,S2), S2==[])),
  p(d3,(chain(100000,a,T3), '$term_canonical_form'(T3,C3a), term_size(C3a,Sz3), w(Sz3))),
  p(d4,(chain(100000,X6,X6), term_minimal(X6,M6), M6==X6, term_factorized(X6,Sk6,Su6), w(Sk6-Su6))),
  p(d5,(chain(100000,a,T7), chain(100000,a,T8), compare(O,T7,T8), w(O), T7 = T8, T7 =@= T8)),
  p(d6,(chain(100000,A7,A7), chain(100000,B7,B7), compare(O9,A7,B7), w(O9), A7 = B7, A7 == B7)),
  p(d7,(chain(3,A8,A8), chain(5,B8,B8), compare(O8,A8,B8), w(O8), A8 == B8)),
  p(d8,(chain(100000,a,T10), term_automaton(T10,A10), functor(A10,N10,Ar10), w(N10/Ar10))),
  p(o1,term_minimal(a,b)), p(o2,(term_minimal("s",M11),w(M11))), p(o3,(term_minimal(123456789012345678901234567890,M12),w(M12))),
  p(c1,'$term_canonical_form'(_,x)), p(c2,('$term_canonical_form'(X13,F13), var(X13), w(F13))),
  p(t1,term_automaton(_,_)), p(t2,term_automaton(_,a)), p(t3,term_automaton(_,f(a))), p(t4,(term_automaton(T14,automaton(f(1),x)), (T14 = f(A14), A14 == T14 -> w(cyc) ; w(other)))),
  p(t5,term_automaton(_,automaton(f(1.0),x))), p(t6,term_automaton(_,automaton(f(100000000000000000000),x))), p(t7,term_automaton(_,automaton(f(0),x))),
  p(t8,term_automaton(_,automaton(f(-1),x))), p(t9,(term_automaton(T15,automaton),w(T15))), p(t10,(term_automaton(T16,automaton()),w(T16))),
  p(t11,(term_automaton(T17,automaton(f(2),_)),w(T17))), p(t12,(term_automaton(T18,automaton(f())),w(T18))), p(t13,term_automaton(_,automaton(f(_)))),
  p(m1,automaton_minimal(_,_)), p(m2,automaton_minimal(a,_)), p(m3,(automaton_minimal(automaton,M19),w(M19))), p(m4,(automaton_minimal(automaton(),M20,Mp),w(M20-Mp))),
  p(m5,automaton_minimal(automaton(f(x)),_,_)), p(m6,automaton_minimal(automaton(f(3),a),_)), p(m7,(automaton_minimal(automaton(a,a,a),M21,Mp2),w(M21-Mp2))),
  p(m8,automaton_minimal(automaton(a),b)), p(m9,(automaton_minimal(automaton(1),M22,Mp3),w(M22-Mp3))),
  p(r1,(chain(300000,z,T23), term_minimal(T23,_))),
  p(n1,(X30 is nan, Y30 is nan, term_factorized(f(g(X30),g(Y30),-0.0,0.0,g(-0.0),g(0.0),h("ab",1r3),h("ab",1r3)),S30,U30),w(S30-U30))),
  p(n2,(X31 is inf, term_automaton(f(X31,-1.5NaN,1.0e300,g(X31)),A31), w(A31))),
  halt.
