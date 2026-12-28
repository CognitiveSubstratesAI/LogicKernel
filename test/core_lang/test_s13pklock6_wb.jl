# ORIGINAL: LK-ONLY — L_THREAD is given back when an error ends a locked region of pl-thread.c (S13PKLOCK6), swipl-devel af9e2e7e.
# No swipl-devel test counterpart: the C cannot raise inside these regions (an assert ends its process), so the values are hand-written.
# allow-new-artifact: S13PKLOCK6, the white-box rows asked for by the step's brief
# test/core_lang/test_s13pklock6_wb.jl
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Whether somebody holds the L_THREAD mutex of `gd`."
_p6_held(gd)::Bool = islocked(gd.mutexes[LK.L_THREAD + 1].mutex)

function _p6_gd_ld()
    gd = LK.PL_global_data{_P6}()
    ld = LK.PL_local_data{_P6}(gd)
    ld.GD = gd
    return gd, ld
end

@testset "discard_thread gives L_THREAD and the handles' mutex back after an error" begin
    gd, ld = _p6_gd_ld()
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    info.has_tid = true
    h = LK.create_thread_handle(gd, info)
    symbol = info.symbol
    info.symbol = typemax(UInt64)                   # no such atom: registerAtomIfLive raises
    @test_throws Exception LK.discard_thread(gd, h)
    @test !_p6_held(gd)
    @test !islocked(gd.thread.handle_mutex)
    info.symbol = symbol                            # the same call without the error
    info.detached = false
    @test LK.discard_thread(gd, h) === nothing
    @test info.detached && !_p6_held(gd)
end

@testset "freePrologThread! gives L_THREAD back when its assert fails" begin
    gd, ld = _p6_gd_ld()
    LK.TLD_set_LD(ld)
    info = LK.alloc_thread(gd)
    e = info.thread_data
    e.GD = gd
    info.status = LK.PL_THREAD_CREATED
    created = gd.statistics_threads_created
    gd.statistics_threads_created = gd.statistics_threads_finished
    try
        @test_throws AssertionError LK.freePrologThread!(gd, e)
    finally
        LK.TLD_set_LD(ld)
        gd.statistics_threads_created = created
    end
    @test !_p6_held(gd)
end

@testset "thread_join/2 gives L_THREAD back after an error" begin
    gd, ld = _p6_gd_ld()
    ctx = LK.foreign_context{_P6}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test_throws BoundsError LK.pl_thread_join2_va(ld, 10^9, 2, ctx)    # no such term reference
    @test !_p6_held(gd)
    # refused: the calling thread itself is not marked as being joined
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_int64_api(ld, a, Int64(LK.PL_thread_self(ld)))
    @test LK.pl_thread_join2_va(ld, a, 2, ctx) == LK.FFALSE
    LK.PL_clear_exception(ld)
    @test !_p6_held(gd) && gd.thread.infos[1].joining_by == 0
end
