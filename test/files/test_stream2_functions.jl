# ORIGINAL: white-box rows for the pl-stream.c functions ported by STREAM2 (src/os/pl-stream.jl); upstream tests its streams through Prolog (tests/files).
# test/files/test_stream2_functions.jl — Sfree, Sseek_memfile, Scontrol_memfile, the buffer streams (Swrite_buffer,
# Sopen_buffer, Sclose_buffer), Sset_timeout, Ssetttysize/Sgetttysize, put_usc2/get_ucs2, Sputw/Sgetw, Sgets, Sputs, Sreset,
# get_mode, Sseek_file, the tty set (Sread_tty, Swrite_tty, Sclose_tty) and the pipe pair (Sclose_pipe, Scontrol_pipe).
# THE EXPECTED VALUES are hand-written from pl-stream.c at 18168e629eab (the line of each C function is in the testset's
# name or its comment). swipl is not asked: a row calls a C function with its C arguments and reads its C result, the
# bytes it moved and the stream's fields, which a Prolog query does not see; the byte order of Sputw/Sgetw is the host's
# (little endian: the guard below).
# TERM TYPES PER CHUNK: REFERENCE — the stream layer's functions over no term (src/os/pl-stream.jl); every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test, LogicKernel
const LK = LogicKernel

"A memory stream reading `text`: its memory file."
function _s2_memfile(text::String)::LK.memfile
    b = Vector{UInt8}(codeunits(text))
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(b), Ref(length(b)), "r")
    return s.handle::LK.memfile
end

"A string stream reading the bytes `b`."
_s2_in(b::Vector{UInt8})::LK.IOSTREAM = LK.Sopen_string(b, length(b), "r")

@testset "Sfree: nothing to free, the buffer is Julia's" begin
    @test LK.Sfree(UInt8[1, 2]) === nothing
    @test LK.Sfree(nothing) === nothing
end

@testset "Sseek_memfile (pl-stream.c:4225): Sseek_memfile64 and its failure" begin
    mf = _s2_memfile("hello")                           # size 5
    @test LK.Sseek_memfile(mf, Int64(2), LK.SIO_SEEK_SET) == 2
    @test mf.here == 2
    @test LK.Sseek_memfile(mf, Int64(1), LK.SIO_SEEK_CUR) == 3
    @test LK.Sseek_memfile(mf, Int64(1), LK.SIO_SEEK_END) == 4      # size - offset, as the 64-bit seek does
    @test mf.here == 4
    @test LK.Sseek_memfile(mf, Int64(5), LK.SIO_SEEK_SET) == 5      # the end itself is allowed
    @test LK.Sseek_memfile(mf, Int64(6), LK.SIO_SEEK_SET) == -1     # beyond it is not: EINVAL
    @test mf.here == 5                                  # and the position is as it was
    @test LK.Sseek_memfile(mf, Int64(-1), LK.SIO_SEEK_SET) == -1
    @test LK.Sseek_memfile(mf, Int64(0), 9) == -1       # no such whence
    @test mf.here == 5
end

@testset "Scontrol_memfile (pl-stream.c:4258): the five actions" begin
    mf = _s2_memfile("hello")
    LK.Sseek_memfile(mf, Int64(3), LK.SIO_SEEK_SET)
    arg = Ref(Int64(-7))
    @test LK.Scontrol_memfile(mf, LK.SIO_GETSIZE, arg) == (0, 0)
    @test arg[] == 3                                    # `*szp = mf->here`
    @test LK.Scontrol_memfile(mf, LK.SIO_GETREPOSITION, arg) == (0, 0)
    @test arg[] == 1                                    # `*valp = true`
    arg[] = -7
    @test LK.Scontrol_memfile(mf, LK.SIO_FLUSHOUTPUT, arg) == (0, 0)
    @test arg[] == -7                                   # untouched
    @test LK.Scontrol_memfile(mf, LK.SIO_SETENCODING, arg) == (-1, LK.EPERM)
    @test LK.Scontrol_memfile(mf, LK.SIO_GETFILENO, arg) == (-1, LK.EINVAL)   # `default:`
    @test LK.Scontrol_memfile(mf, 99, arg) == (-1, LK.EINVAL)
    # Linux's errno values (errno.h), the constants' own
    @test (LK.EPERM, LK.EINVAL) == (1, 22)
end

@testset "buffer streams (pl-stream.c:4487-4520): Sopen_buffer, Swrite_buffer, Sclose_buffer" begin
    buf = zeros(UInt8, 8)
    s = LK.Sopen_buffer(buf, 8)
    @test (s.bufp, s.limitp, s.buffer, s.unbuffer) == (1, 8, 1, 0)   # `limitp = &buf[size-1]`; memset 0
    @test s.flags == LK.SIO_FBUF | LK.SIO_OUTPUT
    @test s.functions == LK.Sbufferfunctions
    @test s.encoding == LK.ENC_UTF8
    @test s.magic == LK.SIO_MAGIC
    @test (s.lastc, s.timeout) == (0, 0)                # `memset(s, 0, sizeof(IOSTREAM))`
    @test LK.Sfputs("abc", s) == 0
    LK.Sclose_buffer(s)                                 # `*s->bufp++ = '\0'`
    @test buf[1:4] == UInt8[0x61, 0x62, 0x63, 0x00]
    @test s.bufp == 5
    # the buffer cannot grow: the write function answers -1, the write is an error
    @test LK.Swrite_buffer(nothing, buf, 1, 3) == -1
    small = zeros(UInt8, 4)
    t = LK.Sopen_buffer(small, 4)                       # room for three bytes and the 0
    @test LK.Sfputs("abcd", t) == LK.EOF
    @test (t.flags & LK.SIO_FERR) != 0
    @test small[1:3] == UInt8[0x61, 0x62, 0x63]
    # Sclose: the function set's `close` is NULL, the stream is closed without a call (S_close_wrapped)
    @test LK.Sclose(LK.Sopen_buffer(zeros(UInt8, 4), 4)) == 0
end

@testset "Sset_timeout (pl-stream.c:520): upstream, then downstream; a closed stream stops it" begin
    a = _s2_in(UInt8[0x61])
    b = _s2_in(UInt8[0x62])
    c = _s2_in(UInt8[0x63])
    d = _s2_in(UInt8[0x64])
    @test (a.timeout, b.timeout, c.timeout, d.timeout) == (-1, -1, -1, -1)   # Snew's default
    a.upstream = b
    b.upstream = c
    a.downstream = d
    @test LK.Sset_timeout(a, 500) == 0
    @test (a.timeout, b.timeout, c.timeout, d.timeout) == (500, 500, 500, 500)
    c.magic = LK.SIO_CMAGIC                             # a stream that is not open
    @test LK.Sset_timeout(a, 7) == -1                   # errno = EINVAL
    @test (a.timeout, b.timeout, c.timeout) == (7, 7, 500)    # c is checked before it is set
    @test d.timeout == 500                              # the downstream walk was not reached
    # a closed stream downstream stops that walk with the failure too
    e = _s2_in(UInt8[0x65])
    f = _s2_in(UInt8[0x66])
    e.downstream = f
    f.magic = LK.SIO_CMAGIC
    @test LK.Sset_timeout(e, 9) == -1
    @test e.timeout == 9
end

@testset "Ssetttysize, Sgetttysize (pl-stream.c:2197-2216): (cols << 16) + rows" begin
    s = _s2_in(UInt8[0x61])
    @test LK.Sgetttysize(s) == (0, 0, 0)
    @test LK.Ssetttysize(s, Int16(80), Int16(24)) == 0
    @test s.tty_size == (80 << 16) + 24
    @test LK.Sgetttysize(s) == (0, 80, 24)
    @test LK.Ssetttysize(s, Int16(-1), Int16(24)) == 0
    @test s.tty_size == -65512                          # (-1 << 16) + 24
    @test LK.Sgetttysize(s) == (0, -1, 24)              # `tty_size >> 16` shifts arithmetically
    s.magic = LK.SIO_CMAGIC
    @test LK.Ssetttysize(s, Int16(1), Int16(2)) == -1
    @test LK.Sgetttysize(s) == (-1, 0, 0)
end

@testset "put_usc2, get_ucs2 (pl-stream.c:1051, 1264): the byte order and a lone byte" begin
    buf = zeros(UInt8, 16)
    s = LK.Sopen_buffer(buf, 16)
    @test LK.put_usc2(Int(0x1234), s, true) == 0
    @test LK.put_usc2(Int(0x1234), s, false) == 0
    @test buf[1:4] == UInt8[0x12, 0x34, 0x34, 0x12]
    ins = _s2_in(UInt8[0x12, 0x34, 0x12, 0x34, 0x41])
    @test LK.get_ucs2(ins, true) == 0x1234
    @test LK.get_ucs2(ins, false) == 0x3412
    @test (ins.flags & LK.SIO_WARN) == 0
    @test LK.get_ucs2(ins, true) == LK.UTF8_MALFORMED_REPLACEMENT    # one byte, then the end
    @test (ins.flags & LK.SIO_WARN) != 0
    @test ins.message == "EOF in unicode character"
    @test LK.get_ucs2(_s2_in(UInt8[]), true) == -1      # the end at once
    # a full buffer: the write fails
    full = LK.Sopen_buffer(zeros(UInt8, 2), 2)          # room for one byte
    @test LK.put_usc2(Int(0x1234), full, true) == -1
end

@testset "Sputw, Sgetw (pl-stream.c:1525-1555): the four bytes of an int, host order" begin
    @test Base.ENDIAN_BOM == 0x04030201                 # the hand values below are little endian
    buf = zeros(UInt8, 16)
    s = LK.Sopen_buffer(buf, 16)
    @test LK.Sputw(Int32(0x01020304), s) == 0x01020304
    @test LK.Sputw(Int32(-2), s) == -2
    @test buf[1:8] == UInt8[0x04, 0x03, 0x02, 0x01, 0xfe, 0xff, 0xff, 0xff]
    ins = _s2_in(buf[1:8])
    @test LK.Sgetw(ins) == 0x01020304
    @test LK.Sgetw(ins) == -2
    @test LK.Sgetw(ins) == -1                            # the end
    @test LK.Sgetw(_s2_in(UInt8[1, 2, 3])) == -1        # three bytes are not a word
    # two bytes of room: the third write fails
    @test LK.Sputw(Int32(5), LK.Sopen_buffer(zeros(UInt8, 3), 3)) == -1
end

@testset "Sgets, Slinesize (pl-stream.c:2394): a line, its newline a 0 byte" begin
    @test LK.Slinesize[] == LK.SIO_LINESIZE == 1024
    s = _s2_in(Vector{UInt8}(codeunits("ab\ncd")))
    b1 = LK.Sgets(zeros(UInt8, 1024), s)
    @test b1[1:4] == UInt8[0x61, 0x62, 0x00, 0x00]      # Sfgets read "ab\n"; the \n became 0
    b2 = LK.Sgets(zeros(UInt8, 1024), s)
    @test b2[1:3] == UInt8[0x63, 0x64, 0x00]            # "cd", then the end with data
    @test LK.Sgets(zeros(UInt8, 1024), s) === nothing   # the end with no data
    old = LK.Slinesize[]
    try
        LK.Slinesize[] = 4                              # Sfgets(buf, Slinesize, ...) reads four bytes at most
        t = _s2_in(Vector{UInt8}(codeunits("abcdef\n")))
        b = LK.Sgets(zeros(UInt8, 8), t)
        @test b[1:5] == UInt8[0x61, 0x62, 0x63, 0x64, 0x00]
    finally
        LK.Slinesize[] = old
    end
end

@testset "Sputs (pl-stream.c:2424): Sfputs on the output stream" begin
    buf = zeros(UInt8, 16)
    s = LK.Sopen_buffer(buf, 16)
    @test LK.Sputs("hi", s) == 0
    @test LK.Sputs(UInt8[0x6a, 0x00, 0x7a], s) == 0     # up to the first 0 byte
    @test buf[1:4] == UInt8[0x68, 0x69, 0x6a, 0x00]
    @test s.bufp == 4
    @test LK.Sputs("abcdefghijklmnopqrstuvwxyz", s) == LK.EOF   # the buffer is full: -1
end

@testset "Sreset (pl-stream.c:4648): the open standard streams are emptied" begin
    sin = _s2_in(Vector{UInt8}(codeunits("xyz")))
    @test LK.Sgetc(sin) == Int('x')
    @test sin.bufp > sin.buffer
    sout = LK.Sopen_string(zeros(UInt8, 8), 8, "w")
    LK.Sfputs("abc", sout)
    @test sout.bufp == 4
    serr = LK.Sopen_string(zeros(UInt8, 8), 8, "w")
    LK.Sfputs("ab", serr)
    serr.magic = LK.SIO_CMAGIC                          # not open: left alone
    @test LK.Sreset(sin, sout, serr) === nothing
    @test sin.bufp == sin.limitp == sin.buffer
    @test sout.bufp == sout.buffer
    @test serr.bufp == 3
    @test LK.Sreset(nothing, nothing, nothing) === nothing    # NULL streams
end

@testset "get_mode (pl-stream.c:3614): the digit it reads, three times" begin
    # The C loop tests `*s` at each of its three steps and never advances `s`: the first character decides, the other two
    # are not read. Hand values (swipl cannot be asked for a static C function): "755" is 7, 7, 7 = 0777.
    @test LK.get_mode("755") == (true, 0o777)
    @test LK.get_mode("644") == (true, 0o666)
    @test LK.get_mode("6x4") == (true, 0o666)           # the second character is not looked at
    @test LK.get_mode("0") == (true, 0)
    @test LK.get_mode("8") == (false, 0)
    @test LK.get_mode("x66") == (false, 0)
    @test LK.get_mode("") == (false, 0)                 # *s is the terminating NUL
end

@testset "Sseek_file (pl-stream.c:3395): the 32-bit seek over a Julia IO" begin
    h = LK.Sjulia_io(IOBuffer("hello"), false)
    @test LK.Sseek_file(h, Int64(2), LK.SIO_SEEK_SET) == (2, 0)
    @test position(h.io) == 2
    @test LK.Sseek_file(h, Int64(1), LK.SIO_SEEK_CUR) == (3, 0)
    @test LK.Sseek_file(h, Int64(-1), LK.SIO_SEEK_END) == (4, 0)
    @test LK.Sseek_file(h, Int64(9), LK.SIO_SEEK_SET) == (-1, LK.EINVAL)   # past a buffer's end
    @test position(h.io) == 4
end

@testset "the tty set (pl-stream.c:3481-3515): a closed descriptor is the end, a full write, a clean close" begin
    buf = zeros(UInt8, 8)
    # open: the file functions' own answers
    h = LK.Sjulia_io(IOBuffer("abc"), true)
    @test LK.Sread_tty(h, buf, 1, 8) == 3
    @test buf[1:3] == UInt8[0x61, 0x62, 0x63]
    w = IOBuffer()
    hw = LK.Sjulia_io(w, true)
    @test LK.Swrite_tty(hw, UInt8[0x61, 0x62], 1, 2) == 2
    @test String(take!(w)) == "ab"
    @test LK.Sclose_tty(hw) == 0
    @test !isopen(w)
    # closed under the stream (EBADF)
    c = IOBuffer()
    hc = LK.Sjulia_io(c, true)
    close(c)
    @test LK.Sread_tty(hc, buf, 1, 8) == 0
    @test LK.Swrite_tty(hc, UInt8[1, 2, 3], 1, 3) == 3
    @test LK.Sclose_tty(hc) == 0
end

@testset "the pipe pair (pl-stream.c:4019-4040): Sclose_pipe and Scontrol_pipe" begin
    io = IOBuffer("x")
    h = LK.Sjulia_io(io, true)
    @test LK.Sclose_pipe(h) == 0
    @test !isopen(io)
    @test LK.Sclose_pipe(h) == 0                        # the result of the close is ignored
    mktemp() do path, f
        close(f)
        open(path) do file
            hf = LK.Sjulia_io(file, false)
            arg = Ref(Int64(-1))
            @test LK.Scontrol_pipe(hf, LK.SIO_GETFILENO, arg) == 0
            @test arg[] > 2                             # a descriptor above stdin, stdout and stderr
            @test arg[] == Int64(Base.cconvert(Cint, Base.fd(file)))
        end
    end
    hb = LK.Sjulia_io(IOBuffer("x"), false)
    arg = Ref(Int64(-1))
    @test LK.Scontrol_pipe(hb, LK.SIO_GETFILENO, arg) == -1     # a buffer has no descriptor
    @test arg[] == -1
    @test LK.Scontrol_pipe(hb, LK.SIO_FLUSHOUTPUT, arg) == 0
    @test LK.Scontrol_pipe(hb, LK.SIO_SETENCODING, arg) == 0
    @test LK.Scontrol_pipe(hb, LK.SIO_GETSIZE, arg) == -1       # `default:`
end
