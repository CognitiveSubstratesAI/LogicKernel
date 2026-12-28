% The rows of test_s13rdf32_swipl.jl: library(semweb/rdf_db) as a user calls it. ONE program on both sides.
% Each row empties the database first. Answers whose order the C does not fix are sorted. The files of
% rdf_save_db are written in the working directory.
:- use_module(library(semweb/rdf_db)).
:- use_module(library(lists)).
:- use_module(library(yall)).
:- discontiguous t/2.
:- dynamic seen/1.

r(Goal, T, Line) :-
    rdf_reset_db,
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

% the sorted answers, duplicates kept
q(T, G, L) :- findall(T, G, L0), msort(L0, L).

base :-
    rdf_assert(a, p, b), rdf_assert(a, p, c), rdf_assert(a, r, b),
    rdf_assert(d, p, b), rdf_assert(d, r, e, g1).

all3(L) :- q(rdf(S,P,O), rdf(S,P,O), L).
all4(L) :- q(rdf(S,P,O,G), rdf(S,P,O,G), L).

lits :-
    rdf_assert(s, p, literal(hello)),
    rdf_assert(s, p, literal(lang(en, 'Hello World'))),
    rdf_assert(s, p, literal(lang('en-GB', colour))),
    rdf_assert(s, p, literal(lang(nl, hallo))),
    rdf_assert(s, p, literal(type(t_int, '3'))),
    rdf_assert(s, p, literal(type(t_int, 7))),
    rdf_assert(s, p, literal(42)).

sub('http://www.w3.org/2000/01/rdf-schema#subPropertyOf').

chain :-
    rdf_assert(n1, next, n2), rdf_assert(n2, next, n3),
    rdf_assert(n3, next, n4), rdf_assert(n2, next, n5).

% --- assert and rdf/3, rdf/4 in every instantiation pattern
t(t01, Ln) :- r((base, all3(L)), L, Ln).
t(t02, Ln) :- r((base, q(P-O, rdf(a,P,O), L)), L, Ln).
t(t03, Ln) :- r((base, q(S-O, rdf(S,p,O), L)), L, Ln).
t(t04, Ln) :- r((base, q(S-P, rdf(S,P,b), L)), L, Ln).
t(t05, Ln) :- r((base, q(O, rdf(a,p,O), L)), L, Ln).
t(t06, Ln) :- r((base, q(P, rdf(a,P,b), L)), L, Ln).
t(t07, Ln) :- r((base, q(S, rdf(S,p,b), L)), L, Ln).
t(t08, Ln) :- r((base, rdf(a,p,b)), true, Ln).
t(t09, Ln) :- r((base, rdf(b,p,a)), true, Ln).
t(t10, Ln) :- r((base, all4(L)), L, Ln).
t(t11, Ln) :- r((base, q(S-P-O, rdf(S,P,O,g1), L)), L, Ln).
t(t12, Ln) :- r((base, q(G, rdf(a,p,b,G), L)), L, Ln).
t(t13, Ln) :- r((rdf_assert(a,p,b), rdf_assert(a,p,b), rdf_assert(a,p,b,g2), all3(L), all4(L4)), L-L4, Ln).
t(t14, Ln) :- r((rdf_assert(a,p,b,g:12), rdf_assert(a,p,c,g:13), q(O-G, rdf(a,p,O,G), L),
                 q(O2, rdf(a,p,O2,g), L2), q(O3, rdf(a,p,O3,g:13), L3)), L-L2-L3, Ln).

% --- literals, language and type
t(t15, Ln) :- r((lits, q(O, rdf(s,p,O), L)), L, Ln).
t(t16, Ln) :- r((lits, q(Lg-V, rdf(s,p,literal(lang(Lg,V))), L)), L, Ln).
t(t17, Ln) :- r((lits, q(V, rdf(s,p,literal(type(t_int,V))), L)), L, Ln).
t(t18, Ln) :- r((lits, q(V, rdf(s,p,literal(V)), L)), L, Ln).
t(t19, Ln) :- r((lits, q(S, rdf(S,p,literal(hello)), L)), L, Ln).
t(t20, Ln) :- r((lits, q(V, rdf(s,p,literal(prefix(hel),V)), L)), L, Ln).
t(t21, Ln) :- r((lits, q(V, rdf(s,p,literal(substring('lo W'),V)), L)), L, Ln).
t(t22, Ln) :- r((lits, q(V, rdf(s,p,literal(word(world),V)), L)), L, Ln).
t(t23, Ln) :- r((lits, q(V, rdf(s,p,literal(exact(hallo),V)), L)), L, Ln).
t(t24, Ln) :- r((lits, q(V, rdf(s,p,literal(like('h*o'),V)), L)), L, Ln).
t(t25, Ln) :- r((rdf_assert(s,p,literal(b)), rdf_assert(s,p,literal(a)), rdf_assert(s,p,literal(d)),
                 rdf_assert(s,p,literal(c)), findall(V, rdf(s,p,literal(between(b,c),V)), L)), L, Ln).
t(t26, Ln) :- r(rdf_assert(literal(x), p, o), true, Ln).
t(t27, Ln) :- r(rdf_assert(s, p, f(x)), true, Ln).
t(t28, Ln) :- r(rdf_assert(_, p, o), true, Ln).
t(t29, Ln) :- r((lits, q(X, rdf_current_literal(X), L)), L, Ln).

% --- rdf_has and properties of predicates
t(t30, Ln) :- r((sub(Sub), rdf_assert(p1, Sub, p0), rdf_assert(x, p1, y), rdf_assert(x, p0, z),
                 q(O-R, rdf_has(x, p0, O, R), L), q(O2, rdf_has(x, p1, O2), L2)), L-L2, Ln).
t(t31, Ln) :- r((rdf_set_predicate(near, symmetric(true)), rdf_assert(u, near, v),
                 q(X, rdf_has(v, near, X), L), q(Y, rdf(v, near, Y), L2)), L-L2, Ln).
t(t32, Ln) :- r((rdf_set_predicate(parent, inverse_of(child)), rdf_assert(kid, parent, mum),
                 q(X, rdf_has(mum, child, X), L)), L, Ln).
t(t33, Ln) :- r((rdf_set_predicate(anc, transitive(true)),
                 q(P, (member(P, [symmetric(_), transitive(_), inverse_of(_)]),
                       rdf_predicate_property(anc, P)), L)), L, Ln).
t(t34, Ln) :- r((base, q(T, rdf_predicate_property(p, triples(T)), L)), L, Ln).
t(t35, Ln) :- r((base, q(P, (rdf_current_predicate(P), memberchk(P, [p,r])), L)), L, Ln).

% --- rdf_reachable
t(t36, Ln) :- r((chain, q(X, rdf_reachable(n1, next, X), L)), L, Ln).
t(t37, Ln) :- r((chain, q(X, rdf_reachable(X, next, n4), L)), L, Ln).
t(t38, Ln) :- r((chain, rdf_reachable(n1, next, n5)), true, Ln).
t(t39, Ln) :- r((chain, rdf_reachable(n4, next, n1)), true, Ln).
t(t40, Ln) :- r((chain, q(X-D, rdf_reachable(n1, next, X, 2, D), L)), L, Ln).
t(t41, Ln) :- r((chain, rdf_assert(n4, next, n1), q(X, rdf_reachable(n2, next, X), L)), L, Ln).

% --- transactions and snapshots
t(t42, Ln) :- r((rdf_transaction((rdf_assert(a,p,b), rdf_assert(a,p,c))), all3(L)), L, Ln).
t(t43, Ln) :- r((rdf_assert(k,p,k),
                 catch(rdf_transaction((rdf_assert(a,p,b), rdf_retractall(k,p,k), throw(oops))), oops, true),
                 all3(L)), L, Ln).
t(t44, Ln) :- r((( rdf_transaction((rdf_assert(a,p,b), fail)) -> R = yes ; R = no ), all3(L)), R-L, Ln).
t(t45, Ln) :- r((rdf_assert(k,p,k),
                 rdf_transaction((rdf_assert(a,p,b), rdf_retractall(k,p,k), all3(In))), all3(Out)), In-Out, Ln).
t(t46, Ln) :- r((rdf_transaction((rdf_assert(a,p,b),
                                  ( rdf_transaction((rdf_assert(c,p,d), fail)) -> true ; true ),
                                  rdf_transaction(rdf_assert(e,p,f)))), all3(L)), L, Ln).
t(t47, Ln) :- r((rdf_transaction(findall(Id, rdf_active_transaction(Id), Ids), my_id)), Ids, Ln).
t(t48, Ln) :- r((rdf_assert(a,p,b), rdf_snapshot(Sn), rdf_assert(c,p,d), rdf_retractall(a,p,b),
                 rdf_transaction(all3(In), q, [snapshot(Sn)]), all3(Now), rdf_delete_snapshot(Sn)), In-Now, Ln).
t(t49, Ln) :- r((rdf_assert(a,p,b),
                 rdf_transaction((rdf_assert(c,p,d), all3(In)), q, [snapshot(true)]), all3(Out)), In-Out, Ln).
t(t50, Ln) :- r((rdf_generation(G0), rdf_assert(a,p,b), rdf_generation(G1), D is G1-G0), D, Ln).

% --- retract and update
t(t51, Ln) :- r((base, rdf_retractall(a,_,_), all3(L)), L, Ln).
t(t52, Ln) :- r((base, rdf_retractall(_,_,b), all3(L)), L, Ln).
t(t53, Ln) :- r((base, rdf_retractall(_,_,_,g1), all4(L)), L, Ln).
t(t54, Ln) :- r((rdf_assert(a,p,b,g), rdf_update(a,p,b, object(c)), all4(L)), L, Ln).
t(t55, Ln) :- r((rdf_assert(a,p,b,g), rdf_update(a,p,b, subject(z)), rdf_update(z,p,b, predicate(r)), all4(L)),
                L, Ln).
t(t56, Ln) :- r((rdf_assert(a,p,b,g), rdf_update(a,p,b, graph(h)), all4(L)), L, Ln).
t(t57, Ln) :- r((rdf_assert(a,p,b,g1), rdf_assert(a,p,b,g2), rdf_update(a,p,b,g2, object(c)), all4(L)), L, Ln).
t(t58, Ln) :- r((rdf_assert(a,p,literal(lang(en,x))), rdf_update(a,p,literal(lang(en,x)), object(literal(y))),
                 all3(L)), L, Ln).

% --- the binary database format
t(t59, Ln) :- r((base, lits, rdf_save_db('lk_s13rdf32_a.db'), rdf_reset_db, all3(E),
                 rdf_load_db('lk_s13rdf32_a.db'), all3(L)), E-L, Ln).
t(t60, Ln) :- r((base, rdf_save_db('lk_s13rdf32_b.db', g1), rdf_reset_db,
                 rdf_load_db('lk_s13rdf32_b.db'), all4(L)), L, Ln).
t(t61, Ln) :- r(rdf_load_db('lk_s13rdf32_missing.db'), true, Ln).

% --- graphs and statistics
t(t62, Ln) :- r((base, q(G, rdf_graph(G), L), q(N, rdf_graph_property(g1, triples(N)), Ns)), L-Ns, Ln).
t(t63, Ln) :- r((base, rdf_statistics(triples(N))), N, Ln).
t(t64, Ln) :- r((base, lits, rdf_statistics(literals(N))), N, Ln).
t(t65, Ln) :- r((base, rdf_estimate_complexity(a, _, _, N), integer(N)), true, Ln).

% --- prefixes
t(t66, Ln) :- r((rdf_register_prefix(lkx, 'http://lk.example/'), rdf_global_id(lkx:a, G),
                 rdf_global_id(N, 'http://lk.example/b'), rdf_global_term(f(lkx:c, [lkx:d-1]), T),
                 q(U, rdf_current_prefix(lkx, U), Us), rdf_unregister_prefix(lkx)), G-N-T-Us, Ln).
t(t67, Ln) :- r((rdf_global_id(rdf:type, A), rdf_global_id(rdfs:label, B), rdf_global_id(xsd:int, C)),
                [A,B,C], Ln).
t(t68, Ln) :- r((rdf_assert(a, rdf:type, rdfs:'Class'), all3(L)), L, Ln).

% --- subjects, resources, the small predicates, the monitor
t(t69, Ln) :- r((base, q(S, rdf_subject(S), L)), L, Ln).
t(t70, Ln) :- r((base, rdf_resource(e), rdf_resource(a)), true, Ln).
t(t71, Ln) :- r((rdf_bnode(B), rdf_is_bnode(B), rdf_is_resource(B), \+ rdf_is_literal(B),
                 rdf_is_literal(literal(x))), true, Ln).
t(t72, Ln) :- r((rdf_literal_value(literal(lang(en,x)), A), rdf_literal_value(literal(type('http://www.w3.org/2001/XMLSchema#int','5')), B),
                 rdf_literal_value(literal(z), C)), [A,B,C], Ln).
t(t73, Ln) :- r((rdf_compare(D1, literal(a), literal(b)), rdf_compare(D2, b, a), rdf_compare(D3, a, a)),
                [D1,D2,D3], Ln).
t(t74, Ln) :- r((retractall(seen(_)), rdf_monitor(mon, []), rdf_assert(a,p,b,g), rdf_retractall(a,p,b),
                 rdf_monitor(mon, [-all]), rdf_assert(c,p,d), findall(E, seen(E), Es)), Es, Ln).
mon(E) :- assertz(seen(E)).

% --- a corrupt database file: rows t75 and up are printed by the rdf_db.c of 10.1.21 (packages-semweb b8907ab), run in swipl
% 10.1.20. The answer is the message of the I/O error, and the triples there are after it.
bytes([], []).
bytes([A,B|T], [X|Xs]) :- char_type(A, xdigit(H)), char_type(B, xdigit(L)), X is H*16+L, bytes(T, Xs).
load_hex(Hex, R-Ts) :-
    atom_chars(Hex, Cs), bytes(Cs, Bs),
    F = 'lk_s13rdf32_c.db',
    setup_call_cleanup(open(F, write, S, [type(binary)]), forall(member(X, Bs), put_byte(S, X)), close(S)),
    (   catch(rdf_load_db(F), error(E, C), true)
    ->  (   var(E) -> R = loaded
        ;   E = io_error(Op, _), C = context(_, Msg) -> R = io_error(Op, Msg)
        ;   R = E
        )
    ;   R = failed
    ),
    all3(Ts).
% a whole file, each kind of object
t(t75, Ln) :- r(load_hex('5244462d64756d700a035441016150410162524101634101670054580058004c4101785803005458005800580058030054580058006c4102656e4c41017958030054580058004907580300545800580046000000000000f83f58030045', R), R, Ln).
% no end mark
t(t76, Ln) :- r(load_hex('5244462d64756d700a03', R), R, Ln).
% no end mark after a triple
t(t77, Ln) :- r(load_hex('5244462d64756d700a0354410161504101625241016341016700', R), R, Ln).
% atom references
t(t78, Ln) :- r(load_hex('5244462d64756d700a03545809', R), R, Ln).
% an atom reference below 0
t(t79, Ln) :- r(load_hex('5244462d64756d700a0354583f', R), R, Ln).
% no atom
t(t80, Ln) :- r(load_hex('5244462d64756d700a035451', R), R, Ln).
% the end where an atom starts
t(t81, Ln) :- r(load_hex('5244462d64756d700a0354', R), R, Ln).
% a negative length
t(t82, Ln) :- r(load_hex('5244462d64756d700a0354413f', R), R, Ln).
% a wide text longer than the memory
t(t83, Ln) :- r(load_hex('5244462d64756d700a035457c84000000000000000', R), R, Ln).
% a negative wide length
t(t84, Ln) :- r(load_hex('5244462d64756d700a0354573f', R), R, Ln).
% an integer of 9 bytes
t(t85, Ln) :- r(load_hex('5244462d64756d700a035441c9000000000000000001', R), R, Ln).
% a text cut short
t(t86, Ln) :- r(load_hex('5244462d64756d700a035441056162', R), R, Ln).
% a wide text cut short
t(t87, Ln) :- r(load_hex('5244462d64756d700a03545702e282ac', R), R, Ln).
% no predicate
t(t88, Ln) :- r(load_hex('5244462d64756d700a035441016151', R), R, Ln).
% a predicate reference
t(t89, Ln) :- r(load_hex('5244462d64756d700a03544101615805', R), R, Ln).
% a predicate without a name
t(t90, Ln) :- r(load_hex('5244462d64756d700a03544101615051', R), R, Ln).
% no resource
t(t91, Ln) :- r(load_hex('5244462d64756d700a0354410161504101625251', R), R, Ln).
% no literal
t(t92, Ln) :- r(load_hex('5244462d64756d700a03544101615041016251', R), R, Ln).
% a literal reference
t(t93, Ln) :- r(load_hex('5244462d64756d700a0354410161504101625805', R), R, Ln).
% a literal without text
t(t94, Ln) :- r(load_hex('5244462d64756d700a0354410161504101624c51', R), R, Ln).
% a float cut short
t(t95, Ln) :- r(load_hex('5244462d64756d700a03544101615041016246000000', R), R, Ln).
% a term whose record says another length
t(t96, Ln) :- r(load_hex('5244462d64756d700a03544101615041016254037605074101670045', R), R, Ln).
% a term cut short
t(t97, Ln) :- r(load_hex('5244462d64756d700a0354410161504101625405ff', R), R, Ln).
% a term of a negative length
t(t98, Ln) :- r(load_hex('5244462d64756d700a035441016150410162543f', R), R, Ln).
% a language that is no atom
t(t99, Ln) :- r(load_hex('5244462d64756d700a0354410161504101626c51', R), R, Ln).
% a type that is no atom
t(t100, Ln) :- r(load_hex('5244462d64756d700a0354410161504101627451', R), R, Ln).
% a type without a value
t(t101, Ln) :- r(load_hex('5244462d64756d700a03544101615041016274410174', R), R, Ln).
% no graph
t(t102, Ln) :- r(load_hex('5244462d64756d700a0354410161504101625241016351', R), R, Ln).
% a line of 9 bytes
t(t103, Ln) :- r(load_hex('5244462d64756d700a03544101615041016252410163410167c945', R), R, Ln).
% the graph name is no atom
t(t104, Ln) :- r(load_hex('5244462d64756d700a025351', R), R, Ln).
% the source is no atom
t(t105, Ln) :- r(load_hex('5244462d64756d700a02534101674651', R), R, Ln).
% a time cut short
t(t106, Ln) :- r(load_hex('5244462d64756d700a0253410167740000', R), R, Ln).
% version 2: no predicate
t(t107, Ln) :- r(load_hex('5244462d64756d700a025441016151', R), R, Ln).
% version 2: a literal reference
t(t108, Ln) :- r(load_hex('5244462d64756d700a02544101614101625800', R), R, Ln).
% bytes between the records are passed over
t(t109, Ln) :- r(load_hex('5244462d64756d700a0301025441016150410162524101634101670045', R), R, Ln).
% a term is read back
t(t110, Ln) :- r((rdf_assert(a,p,literal(f(x,"s",1.5))), rdf_save_db('lk_s13rdf32_d.db'), rdf_reset_db,
                rdf_load_db('lk_s13rdf32_d.db'), all3(L)), L, Ln).
% object(Object) that changes nothing, and one that is no object
t(t111, Ln) :- r((rdf_assert(a,p,literal(lang(en,x))), rdf_update(a,p,literal(lang(en,x)), object(literal(lang(en,x)))),
                all3(L)), L, Ln).
t(t112, Ln) :- r((rdf_assert(a,p,b), rdf_update(a,p,b, object(f(x)))), true, Ln).
