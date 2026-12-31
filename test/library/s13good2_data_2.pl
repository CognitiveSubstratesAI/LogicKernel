% S13GOOD2 rows 2: packages/sgml (sgml, sgml_write, xsdp_types, iso_639).
:- discontiguous row/1, row/2.
:- s13g2_use(sgml).
:- s13g2_use(sgml_write).
:- s13g2_use(xsdp_types).
:- s13g2_use(iso_639).
:- s13g2_use(readutil).


gdom(D) :- D = [element(a, [x='1<2&"'], [element(b, [], ['t & u']), element(c, [], [])])].
gxml(File) :- File = 'd.xml', setup_call_cleanup(open(File, write, S, [encoding(utf8)]),
    format(S, "<a x='1'><b>t &amp; u</b><c/></a>\n", []), close(S)).

row((gdom(D), xml_is_dom(D)), yes).
row(xml_is_dom([])).
row(xml_is_dom(['text'])).
row(xml_is_dom(foo)).
row(xml_is_dom([element(a, [], [x, pi(y), sdata(z), ndata(w)])])).
row(xml_is_dom([element(a, [b], [])])).
row(xml_is_dom(element(ns:a, [k=v], []))).

row(xml_name('abc')).
row(xml_name('a-b.c_d:e')).
row(xml_name('1abc')).
row(xml_name('a b')).
row(xml_name("xml")).
row(xml_name('\u00e9t\u00e9', utf8)).
row(xml_name('\u00e9', ascii)).

row(xml_quote_attribute('a<b>"c\'d&e', Q), Q).
row(xml_quote_attribute(plain, Q), Q).
row(xml_quote_attribute('\u00e9', Q, ascii), Q).
row(xml_quote_cdata('a<b>"c\'d&e', Q), Q).
row(xml_quote_cdata('\u00e9\u0100', Q, ascii), Q).
row(xml_quote_cdata('\u00e9\u0100', Q, utf8), Q).
row(xml_quote_cdata(plain, Q), Q).

row((gxml(F), load_sgml(F, D, [dialect(xml)])), D).
row((gxml(F), load_sgml(F, D, [dialect(xml), space(remove)])), D).
row((gxml(F), load_sgml(F, D, [dialect(sgml), syntax_errors(quiet)])), D).
row((open('d.dtd', write, S), format(S, "<!ELEMENT a - - (#PCDATA)>\n<!ATTLIST a k CDATA #IMPLIED>\n", []), close(S), new_dtd(a, D), load_dtd(D, 'd.dtd'), dtd_property(D, elements(Es))), Es).
row((open('e.dtd', write, S), format(S, "<!ELEMENT a - - (b*)>\n<!ELEMENT b - O EMPTY>\n", []), close(S), new_dtd(a, D), load_dtd(D, 'e.dtd', [dialect(sgml)]), dtd_property(D, element(a, O, C))), O-C).

row((gdom(D), xml_write(current_output, D, []))).
row((gdom(D), xml_write(current_output, D, [header(false)]))).
row((gdom(D), xml_write(current_output, D, [header(false), layout(false)]))).
row((gdom(D), open('w.xml', write, S), xml_write(S, D, []), close(S), read_file_to_string('w.xml', Str, [])), Str).
row((gdom(D), sgml_write(current_output, D, []))).
row((gdom(D), html_write(current_output, D, []))).
row((html_write(current_output, element(html, [], [element(head, [], [element(title, [], [t])]), element(body, [], [element(br, [], []), element(p, [], ['a<b'])])]), []))).
row((xml_write(current_output, element('a:b', [xmlns:a='http://x'], []), [header(false), nsmap([z='http://z'])]))).
row((xml_write(current_output, element('http://x':b, [], [element('http://x':c, [], [])]), [header(false)]))).
row((xml_write(current_output, [element(a, [], [pi('x y'), '\u00e9'])], [header(false), doctype(a), public("-//X//EN"), system("x.dtd")]))).

row(xsdp_type(T), T).
row(xsdp_type(string)).
row(xsdp_type(foo)).
row(xsdp_subtype_of(S, decimal), S).
row(xsdp_subtype_of(byte, T), T).
row(xsdp_subtype_of(anySimpleType, T), T).
row(xsdp_uri_type(U, int), U).
row(xsdp_uri_type('http://www.w3.org/2001/XMLSchema#boolean', T), T).
row(xsdp_numeric_uri(U, decimal), U).
row(xsdp_numeric_uri(U, double), U).

row(iso_639_2(C, fre), C).
row(iso_639_2(nl, C), C).
row(iso_639_3(C, fry), C).
row(iso_639_2(de, C), C).
row(iso_639_2(zz, C), C).
