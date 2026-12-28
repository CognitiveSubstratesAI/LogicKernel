# ORIGINAL: LK-ONLY — the atomic writes of the core that two threads may do at once (S13PKLOCK3: pl-incl.h `set`, `clear` over `ATOMIC_OR`,
# `ATOMIC_AND`), swipl-devel af9e2e7e. No swipl-devel test counterpart: no Prolog goal sees one lost write, so the expected values are
# hand-written from the C.
# allow-new-artifact: S13PKLOCK3, the white-box rows asked for by the step's brief
# test/core_lang/test_s13pklock3_wb.jl
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _p3_toggle!(s, bit, n)
    lost = 0
    for _ in 1:n
        LK.set(s, bit)
        (s.flags & bit) == 0 && (lost += 1)
        LK.clear(s, bit)
        (s.flags & bit) != 0 && (lost += 1)
    end
    LK.set(s, bit)
    return lost
end

@testset "two tasks change different flags of one record" begin
    gd = LK.PL_global_data{_P3}()
    tr = LK.trie_create(_P3)
    for (s, a, b) in (
        (tr, LK.TRIE_COMPLETE, LK.TRIE_ABOLISH_ON_COMPLETE),
        (tr.nodes[1], LK.TN_PINNED, LK.TN_IDG_ADDED),
        (LK.table_props(), LK.TP_LAZY, LK.TP_OPAQUE),
        (LK.MODULE_user(gd), LK.M_WAITED_FOR, LK.M_RDSTRING_TERM)
    )
        flags0 = s.flags & ~(a | b)
        t1 = Threads.@spawn _p3_toggle!(s, a, 100_000)
        t2 = Threads.@spawn _p3_toggle!(s, b, 100_000)
        @test fetch(t1) == 0
        @test fetch(t2) == 0
        @test s.flags == flags0 | a | b
        LK.clear(s, a | b)
        @test s.flags == flags0
    end
end

@testset "clear complements in the width of the field" begin
    gd = LK.PL_global_data{_P3}()
    proc = LK.lookupProcedure(lk_sym(_P3, :p3_wide), 1, LK.MODULE_user(gd))
    def = proc.definition
    high = UInt64(1) << 40
    flags0 = def.flags
    LK.set(def, high)
    LK.clear(def, UInt32(0))                        # a 32-bit mask on the 64-bit flags leaves the upper half
    @test def.flags == flags0 | high
    LK.clear(def, high)
    @test def.flags == flags0
end

@testset "the dependencies of a shared node change while another task reads them" begin
    N = LK.idg_node{_P3}
    M = LK.idg_mdep{_P3, N}
    child = N(1)
    keep = N(2)
    mdep() = M(LK.IDG_MDEP_MAGIC, false, UInt32(0), nothing, child, Int[], 0, nothing)
    child.mono = LK.idg_mono{_P3, N}(LK.name_table{N, M}(), 0, nothing)
    first_dep = mdep()
    child.mono.deps[keep] = first_dep
    done = Threads.Atomic{Bool}(false)
    reader = Threads.@spawn begin
        lost = 0
        while !done[]
            LK.idg_mdeps(child, keep) === first_dep || (lost += 1)
            yield()
        end
        lost
    end
    parents = [N(i) for i in 3:2002]
    for p in parents
        child.mono.deps[p] = mdep()
    end
    for p in parents
        delete!(child.mono.deps, p)
    end
    done[] = true
    @test fetch(reader) == 0
    @test length(child.mono.deps) == 1
    @test LK.idg_mdeps(child, parents[1]) === nothing
    @test LK.idg_mdeps(child, N(2)) === nothing         # another node with the same fields is another key
end

@testset "idg_free_mdeps takes the chain of one edge out of the table" begin
    gd = LK.PL_global_data{_P3}()
    ld = LK.PL_local_data{_P3}(gd)
    ld.GD = gd
    tr = LK.trie_create(_P3)
    LK.trie_symbol(gd, tr)                          # enters it in `gd.tries`
    N = LK.idg_node{_P3}
    M = LK.idg_mdep{_P3, N}
    child, p1, p2 = N(tr.serial), N(tr.serial), N(tr.serial)
    child.mono = LK.idg_mono{_P3, N}(LK.name_table{N, M}(), 0, nothing)
    for p in (p1, p2)
        child.mono.deps[p] = M(
            LK.IDG_MDEP_MAGIC, false, UInt32(0), nothing, child, Int[], 0, nothing
        )
    end
    LK.idg_free_mdeps(ld, child, p1)
    @test LK.idg_mdeps(child, p1) === nothing
    @test LK.idg_mdeps(child, p2) !== nothing
end
