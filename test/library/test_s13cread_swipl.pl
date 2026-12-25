% The rows of test_s13cread_swipl.jl: library(readutil)'s foreign predicates (packages/clib/readutil.c), and the case
% of packages/clib/test_readutil.pl. ONE program on both sides.
:- use_module(library(readutil)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% s(+Text, -Stream)
s(Text, S) :- open_string(Text, S).
% the length of a list and its last element
n(Codes, N-Last) :- length(Codes, N), ( N > 0 -> append_(Codes, Last) ; Last = none ).
append_([X], X) :- !.
append_([_|T], X) :- append_(T, X).

% foreign, not the Prolog fallback
t(t01, L) :- r(predicate_property(read_util:read_line_to_codes(_, _), foreign), x, L).
t(t02, L) :- r(predicate_property(read_util:read_line_to_codes(_, _, _), foreign), x, L).
t(t03, L) :- r(predicate_property(read_util:read_stream_to_codes(_, _), foreign), x, L).
t(t04, L) :- r(predicate_property(read_util:read_stream_to_codes(_, _, _), foreign), x, L).
t(t05, L) :- r(( open('/dev/null', read, I), read_line_to_codes(I, X), close(I), X == end_of_file ), X, L).
t(t06, L) :- r(( s("abc\ndef\n", S), read_line_to_codes(S, A), read_line_to_codes(S, B), read_line_to_codes(S, C) ), A-B-C, L).
t(t07, L) :- r(( s("ab\r\n\r\n\n", S), read_line_to_codes(S, A), read_line_to_codes(S, B), read_line_to_codes(S, C) ), A-B-C, L).
t(t08, L) :- r(( s("a\rb\n\r", S), read_line_to_codes(S, A), read_line_to_codes(S, B) ), A-B, L).
t(t09, L) :- r(( s("last", S), read_line_to_codes(S, A), read_line_to_codes(S, B), read_line_to_codes(S, C) ), A-B-C, L).
t(t10, L) :- r(( s("", S), read_line_to_codes(S, A) ), A, L).
t(t11, L) :- r(( s("ab\r\ncd", S), read_line_to_codes(S, A, T), T = [] ), A, L).
t(t12, L) :- r(( s("ab\n", S), read_line_to_codes(S, A, T) ), A-T, L).
t(t13, L) :- r(( s("ab", S), read_line_to_codes(S, A, T) ), A-T, L).
t(t14, L) :- r(( s("", S), read_line_to_codes(S, A, T) ), A-T, L).
t(t15, L) :- r(( s("a\nb\n", S), read_line_to_codes(S, H, T0), read_line_to_codes(S, T0, T1), T1 = [] ), H, L).
t(t16, L) :- r(( format(string(Str), "~*c~nxy~n", [3000, 0'a]), s(Str, S), read_line_to_codes(S, A), read_line_to_codes(S, B), n(A, NA) ), NA-B, L).
t(t17, L) :- r(( format(string(Str), "~*c\r~n", [1015, 0'a]), s(Str, S), read_line_to_codes(S, A), n(A, NA) ), NA, L).
t(t18, L) :- r(( format(string(Str), "~*c~n", [1016, 0'a]), s(Str, S), read_line_to_codes(S, A), n(A, NA) ), NA, L).
t(t19, L) :- r(( format(string(Str), "~*c~n", [2500, 0'b]), s(Str, S), read_line_to_codes(S, A, T), T = [], n(A, NA) ), NA, L).
t(t20, L) :- r(( s("h\xE9\\x20AC\\x1F600\\n", S), read_line_to_codes(S, A) ), A, L).
t(t21, L) :- r(( format(string(Str), "~*c~n", [800, 0x20AC]), s(Str, S), read_line_to_codes(S, A), n(A, NA) ), NA, L).
t(t22, L) :- r(( s("ab\ncd\r\n", S), read_stream_to_codes(S, A) ), A, L).
t(t23, L) :- r(( s("", S), read_stream_to_codes(S, A) ), A, L).
t(t24, L) :- r(( s("ab", S), read_stream_to_codes(S, A, T), T = [x] ), A, L).
t(t25, L) :- r(( s("", S), read_stream_to_codes(S, A, T) ), A-T, L).
t(t26, L) :- r(( format(string(Str), "~*c~*c", [5000, 0'c, 3, 0x20AC]), s(Str, S), read_stream_to_codes(S, A), n(A, NA) ), NA, L).
t(t27, L) :- r(( format(string(Str), "~*c", [2500, 0'd]), s(Str, S), read_stream_to_codes(S, A, T), T = [], n(A, NA) ), NA, L).
t(t28, L) :- r(( s("abc\n", S), read_line_to_codes(S, "zz") ), x, L).
t(t29, L) :- r(( s("abc\n", S), read_line_to_codes(S, [C|R]) ), C-R, L).
t(t30, L) :- r(read_line_to_codes(no_such_stream, _), x, L).
t(t31, L) :- r(read_line_to_codes(_, _), x, L).
t(t32, L) :- r(read_line_to_codes(user_output, _), x, L).
t(t33, L) :- r(read_stream_to_codes(1, _), x, L).
t(t34, L) :- r(read_stream_to_codes(no_such_stream, _, _), x, L).
