% The program of the test_s13good_*_swipl.jl files (ORIGINAL, no upstream counterpart): built-in predicates, flags and
% options that no test file called with ordinary arguments, each with the modes it has. ONE program on both sides:
% s13good_gen.pl runs it under swipl 11.1.0 and writes the .out files, the test files run it in the kernel.
% A row is row(Group, Name/Arity, Template, Goal): the line is every solution (at most 8) of Goal as Template, each
% marked det or nondet, the text the goal printed, or the error it raised.
:- use_module(library(lists)).

prepare(K, N) :-
    findall(r(P, T, G), row(K, P, T, G), L), length(L, N),
    retractall(s13good_row(_, _)), forall(nth1(I, L, R), assertz(s13good_row(I, R))).
:- dynamic s13good_row/2.
:- discontiguous row/4.

row_line(No, Line) :-
    s13good_row(No, r(P, T, G)),
    with_output_to(string(Out), answers(T, G, A)),
    s13good_text(x(P, T), Head), s13good_text(A, AT), s13good_text(Out, OT),
    format(atom(Line), "~w ~w ~w printed ~w", [No, Head, AT, OT]).
answers(T, G, A) :-
    catch(( findall(T-D, s13good_limit(8, s13good_det(G, D)), L) -> A = L ), E, A = raised(E0)),
    ( nonvar(E) -> ( E = error(F, _) -> E0 = F ; E0 = E ) ; true ).
s13good_det(G, D) :- call_cleanup(G, X = true), ( X == true -> D = det ; D = nondet ).
s13good_limit(N, G) :- State = c(0), call(G), arg(1, State, C0), C is C0 + 1, nb_setarg(1, State, C), ( C >= N -> ! ; true ).
s13good_text(Term, Atom) :-
    \+ \+ ( numbervars(Term, 0, _, [singletons(true)]),
            format(atom(A), "~W", [Term, [quoted(true), numbervars(true), max_depth(40)]]), nb_setval(s13good_text, A) ),
    nb_getval(s13good_text, Atom).

% helpers
in_text(Text, S, G) :- setup_call_cleanup(open_string(Text, S), G, close(S)).
flag_value(F, V) :- current_prolog_flag(F, V).
flag_type(F, T) :- current_prolog_flag(F, V), type_of(V, T).
type_of(V, var) :- var(V), !.
type_of(V, integer) :- integer(V), !.
type_of(V, float) :- float(V), !.
type_of(V, atom) :- atom(V), !.
type_of(V, string) :- string(V), !.
type_of(V, list) :- is_list(V), !.
type_of(_, compound).
toggle(F, V1-V2) :-
    current_prolog_flag(F, Old), ( Old == true -> New = false ; New = true ),
    setup_call_cleanup(set_prolog_flag(F, New), current_prolog_flag(F, V1), set_prolog_flag(F, Old)),
    current_prolog_flag(F, V2).
reset(F, V) :- current_prolog_flag(F, Old), set_prolog_flag(F, Old), current_prolog_flag(F, V).

% GROUP 1: the flags no test named. The value where it is the same on every run of one build of swipl, else the type.
% Left out: answer_write_options, print_write_options, debugger_write_options, toplevel_goal, prompt_alternatives_on,
% toplevel_print_factorized, toplevel_list_wfs_residual_program (set by '$initialise', which a database made for a test
% has not run) and associated_file (set only when swipl got a script file).
value_flag(F) :- member(F,
    [ max_arity, max_procedure_arity, character_escapes, debugger_goal_links, write_attributes, message_context,
      float_min, float_max_integer, max_incomplete_subgoals_action, table_monotonic, report_error,
      ci_max_lookahead, ci_min_speedup_ratio, ci_max_var_fraction, ci_min_speedup, ci_min_clauses, gc, on_error,
      on_warning, allow_variable_name_as_functor, toplevel_print_anon, toplevel_name_variables, allow_dot_in_atom,
      heartbeat, toplevel_var_size, sandboxed_load, verbose_autoload, verbose_file_search,
      shared_table_space, unix,
      toplevel_prompt, path_sep, dir_sep, mitigate_spectre, table_shared, table_incremental, debug_term_position,
      rationals, integer_rounding_function, debug_on_interrupt, xref,
      file_name_case_handling, colon_sets_calling_context, file_name_variables, char_conversion,
      debugger_show_context, traditional, verbose_load, syntax_errors, toplevel_mode,
      stream_type_check, determinism_error, optimise_unify, quasi_quotations, generate_debug_info, warn_autoload,
      last_call_optimisation, warn_override_implicit_import, large_files, tty_control, table_space, qcompile,
      linux, dialect, query_debug_settings, compile_meta_arguments,
      unload_foreign_libraries, open_shared_object, shared_object_extension, epilog,
      halt_grace_time, source, signals, portable_vmi ]).
type_flag(F) :- member(F,      % the value belongs to the machine: message_language to its locale
    [ message_language, cmake_build_type, abi_version, emacs_inferior_process, system_thread_id, posix_shell, timezone, packs, xdg,
      file_search_cache_time, compiled_at, build_type, version_git, version_data, c_cxx, c_libs, c_ldflags, c_libplso,
      c_cflags, c_cc, gmp_version, version, arch, libswipl, executable_format, malloc, validate_api, shift_check,
      shared_object_search_path, source_search_working_directory ]).
bool_flag(F) :- member(F,
    [ character_escapes, debugger_goal_links, gc, toplevel_print_anon, toplevel_name_variables, verbose_file_search,
      optimise_unify, generate_debug_info, warn_autoload, last_call_optimisation, warn_override_implicit_import,
      char_conversion, table_incremental, allow_variable_name_as_functor, allow_dot_in_atom ]).

row(1, current_prolog_flag/2, F-V, G) :- value_flag(F), G = flag_value(F, V).
row(1, current_prolog_flag/2, F-T, G) :- type_flag(F), G = flag_type(F, T).
row(1, set_prolog_flag/2, F-V, G) :- bool_flag(F), G = toggle(F, V).
row(1, set_prolog_flag/2, F-V, G) :-
    member(F, [float_min, max_arity, on_error, on_warning, syntax_errors, toplevel_var_size, toplevel_prompt, heartbeat, stream_type_check]),
    G = reset(F, V).

% GROUP 2: term, list, atom and control predicates.
row(2, term_variables/3, L, term_variables(f(X, g(Y), X), L, [z])) :- X = X, Y = Y.
row(2, term_variables/3, L-T, term_variables(a, L, T)).
row(2, term_variables/3, L, term_variables(f(_, _), L, [])).
row(2, term_variables/3, X-Y, term_variables(f(X, Y), [a, b|_], _)).
row(2, var_number/2, N, var_number('$VAR'(3), N)).
row(2, var_number/2, N, var_number('$VAR'(x), N)).
row(2, var_number/2, N, var_number(f(a), N)).
row(2, var_number/2, x, var_number('$VAR'(0), 0)).
row(2, nonground/2, V, nonground(f(a, _), V)).
row(2, nonground/2, V, nonground(f(a, b), V)).
row(2, nonground/2, X-V, nonground(f(X, _), V)).
row(2, wildcard_match/2, x, wildcard_match('a*b', axxb)).
row(2, wildcard_match/2, x, wildcard_match('a?[cd]', abd)).
row(2, wildcard_match/2, x, wildcard_match('{ab,cd}*', cdef)).
row(2, wildcard_match/2, x, wildcard_match('a\\*', 'a*')).
row(2, wildcard_match/2, x, wildcard_match("[^a-c]x", "dx")).
row(2, wildcard_match/2, x, wildcard_match('[a-c]', d)).
row(2, wildcard_match/3, x, wildcard_match('A*', abc, [case_sensitive(false)])).
row(2, wildcard_match/3, x, wildcard_match('A*', abc, [case_sensitive(true)])).
row(2, wildcard_match/3, x, wildcard_match('a*', abc, [])).
row(2, dwim_match/3, D, dwim_match(foo_bar, fooBar, D)).
row(2, dwim_match/3, D, dwim_match(append, apend, D)).
row(2, dwim_match/3, D, dwim_match(foo_bar, bar_foo, D)).
row(2, dwim_match/3, D, dwim_match(abc, abc, D)).
row(2, dwim_match/3, D, dwim_match(foo, baz, D)).
row(2, (:<)/2, X, (_{a: X} :< _{a: 1, b: 2})).
row(2, (:<)/2, x, (t{a: 1} :< t{a: 2})).
row(2, (:<)/2, T, (T{a: 1} :< u{a: 1, c: 3})).
row(2, (>:<)/2, X-Y, (_{a: X, c: 3} >:< _{a: 1, b: Y})).
row(2, (>:<)/2, x, (_{a: 1} >:< _{a: 2})).
row(2, (>:<)/2, X, (t{a: X} >:< t{a: 5})).
row(2, '[|]'/2, H-T, ('[|]'(H, T) = [a, b])).
row(2, (@>=)/2, x, (b @>= a)).
row(2, (@>=)/2, x, (a @>= a)).
row(2, (@>=)/2, x, (1 @>= 1.0)).
row(2, (@>=)/2, x, (f(a) @>= "f")).
row(2, call/6, R, call(f, a, b, c, d, R)).
row(2, call/7, x, call(succ_all, a, a, a, a, a, a)).
row(2, call/7, L, call(append3, [1], [2], [3], x, y, L)).
row(2, call/8, R, call(g(z), a, b, c, d, e, f, R)).
row(2, call/8, x, call(succ_all, a, a, a, a, a, a, a)).
row(2, catch_with_backtrace/3, X, catch_with_backtrace(member(X, [1, 2]), _, true)).
row(2, catch_with_backtrace/3, E, catch_with_backtrace(throw(oops), E, true)).
row(2, catch_with_backtrace/3, x, catch_with_backtrace(fail, _, true)).
row(2, catch_with_backtrace/3, E, catch_with_backtrace(atom_length(_, _), error(E, _), true)).
row(2, float_parts/4, M-B-E, float_parts(8.5, M, B, E)).
row(2, float_parts/4, M-B-E, float_parts(-0.0, M, B, E)).
row(2, float_parts/4, M-B-E, float_parts(1.0e308, M, B, E)).
row(2, float_parts/4, M-B-E, float_parts(3, M, B, E)).
row(2, divmod/4, Q-R, divmod(17, 5, Q, R)).
row(2, divmod/4, Q-R, divmod(-17, 5, Q, R)).
row(2, divmod/4, Q-R, divmod(17, -5, Q, R)).
row(2, divmod/4, Q-R, divmod(123456789012345678901234567890, 97, Q, R)).
row(2, divmod/4, x, divmod(17, 5, 3, 2)).
row(2, nth_integer_root_and_remainder/4, R-M, nth_integer_root_and_remainder(2, 17, R, M)).
row(2, nth_integer_root_and_remainder/4, R-M, nth_integer_root_and_remainder(3, -29, R, M)).
row(2, nth_integer_root_and_remainder/4, R-M, nth_integer_root_and_remainder(5, 100000000000000000000000000, R, M)).
row(2, nth_integer_root_and_remainder/4, R-M, nth_integer_root_and_remainder(1, 7, R, M)).
row(2, bounded_number/3, x, bounded_number(1, 10, 5)).
row(2, bounded_number/3, x, bounded_number(1, 10, 10)).
row(2, bounded_number/3, x, bounded_number(1.5, 10, 9)).
row(2, bounded_number/3, x, bounded_number(1, inf, 1000000000000000000000000)).
row(2, size_abstract_term/3, S, size_abstract_term(10, f(a, b, c), S)).
row(2, size_abstract_term/3, S, size_abstract_term(2, f(a, b, c), S)).
row(2, size_abstract_term/3, S, size_abstract_term(100, [a, b|_], S)).
row(2, size_abstract_term/3, S, size_abstract_term(0, a, S)).
row(2, '+'/1, X, (X is +(3))).
row(2, '+'/1, X, (X is +(- 2.5))).
row(2, '+'/1, X, (X is +(1 << 70))).
row(2, format_time/4, x, (utc_s13(T), format_time(atom(A), '%Y-%m-%d %H:%M:%S', T, posix), write(A))).
row(2, format_time/4, x, (utc_s13(T), format_time(current_output, '%a %b %e %j %%', T, posix))).
row(2, format_time/4, x, (utc_s13(T), format_time(string(S), '%D %R', T, posix), write(S))).
row(2, format_time/4, x, (utc_s13(T), format_time(codes(C, Z), '%A %B %y', T, posix), Z = [], atom_codes(A, C), write(A))).
row(2, is_absolute_file_name/1, x, is_absolute_file_name('/a/b')).
row(2, is_absolute_file_name/1, x, is_absolute_file_name('a/b')).
row(2, is_absolute_file_name/1, x, is_absolute_file_name("/")).
row(2, is_thread/1, x, is_thread(main)).
row(2, is_thread/1, x, is_thread(nobody_s13)).
row(2, notrace/1, X, notrace(member(X, [a, b]))).
row(2, notrace/1, x, notrace(fail)).
row(2, tracing/0, x, tracing).
row(2, mutex_unlock_all/0, x, mutex_unlock_all).
row(2, compiling/0, x, compiling).
row(2, trim_heap/0, x, trim_heap).
row(2, ttyflush/0, x, (write(a), ttyflush, write(b))).

% GROUP 3: character and byte input and output, char conversion.
row(3, get0/1, C, (in_text("ab", S, (set_input_s13(S, get0(C)))))).
row(3, get0/2, C1-C2-C3, in_text("a b", S, (get0(S, C1), get0(S, C2), get0(S, C3)))).
row(3, get0/2, C, in_text("", S, get0(S, C))).
row(3, get_byte/1, B1-B2, (in_text("AB", S, (set_input_s13(S, (get_byte(B1), get_byte(B2))))))).
row(3, peek_byte/1, P-B, (in_text("A", S, (set_input_s13(S, (peek_byte(P), get_byte(B))))))).
row(3, peek_byte/1, P, (in_text("", S, (set_input_s13(S, peek_byte(P)))))).
row(3, peek_code/1, P-C, (in_text("xy", S, (set_input_s13(S, (peek_code(P), get_code(C))))))).
row(3, peek_code/1, P, (in_text("", S, (set_input_s13(S, peek_code(P)))))).
row(3, put_code/1, x, (put_code(104), put_code(0'i), put_code(937))).
row(3, at_end_of_stream/0, x, in_text("", S, set_input_s13(S, at_end_of_stream))).
row(3, at_end_of_stream/0, x, in_text("a", S, set_input_s13(S, at_end_of_stream))).
row(3, read_string/5, Sep-Str, in_text("  ab , cd\nef", S, read_string(S, ",\n", " ", Sep, Str))).
row(3, read_string/5, L, in_text("a:b::c", S, strings(S, ":", "", L))).
row(3, read_string/5, Sep-Str, in_text("", S, read_string(S, ",", "", Sep, Str))).
row(3, read_string/5, Sep-Str, in_text("//x//", S, read_string(S, "", "/", Sep, Str))).
row(3, char_conversion/2, V, ( char_conversion(x, y), findall(X-Y, current_char_conversion(X, Y), V), char_conversion(x, x) )).
row(3, char_conversion/2, T, ( set_prolog_flag(char_conversion, true), char_conversion(q, a),
                              term_to_atom(T, 'f(q, \'q\')'), char_conversion(q, q), set_prolog_flag(char_conversion, false) )).
row(3, current_char_conversion/2, x, current_char_conversion(a, b)).
row(3, current_char_conversion/2, C, ( char_conversion(k, l), current_char_conversion(k, C) )).
row(3, current_char_conversion/2, C, ( current_char_conversion(C, l), char_conversion(k, k) )).

set_input_s13(S, G) :- current_input(Old), setup_call_cleanup(set_input(S), G, set_input(Old)).
strings(S, Sep, Pad, [X-C|T]) :- read_string(S, Sep, Pad, C, X), ( C == -1 -> T = [] ; strings(S, Sep, Pad, T) ).

% GROUP 4: the values of the options of write_term/2 and read_term/3.
wterm(f('A b', -1, - (1), 1 - 2, [x, y|_], {p, q}, '$VAR'(27), "s", 'a'(b), (:-), ',', '|', [], '{}', f(:- a), - - a, 3.0e22)).
woption(quoted(true)). woption(ignore_ops(true)). woption(dotlists(true)). woption(brace_terms(false)).
woption(numbervars(true)). woption(portray(true)). woption(portrayed(true)). woption(character_escapes(false)).
woption(max_depth(3)). woption(max_depth(10)). woption(spacing(next_argument)). woption(partial(true)).
woption(fullstop(true)). woption(nl(true)). woption(attributes(ignore)). woption(attributes(write)).
woption(blobs(portray)). woption(no_lists(true)). woption(cycles(true)). woption(module(user)).
woption(variable_names(['X'=_])). woption(priority(999)). woption(portray_goal(print_s13)).
print_s13(T, _) :- write(s13(T)).
row(4, write_term/2, O, (wterm(T), write_term(T, [O]))) :- woption(O).
row(4, write_term/2, O, (wterm(T), write_term(T, [quoted(true), O]))) :- woption(O).
row(4, write_term/2, x, (write_term('A'- 'b c'+ '$VAR'(1), [quoted(true), nl(true), fullstop(true), numbervars(true)]))).
row(4, write_term/2, x, (write_term([1, 2, 3, 4, 5], [max_depth(3)]))).
row(4, write_term/2, x, (write_term("a long string here", [max_depth(5), quoted(true)]))).
roption(variables(V), V). roption(variable_names(V), V). roption(singletons(V), V). roption(double_quotes(atom), x).
roption(double_quotes(codes), x). roption(double_quotes(chars), x). roption(double_quotes(string), x).
roption(back_quotes(string), x). roption(back_quotes(codes), x). roption(character_escapes(false), x).
roption(term_position(V), x) :- V = _. roption(subterm_positions(V), V). roption(comments(V), V).
roption(quasi_quotations(V), V). roption(cycles(true), x). roption(dotlists(true), x).
rtext("f(X, _Y, Z, X, _, \"a\\n\", `bc`, 'd e') . ").
rtext("% c\ng(/* d */ A, [A|B], {B}, -(1), - 1, 'x\\ty') . ").
row(4, read_term/3, T-V, (rtext(Text), in_text(Text, S, read_term(S, T, [O])))) :- roption(O, V).

% GROUP 5: modules, search paths, engines, declarations, restraints.
row(5, default_module/2, L, findall(D, default_module(user, D), L)).
row(5, default_module/2, L, findall(D, default_module(lists, D), L)).
row(5, default_module/2, x, default_module(user, system)).
row(5, default_module/2, x, default_module(system, user)).
row(5, default_module/2, x, default_module(s13good_none, s13good_none)).
row(5, expand_file_search_path/2, P, (retractall(user:file_search_path(s13d, _)), assertz(user:file_search_path(s13d, '/s13/d')), expand_file_search_path(s13d(f), P))).
row(5, expand_file_search_path/2, P, expand_file_search_path(s13d(sub/f), P)).
row(5, expand_file_search_path/2, P, expand_file_search_path(plain, P)).
row(5, expand_file_search_path/2, P, expand_file_search_path('a/b.pl', P)).
row(5, engine_post/2, A-B, (engine_create(X-Y, (engine_fetch(X), engine_yield(first), engine_fetch(Y)), E), engine_post(E, one, A), engine_post(E, two, B))).
row(5, engine_post/2, A, (engine_create(X, engine_fetch(X), E), engine_post(E, p(_), A))).
row(5, engine_post/2, x, (engine_create(x, fail, E), \+ engine_post(E, t, _))).
row(5, noprofile/1, x, noprofile(s13good_np/0)).
row(5, noprofile/1, x, noprofile((s13good_np/1, s13good_np/2))).
row(5, (volatile)/1, x, volatile(s13good_vol/1)).
row(5, (volatile)/1, V, (volatile(s13good_vol/2), predicate_property(s13good_vol(_, _), P), P == (volatile), V = P)).
row(5, non_terminal/1, x, non_terminal(s13good_nt//0)).
row(5, non_terminal/1, V, (non_terminal(s13good_nt2//1), ( predicate_property(s13good_nt2(_, _, _), non_terminal) -> V = yes ; V = no ))).
row(5, answer_count_restraint/0, x, answer_count_restraint).
row(5, radial_restraint/0, x, radial_restraint).

% helpers of group 2
utc_s13(date(2020, 3, 1, 4, 5, 6, 0, 'UTC', -)).
append3(A, B, C, _, _, L) :- append([A, B, C], L).
succ_all(A, A, A, A, A, A).
succ_all(A, A, A, A, A, A, A).
f(A, B, C, D, r(A, B, C, D)).
g(Z, A, B, C, D, E, F, r(Z, A, B, C, D, E, F)).
