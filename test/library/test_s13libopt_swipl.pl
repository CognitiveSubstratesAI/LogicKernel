% ORIGINAL: library files answer as in swipl's installation, whose .qlf files are compiled with optimise, optimise_debug and
% library(apply_macros) (test_s13libopt_swipl.jl; S13LIBOPT). s13libopt_gen.sh writes both expected files.

s13_show(Goal, Line) :-
    (   catch(Goal, E, true)
    ->  ( nonvar(E) -> R = raised(E) ; R = true(Goal) )
    ;   R = false
    ),
    copy_term(R, C),
    numbervars(C, 0, _),
    with_output_to(string(Line), write_term(C, [quoted(true), numbervars(true)])).

% a user file: compiled with the session's flags, also after library files were loaded from source
s13_user_text("s13_g(a) --> \"x\".
s13_p(C, L) :- phrase(s13_g(C), L).
s13_m(L) :- maplist(atom, L).
s13_a(X, Y) :- Y is X + 1.
").
s13_opt_text(":- set_prolog_flag(optimise, true).
s13_om(L) :- maplist(atom, L).
").

s13_load(Name, Text) :-
    setup_call_cleanup(
        open_string(Text, In),
        load_files(Name, [stream(In)]),
        close(In)).

s13_user :-
    s13_user_text(T1),
    s13_load(s13_user_file, T1),
    s13_opt_text(T2),
    s13_load(s13_opt_file, T2).

t(t01, L) :- s13_show(comma_list(_, foo), L).
t(t02, L) :- s13_show(semicolon_list(_, foo), L).
t(t03, L) :- s13_show(hex_bytes("ab", foo), L).
t(t04, L) :- s13_show(comma_list((a,b,c), _), L).
t(t05, L) :- s13_show(clause(prolog_code:comma_list(_, _), _), L).
t(t06, L) :- s13_show(with_output_to(string(_), portray_clause((h(X) :- p(X, _)))), L).
t(t07, L) :- s13_show(aggregate_all(max(X), member(X, [1, a]), _), L).
t(t08, L) :- s13_show((current_prolog_flag(optimise, _Opt), current_prolog_flag(generate_debug_info, _Gen)), L).
t(t09, L) :- s13_user, s13_show(s13_p(_, foo), L).
t(t10, L) :- s13_show((clause(s13_m(_), _B1), clause(s13_om(_), _B2)), L).
t(t11, L) :- s13_show(s13_a(a, _), L).
t(t12, L) :- s13_show(predicate_property(prolog_code:comma_list(_, _), number_of_clauses(_)), L).
