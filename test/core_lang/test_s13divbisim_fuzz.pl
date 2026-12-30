% ORIGINAL: the rows of test/core_lang/test_s13divbisim_fuzz_swipl.jl: random cyclic and shared graphs: every pl-bisim.c predicate, compare, variant, unify, hash, size and copy.
% test_s13divbisim_fuzz.out is swipl 11.1.0's standard output of `swipl -q -f none -F none` on this file.
:- initialization(main).
nx(S0,N,R,S) :- S is (S0*1103515245+12345) mod 2147483648, R is (S>>16) mod N.
leaf(K,Vs,L) :- nth0(K,[a,b,1,2.0,"s","t",123456789012345678901234567890,'[]',[],1r3,-0.0,0.0],L0), !, L=L0, Vs=Vs.
pick(S0,Vs,T,S) :- nx(S0,16,K,S1),
  ( K < 12 -> leaf(K,Vs,T), S=S1 ; nx(S1,3,I,S), nth0(I,Vs,T) ).
% graph of N nodes with random edges, cyc allowed
graph(S0,Root,Vs,S) :-
  nx(S0,5,N0,S1), N is N0+1, length(Ns,N), Vs=[_,_,_],
  nodes(Ns,Ns,N,Vs,S1,S), Ns=[Root|_].
nodes([],_,_,_,S,S).
nodes([X|Xs],Ns,N,Vs,S0,S) :- nx(S0,4,F,S1), nx(S1,3,A0,S2), A is A0+1,
  nth0(F,[f,g,'.',h],Name0), (Name0=='.' -> Name='[|]', Ar=2 ; Name=Name0, Ar=A),
  length(Args,Ar), args(Args,Ns,N,Vs,S2,S3), Y=..[Name|Args], X=Y, nodes(Xs,Ns,N,Vs,S3,S).
args([],_,_,_,S,S).
args([A|As],Ns,N,Vs,S0,S) :- nx(S0,2,C,S1),
  (C=:=0 -> nx(S1,N,J,S2), nth0(J,Ns,A) ; pick(S1,Vs,A,S2)), args(As,Ns,N,Vs,S2,S).
show(T) :- term_factorized(T,Sk,Su), copy_term(Sk-Su,C), numbervars(C,0,_), write_canonical(C).
p(L,G) :- write(L), write(' '), (catch(G,E,(print(ex(E)))) -> true ; write(no)), nl.
cmpc(O) :- O.
one(I,S0,S) :-
  graph(S0,T,_,S1), graph(S1,U,_,S), write(case(I)), nl,
  p(fz,show(T)),
  p(f4, (term_factorized(T,K4,Su4,[minimal(false)]), numbervars(K4-Su4,0,_), write_canonical(K4-Su4))),
  p(min, (term_minimal(T,M), show(M))),
  p(can, ('$term_canonical_form'(T,C), write_canonical(C))),
  p(aut, (term_automaton(T,A), numbervars(A,0,_), write_canonical(A))),
  p(rt, (term_automaton(T,A1), term_automaton(T2,A1), (T2 == T -> write(eq) ; write(neq)))),
  p(amin, (term_automaton(T,A2), automaton_minimal(A2,M2,Map), numbervars(M2-Map,0,_), write_canonical(M2-Map))),
  p(cmp, (compare(O,T,U), compare(O2,U,T), compare(O3,T,M3), term_minimal(T,M3) -> write(O-O2-O3) ; compare(O,T,U), compare(O2,U,T), write(O-O2))),
  p(mc, (term_minimal(T,M4), compare(O4,T,M4), write(O4))),
  p(var, ((T =@= U -> write(v1) ; write(v0)), (T == U -> write(e1) ; write(e0)), (\+ \+ T = U -> write(u1) ; write(u0)), (\+ T \= U -> true ; true), (unifiable(T,U,Un) -> length(Un,NUn), write(NUn) ; write(nu)))),
  p(hash, (variant_hash(T,H), variant_sha1(T,H1) -> write(H-H1) ; write(h))),
  p(misc, (term_size(T,Sz), (acyclic_term(T) -> Ac=ac ; Ac=cy), (ground(T)->Gr=g;Gr=ng), term_variables(T,TV), length(TV,NV), write(Sz-Ac-Gr-NV))),
  p(cpy, (copy_term(T,CT), (CT =@= T -> write(y) ; write(n)))).
main :- forall(between(1,120,I), (S0 is I*7919, one(I,S0,_))), halt.
