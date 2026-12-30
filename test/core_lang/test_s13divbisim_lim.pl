% ORIGINAL: the rows of test/core_lang/test_s13divbisim_lim_swipl.jl: pl-bisim.c under a stack_limit of 3 Mb: which predicates answer with a resource error, and the query after them.
% test_s13divbisim_lim.out is swipl 11.1.0's standard output of `swipl -q -f none -F none` on this file.
:- initialization(main).
p(L,G) :- write(L), write(' '), (catch(G,error(E,_),(E = resource_error(R) -> write(res) ; write(E))) -> write(' yes') ; write(' no')), nl.
chain(0,X,X) :- !.
chain(N,X,f(Y)) :- M is N-1, chain(M,X,Y).
t(G) :- chain(60000,a,T), garbage_collect, statistics(global_used,U), Lim is 0, call(G,T).
main :- set_prolog_flag(stack_limit, 3000000),
  p(l1,(chain(60000,a,T1), term_minimal(T1,_))),
  p(l2,(chain(60000,a,T2), term_factorized(T2,_,_))),
  p(l3,(chain(60000,a,T3), '$term_canonical_form'(T3,_))),
  p(l4,(chain(60000,a,T4), term_automaton(T4,_))),
  p(l5,(chain(40000,a,T5), term_automaton(T5,A5), automaton_minimal(A5,_))),
  p(after,(chain(3,a,T6), term_minimal(T6,M6), M6==T6)),
  halt.
