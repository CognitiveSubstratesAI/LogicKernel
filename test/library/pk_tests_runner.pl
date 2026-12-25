% ORIGINAL: no swipl-devel counterpart. The Prolog half of test/library/pk_tests_runner.jl.
% test_tmp_dir is upstream's search path for the scratch files of a test (tests/test.pl passes -p test_tmp_dir=Dir).

:- multifile user:file_search_path/2.
:- dynamic user:file_search_path/2.

pk_tmp_dir(Dir) :-
    assertz(user:file_search_path(test_tmp_dir, Dir)).

% the loaded test file declares at least one unit: a run of nothing does not count.
pk_has_units :-
    plunit:current_test_unit(_, _),
    !.

% plunit clears its facts at the end of a run (its option cleanup is true) and before that prints its summary as a silent message
% (plunit.pl report/2): the number of passed tests of the last run is read there.
:- dynamic pk_passed_last/1.
:- multifile user:message_hook/3.

user:message_hook(plunit(Summary), silent, _) :-
    is_dict(Summary),
    get_dict(passed, Summary, Passed),
    retractall(pk_passed_last(_)),
    assertz(pk_passed_last(Passed)),
    fail.

% the last run of plunit passed Count tests.
pk_passed(Count) :-
    (   pk_passed_last(Passed)
    ->  true
    ;   Passed = 0
    ),
    (   Passed =:= Count
    ->  true
    ;   format(user_error, 'plunit: ~D tests passed, not ~D~n', [Passed, Count]),
        fail
    ).

% test_con.pl reports its failures and counts its passes in test_con:passed/1; all 26 of its cases are expected.
pk_con_all_passed :-
    findall(x, test_con:passed(_), Passed),
    length(Passed, 26).
