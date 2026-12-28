# ORIGINAL: LK-ONLY — the modules by name (S13MODNAME): `module_table.names`, a `name_table` of src/pl-incl.jl, read without a lock
# while another thread adds (pl-modul.c lookupModule, isCurrentModule, destroyVolatileModule; os/pl-table.c; swipl-devel 18168e629eab).
# allow-new-artifact: S13MODNAME, the white-box test of the lock-free module name table
# test/core_lang/test_s13modname_wb.jl
#   * THREADS: the last testset needs `julia -t 2` or more to read WHILE the writer adds; with one thread it passes without
#     testing that. The two lock testsets hold a lock in one task and run the operation in another, so they need none.
#   * White box: swipl shows no table. The expected values are derived from the C.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13MODNAME); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-modul.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MN = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_mn_db() = (gd=LK.setupProlog(_MN); (gd, LK.PL_local_data{_MN}(gd)))
_mn_sym(s) = LK.mk_sym(_MN, Symbol(s))
function _mn_walk(gd, ld)
    en = LK.module_enum()
    seen = LK.module_t{_MN}[]
    while (m = LK.advanceModuleEnum(gd, ld, en)) !== nothing
        push!(seen, m)
    end
    return seen
end

@testset "s13modname the table holds the module itself; the walk meets every module once" begin
    gd, ld = _mn_db()
    @test gd.modules.names isa LK.name_table{UInt64, LK.module_t{_MN}}
    made = [LK.lookupModule(gd, _mn_sym("s13mn_$i")) for i in 1:60]    # the table grows twice
    @test length(gd.modules.names) == length(gd.modules)
    @test all(m -> gd.modules.names[m.name] === m, gd.modules)
    @test all(i -> LK.isCurrentModule(gd.modules, _mn_sym("s13mn_$i")) === made[i], 1:60)
    @test sort!([m.index for m in _mn_walk(gd, ld)]) == collect(1:length(gd.modules))
end

@testset "s13modname a collected module: its name is taken out, and only the record the table holds is listed" begin
    gd, ld = _mn_db()
    @atomic gd.modules.gc_sync.gc_level = LK.GC_CODE_MODULE     # (11.1.0 77c3148da: modules are made unpinned)
    old, ref = LK.lookupModuleRef(gd, ld, _mn_sym("s13mn_gone"))
    n = length(gd.modules.names)
    LK.releaseModuleRef(ref)
    @test LK.collectVolatileModules(gd, ld) == 1
    @test LK.isCurrentModule(gd.modules, _mn_sym("s13mn_gone")) === nothing
    @test length(gd.modules.names) == n - 1
    new = LK.lookupModule(gd, _mn_sym("s13mn_gone"))
    @test new !== old && gd.modules.names[new.name] === new
    seen = _mn_walk(gd, ld)
    @test count(m -> m === new, seen) == 1 && !any(m -> m === old, seen)
    @test LK.collectVolatileModules(gd, ld) == 0       # the new one is pinned (lookupModule)
    @test LK.isCurrentModule(gd.modules, _mn_sym("s13mn_gone")) === new
end

@testset "s13modname a read by name takes no lock" begin
    gd, _ = _mn_db()
    m = LK.lookupModule(gd, _mn_sym("s13mn_read"))
    there, missing_ = _mn_sym("s13mn_read"), _mn_sym("s13mn_none")
    local task, done
    LK.PL_LOCK(gd, LK.L_MODULE)
    lock(gd.modules.names.lock)
    try
        task = Threads.@spawn (
            LK.isCurrentModule(gd.modules, there),
            LK.isCurrentModule(gd.modules, missing_),
            LK.lookupModule(gd, there)
        )
        done = timedwait(() -> istaskdone(task), 60.0; pollint=0.01) === :ok
    finally
        unlock(gd.modules.names.lock)
        LK.PL_UNLOCK(gd, LK.L_MODULE)
    end
    @test done
    a, b, c = fetch(task)
    @test a === m && b === nothing && c === m
end

@testset "s13modname a new name waits for the table's writers' lock" begin
    gd, _ = _mn_db()
    name = _mn_sym("s13mn_wait")
    local task, early, seen
    lock(gd.modules.names.lock)
    try
        task = Threads.@spawn LK.lookupModule(gd, name)
        early = timedwait(() -> istaskdone(task), 1.0; pollint=0.01) === :ok
        seen = LK.isCurrentModule(gd.modules, name)
    finally
        unlock(gd.modules.names.lock)
    end
    @test !early && seen === nothing
    @test timedwait(() -> istaskdone(task), 60.0; pollint=0.01) === :ok
    @test fetch(task) === LK.isCurrentModule(gd.modules, name)
end

@testset "s13modname readers find every module made so far while another task adds" begin
    gd, _ = _mn_db()
    syms = [_mn_sym("s13mn_t$i") for i in 1:3000]
    published = Threads.Atomic{Int}(0)
    readers = [
        Threads.@spawn begin
            good = true
            while (n = published[]) < length(syms)
                for i in max(1, n - 20):n
                    m = LK.isCurrentModule(gd.modules, syms[i])
                    good &= m !== nothing && m.name == LK.sym_key(syms[i])
                end
                yield()
            end
            good
        end for _ in 1:2
    ]
    try
        for (i, s) in enumerate(syms)
            LK.lookupModule(gd, s)
            published[] = i
            i % 100 == 0 && yield()
        end
    finally
        published[] = length(syms)                      # the readers end even if the writer failed
    end
    @test all(fetch, readers)
    @test all(s -> LK.isCurrentModule(gd.modules, s) !== nothing, syms)
end
