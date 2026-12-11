% VMIPLAN1 probe (swipl 10.1.20, the 18168e62 pin build). Which VM instructions do some clauses compile to, and what does the
% vmi_builtin flag change in the code? Run: swipl -q -g "consult('probe_vm_dump.pl')" -t halt
:- dynamic p1/1, p2/1, p3/1, p4/1, p5/1, p6/2.
t(G) :- catch((G -> true ; writeln(failed(G))), E, (writeq(ex(E)), nl)).
dump(Ref) :- dump(Ref, 0, L), writeq(L), nl.
dump(Ref, PC, L) :- ( '$fetch_vm'(Ref, PC, Next, I) -> L = [I|T], dump(Ref, Next, T) ; L = [] ).
c(Clause) :- assertz(Clause, R), writeq(Clause), nl, dump(R).
r1 :- c((p1(X) :- throw(X))).
r2 :- c((p2(X) :- '$throw'(X))).
r3 :- c((p3(X) :- X == a, nonvar(X), true, ( fail ; true ))).
r4 :- c((p4(X) :- ( X == a -> true ; true ))).
r5 :- c((p5(X) :- arg(1, X, _))).
% is the flag read at COMPILE time? (same clause, flag off, then dump)
r6 :- set_prolog_flag(vmi_builtin, false), c((p6(X, Y) :- X == Y, var(X), Y is X + 1)), set_prolog_flag(vmi_builtin, true).
:- forall(member(G,[r1,r2,r3,r4,r5,r6]), (writeq(G), nl, t(G))).
