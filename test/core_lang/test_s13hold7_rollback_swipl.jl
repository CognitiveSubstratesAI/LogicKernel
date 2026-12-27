# ORIGINAL: LK-ONLY - listeners that raise, or change the database, while a transaction is rolled back (S13HOLD7; pl-transaction.c
# transaction_discard, pl-event.c predicate_update_event; swipl-devel af9e2e7e).
# allow-new-artifact: S13HOLD7, the test of a listener inside a roll back, asked for by the step's brief
# Each row: what the goal does (the ball, true, false), the roll back events the listeners got (sorted: their order is that of a table keyed by
# addresses), whether a transaction is still open, and the clauses left. swipl 11.1.0's own output, five runs alike; checked live where the build of
# the sync target is installed.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL - src/pl-transaction.jl, src/pl-event.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _RB_PROGRAM = raw"""
:- dynamic rp/1, rq/1, rs/1, ru/1.
rb_log(E) :- nb_getval(rb_log, L), nb_setval(rb_log, [E|L]).
rb_p(rollback(A), _) :- !, rb_log(p(A)), nb_getval(rb_do, G), call(G).
rb_p(_, _).
rb_q(rollback(A), _) :- !, rb_log(q(A)).
rb_q(_, _).
:- prolog_listen(rp/1, rb_p), prolog_listen(rq/1, rb_q).
rb_set(P, L) :- G =.. [P, X], findall(X, G, L).
rb_run(N, T) :-
    rb_case(N, Do, G),
    nb_setval(rb_do, true), retractall(rp(_)), retractall(rq(_)), retractall(rs(_)), retractall(ru(_)),
    assertz(rp(0)), assertz(rq(0)), nb_setval(rb_log, []), nb_setval(rb_do, Do),
    ( catch(G, E, true) -> ( nonvar(E) -> R = ball(E) ; R = true ) ; R = false ),
    nb_getval(rb_log, L0), msort(L0, L), ( current_transaction(_) -> C = open ; C = none ),
    ( transaction(assertz(rq(z))) -> true ; true ),
    rb_set(rp, Ps), rb_set(rq, Qs), rb_set(rs, Ss),
    format(atom(T), "~q ~q ~q p~q q~q s~q", [R, L, C, Ps, Qs, Ss]).
rb_yn(G) :- ( call(G) -> true ; true ).
% the listener raises
rb_case(fail, throw(l), transaction((assertz(rp(1)), fail))).
rb_case(raise, throw(l), transaction((assertz(rp(1)), throw(goal)))).
rb_case(snapshot, throw(l), snapshot(assertz(rp(1)))).
rb_case(all_told, throw(l), transaction((assertz(rq(1)), assertz(rp(1)), assertz(rp(2)), assertz(rq(2)), fail))).
rb_case(first_ball, (nb_getval(rb_log, L), length(L, N), throw(l(N))), transaction((assertz(rp(1)), assertz(rp(2)), assertz(rp(3)), fail))).
rb_case(retract, throw(l), transaction((retract(rp(0)), fail))).
rb_case(own, throw(l), transaction((asserta(rp(1)), retract(rp(1)), fail))).
rb_case(asserta, throw(l), transaction((asserta(rp(1)), fail))).
rb_case(inner, throw(l), transaction((assertz(rq(1)), rb_yn(transaction((assertz(rp(1)), fail))), assertz(rq(2))))).
rb_case(inner_caught, throw(l), transaction((assertz(rq(1)), catch(transaction((assertz(rp(1)), fail)), X, assertz(rq(X))), assertz(rq(2))))).
rb_case(inner_snapshot, throw(l), transaction((assertz(rq(1)), catch(snapshot(assertz(rp(1))), X, assertz(rq(X))), assertz(rq(2))))).
rb_case(both, throw(l), transaction((assertz(rp(1)), transaction((assertz(rp(2)), fail))))).
rb_case(merged, throw(l), transaction((assertz(rp(1)), transaction(retract(rp(0))), fail))).
rb_case(constraint_fails, throw(l), transaction(assertz(rp(1)), fail, rb_mutex)).
rb_case(constraint_raises, throw(l), transaction(assertz(rp(1)), throw(con), rb_mutex)).
rb_case(catch_goal, throw(l), catch(transaction((assertz(rp(1)), throw(goal))), goal, true)).
rb_case(catch_listener, throw(l), catch(transaction((assertz(rp(1)), throw(goal))), l, true)).
rb_case(bulk, throw(l), transaction((assertz(rp(1)), fail), [bulk(true)])).
rb_case(fails, fail, transaction((assertz(rp(1)), assertz(rp(2)), fail))).
% the listener changes the database
rb_case(adds, (nb_getval(rb_log, L), length(L, N), assertz(rs(N))), transaction((assertz(rp(1)), assertz(rp(2)), fail))).
rb_case(inner_adds, forall(between(1, 40, I), assertz(rs(I))),
    transaction((assertz(rq(1)), rb_yn(transaction((forall(between(1, 9, I), assertz(rp(I))), fail))), rb_set(rp, P), rb_set(rs, S), assertz(rq(P-S)),
                 forall(between(1, 900, I), assertz(ru(I))), rb_set(rp, P2), assertz(rq(P2))))).
rb_case(inner_adds_more, forall(between(1, 40, I), assertz(rs(I))),
    transaction((forall(between(1, 9, I), assertz(rp(I))), rb_yn(snapshot((retractall(rp(_)), forall(between(21, 29, I), assertz(rp(I)))))), rb_set(rp, P), assertz(rq(P)),
                 forall(between(1, 900, I), assertz(ru(I))), rb_set(rp, P2), assertz(rq(P2))))).
% no swipl row
rb_case(own_transaction, transaction(assertz(rs(1))), transaction((assertz(rp(1)), assertz(rp(2)), assertz(rp(3)), retract(rp(0)), fail))).
rb_all :- forall(( rb_case(N, _, _), N \== own_transaction ), ( rb_run(N, T), format("~w ~w~n", [N, T]) )).
"""

const _RB_ROWS = [
    ("fail", "ball(l) [p(assertz)] none p[0] q[0,z] s[]"),
    ("raise", "ball(goal) [p(assertz)] none p[0] q[0,z] s[]"),
    ("snapshot", "ball(l) [p(assertz)] none p[0] q[0,z] s[]"),
    (
        "all_told",
        "ball(l) [p(assertz),p(assertz),q(assertz),q(assertz)] none p[0] q[0,z] s[]"
    ),
    ("first_ball", "ball(l(1)) [p(assertz),p(assertz),p(assertz)] none p[0] q[0,z] s[]"),
    ("retract", "ball(l) [p(retract)] none p[0] q[0,z] s[]"),
    ("own", "false [] none p[0] q[0,z] s[]"),
    ("asserta", "ball(l) [p(asserta)] none p[0] q[0,z] s[]"),
    ("inner", "ball(l) [p(assertz),q(assertz)] none p[0] q[0,z] s[]"),
    ("inner_caught", "true [p(assertz)] none p[0] q[0,1,l,2,z] s[]"),
    ("inner_snapshot", "true [p(assertz)] none p[0] q[0,1,l,2,z] s[]"),
    ("both", "ball(l) [p(assertz),p(assertz)] none p[0] q[0,z] s[]"),
    ("merged", "ball(l) [p(assertz),p(retract)] none p[0] q[0,z] s[]"),
    ("constraint_fails", "ball(l) [p(assertz)] none p[0] q[0,z] s[]"),
    ("constraint_raises", "ball(con) [p(assertz)] none p[0] q[0,z] s[]"),
    ("catch_goal", "true [p(assertz)] none p[0] q[0,z] s[]"),
    ("catch_listener", "ball(goal) [p(assertz)] none p[0] q[0,z] s[]"),
    ("bulk", "false [] none p[0] q[0,z] s[]"),
    ("fails", "false [p(assertz),p(assertz)] none p[0] q[0,z] s[]"),
    ("adds", "false [p(assertz),p(assertz)] none p[0] q[0,z] s[1,2]"),
    (
        "inner_adds",
        "true [p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(assertz)] none p[0] q[0,1,[0]-[],[0],z] s[]"
    ),
    (
        "inner_adds_more",
        "true [p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(assertz),p(retract),p(retract),p(retract),p(retract),p(retract),p(retract),p(retract),p(retract),p(retract),p(retract)] none p[0,1,2,3,4,5,6,7,8,9] q[0,[0,1,2,3,4,5,6,7,8,9],[0,1,2,3,4,5,6,7,8,9],z] s[]"
    )
]
# A listener that runs a transaction of its own while the outermost one is rolled back: not asked of swipl. Each has its own tables, so four commit.
const _RB_OWN = (
    "own_transaction",
    "false [p(assertz),p(assertz),p(assertz),p(retract)] none p[0] q[0,z] s[1,1,1,1]"
)

"A database with the program loaded, and the file."
function _rb_env()
    f = joinpath(realpath(mktempdir()), "s13hold7_rb.pl")
    write(f, _RB_PROGRAM)
    gd = LK.PL_global_data{_RB}()
    ld = LK.PL_local_data{_RB}(gd)
    ld.GD = gd
    LK.load_file!(gd, ld, f)[1] === :ok || error("the consult failed")
    return gd, ld, f
end

"What `rb_run(id, Text)` answers."
function _rb_run(ld, id::String)::String
    goal = LK.mk_expr(
        _RB, _RB[lk_sym(_RB, :rb_run), lk_sym(_RB, Symbol(id)), lk_var(_RB, UInt64(1))]
    )
    a = only(LK.query_answers(ld, goal; limit=1))
    return LK.sym_text(LK.child(a, 3))
end

@testset "a listener inside a roll back, as swipl 11.1.0" begin
    _, ld, f = _rb_env()
    @testset "$id" for (id, text) in [_RB_ROWS; _RB_OWN]
        @test _rb_run(ld, id) == text
        tr = ld.transaction
        @test tr.generation == 0 && tr.clauses === nothing && tr.stack === nothing
    end
    if get(ENV, "LOGICKERNEL_NO_SWIPL", "") != "1" && Sys.which("swipl") !== nothing
        @testset "live: swipl answers the same" begin
            out = read(
                pipeline(
                    `$(Sys.which("swipl")) -q -f none -F none -g rb_all,halt $f`;
                    stdin=devnull
                ),
                String
            )
            @test split(chomp(out), '\n') ==
                [string(id, " ", text) for (id, text) in _RB_ROWS]
        end
    end
end
