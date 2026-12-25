# ORIGINAL: LK-ONLY - the collector thread under the predicate lock and under competing starts (S13GCT12): `abolishProcedure!` asks for clause
# GC while it holds L_PREDICATE (pl-proc.c abolishProcedure, removeClausesPredicate, registerDirtyDefinition; pl-thread.c signalGCThread,
# signalGCThreadCond, GCthread), swipl-devel 18168e629eab.
# allow-new-artifact: S13GCT12, the white-box cases of step S6 of the collector thread plan, asked for by the step's brief
# test/thread/test_s13gct12_wb.jl
#   * NO swipl ORACLE: no goal reads who holds a lock or how many collectors were asked to start. r03 is the lazy start of
#     tests/thread/test_gc_thread_startup.pl (stop, then several threads signal at once), with the clause signal in the place of the atom one.
#   * Every wait is bounded. The rows need more than one Julia thread.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL - src/pl-proc.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _G12_PROGRAM = raw"""
:- dynamic s12a/1.
s12_fill :- assertz(s12a(1)), assertz(s12a(2)).
s12_abolish :- abolish(s12a/1).
s12_churn :- between(1, 500, I), assertz(s12a(I)), assertz(s12a(x)), abolish(s12a/1), fail.
s12_churn.
s12_stop :- set_prolog_gc_thread(stop).
"""

# a database with the program, the flag `gc_thread` on, and every registration of an erased clause asking for a collection
function _g12_env(d::String)
    f = joinpath(d, "s13gct12.pl")
    write(f, _G12_PROGRAM)
    gd = LK.PL_global_data{_G12}()
    ld = LK.PL_local_data{_G12}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
    gd.clauses_cgc_space_factor = typemax(Int)              # considerClauseGC, first test: any erased byte
    ld.clauses_cgc_inferences = typemax(Int)                # the second test is not entered
    return gd, ld
end

function _g12_holds(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_G12, Symbol(name))), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
        LK.PL_new_term_ref(ld)
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

_g12_until(f, secs=60.0) = timedwait(f, secs; pollint=0.01) === :ok

# the collector runs, has taken every request and no collection is under way
_g12_idle(gd) =
    _g12_until(
        () ->
            LK.gc_running(gd) != 0 && gd.thread.gc_requests == 0 &&
            !(@atomic gd.clauses_cgc_active)
    )

function _g12_start(gd, ld)
    @test LK.signalGCThread(ld, LK.SIG_CLAUSE_GC)
    @test _g12_idle(gd)
    return nothing
end

if Threads.nthreads() > 1
    @testset "S13GCT12 r01: abolish asks under L_PREDICATE and waits there for the locks of the signal" begin
        mktempdir() do d
            gd, ld = _g12_env(d)
            ts = gd.thread
            _g12_start(gd, ld)
            # once without a rival: it compiles, and the collector takes the request
            count = gd.clauses_cgc_count
            @test _g12_holds(gd, ld, "s12_fill") && _g12_holds(gd, ld, "s12_abolish")
            @test _g12_until(() -> gd.clauses_cgc_count > count)
            @test _g12_idle(gd)
            predicate = gd.mutexes[LK.L_PREDICATE + 1].mutex
            # signalGCThread takes L_THREAD (the main engine) and then the collector's mutex: stopped at each in turn
            for (grab, release) in (
                (() -> lock(ts.gc_mutex), () -> unlock(ts.gc_mutex)),
                (() -> LK.PL_LOCK(gd, LK.L_THREAD), () -> LK.PL_UNLOCK(gd, LK.L_THREAD))
            )
                @test _g12_holds(gd, ld, "s12_fill")
                count = gd.clauses_cgc_count
                local t
                grab()
                try
                    t = Threads.@spawn _g12_holds(gd, ld, "s12_abolish")
                    @test _g12_until(() -> islocked(predicate))
                    @test !_g12_until(() -> !islocked(predicate) || istaskdone(t), 1.0)
                    @test ts.gc_requests == 0
                finally
                    release()
                end
                @test _g12_until(() -> istaskdone(t)) && fetch(t)
                @test _g12_until(() -> gd.clauses_cgc_count > count)
                @test _g12_idle(gd)
                @test !islocked(predicate)
            end
            @test _g12_holds(gd, ld, "s12_stop")
        end
    end

    @testset "S13GCT12 r02: assert and abolish beside a live collector" begin
        mktempdir() do d
            gd, ld = _g12_env(d)
            _g12_start(gd, ld)
            count = gd.clauses_cgc_count
            t = Threads.@spawn _g12_holds(gd, ld, "s12_churn")
            done = _g12_until(() -> istaskdone(t), 120.0)
            @test done                                      # no lock cycle with the collector
            if done
                @test fetch(t)
                @test _g12_until(() -> gd.clauses_cgc_count > count)
                @test _g12_idle(gd)
                @test _g12_holds(gd, ld, "s12_stop")
            end
        end
    end

    @testset "S13GCT12 r03: several engines signal at once after a stop, one collector is made each time" begin
        mktempdir() do d
            gd, ld = _g12_env(d)
            engines = map(1:4) do _
                e = LK.PL_local_data{_G12}(gd)
                e.GD = gd
                LK.setPrologFlagMask!(e, LK.PLFLAG_GCTHREAD)
                e
            end
            _g12_start(gd, ld)
            for _ in 1:10
                @test _g12_holds(gd, ld, "s12_stop")
                @test gd.thread.gc_id == 0
                made = gd.statistics_threads_created
                go = Threads.Atomic{Bool}(false)
                tasks = [Threads.@spawn begin
                    while !go[]
                        yield()
                    end
                    LK.signalGCThread(e, LK.SIG_CLAUSE_GC)
                end for e in engines]
                go[] = true
                @test all(fetch, tasks)
                @test _g12_until(() -> LK.gc_running(gd) != 0)
                @test gd.statistics_threads_created == made + 1
            end
            @test _g12_holds(gd, ld, "s12_stop")
        end
    end
end
