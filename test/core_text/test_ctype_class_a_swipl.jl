# ORIGINAL: the class-A functions of pl-ctype.c (the class tests, the digit, bracket and width maps, mkctype, initUnicodeAtoms) against swipl 10.1.20; upstream reaches them only through char_type/2 and code_type/2
# test/core_text/test_ctype_class_a_swipl.jl — PORT-Q2: the small functions of src/os/pl-ctype.jl.
# TERM TYPES PER CHUNK: ALL — the file builds no term, it calls the functions on integers, so it gives the same
# answer on every term type.
# Expected values come FROM swipl 10.1.20 (probed 2026-12-05 with `code_type/2` and `char_type/2` over the code
# points 0..0x2ff and the listed samples); where a value is read off the absence of a solution it says so.
# UNTESTED when written (PORT-Q2, edit-only): the kernel's side was never run.
using Test, LogicKernel
const LK = LogicKernel

# `@mkctype` writes its function into the module that calls it, so it runs in a module of its own, with the names
# its expansion reads (`PL_ctype_flags`, the masks) imported from the kernel.
module _CtypeMk
import LogicKernel as LK
const PL_ctype_flags = LK.PL_ctype_flags
const PL_CTYPE_ALNUM = LK.PL_CTYPE_ALNUM
const PL_CTYPE_ALPHA = LK.PL_CTYPE_ALPHA
const PL_CTYPE_BLANK = LK.PL_CTYPE_BLANK
const PL_CTYPE_CNTRL = LK.PL_CTYPE_CNTRL
const PL_CTYPE_DIGIT = LK.PL_CTYPE_DIGIT
const PL_CTYPE_EOL = LK.PL_CTYPE_EOL
const PL_CTYPE_GRAPH = LK.PL_CTYPE_GRAPH
const PL_CTYPE_LOWER = LK.PL_CTYPE_LOWER
const PL_CTYPE_PRINT = LK.PL_CTYPE_PRINT
const PL_CTYPE_PUNCT = LK.PL_CTYPE_PUNCT
const PL_CTYPE_SPACE = LK.PL_CTYPE_SPACE
const PL_CTYPE_STERM = LK.PL_CTYPE_STERM
const PL_CTYPE_UPPER = LK.PL_CTYPE_UPPER
LK.@mkctype alnum PL_CTYPE_ALNUM
LK.@mkctype alpha PL_CTYPE_ALPHA
LK.@mkctype blank PL_CTYPE_BLANK
LK.@mkctype cntrl PL_CTYPE_CNTRL
LK.@mkctype digit PL_CTYPE_DIGIT
LK.@mkctype eol PL_CTYPE_EOL
LK.@mkctype graph PL_CTYPE_GRAPH
LK.@mkctype lower PL_CTYPE_LOWER
LK.@mkctype print PL_CTYPE_PRINT
LK.@mkctype punct PL_CTYPE_PUNCT
LK.@mkctype space PL_CTYPE_SPACE
LK.@mkctype sterm PL_CTYPE_STERM
LK.@mkctype upper PL_CTYPE_UPPER
end

# `[a-b, c, …]` as swipl printed it: the codes in 0..0x2ff for which `code_type(C, Class)` holds, as ranges
_expand(rs) = sort!(reduce(vcat, [r isa UnitRange ? collect(r) : [r] for r in rs]; init = Int[]))
_holds(f, upto) = [c for c in 0:upto if f(c)]

@testset "PORT-Q2: pl-ctype.c class A, swipl 10.1.20" begin
    @testset "csym, csymf, ascii, newline, period, white, end_of_line" begin
        # code_type(C, csym) etc. for C in 0..0x2ff
        @test _holds(LK.fiscsym, 0x2ff) == _expand([48:57, 65:90, 95, 97:122])
        @test _holds(LK.fiscsymf, 0x2ff) == _expand([65:90, 95, 97:122])
        @test _holds(LK.f_is_ascii, 0x2ff) == collect(0:127)
        @test _holds(LK.isnl, 0x2ff) == [10]
        @test _holds(LK.f_is_sterm, 0x2ff) == [33, 46, 63]
        @test _holds(LK.f_is_blank, 0x2ff) == [9, 32, 160]
        @test _holds(LK.f_is_eol, 0x2ff) == _expand([10:13, 133])
        # the edges of f_is_ascii: a negative code is not ASCII (swipl: code_type(0x80, ascii) fails, 127 holds)
        @test !LK.f_is_ascii(-1) && LK.f_is_ascii(0) && LK.f_is_ascii(127) && !LK.f_is_ascii(128)
    end

    @testset "iseof" begin
        # swipl: code_type(-1, end_of_file) holds, code_type(0, end_of_file) fails
        @test LK.iseof(-1)
        @test !LK.iseof(0) && !LK.iseof(-2) && !LK.iseof(10)
    end

    @testset "fdigit, rdigit, fxdigit, rxdigit" begin
        # code_type(C, digit(W)) over 0..0x2ff: only the ASCII digits
        @test [(c, LK.fdigit(c)) for c in 0:0x2ff if LK.fdigit(c) >= 0] == [(48 + w, w) for w in 0:9]
        # code_type(C, xdigit(W)): the digits, then A-F and a-f
        @test [(c, LK.fxdigit(c)) for c in 0:0x2ff if LK.fxdigit(c) >= 0] ==
              vcat([(48 + w, w) for w in 0:9], [(65 + w, 10 + w) for w in 0:5], [(97 + w, 10 + w) for w in 0:5])
        # beyond Latin-1 the answer is -1 (pl-ctype.c: `chr > 0xff`), e.g. the Arabic-Indic digit one
        @test LK.fdigit(0x661) == -1 && LK.fxdigit(0x661) == -1 && LK.fxdigit(0xff21) == -1
        # code_type(X, digit(W)) for W in 0..12: X is the digit for 0..9 only
        @test [(w, LK.rdigit(w)) for w in 0:12 if LK.rdigit(w) >= 0] == [(w, 48 + w) for w in 0:9]
        @test LK.rdigit(-1) == -1 && LK.rdigit(10) == -1
        # code_type(X, xdigit(W)) for W in 0..17: 0..9 give the digits, 10..15 the lower-case letters
        @test [(w, LK.rxdigit(w)) for w in 0:17 if LK.rxdigit(w) >= 0] ==
              vcat([(w, 48 + w) for w in 0:9], [(w, 87 + w) for w in 10:15])
        @test LK.rxdigit(-1) == -1 && LK.rxdigit(16) == -1
    end

    @testset "ff_decimal" begin
        # code_type(C, decimal(W)) on these code points: the digit zero and nine of each script; the others fail
        @test [(c, LK.ff_decimal(c)) for c in
               Int[0x30, 0x39, 0x660, 0x669, 0x6f0, 0x6f9, 0x966, 0x96f, 0xff10, 0xff19, 0x1d7ce, 0x1d7ff]] ==
              [(0x30, 0), (0x39, 9), (0x660, 0), (0x669, 9), (0x6f0, 0), (0x6f9, 9), (0x966, 0), (0x96f, 9),
               (0xff10, 0), (0xff19, 9), (0x1d7ce, 0), (0x1d7ff, 9)]
        # swipl: no solution for A, U+2160 (a roman numeral) and U+00B2 (superscript two)
        @test LK.ff_decimal(0x41) == -1 && LK.ff_decimal(0x2160) == -1 && LK.ff_decimal(0xb2) == -1
    end

    @testset "fparen, rparen" begin
        # code_type(C, paren(Close)) for C in 0..0x3100, in order of C
        fwd = [
            40 => 41, 91 => 93, 123 => 125, 3898 => 3899, 3900 => 3901, 5787 => 5788, 8261 => 8262, 8317 => 8318,
            8333 => 8334, 8968 => 8969, 8970 => 8971, 9001 => 9002, 10088 => 10089, 10090 => 10091, 10092 => 10093,
            10094 => 10095, 10096 => 10097, 10098 => 10099, 10100 => 10101, 10181 => 10182, 10214 => 10215,
            10216 => 10217, 10218 => 10219, 10220 => 10221, 10222 => 10223, 10627 => 10628, 10629 => 10630,
            10631 => 10632, 10633 => 10634, 10635 => 10636, 10637 => 10640, 10639 => 10638, 10641 => 10642,
            10643 => 10644, 10645 => 10646, 10647 => 10648, 10712 => 10713, 10714 => 10715, 10748 => 10749,
            11810 => 11811, 11812 => 11813, 11814 => 11815, 11816 => 11817, 11861 => 11862, 11863 => 11864,
            11865 => 11866, 11867 => 11868, 12296 => 12297, 12298 => 12299, 12300 => 12301, 12302 => 12303,
            12304 => 12305, 12308 => 12309, 12310 => 12311, 12312 => 12313, 12314 => 12315
        ]
        @test [c => LK.fparen(c) for c in 0:0x3100 if LK.fparen(c) >= 0] == fwd
        # char_type(Open, paren(Close)) with Close bound, for each Close above, in that order
        rev = [
            41 => 40, 93 => 91, 125 => 123, 3899 => 3898, 3901 => 3900, 5788 => 5787, 8262 => 8261, 8318 => 8317,
            8334 => 8333, 8969 => 8968, 8971 => 8970, 9002 => 9001, 10089 => 10088, 10091 => 10090, 10093 => 10092,
            10095 => 10094, 10097 => 10096, 10099 => 10098, 10101 => 10100, 10182 => 10181, 10215 => 10214,
            10217 => 10216, 10219 => 10218, 10221 => 10220, 10223 => 10222, 10628 => 10627, 10630 => 10629,
            10632 => 10631, 10634 => 10633, 10636 => 10635, 10640 => 10637, 10638 => 10639, 10642 => 10641,
            10644 => 10643, 10646 => 10645, 10648 => 10647, 10713 => 10712, 10715 => 10714, 10749 => 10748,
            11811 => 11810, 11813 => 11812, 11815 => 11814, 11817 => 11816, 11862 => 11861, 11864 => 11863,
            11866 => 11865, 11868 => 11867, 12297 => 12296, 12299 => 12298, 12301 => 12300, 12303 => 12302,
            12305 => 12304, 12309 => 12308, 12311 => 12310, 12313 => 12312, 12315 => 12314
        ]
        @test [close => LK.rparen(close) for (_, close) in fwd] == rev
        @test LK.fparen(0x41) == -1 && LK.rparen(0x41) == -1
    end

    @testset "fwidth" begin
        # code_type(C, width(W)): swipl answers these; 0x7f and 0x1f have no solution (read off the absence, and
        # `PL_wcwidth` answers -1 for a control character)
        @test [(c, LK.fwidth(c)) for c in
               Int[0, 0x41, 0x300, 0x1100, 0x4e00, 0x5e, 0x1f600, 0xff21, 0x200b]] ==
              [(0, 0), (0x41, 1), (0x300, 0), (0x1100, 2), (0x4e00, 2), (0x5e, 1), (0x1f600, 2), (0xff21, 2),
               (0x200b, 0)]
        @test LK.fwidth(0x7f) == -1 && LK.fwidth(0x1f) == -1
    end

    @testset "mkctype: the macro's functions equal the written-out class tests" begin
        pairs = (
            (_CtypeMk.f_is_alnum, LK.f_is_alnum), (_CtypeMk.f_is_alpha, LK.f_is_alpha),
            (_CtypeMk.f_is_blank, LK.f_is_blank), (_CtypeMk.f_is_cntrl, LK.f_is_cntrl),
            (_CtypeMk.f_is_digit, LK.f_is_digit), (_CtypeMk.f_is_eol, LK.f_is_eol),
            (_CtypeMk.f_is_graph, LK.f_is_graph), (_CtypeMk.f_is_lower, LK.f_is_lower),
            (_CtypeMk.f_is_print, LK.f_is_print), (_CtypeMk.f_is_punct, LK.f_is_punct),
            (_CtypeMk.f_is_space, LK.f_is_space), (_CtypeMk.f_is_sterm, LK.f_is_sterm),
            (_CtypeMk.f_is_upper, LK.f_is_upper)
        )
        for (made, written) in pairs, c in vcat(0:0x2ff, 0x400:0x40f, 0x2028:0x2029, 0x3000, 0x1d7ce, 0x10ffff)
            @test made(c) === written(c)
        end
        # the classes are not all equal: the comparison above can fail
        @test _CtypeMk.f_is_digit(0x31) && !_CtypeMk.f_is_digit(0x41) && _CtypeMk.f_is_upper(0x41)
    end

    @testset "initUnicodeAtoms" begin
        # the default of a stream: `current_prolog_flag(unicode_atoms, accept)` in swipl 10.1.20
        @test LK.initUnicodeAtoms() === LK.S_UATOMS_ACCEPT
    end
end
