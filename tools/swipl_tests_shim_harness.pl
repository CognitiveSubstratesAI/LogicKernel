% ORIGINAL: no swipl-devel counterpart. The Prolog half of WAY (C) (R2 acceptance item (c), audit D-0919 (4)):
% the same predicate under swipl 10.1.20 (the oracle) and under the kernel. It loads tools/swipl_tests_shim.pl
% (a plunit stand-in), makes `:- use_module(library(plunit))` in the test file a no-op, loads the test file
% VERBATIM with load_files/2 and runs it the way tests/test.pl does: the module's `Name/0` when it exports one
% (that predicate calls run_tests/1 itself), run_tests(all) for the units no script predicate reached.
% It prints the shim's `TEST ...` lines and `LK-RESULT <kind> <text>` lines (the driver's protocol,
% tools/swipl_tests_harness.pl): load-error, load-failed, run-error, script, summary, no-tests.
%
%   swipl:   swipl -q -g "load_files('<this file>',[silent(true)]),lk_swipl_tests:lk_run_test_file('<test>')" -t halt
%   kernel:  LK_TESTS_HARNESS=<this file> julia --project=<repo> tools/swipl_tests_kernel.jl <test>

:- module(lk_swipl_tests, [lk_run_test_file/1]).

:- dynamic lk_dir/1.
:- prolog_load_context(directory, D), assertz(lk_dir(D)).

:- multifile user:prolog_load_file/2.
:- dynamic user:prolog_load_file/2.
% the test file's `:- use_module(library(plunit))` finds the stand-in already imported into user.
user:prolog_load_file(_:library(plunit), _).

lk_run_test_file(File) :-
    % tests/test.pl line 87: test_date.pl depends on the timezone, Amsterdam is the one it expects.
    catch(setenv('TZ', 'Europe/Amsterdam'), _, true),
    lk_dir(Dir),
    atom_concat(Dir, '/swipl_tests_shim.pl', Shim),
    (   catch(load_files(user:Shim, [silent(true)]), E0, true)
    ->  (   var(E0) -> lk_load_test(File) ; lk_emit_ball('load-error', E0) )
    ;   lk_emit('load-failed', 'the shim')
    ).

lk_load_test(File) :-
    (   catch(load_files(user:File, [silent(true)]), E, true)
    ->  (   var(E) -> lk_after_load(File) ; lk_emit_ball('load-error', E) )
    ;   lk_emit('load-failed', '')
    ).

lk_after_load(File) :-
    file_base_name(File, Base),
    file_name_extension(Name, _, Base),
    (   lk_script_goal(File, Name, Goal)
    ->  catch(( Goal -> Outcome = passed ; Outcome = failed ), E, Outcome = error(E)),
        (   Outcome = error(Ball) -> lk_emit_ball('run-error', Ball) ; lk_emit(script, Outcome) )
    ;   true
    ),
    catch(( plunit:lk_run_unrun -> true ; true ), E2, lk_emit_ball('run-error', E2)),
    plunit:lk_totals(Total, P, F, B, S, X),
    (   Total =:= 0
    ->  lk_emit('no-tests', '')
    ;   format(atom(T), 'total=~d passed=~d failed=~d timeout=0 blocked=~d fixme=~d skipped=~d', [Total, P, F, B, X, S]),
        lk_emit(summary, T)
    ).

% tests/test.pl run_test_script/1 calls the predicate of the file's name from user: an export of the file's module, or a predicate
% of a file that is no module. tests/test.pl itself runs its own sets (src/CMakeLists.txt, test swipl:basic: --no-subdirs).
lk_script_goal(File, test, user:test([], [subdirs(false)])) :-
    file_directory_name(File, Dir),
    file_base_name(Dir, tests),
    !.
lk_script_goal(_, Name, Name:Name) :-
    current_module(Name), Name \== lk_swipl_tests, current_predicate(Name:Name/0),
    !.
lk_script_goal(_, Name, user:Name) :-
    current_predicate(user:Name/0).

lk_emit_ball(Kind, Ball) :-
    format(atom(Q), '~q', [Ball]),
    lk_emit(Kind, Q).

lk_emit(Kind, Text) :-
    format(user_output, '~NLK-RESULT ~w ~w~n', [Kind, Text]),
    flush_output(user_output).
