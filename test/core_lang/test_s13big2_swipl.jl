# ORIGINAL: S13BIG2 — a goal in a transaction or snapshot sees the clauses another thread erased after it started: no clause left, an index made
# after the erase, unload_file/1 and a reload (pl-index.c, pl-proc.c; swipl-devel bc07dc370).
# Every goal of `_BG_PROGRAM` is true in swipl 11.1.0 (af9e2e7e, `swipl -g` on the same text); g_all, g_two, g_unload and g_reload are false
# in 10.1.20.
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the clause search and the erase: src/pl-index.jl, src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _BG_PROGRAM = raw"""
:- dynamic bg_p/1, bg_r/2, bg_s/1, bg_w/2.
in_thread(G) :- thread_create(G, Id), thread_join(Id, S), ( S == true -> true ; throw(S) ).
yn(G, R) :- ( call(G) -> R = y ; R = n ).
fill :- retractall(bg_p(_)), forall(between(1, 20, I), assertz(bg_p(I))).
% an index that existed, or is made, before the goal of the snapshot
g_one :- fill, snapshot(( in_thread(retract(bg_p(5))), yn(bg_p(5), A), yn(bg_p(6), B) )), yn(bg_p(5), C), A-B-C == y-y-n.
% the other thread makes the index after it erased the clause
g_index :- fill, snapshot(( in_thread(( retract(bg_p(5)), bg_p(6) )), yn(bg_p(5), A), findall(X, bg_p(X), L), length(L, N) )),
    yn(bg_p(5), C), A-N-C == y-20-n.
% no clause is left
g_all :- fill, snapshot(( in_thread(retractall(bg_p(_))), findall(X, bg_p(X), L), length(L, N), yn(bg_p(5), A) )),
    yn(bg_p(_), C), N-A-C == 20-y-n.
% two indexes
g_two :- forall(between(1, 20, I), assertz(bg_r(I, I))),
    snapshot(( in_thread(( retract(bg_r(5, _)), bg_r(6, _), bg_r(_, 6) )), findall(X, bg_r(5, X), L1), findall(X, bg_r(X, 5), L2) )),
    findall(X, bg_r(X, 5), L3), L1-L2-L3 == [5]-[5]-[].
% a clause made and erased in the transaction stays unseen
g_own :- forall(between(1, 20, I), assertz(bg_s(f(I)))),
    transaction(( assertz(bg_s(f(99))), retract(bg_s(f(99))), yn(bg_s(f(99)), A), in_thread(retract(bg_s(f(3)))), yn(bg_s(f(3)), B) )),
    yn(bg_s(f(3)), C), A-B-C == n-y-n.
% the snapshot erases it too
g_retract :- forall(between(1, 20, I), assertz(bg_w(I, a))),
    snapshot(( in_thread(( retract(bg_w(5, _)), bg_w(6, _) )), yn(retract(bg_w(5, _)), A), yn(bg_w(5, _), B) )),
    yn(bg_w(5, _), C), A-B-C == y-n-n.
source(F) :- tmp_file(bg, F0), atom_concat(F0, '.pl', F).
source(F, H, Skip) :- open(F, write, S), format(S, ':- dynamic ~w/1.~n', [H]),
    forall(( between(1, 20, I), I \== Skip ), format(S, '~w(~w).~n', [H, I])), close(S).
g_unload :- source(F), source(F, bg_u, 0), load_files(F, [silent(true)]),
    snapshot(( in_thread(unload_file(F)), findall(X, bg_u(X), L), length(L, N), yn(bg_u(5), A) )), N-A == 20-y.
g_reload :- source(F), source(F, bg_v, 0), load_files(F, [silent(true)]), source(F, bg_v, 5),
    snapshot(( in_thread(( load_files(F, [silent(true)]), bg_v(6) )), yn(bg_v(5), A), findall(X, bg_v(X), L), length(L, N) )),
    yn(bg_v(5), C), findall(X, bg_v(X), L2), length(L2, N2), A-N-C-N2 == y-20-n-19.
"""
const _BG_GOALS = [Symbol(m.captures[1]) for m in eachmatch(r"^(g_\w+) :-"m, _BG_PROGRAM)]

@testset "a goal in a transaction or snapshot sees the clauses another thread erased" begin
    @test length(_BG_GOALS) == 8
    gd = LK.PL_global_data{_BG}()
    ld = LK.PL_local_data{_BG}(gd)
    ld.GD = gd
    f = joinpath(realpath(mktempdir()), "s13big2.pl")
    write(f, _BG_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    for g in _BG_GOALS
        proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_BG, g)), 0, LK.MODULE_user(gd))
        fid = LK.PL_open_foreign_frame(ld)
        h = LK.PL_new_term_ref(ld)
        rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
        LK.PL_discard_foreign_frame(ld, fid)
        @test (g, rc) == (g, true)
    end
end
