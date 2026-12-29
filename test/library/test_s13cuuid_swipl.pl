% The rows of test_s13cuuid_swipl.jl: library(uuid) (packages/clib/uuid.pl). ONE program on both sides; the pin's
% swipl is built without OSSP uuid, as the kernel is on a system without libossp-uuid (rows t01-t08 are of that
% build). No row prints a random value.
:- use_module(library(uuid)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

shape(U, V) :- is_uuid(U), uuid_property(U, version(V)).

ossp :- uuid:current_predicate(ossp_uuid/2).

% uuid/1,2: the shape of a new uuid
t(t01, L) :- r(( uuid(U), shape(U, V) ), V, L).
t(t02, L) :- r(( uuid(U, [version(4)]), shape(U, V) ), V, L).
t(t03, L) :- r(( uuid(U, [format(atom)]), shape(U, V) ), V, L).
% 10.1.21; the installed swipl is 10.1.20 and answers yes(0) (packages/clib 5ff56f17c, uuid.pl random_uuid)
t(t04, L) :- r(( uuid(U, [format(integer)]), integer(U), U >= 0, U < 1<<128, N is (U >> 76) /\ 15 ), N, L).
t(t05, L) :- r(( uuid(A), uuid(B), A \== B ), x, L).
t(t06, L) :- r(uuid(_, [version(1)]), x, L).
t(t07, L) :- r(uuid(_, [format(text)]), x, L).
t(t08, L) :- r(ossp, x, L).
% is_uuid/1
t(t09, L) :- r(is_uuid('5bd670ce-29c8-3369-a8a1-10ce44c7259e'), x, L).
t(t10, L) :- r(is_uuid('5BD670CE-29C8-3369-A8A1-10CE44C7259E'), x, L).
t(t11, L) :- r(is_uuid('5bd670ce-29c8-3369-a8a1-10ce44c7259'), x, L).
t(t12, L) :- r(is_uuid('5bd670ce29c8-3369-a8a1-10ce44c7259e0'), x, L).
t(t13, L) :- r(is_uuid('5bd670ce-29c8-3369-a8a1-10ce44c7259g'), x, L).
t(t14, L) :- r(is_uuid("5bd670ce-29c8-3369-a8a1-10ce44c7259e"), x, L).
t(t15, L) :- r(is_uuid(_), x, L).
% uuid_property/2
t(t16, L) :- r(uuid_property('6cb8e707-0fc5-5f55-88d4-d4fed43e64a8', version(V)), V, L).
t(t17, L) :- r(uuid_property('fa377dfe-fe5a-11f1-a456-f31d49091502', time(T)), T, L).
t(t18, L) :- r(uuid_property('3296ff9c-61a1-4692-9147-ce1e341c9dae', time(T)), T, L).
t(t19, L) :- r(findall(P, uuid_property('fa377dfe-fe5a-11f1-a456-f31d49091502', P), Ps), Ps, L).
t(t20, L) :- r(uuid_property('not-a-uuid', version(V)), V, L).
t(t21, L) :- r(uuid_property('fa377dfe-fe5a-21f1-a456-f31d49091502', time(T)), T, L).
