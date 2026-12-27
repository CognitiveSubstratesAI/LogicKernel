# ORIGINAL: PORT-Q6's gate — the 25 class A functions of pl-stream.c (src/os/pl-stream.jl, src/os/pl-file.jl); upstream tests none of them directly.
# test/files/test_stream_class_a_swipl.jl — on every term type (the standard-stream functions need an engine, built with
# term_under_test.jl's interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# These are C-library contracts (a word written as four bytes, a lock count, a mode string, a function set's `control`
# action) that no Prolog goal reaches, so swipl 10.1.20 cannot be asked for their answers: every expected value below
# is HAND-WRITTEN from pl-stream.c at the pin 18168e62 — Sputw/Sgetw (1525-1550), Sset_timeout (520), Ssetttysize
# and Sgetttysize (2197-2217), S__lock (324-340), get_mode (3614), the buffer functions (4487-4520), the terminal
# functions (3481-3515), the pipe functions (4019-4045), the memory file functions (4225-4300), Sgets and Sputs
# (2394-2430), Sreset (4648) — and from the DIVERGES comments of the port (a tuple `(value, errno)` where C returns
# a value and sets `errno`, `nothing` where C returns false or NULL).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the standard-stream rows run on an engine whose local data holds `IO_streams`: src/pl-global.jl
# (the stream layer under test is os/pl-stream.jl and os/pl-file.jl; the gate's extractor, test/term_scope.jl, names top-level sources only)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"A memory stream reading `text`."
_q6_in(text::String) = LK.Sopenmem(
    Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(codeunits(text))),
    Ref(ncodeunits(text)), "r"
)

"A memory stream writing; `(stream, bufp, sizep)`, the bytes written being `bufp[][1:sizep[]]` once it is closed."
function _q6_out()
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    return LK.Sopenmem(bufp, sizep, "w"), bufp, sizep
end

"The bytes of a closed write stream's buffer."
_q6_bytes(bufp, sizep) = sizep[] == 0 ? UInt8[] : copy(bufp[][1:sizep[]])

"An engine whose standard streams are `(input, output, error)`."
function _q6_engine(sin, sout, serr)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    ld.IO_streams[LK.SNO_USER_INPUT + 1] = sin
    ld.S__iob[LK.SNO_USER_INPUT + 1] = sin
    ld.IO_streams[LK.SNO_USER_OUTPUT + 1] = sout
    ld.S__iob[LK.SNO_USER_OUTPUT + 1] = sout
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = serr
    ld.S__iob[LK.SNO_USER_ERROR + 1] = serr
    return ld
end

@testset "Sputw/Sgetw: a word as four bytes, in the machine's byte order" begin
    for w in (Int32(0x01020304), Int32(0), Int32(-5), typemax(Int32), typemin(Int32))
        s, bufp, sizep = _q6_out()
        @test LK.Sputw(w, s) == w
        @test LK.Sclose(s) == 0
        bytes = _q6_bytes(bufp, sizep)
        @test length(bytes) == 4
        @test bytes == collect(reinterpret(UInt8, [w]))      # C writes the four bytes of `w` from its address
        r = LK.Sopenmem(
            Ref{Union{Nothing, Vector{UInt8}}}(copy(bytes)), Ref(4), "r"
        )
        @test LK.Sgetw(r) == w
        @test LK.Sgetw(r) == Int32(-1)                       # at the end of file
        LK.Sclose(r)
    end
    # two words in a row, then a short word: fewer than four bytes left is -1
    s, bufp, sizep = _q6_out()
    LK.Sputw(Int32(7), s)
    LK.Sputw(Int32(-9), s)
    LK.Sputc(Int(0x41), s)
    LK.Sputc(Int(0x42), s)
    LK.Sclose(s)
    r = LK.Sopenmem(
        Ref{Union{Nothing, Vector{UInt8}}}(_q6_bytes(bufp, sizep)), Ref(sizep[]), "r"
    )
    @test LK.Sgetw(r) == Int32(7)
    @test LK.Sgetw(r) == Int32(-9)
    @test LK.Sgetw(r) == Int32(-1)
    LK.Sclose(r)
end

@testset "Sset_timeout: the stream and the filters up and down from it" begin
    @test LK.IOSTREAM().timeout == -1
    s = LK.Snew(nothing, LK.SIO_OUTPUT, LK.Smemfunctions)
    @test LK.Sset_timeout(s, 250) == 0
    @test s.timeout == 250
    @test LK.Sset_timeout(s, -1) == 0
    @test s.timeout == -1
    # a chain: `u` above, `d` below; one more above `u`
    u = LK.Snew(nothing, LK.SIO_OUTPUT, LK.Smemfunctions)
    u2 = LK.Snew(nothing, LK.SIO_OUTPUT, LK.Smemfunctions)
    d = LK.Snew(nothing, LK.SIO_OUTPUT, LK.Smemfunctions)
    s.upstream = u
    u.upstream = u2
    s.downstream = d
    @test LK.Sset_timeout(s, 40) == 0
    @test (s.timeout, u.timeout, u2.timeout, d.timeout) == (40, 40, 40, 40)
    # a stream that is no stream (magic gone) fails and takes no timeout; so does a chain that holds one
    dead = LK.IOSTREAM()
    dead.magic = 0
    @test LK.Sset_timeout(dead, 5) == -1
    @test dead.timeout == -1
    u2.magic = 0
    @test LK.Sset_timeout(s, 99) == -1
    @test s.timeout == 99 && u.timeout == 99                 # up to the bad one, as C's loop
    @test u2.timeout == 40
end

@testset "Ssetttysize/Sgetttysize: cols << 16 + rows" begin
    s = LK.Snew(nothing, LK.SIO_OUTPUT, LK.Smemfunctions)
    @test LK.Ssetttysize(s, Int16(640), Int16(480)) == 0
    @test s.tty_size == (Int32(640) << 16) + Int32(480)
    @test LK.Sgetttysize(s) == (0, Int16(640), Int16(480))     # the port answers (rc, cols, rows): pl-stream.c writes *cols and *rows
    @test LK.Ssetttysize(s, Int16(80), Int16(24)) == 0
    @test LK.Sgetttysize(s) == (0, Int16(80), Int16(24))
    # a stream that no longer is one: -1 (EINVAL) and the zero size
    dead = LK.IOSTREAM()
    dead.magic = 0
    @test LK.Ssetttysize(dead, Int16(1), Int16(1)) == -1
    @test LK.Sgetttysize(dead) == (-1, Int16(0), Int16(0))
end

@testset "S__lock: the temporary buffer, the lock count and the reference" begin
    s = LK.Snew(nothing, LK.SIO_NBUF | LK.SIO_OUTPUT, LK.Smemfunctions)
    @test s.locks == 0 && s.references[] == 0 && s.bufsize == 0
    @test LK.S__lock(s) == 0
    @test s.bufsize == LK.TMPBUFSIZE == 256
    @test s.locks == 1
    @test s.references[] == 1
    @test LK.S__lock(s) == 0                                 # the second lock: no new buffer
    @test s.locks == 2 && s.references[] == 2 && s.bufsize == 256
    # a buffered stream gets no temporary buffer
    b = LK.Snew(nothing, LK.SIO_FBUF | LK.SIO_OUTPUT, LK.Smemfunctions)
    @test LK.S__lock(b) == 0
    @test b.bufsize == 0 && b.locks == 1 && b.references[] == 1
    # an erased stream cannot be locked
    e = LK.Snew(nothing, LK.SIO_NBUF | LK.SIO_OUTPUT, LK.Smemfunctions)
    e.erased = true
    @test LK.S__lock(e) == -1
    @test e.locks == 0 && e.references[] == 0
end

@testset "Slock and StryLock: the lock count of S__lock" begin
    for lockf in (LK.Slock, LK.StryLock)
        s = LK.Snew(nothing, LK.SIO_NBUF | LK.SIO_OUTPUT, LK.Smemfunctions)
        @test lockf(s) == 0
        @test s.locks == 1 && s.references[] == 1 && s.bufsize == LK.TMPBUFSIZE   # the lock count and the temporary buffer
        @test lockf(s) == 0
        @test s.locks == 2 && s.references[] == 2
        e = LK.Snew(nothing, LK.SIO_NBUF | LK.SIO_OUTPUT, LK.Smemfunctions)
        e.erased = true
        @test lockf(e) == -1                                     # an erased stream cannot be locked
        @test e.locks == 0
    end
end

@testset "Sgcclose and Sclosehook" begin
    s = _q6_in("abc")
    @test LK.Sgcclose(s, LK.SIO_CLOSE_GC) == 0
    # the hooks: newest first; the list is put back whatever happens
    saved = copy(LK.close_hooks)
    try
        empty!(LK.close_hooks)
        h1 = st -> nothing
        h2 = st -> nothing
        @test LK.Sclosehook(h1) == 0
        @test length(LK.close_hooks) == 1 && LK.close_hooks[1] === h1
        @test LK.Sclosehook(h2) == 0
        @test length(LK.close_hooks) == 2
        @test LK.close_hooks[1] === h2 && LK.close_hooks[2] === h1
    finally
        empty!(LK.close_hooks)
        append!(LK.close_hooks, saved)
    end
end

@testset "get_mode: the first byte read for each of the three digits" begin
    @test LK.get_mode("755") == (true, 0o777)                        # pl-stream.c's loop does not advance: 7, 7, 7
    @test LK.get_mode("1") == (true, 0o111)
    @test LK.get_mode("0") == (true, 0)
    @test LK.get_mode("644") == (true, 0o666)
    @test LK.get_mode("8") == (false, 0)
    @test LK.get_mode("x7") == (false, 0)
    @test LK.get_mode("") == (false, 0)                        # the end of the string reads as the 0 byte
end

@testset "Sopen_buffer/Swrite_buffer/Sclose_buffer: a fixed buffer that fails when full" begin
    @test LK.Swrite_buffer(nothing, UInt8[1, 2], 1, 2) == -1
    buf = zeros(UInt8, 8)
    s = LK.Sopen_buffer(buf, 8)
    @test s.magic == LK.SIO_MAGIC
    @test s.functions === LK.Sbufferfunctions
    @test s.mem === buf
    for i in 1:7
        @test LK.Sputc(Int('a') + i - 1, s) == Int('a') + i - 1
    end
    @test LK.Sputc(Int('z'), s) == -1                        # the 8th byte: the one place left is the terminator's
    @test buf[1:7] == UInt8.(collect("abcdefg"))
    # a shorter write, then the terminator
    buf2 = fill(UInt8(0xff), 8)
    s2 = LK.Sopen_buffer(buf2, 8)
    for ch in "abc"
        LK.Sputc(Int(ch), s2)
    end
    @test s2.bufp == 4
    @test LK.Sclose_buffer(s2) === nothing
    @test buf2[1:4] == UInt8[0x61, 0x62, 0x63, 0x00]
    @test buf2[5] == 0xff                                    # nothing past the terminator is touched
    @test s2.bufp == 5
    # closing the stream is the function set's `close`, NULL: 0
    @test LK.S_close_wrapped(s2) == 0
end

@testset "Sseek_file/Sread_tty/Swrite_tty/Sclose_tty on a Julia IO" begin
    # Sseek_file: the new position and the errno
    h = LK.Sjulia_io(IOBuffer("hello world"), false)
    @test LK.Sseek_file(h, 3, LK.SIO_SEEK_SET) == (3, 0)
    @test position(h.io) == 3
    @test LK.Sseek_file(h, 2, LK.SIO_SEEK_CUR) == (5, 0)
    @test LK.Sseek_file(h, -1, LK.SIO_SEEK_END) == (10, 0)
    @test LK.Sseek_file(h, 99, LK.SIO_SEEK_SET) == (-1, LK.EINVAL)   # after the end of a buffer
    @test LK.Sseek_file(h, -1, LK.SIO_SEEK_SET) == (-1, LK.EINVAL)   # before its start
    @test LK.Sseek_file(h, 0, 77) == (-1, LK.EINVAL)                 # no such whence
    @test position(h.io) == 10                                       # a failed seek leaves the position

    # Sread_tty / Swrite_tty on an open IO: as the file functions
    rd = LK.Sjulia_io(IOBuffer("hello"), false)
    buf = zeros(UInt8, 8)
    @test LK.Sread_tty(rd, buf, 1, 8) == 5
    @test buf[1:5] == UInt8.(collect("hello"))
    @test LK.Sread_tty(rd, buf, 1, 8) == 0                           # the end of file
    wr = LK.Sjulia_io(IOBuffer(), false)
    @test LK.Swrite_tty(wr, UInt8[1, 2, 3, 4], 2, 2) == 2
    @test take!(wr.io) == UInt8[2, 3]

    # a closed IO: 0 bytes read, the bytes of a write dropped (`size`), a close of it 0
    cl = LK.Sjulia_io(IOBuffer("abc"), true)
    close(cl.io)
    @test LK.Sread_tty(cl, zeros(UInt8, 4), 1, 4) == 0
    @test LK.Swrite_tty(cl, UInt8[1, 2, 3], 1, 3) == 3
    @test LK.Sclose_tty(cl) == 0

    # Sclose_tty closes the IO of a stream that owns it
    own = LK.Sjulia_io(IOBuffer("abc"), true)
    @test LK.Sclose_tty(own) == 0
    @test !isopen(own.io)
    keep = LK.Sjulia_io(IOBuffer("abc"), false)
    @test LK.Sclose_tty(keep) == 0
    @test isopen(keep.io)
end

@testset "Sclose_pipe/Scontrol_pipe on a Julia IO" begin
    h = LK.Sjulia_io(IOBuffer("abc"), true)
    # GETFILENO: the descriptor in `arg`, -1 for an IO that has none
    fd = Ref(Int64(-7))
    @test LK.Scontrol_pipe(h, LK.SIO_GETFILENO, fd) == -1            # an in-memory buffer has none: the answer is -1, `fd` is not written
    @test fd[] == -7
    arg = Ref(Int64(-7))                                             # the argument is a reference for every action
    @test LK.Scontrol_pipe(h, LK.SIO_FLUSHOUTPUT, arg) == 0
    @test LK.Scontrol_pipe(h, LK.SIO_SETENCODING, arg) == 0
    @test LK.Scontrol_pipe(h, LK.SIO_GETSIZE, arg) == -1             # no other action
    @test LK.Scontrol_pipe(h, 99, arg) == -1
    @test arg[] == -7
    # the close: 0, the IO closed; a second close is still 0 (the result of pclose is dropped)
    @test LK.Sclose_pipe(h) == 0
    @test !isopen(h.io)
    @test LK.Sclose_pipe(h) == 0
end

@testset "Sseek_memfile/Scontrol_memfile on a memory file" begin
    s = _q6_in("hello")
    mf = s.handle
    @test mf isa LK.memfile
    @test LK.Sseek_memfile(mf, 2, LK.SIO_SEEK_SET) == 2
    @test mf.here == 2
    @test LK.Sseek_memfile(mf, 1, LK.SIO_SEEK_CUR) == 3
    @test mf.here == 3
    @test LK.Sseek_memfile(mf, 1, LK.SIO_SEEK_END) == 4              # `size - offset`, as pl-stream.c has it
    @test LK.Sseek_memfile(mf, 99, LK.SIO_SEEK_SET) == -1            # past the end: the position stays
    @test mf.here == 4
    @test LK.Sseek_memfile(mf, 0, 77) == -1
    @test mf.here == 4
    @test LK.Sseek_memfile(mf, 3, LK.SIO_SEEK_SET) == 3

    # control: GETSIZE stores `here`, GETREPOSITION stores 1, FLUSHOUTPUT 0, SETENCODING EPERM, else EINVAL
    sz = Ref(-7)
    @test LK.Scontrol_memfile(mf, LK.SIO_GETSIZE, sz) == (0, 0)
    @test sz[] == 3
    rp = Ref(-7)
    @test LK.Scontrol_memfile(mf, LK.SIO_GETREPOSITION, rp) == (0, 0)
    @test rp[] == 1
    arg = Ref(Int64(-7))
    @test LK.Scontrol_memfile(mf, LK.SIO_FLUSHOUTPUT, arg) == (0, 0)
    @test LK.Scontrol_memfile(mf, LK.SIO_SETENCODING, arg) == (-1, LK.EPERM)
    @test LK.Scontrol_memfile(mf, LK.SIO_GETFILENO, arg) == (-1, LK.EINVAL)
    @test LK.Scontrol_memfile(mf, 99, arg) == (-1, LK.EINVAL)
    @test arg[] == -7                                                # none of them writes it
    LK.Sclose(s)
end

@testset "the standard streams: Sinput/Soutput/Serror, S__getiob, Sname" begin
    sin = _q6_in("abc")
    sout, _, _ = _q6_out()
    serr, _, _ = _q6_out()
    ld = _q6_engine(sin, sout, serr)
    @test LK.Sinput(ld) === sin
    @test LK.Soutput(ld) === sout
    @test LK.Serror(ld) === serr
    @test LK.S__getiob(ld) == (sin, sout, serr)
    iob = LK.S__getiob(ld)
    @test iob[1] === sin && iob[2] === sout && iob[3] === serr
    @test LK.Sname(ld, sin) == "input"
    @test LK.Sname(ld, sout) == "output"
    @test LK.Sname(ld, serr) == "error"
    other, _, _ = _q6_out()
    @test LK.Sname(ld, other) == "?"
end

@testset "Sgets/Sputs on the standard streams" begin
    sin = _q6_in("abc\ndef")
    sout, bufp, sizep = _q6_out()
    # Sgets: a line without its newline (the newline byte becomes the terminator)
    b1 = zeros(UInt8, LK.Slinesize[])
    r1 = LK.Sgets(b1, sin)
    @test r1 === b1
    @test b1[1:4] == UInt8[0x61, 0x62, 0x63, 0x00]
    b2 = zeros(UInt8, LK.Slinesize[])
    r2 = LK.Sgets(b2, sin)                                     # the last line has no newline: terminated at the end
    @test r2 === b2
    @test b2[1:4] == UInt8[0x64, 0x65, 0x66, 0x00]
    b3 = zeros(UInt8, LK.Slinesize[])
    @test LK.Sgets(b3, sin) === nothing                        # the end of file: NULL
    # Sputs: the bytes up to the first 0, to the output
    @test LK.Sputs("hi there", sout) == 0
    @test LK.Sputs(UInt8[0x61, 0x62, 0x00, 0x63], sout) == 0    # "ab": the C string ends at the 0
    LK.Sclose(sout)
    @test String(_q6_bytes(bufp, sizep)) == "hi thereab"
end

@testset "Sreset: the buffers of the standard streams are dropped" begin
    sin = _q6_in("abcdef")
    sout, _, _ = _q6_out()
    serr, _, _ = _q6_out()
    @test LK.Sgetc(sin) == Int('a')
    @test sin.bufp > sin.buffer && sin.limitp > sin.buffer       # something is buffered: precondition of the row
    @test LK.Sputc(Int(0x78), sout) == Int(0x78)
    @test LK.Sputc(Int(0x79), serr) == Int(0x79)
    @test sout.bufp > sout.buffer && serr.bufp > serr.buffer
    @test LK.Sreset(sin, sout, serr) === nothing
    @test sin.bufp == sin.buffer && sin.limitp == sin.buffer
    @test sout.bufp == sout.buffer
    @test serr.bufp == serr.buffer
    # a missing stream is passed over
    @test LK.Sreset(nothing, nothing, nothing) === nothing
end
