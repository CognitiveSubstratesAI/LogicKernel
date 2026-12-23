% Probes of swipl (the 18168e62 pin build, version string 10.1.20) run on 2026-12-11 for COMPPLAN1. Run: swipl -q -g "consult(FILE)" -t halt
:- dynamic foo/1.
t(G) :- catch((G -> true ; writeln(failed(G))), E, (writeq(ex(E)), nl)).
dump(Ref) :- dump(Ref, 0).
dump(Ref, PC) :- ( '$fetch_vm'(Ref, PC, Next, I) -> writeq(PC-I), nl, dump(Ref, Next) ; true ).
new(R0) :- retractall(foo(_)), assertz(foo(dummy), R0).
r3 :- new(R0), '$vm_assert'(R0, [h_atom(zzz), i_exitfact], R), dump(R), clause(foo(Z), B, R), writeq(Z-B), nl, ( clause_property(R, fact) -> writeln(fact) ; writeln(notfact) ), (clause(foo(dummy),_) -> writeln(oldstill) ; writeln(oldgone)), (R == R0 -> writeln(sameref) ; writeln(newref)).
r4 :- new(R0), '$vm_assert'(R0, [h_var(0), i_exitfact], R), clause(foo(A), B, R), writeq(A-B), nl.
r5 :- new(R0), '$vm_assert'(R0, [h_integer(42), i_exitfact], R), clause(foo(A), B, R), writeq(A-B), nl.
r6 :- new(R0), '$vm_assert'(R0, [h_smallint(42), i_exitfact], R), clause(foo(A), B, R), writeq(A-B), nl.
r7 :- new(R0), '$vm_assert'(R0, [h_void, i_exitfact], R), clause(foo(A), B, R), writeq(A-B), nl, dump(R).
r8 :- new(R0), '$vm_assert'(R0, [no_such_vmi(1)], _).
r9 :- new(R0), '$vm_assert'(R0, [i_exitfact|x], _).
r10 :- new(R0), '$vm_assert'(R0, [h_var(a), i_exitfact], _).
r11 :- new(R0), '$vm_assert'(R0, "x", _).
r12 :- new(R0), '$vm_assert'(R0, [123], _).
r14 :- new(R0), assertz(foo(second)), '$vm_assert'(R0, [h_atom(replaced), i_exitfact], R2), forall(clause(foo(X),true), (writeq(X), nl)), clause(foo(Y), true, R2), writeq(r2(Y)), nl.
r15 :- new(R0), '$vm_assert'(R0, [h_atom(aa), i_exitfact], R), clause_property(R, size(S)), writeq(size(S)), nl.
r16 :- new(R0), '$vm_assert'(R0, [h_functor(f/2), h_var(0), h_var(1), h_pop, i_exitfact], R), clause(foo(A), true, R), writeq(A), nl, dump(R).
r17 :- new(R0), '$vm_assert'(R0, [h_atom(1.5), i_exitfact], _).
r18 :- new(R0), '$vm_assert'(R0, [h_string("abc"), i_exitfact], R), clause(foo(A), true, R), writeq(A), nl.
r19 :- new(R0), '$vm_assert'(R0, [h_float(1.5), i_exitfact], R), clause(foo(A), true, R), writeq(A), nl.
r20 :- new(R0), '$vm_assert'(R0, [h_atom(a), i_exitfact], R), clause_property(R, line_count(L)), writeq(L), nl.
r21 :- '$vm_assert'(nonref, [i_exitfact], _).
r22 :- '$vmi_property'(h_atom, argv(L)), writeq(L), nl, '$vmi_property'(i_call, break(B)), writeq(B), nl, '$vmi_property'(h_integer, argv(L2)), writeq(L2), nl.
:- forall(member(G,[r3,r4,r5,r6,r7,r8,r9,r10,r11,r12,r14,r15,r16,r17,r18,r19,r20,r21,r22]), (writeq(G), nl, t(G))).
