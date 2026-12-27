# ORIGINAL: S13LEAF3 — isub_score_inplace (packages/nlp/isub.c). The expected similarities are the rows t01-t14 of the
# package line's test_s13nlp_swipl.out, written by swipl 10.1.20 through '$isub'/5 (not on this line yet): the two texts,
# the option bits and the substring threshold of each row are those of test_s13nlp_swipl.pl.

using Test, LogicKernel
const LK = LogicKernel

const _ISUB_ROWS = (
    ("t01", "abc", "abc", 0, 2, 1.0),
    ("t02", "abc", "xyz", 0, 2, -1.0),
    ("t03", "", "", 0, 2, 1.0),
    ("t04", "abc", "", 0, 2, 0.0),
    ("t05", "E56.Language", "languange", 2, 2, 0.4226950354609929),
    ("t06", "E56.Language", "languange", 3, 2, 0.7113475177304964),
    ("t07", "E56.Language", "languange", 0, 0, 0.5535444947209653),
    ("t08", "A b_c.D", "abcd", 2, 0, 1.0),
    ("t09", "store", "stores", 1, 2, 0.9727272727272727),
    ("t10", "12345", "12845", 0, 0, 0.7862365591397851),
    ("t11", "\u0391\u0392\u0393", "\u03b1\u03b2\u03b3", 2, 0, 1.0),
    ("t12", "abc\u0000def", "abc", 0, 2, 1.0),
    ("t13", "aaaaaaaaaa", "aaaa", 0, 2, 0.7428571428571429),
    ("t14", "singapore", "singapour", 0, 2, 0.8015200868621064),
    # NLP-longest (`>=` for `>`): of two longest common substrings of one length the C keeps the FIRST (`if (k - i > best)`,
    # isub.c); the mutant keeps the last and answers 1.0. The value is that of isub.c at the pin compiled with gcc (the swipl here
    # has no library(isub)).
    ("t15", "abab", "baab", 0, 1, 0.2222222222222222)
)

"The characters of `s` with the NUL that ends a C string."
_isub_wcs(s::String) = push!(UInt32[UInt32(c) for c in s], UInt32(0))

@testset "S13LEAF3 isub: the similarities of swipl 10.1.20" begin
    for (name, a, b, options, threshold, want) in _ISUB_ROWS
        s1 = _isub_wcs(a)
        s2 = _isub_wcs(b)
        @testset "$name" begin
            @test LK.isub_score_inplace(s1, s2, options, threshold, nothing) == want
        end
    end
end
