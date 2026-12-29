% S13S1104A3: the upstream tests of fixes made between 11.1.0 (af9e2e7e) and 11.0.4 (V11.0.4), threads and predicates.
% Each row t_Id(R) answers an atom; `yes` is what the commit's own test or message asks for. The rows run in order in one process. The rows
% w_Id(R) are called by test_s13s1104a3_swipl.jl alone.

:- use_module(library(lists)).

yes(G, R) :- ( catch(G, E, true) -> ( var(E) -> R = yes ; E = error(F, _) -> term_to_atom(F, R) ; term_to_atom(E, R) ) ; R = no ).

% 029dff8fd with 969ea5d59, no test upstream: a listener of a thread-local predicate
:- thread_local tl_ev/1.
tl_ev_cb(_, _).
w_tl_listen(R) :- yes(( prolog_listen(tl_ev/1, tl_ev_cb), assertz(tl_ev(1)) ), R).

% 488b4c5be, no test upstream: the `end` listener of retractall/1 collects clauses
:- dynamic ra_p/2.
ra_listen(retractall, end(_)) :- !, garbage_collect_clauses, nb_setval(ra_end, true).
ra_listen(_, _).
w_ra_collect(R) :- yes(garbage_collect_clauses, R).
w_ra_end(R) :- yes(ra_end, R).
ra_end :-
    nb_setval(ra_end, false),
    assertz(ra_p(1,2)), assertz(ra_p(2,3)),
    setup_call_cleanup(
        prolog_listen(ra_p/2, ra_listen),
        retractall(ra_p(_,_)),
        prolog_unlisten(ra_p/2, ra_listen)),
    nb_getval(ra_end, true).

% e9b707454, the program of the message: clauses of a thread-local predicate loaded from a .qlf file. The message loads the file in a new
% process; here qcompile/1 has loaded the module already, and a reload leaves the clauses of a thread-local predicate (pl-srcfile.c
% startReconsult, unloadFile), so the clauses are there twice.
t_tl_qlf(R) :- yes(tl_qlf, R).
tl_qlf :-
    tmp_file(tlq, Base),
    file_name_extension(Base, pl, Pl),
    file_name_extension(Base, qlf, Qlf),
    setup_call_cleanup(
        open(Pl, write, Out),
        format(Out, ':- module(tlq_m, []).~n:- thread_local q/1.~nq(1).~nq(2).~n', []),
        close(Out)),
    qcompile(Pl),
    load_files(Qlf, [if(true)]),
    findall(X, clause(tlq_m:q(X), true), Before),
    once(retract(tlq_m:q(1))),
    garbage_collect_clauses,
    findall(X, clause(tlq_m:q(X), true), After),
    findall(X, tlq_m:q(X), Called),
    delete_file(Pl), delete_file(Qlf),
    Before == [1,2,1,2], After == [2,1,2], Called == [2,1,2].
