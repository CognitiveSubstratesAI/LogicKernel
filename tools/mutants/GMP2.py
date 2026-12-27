# ORIGINAL: GMP2's mutant list — no swipl-devel counterpart (the code is pl-gmp.c's `cleanupGMP` of swipl-devel 18168e629eab, src/pl-gmp.jl `cleanupGMP!`).
# tools/mutants/GMP2.py — the mutation battery of GMP2, run ONCE, in CI (.github/workflows/mutation.yml). The format is tools/mutate_drive.py's: `id`,
# `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# TARGETS (D-0238): every file that exercises the mutated code. `cleanupGMP!` has no caller in the kernel (upstream calls it in `cleanupProlog`'s memory
# reclaim, which `PL_cleanup` does not have), so only the rows of test/core_lang/test_gmp2.jl reach it. test/core_lang/test_gmplic1.jl is the other file
# that reads the flag `cleanupGMP!` clears (its start-value and set rows), and is listed with it.
# Each `old` is counted EXACTLY once in its file (python3 -I, src.count(old) == 1) when the list was written; every row differs from its `old`; the ids are
# unique. NOT MUTATED: no loop and no lock wait in `cleanupGMP!`.
# NOTHING WAS RUN when the list was written (edit-only step): the verdicts come from the battery. KILL names the testsets of test_gmp2.jl EXPECTED to fail.
T = [
    "test/core_lang/test_gmp2.jl",
    "test/core_lang/test_gmplic1.jl",
]
GM = "src/pl-gmp.jl"
TARGETS = T
IF = "    if gd.gmp_initialised                                   # if ( GD->gmp.initialised )\n"
CLEAR = "        gd.gmp_initialised = false                          # GD->gmp.initialised = false\n"
RET = "        gd.gmp_initialised = false                          # GD->gmp.initialised = false\n    end\n    return nothing\nend\n"
MUTANTS = [
    dict(id='GMP2-C1 cleanupGMP!: the guard is negated, a set flag is left set (KILL: the flag sequence, the second cleanup, the started database)', file=GM,
         old=IF,
         new="    if !gd.gmp_initialised                                  # if ( GD->gmp.initialised )\n",
         targets=T),
    dict(id='GMP2-C2 cleanupGMP!: the guard is never taken (KILL: the flag sequence, after-cleanup registration, the started database)', file=GM,
         old=IF,
         new="    if false                                                # if ( GD->gmp.initialised )\n",
         targets=T),
    dict(id='GMP2-C3 cleanupGMP!: the guard is always taken', file=GM,
         old=IF,
         new="    if true                                                 # if ( GD->gmp.initialised )\n",
         targets=T,
         equivalent="src/pl-gmp.jl:1048 cleanupGMP!: the guarded body is one write of false, so taking it on a flag that is already false writes false over false; the C's `if` only skips the allocator hand-back and the mpz_clear calls, which the Julia has no object for"),
    dict(id='GMP2-C4 cleanupGMP!: the flag is set where it is to be cleared (KILL: the flag sequence, the started database)', file=GM,
         old=CLEAR,
         new="        gd.gmp_initialised = true                           # GD->gmp.initialised = false\n",
         targets=T),
    dict(id='GMP2-C5 cleanupGMP!: the flag is not cleared (KILL: the flag sequence, after-cleanup registration, the second cleanup, the started database)', file=GM,
         old=CLEAR,
         new="        nothing                                             # GD->gmp.initialised = false\n",
         targets=T),
    dict(id='GMP2-C6 cleanupGMP!: it returns a value, the declared type is Nothing (KILL: every row that calls it: a TypeError)', file=GM,
         old=RET,
         new="        gd.gmp_initialised = false                          # GD->gmp.initialised = false\n    end\n    return true\nend\n",
         targets=T),
]
