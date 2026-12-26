% ORIGINAL: the debug support of library(semweb/rdf_db) (S13DIVSEM): every row writes to the error stream.
% Run by test_s13divsem_debug_swipl.jl, and by swipl 10.1.12 for the .err file:
%   /usr/local/bin/swipl -q -f none -F none -g main -t halt test_s13divsem_debug_swipl.pl </dev/null 2>FILE

:- use_module(library(semweb/rdf_db)).

main :-
    forall(clause(t(Name), _), row(Name)).

row(Name) :-
    format(user_error, '== ~w~n', [Name]),
    (   catch(t(Name), E, true)
    ->  (   var(E)
        ->  R = true
        ;   E = error(R, _)
        )
    ;   R = false
    ),
    rdf_debug(0),
    format(user_error, '-- ~q~n', [R]).

% the level
t(level_no_integer) :-
    rdf_debug(foo).
t(level_unbound) :-
    rdf_debug(_).
% the cloud of a predicate
t(cloud_none) :-
    rdf_db:rdf_print_predicate_cloud(nopred, true).
t(cloud_no_bool) :-
    rdf_assert(s, p, o),
    rdf_db:rdf_print_predicate_cloud(p, 42).
t(cloud_three) :-
    rdf_assert(p1, rdfs:subPropertyOf, p2),
    rdf_assert(p2, rdfs:subPropertyOf, p3),
    rdf_assert(x, p1, y),
    findall(P, rdf_has(x, p3, y, P), L),
    format(user_error, '~q~n', [L]),
    \+ rdf_has(x, p2, z).
% the references of a literal
t(refs_ok) :-
    rdf_assert(r1, lp, literal(abc)),
    rdf_assert(r2, lp, literal(abc)),
    rdf_assert(r3, lp, literal(type(xsd:string, abc))),
    rdf:rdf_checks(literal(abc)).
t(refs_none) :-
    rdf:rdf_checks(literal(never_seen)).
t(lookup_resource) :-
    \+ rdf_resource(only_looked_up),
    rdf_db:rdf_lookup_resource(only_looked_up),
    \+ rdf_resource(only_looked_up).
t(lookup_resource_type) :-
    rdf_db:rdf_lookup_resource(f(x)).
% the literals as print_literal writes them (level 2)
t(lit_plain) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal(plain)).
t(lit_lang) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal(lang(nl, hallo))).
t(lit_type) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal(type(t1, '12'))).
t(lit_integer) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal(42)).
t(lit_float) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal(1.5)).
t(lit_term) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal(type(t2, f('A b', 1, x)))).
t(lit_latin1) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal('caf\u00e9')).
t(lit_wide) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal('a\u4f60b')).
t(lit_nul) :-
    rdf_debug(2),
    rdf_assert(l1, lp, literal('a\000\b')).
t(lit_shared) :-
    rdf_debug(2),
    rdf_assert(l2, lp, literal(plain)).
t(lit_deleted) :-
    rdf_retractall(l1, lp, literal(1.5)),
    rdf_debug(2),
    rdf_gc.
% the search (level 3)
t(search) :-
    rdf_assert(q1, qp, o1, g:7),
    rdf_assert(q1, qp, o2, g),
    rdf_debug(3),
    findall(O, rdf(q1, qp, O), L),
    format(user_error, '~q~n', [L]).
t(search_prefix) :-
    rdf_assert(w1, wp, literal(aap)),
    rdf_assert(w2, wp, literal(aapje)),
    rdf_assert(w3, wp, literal(noot)),
    rdf_debug(3),
    findall(S, rdf(S, wp, literal(prefix(aap), _)), L),
    format(user_error, '~q~n', [L]).
t(search_between) :-
    rdf_assert(n1, np, literal(1)),
    rdf_assert(n2, np, literal(2)),
    rdf_assert(n3, np, literal(3)),
    rdf_debug(1),
    findall(S, rdf(S, np, literal(between(1,2), _)), L),
    format(user_error, '~q~n', [L]).
t(sub_property) :-
    rdf_assert(a1, sp1, b1),
    rdf_assert(a2, sp2, b2),
    rdf_warm_indexes([s, p, sp]),
    rdf_debug(3),
    rdf_assert(sp1, rdfs:subPropertyOf, sp0),
    rdf_assert(sp2, rdfs:subPropertyOf, sp0),
    findall(S-P, rdf_has(S, sp0, _, P), L0),
    msort(L0, L),
    format(user_error, '~q~n', [L]),
    rdf_retractall(sp2, rdfs:subPropertyOf, sp0).
t(inverse) :-
    rdf_assert(i1, ip, i2),
    rdf_set_predicate(ip, symmetric(true)),
    rdf_debug(1),
    findall(O, rdf_has(i2, ip, O), L),
    format(user_error, '~q~n', [L]).
t(cloud_after) :-
    rdf_db:rdf_print_predicate_cloud(sp1, true).
t(duplicate) :-
    rdf_assert(d1, dp, d2, g1),
    rdf_debug(3),
    rdf_assert(d1, dp, d2, g2).
t(snapshot) :-
    rdf_snapshot(S),
    rdf_debug(1),
    rdf_delete_snapshot(S).
t(monitor) :-
    rdf_debug(2),
    rdf_monitor(mon, [assert]),
    rdf_monitor(mon, [assert, retract]),
    rdf_monitor(mon, [-all]).
t(estimate) :-
    rdf_assert(e1, ep, e2),
    rdf_debug(1),
    rdf_predicate_property(ep, rdf_subject_branch_factor(F)),
    format(user_error, '~w~n', [F]).
t(uncollectable) :-
    rdf_assert(u1, up, u2),
    rdf_snapshot(_),
    rdf_retractall(u1, up, u2),
    rdf_debug(10),
    rdf_gc.
t(no_predicate) :-
    rdf_debug(5),
    \+ rdf(_, not_a_predicate, _).
t(new_predicate) :-
    rdf_debug(5),
    rdf_assert(z1, zp, z2).
t(reset) :-
    rdf_debug(2),
    rdf_reset_db.

mon(_).

rdf:rdf_checks(L) :-
    rdf_db:rdf_checks_literal_references(L).

% for the second test set only (cloud_type_error: the C goes on with what it did not fill)
cloud_type_error :-
    catch(rdf_db:rdf_print_predicate_cloud(f(x), true), error(type_error(rdf_predicate, _), _), true).
refs_type_error :-
    catch(rdf_db:rdf_checks_literal_references(f(x)), error(type_error(rdf_object, f(x)), _), true).
two_triples :-
    rdf_assert(h1, hp, h2),
    rdf_assert(h1, hp, h3),
    forall(rdf(h1, _, _), true).        % a query on the subject creates the hash of the subjects
