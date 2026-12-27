# ORIGINAL: the unit test of the OS2 ports: pl-os.c (`isNetBIOSChar`, `isDriveRelativePath`, `free_tmp_symbol`, `matchName`), in
# src/os/pl-os.jl. None of the four has a Prolog-visible answer swipl can be asked for: `isNetBIOSChar` and `matchName` are branches
# the Unix build does not compile (O_NETBIOS; no putenv), `isDriveRelativePath` is a static inline and `free_tmp_symbol` a table's
# destructor. The values are therefore the C text's own, read at the pin 18168e629eab (pl-os.c), written by hand.
# test/core_lang/test_os2_rows.jl — NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the registry of temporary files lives in the global data built on the term layer: src/os/pl-os.jl, src/pl-global.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _O2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "pl-os.c isNetBIOSChar" begin
    @test LK.isNetBIOSChar(Int('a'))
    @test LK.isNetBIOSChar(Int('Z'))
    @test LK.isNetBIOSChar(Int('-'))
    @test LK.isNetBIOSChar(Int(' '))
    @test !LK.isNetBIOSChar(0)                                      # the NUL ends a C string
    for c in ('\\', '/', '*', '?', '<', '>', '|', '.')              # the eight characters the C text names
        @test !LK.isNetBIOSChar(Int(c))
    end
end

@testset "pl-os.c isDriveRelativePath" begin
    @test !LK.isDriveRelativePath("/usr/lib")                       # a `/...` name is absolute on Unix
    @test !LK.isDriveRelativePath("/")
    @test !LK.isDriveRelativePath("lib/x")                          # no separator first
    @test !LK.isDriveRelativePath("")                               # p[0] is the NUL
    @test !LK.isDriveRelativePath("\\x")                            # the backslash is a separator only under O_XOS
end

@testset "pl-os.c free_tmp_symbol" begin
    gd = LK.setupProlog(_O2)
    mktempdir() do d
        f = joinpath(d, "swipl_os2_registered")
        touch(f)
        gd.os_tmp_files[f] = LK.TMP_FILE
        @test isfile(f)
        @test LK.free_tmp_symbol(f, LK.TMP_FILE) === nothing
        @test !ispath(f)                                            # the file is removed
        @test haskey(gd.os_tmp_files, f)                            # the destructor does not edit the table: clearHTable does
        @test LK.free_tmp_symbol(f, LK.TMP_FILE) === nothing        # a file already gone is not an error
    end
end

@testset "pl-os.c matchName" begin
    @test LK.matchName("PATH=/bin:/usr/bin", "PATH") == "/bin:/usr/bin"
    @test LK.matchName("PATH=", "PATH") == ""                       # *e == '=': the empty value
    @test LK.matchName("PATH", "PATH") == ""                        # *e == EOS: the pointer at the terminator
    @test LK.matchName("PATHX=1", "PATH") === nothing               # the entry's name is longer
    @test LK.matchName("PAT=1", "PATH") === nothing                 # the entry's name is shorter
    @test LK.matchName("HOME=/x", "PATH") === nothing
    @test LK.matchName("PATH=a=b", "PATH") == "a=b"                 # only the first '=' ends the name
    @test LK.matchName("=x", "") == "x"                             # the empty name matches an entry that starts with '='
    @test LK.matchName("", "") == ""
    @test LK.matchName("", "A") === nothing
end

# ── pl-text.c (src/os/pl-text.jl) ─────────────────────────────────────────────────────────────────────────────────────────────
# The unification rows read the term back through `PL_get_text`, whose text for an atom or a string is UTF-8 (`text_string`).
# `PL_unify_text_units` and `PL_text_unit_offset` are not Prolog-visible (the pin's callers are C: pl-funct.c's sub_text, the
# string_code and sub_string family); the expected values are the C text's own, by hand, with a four-byte `ENC_WCHAR`
# where upstream's `wchar_t` is four bytes (Linux).

_o2_latin1(s::Vector{UInt8}) = LK.PL_chars_t(copy(s), length(s), LK.ENC_ISO_LATIN_1, true)
_o2_wide(cps::Vector{UInt32}) =
    LK.PL_chars_t(Vector{UInt8}(reinterpret(UInt8, cps)), length(cps), LK.ENC_WCHAR, true)

function _o2_unified(text::LK.PL_chars_t, offset::Int, len::Int, type::Int)
    gd = LK.PL_global_data{_O2}()
    ld = LK.PL_local_data{_O2}(gd)
    t = LK.PL_new_term_ref(ld)
    LK.PL_unify_text_units(ld, t, text, offset, len, type) || return nothing
    got = LK.PL_get_text(ld, t, LK.CVT_ATOM | LK.CVT_STRING)
    return got === nothing ? :other : LK.text_string(got)
end

@testset "pl-text.c PL_unify_text_units" begin
    latin = _o2_latin1(UInt8[0x68, 0xe9, 0x6c, 0x6c, 0x6f])         # "héllo"
    @test _o2_unified(latin, 1, 3, LK.PL_STRING) == "éll"
    @test _o2_unified(latin, 1, 3, LK.PL_ATOM) == "éll"
    @test _o2_unified(latin, 2, 3, LK.PL_STRING) == "llo"           # offset+len == length is in range
    @test _o2_unified(latin, 3, 3, LK.PL_STRING) === nothing        # offset+len > length: false
    @test _o2_unified(latin, 6, 0, LK.PL_STRING) === nothing        # offset beyond the end
    @test _o2_unified(latin, 5, 0, LK.PL_STRING) == ""              # an empty range at the end
    @test _o2_unified(latin, 1, 1, LK.PL_ATOM) == "é"               # one unit as an atom: codeToAtom
    wide = _o2_wide(UInt32[0x61, 0x101, 0x62, 0x1F600])             # a, a-macron, b, a smiley: 4 units
    @test _o2_unified(wide, 1, 2, LK.PL_STRING) == "āb"
    @test _o2_unified(wide, 3, 1, LK.PL_ATOM) == "\U1F600"
    @test _o2_unified(wide, 0, 4, LK.PL_ATOM) == "aāb\U1F600"
    @test _o2_unified(wide, 2, 3, LK.PL_ATOM) === nothing
    @test _o2_unified(wide, 5, 0, LK.PL_ATOM) === nothing
end

@testset "pl-text.c PL_text_unit_offset" begin
    latin = _o2_latin1(UInt8[0x68, 0xe9, 0x6c, 0x6c, 0x6f])
    @test LK.PL_text_unit_offset(latin, 0) == 0
    @test LK.PL_text_unit_offset(latin, 3) == 3
    @test LK.PL_text_unit_offset(latin, 5) == 5                     # the index may be the length
    @test LK.PL_text_unit_offset(latin, 6) == -1                    # beyond the end: (size_t)-1
    wide = _o2_wide(UInt32[0x61, 0x101, 0x62, 0x1F600])
    @test LK.PL_text_unit_offset(wide, 2) == 2
    @test LK.PL_text_unit_offset(wide, 4) == 4
    @test LK.PL_text_unit_offset(wide, 5) == -1
    @test LK.PL_text_unit_offset(_o2_latin1(UInt8[]), 0) == 0
    @test LK.PL_text_unit_offset(_o2_latin1(UInt8[]), 1) == -1
end

_o2_utf16(units::Vector{UInt16}) =
    LK.PL_chars_t(
        Vector{UInt8}(reinterpret(UInt8, units)), length(units), LK.ENC_WCHAR, true
    )

@testset "pl-text.c utf16_text_length" begin
    @test LK.utf16_text_length(_o2_utf16(UInt16[])) == 0
    @test LK.utf16_text_length(_o2_utf16(UInt16[0x61, 0x62, 0x63])) == 3
    @test LK.utf16_text_length(_o2_utf16(UInt16[0x61, 0xD83D, 0xDE00, 0x62])) == 3  # a pair counts once
    @test LK.utf16_text_length(_o2_utf16(UInt16[0xD83D, 0xDE00, 0xD83D, 0xDE01])) == 2
    @test LK.utf16_text_length(_o2_utf16(UInt16[0xDE00, 0x61])) == 2                # a trail alone is a unit
    @test LK.utf16_text_length(_o2_utf16(UInt16[0x61, 0xD83D])) == 2                # a lead at the end: counted, `s++` past `e`
end

@testset "pl-text.c wctobuffer" begin
    old, _ = LK._libc_setlocale(LK.LC_CTYPE, nothing)
    try
        LK.ansi_locale_init()                               # before the row's locale: the first use sets it from the environment
        LK._libc_setlocale(LK.LC_CTYPE, "C.utf8")
        b = UInt8[]
        st = zeros(UInt8, LK.MBSTATE_BYTES)
        @test LK.wctobuffer(Int('a'), st, b) && b == UInt8[0x61]
        @test LK.wctobuffer(Int(0xe9), st, b) && b == UInt8[0x61, 0xc3, 0xa9]    # appends: two bytes
        @test LK.wctobuffer(Int(0x20ac), st, b) && b[4:end] == UInt8[0xe2, 0x82, 0xac]
        @test LK.wctobuffer(Int(0x1F600), st, b) &&
            b[7:end] == UInt8[0xf0, 0x9f, 0x98, 0x80]
        n = length(b)
        @test !LK.wctobuffer(Int(0xD800), st, b) && length(b) == n               # a surrogate cannot be represented
        @test !LK.wctobuffer(-1, st, b) && length(b) == n
        z = UInt8[]
        @test LK.wctobuffer(0, zeros(UInt8, LK.MBSTATE_BYTES), z) && z == UInt8[0x00]   # wcrtomb(0) stores the NUL
    finally
        old === nothing || LK._libc_setlocale(LK.LC_CTYPE, old)
    end
end
