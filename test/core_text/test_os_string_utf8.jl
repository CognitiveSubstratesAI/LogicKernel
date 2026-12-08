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
    @test LK.utf8_strncmp(_z("aé"), 1, _z("a€"), 1, 2) == 0xe9 - 0x20ac   # differs as code points, not bytes
    @test LK.utf8_strncmp(_z("x"), 1, _z("y"), 1, 0) == 0       # n = 0
    @test LK.utf8_strncmp(_z("xaé"), 2, _z("yaé"), 2, 2) == 0   # from index 2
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
    w = Cwchar_t[Cwchar_t('A'), Cwchar_t('Z'), Cwchar_t('É'), Cwchar_t('x'), Cwchar_t('Q')]
    LK.wstolower(w, 4)                                           # only `len` characters
    @test w == Cwchar_t[Cwchar_t('a'), Cwchar_t('z'), Cwchar_t('é'), Cwchar_t('x'), Cwchar_t('Q')]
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
    @test LK.int_mbscoll(_z("abc"), _z("abd"), false) == LK.mbscoll(_z("abc"), _z("abd"))
    @test LK.int_mbscoll(_z("ABC"), _z("abc"), true) == 0
    @test LK.mbscoll(_b("abc"), _b("abc")) == 0                  # no NUL in the vectors: the end stands for it
end
