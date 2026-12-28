% The rows of test_s13divsgml_swipl.jl: the options, errors, messages and declarations of packages/sgml/sgml2pl.c and
% parser.c that test_s13sgml_swipl.pl leaves out. One program on both sides.
:- use_module(library(sgml)).

:- dynamic ev/1.
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), ( ctx(C, X), R = ex(F, X) )),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% the context of an error: the message or the file position of the package's own errors
ctx(C, none) :- var(C), !.
ctx(context(P, M), msg(M)) :- var(P), !.
ctx(file(F, L, LP, CP), file(F, L, LP, CP)) :- !.
ctx(_, other).

note(E) :- assertz(ev(E)).
on_begin(Tag, Atts, _) :- note(b(Tag, Atts)).
on_end(Tag, _) :- note(e(Tag)).
on_cdata(C, _) :- note(c(C)).
on_error(Severity, Message, _) :- note(m(Severity, Message)).
on_decl(T, _) :- note(d(T)).
on_begin_loc(Tag, _, P) :-
    get_sgml_parser(P, charpos(S, E)), get_sgml_parser(P, line(L)), get_sgml_parser(P, event_class(C)),
    get_sgml_parser(P, context(X)), note(b(Tag, S-E, L, C, X)).
on_begin_class(Tag, _, P) :- get_sgml_parser(P, event_class(C)), note(b(Tag, C)).
on_end_class(Tag, P) :- get_sgml_parser(P, event_class(C)), note(e(Tag, C)).
on_begin_allowed(Tag, _, P) :- get_sgml_parser(P, allowed(A)), msort(A, S), note(a(Tag, S)).
on_begin_fail(_, _, _) :- fail.
on_begin_throw(_, _, _) :- throw(error(mine, _)).
on_begin_sub(a, _, P) :- !, sgml_parse(P, [document(D), parse(content)]), note(sub(D)).
on_begin_sub(T, _, _) :- note(b(T)).
on_urlns(U, C, _) :- note(u(U)), atom_concat(c_, U, C).

% parse Text with the parser properties Props and the options Options
sp(Props, Text, Options) :-
    setup_call_cleanup(
        ( new_sgml_parser(P, []), open_string(Text, In) ),
        ( set_all(Props, P), sgml_parse(P, [source(In)|Options]) ),
        close(In)).

set_all([], _).
set_all([H|T], P) :- set_sgml_parser(P, H), set_all(T, P).

doc(Props, Text, Options, D) :- sp(Props, Text, [document(D), syntax_errors(quiet)|Options]).
events(Goal, Es) :- retractall(ev(_)), call(Goal), findall(E, ev(E), Es).
% the messages of the parser for Text
ms(Props, Text, Es) :- events(sp(Props, Text, [call(error, on_error), max_errors(-1)]), Es).

set(Option) :- new_sgml_parser(P, []), set_sgml_parser(P, Option).
opt(Option) :- new_sgml_parser(P, []), sgml_parse(P, [Option]).

decls("<!ELEMENT foo - - (a|b)*><!ELEMENT (a,b) - O (#PCDATA)><!ELEMENT s - - ((a,b?)+&(foo|#PCDATA)*)><!ELEMENT e - O EMPTY>\n\c
<!ENTITY amp SDATA \"38\"><!ENTITY xyz \"hello\"><!ENTITY cc CDATA \"cdt\"><!ENTITY pp PUBLIC \"-//X//Y\" \"u.txt\">\n\c
<!ENTITY ss SYSTEM \"sys.txt\"><!ENTITY pq PUBLIC \"-//X//Y\"><!NOTATION gif PUBLIC \"gifpub\" \"gifsys\">\n\c
<!ATTLIST foo x CDATA \"dx\" m NMTOKEN tok r (u|v) u i ID #IMPLIED q CDATA #REQUIRED f CDATA #FIXED \"ff\" nt NOTATION (gif) #IMPLIED>\n").

prop(P) :- new_dtd(foo, D), open_dtd(D, [], S), decls(T), write(S, T), close(S), dtd_property(D, P).

% the class of the events: opened and closed by omission (two ways), by a short tag, by a short reference
classes(Text, Es) :- events(sp([dialect(sgml)], Text, [call(begin, on_begin_class), call(end, on_end_class), syntax_errors(quiet)]), Es).

t(t01, L) :- r(set(dialect(1)), t, L).
t(t02, L) :- r(set(dialect(_)), t, L).
t(t03, L) :- r(set(dialect(nope)), t, L).
t(t04, L) :- r(set(space(nope)), t, L).
t(t05, L) :- r(set(defaults(maybe)), t, L).
t(t06, L) :- r(set(shorttag(_)), t, L).
t(t07, L) :- r(set(max_memory(x)), t, L).
t(t08, L) :- r(set(number(x)), t, L).
t(t09, L) :- r(set(encoding(x)), t, L).
t(t10, L) :- r(set(doctype(f(x))), t, L).
t(t11, L) :- r(set(line(x)), t, L).
t(t12, L) :- r(set(position(x)), t, L).
t(t13, L) :- r(set(_), t, L).
t(t14, L) :- r((new_sgml_parser(P, []), get_sgml_parser(P, nope(_))), t, L).
t(t15, L) :- r(opt(xml_no_ns(x)), t, L).
t(t16, L) :- r(opt(parse(x)), t, L).
t(t17, L) :- r(opt(syntax_errors(x)), t, L).
t(t18, L) :- r(opt(positions(x)), t, L).
t(t19, L) :- r(opt(content_length(x)), t, L).
t(t20, L) :- r(opt(call(nope, x)), t, L).
t(t21, L) :- r(opt(call(begin, 1)), t, L).
t(t22, L) :- r((new_dtd(a, D), open_dtd(D, [dialect(html)], _)), t, L).
t(t23, L) :- r(dtd_property(x, doctype(_)), t, L).
t(t24, L) :- r((new_dtd(a, D), sgml:'$dtd_property'(D, bad(1))), t, L).
t(t25, L) :- r(sp([dialect(xml)], "<a></b></c></d></a>", [max_errors(1), syntax_errors(quiet)]), t, L).
t(t26, L) :- r(sp([dialect(xml), file('f.xml')], "<a>\n</b></a>", [max_errors(0)]), t, L).
t(t27, L) :- r(sp([dialect(xml)], "<a></b></a>", [max_errors(0)]), t, L).
t(t28, L) :- r(events(sp([dialect(xml)], "<a k='1'/>", [call(begin, on_begin_throw)]), Es), Es, L).
t(t29, L) :- r(events(sp([dialect(xml)], "<a><b/></a>", [call(begin, on_begin_fail), call(end, on_end)]), Es), Es, L).
t(t30, L) :- r(events(sp([dialect(xml)], "<a>\n <b k='1'/></a>", [call(begin, on_begin_loc)]), Es), Es, L).
t(t31, L) :- r(events(sp([dialect(xml)], "<a>x<b>y</b></a>", [call(begin, on_begin_sub)]), Es), Es, L).
t(t32, L) :- r(events(sp([dialect(xmlns)], "<a xmlns='u:d' xmlns:p='u:p'><p:b p:k='v'/><p:c/></a>", [call(begin, on_begin), call(urlns, on_urlns)]), Es), Es, L).
t(t33, L) :- r(doc([dialect(xmlns), keep_prefix(true)], "<a xmlns='u:d' xmlns:p='u:p' p:k='v'><p:b/></a>", [], D), D, L).
t(t34, L) :- r(doc([dialect(xmlns), xmlns(p, 'u:q'), xmlns('u:z')], "<a><p:b/></a>", [], D), D, L).
t(t35, L) :- r(doc([dialect(xml), file('f.xml')], "<a><b k='1'/></a>", [positions(true)], D), D, L).
t(t36, L) :- r(doc([dialect(xml)], "<a k='v'>t</a>", [cdata(string), attribute_value(string)], D), D, L).
t(t37, L) :- r(doc([dialect(xml)], "<a>12</a><b/>", [content_length(9)], D), D, L).
t(t38, L) :- r(doc([dialect(xml), space(default)], "<a>\n p \n  q\n</a>", [], D), D, L).
t(t39, L) :- r(doc([dialect(xml), space(strict)], "<a>\n p <b/> \n</a>", [], D), D, L).
t(t40, L) :- r(doc([dialect(xml)], "<a xml:space='preserve'> <b xml:space='remove'> x  y </b> </a>", [], D), D, L).
t(t41, L) :- r(doc([dialect(sgml), number(integer)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ATTLIST a n NUMBER #IMPLIED l NUMBERS #IMPLIED>]><a n=12 l='1 2  x'></a>", [], D), D, L).
t(t42, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - (b|c)*><!ELEMENT (b,c) - O (#PCDATA)><!ENTITY q ENDTAG 'b'><!SHORTREF m '|' q><!USEMAP m b>]><a><b>x|y</a>", [], D), D, L).
t(t43, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ENTITY % i 'INCLUDE'><!ENTITY % n 'IGNORE'><![%i;[<!ELEMENT a - - (#PCDATA)>]]><![%n;[<!ELEMENT a - - EMPTY>]]>]><a>x<![CDATA[<&]]><![IGNORE[z]]></a>", [], D), D, L).
t(t44, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ENTITY s SDATA 'sd'><!ENTITY c CDATA '<b>'><!ENTITY p PI 'pp'><!ENTITY h '&#65;'>]><a>&s;&c;&p;&h;</a>", [], D), D, L).
t(t45, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - (b)><!ELEMENT b O O (#PCDATA)>]><a>text</a>", [], D), D, L).
t(t46, L) :- r(events(sp([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - (b,c?)><!ELEMENT (b,c) - O EMPTY>]><a><b><c></a>", [call(begin, on_begin_allowed)]), Es), Es, L).
t(t47, L) :- r(ms([dialect(xml)], "<a><b></a>", Es), Es, L).
t(t48, L) :- r(ms([dialect(xml)], "<a k=v>&nope;&#xZ;</a>", Es), Es, L).
t(t49, L) :- r(ms([dialect(xml)], "<a k='1' k='2'/>", Es), Es, L).
t(t50, L) :- r(ms([dialect(xml)], "<a><!-- x", Es), Es, L).
t(t51, L) :- r(ms([dialect(xmlns)], "<p:a q:k='1'/>", Es), Es, L).
t(t52, L) :- r(ms([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - (b)><!ELEMENT b - - (#PCDATA)><!ATTLIST a k (x|y) #REQUIRED n NUMBER #IMPLIED>]><a k=z n=q><c>t</c></a>", Es), Es, L).
t(t53, L) :- r(ms([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a><!ENTITY x><!FOO y><!ELEMENT b - - (c,d|e)>]><a></a>", Es), Es, L).
t(t54, L) :- r(ms([dialect(xml)], "<a b", Es), Es, L).
t(t55, L) :- r(events(sp([dialect(sgml)], "<!DOCTYPE a><!-- c --><a></a>", [call(decl, on_decl), parse(declaration)]), Es), Es, L).
t(t56, L) :- r(doc([dialect(html)], "<ul><li>a<li>b</ul><p>c<table><tr><td>d</table>", [], D), D, L).
t(t57, L) :- r(doc([dialect(xml), encoding('iso-8859-1')], "<a>\xe9\</a>", [], D), D, L).
t(t58, L) :- r(findall(P, (member(P, [elements(_), element(foo, _, _), element(s, _, _), element(e, _, _), element(zz, _, _), attributes(foo, _)]), prop(P)), Ps), Ps, L).
t(t59, L) :- r(findall(A-T-D, (member(A, [x, m, r, i, q, f, nt, zz]), prop(attribute(foo, A, T, D))), Ps), Ps, L).
t(t60, L) :- r(findall(E-V, (member(E, [amp, xyz, cc, pp, ss, pq, zz]), prop(entity(E, V))), Ps), Ps, L).
t(t61, L) :- r(prop(notations(N)), N, L).
t(t62, L) :- r(prop(notation(1, _)), t, L).
t(t63, L) :- r(sgml_register_catalog_file(x, nope), t, L).
t(t64, L) :- r((new_sgml_parser(P, []), set_all([line(7), linepos(3), charpos(40)], P), get_sgml_parser(P, dialect(D)), get_sgml_parser(P, doctype(T))), D-T, L).
% the end of the input is a character of its own for an empty document
t(t65, L) :- r(doc([dialect(xml)], "", [], D), D, L).
t(t66, L) :- r(doc([dialect(sgml)], "", [max_errors(-1)], D), D, L).
t(t67, L) :- r(doc([dialect(xml)], "<a>12</a>", [content_length(0)], D), D, L).
t(t68, L) :- r(doc([dialect(xml)], "<a>12</a>", [content_length(5)], D), D, L).
% the classes of an attribute value (digit, name, other), quoted and not; an EMPTY element that is closed
t(t69, L) :- r(ms([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ATTLIST a n NUMBER #IMPLIED u NUTOKEN #IMPLIED i NAME #IMPLIED t NMTOKEN #IMPLIED>]><a n=12 u='1x' i='x1' t='1x'></a><a n='1x' u='x1' i='1x' t='+'></a>", Es), Es, L).
t(t70, L) :- r(ms([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ATTLIST a n NUMBERS #IMPLIED u NUTOKENS #IMPLIED i NAMES #IMPLIED t NMTOKENS #IMPLIED>]><a n='1 2' u='1x 2' i='x y1' t='1 x'></a><a n='1 x' u='x' i='1 x' t='x +'></a>", Es), Es, L).
t(t71, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - (b|c)*><!ELEMENT b - O EMPTY><!ELEMENT c - - (#PCDATA)>]><a><b><c>x</c><b></a>", [], D), D, L).
t(t72, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ATTLIST a k (x|y1) #IMPLIED>]><a k=' Y1 '><a y1></a></a>", [], D), D, L).
t(t73, L) :- r(ms([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - (b|c)*><!ELEMENT b - O EMPTY><!ELEMENT c - - (#PCDATA)>]><a><b><c>x</c><b></a>", Es), Es, L).

% 10.1.21: the answers are those of its C (packages-sgml 13697a6fb), first asked with that C in swipl 10.1.20, now of 11.1.0
on_entity(E, _) :- note(ent(E)).
on_begin_free(_, _, P) :- catch(free_sgml_parser(P), error(E, _), true), ( E = permission_error(A, B, _) -> note(p(A, B)) ; note(E) ).
on_end_sub(_, P) :- catch(sgml_parse(P, [document(_), parse(content)]), error(E, context(_, M)), true), note(E-M).
on_begin_bad(T, _, P) :- catch(sgml_parse(P, [parse(nope)]), error(E, _), true), note(T-E).
dtd_of(Text, D) :- new_dtd(a, D), open_dtd(D, [], S), write(S, Text), close(S).
rep(0, _, "") :- !.
rep(N, S, T) :- length(L, N), maplist(=(S), L), atomics_to_string(L, T).
atomics_to_string(L, S) :- atomic_list_concat(L, A), atom_string(A, S).
cat(L, S) :- atomics_to_string(L, S).
t(t74, L) :- r(set(max_entity_expansion(x)), t, L).
t(t75, L) :- r(set(max_entity_expansion(-1)), t, L).
t(t76, L) :- r((set(max_entity_expansion(infinite)), set(max_entity_expansion(0)), set(max_entity_expansion(18446744073709551615))), t, L).
t(t77, L) :- r(ms([dialect(sgml), max_entity_expansion(5)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ENTITY x 'abcd'><!ENTITY y '&x;&x;'>]><a>&y;</a>", Es), Es, L).
t(t78, L) :- r(ms([dialect(sgml), max_entity_expansion(infinite)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ENTITY x 'abcd'><!ENTITY y '&x;&x;'>]><a>&y;</a>", Es), Es, L).
t(t79, L) :- r(ms([dialect(xml)], "<!DOCTYPE a [<!ELEMENT a ANY><!ENTITY x '&y;'><!ENTITY y '&x;'>]><a>&y;</a>", Es), Es, L).
t(t80, L) :- r(ms([dialect(xml)], "<!DOCTYPE a [<!ELEMENT a ANY><!ENTITY % x '%y;'><!ENTITY % y '%x;'>%y;]><a></a>", Es), Es, L).
t(t81, L) :- r(ms([dialect(xml)], "<a>&#xD800;&#1114112;&#65;</a>", Es), Es, L).
t(t82, L) :- r(doc([dialect(xml)], "<a k='x&#xD800;y'>&#1114112;&#65;</a>", [], D), D, L).
t(t83, L) :- r(events(sp([dialect(xml)], "<a>x&foo;y</a>", [call(entity, on_entity), call(end, on_end)]), Es), Es, L).
t(t84, L) :- r(doc([dialect(xml)], "<a>x&\u20AC\u4E2D;y</a>", [], D), D, L).
t(t85, L) :- r(events(sp([dialect(xml)], "<a/>", [call(begin, on_begin_free)]), Es), Es, L).
t(t86, L) :- r((new_sgml_parser(P, []), free_sgml_parser(P), catch(free_sgml_parser(P), error(existence_error(T, _), _), true)), T, L).
t(t87, L) :- r(events(sp([dialect(xml)], "<a><b/></a>", [call(end, on_end_sub)]), Es), Es, L).
t(t88, L) :- r(events(sp([dialect(xml)], "<a><b/></a>", [call(begin, on_begin_bad), call(end, on_end)]), Es), Es, L).
% an option error leaves the parser usable
t(t89, L) :- r((new_sgml_parser(P, []), set_sgml_parser(P, dialect(xml)), catch(sgml_parse(P, [parse(nope)]), _, true),
    open_string("<a>x</a>", In), sgml_parse(P, [source(In), document(D)]), free_sgml_parser(P)), D, L).
t(t90, L) :- r((dtd_of("<!ELEMENT a - - ANY>", D), dtd_property(D, internal_subset(I))), I, L).
t(t91, L) :- r((new_sgml_parser(P, []), open_string("<!DOCTYPE a [<!ELEMENT a - - ANY>]><a>x</a>", In), sgml_parse(P, [source(In), document(_)]), get_sgml_parser(P, dtd(D)), sgml:'$dtd_property'(D, internal_subset(I))), I, L).
t(t92, L) :- r((new_sgml_parser(P, []), open_string("<!DOCTYPE a [<!ELEMENT a - - ANY><!NOTATION n\u4E2D SYSTEM 'sy\u20AC'><!ENTITY n\u4E2D SYSTEM '\u20AC.txt'><!ENTITY p PUBLIC 'i\u20AC' 'u\u20AC'>]><a>x</a>", In), sgml_parse(P, [source(In), document(_)]), get_sgml_parser(P, dtd(D)),
    findall(V, sgml:'$dtd_property'(D, notation('n\u4E2D', V)), Ns), findall(V, (member(E, ['n\u4E2D', p]), sgml:'$dtd_property'(D, entity(E, V))), Vs)), Ns-Vs, L).
t(t93, L) :- r(prop(notation(gif, N)), N, L).
t(t94, L) :- r((dtd_of("<!NOTATION gif SYSTEM \"x\">", D), sgml:'$dtd_property'(D, notation(png, _))), t, L).
t(t95, L) :- r(ms([dialect(sgml)], "<!DOCTYPE a [<!SHORTREF m '' q>]><a></a>", Es), Es, L).
t(t96, L) :- rep(31, 'x', X), cat(["<!DOCTYPE a [<!SHORTREF m '", X, "' q>]><a></a>"], T), r(ms([dialect(sgml)], T, Es), Es, L).
t(t97, L) :- rep(32, 'x', X), cat(["<!DOCTYPE a [<!SHORTREF m '", X, "' q>]><a></a>"], T), r(ms([dialect(sgml)], T, Es), Es, L).
names(N, S) :- findall(X, (between(1, N, I), atom_concat(n, I, X)), Xs), atomic_list_concat(Xs, '|', S).
t(t98, L) :- names(256, X), cat(["<!DOCTYPE a [<!ELEMENT (", X, ") - - ANY>]><n1></n1>"], T), r(ms([dialect(sgml)], T, Es), Es, L).
t(t99, L) :- names(257, X), cat(["<!DOCTYPE a [<!ATTLIST a k NOTATION (", X, ") #IMPLIED>]><a></a>"], T), r((ms([dialect(sgml)], T, Es), maplist([m(S, M), S-P]>>sub_atom(M, 0, 50, _, P), Es, Ps)), Ps, L).
t(t100, L) :- names(257, X), cat(["<!DOCTYPE a [<!ATTLIST (", X, ") k CDATA #IMPLIED>]><a></a>"], T), r((ms([dialect(sgml)], T, Es), maplist([m(S, M), S-P]>>sub_atom(M, 0, 50, _, P), Es, Ps)), Ps, L).
t(t101, L) :- rep(300, '7', X), cat(["<!DOCTYPE a [<!ELEMENT a - - ANY><!ATTLIST a n NUTOKEN ", X, ">]><a></a>"], T), r((ms([dialect(sgml)], T, Es), maplist([m(S, M), S-P]>>sub_atom(M, 0, 20, _, P), Es, Ps)), Ps, L).
t(t102, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ATTLIST a n NAMES 'p q'><!ATTLIST a n NAMES 'r' o NAMES s>]><a></a>", [], D), D, L).
t(t103, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ENTITY x SYSTEM 'no-such-file.txt'>]><a>&x;</a>", [], D), D, L).
t(t104, L) :- r(ms([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - ANY><!ENTITY x CDATA SYSTEM 'no-such-file.txt'>]><a>&x;</a>", Es), Es, L).
t(t105, L) :- r(ms([dialect(sgml)], "<!DOCTYPE a [<!ENTITY % x SYSTEM 'no-such-file.txt'>%x;<!ELEMENT a - - ANY>]><a></a>", Es), Es, L).
t(t106, L) :- r(ms([dialect(xml)], "<!DOCTYPE a SYSTEM 'no-such-file.dtd'><a></a>", Es), Es, L).
t(t107, L) :- r(ms([dialect(xml)], "<!DOCTYPE a SYSTEM 'no-such-file.dtd' [<!ELEMENT a ANY>]><a></a>", Es), Es, L).
t(t108, L) :- r(doc([dialect(sgml)], "<!DOCTYPE a [<!ELEMENT a - - ANY>]><a><![IGNORE[x]]>y<![CDATA[z]]></a>", [], D), D, L).
t(t109, L) :- r(doc([dialect(xmlns)], "<a xmlns:p='u:p'><b><c><p:d/></c></b></a>", [], D), D, L).
t(t110, L) :- r(doc([dialect(xml), max_memory(4)], "<a>abcdefgh</a>", [max_errors(-1)], D), D, L).
bytes(Bs, Props, Options) :-
    setup_call_cleanup(
        ( tmp_file(lk_s13divsgml, F), open(F, write, Out, [type(binary)]), maplist(put_byte(Out), Bs), close(Out),
          new_sgml_parser(P, []), open(F, read, In, [type(binary)]) ),
        ( set_all(Props, P), sgml_parse(P, [source(In)|Options]) ),
        ( close(In), delete_file(F) )).
doc8(Bs, D, Es) :- append([`<a>`, Bs, `</a>`], T), events(bytes(T, [dialect(xml), encoding('utf-8')], [document(D), call(error, on_error), max_errors(-1)]), Es).
t(t111, L) :- r(doc8([0xe2, 0x82, 0xac], D, Es), D-Es, L).
t(t112, L) :- r(doc8([0xc3, 0'x], D, Es), D-Es, L).
t(t113, L) :- r(doc8([0xc0, 0x80], D, Es), D-Es, L).
t(t114, L) :- r(doc8([0xed, 0xa0, 0x80], D, Es), D-Es, L).
t(t115, L) :- r(doc8([0xe0, 0x80, 0xaf], D, Es), D-Es, L).
t(t116, L) :- r(doc8([0xf4, 0x90, 0x80, 0x80], D, Es), D-Es, L).
t(t117, L) :- r(doc8([0xf0, 0x9f, 0x98, 0x80], D, Es), D-Es, L).
t(t118, L) :- r((new_dtd(a, D), open_dtd(D, [dialect(xml)], S), write(S, "<!ELEMENT A (#PCDATA)>"), close(S), dtd_property(D, elements(E))), E, L).
t(t119, L) :- r((new_dtd(a, D), catch(open_dtd(D, [dialect(nope)], _), error(E, _), true), sgml:'$dtd_property'(D, elements(Es))), E-Es, L).
t(t120, L) :- findall(X, (between(1, 70, I), J is I+1, format(atom(X), "<!ENTITY e~w '&e~w;'>", [I, J])), Xs), atomic_list_concat(Xs, X0),
    cat(["<!DOCTYPE a [<!ELEMENT a ANY>", X0, "<!ENTITY e71 'x'>]><a>&e1;</a>"], T), r(ms([dialect(xml)], T, Es), Es, L).
t(t121, L) :- r(doc([dialect(xml), max_memory(-1)], "<a>abcdefgh</a>", [max_errors(-1)], D), D, L).
% the class of the events (classes/2)
t(t122, L) :- r(classes("<!DOCTYPE a [<!ELEMENT a O O (b+)><!ELEMENT b O O (#PCDATA)>]>hello", Es), Es, L).
t(t123, L) :- r(classes("<!DOCTYPE a [<!ELEMENT a O O (b+)><!ELEMENT b - O (#PCDATA)>]><a><b/xx/<b>y", Es), Es, L).
t(t124, L) :- r(classes("<!DOCTYPE a [<!ELEMENT a O O (c)><!ELEMENT c O O (b+)><!ELEMENT b - O (#PCDATA)>]><b>y</b>", Es), Es, L).
t(t125, L) :- r(classes("<!DOCTYPE a [<!ELEMENT a - - (b+)><!ELEMENT b - - (#PCDATA)><!ENTITY nb \"</b><b>\"><!SHORTREF m \"&#RS;\" nb><!USEMAP m b>]><a><b>x\ny</b></a>", Es), Es, L).
