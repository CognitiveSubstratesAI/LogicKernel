% ORIGINAL: the test rows of upstream's fixes adopted by S13UPFIX, each taken from the test its commit added
% (tests/... of swipl-devel); a row succeeds when the fixed behaviour is seen (test_s13upfix.jl).

% 9b471be31 tests/core_lang/test_term.pl: setarg/3 of a younger unbound variable is undone on backtracking
:- discontiguous row/1.
row(setarg_older_var) :-
    X = f(a), Z = g(Y),
    ( setarg(1, X, Y), fail ; true ),
    var(Y), Z = g(_), X-Y = f(a)-Y.
row(nb_setarg_older_var) :-
    X = f(a), Z = g(Y),
    ( nb_setarg(1, X, Y), fail ; true ),
    Y = 1, Z == g(1), X = f(V), var(V).
row(nb_linkarg_older_var) :-
    X = f(a), Z = g(Y),
    ( nb_linkarg(1, X, Y), fail ; true ),
    Y = 1, Z == g(1), X = f(V), var(V).
row(setarg_var_alias) :-
    X = f(a), Z = g(Y),
    setarg(1, X, Y),
    Y = 1, X-Z == f(1)-g(1).

% e339520ec tests/compile/test_foreign_supervisor.pl: a foreign predicate keeps calling its function after its
% supervisor was reset
row(foreign_det) :-
    use_module(library(readutil)),
    predicate_property(read_util:read_stream_to_codes(_,_), foreign),
    setup_call_cleanup(
        '$set_predicate_attribute'(read_util:read_stream_to_codes/2, det, true),
        upfix_read_abc(Codes),
        '$set_predicate_attribute'(read_util:read_stream_to_codes/2, det, false)),
    Codes == `abc`.
row(foreign_meta) :-
    use_module(library(readutil)),
    meta_predicate(read_util:read_stream_to_codes(+,-)),
    upfix_read_abc(Codes),
    Codes == `abc`.

% 303707ae1 tests/core_text/test_read.pl: read_clause/3 reads on after a syntax error while a comment hook is active
:- multifile prolog:comment_hook/4.
:- dynamic prolog:comment_hook/4.
row(clause_after_error) :-
    setup_call_cleanup(
        asserta((prolog:comment_hook(_,_,_,_) :- fail), Ref),
        setup_call_cleanup(
            open_string("p(1).\np(2) x.\np(3).\np(4).\n", In),
            with_output_to(string(_), upfix_clauses(In, Terms)),
            close(In)),
        erase(Ref)),
    Terms == [p(1),p(3),p(4),end_of_file].

upfix_clauses(In, [H|T]) :-
    read_clause(In, H, []),
    ( H == end_of_file -> T = [] ; upfix_clauses(In, T) ).

% cfcde2a60, ceff4cd8c tests/tabling/test_tabling_wakeup.pl: a single answer that binds an attributed variable
:- table upfix_p/1.
% upstream's plunit block fails on a printed warning or error; a row asks `upfix_msg/0` instead
:- dynamic upfix_msg/0.
:- multifile user:message_hook/3.
:- dynamic user:message_hook/3.
user:message_hook(tabling(unexpected_result(_,_)), _, _) :-
    assertz(upfix_msg), fail.
upfix_p(a).
upfix_nondet(_).
upfix_nondet(_).
upfix_leader(X, Wakeup) :-
    abolish_all_tables,
    freeze(X, Wakeup),
    upfix_p(X),
    !.
upfix_det(Goal) :-
    call_cleanup(Goal, Det = true),
    ( Det == true -> true ; !, fail ).
row(leader_cut) :-
    retractall(upfix_msg),
    upfix_leader(X, upfix_nondet(X)), X == a, \+ upfix_msg.
row(leader_fail) :-
    \+ upfix_leader(_, fail).
row(leader_error) :-
    catch(upfix_leader(_, throw(caught)), L1, true),
    findall(Y, upfix_p(Y), L2),
    L1-L2 == caught-[a].
row(leader_det) :-
    abolish_all_tables,
    freeze(X, true),
    upfix_det(upfix_p(X)).
row(complete_cut) :-
    abolish_all_tables,
    retractall(upfix_msg),
    upfix_p(_),
    forall(between(0, 10, _),
           upfix_complete),
    \+ upfix_msg.

upfix_complete :-
    freeze(Y, (upfix_nondet(Y), garbage_collect)),
    upfix_p(Y),
    !,
    Y == a.

% the carried library/ and boot/ files that took upstream's hunks, each with its commit's own test row
:- use_module(library(clpfd)).
% 7ae4549fe tests/library/test_strings.pl
row(interpolate_det) :-
    use_module(library(strings)),
    call_cleanup(interpolate_string("hello {To}", A, ['To'=world], []), Det = true),
    A-Det == "hello world"-true.
% b7bb88742 tests/core_lang/test_dwim.pl
:- multifile prolog:confirm/2.
:- dynamic prolog:confirm/2.
upfix_correct(Goal, Corrected) :-
    setup_call_cleanup(
        asserta(prolog:confirm(dwim_correct(_), true), Ref),
        '$dwim_correct_goal'(Goal, [], Corrected),
        erase(Ref)).
upfix_dwim_target(_).
row(dwim_call) :-
    context_module(M),
    upfix_correct(user:callx(true), G), G == M:call(true).
% 3cb7b3a7c, 3b5e0962f, 2268709bf tests/clp/test_clpfd.pl
row(tdiv_negative_divisor_with_hole) :-
    A // -2 #\= 0, A = 3, Q is A // -2, Q == -1.
row(div_negative_divisor_with_hole) :-
    A div -2 #\= 0, A = 3, Q is A div -2, Q == -2.
row(div_negative_divisor_domain) :-
    A div -3 #\= 1, fd_dom(A, Dom), Dom == (inf.. -6 \/ -2..sup).
row(product_mixed_signs) :-
    call_with_inference_limit(
        ( upfix_product_exceeds_abs(20) -> Result = true ; Result = false ),
        1000000, _),
    Result == false.
upfix_product_exceeds_abs(N) :-
    Min is -N,
    [X,Y,Z] ins Min..N,
    X*Y #= Z,
    Z #> abs(Z).
% e0fd4e4f1, 049b42fce tests/unprotected/test_sandbox.pl
row(sandbox_dollar) :-
    use_module(library(sandbox)),
    safe_goal($(true)).
row(sandbox_dollar_shell) :-
    use_module(library(sandbox)),
    catch(safe_goal($(shell(ls))), error(permission_error(call, sandboxed, _), _), true).
row(sandbox_push_flag) :-
    use_module(library(sandbox)),
    safe_goal(( push_prolog_flag(double_quotes, chars), pop_prolog_flag(double_quotes) )).
% SYNC: 11.1.2 f7bcefacf (library/sandbox.pl; its other rows: vendor/swipl-devel/tests/unprotected/test_sandbox.pl)
row(sandbox_format_args) :-
    use_module(library(sandbox)),
    safe_goal(format(atom(_), "~w~*|~w", _)).
row(sandbox_format_goal) :-
    use_module(library(sandbox)),
    catch(safe_goal(format(atom(_), "~@", _)), error(_, _), true).
row(sandbox_push_flag_unknown) :-
    use_module(library(sandbox)),
    catch(safe_goal(push_prolog_flag(unknown, fail)), error(permission_error(call, sandboxed, _), _), true).

upfix_read_abc(Codes) :-
    setup_call_cleanup(
        open_string("abc", In),
        read_stream_to_codes(In, Codes),
        close(In)).

% SYNC: 11.1.3 3e986a9f3 (tests/GC/test_gc_trace_fact.pl): garbage collection while the exit of a fact is traced
upfix_fact(N, f(N)).
:- multifile user:prolog_trace_interception/4.
:- dynamic user:prolog_trace_interception/4.
upfix_trace_fact(N) :- trace, upfix_fact(N, X), notrace, nodebug, X == f(N).
row(trace_fact_exit) :-
    setup_call_cleanup(
        asserta((user:prolog_trace_interception(_,_,_,continue) :- garbage_collect), Ref),
        forall(between(1, 5, N), upfix_trace_fact(N)),
        erase(Ref)).

% upstream's own row (tests/GC/test_gc_trace_fact.pl exit): the collection that the tracer's call starts when the stack is full, for
% a range of free cells; the row above calls the collector itself and holds in 11.1.0 too
upfix_fact2(have, aux+have).
upfix_fill_global(Free, Term) :-
    garbage_collect, trim_stacks, statistics(global, Size), statistics(globalused, Used),
    Arity is (Size-Used)//8 - Free,
    ( Arity > 0 -> functor(Term, f, Arity) ; Term = f(_) ).
upfix_trace_fact2(Free) :-
    setup_call_cleanup(trace, ( upfix_fill_global(Free, Term), upfix_fact2(have, _), arg(1, Term, _) ), nodebug).
row(trace_fact_exit_free) :-
    setup_call_cleanup(
        asserta((user:prolog_trace_interception(_,_,_,continue)), Ref),
        forall(between(1, 200, Free), upfix_trace_fact2(Free)),
        erase(Ref)).

% SYNC: 11.1.3 694a2f834 (tests/db/test_jit.pl mode_change, mode_change_list): mode/1 declared after the clauses
upfix_mc(200, ok).
upfix_mc(404, not_found).
upfix_mc(500, server_error).
upfix_lc([], nil).
upfix_lc([_|_], list).
upfix_mode_det(Name, Key, Mode, Det) :-
    Head =.. [Name, Mode, ?],
    mode(Head),
    Goal =.. [Name, Key, _],
    call_cleanup(Goal, Det0=true),
    ( Det0 == true -> Det = true ; Det = false ),
    !.
row(mode_change) :- maplist(upfix_mode_det(upfix_mc, 200), [?,-,?], Dets), Dets == [true, false, true].
row(mode_change_list) :- maplist(upfix_mode_det(upfix_lc, []), [?,-,?], Dets), Dets == [true, false, true].

% SYNC: 11.1.3 cbac036f6 (tests/db/test_jit.pl deep_retract): retract updates the deep indexes, clause GC reclaims
:- dynamic upfix_owner/2.
upfix_owner_churn(From, To) :-
    forall(between(From, To, N),
           ( A is N*10+1, B is A+8,
             forall(between(A, B, I), assertz(upfix_owner(I, ctx(scope(s(7)), 1)))),
             forall(between(A, B, I),
                    ( once(upfix_owner(I, _)), findall(K, upfix_owner(K, ctx(scope(s(7)), _)), _) )),
             forall(between(A, B, I), retractall(upfix_owner(I, _)))
           )).
row(retract_deep) :-
    set_prolog_gc_thread(false),
    forall(between(1, 3, I), assertz(upfix_owner(I, ctx(scope(s(7)), 1)))),
    upfix_owner_churn(1, 10),
    garbage_collect_clauses,
    statistics(clauses, C0),
    upfix_owner_churn(11, 210),
    garbage_collect_clauses,
    statistics(clauses, C1),
    set_prolog_gc_thread(true),
    retractall(upfix_owner(_, _)),
    C1 - C0 < 300.

% SYNC: 11.1.3 44fbc2f64 (tests/GC/test_gc_generational.pl remembered_set): a minor GC that cannot promote
upfix_rem_loop(0, _) :- !.
upfix_rem_loop(N, K) :-
    nb_linkarg(1, K, f(N)),
    nb_linkarg(2, K, g(N)),
    upfix_sink(x(a(N),b(N),c(N),d(N),e(N),f(N),g(N),h(N), i(N),j(N),k(N),l(N),m(N),n(N),o(N),p(N))),
    M is N-1,
    upfix_rem_loop(M, K).
upfix_sink(_).
row(remembered_set) :-
    Keep = pair(a,b),
    garbage_collect,
    trim_stacks,
    upfix_rem_loop(80 000, Keep),
    Keep == pair(f(1),g(1)),
    statistics(local, Local),
    Local < 1 000 000.

% SYNC: 11.1.3 52ebb1ec2 (tests/tabling/test_wfs.pl wfs_moded): non-ground undefined answers of moded tables
:- table upfix_ma/2, upfix_mm(_,min), upfix_mq/1.
upfix_ma(X,Y) :- member(X-Y, [1-3,f(_)-4]), undefined.
upfix_mm(X,Y) :- upfix_ma(X,Y).
upfix_mq(X)   :- upfix_mm(X,_).
row(wfs_moded) :-
    findall(X-B, ( call_delays(upfix_mq(X), D), (D == true -> B = true ; B = false) ), Xs0),
    sort(Xs0, Xs),
    Xs =@= [1-false,f(_)-false].

% the residual programs of such answers name the answer with its moded argument (S13UPFIX2-M5; answers of swipl 11.1.3)
upfix_residuals(Goal, Expected) :-
    findall(P, call_residual_program(Goal, P), Ps),
    length(Expected, N), length(Ps, N),
    forall(member(E, Expected), ( member(P, Ps), P =@= E )).
row(wfs_moded_residual) :-
    abolish_all_tables,
    upfix_residuals(upfix_mq(_),
        [ [(upfix_mq(1):-upfix_mm(1,3)), (upfix_mm(1,3):-upfix_ma(1,3)), (upfix_ma(1,3):-undefined)],
          [(upfix_mq(f(A)):-upfix_mm(f(A),4)), (upfix_mm(f(A),4):-upfix_ma(f(A),4)), (upfix_ma(f(A),4):-undefined)]
        ]).
% SYNC: 11.1.3 419e3c077 (tests/tabling/test_wfs.pl wfs_discard): the condition of an undefined answer
:- table upfix_dp/1, upfix_dq/1, upfix_dz/0, upfix_dr/0, upfix_ds/0.
upfix_dr :- tnot(upfix_ds).
upfix_ds :- tnot(upfix_dr).
upfix_dp(X) :- upfix_dq(X), upfix_dr.
upfix_dq(X) :- member(X,[1,2,3]), tnot(upfix_dz).
upfix_dz :- upfix_dp(X), X == 9.
row(wfs_discard) :-
    abolish_all_tables,
    forall(upfix_dp(_), true),
    forall(between(1, 10, _), forall(upfix_dq(_), true)),
    findall(X-Condition,
            ( call_residual_program(upfix_dp(X), Program), memberchk((upfix_dp(X):-Condition), Program) ),
            Pairs0),
    sort(Pairs0, Pairs),
    abolish_all_tables,
    Pairs == [1-upfix_dr,2-upfix_dr,3-upfix_dr].

% a condition of which a non-ground part turned out to be true: the other non-ground part, which stands before or after it, keeps its
% variables (S13UPFIX2-M6; the answers of swipl 11.1.0 and 11.1.3: 11.1.0 looks at the answer itself, which may be gone by then).
% upfix_nf/1 and upfix_of/1 call the open table itself: the part is decided only when the component completes.
:- table upfix_na/1, upfix_nc/0, upfix_nd/0, upfix_nf/1, upfix_nv/2, upfix_nw/1, upfix_oa/1, upfix_of/1, upfix_ov/2.
upfix_nc :- tnot(upfix_nd).
upfix_nd :- tnot(upfix_nc).
upfix_na(X) :- member(X, [h(_),k(_)]), tnot(upfix_nf(X)).
upfix_nf(_) :- upfix_nv(_,_), fail.
upfix_nv(X,Y) :- upfix_nw(Y), upfix_na(X), upfix_nc.
upfix_oa(X) :- member(X, [h(_),k(_)]), tnot(upfix_of(X)).
upfix_of(_) :- upfix_ov(_,_), fail.
upfix_ov(X,Y) :- upfix_oa(X), upfix_nw(Y), upfix_nc.
upfix_nw(l(_)) :- upfix_nc.
row(wfs_deleted_nonground) :-
    abolish_all_tables,
    upfix_residuals(upfix_nv(_,_),
        [ [(upfix_nv(h(_),l(A)):-upfix_nc,upfix_nw(l(A))), (upfix_nc:-tnot(upfix_nd)), (upfix_nd:-tnot(upfix_nc)), (upfix_nw(l(A)):-upfix_nc)],
          [(upfix_nv(k(_),l(B)):-upfix_nc,upfix_nw(l(B))), (upfix_nc:-tnot(upfix_nd)), (upfix_nd:-tnot(upfix_nc)), (upfix_nw(l(B)):-upfix_nc)]
        ]),
    upfix_residuals(upfix_ov(_,_),
        [ [(upfix_ov(h(_),l(A)):-upfix_nc,upfix_nw(l(A))), (upfix_nc:-tnot(upfix_nd)), (upfix_nd:-tnot(upfix_nc)), (upfix_nw(l(A)):-upfix_nc)],
          [(upfix_ov(k(_),l(B)):-upfix_nc,upfix_nw(l(B))), (upfix_nc:-tnot(upfix_nd)), (upfix_nd:-tnot(upfix_nc)), (upfix_nw(l(B)):-upfix_nc)]
        ]),
    abolish_all_tables.
% SYNC: 11.1.3 c6ac05cc7 (tests/thread): at_exit goals of a detached thread see its exception
upfix_detached_status(Goal, Status) :-
    thread_self(Me),
    thread_create(Goal, _, [detached(true), at_exit(upfix_send_status(Me))]),
    thread_get_message(Me, exit_status(Status), [timeout(10)]).
upfix_send_status(To) :-
    thread_self(Me),
    thread_property(Me, status(Status)),
    thread_send_message(To, exit_status(Status)).
:- multifile user:message_hook/3.
user:message_hook(abnormal_thread_completion(_, exception(upfix_stopit)), warning, _).
row(detached_exit_status) :- upfix_detached_status(thread_exit(done), S), S == exited(done).
row(detached_exception_status) :- upfix_detached_status(throw(upfix_stopit), S), S == exception(upfix_stopit).

% SYNC: 11.1.3 72d3b05e8 (retry_after_exception): an exception while autoloading does not make the predicate undefined
:- dynamic upfix_throw_next/0.
:- multifile user:exception/3.
user:exception(undefined_predicate, upfix_tlu:sum_list/2, _) :-
    retract(upfix_throw_next),
    throw(upfix_autoload_error).
row(retry_after_autoload_exception) :-
    set_module(upfix_tlu:base(system)),
    assertz(upfix_tlu:(upfix_tlu_sum(S) :- sum_list([1,2], S))),
    assertz(upfix_throw_next),
    catch(upfix_tlu:upfix_tlu_sum(_), E, true),
    E == upfix_autoload_error,
    upfix_tlu:upfix_tlu_sum(X),
    X == 3.

% SYNC: 11.1.3 fe3dcb15f (tests/core/test_det fail_idx, fail_idx_warning): no clause matches through indexing
:- det(upfix_idx/1).
upfix_idx(a).
upfix_idx(c).
row(det_fail_idx) :-
    catch((upfix_idx(b), E = none), E, true),
    subsumes_term(error(determinism_error(upfix_idx/1,det,fail,property),_), E).
upfix_count_det(Goal, Count) :-
    current_prolog_flag(determinism_error, Old),
    flag(upfix_det_warnings, _, 0),
    setup_call_cleanup(
        ( set_prolog_flag(determinism_error, warning),
          asserta((user:message_hook(error(determinism_error(_,_,_,_),_), warning, _) :-
                       flag(upfix_det_warnings, C, C+1)), Ref) ),
        ignore(Goal),
        ( erase(Ref), set_prolog_flag(determinism_error, Old) )),
    flag(upfix_det_warnings, Count, Count).
row(det_fail_idx_warning) :- upfix_count_det(\+ upfix_idx(b), Count), Count == 1.
% SYNC: 11.1.3 a4af178d8 (tests/db/test_jit jit_mixed): deep indexes also if the clauses of a functor are not adjacent
:- dynamic upfix_mixed/2.
upfix_fill_mixed :-
    retractall(upfix_mixed(_,_)),
    forall(between(1, 100, I),
           ( assertz(upfix_mixed(a(I), I)),
             assertz(upfix_mixed(b(I), I)) )).
row(jit_mixed_deep) :-
    upfix_fill_mixed,
    call_cleanup(upfix_mixed(b(50), X), Det = true),
    predicate_property(upfix_mixed(_,_), indexed(Indexes)),
    findall(P, ( member(I, Indexes), get_dict(position, I, P) ), Pos),
    Det-X-Pos == true-50-[[],[1]].
% SYNC: 11.1.3 8a75842ec (tests/debug/test_clause_position tail_call_pc, last_call_pc): the return address of a last call
upfix_tail(X, [H|T], [H|R]) :- X > H, upfix_tail(X, T, R).
upfix_last(X, Y) :- X > Y, upfix_other(Y, a).
upfix_other(_, _).
upfix_lco_pc(Ref, PC0, PC) :-
    '$fetch_vm'(Ref, PC0, PC1, Instr),
    (   upfix_lco(Instr) -> PC = PC1 ; upfix_lco_pc(Ref, PC1, PC) ).
upfix_lco(i_tcall).
upfix_lco(i_lcall(_)).
upfix_lco_position(Head, P) :-
    clause(Head, _, Ref),
    upfix_lco_pc(Ref, 0, PC),
    '$clause_term_position'(Ref, PC, P).
row(tail_call_pc) :- upfix_lco_position(upfix_tail(_,_,_), P), P == [2,2].
row(last_call_pc) :- upfix_lco_position(upfix_last(_,_), P), P == [2,2].
% SYNC: 11.1.3 c7d9ef55e (tests/tabling/test_leader_interrupt variant, moded, subsumptive): an exception before the leader runs
:- table upfix_lp/1.
upfix_lp(X) :- between(1, 3, X).
:- table upfix_m(_, max).
upfix_m(a, X) :- between(1, 3, X).
:- table upfix_s/1 as subsumptive.
upfix_s(X) :- between(1, 3, X).
upfix_broken(G, Limits) :-
    abolish_all_tables,
    findall(G, G, Expected),
    findall(N,
            ( between(1, 100, N),
              abolish_all_tables,
              catch(call_with_inference_limit(findall(G, G, _), N, _), _, true),
              \+ catch(findall(G, G, Expected), _, fail)
            ), Limits).
row(leader_interrupt_variant) :- upfix_broken(upfix_lp(_), L), L == [].
row(leader_interrupt_moded) :- upfix_broken(upfix_m(a, _), L), L == [].
row(leader_interrupt_subsumptive) :- upfix_broken(upfix_s(_), L), L == [].
% SYNC: 11.1.3 6611f99f2 (tests/tabling/test_tabling_c_stack.pl): the walkers of a deep answer trie and the merge of
% many components use a stack of their own.  Upstream runs them in a thread with a small C stack; these run as they
% are, and 11.1.0 (main thread) and 11.1.3 both succeed in all five.  A walker recurses only where the trie branches:
% deep_trie_list (one long list as key, a chain of 200,000 nodes) has no choice, the other rows branch at each level.
upfix_nested(0, z) :- !.
upfix_nested(N, s(T)) :- N1 is N-1, upfix_nested(N1, T).
:- table (upfix_up/2, upfix_down/2) as private.
upfix_up(N, X) :- between(1, N, I), upfix_nested(I, X).
upfix_down(N, X) :- between(1, N, J), I is N-J, upfix_nested(I, X).
upfix_answers(Goal, Count) :-
    aggregate_all(count, Goal, _),
    aggregate_all(count, Goal, Count),
    abolish_private_tables.
row(deep_trie_list) :-
    numlist(1, 100000, L),
    trie_new(Trie),
    trie_insert(Trie, L),
    findall(K, trie_gen(Trie, K), [K1]), K1 == L,
    findall(K, trie_gen_compiled(Trie, K), [K2]), K2 == L,
    trie_property(Trie, value_count(C)), C == 1,
    trie_destroy(Trie).
row(deep_trie_up) :- upfix_answers(upfix_up(8000, _), C), C == 8000.
row(deep_trie_down) :- upfix_answers(upfix_down(8000, _), C), C == 8000.
row(deep_trie_destroy) :-
    trie_new(Trie),
    forall(( between(1, 8000, I), upfix_nested(I, X) ), trie_insert(Trie, X)),
    trie_destroy(Trie).
:- table upfix_win/2 as private.
upfix_win(N, I) :- upfix_move(N, I, J), tnot(upfix_win(N, J)).
upfix_move(N, I, J) :- ( I < N -> J is I+1 ; J = 0 ).
row(merge_many_components) :-
    call_delays(upfix_win(10000, 0), Delays),
    Delays \== true,
    abolish_private_tables.
% SYNC: 11.1.3 65cb6c403 (tests/tabling/test_wfs.pl wfs_order): the truth of a goal does not depend on the goals called
% before it.
:- table upfix_ow/1, upfix_om/1, upfix_on/1.
upfix_mv(5,4).
upfix_mv(4,4).
upfix_mv(1,5).
upfix_mv(5,2).
upfix_mv(1,3).
upfix_mv(5,1).
upfix_ow(X) :- upfix_mv(X,Y), tnot(upfix_ow(Y)).
upfix_om(X) :- upfix_mv(X,Y), upfix_on(Y), tnot(upfix_om(Y)).
upfix_om(X) :- upfix_mv(X,Y), tnot(upfix_on(Y)).
upfix_on(X) :- upfix_mv(X,Y), upfix_om(Y), tnot(upfix_ow(X)).
upfix_on(X) :- upfix_on(X).
upfix_on(X) :- upfix_mv(X,Y), tnot(upfix_om(Y)), upfix_on(Y).
upfix_decided(First) :-
    abolish_all_tables,
    forall(First, true),
    findall(D, call_delays(upfix_on(1), D), Delays),
    abolish_all_tables,
    Delays == [].
row(decided_delay_none) :- upfix_decided(true).
row(decided_delay_om5) :- upfix_decided(upfix_om(5)).
row(decided_delay_om1) :- upfix_decided(upfix_om(1)).
row(decided_delay_om) :- upfix_decided(upfix_om(_)).
row(decided_delay_on) :- upfix_decided(upfix_on(_)).
% SYNC: 11.1.3 47959a7dc (tests/GC/test_local_blobs.pl promoted_reused, without the thread: the engine itself asserts, so
% promotes, its blobs): the atom array does not grow with each batch.
upfix_batch :-
    length(L, 1000), maplist('$local_test_blob', L), assertz(upfix_held(L)), retractall(upfix_held(_)),
    garbage_collect_clauses, garbage_collect_atoms.
upfix_batches(N) :- forall(between(1, N, _), upfix_batch).
:- dynamic upfix_held/1.
row(promoted_reused) :-
    set_prolog_gc_thread(false), upfix_batches(10), '$local_atoms'(highest, H0), upfix_batches(40),
    '$local_atoms'(highest, H1), '$local_atoms'(chunks, C), C < 100, H1-H0 < 10000.
% the same with the thread, as upstream has it: the thread that makes the blobs collects nothing itself, so only the count of its promoted
% atoms makes it drop their slots (S13UPFIX4-M5; above, the sweep of the engine's own collection drops them).
upfix_get_batches(Id, N) :-
    forall(between(1, N, _),
           ( thread_send_message(Id, batch),
             thread_get_message(batch(_)),
             garbage_collect_atoms
           )).
upfix_produce_batches(To) :-
    thread_get_message(Request),
    (   Request == stop
    ->  '$local_atoms'(chunks, Chunks),
        thread_send_message(To, chunks(Chunks))
    ;   length(L, 1_000),
        maplist('$local_test_blob', L),
        thread_send_message(To, batch(L)),
        upfix_produce_batches(To)
    ).
row(promoted_reused_thread) :-
    set_prolog_gc_thread(false), thread_self(Me),
    thread_create(upfix_produce_batches(Me), Id),
    upfix_get_batches(Id, 10), '$local_atoms'(highest, H0),
    upfix_get_batches(Id, 40), '$local_atoms'(highest, H1),
    thread_send_message(Id, stop), thread_get_message(chunks(Chunks)), thread_join(Id),
    Grown is H1-H0, Chunks < 100, Grown < 10_000.
% SYNC: 11.1.1 e7f9759b3 (tests/tabling/test_wfs_model.pl): an answer removed by simplification is neither pruned nor
% propagated as false while its component is evaluated.  w(X): X has a move to a position that loses.
:- dynamic upfix_e/2 as incremental.
:- table upfix_w/1 as incremental.
upfix_w(X) :- upfix_e(X,Y), tnot(upfix_w(Y)).
upfix_edges(Edges) :-
    abolish_all_tables,
    retractall(upfix_e(_,_)),
    forall(member(X-Y, Edges), assertz(upfix_e(X,Y))).
upfix_truth(Answers) :-
    findall(X-T, ( call_delays(upfix_w(X), D), ( D == true -> T = t ; T = u ) ), A0),
    msort(A0, Answers).
row(removed_answer_pruned) :-
    upfix_edges([n5-n8, n7-n9, n4-n2, n9-n5, n2-n7, n2-n0, n2-n3, n8-n9, n0-n6, n6-n2]),
    upfix_truth(Ws),
    Ws == [n0-t, n2-t, n5-u, n7-u, n8-u, n9-u].
row(removed_answer_premature_false) :-
    upfix_edges([n8-n2, n4-n8, n8-n5, n0-n1, n6-n0, n5-n6, n1-n4, n2-n2, n8-n7, n4-n5]),
    upfix_truth(Ws),
    Ws == [n0-u, n1-u, n2-u, n4-u, n5-u, n6-u, n8-t].
% SYNC: 11.1.1 15ac02539 74a460b04 1db5fecf5 (tests/tabling/test_wfs_model.pl): d(X,[Y]): X has a move to Y, and Y is
% not r; r(X): X has some d; sd/2 and sr/1 are the same with subsumptive tabling.  upfix_w/1 is upstream's w/1.
:- table (upfix_r/1, upfix_d/2) as incremental.
:- table (upfix_sd/2, upfix_sr/1) as (subsumptive, incremental).
upfix_d(X, [Y]) :- upfix_e(X,Y), tnot(upfix_r(Y)).
upfix_r(X) :- upfix_d(X, _).
upfix_sd(X, [Y]) :- upfix_e(X,Y), tnot(upfix_sr(Y)).
upfix_sr(X) :- upfix_sd(X, _).
upfix_model(Goal, Template, Answers) :-
    findall(Template-T, ( call_delays(Goal, D), ( D == true -> T = t ; T = u ) ), A0),
    msort(A0, Answers).
upfix_change(Del, Add) :-
    forall(member(X-Y, Del), retract(upfix_e(X,Y))),
    forall(member(X-Y, Add), assertz(upfix_e(X,Y))).
upfix_eval(Goal) :- forall(call_delays(Goal, _), true).
row(negation_of_true) :-
    upfix_edges([n3-n8, n8-n3, n3-n6, n3-n4, n4-n4]),
    upfix_model(upfix_d(X, [Y]), X-Y, Ds),
    Ds == [(n3-n4)-u, (n3-n6)-t, (n3-n8)-t, (n4-n4)-u].
% four small programs of the same kind, found 1 January 2027 among random graphs: swipl 11.1.0, without the repair, leaves an answer
% undefined that is true; the answers are those of the well-founded model by the alternating fixpoint, and of swipl 11.1.3.
upfix_true_later([n3-n4, n2-n4, n4-n3, n4-n0, n4-n1, n1-n1, n2-n1],
    [(n1-n1)-u, (n2-n1)-u, (n4-n0)-t, (n4-n1)-u, (n4-n3)-t]).
upfix_true_later([n2-n3, n5-n1, n5-n3, n4-n5, n0-n2, n5-n4, n0-n0, n5-n0],
    [(n0-n0)-u, (n2-n3)-t, (n5-n0)-u, (n5-n1)-t, (n5-n3)-t, (n5-n4)-t]).
upfix_true_later([n0-n4, n3-n0, n1-n3, n5-n2, n6-n6, n0-n1, n0-n2, n2-n5, n1-n4],
    [(n0-n2)-u, (n0-n4)-t, (n1-n3)-t, (n1-n4)-t, (n2-n5)-u, (n5-n2)-u, (n6-n6)-u]).
upfix_true_later([n5-n3, n0-n5, n3-n3, n1-n1, n3-n0, n4-n5, n5-n5, n5-n2, n0-n4, n5-n1],
    [(n0-n4)-t, (n1-n1)-u, (n3-n3)-u, (n5-n1)-u, (n5-n2)-t, (n5-n3)-u]).
row(true_later) :-
    forall(upfix_true_later(Es, D0),
           ( upfix_edges(Es), upfix_model(upfix_d(X, [Y]), X-Y, D), D == D0 )).
% a negated goal with two answers, of which one step makes one true and removes the other (S13N14WFS-1): the removal must see that the
% goal has an answer. swipl 11.1.0 says that upfix_hlead is true, 11.1.3 that it is false, as the well-founded model has it.
:- table upfix_hlead/0, upfix_hd/0, upfix_hc/0, upfix_ha/0, upfix_hp/1, upfix_hr/1, upfix_hz1/0, upfix_hz2/0.
upfix_hlead :- upfix_hz1.
upfix_hlead :- upfix_hz2.
upfix_hd :- upfix_hlead, fail.
upfix_hc :- tnot(upfix_hd).
upfix_ha :- tnot(upfix_hc).
upfix_hp(1) :- tnot(upfix_ha).
upfix_hp(2) :- upfix_ha.
upfix_hr(1) :- upfix_ha.
upfix_hr(2) :- tnot(upfix_ha).
upfix_hz1 :- tnot(upfix_hp(_)).
upfix_hz2 :- tnot(upfix_hr(_)).
row(true_beside_removed) :-
    abolish_all_tables,
    upfix_eval(upfix_hlead),
    findall(G-T, ( member(G, [upfix_hlead, upfix_hz1, upfix_hz2, upfix_ha, upfix_hc, upfix_hd, upfix_hp(_), upfix_hr(_)]),
                   call_delays(G, D), ( D == true -> T = t ; T = u ) ), Ts),
    Ts == [upfix_hc-t, upfix_hp(1)-t, upfix_hr(2)-t].
row(residual_instance) :-
    upfix_edges([n1-n8, n8-n1]),
    upfix_eval(upfix_r(_)),
    upfix_change([n1-n8, n8-n1], [n1-n3, n1-n6, n4-n6, n6-n8, n7-n4, n8-n9, n9-n1, n9-n7]),
    upfix_model(upfix_d(X, [Y]), X-Y, Ds),
    Ds == [(n1-n3)-t, (n1-n6)-u, (n4-n6)-u, (n6-n8)-u, (n7-n4)-u, (n8-n9)-u, (n9-n7)-u].
upfix_residual_edges([n5-n1, n4-n6, n4-n7, n8-n4, n9-n5, n7-n8, n4-n5, n1-n9, n1-n4]).
upfix_residual([(n1-n9)-u, (n4-n5)-u, (n4-n6)-t, (n5-n1)-u, (n7-n8)-t, (n9-n5)-u]).
row(residual_table) :-
    upfix_residual_edges(Es), upfix_edges(Es),
    upfix_eval(upfix_d(n5, [_])),
    upfix_model(upfix_d(X, [Y]), X-Y, Ds),
    upfix_residual(Ds).
row(residual_table_subsumptive) :-
    upfix_residual_edges(Es), upfix_edges(Es),
    upfix_eval(upfix_sd(n5, [_])),
    upfix_model(upfix_sd(X, [Y]), X-Y, Ds),
    upfix_residual(Ds).
row(stale_table) :-
    upfix_edges([n6-n6]),
    upfix_eval(upfix_d(_, [_])),
    upfix_change([n6-n6], [n1-n2, n1-n3, n2-n2]),
    upfix_eval(upfix_d(n1, [_])),
    upfix_change([n1-n2, n2-n2], [n0-n1, n1-n4, n2-n0, n2-n6, n3-n3, n4-n2, n4-n4]),
    upfix_model(upfix_d(X, [Y]), X-Y, Ds),
    Ds == [(n0-n1)-u, (n1-n3)-u, (n1-n4)-u, (n2-n0)-u, (n2-n6)-t, (n3-n3)-u, (n4-n4)-u].
row(removed_answer_no_negation_in_component) :-
    upfix_edges([n4-n6, n7-n4, n10-n2, n2-n7, n4-n2, n4-n5, n6-n6]),
    upfix_truth(Ws),
    Ws == [n2-t, n4-t, n6-u].
% SYNC: 11.1.1 74a460b04: '$tbl_answer_ac'/3 names the answer table of each literal of a condition.
:- table upfix_ac_a/0, upfix_ac_b/1, upfix_ac_c/0.
upfix_ac_a :- upfix_ac_b(_), tnot(upfix_ac_c).
upfix_ac_b(x) :- tnot(upfix_ac_b(x)).
upfix_ac_b(x) :- tnot(upfix_ac_c).
upfix_ac_c :- tnot(upfix_ac_c).
row(tbl_answer_ac_literals) :-
    forall(call_delays(upfix_ac_a, _), true),
    current_table(upfix_ac_a, T), current_table(upfix_ac_c, C),
    current_table(upfix_ac_b(V), B), var(V), !,
    findall(Cond, '$tbl_answer_ac'(T, _, Cond), L),
    L == [('$tbl_tnot'(C),'$tbl_dl'(B, ret(x)))].
% The carried library hunks (S13UPFIX).  Not here: 2b38347e4 (library(rwlocks)) and 395b8e509 (shared tables) need
% threads.
% SYNC: 11.1.3 e2f43b88c (tests/library/test_persistency.pl persistency_reload)
:- use_module(library(persistency)).
:- persistent upfix_fact(name:atom, value:integer).
upfix_bytes(File, Text) :- setup_call_cleanup(open(File, write, Out), format(Out, "~s", [Text]), close(Out)).
upfix_reload(Header) :-
    tmp_file_stream(text, File, S0), close(S0),
    string_concat(Header, "assert(upfix_fact(a,1)).\n", C1),
    string_concat(C1, "assert(upfix_fact(b,2)).\n", C2),
    upfix_bytes(File, C1), db_attach(File, []), time_file(File, T0),
    upfix_bytes(File, C2), T is T0+10, set_time_file(File, _, [modified(T)]),
    db_sync(reload),
    findall(N-V, upfix_fact(N, V), Loaded),
    findall(S, stream_property(S, file_name(File)), Streams),
    forall(member(S, Streams), close(S)),
    db_detach, delete_file(File),
    Loaded-Streams == [a-1,b-2]-[].
row(persistency_reload_close) :- upfix_reload("").
row(persistency_reload_close_created) :- upfix_reload("created(1.0).\n").
% SYNC: 11.1.3 4c14792c8 (library/prolog_source.pl)
row(quasi_quotation_syntaxes) :-
    use_module(library(prolog_source)),
    findall(S-L, ( member(S, [string,json,graphql]), prolog:quasi_quotation_syntax(S, L) ), Ls),
    Ls == [string-library(strings), json-library(json), graphql-library(http/graphql)].
% SYNC: 11.1.3 e030cd99c (library/prolog_colour.pl meta_args/3)
row(colour_meta_args) :-
    use_module(library(prolog_colour)),
    prolog_colour:meta_args(prolog_listen(reachable/2, reachable_event), _, V),
    V = prolog_listen(_, 2).
% SYNC: 11.1.3 cea6fac62 (library/prolog_xref.pl CHR propagation rules)
row(xref_chr_propagation) :-
    use_module(library(prolog_xref)),
    tmp_file_stream(text, File, S),
    format(S, ":- use_module(library(chr)).~n:- chr_constraint a/1, b/1.~na(X) ==> upfix_c(X) | b(X).~n", []),
    close(S), xref_source(File),
    findall(G, ( xref_called(File, G, _), functor(G, upfix_c, 1) ), Gs),
    delete_file(File), Gs \== [].
% SYNC: 11.1.3 5e1598561 (boot/autoload.pl index_term/5, library/prolog_xref.pl; library/INDEX.pl has its reexport:true line)
row(xref_public_list_reexport) :-
    use_module(library(prolog_xref)),
    xref_public_list(library(pio), _, [exports(E)]),
    memberchk(phrase_from_file/2, E), memberchk(stream_to_lazy_list/2, E).
% SYNC: upstream 4dec0b97f, after 11.1.3 (tests/library/test_listing.pl listing_source)
:- use_module(library(listing)).
:- dynamic upfix_lfact/1.
:- table upfix_moded(_,min).
upfix_moded(1, 2).
upfix_listed(Spec, Options, Lines) :-
    with_output_to(string(String), listing(Spec, Options)),
    split_string(String, "\n", " ", Lines0),
    exclude(==(""), Lines0, Lines).
row(listing_decompiled_clause) :-
    retractall(upfix_lfact(_)), assertz(upfix_lfact(1), Ref),
    upfix_listed(Ref, [source(true)], L), retractall(upfix_lfact(_)),
    L == ["% From database (decompiled)", "upfix_lfact(1)."].
row(listing_decompiled_once) :-
    retractall(upfix_lfact(_)), assertz(upfix_lfact(1)), assertz(upfix_lfact(2)),
    upfix_listed(upfix_lfact/1, [source(true)], L), retractall(upfix_lfact(_)),
    L == [":- dynamic upfix_lfact/1.", "% From database (decompiled)", "upfix_lfact(1).", "upfix_lfact(2)."].
row(listing_answer_subsumption) :-
    upfix_listed(upfix_moded/2, [], L),
    L == ["% tabled using answer subsumption", "upfix_moded(1, 2)."].
