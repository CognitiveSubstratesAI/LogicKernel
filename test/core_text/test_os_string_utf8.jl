# ORIGINAL: white-box rows of the LEFTROWS2 functions of src/os/pl-utf8.c and src/os/pl-string.c on byte vectors — no swipl-devel counterpart.
# test/core_text/test_os_string_utf8.jl — swipl cannot be asked for a C call of these helpers, so the expected values are written from the C text
# (a comment per row names the C line's logic). UNTESTED when written (LEFTROWS2, edit-only).
using Test, LogicKernel
const LK = LogicKernel

_b(s::AbstractString) = collect(codeunits(s))
_z(s::AbstractString) = UInt8[codeunits(s); 0x00]           # a NUL-terminated C string

@testset "_PL__utf8_type (pl-utf8.c)" begin
    @test LK._PL__utf8_type(_b("abc"), 1, 3) == LK.S_ASCII
    @test LK._PL__utf8_type(_b(""), 1, 0) == LK.S_ASCII
    @test LK._PL__utf8_type(_b("aé"), 1, 3) == LK.S_LATIN       # é is U+00E9, below 256
    @test LK._PL__utf8_type(_b("a€"), 1, 4) == LK.S_WIDE        # U+20AC
    @test LK._PL__utf8_type(_b("é€"), 1, 5) == LK.S_WIDE        # a wide character wins after a latin one
    @test LK._PL__utf8_type(_b("aé€"), 1, 3) == LK.S_LATIN      # only the first `len` bytes count
    @test LK._PL__utf8_type(_b("xaé"), 2, 3) == LK.S_LATIN      # from index 2
    # the boundaries of C's `chr > 255` and `chr > 127`
    @test LK._PL__utf8_type(_b("ÿ"), 1, 2) == LK.S_LATIN        # U+00FF (bytes C3 BF): 255 is not > 255
    @test LK._PL__utf8_type(_b("Ā"), 1, 2) == LK.S_WIDE         # U+0100 (bytes C4 80): 256 > 255
    @test LK._PL__utf8_type(UInt8[0x7f], 1, 1) == LK.S_ASCII    # U+007F: 127 is not > 127
    @test LK._PL__utf8_type(UInt8[0xc2, 0x80], 1, 2) == LK.S_LATIN   # U+0080: 128 > 127
end

@testset "utf8_strlen1 (pl-utf8.c)" begin
    @test LK.utf8_strlen1(_z("aé€😀"), 1) == 4
    @test LK.utf8_strlen1(_z(""), 1) == 0
    @test LK.utf8_strlen1(_b("abc"), 1) == 3                    # the end of the vector stands for the NUL
    @test LK.utf8_strlen1(_z("aé€"), 2) == 2                    # from the second character
    @test LK.utf8_strlen1(UInt8[0x61, 0x00, 0x62], 1) == 1      # stops at the first NUL
end

@testset "utf8_skip (pl-utf8.c)" begin
    s = _b("aé€😀")                                              # bytes 1 | 2-3 | 4-6 | 7-10
    @test LK.utf8_skip(s, 1, 0) == 1
    @test LK.utf8_skip(s, 1, 1) == 2
    @test LK.utf8_skip(s, 1, 2) == 4
    @test LK.utf8_skip(s, 1, 3) == 7
    @test LK.utf8_skip(s, 1, 4) == 11
    @test LK.utf8_skip(s, 2, 2) == 7
end

@testset "utf8_strncmp (pl-utf8.c)" begin
    @test LK.utf8_strncmp(_z("abc"), 1, _z("abd"), 1, 3) == Int('c') - Int('d')
    @test LK.utf8_strncmp(_z("abc"), 1, _z("abd"), 1, 2) == 0   # only two characters compared
    @test LK.utf8_strncmp(_z("abc"), 1, _z("abc"), 1, 10) == 0  # both end at the NUL: 0
    @test LK.utf8_strncmp(_z("ab"), 1, _z("abc"), 1, 3) == -Int('c')   # NUL against 'c'
    @test LK.utf8_strncmp(_z("aé"), 1, _z("a€"), 1, 2) == Int(0xe9) - Int(0x20ac)   # differs as code points, not bytes
    @test LK.utf8_strncmp(_z("x"), 1, _z("y"), 1, 0) == 0       # n = 0
    @test LK.utf8_strncmp(_z("xaé"), 2, _z("yaé"), 2, 2) == 0   # from index 2
    # C returns 0 at the first common NUL (`if (!chr1) return 0`) and never reads on: the bytes behind it differ here
    @test LK.utf8_strncmp(UInt8[0x61, 0x00, 0x62], 1, UInt8[0x61, 0x00, 0x63], 1, 3) == 0
end

@testset "_c_strlen, _c_streq (helpers)" begin
    @test LK._c_strlen(_z("abc")) == 3
    @test LK._c_strlen(_b("abc")) == 3
    @test LK._c_strlen(UInt8[0x00]) == 0
    @test LK._c_strlen(UInt8[0x61, 0x00, 0x62]) == 1
    @test LK._c_strlen(_z("abc"), 2) == 2
    @test LK._c_streq(_z("abc"), 1, _b("abc"), 1)
    @test !LK._c_streq(_z("abc"), 1, _z("abd"), 1)
    @test LK._c_streq(_z("xabc"), 2, _z("abc"), 1)
    @test !LK._c_streq(_z("ab"), 1, _z("abc"), 1)
end

@testset "store_string, remove_string (pl-string.c)" begin
    @test LK.store_string(nothing) === nothing
    s = _z("hello")
    c = LK.store_string(s)
    @test c == s && c !== s                                      # a copy
    s[1] = 0x58
    @test c[1] == 0x68                                           # independent of the original
    @test LK.store_string(_b("ab")) == _z("ab")                  # NUL-terminated
    @test LK.store_string(UInt8[0x61, 0x00, 0x62]) == UInt8[0x61, 0x00]   # up to the first NUL, as strcpy
    @test LK.remove_string(c) === nothing
    @test LK.remove_string(nothing) === nothing
end

@testset "strprefix (pl-string.c)" begin
    @test LK.strprefix(_z("foobar"), _z("foo"))
    @test LK.strprefix(_z("foobar"), _z(""))                     # the empty prefix
    @test LK.strprefix(_z("foo"), _z("foo"))
    @test !LK.strprefix(_z("foo"), _z("foobar"))                 # the prefix is longer
    @test !LK.strprefix(_z("foobar"), _z("fob"))
    @test !LK.strprefix(_z(""), _z("a"))
end

@testset "strpostfix (pl-string.c)" begin
    @test LK.strpostfix(_z("foobar"), _z("bar"))
    @test LK.strpostfix(_z("foobar"), _z(""))
    @test LK.strpostfix(_z("bar"), _z("bar"))
    @test !LK.strpostfix(_z("bar"), _z("foobar"))                # offset < 0
    @test !LK.strpostfix(_z("foobar"), _z("baz"))
    @test !LK.strpostfix(_z("foobar"), _z("BAR"))                # case matters
end

@testset "strcasecmp (pl-string.c)" begin
    @test LK.strcasecmp(_z("abc"), _z("ABC")) == 0
    @test LK.strcasecmp(_z("abc"), _z("abc")) == 0
    @test LK.strcasecmp(_z("abc"), _z("abd")) == Int('c') - Int('d')
    @test LK.strcasecmp(_z("ABC"), _z("abd")) == Int('c') - Int('d')   # both lowered
    @test LK.strcasecmp(_z("ab"), _z("abc")) == -Int('c')        # the NUL ends the shorter
    @test LK.strcasecmp(_z("abc"), _z("ab")) == Int('c')
    @test LK.strcasecmp(_z(""), _z("")) == 0
    @test LK.strcasecmp(_z("a_"), _z("A_")) == 0                 # a non-letter compares as itself
    @test LK.strcasecmp(_z("abc"), _z("abD")) == Int('c') - Int('d')   # the SECOND string's differing byte is lowered too
    @test LK.strcasecmp(_z("xbc"), _z("ybc")) == Int('x') - Int('y')   # differs at the first byte
end

@testset "strlwr (pl-string.c)" begin
    s = _z("Hello, WORLD 42")
    r = LK.strlwr(s)
    @test r === s                                                # in place
    @test s == _z("hello, world 42")
    t = UInt8[0x41, 0x00, 0x42]                                  # stops at the first NUL
    LK.strlwr(t)
    @test t == UInt8[0x61, 0x00, 0x42]
    u = _b("é")                                                  # bytes above 127 are not letters
    @test LK.strlwr(copy(u)) == u
end

@testset "stripostfix (pl-string.c)" begin
    @test LK.stripostfix(_z("File.PL"), _z(".pl"))
    @test LK.stripostfix(_z("file.pl"), _z(".PL"))
    @test LK.stripostfix(_z("pl"), _z("pl"))
    @test LK.stripostfix(_z("abc"), _z(""))
    @test !LK.stripostfix(_z("pl"), _z(".pl"))                   # the postfix is longer: ls < le
    @test !LK.stripostfix(_z("file.pr"), _z(".pl"))
end

@testset "wstolower (pl-string.c)" begin
    w = Cwchar_t[Cwchar_t('A'), Cwchar_t('Z'), Cwchar_t('É'), Cwchar_t('X'), Cwchar_t('Q')]
    LK.wstolower(w, 4)                                           # exactly `len` characters: the 4th (upper case) too, not the 5th
    @test w == Cwchar_t[
        Cwchar_t('a'), Cwchar_t('z'), Cwchar_t('é'), Cwchar_t('x'), Cwchar_t('Q')
    ]
    LK.wstolower(w, 0)
    @test w[5] == Cwchar_t('Q')
end

# The comparison is libc's `wcscoll` in its current LC_COLLATE locale: only the sign of the clear cases is pinned,
# which every locale agrees on. The invalid-multibyte returns (-2 and 2) depend on the locale's encoding and are not pinned.
@testset "int_mbscoll, mbscoll, mbscasecoll (pl-string.c)" begin
    @test LK.mbscoll(_z("abc"), _z("abd")) < 0
    @test LK.mbscoll(_z("abd"), _z("abc")) > 0
    @test LK.mbscoll(_z("abc"), _z("abc")) == 0
    @test LK.mbscoll(_z(""), _z("")) == 0
    @test LK.mbscoll(_z("a"), _z("b")) < 0
    @test LK.mbscasecoll(_z("ABC"), _z("abc")) == 0               # case folded by wstolower
    @test LK.mbscasecoll(_z("ABC"), _z("abd")) < 0
    @test LK.mbscasecoll(_z("abd"), _z("ABC")) > 0
    # only the sign is comparable: wcscoll's magnitude is libc-defined and CI saw -1 vs -3 and -1 vs -4 for the same call
    @test sign(LK.int_mbscoll(_z("abc"), _z("abd"), false)) ==
        sign(LK.mbscoll(_z("abc"), _z("abd")))
    @test LK.int_mbscoll(_z("ABC"), _z("abc"), true) == 0
    @test LK.mbscoll(_b("abc"), _b("abc")) == 0                  # no NUL in the vectors: the end stands for it
    # both sides are folded under icase (C: `wstolower(w1)` and `wstolower(w2)`): only an equal result tells the second fold present
    @test LK.mbscasecoll(_z("abc"), _z("ABC")) == 0
    @test LK.int_mbscoll(_z("abc"), _z("ABC"), true) == 0
    # mbscoll is `int_mbscoll(.., 0)`: no folding, so strings that differ in case are not equal under wcscoll (every locale
    # tells them apart at some level: the C locale at the code, the glibc locales at the case level)
    @test LK.mbscoll(_z("abc"), _z("ABC")) != 0
    @test LK.int_mbscoll(_z("abc"), _z("ABC"), false) != 0
end

# The invalid-multibyte returns need an LC_CTYPE whose encoding rejects a byte: 0xFF is never valid UTF-8, so under `C.UTF-8`
# `mbsrtowcs` fails with EILSEQ and C returns -2 (first string) or 2 (second), first string checked first (pl-string.c int_mbscoll).
# LC_CTYPE is changed for the rows only (glibc: LC_CTYPE == 0) and put back; skipped where the locale does not exist.
@testset "int_mbscoll invalid multibyte returns (pl-string.c)" begin
    if Sys.islinux()
        LC_CTYPE_ = Cint(0)
        saved = ccall(:setlocale, Cstring, (Cint, Cstring), LC_CTYPE_, C_NULL)
        saved_name = saved == C_NULL ? "C" : unsafe_string(saved)
        if ccall(:setlocale, Cstring, (Cint, Cstring), LC_CTYPE_, "C.UTF-8") != C_NULL
            try
                bad = UInt8[0xff, 0x00]
                @test LK.int_mbscoll(bad, _z("a"), false) == -2          # the first string is invalid
                @test LK.int_mbscoll(_z("a"), bad, false) == 2           # the second is invalid
                @test LK.int_mbscoll(bad, bad, true) == -2               # both: the first is checked first
                @test LK.mbscoll(bad, _z("a")) == -2
            finally
                ccall(:setlocale, Cstring, (Cint, Cstring), LC_CTYPE_, saved_name)
            end
        end
    end
end
