# ORIGINAL: S13PROTOEX's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PROTOEX.py — the mutation battery of S13PROTOEX. The step adds upstream's Prolog files and rows over
# them, no engine code: the mutants check that those rows see the conversion predicates they run through. Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13protoex_swipl.jl"]
TARGETS = T
P = "packages/protobufs/protobufs.jl"

MUTANTS = [
    dict(id="PROTOEX-1 the bytes are put in the other order", file=P, targets=T,
         old="        to[i + 1] = from[(i ⊻ j) + 1]", new="        to[i + 1] = from[(i ⊻ (size - 1)) + 1]"),
    dict(id="PROTOEX-2 zigzag decode drops the sign", file=P, targets=T,
         old="((v_ZigZag >> 1) ⊻ (-(v_ZigZag & UInt64(1)))) % Int64", new="(v_ZigZag >> 1) % Int64"),
]
