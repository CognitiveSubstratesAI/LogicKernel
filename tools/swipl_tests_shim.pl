% ORIGINAL: no swipl-devel counterpart. A plunit STAND-IN for the swipl-devel test files run under WAY (C) of
% R2 acceptance item (c) (evidence/R2/upstream_tests_inventory.md section 3): it does NOT use packages/plunit
% (that file does not load in the kernel: det/1). Written from the documented meaning of plunit's options; it
% uses only what swipl 10.1.20 and the kernel both offer (no det/1, no engine-specific builtin), so the SAME
% file runs under swipl (the oracle column) and under the kernel and the two outputs compare line by line.
%
% Loaded by tools/swipl_tests_shim_harness.pl. Prints ONE line per test:
%     TEST <unit>:<name>#<ordinal> passed|failed|blocked|skipped|fixme <first reason>
% and, per run_tests call, `SUMMARY passed N failed M blocked B skipped S fixme F`. The ordinal is the position of
% the test in its unit (a name is not unique: test(group, ...) appears many times); a forall test appends [K].
%
% Supported: begin_tests/1,2 (unit options setup, cleanup, condition, blocked, sto, occurs_check, timeout),
% end_tests/1; test(Name) :- B, test(Name, Options) :- B with Options: true, true(C), Var==Val (and =, =@=, =:=),
% fail, error(E), error(E,C), exception(E), throws(E), all(V==L), set(V==L), nondet, blocked(R), condition(G),
% setup(G), cleanup(G), forall(G), fixme(R), timeout(T) and sto(_) (accepted, not enforced).
% run_tests/0, run_tests/1 (all | Unit | Unit:Test | list), run_tests/2 (option summary(S): then it never fails).

:- module(plunit,
          [ begin_tests/1, begin_tests/2, end_tests/1,
            run_tests/0, run_tests/1, run_tests/2,
            lk_run_unrun/0, lk_totals/6
          ]).

:- dynamic lk_unit/3, lk_loading/4, lk_ord/2, lk_ran/1, lk_count/2, lk_total/2, lk_fa/1.
:- multifile user:term_expansion/2.
:- dynamic user:term_expansion/2.

begin_tests(Unit) :-
    begin_tests(Unit, []).
begin_tests(Unit, Options) :-
    atom_concat(plunit_, Unit, UMod),
    '$set_source_module'(Ctx, Ctx),
    (   source_location(File, Line) -> true ; File = user, Line = 0 ),
    retractall(lk_unit(Unit, _, _)),
    assertz(lk_unit(Unit, UMod, Options)),
    retractall(lk_ord(Unit, _)),
    assertz(lk_ord(Unit, 0)),
    '$set_source_module'(Old, UMod),
    '$declare_module'(UMod, test, Ctx, File, Line, false),
    discontiguous(UMod:'unit test'/5),
    discontiguous(UMod:'unit body'/2),
    asserta(lk_loading(Unit, UMod, Old, File)).

end_tests(Unit) :-
    lk_loading(Unit, _, Old, _),
    !,
    once(retract(lk_loading(Unit, _, _, _))),
    '$set_source_module'(_, Old).
end_tests(Unit) :-
    throw(error(context_error(plunit_close(Unit, -)), _)).

user:term_expansion(Term, Expanded) :-
    lk_loading(Unit, UMod, _, File),
    source_location(File, _),
    plunit:lk_expand(Term, Unit, UMod, Expanded).

lk_expand((:- end_tests(_)), _, _, _) :- !, fail.
lk_expand(end_of_file, Unit, _, _) :- !, end_tests(Unit), fail.
lk_expand((test(Name) :- Body), Unit, UMod, Cl) :- !, lk_test(Name, [], Body, Unit, UMod, Cl).
lk_expand((test(Name, Opts) :- Body), Unit, UMod, Cl) :- !, lk_test(Name, Opts, Body, Unit, UMod, Cl).
lk_expand(test(Name), _, _, _) :- !, throw(error(existence_error(body, test(Name)), _)).
lk_expand(test(Name, _), _, _, _) :- !, throw(error(existence_error(body, test(Name)), _)).

lk_test(Name, Opts0, Body, Unit, UMod, ['unit test'(Ord, Name, Line, Opts, UMod:'unit body'(Ord, Vars)),
                                        ('unit body'(Ord, Vars) :- !, Body)]) :-
    retract(lk_ord(Unit, N0)),
    Ord is N0+1,
    assertz(lk_ord(Unit, Ord)),
    (   source_location(_, Line) -> true ; Line = 0 ),
    (   is_list(Opts0) -> L0 = Opts0 ; L0 = [Opts0] ),
    lk_norm_opts(L0, L1),
    lk_join_true(L1, Opts),
    term_variables(Opts, OV0), sort(OV0, OV),
    term_variables(Body, BV0), sort(BV0, BV),
    lk_inter(OV, BV, VL),
    Vars =.. [vars|VL].

lk_inter([], _, []).
lk_inter([V|T], Bs, R) :-
    (   lk_memq(V, Bs) -> R = [V|R1] ; R = R1 ),
    lk_inter(T, Bs, R1).
lk_memq(V, [H|T]) :- ( V == H -> true ; lk_memq(V, T) ).

lk_norm_opts([], []).
lk_norm_opts([O0|T0], [O|T]) :-
    (   var(O0) -> throw(error(instantiation_error, _)) ; true ),
    lk_norm_opt(O0, O),
    lk_norm_opts(T0, T).
lk_norm_opt(X == Y, true(X == Y)) :- !.
lk_norm_opt(X = Y, true(X = Y)) :- !.
lk_norm_opt(X =@= Y, true(X =@= Y)) :- !.
lk_norm_opt(X =:= Y, true(X =:= Y)) :- !.
lk_norm_opt(error(X), throws(error(X, _))) :- !.
lk_norm_opt(error(F, C), throws(error(F, C))) :- !.
lk_norm_opt(exception(X), throws(X)) :- !.
lk_norm_opt(true, true(true)) :- !.
lk_norm_opt(O, O).

% every true(C) becomes one true([C...]); a test with no mode option expects success.
lk_join_true(Opts0, Opts) :-
    lk_split_true(Opts0, Cs, Rest),
    (   Cs == [] -> Opts1 = Rest ; Opts1 = [true(Cs)|Rest] ),
    (   lk_has_mode(Opts1) -> Opts = Opts1 ; Opts = [true([true])|Opts1] ).
lk_split_true([], [], []).
lk_split_true([true(C)|T], Cs, R) :- !,
    ( is_list(C) -> Cl = C ; Cl = [C] ),
    lk_split_true(T, Cs1, R),
    lk_append(Cl, Cs1, Cs).
lk_split_true([O|T], Cs, [O|R]) :- lk_split_true(T, Cs, R).
lk_append([], L, L).
lk_append([H|T], L, [H|R]) :- lk_append(T, L, R).
lk_has_mode(Opts) :-
    member(O, Opts),
    lk_mode(O),
    !.
lk_mode(true(_)).
lk_mode(fail).
lk_mode(throws(_)).
lk_mode(all(_)).
lk_mode(set(_)).

		 /*******************************
		 *            RUNNING           *
		 *******************************/

run_tests :-
    run_tests(all).
run_tests(Spec) :-
    run_tests(Spec, []).
run_tests(Spec, Options) :-
    retractall(lk_count(_, _)),
    lk_plan(Spec, Plan),
    forall(member(Unit-Sel, Plan), lk_run_unit(Unit, Sel)),
    lk_n(passed, P), lk_n(failed, F), lk_n(blocked, B), lk_n(skipped, S), lk_n(fixme, X),
    format('~NSUMMARY passed ~d failed ~d blocked ~d skipped ~d fixme ~d~n', [P, F, B, S, X]),
    flush_output(user_output),
    (   memberchk(summary(Sum), Options)
    ->  Sum = summary(P, F, B, S, X)
    ;   F =:= 0
    ).

lk_n(Status, N) :- ( lk_count(Status, N0) -> N = N0 ; N = 0 ).

% Plan: a list of Unit-Selection, Selection `all` or a list of test names.
lk_plan(all, Plan) :- !, findall(U-all, lk_unit(U, _, _), Plan).
lk_plan(Specs, Plan) :- is_list(Specs), !, lk_plan_list(Specs, Plan).
lk_plan(Spec, Plan) :- lk_plan_list([Spec], Plan).
lk_plan_list([], []).
lk_plan_list([S|T], [U-Sel|R]) :-
    (   S = U0:Tests -> Sel = Tests, U = U0 ; U = S, Sel = all ),
    (   lk_unit(U, _, _) -> true ; throw(error(existence_error(unit_test, U), _)) ),
    lk_plan_list(T, R).

lk_run_unit(Unit, Sel) :-
    lk_unit(Unit, UMod, UOpts),
    assertz(lk_ran(Unit)),
    findall(Ord, UMod:'unit test'(Ord, _, _, _, _), Ords),
    (   memberchk(blocked(R), UOpts)
    ->  forall(( member(Ord, Ords), lk_wanted(Sel, UMod, Ord, Name) ),
               lk_report(Unit, Name, Ord, blocked, R))
    ;   \+ lk_unit_condition(UMod, UOpts)
    ->  forall(( member(Ord, Ords), lk_wanted(Sel, UMod, Ord, Name) ),
               lk_report(Unit, Name, Ord, skipped, 'unit condition failed'))
    ;   lk_hook(UMod, UOpts, setup, SetupR), SetupR \== true
    ->  lk_text(SetupR, Txt),
        forall(( member(Ord, Ords), lk_wanted(Sel, UMod, Ord, Name) ),
               lk_report(Unit, Name, Ord, skipped, setup_failed(Txt)))
    ;   forall(( member(Ord, Ords), lk_wanted(Sel, UMod, Ord, _) ),
               lk_run_test(Unit, UMod, Ord)),
        ignore(lk_hook(UMod, UOpts, cleanup, _))
    ).

lk_wanted(Sel, UMod, Ord, Name) :-
    UMod:'unit test'(Ord, Name, _, _, _),
    !,
    (   Sel == all -> true
    ;   is_list(Sel) -> memberchk(Name, Sel)
    ;   Name == Sel
    ).

lk_unit_condition(UMod, UOpts) :-
    (   memberchk(condition(C), UOpts)
    ->  catch(UMod:C, _, fail), !
    ;   true
    ).

% lk_hook(+Module, +Options, +Which, -Result): run the setup/cleanup option, Result true, false or throw(E).
lk_hook(Mod, Opts, Which, Result) :-
    G =.. [Which, Goal],
    (   memberchk(G, Opts)
    ->  catch(( Mod:Goal -> Result = true ; Result = false ), E, Result = throw(E))
    ;   Result = true
    ).

lk_run_test(Unit, UMod, Ord) :-
    UMod:'unit test'(Ord, Name, _Line, TOpts, Goal),
    !,
    (   memberchk(blocked(R), TOpts)
    ->  lk_report(Unit, Name, Ord, blocked, R)
    ;   memberchk(condition(C), TOpts), \+ catch(UMod:C, _, fail)
    ->  lk_report(Unit, Name, Ord, skipped, 'test condition failed')
    ;   memberchk(forall(Gen), TOpts)
    ->  retractall(lk_fa(_)), assertz(lk_fa(0)),
        forall(UMod:Gen,
               (   retract(lk_fa(K0)), K is K0+1, assertz(lk_fa(K)),
                   lk_run_one(Unit, UMod, Name, Ord-K, TOpts, Goal)
               ))
    ;   lk_run_one(Unit, UMod, Name, Ord, TOpts, Goal)
    ).

lk_run_one(Unit, UMod, Name, Id, TOpts, Goal) :-
    (   memberchk(setup(_), TOpts)
    ->  lk_hook(UMod, TOpts, setup, SR)
    ;   SR = true
    ),
    (   SR == true
    ->  lk_outcome(UMod, TOpts, Goal, Outcome),
        ignore(lk_hook(UMod, TOpts, cleanup, _))
    ;   lk_text(SR, T0), Outcome = fail(setup_failed(T0))
    ),
    (   memberchk(fixme(Why), TOpts)
    ->  (   Outcome = pass(_) -> St = passed ; St = failed ),
        lk_report(Unit, Name, Id, fixme, St-Why)
    ;   Outcome = pass(Det)
    ->  ( ( Det == true ; memberchk(nondet, TOpts) ) -> Note = '' ; Note = choicepoint ),
        lk_report(Unit, Name, Id, passed, Note)
    ;   Outcome = fail(Why)
    ->  lk_report(Unit, Name, Id, failed, Why)
    ).

% Outcome: pass(Det) | fail(Reason)
lk_outcome(UMod, TOpts, Goal, Outcome) :-
    (   memberchk(true(Cs), TOpts)
    ->  lk_reify(lk_call_det(UMod:Goal, Det), R),
        (   R == true
        ->  lk_conds(Cs, UMod, Bad),
            (   Bad == [] -> Outcome = pass(Det) ; Outcome = fail(Bad) )
        ;   R == false -> Outcome = fail(failed)
        ;   R = throw(E) -> Outcome = fail(throw(E))
        )
    ;   memberchk(fail, TOpts)
    ->  lk_reify(UMod:Goal, R),
        (   R == true -> Outcome = fail(succeeded)
        ;   R == false -> Outcome = pass(true)
        ;   R = throw(E) -> Outcome = fail(throw(E))
        )
    ;   memberchk(throws(Expect), TOpts)
    ->  lk_reify(UMod:Goal, R),
        (   R == true -> Outcome = fail(no_exception)
        ;   R == false -> Outcome = fail(failed)
        ;   R = throw(E)
        ->  (   subsumes_term(Expect, E) -> Outcome = pass(true)
            ;   Outcome = fail(wrong_error(Expect, E))
            )
        )
    ;   ( memberchk(all(Cmp), TOpts), Mode = all ; memberchk(set(Cmp), TOpts), Mode = set )
    ->  Cmp =.. [Op, Vars, Values0],
        lk_reify(findall(Vars, UMod:Goal, Bindings0), R),
        (   R == true
        ->  (   Mode == set -> sort(Bindings0, Bs), sort(Values0, Values) ; Bs = Bindings0, Values = Values0 ),
            (   lk_cmp_list(Values, Bs, Op) -> Outcome = pass(true)
            ;   Outcome = fail(wrong_answer(Mode, Bindings0))
            )
        ;   R = throw(E) -> Outcome = fail(throw(E))
        ;   Outcome = fail(failed)
        )
    ).

lk_cmp_list([], [], _).
lk_cmp_list([E|ET], [V|VT], Op) :- G =.. [Op, E, V], call(G), lk_cmp_list(ET, VT, Op).

lk_reify(Goal, R) :-
    catch(( call(Goal) -> R = true ; R = false ), E, R = throw(E)).

lk_call_det(Goal, Det) :-
    call_cleanup(Goal, Det0 = true),
    (   var(Det0) -> Det = false ; Det = true ).

% each condition runs once; the first that fails or raises is the reason.
lk_conds([], _, []).
lk_conds([C|T], UMod, Bad) :-
    (   catch(( UMod:C -> Ok = true ; Ok = false ), E, Ok = throw(E))
    ->  true
    ),
    (   Ok == true -> lk_conds(T, UMod, Bad)
    ;   Ok == false -> Bad = wrong_answer(C)
    ;   Ok = throw(E1) -> Bad = cmp_error(C, E1)
    ).

		 /*******************************
		 *           REPORTING          *
		 *******************************/

lk_report(Unit, Name, Id, Status, Reason) :-
    (   Status == fixme -> Key = fixme ; Key = Status ),
    (   retract(lk_count(Key, N0)) -> true ; N0 = 0 ),
    N is N0+1,
    assertz(lk_count(Key, N)),
    (   retract(lk_total(Key, T0)) -> true ; T0 = 0 ),
    T is T0+1,
    assertz(lk_total(Key, T)),
    (   Reason == '' -> Text = (-) ; lk_text(Reason, Text) ),
    (   Id = Ord-K -> format(atom(IdT), '~d[~d]', [Ord, K]) ; format(atom(IdT), '~d', [Id]) ),
    format('~NTEST ~w:~q#~w ~w ~w~n', [Unit, Name, IdT, Status, Text]),
    flush_output(user_output).

% a one-line, variable-numbered, at most 200 character text of a term
lk_text(Term, Text) :-
    copy_term(Term, T2),
    numbervars(T2, 0, _),
    format(atom(A0), '~q', [T2]),
    atom_codes(A0, Cs0),
    lk_oneline(Cs0, Cs1),
    atom_codes(A1, Cs1),
    (   atom_length(A1, Len), Len > 200 -> sub_atom(A1, 0, 200, _, Text) ; Text = A1 ).
lk_oneline([], []).
lk_oneline([C|T], [D|R]) :-
    (   ( C =:= 10 ; C =:= 13 ) -> D = 0'\s ; D = C ),
    lk_oneline(T, R).

% units that a script predicate (run_tests/1 with a list) did not reach
lk_run_unrun :-
    retractall(lk_count(_, _)),
    forall(( lk_unit(U, _, _), \+ lk_ran(U) ), lk_run_unit(U, all)),
    lk_n(failed, F),
    F =:= 0.

lk_totals(Total, P, F, B, S, X) :-
    lk_tot(passed, P), lk_tot(failed, F), lk_tot(blocked, B), lk_tot(skipped, S), lk_tot(fixme, X),
    Total is P+F+B+S+X.
lk_tot(K, N) :- ( lk_total(K, N0) -> N = N0 ; N = 0 ).
