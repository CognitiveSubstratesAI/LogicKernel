# ORIGINAL: GMPGAP1's mutant list — no swipl-devel counterpart (the code is pl-gmp.c's `skipMPZOnCharp` and
# `skipMPQOnCharp` of swipl-devel 18168e629eab, in src/pl-gmp.jl).
# tools/mutants/GMPGAP1.py — the mutation battery of GMPGAP1, run ONCE, in CI (.github/workflows/mutation.yml). The format is
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# TARGETS (D-0238): test/core_lang/test_gmpgap1.jl only. The four functions have NO caller in src/ at this base (the A_MPZ/A_MPQ labels of
# src/pl-wam.jl read `PCl[PCc[PC]]` themselves; the record reader that calls the skips upstream, pl-rec.c's walk over a record's atoms, is not
# in src/pl-rec.jl at this base), so no older test file reaches them. test/core_lang/test_gmp.jl exercises other functions of the same file
# and is not a target. The helpers the skips call (`load_abs_mpz_size`, `load_mpz_size`) are wip/recb d780054d8's text and are mutated by RECB.py,
# not here.
# Each `old` is a whole statement of src/pl-gmp.jl, counted EXACTLY once (python3 -I, src.count(old) == 1) when the list was written; every row
# differs from its `old`; the ids are unique. Rows: (G* and Q* of get_mpz_from_code/get_mpq_from_code dropped in S15: the cells form of GMP1 holds the names), S* skipMPZOnCharp (nothing skipped, one byte too many, a sign that changes the length), K* skipMPQOnCharp (a count not added, the
# wrong count added twice, the second count not read).
# NOTHING WAS RUN when the list was written (edit-only step): the verdicts come from the battery.
T = ["test/core_lang/test_gmpgap1.jl"]
GM = "src/pl-gmp.jl"
TARGETS = T
MUTANTS = [
    dict(id='GMPGAP1-S1 skipMPZOnCharp: the magnitude bytes are not skipped (aimed by every skip row)', file=GM,
         old='    (size, _, pos) = load_abs_mpz_size(data, pos)\n    return pos + size\n',
         new='    (size, _, pos) = load_abs_mpz_size(data, pos)\n    return pos\n',
         targets=T),
    dict(id='GMPGAP1-S2 skipMPZOnCharp: one byte too many (aimed by the in-a-larger-vector rows)', file=GM,
         old='    (size, _, pos) = load_abs_mpz_size(data, pos)\n    return pos + size\n',
         new='    (size, _, pos) = load_abs_mpz_size(data, pos)\n    return pos + size + 1\n',
         targets=T),
    dict(id='GMPGAP1-S3 skipMPZOnCharp: a negative count steps backwards (aimed by the negative-count rows)', file=GM,
         old='    (size, _, pos) = load_abs_mpz_size(data, pos)\n    return pos + size\n',
         new='    (size, neg, pos) = load_abs_mpz_size(data, pos)\n    return neg ? pos - size : pos + size\n',
         targets=T),
    dict(id='GMPGAP1-K1 skipMPQOnCharp: the numerator\'s magnitude is not skipped (aimed by the rows whose numerator is longer than the denominator)', file=GM,
         old='    pos += num_size\n    pos += den_size\n    return pos\n',
         new='    pos += den_size\n    return pos\n',
         targets=T),
    dict(id='GMPGAP1-K2 skipMPQOnCharp: the denominator\'s magnitude is not skipped (aimed by the rows with a denominator of one byte or more)', file=GM,
         old='    pos += num_size\n    pos += den_size\n    return pos\n',
         new='    pos += num_size\n    return pos\n',
         targets=T),
    dict(id='GMPGAP1-K3 skipMPQOnCharp: the numerator count is added twice (aimed by the rows whose two counts differ)', file=GM,
         old='    pos += num_size\n    pos += den_size\n    return pos\n',
         new='    pos += num_size\n    pos += num_size\n    return pos\n',
         targets=T),
    dict(id='GMPGAP1-K4 skipMPQOnCharp: the second count is not read, the first count is taken for both (aimed by the 2/-3 row)', file=GM,
         old='    (num_size, _, pos) = load_abs_mpz_size(data, pos)\n    (den_size, _, pos) = load_abs_mpz_size(data, pos)\n    pos += num_size\n',
         new='    (num_size, _, pos) = load_abs_mpz_size(data, pos)\n    den_size = num_size\n    pos += num_size\n',
         targets=T),
    dict(id='GMPGAP1-K5 skipMPQOnCharp: the counts are not stepped over, the magnitudes are read from the first count (aimed by every rational row)', file=GM,
         old='    (num_size, _, pos) = load_abs_mpz_size(data, pos)\n    (den_size, _, pos) = load_abs_mpz_size(data, pos)\n    pos += num_size\n',
         new='    (num_size, _, _) = load_abs_mpz_size(data, pos)\n    (den_size, _, pos) = load_abs_mpz_size(data, pos)\n    pos += num_size\n',
         targets=T),
]
