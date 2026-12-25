:- use_module(library(semweb/rdf_db)).

row(Out, Goal, Line) :-
    catch(( call(Goal) -> R = Out ; R = false ), error(E, _), row_error(E, R)),
    format(atom(Line), '~q', [R]).

row_error(type_error(_, Culprit), type_error(Culprit)) :- !.
row_error(E, E).

resources(true) :-
    rdf_assert(s, p, o),
    findall(R, rdf_resource(R), Rs),
    memberchk(s, Rs),
    memberchk(o, Rs),
    rdf_resource(s).

t(t01, L) :- row(true, lang_matches('en-GB', en), L).
t(t02, L) :- row(true, lang_matches(en, 'en-GB'), L).
t(t03, L) :- row(true, lang_matches('', en), L).
t(t04, L) :- row(true, lang_matches(en, '*'), L).
t(t05, L) :- row(true, rdf_is_bnode('_:a'), L).
t(t06, L) :- row(true, rdf_is_bnode('__b'), L).
t(t07, L) :- row(true, rdf_is_bnode('_'), L).
t(t08, L) :- row(true, rdf_is_bnode("_:a"), L).
t(t09, L) :- row(true, rdf_is_bnode(a), L).
t(t10, L) :- row(true, rdf_match_label(exact, a, a), L).
t(t11, L) :- row(true, rdf_match_label(icase, abc, 'ABC'), L).
t(t12, L) :- row(true, rdf_match_label(substring, bc, "abcd"), L).
t(t13, L) :- row(true, rdf_match_label(prefix, bc, abcd), L).
t(t14, L) :- row(true, rdf_match_label(word, cd, 'ab cd'), L).
t(t15, L) :- row(true, rdf_match_label(like, 'a*d', abcd), L).
t(t16, L) :- row(true, rdf_match_label(foo, a, a), L).
t(t17, L) :- row(true, rdf_match_label(icase, f(x), a), L).
t(t18, L) :- row(D, rdf_compare(D, a, b), L).
t(t19, L) :- row(D, rdf_compare(D, literal(a), b), L).
t(t20, L) :- row(D, rdf_compare(D, b, literal(a)), L).
t(t21, L) :- row(D, rdf_compare(D, literal(2), literal(10)), L).
t(t22, L) :- row(D, rdf_compare(D, literal(a), literal(a)), L).
t(t23, L) :- row(V, rdf_version(V), L).
t(t24, L) :- row(true, rdf_resource(123), L).
t(t25, L) :- row(true, rdf_resource(literal(a)), L).
t(t26, L) :- row(true, rdf_resource(nope), L).
t(t27, L) :- row(true, rdf_delete_snapshot(foo), L).
t(t28, L) :- row(T, resources(T), L).
