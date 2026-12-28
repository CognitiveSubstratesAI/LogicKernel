# ORIGINAL: S13PLAT6, white-box rows for the Windows arms whose logic any system can call. Each expected value is worked out from the C
# or the header named beside it; swipl on Linux has no answer for them.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test
const LK = LogicKernel
const _P6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A filter whose control function knows a socket, or none (`typemax(UInt)`)."
struct _P6Socket <: LK.AbstractSfilter
    socket::UInt
end
function LK.Sfilter_control(f::_P6Socket, action::Int, arg)::Int
    action == LK.SIO_GETWINSOCK || return LK.SCONTROL_NONE
    f.socket == typemax(UInt) && return -1
    arg[] = f.socket
    return 0
end

@testset "S__wait_nt (pl-stream.c S__wait, Windows)" begin
    asked = Tuple{UInt, Int16, Int}[]
    wait(answer) = (_, fd, events, timeout) -> (push!(asked, (fd, events, timeout)); answer)
    s = LK.Snew(_P6Socket(UInt(77)), LK.SIO_INPUT | LK.SIO_NOMUTEX, LK.Sfilterfunctions)
    s.timeout = 250
    @test LK.S__wait_nt(wait(1), s) == 0 && LK.Sferror(s) == 0
    @test asked == [(UInt(77), Int16(0x0300), 250)]             # POLLIN of <winsock2.h>
    @test LK.S__wait_nt(wait(-1), s) == 0                       # an error is the read's own to report
    @test LK.Sferror(s) == 0
    @test LK.S__wait_nt(wait(0), s) == -1                       # the time is over
    @test (s.flags & (LK.SIO_TIMEOUT | LK.SIO_FERR)) == LK.SIO_TIMEOUT | LK.SIO_FERR
    empty!(asked)
    o = LK.Snew(_P6Socket(UInt(5)), LK.SIO_OUTPUT | LK.SIO_NOMUTEX, LK.Sfilterfunctions)
    @test LK.S__wait_nt(wait(1), o) == 0 && asked[1][2] == Int16(0x0010)    # POLLOUT
    empty!(asked)
    n = LK.Snew(
        _P6Socket(typemax(UInt)), LK.SIO_INPUT | LK.SIO_NOMUTEX, LK.Sfilterfunctions
    )
    @test LK.S__wait_nt(wait(1), n) == -1 && isempty(asked)     # INVALID_SOCKET: "not a socket"
    @test (n.flags & (LK.SIO_TIMEOUT | LK.SIO_FERR)) == LK.SIO_FERR
end

@testset "_win_lock_file (pl-stream.c Sopen_file, Windows)" begin
    calls = Tuple{UInt32, UInt32, UInt32}[]
    lock_file(answer) = (flags, low, high) -> (push!(calls, (flags, low, high)); answer)
    # LOCKFILE_EXCLUSIVE_LOCK 2, LOCKFILE_FAIL_IMMEDIATELY 1; LockFileEx(h, flags, 0, 0, 0xfffffff, &ov)
    for (wrlock, wait) in ((false, true), (true, true), (false, false), (true, false))
        @test LK._win_lock_file(lock_file(true), wrlock, wait) == 0
    end
    @test first.(calls) == [0, 2, 1, 3]
    @test all(c -> c[2:3] == (0, 0x0fffffff), calls)
    @test LK._win_lock_file(lock_file(false), true, true) == Libc.EACCES
    @test LK._win_lock_file(lock_file(false), true, false) == Libc.EAGAIN
    @test LK.WIN32_OVERLAPPED_SIZE == (Sys.WORD_SIZE == 64 ? 32 : 20)
end

@testset "@crt_ccall and the numbers of wait_for_input/3" begin
    ex = LK._crt_call(:(read(fd::Cint, p::Ptr{Cvoid}, n::Cuint)::Cint))
    @test ex == :("msvcrt"._read(fd::Cint, p::Ptr{Cvoid}, n::Cuint)::Cint)
    @test_throws ArgumentError LK._crt_call(:(read(fd)))
    if !Sys.iswindows()
        @test (LK.WAIT_INVALID_SOCKET, LK.WAIT_POLLIN, LK.WAIT_EVENTS) == (-1, 1, 0x19)
        @test LK.WaitPollFd === LK._PollFd
    end
    @test sizeof(LK.WIN32_WSAPOLLFD) == (Sys.WORD_SIZE == 64 ? 16 : 8)
end
