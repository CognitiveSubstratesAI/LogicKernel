% S13GOOD2 rows 7: yall, ctypes, dicts, dcg/basics, charsio, codesio, csv, url, strings.
:- s13g2_use(yall).
:- s13g2_use(ctypes).
:- s13g2_use(dicts).
:- s13g2_use(dcg/basics).
:- s13g2_use(charsio).
:- s13g2_use(codesio).
:- s13g2_use(csv).
:- s13g2_use(url).
:- discontiguous row/1, row/2.

row(>>([X,Y], Y = f(X), 1, R), R).
row(>>([A,B,C], C = A-B, 1, 2, R), R).
row('>>'([A,B,C,D], D = [A,B,C], 1, 2, 3, R), R).
row('>>'([A,B,C,D,E], E = [A,B,C,D], 1, 2, 3, 4, R), R).
row('>>'([A,B,C,D,E,F], F = [A,B,C,D,E], 1, 2, 3, 4, 5, R), R).
row(/(Free, [X]>>(X = Free), 1), Free).
row(is_lambda([X]>>true)).
row(is_lambda(foo)).
row(lambda_calls([X,Y]>>foo(X,Y), G), G).

row(findall(C, (between(0, 127, C), is_alnum(C)), L), L).
row(findall(C, (between(0, 127, C), is_alpha(C)), L), L).
row(findall(C, (between(0, 127, C), is_csym(C)), L), L).
row(findall(C, (between(0, 127, C), is_csymf(C)), L), L).
row(findall(C, (between(0, 200, C), is_ascii(C)), L), L).
row(findall(C, (between(0, 127, C), is_cntrl(C)), L), L).
row(findall(C-W, (between(0, 127, C), is_digit(C, 16, W)), L), L).
row(findall(C, (between(0, 127, C), is_digit(C)), L), L).
row(findall(C, (between(0, 127, C), is_graph(C)), L), L).
row(findall(C, (between(0, 127, C), is_lower(C)), L), L).
row(findall(C, (between(0, 127, C), is_upper(C)), L), L).
row(findall(C, (between(0, 127, C), is_print(C)), L), L).
row(findall(C, (between(0, 127, C), is_punct(C)), L), L).
row(findall(C, (between(0, 127, C), is_space(C)), L), L).
row(findall(C, (between(0, 127, C), is_white(C)), L), L).
row(findall(C, (between(0, 127, C), is_endline(C)), L), L).
row(findall(C, (between(0, 127, C), is_newline(C)), L), L).
row(findall(C, (between(0, 127, C), is_newpage(C)), L), L).
row(findall(C, (between(0, 127, C), is_period(C)), L), L).
row(findall(C, (between(0, 127, C), is_quote(C)), L), L).
row(findall(O-C, is_paren(O, C), L), L).
row(is_endfile(-1)).
row(findall(U-L, (between(0, 127, L), upper_lower(U, L)), R), R).
row(to_lower(U, 0'a), U).
row(to_upper(U, 0'a), U).
row(to_lower(0'A, L), L).

row(dicts_join(x, [_{x:1,a:a}, _{x:2,a:b}], [_{x:2,b:c}, _{x:3,b:d}], D), D).
row(dicts_same_tag([t{a:1}, t{b:2}], T), T).
row(dicts_same_keys([_{a:1}, _{a:2}], K), K).
row(dicts_to_same_keys([r{a:1}, r{b:2}], dict_fill(null), L), L).
row(dicts_to_compounds([r{a:1,b:2}, r{a:3,b:4}], [b,a], dict_fill(null), C), C).
row(dicts_slice([a], [r{a:1,b:2}, r{a:3,b:4}], S), S).
row(dict_size(_{a:1,b:2,c:3}, N), N).
row(dict_keys(_{b:2,a:1}, K), K).
row(dict_fill(null, _{a:1}, b, V), V).
row(mapdict([K,V0,V]>>(V = K-V0), _{a:1,b:2}, D), D).
row(mapdict([K,V1,V2,V]>>(V = K-V1-V2), t{a:1}, t{a:2}, D), D).

row(phrase(alpha_to_lower(L), `A`, R), L-R).
row(phrase(alpha_to_lower(0'a), Cs, []), Cs).
row(phrase((blanks, remainder(R)), `  \t\nx y`), R).
row(phrase((blank, remainder(R)), ` x`), R).
row(phrase((blanks_to_nl, remainder(R)), `  \nz`), R).
row(phrase((white, whites, remainder(R)), `  \t q`), R).
row(phrase((nonblank(C), remainder(R)), `ab`), C-R).
row(phrase((nonblanks(C), remainder(R)), `ab cd`), C-R).
row(phrase((string_without(" ", C), remainder(R)), `ab cd`), C-R).
row(phrase((csym(S), remainder(R)), `aB_1 +`), S-R).
row(phrase((prolog_var_name(S), remainder(R)), `Abc_1 x`), S-R).
row(phrase((integer(I), remainder(R)), `-0012x`), I-R).
row(phrase((number(N), remainder(R)), `+3.5e2,`), N-R).
row(phrase((number(N), remainder(R)), `-7`), N-R).
row(phrase((float(F), remainder(R)), `1.5e-3.`), F-R).
row(phrase((digit(D), digits(Ds), remainder(R)), `123a`), D-Ds-R).
row(phrase((xdigit(D), xdigits(Ds), remainder(R)), `f0Az`), D-Ds-R).
row(phrase((xinteger(I), remainder(R)), `ffG`), I-R).
row(phrase(integer(42), Cs), Cs).
row(phrase(digits(`12`), Cs), Cs).
row(phrase(atom('A b'), Cs), Cs).
row(phrase((eol, remainder(R)), `\r\nab`), R).
row(phrase(eol, ``)).
row(phrase((string_without(`;`, S), ";", remainder(_)), `ab;c`), S).

row(atom_to_chars('A b\'', C), C).
row(atom_to_chars(foo, C, tail), C).
row(number_to_chars(12, C), C).
row(number_to_chars(-1.5, C, t), C).
row(format_to_chars("~a-~d", [x, 3], C), C).
row(format_to_chars("~w", [y], C, z), C).
row(write_to_chars(f('A b', x, "y"), C), C).
row(write_to_chars(a+b, C, tail), C).
row(read_from_chars("foo(X, bar)", T), T).
row(read_term_from_chars("f(X,Y,X)", T, [variable_names(B)]), T-B).
row(with_output_to_chars(write(hi), C), C).
row(with_output_to_chars(write(hi), C, t), C).
row(with_output_to_chars((current_output(S), write(S, x)), S2, C, []), C).
row((open_chars_stream("abc.", S), read(S, T)), T).

row(format_to_codes("~a~d", [x, 3], C), C).
row(format_to_codes("~w", [y], C, z), C).
row(with_output_to_codes(write(hi), C), C).
row(with_output_to_codes(write(hi), C, t), C).
row(with_output_to_codes((current_output(S), write(S, x)), S2, C, []), C).
row(write_to_codes(f('A', "s"), C), C).
row(write_to_codes(a, C, t), C).
row(write_term_to_codes(f('A b', '$VAR'(1)), C, [quoted(true), numbervars(true)]), C).
row(write_term_to_codes('A', C, t, [quoted(true)]), C).
row(read_from_codes(`f(a, B)`, T), T).
row(read_term_from_codes(`g(X)`, T, [variable_names(B)]), T-B).

row(csv(Rows, `a,b\r\n1,"x,""y"\r\n`, []), Rows).
row(phrase(csv(R, [separator(0';)]), `a;1.5;007`, []), R).
row(phrase(csv(R, [convert(false), strip(true)]), ` a , 1 `, []), R).
row(phrase(csv([row(a, 'b c', 'd"e', 'f,g', 1, 2.5)]), C, []), C).
row(phrase(csv([row(a, b)], [separator(0'\t)]), C, []), C).
row((csv_options(O, [arity(2), match_arity(false)]), phrase(csv(R, [match_arity(false)]), `a,b\nc`, [])), R).
row((csv_write_file('o.csv', [row(x, 'y z', 10)]), csv_read_file('o.csv', R)), R).
row((csv_write_file('o.csv', [r(x, y)], [separator(0';)]), csv_read_file('o.csv', R, [separator(0';), functor(r)])), R).
row((open_string("h,i\n1,2\n", S), csv_options(O, []), csv_read_row(S, R1, O), csv_read_row(S, R2, O), csv_read_row(S, R3, O), csv_read_row(S, R4, O)), [R1,R2,R3,R4]).
row((open_string("h,i\n1,2\n", S), csv_read_stream(S, R, [])), R).
row((csv_write_stream(current_output, [row('a\nb', ''), row("s", -1)], []))).

row(parse_url('http://user@host.com:8080/a%20b/c?k=v%21&x=1+2#frag', P), P).
row(parse_url('https://host/', P), P).
row(parse_url('file:///tmp/x', P), P).
row(parse_url('mailto:a@b.org', P), P).
row(parse_url(U, [protocol(http), host('h'), port(81), path('/a b'), search([q='x y&z']), fragment(f)]), U).
row(parse_url('c/d', 'http://h/a/b', P), P).
row(parse_url_search(`a=1&b=c+d%20e&f`, P), P).
row(parse_url_search(S, [a='x y', b=2]), S).
row(www_form_encode('a b&c=d/~é', E), E).
row(www_form_encode(D, 'a+b%26%C3%A9'), D).
row(is_absolute_url('http://x')).
row(is_absolute_url('/a/b')).
row(http_location(P, '/a%20b?x=1#f'), P).
row(http_location([path('/p q'), search([a=b])], L), L).
row(file_name_to_url('/tmp/a b', U), U).
row(file_name_to_url(F, 'file:///tmp/a%20b'), F).
row(url_iri(U, 'http://h/é x'), U).
row(url_iri('http://h/%C3%A9%20x', I), I).
