% ORIGINAL: the rows of test/core_lang/test_s13agcr1_swipl.jl — the atom references of the clause compiler (pl-comp.c), of
% functor, module, wrapper (pl-wrap.c, pl-supervisor.c), record list (pl-rec.c), clause reference (pl-dbref.c) and undo
% (pl-undo.c) holders. Each `aaNN(R)` is one row. A row makes an atom that no clause of this file names, reads its count with
% '$atom_references'/2, makes one holder, reads it again, releases the holder and reads a third time: R = Held-Released,
% both differences from the first count. The counts themselves are not compared.

s13_rounds(1).                                  % swipl's clause garbage collection needs more (the test's header)

s13_rc(A, N) :- '$atom_references'(A, N).
s13_new(Text, A) :- atom_codes(A, Text).
s13_rel :- assertz(s13_dummy(1)), retractall(s13_dummy(_)), s13_rounds(K), s13_gc(K).
s13_gc(0) :- !.
s13_gc(K) :- garbage_collect_clauses, K1 is K-1, s13_gc(K1).

% a clause holds the atom: assert it, retract it
s13_clause(A, Clause, Head, D1-D2) :-
    s13_rc(A, N0), assertz(Clause), s13_rc(A, N1), retractall(Head), s13_rel, s13_rc(A, N2),
    D1 is N1-N0, D2 is N2-N0.

aa01(R) :- s13_new("zzq_s13_head", A), s13_clause(A, s13h(A), s13h(_), R).
aa02(R) :- s13_new("zzq_s13_unify", A), s13_clause(A, (s13b(Y) :- Y = A), s13b(_), R).
aa03(R) :- s13_new("zzq_s13_unifyr", A), s13_clause(A, (s13c(Y) :- A = Y), s13c(_), R).
aa04(R) :- s13_new("zzq_s13_eq", A), s13_clause(A, (s13d(Y) :- Y == A), s13d(_), R).
aa05(R) :- s13_new("zzq_s13_eqr", A), s13_clause(A, (s13e(Y) :- A == Y), s13e(_), R).
aa06(R) :- s13_new("zzq_s13_neq", A), s13_clause(A, (s13f(Y) :- Y \== A), s13f(_), R).
aa07(R) :- s13_new("zzq_s13_neqr", A), s13_clause(A, (s13g(Y) :- A \== Y), s13g(_), R).
aa08(R) :- s13_new("zzq_s13_bfoo", A), s13_clause(A, (s13i :- s13foo(A)), s13i, R).
aa09(R) :- s13_new("zzq_s13_bfoobar", A), s13_clause(A, (s13j :- s13foo(1), s13bar(A)), s13j, R).
aa10(R) :- s13_new("zzq_s13_hff", A), s13_clause(A, s13k(f(A, A)), s13k(_), R).
aa11(R) :- s13_new("zzq_s13_colon", A), s13_clause(A, (s13l(Z) :- A:s13bar(Z)), s13l(_), R).

% a goal run directly leaves nothing
aa12(R) :- s13_new("zzq_s13_call", A), s13_rc(A, N0), call((true, atom(A))), s13_rc(A, N1), R is N1-N0.

% a functor definition holds its name once, however often it is asked for
aa13(R) :-
    s13_new("zzq_s13_functor", A), s13_rc(A, N0), functor(_, A, 2), s13_rc(A, N1), functor(_, A, 2), s13_rc(A, N2),
    D1 is N1-N0, D2 is N2-N0, R = D1-D2.

% a module holds its name
aa14(R) :-
    s13_new("zzq_s13_module", A), s13_rc(A, N0), assertz(A:s13q(1)), s13_rc(A, N1), retractall(A:s13q(_)), s13_rel,
    s13_rc(A, N2), D1 is N1-N0, D2 is N2-N0, R = D1-D2.

% a wrapper's name: held by the wrapper, and still counted after unwrap_predicate/2
s13w(1).
aa15(R) :-
    s13_new("zzq_s13_wrapper", A), s13_rc(A, N0), wrap_predicate(s13w(_), A, W, W), s13_rc(A, N1),
    unwrap_predicate(s13w/1, A), s13_rel, s13_rc(A, N2), D1 is N1-N0, D2 is N2-N0, R = D1-D2.

% a record list holds its atom key; it outlives the record
aa16(R) :-
    s13_new("zzq_s13_reckey", A), s13_rc(A, N0), recorda(A, x, Ref), s13_rc(A, N1), erase(Ref), s13_rc(A, N2),
    D1 is N1-N0, D2 is N2-N0, R = D1-D2.

% unifying a clause reference takes no reference for itself
s13m(1).
aa17(R) :-
    clause(s13m(_), true, Ref1), s13_rc(Ref1, N0), clause(s13m(_), true, Ref2), clause(s13m(_), true, _),
    s13_rc(Ref2, N1), R is N1-N0.

% an instruction list given to '$vm_assert'/3 (pl-comp.c vm_compile_instruction) holds its atom operand until the clause goes
:- dynamic s13va/1.
aa18(R) :-
    s13_new("zzq_s13_vmassert", A), s13_rc(A, N0), assertz(s13va(1), Ref0), '$vm_assert'(Ref0, [h_atom(A), i_exitfact], _),
    s13_rc(A, N1), retractall(s13va(_)), s13_rel, s13_rc(A, N2), D1 is N1-N0, D2 is N2-N0, R = D1-D2.
