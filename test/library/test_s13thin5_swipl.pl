% ORIGINAL (S13THIN5): rows for branches that lacked in the big functions; every answer is compared with swipl 11.1.0.
% test_s13thin5_swipl.out: ~/.local/swipl-pin2-af9e2e7e/bin/swipl -q -f none -F none -g go,halt test_s13thin5_swipl.pl

% pl-error.c:128: a failed file operation just fails when the flag fileerrors is off
fe(G, A) :-
    setup_call_cleanup(
        set_prolog_flag(fileerrors, false),
        catch(( G -> R = yes ; R = no ), error(E, _), R = E),
        set_prolog_flag(fileerrors, true)),
    term_to_atom(R, A).
fe_open_read(A) :- fe(open('/nonexistent_t5/a', read, _), A).
fe_open_write(A) :- fe(open('/nonexistent_t5/a', write, _), A).
fe_delete_file(A) :- fe(delete_file('/nonexistent_t5/a'), A).
fe_delete_directory(A) :- fe(delete_directory('/nonexistent_t5'), A).
fe_make_directory(A) :- fe(make_directory('/nonexistent_t5/b'), A).
fe_time_file(A) :- fe(time_file('/nonexistent_t5/a', _), A).
fe_size_file(A) :- fe(size_file('/nonexistent_t5/a', _), A).
fe_see(A) :- fe(see('/nonexistent_t5/a'), A).
fe_directory_files(A) :- fe(directory_files('/nonexistent_t5', _), A).
fe_open_unbound(A) :- fe(open(_, read, _), A).
fe_on(A) :- catch(delete_file('/nonexistent_t5/a'), error(E, _), true), term_to_atom(E, A).

% pl-comp.c compileSubClause, I_CALLN: the body goal call() compiles and is shown as `call`. Running it is no row: upstream reads
% a word that nothing wrote. The .jl file pins our answer (call0_run/1).
:- dynamic c0/0.
call0(A) :- G = call(), assertz((c0 :- G)), clause(c0, B), retractall(c0), term_to_atom(B, A).
call0_goal(A) :- G = call(), catch(G, error(E, _), true), term_to_atom(E, A).
call0_run(A) :-
    G = call(), assertz((c0 :- G)), catch(c0, error(E, _), true), retractall(c0), term_to_atom(E, A).

row(N) :- member(N, [call0, call0_goal, fe_open_read, fe_open_write, fe_delete_file, fe_delete_directory, fe_make_directory, fe_time_file, fe_size_file,
                     fe_see, fe_directory_files, fe_open_unbound, fe_on]).

go :- forall(row(N), ( G =.. [N, A], ( catch(G, _, A = exception) -> true ; A = failed ), format("~w ~w~n", [N, A]) )).
