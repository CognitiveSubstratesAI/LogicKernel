% S13READ: what src/pl-read.jl did not do as pl-read.c: the conversion table under the flag char_conversion, a variable name as a
% functor under allow_variable_name_as_functor, the source location kept over a read from text. Expected values: swipl 10.1.20's.
:- dynamic(s13read_loc/2).
:- discontiguous(check/1).
s13read_note(Id) :- ( source_location(_, L) -> true ; L = none ), assertz(s13read_loc(Id, L)).
:- s13read_note(before).
:- term_to_atom(_, 'foo(a)'), s13read_note(term_to_atom).
:- atom_to_term('foo(A)', _, _), s13read_note(atom_to_term).
:- term_string(_, "foo(a)"), s13read_note(term_string).
:- catch(term_to_atom(_, 'foo('), _, true), s13read_note(syntax_error).
:- catch(term_to_atom(_, '/* foo'), _, true), s13read_note(open_comment).
:- catch(term_to_atom(_, 'a, \'foo'), _, true), s13read_note(open_quoted).

s13read_is(Id, Got, Want) :- ( Got == Want -> true ; write(Id-Got), nl, fail ).

% read Text with the flag on; the flag is off again afterwards
s13read_with(Flag, Text, R) :-
    set_prolog_flag(Flag, true),
    catch(( term_to_atom(T, Text), R = T ), error(E, _), R = E),
    set_prolog_flag(Flag, false).

% a quoted name is an operator only if it must be written with quotes: 'a.b' without the flag, not with it
:- op(700, xfx, 'a.b').
s13read_dot('1 \'a.b\' 2').
s13read_dot('1 a.b 2').

check(location) :-
    findall(I-L, s13read_loc(I, L), Ls),
    s13read_is(location, Ls,
        [before-6, term_to_atom-7, atom_to_term-8, term_string-9, syntax_error-10, open_comment-11, open_quoted-12]).

% unquoted characters and 0'c are converted; quoted text is not
check(conversion) :-
    char_conversion(&, b),
    s13read_with(char_conversion, 'f(&, a&, 0\'&, "&", \'&\', [c&d], \'x\'\'&\')', T),
    char_conversion(&, &),
    s13read_is(conversion, T, f(b, ab, 98, "&", &, [cbd], 'x\'&')).

% without the flag the table is not used
check(conversion_off) :-
    char_conversion(&, b),
    catch(term_to_atom(T, 'f(&)'), _, T = error),
    char_conversion(&, &),
    s13read_is(conversion_off, T, f(&)).

check(var_functor) :-
    s13read_with(allow_variable_name_as_functor, 'Foo(a, _bar(b))', T),
    s13read_is(var_functor, T, 'Foo'(a, '_bar'(b))).

% only a `(` right behind the name makes it a functor
check(var_functor_blank) :-
    s13read_with(allow_variable_name_as_functor, 'Foo (a)', E),
    s13read_is(var_functor_blank, E, syntax_error(operator_expected)).

check(var_functor_off) :-
    catch(term_to_atom(_, 'Foo(a)'), error(E, _), true),
    s13read_is(var_functor_off, E, syntax_error(operator_expected)).

check(dot_op) :-
    findall(T, (s13read_dot(A), s13read_with(allow_dot_in_atom, A, T)), Ts),
    s13read_is(dot_op, Ts, [syntax_error(operator_expected), 'a.b'(1, 2)]).

check(dot_op_off) :-
    s13read_dot(A), !,
    term_to_atom(T, A),
    s13read_is(dot_op_off, T, 'a.b'(1, 2)).

% \<newline> followed by layout inside a quoted text is read as in ISO Prolog without the flag iso, with one warning per place;
% its location is the character behind the newline
:- dynamic(s13read_msg/1).
:- dynamic(s13read_gc/0).
:- multifile(user:message_hook/3).
user:message_hook(error(syntax_error(swi_backslash_newline), _), warning, _) :- s13read_gc, garbage_collect, fail.
user:message_hook(error(syntax_error(swi_backslash_newline), L), warning, _) :- assertz(s13read_msg(L)).

s13read_newline(Text, T-Ls) :-
    retractall(s13read_msg(_)),
    term_to_atom(T, Text),
    findall(L, s13read_msg(L), Ls).

check(newline_warning) :-
    s13read_newline('f(\'a\\\n  b\', "c\\\n\td")', R),
    s13read_is(newline_warning, R,
        f(ab, "cd")-[string("f('a\\\n  b', \"c\\\n\td\") . ", 5), string("f('a\\\n  b', \"c\\\n\td\") . ", 15)]).

% no layout skipped, or an empty line behind it: no warning, and one
check(newline_no_warning) :-
    s13read_newline('\'a\\\nb\'', R1),
    s13read_newline('\'a\\\n  \n b\'', T-Ls),
    length(Ls, N),
    s13read_is(newline_no_warning, R1/T/N, (ab-[])/'a\n b'/1).

check(newline_iso) :-
    set_prolog_flag(iso, true),
    s13read_newline('\'a\\\n  b\'', R),
    set_prolog_flag(iso, false),
    s13read_is(newline_iso, R, 'a  b'-[]).

% an error behind the warning is still placed at the start of its token
check(newline_error) :-
    catch(term_to_atom(_, '1 \'a\\\n  b\''), error(E, L), true),
    s13read_is(newline_error, E-L, syntax_error(operator_expected)-string("1 'a\\\n  b' . ", 1)).

% a garbage collection in the middle of a read (here in the warning's hook) moves what is read already
s13read_waste :- length(L, 5000), L = [_|_].

check(collected_in_read) :-
    s13read_waste,
    assertz(s13read_gc),
    s13read_newline('f([a, g(X)|h(Y)], k(X, "s"), {p(Y)}, \'x\\\n  y\', [X, Y, 1.5], r(Y))', T-Ls),
    retractall(s13read_gc),
    length(Ls, N),
    T = f([A, G|H], K, B, XY, [X1, Y1, F], R),
    s13read_is(collected_in_read, [A, G, H, K, B, XY, F, R, N],
        [a, g(X1), h(Y1), k(X1, "s"), {p(Y1)}, xy, 1.5, r(Y1), 1]),
    var(X1), var(Y1), X1 \== Y1.

% a term that does not fit the stacks raises: a list, a nested compound
s13read_limit(Text, R) :-
    current_prolog_flag(stack_limit, Old),
    set_prolog_flag(stack_limit, 1000000),
    catch(( term_to_atom(_, Text), R = read ), error(E, _), ( functor(E, R, _) )),
    set_prolog_flag(stack_limit, Old).

check(no_room) :-
    length(L, 200000), maplist(=(a), L), atomic_list_concat(L, ',', A0),
    atomic_list_concat(['[', A0, ']'], List),
    length(O, 100000), maplist(=('f('), O), atomic_list_concat(O, Open),
    length(C, 100000), maplist(=(')'), C), atomic_list_concat(C, Close),
    atomic_list_concat([Open, a, Close], Nested),
    garbage_collect,
    s13read_limit(List, R1),
    s13read_limit(Nested, R2),
    s13read_is(no_room, R1/R2, resource_error/resource_error).

% the errors of a variable tag are raised: the option syntax_errors does not reach them, as it does duplicate_key
s13read_tag(Mode, Text, R) :-
    current_prolog_flag(var_tag, Old),
    set_prolog_flag(var_tag, Mode),
    open_string(Text, S),
    catch(( read_term(S, _, [syntax_errors(quiet)]) -> R = read ; R = failed ), error(R, _), true),
    close(S),
    set_prolog_flag(var_tag, Old).

check(tag_errors) :-
    findall(R,
        ( member(M-Text,
              [ error-"_{a:1}. ", dict-"t{a:1,a:2}. ", attvar-"f(X{a:1}, X{a:2}). ", attvar-"f(X{= : 1}, X{= : 2}). ",
                attvar-"f(X{a:1}, X{= : 2}). ", attvar-"f(X{= : 1}, X{a:2}). ", attvar-"X{= : 1, a:2}. " ]),
          s13read_tag(M, Text, R) ),
        Rs),
    s13read_is(tag_errors, Rs,
        [ syntax_error(var_tag), failed, syntax_error(duplicate_attribute), syntax_error(duplicate_label_value),
          syntax_error(label_on_attvar), syntax_error(attvar_on_label), syntax_error(label_on_attvar) ]).

% operator_clash is at the end of the operator's name: upstream adds the strlen() of the atom's text, stored as ISO Latin-1 or wide characters
s13read_clash(Text, P) :-
    catch(( term_to_atom(_, Text), P = none ), error(syntax_error(E), string(_, C)), P = E-C).

check(clash_place) :-
    op(700, xfx, s13read_isx), op(700, xfx, '\u00E9'), op(700, xfx, '\u2192'), op(700, fx, '\u00F1andu'),
    maplist(s13read_clash,
        [ 'a s13read_isx b s13read_isx c', 'a \u00E9 b \u00E9 c', '\u00F1andu \u00F1andu a',
          'a \u2192 b \u2192 c', 'a \u2192 b \u2192 c \u2192 d' ],
        Ps),
    op(0, xfx, s13read_isx), op(0, xfx, '\u00E9'), op(0, xfx, '\u2192'), op(0, fx, '\u00F1andu'),
    s13read_is(clash_place, Ps,
        [operator_clash-12, operator_clash-2, operator_clash-3, operator_clash-2, operator_clash-6]).

% a block as an operator: its term has the block's name, the block first
check(block_op_name) :-
    op(200, xfy, []), op(200, xfy, {}),
    findall(L,
        ( member(A, ['a [] b', 'a [x] b', 'a [x|y] b', 'a {} b', 'a {x} b', 'a [x] b {y} c']),
          term_to_atom(T, A), T =.. L ),
        Ls),
    op(0, xfy, []), op(0, xfy, {}),
    s13read_is(block_op_name, Ls,
        [ [[], a, b], [[], [x], a, b], [[], [x|y], a, b], [{}, a, b], [{}, {x}, a, b],
          [[], [x], a, '{}'({y}, b, c)] ]).

% read_clause/3 after a syntax error it reported: without a term_position option of the caller the clause after it fails when a comment
% hook is defined, with the option or without the hook it is read
:- dynamic s13read_on/0.
:- multifile prolog:comment_hook/4.
prolog:comment_hook([_-Text], _, _, _) :- s13read_on, nb_setval(s13read_hook, Text).

s13read_again(Text-Opts, R) :-
    nb_setval(s13read_hook, none),
    open_string(Text, S),
    ( read_clause(S, T, Opts) -> R0 = T ; R0 = failed ),
    close(S),
    nb_getval(s13read_hook, H),
    R = R0/H.

check(clause_again) :-
    assertz(s13read_on),
    maplist(s13read_again,
        [ "% c\nfoo."-[], "a b.\n% c\nfoo."-[], "a b.\nfoo."-[], "a b.\n% c\nfoo."-[process_comment(false)],
          "a b.\n% c\nfoo."-[term_position(_)], "a b.\n% c\nfoo."-[comments(_)] ],
        Rs),
    retractall(s13read_on),
    % SYNC: 11.1.3 303707ae1: the clause after a syntax error is read also with a comment hook (11.1.0: failed/none in places 2 and 3)
    s13read_is(clause_again, Rs, [foo/"% c", foo/"% c", foo/none, foo/none, foo/"% c", foo/none]).

% the source line is forgotten when a read begins: a read that ends before its term starts leaves none (S13READ5)
:- dynamic(s13read_line/2).
s13read_raw(Id, Text) :-
    open_string(Text, S),
    set_stream(S, eof_action(error)),
    catch(read(S, X), _, true),
    ( X == end_of_file -> catch(read(S, _), _, true) ; true ),
    ( source_location(_, L) -> true ; L = none ),
    assertz(s13read_line(Id, L)).
:- s13read_raw(bidi_block, "/* \u202E */ a.").
:- s13read_raw(bidi_line, "% \u202E\n a.").
:- s13read_raw(past_end, " ").
:- s13read_raw(open_comment, "\n/* a").

check(raw_location) :-
    findall(I-L, s13read_line(I, L), Ls),
    s13read_is(raw_location, Ls, [bidi_block-none, bidi_line-none, past_end-none, open_comment-2]).

% an ISO Latin-1 name is looked at char by char, a wide one by its characters
check(latin_name) :-
    findall(N, ( member(N, ['_\xC9\', '_\xC9\a', '_\xE9\', '_\x394\', '_\x3B4\', '_\xC9\\x394\', '?_\xC9\', '_\x660\']),
                 '$is_named_var'(N) ), Ns),
    s13read_is(latin_name, Ns, ['_\xC9\', '_\xC9\a', '_\xE9\', '_\x3B4\', '_\x660\']).
