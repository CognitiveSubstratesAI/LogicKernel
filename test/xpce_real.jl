# ORIGINAL: the test files of packages/xpce with the real system libraries — no swipl-devel counterpart.
# test/xpce_real.jl — .github/workflows/xpce.yml runs it, on a machine that has SDL3; by hand:
#
#     julia --project=. test/xpce_real.jl
#
# Evidence runs the same files (test/runtests.jl) where a library may be missing, and says so. HERE A MISSING LIBRARY IS AN ERROR, and so is a
# file that asserted nothing: this run is there for what needs the libraries. `using LogicKernel` compiles the package for all the processes.
using Test, LogicKernel
include("ci_slices.jl")
include("xpce_units.jl")

let absent = filter(!lk_xpce_loads, [LK_XPCE_LIBS..., :libSDL3, :libSDL3_image])
    isempty(absent) || error("not on this system: ", join(absent, ", "))
end
const XPCE_COSTS = lk_unit_costs(joinpath(@__DIR__, "xpce_costs.tsv"))
# the longest first, so that no long one is left alone at the end
const XPCE_LABELS = sort!(
    lk_xpce_files(@__DIR__); by=f -> get(XPCE_COSTS, f, 100.0), rev=true
)

@testset "packages/xpce with the real libraries" begin
    results = lk_xpce_run(
        lk_xpce_child, XPCE_LABELS; done=f -> (println("  [done] ", f); flush(stdout))
    )
    for r in results
        npass, nbroken, inert = something(r.counts, (0, 0, String[]))
        if r.status != 0 || r.counts === nothing
            println("  [xpce] ", r.label, " FAILED (status ", r.status, "); output:")
            println(lk_xpce_excerpt(r.text))
        end
        foreach(p -> println("  [xpce] NOTHING ASSERTED: ", p), inert)
        println(
            "  [unit] ", r.label, "  ", round(r.secs; digits=1), " s  ", npass, " passed, ",
            nbroken, " broken"
        )
        @testset "$(r.label)" begin
            @test r.status == 0
            @test npass > 0
        end
    end
end
