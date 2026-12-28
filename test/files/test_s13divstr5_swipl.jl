# ORIGINAL: a differential of the last part of pl-file.c and white-box sets of pl-stream.c's errno — test/files/test_s13divstr5_swipl.jl —
# (os/pl-file.c PL_get_stream_handle, set_stream_position, seek, current_io, $set_source_location, copy_stream_data; os/pl-stream.c) with
# swipl. The rows are test_s13divstr5_swipl.pl, run by its all/1 in a fresh directory; the .out holds swipl 11.1.0's lines (af9e2e7e).
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _D5_PL = joinpath(@__DIR__, "test_s13divstr5_swipl.pl")
const _D5_OUT = joinpath(@__DIR__, "test_s13divstr5_swipl.out")

# the text of the atom that `name/1` of the program answers, run in a fresh directory
function _d5_call(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, name::Symbol
)::String where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, name)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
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
    end
end

@testset "S13DIVSTR5: pairs, positions, seeks, source_location/2, copy_stream_data/2,3" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, _D5_PL)
    @test st === :ok
    want = split(chomp(read(_D5_OUT, String)), '\n')
    got = split(chomp(_d5_call(gd, ld, :all)), '\n')
    @test length(want) == 18
    @test length(got) == length(want)
    for (g, w) in zip(got, want)
        @test g == w
    end

    # pl-file.c:5637: a failed seek returns without releaseStream(). No goal of one thread can see it: the lock count is read here
    @test _d5_call(gd, ld, :kept) == "yes"
    s = LK.get_stream_handle(
        ld, lk_sym(_TL, :s13divstr5_kept), LK.SH_ALIAS | LK.SH_UNLOCKED
    )
    @test s !== nothing && s.locks == 1
    @test LK.Sunlock(s) == 0 && LK.Sclose(s, ld) == 0
end

# the answer of `f` and the errno it leaves
function _d5_errno(f::F)::Tuple{Any, Int} where {F}
    Base.Libc.errno(0)
    r = f()
    return (r, Int(Base.Libc.errno()))
end
_d5_mem(mode::String, text::String="abc") = LK.Sopenmem(
    Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(text)), Ref(ncodeunits(text)), mode
)

# (swipl has no predicate that shows these: the numbers are pl-stream.c's own assignments to errno)
@testset "S13DIVSTR5: errno of the stream functions" begin
    closed = _d5_mem("r")
    @test LK.Sclose(closed) == 0
    @test _d5_errno(() -> LK.Sset_timeout(closed, 1)) == (-1, LK.EINVAL)
    @test _d5_errno(() -> LK.Ssetttysize(closed, Int16(80), Int16(25))) == (-1, LK.EINVAL)
    @test _d5_errno(() -> LK.Sgetttysize(closed)) == ((-1, 0, 0), LK.EINVAL)
    @test _d5_errno(() -> LK.Sfileno(closed)) == (-1, LK.EINVAL)
    @test _d5_errno(() -> LK.Sset_filter(closed, nothing)) == (-1, LK.EINVAL)
    @test _d5_errno(() -> LK.Sset_filter(_d5_mem("r"), closed)) == (-1, LK.EINVAL)
    @test _d5_errno(() -> LK.Sclose(closed)) == (-1, LK.EINVAL)
    @test closed.io_errno == LK.EINVAL                      # s->io_errno = errno = EINVAL

    unbuffered = _d5_mem("r")
    unbuffered.flags |= LK.SIO_NBUF
    @test _d5_errno(() -> LK.Sfeof(unbuffered)) == (-1, LK.EINVAL)
    @test _d5_errno(() -> LK.ScheckBOM(unbuffered)) == (-1, LK.EINVAL)
    @test _d5_errno(() -> LK.Speekcode(unbuffered)) == (-1, LK.EINVAL)

    @test _d5_errno(() -> _d5_mem("x")) == (nothing, LK.EINVAL)
    @test _d5_errno(() -> LK.Sopen_string(UInt8[0x61], 1, "x")) == (nothing, LK.EINVAL)
    mf = _d5_mem("r").handle::LK.memfile
    @test _d5_errno(() -> LK.Sseek_memfile64(mf, Int64(4), LK.SIO_SEEK_SET)) ==
        (-1, LK.EINVAL)
    @test _d5_errno(() -> LK.Sseek_memfile64(mf, Int64(0), 7)) == (-1, LK.EINVAL)
    @test LK.Sfdopen(9999, "r") == (nothing, LK.EBADF)      # fcntl(fd, F_GETFL) == -1
end

@testset "S13DIVSTR5: a full string stream is ENOSPC" begin
    s = LK.Sopen_string(zeros(UInt8, 2), 2, "w")
    @test s.lastc == 0                                      # memset(s, 0, sizeof(IOSTREAM))
    @test LK.Sputc(Int('a'), s) == Int('a') && LK.Sputc(Int('b'), s) == Int('b')
    Base.Libc.errno(0)
    @test LK.Sputc(Int('c'), s) == -1
    @test s.io_errno == Base.Libc.ENOSPC && LK.Sferror(s) == 1
    @test _d5_errno(() -> LK.Sclose_string(s)) == (-1, Int(Base.Libc.ENOSPC))
end

@testset "S13DIVSTR5: a stream another task holds is EDEADLK for a close that only tries" begin
    s = LK.Snew(LK.Sjulia_io(IOBuffer(), true), LK.SIO_INPUT | LK.SIO_FBUF, LK.Siofunctions)
    held, free = Channel{Bool}(1), Channel{Bool}(1)
    t = Threads.@spawn begin
        LK.Slock(s)
        put!(held, true)
        take!(free)
        LK.Sunlock(s)
    end
    take!(held)
    @test _d5_errno(() -> LK.Sgcclose(s, LK.SIO_CLOSE_TRYLOCK)) ==
        (-1, Int(Base.Libc.EDEADLK))
    @test s.magic == LK.SIO_MAGIC
    put!(free, true)
    @test fetch(t) == 0
    @test LK.Sgcclose(s, LK.SIO_CLOSE_TRYLOCK) == 0
end

@testset "S13DIVSTR5: the reference count is atomic" begin
    s = _d5_mem("r")
    ts = [
        Threads.@spawn(
            for _ in 1:20_000
                LK.Sacquire(s)
                LK.Srelease(s)
            end
        ) for _ in 1:4
    ]
    foreach(wait, ts)
    @test s.references[] == 0
    @test LK.Sreference(s) == 1 && LK.Sunreference(s) == 0  # the count after the step
end

@testset "S13DIVSTR5: a closed terminal reads as its end and takes every byte" begin
    path, io = mktemp()
    close(io)
    h = LK.Sjulia_io(io, true)
    @test _d5_errno(() -> LK.Sread_julia_io(h, zeros(UInt8, 4), 1, 4)) == (-1, LK.EBADF)
    @test _d5_errno(() -> LK.Sread_tty(h, zeros(UInt8, 4), 1, 4)) == (0, 0)
    @test _d5_errno(() -> LK.Swrite_julia_io(h, UInt8[1, 2, 3], 1, 3)) == (-1, LK.EBADF)
    @test _d5_errno(() -> LK.Swrite_tty(h, UInt8[1, 2, 3], 1, 3)) == (3, 0)
    rm(path; force=true)
    if ispath("/dev/ptmx")                                  # the function sets: a Base.TTY takes the terminal's
        fd = ccall(:open, Cint, (Cstring, Cint, Cuint...), "/dev/ptmx", 2, 0)    # O_RDWR
        @test fd >= 0
        tty = Base.TTY(RawFD(fd))
        close(tty)
        s = LK.Snew(LK.Sjulia_io(tty, false), LK.SIO_OUTPUT | LK.SIO_LBUF, LK.Siofunctions)
        @test LK.S_write(s, UInt8[1, 2, 3], 1, 3) == 3
        @test LK.S_read(s, zeros(UInt8, 4), 1, 4) == 0
    end
end

"A filter whose control function knows the descriptor `fd`."
struct _D5Fd <: LK.AbstractSfilter
    fd::Int
end
LK.Sfilter_control(h::_D5Fd, op::Int, arg)::Int =
    op == LK.SIO_GETFILENO ? (arg[]=h.fd; 0) : LK.SCONTROL_NONE

@testset "S13DIVSTR5: Snew marks the descriptor of a filter stream close-on-exec" begin
    fd = Int(ccall(:open, Cint, (Cstring, Cint, Cuint...), "/dev/null", 0, 0))
    getfd() = LK._c_fcntl(fd, Cint(1), 0)                   # F_GETFD
    @test fd >= 0 && getfd() == 0
    s = LK.Snew(_D5Fd(fd), LK.SIO_INPUT | LK.SIO_FBUF, LK.Sfilterfunctions)
    @test LK.Sfileno(s) == fd && getfd() == 1               # FD_CLOEXEC
    @test (s.flags & LK.SIO_ISATTY) == 0
    ccall(:close, Cint, (Cint,), fd)
end
