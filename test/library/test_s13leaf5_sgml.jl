# ORIGINAL: S13LEAF5 — packages/sgml/utf8.c and util.c. The expected rows (UTF-8 decoding and encoding, istrhash,
# istrtol, str_summary, load_sgml_file_to_charp) were printed by those C files at the package commit of their headers,
# compiled with gcc and a small driver. Term-free: bytes and 32-bit characters only.

using Test, LogicKernel
const LK = LogicKernel

_w(s::String) = push!(UInt32[UInt32(c) for c in s], 0x00000000)
_s(v) = String([Char(c) for c in v[1:(findfirst(==(0x00000000), v) - 1)]])

@testset "S13LEAF5 sgml utf8.c" begin
    rows = (
        ("A", 1, 65), ("\xc3\xa9", 2, 233), ("\xe2\x82\xac", 3, 8364),
        # 10.1.21 decodes with PL_utf8_code_point: a byte that starts no sequence of at most four bytes is itself
        ("\xf0\x9f\x98\x80", 4, 128512), ("\xff", 1, 255), ("\xc3", 1, 195),
        ("\xc0\x80", 1, 192),
        ("\xf8\x88\x80\x80\x80", 1, 248), ("\xfc\x84\x80\x80\x80\x80", 1, 252)
    )
    for (bytes, len, chr) in rows
        @test LK.sgml__utf8_get_char(Vector{UInt8}(bytes), 1) == (1 + len, chr)
    end
    @test LK.sgml_utf8_get_char(Vector{UInt8}("A\xc3\xa9"), 1) == (2, 65)
    @test LK.sgml_utf8_get_char(Vector{UInt8}("A\xc3\xa9"), 2) == (4, 233)
    for (chr, bytes) in (
        (0x41, "A"), (0xe9, "\xc3\xa9"), (0x20ac, "\xe2\x82\xac"),
        (0x1f600, "\xf0\x9f\x98\x80"), (0x200000, "\xf8\x88\x80\x80\x80"),
        (0x4000000, "\xfc\x84\x80\x80\x80\x80")
    )
        out = UInt8[]
        LK.sgml_utf8_put_char(out, Int(chr))
        @test out == Vector{UInt8}(bytes)
    end
    b = Vector{UInt8}("x\xc3\xa9\xe2\x82\xac")
    @test LK.sgml_utf8_strlen(b, 1, length(b)) == 3
    @test LK.utf8towcs(Vector{UInt8}("a\xc3\xa9\0z")) == UInt32[0x61, 0xe9, 0]
    @test LK.sgml_wcstoutf8(_w("a\u00e9\u20ac")) == Vector{UInt8}("a\u00e9\u20ac")
end

@testset "S13LEAF5 sgml util.c strings" begin
    for (s, h, ch) in
        (("", 0, 0), ("a", 0, 0), ("Title", 154, 101), ("xml:lang", 141, 141),
        ("abcdefghijklmnop", 245, 245))
        @test LK.istrhash(_w(s), 256) == h
        @test LK.istrcasehash(_w(s), 256) == ch
    end
    Libc.errno(0)
    for (s, v) in (("42", 42), ("-7", -7), (" 5", 5), ("5x", nothing), ("", nothing),
        ("99999999999999999999", nothing))        # the overflow last: errno stays set
        @test LK.istrtol(_w(s)) == v
    end
    @test _s(LK.str_summary(_w("abcdefghijklmnopqrstuvwxyz"), 16)) ==
        "abcdefghijk ... vwxyz"
    short = _w("abc")
    @test LK.str_summary(short, 16) === short

    @test LK.istrlen(_w("abc")) == 3
    # wputs: `%ls` ends at the zero (S13LAST; the bytes: fwprintf(stderr, L"%ls", s) in a UTF-8 locale)
    err = IOBuffer()
    @test LK.wputs(UInt32[0x61, 0xe9, 0x20ac, 0, 0x62], err) === nothing
    @test take!(err) == UInt8[0x61, 0xc3, 0xa9, 0xe2, 0x82, 0xac]
    @test LK.istrdup(nothing) === nothing
    @test LK.istrdup(_w("ab")) == _w("ab")
    @test LK.istrndup(_w("abc"), 2) == _w("ab")
    d = zeros(UInt32, 8)
    @test _s(LK.istrcpy(d, _w("ab"))) == "ab"
    @test _s(LK.istrcat(d, _w("cd"))) == "abcd"
    LK.istrncpy(d, _w("XYZ"), 2)
    @test _s(d) == "XYcd"
    @test LK.istreq(_w("ab"), _w("ab"))
    @test !LK.istreq(_w("ab"), _w("abc"))
    @test !LK.istreq(_w("ab"), _w("AB"))
    @test LK.istrcaseeq(_w("ab"), _w("AB"))
    @test !LK.istrcaseeq(_w("ab"), _w("abc"))
    @test LK.istrncaseeq(_w("abX"), _w("ABY"), 2)
    @test !LK.istrncaseeq(_w("abX"), _w("ABY"), 3)
    @test LK.istrprefix(_w("ab"), _w("abc"))
    @test !LK.istrprefix(_w("abc"), _w("ab"))
    @test LK.istrchr(_w("abc"), Int('b')) == 2
    @test LK.istrchr(_w("abc"), Int('z')) === nothing
    @test _s(LK.istrupper(_w("aB1"))) == "AB1"
    @test _s(LK.istrlower(_w("aB1"))) == "ab1"
end

@testset "S13LEAF5 sgml util.c buffers" begin
    b = LK.new_icharbuf(0)
    foreach(c -> LK.add_icharbuf(b, c), 1:300)
    @test (b.size, b.allocated, b.limit_reached) == (300, 512, false)
    @test b.data[1:300] == UInt32.(1:300)
    LK.del_icharbuf(b)
    LK.terminate_icharbuf(b)
    @test (b.size, b.data[300]) == (299, 0)
    LK.empty_icharbuf(b)
    @test b.size == 0
    limited = LK.new_icharbuf(128 * 4)
    foreach(c -> LK.add_icharbuf(limited, c), 1:129)
    @test (limited.size, limited.limit_reached) == (128, true)

    o = LK.new_ocharbuf(0)
    foreach(c -> LK.add_ocharbuf(o, c), 1:10_000)
    @test (o.size, o.allocated) == (10_000, 16_384)
    @test (LK.fetch_ocharbuf(o, 0), LK.fetch_ocharbuf(o, 9_999)) == (1, 10_000)
    LK.poke_ocharbuf(o, 0, 77)
    @test LK.fetch_ocharbuf(o, 0) == 77
    LK.del_ocharbuf(o)
    LK.terminate_ocharbuf(o)
    @test (o.size, LK.fetch_ocharbuf(o, 9_999)) == (9_999, 0)
    LK.empty_ocharbuf(o)
    @test (o.size, o.allocated, o.data === o.localbuf) == (0, 256, true)
    LK.add_ocharbuf(o, 5)
    LK.malloc_ocharbuf(o)
    @test (o.data === o.localbuf, o.data) == (false, UInt32[5, 0])
    capped = LK.new_ocharbuf(256 * 4)
    foreach(c -> LK.add_ocharbuf(capped, c), 1:257)
    @test (capped.size, capped.limit_reached) == (256, true)
end

@testset "S13LEAF5 sgml util.c load_sgml_file_to_charp" begin
    # (content, without normalisation, with it): the elements and then the closing 0
    rows = (
        ("a\nb\r\nc\n", "a\r\nb\r\nc\r\n", "a\r\nb\r\nc\r"), ("\nx", "\nx", "\nx"),
        ("a\n\n", "a\r\n\r\n", "a\r\n\r"), ("abc", "abc", "abc"), ("", "", "")
    )
    mktempdir() do dir
        path = joinpath(dir, "in.txt")
        for (content, plain, normal) in rows,
            (rsre, want) in ((false, plain), (true, normal))

            write(path, content)
            buf, n = LK.load_sgml_file_to_charp(_w(path), rsre)
            @test (buf[1:(n + 1)], n) == (_w(want), length(want))
        end
        write(path, UInt8[0x61, 0xe9, 0x0a])
        @test LK.load_sgml_file_to_charp(_w(path), false) ==
            (UInt32[0x61, 0xffffffe9, 0x0d, 0x0a, 0], 4)
        @test LK.load_sgml_file_to_charp(_w(joinpath(dir, "none")), false) === nothing
        @test LK.load_sgml_file_to_charp(_w(dir), false) === nothing     # opened, but read() fails
    end
    # a file whose size is 0 though it has text: nothing is read (the size is fstat's)
    if isfile("/proc/version")
        @test !isempty(read("/proc/version")) && filesize("/proc/version") == 0
        @test LK.load_sgml_file_to_charp(_w("/proc/version"), true) == (UInt32[0], 0)
    end
end
