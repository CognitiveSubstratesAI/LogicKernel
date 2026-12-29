% ORIGINAL: no swipl-devel counterpart. The two halves of packages/jpl/test_jpl.pl, each run in a process of its own by
% test/library/test_s13plt_jpl.jl when Java refuses to attach a task of Julia: the tests that call Java from a Prolog thread
% (three of the unit jpl, two of the unit jpl_local), and everything else the file runs. Together they are the run of
% test_jpl/0, no test left out.

pk_jpl_thread_tests(jpl, [threads1, threads2, threads3]).
pk_jpl_thread_tests(jpl_local, [local_sweep_releases, other_thread_same_ref]).

% the names of the tests of Unit in the file's order; fails when one of its thread tests is not there.
pk_jpl_names(Unit, Threads, Names) :-
    pk_jpl_thread_tests(Unit, Threads),
    findall(Name, plunit:current_test(Unit, Name, _, _, _), Names0),
    list_to_set(Names0, Names),
    subset(Threads, Names).

pk_jpl_threads :-
    findall(Unit:Threads, pk_jpl_names(Unit, Threads, _), Units),
    Units = [jpl:_, jpl_local:_],
    !,
    plunit:run_tests(Units).

% the units test_jpl/0 names, the units jpl and jpl_local without their thread tests.
pk_jpl_without_threads :-
    clause(test_jpl:test_jpl, Body),
    strip_module(Body, _, run_tests(Units0)),
    pk_jpl_leave_out(jpl, Units0, Units1),
    pk_jpl_leave_out(jpl_local, Units1, Units),
    !,
    plunit:run_tests(Units).

pk_jpl_leave_out(Unit, Units0, Units) :-
    pk_jpl_names(Unit, Threads, Names),
    subtract(Names, Threads, Rest),
    selectchk(Unit, Units0, Unit:Rest, Units).
