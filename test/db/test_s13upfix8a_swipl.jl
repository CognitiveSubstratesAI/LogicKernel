# ORIGINAL: S13UPFIX8A - upstream's repairs of 31 December 2026 and 1 January 2027 in transactions, reconsult and source files (swipl-devel
# 34cfa8828, b71f5a8e4, 356ec9cfc, ba6496011, 160ced419). No binary at these commits exists here: every expected value is the one the
# commit's own test demands (tests/transaction/test_transactions.pl, tests/unprotected/test_reload.pl), which loads its file versions from
# reload/snapshot_reload.pl; here the versions are strings, and a row is a predicate that answers with what those tests assert.
# allow-new-artifact: S13UPFIX8A, the commits' own tests as rows of this tree, asked for by the step's brief
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL - src/pl-srcfile.jl, src/pl-transaction.jl, src/pl-proc.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _UF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _UF_PROGRAM = raw"""
:- dynamic(p34/1).
u_row(G, S) :- ( catch(call(G, R), E, R = raised(E)) -> true ; R = failed ), term_to_atom(R, S).

% 34cfa8828
t_nested_retract(V) :-
    snapshot((assertz(p34(local)), transaction(retract(p34(local))))),
    snapshot((assertz(p34(probe)), findall(X, p34(X), V))).
t_nested_commit(V) :-
    transaction((assertz(p34(x)), transaction(retract(p34(x))))),
    findall(X, p34(X), V).

% b71f5a8e4, 356ec9cfc
load_owner(Id, Text) :-
    setup_call_cleanup(open_string(Text, In),
                       load_files(test_source_owner:Id, [stream(In), silent(true)]),
                       close(In)).
change(Remove, [Old, New, Gone]) :-
    load_owner('owner_a.pl', "p(a)."),
    source_file(test_source_owner:p(_), Old),
    ( Remove == unload -> unload_file('owner_a.pl') ; load_owner('owner_a.pl', "q(a).") ),
    load_owner('owner_b.pl', "p(b)."),
    test_source_owner:p(b),
    source_file(test_source_owner:p(_), New),
    unload_file('owner_b.pl'),
    ( current_predicate(test_source_owner:p/1) -> Gone = no ; Gone = yes ),
    unload_file('owner_a.pl').
t_change_unload(R) :- change(unload, R).
t_change_reconsult(R) :- change(reconsult, R).
redefine(Old, [File, Count, Xs]) :-
    asserta((user:thread_message_hook(redefined_procedure(static, _), warning, _) :- true), Ref),
    load_owner('owner_a.pl', "p(a). q(a)."),
    load_owner('owner_b.pl', "p(b)."),
    source_file(test_source_owner:p(_), File),
    '$source_file_property'('owner_a.pl', number_of_clauses, Count),
    ( Old == unload -> unload_file('owner_a.pl') ; load_owner('owner_a.pl', "q(a).") ),
    findall(X, test_source_owner:p(X), Xs),
    erase(Ref),
    unload_file('owner_a.pl'),
    unload_file('owner_b.pl').
t_redefine_unload(R) :- redefine(unload, R).
t_redefine_reconsult(R) :- redefine(reconsult, R).

% ba6496011
sr_text(1, ":- dynamic p/1, q/1.\n\np(a).\np(b).\np(c).\nq(old).\n").
sr_text(2, ":- dynamic p/1, q/1.\n\np(a).\n:- findall(X, p(X), Xs), nb_setval(snapshot_reload, Xs).\np(new).\np(c).\n").
sr_text(3, ":- dynamic p/1.\n\np(other).\n").
sr_text(4, ":- dynamic p/1, q/1.\n\np(a).\np(b).\np(c).\np(d).\nq(old).\n").
sr(V) :-
    sr_text(V, Text),
    setup_call_cleanup(open_string(Text, In),
                       load_files(snapshot_reload:'snapshot_reload.pl', [stream(In), silent(true)]),
                       close(In)).
ps(L) :- findall(X, snapshot_reload:p(X), L).
qs(L) :- findall(X, snapshot_reload:q(X), L).
t_unchanged([I, A]) :-
    sr(1),
    findall(X-Ref, clause(snapshot_reload:p(X), true, Ref), Before),
    snapshot((sr(1), findall(X-Ref, clause(snapshot_reload:p(X), true, Ref), Inside))),
    garbage_collect_clauses,
    findall(X-Ref, clause(snapshot_reload:p(X), true, Ref), After),
    ( Inside == Before -> I = same ; I = changed ),
    ( After == Before -> A = same ; A = changed ).
t_changed([During, Inside, Empty, Count, Count0, Line1, After, Old]) :-
    sr(1),
    clause(snapshot_reload:p(c), true, Ref),
    clause_property(Ref, line_count(Line)),
    snapshot((sr(2), ps(Inside), qs(Empty),
              '$source_file_property'('snapshot_reload.pl', number_of_clauses, Count))),
    nb_getval(snapshot_reload, During),
    '$source_file_property'('snapshot_reload.pl', number_of_clauses, Count0),
    ( clause_property(Ref, line_count(Line)) -> Line1 = same ; Line1 = moved ),
    ps(After), qs(Old).
t_removed([Inside, Removed, Old, After]) :-
    sr(1),
    snapshot((sr(3), ps(Inside), qs(Removed))),
    qs(Old), ps(After).
t_transaction([Original, Inside, Committed, Q]) :-
    sr(1),
    \+ transaction((sr(2), fail)),
    ps(Original),
    transaction((sr(2), ps(Inside))),
    ps(Committed), qs(Q).
t_nested([Nested, Outer, After]) :-
    sr(1),
    snapshot((asserta(snapshot_reload:p(first)), assertz(snapshot_reload:p(last)), sr(2),
              snapshot((sr(1), ps(Nested))),
              ps(Outer))),
    ps(After).
t_exception([Inside, After]) :-
    sr(1),
    catch(snapshot((asserta(snapshot_reload:p(first)), assertz(snapshot_reload:p(last)), sr(4), ps(L), throw(seen(L)))),
          seen(Inside), true),
    ps(After).
t_isolation(Seen) :-
    sr(1),
    snapshot((sr(3),
              thread_create((garbage_collect_clauses, ps(Rows), snapshot_reload:q(old), thread_exit(Rows)), Id, []),
              thread_join(Id, Seen))).

% 160ced419
outdated(X) :- '$source_file_property'('snapshot_reload.pl', outdated, X).
t_outdated([O0, O1, X, Xs]) :-
    sr(1),
    snapshot(sr(1)),
    outdated(O0),
    transaction(snapshot(sr(2))),
    outdated(O1),
    sr(2),
    outdated(X),
    ps(Xs).
t_outdated_nested([X, Y]) :-
    sr(1),
    snapshot(transaction(sr(3))),
    outdated(X),
    transaction(transaction(sr(3))),
    outdated(Y).
t_first_load([M, X0, X1]) :-
    use_module(library(make)),      % modified_file/1 is not exported, so a qualified call does not autoload it
    rb_file(File),
    Load = load_files(test_rollback:File, [if(changed), silent(true)]),
    snapshot(Load),
    ( make:modified_file(File) -> M = modified ; M = unmodified ),
    findall(X, test_rollback:rb_fact(X), X0),
    Load,
    findall(X, test_rollback:rb_fact(X), X1),
    unload_file(File).
"""

const _UF_ROWS = [
    ("t_nested_retract", "[probe]"),
    ("t_nested_commit", "[]"),
    ("t_change_unload", "['owner_a.pl','owner_b.pl',yes]"),
    ("t_change_reconsult", "['owner_a.pl','owner_b.pl',yes]"),
    ("t_redefine_unload", "['owner_b.pl',1,[b]]"),
    ("t_redefine_reconsult", "['owner_b.pl',1,[b]]"),
    ("t_unchanged", "[same,same]"),
    ("t_changed", "[[a],[a,new,c],[],3,4,same,[a,b,c],[old]]"),
    ("t_removed", "[[other],[],[old],[a,b,c]]"),
    ("t_transaction", "[[a,b,c],[a,new,c],[a,new,c],[]]"),
    ("t_nested", "[[first,a,b,c,last],[first,a,new,c,last],[a,b,c]]"),
    ("t_exception", "[[first,a,b,c,d,last],[a,b,c]]"),
    ("t_isolation", "exited([a,b,c])"),
    ("t_outdated", "[false,true,false,[a,new,c]]"),
    ("t_outdated_nested", "[true,false]"),
    ("t_first_load", "[modified,[],[1]]")
]

@testset "the repairs of transactions, reconsult and source files, as the commits' own tests demand" begin
    dir = realpath(mktempdir())
    rb = joinpath(dir, "rb.pl")
    write(rb, ":- dynamic rb_fact/1.\nrb_fact(1).\n")
    f = joinpath(dir, "s13upfix8a.pl")
    write(f, _UF_PROGRAM * "rb_file('$rb').\n")
    gd = LK.PL_global_data{_UF}()
    ld = LK.PL_local_data{_UF}(gd)
    ld.GD = gd
    @test LK.load_file!(gd, ld, f)[1] === :ok
    @testset "$(row[1])" for row in _UF_ROWS
        goal = LK.mk_expr(
            _UF,
            _UF[lk_sym(_UF, :u_row), lk_sym(_UF, Symbol(row[1])), lk_var(_UF, UInt64(1))]
        )
        a = only(LK.query_answers(ld, goal; limit=1))
        @test LK.sym_text(LK.child(a, 3)) == row[2]
    end
end
