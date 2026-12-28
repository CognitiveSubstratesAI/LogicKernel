# ORIGINAL: one stack shift watched from inside, for two mutants no test caught: no swipl-devel counterpart.
# test/core_lang/test_s13rows12_gc_wb.jl: a file of its own with one shift in it. Under S13DIVGC-S3 the counter of the blocked shifts is wrong
# after the first shift and each later one is refused, so that any other test would try for ever, and a boot that is not in the build yet
# (the precompile workload is off for a mutant) ends the process before a check fails: the database here is not booted.
# A shift of 11.1.0 writes nothing while it runs (pl-gc.c grow_stacks: `trace_gc` queues its message), so no stream sees its state:
# `_shift_stacks!`, what `grow_stacks!` runs inside its guards, gets a method that notes the state and goes on to the kernel's.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

struct _R12Shift end
# payload: one more type, so that the method below is for this file's database alone (the alternative term types are one type for every payload)
const _R12G = lk_term_type(
    Union{Int64, Float64, String, BigInt, Rational{BigInt}, _R12Shift}
)

"The signal mask of the calling thread."
function _r12_sigmask()
    m = Ref(LK.SigSet())
    LK._c_sigprocmask(LK.SIG_BLOCK, nothing, m)
    return m[]
end

# SIGHUP: Julia blocks SIGINT, SIGQUIT, SIGUSR1 and SIGTERM in each of its threads, so they would say nothing.
_r12_held() = LK._c_sigismember(Ref(_r12_sigmask()), Int(Base.SIGHUP)) == 1

"At each shift: whether the thread blocks SIGHUP, and the counters that hold off the collector."
const _R12G_SEEN = Tuple{Bool, Int, Int}[]
function LK._shift_stacks!(ld::LK.PL_local_data{_R12G}, l::Int, g::Int, t::Int)::LK.boolex_t
    push!(_R12G_SEEN, (_r12_held(), ld.gc.status.blocked, ld.shift_status.blocked))
    return invoke(LK._shift_stacks!, Tuple{LK.PL_local_data, Int, Int, Int}, ld, l, g, t)
end

@testset "a shift blocks the signals and holds off the collector (S13DIVGC-S2, -S3)" begin
    gd = LK.setupProlog(_R12G)                      # no boot: under S13DIVGC-S3 a boot shifts too and ends the process
    ld = LK.PL_local_data{_R12G}(gd)
    ld.GD = gd
    empty!(_R12G_SEEN)
    before = _r12_sigmask()
    @test !_r12_held()                              # else the first field below says nothing
    @test LK.growStacks(ld, 0, 1, 0) == LK.BOOLEX_TRUE
    @test !isempty(_R12G_SEEN) && all(==((true, 1, 1)), _R12G_SEEN)
    @test (ld.gc.status.blocked, ld.shift_status.blocked) == (0, 0)
    @test _r12_sigmask() == before
end
