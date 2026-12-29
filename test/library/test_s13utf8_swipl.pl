% The rows of test_s13utf8_swipl.jl: library(unicode) (packages/utf8proc/unicode.pl over unicode4pl.c). One program on
% both sides; each row prints its own answer.
:- use_module(library(unicode)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), error(F, _), R0 = ex(F)),
    copy_term(R0, R),
    numbervars(R, 0, _),
    format(atom(Line), "~W", [R, [quoted(true), numbervars(true)]]).

t(t01, L) :- r((unicode_property(0'A, category(C))), category(C), L).
t(t02, L) :- r((unicode_property(0'A, category('L'))), category('L'), L).
t(t03, L) :- r((unicode_property(0'A, category('Lu'))), category('Lu'), L).
t(t04, L) :- r((unicode_property(0'A, category(x))), category(x), L).
t(t05, L) :- r((unicode_property(0' , category(C))), category(C), L).
t(t06, L) :- r((unicode_property(0x301, combining_class(V))), combining_class(V), L).
t(t07, L) :- r((unicode_property(0'(, bidi_class(V))), bidi_class(V), L).
t(t08, L) :- r((unicode_property(0'(, bidi_mirrored(V))), bidi_mirrored(V), L).
t(t09, L) :- r((unicode_property(0'A, bidi_mirrored(V))), bidi_mirrored(V), L).
t(t10, L) :- r((unicode_property(0xBD, decomp_type(V))), decomp_type(V), L).
t(t11, L) :- r((unicode_property(0'A, decomp_type(V))), decomp_type(V), L).
t(t12, L) :- r((unicode_property(0xAD, ignorable(V))), ignorable(V), L).
t(t13, L) :- r((unicode_property(0'A, ignorable(V))), ignorable(V), L).
t(t14, L) :- r((unicode_property(0x1F600, boundclass(V))), boundclass(V), L).
t(t15, L) :- r((unicode_property(13, boundclass(V))), boundclass(V), L).
t(t16, L) :- r((unicode_property(0x4E00, width(V))), width(V), L).
t(t17, L) :- r((unicode_property(0x300, width(V))), width(V), L).
t(t18, L) :- r((unicode_property(0xA1, ambiguous_width(V))), ambiguous_width(V), L).
t(t19, L) :- r((unicode_property(0'A, ambiguous_width(V))), ambiguous_width(V), L).
t(t20, L) :- r((unicode_property(0x915, indic_conjunct_break(V))), indic_conjunct_break(V), L).
t(t21, L) :- r((unicode_property(0x94D, indic_conjunct_break(V))), indic_conjunct_break(V), L).
t(t22, L) :- r((unicode_property(0x300, indic_conjunct_break(V))), indic_conjunct_break(V), L).
t(t23, L) :- r((unicode_property(0'A, indic_conjunct_break(V))), indic_conjunct_break(V), L).
t(t24, L) :- r((unicode_property(0'a, uppercase(V))), uppercase(V), L).
t(t25, L) :- r((unicode_property(0'A, uppercase(V))), uppercase(V), L).
t(t26, L) :- r((unicode_property(0'A, lowercase(V))), lowercase(V), L).
t(t27, L) :- r((unicode_property(0'a, lowercase(V))), lowercase(V), L).
t(t28, L) :- r((unicode_property(0x1C6, titlecase(V))), titlecase(V), L).
t(t29, L) :- r((unicode_property(0'1, titlecase(V))), titlecase(V), L).
t(t30, L) :- r((unicode_property(0x378, category(V))), category(V), L).
t(t31, L) :- r((unicode_property(a, category(V))), category(V), L).
t(t32, L) :- r((unicode_property(-1, category(V))), category(V), L).
t(t33, L) :- r((unicode_property(0x110000, category(V))), category(V), L).
t(t34, L) :- r((unicode_property(ab, category(V))), category(V), L).
t(t35, L) :- r((unicode_property(3.0, category(V))), category(V), L).
t(t36, L) :- r((unicode_property(100000000000, category(V))), category(V), L).
t(t37, L) :- r((unicode_property(0'a, foo)), foo, L).
t(t38, L) :- r((unicode_property(0'a, foo(_,_))), foo(_,_), L).
t(t39, L) :- r((unicode_property(0'a, nope(V))), nope(V), L).
t(t40, L) :- r((unicode:'$unicode_property'(0'a, nope(V), true)), V, L).
t(t41, L) :- r((unicode:'$unicode_property'(0'a, category(V), foo)), V, L).
t(t42, L) :- r((findall(P, unicode_property(0'a, P), Ps)), Ps, L).
t(t43, L) :- r((findall(P, unicode_property(0x300, P), Ps)), Ps, L).
t(t44, L) :- r((findnsols(3, C, unicode_property(C, category('Lu')), Cs)), Cs, L).
t(t45, L) :- r((unicode_map('\x41\\x300\', Out, [compose])), Out, L).
t(t46, L) :- r((unicode_map('\xC0\', Out, [decompose])), Out, L).
t(t47, L) :- r((unicode_map('\xFB01\', Out, [compat,decompose])), Out, L).
t(t48, L) :- r((unicode_map('ABC\xC9\', Out, [casefold])), Out, L).
t(t49, L) :- r((unicode_map('\xC0\', Out, [decompose,stripmark])), Out, L).
t(t50, L) :- r((unicode_map("a\r\nb", Out, [nlf2lf])), Out, L).
t(t51, L) :- r((unicode_map([97,98], Out, [stable])), Out, L).
t(t52, L) :- r((unicode_map('', Out, [compose])), Out, L).
t(t53, L) :- r((unicode_map(abc, Out, [])), Out, L).
t(t54, L) :- r((unicode_map(abc, Out, 0)), Out, L).
t(t55, L) :- r((unicode_map('\xC0\', Out, 18)), Out, L).
t(t56, L) :- r((unicode_map('ab', Out, [charbound,decompose])), Out, L).
t(t57, L) :- r((unicode_map('\x2160\', Out, [compat,compose,stable])), Out, L).
t(t58, L) :- r((unicode_map('a\t\x1\b', Out, [stripcc])), Out, L).
t(t59, L) :- r((unicode_map('x\xAD\y', Out, [ignore])), Out, L).
t(t60, L) :- r((unicode_map('\x2019\\x2010\', Out, [lump])), Out, L).
t(t61, L) :- r((unicode_map('\x378\', Out, [rejectna])), Out, L).
t(t62, L) :- r((unicode_map(foo(x), Out, [])), Out, L).
t(t63, L) :- r((unicode_map(123, Out, [])), Out, L).
t(t64, L) :- r((unicode_map(abc, Out, [compose,decompose])), Out, L).
t(t65, L) :- r((unicode_map(abc, Out, [foo])), Out, L).
t(t66, L) :- r((unicode_map(abc, Out, [stripmark])), Out, L).
t(t67, L) :- r((unicode_map(abc, Out, foo)), Out, L).
t(t68, L) :- r((unicode_map(abc, Out, [compose(maybe)])), Out, L).
t(t69, L) :- r((unicode:unicode_option_mask([stable,compose,nlf2lf], M)), M, L).
t(t70, L) :- r((unicode:unicode_option_mask([compat,decompose,ignore,rejectna,nlf2ls,nlf2ps], M)), M, L).
t(t71, L) :- r((unicode:unicode_option_mask([stripcc,casefold,charbound,lump,stripmark], M)), M, L).
t(t72, L) :- r((unicode:unicode_option_mask(77, M)), M, L).
t(t73, L) :- r((unicode_nfd('\xC9\', A), atom_codes(A, Cs0)), Cs0, L).
t(t74, L) :- r((unicode_nfc('E\x301\', A), atom_codes(A, Cs0)), Cs0, L).
t(t75, L) :- r((unicode_nfkc_casefold('\x2160\A', A)), A, L).
t(t76, L) :- r((unicode_version(V)), V, L).
t(t77, L) :- r((unicode_version('1.0')), x, L).
t(t78, L) :- r((unicode_codepoint_valid(0'a)), x, L).
t(t79, L) :- r((unicode_codepoint_valid(0x378)), x, L).
t(t80, L) :- r((unicode_codepoint_valid(0xD800)), x, L).
t(t81, L) :- r((unicode_codepoint_valid(0x110000)), x, L).
t(t82, L) :- r((unicode_codepoint_valid(-1)), x, L).
t(t83, L) :- r((unicode_codepoint_valid(a)), x, L).
t(t84, L) :- r((atom_graphemes('e\x301\x\r\n\x1F1F3\\x1F1F1\\x1F1E9\', G)), G, L).
t(t85, L) :- r((atom_graphemes('', G)), G, L).
t(t86, L) :- r((atom_graphemes(abc, G)), G, L).
t(t87, L) :- r((atom_graphemes(A, [ab, "c", [100]])), A, L).
t(t88, L) :- r((atom_graphemes(A, [])), A, L).
t(t89, L) :- r((atom_graphemes(A, [a|_])), A, L).
t(t90, L) :- r((atom_graphemes(A, [f(x)])), A, L).
t(t91, L) :- r((atom_graphemes(A, [1])), A, L).
t(t92, L) :- r((atom_graphemes(12, G)), G, L).
t(t93, L) :- r((string_graphemes("a\x300\b", G)), G, L).
t(t94, L) :- r((string_graphemes(S, [a,b])), S, L).
t(t95, L) :- r((atom_graphemes(abc, [a,b,c])), x, L).
t(t96, L) :- r((atom_graphemes(abc, [a,bc])), x, L).

rows(96).

% t97 to t102: 10.1.21 (packages-utf8proc 8fca2af, 2e5d937), upstream's test_utf8proc.pl; the installed swipl is 10.1.20
% and does not give these answers (but for t101 and t102).
t(t97, L) :- r(findall(C, ( between(0x2066, 0x2069, U), unicode_property(U, bidi_class(C)) ), Cs), Cs, L).
t(t98, L) :- r(unicode_map('\u00AD', X, [ignore]), X, L).
t(t99, L) :-
    r(( atom_codes(A, [0x958, 0x958]), read_term_from_atom(A, T, [unicode_atoms(nfc)]), atom_codes(T, Cs) ), Cs, L).
t(t100, L) :-
    r(( format(atom(A), '~*c', [200, 0x958]), read_term_from_atom(A, T, [unicode_atoms(nfc)]), atom_length(T, N) ), N, L).
t(t101, L) :-
    r(( atom_codes(A, [0'a, 0x2126]), read_term_from_atom(A, T, [unicode_atoms(nfc)]), atom_codes(T, Cs) ), Cs, L).
t(t102, L) :- r(( atom_codes(A, [0x958]), read_term_from_atom(A, T, [unicode_atoms(error)]) ), T, L).
