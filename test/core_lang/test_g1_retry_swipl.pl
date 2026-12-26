% ORIGINAL: the rows of test/core_lang/test_g1_retry_swipl.jl - no swipl-devel counterpart.
% Each row runs on a fresh kernel and keeps several results, so the global stack passes its
% modelled size inside the predicate, which makes room and runs again (pl-bisim.c's loops,
% pl-prims.c unifiable and numberVars, pl-list.c prolog_list_to_sort_list).
% test_g1_retry_swipl.out holds swipl's answers, printed by the driver of the .jl.

mk(0, []) :- !.
mk(N, [N|T]) :- N1 is N-1, mk(N1, T).

lst([X], X) :- !.
lst([_|T], X) :- lst(T, X).

% term_minimal/2
r1(R) :-
    mk(50000, L), term_minimal(L, A), term_minimal(L, B), term_minimal(L, C),
    term_minimal(L, D), A == L, B == L, C == L, D == L, length(D, R).
% '$term_canonical_form'/2
r2(R) :-
    mk(50000, L), '$term_canonical_form'(L, A), '$term_canonical_form'(L, B),
    '$term_canonical_form'(L, C), '$term_canonical_form'(L, D),
    A == B, B == C, C == D, ground(D), R = same.
% term_factorized/3
r3(R) :-
    mk(50000, L), term_factorized(L, A, SA), term_factorized(L, B, SB),
    term_factorized(L, C, SC), term_factorized(L, D, SD),
    A == L, B == L, C == L, D == L, R = s(SA, SB, SC, SD).
% term_automaton/2, a term to its automaton
r4(R) :-
    mk(50000, L), term_automaton(L, A), term_automaton(L, B), term_automaton(L, C),
    term_automaton(L, D), A == B, B == C, C == D, term_automaton(T, D), T == L,
    R = same.
% term_automaton/2, an automaton to its term
r5(R) :-
    mk(50000, L), term_automaton(L, M), term_automaton(A, M), term_automaton(B, M),
    term_automaton(C, M), term_automaton(D, M),
    A == L, B == L, C == L, D == L, length(D, R).
% automaton_minimal/2
r6(R) :-
    mk(50000, L), term_automaton(L, M), automaton_minimal(M, A),
    automaton_minimal(M, B), automaton_minimal(M, C), automaton_minimal(M, D),
    A == B, B == C, C == D, term_automaton(T, D), T == L, R = same.
% automaton_minimal/3
r7(R) :-
    mk(50000, L), term_automaton(L, M), automaton_minimal(M, A, PA),
    automaton_minimal(M, B, PB), automaton_minimal(M, C, PC),
    automaton_minimal(M, D, PD), A == B, B == C, C == D, PA == PB, PB == PC,
    PC == PD, term_automaton(T, D), T == L, R = same.
% unifiable/3: the unification is undone before room is made
r8(R) :-
    mk(50000, L), length(V, 50000), unifiable(V, L, A), unifiable(V, L, B),
    unifiable(V, L, C), unifiable(V, L, D), A == B, B == C, C == D,
    lst(V, X), var(X), length(D, R).
% numbervars/3: the numbering is undone before room is made
r9(R) :-
    length(A, 50000), numbervars(A, 0, EA), length(B, 50000), numbervars(B, EA, EB),
    length(C, 50000), numbervars(C, EB, EC), length(D, 50000), numbervars(D, EC, ED),
    lst(A, LA), lst(D, LD), R = n(EA, EB, EC, ED, LA, LD).
% msort/2
r10(R) :-
    mk(50000, L), msort(L, A), msort(L, B), msort(L, C), msort(L, D),
    A == B, B == C, C == D, D = [F|_], lst(D, La), R = F-La.
% variant_hash/2 of a cyclic term takes the canonical form (pl-termhash.c)
r11(R) :-
    mk(50000, L), X = f(L, X), variant_hash(X, H1), variant_hash(X, H2),
    variant_hash(X, H3), H1 == H2, H2 == H3, R = same.
