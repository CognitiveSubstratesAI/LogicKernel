# ORIGINAL: which swipl the live differentials ask during a sync (test/term_under_test.jl); upstream has no counterpart.
# test/core_lang/test_sync_target_path.jl — `lk_sync_target` and `lk_path_with_target`: while tools/SYNC_TARGET is there, the target's swipl
# comes before the pin's, behind the answer cache.
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — builds no term: it reads search paths and a small file
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

@testset "the live swipl is the sync target's where a build of it is installed" begin
    @test lk_path_with_target("/a:/b", "/t/bin") == "/t/bin:/a:/b"
    @test lk_path_with_target("/x/tools/oracle_cache:/a", "/t/bin") ==
        "/x/tools/oracle_cache:/t/bin:/a"                           # the answer cache stays first
    @test lk_path_with_target("/t/bin:/a", "/t/bin") == "/t/bin:/a"  # a second include changes nothing
    @test lk_path_with_target("/a:/t/bin", "/t/bin") == "/t/bin:/a"
    @test lk_path_with_target("/x/oracle_cache", "/t/bin") == "/x/oracle_cache:/t/bin"
    mktempdir() do d
        mkdir(joinpath(d, "tools"))
        @test lk_sync_target(d) === nothing                         # no sync
        write(joinpath(d, "tools", "SYNC_TARGET"), "# text\ncommit: " * "0a"^20 * "\n")
        @test lk_sync_target(d) == "0a"^20
    end
    if LK_TARGET_SWIPL !== nothing && get(ENV, "LOGICKERNEL_NO_SWIPL", "") != "1"
        vg = read(
            pipeline(
                `swipl -g "current_prolog_flag(version_git, G), writeln(G)" -t halt`;
                stdin=devnull
            ),
            String
        )
        @test occursin("-g" * LK_TARGET_SWIPL[1:8], vg)
    end
end
