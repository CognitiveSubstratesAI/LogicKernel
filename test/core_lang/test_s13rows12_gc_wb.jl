# ORIGINAL: one stack shift watched from its own trace line, for two mutants no test caught: no swipl-devel counterpart.
# test/core_lang/test_s13rows12_gc_wb.jl: a file of its own with one shift in it. Under S13DIVGC-S3 the counter of the blocked shifts is wrong
# after the first shift and each later one is refused, so that any other test would try for ever, and a boot that is not in the build yet
# (the precompile workload is off for a mutant) ends the process before a check fails: the database here is not booted.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An error stream that notes at each write whether the calling thread blocks `sig`, and the counters that hold off the collector."
struct _R12Probe <: LK.AbstractSfilter
    ld::LK.PL_local_data{_R12}
    sig::Int
    seen::Vector{Tuple{Bool, Int, Int}}
end
function LK.Sfilter_write(h::_R12Probe, ::Vector{UInt8}, ::Int, size::Int)::Int
    m = Ref(LK.SigSet())
    LK._c_sigprocmask(LK.SIG_BLOCK, nothing, m)
    push!(
        h.seen,
        (
            LK._c_sigismember(m, h.sig) == 1, h.ld.gc.status.blocked,
            h.ld.shift_status.blocked
        )
    )
    return size
end

# SIGINT says nothing: Julia blocks it in each of its threads. The signal is one the shift has to block itself.
@testset "a shift blocks the signals and holds off the collector (S13DIVGC-S2, -S3)" begin
    gd = LK.setupProlog(_R12)                       # no boot: under S13DIVGC-S3 a boot shifts too and ends the process
    ld = LK.PL_local_data{_R12}(gd)
    ld.GD = gd
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TRACE_GC)
    _, free = LK.listBlocked(IOBuffer())
    sigs = [s for s in free if LK._c_sigismember(ld.gc.all_sigmask, s) == 1]
    @test !isempty(sigs)
    probe = _R12Probe(ld, first(sigs), Tuple{Bool, Int, Int}[])
    s = LK.Snew(probe, LK.SIO_OUTPUT | LK.SIO_NBUF, LK.Sfilterfunctions)
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        @test LK.growStacks(ld, 0, 1, 0) == LK.BOOLEX_TRUE
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    @test !isempty(probe.seen) && all(==((true, 1, 1)), probe.seen)
    @test (ld.gc.status.blocked, ld.shift_status.blocked) == (0, 0)
    @test LK.listBlocked(IOBuffer())[2] == free
end
