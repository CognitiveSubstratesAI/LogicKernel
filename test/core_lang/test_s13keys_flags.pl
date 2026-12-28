% S13KEYS2: the setter functions of the Prolog flags (pl-prologflag.c setDoubleQuotes ... setTheme), 11.1.0: every value, an unbound value, a number and a
% wrong atom. Each row t_Id(R) answers the list of the results.
a([], []).
a([G|T], [A|TA]) :- r(G, A), a(T, TA).
r(G, A) :- catch(( G -> A0 = G ; A0 = no ), E, ( E = error(F, _) -> A0 = F ; A0 = E )), s(A0, A).
s(X, '_') :- var(X), !.
s(X, T) :- blob(X, T), T \== text, T \== reserved_symbol, !.
s(X, Y) :- compound(X), !, X =.. [F|As], ss(As, Bs), Y =.. [F|Bs].
s(X, X).
ss([], []).
ss([H|T], [A|B]) :- s(H, A), ss(T, B).
t(Gs, R) :- a(Gs, As), format(atom(R), "~q", [As]).
% the flag is set to each value and read back; the old value is put back
fl(K, Vs, R) :- current_prolog_flag(K, Old), append(Vs, [nosuchvalue, 1, "s", f(x), _], Ws), fv(Ws, K, L), catch(set_prolog_flag(K, Old), _, true), format(atom(R), "~q", [L]).
fv([], _, []).
fv([V|T], K, [A|B]) :- catch(( set_prolog_flag(K, V), current_prolog_flag(K, A0) ), E, ( E = error(X, _), s(X, A0) )), A = A0, fv(T, K, B).
t_double_quotes(R) :- fl(double_quotes, [codes, chars, atom, string], R).
t_back_quotes(R) :- fl(back_quotes, [codes, chars, string, symbol_char], R).
t_rational_syntax(R) :- fl(rational_syntax, [natural, compatibility], R).
t_var_tag(R) :- fl(var_tag, [attvar, #, dict, error, warning], R).
t_unknown_option(R) :- fl(unknown_option, [ignore, warning, error], R).
t_on_error(R) :- fl(on_error, [print, halt, status], R).
t_on_warning(R) :- fl(on_warning, [print, halt, status], R).
t_file_name_case_handling(R) :- fl(file_name_case_handling, [case_sensitive, case_preserving, case_insensitive], R).
t_write_attributes(R) :- fl(write_attributes, [ignore, dots, write, portray], R).
t_access_level(R) :- fl(access_level, [user, system], R).
t_occurs_check(R) :- fl(occurs_check, [false, true, error], R).
t_gc_code(R) :- fl(gc_code, [false, clause, procedure, module], R).
t_incomparable(R) :- fl(incomparable, [arbitrary, error], R).
t_encoding(R) :- fl(encoding, [utf8, octet, iso_latin_1], R).
t_unicode_atoms(R) :- fl(unicode_atoms, [accept, error, reject], R).
t_stream_type_check(R) :- fl(stream_type_check, [false, loose, true], R).
t_autoload(R) :- fl(autoload, [false, explicit, user, user_or_explicit, true], R).
t_unknown(R) :- '$set_source_module'(Old, s13_fm), t([set_prolog_flag(s13_fm:unknown, fail), current_prolog_flag(s13_fm:unknown, _), set_prolog_flag(s13_fm:unknown, warning), current_prolog_flag(s13_fm:unknown, _),
    set_prolog_flag(s13_fm:unknown, error), current_prolog_flag(s13_fm:unknown, _), set_prolog_flag(s13_fm:unknown, none), set_prolog_flag(s13_fm:unknown, 1), set_prolog_flag(s13_fm:unknown, _),
    set_prolog_flag(system:unknown, fail)], R), '$set_source_module'(_, Old).
t_var_prefix(R) :- '$set_source_module'(Old, s13_fm), fv([true, '_', '$', '?', false, '.', '`', a, ab, '', 1, _], var_prefix, L), set_prolog_flag(var_prefix, false), '$set_source_module'(_, Old), format(atom(R), "~q", [L]).
t_effect(R) :- set_prolog_flag(occurs_check, true), ( X = f(X) -> A = yes ; A = no ), set_prolog_flag(occurs_check, error), catch(( Y = f(Y) -> B = yes ; B = no ), error(E, _), ( E =.. [B|_] )), set_prolog_flag(occurs_check, false),
    set_prolog_flag(unknown_option, error), r(write_length(a, _, [nokey(1)]), C), r(message_queue_create(_, [nokey(1)]), D), set_prolog_flag(unknown_option, ignore), r(message_queue_create(_, [nokey(1)]), F),
    set_prolog_flag(incomparable, error), r(compare(_, 1.0, nan), G), set_prolog_flag(incomparable, arbitrary), format(atom(R), "~q", [[A, B, C, D, F, G]]).

go :- rows(L), forall(member(G, L), ( call(G, R) -> format("~w ~w~n", [G, R]) ; format("~w failed~n", [G]) )).
rows([t_double_quotes, t_back_quotes, t_rational_syntax, t_var_tag, t_unknown_option, t_on_error, t_on_warning, t_file_name_case_handling,
      t_write_attributes, t_access_level, t_occurs_check, t_gc_code, t_incomparable, t_encoding, t_unicode_atoms, t_stream_type_check, t_autoload, t_unknown, 
      t_var_prefix, t_effect]).
