% The rows of test_s13rdf34_swipl.jl: the numeric literal matches, the monitor events, duplicates, patterns,
% graphs and rdf_update/4,5 of library(semweb/rdf_db). ONE program on both sides. Each row empties the database
% first. Answers whose order the C does not fix are sorted.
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


all3(L) :- q(rdf(S,P,O), rdf(S,P,O), L).
all4(L) :- q(rdf(S,P,O,G), rdf(S,P,O,G), L).

int(N, type(I, N)) :- rdf_global_id(xsd:integer, I).
dbl(N, type(I, N)) :- rdf_global_id(xsd:double, I).
str(N, type(I, N)) :- rdf_global_id(xsd:string, I).

nums :-
    int('1', A), int('5', B), int('10', C), int('-3', D), dbl('5.5', E), str('5', F),
    rdf_assert(i1, v, literal(A)), rdf_assert(i5, v, literal(B)), rdf_assert(i10, v, literal(C)),
    rdf_assert(im, v, literal(D)), rdf_assert(d, v, literal(E)), rdf_assert(s, v, literal(F)),
    rdf_assert(pl, v, literal('5')).

num(Cond, L) :- q(S, num1(Cond, S), L).
num1(Cond, S) :- rdf(S, v, literal(Cond, _)).

% --- match_numerical
t(t01, Ln) :- r((nums, int('5', X), num(lt(X), L)), L, Ln).
t(t02, Ln) :- r((nums, int('5', X), num(le(X), L)), L, Ln).
t(t03, Ln) :- r((nums, int('5', X), num(eq(X), L)), L, Ln).
t(t04, Ln) :- r((nums, int('5', X), num(ge(X), L)), L, Ln).
t(t05, Ln) :- r((nums, int('5', X), num(gt(X), L)), L, Ln).
t(t06, Ln) :- r((nums, int('1', X), int('5', Y), num(between(X, Y), L)), L, Ln).
t(t07, Ln) :- r((nums, int('05', X), num(eq(X), L)), L, Ln).
t(t08, Ln) :- r((nums, int(_, type(T, _)), num(eq(type(T, _)), L)), L, Ln).
t(t09, Ln) :- r((nums, dbl('5.0', X), num(eq(X), L)), L, Ln).

% --- the monitor: do_broadcast and rdf_broadcast
ev(Mask, Goal, Es) :-
    retractall(seen(_)), rdf_monitor(mon, Mask), call(Goal), rdf_monitor(mon, [-all]),
    findall(E, seen(E), Es).
mon(E) :- assertz(seen(E)).
% rdf_gc/0 can return before the event of a literal is sent: the thread __rdf_GC may have taken the triple, and gc_hash_chain()
% counts it (reclaimed_triples++) before free_triple() sends old_literal. So a row that wants the event waits for it (20 s at most).
wait_seen(E) :- ( between(1, 200, _), ( seen(E) -> true ; sleep(0.1), fail ) -> true ; true ).
mon2(E) :- assertz(seen(two(E))).

t(t10, Ln) :- r(ev([], (rdf_assert(a,p,b,g:3), rdf_retractall(a,p,b)), Es), Es, Ln).
t(t11, Ln) :- r(ev([-all, +retract], (rdf_assert(a,p,b), rdf_retractall(a,p,b)), Es), Es, Ln).
t(t12, Ln) :- r((rdf_assert(a,p,b,g), ev([-all, +update], rdf_update(a,p,b, object(c)), Es)), Es, Ln).
t(t13, Ln) :- r(ev([-all, +new_literal, +old_literal],
                   (rdf_assert(a,p,literal(zq13)), rdf_retractall(a,p,_), rdf_gc, wait_seen(old_literal(zq13))),
                   Es), Es, Ln).
t(t14, Ln) :- r(ev([-all, +transaction], rdf_transaction(rdf_assert(a,p,b), my_t), Es), Es, Ln).
t(t15, Ln) :- r(ev([-all, +create_graph], (rdf_assert(a,p,b,g15), rdf_assert(a,p,c,g15)), Es), Es, Ln).
t(t16, Ln) :- r((rdf_assert(a,p,b), ev([-all, +reset], rdf_reset_db, Es)), Es, Ln).
t(t17, Ln) :- r((retractall(seen(_)), rdf_monitor(mon, []), rdf_monitor(mon2, []), rdf_assert(a,p,b),
                 rdf_monitor(mon, [-all]), rdf_monitor(mon2, [-all]), findall(E, seen(E), Es0), msort(Es0, Es)),
                Es, Ln).

% --- duplicates: mark_duplicate and update_duplicates
dups(D) :- rdf_update_duplicates, rdf_statistics(duplicates(D)).
t(t20, Ln) :- r((rdf_assert(a,p,b,g1), rdf_assert(a,p,b,g2), rdf_assert(a,p,c,g1), dups(D),
                 q(O, rdf(a,p,O), L)), D-L, Ln).
t(t21, Ln) :- r((rdf_assert(a,p,b,g1), rdf_assert(a,p,b,g2), rdf_assert(a,p,b,g3), dups(D0),
                 rdf_retractall(a,p,b,g2), dups(D1), rdf_retractall(a,p,b,g1), dups(D2),
                 q(O, rdf(a,p,O), L)), D0-D1-D2-L, Ln).
t(t22, Ln) :- r((rdf_assert(a,p,literal(x),g1), rdf_assert(a,p,literal(x),g2),
                 rdf_assert(a,p,literal(lang(en,x)),g1), dups(D)), D, Ln).
t(t23, Ln) :- r((rdf_assert(a,p,b,g1), rdf_assert(a,q,b,g2), dups(D)), D, Ln).

% --- finalize_triple: the triples a collection released; unify_statistics
many :- forall(between(1, 10, I), (atom_number(A, I), rdf_assert(A, p, literal(A), g))).
t(t24, Ln) :- r((many, rdf_retractall(_,p,_), rdf_gc, rdf_db:rdf_statistics_(lingering(N)),
                 rdf_db:rdf_statistics_(literals(L)), rdf_db:rdf_statistics_(triples(T))), N-L-T, Ln).
t(t25, Ln) :- r((many, rdf_retractall('1',p,_), rdf_db:rdf_statistics_(triples(g, N)),
                 rdf_db:rdf_statistics_(triples(zz, M))), N-M, Ln).
t(t26, Ln) :- r((many, rdf_retractall(_,p,_), rdf_gc, many, rdf_retractall('2',p,_), rdf_gc,
                 q(S, rdf(S,p,literal(S)), L)), L, Ln).
t(t27, Ln) :- r((many, rdf_db:rdf_statistics_(nosuch(_))), yes, Ln).

% --- get_partial_triple
lits :-
    rdf_assert(a, p, literal('Foo Bar')), rdf_assert(b, p, literal('foobar')),
    rdf_assert(c, p, literal(lang(en, 'bar foo'))), rdf_assert(d, p, e).
m(Cond, L) :- q(S-V, rdf(S, p, literal(Cond, V)), L).

t(t30, Ln) :- r((lits, m(exact('foo bar'), L)), L, Ln).
t(t31, Ln) :- r((lits, m(icase('FOOBAR'), L)), L, Ln).
t(t32, Ln) :- r((lits, m(plain('Foo Bar'), L)), L, Ln).
t(t33, Ln) :- r((lits, m(substring(oba), L)), L, Ln).
t(t34, Ln) :- r((lits, m(word(foo), L)), L, Ln).
t(t35, Ln) :- r((lits, m(prefix(foo), L)), L, Ln).
t(t36, Ln) :- r((lits, m(like('*bar'), L)), L, Ln).
t(t37, Ln) :- r((lits, m(between(a, fooz), L)), L, Ln).
t(t38, Ln) :- r((lits, m(sounds(x), L)), L, Ln).
t(t39, Ln) :- r((lits, rdf(1, p, O)), O, Ln).
t(t40, Ln) :- r((lits, rdf(a, 1, O)), O, Ln).
t(t41, Ln) :- r((lits, rdf(S, p, 1)), S, Ln).
t(t42, Ln) :- r((lits, rdf(S, nosuch, O)), S-O, Ln).
t(t43, Ln) :- r((lits, rdf(S, p, f(x))), S, Ln).
t(t44, Ln) :- r((lits, m(prefix(_), L)), L, Ln).

% --- get_graph and the unify_* functions
t(t50, Ln) :- r((rdf_assert(a,p,b,g:7), rdf(a,p,b,G)), G, Ln).
t(t51, Ln) :- r((rdf_assert(a,p,b,g:7), rdf(a,p,b,g)), true, Ln).
t(t52, Ln) :- r((rdf_assert(a,p,b,g:7), rdf(a,p,b,g:L)), L, Ln).
t(t53, Ln) :- r((rdf_assert(a,p,b,g:7), rdf(a,p,b,g:8)), true, Ln).
t(t54, Ln) :- r((rdf_assert(a,p,b,g), rdf(a,p,b,G:L)), G-L, Ln).
t(t55, Ln) :- r((rdf_assert(a,p,b,g), rdf(a,p,b,h)), true, Ln).
t(t56, Ln) :- r(rdf_assert(a,p,b,1), true, Ln).
t(t57, Ln) :- r(rdf_assert(a,p,b,g:x), true, Ln).
t(t58, Ln) :- r((rdf_assert(a,p,b,g), rdf(a,p,b,7)), true, Ln).
t(t59, Ln) :- r((rdf_assert(a,p,literal(lang(en,x))), rdf(a,p,literal(lang(L,V)))), L-V, Ln).
t(t60, Ln) :- r((int('5', X), rdf_assert(a,p,literal(X)), rdf(a,p,literal(type(T,V)))), T-V, Ln).
t(t61, Ln) :- r((rdf_assert(a,p,literal(lang(en,x))), rdf(a,p,literal(V))), V, Ln).
t(t62, Ln) :- r((rdf_assert(a,p,literal(f(y,3))), rdf(a,p,literal(V))), V, Ln).
t(t63, Ln) :- r((rdf_assert(a,p,literal(2.5)), rdf(a,p,O)), O, Ln).
t(t64, Ln) :- r((rdf_assert(a,p,literal(x)), rdf(a,p,literal(lang(L,V)))), L-V, Ln).
t(t65, Ln) :- r((rdf_set_predicate(p, inverse_of(ip)), rdf_assert(a,p,b),
                 q(S-O-P, rdf_has(S,ip,O,P), L)), L, Ln).

% --- rdf_update/4,5
upd(G) :- rdf_assert(a,p,b,g1), call(G).
t(t70, Ln) :- r((upd(rdf_update(a,p,b, graph(h:4))), all4(L)), L, Ln).
t(t71, Ln) :- r((upd(rdf_update(a,p,b, object(literal(lang(en,y))))), all4(L)), L, Ln).
t(t72, Ln) :- r((upd(rdf_update(a,p,b,g1, subject(z))), all4(L)), L, Ln).
t(t73, Ln) :- r((upd(rdf_update(a,p,b,g2, subject(z))), all4(L)), L, Ln).
t(t74, Ln) :- r((upd(rdf_update(a,p,nothing, subject(z))), all4(L)), L, Ln).
t(t75, Ln) :- r(upd(rdf_update(a,p,b, nonsense(x))), true, Ln).
t(t76, Ln) :- r(upd(rdf_update(_,p,b, subject(z))), true, Ln).
t(t77, Ln) :- r((upd(rdf_update(a,p,b, subject(a))), all4(L)), L, Ln).
t(t78, Ln) :- r((upd(rdf_update(a,p,b, predicate(r))), all4(L)), L, Ln).
t(t79, Ln) :- r((rdf_assert(a,p,b,g1), rdf_assert(a,p,b,g2), rdf_update(a,p,b, object(c)), all4(L)), L, Ln).
