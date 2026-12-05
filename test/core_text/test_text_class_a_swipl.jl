# ORIGINAL: SURGE-S6's gate — the class-A functions of pl-text.c (src/os/pl-text.jl: bufsize_text, utf16_text_length, ui64toa, globalSpaceRequirement, wctobuffer, utf8tobuffer, flip_shorts, native_byte_order, PL_unify_text_units, PL_text_unit_offset); upstream has no such test.
# test/core_text/test_text_class_a_swipl.jl — on every term type (the PL_unify_text_units rows build their engine with
# term_under_test.jl's interface and the shared rules helpers, whose engine `_rdb` is generic over the term type; the
# other rows are over `PL_chars_t` and byte vectors and do not depend on it).
#
# EXPECTED VALUES. None of these functions is a Prolog predicate, and the file was written without running anything
# (swipl was not asked), so the values are hand-written, each from pl-text.c at the pin (18168e629eab) or from an
# independent Base computation named in the row:
#   * ui64toa: `string(v; base = b)`, Julia's own conversion, for the same value and base;
#   * utf8tobuffer, wctobuffer: `codeunits(string(Char(c)))`, Julia's UTF-8 encoding of the same code point;
#   * native_byte_order: the byte order read off `reinterpret(UInt16, ...)` on this host;
#   * bufsize_text, globalSpaceRequirement, utf16_text_length, flip_shorts, PL_text_unit_offset: the arithmetic of the
#     C source, worked by hand (the working is in the comment of the row);
#   * PL_unify_text_units: the units a text holds, as `sub_atom/5` and `sub_string/5` read them for a text of one-unit
#     code points (every unit is a code point here: `SIZEOF_WCHAR_T` is 4).
# Known differences of the port, pinned with their exact current answer:
#   * `wctobuffer` refuses a surrogate, a negative value and one above 0x10ffff (glibc's `wcrtomb` in a UTF-8 locale
#     refuses a surrogate; above 0x10ffff is the port's own bound, DIVERGES in pl-text.jl);
#   * `ui64toa` of a value with more than 20 digits (base 2) raises a `BoundsError`, where upstream writes before
#     its 21-byte buffer;
#   * `flip_shorts` of an odd `len` raises a `BoundsError`, where upstream swaps the byte after the range.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/os/pl-text.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"A canonical ISO Latin-1 text of the characters of `s` (every character at most 0xff)."
_s6_latin(s::String) =
    LK.PL_chars_t(UInt8[UInt8(c) for c in s], length(s), LK.ENC_ISO_LATIN_1, true)

"A canonical `ENC_WCHAR` text of the code points `cps`: native 4-byte units."
_s6_wide(cps::AbstractVector{<:Integer}) = LK.PL_chars_t(
    Vector{UInt8}(reinterpret(UInt8, UInt32.(cps))), length(cps), LK.ENC_WCHAR, true
)

"An `ENC_WCHAR` text of the 16-bit units `us` (the 2-byte `pl_wchar_t` of utf16_text_length), little endian."
function _s6_units16(us::AbstractVector{<:Integer})
    b = UInt8[]
    for u in us
        push!(b, UInt8(u & 0xff))
        push!(b, UInt8((u >> 8) & 0xff))
    end
    return LK.PL_chars_t(b, length(us), LK.ENC_WCHAR, true)
end

"An engine with one fresh term reference: `(db, t)`."
function _s6_engine()
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    return db, t
end

@testset "bufsize_text: the byte size of len units" begin
    mk(enc) = LK.PL_chars_t(UInt8[], 0, enc, false)
    # one byte per unit (pl-text.c: ENC_ISO_LATIN_1, ENC_ASCII, ENC_UTF8, ENC_UTF16BE, ENC_UTF16LE, ENC_ANSI)
    for enc in (
        LK.ENC_ISO_LATIN_1, LK.ENC_ASCII, LK.ENC_UTF8, LK.ENC_UTF16BE, LK.ENC_UTF16LE,
        LK.ENC_ANSI
    )
        @test LK.bufsize_text(mk(enc), 0) == 0
        @test LK.bufsize_text(mk(enc), 7) == 7
    end
    # four bytes per unit: sizeof(pl_wchar_t)
    @test LK.bufsize_text(mk(LK.ENC_WCHAR), 0) == 0
    @test LK.bufsize_text(mk(LK.ENC_WCHAR), 7) == 28
    # upstream's default branch is assert(0); the port raises an ErrorException
    @test_throws ErrorException LK.bufsize_text(mk(LK.ENC_OCTET), 1)
    @test_throws ErrorException LK.bufsize_text(mk(LK.ENC_UNKNOWN), 1)
end

@testset "utf16_text_length: code points of 16-bit units, a pair once" begin
    # no surrogate: the number of units
    @test LK.utf16_text_length(_s6_units16(Int[])) == 0
    @test LK.utf16_text_length(_s6_units16([0x61, 0x62, 0x63])) == 3
    # 'a', U+1F600 as D83D DE00, 'b': four units, three code points
    @test LK.utf16_text_length(_s6_units16([0x61, 0xD83D, 0xDE00, 0x62])) == 3
    # two pairs: four units, two code points
    @test LK.utf16_text_length(_s6_units16([0xD83D, 0xDE00, 0xD83D, 0xDE01])) == 2
    # a lead surrogate as the last unit: upstream steps over a unit past the end and counts it once
    @test LK.utf16_text_length(_s6_units16([0x61, 0xD800])) == 2
    # a trail surrogate alone is an ordinary unit
    @test LK.utf16_text_length(_s6_units16([0xDC00, 0x61])) == 2
    # upstream asserts ENC_WCHAR
    @test_throws AssertionError LK.utf16_text_length(_s6_latin("abc"))
end

@testset "ui64toa: digits, the NUL and the index of the NUL" begin
    function conv(v::UInt64, base::Int, pos::Int = 1, pad::Int = 0)
        out = fill(UInt8('z'), pad)
        r = LK.ui64toa(v, out, pos, base)
        return out, r
    end
    # one row per (value, base): the text is Julia's own conversion of the same value
    for (v, base) in (
        (UInt64(0), 10), (UInt64(7), 10), (UInt64(10), 10), (UInt64(255), 16),
        (UInt64(255), 10), (UInt64(8), 8), (UInt64(123456789), 10),
        (UInt64(0xdeadbeef), 16), (typemax(UInt64), 10), (typemax(UInt64), 16),
        (UInt64(8)^20 - 1, 8), (UInt64(1) << 40, 16)
    )
        out, r = conv(v, base)
        expect = string(v; base = base)
        @test String(out[1:(r - 1)]) == expect
        @test r == length(expect) + 1                   # the index of the NUL: upstream's pointer to the END
        @test out[r] == 0x00
        @test length(out) == r
    end
    # written at a position inside a longer buffer: the bytes before are kept, the NUL follows the digits
    out = fill(UInt8('z'), 6)
    r = LK.ui64toa(UInt64(4096), out, 3, 16)
    @test r == 7                                        # "1000" at 3..6, the NUL at 7: the buffer grew by one
    @test out == UInt8[UInt8('z'), UInt8('z'), UInt8('1'), UInt8('0'), UInt8('0'), UInt8('0'), 0x00]
    # pinned difference: base 2 of the largest value needs 64 digits, upstream's buffer holds 20 (BoundsError here)
    @test_throws BoundsError LK.ui64toa(typemax(UInt64), UInt8[], 1, 2)
end

@testset "globalSpaceRequirement: words of a string on the global stack" begin
    # ISO Latin-1: len = length+1 bytes; 2 + (len + 8) / 8 words (sizeof(word) == 8, integer division)
    @test LK.globalSpaceRequirement(_s6_latin("")) == 3        # len 1: 2 + 9/8
    @test LK.globalSpaceRequirement(_s6_latin("abcdefg")) == 4 # len 8: 2 + 16/8
    @test LK.globalSpaceRequirement(_s6_latin("abcdefgh")) == 4 # len 9: 2 + 17/8
    @test LK.globalSpaceRequirement(_s6_latin("abcdefghijklmno")) == 5 # len 16: 2 + 24/8
    # wide: len = (length+1)*4 bytes
    @test LK.globalSpaceRequirement(_s6_wide(Int[])) == 3      # len 4: 2 + 12/8
    @test LK.globalSpaceRequirement(_s6_wide([0x65e5])) == 4   # len 8: 2 + 16/8
    @test LK.globalSpaceRequirement(_s6_wide([0x61, 0x62, 0x63])) == 5     # len 16: 2 + 24/8
    @test LK.globalSpaceRequirement(_s6_wide(fill(0x65e5, 7))) == 7        # len 32: 2 + 40/8
end

@testset "utf8tobuffer and wctobuffer: the UTF-8 bytes of a code point" begin
    cps = Int[0x00, 0x41, 0x7f, 0x80, 0xe9, 0x7ff, 0x800, 0x65e5, 0xffff, 0x10000, 0x1f600, 0x10ffff]
    for c in cps
        expect = Vector{UInt8}(codeunits(string(Char(c))))      # Julia's UTF-8 of the same code point
        buf = UInt8[0x7a]
        @test LK.utf8tobuffer(c, buf) === nothing
        @test buf == vcat(UInt8[0x7a], expect)
        buf = UInt8[0x7a]
        @test LK.wctobuffer(c, buf) === true
        @test buf == vcat(UInt8[0x7a], expect)
    end
    # NUL: wcrtomb gives the one byte 0 (the C code calls wctobuffer(0, ...) to end a multibyte text)
    buf = UInt8[]
    @test LK.wctobuffer(0, buf) && buf == UInt8[0x00]
    # a character wcrtomb cannot represent: false, and nothing is appended (the port's bound, see the header)
    for c in Int[0xd800, 0xdbff, 0xdc00, 0xdfff, -1, 0x110000]
        buf = UInt8[0x7a]
        @test LK.wctobuffer(c, buf) === false
        @test buf == UInt8[0x7a]
    end
end

@testset "flip_shorts: swap the bytes of each 16-bit unit" begin
    v = UInt8[1, 2, 3, 4, 5, 6]
    LK.flip_shorts(v, 4)                                # only the first 4 bytes: two units
    @test v == UInt8[2, 1, 4, 3, 5, 6]
    LK.flip_shorts(v, 6)
    @test v == UInt8[1, 2, 3, 4, 6, 5]
    v = UInt8[1, 2, 3, 4]
    LK.flip_shorts(v, 0)                                # for(; s<e; ...) with e == s: nothing
    @test v == UInt8[1, 2, 3, 4]
    # a flip twice is the identity; a unit read after the flip has the other byte order
    v = UInt8[0x34, 0x12, 0x78, 0x56]
    before = reinterpret(UInt16, copy(v))
    LK.flip_shorts(v, 4)
    after = reinterpret(UInt16, copy(v))
    @test after == bswap.(before)
    LK.flip_shorts(v, 4)
    @test reinterpret(UInt16, copy(v)) == before
    # a view: the swap starts at the first element of the argument
    w = UInt8[9, 1, 2, 3, 4, 9]
    LK.flip_shorts(view(w, 2:5), 4)
    @test w == UInt8[9, 2, 1, 4, 3, 9]
    # pinned difference: an odd len reaches the byte past the range (upstream swaps it; here a BoundsError)
    @test_throws BoundsError LK.flip_shorts(UInt8[1, 2, 3], 3)
end

@testset "native_byte_order: UTF-16 in the host's order" begin
    # this host: the unit 0x0001 is stored low byte first on a little endian machine
    little = reinterpret(UInt16, UInt8[0x01, 0x00])[1] == 0x0001
    @test LK.native_byte_order(LK.ENC_UTF16LE) == little
    @test LK.native_byte_order(LK.ENC_UTF16BE) == !little
    for enc in (
        LK.ENC_UNKNOWN, LK.ENC_OCTET, LK.ENC_ASCII, LK.ENC_ISO_LATIN_1, LK.ENC_ANSI,
        LK.ENC_UTF8, LK.ENC_WCHAR
    )
        @test LK.native_byte_order(enc) === false
    end
end

@testset "PL_text_unit_offset: the unit offset of a code point index" begin
    # ISO Latin-1 "abc": a unit is a byte, a code point; index == length is allowed, past it is -1
    t = _s6_latin("abc")
    @test LK.PL_text_unit_offset(t, 0) == 0
    @test LK.PL_text_unit_offset(t, 2) == 2
    @test LK.PL_text_unit_offset(t, 3) == 3
    @test LK.PL_text_unit_offset(t, 4) == -1            # (size_t)-1
    @test LK.PL_text_unit_offset(_s6_latin(""), 0) == 0
    @test LK.PL_text_unit_offset(_s6_latin(""), 1) == -1
    # ENC_WCHAR: a unit is a 4-byte pl_wchar_t, a code point (SIZEOF_WCHAR_T 4)
    w = _s6_wide([0x61, 0x65e5, 0x62])
    @test LK.PL_text_unit_offset(w, 0) == 0
    @test LK.PL_text_unit_offset(w, 1) == 1
    @test LK.PL_text_unit_offset(w, 3) == 3
    @test LK.PL_text_unit_offset(w, 4) == -1
    # it agrees with PL_seek_text, whose result it is
    for i in 0:5
        @test LK.PL_text_unit_offset(w, i) == LK.PL_seek_text(w, i)
    end
end

@testset "PL_unify_text_units: units from an offset, as an atom, a string or a list" begin
    # ISO Latin-1 "abcde"
    t5 = _s6_latin("abcde")
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, t5, 1, 2, LK.PL_ATOM)
    @test lk_name(lk_answer(ld, t)) == :bc
    # the same term unifies again with the same units, and fails with other units
    @test LK.PL_unify_text_units(ld, t, t5, 1, 2, LK.PL_ATOM)
    @test !LK.PL_unify_text_units(ld, t, t5, 0, 2, LK.PL_ATOM)

    # one unit as an atom: the one-character atom (codeToAtom branch)
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, t5, 1, 1, LK.PL_ATOM)
    @test lk_name(lk_answer(ld, t)) == :b

    # a string
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, t5, 1, 3, LK.PL_STRING)
    @test lk_value(lk_answer(ld, t)) == "bcd"

    # the empty range, at the start and at the end: '' (offset+len == length is allowed)
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, t5, 0, 0, LK.PL_ATOM)
    @test lk_name(lk_answer(ld, t)) == Symbol("")
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, t5, 5, 0, LK.PL_ATOM)
    @test lk_name(lk_answer(ld, t)) == Symbol("")

    # beyond the end: false (offset + len > length), the term stays unbound
    db, t = _s6_engine()
    ld = db.ld
    @test !LK.PL_unify_text_units(ld, t, t5, 4, 2, LK.PL_ATOM)
    @test !LK.PL_unify_text_units(ld, t, t5, 3, 3, LK.PL_STRING)
    @test !LK.PL_unify_text_units(ld, t, t5, 6, 0, LK.PL_ATOM)

    # a code list
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, t5, 1, 2, LK.PL_CODE_LIST)
    lst = lk_answer(ld, t)
    @test lk_value(LK.child(lst, 2)) == 98                  # 'b'
    @test lk_value(LK.child(LK.child(lst, 3), 2)) == 99     # 'c'

    # ENC_WCHAR [a, U+65E5, b, U+1F600]: every unit is a code point
    w = _s6_wide([0x61, 0x65e5, 0x62, 0x1f600])
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, w, 1, 2, LK.PL_ATOM)
    @test lk_name(lk_answer(ld, t)) == Symbol("日b")
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, w, 1, 1, LK.PL_ATOM)
    @test lk_name(lk_answer(ld, t)) == Symbol("日")
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, w, 3, 1, LK.PL_STRING)
    @test lk_value(lk_answer(ld, t)) == "😀"
    db, t = _s6_engine()
    ld = db.ld
    @test LK.PL_unify_text_units(ld, t, w, 0, 4, LK.PL_STRING)
    @test lk_value(lk_answer(ld, t)) == "a日b😀"
    @test !LK.PL_unify_text_units(ld, t, w, 2, 3, LK.PL_ATOM)

    # a text that is not canonical is upstream's assert(text->canonical)
    nc = LK.PL_chars_t(UInt8[0x61], 1, LK.ENC_ISO_LATIN_1, false)
    @test_throws AssertionError LK.PL_unify_text_units(ld, t, nc, 0, 1, LK.PL_ATOM)
end
