# ORIGINAL: S13FIXD2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13FIXD2.py - the sign in the key of a big integer, the rounding of the reader's rationals, the room of a resumed
# frame's clause reference. NOT run.
S = "test/core_lang/test_s13fixd2_swipl.jl"
D = "test/core_lang/test_default_term.jl"
R = "test/core_lang/test_cont_run_swipl.jl"
B = "test/core_lang/test_cont_boot_swipl.jl"
TARGETS = [S, D, R, B]
DT = "src/default_term.jl"
RD = "src/pl-read.jl"
CO = "src/pl-cont.jl"

MUTANTS = [
    dict(id="A1 an integer above typemax(Int64) keys with the seed of the others (KILL a01, a02)", file=DT,
         old="            _POSITIVE_BIG_KEY_SEED\n", new="            _INTEGER_KEY_SEED\n", targets=[S, D]),
    dict(id="A2 an integer below typemin(Int64) keys with the seed of the others (KILL a01)", file=DT,
         old="            _NEGATIVE_BIG_KEY_SEED\n", new="            _INTEGER_KEY_SEED\n", targets=[S, D]),
    # A3 (`v <= typemin(Int64)` for `<`) is equivalent: the seed is chosen by the value alone (src/default_term.jl gnd_value_key), so
    # typemin(Int64) and big(typemin(Int64)) still key alike, and which seed it has only picks the values it may collide with.
    dict(id="B1 the reader's rationals round to nearest (KILL b01)", file=RD,
         old="        entry = _float_rounding_begin(ld)\n        try\n            ar_rdiv_mpz(ld, num, den, value)\n",
         new="        entry = -1\n        try\n            ar_rdiv_mpz(ld, num, den, value)\n", targets=[S]),
    dict(id="C1 a resumed frame starts at lTop (KILL c01, c02, c03)", file=CO,
         old="    nfr = pushFrame!(ld, ld.lTop + SIZEOF_CREF_CLAUSE)", new="    nfr = pushFrame!(ld, ld.lTop)", targets=[S, R, B]),
]
