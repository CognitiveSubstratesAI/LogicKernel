% Probes of swipl (the 18168e62 pin build, version string 10.1.20) run on 2026-12-11 for COMPPLAN1. Run: swipl -q -g "consult(FILE)" -t halt
:- dynamic m2:i/1, m2:k/1, m2:j/1.
t(G) :- catch((G -> true ; writeln(failed(G))), E, (print_message(silent,E), writeq(ex(E)), nl)).
q1 :- assertz((m2:i(1) :- m3:foo), R), clause_property(R, module(M)), writeq(q1(M)), nl.
q2 :- assertz(m2:(i(2) :- foo), R), clause_property(R, module(M)), writeq(q2(M)), nl.
q3 :- assertz(m2:k(1), R), clause_property(R, module(M)), writeq(q3(M)), nl.
q4 :- assertz((m2:i(3) :- m3:foo), R), clause(H, B, R), writeq(q4(H,B)), nl.
q5 :- assertz((m2:i(4) :- foo), R), clause_property(R, module(M)), clause(H,B,R), writeq(q5(M,H,B)), nl.
q6 :- m2:assertz((j(1) :- bar), R), clause_property(R, module(M)), clause(H,B,R), writeq(q6(M,H,B)), nl.
q7 :- assertz((m2:j(2) :- m2:bar), R), clause_property(R, module(M)), clause(H,B,R), writeq(q7(M,H,B)), nl.
q8 :- assertz((m2:j(3) :- user:bar), R), clause_property(R, module(M)), clause(H,B,R), writeq(q8(M,H,B)), nl.
:- multifile mm:p/1.
:- dynamic mm:p/1.
q9 :- assertz((mm:p(1) :- true), R), clause_property(R, module(M)), writeq(q9(M)), nl.
q10 :- assertz((mm:p(2) :- foo), R), clause_property(R, module(M)), clause(H,B,R), writeq(q10(M,H,B)), nl.
q11 :- mm:assertz((p(3) :- foo), R), clause_property(R, module(M)), clause(H,B,R), writeq(q11(M,H,B)), nl.
q12 :- '$clause'(m2:i(X), B, R, _), clause_property(R, module(M)), writeq(q12(X,B,M)), nl, fail.
q12.
:- forall(member(G,[q1,q2,q3,q4,q5,q6,q7,q8,q9,q10,q11,q12]), t(G)).
