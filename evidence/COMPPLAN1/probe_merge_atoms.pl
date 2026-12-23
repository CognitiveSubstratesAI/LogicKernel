% Probes of swipl (the 18168e62 pin build, version string 10.1.20) run on 2026-12-11 for COMPPLAN1. Run: swipl -q -g "consult(FILE)" -t halt
:- dynamic foo/1, p/2.
t(G) :- catch((G -> true ; writeln(failed(G))), E, (writeq(ex(E)), nl)).
dump(Ref) :- dump(Ref, 0, L), writeq(L), nl.
dump(Ref, PC, L) :- ( '$fetch_vm'(Ref, PC, Next, I) -> L = [I|T], dump(Ref, Next, T) ; L = [] ).
new(R0) :- retractall(foo(_)), assertz(foo(dummy), R0).
v(Code) :- new(R0), '$vm_assert'(R0, Code, R), dump(R).
r1 :- v([h_void, h_void, h_void, i_exitfact]).
r2 :- v([h_void, h_void, h_atom(a), h_void, h_void, h_void, i_exitfact]).
r3 :- v([h_functor(f/3), h_void, h_void, h_void, h_pop, i_exitfact]).
r4 :- v([h_functor(f/3), h_atom(x), h_void, h_pop, i_exitfact]).
r5 :- v([h_void, i_exitfact]).
r6 :- v([h_void, h_void, i_enter, i_exit]).
r7 :- v([h_void, h_atom(q), h_void, h_void, h_void, h_var(0), h_void, h_void, i_exitfact]).
% r8 is NOT in the forall below: more head instructions than the arity makes swipl stop on an assertion (the D-0164 terms). Never use it as a row.
r8 :- new(R0), '$vm_assert'(R0, [h_void, h_void, h_atom(a), i_exitfact], R), clause(foo(A), B, R), writeq(A-B), nl.
r9 :- assertz((p(a,B) :- q(B,c), B = d, B == e, f(g,B)), R), dump(R).
r10 :- assertz((p(1,B) :- \+ q(B, "str"), X = 1.5), R), dump(R).
r11 :- new(R0), '$vm_assert'(R0, [h_atom(a), i_exitfact], R), erase(R), (catch(clause_property(R, module(M)),E,(writeq(E),nl)) -> writeq(m(M)), nl ; writeln(nomodule)).
r12 :- assertz((p(2,B) :- foo(B)), R), clause_property(R, module(M)), writeq(user_p(M)), nl.
r13 :- assertz((user:p(3,B) :- foo(B)), R), clause_property(R, module(M)), writeq(user_p3(M)), nl.
r14 :- assertz((m5:p5(1) :- m5:z), R), clause_property(R, module(M)), clause(H,B,R), writeq(r14(M,H,B)), nl, dump(R), assertz(m5:(p5(2) :- z), R2), clause_property(R2, module(M2)), clause(H2,B2,R2), writeq(r14b(M2,H2,B2)), nl, dump(R2).
:- forall(member(G,[r1,r2,r3,r4,r5,r6,r7,r9,r10,r11,r12,r13,r14]), (writeq(G), nl, t(G))).
