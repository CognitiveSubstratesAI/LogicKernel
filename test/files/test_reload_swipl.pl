% ORIGINAL: the rows of test/files/test_reload_swipl.jl (the reload of a source file consulted twice: pl-srcfile.c's endReconsult,
% pl-proc.c's reconsultFinalizePredicate; the versions of tests/unprotected/reload/*.pl at the pin, tests/unprotected/test_reload.pl).
% test/files/test_reload_swipl.pl - the rows of the reload differential. Each `tN(R)` loads a source twice under the same file
% name from a string (as test_reload.pl does: `load_files(File.pl, [stream(In)])`) and answers what is true after it;
% test_reload_swipl.out holds swipl's answers (`ok`, then a line per row), printed by the driver of the .jl (t0-t16 first
% from 10.1.20, the whole file the same from 11.1.0 af9e2e7e, which answered t17-t19).

reload(Name, Src) :-
    atomic_list_concat([Name, '.pl'], Id),
    setup_call_cleanup(open_string(Src, In), load_files(Id, [stream(In)]), close(In)).

module_clause(Module, Clause) :-
    Head = Module:Plain,
    predicate_property(Head, number_of_clauses(_)),
    \+ predicate_property(Head, imported_from(_)),
    Module:clause(Plain, Body),
    (   Body == true -> Clause = Plain ; Clause = (Plain :- Body) ).

clauses(Module, Clauses) :-
    findall(Clause, module_clause(Module, Clause), Clauses0),
    msort(Clauses0, Clauses).

yn(G, R) :- ( catch(G, _, fail) -> R = yes ; R = no ).

% add, delete (middle, first, last) and replace a clause
t0(R) :- reload(add_clause, ":- module(add_clause, []).\np1(a).\np1(c).\n"),
    reload(add_clause, ":- module(add_clause, []).\np1(a).\np1(b).\np1(c).\n"),
    findall(X, add_clause:p1(X), R).
t1(R) :- reload(del_clause, ":- module(del_clause, []).\np1(a).\np1(b).\np1(c).\n"),
    reload(del_clause, ":- module(del_clause, []).\np1(a).\np1(c).\n"),
    findall(X, del_clause:p1(X), R).
t2(R) :- reload(del_clause_a, ":- module(del_clause_a, []).\np1(a).\np1(b).\np1(c).\n"),
    reload(del_clause_a, ":- module(del_clause_a, []).\np1(b).\np1(c).\n"),
    findall(X, del_clause_a:p1(X), R).
t3(R) :- reload(del_clause_z, ":- module(del_clause_z, []).\np1(a).\np1(b).\np1(c).\n"),
    reload(del_clause_z, ":- module(del_clause_z, []).\np1(a).\np1(b).\n"),
    findall(X, del_clause_z:p1(X), R).
t4(R) :- reload(replace_clause, ":- module(replace_clause, []).\np(a).\n"),
    reload(replace_clause, ":- module(replace_clause, []).\np(b).\n"),
    findall(X, replace_clause:p(X), R).

% loading the same text twice keeps the clauses; the file is one file
t5(R) :- S = ":- module(simple, []).\np(a).\np(X) :- q(X).\nq(b).\n",
    reload(simple, S), clauses(simple, C0), reload(simple, S), clauses(simple, C1),
    R = r(C0, C1).

% add a predicate, delete a predicate
t6(R) :- reload(add_pred, ":- module(add_pred, []).\np1.\n"),
    reload(add_pred, ":- module(add_pred, []).\np1.\np2.\n"),
    clauses(add_pred, R).
t7(R) :- reload(del_pred, ":- module(del_pred, []).\np1.\np2.\n"),
    yn(del_pred:p2, B), reload(del_pred, ":- module(del_pred, []).\np1.\n"),
    clauses(del_pred, Cs), catch(del_pred:p2, error(E, _), true),
    ( var(E) -> F = none ; E = existence_error(Kind, _) -> F = existence_error(Kind) ; F = other ),
    R = r(B, Cs, F).

% attributes at the end of the file
t8(R) :- reload(add_attr_end, ":- module(add_attr_end, []).\np.\n"),
    reload(add_attr_end, ":- module(add_attr_end, []).\np.\n:- public p/0.\n"),
    yn(predicate_property(add_attr_end:p, public), R).
t9(R) :- reload(del_attr_end, ":- module(del_attr_end, []).\np.\n:- public p/0.\n"),
    yn(predicate_property(del_attr_end:p, public), B0),
    reload(del_attr_end, ":- module(del_attr_end, []).\np.\n"),
    yn(predicate_property(del_attr_end:p, public), B1),
    R = r(B0, B1).
t10(R) :- reload(del_dynamic, ":- module(del_dynamic, []).\n:- dynamic p/1.\np(a).\n"),
    reload(del_dynamic, ":- module(del_dynamic, []).\nq.\n"),
    yn(predicate_property(del_dynamic:p(_), dynamic), B),
    findall(X, del_dynamic:p(X), Xs), R = r(B, Xs).
t11(R) :- reload(del_det, ":- module(del_det, []).\n:- det(p/1).\np(a).\n"),
    reload(del_det, ":- module(del_det, []).\np(a).\n"),
    yn(predicate_property(del_det:p(_), det), B), yn(del_det:p(1), C), R = r(B, C).

% meta predicates
t12(R) :- reload(add_meta, ":- module(add_meta, []).\np(G) :- G = _:_.\n"),
    yn(add_meta:p(x), B0),
    reload(add_meta, ":- module(add_meta, []).\n:- meta_predicate p(:).\np(G) :- G = _:_.\n"),
    yn(add_meta:p(x), B1), R = r(B0, B1).
t13(R) :- reload(del_meta, ":- module(del_meta, []).\n:- meta_predicate p(:).\np(G) :- G = _:_.\n"),
    yn(del_meta:p(x), B0),
    reload(del_meta, ":- module(del_meta, []).\np(G) :- G = _:_.\n"),
    yn(del_meta:p(x), B1), R = r(B0, B1).

% the exports of a module are those of the last load
t14(R) :- reload(del_export, ":- module(del_export, [p1/0, p2/0]).\np1.\np2.\n"),
    reload(del_export, ":- module(del_export, [p1/0]).\np1.\n"),
    module_property(del_export, exports(Es)), R = Es.

% a clause that depends on an earlier one (a rule over facts) and a changed middle of a long predicate
t15(R) :- numlist(1, 12, L),
    findall(C, (member(I, L), format(string(C), "p(~w).~n", [I])), Cs0),
    atomic_list_concat([":- module(mod_dynamic, []).\n:- dynamic p/1.\n"|Cs0], S0),
    findall(C, (member(I, L), ( I > 5, I < 8 -> J = x ; J = I ), format(string(C), "p(~w).~n", [J])), Cs1),
    atomic_list_concat([":- module(mod_dynamic, []).\n:- dynamic p/1.\n"|Cs1], S1),
    reload(mod_dynamic, S0), reload(mod_dynamic, S1),
    findall(X, mod_dynamic:p(X), R).

% the reload leaves the file a file loaded once, with the clauses of the last load
t16(R) :- reload(count_file, ":- module(count_file, []).\np(1).\np(2).\n"),
    reload(count_file, ":- module(count_file, []).\np(1).\n"),
    reload(count_file, ":- module(count_file, []).\np(1).\np(2).\np(3).\n"),
    Id = 'count_file.pl',
    source_file_property(Id, module(N)), source_file(count_file:p(_), F),
    ( F == Id -> Same = yes ; Same = no ),
    findall(X, count_file:p(X), Xs), R = r(N, Same, Xs).

% swipl 11.1.0 (af9e2e7e): the predicate the second version no longer has loses its meta declaration and its file
t17(R) :- reload(gone_meta, ":- module(gone_meta, []).\n:- meta_predicate p(0).\np(G) :- call(G).\n"),
    reload(gone_meta, ":- module(gone_meta, []).\nq.\n"),
    yn(predicate_property(gone_meta:p(_), meta_predicate(_)), A),
    yn(predicate_property(gone_meta:p(_), defined), B),
    yn(predicate_property(gone_meta:p(_), file(_)), C), R = r(A,B,C).
% a dynamic predicate keeps the clause added at run time (its owner is not the reloaded file)
t18(R) :- reload(run_dyn, ":- module(run_dyn, []).\n:- dynamic d/1.\nd(1).\nd(2).\n"),
    assertz(run_dyn:d(run)),
    reload(run_dyn, ":- module(run_dyn, []).\n:- dynamic d/1.\nd(3).\n"),
    findall(X, run_dyn:d(X), R).
% the file's clause count is the one of the last load
t19(R) :- reload(n_count, ":- module(n_count, []).\np(1).\np(2).\np(3).\n"),
    '$source_file_property'('n_count.pl', number_of_clauses, A),
    reload(n_count, ":- module(n_count, []).\np(1).\n"),
    '$source_file_property'('n_count.pl', number_of_clauses, B), R = r(A,B).
% the deleted predicate, defined again by assertz/1 and by another file: no meta declaration and no old file come back
t20(R) :- reload(back_meta, ":- module(back_meta, []).\n:- meta_predicate p(0).\np(G) :- call(G).\n"),
    reload(back_meta, ":- module(back_meta, []).\nq.\n"),
    reload(other_back, "back_meta:p(x).\n"),
    yn(predicate_property(back_meta:p(_), meta_predicate(_)), A),
    ( predicate_property(back_meta:p(_), file(F)) -> true ; F = none ),
    findall(X, back_meta:p(X), Xs), R = r(A,F,Xs).
