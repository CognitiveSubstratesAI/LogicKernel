% The rows of test_s13yaml_swipl.jl: the foreign library yaml4pl (packages/yaml/yaml4pl.c): yaml_parse_stream/2,
% yaml_emitter_create/3 and yaml_emit_event/2. ONE program on both sides.
:- use_module(library(yaml)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    term_variables(R2, Vs), bind_vars(Vs, 0),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

bind_vars([], _).
bind_vars(['$VAR'(N)|T], N) :- M is N+1, bind_vars(T, M).

norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

% parse the YAML of Text
parse(Text, D) :-
    setup_call_cleanup(
        open_string(Text, In),
        yaml:yaml_parse_stream(In, D),
        close(In)).

% emit Events on a fresh emitter with Options: the answer and what was written
em(Events, Options, R-S) :-
    with_output_to(
        string(S),
        ( current_output(Out),
          catch(( yaml:yaml_emitter_create(E, Out, Options),
                  emit_all(Events, E),
                  R = ok ),
                error(F, _),
                R = ex(F)) )).

emit_all([], _).
emit_all([Ev|Evs], E) :- yaml:yaml_emit_event(E, Ev), emit_all(Evs, E).

em(Events, R) :- em(Events, [], R).

% Ev after the start of a document
doc(Ev, R) :- em([stream_start, document_start, Ev], R).
% Ev inside a whole document
full(Ev, R) :- em([stream_start, document_start, Ev, document_end, stream_end], R).

% 10.1.21 (packages-yaml 9e2dd73, 1ce2eb4): an overflow is an infinity, a stream in another encoding, the emitter's stream

% parse the YAML of a file with the bytes of Text in Enc, read as Enc
parse_file(Text, Enc, D) :-
    tmp_file(yaml, F),
    setup_call_cleanup(
        open(F, write, Out, [encoding(Enc)]), format(Out, '~s', [Text]), close(Out)),
    setup_call_cleanup(
        open(F, read, In, [encoding(Enc)]), yaml:yaml_parse_stream(In, D), close(In)),
    delete_file(F).

% N times the character a, then Tail: a plain scalar that crosses libyaml's input buffer
long(N, Tail, Codes) :-
    length(As, N),
    maplist(=(0'a), As),
    append(As, Tail, Codes).

% emit to an emitter whose stream is closed
closed(R) :-
    open_null_stream(Out),
    yaml:yaml_emitter_create(E, Out, []),
    close(Out),
    catch(yaml:yaml_emit_event(E, stream_start), error(F, _), true),
    F = existence_error(What, _),
    R = What.

t(t01, L) :- r(parse('a: 1', D), D, L).
t(t02, L) :- r(parse('[1, 2.5, x, \'y\', "z", null, true, false, ~, .inf, -.inf]', D), D, L).
t(t03, L) :- r(parse('1.0e400', D), D, L).
t(t04, L) :- r(parse('{a: &x [1], b: *x}', D), D, L).
t(t05, L) :- r(parse('!!foo bar', D), D, L).
t(t06, L) :- r(parse('!t [1]', D), D, L).
t(t07, L) :- r(parse('!t {a: 1}', D), D, L).
t(t08, L) :- r(parse('*nope', D), D, L).
t(t09, L) :- r(parse('a: [1', D), D, L).
t(t10, L) :- r(parse('', D), D, L).
t(t11, L) :- r(parse('\'\'', D), D, L).
t(t12, L) :- r(parse('0x1F', D), D, L).
t(t13, L) :- r(parse('0o17', D), D, L).
t(t14, L) :- r(parse('123456789012345678901234567890', D), D, L).
t(t15, L) :- r(parse('-0', D), D, L).
t(t16, L) :- r(parse('+1', D), D, L).
t(t17, L) :- r(parse('"a\\0b"', D), D, L).
t(t18, L) :- r(parse('{1: 2, true: null}', D), D, L).
t(t19, L) :- r(parse('a: 1\n---\nb: 2', D), D, L).
t(t20, L) :- r(parse('&a [*a]', D), D, L).
t(t21, L) :- r(parse('[&n a, *n]', D), D, L).
t(t22, L) :- r(parse('|\n  x\n  y', D), D, L).
t(t23, L) :- r(parse('.nan', D), D, L).
t(t24, L) :- r(em([stream_start, stream_end], R), R, L).
t(t25, L) :- r(em([stream_start, document_start(true), scalar("123", _, _, plain), document_end(true), stream_end], R), R, L).
t(t26, L) :- r(em([stream_start, document_start(false), scalar("123", _, _, plain), document_end(false), stream_end], R), R, L).
t(t27, L) :- r(doc(document_start(maybe), R), R, L).
t(t28, L) :- r(doc(document_start(true, false), R), R, L).
t(t29, L) :- r(doc(stream_start, R), R, L).
t(t30, L) :- r(doc(stream_end, R), R, L).
t(t31, L) :- r(doc(mapping_end, R), R, L).
t(t32, L) :- r(doc(sequence_end, R), R, L).
t(t33, L) :- r(doc(mapping_start(a1), R), R, L).
t(t34, L) :- r(doc(mapping_start('a\x0\b', _), R), R, L).
t(t35, L) :- r(doc(mapping_start(f(x), _), R), R, L).
t(t36, L) :- r(doc(sequence_start(_, f(x)), R), R, L).
t(t37, L) :- r(doc(foo, R), R, L).
t(t38, L) :- r(doc(scalar(a, b, c), R), R, L).
t(t39, L) :- r(doc(stream_start(1), R), R, L).
t(t40, L) :- r(doc(stream_end(1), R), R, L).
t(t41, L) :- r(doc(alias, R), R, L).
t(t42, L) :- r(doc(mapping_end(1), R), R, L).
t(t43, L) :- r(doc(42, R), R, L).
t(t44, L) :- r(doc(scalar(f(x), _, _, plain), R), R, L).
t(t45, L) :- r(doc(scalar(a, _, _, fancy), R), R, L).
t(t46, L) :- r(doc(scalar(a, _, _, 1), R), R, L).
t(t47, L) :- r(doc(scalar("a\x0\b", _, _, plain), R), R, L).
t(t48, L) :- r(doc(scalar(a, g(y), _, plain), R), R, L).
t(t49, L) :- r(doc(scalar(f(x), g(y), _, plain), R), R, L).
t(t50, L) :- r(doc(alias(f(x)), R), R, L).
t(t51, L) :- r(em([stream_start, document_start, mapping_start(_, _), mapping_end, document_end, stream_end], R), R, L).
t(t52, L) :- r(em([stream_start, document_start, mapping_start(a1, 'tag:x'), mapping_end, document_end, stream_end], R), R, L).
t(t53, L) :- r(em([stream_start, document_start, mapping_start(1, 2.5), mapping_end, document_end, stream_end], R), R, L).
t(t54, L) :- r(em([stream_start, document_start, sequence_start(a1, _), scalar(x, _, _, plain), alias(a1), sequence_end, document_end, stream_end], R), R, L).
t(t55, L) :- r(full(scalar(hello, _, _, plain), R), R, L).
t(t56, L) :- r(full(scalar(42, _, _, plain), R), R, L).
t(t57, L) :- r(full(scalar(-7, _, _, plain), R), R, L).
t(t58, L) :- r(full(scalar(123456789012345678901234567890, _, _, plain), R), R, L).
t(t59, L) :- r(full(scalar(1.5, _, _, plain), R), R, L).
t(t60, L) :- r(full(scalar(1.0Inf, _, _, plain), R), R, L).
t(t61, L) :- r(full(scalar(-1.0Inf, _, _, plain), R), R, L).
t(t62, L) :- r(full(scalar(1.5NaN, _, _, plain), R), R, L).
t(t63, L) :- r(full(scalar("12", _, _, plain), R), R, L).
t(t64, L) :- r(full(scalar("true", _, _, plain), R), R, L).
t(t65, L) :- r(full(scalar("null", _, _, plain), R), R, L).
t(t66, L) :- r(full(scalar("hello", _, _, plain), R), R, L).
t(t67, L) :- r(full(scalar('12', _, _, plain), R), R, L).
t(t68, L) :- r(full(scalar('true', _, _, plain), R), R, L).
t(t69, L) :- r(full(scalar("12", 'my:tag', _, plain), R), R, L).
t(t70, L) :- r(full(scalar(foo, 'my:tag', a1, plain), R), R, L).
t(t71, L) :- r(full(scalar(foo, 'my:tag', a1, single_quoted), R), R, L).
t(t72, L) :- r(full(scalar(foo, 'my:tag', a1, double_quoted), R), R, L).
t(t73, L) :- r(full(scalar(foo, 'my:tag', a1, literal), R), R, L).
t(t74, L) :- r(full(scalar(foo, 'my:tag', a1, folded), R), R, L).
t(t75, L) :- r(full(scalar('h\xE9\', _, _, plain), R), R, L).
t(t76, L) :- r(em([stream_start, document_start(false), scalar("\xE9\\x20AC\", _, _, double_quoted), document_end(false), stream_end], [unicode(false)], R), R, L).
t(t77, L) :- r(em([stream_start, document_start, scalar("\xE9\\x20AC\", _, _, double_quoted), document_end, stream_end], [canonical(true)], R), R, L).
t(t78, L) :- r(yaml:yaml_emit_event(foo, stream_start), true, L).
t(t79, L) :- r(yaml:yaml_emitter_create(_, user_output, [canonical(maybe)]), true, L).
t(t80, L) :- r(yaml:yaml_emitter_create(_, user_output, [unicode(1)]), true, L).
t(t81, L) :- r(yaml:yaml_emitter_create(_, foo, []), true, L).
t(t82, L) :- r(( yaml:yaml_emitter_create(E, user_output, []), blob(E, BT) ), BT, L).

% 10.1.21
t(t83, L) :- r(parse('[-2.5e999, 1e400, -1.0e400]', D), D, L).
t(t84, L) :- r(parse('{1e400: x}', D), D, L).
t(t85, L) :- r(parse_file(`k\xE9\: \xE9\\xFF\`, iso_latin_1, D), D, L).
t(t86, L) :- r(parse_file(`k\xE9\: \x20AC\\x1F600\`, utf16le, D), D, L).
t(t87, L) :- r(parse_file(`k\xE9\: \x20AC\\x1F600\`, utf16be, D), D, L).
t(t88, L) :- r(parse_file(`k\xE9\: \x20AC\\x1F600\`, utf8, D), D, L).
t(t89, L) :- long(16383, `\xE9\\xE8\z`, Cs), r(( parse_file(Cs, iso_latin_1, S), string_length(S, N), sub_string(S, 16382, 4, _, E) ), N-E, L).
t(t90, L) :- long(16382, `\x20AC\\x1F600\z`, Cs), r(( parse_file(Cs, utf16le, S), string_length(S, N), sub_string(S, 16381, 4, _, E) ), N-E, L).
t(t91, L) :- r(closed(R), R, L).
t(t92, L) :- r(( open_null_stream(Out), yaml:yaml_emitter_create(_, Out, []), yaml:yaml_emitter_create(_, Out, []), close(Out) ), true, L).

% NOT a row: the oracle does not run it (yaml4pl.c hands libyaml a NULL anchor, which libyaml asserts on)
alias_unbound(L) :- r(doc(alias(_), R), R, L).
