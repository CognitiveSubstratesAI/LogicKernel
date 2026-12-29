% S13S1104D: the upstream tests of the commits on procedures, clauses, indexing and the run loop made between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4).
% Each row t_Id(R) answers an atom; `yes` is what the commit's own test asks for. The rows run in order in one process.

yes(G, R) :- ( catch(G, E, true) -> ( var(E) -> R = yes ; E = error(F, _) -> term_to_atom(F, R) ; term_to_atom(E, R) ) ; R = no ).

% tests/unprotected/test_reload.pl: load another text under the same file name
reload(Name, Src) :-
    atomic_list_concat([Name, '.pl'], Id),
    setup_call_cleanup(open_string(Src, In), load_files(Id, [stream(In)]), close(In)).

% 62bb4a49b (no test of the commit's own; V11.0.4:src/pl-proc.c:3302): the white box reads the flags of same_reload:p/1 after this row
t_same_reload(R) :- yes(( same_reload, findall(X, same_reload:p(X), [a,b]) ), R).
same_reload :-
    Src = ":- module(same_reload, []).\np(a).\np(b).\n",
    reload(same_reload, Src), reload(same_reload, Src).

% 1c573f218, 389c44ade, test_db.pl copy_predicate_clauses:breakpoint, which the white box needs
:- dynamic cp_rule/1, cp_rule_copy/1.
cp_rule(X) :- X > 2, succ(X, _).

set_break(Head, Ref, PC) :-
    clause(Head, _, Ref),
    once('$break_pc'(Ref, PC, _)),
    '$break_at'(Ref, PC, true).

t_copy_breakpoint(R) :- yes(setup_call_cleanup(set_break(cp_rule(_), Ref, PC), ( copy_predicate_clauses(cp_rule(_), cp_rule_copy(_)), cp_rule_copy(3) ), '$break_at'(Ref, PC, false)), R).

% b6869c094 has no test of its own (V11.0.4:src/pl-comp.c '$vm_assert'/3: a predicate indicator, an erased clause)
:- dynamic vma/1.
t_vm_assert_erased(R) :- yes(( assertz(vma(b), Ref), erase(Ref), \+ '$vm_assert'(Ref, [i_exitfact], _) ), R).

% procedure and module GC need the flag gc_code to be `module` and no gc thread
gc_mode(G) :-
    setup_call_cleanup(
        ( current_prolog_flag(gc_thread, T), current_prolog_flag(gc_code, C), set_prolog_gc_thread(false), set_prolog_flag(gc_code, module) ),
        G,
        ( set_prolog_flag(gc_code, C), set_prolog_gc_thread(T) )).
collect :- garbage_collect_clauses, garbage_collect_clauses.

% 4695c0cc6, test_proc_gc.pl proc_gc:temporary_module_clause_ref
t_temporary_module_clause_ref(R) :- yes(gc_mode(( temporary_module_clause_ref(H, B), H-B == (pgc_tm:pgc_tmp(1))-true )), R).
temporary_module_clause_ref(H, B) :-
    set_module(pgc_tm:class(temporary)),
    dynamic(pgc_tm:pgc_tmp/1),
    ignore(nth_clause(pgc_tm:pgc_tmp(_), 1, _)),
    assertz(pgc_tm:pgc_tmp(1), Ref),
    erase(Ref),
    garbage_collect_clauses,
    '$destroy_module'(pgc_tm),
    garbage_collect_clauses,
    '$clause'(H, B, Ref, _).
:- dynamic pgc_w/1.
pgc_w(1).
t_pgc_w(R) :- yes(gc_mode(( retract(pgc_w(1)), collect )), R).

% 31c3195e9 (the example of the commit message)
t_abolish_modes(R) :- yes(( abolish_modes(Det), Det == true ), R).
abolish_modes(Det) :-
    mode(ab_s(?, -)),
    forall(between(1, 100, I), assertz(ab_s(x, I))),
    compile_predicates([ab_s/2]),
    abolish(ab_s/2),
    forall(between(1, 100, I), assertz(ab_s(x, I))),
    compile_predicates([ab_s/2]),
    call_cleanup(ab_s(x, 50), Det = true),
    ( var(Det) -> Det = false ; true ),
    !.

% 62c659eb8, test_prolog_listen.pl retractall_end
:- dynamic le/2, le_event/1.
le_updated(Action, Context) :- assertz(le_event(Action-Context)).
t_retractall_end(R) :-
    yes(( retractall_events(R1, R2, Es),
          Es =@= [ retractall-start(user:le(a,_)), retract-R1, retract-R2, retractall-end(user:le(a,_)),
                   retractall-start(user:le(c,_)), retractall-end(user:le(c,_)) ] ), R).
retractall_events(R1, R2, Events) :-
    assertz(le(a,1), R1),
    assertz(le(a,2), R2),
    assertz(le(b,1)),
    prolog_listen(le/2, le_updated),
    retractall(le(a,_)),
    retractall(le(c,_)),
    prolog_unlisten(le/2, le_updated),
    findall(E, retract(le_event(E)), Events).

% 888c722f7, test_autoload.pl autoload:retry_after_exception: the exception is raised from the user:exception/3 hook, which the autoloader calls first
:- dynamic ae_throw/0, user:exception/3.
:- multifile user:exception/3.
user:exception(undefined_predicate, tlu_module:sum_list/2, _) :- retract(ae_throw), throw(autoload_test_error).
t_retry_after_exception(R) :- yes(( retry_after_exception(E, X), [E, X] == [autoload_test_error, 3] ), R).
retry_after_exception(E, X) :-
    set_module(tlu_module:base(system)),                % not found through `user`
    assertz(tlu_module:(tlu_sum(S) :- sum_list([1,2], S))),
    assertz(ae_throw),
    catch(tlu_module:tlu_sum(_), E, true),
    tlu_module:tlu_sum(X).
% the same for each place that traps (V11.0.4:src/pl-vmi.c:2007, 2079, 2635, 3421, 6001): the hook raises, then defines the predicate
user:exception(undefined_predicate, ae_hook:P/1, retry) :-
    (   retract(ae_throw) -> throw(autoload_test_error) ; H =.. [P,3], assertz(ae_hook:H) ).
ae(G, R) :- yes(( assertz(ae_throw), catch(call(G, _), E, true), call(G, X), [E, X] == [autoload_test_error, 3] ), R).
ae_call(X) :- ae_hook:p_call(X), true.
ae_last(X) :- ae_hook:p_last(X).
ae_meta(X) :- G = ae_hook:p_meta(X), call(G), true.
ae_signal(X) :- thread_self(M), sig_atomic(( thread_signal(M, true), ae_signalled(X) )).
ae_signalled(X) :- ae_hook:p_signal(X), true.
ae_debug(X) :- setup_call_cleanup(set_prolog_flag(debug, true), ae_debugged(X), set_prolog_flag(debug, false)).
ae_debugged(X) :- ae_hook:p_debug(X), true.
t_retry_call(R) :- ae(ae_call, R).
t_retry_last_call(R) :- ae(ae_last, R).
t_retry_meta_call(R) :- ae(ae_meta, R).
t_retry_signal(R) :- ae(ae_signal, R).
t_retry_debug(R) :- ae(ae_debug, R).

% 3a1317686, test_det_decl.pl fail_idx, fail_idx_warning: no clause matches through indexing; the failure is reported once
:- det(idx/1).
idx(a).
idx(c).
t_fail_idx(R) :- yes(( catch(idx(b), error(E, _), true), E = determinism_error(idx/1,det,fail,property) ), R).
t_fail_idx_warning(R) :- yes(( count_det_warnings(\+ idx(b), Count), Count == 1 ), R).
:- meta_predicate count_det_warnings(0, -).
count_det_warnings(Goal, Count) :-
    current_prolog_flag(determinism_error, Old),
    flag(det_warnings, _, 0),
    setup_call_cleanup(
        ( set_prolog_flag(determinism_error, warning),
          asserta((user:message_hook(Term, warning, _) :-
                       Term = error(determinism_error(_,_,_,_),_),
                       flag(det_warnings, N, N+1)), Ref)
        ),
        Goal,
        ( set_prolog_flag(determinism_error, Old),
          erase(Ref)
        )),
    flag(det_warnings, Count, Count).
