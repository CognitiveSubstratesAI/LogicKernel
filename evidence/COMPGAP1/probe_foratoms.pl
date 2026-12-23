% COMPGAP2 probe: the atoms a clause's code names, as pl-comp.c forAtomsInCodes visits them, read from swipl 10.1.20
% (pin 18168e629eab) through library(vm) clause_vm/2. The reference model is the C switch, written in Prolog over the
% VM terms swipl itself lists: H_ATOM/B_ATOM operand 1; B_EQ_VC/B_UNIFY_FC/B_UNIFY_VC operand 2 (only an atom); T_ATOM
% operand 1; T_TRY_ATOM operand 2 (operand 1 is the else label). L_ATOM is NOT in the switch (its atom is B_ATOM's twin).
% run: swipl -q -g main -t halt probe_foratoms.pl > probe_foratoms.out
:- use_module(library(vm)).
:- dynamic p1/1, p2/0, p3/0, p4/0, p5/0, p6/1, p7/2.

vm_atom(h_atom(A), A).
vm_atom(b_atom(A), A).
vm_atom(b_eq_vc(_, A), A) :- atom(A).
vm_atom(b_unify_fc(_, A), A) :- atom(A).
vm_atom(b_unify_vc(_, A), A) :- atom(A).
vm_atom(t_atom(A), A).
vm_atom(t_try_atom(_, A), A).

atoms_of(Ref, As) :-
    clause_vm(Ref, VM),
    findall(A, (member(vmi(I, _), VM), vm_atom(I, A)), As).

row(Name, C) :-
    assertz(C, Ref),
    atoms_of(Ref, As),
    format("~w ~q~n", [Name, As]).

trow(Name, Keys) :-
    trie_new(T),
    forall(member(K-V, Keys), trie_insert(T, K, V)),
    '$trie_compile'(T, Ref),
    atoms_of(Ref, As),
    format("~w ~q~n", [Name, As]).

main :-
    row(r01_head_atom, p1(a)),
    row(r02_head_int, p6(1)),
    row(r03_head_string, p6("s")),
    row(r04_head_float, p6(1.5)),
    row(r05_body_atom_and_lco, (p2 :- q(b))),
    row(r06_unify_fc, (p3 :- X = c, q(X))),
    row(r07_unify_vc, (p4 :- q(X), X = c, r(X))),
    row(r08_eq_vc_atom, (p5 :- q(X), X == d)),
    row(r09_eq_vc_int, (p5 :- q(X), X == 1)),
    row(r10_unify_compound, (p5 :- X = f(y), q(X))),
    row(r11_head_and_body, (p7(a, b) :- q(c, d))),
    trow(r12_trie_atoms, [a-1, b-2, c-3]),
    trow(r13_trie_functor_and_values, [f(a, b)-x, f(a, c)-y]),
    trow(r14_trie_one_key, [k-true]).
