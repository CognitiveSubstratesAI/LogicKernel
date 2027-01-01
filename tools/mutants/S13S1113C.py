# ORIGINAL: fault row of the trail repair in growStacks (392b8b94c).
"""Fault row of the trail repair in growStacks."""

T_TS = "test/core_lang/test_trim_stacks_swipl.jl"
TARGETS = [T_TS]

MUTANTS = [
    dict(id="S13S1113C-M1 growStacks leaves a local trail entry above the cut local stack (KILL: ts15, ts16)",
         file="src/pl-gc.jl", targets=[T_TS],
         old="                ld.trail[i] = dummy\n",
         new="                nothing\n"),
]
