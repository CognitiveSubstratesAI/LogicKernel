# ORIGINAL: a test of this kernel's own, no swipl-devel counterpart.
# Every stream a function of src/ or packages/ gets is released on every return path (pl-file.c getStream/releaseStream),
# or the function is a listed exception with its C line: tools/check_stream_release.py, and the planted unpaired gets it
# must report.
using Test

const S13GETS3_CHECK = joinpath(@__DIR__, "..", "..", "tools", "check_stream_release.py")

@testset "stream release check (pl-file.c getStream, releaseStream)" begin
    @test success(pipeline(`python3 -I $S13GETS3_CHECK --selftest`; stdout=stdout))
    @test success(pipeline(`python3 -I $S13GETS3_CHECK`; stdout=stdout))
end
