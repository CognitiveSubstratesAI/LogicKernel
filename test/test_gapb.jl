# ORIGINAL: the unit test of GAPB (src/os/pl-stream.jl): S__wait of pl-stream.c. swipl has no Prolog-visible entry to it (a stream's timeout is set by
# set_stream/2 on a socket, and the stream layer here has no timeout and no descriptor), so there is no live differential: the expected values are
# the C text's own (read at the pin 18168e62, src/os/pl-stream.c:460-515 S__wait, SWI-Stream.h:155 EPLEXCEPTION), the descriptors are real pipes
# of the operating system and the C library's `poll` is stood in for by a function of the test where an interrupted call or a refusal must be
# produced. The two other names of the step (static_assert, track_atom) are recorded in the header of src/pl-atom.jl, with their upstream lines: nothing there to run.
# NOT RUN when written (edit-only lane).
# test/test_gapb.jl — S__wait, S__poll.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "term_under_test.jl"))
const _GB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_gbnew() = (gd=LK.PL_global_data{_GB}(); (gd, LK.PL_local_data{_GB}(gd)))

"A stream that is open and has `flags` and nothing else."
function _gbstream(flags::UInt32)
    s = LK.IOSTREAM()
    s.magic = LK.SIO_MAGIC
    s.flags = flags
    return s
end

"A pipe of the operating system: `(read end, write end)`."
function _gbpipe()
    fds = zeros(Cint, 2)
    @assert ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0
    return (Int(fds[1]), Int(fds[2]))
end

_gbclose(fd::Int) = ccall(:close, Cint, (Cint,), fd)
_gbwrite(fd::Int) = ccall(:write, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), fd, UInt8[0x61], 1)

"A stand-in for `S__poll` that answers the pairs of `answers` in order (the last one again), and records `(fd, events, timeout)` of every call."
function _gbpoll(answers::Vector{Tuple{Int, Int}}, calls::Vector{Tuple{Int, Int, Int}})
    return function (fd::Int, events::Int, timeout::Int)
        push!(calls, (fd, events, timeout))
        return answers[min(length(calls), length(answers))]
    end
end

# tests of pl-stream.c S__wait
@testset "S__wait" begin
    gd, ld = _gbnew()
    tmo = LK.SIO_TIMEOUT | LK.SIO_FERR
    # a stream with no descriptor: errno EPERM, "not a socket", the error flag and no timeout flag; poll is not asked
    for fl in (LK.SIO_INPUT, LK.SIO_OUTPUT)
        s = _gbstream(fl)
        calls = Tuple{Int, Int, Int}[]
        @test LK.S__wait(ld, s, LK.INVALID_SOCKET, 50, _gbpoll([(1, 0)], calls)) == -1
        @test s.flags == (fl | LK.SIO_FERR)
        @test s.message == "not a socket"
        @test s.io_errno == LK.EPERM
        @test isempty(calls)
    end
    @test LK.INVALID_SOCKET == -1
    # descriptor 0 is a descriptor
    s = _gbstream(LK.SIO_INPUT)
    calls = Tuple{Int, Int, Int}[]
    @test LK.S__wait(ld, s, 0, 50, _gbpoll([(1, 0)], calls)) == 0
    @test calls == [(0, LK.POLLIN, 50)]
    # and only -1 is INVALID_SOCKET: another negative number is handed to poll, as upstream does
    s = _gbstream(LK.SIO_INPUT)
    calls = Tuple{Int, Int, Int}[]
    @test LK.S__wait(ld, s, -2, 50, _gbpoll([(0, 0)], calls)) == -1
    @test calls == [(-2, LK.POLLIN, 50)] && s.flags == (LK.SIO_INPUT | tmo)
    # the event is the stream's direction, and the time is the stream's timeout
    s = _gbstream(LK.SIO_INPUT)
    calls = Tuple{Int, Int, Int}[]
    @test LK.S__wait(ld, s, 7, 1234, _gbpoll([(1, 0)], calls)) == 0
    @test calls == [(7, LK.POLLIN, 1234)]
    @test s.flags == LK.SIO_INPUT                           # nothing set on success
    s = _gbstream(LK.SIO_OUTPUT)
    calls = Tuple{Int, Int, Int}[]
    @test LK.S__wait(ld, s, 7, 1234, _gbpoll([(1, 0)], calls)) == 0
    @test calls == [(7, LK.POLLOUT, 1234)]
    # a timeout: poll answers 0, the stream gets SIO_TIMEOUT|SIO_FERR and no message
    s = _gbstream(LK.SIO_INPUT)
    calls = Tuple{Int, Int, Int}[]
    @test LK.S__wait(ld, s, 7, 10, _gbpoll([(0, 0)], calls)) == -1
    @test s.flags == (LK.SIO_INPUT | tmo)
    @test s.message === nothing
    @test length(calls) == 1
    # an interrupted call is asked again (no signal pending): once, twice, and then ready or timed out
    s = _gbstream(LK.SIO_INPUT)
    calls = Tuple{Int, Int, Int}[]
    eintr = (-1, Base.Libc.EINTR)
    @test LK.S__wait(ld, s, 7, 10, _gbpoll([eintr, (1, 0)], calls)) == 0
    @test length(calls) == 2 && s.flags == LK.SIO_INPUT
    s = _gbstream(LK.SIO_INPUT)
    calls = Tuple{Int, Int, Int}[]
    @test LK.S__wait(ld, s, 7, 10, _gbpoll([eintr, eintr, (0, 0)], calls)) == -1
    @test length(calls) == 3 && s.flags == (LK.SIO_INPUT | tmo)
    # any other failure of poll ends the loop and counts as "ok, data available": the read that follows reports it
    s = _gbstream(LK.SIO_INPUT)
    calls = Tuple{Int, Int, Int}[]
    @test LK.S__wait(ld, s, 7, 10, _gbpoll([(-1, Base.Libc.EBADF), (0, 0)], calls)) == 0
    @test length(calls) == 1 && s.flags == LK.SIO_INPUT
    # the default `poll` is the C library's, on real descriptors
    r, w = _gbpipe()
    try
        s = _gbstream(LK.SIO_INPUT)
        @test LK.S__wait(ld, s, r, 20) == -1                # nothing to read: timeout
        @test s.flags == (LK.SIO_INPUT | tmo) && s.message === nothing
        @test _gbwrite(w) == 1
        s = _gbstream(LK.SIO_INPUT)
        @test LK.S__wait(ld, s, r, 1000) == 0               # a byte to read
        @test s.flags == LK.SIO_INPUT
        s = _gbstream(LK.SIO_OUTPUT)
        @test LK.S__wait(ld, s, w, 1000) == 0               # room to write
        @test s.flags == LK.SIO_OUTPUT
        s = _gbstream(LK.SIO_INPUT)
        @test LK.S__wait(ld, s, w, 20) == -1                # the write end has nothing to read: the direction is the stream's
        @test s.flags == (LK.SIO_INPUT | tmo)
    finally
        _gbclose(r)
        _gbclose(w)
    end
    @test LK.EPLEXCEPTION == 1001
end

# tests of pl-stream.c S__wait (the C library's poll, as the one call it makes)
@testset "S__poll" begin
    r, w = _gbpipe()
    try
        @test LK.POLLIN == 1 && LK.POLLOUT == 4
        @test LK.S__poll(r, LK.POLLIN, 0) == (0, 0)         # empty pipe: nothing to read
        @test LK.S__poll(w, LK.POLLIN, 0) == (0, 0)         # the write end is never readable
        @test LK.S__poll(w, LK.POLLOUT, 0) == (1, 0)        # and always writable here
        @test LK.S__poll(r, LK.POLLOUT, 0) == (0, 0)
        @test _gbwrite(w) == 1
        @test LK.S__poll(r, LK.POLLIN, 0) == (1, 0)
        @test LK.S__poll(r, LK.POLLIN, 1000) == (1, 0)
        r2, w2 = _gbpipe()
        try
            t = @elapsed rc = LK.S__poll(r2, LK.POLLIN, 100)    # the time is waited for, not given up at once
            @test rc == (0, 0) && t >= 0.05
        finally
            _gbclose(r2)
            _gbclose(w2)
        end
    finally
        _gbclose(r)
        _gbclose(w)
    end
end
