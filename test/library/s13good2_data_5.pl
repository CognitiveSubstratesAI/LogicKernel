% S13GOOD2 rows 5: packages/json, yaml, table.
:- s13g2_use(http/json).
:- s13g2_use(http/json_convert).
:- s13g2_use(yaml).
:- s13g2_use(table).
:- s13g2_use(table_util).
:- s13g2_use(readutil).
:- discontiguous row/1, row/2.

gj(S, T) :- open_string(S, St), json_read(St, T).
gjd(S, D, Opts) :- open_string(S, St), json_read_dict(St, D, Opts).

row(is_json_term(json([a-1, b=true]))).
row(is_json_term([1, "a", @(null)])).
row(is_json_term(f(x))).
row(is_json_term(_{a: [1, 2]})).
row(is_json_term(@(true), [])).
row(is_json_term(nil, [null(nil)])).
row(gj("{\"a\":[1,-2.5,1e3,null,true,false],\"b\":\"\\u00e9\\n\"}", T), T).
row(gj("123456789012345678901234567890", T), T).
row((open_string("[\"a\"] ", S), json_read(S, T, [value_string_as(atom)])), T).
row((open_string("{\"k\":null}", S), json_read(S, T, [null(nil), tag(x)])), T).
row((open_string("", S), json_read(S, T, [end_of_file(eof)])), T).
row(gj("{\"a\":", T), T).
row(gjd("{\"a\":{\"b\":[\"s\",null]},\"c\":1}", D, []), D).
row(gjd("{\"a\":\"s\"}", D, [value_string_as(atom), tag(t), null(n)]), D).
row(json_write(current_output, json([a-1, 'b c'="x\ny\u00e9", c= @(null), d=[[], json([])]]))).
row(json_write(current_output, [1.5, -3, 123456789012345678901234567890, @(true), atom], [width(0)])).
row(json_write(current_output, _{z: 1, a: "s", m: [_{}]})).
row(json_write(current_output, point(1, 2), [serialize_unknown(true)])).
row(json_write_dict(current_output, _{a: null, b: true}, [width(20)])).
row((atom_json_term(A, json([x-1]), []), atom(A)), A).
row((atom_json_dict('{"q":[1,2]}', D, [])), D).

row(yaml_read(string("a: 1\nb: [x, 'y', 2.5, null, true]\n"), D), D).
row(yaml_read(string("- &x foo\n- *x\n"), D), D).
row((yaml_write(current_output, _{a: 1, b: [x, "y", 2.5, null, true]}))).
row((yaml_write(current_output, [a-1, "multi\nline", _{}, []]))).
row((with_output_to(string(S), yaml_write(current_output, _{k: ["1", 1, "true", true]})), yaml_read(string(S), D)), D).
row((yaml_write(current_output, _{a: 1}, [canonical(true)]))).

gtab(H, Opts) :- open(t, write, S), format(S, "alpha:1:x~nbeta:2:y~ndelta:3:z~ngamma:4:w~n", []), close(S),
    new_table(t, [key(atom, [sorted]), n(integer), v(atom)], [field_separator(0':)|Opts], H).

row((gtab(H, []), in_table(H, [key(beta), n(N)], R)), N).
row((gtab(H, []), in_table(H, [n(3), key(K)], _)), K).
row((gtab(H, []), findall(K-V, in_table(H, [key(K), v(V)], _), L)), L).

row((gtab(H, []), verify_table_order(H)), yes).
row((gtab(H, []), sort_table(H, out), read_file_to_string(out, S, [])), S).
