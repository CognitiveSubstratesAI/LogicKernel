% The rows of test_s13rdfmon_wb.jl: an rdf monitor goal that raises, at the assert, retract, update,
% transaction, reset, new_literal and create_graph events. The rows only our kernel answers (no .out).
:- use_module(library(semweb/rdf_db)).
:- multifile user:message_hook/3.
:- dynamic armed/1, printed/1.

user:message_hook(Term, error, _) :-
    !,
    assertz(user:printed(Term)).

% raise at the events the armed pattern takes
mon(Event) :-
    armed(Pattern),
    subsumes_term(Pattern, Event),
    !,
    functor(Pattern, Name, _),
    throw(s13rdfmon(Name)).
mon(_).

arm(Pattern) :- assertz(armed(Pattern)).
disarm :- retractall(armed(_)).

fresh :-
    disarm,
    rdf_reset_db,
    retractall(printed(_)),
    rdf_monitor(mon, []).

% reset(-R): done, or the error of a reset that is not permitted
reset(R) :- catch(( rdf_reset_db, R = done ), error(R, _), true).

ms(Ms) :- findall(M, printed(M), Ms).
all(L) :- findall(S-O, rdf(S, p, O), L0), msort(L0, L).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

% the event assert: the triple stays, the next assert answers
t(m01, L) :-
    r(( fresh, arm(assert(_,_,_,_)), rdf_assert(a, p, b), ms(Ms), disarm,
        rdf_assert(c, p, d), all(All) ), Ms-All, L).
% the assert events of a commit: the commit stands, its query stays open, so no reset is permitted
t(m02, L) :-
    r(( fresh, arm(assert(_,_,_,_)), rdf_transaction(rdf_assert(a, p, b)), ms(Ms), disarm,
        \+ rdf_active_transaction(_), all(All), reset(R) ), Ms-All-R, L).
% the begin event: the transaction fails and stays open, with its changes
t(m03, L) :-
    r(( fresh, arm(transaction(begin(_), _)), \+ rdf_transaction(rdf_assert(a, p, b)), ms(Ms),
        disarm, all(All), reset(R) ), Ms-All-R, L).
% the end event: the transaction fails, its changes are committed
t(m04, L) :-
    r(( fresh, arm(transaction(end(_), _)), \+ rdf_transaction(rdf_assert(a, p, b)), ms(Ms),
        disarm, \+ rdf_active_transaction(_), all(All), rdf_reset_db ), Ms-All, L).
% the reset event: the reset fails, nothing is removed, its query stays open
t(m05, L) :-
    r(( fresh, rdf_assert(a, p, b), arm(reset), \+ rdf_reset_db, ms(Ms), disarm, all(Before),
        reset(R), all(After) ), Ms-Before-R-After, L).
t(m06, L) :-
    r(( fresh, rdf_assert(a, p, b), arm(retract(_,_,_,_)), rdf_retractall(a, p, b), ms(Ms),
        disarm, all(All), rdf_reset_db ), Ms-All, L).
t(m07, L) :-
    r(( fresh, rdf_assert(a, p, b), arm(update(_,_,_,_,_)), rdf_update(a, p, b, object(c)),
        ms(Ms), disarm, all(All), rdf_reset_db ), Ms-All, L).
t(m08, L) :-
    r(( fresh, arm(new_literal(_)), rdf_assert(a, p, literal(x)), ms(Ms), disarm, all(All),
        rdf_reset_db ), Ms-All, L).
t(m09, L) :-
    r(( fresh, arm(create_graph(_)), rdf_create_graph(g1), ms(Ms), disarm, rdf_reset_db ), Ms, L).
% the retract and update events of a commit
t(m10, L) :-
    r(( fresh, rdf_assert(a, p, b), arm(retract(_,_,_,_)), rdf_transaction(rdf_retractall(a, p, b)),
        ms(Ms), disarm, \+ rdf_active_transaction(_), all(All), reset(R) ), Ms-All-R, L).
t(m11, L) :-
    r(( fresh, rdf_assert(a, p, b), arm(update(_,_,_,_,_)),
        rdf_transaction(rdf_update(a, p, b, object(c))), ms(Ms), disarm, \+ rdf_active_transaction(_),
        all(All), reset(R) ), Ms-All-R, L).
% a failed reset and no further reset (the .jl reads the database after it)
t(m12, L) :-
    r(( fresh, arm(reset), \+ rdf_reset_db, ms(Ms), disarm ), Ms, L).
