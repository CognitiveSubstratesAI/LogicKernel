% The program of the test_s13oddargs_*_swipl.jl files (ORIGINAL, no upstream counterpart): every visible built-in of
% module system, called with a fixed pool of unusual arguments. ONE program on both sides: s13oddargs_gen.pl runs it
% under swipl 11.1.0 and writes the .out files, the test files run it in the kernel. s13oddargs_preds.pl holds the
% predicates (pred/3) and the chunks (chunk/3).
:- use_module(library(lists)).
:- ensure_loaded(s13oddargs_preds).

% LEFT OUT, each with its reason (skip/2: every arity of the name).
skip(halt, ends_the_process).
skip(abort, unwinds_the_program).
skip(break, toplevel).
skip(prolog_interrupt, toplevel).
skip('$trap_gdb', debugger_of_the_process).
skip('$usage', prints_the_usage_of_the_process).
skip('$call_no_catch', the_exception_leaves_the_driver).
skip(prolog_cut_to, cuts_the_choice_points_of_the_driver).
skip(N, a_thread_that_waits_or_a_message) :- sub_atom(N, 0, _, _, thread_), N \== (thread_local), N \== thread_self.
skip('$thread_sigwait', waits).
skip('$tbl_reeval_wait', waits).
skip('$gc_wait', waits).
skip(mutex_lock, leaves_a_lock).
skip(mutex_trylock, leaves_a_lock).
skip(mutex_unlock, leaves_a_lock).
skip(mutex_unlock_all, leaves_a_lock).
skip(sleep, depends_on_the_clock).
skip(wait_for_input, waits).
skip(get_single_char, reads_the_terminal).
skip(with_tty_raw, terminal).
skip(tty_get_capability, terminal).
skip(tty_goto, terminal).
skip(tty_put, terminal).
skip(tty_size, depends_on_the_terminal).
skip(delete_file, removes_files).
skip(delete_directory, removes_files).
skip(rename_file, removes_files).
skip(win_rename_file, removes_files).
skip('$chdir', changes_the_working_directory).
skip('$cwd', depends_on_the_directory).
skip(absolute_file_name, answers_a_path_of_the_machine).
skip('$absolute_file_name', answers_a_path_of_the_machine).
skip(expand_file_name, answers_a_path_of_the_machine).
skip(expand_file_search_path, answers_a_path_of_the_machine).
skip(directory_files, answers_the_directory).
skip(source_location, answers_a_path_of_the_machine).
skip('$source_file', answers_a_path_of_the_machine).
skip('$source_file_predicates', answers_a_path_of_the_machine).
skip('$source_file_property', answers_a_path_of_the_machine).
skip('$time_source_file', answers_a_time_and_a_path).
skip('$foreign_predicate_source', answers_a_path_of_the_machine).
skip('$rc_handle', depends_on_the_installation).
skip(tmp_file, a_random_name).
skip(tmp_directory, a_random_name).
skip('$tmp_file_stream', a_random_name).
skip(get_time, the_clock).
skip(time_file, the_clock).
skip(format_time, depends_on_the_time_zone).
skip(stamp_date_time, depends_on_the_time_zone).
skip(date_time_stamp, depends_on_the_time_zone).
skip(statistics, machine_figures).
skip(mutex_statistics, machine_figures).
skip(profiler, profiling).
skip('$profile', profiling).
skip(noprofile, profiling).
skip(reset_profiler, profiling).
skip(N, profiling) :- sub_atom(N, 0, _, _, '$prof_').
skip(prolog_alert_signal, signals_of_the_process).
skip('$on_signal', signals_of_the_process).
skip('$sig_unblock', signals_of_the_process).
skip(getenv, the_environment).
skip(setenv, the_environment).
skip(unsetenv, the_environment).
skip(setlocale, the_locale_of_the_machine).
skip(set_locale, the_locale_of_the_machine).
skip(current_locale, the_locale_of_the_machine).
skip(locale_property, the_locale_of_the_machine).
skip(locale_create, the_locale_of_the_machine).
skip(collation_key, the_locale_of_the_machine).
skip(random_property, random_state).
skip(set_random, random_state).
skip(shell, runs_a_command_of_the_machine).
skip(open_shared_object, loads_machine_code).
skip(close_shared_object, loads_machine_code).
skip(call_shared_object_function, loads_machine_code).
skip('$mark_executable', changes_file_modes).
skip(set_prolog_IO, redirects_the_streams_of_the_driver).
skip(set_system_IO, redirects_the_streams_of_the_driver).
skip('$set_prolog_stack', changes_the_limits_of_the_driver).
skip(garbage_collect_atoms, memory).
skip(garbage_collect_clauses, memory).
skip('$garbage_collect', memory).
skip('$gc_clear', memory).
skip('$gc_stop', memory).
skip('$gc_statistics', memory).
skip('$cgc_params', memory).
skip(trim_heap, memory).
skip(trim_stacks, memory).
skip('$atom_references', memory).
skip('$atom_hashstat', memory).
skip(trace, the_tracer_asks_the_terminal).
skip('$break_at', the_tracer_asks_the_terminal).
skip(prolog_skip_level, the_tracer_asks_the_terminal).
skip(protocol, writes_a_log_of_the_terminal).
skip(protocola, writes_a_log_of_the_terminal).
skip(prolog_listen, a_hook_that_stays_for_later_rows).
skip(prolog_unlisten, a_hook_that_stays_for_later_rows).
skip('$c_wrap_predicate', a_wrapper_that_stays_for_later_rows).
skip(N, the_limit_that_guards_the_row) :- sub_atom(N, 0, _, _, '$inference_limit').
skip(N, the_limit_that_guards_the_row) :- sub_atom(N, 0, _, _, '$depth_limit').
skip(N, the_findall_bag_of_the_caller) :- sub_atom(N, _, _, 0, '_findall_bag').
skip(N, compile_state_of_the_driver) :- sub_atom(N, 0, _, _, '$qlf_').
skip('$open_wic', compile_state_of_the_driver).
skip('$close_wic', compile_state_of_the_driver).
skip('$add_directive_wic', compile_state_of_the_driver).
skip('$import_wic', compile_state_of_the_driver).
skip('$start_consult', compile_state_of_the_driver).
skip('$end_consult', compile_state_of_the_driver).
skip(N, the_order_of_a_table) :-
    memberchk(N, [ current_atom, current_functor, current_predicate, '$c_current_predicate', current_op,
                   current_prolog_flag, '$current_prolog_flag', current_flag, current_key,
                   current_arithmetic_function, current_blob, current_format_predicate, blob_type_property,
                   stream_property, '$stream_properties', '$streams_properties', '$dwim_predicate',
                   '$atom_completions', '$complete_atom', '$vmi_property', '$current_module', mutex_property,
                   message_queue_property ]).

% AND rows whose answer follows the address of a stream or a clause reference: their order and their hash.
by_address(N, Keys) :- memberchk(N, [term_hash, variant_hash, variant_sha1]), member(K, Keys), address(K), !.
by_address(N, Keys) :- memberchk(N, [compare, @<, @>, @=<, @>=]), findall(K, ( member(K, Keys), address(K) ), [_, _|_]).
% AND rows of thread 2, which in swipl is the gc thread of the process (it runs or not at the moment of the row).
by_thread(N, [two|_]) :- memberchk(N, ['$idg_thread_space', message_queue_destroy, message_queue_set]).
% AND what user_error is in the run: its size and position (what has been written to it so far), and whether its end can
% be set (a file yes, a pipe or a terminal no).
by_stderr(N, [err|_]) :- memberchk(N, ['$size_stream', character_count, line_count, set_end_of_stream]).
% AND recorded/2,3 with an unbound key: the first answer follows the order of the table of keys.
by_key_order(recorded, [K|R]) :- memberchk(K, [v, s]), ( R = [_] -> true ; R = [_, Ref], memberchk(Ref, [v, s]) ).
address(closed).
address(gone).

% THE POOL: the key of one argument; v is a fresh variable, s the same variable in every place that has s.
pool([v, nil, empty, atom, wide, string, zero, minus, one, two62, two64, ratio, float, inf, nan, fx, fa, list, tail,
      partial, qual, cyclic, closed, err, gone, two, s]).
mk(v, _, _).
mk(s, S, S).
mk(nil, _, []).
mk(empty, _, '').
mk(atom, _, a).
mk(wide, _, A) :- atom_codes(A, [937, 8364, 120]).
mk(string, _, X) :- atom_string(str, X).
mk(zero, _, 0).
mk(minus, _, -1).
mk(one, _, 1).
mk(two, _, 2).
mk(two62, _, X) :- X is 1 << 62.
mk(two64, _, X) :- X is 1 << 64.
mk(ratio, _, X) :- X is 1 rdiv 3.
mk(float, _, 1.5).
mk(inf, _, X) :- X is inf.
mk(nan, _, X) :- X is nan.
mk(fx, _, f(_)).
mk(fa, _, f(a)).
mk(list, _, [a]).
mk(tail, _, [a|b]).
mk(partial, _, [a|_]).
mk(qual, _, a:b).
mk(cyclic, _, X) :- X = f(X).
mk(closed, _, S) :- open_string("", S), close(S).
mk(err, _, user_error).
mk(gone, _, R) :- assertz(s13oddargs_gone(x), R), erase(R).

% THE ROWS of one predicate, as lists of keys: deterministic, the same on both sides.
cap(40).
keys(0, _, [[]]) :- !.
keys(1, _, Rows) :- !, pool(P0), findall([K], member(K, P0), Rows).
keys(Arity, Offset, Rows) :-
    all_count(Arity, Total), cap(Cap), N is min(Cap, Total),
    findall(Row, ( between(1, N, I), J is (Offset + (I - 1) * Total // N) mod Total, row(Arity, J, Row) ), Rows0),
    fixed(Arity, Fixed), append(Fixed, Rows0, Rows1), dedup(Rows1, [], Rows).
dedup([], _, []).
dedup([H|T], Seen, R) :- ( memberchk(H, Seen) -> dedup(T, Seen, R) ; R = [H|R1], dedup(T, [H|Seen], R1) ).
fixed(2, [[v, v], [s, s]]) :- !.
fixed(A, [V]) :- length(V, A), maplist(=(v), V).
all_count(2, T) :- !, pool(P), length(P, N), T is N * N.
all_count(A, T) :- pool(P), length(P, N), T is 5 * A * N.
row(2, J, [K1, K2]) :- !, pool(P), length(P, N), I1 is J // N, I2 is J mod N, nth0(I1, P, K1), nth0(I2, P, K2).
row(A, J, Row) :-
    pool(P), length(P, N), B is J // (A * N), R is J mod (A * N), Pos is R // N, O is R mod N,
    nth0(B, [v, atom, one, list, string], Base), nth0(O, P, Odd),
    length(Row, A), fill(Row, 0, Pos, Base, Odd).
fill([], _, _, _, _).
fill([H|T], I, Pos, Base, Odd) :- ( I =:= Pos -> H = Odd ; H = Base ), I1 is I + 1, fill(T, I1, Pos, Base, Odd).
offset(Name, Arity, O) :- atom_codes(Name, Cs), sum_codes(Cs, 0, S), O is S * 31 + Arity * 7.
sum_codes([], S, S).
sum_codes([C|Cs], S0, S) :- S1 is S0 * 3 + C, S2 is S1 mod 100003, sum_codes(Cs, S2, S).

% ONE ROW: the line `NUMBER NAME/ARITY KEYS OUTCOME`.
run_row(No, Name, Arity, Keys, Line) :-
    args(Keys, _Shared, Args),
    Goal =.. [Name|Args],
    state(Name, Before),
    outcome(Goal, Outcome0),
    changed(Name, Before, Changed),
    ( Changed == [] -> Outcome = Outcome0 ; Outcome = left(Changed, Outcome0) ),
    norm(Outcome, Shown),
    numbervars(Shown, 0, _),
    format(atom(L0), "~W", [Shown, [quoted(true), numbervars(true), max_depth(12)]]),
    cut(L0, L1),
    format(atom(Line), "~w ~q/~w ~w ~w", [No, Name, Arity, Keys, L1]).
cut(A, B) :- atom_length(A, N), ( N =< 240 -> B = A ; sub_atom(A, 0, 240, _, B) ).
args([], _, []).
args([K|Ks], S, [A|As]) :- mk(K, S, A), !, args(Ks, S, As).

outcome(Goal, Outcome) :-
    current_input(In), current_output(Out),
    open_string("", Empty), open_null_stream(Null),
    set_input(Empty), set_output(Null),
    catch(limited(Goal, Outcome), E, Outcome = ex(E)),
    !,
    set_input(In), set_output(Out),
    catch(close(Empty), _, true), catch(close(Null), _, true).
limited(Goal, Outcome) :-
    (   call_cleanup(call_with_inference_limit(user:Goal, 2000, R), Det = det),
        ( R == inference_limit_exceeded -> Outcome = limit
        ; var(Det) -> Outcome = true(Goal, nondet)
        ; Outcome = true(Goal, det) )
    ->  true
    ;   Outcome = fail
    ).

% WHAT IS LEFT BEHIND, for the predicates that change flags or operators: reported and put back.
changes(N) :- memberchk(N, [set_prolog_flag, create_prolog_flag, push_prolog_flag, pop_prolog_flag, op]).
state(Name, Flags-Ops) :- changes(Name), !,
    findall(F-V, current_prolog_flag(F, V), Flags), findall(op(P, T, N), current_op(P, T, user:N), Ops).
state(_, none).
changed(_, none, []) :- !.
changed(_, Flags0-Ops0, Changed) :-
    findall(flag(F, V), ( current_prolog_flag(F, V), \+ memberchk(F-V, Flags0) ), Fs),
    findall(op(P, T, N), ( current_op(P, T, user:N), \+ memberchk(op(P, T, N), Ops0) ), New),
    findall(gone(P, T, N), ( member(op(P, T, N), Ops0), \+ current_op(P, T, user:N) ), Gone),
    forall(member(flag(F, _), Fs), ( memberchk(F-Old, Flags0) -> catch(set_prolog_flag(F, Old), _, true) ; true )),
    forall(member(op(_, T, N), New), catch(op(0, T, user:N), _, true)),
    forall(member(gone(P, T, N), Gone), catch(op(P, T, user:N), _, true)),
    append([Fs, New, Gone], Changed).

% THE FORM OF AN ANSWER: streams, references and other blobs, big numbers (addresses, times) and cycles are words.
norm(X, '<cyclic>') :- \+ acyclic_term(X), \+ compound_head(X), !.
norm(X, Y) :- var(X), !, Y = X.
norm(X, Y) :- blob(X, Type), Type \== text, Type \== reserved_symbol, !, atom_concat('<', Type, T1), atom_concat(T1, '>', Y).
norm(X, '<bigint>') :- integer(X), X > 4294967296, X < 1 << 60, !.       % an address or a time
norm(X, '<bigfloat>') :- float(X), X > 1.0e9, X < 1.0e10, !.                % a time
% the handle of a fast record is a number of the run (also in the first place when the two arguments are one variable).
norm(true('$fast_record'(A, H), D), true('$fast_record'(B, '<record>'), D)) :- integer(H), !,
    ( A == H -> B = '<record>' ; norm(A, B) ).
% a frame or choice point reference is a place on the stacks of the run.
norm(true(prolog_current_frame(F), D), true(prolog_current_frame('<frame>'), D)) :- integer(F), !.
norm(true(prolog_current_choice(C), D), true(prolog_current_choice('<choice>'), D)) :- integer(C), !.
% the text of a fresh variable (_123) is the variable's place in the run.
norm(true(G, D), true(G1, D)) :- compound(G), G =.. [N, A, B], memberchk(N, [term_string, term_to_atom]), variable_text(B), !,
    ( A == B -> A1 = '_<n>' ; norm(A, A1) ), G1 =.. [N, A1, '_<n>'].
norm(true(G, D), true(G1, D)) :- compound(G), !, compound_name_arguments(G, N, As), norm_args(As, Bs),
    compound_name_arguments(G1, N, Bs).
norm(ex(error(F, C)), ex(F1, C1)) :- !, norm(F, F1), ( nonvar(F), F = resource_error(_) -> C1 = '<context>' ; norm(C, C1) ).
norm(X, Y) :- compound(X), !, compound_name_arguments(X, N, As), norm_args(As, Bs), compound_name_arguments(Y, N, Bs).
norm(X, X).
variable_text(X) :- ( atom(X) ; string(X) ), !, atom_codes(X, [0'_, D|Ds]), forall(member(C, [D|Ds]), code_type(C, digit)).
compound_head(X) :- compound(X), compound_name_arity(X, N, _), memberchk(N, [true, ex, left]).
norm_args([], []).
norm_args([A|As], [B|Bs]) :- norm(A, B), norm_args(As, Bs).

% The driver of one chunk, the same on both sides: prepare/2 keeps its rows, row_line/2 runs one.
:- dynamic s13oddargs_r/4.
prepare(K, N) :- set_prolog_flag(stack_limit, 64000000), retractall(s13oddargs_r(_, _, _, _)),
    forall(chunk_row(K, No, Name, Arity, Keys), assertz(s13oddargs_r(No, Name, Arity, Keys))),
    aggregate_count(N).
aggregate_count(N) :- findall(x, s13oddargs_r(_, _, _, _), Xs), length(Xs, N).
row_line(No, Line) :- s13oddargs_r(No, Name, Arity, Keys), !, run_row(No, Name, Arity, Keys, Line).

% THE ROWS OF CHUNK K, numbered from 1: each as row(No, Name, Arity, Keys).
chunk_row(K, No, Name, Arity, Keys) :-
    chunk(K, From, To),
    findall(Name0-Arity0-Keys0, ( between(From, To, I), pred(I, Name0, Arity0), \+ skip(Name0, _),
                                  offset(Name0, Arity0, O), keys(Arity0, O, Rows), member(Keys0, Rows),
                                  \+ left_out(Name0, Arity0, Keys0), \+ by_address(Name0, Keys0),
                                  \+ by_thread(Name0, Keys0),
                                  \+ by_stderr(Name0, Keys0),
                                  \+ by_key_order(Name0, Keys0) ), All),
    nth1(No, All, Name-Arity-Keys).
