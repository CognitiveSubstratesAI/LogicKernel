# ORIGINAL: white-box rows of S13GL1: nonblockio.c `set_close_on_exec`, `allocSocket` and `nbio_wait`
# test/library/test_s13gl1_wb.jl
# NOT RUN when written (edit-only, S13GL1): gate decides.

using Test, LogicKernel
const LKG = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the exception the dispatch hook leaves is a term
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a dispatch hook is a C function `int (*)(IOSTREAM *)`: it notes the stream and leaves an exception in `_G1_LD`
const _G1_LD = Ref{Any}(nothing)
const _G1_SEEN = Any[]
function _g1_hook(s::LKG.IOSTREAM)::Cint
    push!(_G1_SEEN, s)
    ld = _G1_LD[]
    t = LKG.PL_new_term_ref(ld)
    LKG.PL_put_atom(ld, t, lk_sym(_G1, :stop))
    LKG.PL_raise_exception(ld, t)
    return Cint(0)
end

@testset "S13GL1 a socket record's descriptor is closed on exec" begin
    fdflags(fd) = @ccall fcntl(fd::Cint, 1::Cint)::Cint          # F_GETFD
    fd = @ccall socket(2::Cint, 1::Cint, 0::Cint)::Cint          # AF_INET, SOCK_STREAM without SOCK_CLOEXEC
    @test fd >= 0
    @test fdflags(fd) & 1 == 0
    s = LKG.allocSocket(fd, Cint(2))
    try
        @test fdflags(fd) & 1 == 1                               # FD_CLOEXEC
        gd = LKG.PL_global_data{_G1}()
        ld = LKG.PL_local_data{_G1}(gd)
        _G1_LD[] = ld
        @test LKG.nbio_wait(ld, s) == 0
        # nonblockio.c `wait_socket` with a dispatch hook: the hook gets the socket's input stream until that has input (a
        # string stream has no descriptor, so never), and the exception it leaves ends the wait. It is not called for a
        # socket without PLSOCK_DISPATCH and for one without an input stream.
        LKG.PL_dispatch_hook(gd, @cfunction(_g1_hook, Cint, (Ref{LKG.IOSTREAM},)))
        @test LKG.nbio_wait(ld, s) == 0 && isempty(_G1_SEEN)
        s.input = LKG.Sopen_string(UInt8[0x61], 1, "r")
        LKG.nbio_setopt_dispatch(s, false)
        @test LKG.nbio_wait(ld, s) == 0 && isempty(_G1_SEEN)
        LKG.nbio_setopt_dispatch(s, true)
        @test LKG.nbio_wait(ld, s) == -1
        @test length(_G1_SEEN) == 1 && _G1_SEEN[1] === s.input
        @test LKG.PL_exception(ld, 0) != 0
        LKG.PL_clear_exception(ld)
        s.input = nothing
        closed = LKG.allocSocket(Cint(-1), Cint(2))
        @test LKG.nbio_wait(ld, closed) == -1
        LKG.freeSocket(closed)
    finally
        LKG.closeSocket(s)
        LKG.freeSocket(s)
    end
    @test LKG.set_close_on_exec(Cint(-1)) === nothing            # fcntl refuses: left alone
end
