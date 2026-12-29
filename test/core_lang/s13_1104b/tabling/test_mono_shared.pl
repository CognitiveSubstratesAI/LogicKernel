% ORIGINAL: run by test/core_lang/test_s13_1104b_tabling.jl. Two tests of swipl-devel's tests/tabling/test_incr_shared.pl with the
% predicates they use, as the commits 121edf10b (mono_abolish_after_retract) and f03e006ff (mono_complete_consumer) add them. V11.0.4
% has the C of both (bf890687e, aaf3a0596) and not the file, so the vendored tree does not hold it. Expected values: the tests' own.

:- module(test_mono_shared,
          [ test_mono_shared/0
          ]).
:- use_module(library(plunit)).

test_mono_shared :-
    run_tests([ mono_shared
              ]).

:- begin_tests(mono_shared,
               [ condition(current_prolog_flag(threads, true)),
                 setup(cleanup),
                 cleanup(cleanup)
               ]).

:- dynamic mo/1 as monotonic.
:- table smp/1 as (shared, monotonic).
:- table smc/1 as (shared, monotonic).

smp(X) :- mo(X).
smc(X) :- smp(X).

test(mono_complete_consumer, [L1-L2 == [1]-[1,2]]) :-
    init(mo, smp),                              % smp/1 is complete
    answers(smc, L1),
    assertz(mo(2)),
    answers(smc, L2).
test(mono_abolish_after_retract, [L1-L2 == [1]-[1,2]]) :-
    init(mo, smp),
    retract(mo(1)),                             % forces smp/1
    abolish_all_tables,                         % resets the shared table
    assertz(mo(1)),
    answers(smc, L1),                           % evaluates smp/1 too
    assertz(mo(2)),
    answers(smc, L2).

cleanup :-
    retractall(mo(_)),
    abolish_all_tables.

init(Dyn, Table) :-
    cleanup,
    G =.. [Dyn, 1],
    assertz(G),
    answers(Table, _).

answers(P, L) :-
    findall(X, call(P, X), L0),
    sort(L0, L).

:- end_tests(mono_shared).
