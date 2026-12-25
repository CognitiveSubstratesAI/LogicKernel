# ORIGINAL: LK-ONLY — the module records by index (S13GDMOD): `module_blocks` of src/pl-incl.jl, read by `gd.modules[i]` without a lock
# while another thread adds. Upstream has no such index (a `Module` is a pointer, pl-incl.h), so there is nothing to ask swipl: the
# expected values are the array's own contract.
# allow-new-artifact: S13GDMOD, the white-box test of the lock-free module index
# test/core_lang/test_s13gdmod_wb.jl
#   * THREADS: the last two testsets need `julia -t 2` or more to read WHILE a writer adds; with one thread they pass without testing
#     that. Three or more threads give two readers beside the writer.
#   * White box: the block layout (block k holds `2^k .. 2^(k+1)-1`) is checked on purpose.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13GDMOD); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-modul.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GM = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_gm_db() = LK.setupProlog(_GM)
_gm_sym(s) = LK.mk_sym(_GM, Symbol(s))
_gm_blocks(n) =
    (a=LK.module_blocks{Base.RefValue{Int}}(); foreach(i -> push!(a, Ref(i)), 1:n); a)

@testset "s13gdmod every index reads the record pushed at it, across the block boundaries" begin
    a = LK.module_blocks{Base.RefValue{Int}}()
    @test isempty(a) && length(a) == 0
    held = Base.RefValue{Int}[]
    for i in 1:300
        push!(a, Ref(i))
        push!(held, a[i])
        @test length(a) == i
        @test all(j -> a[j] === held[j], 1:i)
    end
    @test [r[] for r in a] == collect(1:300)
    @test [r[] for r in collect(a)] == collect(1:300)
end

@testset "s13gdmod an index outside the published count is a BoundsError" begin
    a = _gm_blocks(5)                                   # block 2 has room for 4 .. 7: 6 is allocated, not published
    @test_throws BoundsError a[0]
    @test_throws BoundsError a[6]
    @test_throws BoundsError a[8]
    @test_throws BoundsError a[-1]
    @test a[5][] == 5
end

@testset "s13gdmod a block never moves, and the slot table is never resized" begin
    a = _gm_blocks(9)
    slots = a.blocks
    first_blocks = [a.blocks[k] for k in 1:4]
    foreach(i -> push!(a, Ref(i)), 10:1000)
    @test a.blocks === slots && length(slots) == LK.MODULE_BLOCKS
    @test all(k -> a.blocks[k] === first_blocks[k], 1:4)
    @test [length(a.blocks[k]) for k in 1:10] == [1 << (k - 1) for k in 1:10]
    @test a.blocks[11] === nothing
end

@testset "s13gdmod empty! leaves no record, and the array is filled again from 1" begin
    a = _gm_blocks(20)
    empty!(a)
    @test isempty(a)
    @test_throws BoundsError a[1]
    push!(a, Ref(77))
    @test length(a) == 1 && a[1][] == 77
end

@testset "s13gdmod the database's module table is indexed by a module's index" begin
    gd = _gm_db()
    made = [LK.lookupModule(gd, _gm_sym("s13gm_$i")) for i in 1:100]
    @test gd.modules.modules isa LK.module_blocks{LK.module_t{_GM}}
    @test all(i -> gd.modules[i].index == i, 1:length(gd.modules))
    @test all(m -> gd.modules[m.index] === m, made)
    @test [m.index for m in gd.modules] == collect(1:length(gd.modules))
end

@testset "s13gdmod readers without a lock see whole records while one writer adds (needs -t 2+)" begin
    a = LK.module_blocks{Base.RefValue{Int}}()
    push!(a, Ref(1))
    nreaders = max(1, Threads.nthreads() - 1)
    started = Threads.Atomic{Int}(0)
    done = Threads.Atomic{Bool}(false)
    readers = map(1:nreaders) do _
        Threads.@spawn begin
            Threads.atomic_add!(started, 1)
            bad = 0
            while !done[]
                GC.safepoint()      # a loop that neither allocates nor waits would hold a collection of the other threads for ever
                n = length(a)
                a[n][] == n || (bad += 1)               # the newest published record
                i = rand(1:n)
                a[i][] == i || (bad += 1)
                yield()
            end
            bad
        end
    end
    while started[] < nreaders
        yield()
    end
    for i in 2:200_000
        push!(a, Ref(i))
        i % 1000 == 0 && yield()
    end
    done[] = true
    @test all(t -> fetch(t) == 0, readers)              # a torn or missing record throws or counts
    @test length(a) == 200_000
end

@testset "s13gdmod gd.modules is read while two threads make modules (needs -t 2+)" begin
    gd = _gm_db()
    n0 = length(gd.modules)
    done = Threads.Atomic{Bool}(false)
    reader = Threads.@spawn begin
        bad = 0
        while !done[]
            GC.safepoint()          # a loop that neither allocates nor waits would hold a collection of the other threads for ever
            n = length(gd.modules)
            gd.modules[n].index == n || (bad += 1)
            i = rand(1:n)
            gd.modules[i].index == i || (bad += 1)
            yield()
        end
        bad
    end
    writers = map(1:2) do w                             # the same names from both: each is made once, under L_MODULE
        Threads.@spawn for i in 1:1000
            LK.lookupModule(gd, _gm_sym("s13gm_w$i"))
        end
    end
    foreach(wait, writers)
    done[] = true
    @test fetch(reader) == 0
    @test length(gd.modules) == n0 + 1000
    @test all(i -> gd.modules[i].index == i, 1:length(gd.modules))
end
