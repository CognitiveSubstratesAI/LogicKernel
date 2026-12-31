% S13GOOD4 rows 20: home library: strings, intercept, solution_sequences, charsio, codesio, macros.
:- s13g2_use(strings).
:- use_module(library(strings)).
:- s13g2_use(intercept).
:- s13g2_use(solution_sequences).
:- s13g2_use(charsio).
:- s13g2_use(codesio).
:- s13g2_use(macros).
:- use_module(library(macros)).
:- s13g2_use(lists).
:- discontiguous row/1, row/2.

mk.
it(1). it(2). it(3). it(2). it(1).
pr(a-1). pr(b-2). pr(a-3). pr(c-0). pr(b-1).

row(dedent_lines("  a\n    b\n  c", S, []), S).
row(dedent_lines("\ta\n\tb", S, [tab(8)]), S).
row(dedent_lines("..a\n..b", S, [chars(".")]), S).
row(indent_lines("> ", "a\nb\n\nc", S), S).
row(indent_lines([_]>>true, "> ", "a\nb", S), S).
row(indent_lines("  ", "", S), S).
row(string_lines(S, ["a","b",""]), S).
row(string_lines("a\r\nb\n", L), L).
row(string_lines("", L), L).
row(interpolate_string("x={X}, y={Y}", S, [X=1, Y=f(a,'B')], []), S).
row(interpolate_string("{X,q} {Y}", S, [X='a b', Y="s"], []), S).
row(interpolate_string("no vars {", S, [], []), S).
row(interp(S), S).
interp(S) :- Name = bob, N = 3, S = {|string(Name, N)||Hi {Name}, you have {N} items|}.
row(dedent(S), S).
dedent(S) :- {|string||
    line one
      line two
    |} = S.

row(intercept(send_signal(warn(1)), warn(X), format("got ~w~n", [X])), X).
row(intercept((send_signal(a), writeln(after)), a, writeln(caught)), ok).
row(intercept(send_signal(unhandled), other, true), ok).
row(intercept(send_silent_signal(unhandled), other, true), ok).
row(send_signal(nobody), ok).
row(send_silent_signal(nobody), ok).
row(intercept((send_signal(s(N)), writeln(N)), s(N), N = 5), N).
row(intercept(intercept((send_signal(x), send_signal(y)), x, writeln(inner)), y, writeln(outer)), ok).
row(intercept((member(M, [1,2]), send_signal(m(M))), m(Z), writeln(Z)), M).
row(intercept((send_signal(q), writeln(never)), q, fail), ok).
row(intercept((send_signal(q), writeln(rest)), q, writeln(cont), [context]), ok).
row(intercept_all(X, send_signal(v(1)), v(X), L), L).
row(intercept_all(X-Y, (member(Y, [a,b]), send_signal(v(Y))), v(X), L), L).
row(intercept_all(t, (send_signal(e), send_signal(e)), e, L), L).
row(nb_intercept_all(X, (member(Y, [a,b]), send_signal(v(Y)), fail ; true), v(X), L), L).

row(distinct(it(X)), X).
row(distinct(X, member(X-_, [a-1, b-2, a-3])), X).
row(reduced(it(X)), X).
row(reduced(X, member(X, [1,1,2,2,1]), []), X).
row(limit(2, it(X)), X).
row(limit(0, it(X)), X).
row(limit(infinite, it(X)), X).
row(offset(3, it(X)), X).
row(limit(2, offset(1, it(X))), X).
row(call_nth(it(X), 2), X).
row(call_nth(it(X), N), X-N).
row(call_nth(it(X), 0), X).
row(order_by([desc(X)], it(X)), X).
row(order_by([asc(K), desc(V)], pr(K-V)), K-V).
row(group_by(K, V, pr(K-V), Bag), K-Bag).
row(group_by(K, V, member(K-V, []), Bag), K-Bag).
row(limit(-1, true), ok).
row(offset(a, true), ok).
row(distinct(member(X, [X1, X2, f(Y), f(Z)])), X-X1-X2-Y-Z).

row(format_to_chars("~w and ~a", [f(x), y], C), C).
row(format_to_chars("~d", [3], C, T), C-T).
row(write_to_chars(f('A b', "s"), C), C).
row(write_to_chars(x, C, T), C-T).
row(atom_to_chars(f(x), C), C).
row(atom_to_chars(hello, C, T), C-T).
row(number_to_chars(1.5e10, C), C).
row(number_to_chars(-12, C, T), C-T).
row(read_from_chars("foo(X, Y, X)", T), T).
row(read_term_from_chars("a + B. ", T, [variable_names(V)]), T-V).
row((open_chars_stream("x. y.", S), read(S, A), read(S, B), read(S, C), close(S)), A-B-C).
row(with_output_to_chars((write(a), nl), C), C).
row(with_output_to_chars(member(X, [1,2]), C), X-C).
row(with_output_to_chars(format("hi"), C, T), C-T).
row(with_output_to_chars((current_output(Cu), write(Cu, z)), St, C, T), C-T).

row(format_to_codes("~w", [abc], C), C).
row(format_to_codes("~a~n", [x], C, T), C-T).
row(write_to_codes('A', C), C).
row(write_to_codes("s", C, T), C-T).
row(write_term_to_codes('A b'+[1], C, [quoted(true)]), C).
row(write_term_to_codes(f('$VAR'(1), 'X'), C, T, [numbervars(true), quoted(true)]), C-T).
row(read_from_codes(`p(1,"two",'Three')`, T), T).
row(read_from_codes(``, T), T).
row(read_term_from_codes(`g(X, _Y)`, T, [variable_names(V), singletons(Sg)]), T-V-Sg).
row((open_codes_stream(`abc`, S), get_char(S, A), peek_code(S, B), read_term(S, C, []), close(S)), A-B-C).
row(with_output_to_codes(writeq('a b'), C), C).
row(with_output_to_codes(print([x]), C, T), C-T).
row(with_output_to_codes(write(Q, q), Q, C, T), C-T).
row(with_output_to_codes(fail, C), C).
row(with_output_to_codes(throw(oops), C), C).

:- multifile user:max_width/1.
#define(max_width, 100).
#define(area(X), X*X).
#define(twice(G), (G, G)).
#define(name, "lk").
w(X) :- X = #max_width.
a(X) :- Y = 3, X is #area(Y).
tw :- #twice(writeln(again)).
nm(N) :- N = #name.
h(#max_width, ok).
row(w(X), X).
row(a(X), X).
row(tw, ok).
row(nm(N), N).
row(h(100, R), R).
