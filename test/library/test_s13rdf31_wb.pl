:- use_module(library(semweb/rdf_db)).

% Each row starts from the empty database (one engine or process per row); its line is the ~q of the answer or of the formal error term.
row(Goal, Out, Line) :-
    rdf_reset_db,
    catch(( call(Goal) -> R = Out ; R = false ), error(E, _), R = error(E)),
    numbervars(R, 0, _),
    format(atom(Line), '~W', [R, [quoted(true), numbervars(true)]]).

all(T, G, L) :- findall(T, G, L).

% whether the row before left a query open: the reset is refused then
reset(R) :-
    catch((rdf_reset_db, R = closed), error(permission_error(reset, rdf_db, default), _), R = open).

base :-
    rdf_assert(a, p, b), rdf_assert(b, p, c), rdf_assert(c, p, d), rdf_assert(d, p, a),
    rdf_assert(a, q, x, g1), rdf_assert(a, q, x, g2), rdf_assert(a, r, literal('Abc def')).

subs :-
    rdf_set_predicate(p, transitive(true)),
    rdf_assert(p1, rdfs:subPropertyOf, p), rdf_assert(s, p1, o1), rdf_assert(s, p, o0).

lits :-
    forall(member(V, ['delta', 'Alpha', 'charlie', 'bravo', 'alphabet']), rdf_assert(s, l, literal(V))),
    rdf_assert(s, l, literal(type(t, '7'))), rdf_assert(s, l, literal(lang(en, 'echo'))).

% predicate properties and administration (rdf_db_admin)
t(t01, L) :- row((base, all(P, rdf_current_predicate(P), Ps0), sort(Ps0, Ps)), Ps, L).
t(t02, L) :- row((base, all(P, rdf_predicate_property(p, P), Ps)), Ps, L).
t(t03, L) :- row((rdf_set_predicate(k, inverse_of(j)),
                  all(I-J, (rdf_predicate_property(k, inverse_of(I)), rdf_predicate_property(j, inverse_of(J))), Ps)), Ps, L).
t(t04, L) :- row((rdf_set_predicate(k, symmetric(true)), all(I, rdf_predicate_property(k, inverse_of(I)), Is),
                  all(S, rdf_predicate_property(k, symmetric(S)), Ss),
                  rdf_set_predicate(k, symmetric(false)), all(I2, rdf_predicate_property(k, inverse_of(I2)), Is2)),
                 Is-Ss-Is2, L).
t(t05, L) :- row((rdf_set_predicate(k, transitive(true)), all(B, rdf_predicate_property(k, transitive(B)), Bs),
                  rdf_set_predicate(k, transitive(false)), all(B2, rdf_predicate_property(k, transitive(B2)), B2s)),
                 Bs-B2s, L).
t(t06, L) :- row((base, rdf_predicate_property(p, triples(N)), rdf_predicate_property(q, triples(M))), N-M, L).
t(t07, L) :- row(rdf_set_predicate(k, foo(true)), yes, L).
t(t08, L) :- row(rdf_set_predicate(k, transitive(maybe)), yes, L).
t(t09, L) :- row(rdf_predicate_property(p, foo(_)), yes, L).
t(t10, L) :- row((base, all(X, rdf_reachable(a, p, X), Xs)), Xs, L).
t(t11, L) :- row((base, all(X, rdf_reachable(X, p, a), Xs)), Xs, L).
t(t12, L) :- row((base, all(X-D, rdf_reachable(a, p, X, 2, D), Xs)), Xs, L).
t(t13, L) :- row((base, all(X-D, rdf_reachable(a, p, X, infinite, D), Xs)), Xs, L).
t(t14, L) :- row((base, all(X-Y, (rdf_reachable(a, p, X), rdf_reachable(b, p, Y)), Ps), length(Ps, N)), N, L).
t(t15, L) :- row(rdf_reachable(_, p, _), yes, L).
t(t16, L) :- row((base, rdf_reachable(a, p, c)), yes, L).
t(t17, L) :- row((base, rdf_reachable(a, p, x)), yes, L).
t(t18, L) :- row((base, all(X, limit(2, rdf_reachable(a, p, X)), Xs), all(Y, rdf_reachable(c, p, Y), Ys)), Xs-Ys, L).

% statistics, generation, snapshot, indexes, reset (rdf_db_info)
t(t19, L) :- row((base, all(N, rdf_statistics(triples(N)), Ns)), Ns, L).
t(t20, L) :- row((base, rdf_db:rdf_statistics_(resources(R)), rdf_db:rdf_statistics_(predicates(P)),
                  rdf_db:rdf_statistics_(graphs(G))), R-P-G, L).
t(t21, L) :- row((base, rdf_db:rdf_statistics_(literals(N)), rdf_db:rdf_statistics_(lingering(Li)),
                  (rdf_db:rdf_statistics_(duplicates(D)) -> true ; D = none)), N-Li-D, L).
t(t22, L) :- row(rdf_db:rdf_statistics_(foo(_)), yes, L).
t(t23, L) :- row(rdf_db:rdf_statistics_(3), yes, L).
t(t24, L) :- row((base, rdf_db:rdf_statistics_(triples(g1, N)), rdf_db:rdf_statistics_(triples(nog, M))), N-M, L).
t(t25, L) :- row((all(K, (rdf_db:rdf_statistics_(S), (var(S) -> K = var ; functor(S, F, A), K = F/A)), Ks)), Ks, L).
t(t26, L) :- row((rdf_db:rdf_statistics_(indexed(A,B,_,_,_,_,_,_,_,_,_,_,_,_,_,_))), A-B, L).
t(t27, L) :- row((base, rdf_db:rdf_statistics_(gc(C, R, _, _))), C-R, L).
t(t28, L) :- row((rdf_generation(G0), rdf_assert(a, b, c), rdf_generation(G1), D is G1 - G0), D, L).
t(t29, L) :- row(rdf_transaction((rdf_assert(a, b, c), rdf_generation(_+N))), N, L).
t(t30, L) :- row(rdf_transaction((rdf_generation(G), (G = _+_ -> K = plus ; K = plain))), K, L).
t(t31, L) :- row((rdf_snapshot(S), rdf_assert(a, b, c), all(x, rdf_transaction(rdf(a, b, c), x, [snapshot(S)]), Xs)), Xs, L).
t(t32, L) :- row(rdf_set(hash(x, size, 2)), yes, L).
t(t33, L) :- row(rdf_set(bar), yes, L).
t(t34, L) :- row(rdf_set(hash(s, size, a)), yes, L).
t(t35, L) :- row(rdf_set(hash(s, optimize_threshold, 20)), yes, L).
t(t36, L) :- row(rdf_set(hash(s, optimize_threshold, 19)), yes, L).
t(t37, L) :- row(rdf_set(hash(s, average_chain_len, 2)), yes, L).
t(t38, L) :- row(rdf_set(hash(s, foo, 3)), yes, L).
t(t39, L) :- row(rdf_warm_indexes([x]), yes, L).
t(t40, L) :- row(rdf_warm_indexes([spg]), yes, L).
t(t41, L) :- row(rdf_warm_indexes(a), yes, L).
t(t42, L) :- row(rdf_warm_indexes([f(x)]), yes, L).
t(t43, L) :- row(rdf_warm_indexes(['', s, "po", sp]), yes, L).
t(t44, L) :- row(rdf_transaction(rdf_reset_db), yes, L).
t(t45, L) :- row((base, rdf_reset_db, rdf_db:rdf_statistics_(triples(N)), rdf_db:rdf_statistics_(predicates(P)),
                  rdf_db:rdf_statistics_(graphs(G)), rdf_db:rdf_statistics_(literals(Li)), rdf_assert(a, p, literal(z)),
                  all(O, rdf(a, p, O), Os)), N-P-G-Li-Os, L).

% rdf/3,4, rdf_has, the search itself (rdf_db_query, rdf_db_cursor)
t(t46, L) :- row((base, all(S-O, rdf(S, p, O), R0), sort(R0, R)), R, L).
t(t47, L) :- row((base, all(P-O, rdf(a, P, O), R0), msort(R0, R)), R, L).
t(t48, L) :- row((base, all(G, rdf(a, q, x, G), R0), msort(R0, R)), R, L).
t(t49, L) :- row((base, all(x, rdf(a, q, x), R)), R, L).
t(t50, L) :- row((subs, all(O, rdf(s, p, O), A), all(O2-P, rdf_has(s, p, O2, P), B0), msort(B0, B)), A-B, L).
t(t51, L) :- row((rdf_set_predicate(k, inverse_of(j)), rdf_assert(a, j, b), all(O-P, rdf_has(b, k, O, P), R)), R, L).
t(t52, L) :- row((rdf_set_predicate(k, symmetric(true)), rdf_assert(a, k, b), all(X-Y, rdf_has(X, k, Y), R0), msort(R0, R)), R, L).
t(t53, L) :- row((lits, all(V, rdf(s, l, literal(V)), R0), msort(R0, R)), R, L).
t(t54, L) :- row((lits, all(V, rdf(s, l, literal(prefix(alp), V)), R)), R, L).
t(t55, L) :- row((lits, all(V, rdf(s, l, literal(substring(HA), V)), R0), HA = ha, msort(R0, R)), R, L).
t(t56, L) :- row((lits, HA = ha, all(V, rdf(s, l, literal(substring(HA), V)), R0), msort(R0, R)), R, L).
t(t57, L) :- row((lits, all(V, rdf(s, l, literal(between(alphabet, charlie), V)), R)), R, L).
t(t58, L) :- row((lits, all(V, rdf(s, l, literal(le(bravo), V)), R)), R, L).
t(t59, L) :- row((lits, all(V, rdf(s, l, literal(ge(charlie), V)), R)), R, L).
t(t60, L) :- row((lits, all(V, rdf(s, l, literal(exact(alpha), V)), R)), R, L).
t(t61, L) :- row((lits, all(V, rdf(s, l, literal(icase(alpha), V)), R)), R, L).
t(t62, L) :- row((base, rdf_estimate_complexity(_, p, _, N), rdf_estimate_complexity(a, _, _, M),
                  rdf_estimate_complexity(_, nop, _, Z)), N-M-Z, L).
t(t63, L) :- row((lits, all(x, rdf_current_literal(type(t, '7')), A), all(x, rdf_current_literal(zz), B),
                  all(V, rdf_current_literal(V), Vs), length(Vs, N)), A-B-N, L).
t(t64, L) :- row(rdf(f(x), p, _), yes, L).
t(t65, L) :- row((base, all(X-Y, (rdf(X, p, Y), rdf(Y, p, _)), R), length(R, N)), N, L).
t(t66, L) :- row((base, rdf(a, p, B), !, rdf(B, p, C)), B-C, L).

% states of the pools, two of one predicate open at once, and freed by a cut
t(t67, L) :- row((base, all(P-Q, limit(3, (rdf_current_predicate(P), rdf_current_predicate(Q))), R), length(R, N)), N, L).
t(t68, L) :- row((base, all(x, (rdf_predicate_property(p, A), rdf_predicate_property(q, B), A \== B), R),
                  length(R, N)), N, L).
t(t69, L) :- row((base, rdf_predicate_property(p, _), !, rdf_reset_db), yes, L).
t(t70, L) :- row((base, rdf_reachable(a, p, _), !, rdf_reset_db), yes, L).
t(t71, L) :- row((base, findall(P, rdf_predicate_property(p, P), _), rdf_reset_db), yes, L).
% a state of the pool used again, and a search cut off before the reset
t(t72, L) :- row((lits, all(x, rdf(s, l, literal(prefix(alp), _)), A), all(x, rdf(s, l, _), B),
                  length(A, N), length(B, M)), N-M, L).
t(t73, L) :- row((base, rdf(a, p, _), !, rdf_reset_db), yes, L).
% calls that leave their query open: no reset after them
t(t74, L) :- row((catch(rdf_set_predicate(p, transitive(foo)), error(E, _), true), rdf_reset_db), E, L).
t(t75, L) :- row((catch(rdf_predicate_property(1, symmetric(_)), error(E, _), true), rdf_reset_db), E, L).
% transitive search over a sub property, asserted before and after the triples, and over an inverse
t(t76, L) :- row((rdf_assert(p1, rdfs:subPropertyOf, p), rdf_assert(s, p1, m), rdf_assert(m, p, e),
                  all(O, rdf_reachable(s, p, O), R0), msort(R0, R)), R, L).
t(t77, L) :- row((rdf_set_predicate(p, inverse_of(ip)), rdf_assert(b, p, a), rdf_assert(c, p, b),
                  all(O, rdf_reachable(a, ip, O), R0), msort(R0, R)), R, L).
t(t78, L) :- row((rdf_assert(s, p1, m), rdf_assert(m, p, e), rdf_assert(p1, rdfs:subPropertyOf, p),
                  all(O, rdf_reachable(s, p, O), R0), msort(R0, R)), R, L).

% for the white-box rows about the cloud hashes (no reset inside: the test sets the hashes of p and p1 first)
s13_empty(done) :- rdf_reset_db.
s13_reach(A) :-
    rdf_assert(s, p1, m), rdf_assert(m, p, e), rdf_assert(p1, rdfs:subPropertyOf, p),
    findall(O, rdf_reachable(s, p, O), R0), msort(R0, R), format(atom(A), '~w', [R]).
s13_has(A) :- findall(O, rdf_has(s, p, O), R), format(atom(A), '~w', [R]).
