# ORIGINAL: a differential of signals in a stream call that waits (os/pl-stream.c S__wait, S__fillbuf, S__flushbuf, Sread_file: EINTR) with swipl
# test/files/test_s13divstr_signal_swipl.jl — the rows are test_s13divstr_signal_swipl.pl, run by its all/1 in a fresh directory; the
# .out holds swipl 11.1.0's lines (af9e2e7e). Not a row: sig_atomic(get_char(S, _)) signalled with throw(stop) is `ex(stop)-late` in
# swipl; here sig_atomic/1 does not yet keep signals out (src/pl-pro.jl). The critical region itself is tested below, with the waits,
# whose expected values are read off the C (poll(2) and read(2) that fail with EINTR).
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SIG_PL = joinpath(@__DIR__, "test_s13divstr_signal_swipl.pl")
const _SIG_OUT = joinpath(@__DIR__, "test_s13divstr_signal_swipl.out")

# the text of the atom that all/1 of the program `path` answers, run in a fresh directory
function _sig_all(path::String)::String
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    st === :ok || return "not loaded"
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_TL, :all)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = mktempdir(d -> cd(() -> LK.PL_next_solution(gd, ld, qid), d))
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return "no answer: $rc"
        return sym_text(only(lk_answers(ld, (a:a)...)))
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        # what the halt does: the names begin again in the next database of this process (`mkfifo` refuses one that is there)
        LK.RemoveTemporaryFiles(gd)
    end
end

if Sys.isunix()
    @testset "S13DIVSTR3: a signal ends a stream call that waits" begin
        want = split(chomp(read(_SIG_OUT, String)), '\n')
        got = split(chomp(_sig_all(_SIG_PL)), '\n')
        @test length(want) == 14
        @test length(got) == length(want)
        for (g, w) in zip(got, want)
            @test g == w
        end
    end
end

@testset "S13DIVSTR3: the waits, with a signal pending and without" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    p = Pipe()
    Base.link_pipe!(p; reader_supports_async=true, writer_supports_async=true)
    h = LK.Sjulia_io(p.out, false)
    s = LK.IOSTREAM()
    @test LK.S__engine(s) === ld                            # no engine registered it: the main thread's own
    @test fetch(Threads.@spawn LK.S__engine(s)) === nothing # a task attached to nothing
    s.ld = ld
    @test LK.S__engine(s) === ld
    fd = Cint(LK.S__julia_fd(h))
    ask(timeout) = LK.S__poll(ld, h, fd, LK._POLLIN, timeout)
    @test ask(30) == 0                                      # the time is over
    sig = LK.SIGMASK_MASK(10)
    @atomic ld.gc.sig_pending |= sig
    @test ask(-1) == LK.S_SIGNALLED
    @test ask(0) == 0                                       # nothing waited, so nothing was interrupted
    @test LK.S__poll(nothing, h, fd, LK._POLLIN, 30) == 0   # no engine, no signals
    Base.Libc.errno(0)
    rc = LK.S__await_uv(p.out, s)
    @test (rc, Base.Libc.errno()) == (-1, Base.Libc.EINTR)
    ld.critical = 1                                         # startCritical(): the wait goes on
    @test ask(30) == 0
    @async (sleep(0.1); write(p.in, "x"))
    @test LK.S__await_uv(p.out, s) == 0
    @test bytesavailable(p.out) == 1
    ld.critical = 0
    @test ask(-1) == 1                                      # data comes before the signal
    @test LK.S__await_uv(p.out, s) == 0
    @atomic ld.gc.sig_pending &= ~sig
    @test read(p.out, Char) == 'x'
    close(p.in)
    @test LK.S__await_uv(p.out, s) == 0                     # the end of the pipe
    @test eof(p.out)
end

@testset "S13DIVSTR3: the exception of an interrupted call goes to the stream" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    s = LK.Sopen_string(Vector{UInt8}("x"), 1, "r")
    s.ld = ld
    Base.Libc.errno(Base.Libc.EINTR)
    rc = LK.S__interrupted(s)
    @test (rc, Base.Libc.errno()) == (0, 0)                 # nothing pending: the call is made again
    ball = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, ball + 1, lk_sym(_TL, :stop))
    LK.PL_raise_exception(ld, ball)
    @atomic ld.gc.sig_pending |= LK.SIGMASK_MASK(10)
    # pl-setup.c `handleSignals` (11.1.0): signals are not handled while an exception is pending; it stays the engine's
    rc = LK.S__interrupted(s)
    @test (rc, Base.Libc.errno()) == (0, 0)
    @test s.exception === nothing && LK.PL_exception(ld, 0) != 0
    @test (@atomic ld.gc.sig_pending) == LK.SIGMASK_MASK(10)
    @atomic ld.gc.sig_pending = UInt64(0)
    LK.PL_clear_exception(ld)
    # a handler that raises one: SIG_PLABORT's, `unwind(abort)`
    LK.PL_raise(ld, LK.SIG_PLABORT)
    rc = LK.S__interrupted(s)
    @test (rc, Base.Libc.errno()) == (-1, LK.EPLEXCEPTION)
    @test s.exception !== nothing && (s.flags & LK.SIO_FERR) != 0
    @test LK.PL_exception(ld, 0) == 0                       # reportStreamError raises it again
    @atomic ld.gc.sig_pending = UInt64(0)
    @test !LK.reportStreamError(ld, s)
    @test LK.PL_exception(ld, 0) != 0
    @test s.exception === nothing && (s.flags & LK.SIO_FERR) == 0
    LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "S13DIVSTR3: which descriptors may wait" begin
    mktempdir() do d
        io = open(joinpath(d, "f"), "w+")
        h = LK.Sjulia_io(io, true)
        @test h.may_block == -1
        @test !LK.S__may_block(h) && h.may_block == 0
        close(io)
    end
    p = Pipe()
    Base.link_pipe!(p; reader_supports_async=true, writer_supports_async=true)
    h = LK.Sjulia_io(p.in, false)
    @test LK.S__may_block(h) && h.may_block == 1
    close(p)
end

if Sys.islinux()
    @testset "S13DIVSTR3: a descriptor that does not wait is EWOULDBLOCK" begin
        mktempdir() do d
            path = joinpath(d, "fifo")
            @test ccall(:mkfifo, Cint, (Cstring, Cuint), path, 0o600) == 0
            flags = Base.Filesystem.JL_O_RDWR | Base.Filesystem.JL_O_NONBLOCK
            fd = ccall(:open, Cint, (Cstring, Cint), path, flags)
            s, errno = LK.Sfdopen(Int(fd), "r")
            @test errno == 0
            @test LK.Sgetcode(s) == -1
            @test s.io_errno == Base.Libc.EAGAIN
            @test s.bufp == s.limitp == s.buffer
            LK.Sclose(s)
        end
    end

    # an open for reading that answers `current_output`, a pipe: swipl does not wait (poll(2) would never report input)
    @testset "S13CIFIX24: a descriptor open for writing only is not waited for: EBADF" begin
        gd = LK.PL_global_data{_TL}()
        ld = LK.PL_local_data{_TL}(gd)
        fds = zeros(Cint, 2)
        @test ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0
        r, _ = LK.Sfdopen(Int(fds[1]), "r")
        w, _ = LK.Sfdopen(Int(fds[2]), "r")
        r.ld = w.ld = ld
        await(s, fd) = LK.S__await_fd(LK.S__julia_io(s), fd, LK._POLLIN, s)
        @atomic ld.gc.sig_pending |= LK.SIGMASK_MASK(10)    # a wait ends with EINTR here, not never
        rc = await(r, fds[1])
        @test (rc, Base.Libc.errno()) == (-1, Base.Libc.EINTR)     # the control: the empty pipe's other end does wait
        @test await(w, fds[2]) == 0
        @atomic ld.gc.sig_pending = UInt64(0)
        @test !LK.S__other_way(fds[1], LK._POLLIN) && LK.S__other_way(fds[1], LK._POLLOUT)
        @test LK.S__other_way(fds[2], LK._POLLIN) && !LK.S__other_way(fds[2], LK._POLLOUT)
        @test LK.Sgetcode(w) == -1
        @test w.io_errno == Base.Libc.EBADF
        LK.Sclose(w)
        LK.Sclose(r)
    end
end
