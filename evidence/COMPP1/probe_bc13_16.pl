% COMP-P1 probes bc13-bc16 of swipl (pin build, 10.1.20), 2026-12-11. Run: swipl -q -g "consult(FILE)" -t halt
:- dynamic m2:i/1.
t(G) :- catch((G -> true ; writeln(failed(G))), E, (print_message(silent,E), writeq(ex(E)), nl)).
% bc13: an erased context clause still answers its body context
b13 :- assertz((m2:i(13) :- m3:foo), R), erase(R), '$get_clause_attribute'(R, module, M), writeq(b13(M)), nl.
% bc14: a non-reference first argument
b14 :- '$get_clause_attribute'(foo, module, M), writeq(b14(M)), nl.
% bc15: a bound value: the predicate's module fails, the context succeeds
b15 :- assertz((m2:i(15) :- m3:foo), R),
       ( '$get_clause_attribute'(R, module, m2) -> A = yes ; A = no ),
       ( '$get_clause_attribute'(R, module, user) -> B = yes ; B = no ), writeq(b15(A,B)), nl.
% bc16: nth_clause on a context clause, then clause/3 and the module
b16 :- assertz((m2:n(16) :- m3:foo)), assertz(m2:n(17)),
       forall(nth_clause(m2:n(_), N, R), ( clause(H, B, R), '$get_clause_attribute'(R, module, M), writeq(b16(N,H,B,M)), nl )).
:- forall(member(G,[b13,b14,b15,b16]), t(G)).
