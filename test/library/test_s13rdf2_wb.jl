# ORIGINAL: the leaf files of packages/semweb (the foreign library rdf_db) that need no database; the expected values are those
# of the C files themselves, compiled with a harness that stands in for the atom functions, at packages/semweb 273ae2b588c1.
# test/library/test_s13rdf2_wb.jl — murmur, hash, skiplist, unicode_map, atom, xsd, error (packages/semweb/*.jl).
# The match and language rows are also what swipl 10.1.20 answers through rdf_db.so (rdf_match_label/3, lang_matches/2).
# NOT RUN when written (edit-only, S13RDF3): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDFT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# (len, seed, hash) of the bytes (37i + 200) mod 256
const _RDF_MURMUR = [
    (0, 0x1a3be34a, 0x6823ddff),
    (1, 0x1a3be34a, 0xca24bc88),
    (2, 0x1a3be34a, 0x7ada020e),
    (3, 0x1a3be34a, 0xace49d3c),
    (4, 0x1a3be34a, 0xed45d339),
    (5, 0x1a3be34a, 0x709e2b1b),
    (7, 0x1a3be34a, 0x032783cb),
    (8, 0x1a3be34a, 0x21cc58f8),
    (13, 0x1a3be34a, 0xa7588394),
    (16, 0x1a3be34a, 0xd4b73518),
    (0, 0x2161d395, 0x820f212b),
    (1, 0x2161d395, 0x2a651b28),
    (2, 0x2161d395, 0xbec21bb7),
    (3, 0x2161d395, 0x8e4953c0),
    (4, 0x2161d395, 0xa90afe13),
    (5, 0x2161d395, 0x4bcccbaf),
    (7, 0x2161d395, 0x61408bcb),
    (8, 0x2161d395, 0x52c45bbe),
    (13, 0x2161d395, 0x417dee7e),
    (16, 0x2161d395, 0xa6af2caa),
    (0, 0x78a64d55, 0xda9497d9),
    (1, 0x78a64d55, 0xdfeec2bf),
    (2, 0x78a64d55, 0x7e9a308f),
    (3, 0x78a64d55, 0x55869f70),
    (4, 0x78a64d55, 0xefb40a9e),
    (5, 0x78a64d55, 0x6a1a0772),
    (7, 0x78a64d55, 0x26988324),
    (8, 0x78a64d55, 0x0057efbe),
    (13, 0x78a64d55, 0x13a9854b),
    (16, 0x78a64d55, 0x89d3ad8b)
]

# (word, hash under MURMUR_SEED, under PRED_MURMUR_SEED)
const _RDF_WORDHASH = [
    (0x0000000000000000, 0x2cf4f119, 0xba3141fc),
    (0x0000000000000005, 0x8e90474d, 0xbbc190cd),
    (0x0000000001234567, 0x73e57f70, 0x9f2ed3e2),
    (0xfedcba9876543210, 0xb9affcf9, 0x8ee58d71)
]

# the 7 chains, head first, after adding 1:20
const _RDF_CHAINS = [
    [12, 9, 5],
    [14, 7],
    [19, 16, 6],
    [18, 1],
    [20, 17, 3],
    [13, 11],
    [15, 10, 8, 4, 2]
]

# (atom, sign of cmp_atoms against each atom of this list, in its order)
const _RDF_ORDER = [
    (
        "",
        [0, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
            -1, -1, -1, -1]
    ),
    (
        "a",
        [1, 0, 1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, -1, -1,
            -1, -1, -1]
    ),
    (
        "A",
        [1, -1, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, -1, -1, -1,
            -1, -1, -1]
    ),
    ("b", [1, 1, 1, 0, 1, 1, 1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, 1, 1, -1, 1, 1]),
    (
        "ab",
        [1, 1, 1, -1, 0, 1, -1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, 1, 1, -1,
            -1, -1]
    ),
    (
        "aB",
        [1, 1, 1, -1, -1, 0, -1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, 1, 1, -1,
            -1, -1]
    ),
    (
        "abc",
        [1, 1, 1, -1, 1, 1, 0, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, 1, 1, -1,
            -1, -1]
    ),
    ("\u00e9", [1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, -1, -1, 1, 1, -1, -1, 1, 1, 1, -1, 1, 1]),
    ("e", [1, 1, 1, 1, 1, 1, 1, -1, 0, 1, 1, -1, -1, 1, 1, -1, -1, 1, 1, 1, -1, 1, 1]),
    ("E", [1, 1, 1, 1, 1, 1, 1, -1, -1, 0, -1, -1, -1, 1, 1, -1, -1, 1, 1, 1, -1, 1, 1]),
    (
        "\u00c9",
        [1, 1, 1, 1, 1, 1, 1, -1, -1, 1, 0, -1, -1, 1, 1, -1, -1, 1, 1, 1, -1,
            1, 1]
    ),
    ("f", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, -1, 1, 1, -1, -1, 1, 1, 1, -1, 1, 1]),
    ("z", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, -1, 1, 1, 1, -1, 1, 1]),
    (
        "1",
        [1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 0, 1, -1, -1, -1, -1, -1,
            -1, -1, -1]
    ),
    (
        "-",
        [1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1,
            -1, -1, -1, -1]
    ),
    ("ss", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, 1, 1, 0, -1, 1, 1, 1, -1, 1, 1]),
    ("\u00df", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, -1, 1, 1]),
    (
        "\u0100",
        [1, -1, 1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 0, -1,
            -1, -1, -1, -1]
    ),
    (
        "a\u0100",
        [1, 1, 1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, 0,
            1, -1, -1, -1]
    ),
    (
        "\u0101",
        [1, 1, 1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, -1,
            0, -1, -1, -1]
    ),
    ("\u4e00", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1]),
    (
        "Abc\u4e00",
        [1, 1, 1, -1, 1, 1, 1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, 1, 1,
            -1, 0, -1]
    ),
    (
        "abc\u4e00",
        [1, 1, 1, -1, 1, 1, 1, -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, 1, 1, 1,
            -1, 1, 0]
    )
]

# (a1, a2, cmp_atoms(a1, a2), cmp_atoms(a2, a1))
const _RDF_CMP = [
    ("a", "A", 128, -128),
    ("abc", "abd", -1, 1),
    ("abc", "ABC", 128, -128),
    ("e", "\u00e9", -4, 4),
    ("ab", "a", 66, -66),
    ("a\u0100", "aA", 7, -7),
    ("Abc\u4e00", "abc\u4e00", -128, 128)
]

# (atom, atom_hash_case)
const _RDF_HASHCASE = [
    ("", 0x00000000),
    ("a", 0x5356ca9b),
    ("A", 0x5356ca9b),
    ("b", 0x87e55b5b),
    ("ab", 0x97f48d79),
    ("aB", 0x97f48d79),
    ("abc", 0x3c855db2),
    ("\u00e9", 0xf32186f5),
    ("e", 0xf32186f5),
    ("E", 0xf32186f5),
    ("\u00c9", 0xf32186f5),
    ("f", 0x1cba092a),
    ("z", 0xaf1ebd2f),
    ("1", 0x649f71d2),
    ("-", 0x99cf9d7e),
    ("ss", 0xd392ca8d),
    ("\u00df", 0x81982783),
    ("\u0100", 0x87e55b5b),
    ("a\u0100", 0x33121ef1),
    ("\u0101", 0x87e55b5b),
    ("\u4e00", 0x2d7a26a3),
    ("Abc\u4e00", 0xe3bab62d),
    ("abc\u4e00", 0xe3bab62d)
]

# (atom, how, first_atom; nothing: 0)
const _RDF_FIRST = [
    ("Abc", 5, "ABC"),
    ("Abc", 6, "ABC"),
    ("\u00c9t\u00e9", 5, "ETE"),
    ("\u00c9t\u00e9", 6, "ETE"),
    ("Ab*cd", 5, "AB*CD"),
    ("Ab*cd", 6, "AB"),
    ("*ab", 5, "*AB"),
    ("*ab", 6, nothing),
    ("A\u0100b", 5, "AAB"),
    ("A\u0100b", 6, "AAB"),
    ("", 5, ""),
    ("", 6, "")
]

# The labels of the match rows, in the order of the answer digits
const _RDF_LABELS = [
    "", "abc", "abcd", "xabcd", "Hello World", "hello-world wor", "abdbd",
    "\u00c9t\u00e9 abc", "abc\u4e00", "abc\u4e00 world", "a \u4e00 wor"
]

# (how, search, one digit per label); swipl 10.1.20 rdf_match_label/3 answers the same
const _RDF_MATCH = [
    (2, "", "11111111111"),
    (2, "abc", "01000000000"),
    (2, "ABC", "01000000000"),
    (2, "ab", "00000000000"),
    (2, "bc", "00000000000"),
    (2, "d", "00000000000"),
    (2, "wor", "00000000000"),
    (2, "world", "00000000000"),
    (2, "a*d", "00000000000"),
    (2, "a*", "00000000000"),
    (2, "*d", "00000000000"),
    (2, "*b*d", "00000000000"),
    (2, "a**", "00000000000"),
    (2, "o w", "00000000000"),
    (2, "ello", "00000000000"),
    (2, "\u00e9t", "00000000000"),
    (2, "h*o*d", "00000000000"),
    (2, "\u4e00", "00000000000"),
    (2, "abc\u4e00", "00000000100"),
    (2, "a*\u4e00", "00000000000"),
    (2, "*", "00000000000"),
    (2, "xyz*", "00000000000"),
    (3, "", "11111111111"),
    (3, "abc", "01110001110"),
    (3, "ABC", "01110001110"),
    (3, "ab", "01110011110"),
    (3, "bc", "01110001110"),
    (3, "d", "00111110010"),
    (3, "wor", "00001100011"),
    (3, "world", "00001100010"),
    (3, "a*d", "00000000000"),
    (3, "a*", "00000000000"),
    (3, "*d", "00000000000"),
    (3, "*b*d", "00000000000"),
    (3, "a**", "00000000000"),
    (3, "o w", "00001000000"),
    (3, "ello", "00001100000"),
    (3, "\u00e9t", "00000001000"),
    (3, "h*o*d", "00000000000"),
    (3, "\u4e00", "00000000111"),
    (3, "abc\u4e00", "00000000110"),
    (3, "a*\u4e00", "00000000000"),
    (3, "*", "00000000000"),
    (3, "xyz*", "00000000000"),
    (4, "", "11111111111"),
    (4, "abc", "01000001000"),
    (4, "ABC", "01000001000"),
    (4, "ab", "00000000000"),
    (4, "bc", "00000000000"),
    (4, "d", "00000000000"),
    (4, "wor", "00000100001"),
    (4, "world", "00001100010"),
    (4, "a*d", "00000000000"),
    (4, "a*", "00000000000"),
    (4, "*d", "00000000000"),
    (4, "*b*d", "00000000000"),
    (4, "a**", "00000000000"),
    (4, "o w", "00000000000"),
    (4, "ello", "00000000000"),
    (4, "\u00e9t", "00000000000"),
    (4, "h*o*d", "00000000000"),
    (4, "\u4e00", "00000000001"),
    (4, "abc\u4e00", "00000000110"),
    (4, "a*\u4e00", "00000000000"),
    (4, "*", "00000000000"),
    (4, "xyz*", "00000000000"),
    (5, "", "11111111111"),
    (5, "abc", "01100000110"),
    (5, "ABC", "01100000110"),
    (5, "ab", "01100010110"),
    (5, "bc", "00000000000"),
    (5, "d", "00000000000"),
    (5, "wor", "00000000000"),
    (5, "world", "00000000000"),
    (5, "a*d", "00000000000"),
    (5, "a*", "00000000000"),
    (5, "*d", "00000000000"),
    (5, "*b*d", "00000000000"),
    (5, "a**", "00000000000"),
    (5, "o w", "00000000000"),
    (5, "ello", "00000000000"),
    (5, "\u00e9t", "00000001000"),
    (5, "h*o*d", "00000000000"),
    (5, "\u4e00", "00000000000"),
    (5, "abc\u4e00", "00000000110"),
    (5, "a*\u4e00", "00000000000"),
    (5, "*", "00000000000"),
    (5, "xyz*", "00000000000"),
    (6, "", "11111111111"),
    (6, "abc", "01000000000"),
    (6, "ABC", "01000000000"),
    (6, "ab", "00000000000"),
    (6, "bc", "00000000000"),
    (6, "d", "00000000000"),
    (6, "wor", "00000000000"),
    (6, "world", "00000000000"),
    (6, "a*d", "00100010010"),
    (6, "a*", "01100010111"),
    (6, "*d", "00111010010"),
    (6, "*b*d", "00110010010"),
    (6, "a**", "00000000000"),
    (6, "o w", "00000000000"),
    (6, "ello", "00000000000"),
    (6, "\u00e9t", "00000000000"),
    (6, "h*o*d", "00001000000"),
    (6, "\u4e00", "00000000000"),
    (6, "abc\u4e00", "00000000100"),
    (6, "a*\u4e00", "00000000100"),
    (6, "*", "11111111111"),
    (6, "xyz*", "00000000000")
]

const _RDF_PATTERNS = [
    "*", "", "en", "en-*", "*-us", "*-DE", "en-US", "*-*-z", "de-*-de", "e*", "en-*-x",
    "nl-*", "*-latn-*"
]
# (lang, one digit per pattern); swipl 10.1.20 lang_matches/2 answers the same
const _RDF_LANG = [
    ("", "0100000000000"),
    ("en", "1110000001000"),
    ("EN", "1110000001000"),
    ("en-US", "1111101001000"),
    ("en-us-x", "1111101001100"),
    ("en-GB", "1111000001000"),
    ("nl", "1100000000000"),
    ("de-Latn-DE", "1100010010001"),
    ("x-y-z", "1100000100000")
]

# (type, text, sign of xsd_compare_numeric against each text of its type)
const _RDF_NUM = [
    (1, "0", [0, -1, -1, 1, -1, -1, -1, 1, 1, 0, 1, -1, -1, -1, -1, -1, 0, -1, -1]),
    (1, "1", [1, 0, 0, 1, -1, -1, -1, 1, 1, 1, 1, -1, -1, -1, -1, -1, 1, -1, -1]),
    (1, "+1", [1, 0, 0, 1, -1, -1, -1, 1, 1, 1, 1, -1, -1, -1, -1, -1, 1, -1, -1]),
    (1, "-1", [-1, -1, -1, 0, -1, -1, -1, 1, 1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]),
    (1, "007", [1, 1, 1, 1, 0, -1, -1, 1, 1, 1, 1, -1, -1, -1, -1, -1, 1, -1, -1]),
    (1, "10", [1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, 1, -1, -1]),
    (1, "9", [1, 1, 1, 1, 1, -1, 0, 1, 1, 1, 1, -1, -1, -1, -1, -1, 1, -1, -1]),
    (1, "-10", [-1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1]),
    (1, "-9", [-1, -1, -1, -1, -1, -1, -1, 1, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]),
    (1, "+0", [0, -1, -1, 1, -1, -1, -1, 1, 1, 0, 1, -1, -1, -1, -1, -1, 0, -1, -1]),
    (1, "-0", [-1, -1, -1, 1, -1, -1, -1, 1, 1, -1, 0, -1, -1, -1, -1, -1, -1, -1, -1]),
    (1, "1.5", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, -1, -1, -1, 1, 1, -1, -1]),
    (1, "1.50", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, -1, -1]),
    (1, "2e1", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, 0, -1, 1, 1, -1, -1]),
    (1, "abc", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, 1, 0, 1, 1, -1, -1]),
    (1, "1x", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, 0, 1, -1, -1]),
    (1, "", [0, -1, -1, 1, -1, -1, -1, 1, 1, 0, 1, -1, -1, -1, -1, -1, 0, -1, -1]),
    (1, "100000000000000000000", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0,
        1]),
    (1, "99999999999999999999", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1,
        0]),
    (3, "0", [0, -1, -1, 1, -1, -1, -1, 1, 1, 0, 0, -1, -1, -1, -1, -1, 0, -1, -1]),
    (3, "1", [1, 0, 0, 1, -1, -1, -1, 1, 1, 1, 1, -1, -1, -1, -1, -1, 1, -1, -1]),
    (3, "+1", [1, 0, 0, 1, -1, -1, -1, 1, 1, 1, 1, -1, -1, -1, -1, -1, 1, -1, -1]),
    (3, "-1", [-1, -1, -1, 0, -1, -1, -1, 1, 1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]),
    (3, "007", [1, 1, 1, 1, 0, -1, -1, 1, 1, 1, 1, 1, 1, -1, -1, -1, 1, -1, -1]),
    (3, "10", [1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, 1, -1, -1]),
    (3, "9", [1, 1, 1, 1, 1, -1, 0, 1, 1, 1, 1, 1, 1, -1, -1, 1, 1, -1, -1]),
    (3, "-10", [-1, -1, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1]),
    (3, "-9", [-1, -1, -1, -1, -1, -1, -1, 1, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]),
    (3, "+0", [0, -1, -1, 1, -1, -1, -1, 1, 1, 0, 0, -1, -1, -1, -1, -1, 0, -1, -1]),
    (3, "-0", [0, -1, -1, 1, -1, -1, -1, 1, 1, 0, 0, -1, -1, -1, -1, -1, 0, -1, -1]),
    (3, "1.5", [1, 1, 1, 1, -1, -1, -1, 1, 1, 1, 1, 0, 0, -1, -1, -1, 1, -1, -1]),
    (3, "1.50", [1, 1, 1, 1, -1, -1, -1, 1, 1, 1, 1, 0, 0, -1, -1, -1, 1, -1, -1]),
    (3, "2e1", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, -1, 1, 1, -1, -1]),
    (3, "abc", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1]),
    (3, "1x", [1, 1, 1, 1, 1, 1, -1, 1, 1, 1, 1, 1, 1, -1, -1, 0, 1, 1, -1]),
    (3, "", [0, -1, -1, 1, -1, -1, -1, 1, 1, 0, 0, -1, -1, -1, -1, -1, 0, -1, -1]),
    (
        3,
        "100000000000000000000",
        [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, 1,
            0, 0]
    ),
    (3, "99999999999999999999", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, 1, 1, 0,
        0])
]

const _RDF_TYPES = [
    ("byte", 1),
    ("double", 3),
    ("decimal", 2),
    ("int", 1),
    ("integer", 1),
    ("long", 1),
    ("negativeInteger", 1),
    ("nonPositiveInteger", 1),
    ("positiveInteger", 1),
    ("short", 1),
    ("unsignedByte", 1),
    ("unsignedInt", 1),
    ("unsignedLong", 1),
    ("unsignedShort", 1)
]

"A fresh engine."
_rdf_engine(::Type{T}) where {T} = LK.PL_local_data{T}(LK.PL_global_data{T}())

"The atom word of the text `s`."
_rdfw(ld::LK.PL_local_data{T}, s::AbstractString) where {T} =
    LK._atom_word!(ld, lk_sym(T, Symbol(s)))

"The text of the atom `s` as rdf_db reads it."
_rdft(ld, s::AbstractString) = LK.fetch_atom_text(ld, _rdfw(ld, s))

"The reference count of the atom `s`."
_rdfrefs(ld, s::AbstractString) =
    LK.ATOM_REF_COUNT((@atomic LK.atomValue(ld.atoms, _rdfw(ld, s)).references))

"Order of the `Int` keys of the test lists."
_rdf_intcmp(k::Int, p::Int, ::Nothing)::Int = cmp(k, p)

"The number of cells of `sl` on each level, level 0 first, up to its height."
function _rdf_levels(sl)
    counts = Int[]
    for h in 0:((@atomic sl.height) - 1)
        n = 0
        sc = LK._skip_get(sl.next, h)
        while sc !== nothing
            n += 1
            sc = LK._skip_get(sc.next, h)
        end
        push!(counts, n)
    end
    return counts
end

"The payloads of `sl` from `from` on."
function _rdf_from(sl, from)
    en = LK.skiplist_enum{Int}(nothing)
    out = Int[]
    sc = LK.skiplist_find_first(sl, from, en)
    while sc !== nothing
        push!(out, sc.payload)
        sc = LK.skiplist_find_next(en)
    end
    return out
end

@testset "semweb: the two map sizes keep their values" begin
    @test LK.RDF_UNICODE_MAP_SIZE == 128                              # unicode_map.c's
    @test LK.UNICODE_MAP_SIZE == 4353                           # pl-umap.c's
    @test ncodeunits(LK.ucoll_map) == 4 * 128 * 256        # a UInt32 for each code
end

@testset "semweb: murmur and the pointer set" begin
    bytes = UInt8[(37i + 200) % 256 for i in 0:39]
    for (len, seed, hash) in _RDF_MURMUR
        @test LK.rdf_murmer_hash(bytes, len, seed) === hash
    end
    for (w, h, p) in _RDF_WORDHASH
        @test LK.rdf_atom_hash(LK.word(w), LK.MURMUR_SEED) === h
        @test LK.rdf_atom_hash(LK.word(w), LK.PRED_MURMUR_SEED) === p
    end
    set = LK.new_ptr_hash(7)
    for i in 1:20
        @test LK.add_ptr_hash(set, LK.word(i))
    end
    @test !LK.add_ptr_hash(set, LK.word(5))
    for (k, chain) in enumerate(_RDF_CHAINS)
        got = Int[]
        node = set.chains[k]
        while node !== nothing
            push!(got, Int(node.value))
            node = node.next
        end
        @test got == chain
    end
    seen = Int[]
    @test LK.for_ptr_hash(set, (n, c) -> (push!(c, Int(n.value)); true), seen)
    @test seen == reduce(vcat, _RDF_CHAINS)
    empty!(seen)
    @test !LK.for_ptr_hash(set, (n, c) -> (push!(c, Int(n.value)); false), seen)
    @test seen == [12]
    LK.destroy_ptr_hash(set)
    @test all(isnothing, set.chains)
end

@testset "semweb: the skip list" begin
    saved = LK._skiplist_next[]
    LK._skiplist_next[] = UInt32(1536581061)        # a fresh process, as the C harness was
    try
        destroyed = Int[]
        sl = LK.skiplist_init(Int, nothing, _rdf_intcmp, (p, _) -> push!(destroyed, p))
        @test LK.skiplist_find(sl, 1) === nothing
        @test LK.skiplist_delete(sl, 1) === nothing
        keys = [(37i) % 61 for i in 0:59]
        for k in keys
            cell, is_new = LK.skiplist_insert(sl, k)
            @test is_new && cell.payload == k
        end
        again, is_new = LK.skiplist_insert(sl, keys[7])
        @test !is_new && again === LK.skiplist_find(sl, keys[7])
        @test (@atomic sl.height) == 7
        @test (@atomic sl.count) == 60
        @test _rdf_levels(sl) == [60, 30, 12, 5, 3, 2, 2]
        @test LK.skiplist_check(sl, nothing)
        @test _rdf_from(sl, nothing) == sort(keys)
        for k in 0:3:60
            cell = LK.skiplist_delete(sl, k)
            if k in keys
                @test cell.payload == k && LK.skiplist_erased_payload(cell)
            else
                @test cell === nothing
            end
            @test LK.skiplist_find(sl, k) === nothing
        end
        left = sort(filter(k -> k % 3 != 0, keys))
        @test (@atomic sl.count) == 40
        @test _rdf_levels(sl) == [40, 19, 7, 1, 1, 1, 1]
        @test LK.skiplist_check(sl, nothing)
        @test _rdf_from(sl, 10) == filter(>=(10), left)
        @test _rdf_from(sl, 12) == filter(>=(12), left)
        @test _rdf_from(sl, 1000) == Int[]
        # an enumeration that stands on a cell which is then erased goes on past it
        en = LK.skiplist_enum{Int}(nothing)
        @test LK.skiplist_find_first(sl, 10, en).payload == 10
        LK.skiplist_delete(sl, 11)
        LK.skiplist_delete(sl, 13)
        @test LK.skiplist_find_next(en).payload == 14
        LK.skiplist_destroy(sl)
        @test destroyed == filter(k -> k != 11 && k != 13, left)
    finally
        LK._skiplist_next[] = saved
    end
end

@testset "semweb: the order of atoms" begin
    ld = _rdf_engine(_RDFT)
    words = [_rdfw(ld, first(row)) for row in _RDF_ORDER]
    for (i, (_, signs)) in enumerate(_RDF_ORDER)
        @test [sign(LK.cmp_atoms(ld, words[i], w)) for w in words] == signs
    end
    for (a, b, ab, ba) in _RDF_CMP
        @test LK.cmp_atoms(ld, _rdfw(ld, a), _rdfw(ld, b)) == ab
        @test LK.cmp_atoms(ld, _rdfw(ld, b), _rdfw(ld, a)) == ba
    end
    for (a, hash) in _RDF_HASHCASE
        @test LK.atom_hash_case(ld, _rdfw(ld, a)) === hash
    end
    long = String([Char('a' + i % 26) for i in 0:599])
    @test LK.atom_hash_case(ld, _rdfw(ld, long)) === 0x960ecbb4
    @test LK.atom_hash_case(ld, _rdfw(ld, "\u4e00" * long[2:end])) === 0x894b4757
    for (a, how, out) in _RDF_FIRST
        got = LK.first_atom(ld, _rdfw(ld, a), UInt8(how))
        @test got == (out === nothing ? LK.word(0) : _rdfw(ld, out))
    end
end

# atom.c first_atom ends in PL_new_atom_wchars, so each call takes a reference, which rdf_db.c free_search_state drops
@testset "semweb: first_atom answers with a reference" begin
    ld = _rdf_engine(_RDFT)
    before = _rdfrefs(ld, "TURTLEFIVE")
    first = LK.first_atom(ld, _rdfw(ld, "turtlefive"), UInt8(LK.STR_MATCH_PREFIX))
    @test first == _rdfw(ld, "TURTLEFIVE")
    @test _rdfrefs(ld, "TURTLEFIVE") == before + 1
    LK.first_atom(ld, _rdfw(ld, "turtlefive*x"), UInt8(LK.STR_MATCH_LIKE))
    @test _rdfrefs(ld, "TURTLEFIVE") == before + 2
    LK._rdf_unregister(ld, first)
    LK._rdf_unregister(ld, first)
    @test _rdfrefs(ld, "TURTLEFIVE") == before
end

# rdf_db.c expand_prefix answers PL_new_atom_nchars' or PL_new_atom_wchars' atom, and no caller gives the reference back
@testset "semweb: expand_prefix answers with a reference" begin
    ld = _rdf_engine(_RDFT)
    db = LK.new_db()
    LK.add_prefix(ld, db, _rdfw(ld, "sem6"), _rdfw(ld, "http://sem6.org/"))
    for loc in ("a", "\u0416")
        iri = "http://sem6.org/" * loc
        before = _rdfrefs(ld, iri)
        @test LK.expand_prefix(ld, db, _rdfw(ld, "sem6"), _rdfw(ld, loc)) == _rdfw(ld, iri)
        @test _rdfrefs(ld, iri) == before + 1
    end
end

# rdf_db.c ATOM_xsdDouble is static: it has PL_new_atom's reference for ever
@testset "semweb: the type xsd:double of a search pattern has a reference" begin
    ld = _rdf_engine(_RDFT)
    double = "http://www.w3.org/2001/XMLSchema#double"
    @test _rdfrefs(ld, double) == 0
    id = LK._xsd_double_id(ld)
    @test LK.ID_ATOM(id) == _rdfw(ld, double)
    @test _rdfrefs(ld, double) == 1
    LK._xsd_double_id(ld)
    @test _rdfrefs(ld, double) == 1
end

@testset "semweb: matching texts and language tags" begin
    ld = _rdf_engine(_RDFT)
    for (how, search, answers) in _RDF_MATCH
        f = _rdfw(ld, search)
        got = join(
            LK.match_atoms(ld, UInt8(how), f, _rdfw(ld, l)) ? '1' : '0' for l in _RDF_LABELS
        )
        @test (how, search, got) == (how, search, answers)
    end
    for (lang, answers) in _RDF_LANG
        l = _rdfw(ld, lang)
        got = join(
            LK.atom_lang_matches(ld, l, _rdfw(ld, p)) ? '1' : '0' for p in _RDF_PATTERNS
        )
        @test (lang, got) == (lang, answers)
    end
end

@testset "semweb: numeric types" begin
    ld = _rdf_engine(_RDFT)
    xsd = "http://www.w3.org/2001/XMLSchema#"
    for (name, primary) in _RDF_TYPES
        @test LK.is_numeric_type(ld, _rdfw(ld, xsd * name)) == primary
    end
    @test LK.is_numeric_type(ld, _rdfw(ld, xsd * "string")) == LK.XSD_NONNUMERIC
    @test LK.is_numeric_type(ld, _rdfw(ld, xsd * "in")) == LK.XSD_NONNUMERIC
    @test LK.is_numeric_type(ld, LK.word(0)) == LK.XSD_NONNUMERIC   # no type: xsd.c compares atoms, 0 is none of them
    for (type, text, signs) in _RDF_NUM
        others = [row[2] for row in _RDF_NUM if row[1] == type]
        got = [
            sign(LK.xsd_compare_numeric(type, _rdft(ld, text), type, _rdft(ld, o))) for
            o in others
        ]
        @test (type, text, got) == (type, text, signs)
    end
    info = LK.rdf_atom_info(_rdfw(ld, "9"))
    ten = _rdfw(ld, "10")
    @test LK.cmp_xsd_info(ld, LK.XSD_INTEGER, info, LK.XSD_INTEGER, ten) == -1
end

@testset "semweb: the prefix cache" begin
    ld = _rdf_engine(_RDFT)
    caches = LK.prefix_caches()
    alias = _rdfw(ld, "ex")
    locs = [_rdfw(ld, "loc$i") for i in 1:5]
    uris = [_rdfw(ld, "http://example.org/loc$i") for i in 1:5]
    @test LK.cached_expansion(caches, alias, locs[1]) == 0
    refs = _rdfrefs(ld, "http://example.org/loc1")
    for i in 1:4
        LK.cache_expansion(ld, caches, alias, locs[i], uris[i])
    end
    @test [LK.cached_expansion(caches, alias, locs[i]) for i in 1:4] == uris[1:4]
    @test LK.cached_expansion(caches, _rdfw(ld, "other"), locs[1]) == 0
    @test _rdfrefs(ld, "http://example.org/loc1") == refs + 1
    LK.cache_expansion(ld, caches, alias, locs[5], uris[5])     # writes over the oldest
    @test LK.cached_expansion(caches, alias, locs[1]) == 0
    @test LK.cached_expansion(caches, alias, locs[5]) == uris[5]
    @test _rdfrefs(ld, "http://example.org/loc1") == refs
    LK.flush_prefix_cache(ld, caches)
    @test all(LK.cached_expansion(caches, alias, l) == 0 for l in locs)
    @test _rdfrefs(ld, "http://example.org/loc5") == refs
end

@testset "semweb: errors and argument readers" begin
    T = _RDFT
    ld = _rdf_engine(T)
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.get_atom_or_var_ex(ld, t) == 0                     # a variable
    @test LK.PL_put_atom(ld, t, lk_sym(T, :a))
    @test LK.get_atom_or_var_ex(ld, t) == _rdfw(ld, "a")
    @test LK.PL_put_integer(ld, t, 3)
    @test LK.get_atom_or_var_ex(ld, t) === nothing
    @test LK.PL_exception(ld, 0) != 0                           # type_error(atom, 3)
    LK.PL_clear_exception(ld)
    @test LK.get_bool_arg_ex(ld, 1, t) === nothing              # type_error(compound, 3)
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test !LK.rdf_permission_error(ld, :modify, :rdf_db, :default, "why")
    @test LK.PL_exception(ld, 0) != 0
    ball = sprint(print, lk_answer(ld, LK.PL_exception(ld, 0)))
    @test occursin("permission_error", ball) && occursin("why", ball)
    LK.PL_clear_exception(ld)
    lit = LK.PL_new_term_ref(ld)
    @test !LK.is_literal(ld, lit)
    @test LK.PL_cons_functor(ld, lit, LK._err_functor(ld, :literal, 1), t)
    @test LK.is_literal(ld, lit)
    @test LK.get_bool_arg_ex(ld, 1, lit) === nothing            # the argument is 3
    LK.PL_clear_exception(ld)
end
