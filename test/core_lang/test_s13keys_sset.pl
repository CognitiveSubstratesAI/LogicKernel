% S13KEYS2: the keys of set_stream/2 (pl-file.c ss_info, set_stream, 11.1.0) and of '$get_clause_attribute'/3 (pl-proc.c). Each row t_Id(R) answers
% the list of the results of its goals: yes(Goal), no, or the formal part of the error; a stream, a clause or another blob is its type.
:- dynamic f/1, g/1.
f(1). f(X) :- g(X).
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
sets(_, [], []).
sets(S, [A|T], [set_stream(S, A)|T1]) :- sets(S, T, T1).
in(S) :- open_string("abc\ndef\n", S).
out(S) :- open_null_stream(S).
file(S) :- tmp_file(s13keys, F), open(F, write, S).
% every wrong value and every value of the attributes, then the property
i(As, P, R) :- in(S), sets(S, As, Gs), a(Gs, L), r(stream_property(S, P), Q), close(S), format(atom(R), "~q", [L-Q]).
o(As, P, R) :- out(S), sets(S, As, Gs), a(Gs, L), r(stream_property(S, P), Q), close(S), format(atom(R), "~q", [L-Q]).

t_fact(R) :-
    nth_clause(f(_), 1, A), nth_clause(f(_), 2, B),
    t(['$get_clause_attribute'(A, fact, on), '$get_clause_attribute'(A, fact, true), '$get_clause_attribute'(A, fact, _),
       '$get_clause_attribute'(A, fact, 1), '$get_clause_attribute'(B, fact, off), '$get_clause_attribute'(B, fact, false),
       '$get_clause_attribute'(B, fact, _), clause_property(A, fact), clause_property(B, fact)], R).
t_erased(R) :-
    nth_clause(f(_), 1, A),
    t(['$get_clause_attribute'(A, erased, off), '$get_clause_attribute'(A, erased, false), '$get_clause_attribute'(A, erased, _),
       '$get_clause_attribute'(A, erased, on), clause_property(A, erased)], R).
t_attribute(R) :-
    out(S), t([set_stream(S, _), set_stream(S, 1), set_stream(S, alias), set_stream(S, nokey(1)), set_stream(S, alias(a, b)), set_stream(S, "s"),
               set_stream(_, tty(true)), set_stream(nostream, tty(true)), set_stream(1, tty(true)), set_stream(_, nokey(1)), set_stream(f(x), tty(true))], R).
t_closed(R) :- out(S), close(S), t([set_stream(S, tty(true)), set_stream(S, alias(x)), set_stream(S, eof_action(reset)), set_stream(S, nokey(1))], R).
t_alias(R) :- o([alias(_), alias(1), alias("x"), alias(s13_a)], alias(_), R).
t_buffer(R) :- o([buffer(_), buffer(1), buffer(none), buffer(full), buffer(line)], buffer(_), R).
t_buffer_false(R) :- o([buffer(false)], buffer(_), R).
t_buffer_size(R) :- o([buffer_size(_), buffer_size(0), buffer_size(-1), buffer_size(a), buffer_size(2.0), buffer_size(4294967296), buffer_size(8192)], buffer_size(_), R).
t_eof_action(R) :- i([eof_action(_), eof_action(1), eof_action(none), eof_action(error), eof_action(eof_code), eof_action(reset)], eof_action(_), R).
t_eof_action_out(R) :- o([eof_action(1), eof_action(none), eof_action(error)], eof_action(_), R).
t_type(R) :- o([type(_), type(1), type(none), type(text), type(binary)], type(_), R).
t_type_enc(R) :- o([encoding(utf8), type(binary)], encoding(_), R).
t_type_text(R) :- o([type(binary), type(text)], type(_), R).
t_close_on_abort(R) :- o([close_on_abort(_), close_on_abort(1), close_on_abort(on), close_on_abort(off), close_on_abort(true), close_on_abort(false)], close_on_abort(_), R).
t_record_position(R) :- i([record_position(_), record_position(1), record_position(on), record_position(false)], position(_), R).
t_record_position_on(R) :- in(S), get_char(S, _), t([line_count(S, _), set_stream(S, record_position(true)), stream_property(S, position(_))], R).
t_line_position(R) :- out(S), t([set_stream(S, line_position(_)), set_stream(S, line_position(a)), set_stream(S, line_position(4294967296)), set_stream(S, line_position(7)), line_position(S, _),
    set_stream(S, line_position(-3)), line_position(S, _), set_stream(S, record_position(false)), set_stream(S, line_position(7))], R).
t_file_name(R) :- o([file_name(_), file_name(1), file_name(f(x)), file_name("s13 name")], file_name(_), R).
t_timeout(R) :- i([timeout(_), timeout(a), timeout(-1), timeout(infinite), timeout("1")], timeout(_), R).
t_timeout_float(R) :- i([timeout(1.5)], timeout(_), R).
t_timeout_neg(R) :- i([timeout(-1)], timeout(_), R).
t_timeout_big(R) :- i([timeout(1.0e30)], timeout(_), R).
t_tty(R) :- o([tty(_), tty(1), tty(yes), tty(true)], tty(_), R).
t_encoding(R) :- o([encoding(_), encoding(1), encoding(none), encoding(utf8), encoding('UTF-8'), encoding(iso_latin_1)], encoding(_), R).
t_encoding_bom(R) :- i([encoding(bom)], bom(_), R).
t_unicode_atoms(R) :- i([unicode_atoms(_), unicode_atoms(1), unicode_atoms(none), unicode_atoms(accept), unicode_atoms(error), unicode_atoms(reject)], unicode_atoms(_), R).
t_unicode_atoms_out(R) :- o([unicode_atoms(none)], unicode_atoms(_), R).
t_locale(R) :- o([locale(_), locale(1), locale(nolocale)], locale(_), R).
t_encoding_errors(R) :- i([encoding_errors(_), encoding_errors(1), encoding_errors(none), encoding_errors(error), encoding_errors(warning)], encoding_errors(_), R).
t_representation_errors(R) :- o([representation_errors(_), representation_errors(1), representation_errors(error), representation_errors(xml), representation_errors(prolog), representation_errors(unicode)], representation_errors(_), R).
% the mode is cleared before the value is looked at
t_representation_none(R) :- o([representation_errors(xml), representation_errors(none)], representation_errors(_), R).
t_write_errors(R) :- o([write_errors(_), write_errors(1), write_errors(none), write_errors(error), write_errors(ignore)], write_errors(_), R).
t_newline(R) :- o([newline(_), newline(1), newline(none), newline(detect), newline(dos), newline(posix)], newline(_), R).
t_newline_in(R) :- i([newline(detect)], newline(_), R).
t_close_on_exec(R) :- o([close_on_exec(_), close_on_exec(1), close_on_exec(true)], close_on_exec(_), R).
t_close_on_exec_file(R) :- file(S), t([set_stream(S, close_on_exec(true)), stream_property(S, close_on_exec(_)), set_stream(S, close_on_exec(false)), stream_property(S, close_on_exec(_))], R), close(S).
t_pair(R) :- in(I), out(O), stream_pair(P, I, O), t([set_stream(P, alias(x)), set_stream(P, line_position(1)), set_stream(P, tty(true)), stream_property(I, tty(_)), stream_property(O, tty(_)),
    set_stream(P, eof_action(reset)), stream_property(I, eof_action(_)), set_stream(P, write_errors(ignore)), stream_property(O, write_errors(_)), set_stream(P, type(none))], R).

go :- rows(L), forall(member(G, L), ( call(G, R) -> format("~w ~w~n", [G, R]) ; format("~w failed~n", [G]) )).
rows([t_fact, t_erased, t_attribute, t_closed, t_alias, t_buffer, t_buffer_false, t_buffer_size, t_eof_action, t_eof_action_out, t_type, t_type_enc, t_type_text,
      t_close_on_abort, t_record_position, t_record_position_on, t_line_position, t_file_name, t_timeout, t_timeout_float, t_timeout_neg, t_timeout_big, t_tty, t_encoding,
      t_encoding_bom, t_unicode_atoms, t_unicode_atoms_out, t_locale, t_encoding_errors, t_representation_errors, t_representation_none, t_write_errors, t_newline,
      t_newline_in, t_close_on_exec, t_close_on_exec_file, t_pair]).
