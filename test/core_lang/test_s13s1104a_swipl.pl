% S13S1104A: the upstream tests of fixes made between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4), stack and atom collection, flags and threads.
% Each row t_Id(R) answers an atom; `yes` is what the commit's own test asks for. The rows run in order in one process.

yes(G, R) :- ( catch(G, E, true) -> ( var(E) -> R = yes ; E = error(F, _) -> term_to_atom(F, R) ; term_to_atom(E, R) ) ; R = no ).

% 40ffd489f, tests/tabling/test_table_space_reclaim.pl table_space_reclaim:account and :limit
:- table tsr/2.
tsr(N, f(N)).
tsr_fill(N) :- forall(between(1, N, I), forall(tsr(I, _), true)).
tsr_handles(Tries) :- findall(T, ( current_table(user:G, T), G = tsr(_,_) ), Tries).
tsr_abolish_held(R) :-
    tsr_handles(Tries),
    abolish_all_tables,
    statistics(table_space_reclaimable, R),
    length(Tries, _).
t_tsr_account(R) :- yes(tsr_account, R).
tsr_account :-
    abolish_all_tables,
    garbage_collect_atoms,
    statistics(table_space_reclaimable, R0),
    tsr_fill(1000),
    findall(R, tsr_abolish_held(R), [R1]),
    garbage_collect_atoms,
    statistics(table_space_reclaimable, R2),
    R1-R0 >= 1000*100,
    R2 < R1/10.
t_tsr_limit(R) :- yes(tsr_limit, R).
tsr_limit :-
    abolish_all_tables,
    garbage_collect_atoms,
    current_prolog_flag(table_space, Old),
    statistics(table_space_used, U0),
    tsr_fill(5000),
    statistics(table_space_used, U1),
    Fill is U1-U0,
    tsr_handles(Tries),
    abolish_all_tables,
    statistics(table_space_used, Used),
    statistics(table_space_reclaimable, R),
    R > Fill/10,
    Limit is Used - R + Fill + Fill//10,
    setup_call_cleanup(
        set_prolog_flag(table_space, Limit),
        catch(tsr_fill(5000), E, true),
        set_prolog_flag(table_space, Old)),
    length(Tries, _),
    abolish_all_tables,
    var(E).

% e256191cc, tests/debug/test_d_break.pl d_break:unify_call and d_break:shift_in_hook
:- multifile prolog:break_hook/7.
:- dynamic prolog:break_hook/7.
:- '$clausable'(brk_unify/1).
brk_unify(A) :- brk_v(A), A = [a].
brk_v(_).
:- '$clausable'(brk_shift/0).
brk_shift :- brk_shared(A,A), brk_c1.
brk_shared(X, Y) :- X == Y.
brk_c1.
prolog:break_hook(Clause, _PC, _FR, _BFR, call(Goal), _Debug, call(Goal)) :-
    clause(user:brk_unify(_), _, Clause), !.
prolog:break_hook(Clause, _PC, _FR, _BFR, _What, _Debug, continue) :-
    clause(user:brk_shift, _, Clause), !,
    user:brk_lshift(100_000, _), numlist(1, 200_000, L), length(L, _).
brk_lshift(0, 0) :- !.
brk_lshift(N, S) :- N1 is N-1, brk_lshift(N1, S1), S is S1+1.
t_break_unify(R) :- yes(break_unify, R).
break_unify :-
    clause(brk_unify(_), _, Clause),
    '$break_pc'(Clause, PC, _),
    '$fetch_vm'(Clause, PC, _, b_unify_var(_)),
    !,
    setup_call_cleanup(
        '$break_at'(Clause, PC, true),
        brk_unify(X),
        '$break_at'(Clause, PC, false)),
    X == [a].
t_break_shift(R) :- yes(break_shift, R).
break_shift :-
    clause(brk_shift, _, Clause),
    '$break_pc'(Clause, PC, _),
    '$fetch_vm'(Clause, PC, _, i_call(brk_shared/2)),
    !,
    setup_call_cleanup(
        '$break_at'(Clause, PC, true),
        brk_shift,
        '$break_at'(Clause, PC, false)).

% ebe5aad9b, tests/core_lang/test_det_decl.pl det_decl:thread_local
:- thread_local tl_det/1.
:- det(tl_det/1).
t_tl_det(R) :- yes(tl_det_run, R).
tl_det_run :- setup_call_cleanup(assertz(tl_det(1)), tl_det(X), retractall(tl_det(_))), X == 1.
