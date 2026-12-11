% COMP-P1: bc01-bc12 exactly as test/core_lang/test_comp_p1_swipl.jl runs them (assertz(M:C, R) from user; the multifile/dynamic
% declarations through '$set_predicate_attribute'/3; clause/3 called from user), swipl 10.1.20, 2026-12-11.
% Run: swipl -q -g "consult(FILE)" -t halt
t(G) :- catch((G -> true ; writeln(failed(G))), E, (print_message(silent,E), writeq(ex(E)), nl)).
row(Id, In, C) :- ( In == user -> assertz(C, R) ; assertz(In:C, R) ),
    '$get_clause_attribute'(R, module, M), clause(_, B, R), writeq(Id-M-B), nl.
decl :- '$set_predicate_attribute'(mm:p/1, multifile, true), '$set_predicate_attribute'(mm:p/1, dynamic, true).
:- t(decl).
:- t(row(bc01, user, (m2:i(1) :- m3:foo))).
:- t(row(bc02, user, m2:(i(2) :- foo))).
:- t(row(bc03, user, m2:k(1))).
:- t(row(bc04, user, (m2:i(4) :- foo))).
:- t(row(bc05, m2, (j(1) :- bar))).
:- t(row(bc06, user, (m2:j(2) :- m2:bar))).
:- t(row(bc07, user, (m2:j(3) :- user:bar))).
:- t(row(bc08, user, (mm:p(1) :- true))).
:- t(row(bc09, user, (mm:p(2) :- foo))).
:- t(row(bc10, mm, (p(3) :- foo))).
:- t(row(bc11, user, (m5:p5(1) :- m5:z))).
:- t(row(bc12, m5, (p5(2) :- z))).
