# ORIGINAL: the gate of src/pl-version.jl (pl-version.c setGITVersion): the read-only flag `version_git` of a database, as `initPrologFlags!` leaves it and
# as a call of its own writes it. The value is the pin's `git describe` with the `V` cut (src/os/pl-prologflag.jl `GIT_VERSION`), not the answer of the
# local swipl, whose build is of another commit.
# TERM TYPES PER CHUNK: ALL — src/pl-version.jl, src/os/pl-prologflag.jl
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _GV = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "setGITVersion sets the read-only flag version_git" begin
    gd = LK.PL_global_data{_GV}()
    flag() = LK.current_prolog_flag(gd, "version_git")
    @test lk_name(flag().a) == Symbol("10.1.20-1-g18168e62")
    # overwrite the flag, then the call must put the build's value back
    LK.setPrologFlag(gd, "version_git", LK.FT_ATOM | LK.FF_READONLY, "other")
    @test lk_name(flag().a) === :other
    LK.setGITVersion(gd)
    @test lk_name(flag().a) == Symbol("10.1.20-1-g18168e62")
    @test (flag().flags & LK.FF_READONLY) != 0
    @test (flag().flags & LK.FT_MASK) == LK.FT_ATOM
end
