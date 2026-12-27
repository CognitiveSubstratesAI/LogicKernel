# ORIGINAL: LK-ONLY — the Unicode classifier and case wrappers, the big-integer scanners and the text-to-term entries of pl-read.c (THR-A11). Expected values come from swipl 10.1.20 (queried, scripts in the agent scratchpad q.pl, q2.pl, q3.pl): `code_type/2` (prolog_var_start, prolog_atom_start, prolog_identifier_continue, digit/1, space) for the classifiers, `upcase_atom/2` and `downcase_atom/2` for the case maps, the number literals `X = 36'ZZZZZZZZZZZZZZZZ` etc. for the big integers (the values printed with write/1), `term_to_atom/2` for the terms read from a text. The simple titlecase rows come from UnicodeData (swipl has no titlecase predicate to query); `checkASCII` and the exception forms of PL_put_term_from_chars are hand-written from pl-read.c (the message term cannot be queried from swipl).
# allow-new-artifact: THR-A11, the test of PL_is_id_start/id_continue/uppercase/decimal/layout, PL_toupper/tolower/totitle, mpz_from_digits, scan_decimal_mpz, scan_number_mpz, the overflow path of scan_decimal/scan_number, PL_put_term_from_chars, PL_chars_to_term, PL_wchars_to_term and checkASCII (pl-read.c)
# test/core_lang/test_thr_a11_swipl.jl — what THR-A11 added, checked on the code:
#   * the five classifiers and three case maps over code points swipl answers for (ASCII `_` is left out: its category is the table's business);
#   * `mpz_from_digits`, `scan_decimal_mpz`, `scan_number_mpz` called directly (status, next index, `grouped`, the value, a non-ASCII zero);
#   * `scan_decimal` / `scan_number` at the Int64 boundary and past it, with digit groups, and `str_number` over the base prefixes;
#   * `PL_put_term_from_chars` (the number shortcut, the reader, `len`, the encoding flags, the exception forms), `PL_chars_to_term`, `PL_wchars_to_term`;
#   * `checkASCII` (the `non_ascii(Name, Type)` warning).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-read.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_a(name::Symbol) = lk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_a(name), args...])

const _GD = LK.PL_global_data{_P}()
const _LD = LK.PL_local_data{_P}(_GD)

_bytes(s::String) = Vector{UInt8}(codeunits(s))
# an EOS-terminated buffer, as upstream's scanners read
_z(s::String) = UInt8[codeunits(s); 0x00]

"The status, the term and whether an exception was pending after `PL_put_term_from_chars`."
function _from_chars(text::Vector{UInt8}; flags::UInt32=LK.REP_ISO_LATIN_1, len::Int=-1)
    ld = _LD
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    rc = LK.PL_put_term_from_chars(ld, t, flags, len, text)
    ans = lk_answer(ld, t)
    pending = LK.PL_exception(ld, 0) != 0
    pending && LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, fid)
    return rc, ans, pending
end

"The formal of an `error(Formal, _)` term as texts: its name and its first argument's."
function _formal(ex)::Tuple{String, String}
    f = LK.child(ex, 2)
    return LK.sym_text(LK.child(f, 1)), LK.sym_text(LK.child(f, 2))
end

@testset "THR-A11 the Unicode classifiers (swipl code_type/2 over the same tables)" begin
    # [code, id_start, id_continue, uppercase, decimal, layout] as swipl answers
    # (id_start = prolog_var_start or prolog_atom_start; id_continue = prolog_identifier_continue; uppercase = prolog_var_start;
    # decimal: from the rows below with atom_number/2, not code_type's digit/1; layout: pl-umap.c's `U_CAT_LAYOUT`, the reader's
    # blank, NOT code_type's space/0 (which answers yes for U+00A0 and U+2003 too). Queried: term_to_atom/2 on `f(<c>a)` reads
    # for U+0085, U+2028 and a space, and raises syntax_error(illegal_character) for U+00A0 and U+2003 (swipl 10.1.20)
    rows = [
        (UInt32('a'), true, true, false, false, false),
        (UInt32('A'), true, true, true, false, false),
        (UInt32('1'), false, true, false, true, false),
        (UInt32(' '), false, false, false, false, true),
        (UInt32('$'), false, false, false, false, false),
        (UInt32('('), false, false, false, false, false),
        (UInt32('é'), true, true, false, false, false),
        (UInt32('É'), true, true, true, false, false),
        (452, true, true, true, false, false),          # Ǆ
        (453, true, true, false, false, false),         # ǅ (titlecase: not uppercase)
        (454, true, true, false, false, false),         # ǆ
        (223, true, true, false, false, false),         # ß
        (1635, false, true, false, true, false),        # ٣ ARABIC-INDIC DIGIT THREE
        (2406, false, true, false, true, false),        # ० DEVANAGARI DIGIT ZERO
        (160, false, false, false, false, false),       # no-break space: not Pattern_White_Space
        (0x2003, false, false, false, false, false),    # em space: not Pattern_White_Space
        (0x85, false, false, false, false, true),       # NEXT LINE: Pattern_White_Space
        (0x2028, false, false, false, false, true),     # LINE SEPARATOR: Pattern_White_Space
        (10, false, false, false, false, true),         # newline
        (955, true, true, false, false, false),         # λ
        (923, true, true, true, false, false),          # Λ
        (304, true, true, true, false, false),          # İ
        (305, true, true, false, false, false),         # ı
        (688, true, true, false, false, false),         # ʰ MODIFIER LETTER SMALL H
        (1648, false, true, false, false, false),       # a combining mark: continues only
        (8255, false, true, false, false, false),       # ‿ UNDERTIE: continues only
        (8226, false, false, false, false, false),      # • BULLET
        (8551, true, true, false, false, false)        # Ⅷ ROMAN NUMERAL EIGHT (atom start)
    ]
    for (c, ids, idc, up, dec, lay) in rows
        c = Int(c)
        @test LK.PL_is_id_start(c) == ids
        @test LK.PL_is_id_continue(c) == idc
        @test LK.PL_is_uppercase(c) == up
        @test LK.PL_is_decimal(c) == dec
        @test LK.PL_is_layout(c) == lay
    end
    # decimal digits of any script: swipl's `atom_number/2` reads a one-character text of them as a number (code_type's digit/1 is
    # another table: it answers no for U+0663), a superscript two and a roman numeral are no digits (atom_number: no)
    for c in (49, 1635, 2406, 65297, 120782)               # 1 ٣ ० １ 𝟎
        @test LK.PL_is_decimal(c)
    end
    for c in (97, 178, 8544, 32)
        @test !LK.PL_is_decimal(c)
    end
    # the rows are not all one answer: each classifier says yes and no somewhere
    for k in 2:6
        @test any(r -> r[k], rows) && any(r -> !r[k], rows)
    end
end

@testset "THR-A11 PL_toupper / PL_tolower / PL_totitle (swipl upcase_atom)" begin
    # [code, upper, lower] from swipl's upcase_atom/2 and downcase_atom/2 (one character in, one out)
    rows = [
        (97, 65, 97), (65, 65, 97), (233, 201, 233), (201, 201, 233), (454, 452, 454),
        (453, 452, 454), (452, 452, 454), (223, 223, 223), (955, 923, 955), (923, 923, 955),
        (962, 931, 962), (963, 931, 963), (64257, 64257, 64257), (304, 304, 105),
        (305, 73, 305), (8115, 8124, 8115), (8124, 8124, 8115), (8567, 8551, 8567),
        (8551, 8551, 8567), (49, 49, 49), (95, 95, 95), (255, 376, 255), (181, 924, 181),
        (496, 496, 496), (66600, 66560, 66600), (66560, 66560, 66600)
    ]
    for (c, up, lo) in rows
        @test LK.PL_toupper(c) == up
        @test LK.PL_tolower(c) == lo
    end
    # titlecase: UnicodeData's simple titlecase mapping (a letter without one: its uppercase, a non-letter: itself)
    for (c, ti) in (
        (97, 65), (65, 65), (454, 453), (453, 453), (452, 453), (8115, 8124),
        (223, 223), (49, 49), (233, 201), (955, 923)
    )
        @test LK.PL_totitle(c) == ti
    end
end

@testset "THR-A11 mpz_from_digits (pl-read.c): the digits of a base, a bad digit" begin
    function mpz(s, base, neg)
        n = LK.number()
        rc = LK.mpz_from_digits(_bytes(s), base, neg, n)
        return rc, n
    end
    rc, n = mpz("123456789012345678901234567890", 10, false)
    @test rc == LK.NUM_OK && n.type === LK.V_MPZ
    @test n.mpz == big"123456789012345678901234567890"
    rc, n = mpz("123456789012345678901234567890", 10, true)
    @test rc == LK.NUM_OK && n.type === LK.V_MPZ
    @test n.mpz == -big"123456789012345678901234567890"
    rc, n = mpz("ffffffffffffffffff", 16, false)
    @test rc == LK.NUM_OK && n.mpz == big"4722366482869645213695"
    rc, n = mpz("zzzzzzzzzzzzzzzz", 36, false)
    @test rc == LK.NUM_OK && n.mpz == big"7958661109946400884391935"
    rc, n = mpz("zzzzzzzzzzzzzzzz", 36, true)
    @test rc == LK.NUM_OK && n.mpz == -big"7958661109946400884391935"
    rc, n = mpz("1" ^ 67, 2, false)
    @test rc == LK.NUM_OK && n.mpz == big"147573952589676412927"
    # a digit outside the base, and no digits, are an overflow status (mpz_set_str fails)
    @test mpz("12g", 16, false)[1] == LK.NUM_IOVERFLOW
    @test mpz("z", 10, false)[1] == LK.NUM_IOVERFLOW
    @test mpz("102", 2, false)[1] == LK.NUM_IOVERFLOW
    @test mpz("", 10, false)[1] == LK.NUM_IOVERFLOW
    @test mpz("8", 8, true)[1] == LK.NUM_IOVERFLOW
end

@testset "THR-A11 scan_decimal_mpz (pl-read.c): value, next index, grouped" begin
    ascii_zero = Int('0')
    function sd(s; neg=false, grouped=false, zero_code=ascii_zero)
        n = LK.number()
        rc, nx, g = LK.scan_decimal_mpz(_z(s), 1, zero_code, neg, n, grouped)
        return rc, nx, g, n
    end
    rc, nx, g, n = sd("1000000000000000000000x")
    @test rc == LK.NUM_OK && nx == 23 && !g && n.type === LK.V_MPZ && n.mpz == big"10"^21
    rc, nx, g, n = sd("1000000000000000000000x"; neg=true)
    @test rc == LK.NUM_OK && nx == 23 && n.mpz == -big"10"^21
    # digit groups: ' ' and '_' separators, as swipl reads 1 000 000 … and 1_000_000 …
    rc, nx, g, n = sd("1 000 000 000 000 000 000 000x")
    @test rc == LK.NUM_OK && nx == 30 && g && n.mpz == big"10"^21
    rc, nx, g, n = sd("1_000_000_000_000_000_000_000x")
    @test rc == LK.NUM_OK && nx == 30 && g && n.mpz == big"10"^21
    # a separator not followed by a digit ends the number before it
    rc, nx, g, n = sd("1000000000000000000000 x")
    @test rc == LK.NUM_OK && nx == 23 && !g && n.mpz == big"10"^21
    # `grouped` is the flag so far: true in stays true
    rc, nx, g, n = sd("1000000000000000000000x"; grouped=true)
    @test g
    # a non-ASCII zero (ARABIC-INDIC DIGITS: zero is U+0660; each digit two bytes)
    rc, nx, g, n = sd("٣" ^ 20 * "x"; zero_code=Int(0x660))      # `zero` is upstream's `int`: an Int, not the UInt16 literal
    @test rc == LK.NUM_OK && nx == 41 && n.mpz == parse(BigInt, "3" ^ 20)
end

@testset "THR-A11 scan_number_mpz (pl-read.c): bases, separators, next index" begin
    function sn(s, base; neg=false)
        n = LK.number()
        rc, nx = LK.scan_number_mpz(_z(s), 1, neg, base, n)
        return rc, nx, n
    end
    rc, nx, n = sn("ffffffffffffffffffx", 16)
    @test rc == LK.NUM_OK && nx == 19 && n.type === LK.V_MPZ
    @test n.mpz == big"4722366482869645213695"
    rc, nx, n = sn("ffffffffffffffffffx", 16; neg=true)
    @test rc == LK.NUM_OK && n.mpz == -big"4722366482869645213695"
    rc, nx, n = sn("ffff_ffff_ffff_ffff_ffffx", 16)
    @test rc == LK.NUM_OK && nx == 25 && n.mpz == big"2"^80 - 1
    rc, nx, n = sn("12 345 678 901 234 567 890 123x", 10)
    @test rc == LK.NUM_OK && nx == 31 && n.mpz == big"12345678901234567890123"
    # a space is a separator for bases up to 10 only (skip_digit_separator)
    rc, nx, n = sn("ffff ffffx", 16)
    @test rc == LK.NUM_OK && nx == 5 && n.mpz == big"65535"
    rc, nx, n = sn("zzzzzzzzzzzzzzzz", 36)
    @test rc == LK.NUM_OK && nx == 17 && n.mpz == big"7958661109946400884391935"
    rc, nx, n = sn("1" ^ 70 * "2", 2)
    @test rc == LK.NUM_OK && nx == 71 && n.mpz == big"2"^70 - 1
    rc, nx, n = sn("7777777777777777777777777", 8)
    @test rc == LK.NUM_OK && nx == 26 && n.mpz == big"8"^25 - 1
end

@testset "THR-A11 scan_decimal / scan_number: the Int64 boundary and past it" begin
    function dec(s; neg=false)
        n = LK.number()
        rc, nx, g = LK.scan_decimal(_z(s), 1, Int('0'), neg, n)
        return rc, nx, g, n
    end
    rc, nx, g, n = dec("9223372036854775807x")
    @test rc == LK.NUM_OK && nx == 20 && n.type === LK.V_INTEGER && n.i == typemax(Int64)
    rc, nx, g, n = dec("9223372036854775808x")
    @test rc == LK.NUM_OK && nx == 20 && n.type === LK.V_MPZ
    @test n.mpz == big"9223372036854775808"
    rc, nx, g, n = dec("9223372036854775808x"; neg=true)
    @test rc == LK.NUM_OK && nx == 20 && n.type === LK.V_INTEGER && n.i == typemin(Int64)
    rc, nx, g, n = dec("9223372036854775809x"; neg=true)
    @test rc == LK.NUM_OK && nx == 20 && n.type === LK.V_MPZ
    @test n.mpz == -big"9223372036854775809"
    rc, nx, g, n = dec("18446744073709551616x")
    @test rc == LK.NUM_OK && nx == 21 && n.mpz == big"18446744073709551616"
    rc, nx, g, n = dec("123456789012345678901234567890x")
    @test rc == LK.NUM_OK && nx == 31 && !g && n.mpz == big"123456789012345678901234567890"
    # groups before the overflow, and after it, both count as grouped; the value is the whole number
    rc, nx, g, n = dec("9 223 372 036 854 775 808x")
    @test rc == LK.NUM_OK && nx == 26 && g && n.mpz == big"9223372036854775808"
    rc, nx, g, n = dec("9223372036854775808 000000x")
    @test rc == LK.NUM_OK && nx == 27 && g && n.mpz == big"9223372036854775808000000"
    rc, nx, g, n = dec("1_000_000_000_000_000_000_000_000x")
    @test rc == LK.NUM_OK && nx == 34 && g && n.mpz == big"10"^24
    # no digit at the start
    @test dec("x")[1] == LK.NUM_ERROR

    function num(s, base; neg=false)
        n = LK.number()
        rc, nx = LK.scan_number(_z(s), 1, neg, base, n)
        return rc, nx, n
    end
    rc, nx, n = num("7fffffffffffffffx", 16)
    @test rc == LK.NUM_OK && nx == 17 && n.type === LK.V_INTEGER && n.i == typemax(Int64)
    rc, nx, n = num("8000000000000000x", 16)
    @test rc == LK.NUM_OK && nx == 17 && n.type === LK.V_MPZ
    @test n.mpz == big"9223372036854775808"
    rc, nx, n = num("8000000000000000x", 16; neg=true)
    @test rc == LK.NUM_OK && n.type === LK.V_INTEGER && n.i == typemin(Int64)
    rc, nx, n = num("8000000000000001x", 16; neg=true)
    @test rc == LK.NUM_OK && nx == 17 && n.type === LK.V_MPZ
    @test n.mpz == -big"9223372036854775809"
    rc, nx, n = num("1_ffff_ffff_ffff_ffffx", 16)
    @test rc == LK.NUM_OK && nx == 22 && n.mpz == big"36893488147419103231"
    rc, nx, n = num("ffffffffffffffffffx", 16)
    @test rc == LK.NUM_OK && nx == 19 && n.mpz == big"4722366482869645213695"
    @test num("x", 16)[1] == LK.NUM_ERROR
end

@testset "THR-A11 numbers through str_number past Int64 (swipl: same values)" begin
    # [text, value] — each value is what swipl 10.1.20 prints for `X = <text>`
    rows = [
        ("123456789012345678901234567890", big"123456789012345678901234567890"),
        ("-9223372036854775809", big"-9223372036854775809"),
        ("18446744073709551616", big"18446744073709551616"),
        ("1 000 000 000 000 000 000 000", big"10"^21),
        ("1_000_000_000_000_000_000_000", big"10"^21),
        ("1_000_000_000_000_000_000_000_000", big"10"^24),
        ("1 000 000 000 000 000 000 000 000", big"10"^24),
        ("12345678901234567890123 456", big"12345678901234567890123456"),
        ("36'ZZZZZZZZZZZZZZZZ", big"7958661109946400884391935"),
        ("16'ffffffffffffffffff", big"4722366482869645213695"),
        ("-16'ffffffffffffffffff", big"-4722366482869645213695"),
        ("0xffffffffffffffffff", big"4722366482869645213695"),
        ("-0xffffffffffffffffff", big"-4722366482869645213695"),
        ("0b" * "1" ^ 67, big"147573952589676412927"),
        ("0b1" * "_1111" ^ 16, big"36893488147419103231"),
        ("0o7777777777777777777777777", big"37778931862957161709567"),
        ("0x1_ffff_ffff_ffff_ffff", big"36893488147419103231"),
        ("9223372036854775807", big"9223372036854775807"),
        ("9223372036854775808", big"9223372036854775808"),
        ("-9223372036854775808", big"-9223372036854775808"),
        ("0x7fffffffffffffff", big"9223372036854775807"),
        ("0x8000000000000000", big"9223372036854775808"),
        ("-0x8000000000000000", big"-9223372036854775808"),
        ("-0x8000000000000001", big"-9223372036854775809"),
        ("0'1", big"49")
    ]
    for (text, v) in rows
        b = _z(text)
        n = LK.number()
        rc, e = LK.str_number(_LD, b, 1, n, UInt32(0))
        @test rc == LK.NUM_OK
        # the whole text, up to the EOS
        @test e == length(b)
        got = if n.type === LK.V_INTEGER
            BigInt(n.i)
        elseif n.type === LK.V_MPZ
            n.mpz
        else
            nothing
        end
        @test got == v
    end
end

@testset "THR-A11 PL_put_term_from_chars: the number shortcut and the reader" begin
    # numbers (the shortcut: first byte a digit or '-', last a digit)
    for (text, v) in (
        ("12", 12), ("-12", -12), ("0'1", 49), ("1.5e3", 1500.0),
        ("123456789012345678901234567890", big"123456789012345678901234567890"),
        ("-9223372036854775809", big"-9223372036854775809"),
        ("1 000 000 000 000 000 000 000", big"10"^21),
        ("0xffffffffffffffffff", big"4722366482869645213695")
    )
        rc, ans, pending = _from_chars(_bytes(text))
        @test rc
        @test !pending
        @test LK.kind(ans) === LK.GND
        @test lk_value(ans) == v
    end
    # the reader: `0'a` ends in a letter, `- 12` has a blank after the sign (swipl term_to_atom: 97 and -(12))
    rc, ans, _ = _from_chars(_bytes("0'a"))
    @test rc && LK.kind(ans) === LK.GND && lk_value(ans) == 97
    rc, ans, _ = _from_chars(_bytes("- 12"))
    @test rc && LK.nchildren(ans) == 2 && LK.sym_text(LK.child(ans, 1)) == "-"
    @test lk_value(LK.child(ans, 2)) == 12
    # a term, variables shared as written
    rc, ans, _ = _from_chars(_bytes("foo(X, bar, X)"))
    @test rc && LK.nchildren(ans) == 4 && LK.sym_text(LK.child(ans, 1)) == "foo"
    @test LK.kind(LK.child(ans, 2)) === LK.VAR
    @test lk_eq(LK.child(ans, 2), LK.child(ans, 4))
    @test LK.sym_text(LK.child(ans, 3)) == "bar"
    # a text that is not a whole number falls to the reader and is an error there ("12abc": operator expected)
    rc, ans, pending = _from_chars(_bytes("12abc"))
    @test !rc
    # without CVT_EXCEPTION the exception is the term
    @test !pending
    @test _formal(ans) == ("syntax_error", "operator_expected")
    # a number that stops before the end of the text is no number: "1x2" is read as a term and is an error
    # (the shortcut needs str_number to end exactly at the end of the text)
    rc, ans, pending = _from_chars(_bytes("1x2"))
    @test !rc
    @test !pending
    @test LK.sym_text(LK.child(LK.child(ans, 2), 1)) == "syntax_error"
    # `len` cuts the text: 12 of "12345"; an over-long len is cut to the text
    rc, ans, _ = _from_chars(_bytes("12345"); len=2)
    @test rc && lk_value(ans) == 12
    rc, ans, _ = _from_chars(_bytes("12345"); len=99)
    @test rc && lk_value(ans) == 12345
    rc, ans, _ = _from_chars(_bytes("foo(1, 2)"); len=3)
    @test rc && LK.sym_text(ans) == "foo"
end

@testset "THR-A11 PL_put_term_from_chars: the encoding flags and CVT_EXCEPTION" begin
    # ISO Latin-1: the byte 0xE9 is é; UTF-8 (REP_UTF8) and the locale's multibyte (REP_MB): é is C3 A9 under C.utf8
    rc, ans, _ = _from_chars(UInt8[0xe9])
    @test rc && LK.sym_text(ans) == "é"
    rc, ans, _ = _from_chars(_bytes("é"); flags=LK.REP_UTF8)
    @test rc && LK.sym_text(ans) == "é"
    rc, ans, _ = _from_chars(_bytes("foo(É, é, λ)"); flags=LK.REP_UTF8)
    @test rc && LK.nchildren(ans) == 4 && LK.kind(LK.child(ans, 2)) === LK.VAR
    @test LK.sym_text(LK.child(ans, 3)) == "é" && LK.sym_text(LK.child(ans, 4)) == "λ"
    LK.ansi_locale_init()
    old, _ = LK._libc_setlocale(LK.LC_CTYPE, nothing)
    LK._libc_setlocale(LK.LC_CTYPE, "C.utf8")
    rc, ans, _ = _from_chars(_bytes("λ"); flags=LK.REP_MB)
    old === nothing || LK._libc_setlocale(LK.LC_CTYPE, old)
    @test rc && LK.sym_text(ans) == "λ"
    @test LK.REP_MB == 0x00200000 && LK.REP_ISO_LATIN_1 == 0x00000000
    @test LK.REP_MB != LK.REP_UTF8
    # CVT_EXCEPTION raises the syntax error instead of putting it in the term
    rc, ans, pending = _from_chars(_bytes("12abc"); flags=LK.CVT_EXCEPTION)
    @test !rc
    @test pending
    # the source location is what it was before the read
    ld = _LD
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    old = ld.read_source
    @test LK.PL_put_term_from_chars(ld, t, LK.REP_ISO_LATIN_1, -1, _bytes("foo(a,\n b)"))
    @test ld.read_source === old
    LK.PL_close_foreign_frame(ld, fid)
end

_wide(s::String) = UInt32.(collect(s))                          # a `wchar_t *`

@testset "THR-A11 PL_chars_to_term and PL_wchars_to_term" begin
    ld = _LD
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, _bytes("foo(X, bar)"), t)
    ans = lk_answer(ld, t)
    @test LK.nchildren(ans) == 3 && LK.sym_text(LK.child(ans, 1)) == "foo"
    @test LK.sym_text(LK.child(ans, 3)) == "bar"
    @test LK.kind(LK.child(ans, 2)) === LK.VAR
    # ISO Latin-1 text: the byte 0xE9 is the atom é (not a UTF-8 start byte)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, UInt8[0xe9], t)
    @test LK.sym_text(lk_answer(ld, t)) == "é"
    # a number
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, _bytes("-12"), t)
    @test lk_value(lk_answer(ld, t)) == -12
    # a syntax error: false, the exception term in `t`, nothing pending
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_chars_to_term(ld, _bytes("foo(X,"), t)
    @test _formal(lk_answer(ld, t)) == ("syntax_error", "end_of_clause")
    @test LK.PL_exception(ld, 0) == 0
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_chars_to_term(ld, _bytes("foo bar"), t)
    @test _formal(lk_answer(ld, t)) == ("syntax_error", "operator_expected")
    # wide text: code points above Latin-1; an uppercase letter starts a variable
    t = LK.PL_new_term_ref(ld)
    old = ld.read_source
    @test LK.PL_wchars_to_term(ld, _wide("foo(é, 'λ', Λx)"), t)
    ans = lk_answer(ld, t)
    @test LK.nchildren(ans) == 4 && LK.sym_text(LK.child(ans, 2)) == "é"
    @test LK.sym_text(LK.child(ans, 3)) == "λ"
    @test LK.kind(LK.child(ans, 4)) === LK.VAR
    @test ld.read_source === old
    t = LK.PL_new_term_ref(ld)
    # no number shortcut here: the reader reads it
    @test LK.PL_wchars_to_term(ld, _wide("12"), t)
    @test lk_value(lk_answer(ld, t)) == 12
    t = LK.PL_new_term_ref(ld)
    # `wcslen`: the text ends at the first zero; a character outside the BMP is one wide character
    @test LK.PL_wchars_to_term(ld, _wide("a\0 b"), t)
    @test LK.sym_text(lk_answer(ld, t)) == "a"
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_wchars_to_term(ld, _wide("'\U1F600'"), t)
    @test LK.sym_text(lk_answer(ld, t)) == "\U1F600"
    t = LK.PL_new_term_ref(ld)
    @test !LK.PL_wchars_to_term(ld, _wide("foo bar"), t)
    @test _formal(lk_answer(ld, t)) == ("syntax_error", "operator_expected")
    @test LK.PL_exception(ld, 0) == 0
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "THR-A11 checkASCII (pl-read.c:3665): the non_ascii(Name, Type) warning" begin
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    lk_install_message_collector!(gd, ld)
    lk_take_messages!(ld)
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    fid = LK.PL_open_foreign_frame(ld)
    # an ASCII name: true, nothing printed (0x7f is still ASCII)
    @test LK.checkASCII(ld, _bytes("abc"), "atom")
    @test LK.checkASCII(ld, UInt8[0x7f], "atom")
    @test LK.checkASCII(ld, UInt8[], "atom")
    @test isempty(lk_take_messages!(ld))
    # a byte of 128 or more: one warning, the name as ISO Latin-1 text, the type an atom
    @test LK.checkASCII(ld, UInt8[0x63, 0x61, 0x66, 0xe9, 0x80], "atom")
    msgs = lk_take_messages!(ld)
    @test length(msgs) == 1
    @test msgs[1][1] === :warning
    @test lk_eq(msgs[1][2], _c(:non_ascii, _a(Symbol("café\u0080")), _a(:atom)))
    @test LK.checkASCII(ld, UInt8[0x80], "variable")
    msgs = lk_take_messages!(ld)
    @test length(msgs) == 1
    @test lk_eq(msgs[1][2], _c(:non_ascii, _a(Symbol("\u0080")), _a(:variable)))
    LK.PL_discard_foreign_frame(ld, fid)
end
