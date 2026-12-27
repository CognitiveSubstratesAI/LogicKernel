# ORIGINAL: LK-ONLY — S13REGL: registries read without a lock are tables whose entries never move, or are read under the lock their
# writers hold. Upstream has no table to test against. Run with `-t 2`.
using LogicKernel, Test
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RGT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_rg_gd() = LK.PL_global_data_from_template(_RGT)           # a database of this test's own

@testset "S13REGL: the registries are tables of blocks, in a database and in its copy" begin
    gd = _rg_gd()
    gd2 = LK.copy_global_data(gd)
    for d in (gd, gd2)
        @test d.files_array isa LK.module_blocks
        @test d.stream_table isa LK.module_blocks
        @test d.thread.infos isa LK.module_blocks
        @test d.locale.refs isa LK.module_blocks
        @test d.record_lists_order isa LK.module_blocks
        @test d.flags_order isa LK.module_blocks
        @test d.dl.entries isa LK.module_blocks
    end
    @test gd2.stream_table !== gd.stream_table && gd2.thread.infos !== gd.thread.infos
    @test length(gd2.thread.infos) == length(gd.thread.infos) &&
        gd2.thread.infos[1] !== gd.thread.infos[1]
end

@testset "S13REGL: streams entered by two threads get one number each" begin
    gd = _rg_gd()
    n0 = length(gd.stream_table)
    streams = [LK.Sopen_string(Vector{UInt8}("a"), 1, "r") for _ in 1:4000]
    done = Threads.Atomic{Bool}(false)
    reader = Threads.@spawn begin
        ok = true
        while !done[]
            GC.safepoint()          # a loop that neither allocates nor waits would hold a collection of the other threads for ever
            k = length(gd.stream_table)
            k > n0 && (ok &= gd.stream_table[k] !== missing)
        end
        ok
    end
    adders = map(1:2) do _
        Threads.@spawn for s in streams                     # both enter the same streams
            LK.getStreamContext(gd, s)
        end
    end
    foreach(wait, adders)
    done[] = true
    @test fetch(reader)
    @test length(gd.stream_table) == n0 + length(streams)
    @test all(s -> gd.stream_table[s.context] === s, streams)
end

@testset "S13REGL: a locale gets one number; the locale table is read by position" begin
    gd = _rg_gd()
    def = gd.locale.default_locale
    ls = [LK.new_locale(_RGT, def) for _ in 1:2000]
    r0 = length(gd.locale.refs)
    ts = map(1:2) do _
        Threads.@spawn [LK._locale_serial!(gd, l) for l in ls]
    end
    a, b = fetch.(ts)
    @test a == b
    @test length(gd.locale.refs) == r0 + length(ls)
    @test all(l -> gd.locale.refs[l.serial] === l, ls)

    n = length(gd.locale.table)
    @test n >= 1 && LK._locale_table_at(gd, n) === gd.locale.table[n]
    @test LK._locale_table_at(gd, n + 1) === nothing
    alias = LK.mk_sym(_RGT, :rg_alias)
    @test LK._alias_locale_table!(gd, ls[1], alias)
    @test !LK._alias_locale_table!(gd, ls[2], alias)
    @test LK._locale_lookup(gd, alias) === ls[1] && LK._locale_table_at(gd, n + 1) === ls[1]
end

@testset "S13REGL: a break-point is read by position" begin
    gd = _rg_gd()
    @test isempty(gd.comp_breakpoints)
    @test LK._break_at(gd, 1) === nothing
end

@testset "S13REGL: the canonical directory table with threads enabled" begin
    gd = _rg_gd()
    gd.thread_enabled = true                                # `PL_LOCK` takes its mutex
    try
        LK.createCanonicalDir(gd, "/rg/0/", "/rg/0/", UInt(1), UInt(0))
        names = [["/rg/$t/$i/" for i in 1:3000] for t in 1:2]
        ts = map(1:2) do t
            Threads.@spawn for (i, nm) in enumerate(names[t])
                LK.PL_LOCK(gd, LK.L_OSDIR)                  # the table's functions take no lock, their caller does (pl-os.c canonicaliseDir)
                try
                    LK.createCanonicalDir(gd, nm, nm, UInt(t + 1), UInt(i))
                    LK.lookupCanonicalDir(gd, nm) === nothing && error("lost $nm")
                finally
                    LK.PL_UNLOCK(gd, LK.L_OSDIR)
                end
            end
        end
        foreach(wait, ts)
        @test all(nm -> LK.lookupCanonicalDir(gd, nm) !== nothing, Iterators.flatten(names))
        @test LK.lookupCanonicalDirFromId(gd, UInt(3), UInt(3000)).name == "/rg/2/3000/"
    finally
        gd.thread_enabled = false
    end
end
