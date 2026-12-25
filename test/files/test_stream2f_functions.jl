# ORIGINAL: white-box rows for the pl-stream.c PRINTF section ported by STREAM2-F (src/os/pl-stream.jl); upstream tests its streams through Prolog (tests/files).
# test/files/test_stream2f_functions.jl — Svfprintf (flags, width, precision, `*`, %c %p %d %i %o %u %x %X %f %e %E %g %G %s
# with %Ls %Us %Ws, the backslash escape, the unknown conversion), Sfprintf, SfprintfX, Sprintf, Svprintf, Svsprintf, Ssprintf,
# Svsnprintf, Ssnprintf, SsnprintfX, Svdprintf, Sdprintf, SdprintfX.
# THE EXPECTED VALUES are hand-written from pl-stream.c at the pin 18168e629eab (`git show 18168e629eab:src/os/pl-stream.c`,
# lines 2415-2985; the line of each function is in its testset's name), from C's printf rules for the conversions that
# `snprintf` does there. swipl is not asked: a row calls a C function with its C arguments and reads its C result and the
# bytes it wrote, which a Prolog query does not show. A value marked "GUESS" is the port's choice or my reading of C where the C
# text does not decide (`assert(0)` compiled out, glibc's `nan`, the flush of an unbuffered Julia IO).
# EXCEPTION: the `%As` rows (pl-write.c writeAtomText) are `writeq` of swipl 10.1.20 (the pin), asked in a Prolog query.
# TERM TYPES PER CHUNK: REFERENCE — the stream layer's functions over no term (src/os/pl-stream.jl); every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
using Test, LogicKernel
const LK = LogicKernel

"A buffer stream with room for `n` bytes (output, UTF-8)."
_s2f_buf(n::Int=256)::LK.IOSTREAM = LK.Sopen_buffer(zeros(UInt8, n), n)

"The text written to the buffer stream `s` so far."
_s2f_text(s::LK.IOSTREAM)::String = String(s.mem[1:(s.bufp - 1)])

"`Svfprintf` of `fm` with `args` into a fresh buffer stream: `(result, text)`."
function _s2f(fm::Union{String, Vector{UInt8}}, args::LK.SvaArg...)::Tuple{Int, String}
    s = _s2f_buf()
    rc = LK.Svfprintf(s, fm, LK.SvaArg[args...])
    return (rc, _s2f_text(s))
end

"A text stream over the new IOBuffer `io`, as `Sopen_julia_io` makes it."
function _s2f_io(; nbuf::Bool=false)::Tuple{LK.IOSTREAM, IOBuffer}
    io = IOBuffer()
    s = LK.Sopen_julia_io(io, "w", false)::LK.IOSTREAM
    if nbuf
        s.flags = (s.flags & ~LK.SIO_FBUF) | LK.SIO_NBUF
    end
    return (s, io)
end

@testset "Svfprintf (pl-stream.c:2516): plain text, %%, the backslash, the unknown conversion, the result is the characters" begin
    @test _s2f("abc") == (3, "abc")
    @test _s2f("") == (0, "")
    @test _s2f("100%%") == (4, "100%")
    @test _s2f("a\\%b") == (3, "a%b")                 # `\` then any byte: the byte, escape consumed (pl-stream.c:2824)
    @test _s2f("a\\") == (2, "a\\")                   # a trailing `\` has no fm[1]: written as it is
    @test _s2f("a%qb") == (2, "ab")                   # no case for q: an empty field, the `q` consumed, no argument taken
    @test _s2f("%5q") == (5, "     ")                 # the empty field is padded: has_arg1, w = 0
    @test _s2f("ab%") == (2, "ab")                    # a `%` at the end: an empty field
    @test _s2f("%A") == (0, "")                       # `A` at the end of the format is no `%As`
    @test _s2f("%Ax") == (1, "x")                     # `A` without `s` is an unknown conversion
    @test _s2f(UInt8[0x61, 0x25, 0x64, 0x00, 0x7a], Int64(5)) == (2, "a5")   # the format is read to its first 0 byte
    @test _s2f("é") == (-1, "")                        # a byte >= 0x80 is a negative `char`: Sputcode fails (x86-64 `char`: GUESS on other targets)
    s = _s2f_buf()
    @test LK.Svfprintf(s, "é", LK.SvaArg[]) == -1
    @test LK.Sferror(s) != 0
    args = LK.SvaArg[Int64(1), "x"]
    s = _s2f_buf()
    @test LK.Svfprintf(s, "%d%s", args) == 2
    @test length(args) == 2                           # the caller's list is a copy: not consumed
    # a DOS text stream: the characters passed are counted, not the bytes written
    s = _s2f_buf()
    s.flags |= LK.SIO_TEXT
    s.newline = LK.SIO_NL_DOS
    @test LK.Svfprintf(s, "a\n", LK.SvaArg[]) == 2
    @test _s2f_text(s) == "a\r\n"
end

@testset "Svfprintf: %d %i %u %o %x %X, the int_type (pl-stream.c:2664) and `%#`" begin
    @test _s2f("%d", 42) == (2, "42")
    @test _s2f("%i", -7) == (2, "-7")
    @test _s2f("%d", 0) == (1, "0")
    @test _s2f("%d", Int64(2)^32 + 5) == (1, "5")                       # INT_INT: va_arg(int) is the low 32 bits
    @test _s2f("%ld", Int64(2)^32 + 5) == (10, "4294967301")             # INT_LONG
    @test _s2f("%lld", Int64(2)^32 + 5) == (10, "4294967301")            # INT_LONG_LONG
    @test _s2f("%zd", Int64(2)^32 + 5) == (10, "4294967301")             # INT_SIZE_T
    @test _s2f("%td", -3) == (2, "-3")                                  # INT_PTRDIFF_T
    @test _s2f("%zu", UInt64(2)^63) == (19, "9223372036854775808")       # a size_t argument
    @test _s2f("%u", -1) == (10, "4294967295")
    @test _s2f("%lu", -1) == (20, "18446744073709551615")
    @test _s2f("%x", 255) == (2, "ff")
    @test _s2f("%X", 255) == (2, "FF")
    @test _s2f("%x", -1) == (8, "ffffffff")
    @test _s2f("%lx", -1) == (16, "ffffffffffffffff")
    @test _s2f("%llX", 255) == (2, "FF")
    @test _s2f("%o", 8) == (2, "10")
    @test _s2f("%#o", 8) == (3, "010")
    @test _s2f("%#o", 0) == (1, "0")
    @test _s2f("%#x", 255) == (4, "0xff")
    @test _s2f("%#x", 0) == (1, "0")
    @test _s2f("%#X", 255) == (4, "0XFF")
    @test _s2f("%#d", 5) == (1, "5")                                    # `#` is no flag of d
    @test _s2f("%d%d", 1, 2) == (2, "12")                               # the arguments in order
    @test _s2f("%td", Int64(2)^32 + 5) == (10, "4294967301")            # INT_PTRDIFF_T is 64 bits
end

@testset "Svfprintf: width, `-`, `0`, ` ` and `*` (pl-stream.c:2548, :2770)" begin
    @test _s2f("%5d", 42) == (5, "   42")
    @test _s2f("%-5d|", 42) == (6, "42   |")
    @test _s2f("%05d", 42) == (5, "00042")
    @test _s2f("%05d", -42) == (5, "00-42")                             # the pad is written before the formatted `-42`
    @test _s2f("%-05d|", 42) == (6, "42000|")                           # the pad is the `0`, on the right
    @test _s2f("%0 5d", 42) == (5, "   42")                             # ` ` after `0` sets the pad back
    @test _s2f("%+d", 5) == (1, "5")                                    # `+` is A_RIGHT
    @test _s2f("%+5d", 42) == (5, "   42")
    @test _s2f("%10d", 42) == (10, "        42")                        # two digits of width
    @test _s2f("%1d", 123) == (3, "123")                                # wider than the width
    @test _s2f("%*d", 5, 42) == (5, "   42")
    @test _s2f("%-*d|", 4, 7) == (5, "7   |")
    @test _s2f("%*d", -5, 42) == (2, "42")                              # a negative `*` width: w < arg1 never holds
    @test _s2f("%3d|%-3d|", 1, 2) == (8, "  1|2  |")
end

@testset "Svfprintf: %c %p (pl-stream.c:2644, :2650)" begin
    @test _s2f("%c", 65) == (1, "A")
    @test _s2f("%c", Int64(0xe9)) == (1, "é")                                  # fe = utf8_put_char: the stream writes U+00E9 as UTF-8
    @test _s2f("%3c", Int64(0xe9)) == (2, " é")                                # right aligned: w = fe - fs = 2 BYTES, one pad
    @test _s2f("%-3c|", 65) == (4, "A  |")
    @test _s2f("%-3c|", Int64(0xe9)) == (4, "é  |")                      # left aligned: the pad counts CHARACTERS (w = 1)
    @test _s2f("%c", 0) == (1, "\0")                                    # a 0 byte is output (fs == fbuf: fe, not the NUL, ends it)
    @test _s2f("%p", UInt64(255)) == (4, "0xff")                        # not the platform's %p
    @test _s2f("%p", 0) == (3, "0x0")                                   # glibc would print "(nil)"
    @test _s2f("%8p|", UInt64(255)) == (9, "    0xff|")
    @test _s2f("%p", UInt64(2)^40) == (13, "0x10000000000")              # a pointer is 64 bits
end

@testset "Svfprintf: %f %e %E %g %G, precision `.n` and `.*`, `%#` (pl-stream.c:2729)" begin
    @test _s2f("%f", 3.14159) == (8, "3.141590")
    @test _s2f("%.2f", 3.14159) == (4, "3.14")
    @test _s2f("%.0f", 3.0) == (1, "3")
    @test _s2f("%.f", 3.0) == (1, "3")                                  # `.` alone is precision 0
    @test _s2f("%.*f", 2, 3.14159) == (4, "3.14")
    @test _s2f("%.10f", 0.5) == (12, "0.5000000000")                    # two digits of precision
    @test _s2f("%.*f", -1, 2.5) == (8, "2.500000")                      # a negative precision is none: C's default 6
    @test _s2f("%e", 12345.678) == (12, "1.234568e+04")
    @test _s2f("%E", 0.5) == (12, "5.000000E-01")
    @test _s2f("%g", 100000.0) == (6, "100000")
    @test _s2f("%g", 1.0e6) == (5, "1e+06")
    @test _s2f("%G", 1.0e-5) == (5, "1E-05")
    @test _s2f("%.3g", 3.14159) == (4, "3.14")
    @test _s2f("%8.3f", 3.14159) == (8, "   3.142")
    @test _s2f("%-8.1f|", 2.25) == (9, "2.2     |")                     # an exact tie rounds to even
    @test _s2f("%#.0f", 3.0) == (2, "3.")
    @test _s2f("%#f", 3.5) == (8, "3.500000")                           # a point already there: no second one
    @test _s2f("%#.0e", 3.0) == (6, "3.e+00")                           # the point goes before the exponent
    @test _s2f("%#f", Inf) == (3, "inf")                                # no point after inf
    @test _s2f("%f", Inf) == (3, "inf")
    @test _s2f("%E", -Inf) == (4, "-INF")
    @test _s2f("%8f", Inf) == (8, "     inf")
    @test _s2f("%f", NaN) == (3, "nan")                                 # GUESS: glibc prints "-nan" for a NaN with the sign bit
    @test _s2f("%F", 1.0) == (0, "")                                    # no case F: an empty field, the argument not taken
end

@testset "Svfprintf: %s and %Ls %Us %Ws, NULL, alignment, an embedded 0 (pl-stream.c:2755, :2770)" begin
    @test _s2f("%s", "abc") == (3, "abc")
    @test _s2f("%5s", "ab") == (5, "   ab")
    @test _s2f("%-5s|", "ab") == (6, "ab   |")
    @test _s2f("%05s", "ab") == (5, "000ab")
    @test _s2f("%.2s", "abc") == (3, "abc")                             # the precision of %s is parsed and ignored
    @test _s2f("%s", UInt8[0x61, 0x00, 0x62]) == (1, "a")               # C string: ends at the 0
    @test _s2f("%s", "é") == (2, "Ã©")                                  # ANSI: each byte is a character (ISO Latin-1 read as such)
    @test _s2f("%3s", UInt8[0xc3, 0xa9]) == (3, " Ã©")                  # ANSI width: strlen = 2 bytes
    @test _s2f("%Us", "é") == (1, "é")
    @test _s2f("%3Us", "é") == (3, "  é")                               # UTF-8 width: characters
    @test _s2f("%-3Us|", "é") == (4, "é  |")
    @test _s2f("%Us", UInt8[0xe2, 0x82, 0xac]) == (1, "€")
    @test _s2f("%Ls", UInt8[0xe9]) == (1, "é")                          # ISO Latin-1: byte = code
    @test _s2f("%-3Ls|", UInt8[0xe9]) == (4, "é  |")
    @test_throws AssertionError _s2f("%5Ls", UInt8[0xe9])               # GUESS: the `assert(0)` of the width (a release build compiles it out and pads)
    @test _s2f("%Ws", Int32[0x41, 0x20ac]) == (2, "A€")
    @test _s2f("%4Ws", Int32[0x41, 0x20ac]) == (4, "  A€")              # WCHAR width: elements
    @test _s2f("%Ws", "hi") == (2, "hi")                                # a String is accepted as wide text
    @test _s2f("%Ws", Int32[0x41, 0, 0x42]) == (1, "A")
    @test _s2f("%s", nothing) == (6, "(null)")
    @test _s2f("%-8s|", nothing) == (9, "(null)  |")
    @test_throws AssertionError _s2f("%8s", nothing)                    # NULL is read as ISO Latin-1: the same assert (GUESS: as above)
    @test _s2f("[%s|%d|%s]", "a", 5, "b") == (7, "[a|5|b]")
end

@testset "Svfprintf: %As (writeAtomText, pl-write.c)" begin
    # the text of `writeq(Atom)`: unquoted when it reads back as the atom, else quoted and escaped; each expected value is
    # the output of `writeq` of swipl 10.1.20 (the pin), asked in a Prolog query
    @test _s2f("%As", "ab") == (2, "ab")                      # writeq(ab) = ab
    @test _s2f("%As", "a b") == (5, "'a b'")                  # writeq('a b') = 'a b'
    @test _s2f("%As", "") == (2, "''")                        # writeq('') = ''
    @test _s2f("%As", "Ab") == (4, "'Ab'")                    # writeq('Ab') = 'Ab'
    @test _s2f("%As", "hello_World1") == (12, "hello_World1")
    @test _s2f("%As", "a'b") == (6, "'a\\'b'")                 # writeq('a\'b') = 'a\'b'
    @test _s2f("%As", "a\nb") == (6, "'a\\nb'")                # writeq('a\nb') = 'a\nb'
    @test _s2f("%As", "a\x01b") == (8, "'a\\x1\\b'")          # writeq('a\u0001b') = 'a\x1\b'
    @test _s2f("%As", "a.b") == (5, "'a.b'")                  # writeq('a.b') = 'a.b'
    @test _s2f("%As", "+") == (1, "+")                        # a solo or a symbol-char atom is unquoted
    @test _s2f("%As", "++") == (2, "++")
    @test _s2f("%As", nothing) == (8, "'(null)'")             # a NULL string is the text "(null)": writeq('(null)')
    # the precision is the length in elements: `%.1As` of ab writes the atom `a`
    @test _s2f("%.1As", "ab") == (1, "a")
    @test _s2f("%.2As", "a bc") == (4, "'a '")                # the first two characters, `a ` (a space), quoted
    @test _s2f("%.0As", "ab") == (2, "''")                    # the precision 0 is a length 0, not "0-terminated"
    @test _s2f("%.*As", 1, "ab") == (1, "a")
    # `%UAs` reads UTF-8, `%LAs` Latin-1, `%WAs` the wide characters (a `Vector{Int32}`); a letter is unquoted, as writeq(é)
    @test _s2f("%UAs", UInt8[0xc3, 0xa9]) == (1, "é")
    @test _s2f("%UAs", "é") == (1, "é")
    @test _s2f("%LAs", UInt8[0xe9]) == (1, "é")
    @test _s2f("%WAs", Int32[0x61, 0x20, 0x62]) == (5, "'a b'")
    @test _s2f("%WAs", Int32[0x4e2d, 0x61]) == (2, "中a")       # writeq('中a') = 中a
    @test _s2f("%.1WAs", Int32[0x61, 0x20, 0x62]) == (1, "a")  # the precision of `%WAs` counts elements
    @test _s2f("%WAs", Int32[0x61, 0, 0x62]) == (1, "a")      # no precision: up to the first 0 element
    # a combining mark (width 0, at or above U+0300) quotes the text, `text_has_combining`; writeq('e\u0301') quotes it
    @test _s2f("%UAs", "e\u0301") == (4, "'e\u0301'")
    @test _s2f("%UAs", "\u0301") == (3, "'\u0301'")
    @test _s2f("%UAs", "\u00e9\u00e9") == (2, "éé")          # writeq(éé) = éé
    # the field width does not apply to %As (it writes to `s` itself)
    @test _s2f("%10As", "ab") == (2, "ab")
    @test _s2f("%-10As|", "ab") == (3, "ab|")
    # text before and after, and the arguments around it are taken in order
    @test _s2f("<%As>", "a b") == (7, "<'a b'>")
    # 1 + 5 (`'a b'`, what writeAtomText returns, pl-stream.c:2640 `printed += n`) + 1 = 7 characters
    @test _s2f("%d%As%d", 1, "a b", 2) == (7, "1'a b'2")
    # writeAtomText itself: `len == -1` is "up to the first 0 byte"; a `len` is the number of elements
    s = _s2f_buf()
    @test LK.writeAtomText(s, UInt8[0x61, 0x62, 0x00, 0x63], -1, LK.ENC_UTF8) == 2
    @test _s2f_text(s) == "ab"
    s = _s2f_buf()
    @test LK.writeAtomText(s, UInt8[0x61, 0x62, 0x00, 0x63], 4, LK.ENC_ISO_LATIN_1) == 6   # writeq('ab\0\c') = 'ab<NUL>c': quoted, the NUL as it is
    @test _s2f_text(s) == "'ab\0c'"
    s = _s2f_buf()
    @test LK.writeAtomText(s, UInt8[0x61, 0x62], 9, LK.ENC_UTF8) == 2                     # a `len` past the vector is cut to its end
    @test _s2f_text(s) == "ab"
    # an encoding that does not fit the element type is an ArgumentError (upstream's text_next_char answers -1 forever)
    s = _s2f_buf()
    @test_throws ArgumentError LK.writeAtomText(s, UInt8[0x61], 1, LK.ENC_WCHAR)
    @test_throws ArgumentError LK.writeAtomText(s, Int32[0x61], 1, LK.ENC_UTF8)
    @test_throws ArgumentError LK.writeAtomText(s, UInt8[0x61], 1, LK.ENC_OCTET)
end

@testset "text_next_char (pl-utf8.h)" begin
    @test LK.text_next_char(UInt8[0x61, 0x62], 1, LK.ENC_UTF8) == (2, 0x61)
    @test LK.text_next_char(UInt8[0xe9], 1, LK.ENC_ISO_LATIN_1) == (2, 0xe9)
    @test LK.text_next_char(UInt8[0xe9], 1, LK.ENC_ANSI) == (2, 0xe9)
    @test LK.text_next_char(UInt8[0xc3, 0xa9, 0x61], 1, LK.ENC_UTF8) == (3, 0xe9)       # the index after the character
    @test LK.text_next_char(UInt8[0xe2, 0x82, 0xac], 1, LK.ENC_UTF8) == (4, 0x20ac)
    @test LK.text_next_char(UInt8[0x61], 1, LK.ENC_OCTET) == (1, -1)                    # an encoding that cannot hold all code points: -1, not moved
    @test LK.text_next_char(Int32[0x20ac, 0x61], 1, LK.ENC_WCHAR) == (2, 0x20ac)
    @test LK.text_next_char(Int32[0x20ac, 0x61], 2, LK.ENC_WCHAR) == (3, 0x61)
    @test LK.text_next_char(Int32[0x61], 1, LK.ENC_UTF8) == (1, -1)                     # wide characters in a byte encoding
    @test LK.text_next_char(UInt8[0x61], 1, LK.ENC_WCHAR) == (1, -1)
end

@testset "Svfprintf: refusals and bad arguments" begin
    @test_throws ArgumentError _s2f("%d")                               # no argument left
    @test_throws ArgumentError _s2f("%d", "x")
    @test_throws ArgumentError _s2f("%f", 1)                            # a double wants a Float64
    @test_throws ArgumentError _s2f("%s", 1)
    @test_throws ArgumentError _s2f("%Ws", UInt8[0x41])
    @test_throws ArgumentError _s2f("%s", Int32[0x41])
end

@testset "Svfprintf: %#g keeps the trailing zeros and the decimal point" begin
    # the answers are glibc's (/usr/bin/printf)
    for (fm, v, want) in (
        ("%#g", 1.0, "1.00000"), ("%#g", 0.0, "0.00000"), ("%#g", 100000.0, "100000."),
        ("%#g", 1000000.0, "1.00000e+06"), ("%#.1g", 1.0, "1."), ("%#.1g", 1e10, "1.e+10"),
        ("%#.3g", 100.0, "100."), ("%#G", 1e-10, "1.00000E-10"), ("%#.0g", 2.5, "2."),
        ("%#g", 0.0001, "0.000100000"), ("%#g", Inf, "inf"), ("%#G", -Inf, "-INF")
    )
        @test _s2f(fm, v) == (ncodeunits(want), want)
    end
    @test _s2f("%g", 1.0) == (1, "1")
end

@testset "Svfprintf on an unbuffered stream: the temporary buffer of 256 bytes, removed again (pl-stream.c:2524, :2833)" begin
    s, io = _s2f_io(; nbuf=true)
    @test s.buffer == 0
    @test LK.Svfprintf(s, "ab%d", LK.SvaArg[Int64(1)]) == 3
    @test s.buffer == 0                                                 # S__removebuf: the buffer is gone, its bytes written
    @test LK.Slock(s) == 0 && LK.Sunlock(s) == 0                        # the Julia IO holds the bytes until the last release writes them out
    @test String(take!(io)) == "ab1"
    # a buffered stream keeps its own buffer
    s, io = _s2f_io()
    @test LK.Svfprintf(s, "xy", LK.SvaArg[]) == 2
    @test s.buffer != 0
    @test LK.Sflush(s) == 0
    @test String(take!(io)) == "xy"
end

@testset "Sfprintf, SfprintfX, Sprintf, Svprintf (pl-stream.c:2416-2459): the same result as Svfprintf" begin
    for f in (LK.Sfprintf, LK.SfprintfX, LK.Sprintf)
        s = _s2f_buf()
        @test f(s, "%s=%d", "n", 7) == 3
        @test _s2f_text(s) == "n=7"
        s = _s2f_buf()
        @test f(s, "none") == 4
        @test _s2f_text(s) == "none"
        s = _s2f_buf()
        @test f(s, UInt8[0x25, 0x64, 0x00], Int64(9)) == 1               # a byte-vector format
        @test _s2f_text(s) == "9"
    end
    s = _s2f_buf()
    @test LK.Svprintf(s, "%d-%d", LK.SvaArg[Int64(1), Int64(2)]) == 3
    @test _s2f_text(s) == "1-2"
    s = _s2f_buf()
    @test LK.Svprintf(s, "q", LK.SvaArg[]) == 1
end

@testset "Svsprintf, Ssprintf (pl-stream.c:2851, :2893): into a byte vector, 0-terminated" begin
    buf = fill(0xff, 16)
    @test LK.Ssprintf(buf, "x=%d", 5) == 3
    @test buf[1:4] == UInt8[0x78, 0x3d, 0x35, 0x00]
    @test buf[5] == 0xff                                                # nothing written beyond the 0
    buf = fill(0xff, 16)
    @test LK.Svsprintf(buf, "%c", LK.SvaArg[Int64(0xe9)]) == 1          # one character, two bytes
    @test buf[1:3] == UInt8[0xc3, 0xa9, 0x00]
    buf = fill(0xff, 4)
    @test LK.Ssprintf(buf, "abc") == 3                                  # `length(buf) - 1` bytes fit
    @test buf == UInt8[0x61, 0x62, 0x63, 0x00]
    buf = fill(0xff, 4)
    @test LK.Ssprintf(buf, "abcd") == -1                                # differs from upstream: it has no limit; here the buffer's end is an error
    @test buf[4] == 0xff                                                # no 0 byte after a failure
    buf = fill(0xff, 4)
    @test LK.Ssprintf(buf, "") == 0                                     # an empty result is 0-terminated too
    @test buf[1] == 0x00
end

@testset "Svsnprintf, Ssnprintf, SsnprintfX (pl-stream.c:2864, :2917): at most size-1 bytes, 0-terminated" begin
    for f in (LK.Ssnprintf, LK.SsnprintfX)
        buf = fill(0xff, 16)
        @test f(buf, 8, "n%d", 12) == 3
        @test buf[1:4] == UInt8[0x6e, 0x31, 0x32, 0x00]
        @test buf[5] == 0xff
        buf = fill(0xff, 16)
        @test f(buf, 4, "abcdef") == -1                                  # Swrite_buffer fails: -1, and Sclose_buffer ends the text
        @test buf[1:4] == UInt8[0x61, 0x62, 0x63, 0x00]
        @test buf[5] == 0xff
    end
    buf = fill(0xff, 16)
    @test LK.Svsnprintf(buf, 16, "%s", LK.SvaArg["hi"]) == 2
    @test buf[1:3] == UInt8[0x68, 0x69, 0x00]
end

@testset "Svfprintf into a full buffer: every failing put is -1 (a 4-byte buffer takes 3 bytes)" begin
    for fm in ("abcdef", "%d", "%-2d", "%2d", "%9q", "%-9q", "%%%%%%%%", "\\a\\b\\c\\d")
        buf = fill(0xff, 4)
        @test LK.Ssnprintf(buf, 4, fm, Int64(12345)) == -1
    end
    buf = fill(0xff, 4)
    @test LK.Ssnprintf(buf, 4, "%d", Int64(12)) == 2                    # the same formats fit when short
end

@testset "Svdprintf, Sdprintf, SdprintfX (pl-stream.c:2930-2977): write to the error stream and flush it" begin
    for f in (LK.Sdprintf, LK.SdprintfX)
        s, io = _s2f_io()
        @test f(s, "e%d\n", 1) == 3
        @test String(take!(io)) == "e1\n"                                # Sflush wrote the buffer out
    end
    s, io = _s2f_io()
    @test LK.Svdprintf(s, "v%s", LK.SvaArg["x"]) == 2
    @test String(take!(io)) == "vx"
    s, io = _s2f_io(; nbuf=true)                                       # the unbuffered error stream, as Serror is
    @test LK.Sdprintf(s, "u") == 1
    @test s.buffer == 0
    @test String(take!(io)) == "u"                                       # GUESS: Sunlock writes an unbuffered Julia IO out
    # a failing flush is the result: a buffer stream cannot write
    s = _s2f_buf()
    @test LK.Sdprintf(s, "x") == -1                                      # the bytes are buffered, Sflush calls Swrite_buffer: -1
end

@testset "Sdprintf_ex (pl-stream.c:2982): the `[channel] file:line: ` prefix only at the start of a line, `<n>` for DBG_LEVELn, `../` cut" begin
    s, io = _s2f_io()
    @test LK.Sdprintf_ex(s, "DBG_LEVEL3", "../src/x.c", 12, "hi %d\n", 5) == 5      # the result counts the format's output only
    @test String(take!(io)) == "<3> src/x.c:12: hi 5\n"
    @test LK.Sdprintf_ex(s, "gc", "pl-gc.c", 7, "go\n") == 3
    @test String(take!(io)) == "[gc] pl-gc.c:7: go\n"
    @test LK.Sdprintf_ex(s, "gc", "x/../y.c", 8, "k\n") == 2                         # only a leading `../` is cut
    @test String(take!(io)) == "[gc] x/../y.c:8: k\n"
    @test LK.Sdprintf_ex(s, nothing, "x.c", 1, "plain\n") == 6                       # no channel: no prefix
    @test String(take!(io)) == "plain\n"
    @test LK.Sdprintf(s, "start") == 5                                               # the stream is in the middle of a line now
    @test String(take!(io)) == "start"
    @test LK.Sdprintf_ex(s, "gc", "pl-gc.c", 7, "rest\n") == 5                       # linepos != 0: no prefix
    @test String(take!(io)) == "rest\n"
    s.position = nothing                                                            # a stream with no position: no prefix
    @test LK.Sdprintf_ex(s, "gc", "pl-gc.c", 7, "np\n") == 3
    @test String(take!(io)) == "np\n"
end
