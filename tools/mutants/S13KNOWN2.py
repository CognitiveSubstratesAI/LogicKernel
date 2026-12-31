# ORIGINAL: S13KNOWN2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13KNOWN2.py — the operand order of the tied zeros in library(inclpr) (packages/inclpr/inclpr.jl).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13incl_swipl.jl"]
TARGETS = T
F = "packages/inclpr/inclpr.jl"

MUTANTS = [
    dict(id="K2-U3 ia_union/3 takes the intervals in the written order", file=F, targets=T,
         old="    i3 = ia_union(i2, i1)\n", new="    i3 = ia_union(i1, i2)\n"),
    dict(id="K2-U6 ia_union_2 takes the bounds in the written order", file=F, targets=T,
         old="    i3 = ia_union(ia_interval(l1, r2), ia_interval(l2, r1))\n",
         new="    i3 = ia_union(ia_interval(l1, r1), ia_interval(l2, r2))\n"),
    dict(id="K2-I3 ia_intersection/3 takes the intervals in the written order", file=F, targets=T,
         old="    i3 = ia_intersection(i2, i1)\n", new="    i3 = ia_intersection(i1, i2)\n"),
]
