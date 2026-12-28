# ORIGINAL: a differential of the errno of failed stream calls (os/pl-stream.c S__seterror, os/pl-file.c reportStreamError) with swipl
# test/files/test_s13divstr_errno_swipl.jl — the rows are test_s13divstr_errno_swipl.pl, run by its all/1 in a fresh directory; the
# .out holds swipl 11.1.0's lines (af9e2e7e). Below them: the errno the Julia IO functions leave (pl-stream.c Sread_file,
# Swrite_file, Sclose_file, Sopen_file at 18168e629eab), expected values read off the C and errno(3).
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DIVSTR_PL = joinpath(@__DIR__, "test_s13divstr_errno_swipl.pl")
const _DIVSTR_OUT = joinpath(@__DIR__, "test_s13divstr_errno_swipl.out")

# the text of the atom that all/1 of the program `path` answers, run in a fresh directory
function _divstr_all(path::String)::String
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
    end
end

if ispath("/dev/full")
    @testset "S13DIVSTR: the errno's text in the errors of failed reads, writes and closes" begin
        want = split(chomp(read(_DIVSTR_OUT, String)), '\n')
        got = split(chomp(_divstr_all(_DIVSTR_PL)), '\n')
        @test length(want) > 30
        @test length(got) == length(want)
        for (g, w) in zip(got, want)
            @test g == w
        end
    end
end

@testset "S13DIVSTR: S__io_errno, the errno of a Julia IO's exception" begin
    @test LK.S__io_errno(SystemError("flush", 28)) == Base.Libc.ENOSPC
    @test LK.S__io_errno(Base.IOError("write", -Int(Base.Libc.EPIPE))) == Base.Libc.EPIPE
    @test LK.S__io_errno(Base.IOError("stream is closed or unusable", 0)) == LK.EBADF
    @test LK.S__io_errno(Base.IOError("end of file", -4095)) == LK.EBADF      # UV_EOF is no errno
    @test LK.S__io_errno(ArgumentError("closed")) == LK.EBADF
    @test LK.S__io_errno(EOFError()) == LK.EBADF
end

@testset "S13DIVSTR: a file is read and written by its descriptor" begin
    mktempdir() do d
        path = joinpath(d, "f")
        io = open(path, "w+")
        h = LK.Sjulia_io(io, true)
        @test LK.Swrite_julia_io(h, UInt8[0x78, 0x61, 0x62, 0x63], 2, 3) == 3
        @test read(path, String) == "abc"                       # write(2): nothing waits for a flush
        write(io, "de")                                         # what Julia code wrote goes first
        @test LK.Swrite_julia_io(h, UInt8[0x66], 1, 1) == 1
        @test read(path, String) == "abcdef"
        @test LK.Sseek_julia_io(h, Int64(0), LK.SIO_SEEK_SET) == (0, 0)
        buf = zeros(UInt8, 8)
        @test LK.Sread_julia_io(h, buf, 2, 4) == 4
        @test buf[1:6] == [0x00; codeunits("abcd"); 0x00]
        @test LK.Sread_julia_io(h, buf, 1, 8) == 2
        @test LK.Sread_julia_io(h, buf, 1, 8) == 0              # the end of the file
        @test LK.Sread_julia_io(h, buf, 1, 0) == 0
        @test_throws BoundsError LK.Sread_julia_io(h, buf, 2, 8)
        @test LK.Sclose_julia_io(h) == 0
        for call in (LK.Sread_julia_io, LK.Swrite_julia_io, LK.Sread_pipe, LK.Swrite_pipe)
            Base.Libc.errno(0)
            @test call(h, buf, 1, 1) == -1 && Base.Libc.errno() == LK.EBADF
        end
        # bytes Julia had read ahead come first, and a relative seek counts from what was taken
        io = open(path, "r")
        @test read(io, Char) == 'a'
        h = LK.Sjulia_io(io, true)
        @test LK.Sread_julia_io(h, buf, 1, 2) == 2 && buf[1:2] == codeunits("bc")
        @test LK.Sseek_julia_io(h, Int64(1), LK.SIO_SEEK_CUR) == (4, 0)
        @test LK.Sread_julia_io(h, buf, 1, 8) == 2 && buf[1:2] == codeunits("ef")
        @test LK.Sclose_julia_io(h) == 0
        # a file opened for reading only refuses a write, a directory a read
        s, errno = LK.Sopen_file(path, "r")
        @test errno == 0
        @test LK.S_write(s, buf, 1, 1) == -1 && Base.Libc.errno() == LK.EBADF
        @test LK.S__seterror(s) == 0 && s.io_errno == LK.EBADF
        LK.Sclose(s)
        s, errno = LK.Sopen_file(d, "r")
        @test errno == 0
        @test LK.Sgetcode(s) == -1 && s.io_errno == Base.Libc.EISDIR
        LK.Sclose(s)
        @test LK.Sopen_file(d, "w") == (nothing, Base.Libc.EISDIR)
    end
end
