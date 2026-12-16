# ORIGINAL: AR1L's mutant list — no swipl-devel counterpart.
# tools/mutants/AR1L.py — the mutants of the AR1LEFT rows: the reader's `1r3` syntax under max_rational_size_action float (the rows t_r1..t_r18
# of test/core_lang/test_arith_restraint_swipl.jl; pl-read.c str_number's call of ar_rdiv_mpz, pl-read.jl). Format: tools/mutate_drive.py's:
# `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`; run ONCE in CI.
# TARGETS (audit D-0238): every test file that reads a rational number (`1r3`, `2r4`, `1r0`, `0r5`) or runs ar_rdiv_mpz: the restraint
# rows, the arithmetic rows, and the reader tests that name the syntax. The mutations below keep the answer of an unlimited read, so
# the reader tests are targets that must stay green; the t_r rows kill them.
TRL = [
    "test/core_lang/test_arith_restraint_swipl.jl",
    "test/core_lang/test_arith_swipl.jl",
    "test/core_lang/test_read_swipl.jl",
    "test/core_text/test_read_term_swipl.jl",
    "test/core_text/test_atom_text_swipl.jl",
    "test/core_text/test_read_stream_swipl.jl",
]
R = "src/pl-read.jl"
A = "src/pl-arith.jl"
MUTANTS = [
    dict(id="AR1L-1 reader: a rational quotient is made without check_mpq (KILL t_r1..t_r5, t_r8, t_r10, t_r12, t_r15, t_r18: under (8, float) they read 1r3 as the rational)", file=R, targets=TRL,
         old="        ar_rdiv_mpz(ld, num, den, value)\n        return (NUM_OK, inp)",
         new="        if rem(num.mpz, den.mpz) == 0\n            ar_rdiv_mpz(ld, num, den, value)\n        else\n            value.type = V_MPQ\n            value.mpq = num.mpz // den.mpz\n        end\n        return (NUM_OK, inp)"),
    dict(id="AR1L-2 reader: a denominator of 1 is the zero-denominator syntax error (KILL t_r16: 3r1 reads as 3)", file=R, targets=TRL,
         old="if den.type == V_INTEGER && den.i == 0",
         new="if den.type == V_INTEGER && den.i == 1"),
    dict(id="AR1L-3 reader: the numerator is not promoted to a big integer (KILL t_r1, t_r6, t_r7, t_r8, t_r10, t_r17, t_r18)", file=R, targets=TRL,
         old="        promoteToMPZNumber(num)\n        promoteToMPZNumber(den)\n        clearNumber(value)",
         new="        promoteToMPZNumber(den)\n        clearNumber(value)"),
    dict(id="AR1L-4 reader: the `r` separator is read as `R` (KILL t_r1..t_r18 that read a rational: 1r3 is no number)", file=R, targets=TRL,
         old="_byte(b, inp) == Int('r')",
         new="_byte(b, inp) == Int('R')"),
    dict(id="AR1L-5 ar_rdiv_mpz: a divisible quotient takes the rational branch (KILL t_r9 under (8, float): 4r2 reads as the float 2.0 instead of 2; t_r16 3r1; t_r17 0r5)", file=A, targets=TRL,
         old="if rem(n1.mpz, n2.mpz) == 0                         # mpz_divisible_p",
         new="if rem(n1.mpz, n2.mpz) == 7                         # mpz_divisible_p"),
]
TARGETS = list(dict.fromkeys(t for m in MUTANTS for t in m["targets"]))  # every file a mutant of this list targets
