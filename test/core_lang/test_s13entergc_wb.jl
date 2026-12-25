# ORIGINAL: LK-ONLY — `enterGC` / `leaveGC`, white box (S13ENTERGC): the scan lock of an engine that collects or replaces a stack vector
# (pl-gc.c `enterGC`, `leaveGC`, `garbageCollect`, `grow_stacks`; pl-thread.c `forThreadLocalDataUnsuspended`, `freePrologThread`;
# pl-setup.c `freeStacks`; swipl-devel 18168e629eab).
# test/core_lang/test_s13entergc_wb.jl
# No goal reads the lock or `LD->gc.active`, so no value here is swipl's: they are read off the C.
# Two tasks are enough for every row (the waits yield), so all rows run with one Julia thread too.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-gcdriver.jl, src/pl-gc.jl, src/pl-alloc.jl, src/pl-thread.jl, src/pl-setup.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _EG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _eg_engine()
    gd = LK.PL_global_data{_EG}()
    ld = LK.PL_local_data{_EG}(gd)
    ld.GD = gd
    return gd, ld
end

"A RUNNING thread record that no task runs, with an engine of its own."
function _eg_other(gd)
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    other = LK.PL_local_data{_EG}(gd)
    other.GD = gd
    info.thread_data = other
    other.thread_info = info
    return other
end

_eg_until(f, secs=60.0) = timedwait(f, secs; pollint=0.01) === :ok
_eg_free(ld) = ld.gc.active == 0 && !islocked(ld.scan_lock)

@testset "the lock is taken by the first enterGC and released by the last leaveGC" begin
    _, ld = _eg_engine()
    @test _eg_free(ld)
    for n in 1:3
        LK.enterGC(ld)
        @test ld.gc.active == n && islocked(ld.scan_lock)
    end
    for n in 2:-1:1
        LK.leaveGC(ld)
        @test ld.gc.active == n && islocked(ld.scan_lock)
    end
    LK.leaveGC(ld)
    @test _eg_free(ld)
end

@testset "a collection and every growth give the lock back" begin
    _, ld = _eg_engine()
    @test LK.garbageCollect(ld, Int(LK.GC_USER)) == LK.BOOLEX_TRUE
    @test _eg_free(ld)
    LK._growGlobalStack!(ld, length(ld.gstack) + 1)
    @test _eg_free(ld)
    LK.growStacks(ld, 2 * length(ld.slots), 0, 0)
    @test _eg_free(ld)
    @test LK.growStacks(ld, 0, 2 * ld.global_size, 0) == LK.BOOLEX_TRUE
    @test _eg_free(ld)
    LK.growStacks(ld, LK.GROW_TRIM, LK.GROW_TRIM, LK.GROW_TRIM)
    @test _eg_free(ld)
end

@testset "an error inside gives the lock back" begin
    _, ld = _eg_engine()
    @test_throws Exception LK._growGlobalStack!(ld, typemax(Int) >> 1)      # no vector of that length
    @test _eg_free(ld)
    ld.environment_frame = 1                                # a frame no query owns: the mark phase throws (test_gc_driver.jl)
    @test_throws Exception LK.garbageCollect(ld, Int(LK.GC_USER))
    @test _eg_free(ld)
    ld.environment_frame = 0
end

@testset "a scan waits until the engine it scans has left its last enterGC" begin
    gd, ld = _eg_engine()
    other = _eg_other(gd)
    seen = Ref(0)
    scan() = LK.forThreadLocalDataUnsuspended(
        ld,
        function (tld, _)
            LK.markAtomsOnStacks(tld)
            tld === other && (seen[] += 1)
            return nothing
        end,
        nothing
    )
    scan()                                                  # compiled here
    @test seen[] == 1
    started = Ref(false)
    LK.enterGC(other)
    LK.enterGC(other)
    task = Threads.@spawn begin
        started[] = true
        scan()
    end
    @test _eg_until(() -> started[])
    LK.leaveGC(other)
    @test !_eg_until(() -> seen[] != 1, 1.0)                # one level is left
    LK.leaveGC(other)
    @test _eg_until(() -> istaskdone(task)) && !istaskfailed(task)
    @test seen[] == 2
    @test _eg_free(other)
end

# `change(other)` on another task, while this one scans `other`: `state(other)` must not move before the scan has ended.
function _eg_blocked(change, state)
    gd, ld = _eg_engine()
    warm = _eg_other(gd)
    change(warm)                                            # compiled here, not under the lock
    warm.thread_info.status = LK.PL_THREAD_UNUSED           # passed over by the scan
    other = _eg_other(gd)
    before = state(other)
    task = Ref{Union{Nothing, Task}}(nothing)
    LK.forThreadLocalDataUnsuspended(
        ld,
        function (tld, _)
            @test tld === other
            started = Ref(false)
            task[] = Threads.@spawn begin
                started[] = true
                change(tld)
            end
            @test _eg_until(() -> started[])
            @test !_eg_until(() -> istaskdone(task[]) || state(tld) != before, 1.0)
            return nothing
        end,
        nothing
    )
    @test _eg_until(() -> istaskdone(task[])) && !istaskfailed(task[])
    @test state(other) != before
    @test _eg_free(other)
end

@testset "while an engine is scanned it does not start: $name" for (name, change, state) in
                                                                   (
    (
        "a collection",
        o -> LK.garbageCollect(o, Int(LK.GC_USER)),
        o -> (o.gc.stats.totals.collections, o.gc.status.active)
    ),
    (
        "the global stack's vector",
        o -> LK._growGlobalStack!(o, length(o.gstack) + 1),
        o -> length(o.gstack)
    ),
    (
        "the local stack",
        o -> LK._resize_local!(o, 2 * length(o.slots)),
        o -> (length(o.slots), length(o.slot_values), length(o.frames))
    ),
    (
        "grow_stacks",
        o -> LK.growStacks(o, 0, 2 * o.global_size, 0),
        o -> (o.global_size, o.trail_size)
    ),
    (
        "the end of its thread (pl-thread.c:797-801)",
        o -> LK.free_prolog_thread(o),
        o -> length(o.slots)
    )
)
    _eg_blocked(change, state)
end

@testset "a thread that ends leaves no stacks, also one that never used its global stack" begin
    gd, ld = _eg_engine()
    other = _eg_other(gd)
    empty!(other.gstack)
    other.gTop = 0
    @test !isempty(other.slots)
    LK.free_prolog_thread(other)
    @test isempty(other.slots) && isempty(other.slot_values) && other.lTop == 0
    @test _eg_free(other)
end
