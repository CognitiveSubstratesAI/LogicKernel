# ORIGINAL: S13NAMES1's mutant list - no swipl-devel counterpart.
# tools/mutants/S13NAMES1.py - pl-proc.c freeUnpublishedProcedure at af9e2e7e. Format: tools/mutate_drive.py's.
# KILL names the testset of the target. Nothing was run when it was written.
F = "test/core_lang/test_s13hold3_functor_swipl.jl"
TARGETS = [F]
P = "src/pl-proc.jl"

MUTANTS = [
    dict(id="S13NAMES1-lost-procedure-not-destroyed (KILL f03: lost.flags)", file=P, targets=[F],
         old="    @atomic proc.flags = PROC_DESTROY\n    return nothing\n", new="    return nothing\n"),
]
