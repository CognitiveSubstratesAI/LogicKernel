% ORIGINAL: one line per message term of s13oddtop_msg_terms.pl: the lines translate_message//1 gives and the text
% print_message_lines/3 writes of them (s13oddtop_msg_gen.pl runs it on swipl, test_s13oddtop_7_swipl.jl on the kernel).
% the flag the toplevel's start creates; the kernel's rows run in a database that no toplevel started
:- (   current_prolog_flag(toplevel_extra_white_line, _) -> true
   ;   create_prolog_flag(toplevel_extra_white_line, true, [])
   ).

msg_line(N, Line) :-
    msg_term(N, Name, Term),
    msg_out(Term, R),
    format(string(Line), "~w ~w ~w", [N, Name, R]).

msg_out(Term, R) :-
    catch(msg_try(Term, R0), E, (R0 = ex(E0), msg_ball(E, E0))),
    !,
    msg_string(R0, R).
msg_out(_, "fail").

msg_ball(error(F, _), F) :- !.
msg_ball(E, E).

msg_try(Term, text(Lines, Text)) :-
    copy_term(Term, T),
    phrase('$messages':translate_message(T), Lines),
    with_output_to(string(Text), print_message_lines(current_output, kind(error), Lines)).

msg_string(R0, S) :-
    copy_term(R0, R, _),
    term_variables(R, Vs),
    msg_bind(Vs, 0),
    format(string(S0), "~W", [R, [quoted(true), numbervars(true)]]),
    split_string(S0, "\n", "", Parts),
    atomics_to_string(Parts, "\\n", S).

msg_bind([], _).
msg_bind(['$VAR'(N)|Vs], N) :- N1 is N + 1, msg_bind(Vs, N1).
