% S13S1104A4: the upstream tests of fixes made between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4), threads (the rest of the group).
% Each row t_Id(R) answers an atom; `yes` is what the commit's own test asks for. The rows run in order in one process.

:- use_module(library(lists)).
:- use_module(library(gensym)).

yes(G, R) :- ( catch(G, E, true) -> ( var(E) -> R = yes ; E = error(F, _) -> term_to_atom(F, R) ; term_to_atom(E, R) ) ; R = no ).

% 48e33cb0f, tests/db/test_db.pl dynamic:thread_local_after_gc:
% upstream runs this one only with SWIPL_TEST_FAIL_ON_UNLIKELY=y: clause GC may find stale frames
t_tl_after_gc(R) :- yes(tl_after_gc, R).
tl_after_gc :-
    current_prolog_flag(gc_thread, Old),
    set_prolog_gc_thread(false),
    gensym(tlpred, Name),
    dynamic(Name/1),
    Term =.. [Name, a],
    assertz(Term),
    once(Term),
    abolish(Name/1),
    garbage_collect_clauses,
    thread_local(Name/1),
    predicate_property(Term, thread_local),
    retractall(Term),
    set_prolog_gc_thread(Old).

% 29054255c, beside tests/thread/test_threads.pl thread_create:unalias_main
unalias_error(G, Culprit) :- catch(( G, fail ), error(permission_error(unalias, thread, Culprit), _), true).
% by the function: `main` itself may not either
t_unalias_main_self(R) :- yes((unalias_error(set_thread(self, alias([])), C), C == self), R).

% 79a3eb92a, tests/GC/test_proc_gc.pl proc_gc:profile, profile_thread, with 1000 predicates for upstream's 5000
gc_mode(G) :-
    current_prolog_flag(gc_thread, Thread),
    current_prolog_flag(gc_code, Code),
    setup_call_cleanup(
        ( set_prolog_gc_thread(false), set_prolog_flag(gc_code, module) ),
        G,
        ( set_prolog_flag(gc_code, Code), set_prolog_gc_thread(Thread) )).
collect(Predicates) :- garbage_collect_clauses, statistics(predicates, Predicates).
abolish_loop(Prefix) :-
    forall(between(1, 1000, I),
           ( atom_concat(Prefix, I, N),
             G =.. [N, I],
             assertz(pgc_ab:G),
             abolish(pgc_ab:N/1)
           )).
t_prof_gc(R) :- yes(gc_mode(prof_gc), R).
prof_gc :-
    profiler(_, cputime),
    profiler(_, false),
    collect(P0),
    abolish_loop(pgc_prof_),
    collect(P1),
    P1 > P0+900,
    reset_profiler,
    collect(P2),
    abolish_loop(pgc_prof2_),
    collect(P3),
    P3 < P2+100.
t_prof_gc_thread(R) :- yes(gc_mode(prof_gc_thread), R).
prof_gc_thread :-
    thread_create(( profiler(_, cputime), profiler(_, false) ), Id),
    thread_join(Id),
    collect(P0),
    abolish_loop(pgc_proft_),
    collect(P1),
    P1 < P0+100.

% 964abee0d, tests/thread/test_threads.pl thread_output:erased_inherited_output with format/1 for current_output/1
t_erased_format(R) :- yes(erased_output(format("x")), R).
erased_output(G) :-
    message_queue_create(Queue),
    with_output_to(string(_),
                   thread_create(( thread_get_message(Queue, go), G ), Thread, [])),
    thread_send_message(Queue, go),
    thread_join(Thread, Status),
    message_queue_destroy(Queue),
    Status = exception(error(existence_error(stream, Culprit), _)),
    Culprit == current_output.

% 208da714f, tests/thread_wait/test_thread_signals.pl after_atomic, cgc_in_atomic
t_after_atomic(R) :- yes(after_atomic, R).
after_atomic :-
    nb_setval(test_signals_v2, false),
    thread_self(Me),
    sig_atomic(( thread_signal(Me, nb_setval(test_signals_v2, true)),
                 numlist(1, 10, L), sum_list(L, _),
                 nb_getval(test_signals_v2, In))),
    true,
    nb_getval(test_signals_v2, After),
    In-After == false-true.
t_cgc_in_atomic(R) :- yes(cgc_in_atomic, R).
cgc_in_atomic :-
    current_prolog_flag(gc_thread, Old),
    setup_call_cleanup(
        set_prolog_gc_thread(false),
        sig_atomic(( statistics(cgc, C0),
                     churn(50_000),
                     statistics(cgc, C1))),
        set_prolog_gc_thread(Old)),
    C1 > C0.
:- dynamic test_signals_dyn/1.
churn(0) :- !.
churn(N) :-
    assertz(test_signals_dyn(N)),
    retract(test_signals_dyn(N)),
    N1 is N-1,
    churn(N1).
