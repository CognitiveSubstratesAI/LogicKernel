# ORIGINAL: `PL_initialise!` with a -x file, against swipl
# `PL_initialise!` and `-x state` (pl-init.c:1530-1531, :1571-1572, openResourceDB :1351-1392): a file that does not open is a fatal
# error. Expected message: test_s13divinit_swipl.out, from swipl 11.1.0 (test_s13divinit_swipl.pl). NOT YET RUN when written.
# TERM TYPES PER CHUNK: REFERENCE — the start of a database; every type in CI and at milestones
using Test
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const LK = LogicKernel
const _DIVINIT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Start a database with `args` behind the halt seam: the answer, the statuses the seam saw, and what went to `user_error`."
function _divinit_start(args::Vector{String})
    gd = LK.PL_global_data{_DIVINIT}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_DIVINIT}(gd)
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    ok = LK.PL_initialise!(
        gd, ld, vcat(String["swipl", "-f", "none", "-F", "none"], args, ["-g", "true"])
    )
    s = LK.Serror(ld)
    s === nothing || LK.Sflush(s)
    return ok, copy(gd.halt_exited), String(take!(err))
end

@testset "-x with a file that does not open ends the start" begin
    want = readline(joinpath(@__DIR__, "test_s13divinit_swipl.out"))
    ok, halts, err = _divinit_start(["-x", "/nonexistent_s13divinit"])
    @test !ok
    @test halts == [134]                                  # abort()
    @test occursin(want, err)
end

# KNOWN DIFFERENCE: the state is not loaded. swipl 11.1.0 ends this start with the fatal error
# `Resource database "..." does not contain "$prolog/state.qlf"`; here the file opens, is closed, and the start goes on.
@testset "-x with an archive that opens: the start goes on" begin
    mktempdir() do dir
        zip = joinpath(dir, "empty.zip")
        write(zip, UInt8[0x50, 0x4b, 0x05, 0x06, zeros(UInt8, 18)...])   # an archive with no entry
        ok, halts, err = _divinit_start(["-x", zip])
        @test ok
        @test isempty(halts)
        @test !occursin("Could not open resource database", err)
    end
end
