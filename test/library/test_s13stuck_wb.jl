# ORIGINAL: white-box rows of the waits of packages/clib that hold no Julia thread and end for a signal (S13STUCK) — no swipl-devel
# counterpart. Upstream a blocked accept(2), recv(2), read(2) or waitpid(2) holds its own pthread only, and `alertThread`'s signal ends it
# with EINTR; the expected values are read off nonblockio.c and process.c. The upstream test of the same is packages/clib/test_af_unix.pl
# (test_s13plt_clib.jl): its server waits in accept/3 until thread_signal/2.
# NOT RUN: written edit-only
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SKT = lk_term_type(Union{Int64, Float64, String, BigInt})

"A pair of connected stream sockets as two records."
function _sk_pair(ld)
    fds = zeros(Cint, 2)
    @assert ccall(
        :socketpair, Cint, (Cint, Cint, Cint, Ptr{Cint}), LK.AF_UNIX, LK.SOCK_STREAM, 0, fds
    ) == 0
    return (LK.allocSocket(fds[1], LK.AF_UNIX, ld), LK.allocSocket(fds[2], LK.AF_UNIX, ld))
end

if Sys.islinux()
    @testset "S13STUCK: more waiting tasks than Julia threads, and the one they wait for runs" begin
        gd = LK.PL_global_data{_SKT}()
        ld = LK.PL_local_data{_SKT}(gd)
        pairs = [_sk_pair(ld) for _ in 1:(Threads.nthreads() + 2)]
        readers = map(pairs) do (a, _)
            Threads.@spawn begin
                buf = zeros(UInt8, 4)
                (LK.nbio_read(ld, a, buf, 0, 4), buf[1])
            end
        end
        sleep(0.2)
        @test !any(istaskdone, readers)
        # (a task of the same threads: with the readers inside recv(2) it would never start)
        writer = Threads.@spawn [
            LK.nbio_write(ld, b, UInt8[i], 0, 1) for (i, (_, b)) in enumerate(pairs)
        ]
        @test timedwait(() -> istaskdone(writer) && all(istaskdone, readers), 30.0) === :ok
        if istaskdone(writer) && all(istaskdone, readers)
            @test all(==(1), fetch(writer))
            @test fetch.(readers) == [(1, UInt8(i)) for i in eachindex(pairs)]
        end
        # the end of the file, and a closed record is no wait
        LK.closeSocket(pairs[1][2], ld)
        @test LK.nbio_read(ld, pairs[1][1], zeros(UInt8, 4), 0, 4) == 0
        for (a, b) in pairs, s in (a, b)
            LK.is_nbio_socket(s) && LK.closeSocket(s, ld)
        end
        @test LK.nbio_ready(ld, pairs[1][1], LK._POLLIN)
    end

    @testset "S13STUCK: a pending signal ends the wait with EINTR; data comes before it" begin
        gd = LK.PL_global_data{_SKT}()
        ld = LK.PL_local_data{_SKT}(gd)
        a, b = _sk_pair(ld)
        sig = LK.SIGMASK_MASK(10)
        @atomic ld.gc.sig_pending |= sig
        Libc.errno(0)
        @test !LK.nbio_ready(ld, a, LK._POLLIN)
        @test Libc.errno() == Libc.EINTR
        @test LK.nbio_ready(ld, a, LK._POLLOUT)             # there is room: no wait, no EINTR
        ld.critical = 1                                     # startCritical(): the signal waits
        @async (sleep(0.1); LK.nbio_write(ld, b, UInt8[7], 0, 1))
        @test LK.nbio_ready(ld, a, LK._POLLIN)
        ld.critical = 0
        @test LK.nbio_ready(ld, a, LK._POLLIN)
        @atomic ld.gc.sig_pending &= ~sig
        LK.closeSocket(a, ld)
        LK.closeSocket(b, ld)
    end

    @testset "S13STUCK: a write larger than the socket's buffer arrives whole" begin
        gd = LK.PL_global_data{_SKT}()
        ld = LK.PL_local_data{_SKT}(gd)
        a, b = _sk_pair(ld)
        data = UInt8[i % 251 for i in 1:2_000_000]
        writer = Threads.@spawn LK.nbio_write(ld, b, data, 0, length(data))
        got, buf = UInt8[], zeros(UInt8, 65536)
        while length(got) < length(data)
            n = LK.nbio_read(ld, a, buf, 0, length(buf))
            n > 0 || break
            append!(got, view(buf, 1:n))
        end
        @test got == data
        @test fetch(writer) == length(data)
        LK.closeSocket(a, ld)
        LK.closeSocket(b, ld)
    end

    @testset "S13STUCK: waitpid asks until the child ends, and a signal ends the wait" begin
        gd = LK.PL_global_data{_SKT}()
        ld = LK.PL_local_data{_SKT}(gd)
        sig = LK.SIGMASK_MASK(10)
        # posix_spawn: a child that Julia's own process table does not wait for
        function child(script)
            pid = Ref{Cint}(0)
            argv = ["sh", "-c", script]
            rc = GC.@preserve argv ccall(
                :posix_spawn, Cint,
                (Ref{Cint}, Cstring, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Ptr{UInt8}}, Ptr{Cvoid}),
                pid, "/bin/sh", C_NULL, C_NULL, [pointer.(argv); Ptr{UInt8}(C_NULL)], C_NULL
            )
            @assert rc == 0
            return pid[]
        end
        pid = child("exit 3")
        @test LK._waitpid(pid, Cint(0), ld) == (Int(pid), 3 << 8, 0)
        @test LK._waitpid(pid, Cint(0), ld)[[1, 3]] == (-1, Int(Libc.ECHILD))
        pid = child("exec sleep 30")
        @test LK._waitpid(pid, LK._PROC_WNOHANG, ld) == (0, 0, 0)
        @atomic ld.gc.sig_pending |= sig
        @test LK._waitpid(pid, Cint(0), ld) == (-1, 0, Int(Libc.EINTR))
        @atomic ld.gc.sig_pending &= ~sig
        @test ccall(:kill, Cint, (Cint, Cint), pid, 9) == 0
        @test LK._waitpid(pid, Cint(0), ld) == (Int(pid), 9, 0)
    end
end
