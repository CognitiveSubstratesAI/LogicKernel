# ORIGINAL: TH1's thread test of the dtoa locks (audit D-1445 item 2) — pl-dtoa.c `ACQUIRE_DTOA_LOCK`, `FREE_DTOA_LOCK` (pl-dtoa.c:62-77 at swipl-devel 18168e629eab); no swipl-devel test counterpart.
# test/core_lang/test_th1_dtoa.jl — concurrent callers of `dtoa` (src/os/dtoa.jl, David Gay's dtoa.c as pl-dtoa.c compiles it).
#   * The C: `Balloc` and `Bfree` take `ACQUIRE_DTOA_LOCK(0)` around the free list `freelist`, `pow5mult` takes `ACQUIRE_DTOA_LOCK(1)` around the
#     list of powers of five `p5s`; the two mutexes `mutex_0` and `mutex_1` guard those two C statics and nothing else.
#   * The Julia (src/os/dtoa.jl, the DIVERGES at the top of the file): `Balloc` makes a fresh vector, `Bfree` does nothing, the powers of five are a
#     local of each call, so there is NO lock call to drop and no shared mutable state for two callers to share. The model of this file is
#     Julia Threads: `Threads.@spawn` tasks that the scheduler puts on the daemon's threads (tools/warm.sh and tools/run_tests.sh start Julia
#     with `--threads=4`, `JULIA_TEST_THREADS`), each converting the same floats in another order; the invariant a shared free list or a shared
#     `p5s` without its lock would break: every concurrent answer equals the answer of the same call made alone, and the hand-written anchors
#     (the shortest digits of well known floats; `0.DIGITS * 10^decpt`, as `dtoa`'s docstring) hold in every task.
#   * Skipped with a stated reason when `Threads.nthreads() == 1` (the tasks would interleave at yield points only: nothing to race).
#   * NO mutant row: with no lock call in the Julia, the only mutation would be to invent shared state. So this file is the evidence that the
#     Julia needs no lock (a regression that adds a module-level free list would make it fail), not a kill-proven guard.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, TH1); the gate decides.
using Test, LogicKernel, Random
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the float layer only (no term type is made); every type in CI and at milestones

# (digits, decpt, sign) of `d` by dtoa
function _th_dg(d::Float64, mode::Int, nd::Int)
    s, decpt, sg, rve = LK.dtoa(d, mode, nd)
    return (String(s[1:rve]), decpt, sg)
end

# hand-written anchors, mode 0 (shortest string that reads back), value = 0.DIGITS * 10^decpt (dtoa.c, "decpt" is the position of the point)
const _TH_ANCHORS = [
    (0.1, "1", 0),
    (100.0, "1", 3),
    (0.001, "1", -2),
    (123.456, "123456", 3),
    (3.141592653589793, "3141592653589793", 1),
    (1.0e22, "1", 23),
    (5.0e-324, "5", -323),
    (2.2250738585072014e-308, "22250738585072014", -307),
    (1.7976931348623157e308, "17976931348623157", 309),
    (9007199254740993.0, "9007199254740992", 16)
]

# modes 2 and 3 anchors: (d, mode, nd, digits, decpt); trailing zeros are suppressed from the string (dtoa.c, "Trailing zeros are suppressed")
const _TH_ANCHORS23 = [
    (3.141592653589793, 2, 5, "31416", 1),          # mode 2: 5 significant digits
    (3.141592653589793, 3, 3, "3142", 1),           # mode 3: 3 digits past the decimal point
    (123.456, 2, 3, "123", 3),
    (123.456, 3, 2, "12346", 3),
    (1.0e22, 2, 3, "1", 23),                        # the zeros of 1.00e22 are suppressed
    (0.1, 2, 4, "1", 0)
]

# the floats every task converts: the anchors, edge floats and a seeded random list
function _th_floats()
    rng = MersenneTwister(20261214)
    fl = Float64[0.2, 0.3, 1.0, 2.0, 4.35, 1.0e-7, 1.0e23, 6.02214076e23, 2.0 ^ -1022,
        2.0 ^ -1074, 2.0 ^ 52, 2.0 ^ 53, 2.0 ^ 100, 2.0 ^ -100,
        prevfloat(1.0), nextfloat(1.0), prevfloat(2.0^-1022), nextfloat(2.0^-1022),
        9007199254740992.0]
    append!(fl, first.(_TH_ANCHORS))
    for _ in 1:300
        f = reinterpret(Float64, rand(rng, UInt64))
        (isfinite(f) && f != 0.0) && push!(fl, abs(f))
    end
    for _ in 1:150
        push!(fl, parse(Float64, string(rand(rng, 1:99999), "e", rand(rng, -30:30))))
    end
    return fl
end

@testset "TH1 dtoa: concurrent callers get the answers of a lone caller (pl-dtoa.c:62-77 locks, src/os/dtoa.jl has none)" begin
    if Threads.nthreads() == 1
        @info "TH1 test_th1_dtoa.jl skipped: Threads.nthreads() == 1, the tasks would not run in parallel"
        @test_skip false
    else
        fl = _th_floats()
        modes = ((0, 0), (2, 6), (3, 4))
        # the answers of a lone caller: the reference every task is compared with
        ref = Dict{Tuple{Float64, Int, Int}, Tuple{String, Int, Int}}()
        for f in fl, (mode, nd) in modes
            ref[(f, mode, nd)] = _th_dg(f, mode, nd)
        end
        # the anchors are the C's own values, hand-written
        for (f, dg, dp) in _TH_ANCHORS
            @test ref[(f, 0, 0)][1] == dg && ref[(f, 0, 0)][2] == dp
        end
        for (f, mode, nd, dg, dp) in _TH_ANCHORS23
            @test _th_dg(f, mode, nd)[1:2] == (dg, dp)
        end
        ntask = max(4, Threads.nthreads())
        ready = Threads.Atomic{Int}(0)
        tasks = [
            Threads.@spawn begin
                # a start barrier with a bounded spin: all tasks begin together, so the calls overlap
                Threads.atomic_add!(ready, 1)
                spins = 0
                while ready[] < ntask && spins < 50_000_000
                    spins += 1
                end
                bad = 0
                n = length(fl)
                for k in 1:n
                    f = fl[mod1(k + 37 * i, n)]            # another order in every task
                    for (mode, nd) in modes
                        got = _th_dg(f, mode, nd)
                        got == ref[(f, mode, nd)] || (bad += 1)
                    end
                    # a block allocated and freed between conversions (Balloc/Bfree, rv_alloc/freedtoa)
                    LK.freedtoa(LK.rv_alloc(3))
                end
                bad
            end for i in 1:ntask
        ]
        bads = fetch.(tasks)
        @test all(==(0), bads)                              # no concurrent answer differs from the lone one
        @test length(bads) == ntask && ntask >= 4
        # must-fail variant: the comparison can see a wrong answer
        @test _th_dg(0.1, 0, 0) != ("2", 0, 0)
    end
end
