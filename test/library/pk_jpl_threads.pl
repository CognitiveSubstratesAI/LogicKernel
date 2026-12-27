% ORIGINAL: no swipl-devel counterpart. The two halves of packages/jpl/test_jpl.pl, each run in a process of its own by
% test/library/test_s13plt_jpl.jl when Java refuses to attach a task of Julia: the three tests of the unit jpl that call
% Java from a Prolog thread, and everything else the file runs. Together they are the run of test_jpl/0, no test left out.

pk_jpl_thread_tests([threads1, threads2, threads3]).

% the names of the unit's tests in the file's order; fails when one of the three is not there.
pk_jpl_names(Threads, Names) :-
    pk_jpl_thread_tests(Threads),
    findall(Name, plunit:current_test(jpl, Name, _, _, _), Names0),
    list_to_set(Names0, Names),
    subset(Threads, Names).

pk_jpl_threads :-
    pk_jpl_names(Threads, _),
    !,
    plunit:run_tests([jpl:Threads]).

% the units test_jpl/0 names, the unit jpl without the three.
pk_jpl_without_threads :-
    pk_jpl_names(Threads, Names),
    subtract(Names, Threads, Rest),
    clause(test_jpl:test_jpl, Body),
    strip_module(Body, _, run_tests(Units0)),
    selectchk(jpl, Units0, jpl:Rest, Units),
    !,
    plunit:run_tests(Units).
