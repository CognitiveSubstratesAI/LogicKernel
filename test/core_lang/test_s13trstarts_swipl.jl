# ORIGINAL: S13DIVPROC2 — clause GC inside a transaction: the generations of the running transactions (`tr_starts`; pl-gc.c:5895-5904,
# pl-index.c:1288-1450, pl-proc.c:2487-2524 at the pin 18168e629eab) let it collect what the transaction made and erased.
# Every goal of `_TS_PROGRAM` is true in swipl 10.1.20 (`swipl -g` on the same text); the counts are those swipl prints.
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the clause GC: src/pl-proc.jl, src/pl-index.jl, src/pl-gc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TS_PROGRAM = raw"""
:- dynamic ts_p/1, ts_q/1.
:- multifile user:message_hook/3.
:- dynamic user:message_hook/3.
user:message_hook(cgc(done(N, _, _, _)), _, _) :- nb_setval(ts_n, N).
ts_fill :- forall(between(1, 20, X), assertz(ts_p(X))).
ts_gc(N) :- garbage_collect_clauses, nb_getval(ts_n, N).
ts_run(G) :- garbage_collect_clauses, set_prolog_flag(trace_gc, true), snapshot(G), set_prolog_flag(trace_gc, false).

g_erased :- ts_run((ts_fill, retractall(ts_p(_)), ts_gc(19), \+ ts_p(_))).
g_past :- ts_run((ts_fill, retractall(ts_p(_)), assertz(ts_p(a)), ts_gc(20), findall(X, ts_p(X), [a]))).
g_enumeration :- ts_run((ts_fill, ts_p(X), X == 3, retractall(ts_p(_)), assertz(ts_p(a)), ts_gc(0), findall(Y, ts_p(Y), [a]))).
g_two :- ts_run((ts_fill, retract(ts_p(20)), ts_gc(0), assertz(ts_p(a)), ts_gc(1), findall(Y, ts_p(Y), L), length(L, 20))).
% an index over the clauses is cleaned with them
g_index :-
    ts_run((ts_fill, ts_p(7), retractall(ts_p(_)), assertz(ts_p(b)), ts_gc(20), ts_fill, ts_p(7), \+ ts_p(21), findall(Y, ts_p(Y), L), length(L, 21))).
% a clause from before the transaction stays: the others still see it
g_outer :-
    retractall(ts_q(_)), assertz(ts_q(1)), assertz(ts_q(2)),
    ts_run((retract(ts_q(1)), assertz(ts_q(3)), garbage_collect_clauses, findall(X, ts_q(X), [2, 3]))),
    findall(X, ts_q(X), [1, 2]).
"""
const _TS_GOALS = [Symbol(m.captures[1]) for m in eachmatch(r"^(g_\w+) :-"m, _TS_PROGRAM)]

@testset "clause GC inside a snapshot collects what it made and erased" begin
    @test length(_TS_GOALS) == 6
    gd = LK.PL_global_data{_TS}()
    ld = LK.PL_local_data{_TS}(gd)
    ld.GD = gd
    f = joinpath(mktempdir(), "s13trstarts.pl")
    write(f, _TS_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    for g in _TS_GOALS
        proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_TS, g)), 0, LK.MODULE_user(gd))
        fid = LK.PL_open_foreign_frame(ld)
        h = LK.PL_new_term_ref(ld)
        rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
        LK.PL_discard_foreign_frame(ld, fid)
        @test (g, rc) == (g, true)
    end
end

@testset "the marking names the generation of a running transaction, not its start" begin
    gd = LK.PL_global_data{_TS}()
    ld = LK.PL_local_data{_TS}(gd)
    ld.GD = gd
    starts = LK.gen_t[]
    LK.markPredicatesInEnvironments!(ld, gd, starts)
    @test isempty(starts)
    ld.transaction.gen_start = 5
    ld.transaction.generation = LK.GEN_TRANSACTION_BASE + 9
    LK.markPredicatesInEnvironments!(ld, gd, starts)
    @test starts == [LK.GEN_TRANSACTION_BASE + 9]
    @test LK.markPredicatesInEnvironments!(ld, gd) === nothing
    ld.transaction.gen_start = 0
    ld.transaction.generation = 0
end
