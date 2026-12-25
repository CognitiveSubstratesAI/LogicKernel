# ORIGINAL: S13JPL1's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL1.py — the mutation battery of S13JPL1 (packages/jpl: jpl.c, piece 1). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_jpl.jl"]
TARGETS = T
R = "packages/jpl/jpl.jl"

MUTANTS = [
    dict(id="JPL1-1 a supplementary code point is one unit", file=R, targets=T,
         old="    if chr <= 0xffff\n", new="    if true\n"),
    dict(id="JPL1-2 a detached thread is not attached", file=R, targets=T,
         old="    if rc == JNI_EDETACHED\n", new="    if false\n"),
    dict(id="JPL1-3 the slot is one too low", file=R, targets=T,
         old="unsafe_load(table, slot + 1)", new="unsafe_load(table, slot)"),
    dict(id="JPL1-4 the version has no status", file=R, targets=T,
         old='JPL_C_LIB_VERSION_PATCH,\n        "-",\n        JPL_C_LIB_VERSION_STATUS\n',
         new='JPL_C_LIB_VERSION_PATCH\n'),
]
