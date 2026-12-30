# ORIGINAL: objects as files (packages/xpce/src/itf/asfile.c). The expected values are read from asfile.c, whose lines are named; the
# objects are text buffers, which have read_as_file, write_as_file, truncate_as_file and size_as_file.
include("booted_streams.jl")

const S = X.S_asfile
bytes(n) = zeros(UInt8, n)
open_(obj, flags) = X.pceOpen(obj, flags, nothing)
"Reads up to `n` characters: the bytes read and the text."
function read_(handle, n)
    buf = bytes(n * WCHAR)
    r = X.pceRead(handle, buf, length(buf))
    return (r, r < 0 ? "" : narrow(buf, r))
end
write_(handle, s) = X.pceWrite(handle, wide(s), length(s) * WCHAR)

@testset "handles are the numbers from 0, 16 at first and doubled (asfile.c:75-109)" begin
    tb = buffer("abc")
    refs = X.refsObject(tb)
    hs = [open_(tb, X.PCE_RDONLY) for _ in 1:16]
    @test hs == 0:15 && S.max_handles == length(S.handles) == 16
    @test open_(tb, X.PCE_RDONLY) == 16 && S.max_handles == length(S.handles) == 32
    @test X.refsObject(tb) == refs + 17                          # asfile.c:148
    @test X.pceClose(5) == 0 && X.pceClose(3) == 0 && X.refsObject(tb) == refs + 15
    @test open_(tb, X.PCE_RDONLY) == 3 && open_(tb, X.PCE_RDONLY) == 5
    @test all(h -> X.pceClose(h) == 0, 0:16) && X.refsObject(tb) == refs &&
        all(isnothing, S.handles)
end

@testset "what cannot be opened (asfile.c:119-144)" begin
    s = text("abc")                                              # a string is read, not written
    tb = buffer("abc")
    @test failing(() -> open_(int(3), X.PCE_RDONLY)) == (-1, Libc.EINVAL)
    @test failing(() -> open_(nothing, X.PCE_RDONLY)) == (-1, Libc.EINVAL)
    @test failing(() -> open_(s, X.PCE_WRONLY)) == (-1, Libc.EACCES)
    @test failing(() -> open_(X.GD.PCE, X.PCE_RDONLY)) == (-1, Libc.EACCES)
    standin_stream = kept(X.Stream(new(:ClassStream)))           # written, not truncated
    @test failing(() -> open_(standin_stream, X.PCE_WRONLY | X.PCE_TRUNC)) ==
        (-1, Libc.EACCES)
    @test all(isnothing, S.handles)

    h = open_(s, X.PCE_RDONLY)
    @test h == 0 && read_(h, 9) == (3WCHAR, "abc") && X.pceClose(h) == 0
end

@testset "a closed handle and one that never was (asfile.c:187-234)" begin
    h = open_(buffer("abc"), X.PCE_RDONLY)
    @test X.pceClose(h) == 0
    for bad in (h, -1, S.max_handles, 1000)
        @test failing(() -> X.pceClose(bad)) == (-1, Libc.EBADF)
        @test failing(() -> X.pceRead(bad, bytes(4), 4)) == (-1, Libc.EBADF)
        @test failing(() -> X.pceWrite(bad, bytes(4), 4)) == (-1, Libc.EBADF)
        @test failing(() -> X.pceSeek(bad, 0, X.PCE_SEEK_SET)) == (-1, Libc.EBADF)
        @test failing(() -> X.pceControl(bad, X.PCE_SETENCODING, nothing)) ==
            (-1, Libc.EBADF)
    end
end

@testset "reading (asfile.c:374-424)" begin
    enc = Ref(X.ENC_UNKNOWN)
    h = X.pceOpen(buffer("héλlo"), X.PCE_RDONLY, enc)
    @test enc[] == X.ENC_WCHAR && S.handles[h + 1].my_flags == 0 &&
        S.handles[h + 1].magic == 0x72eb9ace
    @test read_(h, 2) == (2WCHAR, "hé")                          # one byte for each character in the buffer's text
    @test S.handles[h + 1].point == 2
    @test read_(h, 9) == (3WCHAR, "λlo")
    @test read_(h, 9) == (0, "")
    # whole characters only, into a part of a longer buffer
    @test X.pceSeek(h, 0, X.PCE_SEEK_SET) == 0
    buf = fill(0xff, 4WCHAR)
    @test X.pceRead(h, view(buf, (WCHAR + 1):(3WCHAR)), 2WCHAR - 1) == WCHAR
    @test buf == [fill(0xff, WCHAR); wide("h"); fill(0xff, 2WCHAR)]
    X.pceClose(h)
end

@testset "writing (asfile.c:237-297)" begin
    tb = buffer("old")
    h = open_(tb, X.PCE_WRONLY | X.PCE_TRUNC)
    @test content(tb) == ""
    @test write_(h, "héllo") == 5WCHAR && S.handles[h + 1].point == 5
    @test write_(h, " λ") == 2WCHAR && content(tb) == "héllo λ"
    @test X.pceWrite(h, wide("!?"), WCHAR) == WCHAR && content(tb) == "héllo λ!"
    @test X.pceClose(h) == 0

    h = open_(tb, X.PCE_WRONLY)                                  # update: from the start
    @test write_(h, "1") == WCHAR && write_(h, "2") == WCHAR && content(tb) == "12héllo λ!"
    X.pceClose(h)

    h = open_(tb, X.PCE_WRONLY | X.PCE_APPEND)                   # at the end, wherever the point is
    @test write_(h, ".") == WCHAR && X.pceSeek(h, 0, X.PCE_SEEK_SET) == 0
    @test write_(h, ".") == WCHAR && content(tb) == "12héllo λ!.."
    X.pceClose(h)
end

@testset "the open mode is tested with PCE_RDWR, which has both bits (asfile.c:244, 380)" begin
    tb = buffer("abc")
    h = open_(tb, X.PCE_WRONLY)
    @test read_(h, 2) == (2WCHAR, "ab")
    X.pceClose(h)
    h = open_(tb, X.PCE_RDONLY)
    @test write_(h, "x") == WCHAR && content(tb) == "xabc"
    X.pceClose(h)
    h = open_(tb, 0)
    @test failing(() -> read_(h, 1)[1]) == (-1, Libc.EBADF) &&
        failing(() -> write_(h, "x")) == (-1, Libc.EBADF)
    X.pceClose(h)
end

@testset "seeking (asfile.c:316-357)" begin
    h = open_(buffer("hello"), X.PCE_RDONLY)
    point() = S.handles[h + 1].point
    @test X.pceSeek(h, 2WCHAR, X.PCE_SEEK_SET) == 2WCHAR && read_(h, 1)[2] == "l"
    @test X.pceSeek(h, WCHAR, X.PCE_SEEK_CUR) == 4WCHAR && read_(h, 9)[2] == "o"
    @test X.pceSeek(h, 2WCHAR, X.PCE_SEEK_END) == 3WCHAR && read_(h, 9)[2] == "lo"
    @test X.pceSeek(h, 2WCHAR + 1, X.PCE_SEEK_SET) == 2WCHAR
    @test failing(() -> X.pceSeek(h, 0, 3)) == (-1, Libc.EINVAL) && point() == 2
    # `offset /= sizeof(wchar_t)` has no sign: the answer is the one expected, the point is not (asfile.c:320)
    @test X.pceSeek(h, -WCHAR, X.PCE_SEEK_CUR) == WCHAR
    @test point() == 2 + (typemax(UInt) - WCHAR + 1) ÷ WCHAR
    X.pceClose(h)

    stream = kept(X.Stream(new(:ClassStream)))                   # an object without size_as_file
    h = open_(stream, X.PCE_WRONLY)
    @test failing(() -> X.pceSeek(h, 0, X.PCE_SEEK_END)) == (-1, Libc.EPIPE)
    X.pceClose(h)
end

@testset "a freed object (asfile.c:189-201, 253, 325, 386)" begin
    tb = buffer("abc")
    h = open_(tb, X.PCE_RDWR)
    X.freeObject(tb)
    @test failing(() -> read_(h, 1)[1]) == (-1, Libc.EIO)
    @test failing(() -> write_(h, "x")) == (-1, Libc.EIO)
    @test failing(() -> X.pceSeek(h, 0, X.PCE_SEEK_SET)) == (-1, Libc.EIO)
    @test X.pceClose(h) == 0
end

const APPENDED = String[]
standin(:appendStream, (s, txt) -> (push!(APPENDED, chars(txt)); true))

@testset "a stream takes bytes (asfile.c:153-160, 258-259, 440-453)" begin
    enc = Ref(X.ENC_UNKNOWN)
    stream = kept(X.Stream(new(:ClassStream)))
    h = X.pceOpen(stream, X.PCE_WRONLY | X.PCE_APPEND, enc)
    @test enc[] == X.ENC_OCTET && S.handles[h + 1].my_flags == X.MY_ISSTREAM
    @test X.pceWrite(h, UInt8[0x61, 0xe9, 0x62, 0x63], 3) == 3 && APPENDED == ["aéb"] &&
        S.handles[h + 1].point == 3
    @test X.pceControl(h, X.PCE_SETENCODING, Ref(X.ENC_UTF8)) == 0
    @test failing(() -> X.pceControl(h, 2, nothing)) == (-1, Libc.EPERM)
    X.pceClose(h)
    # without append it is asked to write at a place, which it refuses
    h = open_(stream, X.PCE_WRONLY)
    @test caught(
        () -> failing(() -> X.pceWrite(h, UInt8[0x61], 1)), X.NAME_cannotSeekNonFile
    ) ==
        ((-1, Libc.EIO), X.NAME_cannotSeekNonFile)
    @test APPENDED == ["aéb"] && S.handles[h + 1].point == 0
    X.pceClose(h)

    h = open_(buffer("abc"), X.PCE_RDONLY)
    @test failing(() -> X.pceControl(h, X.PCE_SETENCODING, Ref(X.ENC_UTF8))) ==
        (-1, Libc.EPERM)
    X.pceClose(h)
end

@testset "the last error as text (asfile.c:468-471)" begin
    X.pceOsError()
    Libc.errno(Libc.ENOENT)
    @test X.pceOsError() == Libc.strerror(Libc.ENOENT)
end
