% The rows of test_s13sgml_swipl.jl: library(sgml) (packages/sgml/sgml.pl over packages/sgml/sgml2pl.c). One program on
% both sides. Rows that need library(http/http_open) (a URL as the source) are left out.
:- use_module(library(sgml)).

:- dynamic ev/1.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, _), R = ex(F)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% load Text (through a string stream) with load_structure/3
ls(Text, DOM, Options) :-
    setup_call_cleanup(open_string(Text, In), load_structure(In, DOM, Options), close(In)).

xml(Text, DOM) :- ls(Text, DOM, [dialect(xml)]).
sgm(Text, DOM) :- ls(Text, DOM, [dialect(sgml)]).

% a temporary file holding Text, removed afterwards
with_file(Text, File, Goal) :-
    setup_call_cleanup(
        ( tmp_file_stream(text, File, Out), write(Out, Text), close(Out) ),
        Goal,
        delete_file(File)).

% sgml_parse/2 over Text with the given parser properties and parse options
sp(Props, Text, Options) :-
    setup_call_cleanup(
        ( new_sgml_parser(P, []), open_string(Text, In) ),
        ( set_all(Props, P), sgml_parse(P, [source(In)|Options]) ),
        ( close(In), free_sgml_parser(P) )).

set_all([], _).
set_all([H|T], P) :- set_sgml_parser(P, H), set_all(T, P).

note(E) :- assertz(ev(E)).
on_begin(Tag, Atts, _) :- note(b(Tag, Atts)).
on_end(Tag, _) :- note(e(Tag)).
on_cdata(C, _) :- note(c(C)).

% tokenised attribute values (get_attribute_value: the blank and name-character scans) and an attribute name that
% does not start as a name does (process_attributes)
att_dtd("<!DOCTYPE a [<!ELEMENT a - - (#PCDATA)><!ATTLIST a n NAMES #IMPLIED m NUMBERS #IMPLIED t NMTOKENS #IMPLIED>]>").
att_doc(Body, D) :- att_dtd(Dtd), string_concat(Dtd, Body, Text), sgm(Text, D).
on_pi(T, _) :- note(pi(T)).
on_decl(T, _) :- note(decl(T)).
on_error(Severity, _, _) :- note(Severity).
on_xmlns(NS, URI, _) :- note(ns(NS, URI)).

events(Goal, Es) :- retractall(ev(_)), call(Goal), findall(E, ev(E), Es).

calls([call(begin, on_begin), call(end, on_end), call(cdata, on_cdata)]).

dtd_text("<!ELEMENT a - - (b*)>\n<!ELEMENT b - O (#PCDATA)>\n<!ATTLIST b k CDATA #IMPLIED n NUMBER 7 c (x|y) x>\n<!ENTITY e \"eee\">\n<!ENTITY c CDATA \"cc\">\n<!NOTATION gif SYSTEM \"gifview\">\n").

with_dtd(DTD, Goal) :-
    dtd_text(Text),
    with_file(Text, File,
        setup_call_cleanup(
            new_dtd(a, DTD),
            ( load_dtd(DTD, File), call(Goal) ),
            free_dtd(DTD))).

% catalogue rows: the DTD is found through a catalogue file (a DOCTYPE entry, then a PUBLIC entry)
cat_dtd("<!ELEMENT zq13 - - (#PCDATA)>\n<!ATTLIST zq13 k CDATA \"dflt\">\n").

with_catalogue(Format, Goal) :-
    cat_dtd(Text),
    with_file(Text, DtdFile,
        ( format(string(Cat), Format, [DtdFile]),
          with_file(Cat, CatFile,
              ( sgml_register_catalog_file(CatFile, start), call(Goal) )))).

% sgml_parse/2 may be called again only from the begin call-back: the end call-back after one is refused
on_b4(_, _, _).
on_e4(Tag, P) :-
    catch((sgml_parse(P, [parse(content)]), note(Tag)), error(F, context(_, M)), note(Tag-F-M)).

t(t01, L) :- r(xml("<a><b x='1'>hi</b></a>", D), D, L).
t(t02, L) :- r(xml("<a/>", D), D, L).
t(t03, L) :- r(xml("<?xml version='1.0'?><!-- c --><a> <b/> </a>", D), D, L).
t(t04, L) :- r(ls("<a> x <b/> </a>", D, [dialect(xml), space(remove)]), D, L).
t(t05, L) :- r(ls("<a> x <b/> </a>", D, [dialect(xml), space(preserve)]), D, L).
t(t06, L) :- r(xml("<a>&lt;&amp;&gt;&quot;&apos;&#65;&#x42;</a>", D), D, L).
t(t07, L) :- r(xml("<!DOCTYPE a [<!ENTITY e \"v<b>w</b>\">]><a>&e;</a>", D), D, L).
t(t08, L) :- r(ls("<!DOCTYPE a [<!ENTITY e \"eee\">]><a k='&e;'>&e;</a>", D, [dialect(xml)]), D, L).
t(t09, L) :- r(xml("<a><![CDATA[<x>&y;]]></a>", D), D, L).
t(t10, L) :- r(xml("<a><?go now?></a>", D), D, L).
t(t11, L) :- r(ls("<a xmlns='u:d' xmlns:p='u:p'><p:b p:k='v' j='w'/></a>", D, [dialect(xmlns)]), D, L).
t(t12, L) :- r(ls("<a xmlns:p='u:p'><p:b/></a>", D, [dialect(xmlns), keep_prefix(true)]), D, L).
t(t13, L) :- r(sgm("<!DOCTYPE a [<!ELEMENT a - - (b*)><!ELEMENT b - O (#PCDATA)>]><a><b>1<b>2</a>", D), D, L).
t(t14, L) :- r(sgm("<!DOCTYPE a [<!ELEMENT a - - (#PCDATA)><!ATTLIST a n NUMBER 7 t NAMES #IMPLIED>]><a t='x y'>z</a>", D), D, L).
t(t15, L) :- r(ls("<!DOCTYPE a [<!ELEMENT a - - (#PCDATA)><!ATTLIST a n NUMBER #IMPLIED>]><a n='12'></a>", D, [dialect(sgml), number(integer)]), D, L).
t(t16, L) :- r(sgm("<!DOCTYPE a [<!ELEMENT a - - (#PCDATA)><!ATTLIST a c (on|off) off>]><a on>q</a>", D), D, L).
t(t17, L) :- r(load_html(string("<p>one<p class=x>two<br>"), D, []), D, L).
t(t18, L) :- r(load_html(string("<html><head><title>T</title></head><body>&nbsp;&copy;</body></html>"), D, []), D, L).
t(t19, L) :- r(with_file("<ul><li>a<li>b</ul>", F, load_html(F, D, [])), D, L).
t(t20, L) :- r(load_xml(string("<a k='v'><b/>t</a>"), D, []), D, L).
t(t21, L) :- r(load_xml(string("<a xmlns='u'/>"), D, []), D, L).
t(t22, L) :- r(with_file("<r>file</r>", F, load_xml(F, D, [])), D, L).
t(t23, L) :- r(with_dtd(D, findall(P, (member(P, [doctype(_), elements(_), entities(_), notations(_)]), dtd_property(D, P)), Ps)), Ps, L).
t(t24, L) :- r(with_dtd(D, findall(M-C, dtd_property(D, element(b, M, C)), Ps)), Ps, L).
t(t25, L) :- r(with_dtd(D, (dtd_property(D, attributes(b, As)), findall(A-Ty-Df, (member(A, [k, c]), dtd_property(D, attribute(b, A, Ty, Df))), Ps), dtd_property(D, attribute(b, n, Tn, _)))), As-Tn-Ps, L).
t(t26, L) :- r(with_dtd(D, dtd_property(D, entity(c, V))), V, L).
t(t27, L) :- r(with_dtd(D, dtd_property(D, element(zz, M, C))), M-C, L).
t(t28, L) :- r(with_dtd(D, ls("<a><b k='1'>&e;</a>", Dom, [dtd(D), dialect(sgml)])), Dom, L).
t(t29, L) :- r((dtd(html5, D), dtd_property(D, doctype(T))), T, L).
t(t30, L) :- r(events((calls(C), sp([dialect(xml)], "<a k='v'>t<b/></a>", C)), Es), Es, L).
t(t31, L) :- r(events(sp([dialect(xml)], "<?p q?><!DOCTYPE a><a/>", [call(pi, on_pi), call(decl, on_decl)]), Es), Es, L).
t(t32, L) :- r(events(sp([dialect(xmlns)], "<a xmlns:p='u:p'/>", [call(xmlns, on_xmlns)]), Es), Es, L).
t(t33, L) :- r(events(sp([dialect(xml)], "<a></b></c></a>", [call(error, on_error)]), Es), Es, L).
t(t34, L) :- r(sp([dialect(xml)], "<a></b></c></d></a>", [max_errors(1), syntax_errors(quiet)]), t, L).
t(t35, L) :- r(events((calls(C), setup_call_cleanup(open_string("<a/><b/>", In), (new_sgml_parser(P, []), set_sgml_parser(P, dialect(xml)), sgml_parse(P, [source(In), parse(element)|C]), free_sgml_parser(P)), close(In))), Es), Es, L).
t(t36, L) :- r(setup_call_cleanup(open_string("<a>12</a>TRAIL", In), (new_sgml_parser(P, []), set_sgml_parser(P, dialect(xml)), sgml_parse(P, [source(In), document(D), content_length(9)]), free_sgml_parser(P), read_string(In, _, Rest)), close(In)), D-Rest, L).
t(t37, L) :- r(sp([dialect(xml), doctype(_)], "x<b/></a>y", [parse(content), document(D)]), D, L).
t(t38, L) :- r(sp([dialect(xml), space(sgml)], "<a>  p  </a>", [document(D)]), D, L).
t(t39, L) :- r((new_sgml_parser(P, []), set_sgml_parser(P, file('f.xml')), get_sgml_parser(P, file(F)), get_sgml_parser(P, dialect(Di)), free_sgml_parser(P)), F-Di, L).
t(t40, L) :- r(ls("<a/>", D, [dialect(nope)]), D, L).
t(t41, L) :- r(load_structure(no_such_file_s13sgml, D, []), D, L).
t(t42, L) :- r(sgml_parse(nope, []), t, L).
t(t43, L) :- r((new_sgml_parser(P, []), set_sgml_parser(P, nope(1))), t, L).
t(t44, L) :- r((new_sgml_parser(P, []), sgml_parse(P, [max_errors(x)])), t, L).
t(t45, L) :- r(new_dtd(_, D), D, L).
t(t46, L) :- r(with_catalogue("DOCTYPE zq13 \"~w\"\n", sgm("<zq13>x</zq13>", D)), D, L).
t(t47, L) :- r(with_catalogue("PUBLIC \"-//S13SGT//DTD Q//EN\" \"~w\"\n", sgm("<!DOCTYPE zq13 PUBLIC \"-//S13SGT//DTD Q//EN\"><zq13>y</zq13>", D)), D, L).
t(t48, L) :- r(att_doc("<a n=' foo \t bar ' m=' 1   2 ' t=' 3x  y '>x</a>", D), D, L).
t(t49, L) :- r(events(sp([dialect(xml)], "<a><b></b><c/></a>", [call(begin, on_b4), call(end, on_e4)]), Es), Es, L).
% a CDATA section inside an ignored marked section
t(t50, L) :- r(xml("<a>hello<![IGNORE[<![CDATA[y]]>]]></a>", D), D, L).
