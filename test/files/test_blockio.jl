# ORIGINAL: white-box rows for the stream layer's C functions Sfread, Sfwrite, Sfgets and Sfputs (src/os/pl-stream.jl); upstream tests its streams through Prolog (tests/files).
# test/files/test_blockio.jl — fread, fwrite and the string functions of pl-stream.c.
# THE EXPECTED VALUES are hand-written from pl-stream.c at af9e2e7e. swipl is not asked: a row calls a C function with
# its C arguments and reads its C result, the bytes it moved and the stream's state, which a Prolog query does not see.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test, LogicKernel
const LK = LogicKernel

_bio_bytes(text::String)::Vector{UInt8} = Vector{UInt8}(codeunits(text))

"A memory stream reading `text`: it keeps a position."
function _bio_in(text::String)::LK.IOSTREAM
    b = _bio_bytes(text)
    return LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(b), Ref(length(b)), "r")
end

"A string stream reading `text`: no position, all of it in the buffer."
function _bio_str(text::String)::LK.IOSTREAM
    b = _bio_bytes(text)
    return LK.Sopen_string(b, length(b), "r")
end

"A memory stream on `text` with no position and a buffer of `n` bytes, so a longer read refills it."
function _bio_small(text::String, n::Int)::LK.IOSTREAM
    s = _bio_in(text)
    s.position = nothing
    LK.S__setbuf(s, nothing, n)
    return s
end

"A stream every write to which fails at once: unbuffered, over the string functions."
_bio_nowrite()::LK.IOSTREAM =
    LK.Snew(nothing, LK.SIO_OUTPUT | LK.SIO_NBUF, LK.Sstringfunctions)

"A line-buffered string stream: writing a newline flushes, and the flush fails."
function _bio_noflush()::LK.IOSTREAM
    s = LK.Sopen_string(zeros(UInt8, 64), 64, "w")
    s.flags |= LK.SIO_LBUF
    return s
end

"What `f(w)` answers and the bytes it left in a memory stream, after `setup(w)`."
function _bio_written(f, setup=identity)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    setup(w)
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"The rest of the input stream `s`, byte by byte."
function _bio_rest(s::LK.IOSTREAM)::Vector{UInt8}
    out = UInt8[]
    while (c = LK.Sgetc(s)) != LK.EOF
        push!(out, c % UInt8)
    end
    return out
end

"`Sfread` of `elms` elements of `size` bytes: its result, the first `got` bytes it stored, and the rest of `s`."
function _bio_fread(s::LK.IOSTREAM, size::Int, elms::Int, got::Int)
    data = fill(0xaa, 32)
    r = LK.Sfread(data, size, elms, s)
    return (r, data[1:got], _bio_rest(s))
end

@testset "Sfread: bytes, elements and what stays in the stream" begin
    for mk in (_bio_in, _bio_str, text -> _bio_small(text, 4))
        @test _bio_fread(mk("abcdefgh"), 1, 5, 5) ==
            (5, _bio_bytes("abcde"), _bio_bytes("fgh"))
        # the result counts elements, not bytes
        @test _bio_fread(mk("abcdefgh"), 2, 3, 6) ==
            (3, _bio_bytes("abcdef"), _bio_bytes("gh"))
        # end of file inside an element: the bytes are stored, the element is not counted
        @test _bio_fread(mk("abcdefgh"), 3, 4, 8) == (2, _bio_bytes("abcdefgh"), UInt8[])
        @test _bio_fread(mk(""), 1, 4, 0) == (0, UInt8[], UInt8[])
        @test _bio_fread(mk("abc"), 1, 0, 0) == (0, UInt8[], _bio_bytes("abc"))
    end
end

@testset "Sfread: across several buffer refills" begin
    @test _bio_fread(_bio_small("0123456789", 4), 1, 10, 10) ==
        (10, _bio_bytes("0123456789"), UInt8[])
    @test _bio_fread(_bio_small("0123456789", 4), 5, 2, 10) ==
        (2, _bio_bytes("0123456789"), UInt8[])
end

@testset "Sfread: a stream with a position counts what it reads" begin
    s = _bio_in("ab\ncdef")
    data = fill(0xaa, 32)
    @test LK.Sfread(data, 1, 5, s) == 5
    p = s.position
    @test (Int(p.byteno), Int(p.charno), p.lineno, p.linepos) == (5, 5, 2, 2)
end

@testset "Sfwrite: bytes, elements and the start index" begin
    data = _bio_bytes("hello world")
    @test _bio_written(w -> LK.Sfwrite(data, 1, 5, w)) == (5, _bio_bytes("hello"))
    @test _bio_written(w -> LK.Sfwrite(data, 3, 2, w)) == (2, _bio_bytes("hello "))
    @test _bio_written(w -> LK.Sfwrite(data, 7, 1, 5, w)) == (5, _bio_bytes("world"))
    @test _bio_written(w -> LK.Sfwrite(data, 7, 2, 2, w)) == (2, _bio_bytes("worl"))
    @test _bio_written(w -> LK.Sfwrite(data, 1, 0, w)) == (0, UInt8[])
    # every byte goes through Sputc: a 0 byte and a high byte are written as they are
    @test _bio_written(w -> LK.Sfwrite(UInt8[0x61, 0x00, 0xe9], 1, 3, w)) ==
        (3, UInt8[0x61, 0x00, 0xe9])
end

@testset "Sfwrite: a failing write ends the loop" begin
    @test LK.Sfwrite(_bio_bytes("abc"), 1, 3, _bio_nowrite()) == 0
    # `a`, `b`, `c` are taken, the newline's flush fails: 3 bytes, so 3 elements of 1, 1 element of 2
    @test LK.Sfwrite(_bio_bytes("abc\nef"), 1, 6, _bio_noflush()) == 3
    @test LK.Sfwrite(_bio_bytes("abc\nef"), 2, 3, _bio_noflush()) == 1
end

"The C string in `buf`: the bytes before its first 0x00."
function _bio_cstr(buf::Vector{UInt8})::String
    z = findfirst(==(0x00), buf)
    return String(buf[1:(z === nothing ? length(buf) : z - 1)])
end

"One `Sfgets` into a buffer of 16 bytes: `nothing` for NULL, else whether it is that buffer and the C string in it."
function _bio_fgets(s::LK.IOSTREAM)
    buf = fill(0xaa, 16)
    r = LK.Sfgets(buf, length(buf), s)
    return r === nothing ? nothing : (r === buf, _bio_cstr(r))
end

@testset "Sfgets: short lines, then end of file with and without data" begin
    for mk in (_bio_in, _bio_str, text -> _bio_small(text, 4))
        s = mk("ab\n\nxy")
        @test _bio_fgets(s) == (true, "ab\n")
        @test _bio_fgets(s) == (true, "\n")
        @test _bio_fgets(s) == (true, "xy")             # end of file after some bytes
        @test _bio_fgets(s) === nothing                 # end of file with none
        @test _bio_fgets(mk("")) === nothing
    end
end

@testset "Sfgets: the bytes it consumes" begin
    s = _bio_in("ab\ncdef\n")
    buf = fill(0xaa, 16)
    @test LK.Sfgets(buf, 16, s) === buf
    @test Int(s.position.byteno) == 3                   # through the newline, no further
    LK.Sfgets(buf, 2, s)                                # `n` bounds what is read
    @test Int(s.position.byteno) == 5
    @test _bio_rest(s) == _bio_bytes("ef\n")
end

@testset "Sfputs: the bytes of a C string" begin
    @test _bio_written(w -> LK.Sfputs(UInt8[0x68, 0x69, 0x00, 0x7a], w)) ==
        (0, _bio_bytes("hi"))                           # up to the first 0 byte
    @test _bio_written(w -> LK.Sfputs(_bio_bytes("abc"), w)) == (0, _bio_bytes("abc"))
    @test _bio_written(w -> LK.Sfputs("abc", w)) == (0, _bio_bytes("abc"))
    @test _bio_written(w -> LK.Sfputs("", w)) == (0, UInt8[])
    # each byte is a character (`*q & 0xff`), written in the stream's encoding: UTF-8 here
    @test _bio_written(w -> LK.Sfputs(UInt8[0xe9], w)) == (0, UInt8[0xc3, 0xa9])
    @test _bio_written(w -> LK.Sfputs("é", w)) == (0, UInt8[0xc3, 0x83, 0xc2, 0xa9])
    # through Sputcode: a newline is `\r\n` in DOS mode
    dos(w) = (w.newline = LK.SIO_NL_DOS)
    @test _bio_written(w -> LK.Sfputs("a\n", w), dos) == (0, _bio_bytes("a\r\n"))
end

@testset "Sfputs: a failing write is EOF" begin
    @test LK.Sfputs("a", _bio_nowrite()) == LK.EOF
    @test LK.Sfputs("", _bio_nowrite()) == 0
end
