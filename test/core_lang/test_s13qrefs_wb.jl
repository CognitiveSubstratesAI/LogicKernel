# ORIGINAL: LK-ONLY — S13QREFS: the registries whose numbers stand in for the C's pointers. Threads add with
# `registry_add!` while another reads; upstream has no table to test against. Run with `-t 2`.
using LogicKernel, Test
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the registries that stand in for pointers: src/pl-incl.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _QRT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _QR_N = 20_000

# two adders and one reader over `a`; every adder gets its own numbers and finds its entry there
function _qr_race(a, mk)
    done = Threads.Atomic{Bool}(false)
    reader = Threads.@spawn begin
        ok = true
        while !done[]
            GC.safepoint()          # a loop that neither allocates nor waits would hold a collection of the other threads for ever
            n = length(a)
            n == 0 || (ok &= a[n] !== missing && a[1] !== missing)
        end
        ok
    end
    adders = map(1:2) do t
        Threads.@spawn [(x=mk(t, i); (LK.registry_add!(a, x), x)) for i in 1:_QR_N]
    end
    pairs = reduce(vcat, fetch.(adders))
    done[] = true
    return fetch(reader), pairs
end

@testset "S13QREFS: a registry gives each thread its own number" begin
    a = LK.module_blocks{Union{Nothing, Base.RefValue{Int}}}()
    ok, pairs = _qr_race(a, (t, i) -> Ref(t * _QR_N + i))
    @test ok
    @test sort!(first.(pairs)) == 1:(2 * _QR_N)
    @test all(p -> a[p[1]] === p[2], pairs)
    a[3] = nothing
    @test a[3] === nothing && length(a) == 2 * _QR_N
    @test_throws BoundsError a[2 * _QR_N + 1] = nothing
    b = deepcopy(a)
    @test length(b) == length(a) && b[3] === nothing && b[1] !== a[1] && b[1][] == a[1][]
    @test b.lock !== a.lock
end

@testset "S13QREFS: the database's registries and their copy" begin
    gd = LK.PL_global_data_from_template(_QRT)       # itself a copy of the booted template
    for r in (
        gd.thread.queue_refs, gd.thread.mutex_refs, gd.thread.handles, gd.undo_refs,
        gd.zippers, gd.memory_files, gd.fastheap_refs
    )
        @test r isa LK.module_blocks
    end
    gd2 = LK.copy_global_data(gd)
    @test gd2.thread.queue_refs !== gd.thread.queue_refs
    @test length(gd2.thread.mutex_refs) == length(gd.thread.mutex_refs)
    @test length(gd2.modules) == length(gd.modules) && gd2.modules[1] !== gd.modules[1]
end
