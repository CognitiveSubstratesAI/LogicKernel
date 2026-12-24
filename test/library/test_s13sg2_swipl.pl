% The rows of test_s13sg2_swipl.jl: the predicates of packages/sgml/quote.c, loaded from the foreign library
% sgml2pl into one small module (library(sgml) itself needs the parser). ONE program on both sides.
:- module(s13sg2_rows, [t/2]).
:- encoding(utf8).
:- use_foreign_library(foreign(sgml2pl)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

t(t01, L) :- r(xml_quote_attribute('a<b>&"c\'', X, utf8), X, L).
t(t02, L) :- r(xml_quote_attribute("plain", X, utf8), X, L).
t(t03, L) :- r(xml_quote_attribute('', X, utf8), X, L).
t(t04, L) :- r(xml_quote_attribute(a, X, foo), X, L).
t(t05, L) :- r(xml_quote_attribute(a, X, _), X, L).
t(t06, L) :- r(xml_quote_attribute(a, X, 1), X, L).
t(t07, L) :- r(xml_quote_attribute(f(x), X, utf8), X, L).
t(t08, L) :- r(xml_quote_attribute(_, X, utf8), X, L).
t(t09, L) :- r(xml_quote_cdata('é<"', X, ascii), X, L).
t(t10, L) :- r(xml_quote_cdata('é<"\'&>', X, utf8), X, L).
t(t11, L) :- r(xml_quote_attribute('é€', X, iso_latin_1), X, L).
t(t12, L) :- r(xml_quote_attribute('é€', X, unicode), X, L).
t(t13, L) :- r(xml_name('a-b', utf8), x, L).
t(t14, L) :- r(xml_name('1a', utf8), x, L).
t(t15, L) :- r(xml_name('é', ascii), x, L).
t(t16, L) :- r(xml_name('αβ', utf8), x, L).
t(t17, L) :- r(xml_name('αβ', iso_latin_1), x, L).
t(t18, L) :- r(xml_name('', utf8), x, L).
t(t19, L) :- r(xml_name(f(x), utf8), x, L).
t(t20, L) :- r(xml_name(12, utf8), x, L).
t(t21, L) :- r(xml_name('_a.b:c', utf8), x, L).
t(t22, L) :- r(xml_basechar(a), x, L).
t(t23, L) :- r(xml_basechar(0'1), x, L).
t(t24, L) :- r(xml_basechar(ab), x, L).
t(t25, L) :- r(xml_basechar(_), x, L).
t(t26, L) :- r(xml_ideographic('〇'), x, L).
t(t27, L) :- r(xml_digit('1'), x, L).
t(t28, L) :- r(xml_extender('·'), x, L).
t(t29, L) :- r(xml_combining_char(a), x, L).
t(t30, L) :- r(iri_xml_namespace('http://x.org/ns#name', N, Lc), N-Lc, L).
t(t31, L) :- r(iri_xml_namespace('http://x.org/1a', N, Lc), N-Lc, L).
t(t32, L) :- r(iri_xml_namespace('http://αβ.org/a#γδ', N, Lc), N-Lc, L).
t(t33, L) :- r(iri_xml_namespace("abc", N), N, L).
t(t34, L) :- r(iri_xml_namespace(12, N), N, L).
t(t35, L) :- r(iri_xml_namespace(_, N), N, L).
