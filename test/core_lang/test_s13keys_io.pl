% S13KEYS2: the options of open/4 and close/2 (pl-file.c), write_term/2 and write_length/3 (pl-write.c), read_term/2 (pl-read.c) and the directives of format/2
% (pl-fmt.c), 11.1.0: every key with an unbound, a wrong and a right value, and what it does. Each row t_Id(R) answers the list of the results of its
% goals: the goal, no, or the formal part of the error; a stream or another blob is its type.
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
f(F) :- tmp_file(s13keys, F).
% open for writing with each of the options, then the answer or the error
ow([], []).
ow([Os|T], [A|TA]) :- f(F), catch(( open(F, write, S, Os), close(S), A = Os ), E, ( E = error(X, _), s(X, A) )), ow(T, TA).
w(L, R) :- ow(L, As), format(atom(R), "~q", [As]).
op(Mode, Os, Ps, R) :- f(F), open(F, write, S0), write(S0, 'abc'), close(S0), open(F, Mode, S, Os), findall(P, ( member(P, Ps), stream_property(S, P) ), L), close(S), s(L, L1), format(atom(R), "~q", [L1]).
all([type(_), reposition(_), alias(_), eof_action(_), buffer(_), close_on_abort(_), encoding(_), newline(_), bom(_), locale(_), unicode_atoms(_), encoding_errors(_), position(_), representation_errors(_),
    write_errors(_), timeout(_), tty(_), mode(_)]).

% the default encoding is that of the environment: the first row sets it.
t_setup(done) :- set_prolog_flag(encoding, utf8).
t_open_read(R) :- all(Ps), op(read, [], Ps, R).
t_open_write(R) :- all(Ps), op(write, [], Ps, R).
t_open_append(R) :- all(Ps), op(append, [], Ps, R).
t_open_update(R) :- all(Ps), op(update, [], Ps, R).
t_open_binary(R) :- all(Ps), op(read, [type(binary)], Ps, R).
t_open_type(R) :- w([[type(_)], [type(1)], [type(none)], [type(text)], [type(binary)], [type(binary), encoding(utf8)], [type(binary), encoding(octet)]], R).
t_open_bool(R) :- w([[reposition(maybe)], [close_on_abort(maybe)], [bom(maybe)], [wait(maybe)], [reposition], [bom], [reposition(_)]], R).
t_open_atom(R) :- w([[alias(1)], [alias(_)], [alias(user_input)], [alias], [eof_action(1)], [eof_action(none)], [buffer(1)], [buffer(none)], [buffer(line)], [encoding(1)], [encoding(none)], [newline(none)],
    [newline(detect)], [newline(1)], [newline(none), type(binary)], [lock(none)], [lock(maybe)], [lock(1)], [lock(write)], [lock(exclusive)], [unicode_atoms(none)], [encoding_errors(none)], [locale(1)], [locale(none)]], R).
t_open_create(R) :- w([[create(a)], [create([1])], [create([read, write])], [create([nokey])], [create([read|a])], [create([_])], [create([default])]], R).
t_open_mode(R) :- f(F), t([open(F, none, _), open(F, 1, _), open(F, _, _), open(_, read, _), open(1.0, read, _), open(F, read, _, a), open(F, read, _, [1]), open(F, read, _, [f(a, b)]), open('/no/such/dir', write, _)], R0),
    atomic_list_concat(L, F, R0), atomic_list_concat(L, 'FILE', R).
t_open_read_opts(R) :- op(read, [eof_action(reset), encoding(iso_latin_1), newline(detect), bom(false), unicode_atoms(accept), encoding_errors(error), close_on_abort(false), alias(s13_i)],
    [eof_action(_), encoding(_), newline(_), bom(_), unicode_atoms(_), encoding_errors(_), close_on_abort(_), alias(_)], R).
t_open_eof_bad(R) :- f(F), open(F, write, S0), close(S0), r(open(F, read, _, [eof_action(none)]), A), r(open(F, read, _, [buffer(none)]), B), ( B = open(_, _, _, _) -> B1 = opened ; B1 = B ), format(atom(R), "~q", [A-B1]).
t_open_bom(R) :- f(F), open(F, write, S, [encoding(utf8), bom(true)]), write(S, a), close(S), size_file(F, N), open(F, read, S1), r(stream_property(S1, bom(_)), A), read_string(S1, _, T), close(S1),
    open(F, read, S2, [bom(false), encoding(utf8)]), read_string(S2, _, T2), string_length(T2, N2), close(S2), format(atom(R), "~q", [[N, A, T, N2]]).
t_close(R) :- open_null_stream(S), t([close(S, [force(maybe)]), close(S, [nokey(1)]), close(S, a), close(_, []), close(nostream, []), close(1, [])], R).
t_close_force(R) :- open_null_stream(S), t([close(S, [force(true)]), close(S, [force(true)])], R).

wt(T, Os, R) :- catch(( with_output_to(string(R0), write_term(T, Os)) -> true ; R0 = no ), E, ( E = error(X, _), s(X, R0) )), R = R0.
wts(_, [], []).
wts(T, [Os|L], [A|B]) :- wt(T, Os, A), wts(T, L, B).
wr(T, L, R) :- wts(T, L, As), format(atom(R), "~q", [As]).
t_write_bool(R) :- findall([O], ( member(K, [quoted, quote_non_ascii, pattern_syntax_solo, ignore_ops, portable, dotlists, brace_terms, numbervars, portray, portrayed, character_escapes, character_escapes_unicode,
    partial, cycles, nl, fullstop, no_lists]), O =.. [K, maybe] ), L), wr(a, L, R).
t_write_wrong(R) :- wr(a, [[max_depth(a)], [max_text(a)], [module(1)], [back_quotes(1)], [back_quotes(none)], [attributes(1)], [attributes(none)], [priority(a)], [priority(-1)], [priority(1201)], [spacing(1)],
    [spacing(none)], [blobs(1)], [blobs(none)], [variable_names(a)], [variable_names([a])], [variable_names([1=_])], [integer_format(1)], [float_format(1)], [max_depth(_)], [quoted(_)], [quoted], [max_depth], a, [f(a, b)], [1], [quoted=true], [nokey(1)]], R).
t_write_values(R) :- wr(f('A b', [1, 2, 3], {x, y}, 'a\nb', - 1, 1-(-1), '$VAR'(1), "s", 1.5, a:-b), [[], [quoted(true)], [ignore_ops(true)], [dotlists(true)], [brace_terms(true), ignore_ops(true)], [numbervars(true)],
    [quoted(true), character_escapes(false)], [spacing(next_argument)], [max_depth(3)], [no_lists(true)], [integer_format("~D")], [float_format('~3f')], [priority(0)], [portable(true), quoted(true)], [nl(true)], [fullstop(true)],
    [fullstop(true), nl(true)], [partial(true)], [max_text(1)], [quoted(true), no_lists(true)]], R).
t_write_priority(R) :- wr((a:-b, c), [[priority(1200)], [priority(1199)], [priority(999)], [spacing(next_argument)]], R).
t_write_names(R) :- T = g(X, Y, X), wr(T, [[variable_names(['X'=X, 'Y'=Y])], [variable_names(['X'=X, 'Y'=Y]), quoted(true)], [variable_names(['x y'=X])], [variable_names([_=X])]], R).
t_write_truncated(R) :- with_output_to(string(A), write_term([1, 2, 3, 4, 5, 6], [max_depth(3), truncated(T1)])), with_output_to(string(B), write_term(a, [max_depth(3), truncated(T2)])), format(atom(R), "~q", [[A, T1, B, T2]]).
t_write_length(R) :- t([write_length(abc, _, []), write_length('a b', _, [quoted(true)]), write_length(abc, _, [max_length(2)]), write_length(abc, _, [max_length(a)]), write_length(abc, _, [quoted(maybe)]), write_length(abc, _, a)], R).

rt(Text, Os, R) :- open_string(Text, S), catch(( read_term(S, T, Os) -> R0 = T-Os ; R0 = no ), E, ( E = error(X, _) -> R0 = X ; R0 = E )), close(S), copy_term(R0, R1), numbervars(R1, 0, _), R = R1.
rts(_, [], []).
rts(Text, [Os|L], [A|B]) :- rt(Text, Os, A), rts(Text, L, B).
rr(Text, L, R) :- rts(Text, L, As), format(atom(R), "~q", [As]).
t_read_wrong(R) :- rr("a. ", [[variable_names(a)], [character_escapes(maybe)], [var_prefix(maybe)], [double_quotes(none)], [double_quotes(1)], [module(1)], [syntax_errors(1)], [back_quotes(none)], [cycles(maybe)], [dotlists(maybe)],
    [unicode_atoms(none)], [blob(none)], [blob(1)], [term_position(a)], [subterm_positions(a)], [comments(a)], [singletons(a)], [variables(a)], a, [variables], [cycles], [1], [nokey(1)], [module(nomodule)]], R).
t_read_values(R) :- rr("f(X, Y, X, \"s\", `c`, _Z, 'a\\nb'). % c\n", [[], [variable_names(_)], [variables(_)], [singletons(_)], [double_quotes(atom)], [double_quotes(codes)], [double_quotes(chars)], [back_quotes(string)], [back_quotes(codes)],
    [subterm_positions(_)], [comments(_)], [character_escapes(false)], [var_prefix(true)]], R).
t_read_position(R) :- open_string("\n  a(b). ", S), read_term(S, T, [term_position(P)]), format(atom(R), "~q", [T-P]).
t_read_error(R) :- rr("a b. c. ", [[], [syntax_errors(error)], [syntax_errors(fail)], [syntax_errors(quiet)], [syntax_errors(dec10)]], R).
t_read_dotlists(R) :- rr("'[|]'(a,[]). ", [[dotlists(true)], [dotlists(false)]], R).

ft([], []).
ft([F-As|L], [A|B]) :- catch(( with_output_to(string(A0), format(F, As)) -> true ; A0 = no ), E, ( E = error(X, _), s(X, A0) )), A = A0, ft(L, B).
fr(L, R) :- ft(L, As), format(atom(R), "~q", [As]).
t_format_values(R) :- fr(["~a"-[x], "~w"-['A'], "~q"-['A'], "~p"-[x], "~d"-[1234567], "~2d"-[1234567], "~D"-[1234567], "~2D"-[1234567], "~e"-[1.5], "~3e"-[1.5], "~f"-[1.5], "~0f"-[1.5], "~g"-[1.5], "~2f"-[1r3], "~h"-[1.5], "~8r"-[100],
    "~16R"-[255], "~s"-[[97, 98]], "~s"-["ab"], "~c"-[97], "~3c"-[97], "~n"-[], "~2n"-[], "~~"-[], "~i~w"-[a, b], "~*c"-[3, 97], "~`xt~10|"-[], "~w~t~10|~w"-[a, b], "~t~w~10|"-[a], "~t~w~t~11|"-[a], "~w~t~w~5+~w"-[a, b, c], "~r"-[1]], R).
t_format_wrong(R) :- fr(["~a"-[1], "~a"-[_], "~a"-[f(x)], "~d"-[a], "~d"-[1.0], "~d"-[_], "~D"-[a], "~e"-[a], "~f"-[a], "~g"-[a], "~s"-[a], "~s"-[1], "~c"-[a], "~c"-[-1], "~r"-[a], "~8r"-[a], "~1r"-[1], "~37r"-[1], "~y"-[1], "~w"-[], "~w"-[a, b], "~*c"-[a, 97],
    "~"-[], "~w"-a, "a~n"-a, "~i"-[], "~*d"-[-1, 5], "~h"-[a]], R).
t_format_limit(R) :- fr(["~-a"-[x], "~99999999999d"-[1], "~1000001d"-[1], "~1000001f"-[1], "~-1f"-[1], "~1000001c"-[97], "~1000001n"-[], "~1000001s"-["a"], "~1000001|"-[], "~a~1000000+~1+"-[x], "~200I"-[1], "~-1I"-[1], "~I"-[1234567],
    "~3I"-[1234567], "~W"-[a], "~W"-[a, [quoted(maybe)]], "~W"-['A', [quoted(true)]], "~@"-[], "~@"-[fail], "~@"-[write(x)], "~N"-[], "a~Nb"-[], "~k"-['A'], "~ia"-[x]], R).
t_format_sink(R) :- t([format(nostream, "a", []), format(atom(1), "a", []), format(nosink(_), "a", []), format(_, "a", []), format(atom(_), "a", []), format(string(_), "a", []), format(codes(_), "a", []), format(codes(_, _), "a", []), format(chars(_), "a", []),
    format(1, "a", []), format(atom(_), _, []), format(atom(_), f(x), []), format(atom(_), 1, [])], R).

go :- rows(L), forall(member(G, L), ( call(G, R) -> format("~w ~w~n", [G, R]) ; format("~w failed~n", [G]) )).
rows([t_setup, t_open_read, t_open_write, t_open_append, t_open_update, t_open_binary, t_open_type, t_open_bool, t_open_atom, t_open_create, t_open_mode, 
      t_open_read_opts, t_open_eof_bad, t_open_bom, t_close, t_close_force, t_write_bool, t_write_wrong, t_write_values, t_write_priority, t_write_names, 
      t_write_truncated, t_write_length, t_read_wrong, t_read_values, t_read_position, t_read_error, t_read_dotlists, t_format_values, t_format_wrong, t_format_limit, 
      t_format_sink]).
