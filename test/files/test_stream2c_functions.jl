# ORIGINAL: white-box rows for the pl-stream.c functions ported by STREAM2-C (src/os/pl-stream.jl); upstream tests its streams through Prolog (tests/files).
# test/files/test_stream2c_functions.jl — put_utf16, get_utf16 and the UTF-16 and ENC_WCHAR cases of put_code and Sgetcode.
# THE EXPECTED VALUES are hand-written from pl-stream.c at 18168e629eab (the C function and its lines are in the testset's
# name): a row calls a C function with its C arguments and reads its C result, the bytes it moved and the stream's flags and
# message, which a Prolog query does not see. The surrogate pair of U+1F600 is the Unicode standard's: 0x1f600 - 0x10000 =
# 0xF600, lead 0xD800 + (0xF600 >> 10) = 0xD83D, trail 0xDC00 + (0xF600 & 0x3FF) = 0xDE00. The byte order of ENC_WCHAR is the
# host's (little endian: the guard below). The rows t21 and t22 of test_seek_swipl.jl (get_code/2 of a UTF-16BE stream)
# are swipl's own answers for the same codec.
# TERM TYPES PER CHUNK: REFERENCE — the stream layer's functions over no term (src/os/pl-stream.jl); every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test, LogicKernel
const LK = LogicKernel

"A UTF-16 or wchar output stream into `buf` (room for all of it) with the encoding `enc`."
function _s2c_out(buf::Vector{UInt8}, enc::LK.IOENC)::LK.IOSTREAM
    s = LK.Sopen_buffer(buf, length(buf))
    s.encoding = enc
    return s
end

"A string stream reading the bytes `b` with the encoding `enc`."
function _s2c_in(b::Vector{UInt8}, enc::LK.IOENC)::LK.IOSTREAM
    s = LK.Sopen_string(b, length(b), "r")
    s.encoding = enc
    return s
end

@testset "put_utf16 (pl-stream.c:1066): a unit, a pair, a lone surrogate" begin
    buf = zeros(UInt8, 16)
    s = _s2c_out(buf, LK.ENC_UTF16BE)
    @test LK.put_utf16(Int('A'), s, true) == 0
    @test LK.put_utf16(Int(0x1f600), s, true) == 0
    @test buf[1:6] == UInt8[0x00, 0x41, 0xd8, 0x3d, 0xde, 0x00]
    le = zeros(UInt8, 16)
    t = _s2c_out(le, LK.ENC_UTF16LE)
    @test LK.put_utf16(Int('A'), t, false) == 0
    @test LK.put_utf16(Int(0x1f600), t, false) == 0
    @test le[1:6] == UInt8[0x41, 0x00, 0x3d, 0xd8, 0x00, 0xde]
    @test LK.put_utf16(Int(0xffff), t, false) == 0         # the last unit: one unit, no pair
    @test LK.put_utf16(Int(0x10000), t, false) == 0        # the first above it: lead 0xD800, trail 0xDC00
    @test le[7:12] == UInt8[0xff, 0xff, 0x00, 0xd8, 0x00, 0xdc]
    # the byte order is the stream's encoding, not the argument (upstream reads `s->encoding`, `be` is unused)
    @test LK.put_utf16(Int(0x0102), s, false) == 0
    @test buf[7:8] == UInt8[0x01, 0x02]
    # a lone surrogate is `reperror`: no SIO_REP* flag, so an error and nothing written
    @test LK.put_utf16(Int(0xD800), s, true) == -1
    @test LK.Sferror(s) != 0
    @test s.bufp == 9
    # the first unit of a pair written, the second without room: the failure is the answer
    small = _s2c_out(zeros(UInt8, 3), LK.ENC_UTF16BE)     # room for two bytes (the last is kept)
    @test LK.put_utf16(Int(0x1f600), small, true) == -1
    # and put_code passes that failure on (UTF-16BE and UTF-16LE both)
    for enc in (LK.ENC_UTF16BE, LK.ENC_UTF16LE)
        sm = _s2c_out(zeros(UInt8, 3), enc)
        @test LK.Sputcode(Int(0x1f600), sm) == -1
    end
end

@testset "get_utf16 (pl-stream.c:1285): a unit, a pair, and the three damaged ones" begin
    ins = _s2c_in(UInt8[0x00, 0x41, 0xd8, 0x3d, 0xde, 0x00], LK.ENC_UTF16BE)
    @test LK.get_utf16(ins, true) == Int('A')
    @test LK.get_utf16(ins, true) == 0x1f600
    @test LK.get_utf16(ins, true) == -1                   # the end at once
    @test (ins.flags & LK.SIO_WARN) == 0
    le = _s2c_in(UInt8[0x3d, 0xd8, 0x00, 0xde], LK.ENC_UTF16LE)
    @test LK.get_utf16(le, false) == 0x1f600
    # a trail surrogate on its own
    a = _s2c_in(UInt8[0xdc, 0x00, 0x00, 0x41], LK.ENC_UTF16BE)
    @test LK.get_utf16(a, true) == LK.UTF8_MALFORMED_REPLACEMENT
    @test a.message == "Lone UTF-16 trail surrogate"
    @test (a.flags & LK.SIO_WARN) != 0
    @test LK.get_utf16(a, true) == Int('A')               # the unit after it is intact
    # a lead surrogate and then something that is no trail: both units are consumed
    b = _s2c_in(UInt8[0xd8, 0x3d, 0x00, 0x41], LK.ENC_UTF16BE)
    @test LK.get_utf16(b, true) == LK.UTF8_MALFORMED_REPLACEMENT
    @test b.message == "Illegal UTF-16 continuation"
    @test LK.get_utf16(b, true) == -1
    # a lead surrogate and then the end of file
    c = _s2c_in(UInt8[0xd8, 0x3d], LK.ENC_UTF16BE)
    @test LK.get_utf16(c, true) == LK.UTF8_MALFORMED_REPLACEMENT
    @test c.message == "EOF in unicode character"
    # a lead surrogate and then a lone byte: get_ucs2's own warning, then the replacement character
    d = _s2c_in(UInt8[0xd8, 0x3d, 0xde], LK.ENC_UTF16BE)
    @test LK.get_utf16(d, true) == LK.UTF8_MALFORMED_REPLACEMENT
    @test d.message == "Illegal UTF-16 continuation"    # the replacement 0xfffd is no trail
end

@testset "put_code and Sgetcode (pl-stream.c:1087, 1310): UTF-16BE, UTF-16LE and ENC_WCHAR" begin
    @test Base.ENDIAN_BOM == 0x04030201                   # the hand values for ENC_WCHAR are little endian
    for (enc, bytes) in (
        (LK.ENC_UTF16BE, UInt8[0x00, 0x41, 0xd8, 0x3d, 0xde, 0x00, 0x20, 0xac]),
        (LK.ENC_UTF16LE, UInt8[0x41, 0x00, 0x3d, 0xd8, 0x00, 0xde, 0xac, 0x20]),
        (LK.ENC_WCHAR, UInt8[0x41, 0, 0, 0, 0x00, 0xf6, 0x01, 0, 0xac, 0x20, 0, 0])
    )
        buf = zeros(UInt8, 16)
        s = _s2c_out(buf, enc)
        for ch in (Int('A'), Int(0x1f600), Int(0x20ac))
            @test LK.Sputcode(ch, s) == ch
        end
        @test buf[1:length(bytes)] == bytes
        @test s.bufp == length(bytes) + 1
        @test s.lastc == 0x20ac
        ins = _s2c_in(bytes, enc)
        @test [LK.Sgetcode(ins) for _ in 1:3] == [Int('A'), 0x1f600, 0x20ac]
        @test LK.Sgetcode(ins) == -1
        @test (ins.flags & LK.SIO_WARN) == 0
    end
    # a lone surrogate is refused by put_code before any encoding is looked at
    for enc in (LK.ENC_UTF16BE, LK.ENC_UTF16LE, LK.ENC_WCHAR)
        buf = zeros(UInt8, 8)
        s = _s2c_out(buf, enc)
        @test LK.Sputcode(Int(0xDC00), s) == -1
        @test s.bufp == 1
    end
    # a new line is a character like another: the line count of the position record follows it
    nl = _s2c_in(UInt8[0x00, 0x61, 0x00, 0x0a, 0x00, 0x62], LK.ENC_UTF16BE)
    nl.position = LK.IOPOS(0, 0, 1, 0, 0)         # a stream starts at line 1
    @test [LK.Sgetcode(nl) for _ in 1:3] == [0x61, 0x0a, 0x62]
    @test (
        nl.position.lineno, nl.position.linepos, nl.position.charno, nl.position.byteno
    ) == (2, 1, 3, 6)
end

@testset "Sgetcode (pl-stream.c:1310): ENC_WCHAR at the end of file, and ENC_ANSI refused" begin
    # no byte: the end of file; one to three bytes: the replacement character and a warning
    @test LK.Sgetcode(_s2c_in(UInt8[], LK.ENC_WCHAR)) == -1
    for n in 1:3
        w = _s2c_in(fill(0x41, n), LK.ENC_WCHAR)
        @test LK.Sgetcode(w) == LK.UTF8_MALFORMED_REPLACEMENT
        @test w.message == "EOF in UCS character"
        @test (w.flags & LK.SIO_WARN) != 0
    end
    # the four bytes are an `int`: all ones is -1, which the caller reads as the end of file, as `c = chr`
    @test LK.Sgetcode(_s2c_in(UInt8[0xff, 0xff, 0xff, 0xff], LK.ENC_WCHAR)) == -1
    # a unit above the code space is not checked: the four bytes are the character, as `c = chr`
    @test LK.Sgetcode(_s2c_in(UInt8[0x00, 0x00, 0x11, 0x00], LK.ENC_WCHAR)) == 0x110000
    # a carriage return in a text stream is skipped in DOS mode, whatever the encoding
    cr = _s2c_in(UInt8[0x00, 0x0d, 0x00, 0x0a], LK.ENC_UTF16BE)
    cr.flags |= LK.SIO_TEXT
    cr.newline = LK.SIO_NL_DETECT
    @test LK.Sgetcode(cr) == 0x0a
    @test cr.newline == LK.SIO_NL_DOS
    # ENC_ANSI is the one encoding left to the C library's multibyte functions: refused by name
    @test_throws LK.NotPortedError LK.Sgetcode(_s2c_in(UInt8[0x41], LK.ENC_ANSI))
    @test_throws LK.NotPortedError LK.Sputcode(
        Int('A'), _s2c_out(zeros(UInt8, 4), LK.ENC_ANSI)
    )
    err = try
        LK.Sputcode(Int('A'), _s2c_out(zeros(UInt8, 4), LK.ENC_ANSI))
    catch e
        e
    end
    @test (err.culprit, err.what) == (nothing, "put_code: encoding ENC_ANSI")
end
