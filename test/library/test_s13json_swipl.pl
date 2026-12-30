% The rows of test_s13json_swipl.jl: t(Name, Line), one answer line per row.  library(json) of the pin.
:- use_module(library(json)).

line(Goal, T, L) :-
    catch(( call(Goal) -> format(string(S), "~q", [T]) ; S = "false" ), error(F, _),
          format(string(S), "error(~q)", [F])),
    atom_string(L, S).

written(Goal, L) :-
    catch(( with_output_to(string(S), Goal) -> true ; S = "false" ), error(F, _),
          format(string(S), "error(~q)", [F])),
    format(string(Q), "~q", [S]),
    atom_string(L, Q).

t(t01, L) :- line(atom_json_term(A, json([a=1, b= -2, c=[x, @(true), @(null), "s", 1.5]]), []), A, L).
t(t02, L) :- line(atom_json_term('{"a": [1, -2.5e3, null, "\\u00e9"], "b": {}}', T, []), T, L).
t(t03, L) :- line(atom_json_dict(A, _{a:1, '2':[]}, []), A, L).
t(t04, L) :- line(atom_json_dict('{"a": {"b": [true, false]}}', T, []), T, L).
t(t05, L) :- written(json_write(current_output, json([k='v/<\\/', 'u\u2028'="<!"]), [width(0)]), L).
t(t06, L) :- line(( open_string("  [1, 2.5, \"three\"]  ", S), json_read(S, T), close(S) ), T, L).
t(t07, L) :- line(( open_string("{\"x\": \"y\", \"n\": null}", S), json_read_dict(S, D), close(S) ), D, L).
t(t08, L) :- line(atom_json_term('[1.]', T, []), T, L).
t(t09, L) :- line(atom_json_term('[1, -]', T, []), T, L).
t(t10, L) :- written(json_write(current_output, [aaaaaaaaaaaaaaaaaaaa, [bbbbbbbbbbbbbbbbbbbb, cccccccccccccccccccc, dddddddddddddddddddd]], [width(20)]), L).
t(t11, L) :- written(json_write_dict(current_output, _{k:[1,2,3], m:"t\tn\n\"q\""}, [width(0)]), L).
t(t12, L) :- line(atom_json_dict('["s", null, true]', T, [value_string_as(atom), null(nil)]), T, L).
t(t13, L) :- line(atom_json_term(' { "a" : "b" , "c" : [ ] } ', T, []), T, L).
t(t14, L) :- line(( current_output(S), json:json_write_string(S, 12) ), x, L).
t(t15, L) :- line(atom_json_term('{"a": 12345678901234567890}', T, []), T, L).
t(t16, L) :- line(atom_json_term('[1,', T, []), T, L).
t(t17, L) :- line(( with_output_to(string(S), ( write(x), catch(json:json_write_indent(current_output, 8, 0), error(F, context(P, _)), true) )), R = S-F-P ), R, L).
t(t18, L) :- line(( with_output_to(string(S), ( write(x), catch(json:json_write_indent(current_output, -2147483648, -1), error(F, context(P, _)), true) )), R = S-F-P ), R, L).
