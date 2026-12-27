# ORIGINAL: LEFTROWS19's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS19.py — the mutation battery of the pl-gc.c function LEFTROWS19 added to src/pl-gc.jl (nextStackSizeAbove). Run ONCE,
# in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as LEFTROWS16.py): `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Each id names the testset of
# test/core_lang/test_leftrows19.jl that kills it (KILL). Verdicts: written by the battery, not yet run. The `old` strings are code-only
# substrings, each counted once in its file by tools run at write time (no Julia was run by the coding agent).
# TARGETS (audit D-0238): every test file that exercises the mutated code. nextStackSizeAbove has no caller in src/ (the kernel's growth
# works in positions), so the new test file is the only one.
TARGETS = ["test/core_lang/test_leftrows19.jl"]
G = "src/pl-gc.jl"
MUTANTS = [
    dict(id="LEFTROWS19-N1 nextStackSizeAbove returns the power of two AT n, not above it (KILL `nextStackSizeAbove`, the power-of-two rows)",
         file=G, targets=TARGETS,
         old='    size = 2 << MSB64(Int64(n))                     # size = (size_t)2 << MSB(n);',
         new='    size = 1 << MSB64(Int64(n))                     # size = (size_t)2 << MSB(n);'),
    dict(id="LEFTROWS19-N2 nextStackSizeAbove drops the SMALLSTACK floor (KILL `nextStackSizeAbove`, the below-the-floor rows)",
         file=G, targets=TARGETS,
         old='    if size < SMALLSTACK ÷ 8                        # if ( size < SMALLSTACK )\n        size = SMALLSTACK ÷ 8                       #   size = SMALLSTACK;\n    end\n',
         new=''),
    dict(id="LEFTROWS19-N3 nextStackSizeAbove floors at the wrong end: a size above SMALLSTACK is cut to it (KILL `nextStackSizeAbove`, the rows above the floor)",
         file=G, targets=TARGETS,
         old='    if size < SMALLSTACK ÷ 8                        # if ( size < SMALLSTACK )\n        size = SMALLSTACK ÷ 8                       #   size = SMALLSTACK;',
         new='    if size > SMALLSTACK ÷ 8                        # if ( size < SMALLSTACK )\n        size = SMALLSTACK ÷ 8                       #   size = SMALLSTACK;'),
    dict(id="LEFTROWS19-N4 nextStackSizeAbove shifts by one more: twice the size (KILL `nextStackSizeAbove`)",
         file=G, targets=TARGETS,
         old='    size = 2 << MSB64(Int64(n))                     # size = (size_t)2 << MSB(n);',
         new='    size = 4 << MSB64(Int64(n))                     # size = (size_t)2 << MSB(n);'),
    dict(id="LEFTROWS19-N5 nextStackSizeAbove takes the MSB of n-1: n = 2^k gives 2^k (KILL `nextStackSizeAbove`, the 32768/65536 rows)",
         file=G, targets=TARGETS,
         old='    size = 2 << MSB64(Int64(n))                     # size = (size_t)2 << MSB(n);',
         new='    size = 2 << MSB64(Int64(n - 1))                     # size = (size_t)2 << MSB(n);'),
    dict(id="LEFTROWS19-N6 nextStackSizeAbove floors at a smaller constant (KILL `nextStackSizeAbove`, the floor rows)",
         file=G, targets=TARGETS,
         old='    if size < SMALLSTACK ÷ 8                        # if ( size < SMALLSTACK )\n        size = SMALLSTACK ÷ 8                       #   size = SMALLSTACK;',
         new='    if size < SMALLSTACK ÷ 8                        # if ( size < SMALLSTACK )\n        size = SMALLSTACK >> 1 ÷ 8                       #   size = SMALLSTACK;'),
]
