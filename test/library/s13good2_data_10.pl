% S13GOOD2 rows 10: http/html_write, http/http_header, semweb/rdfs, semweb/turtle.
:- s13g2_use(http/html_write).
:- s13g2_use(http/http_header).
:- s13g2_use(semweb/rdf_db).
:- s13g2_use(semweb/rdfs).
:- s13g2_use(semweb/turtle).
:- s13g2_use(readutil).
:- s13g2_use(yall).
:- discontiguous row/1, row/2.

gr :- rdf_reset_db, rdf_register_prefix(ex, 'http://ex.org/', [force(true)]),
    forall(member(S-P-O, ['A'-subClassOf-'B', 'B'-subClassOf-'C', p-subPropertyOf-q]),
           ( atom_concat('http://ex.org/', S, SI), atom_concat('http://ex.org/', O, OI),
             atom_concat('http://www.w3.org/2000/01/rdf-schema#', P, PI), rdf_assert(SI, PI, OI) )),
    rdf_assert('http://ex.org/i', 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type', 'http://ex.org/A'),
    rdf_assert('http://ex.org/i', 'http://www.w3.org/2000/01/rdf-schema#label', literal(thing)).
gh(Spec) :- phrase(html(Spec), Ts), print_html(Ts).

row(gh(p(class(x), ['a<b & "c"', br([]), 'é']))).
row(gh([h1(id(t), 'T'), ul([li(a), li(b)]), img([src('a b.png'), alt('<>')], [])])).
row(gh(div(&(nbsp)))).
row(gh(input([type=text, value(12), disabled]))).
row(gh(a(href('/p?q=a b&r=1'), link))).
row(gh(a(href(+('/x', [k='v w'])), link))).
row(gh(script('if (a < b) {}'))).
row(gh(pre('  x\n  y'))).
row((phrase(html_begin(div(class(c))), T, R0), phrase(html_end(div), R0), print_html(T)), x).
row((phrase(html_quoted('a<b>&"'), T), print_html(T)), T).
row((phrase(html(p(x)), T), html_print_length(T, N)), N).
row((phrase(page(title(hi), [p(b)]), T), print_html(T)), x).
row((phrase(page(default, title(hi), [p(b)]), T), print_html(T)), x).
row((html_current_option(O)), O).
row((html_set_options([doctype('html'), dialect(xhtml)]), phrase(page(title(t), []), T), print_html(T), html_set_options([dialect(html5)])), x).
row(reply_html_page(title(x), p(y))).
row(reply_html_page(default, title(x), p(y))).
row(reply_html_partial(p(y))).

row((http_join_headers([a-x, b-'y z'], [c-1], L) -> true ; L = none), L).
row((http_join_headers([content_type(text/plain), a(1)], [a(2), b(3)], L)), L).
row((open_string("GET /a%20b?x=1 HTTP/1.1\r\nHost: h:81\r\nX-Foo: bar\r\n\r\n", S), http_read_request(S, R)), R).
row((open_string("POST /p HTTP/1.0\r\nContent-Length: 3\r\nContent-Type: text/plain\r\n\r\nabc", S), http_read_request(S, R0), selectchk(input(_), R0, R)), R).
row((http_reply_header(current_output, status(not_found, "nf"), [])), x).

row((gr, findall(X, rdfs_subclass_of('http://ex.org/A', X), Xs0), msort(Xs0, Xs)), Xs).
row((gr, findall(X, rdfs_subclass_of(X, 'http://ex.org/C'), Xs0), msort(Xs0, Xs)), Xs).
row((gr, findall(X, rdfs_subproperty_of(X, 'http://ex.org/q'), Xs0), msort(Xs0, Xs)), Xs).
row((gr, findall(X, rdfs_individual_of(X, 'http://ex.org/C'), Xs0), msort(Xs0, Xs)), Xs).
row((gr, findall(P, rdfs_class_property('http://ex.org/A', P), Xs0), msort(Xs0, Xs)), Xs).
row((gr, findall(L, rdfs_ns_label('http://ex.org/i', L), Xs)), Xs).
row((gr, findall(L-Lang, rdfs_ns_label('http://ex.org/i', Lang, L), Xs)), Xs).
row((gr, rdfs_find(thing, D, [rdfs:label], exact, X) -> true ; D = none, X = none), D-X).
row((gr, rdfs_assert_list([a, b, c], L), rdfs_list_to_prolog_list(L, Xs), rdfs_member(M, L)), Xs-M).
row((gr, rdfs_assert_list([x], L, g), rdfs_list_to_prolog_list(L, Xs)), Xs).

row((open_string("@prefix e: <http://e.org/> .\ne:s e:p 1, \"x\"@en ; a e:C .\n", S), rdf_read_turtle(stream(S), T, [base_uri('http://b/')])), T).
row((gr, rdf_save_turtle(out, []), read_file_to_string(out, Str, [])), Str).
row((gr, rdf_save_canonical_turtle(out, []), read_file_to_string(out, Str, [])), Str).
row((gr, rdf_save_ntriples(out, []), read_file_to_string(out, Str, [])), Str).
row((gr, rdf_save_trig(out, []), read_file_to_string(out, Str, [])), Str).
row((gr, rdf_save_canonical_trig(out, []), read_file_to_string(out, Str, [])), Str).
row((open(t, write, W), write(W, "<a> <b> <c> ."), close(W), rdf_reset_db, rdf_load_turtle(t, T, [base_uri('http://b/')])), T).
row((open_string("<a> <b> 1 . <c> <d> 2 .", S), rdf_process_turtle(stream(S), [T, G]>>(print(G:T), nl), [base_uri('http://b/')])), x).
